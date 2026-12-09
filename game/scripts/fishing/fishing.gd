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
var aim_pos: Vector3 = Vector3.ZERO
var _last_synced_gear: String = ""
var _strokes: int = 0
var _false_casts: int = 0
var _stroke_timer: float = 0.0
var _stroke_errors: Array[float] = []
var _pending_forward: bool = false
var _last_cast_result: Dictionary = {}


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
	aim_pos = Vector3.ZERO
	cast_tracker.clear()
	bite.active = false
	fight.outcome = ""
	_cast_timer = 0.0
	_net_timer = 0.0
	_drift_bite_timer = -1.0
	_reset_rhythm()
	_last_cast_result = {}
	state_changed.emit(state)


func _reset_rhythm() -> void:
	_strokes = 0
	_false_casts = 0
	_stroke_timer = 0.0
	_stroke_errors.clear()
	_pending_forward = false


func _area_data(area_override: Dictionary = {}) -> Dictionary:
	if not area_override.is_empty():
		return area_override
	if get_tree() != null and get_tree().root.has_node("Game"):
		return get_tree().root.get_node("Game").current_area_data
	return {}


func get_reach() -> float:
	var t := _tuning()
	var rod_m := float(t.get("default_rod_length_m", 3.3))
	var line_m := float(t.get("default_line_length_m", 3.0))
	if get_tree() != null and get_tree().root.has_node("Game") and get_tree().root.has_node("Modifiers"):
		var g := get_tree().root.get_node("Game")
		var key := "%s|%s" % [g.active_loadout.rod_id, g.active_loadout.line_id]
		if key != _last_synced_gear:
			g.sync_loadout_modifiers()
			_last_synced_gear = key
		var mods := get_tree().root.get_node("Modifiers")
		rod_m = mods.get_stat("rod_length_m", 0.0)
		line_m = mods.get_stat("line_length_m", 0.0)
		if rod_m <= 0.0:
			rod_m = float(t.get("default_rod_length_m", 3.3))
		if line_m <= 0.0:
			line_m = float(t.get("default_line_length_m", 3.0))
	var rod_f := float(t.get("reach_rod_factor", 0.55))
	var line_f := float(t.get("reach_line_factor", 0.70))
	var arm_m := float(t.get("reach_arm_offset_m", 0.40))
	var scale_f := float(t.get("reach_world_scale", 0.85))
	var base_reach := (rod_m * rod_f + line_m * line_f + arm_m) * scale_f
	if get_tree() != null and get_tree().root.has_node("Modifiers"):
		return get_tree().root.get_node("Modifiers").get_stat("reach_m", base_reach)
	return base_reach


func get_aim_pos() -> Vector3:
	return aim_pos


func is_aiming() -> bool:
	return state == "AIMING"


func is_relaxed_cast() -> bool:
	if get_tree() != null and get_tree().root.has_node("Game"):
		return bool(get_tree().root.get_node("Game").assists.get("relaxed_cast", false))
	return false


func _effective_stroke_error() -> float:
	if _stroke_errors.is_empty():
		return 0.0
	if _stroke_errors.size() == 1:
		return _stroke_errors[0]
	var last_e: float = _stroke_errors[_stroke_errors.size() - 1]
	var sum_prev := 0.0
	for i in range(_stroke_errors.size() - 1):
		sum_prev += _stroke_errors[i]
	var avg_prev := sum_prev / float(_stroke_errors.size() - 1)
	return last_e * 0.6 + avg_prev * 0.4


