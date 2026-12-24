extends RefCounted
# Tests for the walk-off 3-state edge guard wired into game/scripts/area_base.gd
# (docs/design/2026-12-21 seamless edge research). The guard rides a lazily
# attached TransitionManager (never an autoload); these tests drive the pure
# _edge_guard_step()/static helpers by hand, so they never touch the tree.
#
# Pinned behaviour:
#   - a fresh AreaBase starts DISARMED_ON_SPAWN;
#   - it stays disarmed while the angler is inside an exit box or within the
#     1.5 m buffer (EDGE_BUFFER_M);
#   - it arms (ARMED) once outside every box + buffer;
#   - closed exits (open == false) never trigger (Pillar 5);
#   - brushing motion (direction dot outward_dir <= 0.2) never triggers;
#   - outward motion (dot > 0.2) inside an open box triggers exactly once and
#     flips to TRANSITIONING (never double-fires).

# One open exit box (a trimmed-down town exit_E) + one closed exit.
const OPEN_EXIT: Dictionary = {
	"id": "exit_E",
	"min_x": 57.0, "max_x": 59.5, "min_z": -4.05, "max_z": -1.55,
	"outward_dir": [1.0, 0.0],
	"target_scene": "res://game/scenes/circumference_pond.tscn",
	"target_spawn": [8.5, 0.3, 3.0],
	"open": true,
}
const CLOSED_EXIT: Dictionary = {
	"id": "exit_N",
	"min_x": -1.25, "max_x": 1.25, "min_z": -51.25, "max_z": -48.75,
	"outward_dir": [0.0, -1.0],
	"target_scene": "res://game/scenes/terraced_pool.tscn",
	"target_spawn": [0.0, 0.55, 2.5],
	"open": false,
}
# Inside the open box; well clear of both boxes (> 1.5 m from every box).
const INSIDE_BOX: Vector2 = Vector2(58.0, -3.0)
const OUTSIDE_CLEAR: Vector2 = Vector2(40.0, -3.0)


func _fresh_area(exits: Array) -> AreaBase:
	var typed: Array[Dictionary] = []
	for e in exits:
		typed.append(e)
	var area := AreaBase.new()
	area._exits = typed
	return area


func test_starts_disarmed_on_spawn(t) -> void:
	var area := _fresh_area([OPEN_EXIT])
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.DISARMED_ON_SPAWN,
		"a fresh area guard starts DISARMED_ON_SPAWN")
	# Even standing inside an exit box on the very first step it must not fire
	# while disarmed (the step only arms; triggers need ARMED).
	var trig := area._edge_guard_step(INSIDE_BOX, Vector2(3.0, 0.0))
	t.assert_true(trig.is_empty(), "a DISARMED guard never triggers, even inside a box")
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.DISARMED_ON_SPAWN,
		"the first inside-box step does not arm or trigger")
	area.free()


func test_stays_disarmed_inside_box_plus_buffer(t) -> void:
	var area := _fresh_area([OPEN_EXIT])
	# Inside the box: still disarmed.
	area._edge_guard_step(INSIDE_BOX, Vector2(3.0, 0.0))
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.DISARMED_ON_SPAWN,
		"inside an exit box the guard stays DISARMED_ON_SPAWN")
	# 0.5 m outside the box (within the 1.5 m buffer): still disarmed.
	area._edge_guard_step(Vector2(60.0, -3.0), Vector2(3.0, 0.0))
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.DISARMED_ON_SPAWN,
		"within EDGE_BUFFER_M (1.5 m) of a box the guard stays disarmed")
	t.assert_true(AreaBase.exit_box_dist(60.0, -3.0, OPEN_EXIT) <= AreaBase.EDGE_BUFFER_M,
		"the probe point really sits inside the buffer")
	area.free()


