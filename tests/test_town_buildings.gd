extends RefCounted
# Failing tests for the Cedar Town T2 buildings (pillar 3 A diorama / pillar 5 walkable):
# the 11 TRELLIS building models (install + source stamp + 64 px/m texel density), the 16
# lot placements with door sockets from the terrain kit, the town.tscn Lot_/Door_ nodes
# with the triangle budget, and the lot colliders that block buildings but keep doors clear.
# These tests fail cleanly while data/areas/town.json has no 'lots', res://game/scenes/town.tscn
# has no Lot_/Door_ nodes and game/assets/models/b_*.glb are not installed yet.
#
# AXES: the terrain kit sockets are Blender (bx, by, bz); Godot is (bx, bz, -by).
# TARGET heights come from MANIFEST-buildings.md (scale the unscaled TRELLIS model so
# its height equals this value, then check the pixelified texture at 64 px/m per rule 2).

const MODELS_DIR := "res://game/assets/models/"
const TOWN_KIT := MODELS_DIR + "cedar_town_terrain.kit.json"
const TOWN_SCENE := "res://game/scenes/town.tscn"
const TEXEL_MIN := 32.0   # within 2x of 64 px/m per Pipeline Rule 2
const TEXEL_MAX := 128.0
const TRI_BUDGET := 1000000  # docs/archive/ENVIRONMENT.md budget for terrain + lots

const BUILDING_TARGET_H := {
	"b_fish_market": 5.5,
	"b_rod_shop": 7.0,
	"b_line_shop": 4.5,
	"b_fly_shop": 5.0,
	"b_house_a": 6.0,
	"b_house_b": 6.0,
	"b_house_c": 6.0,
	"b_inn_kitchen": 6.5,
	"b_outfit_shop": 5.0,
	"b_pet_store": 5.0,
	"b_museum": 6.5,
}
const BUILDING_NAMES: Array[String] = [
	"b_fish_market", "b_rod_shop", "b_line_shop", "b_fly_shop",
	"b_house_a", "b_house_b", "b_house_c",
	"b_inn_kitchen", "b_outfit_shop", "b_pet_store", "b_museum",
]

# lot -> building model and its target height (MANIFEST-buildings.md).
const SHOP_LOTS := {
	"L12": {"model": "b_fish_market", "target_h": 5.5},
	"L4": {"model": "b_rod_shop", "target_h": 7.0},
	"L5": {"model": "b_line_shop", "target_h": 4.5},
	"L6": {"model": "b_fly_shop", "target_h": 5.0},
}
const RESIDENT_LOTS: Array[String] = ["L1", "L3", "L7", "L8", "L9", "L11", "L15", "HOUSE"]
const HOUSE_MODELS: Array[String] = ["b_house_a", "b_house_b", "b_house_c"]
# lot -> building model and its target height for the former reserved (gray-box) lots.
const RESERVED_LOTS := {
	"L2": {"model": "b_inn_kitchen", "target_h": 6.5},
	"L10": {"model": "b_outfit_shop", "target_h": 5.0},
	"L13": {"model": "b_pet_store", "target_h": 5.0},
	"L14": {"model": "b_museum", "target_h": 6.5},
}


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


