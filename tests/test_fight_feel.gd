extends RefCounted

# Fish-feel rework (DESIGN.md "Fight", R5/queued): rod input must be 1:1 with
# no lag, the fish needs a real signed velocity + normalized pull, opposing the
# run must actually brake the fish, line_out must follow rod direction, and
# surges must multiply braking pressure. These are the RED tests: APIs
# (fish_velocity, get_fish_pull) do not exist yet, so everything is read with
# dynamic access (.get / .call / has_method) so the script loads and fails as
# FAIL assertions, never as a parse/SCRIPT ERROR.

const DT: float = 0.05
const STEPS_PER_S: int = 20  # DT * 20 == 1.0 s


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _new_fight() -> FishingFight:
	var f := FishingFight.new()
	f.start("fish_iwana_t1", 1, 2, {}, 0.8, 1)
	return f


func _force_steady(f: FishingFight) -> void:
	f.run_dir = 1
	f.run_timer = 999.0
	f.surge_cooldown = 999.0
	f.is_surging = false
	f.surge_timer = 0.0
	f.fish_x = 0.0
	f.line_out = 0.0
	f.outcome = ""
	# fish_velocity is a new (not-yet-implemented) API: reset it via dynamic
	# access so blocks never carry velocity over and it stays parse-safe.
	if f.get("fish_velocity") != null:
		f.set("fish_velocity", 0.0)
	if f.get("line_out_max") != null:
		f.set("line_out_max", 0.0)
	if f.get("max_tension") != null:
		f.set("max_tension", 0.0)
	if f.get("over_tension_time") != null:
		f.set("over_tension_time", 0.0)


func _step_s(f: FishingFight, seconds: float, rod: float) -> void:
	var n: int = int(round(seconds / DT))
	for _i in n:
		if f.step(DT, rod):
			pass


func _base_speed(f: FishingFight) -> float:
	var bs: Variant = f.get("_base_speed")
	if bs == null:
		return 1.1
	return float(bs)


func _nominal(f: FishingFight, tier: int) -> float:
	return _base_speed(f) * (0.85 + 0.20 * float(tier))


func _velocity(f: FishingFight, t) -> float:
	var v: Variant = f.get("fish_velocity")
	t.assert_true(v != null and v is float, "FishingFight.fish_velocity must exist as a float")
	if v == null:
		return NAN
	return float(v)


func _pull(f: FishingFight, t) -> float:
	t.assert_true(f.has_method("get_fish_pull"), "FishingFight.get_fish_pull() must exist")
	if not f.has_method("get_fish_pull"):
		return NAN
	var p: Variant = f.call("get_fish_pull")
	if p == null or not (p is float):
		t.assert_true(false, "get_fish_pull() must return a float")
		return NAN
	return float(p)


func test_rod_input_1to1_no_lag(t) -> void:
	var f := _new_fight()
	f.step(0.016, 0.7)
	t.assert_near(f.rod_angle, 0.7, 0.01, "rod input 0.7 must set rod_angle to 0.7 on the same step (no lag, no smoothing)")
	f.step(0.016, -0.5)
	t.assert_near(f.rod_angle, -0.5, 0.01, "next step -0.5 must set rod_angle to -0.5")
	f.step(0.016, 1.5)
	t.assert_near(f.rod_angle, 1.0, 0.0001, "rod input clamps at +1")
	f.step(0.016, -2.0)
	t.assert_near(f.rod_angle, -1.0, 0.0001, "rod input clamps at -1")


func test_rod_input_real_fishing_path(t) -> void:
	var g := _autoload("Game")
	var fl := _autoload("Fishing")
	t.assert_true(g != null and fl != null, "Game/Fishing autoload missing")
	if g == null or fl == null:
		return
	g.load_area("stream2")
	fl.set_seed(1)
	fl.reset()
	fl.cast_to(Vector3(0.0, -0.04, -2.7))
	fl.advance_time(0.4)
	fl.trigger_rise("fish_iwana_t1", true)
	t.assert_true(fl.strike(), "strike must hook the risen fish")
	t.assert_eq(fl.get_state(), "FIGHTING", "state must be FIGHTING after strike")
	fl.advance_time(0.05, 0.7)
	t.assert_near(fl.get_rod_angle(), 0.7, 0.01, "real Fishing path: rod 0.7 must show rod_angle 0.7 on the same advance_time step")
	fl.rod_angle_input = 0.0
	fl.reset()


