extends RefCounted
# Weather visuals wiring tests (docs/design/2026-12-19-weather-visuals.md,
# "Tests" section): the node/HUD wiring, not the pure logic (test_weather_fx.gd).
# Test-first: weather_fx.gd and the HUD WeatherIcon do not exist yet, so every
# assertion must FAIL cleanly, never SCRIPT ERROR — the WeatherFx script is only
# ever referenced via load(), never parsed at file scope, and every call goes
# through has_method/dynamic getters. Every test asserts the script exists
# first, so all three stay red while the implementation is missing.
#
# Pinned API (the implementation must match exactly):
#   - Exterior areas (stream2) create a WeatherFx node (script
#     res://game/scripts/world/weather_fx.gd) with GPUParticles3D children
#     named "Rain" and "Snow"; "Rain".emitting is true in rain, "Snow".emitting
#     is false. Interiors (player_house) create no WeatherFx node.
#   - Real call paths: Weather.set_override(id); AreaBase._refresh_daylight(true)
#     (the same place that calls _look.apply_daylight, where the WeatherFx apply
#     is called from); the WeatherFx node's own _process(delta); the HUD's
#     refresh() (its per-frame path).
#   - The HUD (FishingHUD) has TopRightPanel/HBox/WeatherIcon (TextureRect)
#     whose texture follows WeatherFx.icon_path_for(Weather.current_id()),
#     updated inside refresh() keyed on the id (not every frame's work).

const FX_SCRIPT_PATH := "res://game/scripts/world/weather_fx.gd"
const STREAM_SCENE := "res://game/scenes/stream2.tscn"
const HOUSE_SCENE := "res://game/scenes/player_house.tscn"
const SNOW_ICON_PATH := "res://game/assets/ui/icon_weather_snow.png"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node_or_null(NodePath(node_name))


## Existence first (like test_weather_fx.gd::_fx_script): a missing
## implementation fails with an assert line only, no load() engine noise.
func _assert_fx_script_exists(t) -> void:
	t.assert_true(FileAccess.file_exists(FX_SCRIPT_PATH),
			"%s must exist (the WeatherFx script)" % FX_SCRIPT_PATH)


## The node whose script is FX_SCRIPT_PATH, anywhere under `root_node`, or null.
func _find_fx_node(root_node: Node) -> Node:
	for raw in root_node.get_children():
		var c := raw as Node
		if c == null:
			continue
		var s: Script = c.get_script()
		if s != null and s.resource_path == FX_SCRIPT_PATH:
			return c
		var found := _find_fx_node(c)
		if found != null:
			return found
	return null


func _free_area(area: Node) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


## Clear the debug weather override (every exit path calls this, so a failed
## scene load cannot leak it into later tests).
func _clear_override() -> void:
	var w := _autoload("Weather")
	if w != null and w.has_method("set_override"):
		w.call("set_override", "")


## The stream2 area with the given weather override active. Caller frees.
func _make_area(t, scene_path: String, override_id: String) -> Node3D:
	var w := _autoload("Weather")
	t.assert_true(w != null, "Weather autoload missing")
	if w == null:
		return null
	t.assert_true(w.has_method("set_override"), "Weather.set_override(id) must exist")
	w.call("set_override", override_id)
	var ps := load(scene_path) as PackedScene
	t.assert_true(ps != null, "%s must load" % scene_path)
	if ps == null:
		return null
	var area := ps.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % scene_path)
	if area == null:
		return null
	_root().add_child(area)
	return area


## Drive the weather state the way the game's frame loop does: the area's
## daylight refresh (the apply_daylight call site) and the WeatherFx node's own
## _process, both real call paths, no awaits.
func _drive_frame(t, area: Node3D) -> void:
	t.assert_true(area.has_method("_refresh_daylight"), "AreaBase must expose _refresh_daylight(force)")
	if area.has_method("_refresh_daylight"):
		area.call("_refresh_daylight", true)
	var fx := _find_fx_node(area)
	if fx != null and fx.has_method("_process"):
		fx.call("_process", 0.016)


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


func _save_clock_state() -> Dictionary:
	var c := _autoload("Clock")
	if c == null:
		return {}
	return {"hour": float(c.get("hour")), "day": int(c.get("day")),
			"season_index": int(c.get("season_index")), "season_id": str(c.get("season_id")),
			"paused": bool(c.get("paused"))}


func _restore_clock_state(st: Dictionary) -> void:
	var c := _autoload("Clock")
	if c == null or st.is_empty():
		return
	c.set("hour", float(st.get("hour", 6.5)))
	c.set("day", int(st.get("day", 1)))
	c.set("season_index", int(st.get("season_index", 0)))
	c.set("season_id", str(st.get("season_id", "spring")))
	c.set("paused", bool(st.get("paused", false)))


