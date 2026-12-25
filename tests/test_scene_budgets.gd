extends RefCounted
# Tests for the revised budgets in DESIGN.md "Look & camera canon"
# ('Budgets (1440p60 on RX 6700 XT)', Topher 2026-12-24): hard gates GPU <= 12 ms,
# <= 450 draw calls, 1 shadowed sun + <= 2 local shadowed lights; soft geometry guides
# 'unique scene triangles <= 1,000,000' and '<= 3,000,000' rendered primitives.
# The old flat '250k triangles' cap is gone, and tests/test_town_buildings.gd still
# carries TRI_BUDGET := 1000000 for the town scene check.
#
# AXES: n/a (docs + triangle counts only).

const TOWN_SCENE := "res://game/scenes/town.tscn"

# The new cap and the old one (the old value must be gone from both files).
const TRI_BUDGET_NEW := 1000000
const TRI_BUDGET_OLD := 250000


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


# Game.load_area() also applies the area's SceneLook overrides; loading 'stream' again
# puts the look back to the reference area so one test cannot leak into another.
func _restore_stream(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g != null:
		g.call("load_area", "stream2")


func _read_file_text(t, path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		t.assert_true(false, "%s must exist and be readable" % path)
		return ""
	return f.get_as_text()


func _collect_mesh_instances(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_mesh_instances(c, out)


func _triangles_of(mi: MeshInstance3D) -> int:
	var tris := 0
	if mi.mesh == null:
		return 0
	for si in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(si)
		var idx := arrays[Mesh.ARRAY_INDEX] as Array
		if idx != null and idx.size() > 0:
			tris += int(idx.size()) / 3
		else:
			var verts := arrays[Mesh.ARRAY_VERTEX] as Array
			if verts != null:
				tris += int(verts.size()) / 3
	return tris


# 1) The docs and the town-buildings test agree with the revised budgets: DESIGN.md carries
# the hard gates ('GPU <= 12 ms', '<= 450 draw calls', '1 shadowed sun + <= 2 local shadowed
# lights') and the soft guides ('unique scene triangles <= 1,000,000', '<= 3,000,000' rendered
# primitives) with no '250k triangles' left, and tests/test_town_buildings.gd declares
# TRI_BUDGET := 1000000 with no 250000 anywhere.
func test_budget_docs_match_design_revised_budgets(t) -> void:
	var env_text := _read_file_text(t, "res://DESIGN.md")
	if env_text != "":
		t.assert_true(env_text.contains("GPU <= 12 ms"),
			"DESIGN.md must state the hard gate 'GPU <= 12 ms'")
		t.assert_true(env_text.contains("<= 450 draw calls"),
			"DESIGN.md must keep the hard gate '<= 450 draw calls'")
		t.assert_true(env_text.contains("1 shadowed sun + <= 2 local shadowed lights"),
			"DESIGN.md must state the light gate '1 shadowed sun + <= 2 local shadowed lights'")
		t.assert_true(env_text.contains("unique scene triangles <= 1,000,000"),
			"DESIGN.md must keep the soft guide 'unique scene triangles <= 1,000,000'")
		t.assert_true(env_text.contains("<= 3,000,000"),
			"DESIGN.md must keep the soft guide '<= 3,000,000' rendered primitives")
		t.assert_true(not env_text.contains("250k triangles"),
			"DESIGN.md must no longer mention the old '250k triangles' cap")

	var tb_text := _read_file_text(t, "res://tests/test_town_buildings.gd")
	if tb_text != "":
		t.assert_true(tb_text.contains("const TRI_BUDGET := 1000000"),
			"tests/test_town_buildings.gd must declare 'const TRI_BUDGET := 1000000'")
		t.assert_true(not tb_text.contains(str(TRI_BUDGET_OLD)),
			"tests/test_town_buildings.gd must not contain the old budget %d anywhere" % TRI_BUDGET_OLD)


# 2) With the area data loaded, town.tscn builds Terrain + Lot_* + Prop_* meshes whose
# total triangle count is a real diorama (more than the old 100k floor) yet stays
# within the new 1,000,000 triangle per-scene cap. The town instance is freed and
# Game.load_area('stream2') restored before returning.
func test_town_scene_total_triangles_under_one_million(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var area: Variant = g.call("load_area", "town")
	if not (area is Dictionary) or (area as Dictionary).is_empty():
		t.assert_true(false, "Game.load_area('town') must return a non-empty area")
		_restore_stream(t)
		return

	var scene := load(TOWN_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % TOWN_SCENE)
	if scene == null:
		_restore_stream(t)
		return
	var town := scene.instantiate() as Node3D
	t.assert_true(town != null, "%s must instantiate" % TOWN_SCENE)
	if town == null:
		_restore_stream(t)
		return
	(Engine.get_main_loop() as SceneTree).root.add_child(town)

	var counted: Array = []
	var terrain := town.get_node_or_null("Terrain")
	if terrain != null:
		_collect_mesh_instances(terrain, counted)
	for child in town.get_children():
		if child.name.begins_with("Lot_") or child.name.begins_with("Prop_"):
			_collect_mesh_instances(child, counted)
	t.assert_true(not counted.is_empty(),
		"the town scene must build Terrain / Lot_* / Prop_* meshes")

	var total_tris := 0
	for mraw in counted:
		total_tris += _triangles_of(mraw as MeshInstance3D)

	t.assert_true(total_tris > 100000,
		"town Terrain + lots + props must form a real diorama: expected > 100000 triangles (got %d)" % total_tris)
	t.assert_true(total_tris <= TRI_BUDGET_NEW,
		"town Terrain + lots + props must stay within the new %d triangle cap (got %d)" % [TRI_BUDGET_NEW, total_tris])

	town.free()
	_restore_stream(t)