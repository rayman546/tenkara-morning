extends RefCounted
# Rock & log flipping (skeleton): flip a rock or log and find a crawler under it.
# Pure static helpers over a plain state Dictionary the caller owns and
# serializes; JSON-safe values only (strings, ints, floats, arrays, dicts), no
# autoloads, no scene access. The caller passes the rng (RandomNumberGenerator)
# and records the returned id in the inventory: state['insects'][id] counts.
# Placeholder weights and filters; the crawler table lives in data/crawler_spawns.json.


const _SPAWNS_PATH := "res://data/crawler_spawns.json"
static var _table: Array = []   # cached parse of the spawn table


## Flip under a rock/log in this area and season. Weighted pick over the
## matching crawler entries; returns the insect id and bumps state['insects'][id],
## or '' when nothing is under the rock.
static func flip(state: Dictionary, area_id: String, season_id: String, rng: RandomNumberGenerator) -> String:
	var eligible: Array = []
	for entry in _load_table():
		if typeof(entry) == TYPE_DICTIONARY and _matches(entry, area_id, season_id):
			eligible.append(entry)
	if eligible.is_empty():
		return ""
	var total := 0.0
	for entry in eligible:
		total += float(entry.get("weight", 0.0))
	if total <= 0.0:
		return ""
	var roll := rng.randf() * total
	var chosen := ""
	for entry in eligible:
		roll -= float(entry.get("weight", 0.0))
		if roll <= 0.0:
			chosen = str(entry.get("insect", ""))
			break
	if chosen == "":
		return ""
	_bump(state, chosen)
	return chosen


## One crawler entry matches when its areas and seasons lists are empty or hold
## the given id.
static func _matches(entry: Dictionary, area_id: String, season_id: String) -> bool:
	var areas: Variant = entry.get("areas", [])
	if typeof(areas) == TYPE_ARRAY and not (areas as Array).is_empty() and not (areas as Array).has(area_id):
		return false
	var seasons: Variant = entry.get("seasons", [])
	if typeof(seasons) == TYPE_ARRAY and not (seasons as Array).is_empty() and not (seasons as Array).has(season_id):
		return false
	return true


## Add one to the inventory count for an insect id, creating the dict if needed.
static func _bump(state: Dictionary, insect_id: String) -> void:
	if not state.has("insects") or typeof(state["insects"]) != TYPE_DICTIONARY:
		state["insects"] = {}
	var inv := state["insects"] as Dictionary
	inv[insect_id] = int(inv.get(insect_id, 0)) + 1


## The crawler spawn table, parsed once from data/crawler_spawns.json.
static func _load_table() -> Array:
	if _table.is_empty():
		var parsed: Dictionary = load("res://game/scripts/data_loader.gd").load_json(_SPAWNS_PATH) as Dictionary
		if typeof(parsed) == TYPE_DICTIONARY:
			var rows: Variant = (parsed as Dictionary).get("crawlers", [])
			if typeof(rows) == TYPE_ARRAY:
				_table = rows as Array
	return _table
