extends RefCounted
# Loadout presets (skeleton): up to 4 saved rod/line/tippet/fly presets.
# Pure static helpers over a plain state Dictionary the caller owns and
# serializes; JSON-safe values only (strings, ints, dicts), no autoloads, no
# scene access. Placeholder item ids only — real ids live in data/.

const MAX_PRESETS := 4
const _KEY := "loadout_presets"   # distinct from the save's "loadouts" Array[Loadout]
const KEYS := ["rod_id", "line_id", "tippet_id", "fly_or_bait_id"]


## The preset table in state: {slot: preset}, slots are ints 0..MAX_PRESETS-1.
static func table(state: Dictionary) -> Dictionary:
	var t: Variant = state.get(_KEY, null)
	if typeof(t) != TYPE_DICTIONARY:
		state[_KEY] = {}
		return state[_KEY]
	return t


## Save a preset into the slot (kept copy, only the four known keys). Out-of-range
## slots are ignored.
static func save_preset(state: Dictionary, slot: int, preset: Dictionary) -> void:
	if slot < 0 or slot >= MAX_PRESETS:
		return
	var clean: Dictionary = {}
	for k in KEYS:
		clean[k] = str(preset.get(k, ""))
	table(state)[str(slot)] = clean


## The preset in the slot, or {} when none is saved.
static func get_preset(state: Dictionary, slot: int) -> Dictionary:
	var t: Dictionary = _read(state)
	var p: Variant = t.get(str(slot), null)
	return p if typeof(p) == TYPE_DICTIONARY else {}


## Drop one preset; an invalid slot or a missing key is a no-op (state untouched).
static func clear_preset(state: Dictionary, slot: int) -> void:
	if slot < 0 or slot >= MAX_PRESETS:
		return
	var t := _read(state)
	if t.has(str(slot)):
		t.erase(str(slot))


## Index of the next saved preset after `current` (wraps), or `current` when
## nothing else is saved.
static func next_preset(state: Dictionary, current: int) -> int:
	var t: Dictionary = _read(state)
	for i in MAX_PRESETS:
		var s := posmod(current + 1 + i, MAX_PRESETS)
		var p: Variant = t.get(str(s), null)
		if typeof(p) == TYPE_DICTIONARY:
			return s
	return current


## Read-only view of the preset table (no state mutation).
static func _read(state: Dictionary) -> Dictionary:
	var t: Variant = state.get(_KEY, null)
	return t if typeof(t) == TYPE_DICTIONARY else {}


## Item ids of the preset the caller does not own.
static func missing_items(preset: Dictionary, owned_items: Array) -> Array:
	var missing: Array = []
	for k in KEYS:
		var id := str(preset.get(k, ""))
		if id == "" or owned_items.has(id):
			continue
		missing.append(id)
	return missing
