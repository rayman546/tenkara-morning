extends RefCounted
# Walkable 'exits' schema for the six linked areas (data/areas/*.json):
# each area carries an "exits" array of trigger boxes matching its existing
# open signposts (signposts themselves stay unchanged: landmarks + E fallback).
# Every exit dict is {id, min_x, max_x, min_z, max_z, outward_dir, target_scene,
# target_spawn, open}. Checks:
#   1) every area has a non-empty exits array;
#   2) every open exit targets an existing scene file;
#   3) every exit box lies strictly inside its area's bounds and is well formed;
#   4) outward_dir is a normalized [dx, dz];
#   5) every target_spawn lands inside the destination area's bounds and >=
#      2.5 m clear of ALL open exit boxes there, so arriving never ping-pongs
#      back through the return exit (which is itself one of those open boxes);
#   6) the five bidirectional links match in both directions and no area carries
#      extra open exits beyond its expected count.

const AREAS_DIR := "res://data/areas"
const AREA_IDS: Array[String] = [
	"town", "stream2", "circumference_pond", "reed_marsh", "cascade_steps", "terraced_pool",
]
# The five open bidirectional links of the world graph.
const LINKS: Array = [
	["town", "stream2"],
	["town", "circumference_pond"],
	["town", "terraced_pool"],
	["stream2", "cascade_steps"],
	["circumference_pond", "reed_marsh"],
]
# Expected number of open exits per area (pins the schema against strays).
const EXPECTED_OPEN_COUNTS: Dictionary = {
	"town": 3,
	"stream2": 2,
	"circumference_pond": 2,
	"reed_marsh": 1,
	"cascade_steps": 1,
	"terraced_pool": 1,
}
const SPAWN_CLEAR_M := 2.5
const DIR_EPS := 0.001

# circumference_pond's 'to_heron_reach' exit must land the angler on dry ground
# in the WEST half of reed_marsh (as the to_heron_reach signpost already does);
# the old [9.0, 0.3, -3.0] target dropped into the marsh water on the far side.
func test_heron_reach_exit_lands_on_dry_west_ground(t) -> void:
	var pond := _load_area_json(t, "circumference_pond")
	if pond.is_empty():
		return
	var exit: Dictionary = {}
	for e: Dictionary in _open_exits(pond):
		if str(e.get("id", "")) == "to_heron_reach":
			exit = e
	t.assert_true(not exit.is_empty(),
		"circumference_pond must carry an open exit 'to_heron_reach'")
	if exit.is_empty():
		return
	var marsh := _load_area_json(t, "reed_marsh")
	if marsh.is_empty():
		return
	var spawn: Variant = exit.get("target_spawn", null)
	t.assert_true(spawn is Array and (spawn as Array).size() == 3,
		"circumference_pond exit 'to_heron_reach' target_spawn must be an [x, y, z] array")
	if not (spawn is Array) or (spawn as Array).size() != 3:
		return
	var px := float((spawn as Array)[0])
	var pz := float((spawn as Array)[2])
	t.assert_true(px < 0.0,
		"circumference_pond exit 'to_heron_reach' target_spawn (%.2f, %.2f) must stand in the west half of reed_marsh (x < 0)"
			% [px, pz])
	var geo := AreaGeo.for_area(marsh)
	var gy := geo.ground_y(px, pz)
	t.assert_true(is_finite(gy),
		"circumference_pond exit 'to_heron_reach' target_spawn (%.2f, %.2f) must stand on finite ground in reed_marsh"
			% [px, pz])
	if not is_finite(gy):
		return
	var depth := geo.depth(px, pz)
	t.assert_true(depth <= 0.0,
		"circumference_pond exit 'to_heron_reach' target_spawn (%.2f, %.2f) must stand on DRY ground in reed_marsh (got depth %.3f)"
			% [px, pz, depth])


func test_every_area_has_nonempty_exits(t) -> void:
	for area_id: String in AREA_IDS:
		var area := _load_area_json(t, area_id)
		var exits: Variant = area.get("exits", null)
		t.assert_true(exits is Array and not (exits as Array).is_empty(),
			"%s.json must carry a non-empty 'exits' array" % area_id)


func test_open_exits_target_existing_scene(t) -> void:
	for area_id: String in AREA_IDS:
		var area := _load_area_json(t, area_id)
		for e: Dictionary in _open_exits(area):
			var scene := str(e.get("target_scene", ""))
			t.assert_true(scene != "" and FileAccess.file_exists(scene),
				"%s exit '%s' must target an existing scene file (got '%s')"
					% [area_id, str(e.get("id", "")), scene])


func test_exit_boxes_inside_area_bounds(t) -> void:
	for area_id: String in AREA_IDS:
		var area := _load_area_json(t, area_id)
		var bounds: Dictionary = area.get("bounds", {})
		t.assert_true(not bounds.is_empty(), "%s.json must carry bounds" % area_id)
		if bounds.is_empty():
			continue
		for e: Dictionary in _all_exits(area):
			var id := str(e.get("id", ""))
			var min_x := float(e.get("min_x", 0.0))
			var max_x := float(e.get("max_x", 0.0))
			var min_z := float(e.get("min_z", 0.0))
			var max_z := float(e.get("max_z", 0.0))
			t.assert_true(min_x < max_x and min_z < max_z,
				"%s exit '%s' box must be well formed (min < max)" % [area_id, id])
			t.assert_true(min_x > float(bounds.get("min_x", 0.0)),
				"%s exit '%s' min_x must sit strictly inside the area bounds" % [area_id, id])
			t.assert_true(max_x < float(bounds.get("max_x", 0.0)),
				"%s exit '%s' max_x must sit strictly inside the area bounds" % [area_id, id])
			t.assert_true(min_z > float(bounds.get("min_z", 0.0)),
				"%s exit '%s' min_z must sit strictly inside the area bounds" % [area_id, id])
			t.assert_true(max_z < float(bounds.get("max_z", 0.0)),
				"%s exit '%s' max_z must sit strictly inside the area bounds" % [area_id, id])