func _grade_from_error(err_s: float, t: Dictionary) -> Dictionary:
	var perf_win := float(t.get("cast_perfect_window_s", 0.14))
	var good_win := float(t.get("cast_good_window_s", 0.26))
	var perf_scat := float(t.get("cast_perfect_scatter_m", 0.25))
	var good_scat := float(t.get("cast_good_scatter_m", 0.55))
	var sloppy_scat := float(t.get("cast_sloppy_scatter_m", 1.10))
	var tighten_mul := float(t.get("cast_false_cast_tighten_mul", 0.78))
	var grade := "sloppy"
	var scat := sloppy_scat
	var splash_w := float(t.get("cast_sloppy_splash_wariness", 0.25))
	if err_s <= perf_win:
		grade = "perfect"
		scat = perf_scat
		splash_w = float(t.get("cast_perfect_splash_wariness", 0.0))
	elif err_s <= good_win:
		grade = "good"
		scat = good_scat
		splash_w = float(t.get("cast_good_splash_wariness", 0.08))
	if _false_casts >= 2:
		scat *= tighten_mul
	return {"grade": grade, "scatter_m": scat, "splash_wariness": splash_w}


func get_cast_phase() -> Dictionary:
	var t := _tuning()
	var beat_s := maxf(0.1, float(t.get("cast_beat_seconds", 0.65)))
	var good_scat := float(t.get("cast_good_scatter_m", 0.55))
	var sloppy_scat := float(t.get("cast_sloppy_scatter_m", 1.10))
	if is_relaxed_cast():
		return {
			"relaxed": true,
			"strokes": 0,
			"false_casts": 0,
			"rod_pos": 0.0,
			"ghost_pos": 0.0,
			"ghost_active": false,
			"next_tap_due_s": 0.0,
			"grade": "good",
			"scatter_m": good_scat,
			"splash_wariness": float(t.get("cast_good_splash_wariness", 0.08)),
			"in_perfect": true,
		}
	if _strokes == 0:
		return {
			"relaxed": false,
			"strokes": 0,
			"false_casts": 0,
			"rod_pos": 0.0,
			"ghost_pos": 0.0,
			"ghost_active": false,
			"next_tap_due_s": 0.0,
			"grade": "ready",
			"scatter_m": sloppy_scat,
			"splash_wariness": 0.0,
			"in_perfect": false,
		}
	var rod_pos := 1.0 if (_strokes % 2 == 1) else 0.0
	var frac := clampf(_stroke_timer / beat_s, 0.0, 1.5)
	var ghost_pos := (1.0 - frac) if (_strokes % 2 == 1) else frac
	var live_err := absf(_stroke_timer - beat_s)
	var eff_err := live_err if _stroke_errors.is_empty() else (live_err * 0.6 + _effective_stroke_error() * 0.4)
	var g := _grade_from_error(eff_err, t)
	return {
		"relaxed": false,
		"strokes": _strokes,
		"false_casts": _false_casts,
		"rod_pos": rod_pos,
		"ghost_pos": clampf(ghost_pos, 0.0, 1.0),
		"ghost_active": _strokes > 0 and not _pending_forward,
		"next_tap_due_s": beat_s - _stroke_timer,
		"grade": str(g["grade"]),
		"scatter_m": float(g["scatter_m"]),
		"splash_wariness": float(g["splash_wariness"]),
		"in_perfect": str(g["grade"]) == "perfect",
	}


func get_last_cast_result() -> Dictionary:
	return _last_cast_result.duplicate()


func _lane_dist_to_point(lane: Dictionary, xz: Vector2) -> float:
	var pts: Array = lane.get("points", [])
	if pts.size() >= 2:
		var best := 9999.0
		for i in range(pts.size() - 1):
			var a_arr: Array = pts[i]
			var b_arr: Array = pts[i + 1]
			var a := Vector2(float(a_arr[0]), float(a_arr[1]))
			var b := Vector2(float(b_arr[0]), float(b_arr[1]))
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(xz, a, b)
			best = minf(best, xz.distance_to(closest))
		return best
	var p: Array = lane.get("pos", [0.0, 0.0, -2.5])
	return xz.distance_to(Vector2(float(p[0]), float(p[2])))


