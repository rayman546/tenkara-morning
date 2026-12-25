extends RefCounted
# Edge-apron jobs for every side of the terrain grid (opt-in per area).
#
# An area opts in with an `edge_apron` field:
#   {"metres": 12.0, "sides": ["w", "e", "s"], "tile": "tp_grass_top.png"}
# AreaBase then builds one MeshInstance3D per side — EdgeApron_w / _e / _s —
# just OUTSIDE the terrain grid. The apron's inner edge carries the terrain's
# own edge heights (from the AreaGeo grid, so there is no crack) and continues
# level outward for `metres`; the south apron also covers the two south
# corners. Scenery only: walking `bounds` and the AreaGeo grid are unchanged,
# and areas without the field get no apron nodes.
#
# FAILS RED today: no area has the field yet and no scene builds apron nodes
# (and terraced_pool's `pool` rect does not yet reach the apron edges).
# Fix: data/areas/terraced_pool.json + cascade_steps.json (edge_apron field,
# pool rect to -28..28) and AreaBase (build the apron meshes).

const TERRACED_POOL := "terraced_pool"
const CASCADE_STEPS := "cascade_steps"
const REED_MARSH := "reed_marsh"
const STREAM2 := "stream2"
const AREA_JSON := "res://data/areas/%s.json"
const AREA_SCENE := "res://game/scenes/%s.tscn"

const TIGHT := 0.001
const METRES := 12.0
const EDGE_TOL := 0.05   # apron inner edge must start at the terrain edge
const EPS_IN := 0.01     # sample ground "just inside" the edge (sub-cell)
const ALONG_WIN := 0.75  # find an apron vertex within this along-edge distance
const HEIGHT_TOL := 0.05
const SAMPLES := 5
const TREE_BASE_TOL := 0.1  # an apron tree's base must sit on the apron surface

var _root: Node


func _init() -> void:
	_root = (Engine.get_main_loop() as SceneTree).root


