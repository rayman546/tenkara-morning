extends RefCounted
# Failing tests for milestone m21-t3b-barrier-visuals (pillar 3 A diorama; pillar 5
# "unhurried, never punished": friendly road-crew barriers at the six closed exits,
# never locked gates). Three checks:
#   1) the four barrier props (fence, sawhorse, cart of crates, notice board) are
#      installed as GLBs with a source stamp (kind prop, tools/model-install) and a
#      non-empty model box;
#   2) data/areas/town.json places at least 18 prop entries and every closed exit
#      socket gets a fence/sawhorse, a cart of crates and a notice sign nearby with
#      the target_height_m the AreaBase prop scaling expects;
#   3) town.tscn builds one Prop_i per json props entry, each target-height prop's
#      world box matches target_height_m, sits on the terrain, draws through the
#      occlusion_cutout shader, and terrain + lots + props stay in the triangle
#      budget.
# These tests fail cleanly while game/assets/models has no p_road_barricade_*.glb,
# town.json 'props' is empty and _build_props ignores "target_height_m".
#
# AXES: Godot x right, y up, z toward the camera. The six closed-exit sockets below
# are already converted from the terrain kit sockets (Blender -> Godot).

const MODELS_DIR := "res://game/assets/models/"
const TOWN_SCENE := "res://game/scenes/town.tscn"
const TRI_BUDGET := 1000000  # docs/archive/ENVIRONMENT.md budget for terrain + lots + props

const BARRIER_MODELS: Array[String] = [
	"p_road_barricade_fence", "p_road_barricade_sawhorse",
	"p_barrier_cart_crates", "h_notice_a",
]

# Closed-exit sockets in Godot coords (kit sockets converted: Godot = (bx, bz, -by)).
const CLOSED_EXIT_SOCKETS := {
	"exit_N": Vector3(0.0, 0.3, -50.0),
	"exit_S": Vector3(0.0, 0.3, 50.0),
	"reserved_NE": Vector3(35.57, 0.3, -35.57),
	"reserved_SE": Vector3(35.57, 0.3, 35.57),
	"reserved_SW": Vector3(-35.57, 0.3, 35.57),
	"reserved_NW": Vector3(-35.57, 0.3, -35.57),
}

# Target heights the barrier props must carry in town.json for the AreaBase
# prop scaling: fence/sawhorse ~1.2 m, cart ~1.3 m, notice sign ~1.4 m.
const FENCE_H := 1.2
const SAWHORSE_H := 1.2
const CART_H := 1.3
const NOTICE_H := 1.4
const FENCE_RADIUS := 3.5  # fence or sawhorse within this XZ distance of the socket
const CART_RADIUS := 4.5
const NOTICE_RADIUS := 4.0
const HEIGHT_TOL := 0.15  # world AABB height vs target_height_m
const BOTTOM_TOL := 0.35  # world AABB bottom vs ground_y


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


func _arr_vec3(a: Variant) -> Vector3:
	var arr := a as Array
	if arr == null or arr.size() < 3:
		return Vector3.ZERO
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


# Model stem ('p_road_barricade_fence') from a prop/lots "model" path.
func _model_stem(p: Dictionary) -> String:
	return str(p.get("model", "")).get_file().trim_suffix(".glb")


