extends RefCounted
# Budget test for tools/terrain-diet: the three heavy zone terrains must fit the
# primitive budget, must keep the four glTF surface material names
# (grass/shore/rock/bed — the game maps them to the terrain shaders by name),
# and data/areas/<zone>_height.json must still point at the current model file
# (glb_sha256 == sha256 of the .glb; the diet replaces the glb without rebaking,
# so only this field changes).
#
# The old flat 60,000-triangle budget is gone: the diet now keeps the `rock`
# surface's triangles and normals exactly (terrain_tile.gdshader picks its texture
# projection from the normal; slimming rock produced pale planks / chipped stones),
# so the real per-zone results are 95,130 / 123,409 / 186,380 tris and the budget
# below is each result rounded UP to the next 10,000.

const ZONES := ["terraced_pool", "cascade_steps", "reed_marsh"]
const SURFACES := ["grass", "shore", "rock", "bed"]
const BUDGETS := {"terraced_pool": 100000, "cascade_steps": 130000, "reed_marsh": 190000}


func _glb_path(zone: String) -> String:
	return "res://game/assets/models/%s_terrain.glb" % zone


func _glb_json(t, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		t.assert_true(false, "cannot open %s" % path)
		return {}
	f.get_buffer(12)  # GLB header: magic, version, total length
	var data_len := f.get_32()
	var data_type := f.get_32()
	if data_type != 0x4E4F534A:  # "JSON" chunk first
		t.assert_true(false, "%s: first chunk is not JSON" % path)
		return {}
	var text := f.get_buffer(data_len).get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		t.assert_true(false, "%s: glTF JSON does not parse" % path)
		return {}
	return parsed as Dictionary


# Triangle count of one glb: indices accessor length / 3 per primitive
# (POSITION count / 3 when a primitive has no index buffer).
func _tri_count(glb: Dictionary) -> int:
	var total := 0
	for mesh in glb.get("meshes", []):
		for prim in (mesh as Dictionary).get("primitives", []):
			var p := prim as Dictionary
			var count := -1
			if p.has("indices"):
				count = int((glb.get("accessors", []) as Array)[int(p["indices"])].get("count", -1))
			if count < 0:
				count = int((glb.get("accessors", []) as Array)[int((p.get("attributes", {}) as Dictionary).get("POSITION", -1))].get("count", -1))
			total += count / 3
	return total


# Surface (material) names used by at least one primitive.
func _surface_names(glb: Dictionary) -> Array[String]:
	var names: Array[String] = []
	var mats: Array = glb.get("materials", [])
	for mesh in glb.get("meshes", []):
		for prim in (mesh as Dictionary).get("primitives", []):
			var mi := int((prim as Dictionary).get("material", -1))
			if mi < 0 or mi >= mats.size():
				continue
			var name := str((mats[mi] as Dictionary).get("name", ""))
			if not names.has(name):
				names.append(name)
	return names


# 1) Every zone terrain fits its budget (real diet result rounded up to the next 10,000).
func test_terrain_tri_budget(t) -> void:
	for zone in ZONES:
		var glb := _glb_json(t, _glb_path(zone))
		if glb.is_empty():
			continue
		var tris := _tri_count(glb)
		var budget: int = BUDGETS[zone]
		t.assert_true(tris <= budget,
			"%s terrain must be at most %d triangles (got %d)" % [zone, budget, tris])


# 2) The four surface names (grass/shore/rock/bed) are all still present.
func test_terrain_surfaces_present(t) -> void:
	for zone in ZONES:
		var glb := _glb_json(t, _glb_path(zone))
		if glb.is_empty():
			continue
		var names := _surface_names(glb)
		for surface in SURFACES:
			t.assert_true(names.has(surface),
				"%s terrain must keep the '%s' surface (has %s)" % [zone, surface, str(names)])


# 3) The height grid's glb_sha256 matches the current model file (no stale bake).
func test_height_sha_matches_glb(t) -> void:
	for zone in ZONES:
		var hf := FileAccess.open("res://data/areas/%s_height.json" % zone, FileAccess.READ)
		if hf == null:
			t.assert_true(false, "cannot open data/areas/%s_height.json" % zone)
			continue
		var parsed: Variant = JSON.parse_string(hf.get_as_text())
		if not (parsed is Dictionary):
			t.assert_true(false, "data/areas/%s_height.json does not parse" % zone)
			continue
		var want := str((parsed as Dictionary).get("glb_sha256", ""))
		var got := FileAccess.get_sha256(_glb_path(zone))
		t.assert_eq(got, want, "%s: heightmap glb_sha256 must match the model file" % zone)