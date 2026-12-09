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


func release_bounty(fish: Dictionary) -> int:
	return maxi(2, int(roundf(float(sell_price(fish)) * 0.35)))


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


func shop_catalog() -> Array:
	if not get_tree().root.has_node("Registry"):
		return []
	var reg := get_tree().root.get_node("Registry")
	var out: Array = []
	for raw in reg.all_items():
		var item := raw as Dictionary
		var t := str(item.get("type", ""))
		if (t == "rod" or t == "line" or t == "tippet" or t == "fly") and int(item.get("price", 0)) > 0:
			out.append(item)
	return out


func buy_item(item_id: String) -> Dictionary:
	if not get_tree().root.has_node("Registry") or not get_tree().root.has_node("Game"):
		return {"ok": false, "message": "Shop unavailable."}
	var reg := get_tree().root.get_node("Registry")
	var g := get_tree().root.get_node("Game")
	var item: Dictionary = reg.get_item(item_id)
	if item.is_empty():
		return {"ok": false, "message": "Item not found."}
	var price := int(item.get("price", 0))
	if g.money < price:
		return {"ok": false, "message": "Not enough coins for %s (%d needed)." % [str(item.get("name", item_id)), price]}
	g.money -= price
	if not g.owned_items.has(item_id):
		g.owned_items.append(item_id)
	var t := str(item.get("type", ""))
	if t == "rod":
		g.active_loadout.rod_id = item_id
		g.sync_loadout_modifiers()
	elif t == "line":
		g.active_loadout.line_id = item_id
		g.sync_loadout_modifiers()
	elif t == "tippet":
		g.active_loadout.tippet_id = item_id
	elif t == "fly":
		g.active_loadout.fly_or_bait_id = item_id
	return {"ok": true, "message": "Bought and equipped %s!" % str(item.get("name", item_id))}
