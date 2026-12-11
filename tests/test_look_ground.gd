extends RefCounted

# Textured ground and rocks (docs/art/hd2d-look-target.md): the Bank/FarBank
# boxes and every Boulder_/Stone_ prop must carry ShaderMaterial instances of
# res://game/shaders/ground.gdshader / res://game/shaders/rock.gdshader, the
# rock shader is shared, look.ground_texel_density feeds the ground shader's
# texel_density parameter, and apply_season_palette() must retint Bank/FarBank
# through the shader's base_color parameter. These tests fail while the
# terrain is still built with StandardMaterial3D.

const STREAM_SCENE := "res://game/scenes/stream.tscn"
const POND_SCENE := "res://game/scenes/pond.tscn"
const HUB_SCENE := "res://game/scenes/hub.tscn"
const GROUND_SHADER := "res://game/shaders/ground.gdshader"
const ROCK_SHADER := "res://game/shaders/rock.gdshader"


func _load_json(t, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object" % path)
	if not (parsed is Dictionary):
		return {}
	return parsed as Dictionary


func _area_json(t, area_id: String) -> Dictionary:
	return _load_json(t, "res://data/areas/%s.json" % area_id)


func _instantiate_area(t, scene_path: String, root: Node) -> Node3D:
	var scene := load(scene_path) as PackedScene
	t.assert_true(scene != null, "%s must load" % scene_path)
	if scene == null:
		return null
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % scene_path)
	if area != null:
		root.add_child(area)
	return area


func _find_node_named(node: Node, wanted: String) -> Node:
	for c in node.get_children():
		if c.name == wanted:
			return c
		var deep := _find_node_named(c, wanted)
		if deep != null:
			return deep
	return null


func _find_by_prefix(node: Node, prefix: String, out: Array[MeshInstance3D]) -> void:
	for c in node.get_children():
		if c is MeshInstance3D and c.name.begins_with(prefix):
			out.append(c as MeshInstance3D)
		_find_by_prefix(c, prefix, out)


## The ShaderMaterial on `mi`, or null when the override is missing/not a
## ShaderMaterial (the failure message records what was found instead).
func _shader_material(t, mi: MeshInstance3D, wanted_shader: String, what: String) -> ShaderMaterial:
	var mo := mi.material_override
	t.assert_true(
		mo is ShaderMaterial,
		"%s must have a ShaderMaterial override (got %s)" % [what, type_string(typeof(mo))]
	)
	if not (mo is ShaderMaterial):
		return null
	var mat := mo as ShaderMaterial
	var shader := mat.shader
	t.assert_true(
		shader != null and shader.resource_path == wanted_shader,
		"%s shader must be %s (got %s)" % [what, wanted_shader, shader.resource_path if shader != null else "none"]
	)
	return mat


## Read a shader parameter that may be stored as Color, Vector3 or Vector4;
## returns its r/g/b or null when the parameter is missing or not a colour.
func _param_rgb(mat: ShaderMaterial, param: String) -> Variant:
	if not mat.get_shader_parameter(param) is Color \
			and not mat.get_shader_parameter(param) is Vector3 \
			and not mat.get_shader_parameter(param) is Vector4:
		return null
	var v: Variant = mat.get_shader_parameter(param)
	if v is Color:
		var c := v as Color
		return Vector3(c.r, c.g, c.b)
	if v is Vector3:
		return v as Vector3
	var w := v as Vector4
	return Vector3(w.x, w.y, w.z)


func _assert_rgb_eq(t, got: Variant, expected: Color, what: String) -> void:
	var g: Variant = got
	t.assert_true(g != null, "%s must expose %s as a colour (got %s)" % [what, "base_color", str(got)])
	if g == null:
		return
	var gv: Vector3 = g
	t.assert_true(absf(gv.x - expected.r) <= 0.01, "%s: r must be %.3f (got %.3f)" % [what, expected.r, gv.x])
	t.assert_true(absf(gv.y - expected.g) <= 0.01, "%s: g must be %.3f (got %.3f)" % [what, expected.g, gv.y])
	t.assert_true(absf(gv.z - expected.b) <= 0.01, "%s: b must be %.3f (got %.3f)" % [what, expected.b, gv.z])


func _arr_color(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))


func test_look_json_has_ground_texel_density(t) -> void:
	var look := _load_json(t, "res://data/look.json")
	if look.is_empty():
		return
	var density: Variant = look.get("ground_texel_density")
	t.assert_true(density is float or density is int, "look.json must contain a numeric 'ground_texel_density' (got %s)" % str(density))
	if density is float or density is int:
		t.assert_true(float(density) > 0.0, "look.ground_texel_density must be > 0 (got %s)" % str(density))


