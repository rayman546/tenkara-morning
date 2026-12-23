extends RefCounted
# Area graph check after the stream/hub retirement (milestone m25): every area
# under data/areas/*.json (except the *_height.json terrain grids) must be
# reachable from "town" by following open signposts, unless it is on SHELVED. terraced_pool is a standalone proof zone (2026-12-22): not linked from any area on purpose.
# Every signpost with a non-empty target_area must name an area file that
# actually exists — no signpost may point at the retired "stream" or "hub".

# Areas that are knowingly not wired into the town signpost graph yet.
# player_house is reached through the town HOUSE door (like test_interior),
# not through a signpost.
const SHELVED: Array[String] = ["pond", "test_interior", "player_house", "fish_market", "terraced_pool", "cascade_steps", "reed_marsh"]

const AREAS_DIR := "res://data/areas"
const START := "town"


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


func test_area_files_exist_and_names_are_usable(t) -> void:
	var files := _area_files()
	t.assert_true(files.has("town") and files.has("stream2") and files.has("pond"),
		"data/areas must hold town, stream2 and pond (got %s)" % str(files))
	t.assert_true(files.has("circumference_pond"),
		"data/areas must hold circumference_pond (got %s)" % str(files))
	t.assert_true(not files.has("stream") and not files.has("hub"),
		"the retired stream.json and hub.json must be gone (got %s)" % str(files))


func test_every_area_reachable_from_town(t) -> void:
	var files := _area_files()
	t.assert_true(files.has(START), "the reachability walk needs a '%s' area" % START)
	if not files.has(START):
		return
	# BFS over signposts.
	var seen: Array[String] = [START]
	var queue: Array[String] = [START]
	var known: Dictionary = {}
	for id in files:
		known[id] = true
	while not queue.is_empty():
		var current: String = queue.pop_front()
		var area := _load_area_json(t, current)
		var signposts: Variant = area.get("signposts", [])
		if not (signposts is Array):
			continue
		for raw in signposts as Array:
			if not (raw is Dictionary):
				continue
			var target := str((raw as Dictionary).get("target_area", ""))
			if target == "" or seen.has(target) or not known.has(target):
				continue
			seen.append(target)
			queue.append(target)
	for id in files:
		if SHELVED.has(id):
			continue
		t.assert_true(seen.has(id),
			"area '%s' must be reachable from '%s' via signposts (reachable: %s)" % [id, START, str(seen)])
	t.assert_true(seen.has("circumference_pond"),
		"circumference_pond must be reachable from town via exit_E (reachable: %s)" % str(seen))


func test_signpost_targets_exist(t) -> void:
	for id in _area_files():
		var area := _load_area_json(t, id)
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
			t.assert_true(FileAccess.file_exists("%s/%s.json" % [AREAS_DIR, target]),
				"%s signpost '%s' targets '%s', but data/areas/%s.json does not exist" % [id, str(sp.get("id", "?")), target, target])