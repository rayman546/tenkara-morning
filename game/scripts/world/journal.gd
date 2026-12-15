extends Node

var _entries_by_area: Dictionary = {}
var _biggest_by_area: Dictionary = {}
var _caught_by_species: Dictionary = {}
var _total_count: int = 0
var _biggest_any: Dictionary = {}
var _latest: Dictionary = {}


func record(fish: Dictionary, area_id: String = "") -> void:
	var a := area_id
	if a == "" and get_tree() != null and get_tree().root.has_node("Game"):
		a = get_tree().root.get_node("Game").current_area_id
	if a == "":
		a = "stream2"
	a = DataLoader.ecology_id(a)
	if not _entries_by_area.has(a):
		_entries_by_area[a] = []
	(_entries_by_area[a] as Array).append(fish.duplicate(true))

	_total_count += 1
	_latest = fish.duplicate(true)
	if _biggest_any.is_empty() or float(fish.get("length_cm", 0.0)) > float(_biggest_any.get("length_cm", 0.0)):
		_biggest_any = fish.duplicate(true)

	var cur_big: Dictionary = _biggest_by_area.get(a, {})
	if cur_big.is_empty() or float(fish.get("length_cm", 0.0)) > float(cur_big.get("length_cm", 0.0)):
		_biggest_by_area[a] = fish.duplicate(true)

	var sid := str(fish.get("species_id", ""))
	if sid != "":
		var cur_sp: Dictionary = _caught_by_species.get(sid, {})
		if cur_sp.is_empty() or float(fish.get("length_cm", 0.0)) > float(cur_sp.get("length_cm", 0.0)):
			_caught_by_species[sid] = fish.duplicate(true)


func biggest(area_id: String) -> Dictionary:
	area_id = DataLoader.ecology_id(area_id)
	return (_biggest_by_area.get(area_id, {}) as Dictionary).duplicate(true)


func has_caught(species_id: String) -> bool:
	return _caught_by_species.has(species_id)


func species_record(species_id: String) -> Dictionary:
	return (_caught_by_species.get(species_id, {}) as Dictionary).duplicate(true)


func total() -> int:
	return _total_count


func biggest_any() -> Dictionary:
	return _biggest_any.duplicate(true)


func latest() -> Dictionary:
	return _latest.duplicate(true)


func clear() -> void:
	_entries_by_area.clear()
	_biggest_by_area.clear()
	_caught_by_species.clear()
	_total_count = 0
	_biggest_any = {}
	_latest = {}
