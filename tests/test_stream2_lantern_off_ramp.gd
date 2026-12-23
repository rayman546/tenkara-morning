extends RefCounted
# Failing test for the stream2 trail lanterns (the "lantern on the ramp" bug).
# The angler walks back up to the upper ledge along the ramp route: the straight
# polyline from stream2's spawn to the 'to_town' signpost, sampled every STEP_M
# metres — the same route tests/test_stream2_return_walk.gd walks. No prop whose
# model is trail_lantern.glb may stand ON that route: every such prop must be at
# least MIN_ROUTE_DIST_M (horizontal) away from every segment of the polyline,
# AND still inside the area bounds AND on walkable sand (its ground_y within
# GROUND_TOL_M of the prop's pos y), AND the matching lantern_* light must sit
# within LIGHT_MATCH_M of the prop's x,z.
# This FAILS today: the east lantern (6.5, 0.25, 6.4) stands right on the ramp
# route between the spawn and the signpost (~0.2 m from the walked line).

const STREAM2_PATH := "res://data/areas/stream2.json"
const LANTERN_MODEL := "res://game/assets/models/trail_lantern.glb"
const MIN_ROUTE_DIST_M := 1.8 # horizontal clearance from the ramp route polyline
const LIGHT_MATCH_M := 0.5 # lantern_* light must be within this of the prop x,z
const GROUND_TOL_M := 0.12 # ground_y must stay this close to the prop pos y
const STEP_M := 0.25 # same sampling as tests/test_stream2_return_walk.gd
const EPS := 1e-6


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


func _signpost_by_id(signposts: Variant, id: String) -> Dictionary:
	if not (signposts is Array):
		return {}
	for raw in signposts as Array:
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == id:
			return raw as Dictionary
	return {}


func _arr3(a: Variant) -> Vector3:
	var arr := a as Array
	if arr == null or arr.size() < 3:
		return Vector3.ZERO
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func _arr2(a: Variant) -> Vector2:
	var arr := a as Array
	if arr == null or arr.size() < 2:
		return Vector2.ZERO
	return Vector2(float(arr[0]), float(arr[1]))


# Shortest horizontal distance from point p to the polyline a -> b -> ... (2D).
func _dist_to_polyline(p: Vector2, pts: Array) -> float:
	if pts.size() < 2:
		return NAN
	var best := INF
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab := b - a
		var len2 := ab.length_squared()
		var tpar := 0.0
		if len2 > 0.0:
			tpar = clampf((p - a).dot(ab) / len2, 0.0, 1.0)
		var d := (p - (a + ab * tpar)).length()
		best = minf(best, d)
	return best


func _in_bounds(p: Vector3, bounds: Dictionary) -> bool:
	return p.x >= float(bounds.get("min_x", 0.0)) and p.x <= float(bounds.get("max_x", 0.0)) \
		and p.z >= float(bounds.get("min_z", 0.0)) and p.z <= float(bounds.get("max_z", 0.0))


# Every trail_lantern.glb prop in stream2 must stand at least MIN_ROUTE_DIST_M off
# the ramp route polyline the return-walk test follows (spawn -> 'to_town' signpost),
# stay inside the area bounds and on walkable sand, and keep a lantern_* light with it.
func test_stream2_lanterns_off_the_ramp_route(t) -> void:
	var area := _json_file(t, STREAM2_PATH)
	if area.is_empty():
		return
	var sp := _signpost_by_id(area.get("signposts"), "to_town")
	t.assert_true(not sp.is_empty(), "stream2.json must have a 'to_town' signpost to anchor the ramp route")
	if sp.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	t.assert_true(geo.has_terrain(), "stream2 must have terrain for a ramp-route ground check")
	if not geo.has_terrain():
		return

	# The ramp route: spawn -> 'to_town', sampled like tests/test_stream2_return_walk.gd.
	var from := _arr3(area.get("spawn", null))
	var to := _arr3(sp.get("pos", null))
	var start_xz := Vector2(from.x, from.z)
	var end_xz := Vector2(to.x, to.z)
	var dir := end_xz - start_xz
	var dist := dir.length()
	t.assert_true(dist > 0.0, "stream2 spawn and 'to_town' must differ")
	if dist <= 0.0:
		return
	var step_dir := dir / dist
	var steps := int(ceil(dist / STEP_M))
	var route: Array = [start_xz]
	for i in range(1, steps + 1):
		route.append(start_xz + step_dir * minf(float(i) * STEP_M, dist))

	var bounds: Variant = area.get("bounds", {})
	t.assert_true(bounds is Dictionary and not (bounds as Dictionary).is_empty(),
		"stream2.json must define 'bounds'")
	if not (bounds is Dictionary) or (bounds as Dictionary).is_empty():
		return

	var props: Variant = area.get("props", [])
	t.assert_true(props is Array, "stream2.json must have a 'props' array")
	if not (props is Array):
		return
	var lanterns: Array = []
	for raw in props as Array:
		if raw is Dictionary and str((raw as Dictionary).get("model", "")) == LANTERN_MODEL:
			lanterns.append(raw as Dictionary)
	t.assert_true(not lanterns.is_empty(), "stream2.json must place at least one trail_lantern.glb prop")

	var lights: Variant = area.get("lights", [])
	if not (lights is Array):
		lights = []

	for raw in lanterns:
		var prop := raw as Dictionary
		var pos := _arr3(prop.get("pos", null))
		var p_xz := Vector2(pos.x, pos.z)
		var where := "lantern at (%.2f, %.2f, %.2f)" % [pos.x, pos.y, pos.z]

		# 1) Horizontal clearance from every segment of the ramp route polyline.
		var d_route := _dist_to_polyline(p_xz, route)
		t.assert_true(is_finite(d_route) and d_route >= MIN_ROUTE_DIST_M - EPS,
			"%s stands on the ramp route: only %.2f m from the walked polyline, needs >= %.2f m"
				% [where, d_route, MIN_ROUTE_DIST_M])

		# 2) Still inside the area bounds.
		t.assert_true(_in_bounds(pos, bounds as Dictionary),
			"%s must lie inside the stream2 bounds" % where)

		# 3) Still on walkable sand: ground_y within GROUND_TOL_M of the prop y.
		var gy := geo.ground_y(pos.x, pos.z)
		t.assert_true(is_finite(gy) and absf(gy - pos.y) <= GROUND_TOL_M + EPS,
			"%s is off the walkable sand: ground_y %.2f vs pos y %.2f (tol %.2f)"
				% [where, gy, pos.y, GROUND_TOL_M])

		# 4) A matching lantern_* light stays with it.
		var has_light := false
		for raw_l in lights as Array:
			if not (raw_l is Dictionary):
				continue
			var l := raw_l as Dictionary
			if not str(l.get("id", "")).begins_with("lantern_"):
				continue
			var lp := _arr3(l.get("pos", null))
			if Vector2(lp.x, lp.z).distance_to(p_xz) <= LIGHT_MATCH_M + EPS:
				has_light = true
				break
		t.assert_true(has_light,
			"%s has no lantern_* light within %.2f m (x, z)" % [where, LIGHT_MATCH_M])