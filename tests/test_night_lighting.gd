extends RefCounted
# Failing tests for docs/design/2026-12-19-night-lighting.md (playtest 2026-12-18
# `143724`, frame part excluded):
#   1) SceneLook.pool_light_at is 0 at 19.25 and 19.93 — the warm dusk pools are
#      off cleanly by 19:15/19:55, not lingering into the dark scene;
#   2) live stream2 at hour 19.93: every PoolLight_* has light_energy 0, the
#      environment ambient energy stays in [0.11, 0.14] (r2 retune: old ~0.077
#      crushed, r1 ~0.158 late-afternoon bright, r2 target ~0.125) and stays
#      strictly below the midday ambient energy;
#   3) live stream2 at hour 0.0: the moonlit sun energy is in [0.07, 0.12]
#      (night-levels retune: daylight.json keyframe "0" sun energy 0.12 ->
#      0.036 so 00:00 no longer outshines 21:00; target ~0.092) and stays
#      strictly below the midday sun energy.
# Synchronous only (no `await`); missing pieces surface as FAIL lines, never
# SCRIPT ERROR. Clock and Game state are saved and restored on every path;
# instantiated areas are removed from the tree and freed.

const STREAM2_SCENE := "res://game/scenes/stream2.tscn"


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
	c.set("day", int(st.get("day", 1) if st.has("day") else 1))
	c.set("season_index", int(st.get("season_index", 0)))
	c.set("season_id", str(st.get("season_id", "spring")))
	c.set("paused", bool(st.get("paused", false)))


## Weather state: tests must not see the weather a previous test left behind
## (a leaked rain override scales sun 0.4x / ambient 0.85x and skews the light
## assertions). Save/restore mirrors _save_clock_state/_restore_clock_state;
## tests force clear weather at blend 1.0 while they run.
func _weather() -> Node:
	return _autoload("Weather")


func _save_weather_state() -> Dictionary:
	var w := _weather()
	if w == null:
		return {}
	return {"override_id": str(w.get("_override_id")), "blend": float(w.get("blend"))}


func _force_clear_weather() -> void:
	var w := _weather()
	if w == null:
		return
	if w.has_method("set_override"):
		w.set_override("clear")
	w.set("blend", 1.0)


func _restore_weather_state(st: Dictionary) -> void:
	var w := _weather()
	if w == null or st.is_empty():
		return
	if w.has_method("set_override"):
		w.set_override(str(st.get("override_id", "")))
	w.set("blend", float(st.get("blend", 1.0)))


## Game state touched by area instantiation (_ready calls Game.load_area);
## restored on every path, and the area look (SceneLook) goes back with the data.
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


## The area's live look: WorldEnvironment ambient energy and sun energy
## (sentinel -1.0 when the node is missing, so a bad snapshot FAILs the numeric
## assertions instead of crashing the test).
func _area_light(area: Node) -> Dictionary:
	var env := area.get("_env") as Environment
	var sun := area.get("_sun") as DirectionalLight3D
	return {
		"env_energy": float(env.ambient_light_energy) if env != null else -1.0,
		"sun_energy": float(sun.light_energy) if sun != null else -1.0,
	}


