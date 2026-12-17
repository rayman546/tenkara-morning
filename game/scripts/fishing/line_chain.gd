extends RefCounted

# Rod + line v2, line half (docs/design/2026-12-16-rod-line-v2.md, section 3a).
# Pure maths, no nodes: a 16-node pinned Verlet/XPBD chain with substepping,
# gravity, air/water drag, slack rest length that shrinks as load rises, a taut
# blend (load 0.5 -> 0.8) toward the exact straight tip->fly segment, and a water
# surface constraint (all nodes but the last two stay above the surface).
# All tunables live in data/rod_line.json ("line" section).

const CFG_PATH := "res://data/rod_line.json"

static var _cached_cfg: Dictionary = {}

var _n: int = 16
var _p: PackedVector3Array = PackedVector3Array()
var _prev: PackedVector3Array = PackedVector3Array()
var _out: PackedVector3Array = PackedVector3Array()


static func load_cfg() -> Dictionary:
	if not _cached_cfg.is_empty():
		return _cached_cfg
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH)) if FileAccess.file_exists(CFG_PATH) else null
	if parsed is Dictionary:
		_cached_cfg = parsed
	return _cached_cfg


static func _line_section() -> Dictionary:
	var line: Variant = load_cfg().get("line", {})
	return line if line is Dictionary else {}


## Pin the chain to the rod tip `a` and the fly `b` along a straight line.
func setup(a: Vector3, b: Vector3) -> void:
	var cfg := _line_section()
	_n = int(cfg.get("nodes", 16))
	_p.resize(_n)
	_prev.resize(_n)
	_out.resize(_n)
	for i in _n:
		var q := a.lerp(b, float(i) / float(_n - 1))
		_p[i] = q
		_prev[i] = q
		_out[i] = q


## Current drawn node positions (ends pinned exactly to the last setup/step anchors).
func points() -> PackedVector3Array:
	return _out


## One frame: substepped constraint solve between anchors `a` (rod tip) and `b`
## (fly), then the taut blend toward the straight segment. `water_y` clamps the
## chain at the surface (nodes at/below it get water drag; all but the last two
## nodes may not pass below it).
func step(dt: float, a: Vector3, b: Vector3, load: float, water_y: float) -> void:
	var cfg := _line_section()
	var substeps: int = int(cfg.get("substeps", 6))
	var iterations: int = int(cfg.get("iterations", 1))
	var slack: float = float(cfg.get("slack", 0.08))
	var taut_from: float = float(cfg.get("taut_from", 0.5))
	var taut_to: float = float(cfg.get("taut_to", 0.8))
	var drag_air: float = float(cfg.get("drag_air", 1.0))
	var drag_water: float = float(cfg.get("drag_water", 3.0))
	var drag_base: float = float(cfg.get("drag_base", 4.0))
	var gravity: float = float(cfg.get("gravity", 9.8))
	var compliance: float = float(cfg.get("compliance", 1e-6))
	if _n < 2:
		return
	if _p.size() != _n:
		setup(a, b)
	var span: float = a.distance_to(b)
	# Slack shrinks to 0 as the load reaches taut_from; taut blend spans
	# taut_from -> taut_to so load >= taut_to draws exactly straight.
	var slack_eff := slack * clampf((taut_from - load) / taut_from, 0.0, 1.0)
	var rest_seg: float = span * (1.0 + slack_eff) / float(_n - 1)
	var taut: float = clampf((load - taut_from) / maxf(taut_to - taut_from, 1e-6), 0.0, 1.0)
	var h: float = dt / float(substeps) if substeps > 0 else dt
	# XPBD compliance (line.compliance): alpha~ = C / h^2; larger alpha~ softens
	# each distance constraint. With alpha~ = 0 the solve reduces to the plain
	# equal-weight split below.
	var alpha_t: float = compliance / (h * h) if h > 1e-9 else 0.0
	var damp_air := exp(-drag_base * drag_air * h)
	var damp_water := exp(-drag_base * drag_water * h)
	var g_step := gravity * h * h
	for _s in substeps:
		for i in range(1, _n - 1):
			var v := _p[i] - _prev[i]
			_prev[i] = _p[i]
			var damp := damp_water if _p[i].y <= water_y else damp_air
			_p[i] += v * damp + Vector3(0.0, -g_step, 0.0)
		for _it in iterations:
			for i in _n - 1:
				var d := _p[i + 1] - _p[i]
				var dist := d.length()
				if dist < 1e-9:
					continue
				var diff := (dist - rest_seg) / dist
				var i0_fixed := i == 0
				var i1_fixed := i + 1 == _n - 1
				if i0_fixed and i1_fixed:
					continue
				var w0 := 0.0 if i0_fixed else 1.0
				var w1 := 0.0 if i1_fixed else 1.0
				var wden := w0 + w1 + alpha_t
				if i0_fixed:
					_p[i + 1] -= d * (diff * (w1 / wden))
				elif i1_fixed:
					_p[i] += d * (diff * (w0 / wden))
				else:
					_p[i] += d * (diff * (w0 / wden))
					_p[i + 1] -= d * (diff * (w1 / wden))
			for i in range(_n - 2):
				if _p[i].y < water_y:
					_p[i].y = water_y
					# Kill any vertical velocity the clamp would otherwise inject.
					_prev[i].y = water_y
		_p[0] = a
		_p[_n - 1] = b
	for i in _n:
		if taut >= 1.0:
			_out[i] = a.lerp(b, float(i) / float(_n - 1))
		else:
			_out[i] = _p[i].lerp(a.lerp(b, float(i) / float(_n - 1)), taut)
	# The water rule holds on the DRAWN line too: the taut blend can pull nodes
	# under the surface when the fly/fish is submerged (all but the last two).
	for i in _n - 2:
		if _out[i].y < water_y:
			_out[i].y = water_y
	_out[0] = a
	_out[_n - 1] = b