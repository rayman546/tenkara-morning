extends RefCounted
# Smooth-transition checks (playtest: the Heron Reach -> Circumference Pond
# walk-off was choppy). Probes, not assumptions:
#   1) a walk-off exit must carry its outward_dir as the arrival facing, so the
#      first visible frame has the angler facing AWAY from the exit he walked
#      out of (/AreaBase.spawn_pending_from_exit);
#   2) the TransitionManager fade-in must not lift while the swapped-to area
#      still reports transition_ready == false (the 145 ms first frame and the
#      295 ms _ready of the destination used to land inside the fade-in);
#   3) the readiness hold has a safety cap: a scene that never reports ready
#      still lifts the fade (no permanent black screen);
#   4) _on_idle_frame() actually waits: blocked polls extend the hold counter
#      and never start the fade-in, the cap expires the hold, and the spawned
#      angler really receives the walk-off arrival facing.
#
# Pinned API:
#   AreaBase.arrival_facing_from_exit(exit: Dictionary) -> Vector2
#       the exit's outward_dir (the direction walked, i.e. away from the exit
#       just left), (0, 1) when the exit carries no well-formed outward_dir
#   AreaBase.transition_ready: bool (false until the area's first _process)
#   TransitionManager.fade_in_blocked() -> bool (true while the current scene
#   is the pre-swap scene or an area that has not reported ready yet, capped
#   by MAX_READY_WAIT_FRAMES)

const TM_PATH := "res://game/scripts/world/transition_manager.gd"
const AB_PATH := "res://game/scripts/area_base.gd"


class FakeNotReadyArea extends Node3D:
	var transition_ready: bool = false


class FakeReadyArea extends Node3D:
	var transition_ready: bool = true


func _tm_script_exists(t) -> void:
	t.assert_true(FileAccess.file_exists(TM_PATH), "%s must exist" % TM_PATH)
	t.assert_true(FileAccess.file_exists(AB_PATH), "%s must exist" % AB_PATH)


## The Heron Reach exit walks the angler WEST (outward_dir [-1, 0]); arriving in
## Circumference Pond he must keep facing west, not the (0, 1) spawn default
## that made him stare back at the exit he came through.
func test_walkoff_carry_outward_facing(t) -> void:
	_tm_script_exists(t)
	var exit := {
		"target_spawn": [8.8, 0.3, 3.0],
		"outward_dir": [-1.0, 0.0],
	}
	var facing: Vector2 = AreaBase.arrival_facing_from_exit(exit)
	t.assert_true(facing == Vector2(-1.0, 0.0),
		"arrival facing must be the exit outward_dir (away from the exit), got %s" % str(facing))


## An exit without a well-formed outward_dir still yields a usable payload:
## the spawn default facing (0, 1), never a zero vector (set_facing() ignores
## zero-length directions).
func test_spawn_pending_facing_falls_back_to_default(t) -> void:
	_tm_script_exists(t)
	var facing: Vector2 = AreaBase.arrival_facing_from_exit({"target_spawn": [1.0, 0.3, 2.0]})
	t.assert_true(facing.length_squared() > 0.0001 and facing == Vector2(0.0, 1.0),
		"missing outward_dir must fall back to the (0, 1) spawn default, got %s" % str(facing))


