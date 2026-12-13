extends RefCounted
# Failing tests for the Cedar Town 64 px/m ground tile pass (m15-town-tiles, Pillar 3
# "a diorama at dawn"). These tests fail cleanly while data/palette_master.gpl lacks the
# tile colours, game/assets/textures/tiles/*.png (installed by tools/tile-install) and
# game/shaders/terrain_tile.gdshader do not exist yet, while data/areas/town.json still
# lacks a terrain.tiles map. They also guard the regression contract: stream2 and the hub
# keep their existing ground shaders (the new town tile shader must not leak into them).
#
# AXES note: unchanged from test_area_town.gd — Blender (+x east, +y north, +z up) ->
# Godot (x, z, -y). Not relevant here except that tile art faces the same way as the
# terrain bake.

const TILE_DIR := "res://game/assets/textures/tiles/"
const TOWN_SCENE := "res://game/scenes/town.tscn"
const TERRAIN_SHADER_PATH := "res://game/shaders/terrain_tile.gdshader"
const GROUND_SHADER_PATH := "res://game/shaders/ground.gdshader"

# The 10 tile images the town terrain is painted with, all 64x64 px = 1 m at 64 px/m.
const TILE_NAMES := [
	"grass_a", "grass_b", "road_dirt_a", "road_dirt_b", "road_cobble",
	"plaza_flag", "lot_pad", "shore_mud", "rock_face", "pond_bed",
]

# The 7 town terrain surfaces (the glb's 7 materials, in surface order) and the
# tile_a each one must be mapped to by terrain_tile.gdshader.
const SURFACE_NAMES := ["grass", "road", "plaza", "pad", "shore", "rock", "bed"]
const SURFACE_TILE_A := ["grass_a", "road_dirt_a", "plaza_flag", "lot_pad", "shore_mud", "rock_face", "pond_bed"]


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


