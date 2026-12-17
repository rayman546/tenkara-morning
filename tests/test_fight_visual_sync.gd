extends RefCounted

# Playtest feedback: the fight shadow (get_fish_world_pos) must follow
# fight.fish_x 1:1 — it must NOT be clamped separately from the fight lateral
# position — and the fight itself must own declared lateral bounds
# (min_lateral_x/max_lateral_x, standalone default -3.6/+3.6) that keep the
# fish inside the water. The gauge (get_fish_pull) and the visual fish motion
# must never point opposite ways, including across run_dir flips.
# min_lateral_x/max_lateral_x do not exist yet, so they are read with dynamic
# access (fight.get) — the tests fail as FAIL assertions, never as a parse or
# SCRIPT ERROR. No await: run_tests is synchronous.

const DT: float = 0.05


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _set_default_loadout(g: Node) -> void:
	# bamboo/4x like the other fishing tests: tier-1 gear cap of 2 keeps both
	# test fish (t1 pond / t2 stream) fightable without instant snaps.
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"


func _drift_until(f: Node, max_steps: int) -> bool:
	for _i in max_steps:
		if f.get_state() == "DRIFTING":
			return true
		f.advance_time(DT)
	return f.get_state() == "DRIFTING"


# Assert the fight declares finite float lateral bounds and return them as
# floats (NAN when missing/invalid so the per-step check simply skips).
func _bounds(t, f: Node, where: String) -> Dictionary:
	var lo: Variant = f.fight.get("min_lateral_x")
	var hi: Variant = f.fight.get("max_lateral_x")
	t.assert_true(lo != null and typeof(lo) == TYPE_FLOAT and is_finite(float(lo)),
		"%s: fight must declare a finite float min_lateral_x (got %s)" % [where, str(lo)])
	t.assert_true(hi != null and typeof(hi) == TYPE_FLOAT and is_finite(float(hi)),
		"%s: fight must declare a finite float max_lateral_x (got %s)" % [where, str(hi)])
	var lof: float = float(lo) if lo != null and typeof(lo) == TYPE_FLOAT else NAN
	var hif: float = float(hi) if hi != null and typeof(hi) == TYPE_FLOAT else NAN
	return {"lo": lof, "hi": hif}


# One shared fight driver: cycle rod phases (centered / opposite / same) with
# surges allowed, and collect per-step violations instead of asserting inside
# the loop so each violation reports once with a count.
# Returns: {steps, flips, bounds_bad, sync_bad, water_bad, near_bad, mismatch,
#           hit_bound, bound_wet_bad}
func _drive_fight(f: Node, lof: float, hif: float, same_only := false) -> Dictionary:
	var stats := {"steps": 0, "flips": 0, "bounds_bad": 0, "sync_bad": 0,
			"water_bad": 0, "near_bad": 0, "mismatch": 0, "hit_bound": false, "bound_wet_bad": 0}
	var origin: Vector3 = f.get("_hook_origin")
	var prev_dir: int = f.fight.run_dir
	var prev_x: float = float(f.get_fish_world_pos().x)
	var max_steps: int = int(60.0 / DT)
	for i in max_steps:
		var rod: float = 0.0
		if same_only:
			# Partial follow: rod points the same way as the fish every step
			# (no +1-tier snap pressure, fish never pushed back toward center)
			# but only ~0.2 of full strength, so the round-2 slack rule keeps
			# the load at 0.16*(1-0.2) = 0.128 >= fight_slip_tension 0.12 and
			# the fight runs a full stretch instead of slipping.
			rod = 0.2 * float(f.fight.run_dir)
		else:
			var block := (i / 16) % 3  # 0.8 s phase blocks: 0 center, 1 opposite, 2 same
			if block == 1:
				rod = -float(f.fight.run_dir)
			elif block == 2:
				rod = float(f.fight.run_dir)
		f.advance_time(DT, rod)
		stats["steps"] = int(stats["steps"]) + 1
		if f.fight.run_dir != prev_dir:
			stats["flips"] = int(stats["flips"]) + 1
			prev_dir = int(f.fight.run_dir)
		if f.get_state() != "FIGHTING":
			break
		var fx: float = float(f.fight.fish_x)
		if is_finite(lof) and is_finite(hif):
			if not (fx >= lof - 0.001 and fx <= hif + 0.001):
				stats["bounds_bad"] = int(stats["bounds_bad"]) + 1
			if fx >= hif - 0.001 or fx <= lof + 0.001:
				stats["hit_bound"] = true
				# The declared bound itself must sit in water: it may only be
				# tight enough to keep the fish wet, never drier.
				if not f.is_in_water(origin + Vector3(fx, 0.0, 0.0)):
					stats["bound_wet_bad"] = int(stats["bound_wet_bad"]) + 1
		var wp: Vector3 = f.get_fish_world_pos()
		var wx: float = float(wp.x)
		# Shadow must equal hook origin + fight fish_x (no separate clamp) and
		# stay in water near the original cast point.
		if absf(wx - float(origin.x) - fx) > 0.05:
			stats["sync_bad"] = int(stats["sync_bad"]) + 1
		if not f.is_in_water(wp):
			stats["water_bad"] = int(stats["water_bad"]) + 1
		if absf(wx - float(origin.x)) > 4.5:
			stats["near_bad"] = int(stats["near_bad"]) + 1
		# Gauge/visual sign sync: fish motion and gauge marker must not point
		# opposite ways. Skip zero-velocity/boundary frames (|dx| <= 0.002).
		var dx: float = wx - prev_x
		prev_x = wx
		var pull: float = float(f.get_fish_pull())
		if absf(dx) > 0.002 and absf(pull) > 0.01 and signf(dx) != signf(pull):
			stats["mismatch"] = int(stats["mismatch"]) + 1
		if str(f.fight.outcome) != "":
			break
	return stats


