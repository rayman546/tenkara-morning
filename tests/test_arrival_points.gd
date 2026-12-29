extends RefCounted
# Arrival-point rule (playtest fix): arriving in area B from area A must put the
# player within 3 m of B's exit back to A, on dry walkable ground, inside B's
# bounds, and NOT inside that exit's trigger box. Checked for every directed
# area pair through BOTH travel paths: walk-off exits ("exits" -> target_spawn)
# and signposts ("signposts" -> target_spawn). Walkability uses the real terrain
# height grids and water bodies via AreaGeo (ground finite, no water above it).

const AREAS_DIR := "res://data/areas"
const NEAR_M := 3.0        # rule: within 3 m of the way back
const DRY_EPS := 0.001     # depth tolerance for "dry ground"
const SAME_SPOT_M := 0.05  # walking and E must land on the same spot
const SHELVED: Array[String] = ["pond", "test_interior", "player_house", "fish_market"]


func _area_files() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(AREAS_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json") and not fname.ends_with("_height.json"):
			out.append(fname.get_basename())
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _load_area_json(t, area_id: String) -> Dictionary:
	var f := FileAccess.open("%s/%s.json" % [AREAS_DIR, area_id], FileAccess.READ)
	t.assert_true(f != null, "data/areas/%s.json must exist and be readable" % area_id)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "data/areas/%s.json must parse to a JSON object" % area_id)
	return parsed as Dictionary if parsed is Dictionary else {}


func _scene_of(area_id: String) -> String:
	return "res://game/scenes/%s.tscn" % area_id


func _area_from_scene(scene_path: String) -> String:
	return scene_path.get_file().get_basename()


func _rect_dist(x: float, z: float, box: Dictionary) -> float:
	var dx := maxf(maxf(float(box.get("min_x", 0.0)) - x, 0.0), x - float(box.get("max_x", 0.0)))
	var dz := maxf(maxf(float(box.get("min_z", 0.0)) - z, 0.0), z - float(box.get("max_z", 0.0)))
	return sqrt(dx * dx + dz * dz)


func _in_rect(x: float, z: float, box: Dictionary) -> bool:
	return x >= float(box.get("min_x", 0.0)) and x <= float(box.get("max_x", 0.0)) \
		and z >= float(box.get("min_z", 0.0)) and z <= float(box.get("max_z", 0.0))


func _in_bounds(area: Dictionary, x: float, z: float) -> bool:
	var b: Variant = area.get("bounds", {})
	if not (b is Dictionary):
		return false
	var bb := b as Dictionary
	return x >= float(bb.get("min_x", 0.0)) and x <= float(bb.get("max_x", 0.0)) \
		and z >= float(bb.get("min_z", 0.0)) and z <= float(bb.get("max_z", 0.0))


# Directed edges out of `area_id`: [{dest, where, x, z}, ...] from every exit
# with a target_spawn and every signpost with a non-empty target_area and a
# target_spawn (a signpost without one is asserted elsewhere, not guessed here).
func _directed_edges(t, area_id: String, area: Dictionary, files: Array[String]) -> Array:
	var out: Array = []
	var exits: Variant = area.get("exits", [])
	if exits is Array:
		for raw in exits as Array:
			if not (raw is Dictionary):
				continue
			var e := raw as Dictionary
			var scene := str(e.get("target_scene", ""))
			if scene == "":
				continue
			var target := _area_from_scene(scene)
			if not files.has(target):
				t.assert_true(false, "%s exit '%s' targets unknown area '%s'" % [area_id, str(e.get("id", "?")), target])
				continue
			var ts: Variant = e.get("target_spawn", null)
			if not (ts is Array and (ts as Array).size() == 3):
				t.assert_true(false, "%s exit '%s' must carry a 3-element target_spawn into %s" % [area_id, str(e.get("id", "?")), target])
				continue
			out.append({"dest": target, "where": "%s exit '%s'" % [area_id, str(e.get("id", "?"))],
				"x": float((ts as Array)[0]), "z": float((ts as Array)[2])})
	var signposts: Variant = area.get("signposts", [])
	if signposts is Array:
		for raw in signposts as Array:
			if not (raw is Dictionary):
				continue
			var sp := raw as Dictionary
			var target := str(sp.get("target_area", ""))
			if target == "" or not files.has(target):
				continue  # test_area_reachability covers closed signposts and unknown targets
			var ts: Variant = sp.get("target_spawn", null)
			if not (ts is Array and (ts as Array).size() == 3):
				continue  # test_signposts_agree_with_exits asserts the missing spawn
			out.append({"dest": target, "where": "%s signpost '%s'" % [area_id, str(sp.get("id", "?"))],
				"x": float((ts as Array)[0]), "z": float((ts as Array)[2])})
	return out


