extends RefCounted
# Tests for the pure helper AreaGeo (game/scripts/world/area_geo.gd). The helper is loaded by path, not by
# class_name, so this file loads (and fails cleanly) while the class does not exist yet.
#
# GODOT axes throughout: x right (downstream), y up, z toward the camera.


const GEO_SCRIPT := "res://game/scripts/world/area_geo.gd"
const TINY := "res://tests/fixtures/geo/tiny_height.json"
const CLIFF := "res://tests/fixtures/geo/cliff_height.json"
const TUNING := {
	"geo_max_step": 0.12,
	"geo_max_slope_deg": 30.0,
	"geo_wade_max_depth": 0.45,
	"geo_probe": 0.25,
}
const EPS := 0.001


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _new_geo(area: Dictionary) -> Variant:
	# AreaGeo is loaded by path: null until game/scripts/world/area_geo.gd exists.
	if not ResourceLoader.exists(GEO_SCRIPT):
		return null
	var scr: GDScript = load(GEO_SCRIPT)
	if scr == null:
		return null
	var inst: Object = scr.new()
	if inst == null:
		return null
	return inst.call("for_area", area, TUNING)


func _tiny_area() -> Dictionary:
	return {
		"terrain": {"height": TINY},
		"waters": [
			{"id": "pool", "min_x": 0.0, "max_x": 1.5, "min_z": 0.0, "max_z": 2.0, "level": 0.3},
			{"id": "riffle", "min_x": 2.0, "max_x": 3.0, "min_z": 0.0, "max_z": 0.5, "level_x": [0.6, 0.2]},
		],
	}


func _cliff_area() -> Dictionary:
	return {"terrain": {"height": CLIFF}}


func _deep_area() -> Dictionary:
	return {
		"terrain": {"height": TINY},
		"waters": [
			{"id": "deep", "min_x": 0.0, "max_x": 1.5, "min_z": 0.0, "max_z": 2.0, "level": 0.6},
		],
	}


func _require(t, geo: Variant, msg: String) -> bool:
	t.assert_true(geo != null, "AreaGeo missing: " + msg)
	return geo != null


# 1) Bilinear interpolation, null corners and out-of-grid points.
func test_ground_y_bilinear_null_and_outside(t) -> void:
	var geo: Variant = _new_geo(_tiny_area())
	if not _require(t, geo, "tiny fixture area"):
		return
	var gy: float = geo.call("ground_y", 0.5, 0.5)
	t.assert_near(gy, 0.0, EPS, "ground_y(0.5, 0.5)")
	gy = geo.call("ground_y", 2.0, 1.0)
	t.assert_near(gy, 1.0, EPS, "ground_y(2, 1) is a grid point h=1")
	gy = geo.call("ground_y", 1.5, 1.0)
	t.assert_near(gy, 0.5, EPS, "ground_y(1.5, 1) is the middle of cell x 1..2")
	gy = geo.call("ground_y", 2.5, 1.5)
	t.assert_true(is_nan(gy), "ground_y(2.5, 1.5) must be NAN: corner (3, 2) is null")
	gy = geo.call("ground_y", -0.5, 0.0)
	t.assert_true(is_nan(gy), "ground_y(-0.5, 0) must be NAN: outside the grid")


# 1b) No terrain: flat 0.0 everywhere.
func test_ground_y_without_terrain_is_zero(t) -> void:
	var geo: Variant = _new_geo({})
	if not _require(t, geo, "area without terrain"):
		return
	var has: bool = geo.call("has_terrain")
	t.assert_true(not has, "has_terrain() false for an area without terrain")
	var gy: float = geo.call("ground_y", 3.0, 1.0)
	t.assert_near(gy, 0.0, EPS, "ground_y without terrain is 0.0")


# 2) Water levels, ids and depth on the tiny fixture (pool and riffle).
func test_water_level_id_and_depth(t) -> void:
	var geo: Variant = _new_geo(_tiny_area())
	if not _require(t, geo, "tiny fixture area"):
		return
	var wl: float = geo.call("water_level", 0.5, 0.5)
	t.assert_near(wl, 0.3, EPS, "water_level in the pool")
	var wid: String = geo.call("water_id", 0.5, 0.5)
	t.assert_eq(wid, "pool", "water_id in the pool")
	var d: float = geo.call("depth", 0.5, 0.5)
	t.assert_near(d, 0.3, EPS, "depth in the pool (ground 0)")
	# The riffle ramps 0.6 -> 0.2 in x between x 2 and 3.
	wl = geo.call("water_level", 2.5, 0.25)
	t.assert_near(wl, 0.4, EPS, "water_level halfway along the riffle level_x")
	var gy: float = geo.call("ground_y", 2.5, 0.25)
	t.assert_near(gy, 0.25, EPS, "ground_y(2.5, 0.25) on the riffle bank")
	d = geo.call("depth", 2.5, 0.25)
	t.assert_near(d, 0.15, EPS, "depth on the riffle bank")
	# Outside every body.
	wl = geo.call("water_level", 2.0, 1.5)
	t.assert_true(is_nan(wl), "water_level(2, 1.5) must be NAN: no body contains it")
	wid = geo.call("water_id", 2.0, 1.5)
	t.assert_eq(wid, "", "water_id outside every body is empty")
	d = geo.call("depth", 2.0, 1.5)
	t.assert_near(d, 0.0, EPS, "depth where there is no water is 0.0")


