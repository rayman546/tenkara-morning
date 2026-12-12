extends RefCounted

# stream2 water: fishing must read the REAL water heights (AreaGeo) instead of
# the single flat y = -0.04 plane and one rect box. stream2 has "water": {}
# and "waters": [upper (level 0.55), riffle (level_x [0.55, 0]), lower (level 0)]
# over real terrain, so the new Fishing API is:
#   water_y_at(x, z, area_override = {}) -> float   (NAN on dry ground)
#   is_in_water(world_pos, area_override = {}) -> bool
#   clamp_aim_point(angler_pos, desired_pos, reach_m, area_override = {})
# The new API (water_y_at) is checked before use so tests FAIL cleanly while
# the feature is missing. GODOT axes: x right (downstream), y up, z toward the camera.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _begin(t, f: Node) -> bool:
	var g := _autoload("Game")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return false
	g.load_area("stream2")
	f.reset()
	# The new water API must exist for these tests.
	if not f.has_method("water_y_at"):
		t.assert_true(false, "Fishing.water_y_at missing")
		return false
	return true


func _water_y(f: Node, x: float, z: float) -> float:
	return float(f.call("water_y_at", x, z, {}))


func _in_water(f: Node, p: Vector3) -> bool:
	return f.call("is_in_water", p, {})


func _clamp(f: Node, a: Vector3, d: Vector3, reach: float) -> Vector3:
	return f.call("clamp_aim_point", a, d, reach, {})


func test_water_y_at_stream2(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	t.assert_near(_water_y(f, -11.0, -1.0), 0.55, 0.01, "upper run level at (-11, -1)")
	t.assert_near(_water_y(f, 8.0, 0.0), 0.0, 0.01, "lower run level at (8, 0)")
	t.assert_near(_water_y(f, -3.4, -1.0), 0.275, 0.01, "riffle halfway at (-3.4, -1)")
	t.assert_true(is_nan(_water_y(f, 2.5, 5.0)), "gravel spit at (2.5, 5) is dry (NAN)")
	t.assert_true(is_nan(_water_y(f, 2.5, -6.0)), "cliff top at (2.5, -6) is dry (NAN)")


func test_is_in_water_stream2(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	t.assert_true(_in_water(f, Vector3(-11.0, 0.55, -1.0)), "upper run (-11, 0.55, -1) is water")
	t.assert_true(_in_water(f, Vector3(8.0, 0.0, 0.0)), "lower run (8, 0, 0) is water")
	t.assert_true(not _in_water(f, Vector3(2.5, 0.25, 5.0)), "gravel spit (2.5, 0.25, 5.0) is not water")
	t.assert_true(not _in_water(f, Vector3(2.5, 2.1, -6.0)), "cliff top (2.5, 2.1, -6.0) is not water")
	t.assert_true(not _in_water(f, Vector3(16.0, 1.1, 8.5)), "far bank (16, 1.1, 8.5) is not water")


func test_clamp_aim_from_spit_onto_wet_water(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var p := _clamp(f, Vector3(2.5, 0.25, 2.6), Vector3(2.5, 0.0, 6.0), 3.7)
	t.assert_true(_in_water(f, p), "aim from spit edge lands in water")
	t.assert_near(p.y, _water_y(f, p.x, p.z), 0.01, "aim y matches water_y_at at aim xz")
	t.assert_true(
		Vector2(p.x - 2.5, p.z - 2.6).length() <= 3.71,
		"aim stays within reach of the angler"
	)


func test_clamp_aim_keeps_wet_target_within_reach(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var p := _clamp(f, Vector3(2.5, 0.25, 2.6), Vector3(2.5, 0.0, 0.0), 3.7)
	t.assert_near(p.x, 2.5, 0.05, "wet target x kept")
	t.assert_near(p.z, 0.0, 0.05, "wet target z kept")
	t.assert_near(p.y, 0.0, 0.01, "wet target y is the real water level")


func test_clamp_aim_pulls_in_beyond_reach(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var p := _clamp(f, Vector3(2.5, 0.25, 2.6), Vector3(2.5, 0.0, -4.0), 3.7)
	t.assert_true(Vector2(p.x - 2.5, p.z - 2.6).length() <= 3.71, "pulled aim stays within reach")
	t.assert_true(_in_water(f, p), "pulled aim lands in water")
	t.assert_near(p.z, -1.1, 0.3, "pulled aim z near the riffle edge")


func test_clamp_aim_from_water_avoids_cliff_top(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var p := _clamp(f, Vector3(0.0, -0.16, 1.6), Vector3(0.0, 2.1, -6.0), 3.7)
	t.assert_true(_in_water(f, p), "aim from water avoids the cliff top")
	t.assert_true(p.z >= -4.6, "aim z stays off the cliff (z >= -4.6)")
	t.assert_true(
		Vector2(p.x - 0.0, p.z - 1.6).length() <= 3.71,
		"cliff-avoiding aim stays within reach"
	)


func test_clamp_aim_upper_run_uses_real_level(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var p := _clamp(f, Vector3(-4.0, 0.35, -1.0), Vector3(-9.0, 0.0, -1.0), 3.7)
	t.assert_true(_in_water(f, p), "upper-run aim lands in water")
	var wet_y := _water_y(f, p.x, p.z)
	t.assert_true(
		absf(p.y - 0.55) < 0.01 or absf(p.y - wet_y) < 0.01,
		"aim y is the upper level 0.55 or the real water_y_at there (riffle)"
	)
	t.assert_true(
		Vector2(p.x - (-4.0), p.z - (-1.0)).length() <= 3.71,
		"upper-run aim stays within reach"
	)


func test_old_stream_water_unchanged(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	if not f.has_method("water_y_at"):
		t.assert_true(false, "Fishing.water_y_at missing")
		return
	g.load_area("stream")
	f.reset()
	t.assert_near(_water_y(f, 0.0, -3.5), -0.04, 0.01, "old stream keeps the flat water plane")
	t.assert_true(_in_water(f, Vector3(0.0, -0.04, -3.5)), "old stream water box still works")
	var p := _clamp(f, Vector3(0.0, 0.0, 1.4), Vector3(0.0, 0.0, -2.7), 3.7)
	t.assert_near(p.y, -0.04, 0.01, "old stream clamp keeps y = -0.04")