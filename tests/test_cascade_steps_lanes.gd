extends RefCounted
# Stairstep Falls (cascade_steps) lanes test: the area copied its fishing lanes from the
# pond and nearly all points sit on dry ground, so nothing ever bites there. The six lane
# ids must stay (species preferred_lanes use them). These tests FAIL today through
# assertion lines only: the copied lane points are on dry land and the lane pos/width
# values do not describe the waterfall geometry. Data is JSON only; AreaGeo (water_level,
# ground_y, move) is the real movement/geometry rule. If a future helper is missing, reach
# it dynamically (has_method / load) so failures stay assertion lines, not parse errors.

const AREA_PATH := "res://data/areas/cascade_steps.json"
const LANE_IDS: Array[String] = [
	"riffle_run", "marsh_edge", "island_drop", "willow_deep", "pier_drop", "idle_shallows",
]
const LANE_WIDTH_MAX := 1.3
const MIN_POINTS := 3
const DEPTH_MIN := 0.10
const DEPTH_MAX := 1.2
const CAST_REACH_M := 3.3 # job brief: lane points within 3.3 m of reachable ground
const LANE_SEPARATION_M := 1.0
const BFS_CELL := 0.25
const DRY_SCAN_STEP := 0.25 # coarse scan for "nearest dry ground" distance


func _load_area(t) -> Dictionary:
	var f := FileAccess.open(AREA_PATH, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % AREA_PATH)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object" % AREA_PATH)
	return parsed as Dictionary if parsed is Dictionary else {}


func _lanes(data: Dictionary) -> Array:
	var lanes: Variant = data.get("lanes", [])
	return lanes if lanes is Array else []


func _lane_by_id(lanes: Array, id: String) -> Dictionary:
	for raw in lanes:
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == id:
			return raw as Dictionary
	return {}


func _lane_points(lane: Dictionary) -> Array:
	var pts: Variant = lane.get("points", [])
	return pts if pts is Array else []


func _point_v2(p: Variant) -> Vector2:
	if p is Array and (p as Array).size() >= 2:
		return Vector2(float((p as Array)[0]), float((p as Array)[1]))
	return Vector2.ZERO


func _waters(data: Dictionary) -> Array:
	var waters: Variant = data.get("waters", [])
	return waters if waters is Array else []


# True when (x, z) sits inside a water rect (inclusive edges), optionally restricted to a
# rect id ("upper", "mid", "low", "pool").
func _in_water_rect(waters: Array, x: float, z: float, rect_id: String = "") -> bool:
	for raw in waters:
		if raw is not Dictionary:
			continue
		var w := raw as Dictionary
		if rect_id != "" and str(w.get("id", "")) != rect_id:
			continue
		if x >= float(w.get("min_x", 0.0)) and x <= float(w.get("max_x", 0.0)) \
				and z >= float(w.get("min_z", 0.0)) and z <= float(w.get("max_z", 0.0)):
			return true
	return false


# Water depth at (x, z) under the real rule: water level above ground, 0.0 when dry.
func _water_depth(geo: AreaGeo, x: float, z: float) -> float:
	var level := geo.water_level(x, z)
	if is_nan(level):
		return 0.0
	return maxf(0.0, level - geo.ground_y(x, z))


# True when (x, z) sits on the deck footprint of a bridge record (same local-frame
# transform AreaGeo._bridge_y uses), so a lane point may not hang under a bridge deck.
func _on_deck(bridge: Dictionary, x: float, z: float) -> bool:
	var pos: Array = bridge.get("pos", [])
	if pos.size() < 3:
		return false
	var rot := -deg_to_rad(float(bridge.get("rot_y", 0.0)))
	var length := float(bridge.get("length", 6.02))
	var width := float(bridge.get("width", 1.7))
	var dx := x - float(pos[0])
	var dz := z - float(pos[2])
	var lx := dx * cos(rot) + dz * sin(rot)
	var lz := -dx * sin(rot) + dz * cos(rot)
	return absf(lx) <= width * 0.5 and absf(lz) <= length * 0.5