## Runs checks 1-4 (and 5, the season tint) for one area.
func _check_area(t, scene_path: String, area_id: String) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var area_data := _area_json(t, area_id)
	var area := _instantiate_area(t, scene_path, root)
	if area == null:
		return

	# 1) Bank (and FarBank when the json has one) uses the ground shader.
	var bank_node := _find_node_named(area, "Bank")
	t.assert_true(bank_node is MeshInstance3D, "%s must have a MeshInstance3D named 'Bank'" % scene_path)
	var bank_mi := bank_node as MeshInstance3D
	var bank_mat := _shader_material(t, bank_mi, GROUND_SHADER, "Bank material") if bank_mi != null else null

	if area_data.has("far_bank"):
		var far_node := _find_node_named(area, "FarBank")
		t.assert_true(far_node is MeshInstance3D, "%s must have a MeshInstance3D named 'FarBank'" % scene_path)
		var far_mi := far_node as MeshInstance3D
		_shader_material(t, far_mi, GROUND_SHADER, "FarBank material") if far_mi != null else null

	# 2) One Boulder_<n> per json 'boulders' entry, each with the rock shader.
	var want_boulders: Array = area_data.get("boulders", [])
	var boulders: Array[MeshInstance3D] = []
	_find_by_prefix(area, "Boulder_", boulders)
	t.assert_true(
		boulders.size() == want_boulders.size(),
		"%s must have %d Boulder_ children (got %d)" % [scene_path, want_boulders.size(), boulders.size()]
	)
	for b in boulders:
		_shader_material(t, b, ROCK_SHADER, b.name + " material")

	# 3) When the json lists 'stones', one Stone_<n> per entry with the rock
	#    shader; a missing list passes (no count assertion), but any Stone_
	#    node still has to carry the rock shader.
	var stones: Array[MeshInstance3D] = []
	_find_by_prefix(area, "Stone_", stones)
	if area_data.has("stones"):
		var want_stones: Array = area_data.get("stones", [])
		t.assert_true(
			stones.size() == want_stones.size(),
			"%s must have %d Stone_ children (got %d)" % [scene_path, want_stones.size(), stones.size()]
		)
	for s in stones:
		_shader_material(t, s, ROCK_SHADER, s.name + " material")

	# 4) The ground shader's texel_density parameter equals look.ground_texel_density.
	var look := _load_json(t, "res://data/look.json")
	if bank_mat != null and not look.is_empty():
		var want_density := float(look.get("ground_texel_density", 0.0))
		var got_density: Variant = bank_mat.get_shader_parameter("texel_density")
		t.assert_true(
			(got_density is float or got_density is int) and float(got_density) > 0.0,
			"Bank shader must expose a numeric texel_density (got %s)" % str(got_density)
		)
		if got_density is float or got_density is int:
			t.assert_true(
				absf(float(got_density) - want_density) <= 0.0001,
				"Bank shader texel_density must equal look.ground_texel_density (%.3f vs %.3f)" % [float(got_density), want_density]
			)

	# 5) Season tint: apply_season_palette() must retint Bank (and FarBank)
	#    through the shader's base_color parameter.
	var clk := root.get_node_or_null("Clock")
	t.assert_true(clk != null, "Clock autoload must be in the tree for the season tint test")
	if clk != null:
		var prev_season: String = clk.season_id
		var seasons_data := _load_json(t, "res://data/seasons.json")
		t.assert_true(area.has_method("apply_season_palette"), "%s must implement apply_season_palette()" % scene_path)
		for raw in seasons_data.get("seasons", []):
			var season: Dictionary = raw
			var sid := str(season.get("id", ""))
			t.assert_true(season.has("bank_color"), "season '%s' in data/seasons.json must have 'bank_color'" % sid)
			if not season.has("bank_color"):
				continue
			clk.season_id = sid
			if area.has_method("apply_season_palette"):
				area.call("apply_season_palette")
			var bank_col := _arr_color(season["bank_color"])
			var far_col := bank_col.darkened(0.15)
			# Re-read the overrides after each palette pass: a valid
			# apply_season_palette() may re-create the ShaderMaterials.
			_assert_ground_tint(t, area, "Bank", bank_col, scene_path, sid)
			if area_data.has("far_bank"):
				_assert_ground_tint(t, area, "FarBank", far_col, scene_path, sid)
		clk.season_id = prev_season

	area.free()


## Re-fetch `node_name`'s override and assert its base_color equals `expected`.
## Fails (rather than skips) when the node, the ShaderMaterial or the tint is
## missing; the shader resource path itself is check 1's job.
func _assert_ground_tint(t, area: Node, node_name: String, expected: Color, scene_path: String, sid: String) -> void:
	var mi := _find_node_named(area, node_name) as MeshInstance3D
	if mi == null:
		t.assert_true(false, "%s must have a MeshInstance3D named '%s' for the season tint check" % [scene_path, node_name])
		return
	var mo: Variant = mi.material_override
	if not (mo is ShaderMaterial):
		t.assert_true(false, "%s %s material for season %s must be a ShaderMaterial (got %s)" % [scene_path, node_name, sid, type_string(typeof(mo))])
		return
	_assert_rgb_eq(t, _param_rgb(mo as ShaderMaterial, "base_color"), expected,
		"%s %s base_color for season %s" % [scene_path, node_name, sid])


func test_stream_ground_and_rocks(t) -> void:
	_check_area(t, STREAM_SCENE, "stream")


func test_pond_ground_and_rocks(t) -> void:
	_check_area(t, POND_SCENE, "pond")


func test_hub_ground_and_rocks(t) -> void:
	_check_area(t, HUB_SCENE, "hub")
