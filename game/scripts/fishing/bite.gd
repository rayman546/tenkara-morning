class_name FishingBite
extends RefCounted

var active: bool = false
var fish_id: String = ""
var lane_id: String = ""
var window_seconds: float = 0.6
var elapsed: float = 0.0


func start_rise(p_fish_id: String, p_lane_id: String, p_window_s: float) -> void:
	active = true
	fish_id = p_fish_id
	lane_id = p_lane_id
	window_seconds = maxf(0.05, p_window_s)
	elapsed = 0.0


func step(dt: float) -> bool:
	if not active or dt <= 0.0:
		return false
	elapsed += dt
	if elapsed > window_seconds:
		active = false
		return true
	return false


func try_strike() -> bool:
	if not active:
		return false
	active = false
	return elapsed <= window_seconds
