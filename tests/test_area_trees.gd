extends RefCounted
# Failing tests for glb model trees (cedar tree line on stream2): an area's
# "trees" entry may carry "model": "res://...glb" and an optional "rot_y"
# (degrees). Such a tree is built as a Node3D named "Tree_<i>" (i = its index
# in the list) holding the glb's scene, placed at pos x/z with y = the terrain
# height there, scaled by "scale", rotated rot_y around Y. Entries without
# "model" keep building today's cone trees.
# GODOT axes: x right, y up, z toward the camera.

const CEDAR_MODEL := "res://game/assets/models/cedar_tree_hd2d.glb"
const STREAM2_SCENE := "res://game/scenes/stream2.tscn"
const STREAM_SCENE := "res://game/scenes/stream.tscn"


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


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


func _load_area(t, area_id: String) -> Dictionary:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return {}
	var area: Dictionary = g.load_area(area_id)
	t.assert_true(not area.is_empty(), "Game.load_area('%s') must return a non-empty area" % area_id)
	return area


func _has_mesh_instance(node: Node) -> bool:
	if node is MeshInstance3D:
		return true
	for c in node.get_children():
		if _has_mesh_instance(c):
			return true
	return false


# 1) data/areas/stream2.json carries a cedar tree line: 6-12 entries, every one
# a cedar glb, none of them in front of the water, all sensibly scaled.
func test_stream2_has_cedar_line(t) -> void:
	var data := _json_file(t, "res://data/areas/stream2.json")
	if data.is_empty():
		return
	var trees: Variant = data.get("trees", null)
	t.assert_true(trees is Array, "stream2.json must have a 'trees' list")
	if not (trees is Array):
		return
	var arr := trees as Array
	t.assert_true(
		arr.size() >= 6 and arr.size() <= 12,
		"stream2 trees must have 6 to 12 entries (got %d)" % arr.size()
	)
	for raw in arr:
		if not (raw is Dictionary):
			t.assert_true(false, "every stream2 tree entry must be an object")
			continue
		var d := raw as Dictionary
		t.assert_eq(str(d.get("model", "")), CEDAR_MODEL, "every stream2 tree must use the cedar glb model")
		var pos: Variant = d.get("pos", null)
		t.assert_true(pos is Array and (pos as Array).size() == 3, "every tree entry needs a 3-number 'pos'")
		if not (pos is Array and (pos as Array).size() == 3):
			continue
		var p := pos as Array
		var x := float(p[0])
		var z := float(p[2])
		t.assert_true(
			(z >= -8.4 and z <= -6.0) or absf(x) >= 15.0,
			"tree at (%s, %s) must be on the first tier behind the cliff (z -8.4..-6.0) or the side edges (|x| >= 15), never in front of the water" % [str(x), str(z)]
		)
		var s := float(d.get("scale", 1.0))
		t.assert_true(
			s >= 0.75 and s <= 1.3,
			"tree scale must be in [0.75, 1.3] (got %s)" % str(s)
		)


