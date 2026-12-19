extends RefCounted
# Weather visuals pure-logic tests (docs/design/2026-12-19-weather-visuals.md,
# "Tests" section). Test-first: weather_fx.gd and SceneLook.apply_weather do not
# exist yet, so every assertion must FAIL cleanly, never SCRIPT ERROR.
#
# Pinned API (the implementation must match exactly):
#   game/scripts/world/weather_fx.gd, class_name WeatherFx, extends Node3D:
#     static func params_for(id: String) -> Dictionary
#         - the data/weather_fx.json "weathers" entry merged over "default"
#           (missing keys fall back to "default"; unknown id behaves like "clear").
#           Numeric keys: sun_mul, ambient_mul, fog_density_mul, rain_per_s, snow_per_s.
#           Colour keys (3-number arrays): sun_tint, ambient_tint, fog_tint.
#     static func blended_params(from_id: String, to_id: String, blend: float) -> Dictionary
#         - numbers lerp, colours lerp per channel; blend clamped 0..1.
#     static func icon_path_for(id: String) -> String
#         - the "icons" entry for id; an existing file for all 5 ids.
#   SceneLook.apply_weather(p: Dictionary): called AFTER apply_daylight; multiplies
#     the daylight-tinted sun.light_energy, sun.light_color, ambient energy/colour
#     and fog density/colour by p. No-op without env/sun (interiors). Applying
#     clear (all multipliers 1.0) restores the exact daylight values, no
#     accumulation over repeated calls.

const FX_SCRIPT_PATH := "res://game/scripts/world/weather_fx.gd"
const FX_DATA_PATH := "res://data/weather_fx.json"
const WEATHER_IDS: Array[String] = ["clear", "overcast", "rain", "snow", "fog"]
const NUM_KEYS: Array[String] = ["sun_mul", "ambient_mul", "fog_density_mul", "rain_per_s", "snow_per_s"]
const COLOR_KEYS: Array[String] = ["sun_tint", "ambient_tint", "fog_tint"]


func _fx_script(t):
	# Existence first so a missing script fails with an assert line only (no
	# load() engine noise in the runner output).
	t.assert_true(FileAccess.file_exists(FX_SCRIPT_PATH), "%s must exist (the WeatherFx script)" % FX_SCRIPT_PATH)
	if not FileAccess.file_exists(FX_SCRIPT_PATH):
		return null
	return load(FX_SCRIPT_PATH)


func _default_block(t) -> Dictionary:
	var f := FileAccess.open(FX_DATA_PATH, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % FX_DATA_PATH)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object" % FX_DATA_PATH)
	if not (parsed is Dictionary):
		return {}
	var d: Variant = (parsed as Dictionary).get("default", null)
	t.assert_true(d is Dictionary, "%s must contain a 'default' dictionary" % FX_DATA_PATH)
	return d if d is Dictionary else {}


## One colour value (Array or Color) as three floats, or null on junk.
func _color_parts(v: Variant) -> Array:
	if v is Color:
		var c: Color = v
		return [c.r, c.g, c.b]
	if v is Array and (v as Array).size() >= 3:
		var a: Array = v
		return [float(a[0]), float(a[1]), float(a[2])]
	return []


## All numeric keys of `got` match `want` within eps; colour keys match per
## channel within eps.
func _assert_params_match(t, got: Dictionary, want: Dictionary, ctx: String, eps: float) -> void:
	for k in NUM_KEYS:
		t.assert_true(got.has(k), "%s (%s) must contain key '%s'" % [ctx, "params", k])
		if got.has(k):
			t.assert_near(float(got.get(k, -999.0)), float(want.get(k, 0.0)), eps,
					"%s: key '%s'" % [ctx, k])
	for k in COLOR_KEYS:
		t.assert_true(got.has(k), "%s must contain colour key '%s'" % [ctx, k])
		if not got.has(k):
			continue
		var ga := _color_parts(got.get(k, null))
		var wa := _color_parts(want.get(k, null))
		t.assert_eq(ga.size(), 3, "%s: colour '%s' must be a 3-value colour" % [ctx, k])
		if ga.size() != 3 or wa.size() != 3:
			continue
		for i in 3:
			t.assert_near(ga[i], wa[i], eps, "%s: colour '%s' channel %d" % [ctx, k, i])


# 1. rain params have rain_per_s > 0 and snow_per_s == 0; snow the reverse.
func test_01_params_for_rain_and_snow(t) -> void:
	var s = _fx_script(t)
	if s == null:
		return
	t.assert_true(s.has_method("params_for"), "WeatherFx.params_for(id) must exist")
	if not s.has_method("params_for"):
		return
	var rain: Dictionary = s.call("params_for", "rain") as Dictionary
	t.assert_true(rain != null and not rain.is_empty(), "params_for('rain') must return a Dictionary")
	if rain.is_empty():
		return
	t.assert_true(float(rain.get("rain_per_s", 0.0)) > 0.0,
			"rain params must have rain_per_s > 0, got %s" % str(rain.get("rain_per_s", null)))
	t.assert_near(float(rain.get("snow_per_s", 1.0)), 0.0, 0.000001, "rain params must have snow_per_s == 0")
	var snow: Dictionary = s.call("params_for", "snow") as Dictionary
	t.assert_true(snow != null and not snow.is_empty(), "params_for('snow') must return a Dictionary")
	if snow.is_empty():
		return
	t.assert_true(float(snow.get("snow_per_s", 0.0)) > 0.0,
			"snow params must have snow_per_s > 0, got %s" % str(snow.get("snow_per_s", null)))
	t.assert_near(float(snow.get("rain_per_s", 1.0)), 0.0, 0.000001, "snow params must have rain_per_s == 0")


