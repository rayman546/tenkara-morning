extends RefCounted
# Sun path (docs/design/2026-12-16-sun-path.md): the sun light must follow the
# clock east -> west along data/daylight.json "sun_path" keyframes.
# API pinned here:
#   static SceneLook.sun_angles_at(hour: float, anchor_rot_deg: Vector3) -> Vector2
#       (x = elevation deg above horizon, y = azimuth compass deg clockwise from north)
#   static SceneLook.sun_rotation_at(hour: float, anchor_rot_deg: Vector3) -> Vector3
#       (rotation_degrees for the DirectionalLight3D: x = -elevation, y = 180 - azimuth, z = 0)
# Failing-first: every call is dynamic (a missing method is a FAIL line, never a
# SCRIPT ERROR). Synchronous only (no `await`).

const TOL := 0.01  # degrees
const ANCHOR := Vector3(-48.0, 32.0, 0.0)          # data/look.json sun_rotation_deg
const TOWN_ANCHOR := Vector3(-22.0, 32.0, 0.0)     # town/circumference_pond override

# hour -> [elevation, azimuth] from the spec's default table.
const TABLE := {
	5.0: Vector2(10.0, 90.0),
	12.0: Vector2(55.0, 180.0),
	19.0: Vector2(10.0, 270.0),
	20.75: Vector2(15.0, 110.0),
	2.0: Vector2(35.0, 180.0),
}


## SceneLook as a plain Object so every lookup/call below is dynamic (the
## static analyzer rejects direct class calls to non-static methods).
func _cls() -> Object:
	return SceneLook


func _has_static(mname: String) -> bool:
	for m in _cls().call("get_script_method_list"):
		var md := m as Dictionary
		if str(md.get("name", "")) == mname and (int(md.get("flags", 0)) & METHOD_FLAG_STATIC) != 0:
			return true
	return false


## Vector components within tol (per component), reporting each miss.
func _assert_vec2_near(t, actual: Variant, expected: Vector2, tol: float, msg: String) -> void:
	if not (actual is Vector2):
		t.assert_true(false, "%s: expected a Vector2, got %s" % [msg, str(actual)])
		return
	var v := actual as Vector2
	t.assert_near(v.x, expected.x, tol, "%s: elevation (got %s, want ~%s +/- %s)" % [msg, str(v.x), str(expected.x), str(tol)])
	t.assert_near(v.y, expected.y, tol, "%s: azimuth (got %s, want ~%s +/- %s)" % [msg, str(v.y), str(expected.y), str(tol)])


func _assert_vec3_near(t, actual: Vector3, expected: Vector3, tol: float, msg: String) -> void:
	t.assert_near(actual.x, expected.x, tol, "%s: x (got %s, want ~%s +/- %s)" % [msg, str(actual.x), str(expected.x), str(tol)])
	t.assert_near(actual.y, expected.y, tol, "%s: y (got %s, want ~%s +/- %s)" % [msg, str(actual.y), str(expected.y), str(tol)])
	t.assert_near(actual.z, expected.z, tol, "%s: z (got %s, want ~%s +/- %s)" % [msg, str(actual.z), str(expected.z), str(tol)])


## sun_angles_at(hour, anchor) as a Vector2, or null when the API is missing.
func _angles_at(hour: float, anchor: Vector3) -> Variant:
	if not _has_static("sun_angles_at"):
		return null
	var v: Variant = _cls().call("sun_angles_at", hour, anchor)
	return v if v is Vector2 else null


## sun_rotation_at(hour, anchor) as a Vector3, or null when the API is missing.
func _rotation_at(hour: float, anchor: Vector3) -> Variant:
	if not _has_static("sun_rotation_at"):
		return null
	var v: Variant = _cls().call("sun_rotation_at", hour, anchor)
	return v if v is Vector3 else null


## Unit direction vector from elevation/azimuth (north = -Z, east = +X).
func _dir_of(angles: Vector2) -> Vector3:
	var el := deg_to_rad(angles.x)
	var az := deg_to_rad(angles.y)
	return Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))


