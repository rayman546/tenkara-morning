extends Node

# Catch records (skeleton): every landed fish is recorded into the save's
# feature store (no autoloads, no class_name — preload only).
const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const CatchRecords := preload("res://game/scripts/features/catch_records.gd")
const BiteStyles := preload("res://game/scripts/features/bite_styles.gd")
const FalseTakes := preload("res://game/scripts/features/false_takes.gd")
const Spooking := preload("res://game/scripts/features/spooking.gd")

signal rise(fish_id: String, lane_id: String)
signal hooked(fish_id: String)
signal landed(fish: Dictionary)
signal escaped(reason: String)
signal state_changed(new_state: String)
signal surge_started(fish_id: String)
signal sasoi_pulsed(count_in_window: int, spooking: bool)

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
var _swinging: bool = false
var _swing_elapsed: float = 0.0
var rod_angle_input: float = 0.0
var _hook_origin: Vector3 = Vector3.ZERO
var _last_cast_result: Dictionary = {}
var _sasoi_times: Array[float] = []
var _false_take: bool = false
var _auto_strike_timer: float = -1.0
var _spook_notice_lane: String = ""
var _spook_notice_text: String = ""
var _spook_clock_seen_s: float = 0.0
var _spook_max_falloff_m: float = -1.0
var _spook_lanes_key: String = "__unset__"
var _spook_lanes_cache: Array = []
var _shadow_dir_cache: Vector2 = Vector2.ZERO
var _shadow_dir_key: String = ""
var _geo: AreaGeo
var _geo_key := ""
# Fish shadows (docs/design/2026-12-22-two-view-camera-fish-shadows.md): active only where the
# area data has fish_shadows: true; null elsewhere (behaviour unchanged).
var shadows: FishShadows = null
var _shadow_area_id := ""
var _shadow_rise_id := -1
var _rolled_length_cm := -1.0
var rod_tip_height: float = 0.70
var fight_log_path: String = "user://fight_log.jsonl"
var fight_log_force: bool = false


func set_seed(seed_val: int) -> void:
	_rng.seed = seed_val


## Spooking (R7): per-save wariness store — FeatureStore section "spook",
## serialized by Game.serialize_state() under "features" and restored with it.
## Entries keep a _clock_s-based updated_s; a save from a longer session would
## otherwise sit in the future of a fresh clock and freeze (dt clamped at 0),
## so future timestamps are clamped to now: a loaded spook recovers from the
## load instead of staying stuck until the session clock catches up.
func spook_state() -> Dictionary:
	_note_spook_clock()
	return FeatureStore.section("spook")


## Clock watch: sanitize when the clock jumps backwards (a same-process load)
## AND whenever a spook timestamp lies in the future of the session clock — a
## genuinely fresh process starts both clocks at 0 and never sees the
## backwards jump, so a restored future timestamp is caught by the scan
## instead (the spook store holds at most a handful of lanes).
func _note_spook_clock() -> void:
	if _clock_s < _spook_clock_seen_s or _spook_clock_is_ahead():
		_sanitize_spook_clock()
	_spook_clock_seen_s = _clock_s


## True when any spook entry's updated_s lies in the future of the session
## clock: the signature of a save restored into a process whose clock only
## just started (a backwards-jump check alone misses that load).
func _spook_clock_is_ahead() -> bool:
	var lanes_v: Variant = (FeatureStore.section("spook") as Dictionary).get("spook", null)
	if typeof(lanes_v) != TYPE_DICTIONARY:
		return false
	var lanes := lanes_v as Dictionary
	for k in lanes.keys():
		if float((lanes[k] as Dictionary).get("updated_s", 0.0)) > _clock_s:
			return true
	return false


## The one sanitize pass: clamp spook timestamps that lie in the future of the
## session clock, so a loaded spook recovers ~11 s from the load instead of
## staying frozen until the clock catches up.
func _sanitize_spook_clock() -> void:
	var state := FeatureStore.section("spook")
	var lanes_v: Variant = state.get("spook", null)
	if typeof(lanes_v) != TYPE_DICTIONARY:
		return
	var lanes := lanes_v as Dictionary
	for k in lanes.keys():
		var e: Dictionary = lanes[k]
		if float(e.get("updated_s", 0.0)) > _clock_s:
			e["updated_s"] = _clock_s


## Combined lane spook factor for bite scheduling: cast-tracker wariness (splash,
## sasoi spam, hook slip) times the R7 run/wade wariness from data/spook.json.
func _lane_bite_spook_mul(lane_id: String) -> float:
	return cast_tracker.spook_multiplier(lane_id, _clock_s) * Spooking.multiplier(spook_state(), lane_id, _clock_s)


## Running or wading near a lane spooks it (sources and falloffs in
## data/spook.json, ~11 s recovery). The reason for the relevant lane (the
## fished one when spooked, otherwise the most recent spooked lane) rides
## last_escape_message, which the HUD notice panel shows while IDLE and the
## area subtitle layer shows during CASTING/DRIFTING (the NoticePanel itself is
## IDLE-only). A FRESH spook on the fished lane also stretches any pending bite
## timer so the penalty applies to the wait already running; stretching only on
## a fresh spook keeps the timer from compounding every physics frame while the
## wariness is replenished and clamped to 1.0.
func spook_from_motion(angler_pos: Vector3, running: bool, wading: bool) -> void:
	var source := ""
	if wading:
		source = "wade"
	elif running:
		source = "run"
	if source == "":
		return
	var xz := Vector2(angler_pos.x, angler_pos.z)
	var lanes_store := spook_state()
	var max_fall := _spook_max_falloff()
	var stretch_lid := ""
	if _can_stretch_pending_wait():
		stretch_lid = active_lane_id
	var last_lid := ""
	var last_why := ""
	var active_why := ""
	for raw in _spook_lanes():
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var lane := raw as Dictionary
		var lid := str(lane.get("id", ""))
		if lid == "":
			continue
		var d := _lane_dist_to_point(lane, xz)
		# Out of every source's falloff: nothing can land, skip all Spooking work.
		if d > max_fall:
			continue
		# Fresh spook: the lane carried no R7 wariness right before this motion.
		var was_calm := Spooking.reason(lanes_store, lid, _clock_s) == ""
		# The pre-spook multiplier must be read BEFORE apply; only the fished
		# lane can stretch a wait, so only it pays for the extra read.
		var pre_mul := 0.0
		if was_calm and lid == stretch_lid:
			pre_mul = _lane_bite_spook_mul(lid)
		Spooking.apply(lanes_store, lid, source, d, _clock_s)
		var why := Spooking.reason(lanes_store, lid, _clock_s)
		if why == "":
			continue
		if lid == active_lane_id:
			active_why = why
		last_lid = lid
		last_why = why
		if was_calm and lid == stretch_lid and pre_mul > 0.0:
			var after_mul := _lane_bite_spook_mul(lid)
			if after_mul < pre_mul:
				_drift_bite_timer = maxf(0.05, _drift_bite_timer * pre_mul / after_mul)
	_adopt_spook_notice(active_why, last_lid, last_why)