func test_arms_once_outside_every_box_plus_buffer(t) -> void:
	var area := _fresh_area([OPEN_EXIT, CLOSED_EXIT])
	# Far outside every box (both open and closed count for the buffer rule).
	area._edge_guard_step(OUTSIDE_CLEAR, Vector2.ZERO)
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.ARMED,
		"outside every box + buffer the guard arms (ARMED)")
	# Armed from a clear spot even while standing next to a CLOSED box: closed
	# boxes count for arming, so this point (0.5 m from exit_N) stays disarmed.
	var area2 := _fresh_area([CLOSED_EXIT])
	area2._edge_guard_step(Vector2(0.0, -48.0), Vector2.ZERO) # inside closed box
	t.assert_eq(area2._edge_guard_state, AreaBase.EdgeGuardState.DISARMED_ON_SPAWN,
		"standing inside a closed box the guard stays disarmed")
	area.free()
	area2.free()


func test_ignores_closed_exits(t) -> void:
	var area := _fresh_area([CLOSED_EXIT])
	area._edge_guard_step(OUTSIDE_CLEAR, Vector2.ZERO) # arm (far from the box)
	# Re-place the angler inside the CLOSED box moving outward: no trigger.
	var trig := area._edge_guard_step(Vector2(0.0, -50.0), Vector2(0.0, -3.0))
	t.assert_true(trig.is_empty(), "a closed exit (open == false) never triggers (Pillar 5)")
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.ARMED,
		"the closed-exit step leaves the guard ARMED, not TRANSITIONING")
	area.free()


func test_ignores_brushing_motion(t) -> void:
	var area := _fresh_area([OPEN_EXIT])
	area._edge_guard_step(OUTSIDE_CLEAR, Vector2.ZERO) # arm
	# Parallel to the box edge (perpendicular to outward_dir): dot == 0.
	var trig := area._edge_guard_step(INSIDE_BOX, Vector2(0.0, 3.0))
	t.assert_true(trig.is_empty(), "perpendicular (dot == 0) brushing motion never triggers")
	# Mostly parallel with a slight outward lean (normalized dot <= 0.2).
	trig = area._edge_guard_step(INSIDE_BOX, Vector2(0.1, 3.0))
	t.assert_true(trig.is_empty(), "dot %.3f <= 0.2 brushing motion never triggers"
		% Vector2(0.1, 3.0).normalized().dot(Vector2(1.0, 0.0)))
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.ARMED,
		"brushing motion leaves the guard ARMED")
	area.free()


func test_triggers_on_outward_motion(t) -> void:
	var area := _fresh_area([OPEN_EXIT])
	area._edge_guard_step(OUTSIDE_CLEAR, Vector2.ZERO) # arm
	# Inside the open box moving outward (dot == 1.0 > 0.2): triggers.
	var trig := area._edge_guard_step(INSIDE_BOX, Vector2(3.0, 0.0))
	t.assert_eq(str(trig.get("id", "")), "exit_E",
		"outward motion inside the open box triggers that exit")
	t.assert_eq(str(trig.get("target_scene", "")), "res://game/scenes/circumference_pond.tscn",
		"the trigger carries the exit's target_scene")
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.TRANSITIONING,
		"a fired trigger flips the guard to TRANSITIONING")
	# Just over the threshold still fires; a dot of exactly 0.2 does not.
	t.assert_true(AreaBase.is_outward_motion(Vector2(1.0, 2.0), Vector2(1.0, 0.0)),
		"normalized dot ~0.447 counts as outward motion")
	t.assert_true(not AreaBase.is_outward_motion(Vector2(0.2, 1.0), Vector2(1.0, 0.0)),
		"normalized dot 0.196 <= 0.2 does not count as outward motion")
	t.assert_true(not AreaBase.is_outward_motion(Vector2.ZERO, Vector2(1.0, 0.0)),
		"zero motion is never outward")
	area.free()