## The fade-in lifts only once the swapped-to area reports ready: a plain scene
## (no transition_ready) lifts at once, a not-ready area holds the black, a
## ready area lifts.
func test_fade_in_holds_until_area_ready(t) -> void:
	_tm_script_exists(t)
	var tree := Engine.get_main_loop() as SceneTree
	t.assert_true(tree != null, "main loop is a SceneTree")
	if tree == null:
		return
	var tm := TransitionManager.new()
	tree.root.add_child(tm)
	# set_current_scene() requires the scene's parent to be root, so each fake
	# joins the root first.
	var plain := Node3D.new()
	tree.root.add_child(plain)
	tree.current_scene = plain
	t.assert_true(not tm.fade_in_blocked(),
		"a scene without transition_ready lifts the fade immediately")
	# change_scene_to_file() is deferred: the polls right after the swap still
	# see the OLD scene (already transition_ready). The identity gate holds.
	tm._prev_scene = plain
	t.assert_true(tm.fade_in_blocked(),
		"the pre-swap scene must keep the black until the swap is visible")
	tm._prev_scene = null
	var not_ready := FakeNotReadyArea.new()
	tree.root.add_child(not_ready)
	tree.current_scene = not_ready
	t.assert_true(tm.fade_in_blocked(),
		"an area that has not run its first frame must hold the fade (black stays)")
	var ready := FakeReadyArea.new()
	tree.root.add_child(ready)
	tree.current_scene = ready
	t.assert_true(not tm.fade_in_blocked(),
		"a ready area lifts the fade")
	tree.current_scene = null
	plain.free()
	not_ready.free()
	ready.free()
	tm.free()


## Safety cap: however long the hold, a scene that never reports ready must not
## keep the screen black forever.
func test_fade_in_hold_has_safety_cap(t) -> void:
	_tm_script_exists(t)
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var tm := TransitionManager.new()
	tree.root.add_child(tm)
	var stuck := FakeNotReadyArea.new()
	tree.root.add_child(stuck)
	tree.current_scene = stuck
	tm._idle_waits = TransitionManager.MAX_READY_WAIT_FRAMES
	t.assert_true(not tm.fade_in_blocked(),
		"the readiness hold must time out after MAX_READY_WAIT_FRAMES")
	tree.current_scene = null
	stuck.free()
	tm.free()


## _on_idle_frame() must not merely test the predicate: each blocked poll has
## to extend the hold counter without starting the fade-in, and once the cap
## expires the hold resets and the fade-in starts.
func test_idle_frame_waits_until_ready_and_caps(t) -> void:
	_tm_script_exists(t)
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var tm := TransitionManager.new()
	tree.root.add_child(tm)
	var rect := ColorRect.new()
	tm.add_child(rect)
	tm._fade_rect = rect
	tm.is_transitioning = true
	var not_ready := FakeNotReadyArea.new()
	tree.root.add_child(not_ready)
	tree.current_scene = not_ready
	tm._on_idle_frame()
	t.assert_eq(tm._idle_waits, 1, "the first blocked poll holds and counts itself")
	t.assert_true(tm.is_transitioning, "no fade-in may start while the hold is active")
	tm._on_idle_frame()
	t.assert_eq(tm._idle_waits, 2, "every blocked poll extends the hold")
	# One poll left before the cap: it counts to the cap, the next one gives up.
	tm._idle_waits = TransitionManager.MAX_READY_WAIT_FRAMES - 1
	tm._on_idle_frame()
	t.assert_eq(tm._idle_waits, TransitionManager.MAX_READY_WAIT_FRAMES,
		"the hold counts up to the safety cap")
	tm._on_idle_frame()
	t.assert_eq(tm._idle_waits, 0, "once the cap expires the hold resets and fades in")
	tree.current_scene = null
	not_ready.free()
	rect.free()
	tm.free()


## The arrival facing must reach the spawned angler: _spawn_angler consumes
## AreaBase._pending_arrival_facing (armed on the walk-off trigger frame) and
## applies it, then clears it so a later travel cannot inherit a stale one.
func test_spawn_angler_gets_arrival_facing(t) -> void:
	_tm_script_exists(t)
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	AreaBase._pending_arrival_facing = Vector2(-1.0, 0.0)
	var area := AreaBase.new()
	tree.root.add_child(area) # _ready builds the area and spawns the angler
	t.assert_eq(area._angler.facing, Vector2(-1.0, 0.0),
		"the walk-off arrival facing must be applied to the spawned angler")
	t.assert_eq(AreaBase._pending_arrival_facing, Vector2.ZERO,
		"the arrival facing must be consumed and cleared by the spawn")
	AreaBase._pending_arrival_facing = Vector2.ZERO
	area.free()
