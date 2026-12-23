class_name AreaGeo
extends RefCounted
# Pure height/geometry helper for one area: the terrain height grid (tenkara-heightmap-1 json from
# tools/terrain-bake), water bodies and the walking rules that use both. No scene nodes, no physics:
# headless simulations use this too. GODOT axes: x right (downstream), y up, z toward the camera.

const DEFAULT_TUNING := {
	"geo_max_step": 0.12,
	"geo_max_slope_deg": 30.0,
	"geo_wade_max_depth": 0.55,
	"geo_probe": 0.25,
}
# The 8 compass directions (4 cardinal + 4 diagonal, unit length) used by the
# escape-only-when-trapped gate and target check in _escape_step.
const DIRS8_COMPASS: Array[Vector2] = [
	Vector2(1.0, 0.0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, -1.0),
	Vector2(0.7071067811865476, 0.7071067811865476), Vector2(0.7071067811865476, -0.7071067811865476),
	Vector2(-0.7071067811865476, 0.7071067811865476), Vector2(-0.7071067811865476, -0.7071067811865476),
]

var _has_terrain: bool = false
var _x0: float = 0.0
var _z0: float = 0.0
var _cell: float = 1.0
var _nx: int = 0
var _nz: int = 0
var _h := PackedFloat32Array()  # _h[iz * nx + ix], NAN for null (no ground)

var _waters: Array = []  # parsed bodies with min_x/max_x/min_z/max_z and level or level_x
var _old_water: Dictionary = {}  # the old "water" box: pos, size
var _bounds: Dictionary = {}  # area "bounds": min_x/max_x/min_z/max_z (the walkable bank)
var _wade_bounds: Dictionary = {}  # area "wade_bounds": the shallow strip, when there is no terrain

var _bridges: Array = []  # walkable bridge decks: pos [x,y,z], rot_y (deg), length, width, deck_height, ramp_len
var _decks: Array = []  # walkable raised decks/platforms: min_x/max_x/min_z/max_z and top_y (interiors, no heightmap)

var _max_step: float = 0.12
var _max_slope_deg: float = 30.0
var _wade_max_depth: float = 0.55
var _probe: float = 0.25


static func for_area(area: Dictionary, tuning: Dictionary = {}) -> AreaGeo:
	var geo := AreaGeo.new()
	geo._apply_tuning(tuning)
	geo._load_terrain(area.get("terrain", {}))
	geo._load_waters(area)
	var b: Variant = area.get("bounds", {})
	if b is Dictionary:
		geo._bounds = b as Dictionary
	var wb: Variant = area.get("wade_bounds", {})
	if wb is Dictionary:
		geo._wade_bounds = wb as Dictionary
	var bridges: Variant = area.get("bridges", [])
	if bridges is Array:
		for raw in bridges as Array:
			if raw is Dictionary:
				geo._bridges.append(raw as Dictionary)
	if area.has("max_step_m"):
		geo._max_step = float(area["max_step_m"])
	var decks: Variant = area.get("decks", [])
	if decks is Array:
		for raw in decks as Array:
			if raw is Dictionary:
				geo._decks.append(raw as Dictionary)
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


func has_walkable_surfaces() -> bool:
	return _has_terrain or not _decks.is_empty() or not _bridges.is_empty()


func _bridge_y(x: float, z: float) -> float:
	# Height of a walkable bridge deck under (x, z), NAN when off every bridge.
	if _bridges.is_empty():
		return NAN
	if not is_finite(x) or not is_finite(z):
		return NAN
	for raw in _bridges:
		var b := raw as Dictionary
		var pos: Array = b.get("pos", [])
		if pos.size() < 3:
			continue
		var bx := float(pos[0])
		var by := float(pos[1])
		var bz := float(pos[2])
		var rot := -deg_to_rad(float(b.get("rot_y", 0.0)))
		var length := float(b.get("length", 6.02))
		var width := float(b.get("width", 1.7))
		var deck_height := float(b.get("deck_height", 0.28))
		var ramp_len := float(b.get("ramp_len", 1.3))
		var dx := x - bx
		var dz := z - bz
		var lx := dx * cos(rot) + dz * sin(rot)
		var lz := -dx * sin(rot) + dz * cos(rot)
		if absf(lx) > width * 0.5 or absf(lz) > length * 0.5:
			continue
		var dist_from_end := (length * 0.5) - absf(lz)
		var ramp_t := clampf(dist_from_end / maxf(0.01, ramp_len), 0.0, 1.0)
		return by + deck_height * ramp_t
	return NAN


