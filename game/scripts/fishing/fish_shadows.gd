class_name FishShadows
extends RefCounted
# Fish shadow model: pure logic, no scene tree. Shadows are real fish drawn from the ecology:
# 1-3 per lane (count from lane data, default 2, never zero), seeded and reproducible, size
# skewed small (min + (max-min)*r^2.5), shadow length monotonic in real length. kept() refills
# after 2 game hours, except a lane's last fish which returns after 11 s. Scare hides fish.

const DEFAULT_COUNT := 2
const MIN_COUNT := 1
const MAX_COUNT := 3
const LAST_FISH_REFILL_S := 11.0
const REFILL_GAME_HOURS := 2.0
const WANDER_SPEED_M := 0.12

var _rng := RandomNumberGenerator.new()
var _lanes: Array = []  # {id: String, points: Array[Vector2], width: float, count: int}
var _species_by_id: Dictionary = {}
var _picker := Callable()
var _shadows: Array = []  # {id, lane_id, species_id, length_cm, pos, dir, visible}
var _scare_left: Dictionary = {}  # fish id -> seconds of scare remaining
var _refills: Array = []  # {lane_id: String, seconds_left: float (-1 = unused), hours_left: float (-1 = unused)}
var _next_id := 1
var _hour_acc := 0.0


static func shadow_length_m(length_cm: float) -> float:
	return 0.10 + 1.15 * length_cm / 100.0


func setup(area: Dictionary, species_by_id: Dictionary, picker: Callable, seed_val: int) -> void:
	_rng.seed = seed_val
	_species_by_id = species_by_id
	_picker = picker
	_lanes.clear()
	_shadows.clear()
	_scare_left.clear()
	_refills.clear()
	_next_id = 1
	_hour_acc = 0.0
	for lane in area.get("lanes", []):
		_lanes.append({
			"id": str(lane.get("id", "")),
			"points": _lane_points(lane),
			"width": float(lane.get("width", 1.0)),
			"count": clampi(int(lane.get("shadows", DEFAULT_COUNT)), MIN_COUNT, MAX_COUNT),
		})
	for lane in _lanes:
		for i in int(lane["count"]):
			_spawn(str(lane["id"]))


func shadows() -> Array:
	return _shadows


func roll_length(species: Dictionary) -> float:
	var min_cm := float(species.get("min_cm", 0.0))
	var max_cm := float(species.get("max_cm", min_cm))
	var r := _rng.randf()
	return snappedf(min_cm + (max_cm - min_cm) * pow(r, 2.5), 0.1)


