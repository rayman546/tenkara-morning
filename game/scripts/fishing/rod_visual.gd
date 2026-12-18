extends RefCounted

# Rod + line v2, rod half (docs/design/2026-12-16-rod-line-v2.md, section 3a).
# Pure maths, no nodes: a load-driven 12-point bend polyline (rod action
# distributes the bend, default 6:4) plus a 1-DOF damped-spring tip offset with
# kick() impulses and an overload tremor. All tunables live in data/rod_line.json
# (bend table knots, action, spring omega/zeta); methods that take a `cfg`
# Dictionary read the "rod" section, methods without one fall back to an
# internally cached copy of the same file.
#
# NEVER spring-lag logic: gameplay keeps reading the unsprung tip
# (area_base._last_rod_tip_world); only the drawn rod/line add this offset.

const CFG_PATH := "res://data/rod_line.json"

static var _cached_cfg: Dictionary = {}

# Spring state (drawn-tip offset), integrated analytically so 60 and 144 fps agree.
var _x: Vector3 = Vector3.ZERO
var _v: Vector3 = Vector3.ZERO
var _t: float = 0.0


static func load_cfg() -> Dictionary:
	if not _cached_cfg.is_empty():
		return _cached_cfg
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH)) if FileAccess.file_exists(CFG_PATH) else null
	if parsed is Dictionary:
		_cached_cfg = parsed
	return _cached_cfg


static func _rod_section(cfg: Dictionary) -> Dictionary:
	var src := cfg if not cfg.is_empty() else load_cfg()
	var rod: Variant = src.get("rod", {})
	return rod if rod is Dictionary else {}


## Tip bend angle (degrees) for a load, piecewise-linear through the bend table.
func tip_bend_deg(load: float, cfg: Dictionary = {}) -> float:
	var rod := _rod_section(cfg)
	var table: Array = rod.get("bend_table", [[0.0, 0.0], [0.3, 15.0], [0.75, 55.0], [1.2, 85.0]])
	if table.size() < 2:
		return 0.0
	var l := clampf(load, float(table[0][0]), float(table[table.size() - 1][0]))
	for i in range(table.size() - 1):
		var a: Array = table[i]
		var b: Array = table[i + 1]
		if l <= float(b[0]):
			var span: float = float(b[0]) - float(a[0])
			var u: float = 0.0 if span <= 1e-9 else (l - float(a[0])) / span
			return lerpf(float(a[1]), float(b[1]), u)
	return float(table[table.size() - 1][1])


## Fraction of the rod that bends: `rod.flex` (Japanese ratio = the BENDING
## fraction, 5:5 -> 0.5, 6:4 -> 0.4, 7:3 -> 0.3) from the equipped rod in
## data/items.json, falling back to `rod.action` in data/rod_line.json (which is
## also a bending fraction: 0.6 is really 4:6, not 6:4) for scenes/rods that do
## not carry one. Each rod's `flex` decides WHERE the same tip angle accumulates
## (r3: "different rods, 6:4, 7:3 ... would have different arcs"); visual only.
static func flex_fraction(rod: Dictionary) -> float:
	var flex: float = float(rod.get("flex", 0.0))
	if flex > 0.0:
		return clampf(flex, 0.05, 0.95)
	return clampf(float(rod.get("action", 0.6)), 0.05, 0.95)


## Bend weight along the rod: the top `flex` fraction bends, the butt stays
## nearly straight. 0 in the butt, 1 at the tip.
static func _action_weight(s: float, action: float) -> float:
	var butt := 1.0 - action
	if s <= butt:
		return 0.0
	return clampf((s - butt) / action, 0.0, 1.0)