# 2. clear has both particle rates 0 and all multipliers 1.0; unknown id ==
#    clear; missing keys fall back to the "default" block.
func test_02_params_for_clear_unknown_and_default_fallback(t) -> void:
	var s = _fx_script(t)
	if s == null:
		return
	if not s.has_method("params_for"):
		return
	var default := _default_block(t)
	if default.is_empty():
		return
	var clear: Dictionary = s.call("params_for", "clear") as Dictionary
	t.assert_true(clear != null and not clear.is_empty(), "params_for('clear') must return a Dictionary")
	if clear.is_empty():
		return
	t.assert_near(float(clear.get("rain_per_s", 1.0)), 0.0, 0.000001, "clear must have rain_per_s == 0")
	t.assert_near(float(clear.get("snow_per_s", 1.0)), 0.0, 0.000001, "clear must have snow_per_s == 0")
	t.assert_near(float(clear.get("sun_mul", 0.0)), 1.0, 0.000001, "clear must have sun_mul == 1.0")
	t.assert_near(float(clear.get("ambient_mul", 0.0)), 1.0, 0.000001, "clear must have ambient_mul == 1.0")
	t.assert_near(float(clear.get("fog_density_mul", 0.0)), 1.0, 0.000001, "clear must have fog_density_mul == 1.0")
	# clear is {} in "weathers", so its params ARE the default block: every
	# default key present with the default value (missing keys fell back).
	_assert_params_match(t, clear, default, "params_for('clear') == default", 0.000001)
	var unknown: Dictionary = s.call("params_for", "monsoon") as Dictionary
	t.assert_true(unknown != null, "params_for of an unknown id must return a Dictionary")
	if unknown == null:
		return
	_assert_params_match(t, unknown, clear, "params_for('monsoon') == clear (unknown behaves like clear)", 0.000001)


# 3. blended_params("clear","rain",0.5) is the midpoint of every number;
#    colours lerp per channel.
func test_03_blended_params_midpoint(t) -> void:
	var s = _fx_script(t)
	if s == null:
		return
	if not s.has_method("params_for") or not s.has_method("blended_params"):
		t.assert_true(s.has_method("blended_params"), "WeatherFx.blended_params(from_id, to_id, blend) must exist")
		return
	var a: Dictionary = s.call("params_for", "clear") as Dictionary
	var b: Dictionary = s.call("params_for", "rain") as Dictionary
	var m: Dictionary = s.call("blended_params", "clear", "rain", 0.5) as Dictionary
	t.assert_true(m != null and not m.is_empty(), "blended_params must return a Dictionary")
	if m.is_empty() or a.is_empty() or b.is_empty():
		return
	for k in NUM_KEYS:
		var want := (float(a.get(k, 0.0)) + float(b.get(k, 0.0))) * 0.5
		t.assert_near(float(m.get(k, -999.0)), want, 0.000001,
				"blended_params midpoint: numeric key '%s'" % k)
	for k in COLOR_KEYS:
		var ca := _color_parts(a.get(k, null))
		var cb := _color_parts(b.get(k, null))
		var cm := _color_parts(m.get(k, null))
		if ca.size() != 3 or cb.size() != 3:
			continue
		t.assert_eq(cm.size(), 3, "blended_params midpoint: colour '%s' must be a 3-value colour" % k)
		if cm.size() != 3:
			continue
		for i in 3:
			t.assert_near(cm[i], (ca[i] + cb[i]) * 0.5, 0.000001,
					"blended_params midpoint: colour '%s' channel %d" % [k, i])


# 4. blend 0 == from params, 1 == to params, out-of-range blends clamp.
func test_04_blended_params_endpoints_and_clamp(t) -> void:
	var s = _fx_script(t)
	if s == null:
		return
	if not s.has_method("params_for") or not s.has_method("blended_params"):
		return
	var a: Dictionary = s.call("params_for", "clear") as Dictionary
	var b: Dictionary = s.call("params_for", "rain") as Dictionary
	if a.is_empty() or b.is_empty():
		return
	var at0: Dictionary = s.call("blended_params", "clear", "rain", 0.0) as Dictionary
	_assert_params_match(t, at0, a, "blended_params(blend 0) == params_for(from)", 0.000001)
	var at1: Dictionary = s.call("blended_params", "clear", "rain", 1.0) as Dictionary
	_assert_params_match(t, at1, b, "blended_params(blend 1) == params_for(to)", 0.000001)
	var neg: Dictionary = s.call("blended_params", "clear", "rain", -0.5) as Dictionary
	_assert_params_match(t, neg, a, "blend < 0 clamps to 0 (== from params)", 0.000001)
	var over: Dictionary = s.call("blended_params", "clear", "rain", 1.5) as Dictionary
	_assert_params_match(t, over, b, "blend > 1 clamps to 1 (== to params)", 0.000001)


