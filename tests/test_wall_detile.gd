extends RefCounted
# cliff-repeat: the rock surface (tp_fieldstone, use_triplanar) of the big
# cliffs in cascade_steps / terraced_pool / reed_marsh repeats as an obvious
# 1 m grid. The opt-in fix is a use_wall_detile uniform (default false) in
# game/shaders/terrain_tile.gdshader, passed through from the area json
# terrain.tiles.<surface> like use_detile, set true for rock in the three
# cliff zones. On triplanar wall faces only it (a) shifts each 1 m-high row
# sideways by a hashed whole number of texels and (b) multiplies by a soft
# 0.82-1.08 brightness field of 2-4 m patches evaluated on the 1/64 m texel
# grid. Without the flag the output is identical. These tests fail until the
# uniform, the pass-through, the zone flags and the built materials exist.

const SHADER_PATH := "res://game/shaders/terrain_tile.gdshader"
const AREA_BASE_PATH := "res://game/scripts/area_base.gd"
const AREAS_DIR := "res://data/areas/"
const TERRAIN_TILE_SHADER := "res://game/shaders/terrain_tile.gdshader"
## The three cliff zones whose rock surface opts in to use_wall_detile.
const DETILE_ZONES := ["cascade_steps", "terraced_pool", "reed_marsh"]