func _report_common(t, stats: Dictionary) -> void:
	t.assert_true(int(stats["steps"]) >= 150,
		"fight must run a meaningful stretch of steps (got %d)" % int(stats["steps"]))
	t.assert_true(int(stats["flips"]) >= 1,
		"at least one run_dir flip must occur during the fight (got %d)" % int(stats["flips"]))
	t.assert_true(int(stats["bounds_bad"]) == 0,
		"fight.fish_x left the declared [min_lateral_x, max_lateral_x] on %d steps" % int(stats["bounds_bad"]))
	t.assert_true(int(stats["sync_bad"]) == 0,
		"shadow x diverged from hook_origin.x + fish_x on %d steps (shadow must not be clamped separately from fight x)" % int(stats["sync_bad"]))
	t.assert_true(int(stats["water_bad"]) == 0,
		"shadow left the water on %d steps" % int(stats["water_bad"]))
	t.assert_true(int(stats["near_bad"]) == 0,
		"shadow drifted more than 4.5 m from the hook point on %d steps" % int(stats["near_bad"]))
	t.assert_true(int(stats["mismatch"]) == 0,
		"visual fish motion and gauge pull pointed opposite ways on %d frames (incl. across run_dir flips)" % int(stats["mismatch"]))
	t.assert_true(int(stats["bound_wet_bad"]) == 0,
		"fish_x reached a declared bound that is dry on %d steps (bounds must keep the fish in water)" % int(stats["bound_wet_bad"]))


func _hook_fish(f: Node, t, fish_id: String, target: Vector3) -> bool:
	f.cast_to(target)
	if not _drift_until(f, 60):
		t.assert_true(false, "cast must reach DRIFTING (state=%s)" % f.get_state())
		return false
	f.trigger_rise(fish_id, true)
	if not f.strike():
		t.assert_true(false, "strike must hook the risen fish")
		return false
	t.assert_eq(f.get_state(), "FIGHTING", "state must be FIGHTING after strike")
	return true


