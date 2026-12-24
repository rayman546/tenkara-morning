extends RefCounted

# Scene look settings: the environment, sun and camera DOF numbers must live in
# data/look.json and be applied by game/scripts/world/scene_look.gd, not built
# inside area_base.gd, so the look can be restyled in data alone (see
# docs/archive/art/hd2d-look-target.md). These tests fail while the numbers are still
# hard-coded in area_base.gd and data/look.json does not exist.

const LOOK_KEYS: Array[String] = [
	"tonemap",
	"ambient_energy",
	"glow_intensity",
	"glow_bloom",
	"sun_energy",
	"sun_rotation_deg",
	"dof_far_distance",
	"dof_far_transition",
	"dof_amount",
	"dof_near_distance",
	"dof_near_transition",
	"water_roughness_stream",
	"water_roughness_pond",
]


func _load_look(t) -> Dictionary:
	var path := "res://data/look.json"
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var txt := f.get_as_text()
	var parsed: Variant = JSON.parse_string(txt)
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object (Dictionary)" % path)
	if not (parsed is Dictionary):
		return {}
	return _merge_area_look(parsed as Dictionary)


func _find_by_type(node: Node, type_name: String) -> Node:
	for c in node.get_children():
		if c.is_class(type_name):
			return c
		var found := _find_by_type(c, type_name)
		if found != null:
			return found
	return null


func _rot_from_json(t, raw: Variant) -> Vector3:
	# Accept either [x, y, z] or {"x": x, "y": y, "z": z}.
	if raw is Array and (raw as Array).size() == 3:
		var a: Array = raw
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if raw is Dictionary:
		var d: Dictionary = raw
		return Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
	t.assert_true(false, "look.sun_rotation_deg must be an array or {x,y,z}, got %s" % type_string(typeof(raw)))
	return Vector3.ZERO


