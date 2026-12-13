extends RefCounted
# Failing tests for the new Cedar Town area 'town' (T1): area json + baked terrain + heightmap,
# the pond wading contract, the town.tscn scene, and the project-wide import defaults for sprites.
# These tests fail cleanly while data/areas/town.json, data/areas/town_height.json,
# game/assets/models/cedar_town_terrain.* and game/scenes/town.tscn do not exist yet.
#
# AXES: the town layout and kit sockets are in Blender axes (+x east, +y north, +z up);
# Godot is (x, z, -y) (+x east, +y up, +z south toward the camera). So
#   Blender spawn_angler (-35.56, 0.9, 0.3)   -> Godot (-35.56, 0.30, -0.90)
#   Blender pond deep centre (-35.62, -6.66)  -> Godot (-35.62, 6.66)
#   Blender L12 pad (-20.21, 7.11)            -> Godot (-20.21, -7.11)
#   Blender NW shrine (-37.89, 18.18, 1.64)   -> Godot (-37.89, 1.64, -18.18)

const TOWN_GLB := "res://game/assets/models/cedar_town_terrain.glb"
const TOWN_KIT := "res://game/assets/models/cedar_town_terrain.kit.json"
const TOWN_SOURCE := "res://game/assets/models/cedar_town_terrain.source.json"
const TOWN_HEIGHT := "res://data/areas/town_height.json"
const TOWN_SCENE := "res://game/scenes/town.tscn"

const SPAWN := Vector3(-35.56, 0.30, -0.90)   # Godot coords, from the kit spawn_angler socket
const SPEED := 3.0
const DT := 1.0 / 60.0


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


