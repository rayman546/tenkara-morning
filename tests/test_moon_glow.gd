extends RefCounted
# Moon glow + moon direction (docs/design/2026-12-23-water-rework-design.md 5.5):
# the moon look must be DECOUPLED from the sun path.
#   data/daylight.json gains a "moon_glow" hour-keyed 0..1 curve (same shape as
#   pool_light/lantern_glow) and a fixed "moon_direction" 3-float array;
#   SceneLook gains static moon_glow_at(hour) -> float and
#   moon_direction() -> Vector3 (normalized, finite, never derived from sun_path).
# Failing-first: every call is dynamic (a missing method is a FAIL line, never a
# SCRIPT ERROR). Synchronous only (no `await`).

const DAYLIGHT_PATH := "res://data/daylight.json"
const FALLBACK_DIR := Vector3(-0.35, 0.42, -0.84)
const EPS := 0.0001

## sun_path as it must stay: the table from docs/design/2026-12-16-sun-path.md
## plus the 2026-12-16 extension keys (unchanged by the moon job).
const SUN_PATH_EXPECTED := {
	"2.0": [35, 180],
	"5.0": [10, 90],
	"8.0": "anchor",
	"12.0": [55, 180],
	"16.0": "anchor_mirror",
	"19.0": [10, 270],
	"20.5": [10, 270],
	"20.75": [15, 110],
}


## Deep equality for JSON values (numbers may arrive as float or int).
func _same_value(a: Variant, b: Variant) -> bool:
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			return false
		for i in (a as Array).size():
			if not _same_value((a as Array)[i], (b as Array)[i]):
				return false
		return true
	if a is float or a is int:
		return (b is float or b is int) and is_equal_approx(float(a), float(b))
	return a == b


## SceneLook as a plain Object so every lookup/call below is dynamic.
func _cls() -> Object:
	return SceneLook


func _has_static(mname: String) -> bool:
	for m in _cls().call("get_script_method_list"):
		var md := m as Dictionary
		if str(md.get("name", "")) == mname and (int(md.get("flags", 0)) & METHOD_FLAG_STATIC) != 0:
			return true
	return false


## moon_glow_at(hour) as a float, or null when the API is missing.
func _glow_at(hour: float) -> Variant:
	if not _has_static("moon_glow_at"):
		return null
	var v: Variant = _cls().call("moon_glow_at", hour)
	return v if v is float else null


## moon_direction() as a Vector3, or null when the API is missing.
func _moon_dir() -> Variant:
	if not _has_static("moon_direction"):
		return null
	var v: Variant = _cls().call("moon_direction")
	return v if v is Vector3 else null


