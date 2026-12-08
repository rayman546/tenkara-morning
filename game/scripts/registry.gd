extends Node

var _items_by_id: Dictionary = {}
var _items_list: Array = []


func _ready() -> void:
	load_items()


func load_items(path: String = "res://data/items.json") -> void:
	_items_by_id.clear()
	_items_list.clear()
	var d := DataLoader.load_dict(path, ["items"])
	var arr: Array = d.get("items", [])
	for raw in arr:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var item := raw as Dictionary
		var id := str(item.get("id", ""))
		if id == "":
			continue
		_items_by_id[id] = item
		_items_list.append(item)


func get_item(id: String) -> Dictionary:
	return _items_by_id.get(id, {})


func items_of_type(item_type: String) -> Array:
	var out: Array = []
	for item in _items_list:
		if str(item.get("type", "")) == item_type:
			out.append(item)
	return out


func all_items() -> Array:
	return _items_list.duplicate()