func test_stream2_fight_shadow_bounds_and_sign_sync(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	_set_default_loadout(g)
	g.load_area("stream2")
	f.natural_bites_enabled = false
	f.set_seed(3)
	f.reset()
	var target := Vector3(0.0, f.water_y_at(0.0, -2.7), -2.7)
	t.assert_true(f.is_in_water(target), "stream2 cast point must be wet")
	if not _hook_fish(f, t, "fish_yamame_t2", target):
		f.rod_angle_input = 0.0
		f.reset()
		return
	var b := _bounds(t, f, "stream2")
	var stats := _drive_fight(f, float(b["lo"]), float(b["hi"]))
	_report_common(t, stats)
	f.rod_angle_input = 0.0
	f.reset()


func test_pond_fight_clamped_lateral_stays_in_water(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	_set_default_loadout(g)
	g.load_area("circumference_pond")
	f.natural_bites_enabled = false
	f.set_seed(5)
	f.reset()
	# Find a wet point near the bank where the raw +3.6 m lateral would leave
	# the water, so the fight must tighten its bounds to the water edge.
	var target := Vector3(INF, 0.0, 0.0)
	var found := false
	for xi in range(9, 16):
		for zi in range(-6, -2):
			var p := Vector3(float(xi) * 0.5, 0.0, float(zi) * 0.5)
			if f.is_in_water(p) and not f.is_in_water(p + Vector3(3.6, 0.0, 0.0)):
				target = Vector3(p.x, f.water_y_at(p.x, p.z), p.z)
				found = true
				break
		if found:
			break
	t.assert_true(found, "pond must offer a wet point whose +3.6 lateral leaves the water")
	if not found:
		f.rod_angle_input = 0.0
		f.reset()
		return
	# Use a tier-1 pond fish: starter/gear tier 2 is above it, so there is no
	# +1-tier snap pressure and the fight genuinely runs past 150 steps under
	# the pond RNG while still hitting the lateral bound every step.
	if not _hook_fish(f, t, "fish_crucian_t1", target):
		f.rod_angle_input = 0.0
		f.reset()
		return
	f.fight.max_line_out = 999.0
	var b := _bounds(t, f, "pond")
	var lof: float = float(b["lo"])
	var hif: float = float(b["hi"])
	# Derive the wet lateral limits from the real water mask around the hook
	# point (no hardcoded rectangle edge): the furthest wet distance either way.
	var origin: Vector3 = f.get("_hook_origin")
	var wet_pos := 0.0
	while wet_pos < 4.0 and f.is_in_water(Vector3(float(origin.x) + wet_pos, origin.y, origin.z)):
		wet_pos += 0.05
	var wet_neg := 0.0
	while wet_neg < 4.0 and f.is_in_water(Vector3(float(origin.x) - wet_neg, origin.y, origin.z)):
		wet_neg += 0.05
	t.assert_true(wet_pos < 3.6 - 0.001,
		"test setup: the pond point must have a water edge closer than 3.6 (wet +x limit %s)" % str(wet_pos))
	if is_finite(hif):
		t.assert_true(hif < 3.6 - 0.001,
			"pond max_lateral_x must be stricter than the raw 3.6 when the water edge is closer (got %s, wet limit %s)" % [str(hif), str(wet_pos)])
		t.assert_true(hif <= wet_pos + 0.05,
			"pond max_lateral_x %s must keep the fish inside the water (wet limit %s)" % [str(hif), str(wet_pos)])
	if is_finite(lof):
		t.assert_true(lof >= -wet_neg - 0.05,
			"pond min_lateral_x %s must keep the fish inside the water (wet limit %s)" % [str(lof), str(-wet_neg)])
	var stats := _drive_fight(f, lof, hif, true)
	_report_common(t, stats)
	# The clamped-lateral case must actually have been visited: the fish ran to
	# a declared bound, and that bound is wet (checked every step by _drive_fight).
	t.assert_true(bool(stats["hit_bound"]),
		"pond fight must reach max/min_lateral_x at least once so the clamped case is proven")
	f.rod_angle_input = 0.0
	f.reset()


func test_standalone_fight_lateral_defaults(t) -> void:
	var fight := FishingFight.new()
	fight.start("fish_iwana_t1", 1, 2, {}, 0.8, 1)
	var lo: Variant = fight.get("min_lateral_x")
	var hi: Variant = fight.get("max_lateral_x")
	t.assert_true(lo != null, "standalone FishingFight must declare min_lateral_x")
	t.assert_true(hi != null, "standalone FishingFight must declare max_lateral_x")
	if lo != null and is_finite(float(lo)):
		t.assert_near(float(lo), -3.6, 0.001, "standalone min_lateral_x default must be -3.6")
	else:
		t.assert_true(false, "standalone min_lateral_x must be a finite float")
	if hi != null and is_finite(float(hi)):
		t.assert_near(float(hi), 3.6, 0.001, "standalone max_lateral_x default must be 3.6")
	else:
		t.assert_true(false, "standalone max_lateral_x must be a finite float")
	# Centered rod for 2 s must keep fish_x inside the declared range.
	var lof: float = float(lo) if lo != null and is_finite(float(lo)) else -3.6
	var hif: float = float(hi) if hi != null and is_finite(float(hi)) else 3.6
	fight.run_dir = 1
	fight.run_timer = 999.0
	fight.surge_cooldown = 999.0
	for _i in 40:
		fight.step(DT, 0.0)
	t.assert_true(fight.fish_x <= hif + 0.001,
		"centered stepping must keep fish_x <= max_lateral_x (got %s)" % str(fight.fish_x))
	t.assert_true(fight.fish_x >= lof - 0.001,
		"centered stepping must keep fish_x >= min_lateral_x (got %s)" % str(fight.fish_x))