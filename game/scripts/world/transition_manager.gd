class_name TransitionManager
extends CanvasLayer

# Seamless area transitions + capped threaded preloader (docs/design/2026-12-21
# seamless edge research). NOT an autoload on purpose: project.godot carries
# unrelated local edits, so callers (game.gd / area_base.gd) attach one lazily
# via ensure_instance(tree) instead of registering it in the autoload list.
#
# Two independent pieces:
#   1) fade_to_area(exit_data): black ColorRect overlay, fade OUT 0.3 s ->
#      change scene at peak alpha 1.0 -> one idle frame -> fade IN 0.5 s.
#      is_transitioning guards against double triggers.
#   2) preload_scene(path): background ResourceLoader requests HARD-CAPPED at
#      MAX_IN_FLIGHT concurrent loads. Godot 4.7.2 deadlocks when more than 2
#      threaded loads run at once (godotengine/godot#125989), so extra requests
#      queue FIFO and only start when a slot frees. load_threaded_get() is only
#      ever called once load_threaded_get_status() reports THREAD_LOAD_LOADED
#      (never early: an early get blocks the main thread or crashes).

## Fade-out duration to full black, seconds (research: 0.3 s out).
const FADE_OUT_S := 0.3
## Fade-in duration back to clear, seconds (research: 0.5 s in).
const FADE_IN_S := 0.5
## HARD cap on concurrent load_threaded_request() calls. Godot 4.7.2 can
## deadlock with more than 2 in flight (#125989) — never raise this.
const MAX_IN_FLIGHT := 2
## Safety cap on the readiness hold (frames): a swapped-to scene that never
## reports transition_ready still lifts the fade, so the screen can never stay
## black forever (measured stall: the destination's first frame can be ~146 ms).
const MAX_READY_WAIT_FRAMES := 240

## True while a fade/swap/fade-in cycle owns the screen; fade_to_area() is a
## no-op while it is set (double triggers ignored).
var is_transitioning: bool = false

## Observability for tests: how many fade_to_area() calls were ACCEPTED
## (the guard increments this only when the transition actually starts).
var _transition_count: int = 0

var _fade_rect: ColorRect = null
## The single active TransitionManager attached to the tree (ensure_instance),
## null when none has been attached yet.
static var _instance: TransitionManager = null

## Background-load bookkeeping:
##   _queue    — paths waiting for a free slot, FIFO (Array[String])
##   _in_flight — paths with an active load_threaded_request (Dictionary)
##   _loaded   — paths whose status reached THREAD_LOAD_LOADED and whose
##               ResourceLoader.load_threaded_get() result was taken (Dictionary)
var _queue: Array[String] = []
var _in_flight: Dictionary = {}
var _loaded: Dictionary = {}
## Frames polled since the swap while the destination area had not yet reported
## transition_ready (reset when the fade-in actually starts; capped above).
var _idle_waits: int = 0
## The scene node current when the swap fired: change_scene_to_file() is
## deferred, so the first polls still see the OLD area (whose transition_ready
## is already true). The hold keeps the black until current_scene differs.
var _prev_scene: Node = null


func _ready() -> void:
	layer = 100
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


## Attach one TransitionManager to [param tree] unless a valid one already
## exists. Returns the live instance. Called from game.gd / area_base.gd —
## never registered as an autoload (project.godot is not touched by this job).
static func ensure_instance(tree: SceneTree) -> TransitionManager:
	if _instance != null and is_instance_valid(_instance):
		return _instance
	var tm := TransitionManager.new()
	tm.name = "TransitionManager"
	tree.root.add_child(tm)
	_instance = tm
	return tm


## Fade out 0.3 s -> swap to the exit's scene at full black -> wait one idle
## frame -> fade in 0.5 s. Accepts the signpost exit dict ("target_scene") or a
## plain {"scene": path} dict. No-op while is_transitioning (double trigger).
func fade_to_area(exit_data: Dictionary) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	_transition_count += 1
	var scene_path := str(exit_data.get("target_scene", exit_data.get("scene", "")))
	if scene_path == "" or get_tree() == null or _fade_rect == null:
		# Travel dies here: drop any walk-off arrival facing the trigger armed so
	# a later travel cannot inherit a stale one.
		AreaBase._pending_arrival_facing = Vector2.ZERO
		is_transitioning = false
		return
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	var tw_out := create_tween()
	tw_out.tween_property(_fade_rect, "color:a", 1.0, FADE_OUT_S)
	# Signal chain instead of await: fade_to_area() returns synchronously, the
	# swap fires at peak alpha, and freeing this node mid-fade auto-disconnects.
	tw_out.finished.connect(_on_fade_out_done.bind(scene_path), CONNECT_ONE_SHOT)


