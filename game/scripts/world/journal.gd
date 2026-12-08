extends Node

var _entries_by_area: Dictionary = {}
var _biggest_by_area: Dictionary = {}


func record(fish: Dictionary, area_id: String = "") -> void:
	var a := area_id
	if a == "" and get_tree() != null and get_tree().root.has_node("Game"):
		a = get_tree().root.get_node("Game").current_area_id
	if a == "":
		a = "stream"
	if not _entries_by_area.has(a):
		_entries_by_area[a] = []
	(_entries_by_area[a] as Array).append(fish.duplicate(true))

	var cur_big: Dictionary = _biggest_by_area.get(a, {})
	if cur_big.is_empty() or float(fish.get("length_cm", 0.0)) > float(cur_big.get("length_cm", 0.0)):
		_biggest_by_area[a] = fish.duplicate(true)


func biggest(area_id: String) -> Dictionary:
	return (_biggest_by_area.get(area_id, {}) as Dictionary).duplicate(true)


func clear() -> void:
	_entries_by_area.clear()
	_biggest_by_area.clear()
