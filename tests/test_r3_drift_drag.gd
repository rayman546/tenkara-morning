extends RefCounted

# R3: current advection + rod-tip-height line drag with a sweet-spot band
# (docs/archive/FISHING-REWORK.md). Inside [drag_tip_band_low, drag_tip_band_high] the
# drift is a clean dead drift; below the band the tip drags the line
# ("low" cause, drag builds fast); above the band the tip skates the line
# ("high" cause, drag builds slower). drift.drag_cause reports which side
# of the band the tip is on ("").
# Every test drives the real Fishing code path: Game.load_area("stream2"),
# Fishing.reset(), cast_to(), set_rod_tip_height(), advance_time(), trigger_rise().
# The new API (set_rod_tip_height, drift.drag_amount, drift.drag_tension,
# drift.drag_cause, the band tuning keys) is checked before use so tests
# FAIL cleanly while the feature is missing.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _begin(t, g: Node, f: Node) -> bool:
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return false
	g.load_area("stream2")
	f.reset()
	f.set_seed(4)
	# The new drag/rod-tip API must exist for the deterministic R3 behaviour.
	var ok := true
	if not f.has_method("set_rod_tip_height"):
		t.assert_true(false, "Fishing.set_rod_tip_height(height) must exist")
		ok = false
	var d: RefCounted = f.drift
	for prop in ["drag_amount", "drag_tension", "drag_cause"]:
		if not (prop in d):
			t.assert_true(false, "FishingDrift.%s must exist" % prop)
			ok = false
	return ok


func _end(f: Node) -> void:
	f.natural_bites_enabled = true
	f.reset()


func test_rodtip_tuning_keys(t) -> void:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var tune: Dictionary = g.tuning
	t.assert_true("drag_tip_band_low" in tune, "tuning needs drag_tip_band_low")
	t.assert_true("drag_tip_band_high" in tune, "tuning needs drag_tip_band_high")
	t.assert_true("drag_tip_high_rate" in tune, "tuning needs drag_tip_high_rate")
	t.assert_true("rod_tip_mouse_per_px" in tune, "tuning needs rod_tip_mouse_per_px")
	t.assert_true("rod_tip_key_rate" in tune, "tuning needs rod_tip_key_rate")
	t.assert_true(not ("drag_tip_clean_base" in tune), "tuning must not keep drag_tip_clean_base")
	if not ("drag_tip_band_low" in tune):
		return
	t.assert_near(float(tune.get("drag_tip_band_low", -1.0)), 0.55, 0.0001, "drag_tip_band_low")
	t.assert_near(float(tune.get("drag_tip_band_high", -1.0)), 0.85, 0.0001, "drag_tip_band_high")
	t.assert_near(float(tune.get("drag_tip_high_rate", -1.0)), 0.5, 0.0001, "drag_tip_high_rate")
	t.assert_near(float(tune.get("rod_tip_mouse_per_px", -1.0)), 0.001, 0.000001, "rod_tip_mouse_per_px")
	t.assert_near(float(tune.get("rod_tip_key_rate", -1.0)), 0.5, 0.0001, "rod_tip_key_rate")


