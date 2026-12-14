extends RefCounted
# Failing tests for the new area 'stream2' (m8): area json with a terrain block
# pointing at the baked model + heightmap, three water bodies, a stream2.tscn
# built on that terrain with a spit spawn and water planes, and hub signposts.
# These tests fail while data/areas/stream2.json and game/scenes/stream2.tscn
# do not exist.
# GODOT axes: x right (downstream), y up, z toward the camera. SPEC.md is in
# Blender axes: Godot (x, y, z) = Blender (x, z, -y), so the spawn socket
# Blender (2.5, -5.0, 0.25) is Godot (2.5, 0.25, 5.0).

const MODEL_PATH := "res://game/assets/models/stream_area_01_terrain.glb"
const HEIGHT_PATH := "res://data/areas/stream2_height.json"
const SCENE_PATH := "res://game/scenes/stream2.tscn"


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


func _load_area(t, area_id: String) -> Dictionary:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return {}
	var area: Dictionary = g.load_area(area_id)
	t.assert_true(not area.is_empty(), "Game.load_area('%s') must return a non-empty area" % area_id)
	return area


func _json_file(t, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


func _has_mesh_instance(node: Node) -> bool:
	if node is MeshInstance3D:
		return true
	for c in node.get_children():
		if _has_mesh_instance(c):
			return true
	return false


# 1) The area json exists and points at the baked terrain, and the bake is current.
func test_stream2_area_has_current_terrain_bake(t) -> void:
	var area := _load_area(t, "stream2")
	if area.is_empty():
		return
	var terrain: Variant = area.get("terrain")
	t.assert_true(terrain is Dictionary, "stream2 area must have a 'terrain' object with model and height")
	if not (terrain is Dictionary):
		return
	var d := terrain as Dictionary
	t.assert_eq(str(d.get("model", "")), MODEL_PATH, "terrain.model must be the baked terrain model")
	t.assert_eq(str(d.get("height", "")), HEIGHT_PATH, "terrain.height must be the baked heightmap")
	var height := _json_file(t, HEIGHT_PATH)
	if height.is_empty():
		return
	t.assert_eq(str(height.get("glb_sha256", "")), FileAccess.get_sha256(MODEL_PATH),
		"heightmap glb_sha256 must match the model file (the bake must be current)")


# 2) The three waters and the height grid: spit, trail, upper/riffle/lower levels.
func test_stream2_waters_and_area_geo(t) -> void:
	var area := _load_area(t, "stream2")
	if area.is_empty():
		return
	var waters: Variant = area.get("waters")
	t.assert_true(waters is Array, "stream2 area must have a 'waters' array")
	if not (waters is Array):
		return
	var ids: Array[String] = []
	for raw in waters as Array:
		if raw is Dictionary:
			ids.append(str((raw as Dictionary).get("id", "")))
	t.assert_true(
		ids.size() == 3 and ids.has("upper") and ids.has("riffle") and ids.has("lower"),
		"waters must have ids 'upper', 'riffle', 'lower' (got %s)" % str(ids)
	)
	var geo := AreaGeo.for_area(area)
	t.assert_true(geo.has_terrain(), "AreaGeo must load the stream2 heightmap")
	t.assert_near(geo.ground_y(2.5, 5.0), 0.25, 0.02, "spit ground at (2.5, 5.0) must be ~0.25")
	t.assert_near(geo.ground_y(0.0, 10.0), 1.10, 0.02, "trail terrace ground at (0, 10) must be ~1.10")
	t.assert_eq(geo.water_id(-11.5, -1.0), "upper", "(-11.5, -1.0) must be the upper run")
	t.assert_near(geo.water_level(-11.5, -1.0), 0.55, 0.001, "upper run water level must be ~0.55")
	t.assert_eq(geo.water_id(8.0, 0.0), "lower", "(8, 0) must be the lower pool")
	t.assert_near(geo.water_level(8.0, 0.0), 0.0, 0.001, "lower pool water level must be ~0.0")
	t.assert_eq(geo.water_id(-3.4, -0.5), "riffle", "(-3.4, -0.5) must be the riffle")
	var riffle_level := geo.water_level(-3.4, -0.5)
	t.assert_true(
		riffle_level >= 0.2 and riffle_level <= 0.4,
		"riffle water level at (-3.4, -0.5) must be in [0.2, 0.4] (got %s)" % str(riffle_level)
	)
	t.assert_true(is_nan(geo.water_level(0.0, 10.0)), "the trail terrace (0, 10) must have no water (NAN)")


# 3) The scene: terrain model, three water planes at the right heights, no old
# stream-style Bank/FarBank/Water children, angler on the spit.
func test_stream2_scene_terrain_waters_and_spawn(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(SCENE_PATH) as PackedScene
	t.assert_true(scene != null, "%s must load" % SCENE_PATH)
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % SCENE_PATH)
	if area == null:
		return
	root.add_child(area)

	var terrain := area.get_node_or_null("Terrain")
	t.assert_true(terrain != null, "stream2 scene must have a child named 'Terrain'")
	if terrain != null:
		t.assert_true(_has_mesh_instance(terrain), "Terrain must contain at least one MeshInstance3D")
	for banned in ["Bank", "FarBank", "Water"]:
		t.assert_true(
			area.get_node_or_null(banned) == null,
			"stream2 scene must NOT have a child named '%s' (the old stream layout)" % banned
		)

	var expected := {"Water_upper": 0.55, "Water_riffle": 0.28, "Water_lower": 0.0}
	for node_name in expected.keys():
		var want: float = expected[node_name]
		var mi := area.get_node_or_null(String(node_name)) as MeshInstance3D
		t.assert_true(mi != null, "stream2 scene must have a MeshInstance3D child '%s'" % node_name)
		if mi == null or mi.mesh == null:
			continue
		var top := mi.global_position.y + mi.mesh.get_aabb().size.y * 0.5
		t.assert_near(top, want, 0.03, "%s top surface must be ~%.2f" % [node_name, want])

	var angler: Variant = area.get("_angler")
	t.assert_true(angler is Node3D, "stream2 scene must spawn an angler (_angler)")
	if angler is Node3D:
		var p := (angler as Node3D).global_position
		t.assert_near(p.x, 2.5, 0.05, "angler x must be ~2.5 (on the spit)")
		t.assert_near(p.z, 5.0, 0.05, "angler z must be ~5.0 (on the spit)")
		t.assert_near(p.y, 0.25, 0.03, "angler y must be ~0.25 (spit top)")
	area.free()


# 4) Signposts: town points at stream2 (the retired hub is gone), and stream2
# points back at town.
func test_stream2_signposts_link_town_and_back(t) -> void:
	var town := _json_file(t, "res://data/areas/town.json")
	var found := false
	if not town.is_empty():
		for raw in town.get("signposts", []):
			if raw is Dictionary and str((raw as Dictionary).get("target_area", "")) == "stream2":
				t.assert_eq(
					str((raw as Dictionary).get("target_scene", "")), SCENE_PATH,
					"the town signpost to stream2 must target %s" % SCENE_PATH
				)
				found = true
	t.assert_true(found, "data/areas/town.json must have a signpost with target_area 'stream2'")

	var area := _load_area(t, "stream2")
	var back := false
	if not area.is_empty():
		for raw in area.get("signposts", []):
			if raw is Dictionary and str((raw as Dictionary).get("target_area", "")) == "town":
				back = true
	t.assert_true(back, "stream2 must have a signpost with target_area 'town' (its old hub exit was removed 2026-12-13)")


# 5) The retired areas are really gone: no stream.json / hub.json in data/areas
# and no stream.tscn / hub.tscn in game/scenes (the "stream" ecology data in
# species.json / hatches.json stays).
func test_retired_stream_and_hub_files_are_gone(t) -> void:
	for path in [
			"res://data/areas/stream.json",
			"res://data/areas/hub.json",
			"res://game/scenes/stream.tscn",
			"res://game/scenes/hub.tscn",
	]:
		t.assert_true(not FileAccess.file_exists(path) and not ResourceLoader.exists(path),
				"the retired file %s must be deleted" % path)
	var species := _json_file(t, "res://data/species.json")
	var stream_species := 0
	for raw in species.get("species", []):
		if raw is Dictionary and str((raw as Dictionary).get("area_id", "")) == "stream":
			stream_species += 1
	t.assert_true(stream_species >= 6, "species.json must keep the 'stream' ecology (%d species)" % stream_species)
	var hatches := _json_file(t, "res://data/hatches.json")
	var stream_hatches := 0
	for raw in hatches.get("hatches", []):
		if raw is Dictionary and str((raw as Dictionary).get("area_id", "")) == "stream":
			stream_hatches += 1
	t.assert_true(stream_hatches >= 1, "hatches.json must keep the 'stream' ecology hatches")