func test_never_double_fires(t) -> void:
	var area := _fresh_area([OPEN_EXIT])
	area._edge_guard_step(OUTSIDE_CLEAR, Vector2.ZERO) # arm
	var trig := area._edge_guard_step(INSIDE_BOX, Vector2(3.0, 0.0))
	t.assert_true(not trig.is_empty(), "the first outward step triggers")
	# Same spot, same motion again: the guard is TRANSITIONING and must return
	# {} forever (the TransitionManager's is_transitioning guard is the second
	# layer; this pins the first).
	for i in 5:
		var again := area._edge_guard_step(INSIDE_BOX, Vector2(3.0, 0.0))
		t.assert_true(again.is_empty(), "step %d after the trigger returns no exit" % i)
		t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.TRANSITIONING,
			"the guard stays TRANSITIONING after a trigger (never double-fires)")
	# A helper-level double check: the static trigger finder keeps finding the
	# exit, but only the state machine stops the second fade.
	t.assert_true(not AreaBase.first_edge_trigger_exit(INSIDE_BOX, Vector2(3.0, 0.0), [OPEN_EXIT]).is_empty(),
		"first_edge_trigger_exit itself is stateless (the state machine owns double-fire)")
	area.free()


## Sub-boundary exit: outward_dir.x is one float32 ulp below 0.2, so a purely
## +x velocity dots strictly under the threshold (strict > must fail).
const EXACT_DOT_EXIT: Dictionary = {
	"id": "exact_dot_exit",
	"min_x": 57.0, "max_x": 59.5, "min_z": -4.05, "max_z": -1.55,
	"outward_dir": [0.19999999, 1.0],
	"target_scene": "res://tests/hello.tscn",
	"target_spawn": [1.0, 2.0, 3.0],
	"open": true,
}


func test_pins_exact_dot_boundary(t) -> void:
	# Vector2 components are float32: a "0.2" outward_dir component lands on
	# float32(0.2) = 0.20000000298, one ulp above the double 0.2 threshold, so
	# the engine's strict-`>` boundary pins there. Probe with a pure +x velocity
	# (normalized exactly (1, 0)) so the dot is exactly the od.x component.
	t.assert_near(Vector2(1.0, 0.0).normalized().dot(Vector2(0.2, 1.0)), 0.2, 0.0000001,
		"the probe really dots to 0.2 (engine precision)")
	# One float32 ulp BELOW the boundary: does not count as outward motion.
	t.assert_true(not AreaBase.is_outward_motion(Vector2(1.0, 0.0), Vector2(0.19999999, 1.0)),
		"dot just below 0.2 does not count as outward motion (strict >)")
	# Exactly the float32 representation of 0.2: float32 storage puts the
	# literal 0.2 one ulp above the double threshold, so this side triggers.
	# Pinned so a future change to the comparison (e.g. an epsilon) has to
	# update this test.
	t.assert_true(AreaBase.is_outward_motion(Vector2(1.0, 0.0), Vector2(0.2, 1.0)),
		"the float32(0.2) boundary probe sits one ulp above the double 0.2 threshold")
	# Step level: a sub-boundary dot inside the box never triggers.
	var area := _fresh_area([EXACT_DOT_EXIT])
	area._edge_guard_step(OUTSIDE_CLEAR, Vector2.ZERO) # arm
	var trig := area._edge_guard_step(INSIDE_BOX, Vector2(1.0, 0.0))
	t.assert_true(trig.is_empty(), "sub-boundary dot inside the box never triggers")
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.ARMED,
		"the sub-boundary step leaves the guard ARMED")
	area.free()

# Wiring fixture: the same box as OPEN_EXIT but targeting the tiny test scene
# (a real area scene swap must never run during tests) with an explicit
# arrival spawn, to pin the pending_spawn hand-off and the fade wiring.
const WIRE_EXIT: Dictionary = {
	"id": "wire_exit",
	"min_x": 57.0, "max_x": 59.5, "min_z": -4.05, "max_z": -1.55,
	"outward_dir": [1.0, 0.0],
	"target_scene": "res://tests/hello.tscn",
	"target_spawn": [1.0, 2.0, 3.0],
	"open": true,
}


