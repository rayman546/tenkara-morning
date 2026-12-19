extends RefCounted
# Idle chair orientation (docs/design/2026-12-19-idle-chair-fix.md): at
# Circumference Pond the camp chair's backrest must sit AWAY from the water
# (the idle_shallows lane at [-3.0, 0.0, -9.6], +Z from the chair at
# [-3.0, 0.3, -12.6]) so the seat faces the lane. Loads the real area,
# instantiates the live scene, measures the top 30% of the chair mesh's Y as
# the backrest, and asserts dot(backrest_xz, lane_xz) < -0.7 around the
# chair's XZ centroid. Red at rot_y 180 (backrest toward +Z, dot ~ +1),
# green at rot_y 0 (dot ~ -1).

const AREA_ID := "circumference_pond"
const AREA_SCENE := "res://game/scenes/circumference_pond.tscn"
const CHAIR_MODEL_HINT := "p_camp_chair"
const IDLE_LANE_ID := "idle_shallows"
const TOP_FRACTION := 0.7  # top 30% of Y counts as the backrest
const MIN_DOT := -0.7


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


func _arr3(a: Variant) -> Vector3:
	var arr := a as Array
	if arr == null or arr.size() < 3:
		return Vector3.ZERO
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			out.append(child as MeshInstance3D)
		_collect_meshes(child, out)


# The chair's backrest centroid must sit on the opposite side of the chair
# from the idle_shallows lane (the seat faces the water).
func test_chair_backrest_faces_away_from_idle_lane(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var area: Dictionary = g.load_area(AREA_ID)
	t.assert_true(not area.is_empty(), "Game.load_area('%s') must return a non-empty area" % AREA_ID)
	if area.is_empty():
		return

	# The camp chair prop index and the idle lane position from the area data.
	var props: Array = area.get("props", [])
	var chair_index := -1
	for i in range(props.size()):
		var raw: Variant = props[i]
		if raw is Dictionary and str((raw as Dictionary).get("model", "")).contains(CHAIR_MODEL_HINT):
			chair_index = i
			break
	t.assert_true(chair_index >= 0, "area data must contain a '%s' prop" % CHAIR_MODEL_HINT)
	if chair_index < 0:
		return
	var lanes: Array = area.get("lanes", [])
	var lane_xz := Vector2.ZERO
	var lane_found := false
	for raw in lanes:
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == IDLE_LANE_ID:
			var lp := _arr3((raw as Dictionary)["pos"])
			lane_xz = Vector2(lp.x, lp.z)
			lane_found = true
			break
	t.assert_true(lane_found, "area data must contain the '%s' lane" % IDLE_LANE_ID)
	if not lane_found:
		return

	# The live scene, added to the root (transforms are ready on add_child).
	var scene := load(AREA_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % AREA_SCENE)
	if scene == null:
		return
	var area_node := scene.instantiate() as Node3D
	t.assert_true(area_node != null, "%s must instantiate" % AREA_SCENE)
	if area_node == null:
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(area_node)
	var prop := area_node.get_node_or_null("Prop_%d" % chair_index)
	t.assert_true(prop != null, "the live area must build a Prop_%d node for the camp chair" % chair_index)
	if prop == null:
		area_node.free()
		return

	# World-space vertices of every mesh under the chair prop.
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(prop, meshes)
	t.assert_true(not meshes.is_empty(), "the camp chair prop must contain MeshInstance3D nodes")
	if meshes.is_empty():
		area_node.free()
		return
	var chair_xz := Vector2(prop.global_position.x, prop.global_position.z)
	var all_sum := Vector2.ZERO
	var all_count := 0
	var back_sum := Vector2.ZERO
	var back_count := 0
	var y_min := INF
	var y_max := -INF
	var y_values: Array[float] = []
	var positions: Array[Vector2] = []
	for mi in meshes:
		var mesh := mi.mesh
		if mesh is not ArrayMesh:
			continue
		var am := mesh as ArrayMesh
		for s in range(am.get_surface_count()):
			var verts := am.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array
			for v in verts:
				var w: Vector3 = mi.global_transform * v
				var p2 := Vector2(w.x, w.z)
				positions.append(p2)
				y_values.append(w.y)
				all_sum += p2
				all_count += 1
				if w.y < y_min:
					y_min = w.y
				if w.y > y_max:
					y_max = w.y
	t.assert_true(all_count > 0, "the camp chair mesh must expose vertices")
	if all_count == 0:
		area_node.free()
		return
	chair_xz = all_sum / float(all_count)
	var threshold := y_min + TOP_FRACTION * (y_max - y_min)
	for i in range(positions.size()):
		if y_values[i] >= threshold:
			back_sum += positions[i]
			back_count += 1
	t.assert_true(back_count > 0, "the camp chair mesh must have vertices in its top 30%% of Y")
	if back_count == 0:
		area_node.free()
		return
	var back_xz := back_sum / float(back_count)

	# The backrest centroid must sit away from the idle lane (seat faces it).
	var to_back := back_xz - chair_xz
	var to_lane := Vector2(lane_xz.x, lane_xz.y) - chair_xz
	t.assert_true(to_back.length() > 0.05 and to_lane.length() > 0.05,
		"chair/backrest/lane XZ centroids must be distinct (to_back=%s to_lane=%s)" % [str(to_back), str(to_lane)])
	if to_back.length() <= 0.05 or to_lane.length() <= 0.05:
		area_node.free()
		return
	var dot := to_back.normalized().dot(to_lane.normalized())
	t.assert_true(dot < MIN_DOT,
		"the camp chair backrest must sit away from the %s lane (dot=%.3f, need < %.1f; back_xz=%s chair_xz=%s lane=%s)"
			% [IDLE_LANE_ID, dot, MIN_DOT, str(back_xz), str(chair_xz), str(to_lane)])
	area_node.free()