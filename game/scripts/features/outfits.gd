extends RefCounted
# Outfits (skeleton): buy/equip outfits over a plain state Dictionary the caller
# owns and serializes. JSON-safe values only (strings, ints, arrays, dicts), no
# autoloads, no scene access. Pieces live in data/outfits.json: {pieces: Array} of
# {id, slot, price, colour}. state["money"] is the caller's coin purse,
# state["owned_outfits"] the purchased ids, state["outfits"] {slot: id}.
# Placeholder ids and prices only; real names/numbers live in data/.


const OUTFITS_PATH := "res://data/outfits.json"
const _OWNED := "owned_outfits"       # state["owned_outfits"] -> Array[String]
const _EQUIP := "outfits"             # state["outfits"] -> {slot: id}

static var _pieces: Array = []        # cached piece records


## Piece rows from data/outfits.json (empty when the file is missing).
static func pieces() -> Array:
	if _pieces.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUTFITS_PATH)) if FileAccess.file_exists(OUTFITS_PATH) else null
		var rows: Variant = (parsed as Dictionary).get("pieces", []) if parsed is Dictionary else []
		if typeof(rows) == TYPE_ARRAY:
			_pieces = rows as Array
	return _pieces


## The piece record for an id ({} when nothing sells that id).
static func piece_of(id: String) -> Dictionary:
	for row in pieces():
		if row is Dictionary and str((row as Dictionary).get("id", "")) == id:
			return row as Dictionary
	return {}


## Buy an outfit: the piece must exist, be unowned, and be affordable. The price
## is deducted from state["money"] and the id recorded in state["owned_outfits"].
## Returns true on a first purchase; an unknown piece, an already-owned piece, or
## an unaffordable piece returns false with the money and ownership untouched.
static func buy(state: Dictionary, id: String) -> bool:
	var row: Dictionary = piece_of(id)
	if row.is_empty():
		return false
	var owned := _list(state, _OWNED)
	if owned.has(id):
		return false                 # already owned: no charge, no record
	var price: int = int(row.get("price", 0))
	var money: int = int(state.get("money", 0))
	if money < price:
		return false
	state["money"] = money - price
	owned.append(id)
	state[_OWNED] = owned
	return true


## Equip an owned piece: the piece's slot in state["outfits"] is set to the id.
## Returns true when the piece is owned and its slot was set; an unknown piece or
## an unowned piece returns false and leaves state["owned_outfits"] untouched.
static func equip(state: Dictionary, id: String) -> bool:
	var row: Dictionary = piece_of(id)
	if row.is_empty():
		return false
	var owned := _list(state, _OWNED)
	if not owned.has(id):
		return false
	var worn := _dict(state, _EQUIP)
	worn[str(row.get("slot", ""))] = id
	state[_EQUIP] = worn
	return true


## The worn map: {slot: id}, a copy of state["outfits"] (empty when nothing is
## equipped) so callers cannot mutate the internal state through the returned dict.
static func equipped(state: Dictionary) -> Dictionary:
	return _dict(state, _EQUIP).duplicate()


## Read-only view of an owned-id array (no state mutation).
static func _list(state: Dictionary, key: String) -> Array:
	var v: Variant = state.get(key, null)
	return v if typeof(v) == TYPE_ARRAY else []


## Read-only view of a state dictionary (no state mutation).
static func _dict(state: Dictionary, key: String) -> Dictionary:
	var v: Variant = state.get(key, null)
	return v if typeof(v) == TYPE_DICTIONARY else {}