func _deck_y(x: float, z: float) -> float:
	# Height of the highest walkable raised deck under (x, z), NAN when off every deck.
	if _decks.is_empty():
		return NAN
	if not is_finite(x) or not is_finite(z):
		return NAN
	var best := NAN
	for raw in _decks:
		var d := raw as Dictionary
		var bounds := _deck_bounds(d)
		if x < float(bounds[0]) or x > float(bounds[1]) or z < float(bounds[2]) or z > float(bounds[3]):
			continue
		var top_y := _deck_top_y(d)
		if is_finite(top_y) and (is_nan(best) or top_y > best):
			best = top_y
	return best


static func _deck_bounds(d: Dictionary) -> Array:
	# [min_x, max_x, min_z, max_z] from an explicit rect or from pos + size.
	var pos: Array = d.get("pos", [])
	var size: Array = d.get("size", [])
	if pos.size() >= 3 and size.size() >= 3 and not d.has("min_x"):
		var hx := float(size[0]) * 0.5
		var hz := float(size[2]) * 0.5
		return [float(pos[0]) - hx, float(pos[0]) + hx, float(pos[2]) - hz, float(pos[2]) + hz]
	return [
		float(d.get("min_x", 0.0)), float(d.get("max_x", 0.0)),
		float(d.get("min_z", 0.0)), float(d.get("max_z", 0.0)),
	]


static func _deck_top_y(d: Dictionary) -> float:
	if d.has("top_y"):
		return float(d["top_y"])
	var pos: Array = d.get("pos", [])
	var size: Array = d.get("size", [])
	if pos.size() >= 3 and size.size() >= 3:
		return float(pos[1]) + float(size[1]) * 0.5
	return NAN


func ground_y(x: float, z: float) -> float:
	var bridge_y := _bridge_y(x, z)
	if is_finite(bridge_y):
		return bridge_y  # a walkable deck overrides the terrain (and sunken pond bed) beneath it
	var deck_y := _deck_y(x, z)
	if is_finite(deck_y):
		return deck_y  # a walkable raised deck overrides the floor beneath it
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
	if is_finite(_bridge_y(x, z)):
		return 0.0  # dry bridge deck: never wades or blocks on the deep water underneath
	var level := water_level(x, z)
	if is_nan(level):
		return 0.0
	return level - ground_y(x, z)


# Topher's wade rule (2026-12-12): every water feature must have bank-connected wadeable
# shallows (0.05 < depth <= geo_wade_max_depth) reachable from the spawn through cells that
# a wader can step through (depth <= geo_wade_max_depth, no cliff bigger than _max_step + slope).
func wadeable_summary(spawn: Vector3) -> Dictionary:
	if _has_terrain:
		return _wadeable_summary_terrain(spawn)
	if _wade_bounds.is_empty() or _old_water.is_empty():
		return {"wadeable_cells": 0, "reachable_wadeable_cells": 0, "max_wade_depth": 0.0}
	var wb := _box_of_rect(_wade_bounds)
	if not _xz_touch(wb, _box_of_old_water()) or not _xz_touch(wb, _box_of_rect(_bounds)):
		return {"wadeable_cells": 0, "reachable_wadeable_cells": 0, "max_wade_depth": 0.0}
	return {
		"wadeable_cells": 1,
		"reachable_wadeable_cells": 1,
		"max_wade_depth": minf(0.38, _wade_max_depth),
	}


func _wadeable_summary_terrain(spawn: Vector3) -> Dictionary:
	var total := 0
	for iz in _nz:
		for ix in _nx:
			var d := _cell_depth(ix, iz)
			if d > 0.05 and d <= _wade_max_depth:
				total += 1
	var start_ix := clampi(int(floor((spawn.x - _x0) / _cell)), 0, maxi(_nx - 1, 0))
	var start_iz := clampi(int(floor((spawn.z - _z0) / _cell)), 0, maxi(_nz - 1, 0))
	var visited := PackedByteArray()
	visited.resize(_nx * _nz)
	var frontier: Array[int] = [start_iz * _nx + start_ix]
	visited[start_iz * _nx + start_ix] = 1
	var max_rise := _max_step + tan(deg_to_rad(_max_slope_deg)) * _cell
	var reachable := 0
	var max_depth := 0.0
	while not frontier.is_empty():
		var cur: int = frontier[frontier.size() - 1]
		frontier.pop_back()
		var cur_ix := cur % _nx
		var cur_iz := cur / _nx
		var d_cur := _cell_depth(cur_ix, cur_iz)
		if d_cur > 0.05 and d_cur <= _wade_max_depth:
			reachable += 1
			max_depth = maxf(max_depth, d_cur)
		var gy_cur := _h[cur]
		for dir in 4:
			var n_ix := cur_ix + (1 if dir == 0 else -1 if dir == 1 else 0)
			var n_iz := cur_iz + (1 if dir == 2 else -1 if dir == 3 else 0)
			if n_ix < 0 or n_iz < 0 or n_ix >= _nx or n_iz >= _nz:
				continue
			var n := n_iz * _nx + n_ix
			if visited[n] != 0:
				continue
			var gy_next := _h[n]
			if is_nan(gy_next):
				continue
			if is_finite(gy_cur) and absf(gy_next - gy_cur) > max_rise:
				continue
			var d_next := _cell_depth(n_ix, n_iz)
			if is_nan(d_next) or d_next > _wade_max_depth:
				continue
			visited[n] = 1
			frontier.push_back(n)
	return {
		"wadeable_cells": total,
		"reachable_wadeable_cells": reachable,
		"max_wade_depth": max_depth,
	}


