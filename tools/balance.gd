extends SceneTree
# Balance report (docs/design/2026-12-29-balance.md): headless money model over the
# REAL price, bite and size rules. Run: godot --headless --path . -s tools/balance.gd
#
# Price rule: Economy.tier_price over data/tuning.json's economy_tier_base_prices
# (trophy prices one tier up) x Economy.size_factor clampf(len/max, 0.2, 1.5) at
# the game's default size_ratio 0.55 (Fishing.complete_net) -> MoneySim.fish_price.
# Bite rule: bite_weight (area species_stock x season weight x time weight, clear
# weather); trophy_bite_share weighted by the trophy window's share of the fished
# hours. Shadowed water (reed_marsh, fish_shadows) follows the real
# _shadow_bite_decision branch: only the hidden-fish take at hidden_bite_chance is
# counted (visible shadows are not countable statically) and shadow fish price at the
# rolled mean length min + span/3.5 (shadows.roll_length's r^2.5 mean), not the 0.55
# open-water midpoint. bites/day = drift seconds / the real bite timer, with the
# timer's two muls assumed at their floor (fly unmatched, lane fresh); see
# _bites_per_day. Strike rule: false_take_chance removes 35% of rises. Fight rule:
# rod max_fish_tier x the best PRICED tippet strength gates the tier; over-tier
# landings use a HEURISTIC (_land_prob), NOT the real fight sim. Creel rule: the
# first creel_base_capacity fish are kept and sold, the rest released at the real
# release_bounty rule, maxi(2, roundf(sell_price * 0.35)) per fish.
# Deterministic (no RNG, no autoloads) so the same numbers come back every run.

const MoneySim := preload("res://game/scripts/features/money_sim.gd")

const WATERS := ["stream2", "circumference_pond", "cascade_steps", "reed_marsh", "terraced_pool"]
const SEASONS := ["spring", "summer", "autumn", "winter"]
const ROD_TIERS := [1, 2, 3, 4, 5]
const FISH_SHARE := 0.5         # fraction of a game day spent drifting (assumption)
const FISH_HOURS := [5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 17.0, 18.0, 19.0, 20.0]
const MID_SEASON_DAY := 7.5     # mid-season bite weight (band centre of a 14-day season)
const _TUNING := "res://data/tuning.json"
const _AREAS := "res://data/areas/"
const _ITEMS := "res://data/items.json"
const _RECIPES := "res://data/recipes.json"
const _PETS := "res://data/pets.json"
const _OUTFITS := "res://data/outfits.json"

static var _tuning: Dictionary = {}
static var _areas: Dictionary = {}
static var _species: Dictionary = {}


