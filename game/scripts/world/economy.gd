extends Node

var _species_by_id: Dictionary = {}


func _ready() -> void:
	var d := DataLoader.load_dict("res://data/species.json", ["species"])
	for raw in d.get("species", []):
		if typeof(raw) == TYPE_DICTIONARY:
			var sp := raw as Dictionary
			_species_by_id[str(sp.get("id", ""))] = sp


## The one base-price formula (docs/design/2026-12-16-trophy-price.md):
## a trophy species prices at the base price of tier + 1, clamped to the
## top of the ladder; everything else prices at its own tier. Static so any
## caller (Economy, FactSheet) shares one rule without needing the node.
static func tier_price(tier: int, is_trophy: bool, tier_prices: Array) -> int:
	var prices: Array = tier_prices if not tier_prices.is_empty() else [10, 25, 60, 140, 320]
	var t := clampi(tier, 1, prices.size())
	if is_trophy:
		t = mini(t + 1, prices.size())
	return int(prices[t - 1])


func _tier_prices() -> Array:
	var base_arr: Array = [10, 25, 60, 140, 320]
	if get_tree() != null and get_tree().root.has_node("Game"):
		base_arr = get_tree().root.get_node("Game").tuning.get("economy_tier_base_prices", base_arr)
	return base_arr


## Base price of a species from data/species.json (trophy species price one
## tier up, clamped to the top of the tuning ladder).
func base_price(species_id: String) -> int:
	var sp: Dictionary = _species_by_id.get(species_id, {})
	return tier_price(int(sp.get("tier", 1)), bool(sp.get("trophy", false)), _tier_prices())


func sell_price(fish: Dictionary) -> int:
	var sp_id := str(fish.get("species_id", ""))
	var sp: Dictionary = _species_by_id.get(sp_id, {})
	# Unknown species (old saves, fixtures): fall back to the fish's own tier.
	var bp := base_price(sp_id) if not sp.is_empty() else tier_price(int(fish.get("tier", 1)), false, _tier_prices())
	var max_cm := maxf(1.0, float(sp.get("max_cm", 30.0)))
	var len_cm := float(fish.get("length_cm", max_cm * 0.5))
	var size_factor := clampf(len_cm / max_cm, 0.2, 1.5)
	var raw_price := float(bp) * size_factor
	if get_tree() != null and get_tree().root.has_node("Modifiers"):
		raw_price = get_tree().root.get_node("Modifiers").get_stat("sell_price", raw_price)
	return maxi(1, int(roundf(raw_price)))


## Hana's market hours: DATA in data/npc/fishmonger.json (open tuning
## decision), with the 6 AM - 7 PM fallback when the record is missing.
func market_hours() -> Dictionary:
	var d := DataLoader.load_dict("res://data/npc/fishmonger.json", ["market_hours"])
	var mh: Variant = d.get("market_hours", null)
	if mh is Dictionary and (mh as Dictionary).has("open") and (mh as Dictionary).has("close"):
		return {"open": float((mh as Dictionary)["open"]), "close": float((mh as Dictionary)["close"])}
	return {"open": 6.0, "close": 19.0}


## True while [open, close) covers the hour (the close hour is closed; a
## wrapping window close <= open stays open across midnight).
func is_market_open(hour: float) -> bool:
	var mh := market_hours()
	var open_hour := float(mh["open"])
	var close_hour := float(mh["close"])
	if open_hour <= close_hour:
		return hour >= open_hour and hour < close_hour
	return hour >= open_hour or hour < close_hour


func fishmonger_name() -> String:
	var d := DataLoader.load_dict("res://data/npc/fishmonger.json", ["name"])
	var nm := str(d.get("name", ""))
	return nm if nm != "" else "Hana"


## 12-hour clock label for a game hour: 6.0 -> "6 AM", 19.0 -> "7 PM".
func format_12h(hour: float) -> String:
	var h24 := int(floor(hour)) % 24
	if h24 < 0:
		h24 += 24
	var h12 := h24 % 12
	if h12 == 0:
		h12 = 12
	return "%d %s" % [h12, "AM" if h24 < 12 else "PM"]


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
	# One purchase per item (docs/design/2026-12-18-gear-equip.md): owned gear is
	# swapped through Game.equip_item, never bought again.
	if g.owned_items.has(item_id):
		return {"ok": false, "message": "You already own %s." % str(item.get("name", item_id))}
	if g.money < price:
		return {"ok": false, "message": "Not enough coins for %s (%d needed)." % [str(item.get("name", item_id)), price]}
	g.money -= price
	g.owned_items.append(item_id)
	# The single equip path sets the slot and syncs the modifiers; if it refuses
	# (e.g. mid-fight) the charge is refunded so nothing is lost.
	var res: Dictionary = g.call("equip_item", item_id)
	if not bool(res.get("ok", false)):
		g.money += price
		g.owned_items.erase(item_id)
		return {"ok": false, "message": str(res.get("message", "Could not equip."))}
	return {"ok": true, "message": "Bought and equipped %s!" % str(item.get("name", item_id))}