func nearest(pos: Vector3, radius: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := radius
	for s in _shadows:
		if not bool(s["visible"]):
			continue
		var p: Vector3 = s["pos"]
		var d := Vector2(pos.x - p.x, pos.z - p.z).length()
		if d <= best_d:
			best_d = d
			best = s
	return best


func scare(id: int, seconds: float) -> void:
	for s in _shadows:
		if int(s["id"]) == id:
			_scare_left[id] = maxf(float(_scare_left.get(id, 0.0)), seconds)
			s["visible"] = false
			return


func scare_near(pos: Vector3, radius: float, seconds: float) -> void:
	for s in _shadows:
		var p: Vector3 = s["pos"]
		var d := Vector2(pos.x - p.x, pos.z - p.z).length()
		if d <= radius:
			scare(int(s["id"]), seconds)


func kept(id: int) -> void:
	for i in range(_shadows.size() - 1, -1, -1):
		var s: Dictionary = _shadows[i]
		if int(s["id"]) != id:
			continue
		var lane_id := str(s["lane_id"])
		var remaining := 0
		for other in _shadows:
			if int(other["id"]) != id and str(other["lane_id"]) == lane_id:
				remaining += 1
		_shadows.remove_at(i)
		_scare_left.erase(id)
		if remaining == 0:
			_refills.append({"lane_id": lane_id, "seconds_left": LAST_FISH_REFILL_S, "hours_left": -1.0})
		else:
			_refills.append({"lane_id": lane_id, "seconds_left": -1.0, "hours_left": REFILL_GAME_HOURS})
		return


func step(dt_seconds: float, dt_game_hours: float) -> void:
	if dt_seconds <= 0.0 and dt_game_hours <= 0.0:
		return
	# Scares tick down and end.
	var expired: Array = []
	for id in _scare_left.keys():
		var left := float(_scare_left[id]) - dt_seconds
		if left <= 0.0:
			expired.append(id)
		else:
			_scare_left[id] = left
	for id in expired:
		_scare_left.erase(id)
	for s in _shadows:
		s["visible"] = not _scare_left.has(int(s["id"]))
	# Wander slowly inside the lane.
	for s in _shadows:
		_wander(s, dt_seconds)
	# Refill kept spots.
	_tick_refills(dt_seconds, dt_game_hours)
	# One visible fish is re-rolled per game hour so the mix follows time of day.
	_hour_acc += dt_game_hours
	while _hour_acc >= 1.0:
		_hour_acc -= 1.0
		_reroll_one()


func _spawn(lane_id: String) -> void:
	var lane := _lane_of(lane_id)
	if lane.is_empty():
		return
	var sp_id := str(_picker.call(lane_id)) if _picker.is_valid() else ""
	var length_cm := 10.0
	if _species_by_id.has(sp_id):
		length_cm = roll_length(_species_by_id[sp_id])
	var heading := _rng.randf() * TAU
	_shadows.append({
		"id": _next_id,
		"lane_id": lane_id,
		"species_id": sp_id,
		"length_cm": length_cm,
		"pos": _random_point_in_lane(lane),
		"dir": Vector3(cos(heading), 0.0, sin(heading)),
		"visible": true,
	})
	_next_id += 1


func _wander(s: Dictionary, dt: float) -> void:
	if dt <= 0.0:
		return
	var lane := _lane_of(str(s["lane_id"]))
	if lane.is_empty():
		return
	var dir: Vector3 = s["dir"]
	dir = dir.rotated(Vector3.UP, _rng.randf_range(-1.0, 1.0) * dt)
	if dir.length_squared() < 0.0001:
		dir = Vector3(1.0, 0.0, 0.0)
	dir = dir.normalized()
	var pos: Vector3 = s["pos"]
	pos += dir * (WANDER_SPEED_M * dt)
	var half_w := float(lane["width"]) * 0.5
	var projected := _project_to_lane(Vector2(pos.x, pos.z), lane)
	var offset := Vector2(pos.x, pos.z) - projected
	if offset.length() > half_w:
		offset = offset.normalized() * half_w
		pos.x = projected.x + offset.x
		pos.z = projected.y + offset.y
	s["pos"] = pos
	s["dir"] = dir


func _tick_refills(dt_seconds: float, dt_game_hours: float) -> void:
	var done: Array = []
	for i in _refills.size():
		var rec: Dictionary = _refills[i]
		if float(rec["seconds_left"]) >= 0.0:
			rec["seconds_left"] = float(rec["seconds_left"]) - dt_seconds
			if float(rec["seconds_left"]) <= 0.0:
				done.append(i)
		if float(rec["hours_left"]) >= 0.0:
			rec["hours_left"] = float(rec["hours_left"]) - dt_game_hours
			if float(rec["hours_left"]) <= 0.0:
				done.append(i)
	for i in done:
		var rec: Dictionary = _refills[i]
		_refills.remove_at(i)
		_spawn(str(rec["lane_id"]))


func _reroll_one() -> void:
	var candidates: Array = []
	for s in _shadows:
		if bool(s["visible"]):
			candidates.append(int(s["id"]))
	if candidates.is_empty():
		return
	var id: int = candidates[_rng.randi_range(0, candidates.size() - 1)]
	for s in _shadows:
		if int(s["id"]) != id:
			continue
		var lane_id := str(s["lane_id"])
		var sp_id := str(_picker.call(lane_id)) if _picker.is_valid() else str(s["species_id"])
		s["species_id"] = sp_id
		if _species_by_id.has(sp_id):
			s["length_cm"] = roll_length(_species_by_id[sp_id])
		return


func _lane_of(lane_id: String) -> Dictionary:
	for lane in _lanes:
		if str(lane["id"]) == lane_id:
			return lane
	return {}


func _lane_points(lane: Dictionary) -> Array:
	var out: Array = []
	for p in lane.get("points", []):
		out.append(Vector2(float(p[0]), float(p[1])))
	return out


func _project_to_lane(p: Vector2, lane: Dictionary) -> Vector2:
	var pts: Array = lane["points"]
	if pts.is_empty():
		return p
	if pts.size() == 1:
		return pts[0]
	var best: Vector2 = pts[0]
	var best_d := 1e18
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := 0.0
		if ab.length_squared() > 0.0:
			t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var q := a + ab * t
		var d := p.distance_squared_to(q)
		if d < best_d:
			best_d = d
			best = q
	return best


func _random_point_in_lane(lane: Dictionary) -> Vector3:
	var pts: Array = lane["points"]
	var half_w := float(lane["width"]) * 0.5
	if pts.is_empty():
		return Vector3.ZERO
	if pts.size() == 1:
		var p0: Vector2 = pts[0]
		return Vector3(p0.x, 0.0, p0.y)
	var total := 0.0
	for i in range(pts.size() - 1):
		total += (pts[i] as Vector2).distance_to(pts[i + 1] as Vector2)
	if total <= 0.0:
		var first: Vector2 = pts[0]
		return Vector3(first.x, 0.0, first.y)
	var r := _rng.randf() * total
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	for i in range(pts.size() - 1):
		var seg := (pts[i] as Vector2).distance_to(pts[i + 1] as Vector2)
		if r <= seg:
			a = pts[i]
			b = pts[i + 1]
			break
		r -= seg
	var base: Vector2 = (a as Vector2).lerp(b as Vector2, _rng.randf())
	var dir := (b as Vector2) - (a as Vector2)
	var perp := Vector2(-dir.y, dir.x)
	if perp.length_squared() > 0.0:
		perp = perp.normalized()
	else:
		perp = Vector2.RIGHT
	var offset := _rng.randf_range(-half_w * 0.8, half_w * 0.8)
	return Vector3(base.x + perp.x * offset, 0.0, base.y + perp.y * offset)