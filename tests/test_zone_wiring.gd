extends RefCounted
# Failing tests for the three-zone world-graph wiring (Topher 2026-12-22):
# the proof zones become real areas, ids unchanged, display names change:
#   terraced_pool    -> 'Cloudstep Pool'  (north road; town exit_N opens to it)
#   cascade_steps    -> 'Stairstep Falls' (west, beyond upper Cedar Brook; stream2 gets an exit sign)
#   reed_marsh       -> 'Heron Reach'     (east, beyond Circumference Pond; circumference_pond gets an exit sign)
# Each zone gets ONE return sign `to_<parent>` near its spawn. These fail
# today through assertion lines only: the zones carry no signposts at all,
# town exit_N is still closed with the old 'Alpine Trail' label, stream2 and
# circumference_pond have no exit sign to the zones yet, and the zone jsons
# still carry the old display names.
#
# Signposts follow the town.json exit_W/exit_E schema: {id, label, pos,
# target_area, target_scene, target_spawn, model, target_height_m, rot_y}.
# target_spawn is where the angler arrives in the TARGET area: on walkable
# ground inside its bounds, wading depth <= geo_wade_max_depth (0.55 m), at
# least 1.5 m from the target area's return sign so it does not re-trigger.
# The sign itself stands on dry walkable ground (depth <= 0, finite ground,
# inside bounds) and must be reachable on foot from the area spawn under the
# real movement rule (AreaGeo.move, geo_max_step 0.12).

const AREAS_DIR := "res://data/areas"
const CELL := 0.25 # BFS cell size, metres
const SIGN_REACH_M := 1.0 # a sign counts as reached within this horizontal range
const MAX_WADE_DEPTH := 0.55 # geo_wade_max_depth: the wade rule for arrival spawns
const DRY_DEPTH := 0.0 # signs stand on dry ground (depth <= 0)

# zone_id -> {name, parent, parent_sign, return_sign}
const ZONES: Dictionary = {
	"terraced_pool": {
		"name": "Cloudstep Pool",
		"parent": "town",
		"parent_sign": "exit_N",
		"return_sign": "to_town",
	},
	"cascade_steps": {
		"name": "Stairstep Falls",
		"parent": "stream2",
		"parent_sign": "to_stairstep_falls",
		"return_sign": "to_stream2",
	},
	"reed_marsh": {
		"name": "Heron Reach",
		"parent": "circumference_pond",
		"parent_sign": "to_heron_reach",
		"return_sign": "to_circumference_pond",
	},
}

const DIRS: Array[Vector2] = [
	Vector2(1.0, 0.0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, -1.0),
]


func test_names(t) -> void:
	for zone_id: String in ZONES.keys():
		var want: String = (ZONES[zone_id] as Dictionary).get("name", "")
		var area := _load_area_json(t, zone_id)
		if area.is_empty():
			continue
		t.assert_eq(str(area.get("name", "")), want,
			"data/areas/%s.json display name must be '%s'" % [zone_id, want])


func test_town_to_cloudstep(t) -> void:
	_check_link(t, "terraced_pool")


func test_stream2_to_stairstep(t) -> void:
	_check_link(t, "cascade_steps")


func test_pond_to_heron(t) -> void:
	_check_link(t, "reed_marsh")