func _typed_exits(exits: Array) -> Array[Dictionary]:
	var typed: Array[Dictionary] = []
	for e in exits:
		typed.append(e)
	return typed


## Drain every pending/queued preload request by hand (same helper contract
## as test_transition_manager.gd) so no threaded request outlives the runner.
func _drain_tm_requests(tm: TransitionManager) -> void:
	var iterations := 0
	while (not tm._queue.is_empty() or tm.in_flight_count() > 0) and iterations < 5000:
		tm._poll_loads()
		if tm.in_flight_count() > 0:
			OS.delay_msec(1)
		iterations += 1


func test_wiring_update_edge_guard_fades_once_and_sets_pending_spawn(t) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	t.assert_true(tree != null, "main loop is a SceneTree")
	var area := AreaBase.new()
	tree.root.add_child(area) # runs _ready (builds the default area + spawns the angler)
	area._exits = _typed_exits([WIRE_EXIT])
	# Arm the guard and park the angler clear of the box: no fade yet.
	area._edge_guard_state = AreaBase.EdgeGuardState.ARMED
	area._angler.global_position = Vector3(OUTSIDE_CLEAR.x, 0.0, OUTSIDE_CLEAR.y)
	area._update_edge_guard()
	var tm := tree.root.get_node_or_null("TransitionManager") as TransitionManager
	t.assert_true(tm != null, "ensure_instance attached the TransitionManager lazily")
	t.assert_true(not tm.is_transitioning, "a clear, motionless angler does not fade")
	t.assert_eq(tm._transition_count, 0, "no fade accepted before the walk-off")
	# Walk off the open box outward: the fade fires once, pending_spawn carries
	# the exit's arrival point, is_traveling is held for the whole fade.
	area._angler.global_position = Vector3(INSIDE_BOX.x, 0.0, INSIDE_BOX.y)
	area._angler.is_moving = true
	area._angler.facing = Vector2(1.0, 0.0)
	area._update_edge_guard()
	t.assert_true(tm.is_transitioning, "the walk-off trigger starts the TransitionManager fade")
	t.assert_eq(tm._transition_count, 1, "the fade is accepted exactly once")
	t.assert_eq(Game.pending_spawn, Vector3(1.0, 2.0, 3.0),
		"the exit's target_spawn becomes Game.pending_spawn before the fade")
	t.assert_true(Game.is_traveling, "is_traveling is held for the whole TM fade")
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.TRANSITIONING,
		"the guard flipped to TRANSITIONING on the trigger frame")
	# A second walk-off frame while the fade owns the screen: ignored, not
	# double-fired (is_traveling + the TM's is_transitioning both block it).
	area._update_edge_guard()
	t.assert_eq(tm._transition_count, 1, "a second walk-off frame cannot double-fire")
	# Reset the globals the travel path touched so later tests never inherit a
	# stale pending_spawn / is_traveling, then free the test nodes.
	Game.pending_spawn = null
	Game.is_traveling = false
	area.free()
	tm.free()


func test_wiring_preloads_open_exits_within_8m(t) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	t.assert_true(tree != null, "main loop is a SceneTree")
	var area := AreaBase.new()
	tree.root.add_child(area)
	area._exits = _typed_exits([WIRE_EXIT])
	# Even a DISARMED (spawn-frame) guard preloads: park the angler inside the
	# open box (distance 0 <= 8 m) and tick the guard once.
	area._angler.global_position = Vector3(INSIDE_BOX.x, 0.0, INSIDE_BOX.y)
	area._update_edge_guard()
	var tm := tree.root.get_node_or_null("TransitionManager") as TransitionManager
	t.assert_true(tm != null, "the guard attached the TransitionManager")
	t.assert_true(tm._in_flight.has("res://tests/hello.tscn") or tm._queue.has("res://tests/hello.tscn"),
		"the open exit within 8 m is preloaded (in flight or queued)")
	t.assert_true(not tm.is_transitioning, "preloading never starts a fade")
	_drain_tm_requests(tm)
	area.free()
	tm.free()