# 5. icon_path_for returns an existing file for each of the 5 weather ids.
func test_05_icon_path_for_all_ids(t) -> void:
	var s = _fx_script(t)
	if s == null:
		return
	t.assert_true(s.has_method("icon_path_for"), "WeatherFx.icon_path_for(id) must exist")
	if not s.has_method("icon_path_for"):
		return
	for id in WEATHER_IDS:
		var p: Variant = s.call("icon_path_for", id)
		t.assert_true(p is String and not str(p).is_empty(),
				"icon_path_for('%s') must return a non-empty path" % id)
		if p is String:
			t.assert_true(ResourceLoader.exists(str(p)),
					"icon_path_for('%s') must point at an existing file, got <%s>" % [id, str(p)])


# 6. SceneLook.apply_weather: rain lowers sun.light_energy below the daylight
#    value and raises env.fog_density above it.
func test_06_apply_weather_rain_lowers_sun_raises_fog(t) -> void:
	var s = _fx_script(t)
	if s == null:
		return
	var rain: Dictionary = s.call("params_for", "rain") as Dictionary
	if rain.is_empty():
		return
	var look := SceneLook.new()
	var parent := Node3D.new()
	look.build_environment(parent, {}, 12.0)
	t.assert_true(look.env != null and look.sun != null, "build_environment must create env and sun")
	if look.env == null or look.sun == null:
		return
	var base_sun_energy := look.sun.light_energy
	var base_fog := look.env.fog_density
	t.assert_true(look.has_method("apply_weather"), "SceneLook.apply_weather(p) must exist")
	if not look.has_method("apply_weather"):
		return
	look.call("apply_weather", rain)
	t.assert_true(look.sun.light_energy < base_sun_energy,
			"rain must lower sun.light_energy below the daylight value (%.4f), got %.4f" % [base_sun_energy, look.sun.light_energy])
	t.assert_true(look.env.fog_density > base_fog,
			"rain must raise env.fog_density above the daylight value (%.5f), got %.5f" % [base_fog, look.env.fog_density])


# 7. Applying clear restores the exact daylight values: no accumulation after
#    100 interleaved rain/clear calls.
func test_07_apply_weather_clear_restores_after_100_calls(t) -> void:
	var s = _fx_script(t)
	if s == null:
		return
	if not s.has_method("params_for"):
		return
	var rain: Dictionary = s.call("params_for", "rain") as Dictionary
	var clear: Dictionary = s.call("params_for", "clear") as Dictionary
	if rain.is_empty() or clear.is_empty():
		return
	var look := SceneLook.new()
	var parent := Node3D.new()
	look.build_environment(parent, {}, 12.0)
	if look.env == null or look.sun == null:
		return
	var base_sun_energy := look.sun.light_energy
	var base_fog := look.env.fog_density
	var base_sun_color := look.sun.light_color
	if not look.has_method("apply_weather"):
		t.assert_true(false, "SceneLook.apply_weather(p) must exist")
		return
	for i in 100:
		look.call("apply_weather", rain)
		look.call("apply_weather", clear)
	t.assert_near(look.sun.light_energy, base_sun_energy, 0.000001,
			"clear after rain must restore the exact daylight sun.light_energy (no accumulation over 100 calls)")
	t.assert_near(look.env.fog_density, base_fog, 0.000000001,
			"clear after rain must restore the exact daylight env.fog_density (no accumulation over 100 calls)")
	t.assert_near(look.sun.light_color.r, base_sun_color.r, 0.000001,
			"clear after rain must restore the exact daylight sun.light_color")
	t.assert_near(look.sun.light_color.g, base_sun_color.g, 0.000001,
			"clear after rain must restore the exact daylight sun.light_color")
	t.assert_near(look.sun.light_color.b, base_sun_color.b, 0.000001,
			"clear after rain must restore the exact daylight sun.light_color")


# 8. apply_weather is a no-op (does not error) on a SceneLook with no
#    environment (interiors).
func test_08_apply_weather_noop_without_environment(t) -> void:
	var s = _fx_script(t)
	if s == null:
		return
	if not s.has_method("params_for"):
		return
	var rain: Dictionary = s.call("params_for", "rain") as Dictionary
	if rain.is_empty():
		return
	var look := SceneLook.new()
	t.assert_eq(look.env, null, "precondition: a bare SceneLook has no environment")
	t.assert_true(look.has_method("apply_weather"), "SceneLook.apply_weather(p) must exist")
	if not look.has_method("apply_weather"):
		return
	look.call("apply_weather", rain)
	t.assert_eq(look.env, null, "apply_weather without an environment must stay a no-op (env still null)")