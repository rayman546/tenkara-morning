extends RefCounted
# Fly tying (skeleton): tie flies from caught insects. Pure static helpers over a
# plain state Dictionary the caller owns and serializes; JSON-safe values only
# (strings, ints, arrays, dicts), no autoloads, no scene access. Recipes live in
# data/tying.json: {fly: String, cost: Dictionary insect_id -> int}. state['insects']
# holds insect counts, tied flies are counted in state['flies'][fly_id]. Placeholder
# costs only; fly ids must exist in data/items.json.


const RECIPES_PATH := "res://data/tying.json"
const ITEMS_PATH := "res://data/items.json"
const _INSECTS := "insects"        # state["insects"] -> {insect_id: int}
const _FLIES := "flies"            # state["flies"] -> {fly_id: int}

static var _recipes: Array = []    # cached recipe rows


## Recipe rows from data/tying.json (empty when the file is missing).
static func load_recipes() -> Array:
	if _recipes.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECIPES_PATH)) if FileAccess.file_exists(RECIPES_PATH) else null
		var rows: Variant = (parsed as Dictionary).get("recipes", []) if parsed is Dictionary else []
		if typeof(rows) == TYPE_ARRAY:
			_recipes = rows as Array
	return _recipes


## The recipe row for a fly id, or {} when nothing ties that fly.
static func recipe_of(fly_id: String) -> Dictionary:
	for row in load_recipes():
		if row is Dictionary and str((row as Dictionary).get("fly", "")) == fly_id:
			return row as Dictionary
	return {}


## True when a recipe exists, every cost insect is known, and the counts in
## state['insects'] cover the recipe.
static func can_tie(state: Dictionary, fly_id: String) -> bool:
	var row: Dictionary = recipe_of(fly_id)
	if row.is_empty():
		return false
	var cost: Dictionary = row.get("cost", {}) as Dictionary
	if cost.is_empty():
		return false
	var have := _counts(state)
	for ins in cost.keys():
		if int(cost[ins]) > int(have.get(str(ins), 0)):
			return false
	return true


## Tie a fly: consumes the recipe's insects and counts the fly in state['flies'].
## Returns {ok, fly_id} — fly_id is "" when the tie failed.
static func tie(state: Dictionary, fly_id: String) -> Dictionary:
	if not can_tie(state, fly_id):
		return {"ok": false, "fly_id": ""}
	var cost: Dictionary = recipe_of(fly_id).get("cost", {}) as Dictionary
	var inv := _counts(state)
	for ins in cost.keys():
		var left := int(inv.get(str(ins), 0)) - int(cost[ins])
		if left > 0:
			inv[str(ins)] = left
		else:
			inv.erase(str(ins))
	state[_INSECTS] = inv
	var flies: Dictionary = _counts(state, _FLIES)
	flies[fly_id] = int(flies.get(fly_id, 0)) + 1
	state[_FLIES] = flies
	return {"ok": true, "fly_id": fly_id}


## The count dict under a state key (created on first write).
static func _counts(state: Dictionary, key: String = _INSECTS) -> Dictionary:
	var v: Variant = state.get(key, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}
