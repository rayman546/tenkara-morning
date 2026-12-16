extends RefCounted
# Living-world day/night look tests (failing-first pair with the clock job):
# data/daylight.json hour-keyed keyframes, the real area path being darker at
# night than midday, a dawn sun colour of its own, live Clock.hour updates
# darkening an instantiated area, and interiors keeping their flat environment.
# Synchronous only (no `await`); missing data must surface as FAIL lines. The
# Clock state is restored after every test.

const STREAM2_SCENE := "res://game/scenes/stream2.tscn"
const HOUSE_SCENE := "res://game/scenes/player_house.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func _clock() -> Node:
	return _autoload("Clock")


func _save_clock_state() -> Dictionary:
	var c := _clock()
	if c == null:
		return {}
	return {"hour": float(c.get("hour")), "day": int(c.get("day")),
			"season_index": int(c.get("season_index")), "season_id": str(c.get("season_id")),
			"paused": bool(c.get("paused"))}


func _restore_clock_state(st: Dictionary) -> void:
	var c := _clock()
	if c == null or st.is_empty():
		return
	c.set("hour", float(st.get("hour", 6.5)))
	c.set("day", int(st.get("day", 1)))
	c.set("season_index", int(st.get("season_index", 0)))
	c.set("season_id", str(st.get("season_id", "spring")))
	c.set("paused", bool(st.get("paused", false)))


## Game state touched by load_area()/area instantiation (_ready calls
## Game.load_area, _spawn_angler consumes pending_spawn); restored on every
## path, and the area look (SceneLook) goes back with the data.
func _save_game_state() -> Dictionary:
	var g := _autoload("Game")
	if g == null:
		return {}
	return {"current_area_id": str(g.get("current_area_id")),
			"current_area_data": (g.get("current_area_data") as Dictionary).duplicate(true),
			"pending_spawn": g.get("pending_spawn")}


func _restore_game_state(st: Dictionary) -> void:
	var g := _autoload("Game")
	if g == null or st.is_empty():
		return
	g.set("current_area_id", str(st.get("current_area_id", "")))
	var d: Dictionary = st.get("current_area_data", {})
	g.set("current_area_data", d)
	g.set("pending_spawn", st.get("pending_spawn", null))
	SceneLook.set_area_look(d.get("look", {}))


func _make_area(path: String) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var area := ps.instantiate() as Node3D
	_root().add_child(area)
	return area


func _free_area(area: Node) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


## The area's live look: WorldEnvironment ambient energy, sun energy and sun
## colour (sentinels: -1.0 energy, Color.BLACK when the node is missing).
func _area_light(area: Node) -> Dictionary:
	var env := area.get("_env") as Environment
	var sun := area.get("_sun") as DirectionalLight3D
	return {
		"env_energy": float(env.ambient_light_energy) if env != null else -1.0,
		"env_color": (env.ambient_light_color as Color) if env != null else Color.BLACK,
		"sun_energy": float(sun.light_energy) if sun != null else -1.0,
		"sun_color": (sun.light_color as Color) if sun != null else Color.BLACK,
	}


## Instantiate `path` with Clock.hour set to `hour`, snapshot its light, free it.
func _capture_area(t, path: String, hour: float) -> Dictionary:
	var c := _clock()
	if c == null:
		return {}
	c.set("hour", hour)
	var area := _make_area(path)
	if area == null:
		t.assert_true(false, "%s must instantiate" % path)
		return {}
	var snap := _area_light(area)
	_free_area(area)
	return snap


func _has_color(v: Variant) -> bool:
	if typeof(v) == TYPE_STRING:
		return str(v).begins_with("#")
	if typeof(v) == TYPE_ARRAY:
		var a := v as Array
		if a.size() == 3:
			for e in a:
				if not (e is float or e is int):
					return false
			return true
	return false


func _has_energy(v: Variant) -> bool:
	return v is float or v is int


