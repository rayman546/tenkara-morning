class_name FishingDrift
extends RefCounted

var lane_id: String = ""
var current_speed: float = 1.0
var fly_speed: float = 1.0
var elapsed: float = 0.0
var drag_refused: bool = false
var drag_amount: float = 0.0
var drag_tension: float = 0.0
var line_on_water: float = 0.0
var drag_cause: String = ""
var flow_dir: Vector2 = Vector2(1.0, 0.0)
var fly_pos: Vector3 = Vector3.ZERO
var sasoi_bonus: float = 0.0
var sasoi_twitch_timer: float = 0.0


func start(lane: Dictionary, fly_speed_override: float = -1.0) -> void:
	var p: Array = lane.get("pos", [0.0, -0.04, -2.5])
	start_at(Vector3(float(p[0]), float(p[1]), float(p[2])), lane, fly_speed_override)


func start_at(target_pos: Vector3, lane: Dictionary, fly_speed_override: float = -1.0) -> void:
	lane_id = str(lane.get("id", ""))
	current_speed = maxf(0.1, float(lane.get("current_speed", 1.0)))
	fly_speed = fly_speed_override if fly_speed_override >= 0.0 else current_speed
	elapsed = 0.0
	drag_refused = false
	drag_amount = 0.0
	drag_tension = 0.0
	line_on_water = 0.0
	drag_cause = ""
	fly_pos = target_pos
	sasoi_bonus = 0.0
	sasoi_twitch_timer = 0.0


func step(dt: float, drag_ratio_max: float = 1.4) -> void:
	if dt <= 0.0:
		return
	elapsed += dt
	fly_pos.x += current_speed * 0.15 * dt
	if is_drag_refused(fly_speed, current_speed, drag_ratio_max):
		drag_refused = true


func is_drag_refused(fly_spd: float, current_spd: float, drag_ratio_max: float = 1.4) -> bool:
	return fly_spd > current_spd * drag_ratio_max


# R3: advect the fly with the sampled current and model line-on-water drag
# from the rod-tip height (docs/archive/FISHING-REWORK.md R3). A high tip keeps the line
# off the water (clean dead drift); a low tip in moving water builds drag
# until the drift is refused.
func step_drift(dt: float, current_vec: Vector2, mid_current_vec: Vector2, tip_height: float, line_length_m: float, drag_resistance: float, tuning: Dictionary) -> void:
	if dt <= 0.0:
		return
	elapsed += dt
	var advect := current_vec * float(tuning.get("drift_advect_scale", 0.22))
	fly_pos.x += advect.x * dt
	fly_pos.z += advect.y * dt
	if current_vec.length_squared() > 0.0001:
		flow_dir = current_vec.normalized()
	var band_low := float(tuning.get("drag_tip_band_low", 0.55))
	var band_high := float(tuning.get("drag_tip_band_high", 0.85))
	var high_rate := float(tuning.get("drag_tip_high_rate", 0.5))
	var threshold := float(tuning.get("drag_refusal_threshold", 0.45))
	var build_rate := float(tuning.get("drag_build_rate", 0.55))
	var decay_rate := float(tuning.get("drag_decay_rate", 0.85))
	var len_factor := float(tuning.get("drag_line_length_factor", 0.16))
	var flow_speed := current_vec.length()
	var diff_len := (mid_current_vec - current_vec).length()
	var line_wet := 0.0
	if tip_height >= band_low and tip_height <= band_high:
		# Sweet spot: clean dead drift, any drag decays away.
		line_wet = 0.0
		drag_amount = maxf(0.0, drag_amount - decay_rate * dt)
		if drag_amount < 0.05:
			drag_cause = ""
	elif tip_height < band_low:
		# Tip drags the line on the water; drag scales with distance below the band.
		var depth := (band_low - tip_height) / maxf(0.01, band_low)
		var sag := maxf(0.0, line_length_m - 3.0) * len_factor
		line_wet = (depth + sag) / maxf(0.5, drag_resistance)
		drag_amount = minf(1.0, drag_amount + line_wet * (flow_speed + diff_len * 0.5) * build_rate * dt)
		drag_cause = "low"
	else:
		# Tip above the band skates the line unnaturally. The distance above the
		# band is normalised by the same scale as the low side (band_low), so
		# drag_tip_high_rate is the only asymmetry: the high side builds slower.
		var lift := (tip_height - band_high) / maxf(0.01, band_low)
		line_wet = 0.0
		drag_amount = minf(1.0, drag_amount + lift * (flow_speed + diff_len * 0.5) * build_rate * high_rate * dt)
		drag_cause = "high"
	line_on_water = line_wet
	drag_tension = drag_amount
	drag_refused = drag_amount >= threshold
	if sasoi_twitch_timer > 0.0:
		sasoi_twitch_timer = maxf(0.0, sasoi_twitch_timer - dt)
