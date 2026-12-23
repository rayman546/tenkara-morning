extends RefCounted
# Failing tests for Topher's 2026-12-20 report: the house shoji window does
# not go dark when the sun goes down outside. Outdoors is dark by 19:15
# (SceneLook.pool_light_at is 0 from 19.25) but SceneLook.window_glow_at still
# reads 0.4 at 18:00 and only reaches 0.05 at 20:00 — the glow lingers ~20
# minutes too long into night. Target shape (data/daylight.json "window_glow"
# keyframes, linear blend): 1.0 at 8.0/12.0/17.0, fading into the [0.35, 0.55]
# band at 18.0, and <= 0.06 from 19.25 through the night (23.0).
# The data currently carries 18.5 -> 0.4 and 20.0 -> 0.05, so these assertions
# FAIL today (window_glow_at(19.25) ~ 0.225, window_glow_at(18.0) = 0.6).
#
# Synchronous only (no `await`); the SceneLook script is loaded dynamically so
# a missing window_glow_at is a FAIL line, never a SCRIPT ERROR.

const SCENE_LOOK_SCRIPT := "res://game/scripts/world/scene_look.gd"
const EPS := 0.02


## window_glow_at through the dynamically loaded SceneLook script (has_method
## guards the missing API without a parse error; script.call() invokes the
## static function, mirroring tests/test_shoji_night.gd).
func _glow(sl: GDScript, hour: float) -> float:
	return float(sl.call("window_glow_at", hour))


# 1. Day hours keep the glow at full strength: 1.0 (within EPS) at 8.0, 12.0
# and 17.0 — daylight reads the same as today.
func test_01_day_glow_full(t) -> void:
	var sl: GDScript = load(SCENE_LOOK_SCRIPT) as GDScript
	t.assert_true(sl != null and sl.has_method("window_glow_at"),
			"SceneLook.window_glow_at(hour) must exist (the window-glow multiplier sampler)")
	if sl == null or not sl.has_method("window_glow_at"):
		return
	for h in [8.0, 12.0, 17.0]:
		var v := _glow(sl, h)
		t.assert_near(v, 1.0, EPS,
				"window_glow_at(%s) must be 1.0 (day keeps full window glow; got %s)" % [str(h), str(v)])


# 2. By 18.0 the sun is already low: the glow must be inside the sunset band
# [0.35, 0.55] (today the data holds 0.4 only from 18.5, so 18.0 still reads
# ~0.6 and FAILs).
func test_02_sunset_band_at_1800(t) -> void:
	var sl: GDScript = load(SCENE_LOOK_SCRIPT) as GDScript
	t.assert_true(sl != null and sl.has_method("window_glow_at"),
			"SceneLook.window_glow_at(hour) must exist")
	if sl == null or not sl.has_method("window_glow_at"):
		return
	var v := _glow(sl, 18.0)
	t.assert_true(v >= 0.35 and v <= 0.55,
			"window_glow_at(18.0) must be in [0.35, 0.55] (the sunset band; the glow fades before 19:15; got %s)" % str(v))


# 3. Outdoors is dark by 19:15 (pool_light_at is 0 from 19.25) so the shoji
# glow must already be night-dark: <= 0.06 at 19.25, 19.93, 21.0 and 23.0.
# Today the 18.5 -> 0.4 / 20.0 -> 0.05 frames keep 19.25 at ~0.225 and 19.93
# at ~0.066, so both FAIL.
func test_03_glow_dark_with_the_sun(t) -> void:
	var sl: GDScript = load(SCENE_LOOK_SCRIPT) as GDScript
	t.assert_true(sl != null and sl.has_method("window_glow_at"),
			"SceneLook.window_glow_at(hour) must exist")
	if sl == null or not sl.has_method("window_glow_at"):
		return
	for h in [19.25, 19.93, 21.0, 23.0]:
		var v := _glow(sl, h)
		t.assert_true(v <= 0.06,
				"window_glow_at(%s) must be <= 0.06 (the shoji window goes dark with the sun; got %s)" % [str(h), str(v)])


# 4. Dawn: between 0.5 and 0.7 at 6.0 (the sunrise keyframe holds 0.6).
func test_04_dawn_glow(t) -> void:
	var sl: GDScript = load(SCENE_LOOK_SCRIPT) as GDScript
	t.assert_true(sl != null and sl.has_method("window_glow_at"),
			"SceneLook.window_glow_at(hour) must exist")
	if sl == null or not sl.has_method("window_glow_at"):
		return
	var v := _glow(sl, 6.0)
	t.assert_true(v >= 0.5 and v <= 0.7,
			"window_glow_at(6.0) must be in [0.5, 0.7] (dawn keeps a soft glow; got %s)" % str(v))


# 5. Small hours are night: <= 0.06 at 4.5.
func test_05_night_glow_floor(t) -> void:
	var sl: GDScript = load(SCENE_LOOK_SCRIPT) as GDScript
	t.assert_true(sl != null and sl.has_method("window_glow_at"),
			"SceneLook.window_glow_at(hour) must exist")
	if sl == null or not sl.has_method("window_glow_at"):
		return
	var v := _glow(sl, 4.5)
	t.assert_true(v <= 0.06,
			"window_glow_at(4.5) must be <= 0.06 (night floor; got %s)" % str(v))


# 6. Relation across the whole dark stretch: every quarter hour from 19.25 to
# 23.0 must sit at or below the 0.06 night floor (the 19.25/19.5 samples still
# read ~0.225/0.19 today and FAIL).
func test_06_dark_relation_every_quarter_hour(t) -> void:
	var sl: GDScript = load(SCENE_LOOK_SCRIPT) as GDScript
	t.assert_true(sl != null and sl.has_method("window_glow_at"),
			"SceneLook.window_glow_at(hour) must exist")
	if sl == null or not sl.has_method("window_glow_at"):
		return
	var h := 19.25
	while h <= 23.0 + 0.0001:
		var v := _glow(sl, h)
		t.assert_true(v <= 0.06,
				"window_glow_at(%s) must be <= 0.06 (glow tracks the sunset; got %s)" % [str(h), str(v)])
		h += 0.25
