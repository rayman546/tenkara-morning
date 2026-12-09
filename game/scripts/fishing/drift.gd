class_name FishingDrift
extends RefCounted

var lane_id: String = ""
var current_speed: float = 1.0
var fly_speed: float = 1.0
var elapsed: float = 0.0
var drag_refused: bool = false
var fly_pos: Vector3 = Vector3.ZERO


func start(lane: Dictionary, fly_speed_override: float = -1.0) -> void:
	var p: Array = lane.get("pos", [0.0, -0.04, -2.5])
	start_at(Vector3(float(p[0]), float(p[1]), float(p[2])), lane, fly_speed_override)


func start_at(target_pos: Vector3, lane: Dictionary, fly_speed_override: float = -1.0) -> void:
	lane_id = str(lane.get("id", ""))
	current_speed = maxf(0.1, float(lane.get("current_speed", 1.0)))
	fly_speed = fly_speed_override if fly_speed_override >= 0.0 else current_speed
	elapsed = 0.0
	drag_refused = false
	fly_pos = target_pos


func step(dt: float, drag_ratio_max: float = 1.4) -> void:
	if dt <= 0.0:
		return
	elapsed += dt
	fly_pos.x += current_speed * 0.15 * dt
	if is_drag_refused(fly_speed, current_speed, drag_ratio_max):
		drag_refused = true


func is_drag_refused(fly_spd: float, current_spd: float, drag_ratio_max: float = 1.4) -> bool:
	return fly_spd > current_spd * drag_ratio_max