func _collect_mesh_instances(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_mesh_instances(c, out)


# Union of the model's local-space AABB: every mesh's world corners are mapped
# back through the scene root's inverse transform (GLB nodes may be nested).
func _model_aabb(root: Node) -> AABB:
	var mis: Array = []
	_collect_mesh_instances(root, mis)
	if mis.is_empty():
		return AABB()
	var root_xf := (root as Node3D).global_transform.affine_inverse()
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for raw in mis:
		var mi := raw as MeshInstance3D
		var la := mi.get_aabb()
		var xf := root_xf * mi.global_transform
		for i in 8:
			var corner := Vector3(
				la.position.x if (i & 1) == 0 else la.end.x,
				la.position.y if (i & 2) == 0 else la.end.y,
				la.position.z if (i & 4) == 0 else la.end.z)
			var wc: Vector3 = xf * corner
			lo = lo.min(wc)
			hi = hi.max(wc)
	return AABB(lo, hi - lo)


# Union of the world-space AABBs of all MeshInstance3D nodes under a node.
func _world_aabb(root: Node) -> AABB:
	var mis: Array = []
	_collect_mesh_instances(root, mis)
	if mis.is_empty():
		return AABB()
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for raw in mis:
		var mi := raw as MeshInstance3D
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
	return AABB(lo, hi - lo)


func _count_tris(mis: Array) -> int:
	var total := 0
	for raw in mis:
		var mi := raw as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(si)
			var idx := arrays[Mesh.ARRAY_INDEX] as Array
			if idx != null and idx.size() > 0:
				total += int(idx.size()) / 3
			else:
				var verts := arrays[Mesh.ARRAY_VERTEX] as Array
				if verts != null:
					total += int(verts.size()) / 3
	return total


# The material a surface actually draws (surface override first, then the
# node's material_override; same order as AreaBase's occlusion wrap).
func _drawn_material(mi: MeshInstance3D, si: int) -> Material:
	var m := mi.get_surface_override_material(si)
	if m == null:
		m = mi.material_override
	return m


func _shader_path_of(mat: Material) -> String:
	if mat is ShaderMaterial:
		var sh := (mat as ShaderMaterial).shader
		return "" if sh == null else sh.resource_path
	return ""


# Does this MeshInstance3D draw through the occlusion_cutout ShaderMaterial?
# When material_override is set that decides everything; otherwise every surface
# must draw through the cutout shader. Meshless instances are skipped.
func _uses_occlusion_cutout(mi: MeshInstance3D) -> bool:
	if mi.mesh == null:
		return true
	if mi.material_override is ShaderMaterial:
		return _shader_path_of(mi.material_override as Material).contains("occlusion_cutout")
	var count := mi.mesh.get_surface_count()
	if count == 0:
		return false
	for si in count:
		var path := _shader_path_of(_drawn_material(mi, si))
		if not path.contains("occlusion_cutout"):
			return false
	return true


# 1) The four barrier props are installed as GLBs with a source stamp
# (kind 'prop', installed_by 'tools/model-install') and load with a non-empty
# AABB, so the scene can actually build them.
func test_four_barrier_props_installed_with_source(t) -> void:
	for name in BARRIER_MODELS:
		var glb_path := MODELS_DIR + name + ".glb"
		var src_path := MODELS_DIR + name + ".source.json"
		if not FileAccess.file_exists(glb_path):
			t.assert_true(false, "%s must be installed (%s missing)" % [name, glb_path])
			continue
		var source := _json_file(t, src_path)
		t.assert_eq(str(source.get("kind", "")), "prop",
			"%s source.json kind must be 'prop'" % name)
		# tools/model-install stamps either "tools/model-install" (blendkit path)
		# or "tools/model-install --external" (Claude/Colab assets).
		t.assert_true(str(source.get("installed_by", "")) in ["tools/model-install", "tools/model-install --external"],
			"%s source.json installed_by must be 'tools/model-install' or 'tools/model-install --external' (got '%s')" % [name, str(source.get("installed_by", ""))])

		# The GLB must load and contain a non-empty model box (always, for every model).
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
		scene.free()
		t.assert_true(aabb.size.y > 0.01 and (aabb.size.x > 0.01 or aabb.size.z > 0.01),
			"%s model must contain a mesh with a non-empty AABB (got %s)" % [name, str(aabb.size)])


# 2) data/areas/town.json carries >= 18 prop entries and every closed exit socket
# gets its friendly road-crew assembly: a fence or sawhorse (target height ~1.2),
# a cart of crates (~1.3) and a notice board (~1.4) nearby. Both barricade
# models must appear somewhere in town so the exit lines stay varied.
func test_town_json_places_barriers_at_all_six_closed_exits(t) -> void:
	var area := _load_area(t, "town")
	var props: Variant = area.get("props")
	if not (props is Array):
		t.assert_true(false, "the town area must have a 'props' array")
		_restore_stream(t)
		return
	t.assert_true((props as Array).size() >= 18,
		"town.json must place at least 18 barrier props (3 per closed exit, got %d)" % (props as Array).size())

	var used_fence := false
	var used_sawhorse := false
	for raw in props as Array:
		if not (raw is Dictionary):
			continue
		var stem := _model_stem(raw as Dictionary)
		if stem == "p_road_barricade_fence":
			used_fence = true
		elif stem == "p_road_barricade_sawhorse":
			used_sawhorse = true

	for id in CLOSED_EXIT_SOCKETS:
		var socket: Vector3 = CLOSED_EXIT_SOCKETS[id]
		var sxz := Vector2(socket.x, socket.z)
		var fences := 0
		var carts := 0
		var notices := 0
		for raw in props as Array:
			if not (raw is Dictionary):
				continue
			var p := raw as Dictionary
			var stem := _model_stem(p)
			var pos := _arr_vec3(p.get("pos", null))
			var th := float(p.get("target_height_m", 0.0))
			match stem:
				"p_road_barricade_fence":
					if Vector2(pos.x, pos.z).distance_to(sxz) <= FENCE_RADIUS:
						fences += 1
						t.assert_near(th, FENCE_H, 0.05,
							"'%s' at closed exit '%s' must carry target_height_m ~%.1f (got %.2f)" % [stem, id, FENCE_H, th])
				"p_road_barricade_sawhorse":
					if Vector2(pos.x, pos.z).distance_to(sxz) <= FENCE_RADIUS:
						fences += 1
						t.assert_near(th, SAWHORSE_H, 0.05,
							"'%s' at closed exit '%s' must carry target_height_m ~%.1f (got %.2f)" % [stem, id, SAWHORSE_H, th])
				"p_barrier_cart_crates":
					if Vector2(pos.x, pos.z).distance_to(sxz) <= CART_RADIUS:
						carts += 1
						t.assert_near(th, CART_H, 0.05,
							"'%s' cart at closed exit '%s' must carry target_height_m ~%.1f (got %.2f)" % [stem, id, CART_H, th])
				"h_notice_a":
					if Vector2(pos.x, pos.z).distance_to(sxz) <= NOTICE_RADIUS:
						notices += 1
						t.assert_near(th, NOTICE_H, 0.15,
							"'%s' notice at closed exit '%s' must carry target_height_m ~%.1f (got %.2f)" % [stem, id, NOTICE_H, th])
		t.assert_true(fences >= 1,
			"closed exit '%s' must have a barricade fence or sawhorse within %.1f m" % [id, FENCE_RADIUS])
		t.assert_true(carts >= 1,
			"closed exit '%s' must have a p_barrier_cart_crates within %.1f m" % [id, CART_RADIUS])
		t.assert_true(notices >= 1,
			"closed exit '%s' must have an h_notice_a notice board within %.1f m" % [id, NOTICE_RADIUS])

	t.assert_true(used_fence, "town.json must use p_road_barricade_fence somewhere")
	t.assert_true(used_sawhorse, "town.json must use p_road_barricade_sawhorse somewhere")
	_restore_stream(t)


# 3) town.tscn builds one Prop_i Node3D per town.json props entry; every prop with a
# target_height_m has a world AABB height within 0.15 m of it and its bottom sits on
# the terrain (ground_y); every Prop mesh draws through the occlusion_cutout
# ShaderMaterial; and terrain + lots + props stay within the triangle budget.
func test_town_scene_barrier_heights_occlusion_and_budget(t) -> void:
	var area_data := _load_area(t, "town")
	if area_data.is_empty():
		_restore_stream(t)
		return
	var props_raw: Variant = area_data.get("props", [])
	var props: Array = props_raw if props_raw is Array else []
	# Count the entries that produce Prop_i nodes: _build_props indexes Prop_%d by
	# the ORIGINAL props-array position, so box props before a model prop shift it.
	var model_count := 0
	for raw in props:
		if raw is Dictionary and str((raw as Dictionary).get("model", "")) != "":
			model_count += 1
	t.assert_true(model_count >= 18,
		"town.json must list at least 18 model props for the scene to build (got %d)" % model_count)
	if model_count == 0:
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

	var geo := AreaGeo.for_area(area_data)
	var counted: Array = []
	for i in props.size():
		var raw: Variant = props[i]
		if not (raw is Dictionary):
			continue
		var p := raw as Dictionary
		if str(p.get("model", "")) == "":
			continue  # box props get other node names; _build_props skips them too
		# Prop_%d uses the original props array index (matching AreaBase._build_props).
		var holder := area.get_node_or_null("Prop_%d" % i)
		t.assert_true(holder != null, "the town scene must have a 'Prop_%d' Node3D (props entry %d)" % [i, i])
		if holder == null:
			continue
		var world := _world_aabb(holder)
		var th := float(p.get("target_height_m", 0.0))
		if th > 0.0:
			t.assert_true(absf(world.size.y - th) <= HEIGHT_TOL,
				"Prop_%d (%s) world AABB height must be within %.2f m of target_height_m %.2f (got %.3f)"
					% [i, _model_stem(p), HEIGHT_TOL, th, world.size.y])
		if th > 0.0:
			var pos := _arr_vec3(p.get("pos", null))
			var gy := geo.ground_y(pos.x, pos.z)
			t.assert_true(absf(world.position.y - gy) <= BOTTOM_TOL,
				"Prop_%d (%s) must sit on the terrain: AABB bottom %.3f vs ground_y %.3f"
					% [i, _model_stem(p), world.position.y, gy])
		# Every mesh of the prop draws through the occlusion_cutout shader.
		var mis: Array = []
		_collect_mesh_instances(holder, mis)
		t.assert_true(not mis.is_empty(), "Prop_%d must contain at least one MeshInstance3D" % i)
		for mraw in mis:
			var mi := mraw as MeshInstance3D
			if mi.name == "ShadeBlob":
				continue  # tree ground-shade disc; not part of the prop model meshes
			t.assert_true(_uses_occlusion_cutout(mi),
				"Prop_%d mesh '%s' must draw through the occlusion_cutout ShaderMaterial" % [i, mi.name])

	# Triangle budget: Terrain + every Lot_* + every Prop_* (walk the children,
	# do not double-count the prop meshes collected per prop above).
	var terrain := area.get_node_or_null("Terrain")
	t.assert_true(terrain != null, "the town scene must have a 'Terrain' node")
	if terrain != null:
		_collect_mesh_instances(terrain, counted)
	for child in area.get_children():
		var cname := str(child.name)
		if cname.begins_with("Lot_") or cname.begins_with("Prop_"):
			_collect_mesh_instances(child, counted)
	var total_tris := _count_tris(counted)
	t.assert_true(total_tris <= TRI_BUDGET,
		"terrain + lots + props must stay within the %d triangle budget (got %d)" % [TRI_BUDGET, total_tris])

	area.free()
	_restore_stream(t)