func _season() -> Dictionary:
	return {
		"sky_color": [0.62, 0.78, 0.86],
		"sun_color": [1.0, 1.0, 1.0],
		"ambient_color": [1.0, 1.0, 1.0],
		"fog_color": [0.8, 0.82, 0.86],
		"fog_density": 0.004,
	}


# 1. Conversion: rotation = (-elevation, 180 - azimuth, 0). Anchor
# [-48,32,0] <-> elevation 48 azimuth 148; the town anchor keeps azimuth 148.
func test_01_conversion_anchor_to_elevation_azimuth(t) -> void:
	if not _has_static("sun_angles_at"):
		t.assert_true(false, "SceneLook.sun_angles_at(hour, anchor_rot_deg) -> Vector2 missing")
		return
	_assert_vec2_near(t, _angles_at(8.0, ANCHOR), Vector2(48.0, 148.0), TOL,
			"anchor [-48,32,0] at 8.0 (anchor keyframe) is elevation 48 azimuth 148")
	_assert_vec2_near(t, _angles_at(8.0, TOWN_ANCHOR), Vector2(22.0, 148.0), TOL,
			"town anchor [-22,32,0] at 8.0 is elevation 22 azimuth 148")
	# Round trip: rotation_at at the anchor hour inverts the conversion.
	var rot: Variant = _rotation_at(8.0, ANCHOR)
	if rot == null:
		t.assert_true(false, "SceneLook.sun_rotation_at(hour, anchor_rot_deg) -> Vector3 missing")
		return
	_assert_vec3_near(t, rot as Vector3, Vector3(-48.0, 32.0, 0.0), 0.001,
			"rotation conversion of (48, 148) is (-48, 32, 0)")
	# Full formula beyond azimuth 148/180: table point 5.0 (10, 90) -> (-10, 180-90, 0).
	var rot5: Variant = _rotation_at(5.0, ANCHOR)
	if rot5 == null:
		t.assert_true(false, "SceneLook.sun_rotation_at(hour, anchor_rot_deg) -> Vector3 missing")
		return
	_assert_vec3_near(t, rot5 as Vector3, Vector3(-10.0, 90.0, 0.0), TOL,
			"rotation conversion of (10, 90) is (-10, 90, 0)")


# 2. At 8.0 (the "anchor" keyframe) every area looks exactly like today:
# sun_rotation_at(8.0, a) == a for both signed-off anchors.
func test_02_eight_am_is_todays_look_for_both_anchors(t) -> void:
	if not _has_static("sun_rotation_at"):
		t.assert_true(false, "SceneLook.sun_rotation_at(hour, anchor_rot_deg) -> Vector3 missing")
		return
	_assert_vec3_near(t, _rotation_at(8.0, ANCHOR) as Vector3, ANCHOR, 0.001,
			"8.0 with the default anchor gives back the anchor exactly")
	_assert_vec3_near(t, _rotation_at(8.0, TOWN_ANCHOR) as Vector3, TOWN_ANCHOR, 0.001,
			"8.0 with the town anchor gives back the anchor exactly")


# 3. 16:00 is the anchor mirror: same elevation, azimuth 360 - 148 = 212.
func test_03_six_pm_mirrors_the_anchor(t) -> void:
	if not _has_static("sun_angles_at"):
		t.assert_true(false, "SceneLook.sun_angles_at(hour, anchor_rot_deg) -> Vector2 missing")
		return
	_assert_vec2_near(t, _angles_at(16.0, ANCHOR), Vector2(48.0, 212.0), TOL,
			"16.0 mirrors the default anchor: elevation 48, azimuth 212")
	_assert_vec2_near(t, _angles_at(16.0, TOWN_ANCHOR), Vector2(22.0, 212.0), TOL,
			"16.0 mirrors the town anchor: elevation 22, azimuth 212")


