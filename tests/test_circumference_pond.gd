extends RefCounted
# Circumference Pond: the wired-up pond area reached from Cedar Town's exit_E
# (the old procedural Mirror Pond is shelved). Checks the area json contract
# (pond ecology, 6 lanes, camp chair + idle lane, the untouched inlet footbridge),
# the save migration that retires the old "pond" area id, full-ring walkability
# over the baked terrain (spawn -> east shore -> footbridge -> camp chair ->
# west shore -> to_town -> spawn, plus the stepping stones out to and back from
# stance_island), and a live instantiation of the scene (Bridge_inlet present,
# static triangle budget).

const AREA_ID := "circumference_pond"
const AREA_SCENE := "res://game/scenes/circumference_pond.tscn"
const MAX_STEP_DY := 0.20
const MAX_STATIC_TRIS := 900000
const ISLAND := Vector2(1.3, -5.0)  # stance_island, from the terrain kit socket

# Ring waypoints on the bank terrace and across the inlet footbridge:
# spawn -> east shore -> footbridge -> camp chair -> west shore -> to_town -> spawn.
const RING: Array[Vector2] = [
	Vector2(-0.5, 4.73), Vector2(5.0, 4.5), Vector2(8.5, 3.0), Vector2(9.5, 0.0),
	Vector2(9.5, -5.0), Vector2(9.0, -9.0), Vector2(7.5, -11.3), Vector2(6.8, -12.2),
	Vector2(0.3, -12.2), Vector2(-1.5, -12.5), Vector2(-3.0, -12.6), Vector2(-5.5, -12.3),
	Vector2(-8.0, -10.5), Vector2(-9.0, -7.0), Vector2(-9.5, -3.0), Vector2(-9.5, -0.3),
	Vector2(-8.0, 2.5), Vector2(-4.0, 4.5), Vector2(-0.5, 4.73),
]

# Stepping-stone hop chain from the island back to the spawn shore (stone tops
# at 0.1 m from the terrain kit's checks.json; the shore ramp near z = 3.5).
const STONE_HOPS: Array[Vector2] = [
	Vector2(1.3, -5.0), Vector2(1.3, -4.2), Vector2(1.3, -3.75), Vector2(1.3, -3.4),
	Vector2(1.15, -3.0), Vector2(1.4, -2.0), Vector2(1.6, -0.8), Vector2(1.8, 0.4),
	Vector2(1.95, 1.6), Vector2(1.2, 3.6), Vector2(-0.5, 4.73),
]


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


func _load_area(t, area_id: String) -> Dictionary:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return {}
	var area: Dictionary = g.load_area(area_id)
	t.assert_true(not area.is_empty(), "Game.load_area('%s') must return a non-empty area" % area_id)
	return area


func _arr3(a: Variant) -> Vector3:
	var arr := a as Array
	if arr == null or arr.size() < 3:
		return Vector3.ZERO
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


# The area json contract: pond ecology, 6 lanes, camp chair + idle lane, the
# untouched inlet footbridge, and the to_town signpost dropping the angler at
# the town east exit.
func test_area_json_contract(t) -> void:
	var area := _load_area(t, AREA_ID)
	if area.is_empty():
		return
	t.assert_eq(str(area.get("id", "")), AREA_ID, "area id must be '%s'" % AREA_ID)
	t.assert_eq(str(area.get("ecology_id", "")), "pond", "ecology_id must be 'pond'")
	var lanes: Variant = area.get("lanes", null)
	t.assert_true(lanes is Array and (lanes as Array).size() == 6,
		"circumference_pond must have exactly 6 lanes (got %s)" % str(lanes))
	var chair := _arr3(area.get("camp_chair", null))
	t.assert_near(chair.distance_to(Vector3(-3.0, 0.3, -12.6)), 0.0, 0.001,
		"camp_chair must sit at [-3.0, 0.3, -12.6] (got %s)" % str(chair))
	t.assert_eq(str(area.get("idle_lane", "")), "idle_shallows", "idle_lane must be 'idle_shallows'")
	var bridges: Variant = area.get("bridges", null)
	t.assert_true(bridges is Array and (bridges as Array).size() == 1,
		"circumference_pond must have exactly 1 bridge (got %s)" % str(bridges))
	if bridges is Array and not (bridges as Array).is_empty():
		var b := bridges[0] as Dictionary
		t.assert_eq(str(b.get("id", "")), "inlet", "bridges[0] must be the 'inlet' footbridge")
		t.assert_eq(str(b.get("model", "")), "res://game/assets/models/p_footbridge_walk.glb",
			"bridges[0] must use p_footbridge_walk.glb")
		var bp := _arr3(b.get("pos", null))
		t.assert_near(bp.distance_to(Vector3(3.546, 0.3, -12.2)), 0.0, 0.001,
			"bridges[0] pos must be [3.546, 0.3, -12.2] (got %s)" % str(bp))
		t.assert_near(float(b.get("rot_y", NAN)), 90.0, 0.001,
			"bridges[0] rot_y must be 90 (got %s)" % str(b.get("rot_y", null)))
	var signposts: Variant = area.get("signposts", null)
	t.assert_true(signposts is Array, "circumference_pond must have a 'signposts' array")
	var to_town_found := false
	if signposts is Array:
		for raw in signposts as Array:
			if not (raw is Dictionary) or str((raw as Dictionary).get("id", "")) != "to_town":
				continue
			to_town_found = true
			var sp := raw as Dictionary
			t.assert_eq(str(sp.get("target_area", "")), "town", "to_town must target 'town'")
			t.assert_eq(str(sp.get("target_scene", "")), "res://game/scenes/town.tscn",
				"to_town must target town.tscn")
			var ts := _arr3(sp.get("target_spawn", null))
			t.assert_near(ts.distance_to(Vector3(54.2, 0.3, -2.8)), 0.0, 0.001,
				"to_town target_spawn must be [54.2, 0.3, -2.8] (got %s)" % str(ts))
	t.assert_true(to_town_found, "circumference_pond must have a 'to_town' signpost")