func _collect_mesh_instances(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_mesh_instances(c, out)


# Union of the local-space AABBs of all MeshInstance3D nodes in the scene,
# transformed into the scene root's frame (the model's local box).
func _model_aabb(root: Node) -> AABB:
	var mis: Array = []
	_collect_mesh_instances(root, mis)
	if mis.is_empty():
		return AABB()
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for raw in mis:
		var mi := raw as MeshInstance3D
		var la := mi.get_aabb()
		var xf := mi.transform
		for i in 8:
			var corner := Vector3(
				la.position.x if (i & 1) == 0 else la.end.x,
				la.position.y if (i & 2) == 0 else la.end.y,
				la.position.z if (i & 4) == 0 else la.end.z)
			var wc: Vector3 = xf * corner
			lo = lo.min(wc)
			hi = hi.max(wc)
	return AABB(lo, hi - lo)


# Biggest albedo texture side in a GLTF-generated scene (width or height, whichever is bigger).
func _albedo_side_from_scene(root: Node) -> float:
	var best := 0.0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			for c in [mi.material_override]:
				best = maxf(best, float(_tex_side(c)))
			if mi.mesh != null:
				for si in mi.mesh.get_surface_count():
					best = maxf(best, float(_tex_side(mi.mesh.surface_get_material(si))))
		for ch in n.get_children():
			stack.append(ch)
	return best


func _tex_side(mat: Variant) -> int:
	if not (mat is BaseMaterial3D):
		return 0
	var tex: Texture2D = (mat as BaseMaterial3D).albedo_texture
	if tex == null:
		return 0
	var w := tex.get_width()
	var h := tex.get_height()
	if w <= 0 or h <= 0:
		var img: Image = tex.get_image()
		if img != null:
			w = maxi(w, img.get_width())
			h = maxi(h, img.get_height())
	return maxi(w, h)


# Fallback: the pixelified albedo extracted beside the model (model-install / pixelify
# writes <name>_albedo.png next to the glb). Biggest side among the name's pngs.
func _png_side_from_dir(stem: String) -> float:
	var dir := DirAccess.open(MODELS_DIR)
	if dir == null:
		return 0.0
	var best := 0
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if fn.begins_with(stem) and fn.ends_with(".png"):
			var tex := load(MODELS_DIR + fn) as Texture2D
			if tex != null:
				best = maxi(best, maxi(tex.get_width(), tex.get_height()))
		fn = dir.get_next()
	dir.list_dir_end()
	return float(best)


# 1) All 11 TRELLIS building models are installed with a source stamp (kind building,
# source mentions TRELLIS) and the pixelified albedo keeps 64 px/m within 2x
# (texel density in [32, 128] after scaling the model to its target height).
func test_seven_buildings_installed_with_source_and_texel_density(t) -> void:
	for name in BUILDING_NAMES:
		var glb_path := MODELS_DIR + name + ".glb"
		var src_path := MODELS_DIR + name + ".source.json"
		if not FileAccess.file_exists(glb_path):
			t.assert_true(false, "%s must be installed (%s missing)" % [name, glb_path])
			continue
		if not FileAccess.file_exists(src_path):
			t.assert_true(false, "%s must have a source stamp (%s missing)" % [name, src_path])
			continue
		t.assert_true(true, "%s installed" % name)
		var source := _json_file(t, src_path)
		if source.is_empty():
			continue
		t.assert_eq(str(source.get("kind", "")), "building",
			"%s source.json kind must be 'building'" % name)
		t.assert_true(str(source.get("source", "")).contains("TRELLIS"),
			"%s source.json 'source' must mention TRELLIS (got %s)" % [name, str(source.get("source", ""))])

		# Local AABB of the GLB scene.
		var pdoc := GLTFDocument.new()
		var pstate := GLTFState.new()
		if pdoc.append_from_file(ProjectSettings.globalize_path(glb_path), pstate) != OK:
			t.assert_true(false, "%s must load as a GLB" % name)
			continue
		var scene := pdoc.generate_scene(pstate) as Node3D
		if scene == null:
			t.assert_true(false, "%s must generate a scene" % name)
			continue
		var aabb := _model_aabb(scene)
		if aabb.size.y <= 0.0:
			t.assert_true(false, "%s model must contain a mesh with a non-degenerate AABB" % name)
			continue
		var target_h := float(BUILDING_TARGET_H[name])
		var s := target_h / maxf(0.001, aabb.size.y)
		var sw := aabb.size.x * s
		var sd := aabb.size.z * s
		var surface_area := 2.0 * (sw * target_h + sd * target_h + sw * sd)
		t.assert_true(surface_area > 0.0, "%s must have a positive surface area" % name)

		# Texture side: embedded albedo first, extracted pngs next to the glb as fallback.
		var tex_side := _albedo_side_from_scene(scene)
		if tex_side <= 0:
			tex_side = _png_side_from_dir(name)
		if tex_side <= 0:
			t.assert_true(false, "%s must carry an albedo texture (embedded or extracted png)" % name)
			continue
		var density := tex_side / sqrt(surface_area)
		t.assert_true(tex_side >= 512,
			"%s albedo must be >= 512 px on a side (got %s)" % [name, str(tex_side)])
		t.assert_true(density >= TEXEL_MIN and density <= TEXEL_MAX,
			"%s texel density must be within 2x of 64 px/m ([%s, %s], got %.1f)" % [name, str(TEXEL_MIN), str(TEXEL_MAX), density])


# 2) data/areas/town.json 'lots': 16 unique ids (L1..L15 + HOUSE), every lot carries a real
# .glb building model with the right target height (shop lots -> their building, resident
# lots -> one of the 3 houses, former reserved lots L2/L10/L13/L14 -> inn/outfit/pet/museum),
# and every door matches the terrain kit's door_<id> socket converted Blender -> Godot
# within 0.05.
func test_town_lots_schema_and_door_sockets(t) -> void:
	var area := _load_area(t, "town")
	if area.is_empty():
		_restore_stream(t)
		return
	var lots: Variant = area.get("lots")
	if not (lots is Array):
		t.assert_true(false, "the town area must have a 'lots' array")
		_restore_stream(t)
		return
	t.assert_eq((lots as Array).size(), 16, "the town area must have exactly 16 lots")
	var seen := {}
	var by_id := {}
	for raw in lots as Array:
		if not (raw is Dictionary):
			t.assert_true(false, "every lot must be an object")
			continue
		var lot := raw as Dictionary
		var id := str(lot.get("id", ""))
		t.assert_true(id != "", "every lot must have an id")
		t.assert_true(not seen.has(id), "lot ids must be unique (dup '%s')" % id)
		seen[id] = true
		by_id[id] = lot
	for want_id in ["L1", "L2", "L3", "L4", "L5", "L6", "L7", "L8", "L9", "L10",
			"L11", "L12", "L13", "L14", "L15", "HOUSE"]:
		t.assert_true(seen.has(want_id), "the town area must have a lot '%s'" % want_id)

	var kit := _json_file(t, TOWN_KIT)
	var sockets: Dictionary = kit.get("sockets", {}) as Dictionary

	# Shop lots: right building model and target height.
	for lot_id in SHOP_LOTS.keys():
		var want: Dictionary = SHOP_LOTS[lot_id]
		var lot := by_id.get(lot_id, {}) as Dictionary
		var model := str(lot.get("model", ""))
		t.assert_true(model.ends_with(str(want["model"]) + ".glb"),
			"lot %s must use %s (got '%s')" % [lot_id, str(want["model"]), model])
		var th: Variant = lot.get("target_height_m", lot.get("height_m", 0.0))
		t.assert_near(float(th), float(want["target_h"]), 0.35,
			"lot %s target height must be ~%s" % [lot_id, str(want["target_h"])])

	# Resident lots: one of the 3 houses each, all 3 variants used.
	var used_houses := {}
	for lot_id in RESIDENT_LOTS:
		var lot := by_id.get(lot_id, {}) as Dictionary
		var model := str(lot.get("model", ""))
		var is_house := false
		for hm in HOUSE_MODELS:
			if model.ends_with(hm + ".glb"):
				is_house = true
				used_houses[hm] = true
		t.assert_true(is_house, "resident lot %s must use one of the house models (got '%s')" % [lot_id, model])
		t.assert_near(float(lot.get("height_m", lot.get("target_height_m", 0.0))), 6.0, 0.35,
			"resident lot %s height must be ~6.0" % lot_id)
	for hm in HOUSE_MODELS:
		t.assert_true(used_houses.has(hm), "all 3 house variants must be used by resident lots (%s used)" % str(used_houses.keys()))

	# Former reserved lots: now the real delivered buildings (v2 2026-12-14).
	for lot_id in RESERVED_LOTS.keys():
		var want: Dictionary = RESERVED_LOTS[lot_id]
		var lot := by_id.get(lot_id, {}) as Dictionary
		var model := str(lot.get("model", ""))
		t.assert_true(model.ends_with(str(want["model"]) + ".glb"),
			"reserved lot %s must now use %s (got '%s')" % [lot_id, str(want["model"]), model])
		var th: Variant = lot.get("target_height_m", lot.get("height_m", 0.0))
		t.assert_near(float(th), float(want["target_h"]), 0.35,
			"reserved lot %s target height must be ~%s" % [lot_id, str(want["target_h"])])

	# Every lot carries a real model (no gray-box pads left).
	for raw in lots as Array:
		if not (raw is Dictionary):
			continue
		var lot := raw as Dictionary
		var model := str(lot.get("model", ""))
		t.assert_true(model.ends_with(".glb"),
			"lot %s must carry a real .glb model (got '%s')" % [str(lot.get("id", "")), model])

	# Every lot's door matches the kit socket door_<id> converted to Godot within 0.05.
	for raw in lots as Array:
		if not (raw is Dictionary):
			continue
		var lot := raw as Dictionary
		var id := str(lot.get("id", ""))
		var door: Variant = lot.get("door")
		if not (door is Array and (door as Array).size() == 3):
			t.assert_true(false, "lot %s must carry a door [x, y, z]" % id)
			continue
		var d := door as Array
		var want: Variant = (sockets.get("door_" + id, {}) as Dictionary).get("at")
		if not (want is Array and (want as Array).size() == 3):
			t.assert_true(false, "%s must have a 'door_%s' socket" % [TOWN_KIT, id])
			continue
		var a := want as Array
		var want_g := Vector3(float(a[0]), float(a[2]), -float(a[1]))  # Blender -> Godot
		var got := Vector3(float(d[0]), float(d[1]), float(d[2]))
		t.assert_near(got.x, want_g.x, 0.05, "lot %s door x must match the kit socket (converted)" % id)
		t.assert_near(got.y, want_g.y, 0.05, "lot %s door y must match the kit socket (converted)" % id)
		t.assert_near(got.z, want_g.z, 0.05, "lot %s door z must match the kit socket (converted)" % id)
	_restore_stream(t)


# 3) town.tscn builds the diorama: a Lot_<id> Node3D with a mesh whose world box sits on
# the pad (bottom ~[-0.2, 0.55], top within 0.6 m of 0.40 + lot height), a Door_<id>
# Marker3D at the lot door, and the terrain + lots together stay within the 1,000,000 triangle budget.
func test_town_scene_builds_lots_doors_and_triangle_budget(t) -> void:
	var area_data := _load_area(t, "town")
	if area_data.is_empty():
		_restore_stream(t)
		return
	var lots: Array = area_data.get("lots", []) as Array
	t.assert_true(not lots.is_empty(),
		"the town area must have a 'lots' array before the scene can build Lot_/Door_ nodes")
	if lots.is_empty():
		_restore_stream(t)
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(TOWN_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % TOWN_SCENE)
	if scene == null:
		_restore_stream(t)
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % TOWN_SCENE)
	if area == null:
		_restore_stream(t)
		return
	root.add_child(area)

	for raw in lots:
		if not (raw is Dictionary):
			continue
		var lot := raw as Dictionary
		var id := str(lot.get("id", ""))
		var lot_node := area.get_node_or_null("Lot_" + id)
		t.assert_true(lot_node is Node3D, "the town scene must have a 'Lot_%s' Node3D" % id)
		if lot_node == null:
			continue
		var mis: Array = []
		_collect_mesh_instances(lot_node, mis)
		t.assert_true(not mis.is_empty(), "Lot_%s must contain at least one MeshInstance3D" % id)
		if mis.is_empty():
			continue
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for mraw in mis:
			var mi := mraw as MeshInstance3D
			if mi.mesh == null:
				continue
			var la := mi.get_aabb()
			var xf := mi.global_transform
			for i in 8:
				var corner := Vector3(
					la.position.x if (i & 1) == 0 else la.end.x,
					la.position.y if (i & 2) == 0 else la.end.y,
					la.position.z if (i & 4) == 0 else la.end.z)
				var wc: Vector3 = xf * corner
				lo = lo.min(wc)
				hi = hi.max(wc)
		if lo.y > INF:
			t.assert_true(false, "Lot_%s meshes must be non-empty" % id)
			continue
		t.assert_true(lo.y >= -0.2 and lo.y <= 0.55,
			"Lot_%s world AABB bottom must be in [-0.2, 0.55] (got %.3f)" % [id, lo.y])
		var expected_h := float(lot.get("height_m", lot.get("target_height_m", 0.0)))
		t.assert_true(absf(hi.y - (0.40 + expected_h)) <= 0.6,
			"Lot_%s world AABB top must be within 0.6 m of %.2f (got %.3f)" % [id, 0.40 + expected_h, hi.y])
		var door := area.get_node_or_null("Door_" + id)
		t.assert_true(door is Marker3D, "the town scene must have a 'Door_%s' Marker3D" % id)
		if door is Marker3D:
			var d: Variant = lot.get("door")
			if d is Array and (d as Array).size() == 3:
				var want := Vector3(float((d as Array)[0]), float((d as Array)[1]), float((d as Array)[2]))
				t.assert_near((door as Marker3D).global_position.x, want.x, 0.05, "Door_%s x must be at the lot door" % id)
				t.assert_near((door as Marker3D).global_position.y, want.y, 0.05, "Door_%s y must be at the lot door" % id)
				t.assert_near((door as Marker3D).global_position.z, want.z, 0.05, "Door_%s z must be at the lot door" % id)

	# Triangle budget: Terrain + every Lot_* mesh.
	var total_tris := 0
	var counted: Array = []
	_collect_mesh_instances(area.get_node_or_null("Terrain"), counted)
	for raw in lots:
		if not (raw is Dictionary):
			continue
		var ln: Node = area.get_node_or_null("Lot_" + str((raw as Dictionary).get("id", "")))
		if ln != null:
			_collect_mesh_instances(ln, counted)
	for mraw in counted:
		var mi := mraw as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(si)
			var idx := arrays[Mesh.ARRAY_INDEX] as Array
			if idx != null and idx.size() > 0:
				total_tris += int(idx.size()) / 3
			else:
				var verts := arrays[Mesh.ARRAY_VERTEX] as Array
				if verts != null:
					total_tris += int(verts.size()) / 3
	t.assert_true(total_tris <= TRI_BUDGET,
		"terrain + lots must stay within the %d triangle budget (got %d)" % [TRI_BUDGET, total_tris])

	area.free()
	_restore_stream(t)