func lane_at(world_pos: Vector3, area_override: Dictionary = {}) -> String:
	var area := _area_data(area_override)
	var xz := Vector2(world_pos.x, world_pos.z)
	var best_id := ""
	var best_d := 9999.0
	for raw in area.get("lanes", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var lane := raw as Dictionary
		var half_w := float(lane.get("width", 1.1)) * 0.5
		var d := _lane_dist_to_point(lane, xz)
		if d <= half_w and d < best_d:
			best_d = d
			best_id = str(lane.get("id", ""))
	return best_id


func sample_current(world_pos: Vector3, area_override: Dictionary = {}) -> Vector2:
	var area := _area_data(area_override)
	var lid := lane_at(world_pos, area)
	if lid != "":
		for raw in area.get("lanes", []):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var lane := raw as Dictionary
			if str(lane.get("id", "")) == lid:
				var fdir_arr: Array = lane.get("flow_dir", [1.0, 0.0])
				var fdir := Vector2(float(fdir_arr[0]), float(fdir_arr[1]))
				if fdir.length_squared() < 0.0001:
					fdir = Vector2(1.0, 0.0)
				else:
					fdir = fdir.normalized()
				var spd := float(lane.get("current_speed", 1.0))
				for b_raw in area.get("boulders", []):
					if typeof(b_raw) != TYPE_DICTIONARY:
						continue
					var bd := b_raw as Dictionary
					var bp: Array = bd.get("pos", [0.0, 0.0, 0.0])
					var br := float(bd.get("radius", 0.4))
					var dx := world_pos.x - float(bp[0])
					var dz := absf(world_pos.z - float(bp[2]))
					if dx > 0.0 and dx < br * 2.2 and dz < br * 1.1:
						spd *= 0.35
						break
				return fdir * spd
	if str(area.get("water_shape", "")) == "pond":
		return Vector2(0.05, 0.0)
	return Vector2(0.35, 0.0)


func is_in_water(world_pos: Vector3, area_override: Dictionary = {}) -> bool:
	var area := _area_data(area_override)
	if str(area.get("water_shape", "")) == "pond":
		for raw in area.get("pond_lobes", []):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var lobe := raw as Dictionary
			var lp: Array = lobe.get("pos", [0.0, 0.0, -3.2])
			var rx := maxf(0.1, float(lobe.get("rx", 3.0)))
			var rz := maxf(0.1, float(lobe.get("rz", 2.0)))
			var nx := (world_pos.x - float(lp[0])) / rx
			var nz := (world_pos.z - float(lp[2])) / rz
			if nx * nx + nz * nz <= 1.0:
				return true
		return false
	var w: Dictionary = area.get("water", {})
	if w.is_empty():
		return false
	var wp: Array = w.get("pos", [0.0, -0.12, -3.5])
	var ws: Array = w.get("size", [18.0, 0.14, 6.0])
	var hx := float(ws[0]) * 0.5
	var hz := float(ws[2]) * 0.5
	return world_pos.x >= float(wp[0]) - hx and world_pos.x <= float(wp[0]) + hx and world_pos.z >= float(wp[2]) - hz and world_pos.z <= float(wp[2]) + hz


func _clamp_to_water_xz(xz: Vector2, area: Dictionary) -> Vector2:
	if str(area.get("water_shape", "")) == "pond":
		if is_in_water(Vector3(xz.x, -0.04, xz.y), area):
			return xz
		var best := xz
		var best_d := 99999.0
		for raw in area.get("pond_lobes", []):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var lobe := raw as Dictionary
			var lp: Array = lobe.get("pos", [0.0, 0.0, -3.2])
			var rx := maxf(0.1, float(lobe.get("rx", 3.0))) * 0.96
			var rz := maxf(0.1, float(lobe.get("rz", 2.0))) * 0.96
			var c := Vector2(float(lp[0]), float(lp[2]))
			var rel := Vector2((xz.x - c.x) / rx, (xz.y - c.y) / rz)
			var rl := rel.length()
			var cand := xz
			if rl > 1.0:
				rel /= rl
				cand = Vector2(c.x + rel.x * rx, c.y + rel.y * rz)
			var d := xz.distance_to(cand)
			if d < best_d:
				best_d = d
				best = cand
		return best
	var w: Dictionary = area.get("water", {})
	if w.is_empty():
		return xz
	var wp: Array = w.get("pos", [0.0, -0.12, -3.5])
	var ws: Array = w.get("size", [18.0, 0.14, 6.0])
	var margin := 0.15
	var min_x := float(wp[0]) - float(ws[0]) * 0.5 + margin
	var max_x := float(wp[0]) + float(ws[0]) * 0.5 - margin
	var min_z := float(wp[2]) - float(ws[2]) * 0.5 + margin
	var max_z := float(wp[2]) + float(ws[2]) * 0.5 - margin
	return Vector2(clampf(xz.x, min_x, max_x), clampf(xz.y, min_z, max_z))


func clamp_aim_point(angler_pos: Vector3, desired_pos: Vector3, reach_m: float, area_override: Dictionary = {}) -> Vector3:
	var area := _area_data(area_override)
	var origin := Vector2(angler_pos.x, angler_pos.z)
	var target := Vector2(desired_pos.x, desired_pos.z)
	var diff := target - origin
	if diff.length() > reach_m and diff.length() > 0.0001:
		target = origin + diff.normalized() * reach_m
	target = _clamp_to_water_xz(target, area)
	diff = target - origin
	if diff.length() > reach_m and diff.length() > 0.0001:
		target = origin + diff.normalized() * reach_m
		target = _clamp_to_water_xz(target, area)
	return Vector3(target.x, -0.04, target.y)


func start_aim(angler_pos: Vector3) -> void:
	if state != "IDLE":
		return
	var r := get_reach()
	_reset_rhythm()
	aim_pos = clamp_aim_point(angler_pos, angler_pos + Vector3(0.0, 0.0, -r * 0.65), r)
	active_lane_id = lane_at(aim_pos)
	_set_state("AIMING")


func update_aim(angler_pos: Vector3, desired_pos: Vector3) -> void:
	if state != "AIMING":
		return
	aim_pos = clamp_aim_point(angler_pos, desired_pos, get_reach())
	active_lane_id = lane_at(aim_pos)


func cancel_aim() -> void:
	if state == "AIMING" or state == "DRIFTING":
		active_lane_id = ""
		_drift_bite_timer = -1.0
		_reset_rhythm()
		_set_state("IDLE")


func _deliver_cast(angler_pos: Vector3, grade: String, scatter_m: float, splash_w: float) -> Dictionary:
	var t := _tuning()
	var r_off := scatter_m * sqrt(_rng.randf())
	var ang := _rng.randf() * TAU
	var raw_land := aim_pos + Vector3(cos(ang) * r_off, 0.0, sin(ang) * r_off)
	var land_pos := clamp_aim_point(angler_pos, raw_land, get_reach())
	var land_lane := lane_at(land_pos)
	var rec_s := float(t.get("cast_wariness_recovery_seconds", 11.0))
	if land_lane != "" and splash_w > 0.0:
		cast_tracker.add_wariness(land_lane, splash_w, _clock_s, rec_s)
	_last_cast_result = {
		"delivered": true,
		"grade": grade,
		"scatter_m": scatter_m,
		"splash_wariness": splash_w,
		"false_casts": _false_casts,
		"strokes": _strokes,
		"aim_pos": aim_pos,
		"land_pos": land_pos,
		"lane_id": land_lane,
	}
	_reset_rhythm()
	cast_to(land_pos)
	return _last_cast_result.duplicate()


func tap_cast_stroke(angler_pos: Vector3, hold_to_continue: bool = false) -> Dictionary:
	if state != "AIMING":
		return {}
	if is_relaxed_cast():
		return release_aim(angler_pos)
	var t := _tuning()
	var beat_s := maxf(0.1, float(t.get("cast_beat_seconds", 0.65)))
	if _strokes == 0:
		_strokes = 1
		_false_casts = 1
		_stroke_timer = 0.0
		_stroke_errors.clear()
		return {"delivered": false, "strokes": 1, "side": "back", "false_casts": 1}
	var err_s := absf(_stroke_timer - beat_s)
	_stroke_errors.append(err_s)
	_strokes += 1
	_stroke_timer = 0.0
	if _strokes % 2 == 1:
		_false_casts += 1
		var safe_fc := int(t.get("cast_safe_false_casts", 2))
		if _false_casts > safe_fc and active_lane_id != "":
			var fc_w := float(t.get("cast_false_cast_wariness", 0.15))
			var rec_s := float(t.get("cast_wariness_recovery_seconds", 11.0))
			cast_tracker.add_wariness(active_lane_id, fc_w, _clock_s, rec_s)
		return {"delivered": false, "strokes": _strokes, "side": "back", "false_casts": _false_casts}
	if hold_to_continue:
		return {"delivered": false, "strokes": _strokes, "side": "forward", "false_casts": _false_casts}
	var g := _grade_from_error(_effective_stroke_error(), t)
	return _deliver_cast(angler_pos, str(g["grade"]), float(g["scatter_m"]), float(g["splash_wariness"]))


func begin_forward_stroke() -> void:
	if state != "AIMING" or _strokes % 2 != 1:
		return
	var t := _tuning()
	var beat_s := maxf(0.1, float(t.get("cast_beat_seconds", 0.65)))
	_stroke_errors.append(absf(_stroke_timer - beat_s))
	_strokes += 1
	_stroke_timer = 0.0
	_pending_forward = true


func deliver_forward_stroke(angler_pos: Vector3) -> Dictionary:
	if state != "AIMING" or not _pending_forward:
		return {}
	_pending_forward = false
	var g := _grade_from_error(_effective_stroke_error(), _tuning())
	return _deliver_cast(angler_pos, str(g["grade"]), float(g["scatter_m"]), float(g["splash_wariness"]))


func continue_after_forward_stroke() -> void:
	if state != "AIMING" or not _pending_forward:
		return
	_pending_forward = false


func release_aim(angler_pos: Vector3) -> Dictionary:
	if state != "AIMING":
		return {}
	var t := _tuning()
	return _deliver_cast(
		angler_pos,
		"good",
		float(t.get("cast_good_scatter_m", 0.55)),
		float(t.get("cast_good_splash_wariness", 0.08))
	)


func cast_to(target_pos: Vector3) -> void:
	var lane_id := lane_at(target_pos)
	active_lane_id = lane_id
	last_escape_message = ""
	if lane_id != "":
		var lane := _find_lane(lane_id)
		drift.start_at(target_pos, lane)
		_schedule_natural_bite()
	else:
		var spd := maxf(0.1, sample_current(target_pos).length())
		drift.start_at(target_pos, {"id": "", "current_speed": spd})
		_drift_bite_timer = -1.0
	_cast_timer = 0.35
	_set_state("CASTING")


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
	active_lane_id = lane_id
	last_escape_message = ""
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
	if state == "AIMING":
		if not is_relaxed_cast() and _strokes > 0 and not _pending_forward:
			var t := _tuning()
			var beat_s := maxf(0.1, float(t.get("cast_beat_seconds", 0.65)))
			var timeout_mul := float(t.get("cast_rhythm_timeout_mul", 2.0))
			_stroke_timer += dt
			if _stroke_timer > beat_s * timeout_mul:
				_reset_rhythm()
	elif state == "CASTING":
		_cast_timer -= dt
		if _cast_timer <= 0.0:
			_set_state("DRIFTING")
	elif state == "DRIFTING":
		var drag_max := float(_tuning().get("drag_speed_ratio_max", 1.4))
		drift.step(dt, drag_max)
		if natural_bites_enabled and not drift.drag_refused and active_lane_id != "" and _drift_bite_timer > 0.0:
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