## A walk-off frame parked on the open box with clear outward motion, used by
## the clobber tests below (the guard must stay out of a travel's way).
func _park_on_box(area: AreaBase) -> void:
	area._edge_guard_state = AreaBase.EdgeGuardState.ARMED
	area._angler.global_position = Vector3(INSIDE_BOX.x, 0.0, INSIDE_BOX.y)
	area._angler.is_moving = true
	area._angler.facing = Vector2(1.0, 0.0)


func test_guard_skips_while_traveling(t) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	t.assert_true(tree != null, "main loop is a SceneTree")
	var area := AreaBase.new()
	tree.root.add_child(area)
	area._exits = _typed_exits([WIRE_EXIT])
	_park_on_box(area)
	var sentinel := Vector3(9.0, 9.0, 9.0)
	Game.is_traveling = true
	Game.pending_spawn = sentinel
	area._update_edge_guard()
	t.assert_eq(Game.pending_spawn, sentinel,
		"is_traveling: the guard never clobbers Game.pending_spawn")
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.ARMED,
		"is_traveling: the guard neither arms nor flips to TRANSITIONING")
	Game.is_traveling = false
	Game.pending_spawn = null
	var tm := tree.root.get_node_or_null("TransitionManager") as TransitionManager
	t.assert_true(tm != null and not tm.is_transitioning, "no fade started during the travel")
	if tm != null:
		_drain_tm_requests(tm)
		tm.free()
	area.free()


func test_guard_skips_while_tm_transitioning(t) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	t.assert_true(tree != null, "main loop is a SceneTree")
	var area := AreaBase.new()
	tree.root.add_child(area)
	area._exits = _typed_exits([WIRE_EXIT])
	_park_on_box(area)
	var tm := TransitionManager.ensure_instance(tree)
	tm.is_transitioning = true # pretend the TM fade owns the screen
	var sentinel := Vector3(9.0, 9.0, 9.0)
	Game.pending_spawn = sentinel
	area._update_edge_guard()
	t.assert_eq(Game.pending_spawn, sentinel,
		"TM mid-fade: the guard never clobbers Game.pending_spawn")
	t.assert_eq(area._edge_guard_state, AreaBase.EdgeGuardState.ARMED,
		"TM mid-fade: the guard neither arms nor flips to TRANSITIONING")
	t.assert_eq(tm._transition_count, 0, "TM mid-fade: no second fade accepted")
	Game.pending_spawn = null
	tm.is_transitioning = false
	_drain_tm_requests(tm)
	area.free()
	tm.free()


func test_wiring_signpost_pending_spawn_survives_travel_to_seamless(t) -> void:
	# The E-at-signpost hand-off: travel_to_seamless() must leave
	# Game.pending_spawn alone (the destination _spawn_angler consumes it),
	# even before the guard's first _process tick (ensure_instance attaches the
	# TM itself). The fade is freed mid-fade so no scene swap ever runs.
	var tree := Engine.get_main_loop() as SceneTree
	t.assert_true(tree != null, "main loop is a SceneTree")
	var area := AreaBase.new()
	tree.root.add_child(area)
	area._exits = _typed_exits([WIRE_EXIT])
	var sentinel := Vector3(1.0, 2.0, 3.0)
	Game.pending_spawn = sentinel
	Game.is_traveling = false
	Game.travel_to_seamless("res://tests/hello.tscn")
	t.assert_eq(Game.pending_spawn, sentinel,
		"travel_to_seamless preserves the signpost's pending_spawn")
	t.assert_true(Game.is_traveling, "is_traveling is held for the whole TM fade")
	Game.is_traveling = false
	Game.pending_spawn = null
	var tm := tree.root.get_node_or_null("TransitionManager") as TransitionManager
	t.assert_true(tm != null, "travel_to_seamless ensure_instance attached the TransitionManager")
	if tm != null:
		_drain_tm_requests(tm)
		tm.free()
	area.free()
