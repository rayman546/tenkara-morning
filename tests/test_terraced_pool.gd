extends RefCounted
# Failing tests for the terraced pool zone (bridges + walk routes).
# The area json/terrain are already in the repo, but the "bridges" list is
# empty today: the angler cannot cross from the south shore over the island
# to the far shore. These tests fail today through assertion lines only —
# no bridges means the water gaps at z ~ 1.5 and z ~ -3.05..-5.3 have pond-bed
# ground (~ -0.43) instead of a walkable deck, so every crossing step is a
# 0.7 m+ drop, and the far stair strip does not start at the 0.55 bank yet.

const AREA_ID := "terraced_pool"
const AREA_JSON := "res://data/areas/terraced_pool.json"
const AREA_SCENE := "res://game/scenes/terraced_pool.tscn"
const BRIDGE_MODEL := "res://game/assets/models/p_footbridge_walk.glb"
const STEP_M := 0.25 # sample spacing of a walk leg
const MAX_STEP_DY := 0.35 # biggest height change between consecutive samples
const ISLAND_X := -1.6 # the island sits on x = -1.6
const SPAWN_Y := 0.55 # near-bank / island standing height
const FAR_TERRACE_Y := 1.65 # far terrace standing height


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


func _arr3(a: Variant) -> Vector3:
	var arr := a as Array
	if arr == null or arr.size() < 3:
		return Vector3.ZERO
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


# Walk the 2D polyline in STEP_M samples; every sample must have finite
# ground and no consecutive pair may change height by more than MAX_STEP_DY.
# AreaGeo.ground_y is bridge-deck-aware: a bridge deck over water reads as the
# deck top, never as the pond bed underneath.
func _walk_polyline(t, geo: AreaGeo, points: Array[Vector2], label: String) -> void:
	t.assert_true(points.size() >= 2, "%s needs at least two points" % label)
	if points.size() < 2:
		return
	var prev := NAN
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var dist := a.distance_to(b)
		if dist <= 0.0:
			continue
		var n := maxi(1, int(ceil(dist / STEP_M)))
		for k in range(n + 1):
			var p := a.lerp(b, float(k) / float(n))
			var gy := geo.ground_y(p.x, p.y)
			t.assert_true(is_finite(gy),
				"%s hits no ground at (%.2f, %.2f)" % [label, p.x, p.y])
			if not is_finite(gy):
				prev = NAN
				continue
			if is_finite(prev):
				t.assert_true(absf(gy - prev) <= MAX_STEP_DY,
					"%s has a %.2f m step at (%.2f, %.2f): ground_y %.2f -> %.2f"
						% [label, absf(gy - prev), p.x, p.y, prev, gy])
			prev = gy


# 1) The scene instantiates and the baked height grid carries the zone: the
# spawn (0, 0.55, 6.0) stands on the 0.55 m near bank.
func test_zone_loads(t) -> void:
	var scene := load(AREA_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % AREA_SCENE)
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % AREA_SCENE)
	if area == null:
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(area)
	t.assert_eq(str(area.get("area_id")), AREA_ID,
		"the scene root must carry area_id '%s'" % AREA_ID)
	area.free()

	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "terraced_pool must load its baked height grid")
	if not geo.has_terrain():
		return
	var spawn := _arr3(data.get("spawn", null))
	t.assert_near(spawn.y, SPAWN_Y, 0.001, "the area spawn must sit at y %.2f" % SPAWN_Y)
	var gy := geo.ground_y(spawn.x, spawn.z)
	t.assert_near(gy, SPAWN_Y, 0.05,
		"spawn (%.2f, %.2f) ground must be ~%.2f (got %s)" % [spawn.x, spawn.z, SPAWN_Y, str(gy)])


# 2) The area data must carry at least two footbridges: A from the south shore
# to the island along x = -1.6 (pos z within the 1.5 .. -0.75 span), B from
# the island's north edge to the far shore strip (pos z within -3.05 .. -5.3).
# Both use p_footbridge_walk.glb. This FAILS today: "bridges" is [].
func test_bridges_cross_water(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var bridges: Variant = data.get("bridges", null)
	t.assert_true(bridges is Array and (bridges as Array).size() >= 2,
		"terraced_pool must have >= 2 walkable bridges to cross the water (got %s)" % str(bridges))
	if not (bridges is Array) or (bridges as Array).size() < 2:
		return
	var bridge_a: Dictionary = {}
	var bridge_b: Dictionary = {}
	for raw in bridges as Array:
		if not (raw is Dictionary):
			continue
		var b := raw as Dictionary
		var pos := _arr3(b.get("pos", null))
		if absf(pos.x - ISLAND_X) > 0.1:
			continue
		if pos.z <= 1.5 and pos.z >= -0.75 and bridge_a.is_empty():
			bridge_a = b
		elif pos.z <= -3.05 and pos.z >= -5.3 and bridge_b.is_empty():
			bridge_b = b
	t.assert_true(not bridge_a.is_empty(),
		"bridge A must span the south shore to the island along x = %.1f with pos z in [-0.75, 1.5]" % ISLAND_X)
	t.assert_true(not bridge_b.is_empty(),
		"bridge B must span the island's north edge to the far shore strip with pos z in [-5.3, -3.05]")
	for entry in [bridge_a, bridge_b]:
		if entry.is_empty():
			continue
		t.assert_eq(str(entry.get("model", "")), BRIDGE_MODEL,
			"both terraced-pool bridges must use %s" % BRIDGE_MODEL)


# 3) The angler can walk the full route on foot: spawn -> south shore ->
# island (bridge A) -> north (bridge B) -> far shore strip, in 0.25 m steps
# with every height change <= 0.35 m. FAILS today: no bridges, so the water
# gaps read as pond-bed ground ~0.7 m below the bank.
func test_walk_route(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "terraced_pool must have terrain for a walkability check")
	if not geo.has_terrain():
		return
	var route: Array[Vector2] = [
		Vector2(0.0, 6.0), Vector2(ISLAND_X, 1.9), Vector2(ISLAND_X, -0.2),
		Vector2(ISLAND_X, -4.0), Vector2(ISLAND_X, -6.0),
	]
	_walk_polyline(t, geo, route, "terraced_pool walk route spawn -> island -> far shore")


# 4) The far stairs: along x = 5.2 from z = -5.6 to z = -8.0 the ground rises
# from ~0.55 (bank) to ~1.65 (far terrace) in steps of at most 0.35 m.
func test_far_stairs(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "terraced_pool must have terrain for the stair check")
	if not geo.has_terrain():
		return
	var x := 5.2
	var start_gy := geo.ground_y(x, -5.6)
	var end_gy := geo.ground_y(x, -8.0)
	t.assert_near(start_gy, SPAWN_Y, 0.05,
		"the far stairs must start on the ~%.2f bank at (5.2, -5.6) (got %s)" % [SPAWN_Y, str(start_gy)])
	t.assert_near(end_gy, FAR_TERRACE_Y, 0.05,
		"the far stairs must end on the ~%.2f terrace at (5.2, -8.0) (got %s)" % [FAR_TERRACE_Y, str(end_gy)])
	var stairs: Array[Vector2] = []
	var z := -5.6
	while z > -8.0 + 0.001:
		stairs.append(Vector2(x, z))
		z -= STEP_M
	stairs.append(Vector2(x, -8.0))
	_walk_polyline(t, geo, stairs, "terraced_pool far stairs")