func test_fly_advected_by_sample_current(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	f.natural_bites_enabled = false
	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	f.advance_time(0.4)
	t.assert_eq(f.get_state(), "DRIFTING", "fly drifts after cast lands")
	# The 0.4 s above only covers the CASTING -> DRIFTING transition (0.35 s cast
	# timer), so step the drift a little after entering DRIFTING before recording
	# the reference position.
	for _i in range(2):
		f.advance_time(0.2)
	var p0: Vector3 = f.drift.fly_pos
	f.set_rod_tip_height(0.70)
	for _i in range(10):
		f.advance_time(0.2)
	t.assert_true(f.drift.fly_pos.x > p0.x + 0.3, "fly advected downstream in x: %s -> %s" % [str(p0.x), str(f.drift.fly_pos.x)])
	# riffle_tongue flows straight downstream: flow_dir (1, 0), so z holds.
	t.assert_near(f.drift.fly_pos.z, p0.z, 0.05, "fly holds z along the straight riffle flow: %s -> %s" % [str(p0.z), str(f.drift.fly_pos.z)])
	_end(f)


func test_sweet_spot_clean_dead_drift(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	f.natural_bites_enabled = false
	# riffle_tongue lane position.
	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	f.set_rod_tip_height(0.70) # middle of the sweet-spot band
	for _i in range(15):
		f.advance_time(0.2) # 3.0 s
	t.assert_true(float(f.drift.drag_amount) < 0.15, "sweet-spot tip keeps drag_amount low, got %s" % str(f.drift.drag_amount))
	t.assert_true(float(f.drift.drag_tension) < 0.15, "sweet-spot tip keeps drag_tension low, got %s" % str(f.drift.drag_tension))
	t.assert_true(not bool(f.drift.drag_refused), "sweet-spot tip never refuses a rise")
	t.assert_eq(str(f.drift.drag_cause), "", "sweet-spot tip has no drag cause")
	f.trigger_rise("fish_iwana_t1", true)
	t.assert_eq(f.get_state(), "RISING", "sweet-spot tip: iwana takes the fly")
	_end(f)


func test_low_tip_scales_with_distance_and_refuses(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	f.natural_bites_enabled = false
	# 1.2 s at a tip slightly below the band (0.45 < 0.55) vs a very low tip (0.10).
	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	f.set_rod_tip_height(0.45)
	for _i in range(6):
		f.advance_time(0.2) # 1.2 s
	var cause_mild: String = str(f.drift.drag_cause)
	var drag_mild: float = float(f.drift.drag_amount)
	t.assert_eq(cause_mild, "low", "tip 0.45 (below band) reports low drag cause")

	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	f.set_rod_tip_height(0.10)
	for _i in range(6):
		f.advance_time(0.2) # 1.2 s
	var cause_low: String = str(f.drift.drag_cause)
	var drag_low: float = float(f.drift.drag_amount)
	t.assert_eq(cause_low, "low", "tip 0.10 (very low) reports low drag cause")
	t.assert_true(drag_low > drag_mild + 0.10, "drag scales with distance below the band: 0.10 -> %s vs 0.45 -> %s" % [str(drag_low), str(drag_mild)])

	# Continue the 0.10 tip drift until it refuses the fly.
	for _i in range(9):
		f.advance_time(0.2) # 1.2 + 1.8 = 3.0 s total
	t.assert_true(float(f.drift.drag_amount) >= 0.45, "low tip builds drag_amount >= 0.45, got %s" % str(f.drift.drag_amount))
	t.assert_true(float(f.drift.drag_amount) <= 1.0, "drag_amount stays within the 1.0 cap at 3.0 s, got %s" % str(f.drift.drag_amount))
	t.assert_true(bool(f.drift.drag_refused), "low tip in riffle_tongue refuses the fly")
	f.trigger_rise("fish_iwana_t1", true)
	t.assert_eq(f.get_state(), "DRIFTING", "refused drift stays DRIFTING (no rise)")
	_end(f)


func test_high_tip_skates_with_high_cause(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	f.natural_bites_enabled = false
	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	f.set_rod_tip_height(0.98) # above the band
	for _i in range(15):
		f.advance_time(0.2) # 3.0 s
	t.assert_true(float(f.drift.drag_amount) > 0.15, "high tip still drags the line, got %s" % str(f.drift.drag_amount))
	t.assert_eq(str(f.drift.drag_cause), "high", "tip 0.98 (above band) reports high drag cause")

	# High-side drag builds slower than equally far below the band: run the
	# 0.98 tip, then the 0.42 tip, each from a fresh cast, for 1.5 s each.
	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	f.set_rod_tip_height(0.98)
	for _i in range(7):
		f.advance_time(0.2) # 1.4 s + 0.1 s cast slack = 1.5 s
	f.advance_time(0.1)
	var drag_high: float = float(f.drift.drag_amount)

	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	f.set_rod_tip_height(0.42)
	for _i in range(7):
		f.advance_time(0.2)
	f.advance_time(0.1) # 1.5 s
	var drag_below: float = float(f.drift.drag_amount)
	t.assert_true(drag_high < drag_below, "high side builds drag slower than equally far below the band: %s vs %s" % [str(drag_high), str(drag_below)])

	# Keep skating at 0.98 until the drift is finally refused.
	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	f.set_rod_tip_height(0.98)
	var refused := false
	for _i in range(60):
		f.advance_time(0.2)
		if bool(f.drift.drag_refused):
			refused = true
			break
	t.assert_true(refused, "high tip eventually refuses the fly once drag builds")
	t.assert_eq(str(f.drift.drag_cause), "high", "the refusal came from the high side of the band")
	f.trigger_rise("fish_iwana_t1", true)
	t.assert_eq(f.get_state(), "DRIFTING", "refused high-tip drift stays DRIFTING (no rise)")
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
	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	t.assert_true(float(f.drift.drag_amount) < 0.05, "3.0 m line starts from ~0 drag, got %s" % str(f.drift.drag_amount))
	f.set_rod_tip_height(0.45) # below the band
	for _i in range(4):
		f.advance_time(0.2) # 4 x 0.2 = 0.8 s: sample before drag saturates at 1.0
	var drag_short: float = float(f.drift.drag_amount)

	g.active_loadout.line_id = "line_level_45" # 4.5 m
	g.sync_loadout_modifiers()
	f.reset()
	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	t.assert_true(float(f.drift.drag_amount) < 0.05, "4.5 m line starts from ~0 drag, got %s" % str(f.drift.drag_amount))
	f.set_rod_tip_height(0.45)
	for _i in range(4):
		f.advance_time(0.2) # 4 x 0.2 = 0.8 s: sample before drag saturates at 1.0
	var drag_long: float = float(f.drift.drag_amount)

	t.assert_true(drag_short < 1.0, "3.0 m line has not saturated at 0.8 s, got %s" % str(drag_short))
	t.assert_true(drag_long <= 1.0, "4.5 m line drag_amount stays within the 1.0 cap, got %s" % str(drag_long))
	t.assert_true(drag_long > drag_short + 0.05, "4.5 m line drags sooner than 3.0 m: %s vs %s" % [str(drag_long), str(drag_short)])

	g.active_loadout.line_id = "line_level_t1"
	g.sync_loadout_modifiers()
	_end(f)


func test_returning_to_band_clears_drag_and_cause(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	f.natural_bites_enabled = false
	f.cast_to(Vector3(-3.4, 0.275, -1.0))
	f.set_rod_tip_height(0.10)
	for _i in range(12):
		f.advance_time(0.2)
	f.advance_time(0.1) # 12 x 0.2 + 0.1 = 2.5 s: drag must actually build
	t.assert_true(float(f.drift.drag_amount) >= 0.45, "low tip builds drag_amount >= 0.45 before returning to the band, got %s" % str(f.drift.drag_amount))
	f.set_rod_tip_height(0.70) # back into the sweet-spot band
	for _i in range(12):
		f.advance_time(0.2)
	f.advance_time(0.1) # 2.5 s after returning
	t.assert_true(float(f.drift.drag_amount) < 0.15, "returning to the band clears drag_amount, got %s" % str(f.drift.drag_amount))
	t.assert_true(not bool(f.drift.drag_refused), "returning to the band clears the refusal")
	t.assert_eq(str(f.drift.drag_cause), "", "returning to the band clears the drag cause")
	_end(f)