# 1. data/daylight.json: hour-keyed keyframes (>= 4) spanning day AND night,
# each with a sun {color, energy} and an ambient {color, energy}.
func test_01_daylight_data(t) -> void:
	var path := "res://data/daylight.json"
	t.assert_true(FileAccess.file_exists(path), "data/daylight.json must exist")
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		t.assert_true(false, "data/daylight.json must be readable")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "data/daylight.json must parse to an object")
	if not (parsed is Dictionary):
		return
	var d := parsed as Dictionary
	var src: Dictionary = d
	var kf: Variant = d.get("keyframes", null)
	if kf is Dictionary:
		src = kf
	var hours: Array[float] = []
	var frames: Dictionary = {}
	for k in src.keys():
		var ks := str(k)
		if ks.is_valid_float() and src[k] is Dictionary:
			hours.append(ks.to_float())
			frames[ks.to_float()] = src[k]
	t.assert_true(hours.size() >= 4, "daylight.json needs >= 4 hour keyframes (got %d)" % hours.size())
	var has_day := false
	var has_night := false
	for h in hours:
		if h >= 6.0 and h < 18.0:
			has_day = true
		else:
			has_night = true
	t.assert_true(has_day and has_night, "daylight keyframes must span day AND night")
	for h in frames.keys():
		var kf2: Dictionary = frames[h]
		var sun: Variant = kf2.get("sun", null)
		var amb: Variant = kf2.get("ambient", null)
		t.assert_true(sun is Dictionary and _has_color((sun as Dictionary).get("color", null))
				and _has_energy((sun as Dictionary).get("energy", null)),
				"keyframe %s: sun needs {color, energy}" % str(h))
		t.assert_true(amb is Dictionary and _has_color((amb as Dictionary).get("color", null))
				and _has_energy((amb as Dictionary).get("energy", null)),
				"keyframe %s: ambient needs {color, energy}" % str(h))


# 2. Real path: at midnight the ambient energy and the sun energy are strictly
# lower than at midday.
func test_02_night_is_darker_than_midday(t) -> void:
	var st := _save_clock_state()
	var g_st := _save_game_state()
	var noon := _capture_area(t, STREAM2_SCENE, 12.0)
	var midnight := _capture_area(t, STREAM2_SCENE, 0.0)
	if not noon.is_empty() and not midnight.is_empty():
		var ne: float = float(noon.get("env_energy", -1.0))
		var me: float = float(midnight.get("env_energy", -1.0))
		t.assert_true(ne >= 0.0 and me >= 0.0 and me < ne,
				"night ambient energy must be strictly lower than midday (%s vs %s)" % [str(me), str(ne)])
		var ns: float = float(noon.get("sun_energy", -1.0))
		var ms: float = float(midnight.get("sun_energy", -1.0))
		t.assert_true(ns >= 0.0 and ms >= 0.0 and ms < ns,
				"night sun energy must be strictly lower than midday (%s vs %s)" % [str(ms), str(ns)])
	_restore_game_state(g_st)
	_restore_clock_state(st)


# 3. The 6 AM sun colour is warmer (r > b) than midday and of its own — clearly
# different from both the midday and the midnight keyframe colours.
func test_03_dawn_sun_has_its_own_colour(t) -> void:
	var st := _save_clock_state()
	var g_st := _save_game_state()
	var noon := _capture_area(t, STREAM2_SCENE, 12.0)
	var midnight := _capture_area(t, STREAM2_SCENE, 0.0)
	var dawn := _capture_area(t, STREAM2_SCENE, 6.0)
	if not noon.is_empty() and not midnight.is_empty() and not dawn.is_empty():
		var nc: Color = noon.get("sun_color", Color.BLACK)
		var mc: Color = midnight.get("sun_color", Color.BLACK)
		var dc: Color = dawn.get("sun_color", Color.BLACK)
		var warmer: bool = dc.r > dc.b and dc != nc
		var distinct: bool = dc != nc and dc != mc
		t.assert_true(warmer and distinct,
				"the 6 AM sun must be warm (r > b) AND differ from the midday/midnight colours " +
				"(midday %s, night %s, dawn %s)" % [str(nc), str(mc), str(dc)])
	_restore_game_state(g_st)
	_restore_clock_state(st)


