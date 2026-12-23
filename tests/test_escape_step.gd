extends RefCounted
# Escape-only-when-trapped test (job: escape-only-when-trapped).
#
# (a) test_walls_do_not_hop: for stream2, terraced_pool, cascade_steps, reed_marsh
#     and town, walk from the spawn in all 8 compass directions until a 0.05 m move
#     is blocked. The blocked spots and the path positions where the press is blocked
#     are ordinary walls / shore edges. Pressing 0.05 m into each wall for 60 frames
#     must leave the position unchanged except a normal slide along the pressed
#     direction's own x or z part — never against the press, never up more than the
#     normal probe rise limit (0.12 m + 30° over geo_probe 0.25 m).
# (a2) test_false_traps_do_not_move: the old escape fired whenever the 0.25 m slope
#     probe blocked all four cardinal 0.12 m moves, even when a legal diagonal 0.05 m
#     move existed (a false trap), hopping the angler 0.12 m sideways in an unrelated
#     direction. Scanning the real height grids: every position where the press is
#     blocked AND a normal move exists (8 directions at 0.05 m and 0.12 m) must not
#     move at all.
# (b) test_synthetic_notch_escapes: a one-cell, 0.7 m deep notch built in memory:
#     pressing toward higher ground escapes within 2 s (40 frames).
# (c) test_reed_marsh_notch_escapes: the original reed_marsh notch (height cell
#     (ix 127, iz 140) = -0.10, restored in memory) traps the angler at the playtest
#     position; pressing toward the higher bank (+z) escapes within 2 s.

const STEP_M := 0.05
const N := 0.7071067811865476
const DIRS8 := [
	Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
	Vector2(N, N), Vector2(N, -N), Vector2(-N, N), Vector2(-N, -N),
]
const AREAS := ["stream2", "terraced_pool", "cascade_steps", "reed_marsh", "town"]
const MAX_RISE := 0.12 + tan(deg_to_rad(30.0)) * 0.25  # normal probe rise limit
const SCAN_M := 0.25
const NOTCH_POS := Vector3(-0.1118, 0.3338, 3.5696)
const NOTCH_CELL := 140 * 257 + 127  # reed_marsh height grid, (ix 127, iz 140)
const NOTCH_OLD_H := -0.10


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


func _area_of(t, area: String) -> Array:
	# [geo, spawn position with y on the ground]
	var data := _json_file(t, "data/areas/%s.json" % area)
	if data.is_empty():
		return [null, Vector3.ZERO]
	var geo := AreaGeo.for_area(data)
	var sp: Array = data.get("spawn", [0.0, 0.0, 0.0])
	var x := float(sp[0])
	var z := float(sp[2])
	return [geo, Vector3(x, geo.ground_y(x, z), z)]


func _press_blocked(geo: AreaGeo, p: Vector3, d: Vector2) -> bool:
	return geo._try_step(p, d * STEP_M) == null \
		and geo._try_step(p, Vector2(d.x * STEP_M, 0.0)) == null \
		and geo._try_step(p, Vector2(0.0, d.y * STEP_M)) == null


func _legal_move_exists(geo: AreaGeo, p: Vector3) -> bool:
	for d in DIRS8:
		if geo._try_step(p, d * STEP_M) != null:
			return true
		if geo._try_step(p, d * 0.12) != null:
			return true
	return false


