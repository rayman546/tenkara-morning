extends RefCounted
# Skeleton catch records: static helpers over a plain state Dictionary the caller
# owns and serializes. JSON-safe values only (strings, ints, floats, dicts,
# arrays); no autoloads, no scene access. Placeholder names: species ids come
# from data/species JSON via callers, nothing is hard-coded here.

const _KEY := "by_species"
const _REL_KEY := "released"


## Entry for a species inside state (created on first record).
static func _entry(state: Dictionary, species_id: String) -> Dictionary:
	var by: Dictionary = state.get(_KEY, {})
	if not by.has(species_id):
		by[species_id] = {"count": 0, "biggest_cm": 0.0}
	state[_KEY] = by
	return by[species_id] as Dictionary


## Log one catch: bump the species count, keep the longest length seen.
static func record(state: Dictionary, species_id: String, length_cm: float) -> void:
	var e := _entry(state, species_id)
	e["count"] = int(e.get("count", 0)) + 1
	if float(e.get("biggest_cm", 0.0)) < length_cm:
		e["biggest_cm"] = length_cm


## How many of a species were caught (0 if none).
static func count(state: Dictionary, species_id: String) -> int:
	var by: Dictionary = state.get(_KEY, {})
	var e: Dictionary = by.get(species_id, {})
	return int(e.get("count", 0))


## Longest length caught of a species (0.0 if none).
static func biggest(state: Dictionary, species_id: String) -> float:
	var by: Dictionary = state.get(_KEY, {})
	var e: Dictionary = by.get(species_id, {})
	return float(e.get("biggest_cm", 0.0))


## Species ids caught at least once, sorted.
static func species_caught(state: Dictionary) -> Array:
	var by: Dictionary = state.get(_KEY, {})
	var out: Array[String] = []
	for k in by.keys():
		out.append(str(k))
	out.sort()
	return out


## Log one released fish: bump the species released count, keep the longest
## length released. Mirrors record() under its own key so catches and releases
## never share a counter.
static func record_release(state: Dictionary, species_id: String, length_cm: float) -> void:
	var by: Dictionary = state.get(_REL_KEY, {})
	var e: Dictionary = by.get(species_id, {"count": 0, "biggest_cm": 0.0})
	e["count"] = int(e.get("count", 0)) + 1
	if float(e.get("biggest_cm", 0.0)) < length_cm:
		e["biggest_cm"] = length_cm
	by[species_id] = e
	state[_REL_KEY] = by


## Total fish released across every species (0 if none).
static func released_count(state: Dictionary) -> int:
	var by: Dictionary = state.get(_REL_KEY, {})
	var total := 0
	for k in by.keys():
		total += int((by[k] as Dictionary).get("count", 0))
	return total
