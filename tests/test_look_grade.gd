extends RefCounted

# Look grade: the HD-2D / Octopath target (docs/archive/art/hd2d-look-target.md) wants
# an AgX tonemap, a stronger glow, a vignette overlay and a low warm sun. These
# tests fail while data/look.json still says tonemap "filmic", glow_intensity is
# 0.5, there is no vignette config or shader, and the sun sits at 48 degrees.
# They must go green only when look.json and the scene are updated together.

const VIGNETTE_SHADER_PATH := "res://game/shaders/vignette.gdshader"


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
	return _merge_area_look(parsed as Dictionary)


func _find_vignette_rect(t, node: Node) -> ColorRect:
	# Any CanvasLayer somewhere in the tree must contain a ColorRect named "Vignette".
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
			if c is CanvasLayer:
				var rect := c.find_child("Vignette", true, false) as ColorRect
				if rect != null:
					return rect
	t.assert_true(false, "stream2 must have a CanvasLayer containing a ColorRect named 'Vignette'")
	return null


func test_look_json_uses_agx_tonemap(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	t.assert_eq(str(look.get("tonemap", "")), "agx", "data/look.json tonemap must be \"agx\"")


func test_world_environment_uses_agx_tonemap(t) -> void:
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
	if we != null and we.environment != null:
		t.assert_eq(
			we.environment.tonemap_mode,
			Environment.TONE_MAPPER_AGX,
			"WorldEnvironment tonemap_mode must be Environment.TONE_MAPPER_AGX"
		)
	area.free()


func test_look_json_has_vignette_config(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	t.assert_true(look.has("vignette_strength"), "data/look.json must contain key 'vignette_strength'")
	t.assert_true(look.has("vignette_softness"), "data/look.json must contain key 'vignette_softness'")
	if look.has("vignette_strength"):
		var strength := float(look.get("vignette_strength", 0.0))
		t.assert_true(strength > 0.0, "look.json vignette_strength must be > 0, got %s" % str(strength))


func test_scene_has_vignette_overlay(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "stream2.tscn must instantiate")
	if area == null:
		return
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	var rect := _find_vignette_rect(t, area)
	if rect == null:
		area.free()
		return
	t.assert_eq(rect.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the Vignette ColorRect must ignore the mouse (MOUSE_FILTER_IGNORE)")
	t.assert_true(ResourceLoader.exists(VIGNETTE_SHADER_PATH), "%s must exist" % VIGNETTE_SHADER_PATH)
	var mat: Material = rect.material
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		t.assert_true(
			sm.shader != null and sm.shader.resource_path == VIGNETTE_SHADER_PATH,
			"Vignette material must be a ShaderMaterial whose shader is loaded from %s" % VIGNETTE_SHADER_PATH
		)
		t.assert_near(
			float(sm.get_shader_parameter("strength")),
			float(look.get("vignette_strength", -1.0)),
			0.0001,
			"Vignette shader parameter 'strength' must come from look.json vignette_strength"
		)
	else:
		t.assert_true(false, "Vignette ColorRect must have a ShaderMaterial, got %s" % type_string(typeof(mat)))
	area.free()


func test_sun_is_low(t) -> void:
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "stream2.tscn must instantiate")
	if area == null:
		return
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	var sun := area.get_node_or_null("Sun") as DirectionalLight3D
	t.assert_true(sun != null, "stream2 must have a DirectionalLight3D named Sun")
	if sun != null:
		# Negative rotation_degrees.x tilts the light down, so the sun sits above
		# the horizon by that many degrees.
		var elevation := -sun.rotation_degrees.x
		t.assert_true(
			elevation >= 10.0 and elevation <= 30.0,
			"Sun must be low: elevation between 10 and 30 degrees above the horizon, got %s" % str(elevation)
		)
	area.free()


func test_glow_is_stronger(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	t.assert_true(look.has("glow_intensity"), "data/look.json must contain key 'glow_intensity'")
	if look.has("glow_intensity"):
		var glow := float(look.get("glow_intensity", 0.0))
		t.assert_true(glow > 0.5, "look.json glow_intensity must be > 0.5, got %s" % str(glow))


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