func test_fish_velocity_and_pull_api(t) -> void:
	var f := _new_fight()
	_force_steady(f)
	_step_s(f, 1.5, 0.0)
	var v := _velocity(f, t)
	t.assert_true(is_finite(v), "fish_velocity must be finite while swimming")
	var p := _pull(f, t)
	if is_finite(v) and is_finite(p):
		var nominal := _nominal(f, 1)
		t.assert_near(p, v / nominal, 0.02, "get_fish_pull() == fish_velocity / nominal_no_surge_speed")
		t.assert_true(absf(p) <= 1.0 + 0.001, "get_fish_pull() must be clamped to [-1, 1]")
	# Signed direction: with run_dir = -1 the fish swims the other way, so the
	# velocity and pull must be negative (an unsigned magnitude would pass above).
	_force_steady(f)
	f.run_dir = -1
	_step_s(f, 1.5, 0.0)
	var v_neg := _velocity(f, t)
	var p_neg := _pull(f, t)
	t.assert_true(is_finite(v_neg) and v_neg < 0.0,
		"run_dir -1 must give negative fish_velocity (got %s)" % str(v_neg))
	t.assert_true(is_finite(p_neg) and p_neg < 0.0,
		"run_dir -1 must give negative get_fish_pull() (got %s)" % str(p_neg))


func test_fishing_get_fish_pull_delegates(t) -> void:
	var f := _autoload("Fishing")
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return
	f.set_seed(1)
	f.reset()
	t.assert_true(f.has_method("get_fish_pull"), "Fishing.get_fish_pull() must exist")
	if not f.has_method("get_fish_pull"):
		return
	t.assert_near(float(f.call("get_fish_pull")), 0.0, 0.001, "Fishing.get_fish_pull() must return 0.0 outside FIGHTING")
	# Inside a fight it must delegate to fight.get_fish_pull().
	var g := _autoload("Game")
	g.load_area("stream2")
	f.cast_to(Vector3(0.0, -0.04, -2.7))
	f.advance_time(0.4)
	f.trigger_rise("fish_iwana_t1", true)
	t.assert_true(f.strike(), "strike must hook the risen fish")
	_force_steady(f.fight)
	f.advance_time(0.05, 0.0)
	var inner: Variant = f.fight.get("fish_velocity")
	var outer: Variant = f.call("get_fish_pull")
	t.assert_true(f.fight.has_method("get_fish_pull"), "fight.get_fish_pull() must exist for delegation")
	if f.fight.has_method("get_fish_pull"):
		t.assert_near(float(f.call("get_fish_pull")), float(f.fight.call("get_fish_pull")), 0.001,
			"Fishing.get_fish_pull() must delegate to fight.get_fish_pull() during FIGHTING")
	if inner != null and outer != null and inner is float and outer is float:
		t.assert_true(float(outer) != 0.0, "delegated pull must be non-zero while the fish swims")
	f.rod_angle_input = 0.0
	f.reset()


func test_braking_ratios(t) -> void:
	var nominal_expected := 1.1 * 1.05  # tier 1, default base 1.1 -> 1.155 m/s
	# Centered rod: steady fish speed ~= 0.85 * nominal.
	var f := _new_fight()
	_force_steady(f)
	_step_s(f, 1.5, 0.0)
	var v_center := _velocity(f, t)
	var p_center := _pull(f, t)
	t.assert_near(v_center, 0.85 * nominal_expected, 0.10 * nominal_expected,
		"rod centered: fish_velocity ~= 0.85 * nominal")
	t.assert_near(p_center, 0.85, 0.1, "rod centered: get_fish_pull() ~= 0.85")
	# Full opposite rod: velocity ~= 0.35 * nominal, strictly slower than centered.
	_force_steady(f)
	_step_s(f, 1.5, -1.0)
	var v_opp := _velocity(f, t)
	var p_opp := _pull(f, t)
	t.assert_near(v_opp, 0.35 * nominal_expected, 0.10 * nominal_expected,
		"rod full opposite: fish_velocity ~= 0.35 * nominal (fish must actually brake)")
	t.assert_near(p_opp, 0.35, 0.1, "rod full opposite: get_fish_pull() ~= 0.35")
	if is_finite(v_center) and is_finite(v_opp):
		t.assert_true(absf(v_opp) < absf(v_center),
			"opposing rod must strictly reduce |fish_velocity| vs centered")
	# Full same-direction rod: velocity ~= 1.30 * nominal, pull clamped high.
	_force_steady(f)
	_step_s(f, 1.5, 1.0)
	var v_same := _velocity(f, t)
	var p_same := _pull(f, t)
	t.assert_near(v_same, 1.30 * nominal_expected, 0.10 * nominal_expected,
		"rod same direction: fish_velocity ~= 1.30 * nominal")
	t.assert_true(is_finite(p_same) and p_same >= 0.95 and p_same <= 1.001,
		"rod same direction: get_fish_pull() >= 0.95 and clamped <= 1, got %s" % str(p_same))


