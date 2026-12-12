extends Node

var _pops: Dictionary = {}
var _caps: Dictionary = {}


func _ensure_area(area_id: String) -> void:
	area_id = DataLoader.ecology_id(area_id)
	if _caps.has(area_id):
		return
	var area := DataLoader.load_area(area_id)
	var caps: Dictionary = area.get("species_caps", {"fish_iwana_t1": 30.0, "fish_yamame_t2": 20.0})
	_caps[area_id] = caps.duplicate(true)
	_pops[area_id] = caps.duplicate(true)


func reset() -> void:
	_pops.clear()
	_caps.clear()


func capacity(area_id: String, species_id: String) -> float:
	area_id = DataLoader.ecology_id(area_id)
	_ensure_area(area_id)
	return float((_caps[area_id] as Dictionary).get(species_id, 20.0))


func floor_value(area_id: String, species_id: String) -> float:
	area_id = DataLoader.ecology_id(area_id)
	var cap := capacity(area_id, species_id)
	var ratio := 0.05
	var min_fl := 2.0
	if get_tree() != null and get_tree().root.has_node("Game"):
		var t: Dictionary = get_tree().root.get_node("Game").tuning
		ratio = float(t.get("ecology_floor_ratio", 0.05))
		min_fl = float(t.get("ecology_floor_min", 2.0))
	return maxf(min_fl, ratio * cap)


func population(area_id: String, species_id: String) -> float:
	area_id = DataLoader.ecology_id(area_id)
	_ensure_area(area_id)
	return float((_pops[area_id] as Dictionary).get(species_id, capacity(area_id, species_id)))


func bite_multiplier(area_id: String, species_id: String) -> float:
	area_id = DataLoader.ecology_id(area_id)
	var cap := maxf(1.0, capacity(area_id, species_id))
	var pop := population(area_id, species_id)
	var min_mul := 0.15
	if get_tree() != null and get_tree().root.has_node("Game"):
		min_mul = float(get_tree().root.get_node("Game").tuning.get("ecology_bite_mul_min", 0.15))
	return clampf(pop / cap, min_mul, 1.0)


func area_bite_multiplier(area_id: String) -> float:
	area_id = DataLoader.ecology_id(area_id)
	_ensure_area(area_id)
	var caps: Dictionary = _caps[area_id]
	if caps.is_empty():
		return 1.0
	var total := 0.0
	for sp_id in caps.keys():
		total += bite_multiplier(area_id, str(sp_id))
	return total / float(caps.size())


func release(area_id: String, species_id: String) -> void:
	area_id = DataLoader.ecology_id(area_id)
	_ensure_area(area_id)
	var cap := capacity(area_id, species_id)
	var pop := population(area_id, species_id)
	(_pops[area_id] as Dictionary)[species_id] = minf(cap, pop + 1.0)


func keep(area_id: String, species_id: String) -> void:
	area_id = DataLoader.ecology_id(area_id)
	_ensure_area(area_id)
	var fl := floor_value(area_id, species_id)
	var pop := population(area_id, species_id)
	(_pops[area_id] as Dictionary)[species_id] = maxf(fl, pop - 1.0)


func new_season(area_id: String) -> void:
	area_id = DataLoader.ecology_id(area_id)
	_ensure_area(area_id)
	var r := 0.35
	if get_tree() != null and get_tree().root.has_node("Game"):
		r = float(get_tree().root.get_node("Game").tuning.get("ecology_spawn_rate", 0.35))
	var area_pops: Dictionary = _pops[area_id]
	for sp_id in area_pops.keys():
		var cap := maxf(1.0, capacity(area_id, str(sp_id)))
		var pop := float(area_pops[sp_id])
		area_pops[sp_id] = minf(cap, pop + r * pop * (1.0 - pop / cap))