func test_walls_do_not_hop(t) -> void:
	for area in AREAS:
		var pair := _area_of(t, area)
		var geo: AreaGeo = pair[0]
		if geo == null or not geo.has_terrain():
			continue
		var start: Vector3 = pair[1]
		var walls := {}
		for d in DIRS8:
			var p := start
			for _i in 2000:
				if _press_blocked(geo, p, d):
					var k := "%.2f,%.2f" % [p.x, p.z]
					if not walls.has(k):
						walls[k] = {"pos": p, "dir": d}
				var r := geo.move(p, d * STEP_M)
				if r == p:
					break
				p = r
		t.assert_true(not walls.is_empty(),
			"%s: walking from spawn found no wall to press into" % area)
		var pressed := 0
		for k in walls:
			if pressed >= 80:
				break
			var w: Dictionary = walls[k]
			var p: Vector3 = w["pos"]
			var d: Vector2 = w["dir"]
			pressed += 1
			for _f in 60:
				var r := geo.move(p, d * STEP_M)
				if r == p:
					continue
				var dx := r.x - p.x
				var dz := r.z - p.z
				var slide := (absf(dx) <= STEP_M + 1.0e-6 and absf(dz) <= 1.0e-6) \
					or (absf(dz) <= STEP_M + 1.0e-6 and absf(dx) <= 1.0e-6)
				t.assert_true(slide,
					"%s wall (%.2f, %.2f) dir %s: press moved (%.3f, %.3f), not a slide along the pressed axis" % [
						area, p.x, p.z, d, dx, dz])
				t.assert_true(d.x * dx + d.y * dz >= -1.0e-6,
					"%s wall (%.2f, %.2f) dir %s: press moved against the pressed direction" % [area, p.x, p.z, d])
				t.assert_true(r.y - p.y <= MAX_RISE + 1.0e-6,
					"%s wall (%.2f, %.2f): press stepped up %.3f m (> normal %.3f)" % [area, p.x, p.z, r.y - p.y, MAX_RISE])


func test_false_traps_do_not_move(t) -> void:
	for area in AREAS:
		var pair := _area_of(t, area)
		var geo: AreaGeo = pair[0]
		if geo == null or not geo.has_terrain():
			continue
		var bad: Array = []
		var x := geo._x0 + 0.25
		while x < geo._x0 + float(geo._nx - 1) * geo._cell:
			var z := geo._z0 + 0.25
			while z < geo._z0 + float(geo._nz - 1) * geo._cell:
				var p := Vector3(x, geo.ground_y(x, z), z)
				if not is_nan(p.y):
					for d in DIRS8:
						if _press_blocked(geo, p, d) and _legal_move_exists(geo, p):
							var r := geo.move(p, d * STEP_M)
							if r != p and bad.size() < 50:
								bad.append("%s (%.2f, %.2f) dir %s -> (%.3f, %.3f)" % [area, x, z, d, r.x, r.z])
				z += SCAN_M
			x += SCAN_M
		t.assert_true(bad.is_empty(),
			"escape fired at a false trap (a normal move exists): %s" % ", ".join(bad))


func test_synthetic_notch_escapes(t) -> void:
	var geo := AreaGeo.new()
	geo._has_terrain = true
	geo._x0 = 0.0
	geo._z0 = 0.0
	geo._cell = 0.125
	geo._nx = 7
	geo._nz = 7
	geo._h = PackedFloat32Array()
	geo._h.resize(49)
	for i in 49:
		geo._h[i] = 1.0
	geo._h[3 * 7 + 3] = 0.3  # one-cell notch, 0.7 m deep
	var p := Vector3(0.4375, 0.3, 0.4375)  # notch floor centre
	var escaped := false
	for _f in 40:
		p = geo.move(p, Vector2(STEP_M, 0.0))
		if p.x > 0.5:
			escaped = true
			break
	t.assert_true(escaped,
		"synthetic 0.7 m notch: angler did not escape toward higher ground within 2 s (ended at %.3f, %.3f)" % [p.x, p.z])


func test_reed_marsh_notch_escapes(t) -> void:
	var pair := _area_of(t, "reed_marsh")
	var geo: AreaGeo = pair[0]
	if geo == null or not geo.has_terrain():
		return
	geo._h[NOTCH_CELL] = NOTCH_OLD_H  # restore the original notch in memory
	var p := NOTCH_POS
	var escaped := false
	for _f in 40:
		p = geo.move(p, Vector2(0.0, STEP_M))  # press toward the higher bank (+z)
		if p.z > 3.75 and geo.ground_y(p.x, p.z) >= 0.45:
			escaped = true
			break
	t.assert_true(escaped,
		"reed_marsh original notch: angler did not escape within 2 s (ended at %.3f, %.3f, y %.3f)" % [p.x, p.z, p.y])