func test_motion_and_line_out(t) -> void:
	var nominal_expected := 1.1 * 1.05
	# Over 1 s, opposing rod must move the fish less than 0.6x the centered travel.
	var f := _new_fight()
	_force_steady(f)
	_step_s(f, 1.0, 0.0)
	var dx_center := absf(f.fish_x)
	t.assert_true(dx_center > 0.1, "centered rod must move fish_x over 1 s")
	_force_steady(f)
	_step_s(f, 1.0, -1.0)
	var dx_opp := absf(f.fish_x)
	t.assert_true(dx_opp < 0.6 * dx_center,
		"opposing rod must move fish_x less than 0.6x centered (got %.3f vs %.3f)" % [dx_opp, dx_center])
	# line_out preset 1.0: opposing 1 s must reel it in.
	_force_steady(f)
	f.line_out = 1.0
	_step_s(f, 1.0, -1.0)
	t.assert_true(f.line_out < 1.0, "opposing rod for 1 s must decrease line_out (got %.3f)" % f.line_out)
	# line_out 0: same-direction 1 s must pay line out beyond 0.5 m.
	_force_steady(f)
	_step_s(f, 1.0, 1.0)
	t.assert_true(f.line_out > 0.5, "same-direction rod for 1 s must accumulate line_out > 0.5 (got %.3f)" % f.line_out)
	# Centered, non-surge, starting at 0.5: line_out roughly unchanged.
	_force_steady(f)
	f.line_out = 0.5
	_step_s(f, 1.0, 0.0)
	t.assert_near(f.line_out, 0.5, 0.05, "centered non-surge keeps line_out ~unchanged")


func test_surge_braking(t) -> void:
	var f := _new_fight()
	_force_steady(f)
	_step_s(f, 1.5, -1.0)
	var v_ns := absf(_velocity(f, t))
	t.assert_true(v_ns > 0.05, "non-surge opposite-rod velocity must be measurable")
	_force_steady(f)
	f.is_surging = true
	f.surge_timer = 99.0
	_step_s(f, 1.5, -1.0)
	var v_s := absf(_velocity(f, t))
	if is_finite(v_ns) and is_finite(v_s) and v_ns > 0.0:
		var ratio := v_s / v_ns
		t.assert_near(ratio, 1.5, 0.15 * 1.5,
			"surging opposite-rod |fish_velocity| ~= 1.5x non-surge (ratio %.2f)" % ratio)
	var p := _pull(f, t)
	t.assert_true(is_finite(p) and p >= 0.4 and p <= 0.7,
		"surging pull must be in 0.4..0.7, got %s" % str(p))
	t.assert_true(bool(f.is_surging), "forced surge must still be surging after 1.5 s (surge_timer 99)")


func test_fail_rules_untouched(t) -> void:
	var f := _new_fight()
	t.assert_near(f.snap_sustain_s, 0.55, 0.001, "snap_sustain_s default must stay 0.55")
	# An opposing/easing fight still lands within a bounded time.
	_force_steady(f)
	var guard := 0
	var max_steps := 500  # 500 * 0.05 = 25 s, the existing fight-end bound
	while f.outcome == "" and guard < max_steps:
		var rod := -1.0 if f.elapsed < 2.0 else 0.0
		f.step(DT, rod)
		guard += 1
	t.assert_eq(f.outcome, "landed", "opposing/ease fight must still land the fish (outcome=%s)" % f.outcome)
	t.assert_true(f.elapsed <= 25.0, "fight must finish within 25s, took %s" % str(f.elapsed))