func _text(t, path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return ""
	return f.get_as_text()


func _json(t, path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(_text(t, path))
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


func _area_tiles(t, area_id: String) -> Dictionary:
	var data := _json(t, AREAS_DIR + area_id + ".json")
	var terrain: Variant = data.get("terrain", null)
	if not (terrain is Dictionary):
		return {}
	var tiles: Variant = (terrain as Dictionary).get("tiles", null)
	if not (tiles is Dictionary):
		return {}
	return tiles as Dictionary


## The rock surface of each cliff zone must opt in: terrain.tiles.rock carries
## use_wall_detile true (the other rock flags stay as they are).
func test_three_zones_set_use_wall_detile_on_rock(t) -> void:
	for zone in DETILE_ZONES:
		var tiles := _area_tiles(t, zone)
		t.assert_true(not tiles.is_empty(), "%s must carry a terrain.tiles map" % zone)
		if tiles.is_empty():
			continue
		var rock: Variant = tiles.get("rock", null)
		t.assert_true(rock is Dictionary, "%s terrain.tiles must have a rock surface" % zone)
		if rock is not Dictionary:
			continue
		t.assert_eq((rock as Dictionary).get("use_wall_detile", null), true,
			"%s rock must set use_wall_detile true" % zone)
		t.assert_eq((rock as Dictionary).get("use_triplanar", null), true,
			"%s rock must keep use_triplanar true (wall detile only acts on walls)" % zone)


## No other area may set use_wall_detile anywhere (the flag is opt-in and the
## three cliff zones are the only ones that ask for it).
func test_no_other_area_sets_use_wall_detile(t) -> void:
	var dir := DirAccess.open(AREAS_DIR)
	t.assert_true(dir != null, "%s must be listable" % AREAS_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var data := _json(t, AREAS_DIR + fname)
			var terrain: Variant = data.get("terrain", null)
			if terrain is Dictionary:
				var tiles: Variant = (terrain as Dictionary).get("tiles", null)
				if tiles is Dictionary:
					var tiles_dict := tiles as Dictionary
					for surface_raw in tiles_dict.keys():
						var spec: Variant = tiles_dict[surface_raw]
						if not (spec is Dictionary):
							continue
						var spec_dict := spec as Dictionary
						if not spec_dict.has("use_wall_detile"):
							continue
						var area_id := fname.get_basename()
						t.assert_true(DETILE_ZONES.has(area_id),
							"%s (%s) must not set use_wall_detile: only the three cliff zones opt in"
							% [fname, surface_raw])
						t.assert_eq(str(surface_raw), "rock",
							"%s sets use_wall_detile on a non-rock surface" % fname)
						t.assert_eq(spec_dict.get("use_wall_detile"), true,
							"%s (%s) must set use_wall_detile true, got %s"
							% [fname, surface_raw, str(spec_dict.get("use_wall_detile"))])
		fname = dir.get_next()
	dir.list_dir_end()


## terrain_tile.gdshader declares the opt-in uniform with default false, and
## area_base passes it through from the area json flag list (like use_detile).
func test_shader_and_area_base_carry_use_wall_detile(t) -> void:
	var shader_text := _text(t, SHADER_PATH)
	t.assert_true(shader_text.contains("uniform bool use_wall_detile = false;"),
		"%s must declare 'uniform bool use_wall_detile = false;' (opt-in, default off)"
		% SHADER_PATH)

	var base_text := _text(t, AREA_BASE_PATH)
	var passthrough := false
	for raw_line in base_text.split("\n"):
		var line := raw_line.strip_edges()
		if line.begins_with("for flag: String in") and line.contains("\"use_wall_detile\""):
			passthrough = true
	t.assert_true(passthrough,
		"%s _apply_tile_materials must pass use_wall_detile through (add it to the flag list)"
		% AREA_BASE_PATH)


## Builds the ShaderMaterial area_base builds for a zone's tiles map (one
## 'rock'-named surface) and checks the override carries use_wall_detile:
## true for the three cliff zones, not true for town (the flag must not leak).
func test_zone_materials_carry_use_wall_detile(t) -> void:
	for zone in DETILE_ZONES:
		var tiles := _area_tiles(t, zone)
		t.assert_true(tiles.has("rock"), "%s must have a rock tile entry to build" % zone)
		if tiles.is_empty():
			continue
		var mat := _build_rock_material(t, tiles)
		if mat == null:
			continue
		t.assert_eq(mat.get_shader_parameter("use_wall_detile"), true,
			"%s built rock material must carry use_wall_detile true" % zone)

	# Regression: town (and every non-cliff area) must not carry the flag.
	var town_tiles := _area_tiles(t, "town")
	if not town_tiles.is_empty():
		var town_mat := _build_rock_material(t, town_tiles)
		if town_mat != null:
			t.assert_true(town_mat.get_shader_parameter("use_wall_detile") != true,
				"town rock material must NOT carry use_wall_detile (opt-in only)")


## stone-wide: the shader carries tile_a_metres (default 1.0 = identical
## output; uv divided by it before sampling tile_a/tile_b), and the wall
## detile skips its 1 m row shift when tile_a_metres > 1 so whole stones are
## never cut in half. area_base passes tile_a_metres through from the area
## json like the other float parameters.
func test_shader_and_area_base_carry_tile_a_metres(t) -> void:
	var shader_text := _text(t, SHADER_PATH)
	t.assert_true(shader_text.contains("uniform float tile_a_metres = 1.0;"),
		"%s must declare 'uniform float tile_a_metres = 1.0;' (default 1 m = identical output)"
		% SHADER_PATH)
	t.assert_true(shader_text.contains("uv / tile_a_metres"),
		"%s must divide uv by tile_a_metres before sampling tile_a/tile_b" % SHADER_PATH)
	t.assert_true(shader_text.contains("if (tile_a_metres <= 1.0)"),
		"%s must guard the wall-detile row shift with tile_a_metres <= 1.0 (no cut stones)"
		% SHADER_PATH)

	var base_text := _text(t, AREA_BASE_PATH)
	var passthrough := false
	for raw_line in base_text.split("\n"):
		var line := raw_line.strip_edges()
		if line.begins_with("if spec.has(\"tile_a_metres\"):"):
			passthrough = true
	t.assert_true(passthrough,
		"%s _apply_tile_materials must pass tile_a_metres through from the area json"
		% AREA_BASE_PATH)


## The rock surface of each cliff zone uses the 4 m wide fieldstone tile with
## tile_a_metres 4.0 (the whole point of the stone-wide job).
func test_three_zones_use_wide_tile_on_rock(t) -> void:
	for zone in DETILE_ZONES:
		var tiles := _area_tiles(t, zone)
		if tiles.is_empty():
			continue
		var rock: Variant = tiles.get("rock", null)
		t.assert_true(rock is Dictionary, "%s terrain.tiles must have a rock surface" % zone)
		if rock is not Dictionary:
			continue
		t.assert_eq((rock as Dictionary).get("tile_a", null), "tp_fieldstone_wide.png",
			"%s rock must use tp_fieldstone_wide.png" % zone)
		t.assert_eq((rock as Dictionary).get("tile_a_metres", null), 4.0,
			"%s rock must set tile_a_metres 4.0" % zone)


## The built rock materials carry tile_a_metres 4.0 for the three cliff zones;
## town (and everything else) keeps the 1.0 default.
func test_zone_materials_carry_tile_a_metres(t) -> void:
	for zone in DETILE_ZONES:
		var tiles := _area_tiles(t, zone)
		if tiles.is_empty() or not tiles.has("rock"):
			continue
		var mat := _build_rock_material(t, tiles)
		if mat == null:
			continue
		t.assert_eq(mat.get_shader_parameter("tile_a_metres"), 4.0,
			"%s built rock material must carry tile_a_metres 4.0" % zone)

	var town_tiles := _area_tiles(t, "town")
	if not town_tiles.is_empty():
		var town_mat := _build_rock_material(t, town_tiles)
		if town_mat != null:
			t.assert_true(town_mat.get_shader_parameter("tile_a_metres") != 4.0,
				"town rock material must NOT carry tile_a_metres 4.0 (wide tile is cliff-only)")


## Sloped side banks (|ny| up to 0.55, faces leaning ~20-35 deg off vertical)
## smeared stones into streaks: the wall uv was the raw world-axis projection
## (world_pos.zy / .xy), which foreshortens along the slope by h = the length
## of the horizontal normal. On use_wall_detile wall faces the shader must
## measure uv in the face's own basis (horizontal in-face dir f, steepest
## in-face dir t) so a metre of face always means a metre of texture; on
## vertical faces that reduces to the old world-axis uv exactly.
func test_shader_measures_uv_along_slope_on_wall_faces(t) -> void:
	var shader_text := _text(t, SHADER_PATH)
	t.assert_true(shader_text.contains("length(vec2(world_nrm.x, world_nrm.z))"),
		"%s wall branch must compute h = length(vec2(world_nrm.x, world_nrm.z)) (along-slope metric)" % SHADER_PATH)
	t.assert_true(shader_text.contains("vec3 f = vec3(-world_nrm.z, 0.0, world_nrm.x)"),
		"%s wall branch must use a continuous in-face horizontal axis f (no |nx|-vs-|nz| plane flip)" % SHADER_PATH)
	t.assert_true(shader_text.contains("world_pos.y / max(h, 0.001)"),
		"%s wall faces must divide the vertical uv by h (measure along the slope)" % SHADER_PATH)
	t.assert_true(shader_text.contains("(h * ny)"),
		"%s floor-branch sloped faces must divide the along-slope uv by h * ny" % SHADER_PATH)
	t.assert_true(shader_text.contains("if (use_wall_detile && use_triplanar) {"),
		"%s the slope-aware uv must be gated on use_wall_detile (other areas identical)" % SHADER_PATH)


## Mirrors AreaBase._apply_tile_materials for one 'rock' surface: a bare
## MeshInstance3D whose surface material is named "rock" goes through the real
## AreaBase code path, returning the built override ShaderMaterial (null on
## failure).
func _build_rock_material(t, tiles: Dictionary) -> ShaderMaterial:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	root.add_child(mi)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3.ZERO, Vector3.RIGHT, Vector3.FORWARD])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([
		Vector3.UP, Vector3.UP, Vector3.UP])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var named := StandardMaterial3D.new()
	named.resource_name = "rock"
	mesh.surface_set_material(0, named)
	mi.mesh = mesh

	var ab := AreaBase.new()
	ab._apply_tile_materials(root, tiles)
	ab.free()
	var over := mi.get_surface_override_material(0)
	if not (over is ShaderMaterial):
		t.assert_true(false, "built rock override must be a ShaderMaterial")
		root.free()
		return null
	var sm := over as ShaderMaterial
	t.assert_eq(sm.shader.resource_path, TERRAIN_TILE_SHADER,
		"built rock material must use %s" % TERRAIN_TILE_SHADER)
	root.free()
	return sm