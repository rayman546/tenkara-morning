class_name FishingCast
extends RefCounted

var _wariness: Dictionary = {}


func add_wariness(lane_id: String, amount: float, now_s: float, recovery_s: float = 11.0) -> void:
	if lane_id == "" or amount <= 0.0:
		return
	var cur := get_wariness(lane_id, now_s, recovery_s)
	# Recovery lives on the lane entry and never shrinks: a later short recovery
	# (recast splash, sasoi pulse) must not truncate an existing long window
	# (e.g. the 90 s hook-slip spook).
	var prev_recovery := recovery_s
	var entry: Dictionary = _wariness.get(lane_id, {})
	if entry.has("recovery_s"):
		prev_recovery = float(entry["recovery_s"])
	_wariness[lane_id] = {
		"value": clampf(cur + amount, 0.0, 1.0),
		"updated_s": now_s,
		"recovery_s": maxf(maxf(1.0, prev_recovery), maxf(1.0, recovery_s)),
	}


func get_wariness(lane_id: String, now_s: float, recovery_s: float = 11.0) -> float:
	if lane_id == "" or not _wariness.has(lane_id):
		return 0.0
	var entry: Dictionary = _wariness[lane_id]
	var dt := maxf(0.0, now_s - float(entry.get("updated_s", now_s)))
	var rate := 1.0 / maxf(1.0, float(entry.get("recovery_s", recovery_s)))
	var v := maxf(0.0, float(entry.get("value", 0.0)) - dt * rate)
	if v <= 0.0001:
		_wariness.erase(lane_id)
		return 0.0
	return v


func spook_multiplier(lane_id: String, now_s: float, penalty_mul: float = 0.5, recovery_s: float = 11.0) -> float:
	var w := get_wariness(lane_id, now_s, recovery_s)
	if w <= 0.0:
		return 1.0
	return maxf(penalty_mul, lerpf(1.0, penalty_mul, clampf(w, 0.0, 1.0)))


func clear() -> void:
	_wariness.clear()
