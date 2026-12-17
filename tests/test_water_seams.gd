extends RefCounted
# Water-seam test (riffle-seam job): stream2 splits its water into three boxes
# (upper / riffle / lower). The sloped riffle box (level_x) must meet its flat
# neighbours FLUSH: no slit at the seams x = -5.0 (upper|riffle) and
# x = -1.8 (riffle|lower) -- the "fight-cues dark line" documented in
# docs/art/look-notes/fight-cues-dark-line.md. A box rotated about its centre
# (the old _build_waters behaviour) pulls its end faces clear of the
# axis-aligned neighbours, opening a wedge-shaped slit the camera sees into.
#
# No await anywhere: instantiating the scene builds the water meshes
# synchronously, and the seam check raycasts (a vertical line against the
# built water triangles) just left and right of each seam:
#   * contact: water must exist within CONTACT_EPS of the seam on both sides
#     (the boxes touch or overlap along x);
#   * height: the top surfaces just left and right must differ by <= HEIGHT_TOL.

const SCENE_PATH := "res://game/scenes/stream2.tscn"
const AREA_JSON := "res://data/areas/stream2.json"
const Z_SAMPLE := -1.0      # inside the z-range of all three stream2 boxes
const EPS := 0.005          # sample this far left/right of a seam for height
const CONTACT_EPS := 0.001  # sample this far left/right of a seam for contact
const HEIGHT_TOL := 0.005   # metres of allowed top-height jump at a seam


func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _instantiate(scene_path: String, t) -> Node3D:
	var scene := load(scene_path) as PackedScene
	t.assert_true(scene != null, "%s must load" % scene_path)
	if scene == null:
		return null
	var area := scene.instantiate() as Node3D
	if area == null:
		t.assert_true(false, "%s must instantiate as a Node3D" % scene_path)
		return null
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	return area


## Every triangle of every Water_* mesh in the area, in world space.
func _water_tris(area: Node) -> Array:
	var out: Array = []
	_collect_water_tris(area, out)
	return out


func _collect_water_tris(node: Node, out: Array) -> void:
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null and str(node.name).begins_with("Water_"):
		var xf := mi.global_transform
		for i in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(i)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if index.is_empty():
				for k in range(0, verts.size() - 2, 3):
					out.append([xf * verts[k], xf * verts[k + 1], xf * verts[k + 2]])
			else:
				for k in range(0, index.size() - 2, 3):
					out.append([
						xf * verts[index[k]],
						xf * verts[index[k + 1]],
						xf * verts[index[k + 2]],
					])
	for c in node.get_children():
		_collect_water_tris(c, out)


## Water-surface height at (x, z): the highest hit of a downward ray against
## the built water triangles; NAN when no water covers that point (a slit).
## Solves O + t*D = v0 + u*E1 + v*E2 for the vertical ray (Moller-Trumbore:
## u = S.(DxE2)/den, v = S.(E1xD)/den, t = S.(E1xE2)/den, den = E1.(DxE2)).
func _water_top(tris: Array, x: float, z: float) -> float:
	var best := NAN
	var d := Vector3(0.0, -1.0, 0.0)
	var origin := Vector3(x, 10.0, z)
	for tri: Array in tris:
		var v0: Vector3 = tri[0]
		var e1: Vector3 = tri[1] - v0
		var e2: Vector3 = tri[2] - v0
		var h: Vector3 = d.cross(e2)
		var den: float = e1.dot(h)
		if absf(den) < 1e-9:
			continue
		var f: float = 1.0 / den
		var s: Vector3 = origin - v0
		var u: float = f * s.dot(h)
		if u < -1e-6 or u > 1.0 + 1e-6:
			continue
		var v: float = f * s.dot(e1.cross(d))
		if v < -1e-6 or u + v > 1.0 + 1e-6:
			continue
		var t: float = f * s.dot(e1.cross(e2))
		if t < 0.0:
			continue
		var y := origin.y - t
		if is_nan(best) or y > best:
			best = y
	return best


# 1) Each seam between adjacent stream2 water boxes: water exists right up to
# the seam on both sides, and the top surfaces meet within HEIGHT_TOL.
func test_stream2_water_boxes_meet_without_a_slit(t) -> void:
	var area := _instantiate(SCENE_PATH, t)
	if area == null:
		return
	var tris := _water_tris(area)
	t.assert_true(not tris.is_empty(), "stream2 must build Water_* meshes with triangles")
	if tris.is_empty():
		area.free()
		return
	var waters: Variant = (_json(AREA_JSON) as Dictionary).get("waters", [])
	t.assert_true(waters is Array and (waters as Array).size() == 3,
		"stream2 must have exactly 3 water boxes (upper/riffle/lower)")
	if not (waters is Array) or (waters as Array).size() != 3:
		area.free()
		return
	(waters as Array).sort_custom(func(a: Variant, b: Variant) -> bool:
		return float((a as Dictionary)["min_x"]) < float((b as Dictionary)["min_x"]))
	var seams := 0
	for i in range((waters as Array).size() - 1):
		var seam := float((waters[i] as Dictionary)["max_x"])
		seams += 1
		var near_left := _water_top(tris, seam - CONTACT_EPS, Z_SAMPLE)
		var near_right := _water_top(tris, seam + CONTACT_EPS, Z_SAMPLE)
		t.assert_true(not is_nan(near_left),
			"seam x=%s: no water just LEFT of the seam -- horizontal slit, boxes do not touch" % str(seam))
		t.assert_true(not is_nan(near_right),
			"seam x=%s: no water just RIGHT of the seam -- horizontal slit, boxes do not touch" % str(seam))
		var left_top := _water_top(tris, seam - EPS, Z_SAMPLE)
		var right_top := _water_top(tris, seam + EPS, Z_SAMPLE)
		if not (is_nan(left_top) or is_nan(right_top)):
			t.assert_true(absf(left_top - right_top) <= HEIGHT_TOL,
				"seam x=%s: water top jumps %.4f m across the seam (max %.3f)" % [
					str(seam), absf(left_top - right_top), HEIGHT_TOL])
	t.assert_eq(seams, 2, "stream2 must have two water seams (upper|riffle and riffle|lower)")
	area.free()