func _daylight_dict() -> Dictionary:
	var f := FileAccess.open(DAYLIGHT_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


# 1. Daytime is dark: no moon glow at 8.0, 12.0 and 17.0.
func test_01_daytime_is_zero(t) -> void:
	if not _has_static("moon_glow_at"):
		t.assert_true(false, "SceneLook.moon_glow_at(hour) -> float missing")
		return
	for h in [8.0, 12.0, 17.0]:
		var g: Variant = _glow_at(h)
		t.assert_true(g != null and absf(g as float) <= EPS,
				"moon_glow_at(%s) must be 0.0 in daytime (got %s)" % [str(h), str(g)])


# 2. The dusk ramp: 0.0 at 18.5, strictly increasing to 1.0 at 19.5, and the
# midpoint 19.0 sits near 0.5 (linear keyframe interpolation).
func test_02_dusk_ramp(t) -> void:
	if not _has_static("moon_glow_at"):
		t.assert_true(false, "SceneLook.moon_glow_at(hour) -> float missing")
		return
	var g_lo: Variant = _glow_at(18.5)
	var g_mid: Variant = _glow_at(19.0)
	var g_hi: Variant = _glow_at(19.5)
	t.assert_true(g_lo != null and absf(g_lo as float) <= EPS,
			"moon_glow_at(18.5) must be 0.0 (got %s)" % str(g_lo))
	t.assert_true(g_hi != null and absf((g_hi as float) - 1.0) <= EPS,
			"moon_glow_at(19.5) must be 1.0 (got %s)" % str(g_hi))
	t.assert_true(g_mid != null and absf((g_mid as float) - 0.5) <= 0.05,
			"moon_glow_at(19.0) must be ~0.5 mid-ramp (got %s)" % str(g_mid))
	# Monotonic rise through the ramp.
	var prev := g_lo as float
	var h := 18.55
	var bad_h := -1.0
	while h <= 19.5 + 0.001:
		var g: Variant = _glow_at(h)
		if g != null and (g as float) <= prev + EPS:
			bad_h = h
		prev = g as float if g != null else prev
		h += 0.05
	t.assert_true(bad_h < 0.0, "moon_glow must strictly increase 18.5 -> 19.5 (stall near %.2f)" % bad_h)


# 3. Full night: 1.0 through the night, smoothly across the midnight wrap.
func test_03_night_is_one_across_midnight(t) -> void:
	if not _has_static("moon_glow_at"):
		t.assert_true(false, "SceneLook.moon_glow_at(hour) -> float missing")
		return
	for h in [20.5, 20.75, 23.9, 0.1, 3.0]:
		var g: Variant = _glow_at(h)
		t.assert_true(g != null and absf((g as float) - 1.0) <= EPS,
				"moon_glow_at(%s) must be 1.0 at night (got %s)" % [str(h), str(g)])
	# Smooth across the wrap: no jump around 00:00.
	var g_before: Variant = _glow_at(23.99)
	var g_after: Variant = _glow_at(0.01)
	t.assert_true(g_before != null and g_after != null and absf((g_after as float) - (g_before as float)) <= 0.01,
			"moon_glow must not jump across midnight (23.99 -> 0.01)")


# 4. Dawn ramp: 1.0 at 5.0, ~0.5 at 5.5, 0.0 at 6.0.
func test_04_dawn_ramp_to_zero(t) -> void:
	if not _has_static("moon_glow_at"):
		t.assert_true(false, "SceneLook.moon_glow_at(hour) -> float missing")
		return
	var g_5: Variant = _glow_at(5.0)
	var g_55: Variant = _glow_at(5.5)
	var g_6: Variant = _glow_at(6.0)
	t.assert_true(g_5 != null and absf((g_5 as float) - 1.0) <= EPS,
			"moon_glow_at(5.0) must be 1.0 (got %s)" % str(g_5))
	t.assert_true(g_55 != null and absf((g_55 as float) - 0.5) <= 0.05,
			"moon_glow_at(5.5) must be ~0.5 mid-ramp (got %s)" % str(g_55))
	t.assert_true(g_6 != null and absf(g_6 as float) <= EPS,
			"moon_glow_at(6.0) must be 0.0 (got %s)" % str(g_6))


# 5. moon_direction() is normalized and finite.
func test_05_moon_direction_normalized_finite(t) -> void:
	if not _has_static("moon_direction"):
		t.assert_true(false, "SceneLook.moon_direction() -> Vector3 missing")
		return
	var d: Variant = _moon_dir()
	t.assert_true(d != null, "moon_direction() must return a Vector3 (got %s)" % str(d))
	if d == null:
		return
	var v := d as Vector3
	t.assert_true(v.is_finite(), "moon_direction must be finite (got %s)" % str(v))
	t.assert_near(v.length(), 1.0, 0.001, "moon_direction must be normalized (length %s)" % str(v.length()))


# 6. The moon is decoupled: data/daylight.json keeps the exact sun_path table
# and adds moon_glow + a 3-float moon_direction that is not derived from it.
func test_06_sun_path_unchanged_and_moon_decoupled(t) -> void:
	var parsed := _daylight_dict()
	t.assert_true(not parsed.is_empty(), "data/daylight.json must parse")
	if parsed.is_empty():
		return
	var sp: Variant = parsed.get("sun_path", null)
	t.assert_true(sp is Dictionary, "sun_path key must still be a Dictionary")
	if sp is Dictionary:
		var sp_dict := sp as Dictionary
		t.assert_true(sp_dict.size() == SUN_PATH_EXPECTED.size(),
				"sun_path must keep exactly %d keys (got %s)" % [SUN_PATH_EXPECTED.size(), str(sp_dict)])
		for k in SUN_PATH_EXPECTED.keys():
			t.assert_true(sp_dict.has(k) and _same_value(sp_dict[k], SUN_PATH_EXPECTED[k]),
					"sun_path[%s] must be unchanged: expected %s got %s" % [k, str(SUN_PATH_EXPECTED[k]), str(sp_dict.get(k, null))])
	var mg: Variant = parsed.get("moon_glow", null)
	t.assert_true(mg is Dictionary, "daylight.json must have a 'moon_glow' hour-keyed curve")
	if mg is Dictionary:
		var hours := 0
		for k in (mg as Dictionary).keys():
			if str(k).is_valid_float():
				hours += 1
		t.assert_true(hours >= 4, "moon_glow needs >= 4 hour keys (got %d)" % hours)
	var md: Variant = parsed.get("moon_direction", null)
	t.assert_true(md is Array and (md as Array).size() == 3,
			"daylight.json must have a 3-float 'moon_direction' array (got %s)" % str(md))
	if md is Array:
		var finite := true
		for c in (md as Array):
			if not (c is float or c is int) or is_nan(float(c)) or is_inf(float(c)) or absf(float(c)) > 1.0:
				finite = false
		t.assert_true(finite, "moon_direction components must be finite numbers within [-1, 1] (got %s)" % str(md))


# 7. The fixed moon direction must actually reflect into the low walking
# camera's forward water view (night-moon-and-ssr): at a ~25-32 deg pitch
# looking north (-Z), a flat horizontal plane reflects the camera ray (-V)
# to vec3(0, sin(pitch), -cos(pitch)). moon_direction must sit inside that
# forward cone (within 10 deg of every pitch in the range) and over the
# north/-Z water the reed_marsh / circumference_pond walk views look at, so
# the disc/column lands on the mid-pond water surface instead of behind it.
func test_07_moon_direction_reflects_into_forward_water_view(t) -> void:
	var parsed := _daylight_dict()
	t.assert_true(not parsed.is_empty(), "data/daylight.json must parse")
	if parsed.is_empty():
		return
	var md: Variant = parsed.get("moon_direction", null)
	t.assert_true(md is Array and (md as Array).size() == 3,
			"daylight.json must carry a 3-float moon_direction (got %s)" % str(md))
	if not (md is Array and (md as Array).size() == 3):
		return
	var dir := Vector3(float((md as Array)[0]), float((md as Array)[1]), float((md as Array)[2])).normalized()
	t.assert_true(dir.z < -0.5, "moon_direction must sit over the north/-Z water the walk view looks at (got %s)" % str(dir))
	var elev := rad_to_deg(asin(clamp(dir.y, -1.0, 1.0)))
	t.assert_true(elev >= 24.0 and elev <= 34.0,
			"moon elevation must sit inside the walking-camera pitch band 25-32 deg (got %.1f)" % elev)
	# Every pitch in the low-walking range reflects into the moon cone.
	var min_dot := 1.0
	for pitch_deg in [25.0, 28.0, 32.0]:
		var p := deg_to_rad(pitch_deg)
		var refl := Vector3(0.0, sin(p), -cos(p))  # reflect(-V) on a flat up-normal plane
		var d := refl.dot(dir)
		min_dot = minf(min_dot, d)
		t.assert_true(d >= cos(deg_to_rad(10.0)),
				"reflected walk-view direction at pitch %.0f deg must land within 10 deg of moon_direction (dot %.4f)" % [pitch_deg, d])
	t.assert_true(min_dot >= cos(deg_to_rad(10.0)),
				"the whole 25-32 deg walk pitch band must reflect onto the moon (worst dot %.4f)" % min_dot)


# 8. The moon core stays inside the AgX pre-tonemap Glow cap (night-moon job):
# peak core emission = max moon_color channel * max moon_glow keyframe value
# <= 1.15, so Glow never blooms into a milky halo. (The shader damps the
# shimmer column inside the disc core, see test_water_rework test 9.)
func test_08_moon_core_emission_within_glow_cap(t) -> void:
	var look_f := FileAccess.open("res://data/look.json", FileAccess.READ)
	var parsed: Variant = JSON.parse_string(look_f.get_as_text()) if look_f != null else null
	t.assert_true(parsed is Dictionary, "data/look.json must parse")
	if not (parsed is Dictionary):
		return
	var mc: Variant = (parsed as Dictionary).get("water_moon_color", null)
	t.assert_true(mc is Array and (mc as Array).size() == 3, "look.json must carry a 3-float water_moon_color")
	if not (mc is Array and (mc as Array).size() == 3):
		return
	var max_ch := 0.0
	for c in (mc as Array):
		t.assert_true(c is float or c is int, "water_moon_color components must be numbers")
		max_ch = maxf(max_ch, float(c))
	var dl := _daylight_dict()
	var mg: Variant = dl.get("moon_glow", null)
	t.assert_true(mg is Dictionary, "daylight.json must carry the moon_glow curve")
	if not (mg is Dictionary):
		return
	var max_glow := 0.0
	for k in (mg as Dictionary).keys():
		var v: Variant = (mg as Dictionary)[k]
		if v is float or v is int:
			max_glow = maxf(max_glow, float(v))
	var core := max_ch * max_glow
	t.assert_true(core <= 1.15,
			"peak moon core emission (max moon_color channel %.3f * max moon_glow %.3f = %.3f) must stay <= 1.15" % [max_ch, max_glow, core])