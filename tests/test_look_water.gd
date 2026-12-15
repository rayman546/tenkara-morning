extends RefCounted

# Water look: the water surface must be a real spatial shader loaded from
# res://game/shaders/water.gdshader (see docs/archive/art/hd2d-look-target.md, "Water is
# NOT pixel art"), built by SceneLook.water_material() and driven entirely by
# the numbers in data/look.json. These tests fail while water is still a plain
# StandardMaterial3D, data/look.json has no water shader keys, or stream.tscn
# has no Water node using a ShaderMaterial.

const WATER_SHADER_PATH := "res://game/shaders/water.gdshader"

const LOOK_WATER_KEYS: Array[String] = [
	"water_deep_color",
	"water_shallow_color",
	"water_glitter_strength",
	"water_glitter_scale",
	"water_reflect_strength",
	"water_flow_speed",
]


func _load_look(t) -> Dictionary:
	var path := "res://data/look.json"
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object (Dictionary)" % path)
	if not (parsed is Dictionary):
		return {}
	return parsed as Dictionary


func _shader_mat(t, mat: Variant, msg: String) -> ShaderMaterial:
	t.assert_true(mat is ShaderMaterial, "%s must be a ShaderMaterial, got %s" % [msg, type_string(typeof(mat))])
	return mat as ShaderMaterial


func test_water_materials_are_spatial_shaders(t) -> void:
	t.assert_true(ResourceLoader.exists(WATER_SHADER_PATH), "%s must exist" % WATER_SHADER_PATH)
	for kind in ["stream", "pond"]:
		var mat: Variant = SceneLook.water_material(Color(0.2, 0.45, 0.6), kind)
		var sm := _shader_mat(t, mat, "SceneLook.water_material(color, '%s') must return a ShaderMaterial" % kind)
		if sm == null or sm.shader == null:
			continue
		var code := sm.shader.code
		t.assert_true(code.contains("shader_type spatial"), "%s water shader must contain 'shader_type spatial'" % kind)
		t.assert_eq(sm.shader.resource_path, WATER_SHADER_PATH, "%s water shader must be loaded from %s" % [kind, WATER_SHADER_PATH])


func test_look_json_has_water_keys(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	for key in LOOK_WATER_KEYS:
		t.assert_true(look.has(key), "data/look.json must contain key '%s'" % key)


func test_water_material_parameters_come_from_look_json(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	var stream_mat: Variant = SceneLook.water_material(Color(0.2, 0.45, 0.6), "stream")
	var sm := _shader_mat(t, stream_mat, "stream water material must be a ShaderMaterial")
	if sm != null and sm.shader != null:
		t.assert_near(float(sm.get_shader_parameter("glitter_strength")), float(look.get("water_glitter_strength", 0.0)), 0.0001, "stream glitter_strength must come from look.json water_glitter_strength")
		t.assert_near(float(sm.get_shader_parameter("flow_speed")), float(look.get("water_flow_speed", 0.0)), 0.0001, "stream flow_speed must come from look.json water_flow_speed")
	var pond_mat: Variant = SceneLook.water_material(Color(0.2, 0.45, 0.6), "pond")
	var pm := _shader_mat(t, pond_mat, "pond water material must be a ShaderMaterial")
	if pm != null and pm.shader != null:
		t.assert_near(float(pm.get_shader_parameter("flow_speed")), 0.0, 0.0001, "pond flow_speed must be 0.0 (still water)")


func test_sun_band_parameters_come_from_look_json(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	t.assert_true(look.has("water_sun_band_strength"), "data/look.json must contain key 'water_sun_band_strength'")
	t.assert_true(look.has("water_sun_band_exponent"), "data/look.json must contain key 'water_sun_band_exponent'")
	for kind in ["stream", "pond"]:
		var mat: Variant = SceneLook.water_material(Color(0.2, 0.45, 0.6), kind)
		var sm := _shader_mat(t, mat, "water material for '%s' must be a ShaderMaterial" % kind)
		if sm == null or sm.shader == null:
			continue
		var band: Variant = sm.get_shader_parameter("sun_band_strength")
		var band_exp: Variant = sm.get_shader_parameter("sun_band_exponent")
		t.assert_true(band != null, "%s water material must have a non-null sun_band_strength parameter" % kind)
		t.assert_true(band_exp != null, "%s water material must have a non-null sun_band_exponent parameter" % kind)
		if band == null or band_exp == null:
			continue
		t.assert_near(float(band), float(look.get("water_sun_band_strength", 0.0)), 0.0001, "%s sun_band_strength must come from look.json water_sun_band_strength" % kind)
		t.assert_near(float(band_exp), float(look.get("water_sun_band_exponent", 6.0)), 0.0001, "%s sun_band_exponent must come from look.json water_sun_band_exponent" % kind)


func test_stream2_scene_has_water_node_with_shader_material(t) -> void:
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "stream2.tscn must instantiate")
	if area == null:
		return
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	var water := area.get_node_or_null("Water_upper")
	t.assert_true(water != null, "stream2.tscn must have a node named Water_upper")
	if water is MeshInstance3D:
		var mi := water as MeshInstance3D
		var mat: Variant = mi.material_override if mi.material_override != null else mi.get_surface_override_material(0)
		t.assert_true(mat is ShaderMaterial, "Water must use a ShaderMaterial, got %s" % type_string(typeof(mat)))
	elif water is GeometryInstance3D:
		var gi := water as GeometryInstance3D
		var mat: Variant = gi.material_override if gi.material_override != null else gi.get_surface_override_material(0)
		t.assert_true(mat is ShaderMaterial, "Water must use a ShaderMaterial, got %s" % type_string(typeof(mat)))
	elif water is VisualInstance3D:
		t.assert_true(false, "Water must be a mesh node using a ShaderMaterial, got %s" % water.get_class())
	else:
		t.assert_true(false, "Water must be a mesh node using a ShaderMaterial, got %s" % water.get_class())
	area.free()
