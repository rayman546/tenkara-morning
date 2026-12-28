extends RefCounted
# Skeleton museum donation rules: static helpers over a plain state Dictionary the
# caller owns and serializes. JSON-safe values only (strings, ints, floats, arrays,
# dicts); no autoloads, no scene access. Coins per species tier come from
# data/museum.json, species tiers from data/species.json, milestone pets are listed
# in order (tanuki, cormorant, snow_monkey, giant_salamander, river_otter). All
# names, lines and prices are placeholders.

const CFG_PATH := "res://data/museum.json"
const SPECIES_PATH := "res://data/species.json"

const _KEY := "by_species"      # species_id -> {"best_cm": float}
const _PETS_KEY := "pets"       # extra pet ids granted outside milestones (Array[String])

static var _cached_cfg: Dictionary = {}
static var _cached_tiers: Dictionary = {}


## data/museum.json (cached; empty dict when the file is missing).
static func load_cfg() -> Dictionary:
	if not _cached_cfg.is_empty():
		return _cached_cfg
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH)) if FileAccess.file_exists(CFG_PATH) else null
	if parsed is Dictionary:
		_cached_cfg = parsed
	return _cached_cfg


## Species tier number per id, from data/species.json (cached).
static func tier_of(species_id: String) -> int:
	if _cached_tiers.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPECIES_PATH)) if FileAccess.file_exists(SPECIES_PATH) else null
		var rows: Variant = parsed.get("species", []) if parsed is Dictionary else []
		for row in (rows as Array):
			if row is Dictionary:
				_cached_tiers[str((row as Dictionary).get("id", ""))] = int((row as Dictionary).get("tier", 1))
	if _cached_tiers.has(species_id):
		return int(_cached_tiers[species_id])
	return int(str(load_cfg().get("unknown_tier", "1")))


## Coins paid for a donation of this species (placeholder prices, keyed by tier).
static func coins_for(species_id: String) -> int:
	var coins: Variant = (load_cfg().get("tier_coins", {}) as Dictionary).get(str(tier_of(species_id)), 0)
	return int(coins)


## Entry for a species in state (created on first donation).
static func _entry(state: Dictionary, species_id: String) -> Dictionary:
	var by: Dictionary = state.get(_KEY, {})
	if not by.has(species_id):
		by[species_id] = {"best_cm": 0.0}
	state[_KEY] = by
	return by[species_id] as Dictionary


## Longest donated length of a species (0.0 if none).
static func best_cm(state: Dictionary, species_id: String) -> float:
	var e: Dictionary = (state.get(_KEY, {}) as Dictionary).get(species_id, {})
	return float(e.get("best_cm", 0.0))


## True when this fish may be donated: any species first time, then only a strictly
## longer one.
static func can_donate(state: Dictionary, species_id: String, length_cm: float) -> bool:
	var by: Dictionary = state.get(_KEY, {})
	if not by.has(species_id):
		return true
	return length_cm > best_cm(state, species_id)


## How many distinct species have been donated.
static func donated_count(state: Dictionary) -> int:
	return (state.get(_KEY, {}) as Dictionary).size()


## Donate one fish: accepts on the rule above, records the length, pays tier coins.
## Returns {ok, coins, message} — coins are 0 and the state is untouched when rejected.
static func donate(state: Dictionary, species_id: String, length_cm: float) -> Dictionary:
	var msg: Dictionary = load_cfg().get("messages", {})
	if not can_donate(state, species_id, length_cm):
		return {"ok": false, "coins": 0, "message": str(msg.get("rejected", "Already donated a longer %s.")) % [species_id]}
	var e := _entry(state, species_id)
	e["best_cm"] = maxf(length_cm, best_cm(state, species_id))
	var coins := coins_for(species_id)
	return {"ok": true, "coins": coins, "message": str(msg.get("accepted", "Donated %s at %.1f cm for %d coins.")) % [species_id, length_cm, coins]}


## Pet ids unlocked by donated-species milestones, in milestone order, plus any
## extra ids the caller recorded in state["pets"].
static func unlocked_pets(state: Dictionary) -> Array[String]:
	var n := donated_count(state)
	var out: Array[String] = []
	for row in (load_cfg().get("milestones", []) as Array):
		if row is Dictionary and n >= int((row as Dictionary).get("species_count", 0)):
			var pet := str((row as Dictionary).get("pet", ""))
			if pet != "" and not out.has(pet):
				out.append(pet)
	for pet in (state.get(_PETS_KEY, []) as Array):
		var p := str(pet)
		if p != "" and not out.has(p):
			out.append(p)
	return out