# Game.load_area() also applies the area's SceneLook overrides; loading 'stream' again
# puts the look back to the reference area so one test cannot leak into another.
func _restore_stream(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g != null:
		g.call("load_area", "stream")


func _load_area(t, area_id: String) -> Dictionary:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return {}
	var area: Dictionary = g.call("load_area", area_id)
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


# 1) The area json and the terrain bake: model + height paths, kit and source stamps,
# heightmap grid, the 120 m bounds square and the spawn socket.
func test_town_area_and_terrain_bake(t) -> void:
	var area := _load_area(t, "town")
	if area.is_empty():
		_restore_stream(t)
		return
	t.assert_eq(str(area.get("id", "")), "town", "the town area id must be 'town'")
	t.assert_eq(str(area.get("name", "")), "Cedar Town", "the town area name must be 'Cedar Town'")
	var terrain: Variant = area.get("terrain")
	t.assert_true(terrain is Dictionary, "town area must have a 'terrain' object with model and height")
	if terrain is Dictionary:
		var d := terrain as Dictionary
		t.assert_eq(str(d.get("model", "")), TOWN_GLB, "terrain.model must be the baked town terrain model")
		t.assert_eq(str(d.get("height", "")), TOWN_HEIGHT, "terrain.height must be the baked town heightmap")
	t.assert_true(FileAccess.file_exists(TOWN_KIT), "%s must exist (the bake's kit stamp)" % TOWN_KIT)
	t.assert_true(FileAccess.file_exists(TOWN_SOURCE), "%s must exist (the bake's source stamp)" % TOWN_SOURCE)

	var height := _json_file(t, TOWN_HEIGHT)
	if not height.is_empty():
		t.assert_eq(str(height.get("format", "")), "tenkara-heightmap-1", "town heightmap must use format tenkara-heightmap-1")
		t.assert_near(float(height.get("cell", 0.0)), 0.5, 0.0001, "town heightmap cell must be 0.5 m")
		t.assert_eq(int(height.get("nx", 0)), 241, "town heightmap nx must be 241")
		t.assert_eq(int(height.get("nz", 0)), 241, "town heightmap nz must be 241")
		t.assert_eq(str(height.get("glb_sha256", "")), FileAccess.get_sha256(TOWN_GLB),
			"heightmap glb_sha256 must match the model file (the bake must be current)")
	var bounds: Variant = area.get("bounds")
	t.assert_true(bounds is Dictionary, "town area must carry a 'bounds' box (the 120 m square)")
	if bounds is Dictionary:
		var b := bounds as Dictionary
		t.assert_near(float(b.get("min_x", 0.0)), -60.0, 0.001, "bounds min_x must be -60.0")
		t.assert_near(float(b.get("max_x", 0.0)), 60.0, 0.001, "bounds max_x must be 60.0")
		t.assert_near(float(b.get("min_z", 0.0)), -60.0, 0.001, "bounds min_z must be -60.0")
		t.assert_near(float(b.get("max_z", 0.0)), 60.0, 0.001, "bounds max_z must be 60.0")
	var sp: Variant = area.get("spawn")
	t.assert_true(sp is Array and (sp as Array).size() == 3, "town area must carry a spawn [x, y, z]")
	if sp is Array and (sp as Array).size() == 3:
		var s := sp as Array
		t.assert_near(float(s[0]), SPAWN.x, 0.03, "town spawn x must be ~-35.56")
		t.assert_near(float(s[1]), SPAWN.y, 0.03, "town spawn y must be ~0.30")
		t.assert_near(float(s[2]), SPAWN.z, 0.03, "town spawn z must be ~-0.90")
		# The spawn must also match the kit's spawn_angler socket converted Blender -> Godot.
		var kit := _json_file(t, TOWN_KIT)
		if not kit.is_empty():
			var sockets: Variant = kit.get("sockets")
			var socket := {}
			if sockets is Dictionary and (sockets as Dictionary).has("spawn_angler"):
				socket = (sockets as Dictionary)["spawn_angler"] as Dictionary
			var at: Variant = socket.get("at")
			t.assert_true(at is Array and (at as Array).size() == 3,
				"%s must have a spawn_angler socket with an 'at' [x, y, z]" % TOWN_KIT)
			if at is Array and (at as Array).size() == 3:
				var a := at as Array
				var want := Vector3(float(a[0]), float(a[2]), -float(a[1]))  # Godot (bx, bz, -by)
				t.assert_near(float(s[0]), want.x, 0.03, "spawn x must match the kit spawn_angler socket (converted)")
				t.assert_near(float(s[1]), want.y, 0.03, "spawn y must match the kit spawn_angler socket (converted)")
				t.assert_near(float(s[2]), want.z, 0.03, "spawn z must match the kit spawn_angler socket (converted)")
	_restore_stream(t)


# 2) Waters and wading: the pond at level 0.0, the height grid under the square / spawn /
# L12 pad / shrine, the impassable pond centre, the wade contract, and walk_step on real ground.
func test_town_geo_waters_and_wading(t) -> void:
	var area := _load_area(t, "town")
	if area.is_empty():
		_restore_stream(t)
		return
	var waters: Variant = area.get("waters")
	t.assert_true(waters is Array, "town area must have a 'waters' array")
	var found_pond := false
	if waters is Array:
		for raw in waters as Array:
			if raw is Dictionary and str((raw as Dictionary).get("id", "")) == "pond":
				found_pond = true
				t.assert_near(float((raw as Dictionary).get("level", NAN)), 0.0, 0.001,
					"the pond water level must be 0.0")
	t.assert_true(found_pond, "town waters must include a body with id 'pond'")

	var geo := AreaGeo.for_area(area)
	t.assert_true(geo.has_terrain(), "AreaGeo must load the town heightmap")
	t.assert_near(geo.ground_y(0.0, 0.0), 0.30, 0.03, "town square ground at (0, 0) must be ~0.30")
	t.assert_near(geo.ground_y(-35.56, -0.90), 0.30, 0.03, "ground under the spawn must be ~0.30")
	t.assert_near(geo.ground_y(-20.21, -7.11), 0.40, 0.04, "ground under the L12 pad must be ~0.40")
	t.assert_near(geo.ground_y(-37.89, -18.18), 1.64, 0.05, "ground under the NW shrine must be ~1.64")

	t.assert_eq(geo.water_id(-35.62, 6.66), "pond", "the pond deep centre (-35.62, 6.66) must be the 'pond'")
	t.assert_near(geo.water_level(-35.62, 6.66), 0.0, 0.001, "the pond surface must be at level 0.0")
	t.assert_true(geo.depth(-35.62, 6.66) > 0.55,
		"the pond centre must be deeper than the wading limit (> 0.55 m): %s" % str(geo.depth(-35.62, 6.66)))
	t.assert_true(is_nan(geo.water_level(0.0, 0.0)), "the town square (0, 0) must have no water (NAN)")

	t.assert_true(geo.has_method("wadeable_summary"),
		"AreaGeo needs wadeable_summary(spawn) for the wade contract")
	if geo.has_method("wadeable_summary"):
		var summary: Variant = geo.call("wadeable_summary", SPAWN)
		t.assert_true(summary is Dictionary, "wadeable_summary must return a Dictionary for the town spawn")
		if summary is Dictionary:
			var s := summary as Dictionary
			t.assert_true(int(s.get("reachable_wadeable_cells", 0)) >= 400,
				"the town spawn must reach >= 400 bank-connected wadeable cells (got %s)" % str(s.get("reachable_wadeable_cells", 0)))
			t.assert_true(float(s.get("max_wade_depth", 99.0)) <= 0.551,
				"reachable wading must stay at most ~0.55 m deep (got %s)" % str(s.get("max_wade_depth", 99.0)))

	# Walk east from the spawn: 60 frames at 3.0 m/s = 3.0 m, x must pass -33.0 on flat ground.
	var bounds: Dictionary = area.get("bounds", {}) as Dictionary
	var wade: Dictionary = area.get("wade_bounds", {}) as Dictionary
	var pos := SPAWN
	for _i in 60:
		pos = Angler.walk_step(pos, Vector2(1.0, 0.0), SPEED, DT, geo, bounds, wade)
	t.assert_true(pos.x > -33.0, "walking east 60 frames must advance past x -33.0 (got %s)" % str(pos.x))
	t.assert_near(pos.y, 0.30, 0.04, "walking east from the spawn: y must stay ~0.30")

	# Walk south from (-38.0, 0.30, 3.0) toward the pond: 180 frames must enter wet shallows
	# and stop before the water gets deeper than the wading limit.
	var entered_wet := false
	pos = Vector3(-38.0, 0.30, 3.0)
	for _i in 180:
		pos = Angler.walk_step(pos, Vector2(0.0, 1.0), SPEED, DT, geo, bounds, wade)
		var d := geo.depth(pos.x, pos.z)
		if d > 0.05:
			entered_wet = true
	t.assert_true(entered_wet, "walking south from (-38.0, 3.0) must enter the pond's wet shallows")
	var final_depth := geo.depth(pos.x, pos.z)
	t.assert_true(is_finite(final_depth) and final_depth <= 0.56,
		"walking south must stop in shallows no deeper than 0.56 m (got %s)" % str(final_depth))
	_restore_stream(t)


# 3) The town scene: terrain + Water_pond + angler and no old stream-style boxes;
# the hub area keeps its bank, props, shopkeeper and signposts.
func test_town_scene_and_old_hub_intact(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(TOWN_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % TOWN_SCENE)
	if scene != null:
		var area := scene.instantiate() as Node3D
		t.assert_true(area != null, "%s must instantiate" % TOWN_SCENE)
		if area != null:
			root.add_child(area)
			var terrain := area.get_node_or_null("Terrain")
			t.assert_true(terrain != null, "the town scene must have a child named 'Terrain'")
			if terrain != null:
				t.assert_true(_has_mesh_instance(terrain), "Terrain must contain at least one MeshInstance3D")
			var mi := area.get_node_or_null("Water_pond") as MeshInstance3D
			t.assert_true(mi != null, "the town scene must have a MeshInstance3D child 'Water_pond'")
			if mi != null and mi.mesh != null:
				var top := mi.global_position.y + mi.mesh.get_aabb().size.y * 0.5
				t.assert_near(top, 0.0, 0.03, "the Water_pond top surface must be ~0.0")
			for banned in ["Bank", "FarBank", "Water"]:
				t.assert_true(area.get_node_or_null(banned) == null,
					"the town scene must NOT have a child named '%s' (the old stream layout)" % banned)
			var angler: Variant = area.get("_angler")
			t.assert_true(angler is Node3D, "the town scene must spawn an angler (_angler)")
			if angler is Node3D:
				var p := (angler as Node3D).global_position
				t.assert_near(p.x, SPAWN.x, 0.05, "town angler x must be ~-35.56")
				t.assert_near(p.y, SPAWN.y, 0.05, "town angler y must be ~0.30")
				t.assert_near(p.z, SPAWN.z, 0.05, "town angler z must be ~-0.90")
			area.free()

	var hub := _load_area(t, "hub")
	if not hub.is_empty():
		var bank: Variant = hub.get("bank")
		t.assert_true(bank is Dictionary and not (bank as Dictionary).is_empty(),
			"the hub must still have a 'bank' box")
		var props: Variant = hub.get("props")
		t.assert_true(props is Array and not (props as Array).is_empty(),
			"the hub must still have 'props'")
		var npcs: Variant = hub.get("npcs")
		t.assert_true(npcs is Array and (npcs as Array).has("shopkeeper"),
			"the hub must still have the 'shopkeeper' npc (got %s)" % str(npcs))
		var targets: Array[String] = []
		for raw in hub.get("signposts", []):
			if raw is Dictionary:
				targets.append(str((raw as Dictionary).get("target_area", "")))
		t.assert_true(targets.has("stream"), "the hub must still have a signpost to 'stream' (got %s)" % str(targets))
		t.assert_true(targets.has("pond"), "the hub must still have a signpost to 'pond' (got %s)" % str(targets))
	_restore_stream(t)


# 4) Project import defaults (lossless, no mipmaps for the pixel-art sprites) and the
# Sprite3D contract: NEAREST filtering, alpha-cut discarding, ppu -> pixel_size.
func test_import_defaults_and_sprite3d_contract(t) -> void:
	var f := FileAccess.open("res://project.godot", FileAccess.READ)
	t.assert_true(f != null, "project.godot must be readable")
	if f == null:
		return
	var text := f.get_as_text()
	for wanted in [
			'"detect_3d/compress_to": 0',
			'"compress/mode": 0',
			'"mipmaps/generate": false',
			'"process/fix_alpha_border": true',
	]:
		t.assert_true(text.contains(wanted),
			"project.godot importer_defaults must contain %s" % wanted)

	var root := (Engine.get_main_loop() as SceneTree).root
	var c := CharacterSprite.new()
	root.add_child(c)
	c.setup("angler")
	t.assert_eq(c.texture_filter, BaseMaterial3D.TEXTURE_FILTER_NEAREST,
		"CharacterSprite must sample its frames with NEAREST filtering")
	t.assert_eq(c.alpha_cut, SpriteBase3D.ALPHA_CUT_DISCARD,
		"CharacterSprite must cut its alpha with DISCARD")

	# A manifest with ppu 64 and no pixel_size / world_height_m must give pixel_size 1/64.
	var tmp_dir := "user://tmp_town_test_char"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tmp_dir))
	var src_tex := load("res://game/assets/characters/angler/idle_front_0.png") as Texture2D
	t.assert_true(src_tex != null, "angler idle_front_0.png must load")
	var manifest := {
		"name": "ppu64_probe",
		"cell": [64, 64],
		"anchor": [32, 62],
		"ppu": 64,
		"views": ["front"],
		"anims": {"idle": {"frames": 1, "fps": 4, "loop": true}},
	}
	var mf := FileAccess.open(tmp_dir + "/manifest.json", FileAccess.WRITE)
	if mf != null:
		mf.store_string(JSON.stringify(manifest))
		mf.close()
	var c2 := CharacterSprite.new()
	root.add_child(c2)
	if src_tex != null and FileAccess.file_exists(tmp_dir + "/manifest.json"):
		var img: Image = src_tex.get_image().duplicate()
		img.save_png(tmp_dir + "/idle_front_0.png")
		c2.setup_from_dir(tmp_dir)
		t.assert_near(c2.pixel_size, 0.015625, 0.000001,
			"a ppu-64 manifest with no pixel_size must give pixel_size 1/64 (0.015625)")
	# Clean up the temporary user:// files.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_dir + "/idle_front_0.png"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_dir + "/manifest.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_dir))
	c.queue_free()
	c2.queue_free()
