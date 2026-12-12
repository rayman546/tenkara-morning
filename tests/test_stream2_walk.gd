extends RefCounted
# Failing tests for the pure static walking helper on the angler:
#   static func walk_step(pos: Vector3, dir: Vector2, speed: float, dt: float,
#                         geo: AreaGeo, bounds: Dictionary, wade_bounds: Dictionary) -> Vector3
# which moves pos by dir.normalized() * speed * dt: with geo.has_terrain() it uses geo.move()
# and then clamps x/z to bounds; without terrain it does exactly what _physics_process does today
# (step + clamp_to_walkable). The scene also exposes the angler's AreaGeo as a new `geo`
# property (not null + has_terrain() on stream2, none on stream).
# These tests fail while angler.gd has no walk_step and no geo wiring.
# GODOT axes: x right (downstream), y up, z toward the camera.

const SCENE_STREAM2 := "res://game/scenes/stream2.tscn"
const SCENE_STREAM := "res://game/scenes/stream.tscn"

const SPEED := 3.0
const DT := 1.0 / 60.0

# Keyed by the test-run object: the existence check runs (and asserts) once per test,
# not on every simulated frame.
var _walk_step_cache := {}


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


func _load_area(t, area_id: String) -> Dictionary:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return {}
	var area: Dictionary = g.load_area(area_id)
	t.assert_true(not area.is_empty(), "Game.load_area('%s') must return a non-empty area" % area_id)
	return area


func _find_walk_step() -> bool:
	var inst := Angler.new()
	var found := false
	var script: Script = inst.get_script()
	if script != null:
		for m: Dictionary in script.get_script_method_list():
			if str(m["name"]) == "walk_step":
				found = true
	inst.free()
	return found


# Calls Angler.walk_step through reflection (a direct static call would not compile while the
# helper does not exist yet, and the test script must still load). If walk_step is missing the
# assertion fails and pos is returned unchanged.
func _walk_step(t, pos: Vector3, dir: Vector2, geo: AreaGeo, bounds: Dictionary, wade: Dictionary) -> Vector3:
	var key: int = t.get_instance_id()
	if not _walk_step_cache.has(key):
		_walk_step_cache[key] = _find_walk_step()
		t.assert_true(
			_walk_step_cache[key] as bool,
			"angler.gd must define static func walk_step(pos, dir, speed, dt, geo, bounds, wade_bounds) -> Vector3"
		)
	if not (_walk_step_cache[key] as bool):
		return pos
	var cls: Variant = Angler
	var out: Variant = cls.call("walk_step", pos, dir, SPEED, DT, geo, bounds, wade)
	if out is Vector3:
		return out as Vector3
	t.assert_true(false, "walk_step must return a Vector3 (got %s)" % str(out))
	return pos


func _walk_frames(t, pos: Vector3, dir: Vector2, frames: int, geo: AreaGeo, bounds: Dictionary, wade: Dictionary) -> Vector3:
	for _i in frames:
		pos = _walk_step(t, pos, dir, geo, bounds, wade)
	return pos


# 1) Down the ramp: trail (5.5, 1.10, 9.0) -> spit, following the gravel ramp without a vertical pop.
func test_walk_step_down_the_ramp(t) -> void:
	var area := _load_area(t, "stream2")
	if area.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	t.assert_true(geo.has_terrain(), "stream2 must have terrain")
	if not geo.has_terrain():
		return
	var bounds: Dictionary = area.get("bounds", {}) as Dictionary
	var wade: Dictionary = area.get("wade_bounds", {}) as Dictionary
	var pos := Vector3(5.5, 1.10, 9.0)
	var max_dy := 0.0
	for _i in 90:
		var prev_y := pos.y
		pos = _walk_step(t, pos, Vector2(0.0, -1.0), geo, bounds, wade)
		max_dy = maxf(max_dy, absf(pos.y - prev_y))
	t.assert_true(pos.z < 5.6, "down the ramp: z must end < 5.6 (on the spit), got %s" % str(pos.z))
	t.assert_near(pos.y, 0.25, 0.05, "down the ramp: y must end ~0.25 (on the spit), got")
	t.assert_true(max_dy <= 0.1, "down the ramp: y must never change by more than 0.1 between frames (max %s)" % str(max_dy))


# 2) Up the ramp: from the spit back onto the trail terrace.
func test_walk_step_up_the_ramp(t) -> void:
	var area := _load_area(t, "stream2")
	if area.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	if not geo.has_terrain():
		t.assert_true(false, "stream2 must have terrain")
		return
	var bounds: Dictionary = area.get("bounds", {}) as Dictionary
	var wade: Dictionary = area.get("wade_bounds", {}) as Dictionary
	var pos := Vector3(5.5, 0.25, 5.2)
	pos = _walk_frames(t, pos, Vector2(0.0, 1.0), 90, geo, bounds, wade)
	t.assert_near(pos.y, 1.10, 0.05, "up the ramp: y must end ~1.10 (on the trail), got")