func _text_file(t, path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return ""
	return f.get_as_text()


# All RGB8 keys of data/palette_master.gpl (one "r g b\tname" line per colour).
# Returns {} (with a failed assert) when the file is missing or empty.
func _master_palette(t) -> Dictionary:
	var keys := {}
	var text := _text_file(t, "res://data/palette_master.gpl")
	if text == "":
		return keys
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var first := line.unicode_at(0)
		if first < 0x30 or first > 0x39:  # only lines starting with a digit are colours
			continue
		var parts: Array = []
		for p in line.split(" ", false):
			if p != "":
				parts.append(p)
		if parts.size() < 3:
			continue
		var r := int(parts[0])
		var g := int(parts[1])
		var b := int(parts[2])
		keys[r * 65536 + g * 256 + b] = true
	return keys


func _first_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return node as MeshInstance3D
	for c in node.get_children():
		var found := _first_mesh_instance(c)
		if found != null:
			return found
	return null


func _all_mesh_instances(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_all_mesh_instances(c, out)


func _shader_path_of(mat: Material) -> String:
	if mat is ShaderMaterial:
		return (mat as ShaderMaterial).shader.resource_path
	return ""


# 1) The 10 town tiles are installed losslessly and every pixel is a master-palette
# colour: files exist (png + png.import + source.json stamped by tools/tile-install),
# the import is lossless with no mipmaps, the images are 64x64 and fully opaque, and
# no pixel invents a colour outside data/palette_master.gpl.
func test_ten_tiles_installed_lossless_and_in_master_palette(t) -> void:
	var palette := _master_palette(t)
	t.assert_true(palette.size() >= 60,
		"the master palette must hold at least 60 colours (got %d)" % palette.size())

	for tile: String in TILE_NAMES:
		var base := TILE_DIR + tile + ".png"
		t.assert_true(FileAccess.file_exists(base), "%s must be installed" % base)
		t.assert_true(FileAccess.file_exists(base + ".import"), "%s.import must be installed" % base)
		var src_path := base.replace(".png", ".source.json")
		t.assert_true(FileAccess.file_exists(src_path), "%s must exist (the tile-install stamp)" % src_path)
		if not FileAccess.file_exists(base):
			continue

		var imp_text := _text_file(t, base + ".import")
		if imp_text != "":
			t.assert_true(imp_text.contains("compress/mode=0"),
				"%s.import must be lossless (compress/mode=0)" % tile)
			t.assert_true(imp_text.contains("mipmaps/generate=false"),
				"%s.import must not generate mipmaps (mipmaps/generate=false)" % tile)

		var src_text := _text_file(t, src_path)
		if src_text != "":
			var parsed: Variant = JSON.parse_string(src_text)
			t.assert_true(parsed is Dictionary, "%s must parse to a JSON object" % src_path)
			if parsed is Dictionary:
				t.assert_eq(str((parsed as Dictionary).get("installed_by", "")), "tools/tile-install",
					"%s must record installed_by == 'tools/tile-install'" % tile)

		var tex := load(base) as Texture2D
		t.assert_true(tex != null, "%s must load as a Texture2D" % tile)
		if tex == null:
			continue
		var img: Image = tex.get_image()
		t.assert_true(img != null, "%s must give an image" % tile)
		if img == null:
			continue
		t.assert_eq(img.get_width(), 64, "%s must be 64 px wide (1 m at 64 px/m)" % tile)
		t.assert_eq(img.get_height(), 64, "%s must be 64 px tall (1 m at 64 px/m)" % tile)
		if img.get_width() != 64 or img.get_height() != 64:
			continue
		for y in 64:
			for x in 64:
				var c := img.get_pixel(x, y)
				if int(c.a8) != 255:
					t.assert_true(false, "%s pixel (%d,%d) must be fully opaque (a8=255, got %d)"
						% [tile, x, y, int(c.a8)])
					break
				var key := int(c.r8) * 65536 + int(c.g8) * 256 + int(c.b8)
				if not palette.has(key):
					t.assert_true(false,
						"%s pixel (%d,%d) colour (%d,%d,%d) is not in the master palette"
						% [tile, x, y, int(c.r8), int(c.g8), int(c.b8)])
					break


# 2) The town terrain maps its 7 surfaces to the tile shader in ONE draw call each:
# terrain.tiles covers all 7 surface names, the baked model arrives as a single
# MeshInstance3D with 7 surfaces, and every surface override is a terrain_tile.gdshader
# ShaderMaterial with the right tile_a (plus patch_b / inner_radius / triplanar flags).
# The shader must sample nearest/repeat and must not blend tile RGB colours with mix().
func test_town_terrain_maps_seven_materials_in_one_draw_call_each(t) -> void:
	var area := _load_area(t, "town")
	if area.is_empty():
		_restore_stream(t)
		return
	var terrain: Variant = area.get("terrain")
	t.assert_true(terrain is Dictionary, "town area must have a 'terrain' object")
	if terrain is Dictionary:
		var tiles: Variant = (terrain as Dictionary).get("tiles")
		t.assert_true(tiles is Dictionary,
			"town terrain must have a 'tiles' Dictionary mapping the 7 surface names to tiles")
		if tiles is Dictionary:
			for surface_name in SURFACE_NAMES:
				t.assert_true((tiles as Dictionary).has(surface_name),
					"terrain.tiles must cover surface '%s'" % surface_name)

	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(TOWN_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % TOWN_SCENE)
	if scene == null:
		_restore_stream(t)
		return
	var area_node := scene.instantiate() as Node3D
	t.assert_true(area_node != null, "%s must instantiate" % TOWN_SCENE)
	if area_node == null:
		_restore_stream(t)
		return
	root.add_child(area_node)

	var terrain_node := area_node.get_node_or_null("Terrain")
	t.assert_true(terrain_node != null, "the town scene must have a child named 'Terrain'")
	if terrain_node != null:
		var mesh_instances: Array = []
		_all_mesh_instances(terrain_node, mesh_instances)
		t.assert_eq(mesh_instances.size(), 1,
			"the town terrain must be ONE MeshInstance3D (7 draw calls total = 1 per material), got %d"
			% mesh_instances.size())
		if mesh_instances.size() == 1:
			var mi := mesh_instances[0] as MeshInstance3D
			t.assert_true(mi.mesh != null, "the town Terrain MeshInstance3D must have a mesh")
			if mi.mesh != null:
				t.assert_eq(mi.mesh.get_surface_count(), 7,
					"the town terrain mesh must carry exactly 7 surfaces (one per material)")
				for i in SURFACE_NAMES.size():
					if i >= mi.mesh.get_surface_count():
						break
					var want_tile: String = SURFACE_TILE_A[i]
					var mat := mi.get_surface_override_material(i)
					t.assert_true(mat is ShaderMaterial,
						"surface %d (%s) must have a ShaderMaterial override" % [i, SURFACE_NAMES[i]])
					if mat is not ShaderMaterial:
						continue
					var sm := mat as ShaderMaterial
					t.assert_eq(sm.shader.resource_path, TERRAIN_SHADER_PATH,
						"surface %d (%s) must use %s" % [i, SURFACE_NAMES[i], TERRAIN_SHADER_PATH])
					var ta: Variant = sm.get_shader_parameter("tile_a")
					t.assert_true(ta is Texture2D,
						"surface %d (%s) must load its tile_a texture" % [i, SURFACE_NAMES[i]])
					if ta is Texture2D:
						t.assert_eq((ta as Texture2D).resource_path, TILE_DIR + want_tile + ".png",
							"surface %d (%s) must map tile_a to %s" % [i, SURFACE_NAMES[i], want_tile])
					match SURFACE_NAMES[i]:
						"grass":
							t.assert_eq(sm.get_shader_parameter("use_patch_b"), true,
								"grass must use a patch_b overlay")
							var tb: Variant = sm.get_shader_parameter("tile_b")
							t.assert_true(tb is Texture2D
									and (tb as Texture2D).resource_path == TILE_DIR + "grass_b.png",
								"grass tile_b must be grass_b")
						"road":
							t.assert_eq(sm.get_shader_parameter("use_patch_b"), true,
								"road must use a patch_b overlay")
							var rb: Variant = sm.get_shader_parameter("tile_b")
							t.assert_true(rb is Texture2D
									and (rb as Texture2D).resource_path == TILE_DIR + "road_dirt_b.png",
								"road tile_b must be road_dirt_b")
							t.assert_eq(sm.get_shader_parameter("use_inner_radius"), true,
								"road must use an inner cobble radius")
							var ri: Variant = sm.get_shader_parameter("tile_inner")
							t.assert_true(ri is Texture2D
									and (ri as Texture2D).resource_path == TILE_DIR + "road_cobble.png",
								"road tile_inner must be road_cobble")
						"rock":
							t.assert_eq(sm.get_shader_parameter("use_triplanar"), true,
								"rock must sample triplanar")

	# The shader itself: nearest + repeat on the tile texture uniforms, and no mix() of
	# tile RGB colours (that would invent colours outside the master palette).
	var shader_text := _text_file(t, TERRAIN_SHADER_PATH)
	if shader_text != "":
		t.assert_true(shader_text.contains("filter_nearest"),
			"%s must sample its tile textures with filter_nearest" % TERRAIN_SHADER_PATH)
		t.assert_true(shader_text.contains("repeat_enable"),
			"%s must set repeat_enable on its tile texture uniforms" % TERRAIN_SHADER_PATH)
		for raw_line in shader_text.split("\n"):
			var line := raw_line.strip_edges()
			if line.begins_with("uniform") and line.contains("sampler2D"):
				t.assert_true(line.contains("filter_nearest"),
					"%s: texture uniform '%s' must declare filter_nearest" % [TERRAIN_SHADER_PATH, line])
		t.assert_true(not shader_text.contains("mix("),
			"%s must not blend tile RGB colours with mix( (no non-palette colours invented)"
			% TERRAIN_SHADER_PATH)

	area_node.free()
	_restore_stream(t)


# 3) Regression guard: stream2 and the hub keep their existing ground shaders. The new
# terrain_tile.gdshader must not leak into the stream terrain or the hub bank. Note the
# stream2 bake's surface 0 is 'rock' (rock.gdshader); its ground surface is grass, which
# must stay on ground.gdshader.
func test_stream2_and_hub_keep_existing_ground_shaders(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root

	# stream2: Terrain surfaces stay on the old shaders, none on terrain_tile.gdshader.
	var s2_scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(s2_scene != null, "res://game/scenes/stream2.tscn must load")
	if s2_scene != null:
		var s2 := s2_scene.instantiate() as Node3D
		root.add_child(s2)
		var s2_terrain := s2.get_node_or_null("Terrain")
		t.assert_true(s2_terrain != null, "stream2 must have a child named 'Terrain'")
		if s2_terrain != null:
			var mi := _first_mesh_instance(s2_terrain)
			t.assert_true(mi != null, "stream2 Terrain must contain a MeshInstance3D")
			if mi != null:
				t.assert_eq(mi.mesh.get_surface_count(), 4,
					"the stream2 terrain must keep its 4 baked surfaces")
				var found_ground := false
				for i in mi.mesh.get_surface_count():
					var sp := _shader_path_of(mi.get_surface_override_material(i))
					t.assert_true(sp != TERRAIN_SHADER_PATH,
						"stream2 surface %d must NOT use %s" % [i, TERRAIN_SHADER_PATH])
					var orig := mi.mesh.surface_get_material(i)
					if orig != null and orig.resource_name == "grass":
						t.assert_eq(sp, GROUND_SHADER_PATH,
							"stream2's grass surface must keep ground.gdshader")
						found_ground = true
				t.assert_true(found_ground,
					"stream2 terrain must still have a grass surface on ground.gdshader")
		s2.free()

	# hub: the Bank box keeps the ground shader (its material is a material_override).
	var hub_scene := load("res://game/scenes/hub.tscn") as PackedScene
	t.assert_true(hub_scene != null, "res://game/scenes/hub.tscn must load")
	if hub_scene != null:
		var hub := hub_scene.instantiate() as Node3D
		root.add_child(hub)
		var bank := hub.get_node_or_null("Bank")
		t.assert_true(bank is MeshInstance3D, "the hub must have a MeshInstance3D child 'Bank'")
		if bank is MeshInstance3D:
			var bm := (bank as MeshInstance3D).material_override
			t.assert_true(bm is ShaderMaterial, "the hub Bank must carry a ShaderMaterial override")
			if bm is ShaderMaterial:
				t.assert_eq((bm as ShaderMaterial).shader.resource_path, GROUND_SHADER_PATH,
					"the hub Bank must keep ground.gdshader")
				t.assert_true((bm as ShaderMaterial).shader.resource_path != TERRAIN_SHADER_PATH,
					"the hub Bank must NOT use terrain_tile.gdshader")
		hub.free()

	_restore_stream(t)