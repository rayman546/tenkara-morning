extends RefCounted

# Per-area sun/ambient/fog colour overrides (Pillar 3: a diorama at dawn).
# Contract: when the area's "look" dict (delivered via
# SceneLook.set_area_look()) carries "sun_color", "ambient_color" or
# "fog_color" as 3-float RGB arrays, SceneLook.build_environment() AND
# SceneLook.apply_season() use those overrides instead of the shared season
# colours. When the keys are absent, the season colours stay untouched.
# The API exists today (set_area_look), so test 2 passes; test 1 fails until
# build_environment/apply_season consult the overrides.


## A warm-season dict used by both tests (values far from the override ones).
func _warm_season() -> Dictionary:
	return {
		"sky_color": [0.95, 0.75, 0.55],
		"sun_color": [1.0, 0.72, 0.42],
		"ambient_color": [0.9, 0.8, 0.7],
		"fog_color": [0.9, 0.8, 0.7],
		"fog_density": 0.004,
	}


func test_area_look_overrides_sun_ambient_fog_colors(t) -> void:
	var parent := Node3D.new()
	var sl := SceneLook.new()
	SceneLook.set_area_look({
		"sun_color": [0.80, 0.86, 0.96],
		"ambient_color": [0.55, 0.68, 0.85],
		"fog_color": [0.60, 0.72, 0.84],
	})
	var season := _warm_season()
	sl.build_environment(parent, season)
	t.assert_true(sl.sun != null, "build_environment created a sun")
	t.assert_true(sl.env != null, "build_environment created an environment")
	if sl.sun == null or sl.env == null:
		parent.free()
		SceneLook.set_area_look({})
		return
	t.assert_true(sl.sun.light_color.b > 0.90, "override sun_color wins over season sun_color in build_environment")
	t.assert_true(sl.env.ambient_light_color.b > 0.80, "override ambient_color wins over season ambient_color in build_environment")
	t.assert_true(sl.env.fog_light_color.b > 0.80, "override fog_color wins over season fog_color in build_environment")
	# apply_season must respect the overrides too, not just build_environment.
	sl.apply_season(season)
	t.assert_true(sl.sun.light_color.b > 0.90, "override sun_color still wins after apply_season")
	t.assert_true(sl.env.ambient_light_color.b > 0.80, "override ambient_color still wins after apply_season")
	t.assert_true(sl.env.fog_light_color.b > 0.80, "override fog_color still wins after apply_season")
	parent.free()
	SceneLook.set_area_look({})


func test_missing_override_keeps_season_colors(t) -> void:
	var parent := Node3D.new()
	var sl := SceneLook.new()
	SceneLook.set_area_look({})
	sl.build_environment(parent, _warm_season())
	t.assert_true(sl.sun != null, "build_environment created a sun without overrides")
	if sl.sun == null:
		parent.free()
		return
	t.assert_true(sl.sun.light_color.r > 0.95, "season sun_color kept when no override")
	t.assert_true(sl.sun.light_color.b < 0.50, "season sun_color not washed out by a stale override")
	parent.free()
	SceneLook.set_area_look({})