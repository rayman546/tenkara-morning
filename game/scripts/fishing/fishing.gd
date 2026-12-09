extends Node

signal rise(fish_id: String, lane_id: String)
signal hooked(fish_id: String)
signal landed(fish: Dictionary)
signal escaped(reason: String)
signal state_changed(new_state: String)

var state: String = "IDLE"
var active_lane_id: String = ""
var current_fish_id: String = ""
var current_catch: Dictionary = {}
var last_escape_message: String = ""

var cast_tracker: FishingCast = FishingCast.new()
var drift: FishingDrift = FishingDrift.new()
var bite: FishingBite = FishingBite.new()
var fight: FishingFight = FishingFight.new()

var _clock_s: float = 0.0
var _cast_timer: float = 0.0
var _net_timer: float = 0.0
var _species_by_id: Dictionary = {}
var natural_bites_enabled: bool = true
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _drift_bite_timer: float = 0.0


func set_seed(seed_val: int) -> void:
	_rng.seed = seed_val


func _ready() -> void:
	_load_species()


func _load_species() -> void:
	_species_by_id.clear()
	var d := DataLoader.load_dict("res://data/species.json", ["species"])
	for raw in d.get("species", []):
		if typeof(raw) == TYPE_DICTIONARY:
			var sp := raw as Dictionary
			_species_by_id[str(sp.get("id", ""))] = sp


func _set_state(new_state: String) -> void:
	if state != new_state:
		state = new_state
		state_changed.emit(state)


func _tuning() -> Dictionary:
	if get_tree() != null and get_tree().root.has_node("Game"):
		return get_tree().root.get_node("Game").tuning
	return DataLoader.load_tuning()


func reset() -> void:
	state = "IDLE"
	active_lane_id = ""
	current_fish_id = ""
	current_catch = {}
	cast_tracker.clear()
	bite.active = false
	fight.outcome = ""
	_cast_timer = 0.0
	_net_timer = 0.0
	state_changed.emit(state)


func _find_lane(lane_id: String) -> Dictionary:
	if get_tree() != null and get_tree().root.has_node("Game"):
		var area: Dictionary = get_tree().root.get_node("Game").current_area_data
		for raw in area.get("lanes", []):
			if typeof(raw) == TYPE_DICTIONARY:
				var l := raw as Dictionary
				if str(l.get("id", "")) == lane_id:
					return l
	return {"id": lane_id, "pos": [0.0, 0.0, -2.5], "current_speed": 1.0}


func cast(lane_id: String, power: float = 0.7) -> void:
	var t := _tuning()
	active_lane_id = lane_id
	last_escape_message = ""
	cast_tracker.record_cast(
		lane_id,
		_clock_s,
		int(t.get("spook_cast_threshold", 3)),
		float(t.get("spook_window_seconds", 60.0)),
		float(t.get("spook_duration_seconds", 120.0))
	)
	var lane := _find_lane(lane_id)
	drift.start(lane)
	drift.fly_pos.x += (power - 0.5) * 0.4
	_cast_timer = 0.35
	_schedule_natural_bite()
	_set_state("CASTING")


func _is_active_fly_matched(area_id: String) -> bool:
	if get_tree() == null or not get_tree().root.has_node("Hatch") or not get_tree().root.has_node("Clock") or not get_tree().root.has_node("Game"):
		return false
	var h := get_tree().root.get_node("Hatch")
	var clk := get_tree().root.get_node("Clock")
	var fly_id: String = get_tree().root.get_node("Game").active_loadout.fly_or_bait_id
	var active_insects: Array = h.active(area_id, clk.season_id, clk.hour)
	for ins in active_insects:
		if h.fly_matches(fly_id, str(ins)):
			return true
	return false


func _schedule_natural_bite() -> void:
	var area_id := "stream"
	if get_tree() != null and get_tree().root.has_node("Game"):
		var aid: String = get_tree().root.get_node("Game").current_area_id
		if aid != "":
			area_id = aid
	var t := _tuning()
	var rate: float = maxf(0.2, float(t.get("active_bite_rate_per_min", 1.5)))
	var base_wait: float = (60.0 / rate) * 0.12 # ~4.8 s base wait in live play
	var spook_mul: float = cast_tracker.spook_multiplier(active_lane_id, _clock_s)
	var match_mul: float = 0.7 if _is_active_fly_matched(area_id) else 1.0
	var eco_mul := 1.0
	if get_tree() != null and get_tree().root.has_node("Ecology"):
		var eco := get_tree().root.get_node("Ecology")
		eco_mul = eco.bite_multiplier(area_id, "fish_iwana_t1")
	_drift_bite_timer = (base_wait * match_mul / maxf(0.15, spook_mul * eco_mul)) * _rng.randf_range(0.65, 1.35)