## Shadow spook (R7): the angler's own shadow falling on a lane spooks it like
## run/wade — same falloff, recovery and HUD reason — but only while the sun is
## out: the day window and blocked weathers live in data/spook.json's shadow
## source, and the lane must sit in the shadow direction (sun behind the
## angler). Once per fresh spook: the bite-timer stretch rides the same
## fresh-spook gate as spook_from_motion, so standing frames never compound it.
func spook_shadow(angler_pos: Vector3) -> void:
	if not _shadow_spook_allowed():
		return
	var dir := _shadow_dir_xz()
	if dir.length_squared() < 0.0001:
		return
	var xz := Vector2(angler_pos.x, angler_pos.z)
	var lanes_store := spook_state()
	var src: Dictionary = (Spooking._load_config() as Dictionary).get("sources", {}).get("shadow", {})
	var falloff := maxf(0.001, float(src.get("falloff_m", 1.0)))
	var stretch_lid := ""
	if _can_stretch_pending_wait():
		stretch_lid = active_lane_id
	var last_lid := ""
	var last_why := ""
	var active_why := ""
	for raw in _spook_lanes():
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var lane := raw as Dictionary
		var lid := str(lane.get("id", ""))
		if lid == "":
			continue
		var d := xz.distance_to(_lane_closest_point(lane, xz))
		if d > falloff:
			continue
		# Half-plane dots would spook lateral lanes the shadow ray misses; ask
		# whether the lane's line actually lies on the bounded ray.
		if not _lane_on_shadow_ray(lane, xz, dir, falloff):
			continue
		# Fresh spook: the lane carried no R7 wariness right before this check.
		var was_calm := Spooking.reason(lanes_store, lid, _clock_s) == ""
		var pre_mul := 0.0
		if was_calm and lid == stretch_lid:
			pre_mul = _lane_bite_spook_mul(lid)
		Spooking.apply(lanes_store, lid, "shadow", d, _clock_s)
		var why := Spooking.reason(lanes_store, lid, _clock_s)
		if why == "":
			continue
		if lid == active_lane_id:
			active_why = why
		last_lid = lid
		last_why = why
		if was_calm and lid == stretch_lid and pre_mul > 0.0:
			var after_mul := _lane_bite_spook_mul(lid)
			if after_mul < pre_mul:
				_drift_bite_timer = maxf(0.05, _drift_bite_timer * pre_mul / after_mul)
	_adopt_spook_notice(active_why, last_lid, last_why)


## Day window + weather gate for a shadow: keys live in data/spook.json's
## shadow source. Night and overcast/rain/fog/snow cast nothing.
func _shadow_spook_allowed() -> bool:
	var src: Dictionary = (Spooking._load_config() as Dictionary).get("sources", {}).get("shadow", {})
	if src.is_empty():
		return false
	var w_id := ""
	if get_tree() != null and get_tree().root.has_node("Weather"):
		w_id = str(get_tree().root.get_node("Weather").current_id())
	if w_id == "":
		return false
	for b_raw in (src.get("blocked_weather", []) as Array):
		if w_id == str(b_raw):
			return false
	var h := -1.0
	if get_tree() != null and get_tree().root.has_node("Clock"):
		h = float(get_tree().root.get_node("Clock").hour)
	if h < 0.0:
		return false
	return h >= float(src.get("day_start_h", 5.0)) and h < float(src.get("day_end_h", 19.5))


## Horizontal shadow direction (away from the sun) for the CURRENT hour: the
## rendered sun moves with data/daylight.json sun_path (SceneLook.sun_rotation_at),
## so the static look anchor alone would spook the wrong lanes. Cached per area
## id AND hour bucket (the sun drifts slowly, so a 15-minute bucket stays valid
## for many frames without re-deriving the basis every frame).
func _shadow_dir_xz() -> Vector2:
	var area := _area_data()
	var h := 0.0
	if get_tree() != null and get_tree().root.has_node("Clock"):
		h = float(get_tree().root.get_node("Clock").hour)
	var rot := _sun_anchor_rot(area)
	var key := "%s|%s|%.2f" % [str(area.get("id", "")), rot, snapped(h, 0.25)]
	if key != _shadow_dir_key:
		_shadow_dir_key = key
		var sun_rot := SceneLook.sun_rotation_at(h, rot)
		var basis := Basis.from_euler(Vector3(deg_to_rad(sun_rot.x), deg_to_rad(sun_rot.y), sun_rot.z))
		var sun_dir := basis * Vector3(0.0, 0.0, 1.0)
		var xz := Vector2(-sun_dir.x, -sun_dir.z)
		_shadow_dir_cache = xz.normalized() if xz.length_squared() > 0.0001 else Vector2.ZERO
	return _shadow_dir_cache


## The area look's sun anchor rotation (the default when the area names none).
func _sun_anchor_rot(area: Dictionary) -> Vector3:
	var look: Dictionary = area.get("look", {})
	var raw: Variant = look.get("sun_rotation_deg", [-48.0, 32.0, 0.0])
	var ra: Array = raw if raw is Array and (raw as Array).size() == 3 else [-48.0, 32.0, 0.0]
	return Vector3(float(ra[0]), float(ra[1]), float(ra[2]))


## Pick the lane whose reason rides the notice (the fished lane when spooked,
## otherwise any spooked lane nearby) and show it the way spook_from_motion
## does: last_escape_message for the HUD, the subtitle for CASTING/DRIFTING.
## An unchanged notice is not re-shown.
func _adopt_spook_notice(active_why: String, last_lid: String, last_why: String) -> void:
	var notice_lid := ""
	var why := active_why
	if why != "":
		notice_lid = active_lane_id
	else:
		if active_lane_id != "":
			why = Spooking.reason(spook_state(), active_lane_id, _clock_s)
			if why != "":
				notice_lid = active_lane_id
		if notice_lid == "":
			notice_lid = last_lid
			why = last_why
	if notice_lid == "" or why == "":
		return
	if notice_lid == _spook_notice_lane and why == _spook_notice_text:
		return
	_spook_notice_lane = notice_lid
	_spook_notice_text = why
	last_escape_message = why
	_show_spook_subtitle(why)


## True when a pending bite wait could be stretched by a spook on the fished
## lane (checked once per motion frame, before the lane loop).
func _can_stretch_pending_wait() -> bool:
	return _drift_bite_timer > 0.0 and (state == "DRIFTING" or state == "CASTING")


## Lane records for the motion-spook scan, cached per area id (the area data
## is static for the session, like the AreaGeo cache).
func _spook_lanes() -> Array:
	var area := _area_data()
	var key := str(area.get("id", ""))
	if key != _spook_lanes_key:
		_spook_lanes_key = key
		var lanes_v: Variant = area.get("lanes", [])
		_spook_lanes_cache = lanes_v if lanes_v is Array else []
	return _spook_lanes_cache


## Widest source falloff in data/spook.json (cached): lanes farther than this
## from the angler can never be spooked, so the motion scan skips them without
## touching Spooking at all.
func _spook_max_falloff() -> float:
	if _spook_max_falloff_m < 0.0:
		var m := 0.0
		var srcs: Dictionary = (Spooking._load_config() as Dictionary).get("sources", {})
		for k in srcs.keys():
			m = maxf(m, float((srcs[k] as Dictionary).get("falloff_m", 0.0)))
		_spook_max_falloff_m = m
	return _spook_max_falloff_m