# 4. Live update: with an area already instantiated, changing Clock.hour from 12
# to 0 and ticking _process darkens the environment and the sun.
func test_04_live_hour_change_darkens(t) -> void:
	var g := _autoload("Game")
	var c := _clock()
	if g == null or c == null:
		t.assert_true(false, "Game/Clock autoloads missing")
		return
	var st := _save_clock_state()
	var g_st := _save_game_state()
	g.call("load_area", "stream2")
	c.set("hour", 12.0)
	var area := _make_area(STREAM2_SCENE)
	if area == null:
		t.assert_true(false, "stream2.tscn must instantiate")
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	var before := _area_light(area)
	c.set("hour", 0.0)
	area.call("_process", 0.016)
	var after := _area_light(area)
	var be: float = float(before.get("env_energy", -1.0))
	var ae: float = float(after.get("env_energy", -1.0))
	t.assert_true(be >= 0.0 and ae >= 0.0 and ae < be,
			"a live Clock.hour 12 -> 0 change darkens the ambient energy (%s -> %s)" % [str(be), str(ae)])
	var bs: float = float(before.get("sun_energy", -1.0))
	var as_: float = float(after.get("sun_energy", -1.0))
	t.assert_true(bs >= 0.0 and as_ >= 0.0 and as_ < bs,
			"a live Clock.hour 12 -> 0 change darkens the sun energy (%s -> %s)" % [str(bs), str(as_)])
	_free_area(area)
	_restore_game_state(g_st)
	_restore_clock_state(st)


# 5. Interiors keep their own flat environment: no sun, and the ambient energy
# is the same at midnight as at midday (never darkened by the clock hour).
func test_05_interior_keeps_flat_environment(t) -> void:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var st := _save_clock_state()
	var g_st := _save_game_state()
	var c := _clock()
	if c == null:
		t.assert_true(false, "Clock autoload missing")
		_restore_game_state(g_st)
		return
	g.call("load_area", "player_house")
	var area_noon := _make_area(HOUSE_SCENE)
	if area_noon == null:
		t.assert_true(false, "player_house.tscn must instantiate")
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	var sun_noon: Variant = area_noon.get("_sun")
	t.assert_true(sun_noon == null, "an interior must not build a sun")
	var noon := _area_light(area_noon)
	# Live update: ticking _process after Clock.hour 12 -> 0 must not touch the
	# interior (no sun, ambient energy/colour unchanged) — an implementation
	# that darkens interiors on live updates fails here, not just on capture.
	c.set("hour", 0.0)
	area_noon.call("_process", 0.016)
	var live := _area_light(area_noon)
	var le: float = float(live.get("env_energy", -1.0))
	var ne: float = float(noon.get("env_energy", -1.0))
	t.assert_true(ne > 0.0 and is_equal_approx(le, ne),
			"a live Clock.hour 12 -> 0 tick must not darken the interior ambient energy (%s -> %s)" % [str(ne), str(le)])
	var lc: Color = live.get("env_color", Color.BLACK)
	var nc2: Color = noon.get("env_color", Color.BLACK)
	t.assert_true(nc2 == lc,
			"a live Clock.hour 12 -> 0 tick must not tint the interior ambient colour (%s -> %s)" % [str(nc2), str(lc)])
	var ls: float = float(live.get("sun_energy", -1.0))
	var ns2: float = float(noon.get("sun_energy", -1.0))
	t.assert_true(is_equal_approx(ls, ns2),
			"a live Clock.hour 12 -> 0 tick must not touch the interior sun energy (%s -> %s)" % [str(ns2), str(ls)])
	_free_area(area_noon)
	var midnight := _capture_area(t, HOUSE_SCENE, 0.0)
	if not midnight.is_empty():
		var me: float = float(midnight.get("env_energy", -1.0))
		t.assert_true(me > 0.0 and is_equal_approx(me, ne),
				"the interior keeps its flat ambient energy at every hour (noon %s vs night %s)" % [str(ne), str(me)])
	_restore_game_state(g_st)
	_restore_clock_state(st)