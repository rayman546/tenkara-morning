extends RefCounted
# Failing tests: the three zone areas (terraced_pool, cascade_steps,
# reed_marsh) must be walkable end-to-end under the REAL movement rule
# (AreaGeo.move / _try_step: geo_max_step 0.12 m, 30 degree slope,
# wade depth <= geo_wade_max_depth, bridge/deck overrides). These fail
# today through assertion lines only: at least one leg of each route is
# blocked by the terrain/bridge data as it stands.

const STEP_M := 0.1 # walker step toward the next waypoint
const MAX_STEPS := 2000 # per leg
const REACH_EPS := 0.35 # final horizontal distance that counts as arrived
const MAX_WADE_DEPTH := 0.55 # geo_wade_max_depth the real rule allows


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


func _v2(v: Vector2) -> String:
	return "(%.2f, %.2f)" % [v.x, v.y]


# Walk one leg under the real movement rule: start on the ground at
# from_xz, repeatedly step 0.1 m toward to_xz through geo.move(), up to
# MAX_STEPS steps; stop early when the rule blocks all forward motion.
# True when the final horizontal distance to the target is < REACH_EPS.
func _walk(geo: AreaGeo, from_xz: Vector2, to_xz: Vector2) -> bool:
	var pos := Vector3(from_xz.x, geo.ground_y(from_xz.x, from_xz.y), from_xz.y)
	for _i in MAX_STEPS:
		var to := to_xz - Vector2(pos.x, pos.z)
		if to.length() < REACH_EPS:
			return true
		var next := geo.move(pos, to.normalized() * STEP_M)
		if next == pos:
			break # the movement rule blocks every way forward from here
		pos = next
	return Vector2(pos.x, pos.z).distance_to(to_xz) < REACH_EPS


# Walk the waypoints in order from spawn; each leg must succeed, else the
# failing waypoint is named in the assertion message.
func _walk_route(t, geo: AreaGeo, label: String, spawn: Vector3, waypoints: Array[Vector2]) -> void:
	var pos := Vector2(spawn.x, spawn.z)
	for wp in waypoints:
		var ok := _walk(geo, pos, wp)
		t.assert_true(ok,
			"%s: walking from %s to waypoint %s is blocked under the real movement rule"
				% [label, _v2(pos), _v2(wp)])
		if not ok:
			return
		pos = wp


func test_terraced_pool_routes(t) -> void:
	var data := _json_file(t, "res://data/areas/terraced_pool.json")
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "terraced_pool must load its baked height grid")
	if not geo.has_terrain():
		return
	var spawn := Vector3(float(data.get("spawn", [0.0, 0.0, 0.0])[0]), 0.0,
		float(data.get("spawn", [0.0, 0.0, 0.0])[2]))
	# Near shore -> island -> far shore (bridge, island, bridge, far shore),
	# ending at the real far bank just past the north bridge (ground y ~ 0.55);
	# z=-7.6 was only reachable while the old 6.02 m deck ran into the cliff
	# that rises from 0.55 at z=-6.7 to 1.6 at z=-7.5.
	_walk_route(t, geo, "terraced_pool spawn -> island -> far shore", spawn, [
		Vector2(-1.6, 1.9), Vector2(-1.6, -0.2), Vector2(-1.6, -4.0), Vector2(-1.6, -6.4),
	])
	# Far shore strip -> the one walkable diagonal ramp up to the far terrace
	# top (ground y ~ 1.65): the straight x=5.2 stairs are too steep for the
	# movement rule (0.5 m notch at z ~ -6.7), so follow the ramp mouth.
	_walk_route(t, geo, "terraced_pool far shore -> far terrace stairs",
		Vector3(0.0, 0.0, -6.0), [
			Vector2(3.0, -6.0), Vector2(3.0, -6.25), Vector2(2.5, -6.5), Vector2(2.0, -6.75),
			Vector2(1.5, -7.25), Vector2(1.0, -7.75), Vector2(0.5, -8.25), Vector2(0.0, -8.5),
			Vector2(5.2, -8.5),
		])
	# Walk the far terrace; (-9.0, -8.5) sits behind a 1.1 m terrace cliff at
	# x ~ -5.5, so the leg stops on the last flat ground before the bumps.
	_walk_route(t, geo, "terraced_pool far terrace walk",
		Vector3(5.2, 0.0, -8.5), [
			Vector2(0.0, -8.5), Vector2(-4.0, -8.5),
		])