func _cell_depth(ix: int, iz: int) -> float:
	# Sample the grid node (ix, iz), not the cell centre: a water body's edge cell would
	# otherwise measure a bilinear ramp against the bank node and invent shallow cells.
	return depth(_x0 + float(ix) * _cell, _z0 + float(iz) * _cell)


static func _box_of_rect(r: Dictionary) -> Array:
	if r.is_empty():
		return [0.0, -1.0, 0.0, -1.0]  # empty box: touches nothing
	return [
		float(r.get("min_x", 0.0)), float(r.get("max_x", 0.0)),
		float(r.get("min_z", 0.0)), float(r.get("max_z", 0.0)),
	]


func _box_of_old_water() -> Array:
	var pos: Array = _old_water.get("pos", [0.0, 0.0, 0.0])
	var size: Array = _old_water.get("size", [0.0, 0.0, 0.0])
	var hx := float(size[0]) * 0.5
	var hz := float(size[2]) * 0.5
	return [float(pos[0]) - hx, float(pos[0]) + hx, float(pos[2]) - hz, float(pos[2]) + hz]


static func _xz_touch(a: Array, b: Array) -> bool:
	return a[0] <= b[1] and b[0] <= a[1] and a[2] <= b[3] and b[2] <= a[3]


func move(from: Vector3, step: Vector2) -> Vector3:
	if not _has_terrain and _decks.is_empty() and _bridges.is_empty():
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
	return _escape_step(from, step)


func _escape_step(from: Vector3, pressed: Vector2) -> Vector3:
	# Stuck-escape, only for true traps (escape-only-when-trapped job). move() only
	# tried the requested step (whole / x part / z part), so the old guard ("no
	# cardinal move at _max_step") let this fire at ordinary walls: the 0.25 m slope
	# probe can block every axis step while a legal diagonal 0.05 m move exists, and
	# the angler then hopped 0.12 m sideways in an unrelated direction every frame.
	# Now the escape requires _try_step to fail for all 8 compass directions at BOTH
	# the frame step and _max_step (a true trap), and it steps in the pressed
	# direction (or its x / z part) only — never an unrelated one — to a place from
	# which at least one normal move works, never across a rise > 1.0 m, out of
	# bounds, or into water deeper than geo_wade_max_depth. The 30 degree slope
	# limit is lifted for this one step; NaN ground still blocks it. The check runs
	# only after a fully blocked move, so ordinary walks pay nothing.
	var flen := pressed.length()
	if flen <= 0.0:
		return from
	for d in DIRS8_COMPASS:
		if _try_step(from, d * flen) != null:
			return from  # a normal move exists; this is a refusal, not a trap
		if _try_step(from, d * _max_step) != null:
			return from
	var gy_from := ground_y(from.x, from.z)
	var cands: Array[Vector2] = [pressed, Vector2(pressed.x, 0.0), Vector2(0.0, pressed.y)]
	for s in cands:
		if is_zero_approx(s.x) and is_zero_approx(s.y):
			continue
		var target := Vector2(from.x, from.z) + s
		if not _bounds.is_empty():
			if target.x < float(_bounds.get("min_x", -1.0e18)) or target.x > float(_bounds.get("max_x", 1.0e18)) \
					or target.y < float(_bounds.get("min_z", -1.0e18)) or target.y > float(_bounds.get("max_z", 1.0e18)):
				continue
		var gy_t := ground_y(target.x, target.y)
		if is_nan(gy_t):
			continue
		if is_finite(gy_from) and gy_t - gy_from > 1.0:
			continue
		if depth(target.x, target.y) > _wade_max_depth:
			continue
		var dest := Vector3(target.x, gy_t, target.y)
		if not _has_normal_move(dest, flen):
			continue
		return dest
	return from


func _has_normal_move(from: Vector3, flen: float) -> bool:
	# At least one ordinary move works from `from` (8 compass directions at the
	# frame step and at _max_step) — the escape target must not re-trap the angler.
	for d in DIRS8_COMPASS:
		if _try_step(from, d * flen) != null:
			return true
		if _try_step(from, d * _max_step) != null:
			return true
	return false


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