# 1b) The riffle wedge must LOOK like its flat neighbours: same water material
# (regression: the fight-cues-3 frame showed the bare bed through the whole
# riffle because the wedge did not render like the flat boxes), at least one
# top-face normal pointing UP after the node transform (not culled/down), and
# its top surface spanning the full riffle x range.
func test_riffle_wedge_renders_like_a_water_box(t) -> void:
	var area := _instantiate(SCENE_PATH, t)
	if area == null:
		return
	var riffle := area.get_node_or_null("Water_riffle") as MeshInstance3D
	var upper := area.get_node_or_null("Water_upper") as MeshInstance3D
	t.assert_true(riffle != null and upper != null, "stream2 must have Water_riffle and Water_upper")
	if riffle == null or upper == null or riffle.mesh == null or upper.mesh == null:
		area.free()
		return
	var mat_r := riffle.get_material_override()
	var mat_u := upper.get_material_override()
	t.assert_true(mat_r != null and mat_u != null, "riffle and upper water boxes need a material override")
	if mat_r is ShaderMaterial and mat_u is ShaderMaterial:
		t.assert_eq((mat_r as ShaderMaterial).shader, (mat_u as ShaderMaterial).shader,
			"the riffle wedge must use the SAME water shader as a flat water box")
	else:
		t.assert_eq(mat_r, mat_u, "the riffle wedge material must match a flat water box")
	# Top-face winding: Godot shows a triangle when it winds CLOCKWISE as seen
	# from the front, i.e. the front-facing normal is -( (b-a) x (c-a) ). After
	# the node transform, at least one FRONT-facing triangle must point UP
	# (y > 0.9); a CCW-wound (right-handed) wedge has its sloped top culled and
	# the camera sees the bare bed through it (fight-cues-3/4 regression).
	var arr: Array = riffle.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var xf := riffle.global_transform
	var up_facing := 0
	var max_vertex_y := 0.0
	for k in range(0, (ix.size() if not ix.is_empty() else vs.size()) - 2, 3):
		var a: Vector3 = xf * vs[ix[k] if not ix.is_empty() else k]
		var b: Vector3 = xf * vs[ix[k + 1] if not ix.is_empty() else k + 1]
		var c: Vector3 = xf * vs[ix[k + 2] if not ix.is_empty() else k + 2]
		max_vertex_y = maxf(max_vertex_y, maxf(a.y, maxf(b.y, c.y)))
		var wn: Vector3 = (b - a).cross(a - c)  # negated right-hand normal = Godot front-facing
		# Only the SLOPED TOP counts (a triangle reaching the high end level
		# 0.55): the flat base at y_bot also faces up front-wise when the
		# winding is wrong and would mask the bug.
		if wn.length() > 1e-9 and wn.normalized().y > 0.9 and maxf(a.y, maxf(b.y, c.y)) > 0.3:
			up_facing += 1
	t.assert_true(max_vertex_y > 0.5, "riffle wedge must reach the high water level (top vertex y > 0.5)")
	t.assert_true(up_facing > 0, "the riffle wedge's sloped top must be Godot front-facing and point up (y > 0.9)")
	# The top surface spans the full riffle x range: water exists (raycast)
	# near both x ends of the wedge, above the bed level at each end.
	var tris := _water_tris(area)
	for probe in [[-4.98, 0.5], [-1.82, 0.0]]:
		var top := _water_top(tris, float(probe[0]), Z_SAMPLE)
		t.assert_true(not is_nan(top) and top >= float(probe[1]) - HEIGHT_TOL,
			"riffle top surface must span x=%s (water top there, got %s)" % [str(probe[0]), str(top)])
	area.free()


# 2) The flat waters elsewhere stay plain axis-aligned boxes: only stream2 has
# a sloped (level_x) entry, and the pond boxes in circumference_pond/town must
# not gain any rotation -- their tops stay at their data level.
func test_flat_water_boxes_stay_axis_aligned(t) -> void:
	for entry in [
		["res://game/scenes/circumference_pond.tscn", "res://data/areas/circumference_pond.json"],
		["res://game/scenes/town.tscn", "res://data/areas/town.json"],
	]:
		var scene_path: String = entry[0]
		var json_path: String = entry[1]
		var waters: Variant = (_json(json_path) as Dictionary).get("waters", [])
		if not (waters is Array) or (waters as Array).is_empty():
			continue
		var w0 := (waters as Array)[0] as Dictionary
		var area := _instantiate(scene_path, t)
		if area == null:
			continue
		var mi := area.get_node_or_null("Water_" + str(w0.get("id", ""))) as MeshInstance3D
		t.assert_true(mi != null, "%s must have a Water_%s box" % [scene_path, str(w0.get("id", ""))])
		if mi == null or mi.mesh == null:
			area.free()
			continue
		t.assert_true(
			absf(mi.rotation.x) + absf(mi.rotation.y) + absf(mi.rotation.z) < 0.0001,
			"%s: the flat Water box must stay axis-aligned (no rotation)" % scene_path)
		var top := mi.global_position.y + mi.mesh.get_aabb().size.y * 0.5
		t.assert_near(top, float(w0.get("level", 0.0)), 0.005,
			"%s: flat water top must sit at its data level" % scene_path)
		area.free()

