extends RefCounted
# Failing tests for the terrain surface materials feature: after loading the
# stream2 terrain model, area_base must give every mesh surface the game's own
# shader (by the original glTF material name: grass/rock/gravel/bed), with
# displacement off on the rock-family kinds. These tests fail while
# _build_terrain_model still keeps the exported glTF materials.
# GODOT axes note: x right, y up, z toward the camera (see test_area_stream2).

const SCENE_PATH := "res://game/scenes/stream2.tscn"
const GROUND_SHADER_PATH := "res://game/shaders/ground.gdshader"
const ROCK_SHADER_PATH := "res://game/shaders/rock.gdshader"
const KINDS := ["rock", "grass", "gravel", "bed"]


class SurfInfo:
	var node_name: String = ""
	var index: int
	var name: String = ""
	var override: Material = null
	func _init(nname: String, i: int, sname: String, ov: Material) -> void:
		node_name = nname
		index = i
		name = sname
		override = ov


func _terrain_surfaces() -> Array:
	# Load the stream2 scene, find "Terrain", walk its MeshInstance3D
	# descendants and return one SurfInfo per surface. The instantiated area
	# is freed on every path, so SurfInfo keeps only the node's name.
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(SCENE_PATH) as PackedScene
	if scene == null:
		return []
	var area := scene.instantiate() as Node3D
	if area == null:
		return []
	root.add_child(area)
	var out: Array = []
	var terrain := area.get_node_or_null("Terrain")
	if terrain != null:
		var stack: Array[Node] = [terrain]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var orig := mi.mesh.surface_get_material(i)
				var sname := "" if orig == null else orig.resource_name
				out.append(SurfInfo.new(String(mi.name), i, sname, mi.get_surface_override_material(i)))
	area.free()
	return out


# 1) Every terrain surface has a non-null ShaderMaterial surface override, and
# all four original material names were seen at least once.
func test_every_terrain_surface_has_a_shader_override(t) -> void:
	var surfs := _terrain_surfaces()
	t.assert_true(not surfs.is_empty(), "the stream2 scene must have a Terrain with MeshInstance3D surfaces")
	if surfs.is_empty():
		return
	var seen := {}
	for s in surfs as Array[SurfInfo]:
		t.assert_true(
			s.override != null,
			"surface %d of %s must have a surface override material (original '%s')" % [s.index, s.node_name, s.name]
		)
		if s.override != null:
			t.assert_true(
				s.override is ShaderMaterial,
				"surface %d of %s (original '%s') override must be a ShaderMaterial, got %s" % [s.index, s.node_name, s.name, s.override.get_class()]
			)
		if seen.get(s.name, null) == null:
			seen[s.name] = true
	for kind in KINDS:
		t.assert_true(seen.get(kind, false), "at least one terrain surface with original material '%s' must be overridden" % kind)


# 2) grass surfaces use the ground shader; rock/gravel/bed use the rock shader.
func test_surfaces_use_the_right_shader(t) -> void:
	var surfs := _terrain_surfaces()
	t.assert_true(not surfs.is_empty(), "the stream2 scene must have a Terrain with MeshInstance3D surfaces")
	if surfs.is_empty():
		return
	for s in surfs as Array[SurfInfo]:
		if not (s.override is ShaderMaterial):
			t.assert_true(false, "'%s' surface override must be a ShaderMaterial (got %s)" % [s.name, "null" if s.override == null else s.override.get_class()])
			continue
		var sm := s.override as ShaderMaterial
		var path := "" if sm.shader == null else sm.shader.resource_path
		match s.name:
			"grass":
				t.assert_eq(path, GROUND_SHADER_PATH, "grass surface override must use the ground shader")
			"rock", "gravel", "bed":
				t.assert_eq(path, ROCK_SHADER_PATH, "%s surface override must use the rock shader" % s.name)


# 3) On every rock/gravel/bed override: displacement is off (noise_amount 0,
# base_flat <= -999) so the lumps and base cut cannot tear the terrain.
func test_rock_surfaces_have_displacement_off(t) -> void:
	var surfs := _terrain_surfaces()
	t.assert_true(not surfs.is_empty(), "the stream2 scene must have a Terrain with MeshInstance3D surfaces")
	if surfs.is_empty():
		return
	for s in surfs as Array[SurfInfo]:
		if s.name != "rock" and s.name != "gravel" and s.name != "bed":
			continue
		if not (s.override is ShaderMaterial):
			t.assert_true(false, "'%s' surface override must be a ShaderMaterial with displacement off" % s.name)
			continue
		var sm := s.override as ShaderMaterial
		var noise := float(sm.get_shader_parameter("noise_amount"))
		var flat := float(sm.get_shader_parameter("base_flat"))
		t.assert_near(noise, 0.0, 0.0001, "%s surface override must set noise_amount to 0.0" % s.name)
		t.assert_true(flat <= -999.0, "%s surface override must set base_flat <= -999.0 (got %s)" % [s.name, str(flat)])