func _pick_natural_species(area_id: String) -> String:
	var area: Dictionary = {}
	if get_tree() != null and get_tree().root.has_node("Game"):
		area = get_tree().root.get_node("Game").current_area_data
	if area.is_empty():
		area = DataLoader.load_area(area_id)
	var caps: Dictionary = area.get("species_caps", {})
	if caps.is_empty():
		return "fish_iwana_t1"
	var candidates: Array[String] = []
	var weights: Array[float] = []
	var total_w := 0.0
	for k in caps.keys():
		var sp_id := str(k)
		var sp: Dictionary = _species_by_id.get(sp_id, {})
		if bool(sp.get("trophy", false)):
			var trophy_ok := false
			if get_tree() != null and get_tree().root.has_node("Game") and get_tree().root.has_node("Clock"):
				var clk := get_tree().root.get_node("Clock")
				trophy_ok = get_tree().root.get_node("Game").is_trophy_active(area_id, clk.season_id, clk.hour)
			if not trophy_ok:
				continue
		var w := 1.0
		if get_tree() != null and get_tree().root.has_node("Ecology"):
			w = maxf(0.5, get_tree().root.get_node("Ecology").population(area_id, sp_id))
		candidates.append(sp_id)
		weights.append(w)
		total_w += w
	if candidates.is_empty():
		return "fish_iwana_t1"
	var roll := _rng.randf_range(0.0, total_w)
	var acc := 0.0
	for i in range(candidates.size()):
		acc += weights[i]
		if roll <= acc:
			return candidates[i]
	return candidates[0]


func trigger_rise(fish_id: String, matched_fly: bool = false) -> void:
	if drift.drag_refused:
		return
	var t := _tuning()
	var base_win: float = float(t.get("strike_window_seconds", 0.6))
	var mul: float = float(t.get("matched_fly_window_mul", 1.5)) if matched_fly else 1.0
	var win: float = base_win * mul
	if get_tree() != null and get_tree().root.has_node("Modifiers"):
		win = get_tree().root.get_node("Modifiers").get_stat("bite_window", win)
	current_fish_id = fish_id
	bite.start_rise(fish_id, active_lane_id, win)
	_set_state("RISING")
	rise.emit(fish_id, active_lane_id)


func _gear_max_tier() -> int:
	var max_tier := 2
	if get_tree() != null and get_tree().root.has_node("Game") and get_tree().root.has_node("Registry"):
		var g := get_tree().root.get_node("Game")
		var r := get_tree().root.get_node("Registry")
		var rod: Dictionary = r.get_item(g.active_loadout.rod_id)
		var tippet: Dictionary = r.get_item(g.active_loadout.tippet_id)
		var rod_cap := int(rod.get("max_fish_tier", rod.get("tier", 1)))
		var tip_cap := int(tippet.get("strength_tier", tippet.get("tier", 1)))
		max_tier = mini(rod_cap, tip_cap)
	return max_tier


func strike() -> bool:
	if state != "RISING":
		return false
	if bite.try_strike():
		var sp: Dictionary = _species_by_id.get(current_fish_id, {"id": current_fish_id, "tier": 1})
		var fish_tier := int(sp.get("tier", 1))
		var t := _tuning()
		var snap_s := float(t.get("snap_sustain_seconds", 0.4))
		fight.start(current_fish_id, fish_tier, _gear_max_tier(), 14.0, snap_s)
		_set_state("FIGHTING")
		hooked.emit(current_fish_id)
		return true
	_set_state("IDLE")
	escaped.emit("late")
	return false


func _tippet_display_name() -> String:
	if get_tree() != null and get_tree().root.has_node("Game") and get_tree().root.has_node("Registry"):
		var tid: String = get_tree().root.get_node("Game").active_loadout.tippet_id
		var item: Dictionary = get_tree().root.get_node("Registry").get_item(tid)
		return str(item.get("name", "tippet"))
	return "tippet"


