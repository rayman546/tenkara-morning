extends RefCounted
# Tests for TransitionManager (game/scripts/world/transition_manager.gd), the
# seamless-edge transition + capped threaded preloader (docs/design/2026-12-21
# research). The runner calls each test_ method synchronously with a TestAssert,
# so fade tests only exercise the synchronous guard/state, and the preloader
# tests drive _poll_loads() by hand (never relying on real frames).
#
# Pinned API:
#   class_name TransitionManager, extends CanvasLayer
#   const FADE_OUT_S == 0.3, FADE_IN_S == 0.5, MAX_IN_FLIGHT == 2 (hard cap:
#   Godot 4.7.2 deadlocks above 2 concurrent threaded loads, #125989)
#   var is_transitioning: bool; fade_to_area(exit_data: Dictionary) swaps at
#   peak alpha 1.0 (fade out -> change scene -> 1 idle frame -> fade in) and
#   ignores double triggers while is_transitioning.
#   preload_scene(path), in_flight_count() -> int, is_loaded(path) -> bool,
#   take_loaded(path) -> PackedScene (null until THREAD_LOAD_LOADED; the
#   implementation must never call load_threaded_get() early).

const TM_PATH := "res://game/scripts/world/transition_manager.gd"
# Five real (small) scene paths so every load_threaded_request() succeeds.
const PATHS: Array[String] = [
	"res://game/scenes/main.tscn",
	"res://game/scenes/town.tscn",
	"res://game/scenes/pond.tscn",
	"res://game/scenes/stream2.tscn",
	"res://game/scenes/area_base.tscn",
]


func _tm_script_exists(t) -> void:
	t.assert_true(FileAccess.file_exists(TM_PATH), "%s must exist (TransitionManager)" % TM_PATH)


## Drain every pending/queued request by hand (worker threads run without
## frames; a 1 ms nap between polls lets them finish). Guarantees no dangling
## threaded request is left when the test frees its node / the runner exits.
func _drain_requests(tm) -> void:
	var iterations := 0
	while (not tm._queue.is_empty() or tm.in_flight_count() > 0) and iterations < 5000:
		tm._poll_loads()
		if tm.in_flight_count() > 0:
			OS.delay_msec(1)
		iterations += 1


func test_constants(t) -> void:
	_tm_script_exists(t)
	t.assert_eq(TransitionManager.MAX_IN_FLIGHT, 2, "MAX_IN_FLIGHT is the hard cap of 2 (#125989)")
	t.assert_eq(TransitionManager.FADE_OUT_S, 0.3, "fade-out duration is 0.3 s")
	t.assert_eq(TransitionManager.FADE_IN_S, 0.5, "fade-in duration is 0.5 s")


func test_max_in_flight_cap_with_five_requests(t) -> void:
	_tm_script_exists(t)
	var tm := TransitionManager.new()
	for p in PATHS:
		tm.preload_scene(p)
		t.assert_true(tm.in_flight_count() <= TransitionManager.MAX_IN_FLIGHT,
				"in_flight never exceeds MAX_IN_FLIGHT after requesting %s" % p)
	t.assert_eq(tm.in_flight_count(), 2, "exactly MAX_IN_FLIGHT requests are active after 5 were requested")
	# The first two requests took the slots; the rest wait in the FIFO queue.
	var active: Array = tm._in_flight.keys()
	t.assert_eq(active, [PATHS[0], PATHS[1]], "first two paths (in order) hold the active slots")
	t.assert_eq(tm._queue, [PATHS[2], PATHS[3], PATHS[4]], "remaining three paths queued FIFO")
	# Drain before freeing so no threaded request outlives the runner.
	_drain_requests(tm)
	tm.free()


func test_fifo_order_drains_cleanly(t) -> void:
	_tm_script_exists(t)
	var tm := TransitionManager.new()
	for p in PATHS:
		tm.preload_scene(p)
	_drain_requests(tm)
	t.assert_true(tm._queue.is_empty(), "queue drains after 5 requests")
	t.assert_eq(tm.in_flight_count(), 0, "no requests left active after drain")
	# FIFO: every path finished loading, taken back in request order.
	for p in PATHS:
		t.assert_true(tm.is_loaded(p), "%s finished loading" % p)
		var scene: PackedScene = tm.take_loaded(p)
		t.assert_true(scene != null, "take_loaded returned the PackedScene for %s" % p)
	# Consumed: a second take returns null (not a duplicate load).
	t.assert_true(tm.take_loaded(PATHS[0]) == null, "take_loaded consumes the entry")
	tm.free()


func test_double_trigger_ignored_while_transitioning(t) -> void:
	_tm_script_exists(t)
	var tree := Engine.get_main_loop() as SceneTree
	t.assert_true(tree != null, "main loop is a SceneTree")
	var tm := TransitionManager.new()
	tree.root.add_child(tm)
	tm.fade_to_area({"target_scene": "res://game/scenes/town.tscn"})
	t.assert_true(tm.is_transitioning, "first trigger sets is_transitioning")
	t.assert_eq(tm._transition_count, 1, "first trigger accepted exactly once")
	tm.fade_to_area({"target_scene": "res://game/scenes/pond.tscn"})
	t.assert_eq(tm._transition_count, 1, "second trigger ignored while is_transitioning")
	t.assert_true(tm.is_transitioning, "still transitioning after the ignored second trigger")
	# Free the node so the runner exits without leaked CanvasLayer RIDs. The
	# fade is signal-driven (no coroutine), so freeing the owner simply drops
	# the pending tween/overlay connections.
	tm.free()


func test_take_loaded_null_when_not_loaded(t) -> void:
	_tm_script_exists(t)
	var tm := TransitionManager.new()
	var path := PATHS[0]
	tm.preload_scene(path)
	t.assert_true(not tm.is_loaded(path), "is_loaded is false right after the request")
	# The request is only in flight; _loaded stays empty until _poll_loads()
	# sees THREAD_LOAD_LOADED, so take_loaded must return null without blocking.
	t.assert_true(tm.take_loaded(path) == null, "take_loaded returns null before THREAD_LOAD_LOADED (no early get)")
	t.assert_true(tm.take_loaded("res://game/scenes/never_requested_scene.tscn") == null,
			"take_loaded returns null for a path never requested")
	# Let the in-flight request finish before exit (no dangling thread/resource).
	_drain_requests(tm)
	tm.free()