func _back_exit(t, dest_id: String, dest: Dictionary, from_id: String) -> Dictionary:
	var exits: Variant = dest.get("exits", [])
	if exits is Array:
		for raw in exits as Array:
			if raw is Dictionary and str((raw as Dictionary).get("target_scene", "")) == _scene_of(from_id):
				return raw as Dictionary
	t.assert_true(false, "%s has no exit leading back to %s" % [dest_id, from_id])
	return {}


# The rule, for every arrival of every directed pair.
func test_arrival_lands_by_the_way_back(t) -> void:
	var files := _area_files()
	for id in files:
		if SHELVED.has(id):
			continue
		var area := _load_area_json(t, id)
		if area.is_empty():
			continue
		for entry in _directed_edges(t, id, area, files):
			var dest_id := str(entry["dest"])
			var dest := _load_area_json(t, dest_id)
			var back := _back_exit(t, dest_id, dest, id)
			if back.is_empty():
				continue
			var x := float(entry["x"])
			var z := float(entry["z"])
			var where := str(entry["where"])
			t.assert_true(_in_bounds(dest, x, z),
				"%s arrives at (%.2f, %.2f), outside %s bounds" % [where, x, z, dest_id])
			t.assert_true(_rect_dist(x, z, back) <= NEAR_M,
				"%s arrives (%.2f, %.2f), %.2f m from %s's exit '%s' back to %s (max %.1f m)" %
				[where, x, z, _rect_dist(x, z, back), dest_id, str(back.get("id", "?")), id, NEAR_M])
			t.assert_true(not _in_rect(x, z, back),
				"%s arrives (%.2f, %.2f), inside %s's exit '%s' trigger box" % [where, x, z, dest_id, str(back.get("id", "?"))])
			var geo := AreaGeo.for_area(dest)
			var gy := geo.ground_y(x, z)
			t.assert_true(is_finite(gy),
				"%s arrives at (%.2f, %.2f) in %s, but there is no ground there" % [where, x, z, dest_id])
			t.assert_true(is_finite(gy) and geo.depth(x, z) <= DRY_EPS,
				"%s arrives at (%.2f, %.2f) in %s on wet ground (depth %.3f)" % [where, x, z, dest_id, geo.depth(x, z)])


# Walking and E must agree: every signpost with a target carries a target_spawn
# and lands where the matching same-id exit lands.
func test_signposts_agree_with_exits(t) -> void:
	var files := _area_files()
	for id in files:
		if SHELVED.has(id):
			continue
		var area := _load_area_json(t, id)
		if area.is_empty():
			continue
		var exits_by_id := {}
		var exits: Variant = area.get("exits", [])
		if exits is Array:
			for raw in exits as Array:
				if raw is Dictionary:
					exits_by_id[str((raw as Dictionary).get("id", ""))] = raw as Dictionary
		var signposts: Variant = area.get("signposts", [])
		if not (signposts is Array):
			continue
		for raw in signposts as Array:
			if not (raw is Dictionary):
				continue
			var sp := raw as Dictionary
			var target := str(sp.get("target_area", ""))
			if target == "":
				continue  # closed / reserved signposts carry no target
			var sp_id := str(sp.get("id", ""))
			var ts: Variant = sp.get("target_spawn", null)
			t.assert_true(ts is Array and (ts as Array).size() == 3,
				"%s signpost '%s' must carry a 3-element target_spawn so E agrees with walking" % [id, sp_id])
			if not (ts is Array and (ts as Array).size() == 3):
				continue
			var exit: Variant = exits_by_id.get(sp_id, null)
			t.assert_true(exit != null, "%s signpost '%s' has no exit with the same id" % [id, sp_id])
			if exit == null:
				continue
			var ets: Variant = (exit as Dictionary).get("target_spawn", null)
			if not (ets is Array and (ets as Array).size() == 3):
				continue
			var dx := absf(float((ts as Array)[0]) - float((ets as Array)[0]))
			var dz := absf(float((ts as Array)[2]) - float((ets as Array)[2]))
			t.assert_true(maxf(dx, dz) <= SAME_SPOT_M,
				"%s signpost '%s' lands at (%.2f, %.2f) but exit '%s' lands at (%.2f, %.2f) — walking and E disagree" %
				[id, sp_id, float((ts as Array)[0]), float((ts as Array)[2]), sp_id,
				float((ets as Array)[0]), float((ets as Array)[2])])