extends RefCounted
# Recipes (skeleton): buy a dish once, then cook it from a fish in the creel.
# Pure static helpers over a plain state Dictionary the caller owns and
# serializes; JSON-safe values only (strings, ints, floats, arrays, dicts), no
# autoloads, no scene access. Dish rows live in data/recipes.json:
#   {id: String, name: String, price: int, species: Array (any-of species ids,
#    empty = no fish needed), buff: {stat, op, value}}
# state["recipes_known"] lists the ids the caller has bought; state["money"] is
# the caller's coins (buy_recipe takes money in and returns the new money, so a
# caller can pass a local balance instead). Placeholder names and prices only.


const RECIPES_PATH := "res://data/recipes.json"
const _KNOWN := "recipes_known"   # state["recipes_known"] -> Array[String]

static var _recipes: Array = []   # cached dish rows


## Dish rows from data/recipes.json (empty when the file is missing).
static func load_recipes() -> Array:
	if _recipes.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECIPES_PATH)) if FileAccess.file_exists(RECIPES_PATH) else null
		var rows: Variant = (parsed as Dictionary).get("recipes", []) if parsed is Dictionary else []
		if typeof(rows) == TYPE_ARRAY:
			_recipes = rows as Array
	return _recipes


## The dish row for a recipe id, or {} when there is no such dish.
static func recipe_of(recipe_id: String) -> Dictionary:
	for row in load_recipes():
		if row is Dictionary and str((row as Dictionary).get("id", "")) == recipe_id:
			return row as Dictionary
	return {}


## True when the caller has bought this dish.
static func is_known(state: Dictionary, recipe_id: String) -> bool:
	var known: Variant = state.get(_KNOWN, [])
	if typeof(known) != TYPE_ARRAY:
		return false
	for k in (known as Array):
		if str(k) == recipe_id:
			return true
	return false


## Buy a dish: needs the dish to exist, to be unbought, and money >= price.
## Returns {ok, money} — money is unchanged when the buy failed.
static func buy_recipe(state: Dictionary, recipe_id: String, money: float) -> Dictionary:
	var row := recipe_of(recipe_id)
	if row.is_empty() or is_known(state, recipe_id):
		return {"ok": false, "money": money}
	var price := float(row.get("price", 0.0))
	if money < price:
		return {"ok": false, "money": money}
	var known: Variant = state.get(_KNOWN, [])
	var list: Array = (known as Array).duplicate() if typeof(known) == TYPE_ARRAY else []
	list.append(recipe_id)
	state[_KNOWN] = list
	return {"ok": true, "money": money - price}


## True when the dish is bought and its ingredient rule is met (an empty species
## list needs no fish at all).
static func can_cook(state: Dictionary, recipe_id: String, creel_fish: Array) -> bool:
	var row := recipe_of(recipe_id)
	if row.is_empty() or not is_known(state, recipe_id):
		return false
	if not _needs_fish(row):
		return true
	return _find_index(row, creel_fish) >= 0


## Cook a dish: takes the first matching fish out of the caller's creel array
## (fish-free dishes touch nothing). Returns {ok, used_index, buff} — used_index
## is -1 for fish-free dishes and for failures, buff is {} on failure.
static func cook(state: Dictionary, recipe_id: String, creel_fish: Array) -> Dictionary:
	var row := recipe_of(recipe_id)
	if row.is_empty() or not is_known(state, recipe_id):
		return {"ok": false, "used_index": -1, "buff": {}}
	var idx := -1
	if _needs_fish(row):
		idx = _find_index(row, creel_fish)
		if idx < 0:
			return {"ok": false, "used_index": -1, "buff": {}}
	if idx >= 0:
		creel_fish.remove_at(idx)
	return {"ok": true, "used_index": idx, "buff": _buff_of(row)}


## The buff row of a dish, JSON-safe copy.
static func _buff_of(row: Dictionary) -> Dictionary:
	var b: Variant = row.get("buff", {})
	return b.duplicate(true) if typeof(b) == TYPE_DICTIONARY else {}


## True when the dish lists species (a fish-free dish lists none).
static func _needs_fish(row: Dictionary) -> bool:
	var species: Variant = row.get("species", [])
	return typeof(species) == TYPE_ARRAY and not (species as Array).is_empty()


## Index of the first creel fish the dish accepts, or -1 when it has none. A fish
## matches by species_id (or "id" for bare fixture rows).
static func _find_index(row: Dictionary, creel_fish: Array) -> int:
	var species: Variant = row.get("species", [])
	var wanted: Array = species if typeof(species) == TYPE_ARRAY else []
	if wanted.is_empty():
		return -1
	for i in creel_fish.size():
		var f: Variant = creel_fish[i]
		if typeof(f) != TYPE_DICTIONARY:
			continue
		var sp := str((f as Dictionary).get("species_id", (f as Dictionary).get("id", "")))
		for want in wanted:
			if sp == str(want):
				return i
	return -1