# 2) The stream2 scene builds each model tree as Tree_<i>: a Node3D with a mesh
# child, sitting on the terrain at its x/z, at the entry's scale.
func test_stream2_trees_built_on_terrain(t) -> void:
	var data := _json_file(t, "res://data/areas/stream2.json")
	if data.is_empty():
		return
	var trees: Variant = data.get("trees", null)
	t.assert_true(trees is Array, "stream2.json must have a 'trees' list")
	if not (trees is Array):
		return
	var area := _load_area(t, "stream2")
	if area.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	t.assert_true(geo.has_terrain(), "stream2 area must have terrain for tree placement")

	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(STREAM2_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % STREAM2_SCENE)
	if scene == null:
		return
	var inst := scene.instantiate() as Node3D
	t.assert_true(inst != null, "%s must instantiate" % STREAM2_SCENE)
	if inst == null:
		return
	root.add_child(inst)

	for i in range((trees as Array).size()):
		var entry := trees[i] as Dictionary
		var tree := inst.get_node_or_null("Tree_%d" % i)
		t.assert_true(tree != null, "stream2 scene must have a child Node3D named 'Tree_%d'" % i)
		var n3 := tree as Node3D
		if n3 == null:
			t.assert_true(false, "'Tree_%d' must be a Node3D" % i)
			continue
		var p: Array = entry.get("pos", [0.0, 0.0, 0.0])
		t.assert_near(
			n3.global_position.x, float(p[0]), 0.05,
			"'Tree_%d' global x must be its entry pos x" % i
		)
		t.assert_near(
			n3.global_position.z, float(p[2]), 0.05,
			"'Tree_%d' global z must be its entry pos z" % i
		)
		t.assert_true(_has_mesh_instance(n3), "'Tree_%d' must contain at least one MeshInstance3D" % i)
		var want_y := geo.ground_y(n3.global_position.x, n3.global_position.z)
		t.assert_true(not is_nan(want_y), "terrain height at tree %d pos must not be NAN" % i)
		t.assert_near(
			n3.global_position.y, want_y, 0.05,
			"'Tree_%d' y must be the terrain height at its own x/z" % i
		)
		t.assert_near(
			n3.scale.x, float(entry.get("scale", 1.0)), 0.001,
			"'Tree_%d' scale.x must equal its entry scale" % i
		)
	inst.free()


# 3) Every stream2 tree entry with rot_y comes back rotated by that many degrees.
func test_stream2_tree_rotation(t) -> void:
	var data := _json_file(t, "res://data/areas/stream2.json")
	if data.is_empty():
		return
	var trees: Variant = data.get("trees", null)
	t.assert_true(trees is Array and not (trees as Array).is_empty(), "stream2.json must have a non-empty 'trees' list")
	if not (trees is Array):
		return
	var has_rot := false
	for raw in trees as Array:
		if raw is Dictionary and (raw as Dictionary).has("rot_y"):
			has_rot = true
	t.assert_true(has_rot, "at least one stream2 tree entry must carry rot_y so the rotation is exercised")
	if not has_rot:
		return

	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(STREAM2_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % STREAM2_SCENE)
	if scene == null:
		return
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return
	root.add_child(inst)

	for i in range((trees as Array).size()):
		var entry := trees[i] as Dictionary
		if not entry.has("rot_y"):
			continue
		var tree := inst.get_node_or_null("Tree_%d" % i)
		t.assert_true(tree != null, "stream2 scene must have a child named 'Tree_%d'" % i)
		var n3 := tree as Node3D
		if n3 == null:
			t.assert_true(false, "'Tree_%d' must be a Node3D" % i)
			continue
		# Godot reads Euler angles back in -180..180, so compare the wrapped
		# angular difference, not the raw value: rot_y 190 must read as -170.
		var want_rot := float(entry.get("rot_y"))
		var delta := fposmod(n3.rotation_degrees.y - want_rot + 180.0, 360.0) - 180.0
		t.assert_true(
			absf(delta) <= 0.5,
			"'Tree_%d' rotation_degrees.y must equal its entry rot_y %s (got %s)" % [i, str(want_rot), str(n3.rotation_degrees.y)]
		)
	inst.free()


# 4) The old stream has no model trees: its cone trees are unnamed meshes, so
# there is no "Tree_0" child.
func test_old_stream_trees_still_cones(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(STREAM_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % STREAM_SCENE)
	if scene == null:
		return
	var inst := scene.instantiate() as Node3D
	t.assert_true(inst != null, "%s must instantiate" % STREAM_SCENE)
	if inst == null:
		return
	root.add_child(inst)
	t.assert_true(
		inst.get_node_or_null("Tree_0") == null,
		"the old stream's trees have no model, so it must NOT have a 'Tree_0' child"
	)
	inst.free()