## Swap to the exit's scene at peak alpha 1.0, wait one idle frame, fade in.
func _on_fade_out_done(scene_path: String) -> void:
	if get_tree() == null:
		is_transitioning = false
		return
	_prev_scene = get_tree().current_scene
	get_tree().change_scene_to_file(scene_path)
	get_tree().process_frame.connect(_on_idle_frame, CONNECT_ONE_SHOT)


## One idle frame has passed since the swap: fade back in ONLY once the swapped-
## to area reports ready (its first _process tick). The destination's _ready and
## first frame can cost ~440 ms together (measured reed_marsh ->
## circumference_pond); lifting the fade before that showed the stall as a pop.
## Non-area scenes (title, interiors without the flag) lift at once; the hold is
## capped by MAX_READY_WAIT_FRAMES so a stuck scene never keeps the black.
func _on_idle_frame() -> void:
	if _fade_rect == null or get_tree() == null:
		is_transitioning = false
		return
	if fade_in_blocked():
		_idle_waits += 1
		get_tree().process_frame.connect(_on_idle_frame, CONNECT_ONE_SHOT)
		return
	_idle_waits = 0
	_start_fade_in()


## True while the fade-in must stay black: the current scene is an area (carries
## transition_ready) whose first frame has not run yet, and the safety cap has
## not expired.
func fade_in_blocked() -> bool:
	if _idle_waits >= MAX_READY_WAIT_FRAMES:
		return false
	var tree := get_tree()
	if tree == null:
		return false
	var scene: Node = tree.current_scene
	if scene == null or scene == _prev_scene:
		# Swap not visible yet (deferred change_scene_to_file): keep the black.
		return true
	if not ("transition_ready" in scene):
		return false
	return not bool(scene.get("transition_ready"))


## Start the fade-in tween (peak black -> clear) and release on its end.
func _start_fade_in() -> void:
	var tw_in := create_tween()
	tw_in.tween_property(_fade_rect, "color:a", 0.0, FADE_IN_S)
	tw_in.finished.connect(_on_fade_in_done, CONNECT_ONE_SHOT)


## Fade-in finished: release the transition guard and drop any arrival facing
## left behind by a travel that never completed (a failed swap never spawns an
## area whose _spawn_angler would consume and clear it).
func _on_fade_in_done() -> void:
	AreaBase._pending_arrival_facing = Vector2.ZERO
	is_transitioning = false


## Queue [param path] for a background load. At most MAX_IN_FLIGHT requests are
## ever active; extra paths wait in a FIFO queue and start as slots free.
## Duplicate/already-known paths are ignored.
func preload_scene(path: String) -> void:
	if path == "":
		return
	if _loaded.has(path) or _in_flight.has(path) or _queue.has(path):
		return
	if _in_flight.size() < MAX_IN_FLIGHT:
		_start_load(path)
	else:
		_queue.append(path)


## Start one threaded request. Failed requests (bad path, unreadable file)
## drop out immediately and let the queue pump, so one bad path never stalls
## the rest.
func _start_load(path: String) -> void:
	var err := ResourceLoader.load_threaded_request(path)
	if err != OK:
		push_warning("TransitionManager: load_threaded_request failed (%d) for %s" % [err, path])
		_pump_queue()
		return
	_in_flight[path] = true


func _process(_delta: float) -> void:
	_poll_loads()


## Poll every in-flight request. load_threaded_get() is called ONLY on
## THREAD_LOAD_LOADED — never early (early gets block or crash, #125989).
func _poll_loads() -> void:
	for path in _in_flight.keys():
		var status: int = ResourceLoader.load_threaded_get_status(path)
		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				_loaded[path] = ResourceLoader.load_threaded_get(path)
				_in_flight.erase(path)
				_pump_queue()
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_in_flight.erase(path)
				_pump_queue()
			_:
				pass  # THREAD_LOAD_RESOURCE: still loading, keep the slot.


## Fill free slots from the queue, FIFO, never above MAX_IN_FLIGHT.
func _pump_queue() -> void:
	while not _queue.is_empty() and _in_flight.size() < MAX_IN_FLIGHT:
		var next: String = _queue.pop_front()
		if _loaded.has(next):
			continue
		_start_load(next)


## Number of ACTIVE background requests (never above MAX_IN_FLIGHT).
func in_flight_count() -> int:
	return _in_flight.size()


## True once [param path]'s resource has fully loaded (status hit
## THREAD_LOAD_LOADED and was recorded); does NOT consume it.
func is_loaded(path: String) -> bool:
	return _loaded.has(path)


## Consume and return the loaded PackedScene for [param path], or null when it
## is not loaded yet (never calls load_threaded_get() early, never blocks).
func take_loaded(path: String) -> PackedScene:
	if not _loaded.has(path):
		return null
	var res: Variant = _loaded[path]
	_loaded.erase(path)
	return res as PackedScene