# 4) The rock, gravel and bed overrides are tinted separately: three
# different base_color values.
func test_rock_kinds_have_distinct_tints(t) -> void:
	var surfs := _terrain_surfaces()
	t.assert_true(not surfs.is_empty(), "the stream2 scene must have a Terrain with MeshInstance3D surfaces")
	if surfs.is_empty():
		return
	var first := {}
	for s in surfs as Array[SurfInfo]:
		if s.name != "rock" and s.name != "gravel" and s.name != "bed":
			continue
		if not (s.override is ShaderMaterial):
			t.assert_true(false, "'%s' surface override must be a ShaderMaterial with a base_color" % s.name)
			continue
		if first.has(s.name):
			continue
		var sm := s.override as ShaderMaterial
		var bc: Variant = sm.get_shader_parameter("base_color")
		if bc is Color:
			first[s.name] = bc as Color
	t.assert_true(
		first.has("rock") and first.has("gravel") and first.has("bed"),
		"rock, gravel and bed surfaces must all exist with a base_color (got %s)" % str(first.keys())
	)
	if first.size() == 3:
		t.assert_true(
			_color_diff(first["rock"] as Color, first["gravel"] as Color) > 0.001
			and _color_diff(first["rock"] as Color, first["bed"] as Color) > 0.001
			and _color_diff(first["gravel"] as Color, first["bed"] as Color) > 0.001,
			"rock, gravel and bed must have three different base_color values (rock=%s gravel=%s bed=%s)" % [first["rock"], first["gravel"], first["bed"]]
		)


func _color_diff(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


# 5) SceneLook.terrain_rock_material("gravel") must return the rock shader with
# base_color == data/look.json "gravel_base_color".
func test_terrain_rock_material_gravel_color_matches_look_json(t) -> void:
	var inst := SceneLook.new()
	var names: Array[String] = []
	for m in inst.get_method_list():
		names.append(str(m["name"]))
	if not names.has("terrain_rock_material"):
		t.assert_true(false, "SceneLook must have a static terrain_rock_material(kind) method")
		return
	var f := FileAccess.open("res://data/look.json", FileAccess.READ)
	t.assert_true(f != null, "data/look.json must be readable")
	if f == null:
		return
	var look: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(look is Dictionary, "data/look.json must parse to a JSON object")
	if not (look is Dictionary):
		return
	var want_raw: Variant = (look as Dictionary).get("gravel_base_color", null)
	t.assert_true(want_raw is Array, "data/look.json must have a 'gravel_base_color' array")
	if not (want_raw is Array):
		return
	var want := Color(
		float((want_raw as Array)[0]), float((want_raw as Array)[1]), float((want_raw as Array)[2])
	)
	# Called dynamically so this file parses while the method does not exist yet.
	var got_mat: Variant = inst.call("terrain_rock_material", "gravel")
	t.assert_true(got_mat is ShaderMaterial, "SceneLook.terrain_rock_material('gravel') must return a material")
	if not (got_mat is ShaderMaterial):
		return
	var sm := got_mat as ShaderMaterial
	var got: Variant = sm.get_shader_parameter("base_color")
	t.assert_true(got is Color, "the gravel rock material must set a base_color parameter")
	if got is Color:
		var g := got as Color
		t.assert_near(g.r, want.r, 0.001, "gravel base_color red must match gravel_base_color[0]")
		t.assert_near(g.g, want.g, 0.001, "gravel base_color green must match gravel_base_color[1]")
		t.assert_near(g.b, want.b, 0.001, "gravel base_color blue must match gravel_base_color[2]")


# 6) SceneLook.terrain_rock_material("cliff") must turn the terrain-mode
# uniform use_mesh_normal on and read the strata stretch from look.json's
# cliff_strata_stretch (the per-cell tone uses the real face normal and the
# cells stretch into horizontal strata on the cliff).
func test_terrain_cliff_material_uses_mesh_normal_and_strata(t) -> void:
	var inst := SceneLook.new()
	var mat: Variant = inst.call("terrain_rock_material", "cliff")
	t.assert_true(mat is ShaderMaterial, "SceneLook.terrain_rock_material('cliff') must return a ShaderMaterial")
	if not (mat is ShaderMaterial):
		return
	var sm := mat as ShaderMaterial
	var use_mesh: Variant = sm.get_shader_parameter("use_mesh_normal")
	t.assert_true(use_mesh != null, "the cliff material must have a use_mesh_normal parameter")
	t.assert_true(use_mesh == true, "the cliff terrain material must set use_mesh_normal to true")
	var f := FileAccess.open("res://data/look.json", FileAccess.READ)
	t.assert_true(f != null, "data/look.json must be readable")
	if f == null:
		return
	var look: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(look is Dictionary, "data/look.json must parse to a JSON object")
	if not (look is Dictionary):
		return
	var want_stretch_raw: Variant = (look as Dictionary).get("cliff_strata_stretch", null)
	t.assert_true(want_stretch_raw is float or want_stretch_raw is int, "data/look.json must have a numeric cliff_strata_stretch")
	if want_stretch_raw == null:
		return
	var want_stretch := float(want_stretch_raw)
	var got_stretch: Variant = sm.get_shader_parameter("strata_stretch")
	t.assert_true(got_stretch != null, "the cliff material must have a strata_stretch parameter")
	if got_stretch != null:
		t.assert_near(float(got_stretch), want_stretch, 0.001, "the cliff strata_stretch must equal look.json cliff_strata_stretch")


# 7) The boulder material (SceneLook.rock_material(), which is how every
# Boulder_ prop gets its rock shader) must leave use_mesh_normal at its
# default of false, so boulder shading is byte-for-byte unchanged.
func test_boulder_material_keeps_unit_sphere_normal(t) -> void:
	var inst := SceneLook.new()
	var mat: Variant = inst.call("rock_material")
	t.assert_true(mat is ShaderMaterial, "SceneLook.rock_material() must return a ShaderMaterial")
	if not (mat is ShaderMaterial):
		return
	var sm := mat as ShaderMaterial
	var use_mesh: Variant = sm.get_shader_parameter("use_mesh_normal")
	t.assert_true(
		use_mesh == null or use_mesh == false,
		"the boulder rock_material() must leave use_mesh_normal false/unset (unit-sphere tone unchanged); got %s" % str(use_mesh)
	)