# 3) Move rules on the tiny fixture.
func test_move_tiny_fixture(t) -> void:
	var geo: Variant = _new_geo(_tiny_area())
	if not _require(t, geo, "tiny fixture area"):
		return
	var res: Vector3 = geo.call("move", Vector3(0.5, 0.0, 0.5), Vector2(0.1, 0.0))
	t.assert_near(res.x, 0.6, EPS, "move x on flat ground")
	t.assert_near(res.y, 0.0, EPS, "move y follows the ground")
	t.assert_near(res.z, 0.5, EPS, "move z unchanged")
	# A 14 degree ramp (0.2 m rise per 0.8 m of look-ahead at most) is walkable.
	res = geo.call("move", Vector3(1.0, 0.0, 1.5), Vector2(0.2, 0.0))
	t.assert_near(res.x, 1.2, EPS, "move up the ramp x")
	t.assert_near(res.y, 0.2, EPS, "move up the ramp y")
	t.assert_near(res.z, 1.5, EPS, "move up the ramp z unchanged")
	# A tiny step still probes geo_probe metres and follows the ground.
	res = geo.call("move", Vector3(1.0, 0.0, 1.0), Vector2(0.05, 0.0))
	t.assert_near(res.x, 1.05, EPS, "small step x")
	t.assert_near(res.y, 0.05, EPS, "small step y on the slope")
	t.assert_near(res.z, 1.0, EPS, "small step z unchanged")
	# A zero step is never a move.
	var from := Vector3(0.5, 0.0, 0.5)
	res = geo.call("move", from, Vector2.ZERO)
	t.assert_near(res.x, from.x, EPS, "zero step leaves x")
	t.assert_near(res.y, from.y, EPS, "zero step leaves y")
	t.assert_near(res.z, from.z, EPS, "zero step leaves z")


# 4) The cliff fixture: a look-ahead over the 0.85 m rise refuses, sliding along z works.
func test_move_cliff_look_ahead(t) -> void:
	var geo: Variant = _new_geo(_cliff_area())
	if not _require(t, geo, "cliff fixture area"):
		return
	var res: Vector3 = geo.call("move", Vector3(0.25, 0.0, 0.1), Vector2(0.1, 0.0))
	t.assert_near(res.x, 0.25, EPS, "move toward the cliff is refused (x)")
	t.assert_near(res.y, 0.0, EPS, "move toward the cliff is refused (y)")
	t.assert_near(res.z, 0.1, EPS, "move toward the cliff is refused (z)")
	res = geo.call("move", Vector3(0.25, 0.0, 0.1), Vector2(0.1, 0.1))
	t.assert_near(res.x, 0.25, EPS, "full step refused, x part alone refused")
	t.assert_near(res.y, 0.0, EPS, "sliding along the cliff keeps y on the ground")
	t.assert_near(res.z, 0.2, EPS, "slides along z")


# 5) Deep water: depth 0.6 > wade max 0.45 refuses the step.
func test_move_refused_in_deep_water(t) -> void:
	var geo: Variant = _new_geo(_deep_area())
	if not _require(t, geo, "deep water area"):
		return
	var res: Vector3 = geo.call("move", Vector3(0.5, 0.0, 0.5), Vector2(0.1, 0.0))
	t.assert_near(res.x, 0.5, EPS, "deep water refuses the step (x)")
	t.assert_near(res.y, 0.0, EPS, "deep water refuses the step (y)")
	t.assert_near(res.z, 0.5, EPS, "deep water refuses the step (z)")


# 6) Old area shape: no terrain, one old "water" box, move keeps y.
# The old "stream" area json is retired; the same shape now lives in an
# in-memory fixture (no terrain, one "water" box).
func _old_area_fixture() -> Dictionary:
	return {
		"water": {"pos": [0.0, -0.12, -3.5], "size": [18.0, 0.14, 6.0]},
	}

func test_old_area_without_terrain(t) -> void:
	var geo: Variant = _new_geo(_old_area_fixture())
	if not _require(t, geo, "old area fixture"):
		return
	var has: bool = geo.call("has_terrain")
	t.assert_true(not has, "the old-area fixture has no terrain")
	var gy: float = geo.call("ground_y", 3.0, 1.0)
	t.assert_near(gy, 0.0, EPS, "ground_y without terrain is 0.0")
	# Old box: pos (0, -0.12, -3.5), size (18, 0.14, 6) -> x -9..9, z -6.5..-0.5.
	var wl: float = geo.call("water_level", 0.0, -3.5)
	t.assert_near(wl, -0.04, EPS, "water_level inside the old water box")
	var wid: String = geo.call("water_id", 0.0, -3.5)
	t.assert_eq(wid, "water", "water_id inside the old water box")
	wl = geo.call("water_level", 0.0, 2.0)
	t.assert_true(is_nan(wl), "water_level outside the old water box is NAN")
	var res: Vector3 = geo.call("move", Vector3(0.0, 0.0, 1.4), Vector2(0.05, 0.0))
	t.assert_near(res.x, 0.05, EPS, "old move x")
	t.assert_near(res.y, 0.0, EPS, "old move keeps y unchanged")
	t.assert_near(res.z, 1.4, EPS, "old move z unchanged")