## The spook reason also rides the area subtitle layer (AskPanel) when it
## appears: the HUD NoticePanel only shows while IDLE, so without this the
## player never sees why the bite chance dropped during CASTING/DRIFTING.
## Called only when the notice text changes (a fresh spook), never per frame.
func _show_spook_subtitle(text: String) -> void:
	if get_tree() == null:
		return
	var panel := _find_named_node(get_tree().root, "AskPanel")
	if panel != null and panel.has_method("show_subtitle"):
		panel.call("show_subtitle", text, 4.0)


## Hide the spook subtitle when it is still showing the notice being wiped
## (cast/reset), so an old spook reason never lingers after the message clears.
## Only touches the subtitle while its text is exactly the wiped notice — any
## other line (an NPC, a wire-insect find) is left alone.
func _clear_spook_subtitle() -> void:
	if get_tree() == null or _spook_notice_text == "":
		return
	var panel := _find_named_node(get_tree().root, "AskPanel")
	if panel == null:
		return
	var lbl := panel.get_node_or_null("Subtitles/Margin/SubtitleLabel") as Label
	if lbl != null and lbl.text == _spook_notice_text:
		panel.call("show_subtitle", "", 0.5)


## Depth-first search for a node by name (spook events only, never per frame).
func _find_named_node(node: Node, node_name: String) -> Node:
	for child in node.get_children():
		if child.name == node_name:
			return child
		var found := _find_named_node(child, node_name)
		if found != null:
			return found
	return null


## Drop the spook notice once the lane has recovered (and the notice text is
## still the one showing, so a newer escape reason is never clobbered). The
## subtitle is cleared in the same breath, so no "wary" line lingers after
## recovery.
func _expire_spook_notice() -> void:
	if _spook_notice_lane == "":
		return
	if Spooking.reason(spook_state(), _spook_notice_lane, _clock_s) == "" \
			and last_escape_message == _spook_notice_text:
		_clear_spook_subtitle()
		last_escape_message = ""
		_spook_notice_lane = ""
		_spook_notice_text = ""


## Adopt a spook this session never announced (restored from a save, or a lane
## that is still wary without a fresh motion) as the notice, so the HUD hint
## and subtitle show why for the WHOLE spook window — not only after the
## player moves again. Fishing states only: an IDLE escape message is never
## clobbered by this.
func _sync_spook_notice() -> void:
	if _spook_notice_lane != "":
		return
	if state != "CASTING" and state != "DRIFTING":
		return
	var lanes_v: Variant = (FeatureStore.section("spook") as Dictionary).get("spook", null)
	if typeof(lanes_v) != TYPE_DICTIONARY:
		return
	var pick_lid := ""
	var pick_why := ""
	if active_lane_id != "":
		var why_a := Spooking.reason(spook_state(), active_lane_id, _clock_s)
		if why_a != "":
			pick_lid = active_lane_id
			pick_why = why_a
	if pick_lid == "":
		var lanes := lanes_v as Dictionary
		for k in lanes.keys():
			var lid := str(k)
			var why_b := Spooking.reason(spook_state(), lid, _clock_s)
			if why_b != "":
				pick_lid = lid
				pick_why = why_b
				break
	if pick_lid == "":
		return
	_spook_notice_lane = pick_lid
	_spook_notice_text = pick_why
	last_escape_message = pick_why
	_show_spook_subtitle(pick_why)


func set_rod_tip_height(h: float) -> void:
	rod_tip_height = clampf(h, 0.0, 1.0)


func get_rod_tip_height() -> float:
	return rod_tip_height


# Equipped line: length in metres (Modifiers first) and its drag_resistance.
func _equipped_line_stats() -> Dictionary:
	var t := _tuning()
	var out := {
		"line_length_m": float(t.get("default_line_length_m", 3.0)),
		"drag_resistance": float(t.get("default_line_drag_resistance", 1.0)),
	}
	if get_tree() != null and get_tree().root.has_node("Modifiers"):
		var lm: float = get_tree().root.get_node("Modifiers").get_stat("line_length_m", 0.0)
		if lm > 0.0:
			out["line_length_m"] = lm
	if get_tree() != null and get_tree().root.has_node("Registry") and get_tree().root.has_node("Game"):
		var line: Dictionary = get_tree().root.get_node("Registry").get_item(get_tree().root.get_node("Game").active_loadout.line_id)
		if not line.is_empty():
			out["drag_resistance"] = float(line.get("drag_resistance", float(t.get("default_line_drag_resistance", 1.0))))
	return out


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
	_shadow_rise_id = -1
	_rolled_length_cm = -1.0
	var t := _tuning()
	var band_low := float(t.get("drag_tip_band_low", 0.55))
	var band_high := float(t.get("drag_tip_band_high", 0.85))
	rod_tip_height = (band_low + band_high) * 0.5
	_reset_rhythm()
	_false_take = false
	_auto_strike_timer = -1.0
	_last_cast_result = {}
	_sasoi_times.clear()
	_clear_spook_subtitle()
	_spook_notice_lane = ""
	_spook_notice_text = ""
	state_changed.emit(state)


func _reset_rhythm() -> void:
	_swinging = false
	_swing_elapsed = 0.0


# R3 sasoi (docs/archive/FISHING-REWORK.md): tap Q / RMB / RB to pulse the kebari. Calm
# pulses in slow water shorten the bite timer; spamming spooks the lane.
func sasoi_pulse() -> Dictionary:
	if state != "DRIFTING":
		return {"ok": false, "spooking": false, "count": 0}
	var t := _tuning()
	var window_s := maxf(0.1, float(t.get("sasoi_window_s", 5.0)))
	var spam_threshold := int(t.get("spook_sasoi_spam_threshold", 3))
	var spam_wariness := float(t.get("sasoi_spam_wariness", 0.20))
	var slow_current_max := float(t.get("sasoi_slow_current_max", 0.85))
	var bite_boost_mul := float(t.get("sasoi_bite_boost_mul", 0.72))
	var twitch_s := float(t.get("sasoi_twitch_duration_s", 0.25))
	var cut_s := _clock_s - window_s
	var recent: Array[float] = []
	for ts_raw in _sasoi_times:
		var ts := float(ts_raw)
		if ts >= cut_s:
			recent.append(ts)
	recent.append(_clock_s)
	_sasoi_times = recent
	var count := _sasoi_times.size()
	drift.sasoi_twitch_timer = maxf(drift.sasoi_twitch_timer, twitch_s)
	if count > spam_threshold:
		cast_tracker.add_wariness(active_lane_id, spam_wariness, _clock_s)
		drift.sasoi_bonus = 0.0
		sasoi_pulsed.emit(count, true)
		return {"ok": true, "spooking": true, "count": count}
	if sample_current(drift.fly_pos).length() <= slow_current_max:
		drift.sasoi_bonus = minf(0.5, drift.sasoi_bonus + 0.25)
		if _drift_bite_timer > 0.0:
			_drift_bite_timer *= bite_boost_mul
	sasoi_pulsed.emit(count, false)
	return {"ok": true, "spooking": false, "count": count}


func _area_data(area_override: Dictionary = {}) -> Dictionary:
	if not area_override.is_empty():
		return area_override
	if get_tree() != null and get_tree().root.has_node("Game"):
		return get_tree().root.get_node("Game").current_area_data
	return {}


