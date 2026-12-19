extends RefCounted
# Weather tint through the REAL per-frame path with the clock PAUSED
# (docs/design/2026-12-19-weather-visuals.md). test_weather_fx_wiring.gd
# drives AreaBase._refresh_daylight(true), which bypasses the hour gate and
# hid this bug: _refresh_daylight() returns early when the clock hour has not
# changed (is_equal_approx(hour, _last_daylight_hour)) and WeatherFx.apply()
# sits after that return, so with the clock paused (or Weather changing
# mid-hour) the tint never applies. This test drives _refresh_daylight() with
# NO force argument, the real per-frame call from _process.
#
# Red until wx-render-impl lands (the tint must apply without the hour gate).
# All asserts fail cleanly, never SCRIPT ERROR: the WeatherFx script is only
# referenced through load()/has_method, and scene loads are null-guarded.

const STREAM_SCENE := "res://game/scenes/stream2.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	return _root().get_node_or_null(NodePath(node_name))


func _clear_override() -> void:
	var w := _autoload("Weather")
	if w != null and w.has_method("set_override"):
		w.call("set_override", "")


func _free_area(area: Node) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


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


## Run the REAL per-frame daylight path: AreaBase._process calls
## _refresh_daylight() with no force argument. Same for each tick, clock
## untouched (paused, same hour) — the hour gate must NOT starve the tint.
func _run_frame_path(t, area: Node3D, ticks: int) -> void:
	t.assert_true(area.has_method("_refresh_daylight"), "AreaBase must expose _refresh_daylight(force)")
	if not area.has_method("_refresh_daylight"):
		return
	for i in ticks:
		area.call("_refresh_daylight")


func _sun_of(area: Node3D) -> DirectionalLight3D:
	var v: Variant = area.get("_sun")
	return v as DirectionalLight3D


func _env_of(area: Node3D) -> Environment:
	var v: Variant = area.get("_env")
	return v as Environment


## The stream2 area with the clock paused at noon and the given weather
## override at blend 1.0. Caller frees. Null when a precondition failed.
func _make_paused_area(t, override_id: String) -> Node3D:
	var w := _autoload("Weather")
	t.assert_true(w != null, "Weather autoload missing")
	if w == null:
		return null
	var c := _autoload("Clock")
	t.assert_true(c != null, "Clock autoload missing")
	if c == null:
		return null
	c.set("paused", true)
	c.set("hour", 12.0)
	w.call("set_override", override_id)
	w.set("blend", 1.0)
	var ps := load(STREAM_SCENE) as PackedScene
	t.assert_true(ps != null, "%s must load" % STREAM_SCENE)
	if ps == null:
		return null
	var area := ps.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % STREAM_SCENE)
	if area == null:
		return null
	_root().add_child(area)
	t.assert_true(_sun_of(area) != null, "stream2 must have a Sun (AreaBase._sun)")
	t.assert_true(_env_of(area) != null, "stream2 must have an Environment (AreaBase._env)")
	return area


# The weather tint must apply through the real per-frame path with the clock
# paused: switching the override changes the sun energy and fog density even
# though the hour never changed, and reverting restores the clear values
# without accumulation.
func test_01_tint_applies_with_clock_paused_and_no_force(t) -> void:
	var c_st := _save_clock_state()
	var area := _make_paused_area(t, "clear")
	if area == null:
		_clear_override()
		_restore_clock_state(c_st)
		return
	_run_frame_path(t, area, 3)
	var sun := _sun_of(area)
	var env := _env_of(area)
	if sun == null or env == null:
		_free_area(area)
		_clear_override()
		_restore_clock_state(c_st)
		return
	var clear_energy := sun.light_energy
	var clear_fog := env.fog_density

	# Rain with blend 1.0: the per-frame path (clock still paused at hour 12)
	# must clearly dim the sun and thicken the fog.
	var w := _autoload("Weather")
	w.call("set_override", "rain")
	w.set("blend", 1.0)
	_run_frame_path(t, area, 5)
	t.assert_true(sun.light_energy < 0.8 * clear_energy,
			"with the clock PAUSED, set_override('rain') must dim the sun through _refresh_daylight() with no force: energy %.4f not below 0.8x clear %.4f"
					% [sun.light_energy, clear_energy])
	t.assert_true(env.fog_density > clear_fog,
			"with the clock PAUSED, set_override('rain') must raise Environment.fog_density through the real per-frame path: %.6f not above clear %.6f"
					% [env.fog_density, clear_fog])

	# Back to clear: the tint must not accumulate (apply_weather multiplies
	# from the captured base), sun energy within 1% of the clear value.
	w.call("set_override", "clear")
	w.set("blend", 1.0)
	_run_frame_path(t, area, 5)
	t.assert_near(sun.light_energy, clear_energy, 0.01 * clear_energy,
			"reverting to clear must restore the sun energy without accumulation: got %.4f, clear %.4f"
					% [sun.light_energy, clear_energy])

	# Same gate for overcast: sun clearly dimmed via the paused per-frame path.
	w.call("set_override", "overcast")
	w.set("blend", 1.0)
	_run_frame_path(t, area, 5)
	t.assert_true(sun.light_energy < 0.8 * clear_energy,
			"with the clock PAUSED, set_override('overcast') must dim the sun through _refresh_daylight() with no force: energy %.4f not below 0.8x clear %.4f"
					% [sun.light_energy, clear_energy])

	_free_area(area)
	_clear_override()
	_restore_clock_state(c_st)