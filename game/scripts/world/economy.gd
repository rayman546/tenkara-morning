extends Node

var _species_by_id: Dictionary = {}


func _ready() -> void:
	var d := DataLoader.load_dict("res://data/species.json", ["species"])
	for raw in d.get("species", []):
		if typeof(raw) == TYPE_DICTIONARY:
			var sp := raw as Dictionary
			_species_by_id[str(sp.get("id", ""))] = sp


func sell_price(fish: Dictionary) -> int:
	var base_arr: Array = [10, 25, 60, 140, 320]
	if get_tree() != null and get_tree().root.has_node("Game"):
		base_arr = get_tree().root.get_node("Game").tuning.get("economy_tier_base_prices", base_arr)
	var tier := clampi(int(fish.get("tier", 1)), 1, base_arr.size())
	var base_price := float(base_arr[tier - 1])
	var sp_id := str(fish.get("species_id", ""))
	var sp: Dictionary = _species_by_id.get(sp_id, {})
	var max_cm := maxf(1.0, float(sp.get("max_cm", 30.0)))
	var len_cm := float(fish.get("length_cm", max_cm * 0.5))
	var size_factor := clampf(len_cm / max_cm, 0.2, 1.5)
	var raw_price := base_price * size_factor
	if get_tree() != null and get_tree().root.has_node("Modifiers"):
		raw_price = get_tree().root.get_node("Modifiers").get_stat("sell_price", raw_price)
	return maxi(1, int(roundf(raw_price)))


func sell_all_creel() -> int:
	if not get_tree().root.has_node("Creel") or not get_tree().root.has_node("Game"):
		return 0
	var cr := get_tree().root.get_node("Creel")
	var g := get_tree().root.get_node("Game")
	var total := 0
	for f in cr.items():
		total += sell_price(f as Dictionary)
	g.money += total
	cr.clear()
	return total