func _geo_for(area: Dictionary) -> AreaGeo:
	var key := str(area.get("id", ""))
	if _geo == null or key != _geo_key:
		_geo = AreaGeo.for_area(area)
		_geo_key = key
	return _geo


func water_y_at(x: float, z: float, area_override: Dictionary = {}) -> float:
	var area := _area_data(area_override)
	var geo := _geo_for(area)
	if geo.has_terrain():
		return geo.water_level(x, z)
	return -0.04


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


func get_cast_phase() -> Dictionary:
	var t := _tuning()
	var beat_s := maxf(0.1, float(t.get("cast_beat_seconds", 0.65)))
	var perf_win := float(t.get("cast_perfect_window_s", 0.14))
	var perf_scat := float(t.get("cast_perfect_scatter_m", 0.25))
	var good_scat := float(t.get("cast_good_scatter_m", 0.55))
	var sloppy_scat := float(t.get("cast_sloppy_scatter_m", 1.10))
	if is_relaxed_cast():
		return {
			"locked": state == "AIMING",
			"swinging": _swinging,
			"relaxed": true,
			"beat_pos": 0.0,
			"grade": "good",
			"in_green": true,
			"scatter_m": good_scat,
			"splash_wariness": float(t.get("cast_good_splash_wariness", 0.08)),
			"elapsed": _swing_elapsed,
		}
	if not _swinging:
		return {
			"locked": state == "AIMING",
			"swinging": false,
			"relaxed": false,
			"beat_pos": 0.0,
			"grade": "ready",
			"in_green": false,
			"scatter_m": good_scat,
			"splash_wariness": 0.0,
			"elapsed": 0.0,
		}
	var beat_pos := 0.5 - 0.5 * cos(_swing_elapsed * PI / beat_s)
	var grade := "sloppy"
	var scat := sloppy_scat
	var splash_w := float(t.get("cast_sloppy_splash_wariness", 0.25))
	if _swing_elapsed >= beat_s and beat_pos <= 0.5:
		var nearest_k := maxi(1, int(round(_swing_elapsed / (2.0 * beat_s))))
		var dist_s := absf(_swing_elapsed - float(nearest_k) * 2.0 * beat_s)
		if dist_s <= perf_win:
			grade = "perfect"
			scat = perf_scat
			splash_w = float(t.get("cast_perfect_splash_wariness", 0.0))
		else:
			grade = "good"
			scat = good_scat
			splash_w = float(t.get("cast_good_splash_wariness", 0.08))
	return {
		"locked": state == "AIMING",
		"swinging": true,
		"relaxed": false,
		"beat_pos": beat_pos,
		"grade": grade,
		"in_green": grade == "perfect",
		"scatter_m": scat,
		"splash_wariness": splash_w,
		"elapsed": _swing_elapsed,
	}


func get_last_cast_result() -> Dictionary:
	return _last_cast_result.duplicate()


func _lane_dist_to_point(lane: Dictionary, xz: Vector2) -> float:
	return xz.distance_to(_lane_closest_point(lane, xz))


## Closest point on a lane's line to xz (same segment walk as the distance;
## the shadow check needs the point, not just the distance).
func _lane_closest_point(lane: Dictionary, xz: Vector2) -> Vector2:
	var pts: Array = lane.get("points", [])
	if pts.size() >= 2:
		var best := Vector2(0.0, 0.0)
		var best_d := 9999.0
		for i in range(pts.size() - 1):
			var a_arr: Array = pts[i]
			var b_arr: Array = pts[i + 1]
			var a := Vector2(float(a_arr[0]), float(a_arr[1]))
			var b := Vector2(float(b_arr[0]), float(b_arr[1]))
			var cp: Vector2 = Geometry2D.get_closest_point_to_segment(xz, a, b)
			var d := xz.distance_to(cp)
			if d < best_d:
				best_d = d
				best = cp
		return best
	var p: Array = lane.get("pos", [0.0, 0.0, -2.5])
	return Vector2(float(p[0]), float(p[2]))


## True when the lane's line actually lies on the bounded shadow ray from the
## angler (ray/segment intersection, 0 <= t <= falloff): a forward half-plane
## dot would also spook lateral lanes and skip lanes right under the feet.
func _lane_on_shadow_ray(lane: Dictionary, xz: Vector2, dir: Vector2, len_m: float) -> bool:
	var pts: Array = lane.get("points", [])
	if pts.size() >= 2:
		for i in range(pts.size() - 1):
			var a_arr: Array = pts[i]
			var b_arr: Array = pts[i + 1]
			if _ray_hits_segment(xz, dir, len_m,
					Vector2(float(a_arr[0]), float(a_arr[1])),
					Vector2(float(b_arr[0]), float(b_arr[1]))):
				return true
		return false
	var p: Array = lane.get("pos", [0.0, 0.0, -2.5])
	var q := Vector2(float(p[0]), float(p[2])) - xz
	return q.length_squared() <= len_m * len_m and q.dot(dir) >= 0.0


## Bounded ray/segment intersection (Cramer): true when origin + t*dir with
## 0 <= t <= len_m crosses the segment a->b (s in 0..1).
static func _ray_hits_segment(origin: Vector2, dir: Vector2, len_m: float, a: Vector2, b: Vector2) -> bool:
	var e := b - a
	var det := dir.x * (-e.y) + e.x * dir.y
	if absf(det) < 0.00001:
		return false
	var r := a - origin
	var t := (r.x * (-e.y) + e.x * r.y) / det
	var s := (dir.x * r.y - dir.y * r.x) / det
	return t >= 0.0 and t <= len_m and s >= 0.0 and s <= 1.0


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
	var waters: Variant = area.get("waters", null)
	if waters is Array and not (waters as Array).is_empty():
		return not is_nan(water_y_at(world_pos.x, world_pos.z, area))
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
	var waters: Variant = area.get("waters", null)
	if waters is Array and not (waters as Array).is_empty():
		var wy := water_y_at(target.x, target.y, area)
		if not is_nan(wy):
			return Vector3(target.x, wy, target.y)
		var best := Vector3(target.x, 0.0, target.y)
		var best_d := 99999.0
		var found := false
		var step := 0.25
		var n := int(ceil(reach_m / step))
		for iz in range(-n, n + 1):
			for ix in range(-n, n + 1):
				var cand := Vector2(angler_pos.x + float(ix) * step, angler_pos.z + float(iz) * step)
				if origin.distance_to(cand) > reach_m:
					continue
				var cwy := water_y_at(cand.x, cand.y, area)
				if is_nan(cwy):
					continue
				var d := cand.distance_to(target)
				if d < best_d:
					best_d = d
					best = Vector3(cand.x, cwy, cand.y)
					found = true
		if found:
			return best
		return Vector3(target.x, 0.0, target.y)
	target = _clamp_to_water_xz(target, area)
	diff = target - origin
	if diff.length() > reach_m and diff.length() > 0.0001:
		target = origin + diff.normalized() * reach_m
		target = _clamp_to_water_xz(target, area)
	return Vector3(target.x, -0.04, target.y)


func preview_aim(angler_pos: Vector3, desired_pos: Vector3) -> Vector3:
	aim_pos = clamp_aim_point(angler_pos, desired_pos, get_reach())
	active_lane_id = lane_at(aim_pos)
	return aim_pos


