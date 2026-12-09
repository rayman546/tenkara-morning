class_name FishingCast
extends RefCounted

var _cast_times: Dictionary = {}
var _spook_until: Dictionary = {}
var _wariness: Dictionary = {}


func add_wariness(lane_id: String, amount: float, now_s: float, recovery_s: float = 11.0) -> void:
	if lane_id == "" or amount <= 0.0:
		return
	var cur := get_wariness(lane_id, now_s, recovery_s)
	_wariness[lane_id] = {"value": clampf(cur + amount, 0.0, 1.0), "updated_s": now_s}


func get_wariness(lane_id: String, now_s: float, recovery_s: float = 11.0) -> float:
	if lane_id == "" or not _wariness.has(lane_id):
		return 0.0
	var entry: Dictionary = _wariness[lane_id]
	var dt := maxf(0.0, now_s - float(entry.get("updated_s", now_s)))
	var rate := 1.0 / maxf(1.0, recovery_s)
	var v := maxf(0.0, float(entry.get("value", 0.0)) - dt * rate)
	if v <= 0.0001:
		_wariness.erase(lane_id)
		return 0.0
	return v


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


func spook_multiplier(lane_id: String, now_s: float, penalty_mul: float = 0.5, recovery_s: float = 11.0) -> float:
	var mul := 1.0
	var until: float = float(_spook_until.get(lane_id, -1.0))
	if until > now_s:
		mul = penalty_mul
	var w := get_wariness(lane_id, now_s, recovery_s)
	if w > 0.0:
		var w_mul := lerpf(1.0, penalty_mul, clampf(w, 0.0, 1.0))
		mul = minf(mul, w_mul)
	return maxf(penalty_mul, mul)


func clear() -> void:
	_cast_times.clear()
	_spook_until.clear()
	_wariness.clear()
