class_name FishingCast
extends RefCounted

var _cast_times: Dictionary = {}
var _spook_until: Dictionary = {}


func record_cast(lane_id: String, now_s: float, threshold: int = 3, window_s: float = 60.0, duration_s: float = 120.0) -> void:
	var times: Array = _cast_times.get(lane_id, [])
	var recent: Array = []
	for t_val in times:
		var t_f: float = float(t_val)
		if now_s - t_f <= window_s:
			recent.append(t_f)
	recent.append(now_s)
	_cast_times[lane_id] = recent
	if recent.size() >= threshold:
		_spook_until[lane_id] = now_s + duration_s


func spook_multiplier(lane_id: String, now_s: float, penalty_mul: float = 0.5) -> float:
	var until: float = float(_spook_until.get(lane_id, -1.0))
	if until > now_s:
		return penalty_mul
	return 1.0


func clear() -> void:
	_cast_times.clear()
	_spook_until.clear()
