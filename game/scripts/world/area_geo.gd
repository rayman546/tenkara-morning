class_name AreaGeo
extends RefCounted
# Pure height/geometry helper for one area: the terrain height grid (tenkara-heightmap-1 json from
# tools/terrain-bake), water bodies and the walking rules that use both. No scene nodes, no physics:
# headless simulations use this too. GODOT axes: x right (downstream), y up, z toward the camera.

const DEFAULT_TUNING := {
	"geo_max_step": 0.12,
	"geo_max_slope_deg": 30.0,
	"geo_wade_max_depth": 0.45,
	"geo_probe": 0.25,
}

var _has_terrain: bool = false
var _x0: float = 0.0
var _z0: float = 0.0
var _cell: float = 1.0
var _nx: int = 0
var _nz: int = 0
var _h := PackedFloat32Array()  # _h[iz * nx + ix], NAN for null (no ground)

var _waters: Array = []  # parsed bodies with min_x/max_x/min_z/max_z and level or level_x
var _old_water: Dictionary = {}  # the old "water" box: pos, size

var _max_step: float = 0.12
var _max_slope_deg: float = 30.0
var _wade_max_depth: float = 0.45
var _probe: float = 0.25


static func for_area(area: Dictionary, tuning: Dictionary = {}) -> AreaGeo:
	var geo := AreaGeo.new()
	geo._apply_tuning(tuning)
	geo._load_terrain(area.get("terrain", {}))
	geo._load_waters(area)
	return geo


static func _resolve_tuning(tuning: Dictionary) -> Dictionary:
	if not tuning.is_empty():
		return tuning
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var root := (loop as SceneTree).root
		if root.has_node("Game"):
			var t: Variant = (root.get_node("Game") as Node).get("tuning")
			if t is Dictionary and not (t as Dictionary).is_empty():
				return t as Dictionary
	return DEFAULT_TUNING


func _apply_tuning(tuning: Dictionary) -> void:
	var t := _resolve_tuning(tuning)
	_max_step = float(t.get("geo_max_step", float(DEFAULT_TUNING["geo_max_step"])))
	_max_slope_deg = float(t.get("geo_max_slope_deg", float(DEFAULT_TUNING["geo_max_slope_deg"])))
	_wade_max_depth = float(t.get("geo_wade_max_depth", float(DEFAULT_TUNING["geo_wade_max_depth"])))
	_probe = float(t.get("geo_probe", float(DEFAULT_TUNING["geo_probe"])))


func _load_terrain(terrain: Dictionary) -> void:
	var height_path := str(terrain.get("height", ""))
	if height_path == "":
		return
	var data = DataLoader.load_json(height_path)
	if data == null or not (data is Dictionary):
		push_warning("AreaGeo: bad heightmap " + height_path)
		return
	var d := data as Dictionary
	if str(d.get("format", "")) != "tenkara-heightmap-1":
		push_warning("AreaGeo: unknown heightmap format in " + height_path)
		return
	_x0 = float(d.get("x0", 0.0))
	_z0 = float(d.get("z0", 0.0))
	_cell = float(d.get("cell", 1.0))
	_nx = int(d.get("nx", 0))
	_nz = int(d.get("nz", 0))
	var rows = d.get("h", null)
	if _nx <= 0 or _nz <= 0 or rows == null or not (rows is Array):
		return
	var raw := rows as Array
	if raw.size() != _nz:
		return
	var h := PackedFloat32Array()
	h.resize(_nx * _nz)
	for iz in _nz:
		var row: Variant = raw[iz]
		if row == null or not (row is Array):
			return
		var cells := row as Array
		if cells.size() != _nx:
			return
		for ix in _nx:
			var v: Variant = cells[ix]
			h[iz * _nx + ix] = NAN if v == null else float(v)
	_h = h
	_has_terrain = true


func _load_waters(area: Dictionary) -> void:
	var waters: Variant = area.get("waters", null)
	if waters is Array:
		for raw in waters as Array:
			if raw is Dictionary:
				_waters.append(raw as Dictionary)
		return
	var old: Variant = area.get("water", null)
	if old is Dictionary and not (old as Dictionary).is_empty():
		_old_water = old


func has_terrain() -> bool:
	return _has_terrain