func lock_aim(angler_pos: Vector3, desired_pos: Vector3 = Vector3.INF) -> void:
	if state != "IDLE":
		return
	var r := get_reach()
	_reset_rhythm()
	var target := desired_pos if desired_pos.is_finite() else (angler_pos + Vector3(0.0, 0.0, -r * 0.65))
	aim_pos = clamp_aim_point(angler_pos, target, r)
	active_lane_id = lane_at(aim_pos)
	_set_state("AIMING")


func start_aim(angler_pos: Vector3) -> void:
	lock_aim(angler_pos)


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


func start_swing() -> void:
	if state != "AIMING":
		return
	_swinging = true
	_swing_elapsed = 0.0


func release_swing(angler_pos: Vector3) -> Dictionary:
	if state != "AIMING":
		return {}
	var t := _tuning()
	var ph := get_cast_phase()
	var grade := str(ph.get("grade", "good"))
	var scatter_m := float(ph.get("scatter_m", 0.55))
	var splash_w := float(ph.get("splash_wariness", 0.08))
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
		"aim_pos": aim_pos,
		"land_pos": land_pos,
		"lane_id": land_lane,
	}
	_reset_rhythm()
	cast_to(land_pos)
	return _last_cast_result.duplicate()


func release_aim(angler_pos: Vector3) -> Dictionary:
	return release_swing(angler_pos)


func cast_to(target_pos: Vector3) -> void:
	ensure_shadows(_area_data())
	var lane_id := lane_at(target_pos)
	active_lane_id = lane_id
	last_escape_message = ""
	_clear_spook_subtitle()
	_spook_notice_lane = ""
	_spook_notice_text = ""
	_sasoi_times.clear()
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
	_clear_spook_subtitle()
	_spook_notice_lane = ""
	_spook_notice_text = ""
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
	var area_id := "stream2"
	if get_tree() != null and get_tree().root.has_node("Game"):
		var aid: String = get_tree().root.get_node("Game").current_area_id
		if aid != "":
			area_id = aid
	var t := _tuning()
	var rate: float = maxf(0.2, float(t.get("active_bite_rate_per_min", 1.5)))
	var base_wait: float = (60.0 / rate) * 0.12 # ~4.8 s base wait in live play
	var spook_mul: float = _lane_bite_spook_mul(active_lane_id)
	var match_mul: float = 0.7 if _is_active_fly_matched(area_id) else 1.0
	# Living world: the overall bite wait is INDEPENDENT of stock — stock only
	# scales a species' share of bites (bite_weight), never the frequency.
	_drift_bite_timer = (base_wait * match_mul / maxf(0.15, spook_mul)) * _rng.randf_range(0.65, 1.35)


## Fish shadows are active only where the area data has fish_shadows: true. Built once per area
## id (a second call for the same area keeps existing shadows); any other area leaves shadows
## null and fishing behaves exactly as before.
func ensure_shadows(area: Dictionary) -> void:
	if not bool(area.get("fish_shadows", false)):
		shadows = null
		_shadow_area_id = ""
		return
	var area_id := str(area.get("id", ""))
	if shadows != null and area_id == _shadow_area_id:
		return
	shadows = FishShadows.new()
	shadows.setup(area, _species_by_id, Callable(self, "_shadow_species_picker"), _rng.randi())
	_shadow_area_id = area_id


## Species picker for the shadow model: today's ecology picker with the shadow's lane active
## (preferred-lane boost), restored afterwards.
func _shadow_species_picker(lane_id: String) -> String:
	var prev_lane := active_lane_id
	active_lane_id = lane_id
	var area_id := ""
	if get_tree() != null and get_tree().root.has_node("Game"):
		area_id = str(get_tree().root.get_node("Game").current_area_id)
	var sp_id := _pick_natural_species(area_id)
	active_lane_id = prev_lane
	return sp_id


## Bite decision when the drift bite timer expires on shadowed water: a visible shadow within
## shadow_take_radius_m takes with its own species and rolled length; otherwise a hidden fish
## takes with probability hidden_bite_chance; otherwise the bite timer restarts, so a drift
## never goes dead.
func _shadow_bite_decision(area_id: String) -> void:
	var t := _tuning()
	var radius := maxf(0.0, float(t.get("shadow_take_radius_m", 0.6)))
	var near := shadows.nearest(drift.fly_pos, radius)
	if not near.is_empty():
		_shadow_rise_id = int(near["id"])
		_rolled_length_cm = float(near["length_cm"])
		# A visible shadow within radius is a committed take (its species and
		# rolled length are real), so it never false-takes; fake-outs on
		# shadowed water come from the hidden-fish branch below.
		trigger_rise(str(near["species_id"]), _is_active_fly_matched(area_id))
		return
	var chance := float(t.get("hidden_bite_chance", 0.333))
	if _rng.randf() < chance:
		var sp_id := _pick_natural_species(area_id)
		_shadow_rise_id = -1
		_rolled_length_cm = shadows.roll_length(_species_by_id.get(sp_id, {}))
		trigger_rise(sp_id, _is_active_fly_matched(area_id))
		# Hidden fish are unsure takers: fake-out roll on the shadowed-water
		# natural bite path (same helper as the open-water path in advance_time).
		_false_take = FalseTakes.roll_false_take(_false_take_style(sp_id), _rng)
		return
	_schedule_natural_bite()


## A missed strike hides the risen shadow for shadow_scare_s (it darts off).
func _miss_shadow_rise() -> void:
	if shadows != null and _shadow_rise_id >= 0:
		shadows.scare(_shadow_rise_id, float(_tuning().get("shadow_scare_s", 11.0)))


## A lane spook (hook slip) hides every shadow in the lane for the spook window.
func _scare_lane_shadows(lane_id: String, seconds: float) -> void:
	if shadows == null or lane_id == "":
		return
	for s_raw in shadows.shadows():
		var s := s_raw as Dictionary
		if str(s.get("lane_id", "")) == lane_id:
			shadows.scare(int(s["id"]), seconds)


## Living-world bite share for one species: stock x season weight x
## time-of-day weight x weather weight (weather only when tuning
## weather_enabled; otherwise 1.0). Trophies carry no bite block -> 0.
func bite_weight(area_id: String, species_id: String, season_id: String, day_in_season: float, hour: float, weather_id: String = "") -> float:
	var sp: Dictionary = _species_by_id.get(species_id, {})
	var bite: Dictionary = sp.get("bite", {})
	if bite.is_empty():
		return 0.0
	var s := 0.0
	if get_tree() != null and get_tree().root.has_node("Ecology"):
		s = get_tree().root.get_node("Ecology").stock(area_id, species_id)
	var w := s * _season_weight(bite.get("season", {}), season_id, day_in_season) * _time_weight(bite.get("time", {}), hour)
	if w > 0.0 and not weather_id.is_empty() and bool(_tuning().get("weather_enabled", false)):
		w *= float((bite.get("weather", {}) as Dictionary).get(weather_id, 1.0))
	return w