## 12-point bend polyline from the hand (r3: docs/design/2026-12-17-playtest-r3.md
## section A, geometry per the reviewer fix-up). `side` is the legacy camera-right
## pressure offset; `butt_dir` is the direction the hand pushes the UNBENT rod
## (steering: rod_angle * rod.butt_lean_deg) and `fish_dir` points from the rod
## toward the fish (magnitude = metres). The fish/droop blend is driven by the
## fish's HORIZONTAL lateral offset h from the butt line (vertical/forward-only
## offsets do NOT move the share), so an edge-on fish stays droop-dominant.
## `length` is the unloaded reach. Pure function: no spring state is added here.
func bend_points(hand: Vector3, fwd: Vector3, up: Vector3, side: Vector3, load: float,
		length: float, cfg: Dictionary = {}, butt_dir: Vector3 = Vector3.ZERO,
		fish_dir: Vector3 = Vector3.ZERO) -> PackedVector3Array:
	var rod := _rod_section(cfg)
	var action: float = flex_fraction(rod)
	var side_gain: float = float(rod.get("side_gain", 0.03))
	var total_rad := deg_to_rad(tip_bend_deg(load, cfg))
	var segs := 11
	var seg_len := length / float(segs)
	var droop := -up if up.length_squared() > 1e-6 else Vector3.DOWN
	# The butt follows the hand: steering replaces the base direction, and it no
	# longer goes into the bend vector (r3 step 1).
	var base_dir := fwd.normalized() if fwd.length_squared() > 1e-6 else Vector3.FORWARD
	if butt_dir.length_squared() > 1e-8:
		base_dir = butt_dir.normalized()
	# Exact rotations (not vector adds) so the accumulated bend equals
	# tip_bend_deg(load) even at 85 deg; normalised action weights only decide
	# WHERE the angle accumulates (a stiff 7:3 keeps most of the butt straight).
	# The bend plane tilts from straight-down droop toward the fish side axis
	# (reviewer fix-up spec (3)): bend direction = normalize(droop * (1 - s) +
	# side_axis * s), one rotation of the SAME total tip_bend_deg(load). s is
	# driven by the fish's horizontal LATERAL offset h from the butt line only
	# (spec (2)): h = 0 (edge-on fish, or fish purely forward/up of the rod)
	# gives s = 0 -- pure droop; |h| grows -> continuously more sideways, up to
	# rod.fish_share at rod.lateral_full_m. Tension is NOT scaled here (the load
	# already scales the TOTAL bend via tip_bend_deg -- no double scaling).
	var fish_share := clampf(float(rod.get("fish_share", 0.92)), 0.0, 1.0)
	var lateral_full_m := maxf(float(rod.get("lateral_full_m", 1.5)), 1e-6)
	var bend_axis := base_dir.cross(droop)
	if bend_axis.length_squared() > 1e-8:
		bend_axis = bend_axis.normalized()
	var fish_share_eff := 0.0
	if fish_dir.length_squared() > 1e-8:
		# side_axis = normalize(butt_dir x UP) flipped toward the fish. (tip-hand)
		# lies along base_dir, which is perpendicular to the horizontal axis, so
		# the tip-to-fish offset dotted with the axis IS h (fish-hand or fish-tip
		# give the same lateral offset).
		var ax := base_dir.cross(Vector3.UP)
		if ax.length_squared() > 1e-8:
			ax = ax.normalized()
			var h := fish_dir.dot(ax)
			fish_share_eff = fish_share * clampf(absf(h) / lateral_full_m, 0.0, 1.0)
			var side_toward_fish := ax if h >= 0.0 else -ax
			var blend := droop * (1.0 - fish_share_eff) + side_toward_fish * fish_share_eff
			var ba := base_dir.cross(blend)
			if ba.length_squared() > 1e-8:
				bend_axis = ba.normalized()
	var side_axis := Vector3.ZERO
	var side_scalar := 0.0
	if side.length_squared() > 1e-8:
		var sa := base_dir.cross(side)
		if sa.length_squared() > 1e-8:
			side_axis = sa.normalized()
			side_scalar = side_gain * side.length()
	var wsum := 0.0
	for i in segs:
		wsum += _action_weight((float(i) + 0.5) / float(segs), action)
	if wsum <= 1e-6:
		wsum = 1.0
	var pts := PackedVector3Array()
	pts.resize(segs + 1)
	pts[0] = hand
	var ang_bend := 0.0
	var ang_side := 0.0
	var p := hand
	for i in segs:
		var u := _action_weight((float(i) + 0.5) / float(segs), action) / wsum
		ang_bend += total_rad * u
		ang_side += side_scalar * u
		var dir := base_dir
		if bend_axis != Vector3.ZERO:
			# One blended droop/fish rotation per segment step: the whole
			# ang_bend accumulates in the blended plane (spec (3)).
			dir = Basis(bend_axis, ang_bend) * dir
		if side_axis != Vector3.ZERO:
			dir = Basis(side_axis, ang_side) * dir
		dir = dir.normalized()
		p += dir * seg_len
		pts[i + 1] = p
	return pts


## Velocity impulse on the drawn tip (hookset whip, surge kick).
func kick(impulse: Vector3) -> void:
	_v += impulse


func reset() -> void:
	_x = Vector3.ZERO
	_v = Vector3.ZERO
	_t = 0.0


## Advance the tip spring by dt and return the drawn-tip offset. Analytic
## underdamped integration: exact, so frame rate cannot change the result.
## Adds a small high-frequency tremor while the load is over-tensioned (> 0.76).
func step(dt: float, load: float, cfg: Dictionary = {}) -> Vector3:
	var rod := _rod_section(cfg)
	var omega: float = float(rod.get("spring_omega", 28.0))
	var zeta: float = float(rod.get("spring_zeta", 0.45))
	# Sub-step at rod.substeps_hz (spec: internally >= 120 Hz, data/rod_line.json).
	# The analytic integration is exact, so n_sub analytic sub-steps equal one
	# step of dt; the loop is the frame-rate-independence guarantee and headroom
	# for a future discrete integrator.
	var substeps_hz: float = float(rod.get("substeps_hz", 240.0))
	var n_sub: int = 1
	if substeps_hz > 0.0:
		n_sub = maxi(1, int(ceil(dt * substeps_hz)))
	var h := dt / float(n_sub)
	for _i in n_sub:
		_t += h
		if omega > 0.0 and zeta < 1.0:
			var wd := omega * sqrt(1.0 - zeta * zeta)
			var decay := exp(-zeta * omega * h)
			var co := cos(wd * h)
			var si := sin(wd * h)
			var c2 := (_v + zeta * omega * _x) / wd
			var nx := decay * (_x * co + c2 * si)
			var nv := decay * (-zeta * omega * (_x * co + c2 * si) + wd * (-_x * si + c2 * co))
			_x = nx
			_v = nv
		elif omega > 0.0:
			# Critically damped fallback.
			var e := exp(-omega * h)
			var nx2 := (_x + (_v + omega * _x) * h) * e
			_v = (_v - omega * (_x + (_v + omega * _x) * h)) * e
			_x = nx2
	var tremor := Vector3.ZERO
	var tremor_freq: float = float(rod.get("tremor_freq", 34.0))
	var tremor_gain: float = float(rod.get("tremor_gain", 0.006))
	var tremor_over: float = float(rod.get("tremor_over", 0.76))
	var tremor_span: float = float(rod.get("tremor_span", 0.44))
	if load > tremor_over and tremor_span > 1e-6:
		var amp := tremor_gain * (load - tremor_over) / tremor_span
		tremor = Vector3(sin(_t * tremor_freq), sin(_t * tremor_freq * 1.7) * 0.6, 0.0) * amp
	return _x + tremor