# A save carrying the retired "pond" area id starts in Cedar Town, like
# "stream" and "hub" before it.
func test_save_migrates_retired_pond_id(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var save := root.get_node_or_null("Save")
	t.assert_true(save != null, "Save autoload missing")
	if save == null:
		return
	for retired in ["pond", "stream", "hub"]:
		var out: Dictionary = save.call("migrate", {"area_id": retired})
		t.assert_eq(str(out.get("area_id", "")), "town",
			"Save.migrate must map the retired area '%s' to 'town'" % retired)


# Full-ring walkability on the baked terrain: every sampled point has a finite
# ground_y and every 0.25 m step changes height by at most 0.20 m. Then the
# stepping-stone hops island -> shore -> island, one stone per step.
func test_full_ring_and_stone_walkability(t) -> void:
	var area := _load_area(t, AREA_ID)
	if area.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	t.assert_true(geo.has_terrain(), "circumference_pond must have a terrain height grid")
	if not geo.has_terrain():
		return
	# Dense ring walk: spawn -> east shore -> footbridge -> camp chair -> west
	# shore -> to_town -> spawn.
	var worst := 0.0
	var worst_at := ""
	var nonfinite := 0
	var prev := NAN
	for i in range(RING.size() - 1):
		var a: Vector2 = RING[i]
		var b: Vector2 = RING[i + 1]
		var n := maxi(2, int(ceil(a.distance_to(b) / 0.25)))
		for k in range(n + 1):
			var p := a.lerp(b, float(k) / float(n))
			var gy := geo.ground_y(p.x, p.y)
			if not is_finite(gy):
				nonfinite += 1
				continue
			if is_finite(prev) and absf(gy - prev) > worst:
				worst = absf(gy - prev)
				worst_at = "(%.2f, %.2f)" % [p.x, p.y]
			prev = gy
	t.assert_eq(nonfinite, 0, "every point on the ring must have a finite ground_y (%d were not)" % nonfinite)
	t.assert_true(worst <= MAX_STEP_DY,
		"ring step height deltas must stay <= %.2f m (worst %.3f m at %s)" % [MAX_STEP_DY, worst, worst_at])
	# Landmarks on the ring: the footbridge deck, the camp chair and the sign.
	t.assert_near(geo.ground_y(3.546, -12.2), 0.3 + 0.28, 0.02,
		"the footbridge deck centre must stand at ~0.58 m (got %s)" % str(geo.ground_y(3.546, -12.2)))
	t.assert_true(is_finite(geo.ground_y(-3.0, -12.6)), "the camp chair spot must have finite ground")
	t.assert_near(geo.ground_y(-3.0, -12.6), 0.3, 0.05, "the camp chair spot must sit at ~0.3 m")
	t.assert_near(geo.ground_y(-9.5, -0.3), 0.3, 0.05, "the to_town signpost spot must sit at ~0.3 m")
	# Stepping stones: island (stance_island, ~0.35 m) to the spawn shore and back.
	t.assert_near(geo.ground_y(ISLAND.x, ISLAND.y), 0.35, 0.05,
		"stance_island must stand at ~0.35 m (got %s)" % str(geo.ground_y(ISLAND.x, ISLAND.y)))
	var hops_rev: Array[Vector2] = []
	for i in range(STONE_HOPS.size() - 1, -1, -1):
		hops_rev.append(STONE_HOPS[i])
	for hops in [STONE_HOPS, hops_rev]:
		for i in range(hops.size() - 1):
			var from_gy := geo.ground_y(hops[i].x, hops[i].y)
			var to_gy := geo.ground_y(hops[i + 1].x, hops[i + 1].y)
			t.assert_true(is_finite(from_gy) and is_finite(to_gy),
				"stepping-stone hop %d->%d must have finite ground (got %s / %s)" % [i, i + 1, str(from_gy), str(to_gy)])
			t.assert_true(absf(to_gy - from_gy) <= MAX_STEP_DY,
				"stepping-stone hop %d->%d must rise/fall at most %.2f m (got %.3f m)"
					% [i, i + 1, MAX_STEP_DY, absf(to_gy - from_gy)])


# The scene instantiates live: the inlet footbridge node exists and the whole
# area stays under the static triangle budget.
func test_scene_instantiates_with_bridge_and_tri_budget(t) -> void:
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
	t.assert_eq(str(area.get("area_id")), AREA_ID, "the scene root must carry area_id '%s'" % AREA_ID)
	t.assert_true(area.get_node_or_null("Bridge_inlet") != null,
		"the live area must build the 'Bridge_inlet' footbridge node")
	var tris := _static_triangles(area)
	t.assert_true(tris > 0, "the live area must contain static mesh triangles")
	t.assert_true(tris < MAX_STATIC_TRIS,
		"static triangles must stay below %d (got %d)" % [MAX_STATIC_TRIS, tris])
	area.free()


func _static_triangles(node: Node) -> int:
	var total := 0
	for child in node.get_children():
		if child is MeshInstance3D:
			var mesh := (child as MeshInstance3D).mesh
			if mesh is ArrayMesh:
				var am := mesh as ArrayMesh
				for i in am.get_surface_count():
					total += int(am.surface_get_array_len(i) / 3)
		total += _static_triangles(child)
	return total