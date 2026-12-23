extends RefCounted
# Heron Reach (reed_marsh) lanes test: the design 2026-12-22-two-view-camera-fish-shadows.md
# says the lanes are copied from the pond and several points are on dry ground; they need
# their own lanes, all in water and castable from a bank or the pier. These tests FAIL
# today through assertion lines only: lane "shadows" counts do not exist in the data yet,
# and some points sit on dry ground. Data is JSON only; AreaGeo (depth, ground_y, move)
# is the real movement/geometry rule. If a future helper is missing, reach it dynamically
# (has_method / load) so failures stay assertion lines, not parse errors.

const AREA_PATH := "res://data/areas/reed_marsh.json"
const LANE_IDS: Array[String] = [
	"riffle_run", "marsh_edge", "island_drop", "willow_deep", "pier_drop", "idle_shallows",
]
const LANE_WIDTH := 1.3
const SHADOWS_MIN := 1
const SHADOWS_MAX := 3
const MIN_POINTS := 3
const DEPTH_MIN := 0.15
const DEPTH_MAX := 0.55
const CAST_REACH_M := 3.3 # casting reach 3.6 m minus angler margin, per job brief
const LANE_SEPARATION_M := 1.5
const BFS_CELL := 0.25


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


func _lane_points(lane: Dictionary) -> Array:
	var pts: Variant = lane.get("points", [])
	return pts if pts is Array else []


func _point_v2(p: Variant) -> Vector2:
	if p is Array and (p as Array).size() >= 2:
		return Vector2(float((p as Array)[0]), float((p as Array)[1]))
	return Vector2.ZERO


# Water depth at (x, z) under the real rule: water level above ground, 0.0 when dry
# or when a walkable deck overrides the terrain (the pier is checked separately).
func _water_depth(geo: AreaGeo, x: float, z: float) -> float:
	var level := geo.water_level(x, z)
	if is_nan(level):
		return 0.0
	return maxf(0.0, level - geo.ground_y(x, z))


# True when (x, z) sits on the deck footprint of a bridge record (same local-frame
# transform AreaGeo._bridge_y uses), so a lane point may not hang under the pier.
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
# movement rule: max step, slope, wade depth, decks). Returns visited cell centres as
# Vector2 nodes on the grid so lane points can be measured against reachable ground.
func _reachable_cells(t, geo: AreaGeo, data: Dictionary) -> Dictionary:
	var bounds: Dictionary = data.get("bounds", {})
	t.assert_true(not bounds.is_empty(), "reed_marsh must declare bounds for the BFS grid")
	if bounds.is_empty():
		return {}
	var x0 := float(bounds.get("min_x", -13.0))
	var z0 := float(bounds.get("min_z", -9.5))
	var nx: int = int(floor((float(bounds.get("max_x", 13.0)) - x0) / BFS_CELL)) + 1
	var nz: int = int(floor((float(bounds.get("max_z", 14.0)) - z0) / BFS_CELL)) + 1
	var spawn: Array = data.get("spawn", [0.0, 0.55, 0.0])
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
	return {
		"nx": nx, "nz": nz, "x0": x0, "z0": z0, "cells": visited.keys(),
	}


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


# The six lane ids must stay (species preferred_lanes use them).
func test_lane_ids_exist(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	var lanes := _lanes(data)
	var ids: Array[String] = []
	for raw in lanes:
		if raw is Dictionary:
			ids.append(str((raw as Dictionary).get("id", "")))
	for id in LANE_IDS:
		t.assert_true(ids.has(id),
			"reed_marsh lanes must keep id '%s' (species preferred_lanes use them); found %s" % [id, str(ids)])


# Every lane: >= 3 points, width 1.3, and 1..3 shadows (the fish-shadow count from the
# design; the field does not exist in the data yet, so this is red today).
func test_lane_shape(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	var lanes := _lanes(data)
	for id in LANE_IDS:
		var lane: Dictionary = {}
		for raw in lanes:
			if raw is Dictionary and str((raw as Dictionary).get("id", "")) == id:
				lane = raw as Dictionary
				break
		if lane.is_empty():
			t.assert_true(false, "lane '%s' is missing" % id)
			continue
		t.assert_true(_lane_points(lane).size() >= MIN_POINTS,
			"lane '%s' must have >= %d points (has %d)" % [id, MIN_POINTS, _lane_points(lane).size()])
		t.assert_near(float(lane.get("width", 0.0)), LANE_WIDTH, 0.0001,
			"lane '%s' width must be %s m (shadows wander inside the lane)" % [id, str(LANE_WIDTH)])
		t.assert_true(lane.has("shadows"),
			"lane '%s' must declare 'shadows' (1..3 fish drawn from the ecology; the design says never zero)" % id)
		if lane.has("shadows"):
			var shadows: Variant = lane["shadows"]
			var count := -1
			if shadows is Array:
				count = (shadows as Array).size()
			elif shadows is int or shadows is float:
				count = int(shadows)
			t.assert_true(count >= SHADOWS_MIN and count <= SHADOWS_MAX,
				"lane '%s' shadows count must be %d..%d (got %s)" % [id, SHADOWS_MIN, SHADOWS_MAX, str(shadows)])


# Every point and every midpoint between consecutive points: water depth 0.15..0.55
# (level - ground_y) and not under the pier deck. Copied-from-pond points on dry
# ground fail here today.
func test_lane_points_in_water(t) -> void:
	var data := _load_area(t)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	var bridges: Array = data.get("bridges", [])
	for id in LANE_IDS:
		var pts: Array = []
		for raw in _lanes(data):
			if raw is Dictionary and str((raw as Dictionary).get("id", "")) == id:
				pts = _lane_points(raw as Dictionary)
				break
		if pts.is_empty():
			continue
		var samples: Array[Vector2] = []
		for i in pts.size():
			samples.append(_point_v2(pts[i]))
		for i in range(pts.size() - 1):
			samples.append((_point_v2(pts[i]) + _point_v2(pts[i + 1])) * 0.5)
		for s: Vector2 in samples:
			var depth := _water_depth(geo, s.x, s.y)
			t.assert_true(depth >= DEPTH_MIN and depth <= DEPTH_MAX,
				"lane '%s' sample %s water depth must be %.2f..%.2f m (got %.3f; level - ground_y)"
					% [id, str(s), DEPTH_MIN, DEPTH_MAX, depth])
			for raw in bridges:
				if raw is Dictionary and _on_deck(raw as Dictionary, s.x, s.y):
					t.assert_true(false,
						"lane '%s' sample %s sits under the pier deck" % [id, str(s)])


# Every point must be within CAST_REACH_M (horizontal) of ground reachable from the
# spawn: BFS over 0.25 m cells with AreaGeo.move, the real movement rule. Casting
# reach is 3.6 m; a lane hanging out of reach of any walkable bank or the pier fails.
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
				"lane '%s' point %s must be within %.2f m of ground reachable from spawn (cast reach 3.6 m; got %.2f m)"
					% [id, str(v), CAST_REACH_M, d])


func _lane_by_id(lanes: Array, id: String) -> Dictionary:
	for raw in lanes:
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == id:
			return raw as Dictionary
	return {}


# Lanes are at least 1.5 m apart, point to point (shadows of two lanes must not overlap).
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