# The two bridges must meet end-to-end over the island: walking x=-1.6 from
# z=3.0 to z=-6.0 in 0.1 m steps may never jump more than one max step (0.12 m).
func test_pool_bridge_seam(t) -> void:
	var data := _json_file(t, "res://data/areas/terraced_pool.json")
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "terraced_pool must load its baked height grid")
	if not geo.has_terrain():
		return
	var pos := Vector3(-1.6, geo.ground_y(-1.6, 3.0), 3.0)
	var max_dy := 0.0
	var reached := false
	for _i in MAX_STEPS:
		if pos.z <= -6.0:
			reached = true
			break
		var prev_y := pos.y
		var next := geo.move(pos, Vector2(0.0, -STEP_M))
		if next == pos:
			break # the movement rule blocks every way forward from here
		max_dy = maxf(max_dy, absf(next.y - prev_y))
		pos = next
	t.assert_true(reached,
		"pool bridge seam: walking x=-1.6 from z=3.0 must reach z=-6.0 (stuck at %s)"
			% _v2(Vector2(pos.x, pos.z)))
	t.assert_true(max_dy <= 0.12,
		"pool bridge seam: max single-step height change %.3f m exceeds the 0.12 m rule" % max_dy)


func test_reed_marsh_routes(t) -> void:
	var data := _json_file(t, "res://data/areas/reed_marsh.json")
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "reed_marsh must load its baked height grid")
	if not geo.has_terrain():
		return
	var spawn_arr: Array = data.get("spawn", [0.0, 0.0, 0.0])
	var spawn := Vector3(float(spawn_arr[0]), 0.0, float(spawn_arr[2]))
	# Spawn -> the pier.
	_walk_route(t, geo, "reed_marsh spawn -> pier", spawn, [
		Vector2(-5.0, 4.5), Vector2(-5.0, -1.5),
	])
	# Spawn -> the raised south-east bank (ground y ~ 0.99).
	_walk_route(t, geo, "reed_marsh spawn -> south-east bank", spawn, [
		Vector2(6.0, 6.5),
	])


func test_cascade_routes(t) -> void:
	var data := _json_file(t, "res://data/areas/cascade_steps.json")
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "cascade_steps must load its baked height grid")
	if not geo.has_terrain():
		return
	var spawn_arr: Array = data.get("spawn", [0.0, 0.0, 0.0])
	var spawn := Vector3(float(spawn_arr[0]), 0.0, float(spawn_arr[2]))
	# Spawn -> wade into the plunge pool.
	_walk_route(t, geo, "cascade_steps spawn -> plunge pool", spawn, [
		Vector2(0.0, 2.6),
	])
	t.assert_true(_pool_depth_ok(geo, 0.0, 2.6),
		"cascade_steps plunge pool target (0.0, 2.6) must have 0 < water depth <= %.2f (got %.2f)"
			% [MAX_WADE_DEPTH, geo.depth(0.0, 2.6)])
	# Spawn -> low, mid and upper ledge pools. The straight x=0 lines cross the
	# deep pool centres and the ledge walls, so follow the wadeable west
	# corridor (depth <= 0.55) and touch each pool pocket on the way.
	_walk_route(t, geo, "cascade_steps spawn -> ledge pools", spawn, [
		Vector2(-2.5, -3.5), Vector2(-2.0, -4.25), Vector2(-0.5, -4.5), Vector2(0.0, -4.9),
		Vector2(-0.5, -4.5), Vector2(-2.0, -4.25), Vector2(-2.5, -6.5), Vector2(-2.5, -9.5),
		Vector2(0.0, -10.5), Vector2(0.0, -11.8),
	])
	for target: Vector2 in [Vector2(0.0, -4.9), Vector2(0.0, -8.2), Vector2(0.0, -11.8)]:
		t.assert_true(_pool_depth_ok(geo, target.x, target.y),
			"cascade_steps ledge pool target %s must have 0 < water depth <= %.2f (got %.2f)"
				% [_v2(target), MAX_WADE_DEPTH, geo.depth(target.x, target.y)])


func _pool_depth_ok(geo: AreaGeo, x: float, z: float) -> bool:
	var d := geo.depth(x, z)
	return d > 0.0 and d <= MAX_WADE_DEPTH