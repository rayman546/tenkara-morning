extends RefCounted
# Meal buffs (skeleton): a meal grants its stat modifiers until the next morning.
# Pure static helpers over a plain state Dictionary the caller owns and
# serializes; JSON-safe values only (strings, ints, floats, arrays, dicts), no
# autoloads, no scene access. The caller passes the Modifiers node in; entries
# are registered under source_id "meal". One meal at a time: applying a new meal
# replaces the previous one. Placeholder names and prices only.


const SOURCE := "meal"
const _KEY := "meal"          # state["meal"] -> {"name": String, "mods": Array[Dictionary]}


## The live meal record in state, or {} when nothing is active.
static func active(state: Dictionary) -> Dictionary:
	var m: Variant = state.get(_KEY, {})
	return m if typeof(m) == TYPE_DICTIONARY else {}


## True when a meal buff is currently recorded.
static func is_active(state: Dictionary) -> bool:
	return not active(state).is_empty()


## The modifier rows of the live record (empty when nothing is active).
static func mods_of(state: Dictionary) -> Array:
	var m: Variant = active(state).get("mods", [])
	return m if typeof(m) == TYPE_ARRAY else []


## Drop every meal entry from the node and clear the state record.
static func expire(state: Dictionary, modifiers: Node) -> void:
	modifiers.remove(SOURCE)
	state.erase(_KEY)


## Record the buff and register its modifiers. Replaces any previous meal (one
## at a time). Returns {ok, message} — the message is placeholder prose.
static func apply_meal(state: Dictionary, buff: Dictionary, modifiers: Node) -> Dictionary:
	expire(state, modifiers)
	var mods: Array = buff.get("mods", [])
	state[_KEY] = {"name": str(buff.get("name", "a meal")), "mods": _copy_mods(mods)}
	for row in mods:
		modifiers.add(SOURCE, str(row.get("stat", "")), str(row.get("op", "add")), float(row.get("value", 0.0)))
	return {"ok": true, "message": "You feel %s for now." % str(buff.get("name", "a meal"))}


## Re-apply the live record after a load (the node starts empty). No-op when no
## meal is recorded.
static func restore(state: Dictionary, modifiers: Node) -> void:
	modifiers.remove(SOURCE)
	for row in mods_of(state):
		modifiers.add(SOURCE, str(row.get("stat", "")), str(row.get("op", "add")), float(row.get("value", 0.0)))


## Deep copy of the modifier rows, JSON-safe.
static func _copy_mods(mods: Array) -> Array:
	var out: Array = []
	for row in mods:
		if typeof(row) == TYPE_DICTIONARY:
			out.append((row as Dictionary).duplicate(true))
	return out