func _json_file(t, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "cannot open %s" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	t.assert_true(parsed is Dictionary, "%s is not a JSON object" % path)
	return parsed if parsed is Dictionary else {}


# ---- area data helpers ----------------------------------------------------

func _zone_data(t, id: String) -> Dictionary:
	return _json_file(t, AREA_JSON % id)


# Terrain-grid extent from the baked heightmap. Metadata only — the height
# file is one huge line and is never printed.
func _grid(t, data: Dictionary) -> Dictionary:
	var terrain: Variant = data.get("terrain", {})
	var path := ""
	if terrain is Dictionary:
		path = str((terrain as Dictionary).get("height", ""))
	var out := {"x0": NAN, "z0": NAN, "cell": NAN, "nx": 0, "nz": 0}
	if path.is_empty():
		return out
	var d := _json_file(t, path)
	if d.is_empty():
		return out
	out["x0"] = float(d.get("x0", 0.0))
	out["z0"] = float(d.get("z0", 0.0))
	out["cell"] = float(d.get("cell", 0.0))
	out["nx"] = int(d.get("nx", 0))
	out["nz"] = int(d.get("nz", 0))
	return out


func _waters(data: Dictionary) -> Array:
	var waters: Variant = data.get("waters", [])
	return waters if waters is Array else []


func _find_water(waters: Array, id: String) -> Dictionary:
	for w in waters:
		if w is Dictionary and str((w as Dictionary).get("id", "")) == id:
			return w as Dictionary
	return {}


# ---- scene helpers ---------------------------------------------------------

func _instantiate_area(t, id: String) -> Node:
	var scene: PackedScene = load(AREA_SCENE % id)
	t.assert_true(scene != null, "missing scene %s" % (AREA_SCENE % id))
	if scene == null:
		return null
	var area := scene.instantiate()
	_root.add_child(area)
	return area


func _find_named(node: Node, want: String) -> Node:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if str(c.name) == want:
				return c
			stack.append(c)
	return null


func _mesh_under(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return node as MeshInstance3D
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				return c as MeshInstance3D
			stack.append(c)
	return null


func _union_aabb(mis: Array) -> AABB:
	var u := AABB()
	var first := true
	for mi in mis:
		var m := mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		var a := m.global_transform * m.mesh.get_aabb()
		u = a if first else u.merge(a)
		first = false
	return u


func _apron_vertices(mi: MeshInstance3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	if mi == null or mi.mesh == null:
		return out
	for s in mi.mesh.get_surface_count():
		# This engine build does not bind Mesh.surface_get_vertex_count() /
		# surface_get_vertex() to GDScript (same gap as the documented
		# ImmediateMesh.surface_get_primitive_type), so read the surface's
		# vertex array directly — same vertices, same contract.
		var arrays: Array = mi.mesh.surface_get_arrays(s)
		if arrays.size() <= Mesh.ARRAY_VERTEX:
			continue
		var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
		if verts is PackedVector3Array:
			for v in verts as PackedVector3Array:
				out.append(mi.global_transform * v)
	return out


func _apron_meshes(node: Node) -> Array:
	var out: Array = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			out.append(n)
		for c in n.get_children():
			stack.append(c)
	return out


# ---- edge-apron geometry contract -----------------------------------------
# Side layout: w/e inner edges are the grid's x-extremes, s is the +z (south,
# camera-side) extreme and must also cover the two south corners.

func _side_edge(grid: Dictionary, side: String) -> Dictionary:
	# Returns {plane: edge coordinate, inward: sign, along_axis: "x"|"z",
	# along_min, along_max}.
	var x0 := float(grid["x0"])
	var x1 := float(grid["x0"]) + (int(grid["nx"]) - 1) * float(grid["cell"])
	var z0 := float(grid["z0"])
	var z1 := float(grid["z0"]) + (int(grid["nz"]) - 1) * float(grid["cell"])
	match side:
		"w":
			return {"plane": x0, "inward": 1.0, "axis": "x", "amin": z0, "amax": z1}
		"e":
			return {"plane": x1, "inward": -1.0, "axis": "x", "amin": z0, "amax": z1}
		"s":
			return {"plane": z1, "inward": -1.0, "axis": "z", "amin": x0, "amax": x1}
	return {}


func _edge_point(edge: Dictionary, a: float, inset: float) -> Vector2:
	# Point on (or just inside) the terrain edge at along-coordinate `a`.
	if edge["axis"] == "x":
		return Vector2(float(edge["plane"]) + float(edge["inward"]) * inset, a)
	return Vector2(a, float(edge["plane"]) + float(edge["inward"]) * inset)


# Five along-edge sample places whose whole ±ALONG_WIN neighbourhood is
# smooth enough that ground_y just inside the edge stays within HEIGHT_TOL of
# the terrain's own edge height there (terraced_pool's west edge has a
# one-cell cliff; sampling blindly across it would be noise, not a contract).
func _pick_samples(t, geo: AreaGeo, edge: Dictionary, side: String) -> Array:
	var amin := float(edge["amin"])
	var amax := float(edge["amax"])
	var good: Array = []
	var steps := 161
	for i in steps:
		var a := amin + (amax - amin) * float(i) / float(steps - 1)
		var bad := false
		var worst := 0.0
		for k in 7:
			var s := a + (float(k) - 3.0) * (ALONG_WIN / 3.0)
			if s < amin - TIGHT or s > amax + TIGHT:
				continue
			var ye := geo.ground_y(_edge_point(edge, s, 0.0).x, _edge_point(edge, s, 0.0).y)
			var yi := geo.ground_y(_edge_point(edge, s, EPS_IN).x, _edge_point(edge, s, EPS_IN).y)
			if not is_finite(ye) or not is_finite(yi):
				bad = true
				break
			worst = maxf(worst, absf(yi - ye))
		if not bad and worst <= 0.02:
			good.append(a)
	var out: Array = []
	if good.size() < SAMPLES:
		t.assert_true(false, "%s apron: fewer than %d smooth sample places along the edge (found %d)" % [side, SAMPLES, good.size()])
		return out
	for k in SAMPLES:
		out.append(good[int(round(float(k) * float(good.size() - 1) / float(SAMPLES - 1)))])
	return out


# ---- tests -----------------------------------------------------------------

func test_apron_field_in_zone_data(t) -> void:
	for id in [TERRACED_POOL, CASCADE_STEPS, REED_MARSH]:
		var data := _zone_data(t, id)
		if data.is_empty():
			continue
		var apron: Variant = data.get("edge_apron", null)
		t.assert_true(apron is Dictionary,
			"%s.json needs an opt-in edge_apron field {metres, sides, tile}" % id)
		if not (apron is Dictionary):
			continue
		var ap := apron as Dictionary
		t.assert_near(float(ap.get("metres", 0.0)), METRES, TIGHT,
			"%s edge_apron.metres should be %.1f" % [id, METRES])
		var sides: Variant = ap.get("sides", null)
		t.assert_true(sides is Array, "%s edge_apron.sides must be an array" % id)
		if sides is Array:
			for want in ["w", "e", "s"]:
				t.assert_true(want in (sides as Array),
					"%s edge_apron.sides must include %s" % [id, want])


func test_terraced_pool_water_rect_spans_aprons(t) -> void:
	var data := _zone_data(t, TERRACED_POOL)
	if data.is_empty():
		return
	var pool := _find_water(_waters(data), "pool")
	t.assert_true(not pool.is_empty(), "terraced_pool has no water with id 'pool'")
	if pool.is_empty():
		return
	# The river bed continues through the w/e aprons, so the pool rect must
	# reach the terrain edges and the aprons' outer edges (-16-12 .. 16+12).
	t.assert_near(float(pool.get("min_x", 0.0)), -28.0, TIGHT,
		"terraced_pool 'pool' min_x must reach the west apron edge (-28.0)")
	t.assert_near(float(pool.get("max_x", 0.0)), 28.0, TIGHT,
		"terraced_pool 'pool' max_x must reach the east apron edge (28.0)")


func test_walk_bounds_unchanged(t) -> void:
	# Aprons are scenery: walking bounds must not move.
	var expected := {
		TERRACED_POOL: {"min_x": -12.0, "max_x": 12.0, "min_z": -9.0, "max_z": 8.0},
		CASCADE_STEPS: {"min_x": -9.0, "max_x": 9.0, "min_z": -12.8, "max_z": 8.6},
		REED_MARSH: {"min_x": -13.0, "max_x": 13.0, "min_z": -9.5, "max_z": 14.0},
	}
	for id in expected.keys():
		var data := _zone_data(t, id)
		if data.is_empty():
			continue
		t.assert_eq(data.get("bounds", null), expected[id],
			"%s walking bounds must be unchanged by edge_apron" % id)


func test_terraced_pool_scene_aprons(t) -> void:
	_check_scene_aprons(t, TERRACED_POOL)


func test_cascade_steps_scene_aprons(t) -> void:
	_check_scene_aprons(t, CASCADE_STEPS)


func test_reed_marsh_scene_aprons(t) -> void:
	_check_scene_aprons(t, REED_MARSH)


func _check_scene_aprons(t, id: String) -> void:
	var data := _zone_data(t, id)
	if data.is_empty():
		return
	var grid := _grid(t, data)
	var area := _instantiate_area(t, id)
	if area == null:
		return
	var geo: AreaGeo = AreaGeo.for_area(data)
	for side in ["w", "e", "s"]:
		var node := _find_named(area, "EdgeApron_" + side)
		t.assert_true(node != null,
			"%s scene must build an EdgeApron_%s MeshInstance3D" % [id, side])
		if node == null:
			continue
		var mis := _apron_meshes(node)
		t.assert_true(not mis.is_empty(), "EdgeApron_%s has no mesh" % side)
		if mis.is_empty():
			continue
		var u := _union_aabb(mis)
		var edge := _side_edge(grid, side)
		if edge.is_empty():
			t.assert_true(false, "%s: cannot compute terrain edge for side %s" % [id, side])
			continue
		var plane := float(edge["plane"])
		var outward := -float(edge["inward"])
		# Inner edge sits exactly at the terrain edge; the apron runs METRES
		# outward from there.
		var inner_c: float
		var outer_c: float
		if edge["axis"] == "x":
			if outward > 0.0:  # e: apron runs from the plane toward +x
				inner_c = u.position.x
				outer_c = u.end.x
			else:              # w: apron runs from the plane toward -x
				inner_c = u.end.x
				outer_c = u.position.x
		else:                  # s: apron runs from the plane toward +z
			inner_c = u.position.z
			outer_c = u.end.z
		t.assert_near(inner_c, plane, EDGE_TOL,
			"%s EdgeApron_%s inner edge must start at the terrain edge (%.2f), got %.2f" % [id, side, plane, inner_c])
		t.assert_near(outer_c, plane + METRES * outward, EDGE_TOL,
			"%s EdgeApron_%s must extend %.1f m outward (outer edge at %.2f, got %.2f)" % [id, side, METRES, plane + METRES * outward, outer_c])
		if side == "s":
			# The south apron also covers the two south corners.
			t.assert_true(u.position.x <= float(grid["x0"]) + EDGE_TOL and u.end.x >= float(grid["x0"]) + (int(grid["nx"]) - 1) * float(grid["cell"]) - EDGE_TOL,
				"%s south apron must cover both south corners" % id)
		# Heights: at SAMPLES places along the inner edge the mesh continues
		# the terrain's own edge heights (no crack).
		var verts := PackedVector3Array()
		for mi in mis:
			for v in _apron_vertices(mi as MeshInstance3D):
				verts.append(v)
		for a in _pick_samples(t, geo, edge, side):
			var best := Vector3.ZERO
			var best_d := 1e9
			var found := false
			for v in verts:
				var on_edge := absf(v.x - plane) if edge["axis"] == "x" else absf(v.z - plane)
				var along := v.z if edge["axis"] == "x" else v.x
				if on_edge > EDGE_TOL or absf(along - a) > ALONG_WIN:
					continue
				var d := absf(along - a)
				if d < best_d:
					best_d = d
					best = v
					found = true
			t.assert_true(found,
				"%s EdgeApron_%s: no mesh vertex on the inner edge near along=%.2f" % [id, side, a])
			if not found:
				continue
			var along_v := best.z if edge["axis"] == "x" else best.x
			var p_in := _edge_point(edge, along_v, EPS_IN)
			var gy := geo.ground_y(p_in.x, p_in.y)
			t.assert_true(is_finite(gy),
				"%s EdgeApron_%s: ground just inside the edge is not finite at along=%.2f" % [id, side, along_v])
			if is_finite(gy):
				t.assert_near(best.y, gy, HEIGHT_TOL,
					"%s EdgeApron_%s: inner-edge vertex height %.3f must continue terrain ground %.3f (along=%.2f)" % [id, side, best.y, gy, along_v])
	area.free()


# ---- apron-tree footing + winding -----------------------------------------
# The apron mesh is piecewise linear between two along-edge node rows (each
# row level outward), so the surface under a tree at (x,z) interpolates the
# two edge node heights at the fractional along-position — same as AreaBase's
# _edge_apron_surface_height().

func _apron_side_at(geo: AreaGeo, data: Dictionary, p: Vector3) -> String:
	var ap: Variant = data.get("edge_apron", null)
	if not (ap is Dictionary):
		return ""
	var metres := float((ap as Dictionary).get("metres", 0.0))
	var sides: Variant = (ap as Dictionary).get("sides", [])
	if metres <= 0.0 or not (sides is Array):
		return ""
	var x0 := float(geo._x0)
	var z0 := float(geo._z0)
	var cell := float(geo._cell)
	var nx := int(geo._nx)
	var nz := int(geo._nz)
	var x1 := x0 + float(nx - 1) * cell
	var z1 := z0 + float(nz - 1) * cell
	for raw in sides as Array:
		var side := str(raw)
		match side:
			"w":
				if p.x < x0 and p.x >= x0 - metres and p.z >= z0 and p.z <= z1:
					return side
			"e":
				if p.x > x1 and p.x <= x1 + metres and p.z >= z0 and p.z <= z1:
					return side
			"s":
				if p.z > z1 and p.z <= z1 + metres and p.x >= x0 and p.x <= x1:
					return side
	return ""


func _edge_node_height(geo: AreaGeo, side: String, i: int) -> float:
	var nx := int(geo._nx)
	var nz := int(geo._nz)
	var ix := 0
	var iz := 0
	if side == "s":
		ix = i
		iz = nz - 1
	elif side == "w":
		ix = 0
		iz = i
	else:
		ix = nx - 1
		iz = i
	var h: float = geo._h[iz * nx + ix]
	if not is_nan(h):
		return h
	# Same fallback as AreaBase._edge_apron_edge_height (null edge cell).
	if side == "s":
		for k in range(maxi(ix - 24, 0), mini(ix + 24, nx - 1) + 1):
			h = geo._h[iz * nx + k]
			if not is_nan(h):
				return h
	else:
		for k in range(maxi(iz - 24, 0), mini(iz + 24, nz - 1) + 1):
			h = geo._h[k * nx + ix]
			if not is_nan(h):
				return h
	return NAN


func _apron_surface_height(geo: AreaGeo, data: Dictionary, side: String, p: Vector3) -> float:
	var cell := float(geo._cell)
	var t: float
	var i0: int
	if side == "s":
		t = (p.x - float(geo._x0)) / cell
		i0 = clampi(int(floor(t)), 0, int(geo._nx) - 2)
	else:
		t = (p.z - float(geo._z0)) / cell
		i0 = clampi(int(floor(t)), 0, int(geo._nz) - 2)
	var h0 := _edge_node_height(geo, side, i0)
	var h1 := _edge_node_height(geo, side, i0 + 1)
	if is_nan(h0) or is_nan(h1):
		return NAN
	return lerpf(h0, h1, clampf(t - float(i0), 0.0, 1.0))


func test_apron_trees_stand_on_apron_surface(t) -> void:
	for id in [TERRACED_POOL, CASCADE_STEPS]:
		var data := _zone_data(t, id)
		if data.is_empty():
			continue
		var geo: AreaGeo = AreaGeo.for_area(data)
		var area := _instantiate_area(t, id)
		if area == null:
			continue
		var trees: Variant = data.get("trees", [])
		if not (trees is Array):
			area.free()
			continue
		for i in range((trees as Array).size()):
			var td: Variant = (trees as Array)[i]
			if not (td is Dictionary):
				continue
			var pa: Array = (td as Dictionary).get("pos", [0.0, 0.0, 0.0])
			if pa.size() < 3:
				continue
			var p := Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
			if not is_nan(geo.ground_y(p.x, p.z)):
				continue  # on-grid trees snap to the terrain, not the apron
			var side := _apron_side_at(geo, data, p)
			if side.is_empty():
				continue  # off every apron strip: not an apron tree
			var holder := _find_named(area, "Tree_%d" % i)
			t.assert_true(holder != null, "%s Tree_%d stands off the grid; a holder node must exist" % [id, i])
			if holder == null:
				continue
			var surf := _apron_surface_height(geo, data, side, p)
			t.assert_true(is_finite(surf), "%s: apron surface height is not finite at (%.2f,%.2f)" % [id, p.x, p.z])
			if is_finite(surf):
				t.assert_near(holder.global_position.y, surf, TREE_BASE_TOL,
					"%s Tree_%d base y=%.3f must stand on the apron surface %.3f at (%.2f,%.2f) [side %s]" % [id, i, holder.global_position.y, surf, p.x, p.z, side])
		area.free()


func test_apron_mesh_winding_faces_up(t) -> void:
	# A down-facing triangle is deleted from view by the shared terrain shader;
	# every apron triangle must wind up (+y normal).
	for id in [TERRACED_POOL, CASCADE_STEPS]:
		var area := _instantiate_area(t, id)
		if area == null:
			continue
		for side in ["w", "e", "s"]:
			var node := _find_named(area, "EdgeApron_" + side)
			t.assert_true(node != null, "%s scene must build an EdgeApron_%s MeshInstance3D" % [id, side])
			if node == null:
				continue
			var down := 0
			var total := 0
			for mi in _apron_meshes(node):
				for s in (mi as MeshInstance3D).mesh.get_surface_count():
					var arrays: Array = (mi as MeshInstance3D).mesh.surface_get_arrays(s)
					if arrays.size() <= Mesh.ARRAY_VERTEX:
						continue
					var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
					if not (verts is PackedVector3Array):
						continue
					for i in range(0, (verts as PackedVector3Array).size() - 2, 3):
						total += 1
						var n := ((verts as PackedVector3Array)[i + 1] - (verts as PackedVector3Array)[i]).cross((verts as PackedVector3Array)[i + 2] - (verts as PackedVector3Array)[i])
						if n.y < 0.0:
							down += 1
			t.assert_true(total > 0 and down == 0,
				"%s EdgeApron_%s: %d of %d triangles wind down (all must face up)" % [id, side, down, total])
		area.free()


func test_south_apron_spans_grid_below_south_edge(t) -> void:
	# The south shelf must cover the full grid width from the south edge
	# outward, and stay visible: it is what fills the bottom of the screen at
	# the south edge instead of the grey void beyond the terrain lip.
	for id in [TERRACED_POOL, CASCADE_STEPS]:
		var data := _zone_data(t, id)
		if data.is_empty():
			continue
		var grid := _grid(t, data)
		var area := _instantiate_area(t, id)
		if area == null:
			continue
		var node := _find_named(area, "EdgeApron_s")
		t.assert_true(node != null, "%s scene must build an EdgeApron_s MeshInstance3D" % id)
		if node == null:
			area.free()
			continue
		t.assert_true(node.visible, "%s EdgeApron_s must be visible" % id)
		var u := _union_aabb(_apron_meshes(node))
		var x0 := float(grid["x0"])
		var x1 := x0 + (int(grid["nx"]) - 1) * float(grid["cell"])
		var z1 := float(grid["z0"]) + (int(grid["nz"]) - 1) * float(grid["cell"])
		t.assert_true(u.position.z <= z1 + EDGE_TOL and u.end.z >= z1 + METRES - EDGE_TOL,
			"%s south apron must run from the south edge %.1f m outward (z %.2f..%.2f)" % [id, METRES, u.position.z, u.end.z])
		t.assert_true(u.position.x <= x0 + EDGE_TOL and u.end.x >= x1 - EDGE_TOL,
			"%s south apron must span the full grid width (x %.2f..%.2f)" % [id, u.position.x, u.end.x])
		area.free()


func test_stream2_has_no_edge_apron(t) -> void:
	# stream2 never opts in: no field, no apron nodes.
	var data := _zone_data(t, STREAM2)
	if not data.is_empty():
		t.assert_true(not data.has("edge_apron"),
			"stream2 must not gain an edge_apron field (not opted in)")
	var area := _instantiate_area(t, STREAM2)
	if area == null:
		return
	for side in ["w", "e", "s"]:
		t.assert_true(_find_named(area, "EdgeApron_" + side) == null,
			"stream2 must have no EdgeApron_%s node" % side)
	area.free()