# Breadth-first search from the spawn over 0.25 m cells with AreaGeo.move (the real
# movement rule: max step, slope, wade depth, decks). Returns visited cell indices.
func _reachable_cells(t, geo: AreaGeo, data: Dictionary) -> Dictionary:
	var bounds: Dictionary = data.get("bounds", {})
	t.assert_true(not bounds.is_empty(), "cascade_steps must declare bounds for the BFS grid")
	if bounds.is_empty():
		return {}
	var x0 := float(bounds.get("min_x", -9.0))
	var z0 := float(bounds.get("min_z", -12.8))
	var nx: int = int(floor((float(bounds.get("max_x", 9.0)) - x0) / BFS_CELL)) + 1
	var nz: int = int(floor((float(bounds.get("max_z", 8.6)) - z0) / BFS_CELL)) + 1
	var spawn: Array = data.get("spawn", [0.0, 0.55, 6.2])
	var sx := float(spawn[0])
	var sz := float(spawn[2])
	var s_ix := clampi(int(round((sx - x0) / BFS_CELL)), 0, maxi(nx - 1, 0))
	var s_iz := clampi(int(round((sz - z0) / BFS_CELL)), 0, maxi(nz - 1, 0))
	var pos := Vector3(x0 + float(s_ix) * BFS_CELL, 0.0, z0 + float(s_iz) * BFS_CELL)
	pos.y = geo.ground_y(pos.x, pos.z)
	var visited := {}
	var start_key := s_iz * nx + s_ix
	visited[start_key] = true
	var frontier: Array[int] = [start_key]
	var dirs := [
		Vector2(1.0, 0.0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, -1.0),
		Vector2(0.7071, 0.7071), Vector2(-0.7071, 0.7071), Vector2(0.7071, -0.7071), Vector2(-0.7071, -0.7071),
	]
	while not frontier.is_empty():
		var cur: int = frontier.pop_back()
		var cur_ix: int = cur % nx
		var cur_iz: int = cur / nx
		var cur_pos := Vector3(x0 + float(cur_ix) * BFS_CELL, geo.ground_y(x0 + float(cur_ix) * BFS_CELL, z0 + float(cur_iz) * BFS_CELL), z0 + float(cur_iz) * BFS_CELL)
		for dir: Vector2 in dirs:
			var next := geo.move(cur_pos, dir * BFS_CELL)
			if next == cur_pos:
				continue # the movement rule blocks this way
			var n_ix: int = clampi(int(round((next.x - x0) / BFS_CELL)), 0, nx - 1)
			var n_iz: int = clampi(int(round((next.z - z0) / BFS_CELL)), 0, nz - 1)
			var key: int = n_iz * nx + n_ix
			if visited.has(key):
				continue
			visited[key] = true
			frontier.push_back(key)
	return {"nx": nx, "nz": nz, "x0": x0, "z0": z0, "cells": visited.keys()}


# Shortest horizontal distance from (x, z) to any cell in the BFS result.
func _distance_to_cells(bfs: Dictionary, x: float, z: float) -> float:
	if bfs.is_empty():
		return INF
	var nx: int = int(bfs["nx"])
	var x0: float = float(bfs["x0"])
	var z0: float = float(bfs["z0"])
	var best := INF
	for key: int in bfs["cells"] as Array:
		var cx := x0 + float(key % nx) * BFS_CELL
		var cz := z0 + float(key / nx) * BFS_CELL
		best = minf(best, Vector2(x, z).distance_to(Vector2(cx, cz)))
	return best


# Nearest dry ground (no standing water: water_level is NAN or level <= ground) to (x, z),
# scanned on a 0.25 m grid over the area bounds.
func _distance_to_dry_ground(t, geo: AreaGeo, data: Dictionary, x: float, z: float) -> float:
	var bounds: Dictionary = data.get("bounds", {})
	if bounds.is_empty():
		t.assert_true(false, "cascade_steps must declare bounds to measure dry ground")
		return INF
	var x0 := float(bounds.get("min_x", -9.0))
	var z0 := float(bounds.get("min_z", -12.8))
	var nx: int = int(floor((float(bounds.get("max_x", 9.0)) - x0) / DRY_SCAN_STEP)) + 1
	var nz: int = int(floor((float(bounds.get("max_z", 8.6)) - z0) / DRY_SCAN_STEP)) + 1
	var best := INF
	for iz in nz:
		var cz := z0 + float(iz) * DRY_SCAN_STEP
		for ix in nx:
			var cx := x0 + float(ix) * DRY_SCAN_STEP
			var level := geo.water_level(cx, cz)
			if is_finite(level) and level > geo.ground_y(cx, cz):
				continue # standing water, not dry ground
			best = minf(best, Vector2(x, z).distance_to(Vector2(cx, cz)))
	return best