# 3) Riser behind the spit: walking toward the camera along x=0 must be stopped by the
# trail riser (z stays <= 8.4) and y stays at the spit level (0.25).
func test_walk_step_riser_behind_the_spit(t) -> void:
	var area := _load_area(t, "stream2")
	if area.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	if not geo.has_terrain():
		t.assert_true(false, "stream2 must have terrain")
		return
	var bounds: Dictionary = area.get("bounds", {}) as Dictionary
	var wade: Dictionary = area.get("wade_bounds", {}) as Dictionary
	var pos := Vector3(0.0, 0.25, 5.0)
	var max_z := pos.z
	# 120 frames = 6.0 m of walking: a compliant walk stops at the riser (z ~8.1), so the
	# "<= 8.4" and y checks below are not vacuous.
	for _i in 120:
		pos = _walk_step(t, pos, Vector2(0.0, 1.0), geo, bounds, wade)
		max_z = maxf(max_z, pos.z)
		t.assert_near(pos.y, 0.25, 0.05, "riser: y must stay ~0.25 (never climbs the riser)")
	t.assert_true(max_z <= 8.4, "riser: z must never exceed 8.4, got %s" % str(max_z))


# 4) Trail edge above the upper run: walking away from the camera along x=-10 must not
# fall the 0.75 m drop into the stream bed.
func test_walk_step_trail_edge_above_upper_run(t) -> void:
	var area := _load_area(t, "stream2")
	if area.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	if not geo.has_terrain():
		t.assert_true(false, "stream2 must have terrain")
		return
	var bounds: Dictionary = area.get("bounds", {}) as Dictionary
	var wade: Dictionary = area.get("wade_bounds", {}) as Dictionary
	var pos := Vector3(-10.0, 1.10, 6.0)
	for _i in 120:
		pos = _walk_step(t, pos, Vector2(0.0, -1.0), geo, bounds, wade)
		t.assert_true(pos.z > 2.5, "trail edge: z must stay > 2.5 (no fall into the bed), got %s" % str(pos.z))
		t.assert_near(pos.y, 1.10, 0.05, "trail edge: y must stay ~1.10 (on the terrace)")


# 5) Wading limit: down the gravel edge into the lower pool must stop before the water
# gets deeper than the wading depth.
func test_walk_step_wading_limit(t) -> void:
	var area := _load_area(t, "stream2")
	if area.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	if not geo.has_terrain():
		t.assert_true(false, "stream2 must have terrain")
		return
	var bounds: Dictionary = area.get("bounds", {}) as Dictionary
	var wade: Dictionary = area.get("wade_bounds", {}) as Dictionary
	var pos := Vector3(8.0, 0.25, 3.0)
	pos = _walk_frames(t, pos, Vector2(0.0, -1.0), 120, geo, bounds, wade)
	t.assert_true(pos.z > 0.5, "wading: z must end > 0.5 (stopped in the shallows), got %s" % str(pos.z))
	var d := geo.depth(pos.x, pos.z)
	t.assert_true(
		is_finite(d) and d <= 0.46,
		"wading: final water depth must be <= 0.46 (got %s)" % str(d)
	)


# 6) Old area, no terrain: walk_step must behave exactly like _physics_process does today
# (one frame of step + clamp_to_walkable).
func test_walk_step_old_stream_area_unchanged(t) -> void:
	var area := _load_area(t, "stream")
	if area.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	t.assert_true(not geo.has_terrain(), "the old stream area must have no heightmap")
	var bounds: Dictionary = area.get("bounds", {}) as Dictionary
	var wade: Dictionary = area.get("wade_bounds", {}) as Dictionary
	var got := _walk_step(t, Vector3(0.0, 0.0, 1.4), Vector2(1.0, 0.0), geo, bounds, wade)
	t.assert_near(got.x, 0.05, 0.001, "old stream: x must advance by speed*dt")
	t.assert_near(got.y, 0.0, 0.001, "old stream: y must stay 0 (no terrain)")
	t.assert_near(got.z, 1.4, 0.001, "old stream: z must stay 1.4")


# 7) Scene wiring: the angler carries its AreaGeo as a new `geo` property; stream2 has terrain,
# stream does not.
func test_scene_angler_carries_geo(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var cases := [
		[SCENE_STREAM2, true],
		[SCENE_STREAM, false],
	]
	for case in cases:
		var path := str(case[0])
		var want_terrain := bool(case[1])
		var scene := load(path) as PackedScene
		t.assert_true(scene != null, "%s must load" % path)
		if scene == null:
			continue
		var area := scene.instantiate() as Node3D
		t.assert_true(area != null, "%s must instantiate" % path)
		if area == null:
			continue
		root.add_child(area)
		var angler: Variant = area.get("_angler")
		var geo: Variant = null
		if angler is Node3D:
			geo = (angler as Node).get("geo")
		if want_terrain:
			t.assert_true(geo is AreaGeo, "stream2's _angler.geo must be a non-null AreaGeo (got %s)" % str(geo))
			if geo is AreaGeo:
				t.assert_true((geo as AreaGeo).has_terrain(), "stream2's _angler.geo must have terrain")
		else:
			t.assert_true(geo is AreaGeo, "stream's _angler.geo must still be a non-null AreaGeo (got %s)" % str(geo))
			if geo is AreaGeo:
				t.assert_true(not (geo as AreaGeo).has_terrain(), "stream's _angler.geo must have no terrain")
		area.free()
