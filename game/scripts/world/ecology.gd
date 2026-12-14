extends Node

const AREAS_DIR := "res://data/areas"
const DEFAULT_CAPS := {"fish_iwana_t1": 30.0, "fish_yamame_t2": 20.0}

var _pops: Dictionary = {}
var _caps: Dictionary = {}
# area_id -> ecology id, filled in by _ensure_area()/_eco_of().
var _eco_map: Dictionary = {}


# Reads one area json by file name without ever push_error-ing on a missing file.
func _read_area_file(file_name: String) -> Dictionary:
	var f := FileAccess.open(AREAS_DIR.path_join(file_name), FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


# Scans the area jsons for the area that DECLARES eco_id (e.g. stream2.json
# carries "ecology_id": "stream"); returns {} when none does. Used when an
# ecology id has no area file of its own (the old stream.json is deleted).
func _find_area_by_ecology(eco_id: String) -> Dictionary:
	var dir := DirAccess.open(AREAS_DIR)
	if dir == null:
		return {}
	var found := {}
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "" and found.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".json") and not fname.ends_with("_height.json"):
			var d := _read_area_file(fname)
			if str(d.get("ecology_id", "")) == eco_id:
				found = d
		fname = dir.get_next()
	dir.list_dir_end()
	return found


# area_id -> ecology id WITHOUT going through DataLoader.ecology_id(), which
# push_errors on a missing area file: an area file that exists carries its own
# "ecology_id" field, and an id with no file of its own (a bare "stream") is
# its own ecology id. Cached, so repeats after _ensure_area are free.
func _eco_of(area_id: String) -> String:
	if _eco_map.has(area_id):
		return str(_eco_map[area_id])
	var eco_id := area_id
	if FileAccess.file_exists(AREAS_DIR.path_join(area_id + ".json")):
		eco_id = str(_read_area_file(area_id + ".json").get("ecology_id", area_id))
	_eco_map[area_id] = eco_id
	_eco_map[eco_id] = eco_id
	return eco_id


func _ensure_area(area_id: String) -> void:
	var eco_id := _eco_of(area_id)
	if _caps.has(eco_id):
		return
	var area := {}
	if FileAccess.file_exists(AREAS_DIR.path_join(area_id + ".json")):
		area = _read_area_file(area_id + ".json")
	else:
		# An ecology id with no area file of its own (like "stream"): load the
		# area that declares it (stream2.json), never a missing stream.json.
		area = _find_area_by_ecology(eco_id)
	var caps: Dictionary = area.get("species_caps", DEFAULT_CAPS)
	_caps[eco_id] = caps.duplicate(true)
	_pops[eco_id] = caps.duplicate(true)


func reset() -> void:
	_pops.clear()
	_caps.clear()
	_eco_map.clear()


func capacity(area_id: String, species_id: String) -> float:
	_ensure_area(area_id)
	area_id = _eco_of(area_id)
	return float((_caps[area_id] as Dictionary).get(species_id, 20.0))


func floor_value(area_id: String, species_id: String) -> float:
	_ensure_area(area_id)
	area_id = _eco_of(area_id)
	var cap := capacity(area_id, species_id)
	var ratio := 0.05
	var min_fl := 2.0
	if get_tree() != null and get_tree().root.has_node("Game"):
		var t: Dictionary = get_tree().root.get_node("Game").tuning
		ratio = float(t.get("ecology_floor_ratio", 0.05))
		min_fl = float(t.get("ecology_floor_min", 2.0))
	return maxf(min_fl, ratio * cap)


func population(area_id: String, species_id: String) -> float:
	_ensure_area(area_id)
	area_id = _eco_of(area_id)
	return float((_pops[area_id] as Dictionary).get(species_id, capacity(area_id, species_id)))


func bite_multiplier(area_id: String, species_id: String) -> float:
	_ensure_area(area_id)
	area_id = _eco_of(area_id)
	var cap := maxf(1.0, capacity(area_id, species_id))
	var pop := population(area_id, species_id)
	var min_mul := 0.15
	if get_tree() != null and get_tree().root.has_node("Game"):
		min_mul = float(get_tree().root.get_node("Game").tuning.get("ecology_bite_mul_min", 0.15))
	return clampf(pop / cap, min_mul, 1.0)


func area_bite_multiplier(area_id: String) -> float:
	_ensure_area(area_id)
	area_id = _eco_of(area_id)
	var caps: Dictionary = _caps[area_id]
	if caps.is_empty():
		return 1.0
	var total := 0.0
	for sp_id in caps.keys():
		total += bite_multiplier(area_id, str(sp_id))
	return total / float(caps.size())


func release(area_id: String, species_id: String) -> void:
	_ensure_area(area_id)
	area_id = _eco_of(area_id)
	var cap := capacity(area_id, species_id)
	var pop := population(area_id, species_id)
	(_pops[area_id] as Dictionary)[species_id] = minf(cap, pop + 1.0)


func keep(area_id: String, species_id: String) -> void:
	_ensure_area(area_id)
	area_id = _eco_of(area_id)
	var fl := floor_value(area_id, species_id)
	var pop := population(area_id, species_id)
	(_pops[area_id] as Dictionary)[species_id] = maxf(fl, pop - 1.0)


func new_season(area_id: String) -> void:
	_ensure_area(area_id)
	area_id = _eco_of(area_id)
	var r := 0.35
	if get_tree() != null and get_tree().root.has_node("Game"):
		r = float(get_tree().root.get_node("Game").tuning.get("ecology_spawn_rate", 0.35))
	var area_pops: Dictionary = _pops[area_id]
	for sp_id in area_pops.keys():
		var cap := maxf(1.0, capacity(area_id, str(sp_id)))
		var pop := float(area_pops[sp_id])
		area_pops[sp_id] = minf(cap, pop + r * pop * (1.0 - pop / cap))
