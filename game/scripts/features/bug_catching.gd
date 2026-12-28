extends RefCounted
# Bug catching (skeleton): net-drift insects over a plain state Dictionary the caller
# owns and serializes. JSON-safe values only (strings, ints, floats, arrays, dicts);
# no autoloads, no scene access. Insect methods from data/insects.json, hatch windows
# from data/hatches.json, same matching the game's Hatch.active path (area_id, season_id,
# hour inside [start_hour, end_hour]). Only method "net_drift" insects are catchable here.
# Optional per-area spawn weights from data/bug_spawns.json bias the pick (default 1.0).
# All names are placeholders.

const INSECTS_PATH := "res://data/insects.json"
const HATCHES_PATH := "res://data/hatches.json"
const SPAWNS_PATH := "res://data/bug_spawns.json"
const AREAS_DIR := "res://data/areas"

const _KEY := "insects"   # state["insects"] -> insect_id -> count (Dictionary[String,int])

static var _cached_insects: Dictionary = {}   # id -> method
static var _cached_hatches: Array = []
static var _cached_ecology: Dictionary = {}   # area_id -> ecology_id
static var _cached_spawns: Dictionary = {}    # ecology_id -> insect_id -> weight
static var _spawns_loaded := false

static func _load_insects() -> Dictionary:
	if not _cached_insects.is_empty():
		return _cached_insects
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INSECTS_PATH)) if FileAccess.file_exists(INSECTS_PATH) else null
	for raw in (parsed.get("insects", []) if parsed is Dictionary else []):
		if raw is Dictionary:
			var ins := raw as Dictionary
			_cached_insects[str(ins.get("id", ""))] = str(ins.get("method", ""))
	return _cached_insects

static func _load_hatches() -> Array:
	if not _cached_hatches.is_empty():
		return _cached_hatches
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HATCHES_PATH)) if FileAccess.file_exists(HATCHES_PATH) else null
	if parsed is Dictionary:
		_cached_hatches = parsed.get("hatches", [])
	return _cached_hatches

## Optional per-area spawn weights from data/bug_spawns.json (areas.<ecology_id>.<insect_id>).
## Missing file/keys just mean uniform 1.0 weights; weights only bias selection.
static func _load_spawns() -> void:
	if _spawns_loaded: return
	_spawns_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPAWNS_PATH)) if FileAccess.file_exists(SPAWNS_PATH) else null
	if parsed is Dictionary:
		var areas: Variant = (parsed as Dictionary).get("areas", {})
		if areas is Dictionary:
			_cached_spawns = areas

## Spawn weight for one insect in this area (1.0 when unset); normalizes area via ecology_id.
static func spawn_weight(area_id: String, insect_id: String) -> float:
	_load_spawns()
	var eco := ecology_id(area_id)
	var weights: Variant = _cached_spawns.get(eco, null)
	if weights is Dictionary and (weights as Dictionary).has(insect_id):
		return float((weights as Dictionary)[insect_id])
	return 1.0

## Normalize an area id to its ecology id the way Hatch.active does (DataLoader.ecology_id),
## reading data/areas/<id>.json directly (no autoload). Falls back to the id itself.
static func ecology_id(area_id: String) -> String:
	if _cached_ecology.has(area_id):
		return str(_cached_ecology[area_id])
	var result := area_id
	var path := AREAS_DIR.path_join(area_id + ".json")
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and (parsed as Dictionary).has("ecology_id"):
			result = str((parsed as Dictionary).get("ecology_id"))
	_cached_ecology[area_id] = result
	return result

## Insect ids hatching in this area/season at this hour (inclusive window), like Hatch.active.
static func active_insects(area_id: String, season_id: String, hour: float) -> Array:
	var out: Array = []
	var eco := ecology_id(area_id)
	for raw in _load_hatches():
		if not (raw is Dictionary): continue
		var h := raw as Dictionary
		if str(h.get("area_id", "")) != eco: continue
		if str(h.get("season_id", "")) != season_id: continue
		var s_hr: float = float(h.get("start_hour", 0.0))
		var e_hr: float = float(h.get("end_hour", 24.0))
		if hour >= s_hr and hour <= e_hr:
			var list: Variant = h.get("insects", [])
			if not (list is Array): continue
			for ins in (list as Array):
				var iid := str(ins)
				if not out.has(iid): out.append(iid)
	return out

## True when this insect is caught by net drifting.
static func is_net_drift(insect_id: String) -> bool:
	return _load_insects().get(insect_id, "") == "net_drift"

## Net-drift candidates hatching now; empty when none.
static func net_candidates(area_id: String, season_id: String, hour: float) -> Array:
	var out: Array = []
	for iid in active_insects(area_id, season_id, hour):
		if is_net_drift(str(iid)): out.append(iid)
	return out

## Catch one drifting insect: pick from net candidates (weighted by data/bug_spawns.json,
## uniform by default), bump state inventory count. Returns the insect id, or "" when
## nothing nettable is hatching.
static func catch_flying(state: Dictionary, area_id: String, season_id: String, hour: float, rng: RandomNumberGenerator) -> String:
	var cands := net_candidates(area_id, season_id, hour)
	if cands.is_empty(): return ""
	var weights := PackedFloat32Array()
	for c in cands:
		weights.append(spawn_weight(area_id, str(c)))
	var iid := str(cands[rng.rand_weighted(weights)])
	var inv: Variant = state.get(_KEY, {})
	var counts: Dictionary = inv if inv is Dictionary else {}
	counts[iid] = int(counts.get(iid, 0)) + 1
	state[_KEY] = counts
	return iid

## Recorded catch count for one insect (0 when never caught).
static func caught_count(state: Dictionary, insect_id: String) -> int:
	var inv: Variant = state.get(_KEY, {})
	var counts: Dictionary = inv if inv is Dictionary else {}
	return int(counts.get(insect_id, 0))