static func _load(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return parsed if parsed is Dictionary else {}


static func tuning() -> Dictionary:
	if _tuning.is_empty():
		_tuning = _load(_TUNING)
	return _tuning


static func area(id: String) -> Dictionary:
	if not _areas.has(id):
		_areas[id] = _load(_AREAS + id + ".json")
	return _areas[id]


static func species_row(id: String) -> Dictionary:
	if _species.is_empty():
		for row in (_load("res://data/species.json").get("species", []) as Array):
			if row is Dictionary:
				_species[str((row as Dictionary).get("id", ""))] = row as Dictionary
	return _species.get(id, {})


static func ladder() -> Array:
	return MoneySim.ladder()


## The real sale price of a hypothetical fish at a given length (MoneySim mirrors
## Economy.sell_price minus the tree-only Modifiers stat).
static func fish_price(fish: Dictionary) -> int:
	return MoneySim.fish_price(fish)


## Average time-of-day bite weight over the fished hours.
static func _time_weight(sp: Dictionary) -> float:
	var time: Dictionary = sp.get("bite", {}).get("time", {})
	var keys := ["dawn", "morning", "midday", "evening", "night"]
	var key_hours := [5.0, 8.0, 12.0, 18.0, 22.0]
	var total := 0.0
	for hour in FISH_HOURS:
		var hh: float = hour if hour >= 5.0 else hour + 24.0
		for i in range(keys.size()):
			var h0 := float(key_hours[i])
			var next_i := (i + 1) % keys.size()
			var h1 := float(key_hours[next_i])
			if h1 <= h0:
				h1 += 24.0
			if hh >= h0 and hh < h1:
				total += lerpf(float(time.get(keys[i], 0.0)), float(time.get(keys[next_i], 0.0)), (hh - h0) / (h1 - h0))
				break
	return total / float(FISH_HOURS.size())


## Season bite weight at mid-season for one season id.
static func _season_weight(sp: Dictionary, season_id: String) -> float:
	var arr: Variant = ((sp.get("bite", {}) as Dictionary).get("season", {}) as Dictionary).get(season_id, null)
	if not (arr is Array) or (arr as Array).size() != 3:
		return 0.0
	return float((arr as Array)[1])


## The area's trophy record when its season is open, with the share of the fished
## hours that fall inside its window (the real rule rolls the trophy share per bite,
## so a 3-hour window inside 16 fished hours carries 3/16 of the share, not all of it).
static func _trophy_window(area_id: String, season_id: String) -> Dictionary:
	var t: Dictionary = area(area_id).get("trophy", {})
	if t.is_empty():
		return {}
	var open := false
	if t.has("seasons"):
		open = (t["seasons"] as Array).has(season_id)
	else:
		open = str(t.get("season_id", "")) == season_id
	if not open:
		return {}
	var in_window := 0
	for hour in FISH_HOURS:
		if float(t.get("start_hour", 0.0)) <= hour and hour <= float(t.get("end_hour", 24.0)):
			in_window += 1
	if in_window == 0:
		return {}
	return {"species_id": str(t.get("species_id", "")), "hour_share": float(in_window) / float(FISH_HOURS.size())}


## Share of each landable species among the bites of one water/season.
static func _shares(area_id: String, season_id: String) -> Dictionary:
	var stock: Dictionary = area(area_id).get("species_stock", {})
	if stock.is_empty():
		stock = area(area_id).get("species_caps", {})
	var weights: Dictionary = {}
	var total := 0.0
	for id in stock.keys():
		var sp := species_row(str(id))
		if sp.is_empty() or bool(sp.get("trophy", false)):
			continue
		var w := float(stock[id]) * _season_weight(sp, season_id) * _time_weight(sp)
		if w <= 0.0:
			continue
		weights[str(id)] = w
		total += w
	var trophy := _trophy_window(area_id, season_id)
	var share := clampf(float(tuning().get("trophy_bite_share", 0.0)), 0.0, 1.0) * float(trophy.get("hour_share", 0.0))
	if not trophy.is_empty() and share > 0.0 and total > 0.0:
		for id in weights.keys():
			weights[id] = float(weights[id]) * (1.0 - share) / total
		var tr := str(trophy.get("species_id", ""))
		weights[tr] = share
		return weights
	if total <= 0.0:
		return {}
	for id in weights.keys():
		weights[id] = float(weights[id]) / total
	return weights


## HEURISTIC, not the real fight rule: the fight sim has no landing probability, so
## this reads the over-tier load muls as a difficulty ratio (1/load) and floors deeper
## over-tier at 0.1. Treat the numbers as an approximation, not a measured rate.
static func _land_prob(fish_tier: int, rod_tier: int) -> float:
	if fish_tier <= rod_tier:
		return 1.0
	var over := fish_tier - rod_tier
	if over == 1:
		return 1.0 / (1.0 + float(tuning().get("over_tier_1_load_mul", 1.45)) - 1.0)
	if over == 2:
		return 1.0 / (1.0 + float(tuning().get("over_tier_2_load_mul", 2.6)) - 1.0)
	return 0.1


## Bites per game day from the real bite timer (Fishing._schedule_natural_bite):
## base_wait * match_mul / maxf(0.15, spook_mul). Both muls are taken at their
## floor and STATED, not hidden: match_mul is 0.7 only when the active fly matches a
## live hatch (data/hatches.json windows the report does not model) and spook_mul is
## 1.0 on a fresh lane. So this is the unmatched-fly, unspooked-lane case; a matched
## fly would raise bites by 1/0.7 and cut days-to-afford by up to ~43%.
static func _bites_per_day() -> float:
	var rate := maxf(0.2, float(tuning().get("active_bite_rate_per_min", 1.5)))
	var base_wait := (60.0 / rate) * 0.12
	var drift := float(tuning().get("day_length_seconds", 1008.0)) * FISH_SHARE
	return drift / maxf(0.05, base_wait)


## One water/season/rod-tier row: coins per game day.
static func _row(area_id: String, season_id: String, rod_tier: int) -> Dictionary:
	var shares := _shares(area_id, season_id)
	var bites := _bites_per_day()
	var strike := 1.0 - clampf(float(tuning().get("false_take_chance", 0.35)), 0.0, 1.0)
	var capacity := float(maxi(1, int(tuning().get("creel_base_capacity", 8))))
	var rod := _rod(rod_tier)
	# Fishing._gear_max_tier is min(rod max_fish_tier, tippet strength_tier); the best
	# PRICED tippet caps the tier, so rods above it cannot lift the cap.
	var cap := mini(int(rod.get("max_fish_tier", rod_tier)), tippet_cap())
	# Shadowed water (reed_marsh): the real _shadow_bite_decision only counts the
	# hidden-fish branch here (visible shadows are not countable statically), so bites
	# scale by hidden_bite_chance and fish price at the rolled mean length.
	var shadowed := bool(area(area_id).get("fish_shadows", false))
	if shadowed:
		bites *= clampf(float(tuning().get("hidden_bite_chance", 0.333)), 0.0, 1.0)
	var kept_w := 0.0
	var released_w := 0.0
	var land_total := 0.0
	for id in shares.keys():
		var sp := species_row(str(id))
		var tier := int(sp.get("tier", 1))
		var min_cm := float(sp.get("min_cm", 15.0))
		var max_cm := maxf(1.0, float(sp.get("max_cm", min_cm)))
		var span := max_cm - min_cm
		var len_cm := min_cm + (span / 3.5 if shadowed else 0.55 * span)
		var n := bites * float(shares[id]) * strike * _land_prob(tier, cap)
		land_total += n
		var fish := {"species_id": str(id), "length_cm": len_cm}
		if shadowed:
			fish["rolled"] = true
		var price := float(fish_price(fish))
		# Economy.release_bounty: maxi(2, roundf(sell_price * 0.35)) PER fish, so most
		# landings (released) pay the rounded/floored bounty, not a flat 0.35 share.
		# Mirrored here (Economy's own method is tree-bound): floor 2 on the mirrored
		# price, which is the same sell_price the kept fish pays.
		kept_w += n * price
		released_w += n * float(maxi(2, int(roundf(price * 0.35))))
	var keep_frac := minf(1.0, capacity / maxf(0.001, land_total))
	var coins := kept_w * keep_frac + released_w * (1.0 - keep_frac)
	return {"area": area_id, "season": season_id, "rod_tier": rod_tier,
			"rod_id": str(rod.get("id", "")), "bites_per_day": bites,
			"landings_per_day": land_total, "coins_per_day": coins}


static func _rod(tier: int) -> Dictionary:
	for row in (_load(_ITEMS).get("items", []) as Array):
		var it := row as Dictionary
		if str(it.get("type", "")) == "rod" and int(it.get("tier", 0)) == tier:
			return it
	return {"id": "", "max_fish_tier": tier}


## The strength tier the gear cap really reaches: the best PRICED tippet in
## data/items.json (the free 4X tippet is strength 2 and gates nothing).
static func tippet_cap() -> int:
	var cap := 0
	for row in (_load(_ITEMS).get("items", []) as Array):
		var it := row as Dictionary
		if str(it.get("type", "")) == "tippet" and int(it.get("price", 0)) > 0:
			cap = maxi(cap, int(it.get("strength_tier", 0)))
	return cap


## Every priced item: gear, rods, lines, tippets, flies, recipes, pets, outfits.
static func _items() -> Array:
	var out: Array = []
	for row in (_load(_ITEMS).get("items", []) as Array):
		var it := row as Dictionary
		var price := int(it.get("price", 0))
		if price <= 0:
			continue
		var ty := str(it.get("type", ""))
		if ty in ["gear", "rod", "line", "tippet", "fly"]:
			out.append({"id": str(it.get("id", "")), "kind": ty, "price": price,
					"strength_tier": int(it.get("strength_tier", 0)),
					"max_fish_tier": int(it.get("max_fish_tier", 0))})
	for row in (_load(_RECIPES).get("recipes", []) as Array):
		var r := row as Dictionary
		if int(r.get("price", 0)) > 0:
			out.append({"id": str(r.get("id", "")), "kind": "recipe", "price": int(r.get("price", 0))})
	for row in (_load(_PETS).get("pets", []) as Array):
		var p := row as Dictionary
		if int(p.get("price", 0)) > 0:
			out.append({"id": str(p.get("id", "")), "kind": "pet", "price": int(p.get("price", 0))})
	for row in (_load(_OUTFITS).get("pieces", []) as Array):
		var o := row as Dictionary
		if int(o.get("price", 0)) > 0:
			out.append({"id": str(o.get("id", "")), "kind": "outfit", "price": int(o.get("price", 0))})
	return out


## The whole report: grid rows, item days, five most out-of-line numbers.
static func report() -> Dictionary:
	var rows: Array = []
	for area_id in WATERS:
		for season_id in SEASONS:
			for tier in ROD_TIERS:
				rows.append(_row(area_id, season_id, tier))
	var best := 0.0
	var worst := -1.0
	var sum := 0.0
	for raw in rows:
		var c := float((raw as Dictionary).get("coins_per_day", 0.0))
		best = maxf(best, c)
		if c > 0.0:
			worst = c if worst < 0.0 else minf(worst, c)
		sum += c
	var ref := sum / float(rows.size())
	var items: Array = []
	for row in _items():
		var it := row as Dictionary
		var price := float(it.get("price", 0))
		items.append({"id": str(it.get("id", "")), "kind": str(it.get("kind", "")), "price": int(price),
				"days_best": price / maxf(0.01, best),
				"days_ref": price / maxf(0.01, ref),
				"days_worst": price / maxf(0.01, worst) if worst > 0.0 else -1.0})
	var out := _outliers(rows, items)
	return {"rows": rows, "items": items, "outliers": out,
			"best_coins_per_day": best, "ref_coins_per_day": ref, "worst_coins_per_day": worst}


## The five most out-of-line numbers: extremes of the grid and of the item days.
static func _outliers(rows: Array, items: Array) -> Array:
	var picks: Array = []
	var lo := _extreme(rows, false)
	var hi := _extreme(rows, true)
	picks.append({"label": "cheapest water/season/tier row", "value": lo})
	picks.append({"label": "richest water/season/tier row", "value": hi})
	var slow := _extreme(items, true, "days_worst")
	var quick := _extreme(items, false, "days_best")
	picks.append({"label": "slowest item to afford", "value": slow})
	picks.append({"label": "quickest item to afford", "value": quick})
	# The main plateau: t3, t4 and t5 pay the same coins everywhere, because the best
	# priced tippet's strength tier and the deepest stock tier leave tiers 4/5 nothing
	# to land that tier 3 does not already land. The wasted coins are the priced rods
	# above that cap, summed from data/items.json, not a hard-coded pair.
	var plateau := 0
	var plateau_rows := 0
	for area_id in WATERS:
		for season_id in SEASONS:
			plateau_rows += 1
			var c3 := float(_row(area_id, season_id, 3).get("coins_per_day", 0.0))
			var c4 := float(_row(area_id, season_id, 4).get("coins_per_day", 0.0))
			var c5 := float(_row(area_id, season_id, 5).get("coins_per_day", 0.0))
			if c3 == c4 and c4 == c5:
				plateau += 1
	picks.append({"label": "water/season where t3, t4 and t5 all pay the same", "value":
			{"count": plateau, "of": plateau_rows, "wasted_coins": _wasted_above_cap()}})
	return picks


## Priced rods whose max_fish_tier is above the best priced tippet's strength tier:
## they buy no landing tier 3 does not already land.
static func _wasted_above_cap() -> int:
	var cap := tippet_cap()
	var sum := 0
	for row in (_load(_ITEMS).get("items", []) as Array):
		var it := row as Dictionary
		if str(it.get("type", "")) == "rod" and int(it.get("price", 0)) > 0 and int(it.get("max_fish_tier", 0)) > cap:
			sum += int(it.get("price", 0))
	return sum


static func _extreme(list: Array, high: bool, key: String = "coins_per_day") -> Dictionary:
	var best: Dictionary = {}
	var best_val := -1.0 if high else 1e30
	for raw in list:
		var d := raw as Dictionary
		var v := float(d.get(key, 0.0))
		if (v > best_val) == high:
			best_val = v
			best = d
	return {"area": str(best.get("area", "")), "season": str(best.get("season", "")),
			"rod_tier": int(best.get("rod_tier", 0)), "id": str(best.get("id", "")),
			"kind": str(best.get("kind", "")), "value": best_val}


var _elapsed := 0.0
var _done := false


func _initialize() -> void:
	call_deferred("_run")


func _process(_delta: float) -> bool:
	_elapsed += _delta
	if not _done and _elapsed >= 120.0:
		printerr("BALANCE TIMEOUT")
		_done = true
		quit(2)
	return false


func _run() -> void:
	var rep := report()
	var rows := rep.get("rows", []) as Array
	print("BALANCE water season tier coins/day landings/day")
	for raw in rows:
		var r := raw as Dictionary
		print("%s %s t%d %.1f %.1f" % [str(r.get("area", "")), str(r.get("season", "")),
				int(r.get("rod_tier", 0)), float(r.get("coins_per_day", 0.0)),
				float(r.get("landings_per_day", 0.0))])
	print("BALANCE items")
	for raw in (rep.get("items", []) as Array):
		var it := raw as Dictionary
		print("%s %s %d best %.2f ref %.2f worst %.2f" % [str(it.get("kind", "")), str(it.get("id", "")),
				int(it.get("price", 0)), float(it.get("days_best", 0.0)),
				float(it.get("days_ref", 0.0)), float(it.get("days_worst", 0.0))])
	for raw in (rep.get("outliers", []) as Array):
		print("BALANCE outlier %s %s" % [str((raw as Dictionary).get("label", "")),
				JSON.stringify((raw as Dictionary).get("value", {}))])
	_done = true
	quit(0)
