extends RefCounted
# heron-shade-fix: the optional per-area look key "ambient_energy_night".
# SceneLook.apply_daylight bases the ambient energy on look.ambient_energy, or
# — when the look carries ambient_energy_night — on lerpf(ambient_energy,
# ambient_energy_night, moon_glow_at(hour)): 0 by day, 1 at night, ramps at
# dusk (18.5 -> 19.5) and dawn (05.0 -> 06.0) per data/daylight.json "moon_glow".
# The result is still multiplied by the daylight keyframe ambient energy.
# Absent key = unchanged (no default in data/look.json).
#
# Every assertion runs on a fresh SceneLook with a temporary area look; the
# static SceneLook._area_look is restored to {} on every path.

const KEY_LOOK := {"ambient_energy": 0.7, "ambient_energy_night": 0.06}
const KEY_EPS := 0.0001


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


## Build a SceneLook under `overrides` on a throwaway node, apply_daylight at
## `hour`, and return the ambient light energy (sentinel -1.0 on failure).
## Caller restores SceneLook.set_area_look({}) (the helper does it itself).
func _ambient_after_daylight(t, overrides: Dictionary, hour: float) -> float:
	SceneLook.set_area_look(overrides)
	var parent := Node3D.new()
	_root().add_child(parent)
	var look := SceneLook.new()
	look.build_environment(parent, {}, -1.0)
	look.apply_daylight(hour)
	var energy := -1.0
	if look.env != null:
		energy = float(look.env.ambient_light_energy)
	else:
		t.assert_true(false, "SceneLook.build_environment must create an Environment")
	parent.get_parent().remove_child(parent)
	parent.free()
	SceneLook.set_area_look({})
	return energy


## The daylight keyframe ambient-energy multiplier at `hour` (sentinel -1.0).
func _keyframe_mult(t, hour: float) -> float:
	var d := SceneLook.daylight_blend(hour)
	if d.is_empty():
		t.assert_true(false, "data/daylight.json must parse (daylight_blend empty)")
		return -1.0
	return float(d.get("ambient_energy", -1.0))


# 1) With ambient_energy 0.7 / ambient_energy_night 0.06: the ambient after
# apply_daylight is 0.7 x the daylight keyframe multiplier at 12:00, 0.06 x it
# at 22:00 and 02:00, and strictly between those two bases at 19:00 (mid-ramp).
func test_01_night_key_tracks_moon_glow(t) -> void:
	t.assert_near(float(SceneLook.moon_glow_at(12.0)), 0.0, KEY_EPS,
		"premise: moon_glow_at(12.0) must be 0 (full day)")
	t.assert_near(float(SceneLook.moon_glow_at(22.0)), 1.0, KEY_EPS,
		"premise: moon_glow_at(22.0) must be 1 (full night)")
	var mg19 := float(SceneLook.moon_glow_at(19.0))
	t.assert_true(mg19 > 0.0 and mg19 < 1.0,
		"premise: moon_glow_at(19.0) must be strictly inside the dusk ramp (got %s)" % str(mg19))

	var noon := _ambient_after_daylight(t, KEY_LOOK, 12.0)
	var ten_pm := _ambient_after_daylight(t, KEY_LOOK, 22.0)
	var two_am := _ambient_after_daylight(t, KEY_LOOK, 2.0)
	var dusk := _ambient_after_daylight(t, KEY_LOOK, 19.0)

	var m12 := _keyframe_mult(t, 12.0)
	var m22 := _keyframe_mult(t, 22.0)
	var m2 := _keyframe_mult(t, 2.0)
	var m19 := _keyframe_mult(t, 19.0)
	t.assert_near(noon, 0.7 * m12, KEY_EPS,
		"noon: ambient must be ambient_energy (0.7) x keyframe multiplier (got %s, want ~%s)" % [str(noon), str(0.7 * m12)])
	t.assert_near(ten_pm, 0.06 * m22, KEY_EPS,
		"22:00: ambient must be ambient_energy_night (0.06) x keyframe multiplier (got %s, want ~%s)" % [str(ten_pm), str(0.06 * m22)])
	t.assert_near(two_am, 0.06 * m2, KEY_EPS,
		"02:00: ambient must be ambient_energy_night (0.06) x keyframe multiplier (got %s, want ~%s)" % [str(two_am), str(0.06 * m2)])
	var lo := 0.06 * m19
	var hi := 0.7 * m19
	t.assert_true(dusk > lo and dusk < hi,
		"19:00: ambient must sit strictly between the night base %s and the day base %s (got %s)" % [str(lo), str(hi), str(dusk)])


# 2) An area WITHOUT ambient_energy_night gets exactly today's ambient:
# look.ambient_energy x the keyframe multiplier, at 02:00, 08:00, 12:00, 19:00
# and 22:00 (plain data/look.json, no overrides).
func test_02_absent_key_unchanged(t) -> void:
	SceneLook.set_area_look({})
	var base := float(SceneLook.load_look().get("ambient_energy", 0.8))
	for hour in [2.0, 8.0, 12.0, 19.0, 22.0]:
		var m := _keyframe_mult(t, hour)
		var want := base * m
		var got := _ambient_after_daylight(t, {}, hour)
		t.assert_near(got, want, KEY_EPS,
			"%02.0f:00 without ambient_energy_night: ambient must stay ambient_energy x keyframe multiplier (got %s, want ~%s)" % [hour, str(got), str(want)])