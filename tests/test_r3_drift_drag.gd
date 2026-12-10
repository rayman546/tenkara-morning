extends RefCounted

# R3: current advection + rod-tip-height line drag (FISHING-REWORK.md).
# Every test drives the real Fishing code path: Game.load_area("stream"),
# Fishing.reset(), cast_to(), set_rod_tip_height(), advance_time(), trigger_rise().
# The new API (set_rod_tip_height, drift.drag_amount, drift.drag_tension) is
# checked before use so tests FAIL cleanly while the feature is missing.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _begin(t, g: Node, f: Node) -> bool:
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return false
	g.load_area("stream")
	f.reset()
	f.set_seed(4)
	# The new drag/rod-tip API must exist for the deterministic R3 behaviour.
	var ok := true
	if not f.has_method("set_rod_tip_height"):
		t.assert_true(false, "Fishing.set_rod_tip_height(height) must exist")
		ok = false
	var d: RefCounted = f.drift
	for prop in ["drag_amount", "drag_tension"]:
		if not (prop in d):
			t.assert_true(false, "FishingDrift.%s must exist" % prop)
			ok = false
	return ok


func _end(f: Node) -> void:
	f.natural_bites_enabled = true
	f.reset()


func test_fly_advected_by_sample_current(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	f.natural_bites_enabled = false
	f.cast_to(Vector3(-4.8, -0.04, -2.0))
	f.advance_time(0.4)
	t.assert_eq(f.get_state(), "DRIFTING", "fly drifts after cast lands")
	# The 0.4 s above only covers the CASTING -> DRIFTING transition (0.35 s cast
	# timer), so step the drift a little after entering DRIFTING before recording
	# the reference position.
	for _i in range(2):
		f.advance_time(0.2)
	var p0: Vector3 = f.drift.fly_pos
	f.set_rod_tip_height(0.95)
	for _i in range(10):
		f.advance_time(0.2)
	t.assert_true(f.drift.fly_pos.x > p0.x + 0.3, "fly advected downstream in x: %s -> %s" % [str(p0.x), str(f.drift.fly_pos.x)])
	t.assert_true(f.drift.fly_pos.z > p0.z + 0.03, "fly advected along flow_dir z: %s -> %s" % [str(p0.z), str(f.drift.fly_pos.z)])
	_end(f)


func test_high_tip_clean_dead_drift(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	f.natural_bites_enabled = false
	f.cast_to(Vector3(-4.8, -0.04, -2.0))
	f.set_rod_tip_height(0.95)
	for _i in range(15):
		f.advance_time(0.2)
	t.assert_true(float(f.drift.drag_amount) < 0.15, "high tip keeps drag_amount low, got %s" % str(f.drift.drag_amount))
	t.assert_true(float(f.drift.drag_tension) < 0.15, "high tip keeps drag_tension low, got %s" % str(f.drift.drag_tension))
	t.assert_true(not bool(f.drift.drag_refused), "high tip never refuses a rise")
	f.trigger_rise("fish_iwana_t1", true)
	t.assert_eq(f.get_state(), "RISING", "high tip: iwana takes the fly")
	_end(f)


func test_low_tip_fast_seam_builds_drag_and_refuses(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	f.natural_bites_enabled = false
	f.cast_to(Vector3(-4.8, -0.04, -2.0))
	f.set_rod_tip_height(0.1)
	for _i in range(15):
		f.advance_time(0.2)
	t.assert_true(float(f.drift.drag_amount) >= 0.45, "low tip builds drag_amount >= 0.45, got %s" % str(f.drift.drag_amount))
	t.assert_true(float(f.drift.drag_tension) >= 0.4, "low tip builds drag_tension >= 0.4, got %s" % str(f.drift.drag_tension))
	t.assert_true(bool(f.drift.drag_refused), "low tip in fast seam refuses the fly")
	f.trigger_rise("fish_iwana_t1", true)
	t.assert_eq(f.get_state(), "DRIFTING", "refused drift stays DRIFTING (no rise)")
	_end(f)


func test_longer_line_drags_sooner(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	f.natural_bites_enabled = false
	# reset() does not clear drift, so each run must start from a ~0 drag
	# baseline; compare the drag each run BUILDS, not the raw totals.
	g.active_loadout.line_id = "line_level_t1" # 3.0 m
	g.sync_loadout_modifiers()
	f.reset()
	f.cast_to(Vector3(-4.8, -0.04, -2.0))
	t.assert_true(float(f.drift.drag_amount) < 0.05, "3.0 m line starts from ~0 drag, got %s" % str(f.drift.drag_amount))
	f.set_rod_tip_height(0.65)
	for _i in range(12):
		f.advance_time(0.2)
	f.advance_time(0.1) # 12 x 0.2 + 0.1 = 2.5 s per run
	var drag_short: float = float(f.drift.drag_amount)

	g.active_loadout.line_id = "line_level_45" # 4.5 m
	g.sync_loadout_modifiers()
	f.reset()
	f.cast_to(Vector3(-4.8, -0.04, -2.0))
	t.assert_true(float(f.drift.drag_amount) < 0.05, "4.5 m line starts from ~0 drag, got %s" % str(f.drift.drag_amount))
	f.set_rod_tip_height(0.65)
	for _i in range(12):
		f.advance_time(0.2)
	f.advance_time(0.1) # 12 x 0.2 + 0.1 = 2.5 s per run
	var drag_long: float = float(f.drift.drag_amount)

	t.assert_true(drag_long > drag_short + 0.05, "4.5 m line drags sooner than 3.0 m: %s vs %s" % [str(drag_long), str(drag_short)])

	g.active_loadout.line_id = "line_level_t1"
	g.sync_loadout_modifiers()
	_end(f)


func test_lifting_tip_clears_drag(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	f.natural_bites_enabled = false
	f.cast_to(Vector3(-4.8, -0.04, -2.0))
	f.set_rod_tip_height(0.1)
	for _i in range(12):
		f.advance_time(0.2)
	f.advance_time(0.1) # 12 x 0.2 + 0.1 = 2.5 s: drag must actually build
	t.assert_true(float(f.drift.drag_amount) >= 0.45, "low tip builds drag_amount >= 0.45 before lifting, got %s" % str(f.drift.drag_amount))
	t.assert_true(float(f.drift.drag_tension) >= 0.4, "low tip builds drag_tension >= 0.4 before lifting, got %s" % str(f.drift.drag_tension))
	f.set_rod_tip_height(1.0)
	for _i in range(12):
		f.advance_time(0.2)
	f.advance_time(0.1) # 12 x 0.2 + 0.1 = 2.5 s after lifting
	t.assert_true(float(f.drift.drag_amount) < 0.15, "lifting the tip clears drag_amount, got %s" % str(f.drift.drag_amount))
	t.assert_true(float(f.drift.drag_tension) < 0.15, "lifting the tip clears drag_tension, got %s" % str(f.drift.drag_tension))
	t.assert_true(not bool(f.drift.drag_refused), "lifting the tip clears the refusal")
	_end(f)