## Collect every node named PoolLight_* under `node`, recursively.
func _collect_pool_lights(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c.name.begins_with("PoolLight_"):
			out.append(c)
		_collect_pool_lights(c, out)


## Set the clock hour and pause it, then refresh the area's daylight without
## advancing the hour (same scheme as tests/test_night_pool_light.gd).
func _set_hour_and_refresh(area: Node, hour: float) -> void:
	var c := _clock()
	if c == null:
		return
	c.set("hour", hour)
	c.set("paused", true)
	if area.has_method("_tick_world_clock"):
		area.call("_tick_world_clock", 0.0)
	elif area.has_method("_refresh_daylight"):
		area.call("_refresh_daylight", true)


## Snapshot env/sun energies of `path` instantiated with Clock.hour = `hour`.
## Caller owns the clock/game save+restore.
func _capture_at_hour(t, path: String, hour: float) -> Dictionary:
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


# 1) SceneLook.pool_light_at is 0 at 19.25 (19:15) and 19.93 (19:55): the warm
# dusk pools are off cleanly by early evening, not lingering into the dark scene.
func test_01_pool_light_off_by_1925(t) -> void:
	var look_script := load("res://game/scripts/world/scene_look.gd") as GDScript
	t.assert_true(look_script != null and look_script.has_method("pool_light_at"),
			"SceneLook.pool_light_at(hour) must exist (the pool-light multiplier sampler)")
	if look_script == null or not look_script.has_method("pool_light_at"):
		return
	for h in [19.25, 19.93]:
		var v := float(SceneLook.pool_light_at(h))
		t.assert_near(v, 0.0, 0.0001,
				"SceneLook.pool_light_at(%s) must be 0 (pools off by 19:25; got %s)" % [str(h), str(v)])


# 2) Live stream2 at hour 19.93: every PoolLight_* is dark (no spotlight cones on
# dark ground), the ambient energy stays in [0.11, 0.14] (r2 retune: readable
# cooler moonlight, not the old crushed ~0.077 nor r1's late-afternoon-bright
# ~0.158) and is strictly below the midday ambient energy (still night).
func test_02_stream2_dusk_pools_off_readable_ambient(t) -> void:
	var st := _save_clock_state()
	var g_st := _save_game_state()
	var w_st := _save_weather_state()
	_force_clear_weather()
	var c := _clock()
	if c == null:
		t.assert_true(false, "Clock autoload missing")
		_restore_weather_state(w_st)
		_restore_game_state(g_st)
		return
	var area := _make_area(STREAM2_SCENE)
	if area == null:
		t.assert_true(false, "%s must instantiate" % STREAM2_SCENE)
		_restore_weather_state(w_st)
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	_set_hour_and_refresh(area, 19.93)

	var lights: Array = []
	_collect_pool_lights(area, lights)
	t.assert_true(lights.size() >= 1,
			"the live stream2 scene must build at least one PoolLight_* node (got %d)" % lights.size())
	var dark_ok := true
	var dark_desc := ""
	for li in lights:
		var e := float((li as OmniLight3D).light_energy)
		if absf(e) > 0.0001:
			dark_ok = false
			dark_desc += "%s=%s " % [li.name, str(e)]
	t.assert_true(dark_ok,
			"at hour 19.93 every PoolLight_* must have light_energy 0 (dusk spotlight cones are off by 19:25)%s" %
			("; lit: " + dark_desc if dark_desc != "" else ""))

	var dusk := _area_light(area)
	var de := float(dusk.get("env_energy", -1.0))
	t.assert_true(de >= 0.11 and de <= 0.14,
			"stream2 ambient energy at hour 19.93 must be in [0.11, 0.14] (r2: crushed ~0.077 / r1 bright ~0.158, target ~0.125; got %s)" % str(de))
	var noon := _capture_at_hour(t, STREAM2_SCENE, 12.0)
	var ne := float(noon.get("env_energy", -1.0))
	t.assert_true(de >= 0.0 and ne >= 0.0 and de < ne,
			"dusk (19.93) ambient energy must be strictly below midday (%s vs %s)" % [str(de), str(ne)])

	_free_area(area)
	_restore_weather_state(w_st)
	_restore_game_state(g_st)
	_restore_clock_state(st)


# 3) Live stream2 at hour 0.0: the moonlit sun lands in [0.07, 0.12] (night-levels
# retune: keyframe "0" sun energy 0.12 -> 0.036 so midnight no longer reads brighter
# than 21:00; target ~0.092) and is strictly below the midday sun energy (still night).
func test_03_stream2_midnight_readable_moonlight(t) -> void:
	var st := _save_clock_state()
	var g_st := _save_game_state()
	var w_st := _save_weather_state()
	_force_clear_weather()
	var c := _clock()
	if c == null:
		t.assert_true(false, "Clock autoload missing")
		_restore_weather_state(w_st)
		_restore_game_state(g_st)
		return
	var midnight := _capture_at_hour(t, STREAM2_SCENE, 0.0)
	var noon := _capture_at_hour(t, STREAM2_SCENE, 12.0)
	if not midnight.is_empty() and not noon.is_empty():
		var ms := float(midnight.get("sun_energy", -1.0))
		t.assert_true(ms >= 0.07 and ms <= 0.12,
				"stream2 sun (moonlight) energy at hour 0.0 must be in [0.07, 0.12] (night-levels: keyframe 0 sun 0.12 -> 0.036, target ~0.092; got %s)" % str(ms))
		var ns := float(noon.get("sun_energy", -1.0))
		t.assert_true(ms >= 0.0 and ns >= 0.0 and ms < ns,
				"midnight sun energy must be strictly below midday (%s vs %s)" % [str(ms), str(ns)])
	_restore_weather_state(w_st)
	_restore_game_state(g_st)
	_restore_clock_state(st)