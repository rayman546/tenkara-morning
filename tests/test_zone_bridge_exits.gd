extends RefCounted
# Failing tests: Cloudstep Pool (terraced_pool) water span and bridge exits.
# (1) The river bed runs to the terrain edges x=-16..16 but the `waters` pool
# rect stops at +-12.5, so water ends in mid-air: the pool rect must span
# x -16..16 and every grid column with bed below level 0 must lie inside it.
# (2) Each 6.02 m footbridge covers the whole island and the far bank, and a
# 0.28 m deck cannot be left sideways (step limit 0.12 m): the angler must be
# able to walk sideways 1.0 m off the island and off the far bank, cross the
# pool north-south, and both bridge entries must carry `fit_length`.
# These fail today through assertion lines only: fields that do not exist yet
# are reached with Dictionary.get() so no parse/runtime error aborts the run.

const STEP_M := 0.1 # walker step toward the next target
const MAX_STEPS := 2000 # per walk
const LONG_EPS := 0.35 # arrival slack for the long north-south walk
const SHORT_EPS := 0.15 # arrival slack for the 1.0 m sideways walks
const SPAN_EPS := 0.001 # float slack when checking the rect covers an edge


func _json_file(t, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


func _v2(v: Vector2) -> String:
	return "(%.2f, %.2f)" % [v.x, v.y]


# Walk from from_xz toward to_xz in STEP_M steps through geo.move() under the
# real movement rule; true when the walker ends within eps of the target.
func _walk(geo: AreaGeo, from_xz: Vector2, to_xz: Vector2, eps: float) -> bool:
	var pos := Vector3(from_xz.x, geo.ground_y(from_xz.x, from_xz.y), from_xz.y)
	for _i in MAX_STEPS:
		var to := to_xz - Vector2(pos.x, pos.z)
		if to.length() < eps:
			return true
		var next := geo.move(pos, to.normalized() * STEP_M)
		if next == pos:
			break # the movement rule blocks every way forward from here
		pos = next
	return Vector2(pos.x, pos.z).distance_to(to_xz) < eps


func _pool_body(t, data: Dictionary) -> Dictionary:
	# The `waters` pool record; reached dynamically so a missing key fails on
	# an assertion line, never on a parse error.
	var waters: Variant = data.get("waters", null)
	if not (waters is Array):
		t.assert_true(false, "terraced_pool must have a `waters` array")
		return {}
	for raw in waters as Array:
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == "pool":
			return raw as Dictionary
	t.assert_true(false, "terraced_pool `waters` must contain a body with id 'pool'")
	return {}


func _rect_covers_x(w: Dictionary, x: float) -> bool:
	return float(w.get("min_x", 0.0)) <= x + SPAN_EPS and x <= float(w.get("max_x", 0.0)) - SPAN_EPS


# The pool rect must span the full terrain width x -16..16.
func test_pool_water_span(t) -> void:
	var data := _json_file(t, "res://data/areas/terraced_pool.json")
	if data.is_empty():
		return
	var w := _pool_body(t, data)
	if w.is_empty():
		return
	t.assert_true(float(w.get("min_x", 0.0)) <= -16.0 + SPAN_EPS,
		"pool rect min_x %.3f must cover the terrain edge x=-16" % float(w.get("min_x", 0.0)))
	t.assert_true(float(w.get("max_x", 0.0)) >= 16.0 - SPAN_EPS,
		"pool rect max_x %.3f must cover the terrain edge x=16" % float(w.get("max_x", 0.0)))
	# The pool straddles the river centred on x=0, whatever it is widened to.
	t.assert_near((float(w.get("min_x", 0.0)) + float(w.get("max_x", 0.0))) * 0.5, 0.0, 0.01,
		"pool rect must stay centred on x=0")


# Every grid column at x in {-15.5,-14,14,15.5} that has bed ground below
# level 0 somewhere in z -8..4 must lie inside the pool rect.
func test_pool_water_covers_riverbed_columns(t) -> void:
	var data := _json_file(t, "res://data/areas/terraced_pool.json")
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "terraced_pool must load its baked height grid")
	if not geo.has_terrain():
		return
	var w := _pool_body(t, data)
	if w.is_empty():
		return
	var checked := 0
	for x: float in [-15.5, -14.0, 14.0, 15.5]:
		var bed_below_level := false
		for k in 97: # grid nodes z = -8 .. 4 at the 0.125 m cell
			var z := -8.0 + 0.125 * float(k)
			var gy := geo.ground_y(x, z)
			if not is_nan(gy) and gy < 0.0:
				bed_below_level = true
				break
		if not bed_below_level:
			continue
		checked += 1
		t.assert_true(_rect_covers_x(w, x),
			"riverbed column x=%.1f (bed below level 0 in z -8..4) lies outside the pool rect [%.1f, %.1f]"
				% [x, float(w.get("min_x", 0.0)), float(w.get("max_x", 0.0))])
	t.assert_true(checked >= 4,
		"expected all 4 riverbed columns to have bed below level 0, found %d" % checked)


