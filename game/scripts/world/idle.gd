extends Node

var active: bool = false
var policy: String = "release"
var area_id: String = "stream2"
var lane_id: String = "deep_pool"

var _accum_s: float = 0.0
var _species_list: Array[Dictionary] = []
var _species_by_id: Dictionary = {}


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


func tick(dt: float) -> Array[Dictionary]:
	var produced: Array[Dictionary] = []
	if not active or dt <= 0.0 or _species_list.is_empty():
		return produced
	var interval_s := 60.0 / maxf(0.01, effective_rate_per_min())
	_accum_s += dt
	var idx := 0
	while _accum_s >= interval_s and active:
		_accum_s -= interval_s
		var sp: Dictionary = _species_list[idx % _species_list.size()]
		idx += 1
		var max_cm := float(sp.get("max_cm", 30.0))
		var cap_cm := snappedf(max_cm * effective_size_cap(), 0.1)
		var fish := {
			"species_id": str(sp.get("id", "fish_iwana_t1")),
			"name": str(sp.get("name", "Iwana Char")),
			"tier": int(sp.get("tier", 1)),
			"length_cm": cap_cm,
			"trophy": false,
			"fly_id": "fly_kebari_t1",
			"lane_id": lane_id,
		}
		produced.append(fish)
		var eco_mul := 0.25
		if get_tree() != null and get_tree().root.has_node("Game"):
			eco_mul = float(get_tree().root.get_node("Game").tuning.get("ecology_idle_stock_mul", 0.25))
		if policy == "keep" and get_tree() != null and get_tree().root.has_node("Creel"):
			var cr := get_tree().root.get_node("Creel")
			if not cr.add(fish):
				stop()
				break
			if get_tree().root.has_node("Ecology"):
				get_tree().root.get_node("Ecology").keep(area_id, str(fish["species_id"]), eco_mul)
			if cr.is_full():
				stop()
				break
		elif get_tree() != null and get_tree().root.has_node("Ecology"):
			get_tree().root.get_node("Ecology").release(area_id, str(fish["species_id"]), eco_mul)
	return produced
