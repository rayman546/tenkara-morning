class_name CameraZones
extends RefCounted
## Per-area camera yaw zones: boxes in the world (x/z, optional y) that each carry a camera yaw
## (degrees) and a blend time. Moving between zones eases the camera yaw with a smoothstep; a
## hysteresis dead band around the active zone stops flicker while the player stands on an edge.
## Godot Y-up, yaw = 0 puts the camera at +Z looking toward -Z.

const DEFAULT_BLEND_S := 0.45
const DEFAULT_HYSTERESIS_M := 0.25

var default_yaw_deg := 0.0
var current_yaw_deg := 0.0
var target_yaw_deg := 0.0
var active_zone_index := -1
var hysteresis_m := DEFAULT_HYSTERESIS_M

var _blend_start_yaw := 0.0
var _blend_elapsed := 0.0
var _blend_duration := DEFAULT_BLEND_S
var _zones: Array[Dictionary] = []


## Builds a CameraZones from an area dictionary: "camera_zones" (list), "camera_default_yaw_deg"
## and "camera_zone_hysteresis_m". Each zone is {center, size} or {min, max}, 2D [x, z] or
## 3D [x, y, z] (a 2D box spans y in [-100, 100]), with yaw_deg, blend_s and an optional id.
static func from_area(area: Dictionary) -> CameraZones:
	var cz := CameraZones.new()
	cz.default_yaw_deg = float(area.get("camera_default_yaw_deg", 0.0))
	cz.hysteresis_m = float(area.get("camera_zone_hysteresis_m", DEFAULT_HYSTERESIS_M))
	for z in area.get("camera_zones", []):
		if typeof(z) != TYPE_DICTIONARY:
			push_warning("CameraZones: ignoring non-dictionary zone entry")
			continue
		var parsed := _parse_zone(z)
		if parsed.is_empty():
			push_warning("CameraZones: zone needs center/size or min/max: %s" % str(z))
			continue
		cz._zones.append(parsed)
	cz.current_yaw_deg = cz.default_yaw_deg
	cz.target_yaw_deg = cz.default_yaw_deg
	cz._blend_start_yaw = cz.default_yaw_deg
	return cz


## [Vector3, is3d, ok]: 3D arrays give y as-is; 2D [x, z] arrays use the passed y default.
static func _parse_vec(v: Variant, y: float) -> Array:
	if typeof(v) != TYPE_ARRAY:
		return [Vector3.INF, false, false]
	var a: Array = v
	if a.size() == 2:
		return [Vector3(float(a[0]), y, float(a[1])), false, true]
	if a.size() == 3:
		return [Vector3(float(a[0]), float(a[1]), float(a[2])), true, true]
	return [Vector3.INF, false, false]


static func _parse_zone(z: Dictionary) -> Dictionary:
	var lo := Vector3.INF
	var hi := Vector3.INF
	if z.has("center") and z.has("size"):
		var c := _parse_vec(z["center"], 0.0)
		var s := _parse_vec(z["size"], 0.0)
		if not (bool(c[2]) and bool(s[2])):
			return {}
		lo = c[0] - s[0] * 0.5
		hi = c[0] + s[0] * 0.5
		if not (bool(c[1]) and bool(s[1])):
			# A 2D center/size does not say anything about y: span the full height band.
			lo.y = -100.0
			hi.y = 100.0
	elif z.has("min") and z.has("max"):
		var mn := _parse_vec(z["min"], -100.0)
		var mx := _parse_vec(z["max"], 100.0)
		if not (bool(mn[2]) and bool(mx[2])):
			return {}
		lo = mn[0]
		hi = mx[0]
	else:
		return {}
	return {
		"min": lo,
		"max": hi,
		"yaw_deg": float(z.get("yaw_deg", 0.0)),
		"blend_s": float(z.get("blend_s", DEFAULT_BLEND_S)),
		"id": z.get("id", ""),
	}


## True when pos lies inside the zone's box expanded by pad on every side.
func _box_contains(z: Dictionary, pos: Vector3, pad: float) -> bool:
	var lo: Vector3 = z["min"]
	var hi: Vector3 = z["max"]
	return pos.x >= lo.x - pad and pos.x <= hi.x + pad \
		and pos.y >= lo.y - pad and pos.y <= hi.y + pad \
		and pos.z >= lo.z - pad and pos.z <= hi.z + pad


## The zone index for pos: first a different zone it is strictly inside (so crossing edges wins),
## else stay in the active zone while within the hysteresis dead band, else any zone it is
## strictly inside, else -1.
func _pick_zone(pos: Vector3) -> int:
	for i in _zones.size():
		if i != active_zone_index and _box_contains(_zones[i], pos, 0.0):
			return i
	if active_zone_index >= 0 and active_zone_index < _zones.size() \
			and _box_contains(_zones[active_zone_index], pos, hysteresis_m):
		return active_zone_index
	for i in _zones.size():
		if _box_contains(_zones[i], pos, 0.0):
			return i
	return -1


func _zone_yaw(idx: int) -> float:
	if idx >= 0 and idx < _zones.size():
		return float(_zones[idx]["yaw_deg"])
	return default_yaw_deg


func _zone_blend_s(idx: int) -> float:
	if idx >= 0 and idx < _zones.size():
		return float(_zones[idx]["blend_s"])
	return DEFAULT_BLEND_S


## Jumps straight to the zone (or the default yaw) at pos with no blend. Returns the yaw in degrees.
func snap_to_position(pos: Vector3) -> float:
	active_zone_index = _pick_zone(pos)
	current_yaw_deg = _zone_yaw(active_zone_index)
	target_yaw_deg = current_yaw_deg
	_blend_start_yaw = current_yaw_deg
	_blend_duration = maxf(0.001, _zone_blend_s(active_zone_index))
	_blend_elapsed = _blend_duration
	return current_yaw_deg


## Advances the blend toward the zone at pos and returns the current camera yaw in degrees.
func update(pos: Vector3, delta: float) -> float:
	var idx := _pick_zone(pos)
	if idx != active_zone_index:
		var old_idx := active_zone_index
		active_zone_index = idx
		target_yaw_deg = _zone_yaw(idx)
		# Leaving to no zone keeps the exited zone's blend time; entering uses the entered zone's.
		_blend_duration = maxf(0.001, _zone_blend_s(old_idx) if idx < 0 else _zone_blend_s(idx))
		_blend_start_yaw = current_yaw_deg
		_blend_elapsed = 0.0
	_blend_elapsed += delta
	var t := clampf(_blend_elapsed / _blend_duration, 0.0, 1.0)
	var s := t * t * (3.0 - 2.0 * t)
	var diff := rad_to_deg(angle_difference(deg_to_rad(_blend_start_yaw), deg_to_rad(target_yaw_deg)))
	current_yaw_deg = _blend_start_yaw + diff * s
	return current_yaw_deg


func current_yaw_rad() -> float:
	return deg_to_rad(current_yaw_deg)


## Maps a screen-space input direction (x right, y down) into world x/z for the given camera yaw.
static func screen_input_to_world(v: Vector2, yaw_rad: float) -> Vector2:
	return Vector2(v.x * cos(yaw_rad) + v.y * sin(yaw_rad), -v.x * sin(yaw_rad) + v.y * cos(yaw_rad))


## Maps a world x/z direction back into screen space (inverse of screen_input_to_world).
static func world_to_screen(v: Vector2, yaw_rad: float) -> Vector2:
	return Vector2(v.x * cos(yaw_rad) - v.y * sin(yaw_rad), v.x * sin(yaw_rad) + v.y * cos(yaw_rad))