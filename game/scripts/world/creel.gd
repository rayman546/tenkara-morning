extends Node

const CarryGear := preload("res://game/scripts/features/carry_gear.gd")

var _fish: Array[Dictionary] = []
var last_message: String = ""


func capacity() -> int:
	var base_cap := 8.0
	if get_tree() != null and get_tree().root.has_node("Game"):
		base_cap = float(get_tree().root.get_node("Game").tuning.get("creel_base_capacity", 8.0))
		if get_tree().root.has_node("Modifiers"):
			# Owned creels/vests ride the same carry_capacity stat (best of each
			# slot); keep the live node in step with the owned list after a load.
			CarryGear.ensure(get_tree().root.get_node("Modifiers"),
					(get_tree().root.get_node("Game").get("owned_items") as Array))
	if get_tree() != null and get_tree().root.has_node("Modifiers"):
		base_cap = get_tree().root.get_node("Modifiers").get_stat("carry_capacity", base_cap)
	return maxi(1, int(roundf(base_cap)))


func count() -> int:
	return _fish.size()


func is_full() -> bool:
	return _fish.size() >= capacity()


func add(fish: Dictionary) -> bool:
	if is_full():
		last_message = "Creel is full."
		return false
	_fish.append(fish.duplicate(true))
	last_message = ""
	return true


func items() -> Array:
	return _fish.duplicate(true)


## Remove the fish at index (positional, not value-matched); false when the
## index is out of range and nothing changes.
func remove_at(index: int) -> bool:
	if index < 0 or index >= _fish.size():
		return false
	_fish.remove_at(index)
	last_message = ""
	return true


func clear() -> void:
	_fish.clear()
	last_message = ""