# 4) The town scene's colliders block the angler at the L12 and L6 building centres
# (push-out > 1.0 m) while every lot's Door_<id> stays put under resolve_collisions.
func test_town_lot_colliders_block_buildings_and_keep_doors_clear(t) -> void:
	var area_data := _load_area(t, "town")
	if area_data.is_empty():
		_restore_stream(t)
		return
	var lots: Array = area_data.get("lots", []) as Array
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(TOWN_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % TOWN_SCENE)
	if scene == null:
		_restore_stream(t)
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % TOWN_SCENE)
	if area == null:
		_restore_stream(t)
		return
	root.add_child(area)

	var colliders: Array = area.get("_colliders")
	t.assert_true(not colliders.is_empty(),
		"the town scene must build colliders for the lots (_colliders is empty)")

	# Building centres must be pushed out by more than 1 m.
	for probe in [Vector3(-20.21, 0.4, -7.11), Vector3(20.71, 0.4, 10.09)]:
		var pushed := Angler.resolve_collisions(probe, 0.4, colliders)
		t.assert_true(pushed.distance_to(probe) > 1.0,
			"the building at (%s) must push the angler out by > 1.0 m (got %.3f)" % [str(probe), pushed.distance_to(probe)])

	# Door positions must be untouched by the colliders (radius 0.4).
	for raw in lots:
		if not (raw is Dictionary):
			continue
		var id := str((raw as Dictionary).get("id", ""))
		var door := area.get_node_or_null("Door_" + id) as Marker3D
		if door == null:
			t.assert_true(false, "the town scene must have a 'Door_%s' Marker3D" % id)
			continue
		var pos := door.global_position
		var after := Angler.resolve_collisions(pos, 0.4, colliders)
		t.assert_true(after.distance_to(pos) <= 0.01,
			"Door_%s must stay clear of every collider (moved %.3f m)" % [id, after.distance_to(pos)])

	area.free()
	_restore_stream(t)