# 4. The spec's default table points (any anchor gives the absolute values).
func test_04_default_table_points(t) -> void:
	if not _has_static("sun_angles_at"):
		t.assert_true(false, "SceneLook.sun_angles_at(hour, anchor_rot_deg) -> Vector2 missing")
		return
	for key in TABLE.keys():
		_assert_vec2_near(t, _angles_at(key as float, ANCHOR), TABLE[key] as Vector2, TOL,
				"sun_angles_at(%s) table point" % str(key))


# 5. Linear interpolation between keyframes: 10.0 is the midpoint of 8.0 and
# 12.0 for the [-48,32,0] anchor (elevation (48+55)/2, azimuth (148+180)/2).
func test_05_linear_between_keyframes(t) -> void:
	if not _has_static("sun_angles_at"):
		t.assert_true(false, "SceneLook.sun_angles_at(hour, anchor_rot_deg) -> Vector2 missing")
		return
	var mid := (_angles_at(8.0, ANCHOR) as Vector2 + _angles_at(12.0, ANCHOR) as Vector2) * 0.5
	_assert_vec2_near(t, _angles_at(10.0, ANCHOR), mid, TOL,
			"10.0 is the midpoint of 8.0 and 12.0 (linear interpolation)")


# 6. Elevation floor: >= 10 deg at every sampled hour (0..24 step 0.25).
func test_06_elevation_floor(t) -> void:
	if not _has_static("sun_angles_at"):
		t.assert_true(false, "SceneLook.sun_angles_at(hour, anchor_rot_deg) -> Vector2 missing")
		return
	var worst := 999.0
	var worst_h := -1.0
	var h := 0.0
	while h <= 24.001:
		var a := _angles_at(h, ANCHOR) as Vector2
		if a.x < worst:
			worst = a.x
			worst_h = h
		h += 0.25
	t.assert_true(worst >= 10.0 - TOL,
			"elevation must stay >= 10 deg (worst %.3f at hour %.2f)" % [worst, worst_h])


# 7. Azimuth strictly increases from 5.0 to 19.0 (east -> south -> west) for
# both anchors: the sun crosses the sky without stalling or reversing.
func test_07_azimuth_strictly_increases_dawn_to_dusk(t) -> void:
	if not _has_static("sun_angles_at"):
		t.assert_true(false, "SceneLook.sun_angles_at(hour, anchor_rot_deg) -> Vector2 missing")
		return
	for anchor in [ANCHOR, TOWN_ANCHOR]:
		var prev_az := (_angles_at(5.0, anchor) as Vector2).y
		var h := 5.05
		var bad_h := -1.0
		while h <= 19.0 + 0.001:
			var az := (_angles_at(h, anchor) as Vector2).y
			if az <= prev_az and bad_h < 0.0:
				bad_h = h
			prev_az = az
			h += 0.05
		t.assert_true(bad_h < 0.0,
				"azimuth must strictly increase 5->19 for anchor %s (stall/reverse near hour %.2f)" % [str(anchor), bad_h])


# 8. Discontinuity rule: the light direction may jump by more than 5 deg only
# where the daylight sun-energy multiplier is <= 0.1.
func test_08_direction_jumps_only_at_near_zero_light(t) -> void:
	if not _has_static("sun_angles_at"):
		t.assert_true(false, "SceneLook.sun_angles_at(hour, anchor_rot_deg) -> Vector2 missing")
		return
	var h := 0.0
	while h < 24.0 - 0.001:
		var a := _angles_at(h, ANCHOR) as Vector2
		var b := _angles_at(fposmod(h + 0.05, 24.0), ANCHOR) as Vector2
		var change_deg := rad_to_deg(_dir_of(a).angle_to(_dir_of(b)))
		if change_deg > 5.0:
			var blend: Dictionary = SceneLook.daylight_blend(h)
			var energy := float(blend.get("sun_energy", 1.0))
			t.assert_true(energy <= 0.1,
					"direction jump of %.2f deg at hour %.2f needs sun energy <= 0.1 (got %.3f)" % [change_deg, h, energy])
		h += 0.05


