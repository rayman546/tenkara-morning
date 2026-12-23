extends RefCounted
# Failing tests for the lantern-glow clock curve: trail lanterns are ordinary
# area "lights", so today they follow the dawn/dusk pool_light curve (0 from
# 19:15 — lit at 17:00, dark at 19:39). They need their own clock curve:
#   1) SceneLook.lantern_glow_at(hour) blends the data/daylight.json
#      "lantern_glow" keyframes like pool_light_at (static; 0 through the
#      day, ramping up at dusk, 1 through the night, back down at dawn);
#   2) AreaBase._build_lights routes lights whose data id starts with
#      "lantern" to "LanternLight_<i>" children driven by lantern_glow_at,
#      while plain lights keep "PoolLight_<i>" and the pool curve.
# Synchronous only (no `await`); scripts are loaded dynamically and methods
# checked with has_method, so a missing function is a FAIL line, never a
# SCRIPT ERROR. The AreaBase instance is freed on every path.

const TOL := 0.02


# 1) SceneLook.lantern_glow_at(hour): 0.0 through the day (7.0, 12.0, 16.0,
# 17.0), mid-ramp at 18.5, full 1.0 at night (19.65, 20.55, 23.0, 3.0, 5.0),
# mid-ramp down at 5.5.
func test_01_lantern_glow_at_curve(t) -> void:
	var sl := load("res://game/scripts/world/scene_look.gd") as GDScript
	t.assert_true(sl != null and sl.has_method("lantern_glow_at"),
			"SceneLook.lantern_glow_at(hour) must exist (the lantern-glow multiplier sampler)")
	if sl == null or not sl.has_method("lantern_glow_at"):
		return
	for h in [7.0, 12.0, 16.0, 17.0]:
		var v := float(sl.call("lantern_glow_at", h))
		t.assert_near(v, 0.0, TOL,
				"SceneLook.lantern_glow_at(%s) must be 0 (lanterns off in daylight; got %s)" % [str(h), str(v)])
	var dusk := float(sl.call("lantern_glow_at", 18.5))
	t.assert_true(dusk >= 0.3 and dusk <= 0.7,
			"SceneLook.lantern_glow_at(18.5) must be between 0.3 and 0.7 (dusk ramp-up; got %s)" % str(dusk))
	for h in [19.65, 20.55, 23.0, 3.0, 5.0]:
		var n := float(sl.call("lantern_glow_at", h))
		t.assert_near(n, 1.0, TOL,
				"SceneLook.lantern_glow_at(%s) must be 1 (lanterns fully lit at night; got %s)" % [str(h), str(n)])
	var dawn := float(sl.call("lantern_glow_at", 5.5))
	t.assert_true(dawn >= 0.3 and dawn <= 0.7,
			"SceneLook.lantern_glow_at(5.5) must be between 0.3 and 0.7 (dawn ramp-down; got %s)" % str(dawn))


# 2) AreaBase routing: the lantern-id light is a "LanternLight_0" child on its
# own clock curve (full 2.0 at 19.65, 0 at midday) while the plain light stays
# "PoolLight_1" on the pool curve (0 at 19.65, 2.0 * pool_light_at(12.0) at
# midday). The AreaBase is freed on every path.
func test_02_lantern_routed_off_pool_curve(t) -> void:
	var a := AreaBase.new()
	a._build_lights({"lights": [
		{"id": "lantern_a", "pos": [0.0, 2.0, 0.0], "energy": 2.0},
		{"pos": [5.0, 2.0, 0.0], "energy": 2.0}]})
	var lantern := a.get_node_or_null("LanternLight_0") as OmniLight3D
	var pool := a.get_node_or_null("PoolLight_1") as OmniLight3D
	t.assert_true(lantern != null,
			"the light with id 'lantern_a' must be a child named 'LanternLight_0' (lantern lights get their own clock curve, not the pool curve)")
	t.assert_true(pool != null,
			"the plain light must stay a child named 'PoolLight_1'")
	if lantern == null or pool == null:
		a.free()
		return

	a._apply_pool_lights(19.65)
	t.assert_near(float(lantern.light_energy), 2.0, TOL,
			"at hour 19.65 LanternLight_0 must keep its data energy 2.0 (lanterns fully lit at night; got %s)" % str(lantern.light_energy))
	t.assert_near(float(pool.light_energy), 0.0, TOL,
			"at hour 19.65 PoolLight_1 must be 0 (the pool_light curve is off by 19:25; got %s)" % str(pool.light_energy))

	a._apply_pool_lights(12.0)
	t.assert_near(float(lantern.light_energy), 0.0, TOL,
			"at hour 12.0 LanternLight_0 must be 0 (lanterns off in daylight; got %s)" % str(lantern.light_energy))
	var pool_day := 2.0 * SceneLook.pool_light_at(12.0)
	t.assert_near(float(pool.light_energy), pool_day, TOL,
			"at hour 12.0 PoolLight_1 must follow the pool curve: 2.0 * pool_light_at(12.0) = %s (got %s)" % [str(pool_day), str(pool.light_energy)])

	a.free()