# One wiring link: parent area -> zone signpost, zone arrival spawn, zone
# return signpost back to the parent, both signs reachable on foot.
func _check_link(t, zone_id: String) -> void:
	var spec: Dictionary = ZONES[zone_id]
	var zone_name: String = spec.get("name", "")
	var parent_id: String = spec.get("parent", "")
	var parent_sign_id: String = spec.get("parent_sign", "")
	var return_sign_id: String = spec.get("return_sign", "")
	var parent := _load_area_json(t, parent_id)
	var zone := _load_area_json(t, zone_id)
	if parent.is_empty() or zone.is_empty():
		return
	var zone_scene := "res://game/scenes/%s.tscn" % zone_id
	var parent_scene := "res://game/scenes/%s.tscn" % parent_id

	# (5) the zone's display name.
	t.assert_eq(str(zone.get("name", "")), zone_name,
		"data/areas/%s.json display name must be '%s'" % [zone_id, zone_name])

	# (1) the parent area carries the open exit signpost to the zone.
	var zone_geo := AreaGeo.for_area(zone)
	var zone_bounds: Dictionary = zone.get("bounds", {})
	var parent_bounds: Dictionary = parent.get("bounds", {})
	var parent_geo := AreaGeo.for_area(parent)
	var exit_sp := _signpost_by_id(parent.get("signposts"), parent_sign_id)
	t.assert_true(not exit_sp.is_empty(),
		"%s.json must have signpost '%s' opening to %s" % [parent_id, parent_sign_id, zone_id])
	if exit_sp.is_empty():
		return
	t.assert_eq(str(exit_sp.get("status", "")), "open",
		"%s '%s' must have status 'open'" % [parent_id, parent_sign_id])
	t.assert_eq(str(exit_sp.get("label", "")), zone_name,
		"%s '%s' label must be '%s'" % [parent_id, parent_sign_id, zone_name])
	if parent_id == "town":
		# exit_N keeps its direction N; the north road leads to Cloudstep Pool.
		t.assert_eq(str(exit_sp.get("direction", "")), "N",
			"town 'exit_N' must keep direction 'N'")
	t.assert_eq(str(exit_sp.get("target_area", "")), zone_id,
		"%s '%s' must target area '%s'" % [parent_id, parent_sign_id, zone_id])
	t.assert_eq(str(exit_sp.get("target_scene", "")), zone_scene,
		"%s '%s' must target %s" % [parent_id, parent_sign_id, zone_scene])
	t.assert_true(FileAccess.file_exists(zone_scene),
		"scene file %s must exist for the %s exit sign" % [zone_scene, zone_id])

	# (2) the arrival spawn: inside the zone bounds, on walkable ground,
	# wading depth <= 0.55 m.
	var arrive := _arr3(exit_sp.get("target_spawn", []))
	t.assert_true(_inside_bounds(zone_bounds, arrive.x, arrive.z),
		"%s '%s' target_spawn (%.2f, %.2f) must be inside %s bounds %s"
			% [parent_id, parent_sign_id, arrive.x, arrive.z, zone_id, str(zone_bounds)])
	_assert_standable(t, zone_geo, "%s '%s' target_spawn" % [parent_id, parent_sign_id],
		arrive.x, arrive.z, MAX_WADE_DEPTH)
	# At least 1.5 m from the zone's return sign so it does not re-trigger.
	var ret_sp := _signpost_by_id(zone.get("signposts"), return_sign_id)
	if not ret_sp.is_empty():
		var ret_pos := _arr3(ret_sp.get("pos", null))
		var apart := Vector2(arrive.x - ret_pos.x, arrive.z - ret_pos.z).length()
		t.assert_true(apart >= 1.5,
			"%s arrival spawn must stand >= 1.5 m from the '%s' return sign (got %.2f m)"
				% [zone_id, return_sign_id, apart])

	# (3) the zone carries the ONE return sign back to the parent, with its
	# arrival spawn on dry parent ground inside the parent bounds.
	t.assert_true(not ret_sp.is_empty(),
		"%s.json must have return signpost '%s' back to %s" % [zone_id, return_sign_id, parent_id])
	if not ret_sp.is_empty():
		t.assert_eq(str(ret_sp.get("target_area", "")), parent_id,
			"%s '%s' must target area '%s'" % [zone_id, return_sign_id, parent_id])
		t.assert_eq(str(ret_sp.get("target_scene", "")), parent_scene,
			"%s '%s' must target %s" % [zone_id, return_sign_id, parent_scene])
		var ret_arrive := _arr3(ret_sp.get("target_spawn", []))
		t.assert_true(_inside_bounds(parent_bounds, ret_arrive.x, ret_arrive.z),
			"%s '%s' target_spawn (%.2f, %.2f) must be inside %s bounds %s"
				% [zone_id, return_sign_id, ret_arrive.x, ret_arrive.z, parent_id, str(parent_bounds)])
		_assert_standable(t, parent_geo, "%s '%s' target_spawn" % [zone_id, return_sign_id],
			ret_arrive.x, ret_arrive.z, DRY_DEPTH)

	# (4) both signs reachable on foot from their area's spawn under the real
	# movement rule (AreaGeo.move, geo_max_step 0.12, 0.25 m cells).
	var exit_pos := _arr3(exit_sp.get("pos", null))
	t.assert_true(_sign_reachable(parent_geo, parent_bounds, _spawn_xz(parent), exit_pos),
		"%s: the '%s' exit sign at (%.2f, %.2f) must be reachable on foot from the spawn"
			% [parent_id, parent_sign_id, exit_pos.x, exit_pos.z])
	if not ret_sp.is_empty():
		var ret_pos := _arr3(ret_sp.get("pos", null))
		t.assert_true(_sign_reachable(zone_geo, zone_bounds, _spawn_xz(zone), ret_pos),
			"%s: the '%s' return sign at (%.2f, %.2f) must be reachable on foot from the spawn"
				% [zone_id, return_sign_id, ret_pos.x, ret_pos.z])