# The six lane ids must stay (species preferred_lanes use them).
func test_lane_ids_exist(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	var ids: Array[String] = []
	for raw in _lanes(data):
		if raw is Dictionary:
			ids.append(str((raw as Dictionary).get("id", "")))
	for id in LANE_IDS:
		t.assert_true(ids.has(id),
			"cascade_steps lanes must keep id '%s' (species preferred_lanes use them); found %s" % [id, str(ids)])


# Every lane: >= 3 points and width at most 1.3 m.
func test_lane_shape(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	for id in LANE_IDS:
		var lane := _lane_by_id(_lanes(data), id)
		if lane.is_empty():
			t.assert_true(false, "lane '%s' is missing" % id)
			continue
		t.assert_true(_lane_points(lane).size() >= MIN_POINTS,
			"lane '%s' must have >= %d points (has %d)" % [id, MIN_POINTS, _lane_points(lane).size()])
		var width := float(lane.get("width", 0.0))
		t.assert_true(width <= LANE_WIDTH_MAX + 0.0001,
			"lane '%s' width must be <= %.2f m (got %.2f)" % [id, LANE_WIDTH_MAX, width])


# The lane pos must sit on water: its y equals the water level at (pos.x, pos.z).
func test_lane_pos_on_water(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	for id in LANE_IDS:
		var lane := _lane_by_id(_lanes(data), id)
		if lane.is_empty():
			continue
		var pos: Array = lane.get("pos", [])
		if pos.size() < 3:
			t.assert_true(false, "lane '%s' needs a pos [x, y, z] on the water surface" % id)
			continue
		var level := geo.water_level(float(pos[0]), float(pos[2]))
		var level_ok: bool = is_finite(level)
		t.assert_true(level_ok,
			"lane '%s' pos %s must sit on water (no water level there)" % [id, str(pos)])
		if level_ok:
			t.assert_near(float(pos[1]), level, 0.0001,
				"lane '%s' pos y must equal the water level at its position (%.3f, got %.3f)"
					% [id, level, float(pos[1])])


# Every point and every midpoint between consecutive points: inside a water rect, depth
# (level - ground_y) 0.10..1.2 m, and not under a bridge deck. Copied-from-pond points on
# dry ground fail here today.
func test_lane_points_in_water(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	var waters := _waters(data)
	var bridges: Array = data.get("bridges", [])
	for id in LANE_IDS:
		var pts: Array = _lane_points(_lane_by_id(_lanes(data), id))
		if pts.is_empty():
			continue
		var samples: Array[Vector2] = []
		for i in pts.size():
			samples.append(_point_v2(pts[i]))
		for i in range(pts.size() - 1):
			samples.append((_point_v2(pts[i]) + _point_v2(pts[i + 1])) * 0.5)
		for s: Vector2 in samples:
			t.assert_true(_in_water_rect(waters, s.x, s.y),
				"lane '%s' sample %s must be inside a water rect (copied-from-pond lanes sit on dry land)"
					% [id, str(s)])
			var depth := _water_depth(geo, s.x, s.y)
			t.assert_true(depth >= DEPTH_MIN and depth <= DEPTH_MAX,
				"lane '%s' sample %s water depth must be %.2f..%.2f m (got %.3f; level - ground_y)"
					% [id, str(s), DEPTH_MIN, DEPTH_MAX, depth])
			for raw in bridges:
				if raw is Dictionary and _on_deck(raw as Dictionary, s.x, s.y):
					t.assert_true(false,
						"lane '%s' sample %s sits under a bridge deck" % [id, str(s)])


# Every point must be within CAST_REACH_M (horizontal) of ground reachable from the spawn:
# BFS over 0.25 m cells with AreaGeo.move, the real movement rule.
func test_lane_points_within_cast_reach(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	var bfs := _reachable_cells(t, geo, data)
	t.assert_true(not (bfs["cells"] as Array).is_empty(),
		"BFS must reach at least one ground cell from the spawn")
	if (bfs["cells"] as Array).is_empty():
		return
	for id in LANE_IDS:
		for p: Variant in _lane_points(_lane_by_id(_lanes(data), id)):
			var v := _point_v2(p)
			var d := _distance_to_cells(bfs, v.x, v.y)
			t.assert_true(d <= CAST_REACH_M,
				"lane '%s' point %s must be within %.2f m of ground reachable from spawn (got %.2f m)"
					% [id, str(v), CAST_REACH_M, d])


# Lanes are at least 1.0 m apart, point to point (lane fish must not overlap across lanes).
func test_lanes_separated(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	var all: Array[Dictionary] = []
	for id in LANE_IDS:
		for p: Variant in _lane_points(_lane_by_id(_lanes(data), id)):
			all.append({"id": id, "v": _point_v2(p)})
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a: Dictionary = all[i]
			var b: Dictionary = all[j]
			if str(a["id"]) == str(b["id"]):
				continue
			var d: float = (a["v"] as Vector2).distance_to(b["v"] as Vector2)
			t.assert_true(d >= LANE_SEPARATION_M,
				"lanes '%s' and '%s' points %s/%s must be >= %.1f m apart (got %.2f m)"
					% [str(a["id"]), str(b["id"]), str(a["v"]), str(b["v"]), LANE_SEPARATION_M, d])


# Width at most twice the distance to the nearest dry ground plus 0.3: a lane may not be
# wider than its water band allows.
func test_lane_width_vs_dry_ground(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	for id in LANE_IDS:
		var lane := _lane_by_id(_lanes(data), id)
		if lane.is_empty():
			continue
		var pts := _lane_points(lane)
		if pts.is_empty():
			continue
		var d_dry := INF
		for p: Variant in pts:
			var v := _point_v2(p)
			d_dry = minf(d_dry, _distance_to_dry_ground(t, geo, data, v.x, v.y))
		var width := float(lane.get("width", 0.0))
		t.assert_true(width <= 2.0 * d_dry + 0.3 + 0.0001,
			"lane '%s' width %.2f must be <= 2 * (nearest dry ground %.2f m) + 0.3 (= %.2f m)"
				% [id, width, d_dry, 2.0 * d_dry + 0.3])


# The waterfall shape must be fished: at least one lane in each ledge pool (rects
# "upper", "mid", "low") and at least two in the plunge pool (rect "pool"). A lane counts
# when at least one of its points falls inside the rect.
func test_lane_pool_distribution(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	var waters := _waters(data)
	var lane_counts := {"upper": 0, "mid": 0, "low": 0, "pool": 0}
	for id in LANE_IDS:
		for p: Variant in _lane_points(_lane_by_id(_lanes(data), id)):
			var v := _point_v2(p)
			for rect_id: String in lane_counts.keys():
				if _in_water_rect(waters, v.x, v.y, rect_id):
					lane_counts[rect_id] += 1
					break # one point per lane is enough to place the lane in that pool
	t.assert_true(int(lane_counts["upper"]) >= 1,
		"at least 1 lane must fish the upper ledge pool (rect 'upper'); got %d" % int(lane_counts["upper"]))
	t.assert_true(int(lane_counts["mid"]) >= 1,
		"at least 1 lane must fish the mid ledge pool (rect 'mid'); got %d" % int(lane_counts["mid"]))
	t.assert_true(int(lane_counts["low"]) >= 1,
		"at least 1 lane must fish the low ledge pool (rect 'low'); got %d" % int(lane_counts["low"]))
	t.assert_true(int(lane_counts["pool"]) >= 2,
		"at least 2 lanes must fish the plunge pool (rect 'pool'); got %d" % int(lane_counts["pool"]))