func test_look_json_has_all_keys(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	for key in LOOK_KEYS:
		t.assert_true(look.has(key), "data/look.json must contain key '%s'" % key)


func test_stream_scene_uses_look_json(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	# The daylight.json dawn ramp scales the keyframe energies below 1.0
	# around Clock.hour ~5.0 (the spawn hour), so pin the clock to 8.0 where
	# the blend is exactly 1.0 and the raw look.json energies must stand;
	# restore whatever hour the clock had afterwards.
	var clk: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Clock")
	var saved_hour := -1.0
	if clk != null:
		saved_hour = float(clk.get("hour"))
		clk.set("hour", 8.0)
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "stream2.tscn must instantiate")
	if area == null:
		return
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	var we := area.get_node_or_null("WorldEnvironment") as WorldEnvironment
	t.assert_true(we != null, "stream2 must have a WorldEnvironment node")
	var cam := _find_by_type(area, "Camera3D") as Camera3D
	t.assert_true(cam != null, "stream2 must contain a Camera3D node")
	var sun := area.get_node_or_null("Sun") as DirectionalLight3D
	t.assert_true(sun != null, "stream2 must have a DirectionalLight3D named Sun")
	if we != null and we.environment != null:
		var env := we.environment
		# The spawn weather tint (data/weather_fx.json) multiplies the daylight
		# energies too, so fold its current params into the expectation.
		var wparams := {}
		var fx := area.get_node_or_null("WeatherFx")
		if fx != null and fx.has_method("current_params"):
			var cp: Variant = fx.call("current_params")
			if cp is Dictionary:
				wparams = cp
		var sun_mul := float(wparams.get("sun_mul", 1.0))
		var amb_mul := float(wparams.get("ambient_mul", 1.0))
		t.assert_near(env.glow_intensity, float(look.get("glow_intensity", 0.0)), 0.0001, "environment.glow_intensity must come from look.json glow_intensity")
		t.assert_near(env.glow_bloom, float(look.get("glow_bloom", 0.0)), 0.0001, "environment.glow_bloom must come from look.json glow_bloom")
		t.assert_near(env.ambient_light_energy, float(look.get("ambient_energy", 0.0)) * amb_mul, 0.0001, "environment.ambient_light_energy must come from look.json ambient_energy (x weather ambient_mul)")
	if sun != null:
		var wparams2 := {}
		var fx2 := area.get_node_or_null("WeatherFx")
		if fx2 != null and fx2.has_method("current_params"):
			var cp2: Variant = fx2.call("current_params")
			if cp2 is Dictionary:
				wparams2 = cp2
		t.assert_near(sun.light_energy, float(look.get("sun_energy", 0.0)) * float(wparams2.get("sun_mul", 1.0)), 0.0001, "Sun.light_energy must come from look.json sun_energy (x weather sun_mul)")
		var anchor_rot := _rot_from_json(t, look.get("sun_rotation_deg"))
		var want_rot := SceneLook.sun_rotation_at(Clock.hour, anchor_rot)
		t.assert_near(sun.rotation_degrees.x, want_rot.x, 0.0001, "Sun.rotation_degrees must come from look.json sun_rotation_deg")
		t.assert_near(sun.rotation_degrees.y, want_rot.y, 0.0001, "Sun.rotation_degrees must come from look.json sun_rotation_deg")
		t.assert_near(sun.rotation_degrees.z, want_rot.z, 0.0001, "Sun.rotation_degrees must come from look.json sun_rotation_deg")
	if cam != null:
		var attr := cam.attributes
		t.assert_true(attr != null, "Camera3D must have camera attributes for DOF")
		if attr is CameraAttributesPractical:
			var a := attr as CameraAttributesPractical
			t.assert_near(a.dof_blur_amount, float(look.get("dof_amount", 0.0)), 0.0001, "dof_blur_amount must come from look.json dof_amount")
			t.assert_near(a.dof_blur_far_distance, float(look.get("dof_far_distance", 0.0)), 0.0001, "dof_blur_far_distance must come from look.json dof_far_distance")
			t.assert_near(a.dof_blur_near_distance, float(look.get("dof_near_distance", 0.0)), 0.0001, "dof_blur_near_distance must come from look.json dof_near_distance")
			t.assert_near(a.dof_blur_far_transition, float(look.get("dof_far_transition", 0.0)), 0.0001, "dof_blur_far_transition must come from look.json dof_far_transition")
			t.assert_near(a.dof_blur_near_transition, float(look.get("dof_near_transition", 0.0)), 0.0001, "dof_blur_near_transition must come from look.json dof_near_transition")
	area.free()
	if clk != null and saved_hour >= 0.0:
		clk.set("hour", saved_hour)


func test_area_base_no_longer_builds_look(t) -> void:
	var f := FileAccess.open("res://game/scripts/area_base.gd", FileAccess.READ)
	t.assert_true(f != null, "area_base.gd must be readable")
	if f == null:
		return
	var src := f.get_as_text()
	t.assert_true(not src.contains("Environment.new()"), "area_base.gd must not build the Environment itself (moved to scene_look.gd)")
	t.assert_true(not src.contains("CameraAttributesPractical.new()"), "area_base.gd must not build CameraAttributesPractical itself (moved to scene_look.gd)")
	t.assert_true(not src.contains("glow_intensity"), "area_base.gd must not set glow_intensity itself (moved to scene_look.gd)")
	t.assert_true(ResourceLoader.exists("res://game/scripts/world/scene_look.gd"), "res://game/scripts/world/scene_look.gd must exist")


## The effective look of the scene under test: data/look.json with the
## stream2 area's own "look" overrides merged on top (the scene instantiates
## with those overrides applied).
func _merge_area_look(look: Dictionary) -> Dictionary:
	var out := look.duplicate(true)
	var f := FileAccess.open("res://data/areas/stream2.json", FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			var area_look: Variant = (parsed as Dictionary).get("look", {})
			if area_look is Dictionary:
				for k in (area_look as Dictionary).keys():
					out[str(k)] = (area_look as Dictionary)[k]
	return out
