extends RefCounted
# Pets (skeleton): buy pets with money, mark one active, rename them. Pure static
# helpers over a plain state Dictionary the caller owns and serializes; JSON-safe
# values only (strings, ints, floats, arrays, dicts), no autoloads, no scene access.
# Pet rows live in data/pets.json: {pets: [{id, name, kind, price:int} | {id, name,
# kind, unlock: "museum"}]}. state['pets'] holds the owned pet ids as an Array[String]
# (aligned with Museum.unlocked_pets(), which reads the same key for extra unlocks),
# state['active_pet'] holds the active pet id ("" when none), state['pet_names'] holds
# display-name overrides. Placeholder prices only; pets give no bonuses.


const PETS_PATH := "res://data/pets.json"
const _PETS := "pets"            # state["pets"] -> Array[String] owned pet ids
const _ACTIVE := "active_pet"    # state["active_pet"] -> String pet id (" " when none)
const _NAMES := "pet_names"      # state["pet_names"] -> {pet_id: String}

static var _rows: Array = []    # cached pet rows


## Pet rows from data/pets.json (empty when the file is missing).
static func load_rows() -> Array:
	if _rows.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PETS_PATH)) if FileAccess.file_exists(PETS_PATH) else null
		var rows: Variant = (parsed as Dictionary).get("pets", []) if parsed is Dictionary else []
		if typeof(rows) == TYPE_ARRAY:
			_rows = rows as Array
	return _rows


## The pet row for a pet id, or {} when nothing matches.
static func row_of(pet_id: String) -> Dictionary:
	for row in load_rows():
		if row is Dictionary and str((row as Dictionary).get("id", "")) == pet_id:
			return row as Dictionary
	return {}


## Buy a pet. Priced pets pay the price out of money. Museum pets (unlock != "") are
## only owned when the caller lists them in unlocked; money is never spent on them.
## Owned pets are appended to state['pets'] (Array[String], the same key
## Museum.unlocked_pets() reads). Returns {ok, money, message}; money is always the
## caller's money after the purchase (unchanged when the buy fails or on a museum pet).
static func buy(state: Dictionary, pet_id: String, money: float, unlocked: Array) -> Dictionary:
	var row: Dictionary = row_of(pet_id)
	if row.is_empty():
		return {"ok": false, "money": money, "message": "no such pet: " + pet_id}
	var owned := _owned(state)
	if owned.has(pet_id):
		return {"ok": false, "money": money, "message": "already own " + pet_id}
	var unlock: String = str(row.get("unlock", ""))
	if unlock != "":
		if not unlocked.has(pet_id):
			return {"ok": false, "money": money, "message": "unlock via " + unlock + ": " + pet_id}
		owned.append(pet_id)
		state[_PETS] = owned
		return {"ok": true, "money": money, "message": "unlocked " + pet_id}
	var price := int(row.get("price", 0))
	if money < float(price):
		return {"ok": false, "money": money, "message": "too expensive for " + pet_id}
	money -= float(price)
	owned.append(pet_id)
	state[_PETS] = owned
	return {"ok": true, "money": money, "message": "bought " + pet_id}


## Mark a pet as the active one, or clear the active pet when pet_id is "". Only an
## owned pet is accepted; an unknown or unowned id leaves active_pet untouched and
## returns "". Pets give no bonuses; the caller decides which pet walks, sits or follows.
static func set_active(state: Dictionary, pet_id: String) -> String:
	if pet_id == "":
		state[_ACTIVE] = ""
		return ""
	var owned := _owned(state)
	if not owned.has(pet_id):
		return ""
	state[_ACTIVE] = pet_id
	return pet_id


## Rename an owned pet through a display-name override. Returns the new name, or ""
## when the pet is unknown or unowned.
static func rename(state: Dictionary, pet_id: String, name: String) -> String:
	var owned := _owned(state)
	if not owned.has(pet_id):
		return ""
	var names := _name_overrides(state)
	names[pet_id] = name
	state[_NAMES] = names
	return name


## The owned-pets list under state['pets'] (created on first write).
static func _owned(state: Dictionary) -> Array[String]:
	var v: Variant = state.get(_PETS, [])
	if typeof(v) != TYPE_ARRAY:
		return []
	var out: Array[String] = []
	for item in (v as Array):
		out.append(str(item))
	return out


## The display-name overrides dict under state['pet_names'] (created on first write).
static func _name_overrides(state: Dictionary) -> Dictionary:
	var v: Variant = state.get(_NAMES, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}