func test_outward_dir_normalized(t) -> void:
	for area_id: String in AREA_IDS:
		var area := _load_area_json(t, area_id)
		for e: Dictionary in _all_exits(area):
			var id := str(e.get("id", ""))
			var d: Variant = e.get("outward_dir", null)
			if not (d is Array) or (d as Array).size() != 2:
				t.assert_true(false, "%s exit '%s' outward_dir must be a [dx, dz] array" % [area_id, id])
				continue
			var dx := float((d as Array)[0])
			var dz := float((d as Array)[1])
			var length := sqrt(dx * dx + dz * dz)
			t.assert_near(length, 1.0, DIR_EPS,
				"%s exit '%s' outward_dir must be normalized (got length %.4f)" % [area_id, id, length])


func test_target_spawns_clear_of_open_exit_boxes(t) -> void:
	for area_id: String in AREA_IDS:
		var area := _load_area_json(t, area_id)
		for e: Dictionary in _open_exits(area):
			var id := str(e.get("id", ""))
			var target_id := _target_area_id(str(e.get("target_scene", "")))
			if target_id == "":
				continue # the scene-existence check already fails this
			var target := _load_area_json(t, target_id)
			var spawn: Variant = e.get("target_spawn", null)
			if not (spawn is Array) or (spawn as Array).size() != 3:
				t.assert_true(false, "%s exit '%s' target_spawn must be an [x, y, z] array" % [area_id, id])
				continue
			var px := float((spawn as Array)[0])
			var pz := float((spawn as Array)[2])
			var t_bounds: Dictionary = target.get("bounds", {})
			if not t_bounds.is_empty():
				t.assert_true(px > float(t_bounds.get("min_x", 0.0)) and px < float(t_bounds.get("max_x", 0.0))
						and pz > float(t_bounds.get("min_z", 0.0)) and pz < float(t_bounds.get("max_z", 0.0)),
						"%s exit '%s' target_spawn (%.2f, %.2f) must lie inside %s bounds %s"
							% [area_id, id, px, pz, target_id, str(t_bounds)])
			for box: Dictionary in _open_exits(target):
				var dist := _point_box_dist(px, pz, box)
				t.assert_true(dist >= SPAWN_CLEAR_M,
					"%s exit '%s' target_spawn (%.2f, %.2f) must stand >= %.1f m clear of %s open exit '%s' (got %.2f m)"
						% [area_id, id, px, pz, SPAWN_CLEAR_M, target_id, str(box.get("id", "")), dist])


func test_bidirectional_links(t) -> void:
	for link: Array in LINKS:
		_check_direction(t, str(link[0]), str(link[1]))
		_check_direction(t, str(link[1]), str(link[0]))
	for area_id: String in AREA_IDS:
		var area := _load_area_json(t, area_id)
		t.assert_eq(_open_exits(area).size(), int(EXPECTED_OPEN_COUNTS.get(area_id, -1)),
			"%s must carry exactly %d open exits" % [area_id, int(EXPECTED_OPEN_COUNTS.get(area_id, -1))])


# One direction of a link: 'from' must carry an open exit whose target_scene is
# the scene file of area 'to'.
func _check_direction(t, from_id: String, to_id: String) -> void:
	var area := _load_area_json(t, from_id)
	var target_scene := "res://game/scenes/%s.tscn" % to_id
	var found := false
	for e: Dictionary in _open_exits(area):
		if str(e.get("target_scene", "")) == target_scene:
			found = true
	t.assert_true(found, "%s must carry an open exit to %s (%s)" % [from_id, to_id, target_scene])


func _load_area_json(t, area_id: String) -> Dictionary:
	var path := "%s/%s.json" % [AREAS_DIR, area_id]
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object" % path)
	return parsed as Dictionary if parsed is Dictionary else {}


func _all_exits(area: Dictionary) -> Array:
	var exits: Variant = area.get("exits", [])
	return exits as Array if exits is Array else []


func _open_exits(area: Dictionary) -> Array:
	var out: Array = []
	for raw: Variant in _all_exits(area):
		if raw is Dictionary and (raw as Dictionary).get("open", false) == true:
			out.append(raw)
	return out


# Scene files are named after their area id: 'res://game/scenes/<area_id>.tscn'.
func _target_area_id(scene: String) -> String:
	var stem := scene.get_file().trim_suffix(".tscn")
	return stem if AREA_IDS.has(stem) else ""


# Horizontal distance from a point to an exit trigger box (0 inside the box).
func _point_box_dist(px: float, pz: float, e: Dictionary) -> float:
	var cx := clampf(px, float(e.get("min_x", 0.0)), float(e.get("max_x", 0.0)))
	var cz := clampf(pz, float(e.get("min_z", 0.0)), float(e.get("max_z", 0.0)))
	return Vector2(px - cx, pz - cz).length()