# Breadth-first search over 0.25 m cells under the real movement rule:
# every edge steps CELL metres through AreaGeo.move (which enforces
# geo_max_step 0.12, the 30 degree slope probe and wade depth <= 0.55).
# True when any visited cell lands within SIGN_REACH_M of the sign.
func _sign_reachable(geo: AreaGeo, bounds: Dictionary, spawn: Vector2, sign_pos: Vector3) -> bool:
	if bounds.is_empty():
		return false
	var min_ix := int(floor(float(bounds.get("min_x", 0.0)) / CELL))
	var max_ix := int(ceil(float(bounds.get("max_x", 0.0)) / CELL))
	var min_iz := int(floor(float(bounds.get("min_z", 0.0)) / CELL))
	var max_iz := int(ceil(float(bounds.get("max_z", 0.0)) / CELL))
	var start_ix := clampi(int(floor(spawn.x / CELL)), min_ix, max_ix)
	var start_iz := clampi(int(floor(spawn.y / CELL)), min_iz, max_iz)
	var start := Vector2(float(start_ix) * CELL, float(start_iz) * CELL)
	if start.distance_to(Vector2(sign_pos.x, sign_pos.z)) <= SIGN_REACH_M:
		return true
	var visited: Dictionary = {Vector2i(start_ix, start_iz): true}
	var queue: Array[Vector2i] = [Vector2i(start_ix, start_iz)]
	var max_steps := 200000 # hard stop so a malformed area can never hang the runner
	var steps := 0
	while not queue.is_empty() and steps < max_steps:
		steps += 1
		var cur: Vector2i = queue.pop_front()
		var cx := float(cur.x) * CELL
		var cz := float(cur.y) * CELL
		var pos := Vector3(cx, geo.ground_y(cx, cz), cz)
		for d in DIRS:
			var next := geo.move(pos, d * CELL)
			if next == pos:
				continue # the movement rule blocks this way
			var nix := int(floor(next.x / CELL))
			var niz := int(floor(next.z / CELL))
			if nix < min_ix or nix > max_ix or niz < min_iz or niz > max_iz:
				continue
			if Vector2(next.x - sign_pos.x, next.z - sign_pos.z).length() <= SIGN_REACH_M:
				return true
			var key := Vector2i(nix, niz)
			if visited.has(key):
				continue
			visited[key] = true
			queue.push_back(key)
	return false


# The sign / spawn must stand on walkable ground: finite ground_y and wading
# depth <= max_depth (0 for dry sign ground).
func _assert_standable(t, geo: AreaGeo, label: String, x: float, z: float, max_depth: float) -> void:
	var gy := geo.ground_y(x, z)
	t.assert_true(is_finite(gy), "%s at (%.2f, %.2f) must stand on finite ground" % [label, x, z])
	if not is_finite(gy):
		return
	var d := geo.depth(x, z)
	t.assert_true(d <= max_depth,
		"%s at (%.2f, %.2f) must have water depth <= %.2f (got %.2f)" % [label, x, z, max_depth, d])


func _load_area_json(t, area_id: String) -> Dictionary:
	var path := "%s/%s.json" % [AREAS_DIR, area_id]
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object" % path)
	return parsed as Dictionary if parsed is Dictionary else {}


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


func _spawn_xz(area: Dictionary) -> Vector2:
	var s: Array = area.get("spawn", [0.0, 0.0, 0.0])
	if s.size() < 3:
		return Vector2.ZERO
	return Vector2(float(s[0]), float(s[2]))


func _inside_bounds(bounds: Dictionary, x: float, z: float) -> bool:
	if bounds.is_empty():
		return false
	return x >= float(bounds.get("min_x", 0.0)) and x <= float(bounds.get("max_x", 0.0)) \
		and z >= float(bounds.get("min_z", 0.0)) and z <= float(bounds.get("max_z", 0.0))