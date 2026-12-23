extends RefCounted
# No-traps test (playtest 2026-06 bug: angler stuck at (-0.1118, 0.3338, 3.5696)
# in reed_marsh, swallowed by a one-cell notch in the bank edge at height cell
# (ix 127, iz 140) = -0.10 while neighbours were 0.60/0.61/0.62).
#
# (a) From exactly that stuck position the angler must be able to walk back to
#     within SPAWN_EPS of the area spawn, using the real AreaGeo.move in ~0.05 m
#     steps over the 8 directions.
# (b) For the five zone areas, flood outward from the spawn with the same steps
#     (positions binned to ~0.06 m, each bin expanded from up to K_POS distinct
#     landing positions so bin-level dedup cannot hide an exit) and assert no
#     fully-expanded reached bin is a trap: every such bin must have a route back
#     to the spawn bin in the move graph. Bins cut off by the move budget are not
#     asserted (frontier, not proven traps).
#
# Approximation note: a bin is an abstraction of a 0.06 m box, not a point; a
# point-stuck position is caught when every stored position of its bin fails all
# 8 moves (the bin then has no route back). This is the practical middle ground
# between exact position-level flood (too slow) and single-position-per-bin
# (misses exits that need a second step inside the bin).

const STEP_M := 0.05
const BIN_M := 0.06
const K_POS := 3
const SPAWN_EPS := 0.5
const MAX_MOVES_A := 500000
const MAX_MOVES_B := 120000

const AREAS := ["reed_marsh", "cascade_steps", "terraced_pool", "stream2", "circumference_pond"]
const STUCK_POS := Vector3(-0.1118, 0.3338, 3.5696)
const N := 0.7071067811865476
const DIRS8 := [
	Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
	Vector2(N, N), Vector2(N, -N), Vector2(-N, N), Vector2(-N, -N),
]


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


static func _binkey(x: float, z: float) -> int:
	return (int(round(x / BIN_M)) + 1024) * 2048 + (int(round(z / BIN_M)) + 1024)


func _flood(geo: AreaGeo, start: Vector3, spawn: Vector3, max_moves: int,
		k_pos: int, stop_within: float) -> Dictionary:
	# BFS over bins under the real move rule. stop_within < 0 disables the
	# early exit; otherwise the flood stops as soon as a landing is within
	# stop_within of spawn and sets found = true.
	var skey := _binkey(start.x, start.z)
	var reached := {skey: true}
	var positions := {skey: [start]}
	var expanded := {}
	var edges := {}
	var queue := [skey]
	var head := 0
	var moves := 0
	var truncated := false
	var found := stop_within >= 0.0 and Vector2(start.x - spawn.x, start.z - spawn.z).length() <= stop_within
	while head < queue.size():
		if found or moves >= max_moves:
			if moves >= max_moves and not found:
				truncated = true
			break
		var key: int = queue[head]
		head += 1
		if expanded.has(key):
			continue
		var outs: Array = []
		var done := true
		for p in positions[key]:
			for d in DIRS8:
				if moves >= max_moves:
					truncated = true
					done = false
					break
				var r := geo.move(p, d * STEP_M)
				moves += 1
				if r == p:
					continue
				var rk := _binkey(r.x, r.z)
				outs.append(rk)
				if not reached.has(rk):
					reached[rk] = true
					positions[rk] = [r]
					queue.append(rk)
					if stop_within >= 0.0 and Vector2(r.x - spawn.x, r.z - spawn.z).length() <= stop_within:
						found = true
				elif positions[rk].size() < k_pos:
					positions[rk].append(r)
			if not done:
				break
		if done:
			expanded[key] = true
		edges[key] = outs
	return {
		"reached": reached, "positions": positions, "expanded": expanded,
		"edges": edges, "truncated": truncated, "found": found, "moves": moves,
	}


func _spawn_of(t, area: String) -> Vector3:
	var data := _json_file(t, "data/areas/%s.json" % area)
	var sp: Array = data.get("spawn", [0.0, 0.0, 0.0])
	return Vector3(float(sp[0]), float(sp[1]), float(sp[2]))


func test_stuck_angler_can_get_back(t) -> void:
	# (a) The exact playtest stuck position must not trap the angler: from it,
	# under the real move rule, the spawn of reed_marsh must be reachable.
	var data := _json_file(t, "data/areas/reed_marsh.json")
	var geo := AreaGeo.for_area(data)
	var spawn := _spawn_of(t, "reed_marsh")
	var res := _flood(geo, STUCK_POS, spawn, MAX_MOVES_A, 2, SPAWN_EPS)
	t.assert_true(res["found"] as bool,
		"stuck angler at (%.4f, %.4f) cannot get within %.1f m of reed_marsh spawn %s (moves %d, truncated %s)" % [
			STUCK_POS.x, STUCK_POS.z, SPAWN_EPS, spawn, res["moves"], res["truncated"]])


func test_no_traps_in_zone_areas(t) -> void:
	# (b) Flood each zone area from its spawn; no fully-expanded reached bin may
	# lack a route back to the spawn bin.
	for area in AREAS:
		var data := _json_file(t, "data/areas/%s.json" % area)
		if data.is_empty():
			continue
		var geo := AreaGeo.for_area(data)
		var spawn := _spawn_of(t, area)
		var start := Vector3(spawn.x, geo.ground_y(spawn.x, spawn.z), spawn.z)
		var res := _flood(geo, start, spawn, MAX_MOVES_B, K_POS, -1.0)
		var skey := _binkey(spawn.x, spawn.z)
		# reverse reachability: radj[target] = bins that move into target
		var radj := {}
		for key in (res["edges"] as Dictionary).keys():
			for o in (res["edges"][key] as Array):
				if not radj.has(o):
					radj[o] = []
				(radj[o] as Array).append(key)
		var can := {skey: true}
		var q := [skey]
		var h := 0
		while h < q.size():
			var k: int = q[h]
			h += 1
			for a in radj.get(k, []):
				if not can.has(a):
					can[a] = true
					q.append(a)
		var traps: Array = []
		for key in (res["expanded"] as Dictionary).keys():
			if not can.has(key):
				var p: Vector3 = (res["positions"][key] as Array)[0]
				traps.append("(%.2f, %.2f)" % [p.x, p.z])
		t.assert_true(traps.is_empty(),
			"%s: %d trapped bins with no route back to spawn, e.g. %s" % [
				area, traps.size(), ", ".join(traps.slice(0, 5))])