# Walking x=-1.6 north from z=4.5 in 0.1 m AreaGeo.move steps must reach
# z=-6.2 (near bank, over both channels, past the island to the far bank).
func test_pool_north_south_walk(t) -> void:
	var data := _json_file(t, "res://data/areas/terraced_pool.json")
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "terraced_pool must load its baked height grid")
	if not geo.has_terrain():
		return
	var start := Vector2(-1.6, 4.5)
	var target := Vector2(-1.6, -6.2)
	var ok := _walk(geo, start, target, LONG_EPS)
	t.assert_true(ok,
		"walking x=-1.6 north from %s to %s is blocked under the real movement rule"
			% [_v2(start), _v2(target)])


# From the island at (-1.6,-1.9) the angler can walk sideways 1.0 m west to
# x=-2.6 and east to x=-0.6 (a 0.28 m deck must be left sideways).
func test_island_sideways_exits(t) -> void:
	var data := _json_file(t, "res://data/areas/terraced_pool.json")
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "terraced_pool must load its baked height grid")
	if not geo.has_terrain():
		return
	var from := Vector2(-1.6, -1.9)
	for to: Vector2 in [Vector2(-2.6, -1.9), Vector2(-0.6, -1.9)]:
		t.assert_true(_walk(geo, from, to, SHORT_EPS),
			"island exit: walking from %s sideways 1.0 m to %s is blocked under the real movement rule"
				% [_v2(from), _v2(to)])


# From the far bank at (-1.6,-6.3) the angler can walk sideways 1.0 m both
# ways (west to x=-2.6, east to x=-0.6).
func test_far_bank_sideways_exits(t) -> void:
	var data := _json_file(t, "res://data/areas/terraced_pool.json")
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "terraced_pool must load its baked height grid")
	if not geo.has_terrain():
		return
	var from := Vector2(-1.6, -6.3)
	for to: Vector2 in [Vector2(-2.6, -6.3), Vector2(-0.6, -6.3)]:
		t.assert_true(_walk(geo, from, to, SHORT_EPS),
			"far bank exit: walking from %s sideways 1.0 m to %s is blocked under the real movement rule"
				% [_v2(from), _v2(to)])


# Both footbridge entries must carry `fit_length` true: a 6.02 m deck over a
# 2.5-3 m channel covers the whole island and the far bank, so each bridge
# must be rebuilt to fit its channel and flagged as fitting.
func test_bridges_fit_length(t) -> void:
	var data := _json_file(t, "res://data/areas/terraced_pool.json")
	if data.is_empty():
		return
	var bridges: Variant = data.get("bridges", [])
	if not (bridges is Array):
		t.assert_true(false, "terraced_pool must have a `bridges` array")
		return
	t.assert_eq((bridges as Array).size(), 2, "terraced_pool must have the two footbridge entries")
	for raw in bridges as Array:
		if not (raw is Dictionary):
			continue
		var b := raw as Dictionary
		t.assert_true(bool(b.get("fit_length", false)),
			"bridge '%s' must have fit_length true (a 6.02 m deck cannot fit a 2.5-3 m channel)"
				% str(b.get("id", "?")))