# 9. Live wiring: a built SceneLook environment re-aims its Sun through
# apply_daylight(hour); at 12.0 it points where sun_rotation_at says, and at
# 8.0 it gives back the area's anchor.
func test_09_apply_daylight_reaims_the_sun(t) -> void:
	if not _has_static("sun_rotation_at"):
		t.assert_true(false, "SceneLook.sun_rotation_at(hour, anchor_rot_deg) -> Vector3 missing")
		return
	var parent := Node3D.new()
	var sl := SceneLook.new()
	SceneLook.set_area_look({})
	sl.build_environment(parent, _season())
	if sl.sun == null or sl.env == null:
		t.assert_true(false, "build_environment must create the environment and Sun")
		SceneLook.set_area_look({})
		parent.free()
		return
	# The anchor comes from the environment actually built: look.json's
	# sun_rotation_deg with no area override applied.
	var look_arr: Array = SceneLook.load_look().get("sun_rotation_deg", [-14.0, 32.0, 0.0])
	var anchor := Vector3(float(look_arr[0]), float(look_arr[1]), float(look_arr[2]))
	sl.call("apply_daylight", 12.0)
	_assert_vec3_near(t, sl.sun.rotation_degrees, _rotation_at(12.0, anchor) as Vector3, TOL,
			"after apply_daylight(12.0) the Sun points at sun_rotation_at(12.0, anchor)")
	sl.call("apply_daylight", 8.0)
	_assert_vec3_near(t, sl.sun.rotation_degrees, anchor, TOL,
			"after apply_daylight(8.0) the Sun gives back the anchor")
	SceneLook.set_area_look({})
	parent.free()


# 10. Interiors are untouched: build_interior_environment creates no
# DirectionalLight3D (unchanged behaviour).
func test_10_interior_has_no_directional_light(t) -> void:
	var parent := Node3D.new()
	var sl := SceneLook.new()
	SceneLook.set_area_look({})
	sl.build_interior_environment(parent, {})
	var suns := 0
	for child in parent.get_children():
		if child is DirectionalLight3D:
			suns += 1
	t.assert_true(sl.sun == null and suns == 0,
			"the interior environment must not build a sun (sun var %s, DirectionalLight3D children %d)" % [str(sl.sun), suns])
	SceneLook.set_area_look({})
	parent.free()

# Topher 2026-12-16: the sun "ticks" every few seconds. The live area must
# re-aim the Sun on every clock step, however small (a 0.002 h step is ~0.08 real
# seconds at 42 s per game hour), so shadows glide instead of jumping.
func test_live_sun_moves_on_every_small_clock_step(t) -> void:
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	if scene == null:
		t.assert_true(false, "stream2.tscn must load")
		return
	var clk := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Clock")
	if clk == null:
		t.assert_true(false, "Clock autoload must exist")
		return
	var prev_hour := float(clk.get("hour"))
	var prev_paused: bool = bool(clk.get("paused"))
	clk.set("paused", true)
	clk.set("hour", 10.0)
	var area := scene.instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	var sun := area.get_node_or_null("Sun") as DirectionalLight3D
	if sun == null or not area.has_method("_refresh_daylight"):
		t.assert_true(false, "stream2 must have a Sun and area._refresh_daylight")
	else:
		area.call("_refresh_daylight", true)
		var before := sun.rotation_degrees
		for i in 5:
			clk.set("hour", 10.0 + 0.002 * float(i + 1))
			area.call("_refresh_daylight")
			t.assert_true(not sun.rotation_degrees.is_equal_approx(before),
					"Sun must move on a %.3f h clock step (step %d), not wait for a big jump" % [0.002, i + 1])
			before = sun.rotation_degrees
	(Engine.get_main_loop() as SceneTree).root.remove_child(area)
	area.free()
	clk.set("hour", prev_hour)
	clk.set("paused", prev_paused)