func step_fight(dt: float, rod_tip_up: float) -> void:
	if state != "FIGHTING":
		return
	fight.step(dt, rod_tip_up)
	if fight.outcome == "snapped":
		if fight.fish_tier > fight.gear_max_tier:
			last_escape_message = "Your %s is too light for a fish this size! Upgrade your rod and tippet at the trading post." % _tippet_display_name()
		else:
			last_escape_message = "Line snapped! Ease off when tension hits the red zone."
		_set_state("IDLE")
		escaped.emit("snapped")
	elif fight.outcome == "landed":
		_net_timer = 0.6
		_set_state("NETTING")


func complete_net() -> void:
	var sp: Dictionary = _species_by_id.get(current_fish_id, {"id": current_fish_id, "name": current_fish_id, "tier": 1, "min_cm": 15.0, "max_cm": 30.0})
	var fly_id := "fly_kebari_t1"
	if get_tree() != null and get_tree().root.has_node("Game"):
		fly_id = get_tree().root.get_node("Game").active_loadout.fly_or_bait_id
	current_catch = FishingNet.build_catch(sp, fly_id, active_lane_id, 0.55)
	_set_state("CAUGHT")
	landed.emit(current_catch)
	if str(current_catch.get("species_id", "")) == "fish_koi_trophy_t4" and get_tree() != null and get_tree().root.has_node("Game"):
		get_tree().root.get_node("Game").show_end_screen(current_catch)


func resolve_catch(keep: bool) -> void:
	if not current_catch.is_empty():
		var area := "stream"
		if get_tree() != null and get_tree().root.has_node("Game"):
			var aid: String = get_tree().root.get_node("Game").current_area_id
			if aid != "":
				area = aid
		var sp_id := str(current_catch.get("species_id", "fish_iwana_t1"))
		if get_tree() != null and get_tree().root.has_node("Journal"):
			get_tree().root.get_node("Journal").record(current_catch, area)
		if keep and get_tree() != null and get_tree().root.has_node("Creel"):
			var cr := get_tree().root.get_node("Creel")
			if cr.add(current_catch):
				if get_tree().root.has_node("Ecology"):
					get_tree().root.get_node("Ecology").keep(area, sp_id)
			else:
				cr.last_message = "Creel full — released automatically."
				if get_tree().root.has_node("Ecology"):
					get_tree().root.get_node("Ecology").release(area, sp_id)
		else:
			if get_tree() != null and get_tree().root.has_node("Ecology"):
				get_tree().root.get_node("Ecology").release(area, sp_id)
			if get_tree() != null and get_tree().root.has_node("Economy") and get_tree().root.has_node("Game"):
				var bounty: int = get_tree().root.get_node("Economy").release_bounty(current_catch)
				get_tree().root.get_node("Game").money += bounty
	current_catch = {}
	_set_state("IDLE")


func advance_time(dt: float, rod_tip_up: float = 0.5) -> void:
	if dt <= 0.0:
		return
	_clock_s += dt
	if state == "CASTING":
		_cast_timer -= dt
		if _cast_timer <= 0.0:
			_set_state("DRIFTING")
	elif state == "DRIFTING":
		var drag_max := float(_tuning().get("drag_speed_ratio_max", 1.4))
		drift.step(dt, drag_max)
		if natural_bites_enabled and not drift.drag_refused:
			_drift_bite_timer -= dt
			if _drift_bite_timer <= 0.0:
				var area_id := "stream"
				if get_tree() != null and get_tree().root.has_node("Game"):
					var aid: String = get_tree().root.get_node("Game").current_area_id
					if aid != "":
						area_id = aid
				var sp_id := _pick_natural_species(area_id)
				trigger_rise(sp_id, _is_active_fly_matched(area_id))
	elif state == "RISING":
		if bite.step(dt):
			_set_state("IDLE")
			escaped.emit("late")
	elif state == "FIGHTING":
		step_fight(dt, rod_tip_up)
	elif state == "NETTING":
		_net_timer -= dt
		if _net_timer <= 0.0:
			complete_net()


func _process(delta: float) -> void:
	var tip := 1.0 if Input.is_action_pressed("cast") else 0.35
	advance_time(delta, tip)


func get_tension() -> float:
	return fight.tension


func get_stamina() -> float:
	return fight.stamina


func get_state() -> String:
	return state
