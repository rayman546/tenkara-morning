extends RefCounted
# Living-world day/night look tests (failing-first pair with the clock job):
# data/daylight.json hour-keyed keyframes, the real area path being darker at
# night than midday, a dawn sun colour of its own, live Clock.hour updates
# darkening an instantiated area, and interiors following the shoji-night spec
# (docs/design/2026-12-18-shoji-night.md: no sun, no exterior curve, but
# window lights / ambient / hm_shoji albedos follow SceneLook.window_glow_at).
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


# 5. Interiors follow the shoji-night spec (REVISED docs/design/
# 2026-12-18-shoji-night.md; supersedes the 2026-12-15 flat-ambient guard):
# the interior builds no sun and never follows the EXTERIOR daylight curve
# (ambient colour untinted, sun stays absent), but its window lights, ambient
# energy and hm_shoji albedos follow SceneLook.window_glow_at on a live clock
# tick. Full per-value checks live in tests/test_shoji_night.gd.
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
	c.set("hour", 12.0)
	c.set("paused", true)
	var area := _make_area(HOUSE_SCENE)
	if area == null:
		t.assert_true(false, "player_house.tscn must instantiate")
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	t.assert_true(area.get("_sun") == null, "an interior must not build a sun")
	var env: Environment = area.get("_env")
	if env == null:
		t.assert_true(false, "an interior must build its environment")
		_free_area(area)
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	var noon_ambient_energy := float(env.ambient_light_energy)
	var noon_ambient_color: Color = env.ambient_light_color
	var pool: Array = area.get("_pool_lights")
	var ids: Array = area.get("_pool_light_ids")
	var shoji: Array = area.get("_shoji_surfaces")
	var base_energy: Dictionary = {}
	for i in range(mini(pool.size(), ids.size())):
		base_energy[str(ids[i])] = float((pool[i] as OmniLight3D).light_energy)
	# Live update: with Clock.hour 12 -> 0 (g: 1.0 -> 0.05) the tick must scale
	# the "window" lights, the ambient energy and the shoji albedos by
	# window_glow — and must NOT tint the ambient colour or build a sun (the
	# EXTERIOR daylight curve never runs inside).
	c.set("hour", 0.0)
	area.call("_tick_world_clock", 0.0)
	var g_day := SceneLook.window_glow_at(12.0)
	var g_night := SceneLook.window_glow_at(0.0)
	for i in range(mini(pool.size(), ids.size())):
		var id := str(ids[i])
		var energy_now := float((pool[i] as OmniLight3D).light_energy)
		if id.begins_with("window"):
			t.assert_near(energy_now, float(base_energy[id]) * g_night / g_day, 0.001,
					"%s energy follows window_glow on the live hour change (%s vs %s)" % [id, str(energy_now), str(base_energy[id])])
		else:
			t.assert_true(is_equal_approx(energy_now, float(base_energy[id])),
					"the non-window light %s keeps its energy across the hour change (%s -> %s)" % [id, str(base_energy[id]), str(energy_now)])
	t.assert_near(float(env.ambient_light_energy),
			noon_ambient_energy * (0.35 + 0.65 * g_night) / (0.35 + 0.65 * g_day), 0.001,
			"the interior ambient energy follows window_glow on the live hour change (%s -> %s)" % [str(noon_ambient_energy), str(env.ambient_light_energy)])
	t.assert_true(env.ambient_light_color == noon_ambient_color,
			"a live hour change must not tint the interior ambient colour with the exterior curve (%s -> %s)" % [str(noon_ambient_color), str(env.ambient_light_color)])
	t.assert_true(area.get("_sun") == null, "a live hour change must not give the interior a sun")
	t.assert_true(not shoji.is_empty(), "the house must expose hm_shoji surfaces to the clock path")
	var albedo_mul := (0.45 + 0.55 * g_night) / (0.45 + 0.55 * g_day)
	for s in shoji:
		var mat: Variant = s["material"]
		t.assert_true(mat is ShaderMaterial, "the shoji surface keeps the occlusion ShaderMaterial")
		if not (mat is ShaderMaterial):
			continue
		var v: Variant = (mat as ShaderMaterial).get_shader_parameter("albedo_color")
		if not (v is Color):
			t.assert_true(false, "the shoji twin must carry an albedo_color parameter")
			continue
		var albedo: Color = s["albedo"]
		var live_albedo: Color = v
		t.assert_near(live_albedo.r, albedo.r * albedo_mul, 0.001, "the shoji albedo r follows window_glow")
		t.assert_near(live_albedo.g, albedo.g * albedo_mul, 0.001, "the shoji albedo g follows window_glow")
		t.assert_near(live_albedo.b, albedo.b * albedo_mul, 0.001, "the shoji albedo b follows window_glow")
		t.assert_near(live_albedo.a, albedo.a, 0.0001, "the shoji albedo alpha is unchanged")
	_free_area(area)
	_restore_game_state(g_st)
	_restore_clock_state(st)