extends Node

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const CatchRecords := preload("res://game/scripts/features/catch_records.gd")

var active: bool = false
var policy: String = "release"
var area_id: String = "stream2"
var lane_id: String = "deep_pool"

var _accum_s: float = 0.0
var _species_list: Array[Dictionary] = []
var _species_by_id: Dictionary = {}
## Season-aware fishing pool: tier <= 2 non-trophy species with a nonzero
## bite.season weight for the current Clock season (DESIGN idle: seasons bite).
var _season_pool: Array[Dictionary] = []
var _pool_season: String = ""
var _pool_idx: int = 0


func _ready() -> void:
	var d := DataLoader.load_dict("res://data/species.json", ["species"])
	for raw in d.get("species", []):
		if typeof(raw) == TYPE_DICTIONARY:
			var sp := raw as Dictionary
			_species_by_id[str(sp.get("id", ""))] = sp
			if not bool(sp.get("trophy", false)) and int(sp.get("tier", 1)) <= 2:
				_species_list.append(sp)


## Living world default: a kept idle session is the design default
## (DESIGN "Living world"); "release" stays available as an explicit policy.
func start(p_area_id: String, p_lane_id: String, p_policy: String = "keep") -> void:
	area_id = p_area_id
	lane_id = p_lane_id
	policy = p_policy if (p_policy == "keep" or p_policy == "release") else "release"
	_accum_s = 0.0
	_pool_idx = 0
	active = true


func stop() -> void:
	active = false


func effective_rate_per_min() -> float:
	var active_rate := 1.5
	var idle_mul := 0.333
	if get_tree() != null and get_tree().root.has_node("Game"):
		var t: Dictionary = get_tree().root.get_node("Game").tuning
		active_rate = float(t.get("active_bite_rate_per_min", 1.5))
		idle_mul = float(t.get("idle_rate_mul", 0.333))
	var rate := active_rate * idle_mul
	if get_tree() != null and get_tree().root.has_node("Modifiers"):
		rate = get_tree().root.get_node("Modifiers").get_stat("idle_rate_mul", rate)
	return minf(rate, active_rate * 0.85)


func effective_size_cap() -> float:
	var cap := 0.4
	if get_tree() != null and get_tree().root.has_node("Game"):
		cap = float(get_tree().root.get_node("Game").tuning.get("idle_size_cap_ratio", 0.4))
	if get_tree() != null and get_tree().root.has_node("Modifiers"):
		cap = get_tree().root.get_node("Modifiers").get_stat("idle_size_cap", cap)
	return clampf(cap, 0.2, 0.75)


func species_max_cm(species_id: String) -> float:
	var sp: Dictionary = _species_by_id.get(species_id, {})
	return float(sp.get("max_cm", 30.0))


## Mean bite.season weight (early/mid/late average) of a species in a season;
## 0 when the species has no row for that season or the row is all zeros.
## No season row at all falls back to the species' seasons list.
func _season_weight(sp: Dictionary, season: String) -> float:
	var bite: Variant = sp.get("bite", {})
	if typeof(bite) != TYPE_DICTIONARY:
		return 0.0
	var row: Variant = (bite as Dictionary).get("season", {}).get(season, null)
	if typeof(row) != TYPE_ARRAY or (row as Array).is_empty():
		var list: Variant = sp.get("seasons", [])
		return 1.0 if (typeof(list) == TYPE_ARRAY and (list as Array).has(season)) else 0.0
	var total := 0.0
	for v in (row as Array):
		total += float(v)
	return total / float((row as Array).size())


## Rebuild the season pool when the Clock season changed since last tick.
func _ensure_pool() -> void:
	var season := "spring"
	if get_tree() != null and get_tree().root.has_node("Clock"):
		season = str(get_tree().root.get_node("Clock").get("season_id"))
	if season == _pool_season and not _season_pool.is_empty():
		return
	_pool_season = season
	_season_pool.clear()
	_pool_idx = 0
	for sp in _species_list:
		if _season_weight(sp, season) > 0.0:
			_season_pool.append(sp)


## Deterministic round-robin over the season pool (DESIGN idle baseline: the
## chair cycles the season's species; zero-weight species are absent).
func _pick_species() -> Dictionary:
	var sp: Dictionary = _season_pool[_pool_idx % _season_pool.size()]
	_pool_idx += 1
	return sp


func tick(dt: float) -> Array[Dictionary]:
	var produced: Array[Dictionary] = []
	if not active or dt <= 0.0:
		return produced
	_ensure_pool()
	if _season_pool.is_empty():
		return produced
	var interval_s := 60.0 / maxf(0.01, effective_rate_per_min())
	_accum_s += dt
	while _accum_s >= interval_s and active:
		_accum_s -= interval_s
		var sp: Dictionary = _pick_species()
		var max_cm := float(sp.get("max_cm", 30.0))
		var cap_cm := snappedf(max_cm * effective_size_cap(), 0.1)
		# The chair fishes with the loadout's current fly (DESIGN "Idle").
		var fly_id := "fly_kebari_t1"
		if get_tree() != null and get_tree().root.has_node("Game"):
			fly_id = str(get_tree().root.get_node("Game").active_loadout.fly_or_bait_id)
		var fish := {
			"species_id": str(sp.get("id", "fish_iwana_t1")),
			"name": str(sp.get("name", "Iwana Char")),
			"tier": int(sp.get("tier", 1)),
			"length_cm": cap_cm,
			"trophy": false,
			"fly_id": fly_id,
			"lane_id": lane_id,
		}
		produced.append(fish)
		# Idle catches land in CatchRecords like any other catch (the notebook
		# and NPC facts read the same store).
		CatchRecords.record(FeatureStore.section("records"),
				str(fish["species_id"]), float(fish["length_cm"]))
		var eco_mul := 0.25
		if get_tree() != null and get_tree().root.has_node("Game"):
			eco_mul = float(get_tree().root.get_node("Game").tuning.get("ecology_idle_stock_mul", 0.25))
		if policy == "keep" and get_tree() != null and get_tree().root.has_node("Creel"):
			var cr := get_tree().root.get_node("Creel")
			if cr.add(fish):
				if get_tree().root.has_node("Ecology"):
					get_tree().root.get_node("Ecology").keep(area_id, str(fish["species_id"]), eco_mul)
			else:
				# Creel full: auto-release with a message and keep fishing —
				# never a stuck state (DESIGN "Creel": applies to idle).
				# Released idle fish count for the "Released fish" fact.
				CatchRecords.record_release(FeatureStore.section("records"),
						str(fish["species_id"]), float(fish["length_cm"]))
				if get_tree().root.has_node("Ecology"):
					get_tree().root.get_node("Ecology").release(area_id, str(fish["species_id"]), eco_mul)
				cr.last_message = "Creel full — released automatically."
		elif get_tree() != null and get_tree().root.has_node("Ecology"):
			# Release policy: the idle fish is released, so it counts too.
			CatchRecords.record_release(FeatureStore.section("records"),
					str(fish["species_id"]), float(fish["length_cm"]))
			get_tree().root.get_node("Ecology").release(area_id, str(fish["species_id"]), eco_mul)
	return produced