# 1. With Weather.set_override("rain") the exterior stream2 scene has a
#    WeatherFx node whose Rain particles emit and Snow particles do not.
func test_01_stream2_exterior_has_weather_fx_rain_emitting(t) -> void:
	_assert_fx_script_exists(t)
	var g_st := _save_game_state()
	var c_st := _save_clock_state()
	var area := _make_area(t, STREAM_SCENE, "rain")
	if area == null:
		_clear_override()
		_restore_game_state(g_st)
		_restore_clock_state(c_st)
		return
	var fx := _find_fx_node(area)
	t.assert_true(fx != null,
			"stream2 (exterior) must contain a WeatherFx node (script %s)" % FX_SCRIPT_PATH)
	if fx == null:
		_free_area(area)
		_clear_override()
		_restore_game_state(g_st)
		_restore_clock_state(c_st)
		return
	_drive_frame(t, area)
	var rain := fx.get_node_or_null("Rain") as GPUParticles3D
	t.assert_true(rain != null, "WeatherFx must have a GPUParticles3D child named 'Rain'")
	var snow := fx.get_node_or_null("Snow") as GPUParticles3D
	t.assert_true(snow != null, "WeatherFx must have a GPUParticles3D child named 'Snow'")
	if rain != null:
		t.assert_true(rain.emitting,
				"under Weather.set_override('rain') the Rain particles must be emitting")
	if snow != null:
		t.assert_true(not snow.emitting,
				"under Weather.set_override('rain') the Snow particles must NOT emit")
	_free_area(area)
	_clear_override()
	_restore_game_state(g_st)
	_restore_clock_state(c_st)


# 2. The interior player_house scene has no WeatherFx node (weather is
#    outdoors only).
func test_02_player_house_interior_has_no_weather_fx(t) -> void:
	_assert_fx_script_exists(t)
	var g_st := _save_game_state()
	var c_st := _save_clock_state()
	var c := _autoload("Clock")
	var g := _autoload("Game")
	if c != null:
		c.set("paused", false)
		c.set("hour", 12.0)
		c.set("day", 3)
	if g != null:
		g.set("pending_spawn", null)
		g.call("load_area", "player_house")
	var area := _make_area(t, HOUSE_SCENE, "rain")
	if area == null:
		_clear_override()
		_restore_game_state(g_st)
		_restore_clock_state(c_st)
		return
	_drive_frame(t, area)
	var fx := _find_fx_node(area)
	t.assert_true(fx == null,
			"player_house (interior) must have NO WeatherFx node, found <%s>" % (fx.get_path() if fx != null else "none"))
	_free_area(area)
	_clear_override()
	_restore_game_state(g_st)
	_restore_clock_state(c_st)


# 3. After Weather.set_override("snow") the HUD WeatherIcon texture is the
#    snow icon (TopRightPanel/HBox/WeatherIcon, next to TimeIcon).
func test_03_hud_weather_icon_snow(t) -> void:
	_assert_fx_script_exists(t)
	var g_st := _save_game_state()
	var c_st := _save_clock_state()
	var area := _make_area(t, STREAM_SCENE, "snow")
	if area == null:
		_clear_override()
		_restore_game_state(g_st)
		_restore_clock_state(c_st)
		return
	var hud_v: Variant = area.get("_hud")
	t.assert_true(hud_v is Node, "stream2 must mount the HUD (AreaBase._hud)")
	if hud_v is Node:
		var hud := hud_v as Node
		_drive_frame(t, area)
		t.assert_true(hud.has_method("refresh"), "FishingHUD must expose refresh()")
		if hud.has_method("refresh"):
			hud.call("refresh")
		var icon := hud.get_node_or_null("TopRightPanel/HBox/WeatherIcon") as TextureRect
		t.assert_true(icon != null, "FishingHUD must have TopRightPanel/HBox/WeatherIcon (TextureRect)")
		if icon != null:
			t.assert_true(icon.texture != null, "WeatherIcon must show a texture under set_override('snow')")
			if icon.texture != null:
				t.assert_eq(icon.texture.resource_path, SNOW_ICON_PATH,
						"under set_override('snow') the WeatherIcon texture must be the snow icon")
	_free_area(area)
	_clear_override()
	_restore_game_state(g_st)
	_restore_clock_state(c_st)

# 4. WeatherFx instantiated in a bare scene (no Weather override): the Rain and
#    Snow children exist, are GPUParticles3D, have a draw_pass_1 mesh and start
#    inert (emitting == false). The earlier tests only walked an area scene,
#    never instantiated the node in isolation — that gap let the invalid
#    GPUParticles3D.mesh assignment through.
func test_04_bare_scene_weather_fx_particles_inert_with_draw_pass(t) -> void:
	_assert_fx_script_exists(t)
	var script: Script = load(FX_SCRIPT_PATH) as Script
	t.assert_true(script != null, "%s must load" % FX_SCRIPT_PATH)
	if script == null:
		return
	var fx: Node = script.new()
	t.assert_true(fx != null, "WeatherFx must instantiate")
	if fx == null:
		return
	_root().add_child(fx)
	var rain := fx.get_node_or_null("Rain") as GPUParticles3D
	var snow := fx.get_node_or_null("Snow") as GPUParticles3D
	t.assert_true(rain != null, "WeatherFx must have a GPUParticles3D child named 'Rain'")
	t.assert_true(snow != null, "WeatherFx must have a GPUParticles3D child named 'Snow'")
	for p: GPUParticles3D in [rain, snow]:
		if p == null:
			continue
		t.assert_true(p.draw_pass_1 != null,
				"Weather particle '%s' must set draw_pass_1 (the mesh; GPUParticles3D has no mesh property)" % p.name)
		t.assert_true(not p.emitting,
				"Weather particle '%s' must start inert (emitting == false)" % p.name)
	fx.free()