func ground_y(x: float, z: float) -> float:
	if not _has_terrain:
		return 0.0
	if not is_finite(x) or not is_finite(z):
		return NAN
	var fx := (x - _x0) / _cell
	var fz := (z - _z0) / _cell
	if fx < 0.0 or fz < 0.0 or fx > float(_nx - 1) or fz > float(_nz - 1):
		return NAN
	var ix := int(floor(fx))
	var iz := int(floor(fz))
	# On the last row/column: shift back one so ix+1 / iz+1 stay in range (tx / tz clamp to 1).
	if ix == _nx - 1:
		ix = maxi(_nx - 2, 0)
	if iz == _nz - 1:
		iz = maxi(_nz - 2, 0)
	var tx := clampf(fx - float(ix), 0.0, 1.0)
	var tz := clampf(fz - float(iz), 0.0, 1.0)
	var i00 := _h[iz * _nx + ix]
	var i10 := _h[iz * _nx + ix + 1]
	var i01 := _h[(iz + 1) * _nx + ix]
	var i11 := _h[(iz + 1) * _nx + ix + 1]
	if is_nan(i00) or is_nan(i10) or is_nan(i01) or is_nan(i11):
		return NAN
	return lerpf(lerpf(i00, i10, tx), lerpf(i01, i11, tx), tz)


func water_level(x: float, z: float) -> float:
	if _waters.is_empty():
		if _old_water.is_empty():
			return NAN
		var pos: Array = _old_water.get("pos", [0.0, -0.12, -3.5])
		var size: Array = _old_water.get("size", [18.0, 0.14, 6.0])
		var hx := float(size[0]) * 0.5
		var hz := float(size[2]) * 0.5
		if x < float(pos[0]) - hx or x > float(pos[0]) + hx or z < float(pos[2]) - hz or z > float(pos[2]) + hz:
			return NAN
		return -0.04
	for raw in _waters:
		var w := raw as Dictionary
		if not _body_contains(w, x, z):
			continue
		var level := _body_level(w, x)
		if is_finite(level) and level > ground_y(x, z):
			return level
	return NAN


func water_id(x: float, z: float) -> String:
	if _waters.is_empty():
		return "water" if not is_nan(water_level(x, z)) else ""
	for raw in _waters:
		var w := raw as Dictionary
		if not _body_contains(w, x, z):
			continue
		var level := _body_level(w, x)
		if is_finite(level) and level > ground_y(x, z):
			return str(w.get("id", ""))
	return ""


func _body_contains(w: Dictionary, x: float, z: float) -> bool:
	return x >= float(w.get("min_x", 0.0)) and x <= float(w.get("max_x", 0.0)) \
		and z >= float(w.get("min_z", 0.0)) and z <= float(w.get("max_z", 0.0))


func _body_level(w: Dictionary, x: float) -> float:
	var level := float(w.get("level", NAN))
	var level_x: Variant = w.get("level_x", null)
	if level_x is Array and (level_x as Array).size() >= 2:
		var lx: Array = level_x
		var min_x := float(w.get("min_x", 0.0))
		var max_x := float(w.get("max_x", min_x + 1.0))
		var t := 0.5 if is_equal_approx(min_x, max_x) else clampf((x - min_x) / (max_x - min_x), 0.0, 1.0)
		level = lerpf(float(lx[0]), float(lx[1]), t)
	return level


func depth(x: float, z: float) -> float:
	var level := water_level(x, z)
	if is_nan(level):
		return 0.0
	return level - ground_y(x, z)


func move(from: Vector3, step: Vector2) -> Vector3:
	if not _has_terrain:
		return Vector3(from.x + step.x, from.y, from.z + step.y)
	if is_zero_approx(step.x) and is_zero_approx(step.y):
		return from
	var whole: Variant = _try_step(from, step)
	if whole != null:
		return whole as Vector3
	var sx: Variant = _try_step(from, Vector2(step.x, 0.0))
	if sx != null:
		return sx as Vector3
	var sz: Variant = _try_step(from, Vector2(0.0, step.y))
	if sz != null:
		return sz as Vector3
	return from


func _try_step(from: Vector3, step: Vector2) -> Variant:
	if is_zero_approx(step.x) and is_zero_approx(step.y):
		return null
	var target := Vector2(from.x, from.z) + step
	var gy_t := ground_y(target.x, target.y)
	if is_nan(gy_t):
		return null
	var gy_from := ground_y(from.x, from.z)
	if not is_nan(gy_from):
		var length := step.length()
		var l := maxf(length, _probe)
		var probe_point := Vector2(from.x, from.z) + step.normalized() * l
		var gy_p := ground_y(probe_point.x, probe_point.y)
		if is_nan(gy_p):
			return null
		if absf(gy_p - gy_from) > _max_step + tan(deg_to_rad(_max_slope_deg)) * l:
			return null
	if depth(target.x, target.y) > _wade_max_depth:
		return null
	return Vector3(target.x, gy_t, target.y)