# Season weight from [early, mid, late] keyed at the band centres (day 3,
# 7.5, 12 of a 14-day season), smoothly interpolated (smoothstep) between
# them and clamped outside; 0 when the season has no table (absent).
func _season_weight(season: Variant, season_id: String, day_in_season: float) -> float:
	if not (season is Dictionary):
		return 0.0
	var arr: Variant = (season as Dictionary).get(season_id, null)
	if not (arr is Array) or (arr as Array).size() != 3:
		return 0.0
	var vals := arr as Array
	var d := clampf(day_in_season, 1.0, 14.0)
	if d <= 3.0:
		return float(vals[0])
	if d >= 12.0:
		return float(vals[2])
	if d <= 7.5:
		return lerpf(float(vals[0]), float(vals[1]), _smoothstep((d - 3.0) / 4.5))
	return lerpf(float(vals[1]), float(vals[2]), _smoothstep((d - 7.5) / 4.5))


func _smoothstep(f: float) -> float:
	var x := clampf(f, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


# Time-of-day weight: linear interpolation around the 24 h clock between the
# keyed points dawn 5 / morning 8 / midday 12 / evening 18 / night 22; night
# -> dawn crosses midnight.
func _time_weight(time: Variant, hour: float) -> float:
	if not (time is Dictionary):
		return 0.0
	var keys := ["dawn", "morning", "midday", "evening", "night"]
	var key_hours := [5.0, 8.0, 12.0, 18.0, 22.0]
	var vals: Array[float] = []
	for k in keys:
		vals.append(float((time as Dictionary).get(k, 0.0)))
	var h := fmod(hour, 24.0)
	if h < 0.0:
		h += 24.0
	var hh := h if h >= 5.0 else h + 24.0
	for i in range(vals.size()):
		var h0 := float(key_hours[i])
		var next_i := (i + 1) % vals.size()
		var h1 := float(key_hours[next_i])
		if h1 <= h0:
			h1 += 24.0
		if hh >= h0 and hh < h1:
			return lerpf(vals[i], vals[next_i], (hh - h0) / (h1 - h0))
	return vals[0]


func _pick_natural_species(area_id: String) -> String:
	var area: Dictionary = {}
	if get_tree() != null and get_tree().root.has_node("Game"):
		area = get_tree().root.get_node("Game").current_area_data
	if area.is_empty():
		area = DataLoader.load_area(area_id)
	var stock_dict: Dictionary = area.get("species_stock", {})
	var caps: Dictionary = area.get("species_caps", {})
	if stock_dict.is_empty():
		# Legacy areas without species_stock: non-trophy candidates come from
		# caps (minus trophies); stock itself still reads species_stock only.
		stock_dict = caps
	if stock_dict.is_empty() and caps.is_empty():
		return "fish_iwana_t1"
	var season_id := "spring"
	var day_in_season := 1.0
	var hour := 8.0
	var weather_id := ""
	if get_tree() != null and get_tree().root.has_node("Clock"):
		var clk := get_tree().root.get_node("Clock")
		season_id = str(clk.season_id)
		var days_per_season := maxi(1, int(_tuning().get("days_per_season", 14)))
		day_in_season = float(((int(clk.day) - 1) % days_per_season) + 1)
		hour = float(clk.hour)
	if get_tree() != null and get_tree().root.has_node("Weather"):
		var weather_node := get_tree().root.get_node("Weather")
		if weather_node.has_method("current_id"):
			weather_id = str(weather_node.current_id())
	var candidates: Array[String] = []
	var weights: Array[float] = []
	var total_w := 0.0
	for k in stock_dict.keys():
		var sp_id := str(k)
		var sp: Dictionary = _species_by_id.get(sp_id, {})
		if bool(sp.get("trophy", false)):
			continue
		var w := bite_weight(area_id, sp_id, season_id, day_in_season, hour, weather_id)
		if w <= 0.0:
			continue
		var pref_lanes: Array = sp.get("preferred_lanes", [])
		if not pref_lanes.is_empty() and active_lane_id in pref_lanes:
			w *= 1.35
		candidates.append(sp_id)
		weights.append(w)
		total_w += w
	# Trophies stay out of species_stock: an active trophy (caps entry + species
	# trophy flag + Game.is_trophy_active window) gets its own fixed
	# trophy_bite_share roll before the normal weighted draw, independent of the
	# number of candidates and of the stock level (docs/design/2026-12-25-zone-
	# ecology.md "Trophies"). Several active trophies share a hit evenly; no roll
	# happens when none is active, so seeded sequences elsewhere stay the same.
	var trophy_share := clampf(float(_tuning().get("trophy_bite_share", 0.0)), 0.0, 1.0)
	if trophy_share > 0.0:
		var active_trophies: Array[String] = []
		for k in caps.keys():
			var tr_id := str(k)
			if not bool(_species_by_id.get(tr_id, {}).get("trophy", false)):
				continue
			if get_tree() != null and get_tree().root.has_node("Game"):
				if get_tree().root.get_node("Game").is_trophy_active(area_id, season_id, hour):
					active_trophies.append(tr_id)
		if not active_trophies.is_empty() and _rng.randf() < trophy_share:
			return active_trophies[_rng.randi_range(0, active_trophies.size() - 1)]
	if candidates.is_empty() or total_w <= 0.0:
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
	# Species bite styles (data/bite_styles.json): the style's window in seconds
	# IS the strike window (base_win is the helper's fallback only), then the
	# matched-fly window multiplier and existing bite-window modifiers apply.
	var win: float = BiteStyles.window_for(fish_id, base_win) * mul
	# Existing bite-window modifiers still apply on top of the style window.
	if get_tree() != null and get_tree().root.has_node("Modifiers"):
		win = get_tree().root.get_node("Modifiers").get_stat("bite_window", win)
	current_fish_id = fish_id
	bite.start_rise(fish_id, active_lane_id, win)
	_false_take = false
	_auto_strike_timer = FalseTakes.auto_strike_delay(_auto_strike_assist_on(), _rng)
	if _auto_strike_timer >= 0.0:
		# Keep the helper's random 0.8-2.5 s range where it fits; when the
		# window is shorter than the delay, clamp the strike near the window
		# end so the assist still lands inside the bite.
		_auto_strike_timer = minf(_auto_strike_timer, win * 0.9)
	_set_state("RISING")
	rise.emit(fish_id, active_lane_id)


## Auto-strike assist on/off from the existing assists dictionary (default off).
func _auto_strike_assist_on() -> bool:
	if get_tree() != null and get_tree().root.has_node("Game"):
		return bool(get_tree().root.get_node("Game").assists.get("auto_strike", false))
	return false


## Style data for the false-take roll. data/bite_styles.json maps styles to
## window seconds (floats), so there is no per-style false_take_chance yet and
## the roll uses the default chance constant in false_takes.gd; a dict-valued
## style entry would carry false_take_chance directly.
func _false_take_style(fish_id: String) -> Dictionary:
	var styles: Dictionary = (BiteStyles._load() as Dictionary).get("styles", {})
	var entry: Variant = styles.get(BiteStyles.style_for(fish_id), null)
	if typeof(entry) == TYPE_DICTIONARY:
		return entry as Dictionary
	return {}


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
		# A strike with no rise has a reason too: there is no take to hit.
		last_escape_message = "No rise to strike — watch the line."
		return false
	if bite.try_strike():
		if _false_take:
			# Fake-out: the fish only nudged the fly; the strike finds nothing.
			_false_take = false
			_set_state("IDLE")
			_miss_shadow_rise()
			last_escape_message = "It only nipped at the fly — nothing took."
			escaped.emit("false_take")
			return false
		var sp: Dictionary = _species_by_id.get(current_fish_id, {"id": current_fish_id, "tier": 1})
		var fish_tier := int(sp.get("tier", 1))
		_hook_origin = drift.fly_pos
		var cur_spd := sample_current(_hook_origin).length()
		fight.start(current_fish_id, fish_tier, _gear_max_tier(), _tuning(), cur_spd, _rng.randi())
		# Weak hookset: a strike in the outer 25 % of the bite window (either edge)
		# hooks lightly; the slip limit for that fight is scaled down (fight.gd).
		var frac := bite.elapsed / maxf(0.05, bite.window_seconds)
		fight.weak_hook = frac < 0.25 or frac > 0.75
		var bounds := _water_lateral_bounds(_hook_origin, fight.max_lateral_x)
		fight.set_lateral_bounds(bounds.x, bounds.y)
		_set_state("FIGHTING")
		hooked.emit(current_fish_id)
		return true
	_set_state("IDLE")
	_miss_shadow_rise()
	_false_take = false
	last_escape_message = "Too late — the take is gone."
	escaped.emit("late")
	return false


func _tippet_display_name() -> String:
	if get_tree() != null and get_tree().root.has_node("Game") and get_tree().root.has_node("Registry"):
		var tid: String = get_tree().root.get_node("Game").active_loadout.tippet_id
		var item: Dictionary = get_tree().root.get_node("Registry").get_item(tid)
		return str(item.get("name", "tippet"))
	return "tippet"


func step_fight(dt: float, rod_input: float) -> void:
	if state != "FIGHTING":
		return
	if fight.step(dt, rod_input):
		surge_started.emit(current_fish_id)
	if fight.outcome == "line_out":
		_log_fight("line_out")
		last_escape_message = "It ran past the end of your line."
		_set_state("IDLE")
		escaped.emit("line_out")
	elif fight.outcome == "snapped":
		_log_fight("snapped")
		if fight.fail_reason == "over_tier":
			last_escape_message = "Your %s is too light for a fish this size! Upgrade your rod and tippet at the trading post." % _tippet_display_name()
		elif fight.fail_reason == "surge":
			last_escape_message = "Your %s broke on a surge!" % _tippet_display_name()
		else:
			last_escape_message = "Your %s snapped under heavy load!" % _tippet_display_name()
		_set_state("IDLE")
		escaped.emit("snapped")
	elif fight.outcome == "slipped":
		_log_fight("slipped")
		last_escape_message = "Light hookset — it shook loose." if fight.weak_hook else "The hook pulled free — keep the line tight."
		# Fly and tippet are kept; the hooked lane goes through the existing lane
		# spook: a full-strength wariness entry with the slip_spook_s window as its
		# own recovery, so spook_multiplier reflects the whole 90 s (one penalty).
		var slip_s := float(_tuning().get("slip_spook_s", 90.0))
		if active_lane_id != "":
			cast_tracker.add_wariness(active_lane_id, 1.0, _clock_s, slip_s)
			_scare_lane_shadows(active_lane_id, slip_s)
		_set_state("IDLE")
		escaped.emit("slipped")
	elif fight.outcome == "landed":
		_log_fight("landed")
		_net_timer = 0.6
		_set_state("NETTING")


# One JSONL line per finished fight; real play only unless fight_log_force.
# Never breaks the fight: any I/O failure is ignored.
func _log_fight(outcome: String) -> void:
	var real_play: bool = DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().is_empty()
	if not fight_log_force and not real_play:
		return
	var area_id := ""
	var rod_id := ""
	var tippet_id := ""
	if get_tree() != null and get_tree().root.has_node("Game"):
		var g := get_tree().root.get_node("Game")
		area_id = str(g.current_area_id)
		rod_id = str(g.active_loadout.rod_id)
		tippet_id = str(g.active_loadout.tippet_id)
	var rec := {
		"time": Time.get_datetime_string_from_system(),
		"area_id": area_id,
		"species_id": current_fish_id,
		"tier": fight.fish_tier,
		"outcome": outcome,
		"duration_s": fight.elapsed,
		"line_out_max_m": fight.line_out_max,
		"line_out_limit_m": fight.max_line_out,
		"max_tension": fight.max_tension,
		"rod_id": rod_id,
		"tippet_id": tippet_id,
	}
	var line_text := JSON.stringify(rec)
	var fa := FileAccess.open(fight_log_path, FileAccess.READ_WRITE)
	if fa == null:
		fa = FileAccess.open(fight_log_path, FileAccess.WRITE)
	if fa == null:
		return
	fa.seek_end()
	fa.store_line(line_text)
	fa.close()


func complete_net() -> void:
	var sp: Dictionary = _species_by_id.get(current_fish_id, {"id": current_fish_id, "name": current_fish_id, "tier": 1, "min_cm": 15.0, "max_cm": 30.0})
	var fly_id := "fly_kebari_t1"
	if get_tree() != null and get_tree().root.has_node("Game"):
		fly_id = get_tree().root.get_node("Game").active_loadout.fly_or_bait_id
	var size_ratio := 0.55
	if _rolled_length_cm >= 0.0:
		var min_cm := float(sp.get("min_cm", 15.0))
		var span := float(sp.get("max_cm", min_cm)) - min_cm
		if span > 0.0:
			size_ratio = clampf((_rolled_length_cm - min_cm) / span, 0.0, 1.0)
	current_catch = FishingNet.build_catch(sp, fly_id, active_lane_id, size_ratio)
	if _rolled_length_cm >= 0.0:
		current_catch["rolled"] = true
	# Every landed fish is recorded exactly once, here — the one path kept,
	# released and reset-to-idle fish all pass through (CatchRecords keeps
	# per-species counts and biggest lengths, JSON-safe for the save).
	CatchRecords.record(FeatureStore.section("records"),
			str(current_catch.get("species_id", "")),
			float(current_catch.get("length_cm", 0.0)))
	_set_state("CAUGHT")
	landed.emit(current_catch)
	if str(current_catch.get("species_id", "")) == "fish_koi_trophy_t4" and get_tree() != null and get_tree().root.has_node("Game"):
		get_tree().root.get_node("Game").show_end_screen(current_catch)


func resolve_catch(keep: bool) -> void:
	if not current_catch.is_empty():
		var area := "stream2"
		if get_tree() != null and get_tree().root.has_node("Game"):
			var aid: String = get_tree().root.get_node("Game").current_area_id
			if aid != "":
				area = aid
		var sp_id := str(current_catch.get("species_id", "fish_iwana_t1"))
		if shadows != null and _shadow_rise_id >= 0:
			if keep:
				shadows.kept(_shadow_rise_id)
			else:
				shadows.scare(_shadow_rise_id, float(_tuning().get("shadow_scare_s", 11.0)))
		if get_tree() != null and get_tree().root.has_node("Journal"):
			get_tree().root.get_node("Journal").record(current_catch, area)
		if keep and get_tree() != null and get_tree().root.has_node("Creel"):
			var cr := get_tree().root.get_node("Creel")
			if cr.add(current_catch):
				if get_tree().root.has_node("Ecology"):
					get_tree().root.get_node("Ecology").keep(area, sp_id)
			else:
				# The auto-released fish counts too, so the "Released fish" fact
				# can mention it in live play.
				CatchRecords.record_release(FeatureStore.section("records"), sp_id,
						float(current_catch.get("length_cm", 0.0)))
				# The message names Ecology when it took the release (stock moves up);
				# without the Ecology autoload the old neutral wording stays.
				var ecology_took_release := get_tree().root.has_node("Ecology")
				if ecology_took_release:
					get_tree().root.get_node("Ecology").release(area, sp_id)
				cr.last_message = ("Creel full — released. The water will thank you." if ecology_took_release else "Creel full — released automatically.")
		else:
			# keep=false (or no Creel): a real release — it counts for the
			# "Released fish" fact in live play.
			CatchRecords.record_release(FeatureStore.section("records"), sp_id,
					float(current_catch.get("length_cm", 0.0)))
			if get_tree() != null and get_tree().root.has_node("Ecology"):
				get_tree().root.get_node("Ecology").release(area, sp_id)
			if get_tree() != null and get_tree().root.has_node("Economy") and get_tree().root.has_node("Game"):
				var bounty: int = get_tree().root.get_node("Economy").release_bounty(current_catch)
				get_tree().root.get_node("Game").money += bounty
	current_catch = {}
	_set_state("IDLE")


func advance_time(dt: float, rod_input: float = 0.0) -> void:
	if dt <= 0.0:
		return
	_clock_s += dt
	_note_spook_clock()
	_expire_spook_notice()
	_sync_spook_notice()
	if shadows != null:
		var day_len := maxf(1.0, float(_tuning().get("day_length_seconds", 1008.0)))
		shadows.step(dt, dt * 24.0 / day_len)
	if state == "AIMING":
		if _swinging and not is_relaxed_cast():
			_swing_elapsed += dt
	elif state == "CASTING":
		_cast_timer -= dt
		if _cast_timer <= 0.0:
			_set_state("DRIFTING")
	elif state == "DRIFTING":
		var t := _tuning()
		var line_stats := _equipped_line_stats()
		var fly_cur := sample_current(drift.fly_pos)
		var mid_cur := sample_current((drift.fly_pos + aim_pos) * 0.5)
		drift.step_drift(dt, fly_cur, mid_cur, rod_tip_height, float(line_stats.get("line_length_m", 3.0)), float(line_stats.get("drag_resistance", 1.0)), t)
		var cur_area := _area_data()
		var cur_waters: Variant = cur_area.get("waters", null)
		if cur_waters is Array and not (cur_waters as Array).is_empty():
			var wy := water_y_at(drift.fly_pos.x, drift.fly_pos.z)
			if not is_nan(wy):
				drift.fly_pos.y = wy
		var cur_lane := lane_at(drift.fly_pos)
		if cur_lane != "":
			active_lane_id = cur_lane
		if natural_bites_enabled and not drift.drag_refused and active_lane_id != "" and _drift_bite_timer > 0.0:
			_drift_bite_timer -= dt
			if _drift_bite_timer <= 0.0:
				var area_id := "stream2"
				if get_tree() != null and get_tree().root.has_node("Game"):
					var aid: String = get_tree().root.get_node("Game").current_area_id
					if aid != "":
						area_id = aid
				if shadows != null:
					_shadow_bite_decision(area_id)
				else:
					var sp_id := _pick_natural_species(area_id)
					trigger_rise(sp_id, _is_active_fly_matched(area_id))
					# Fake-out roll on the natural bite path: a false take is a
					# rise the strike misses (placeholder chance in false_takes.gd).
					_false_take = FalseTakes.roll_false_take(_false_take_style(sp_id), _rng)
	elif state == "RISING":
		# Auto-strike assist: only when Game.assists has auto_strike true; the
		# delay comes from false_takes.auto_strike_delay (clamped inside the
		# bite window so the assist actually strikes in time).
		if _auto_strike_timer >= 0.0:
			_auto_strike_timer -= dt
			if _auto_strike_timer <= 0.0:
				strike()
		if state == "RISING" and bite.step(dt):
			_set_state("IDLE")
			_miss_shadow_rise()
			_false_take = false
			last_escape_message = "Too slow — it let go of the fly."
			escaped.emit("late")
	elif state == "FIGHTING":
		step_fight(dt, rod_input)
	elif state == "NETTING":
		_net_timer -= dt
		if _net_timer <= 0.0:
			complete_net()


func _process(delta: float) -> void:
	advance_time(delta, rod_angle_input)


func get_fish_run_dir() -> int:
	return fight.run_dir


func is_fish_surging() -> bool:
	return fight.is_surging


# Scan left/right from the hook point along world x for the real water extent
# (0.1 m steps, up to default_extent capped at 3.6 m). Each side is computed
# independently: open water keeps that side at the full extent, a water edge
# keeps a 0.25 m safety margin inside the last wet point (never below 0.2 m
# when at least 0.2 m is wet), and a side with no wet point at all collapses
# to 0 instead of dragging the other side back to the default. Returns
# Vector2(lo, hi) intersected with +/-default_extent.
func _water_lateral_bounds(origin: Vector3, default_extent: float) -> Vector2:
	var max_extent: float = minf(default_extent, 3.6)
	var right := _water_side_extent(origin, 1, max_extent)
	var left := _water_side_extent(origin, -1, max_extent)
	return Vector2(-minf(left, default_extent), minf(right, default_extent))


# Wet lateral reach from the hook point in one direction (dir -1 or +1).
func _water_side_extent(origin: Vector3, dir: int, max_extent: float) -> float:
	var last := 0.0
	var edge_found := false
	var d := 0.1
	while d <= max_extent:
		if not is_in_water(Vector3(float(origin.x) + float(dir) * d, origin.y, float(origin.z))):
			edge_found = true
			break
		last = d
		d += 0.1
	if not edge_found:
		return max_extent
	var bound := last if last < 0.2 else maxf(0.2, last - 0.25)
	bound = minf(bound, last)
	while bound > 0.0 and not is_in_water(Vector3(float(origin.x) + float(dir) * bound, origin.y, float(origin.z))):
		bound = maxf(0.0, bound - 0.05)
	return bound


func get_fish_world_pos() -> Vector3:
	if state != "FIGHTING":
		return drift.fly_pos
	var p := _hook_origin + Vector3(fight.fish_x, 0.0, 0.0)
	if not is_in_water(p):
		p = clamp_aim_point(_hook_origin, p, 8.0)
	return p


func get_rod_angle() -> float:
	return fight.rod_angle


func get_fish_pull() -> float:
	if state != "FIGHTING":
		return 0.0
	return fight.get_fish_pull()


func get_line_out_ratio() -> float:
	return clampf(fight.line_out / maxf(0.1, fight.max_line_out), 0.0, 1.0)


func get_tension() -> float:
	return fight.tension


func get_stamina() -> float:
	return fight.stamina


## The spook reason currently riding the notice ("" when calm or wiped): the
## HUD shows this as a persistent hint during CASTING/DRIFTING, so the reason
## stays visible for the whole spook window instead of only 4 s.
func get_spook_notice() -> String:
	return _spook_notice_text


func get_state() -> String:
	return state
