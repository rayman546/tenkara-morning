extends RefCounted

# Water rework phase 1 (docs/design/2026-12-23-water-rework-design.md 5.1/5.2/
# 5.3/5.5): the water shader gains optional dual-scrolling wave normals and a
# DECOUPLED moon reflection (own moon_glow curve, fixed moon_direction, never
# scaled by daylight_mul), pond vs stream get distinct presets from
# data/look.json, and the surface stays OPAQUE (render_mode cull_back, no
# blend) until the transparency job. All checks are dynamic so a missing API
# prints a FAIL line, never a SCRIPT ERROR.

const WATER_SHADER_PATH := "res://game/shaders/water.gdshader"
const EPS := 0.0001

const LOOK_REWORK_KEYS: Array[String] = [
	"water_wave_normal_strength_pond",
	"water_wave_normal_strength_stream",
	"water_wave_normal_scale",
	"water_wave_normal_speed",
	"water_wave_normal_x_stretch",
	"water_moon_color",
	"water_moon_disc_cos_pond",
	"water_moon_disc_cos_stream",
	"water_moon_disc_softness_pond",
	"water_moon_disc_softness_stream",
	"water_moon_column_strength",
	"water_moon_column_exp",
]

# Uniforms the phase-1 shader must expose (5.2/5.3 wave normals + 5.5 moon).
const SHADER_UNIFORMS: Array[String] = [
	"wave_normal_tex",
	"wave_normal_strength",
	"wave_normal_scale",
	"wave_normal_speed",
	"wave_normal_x_stretch",
	"moon_direction",
	"moon_color",
	"moon_glow",
	"moon_disc_cos",
	"moon_disc_softness",
	"moon_column_strength",
	"moon_column_exp",
]


func _load_look() -> Dictionary:
	var f := FileAccess.open("res://data/look.json", FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


func _mat(t, kind: String) -> ShaderMaterial:
	var mat: Variant = SceneLook.water_material(Color(0.2, 0.45, 0.6), kind)
	t.assert_true(mat is ShaderMaterial, "SceneLook.water_material(color, '%s') must return a ShaderMaterial" % kind)
	if not (mat is ShaderMaterial):
		return null
	return mat as ShaderMaterial


## 1. The shader stays the opaque cull_back spatial shader of this phase and
## carries every new uniform; transparency (blend_mix / depth_draw_never) is
## the NEXT job and must not have landed yet.
func test_shader_is_opaque_cull_back_with_new_uniforms(t) -> void:
	t.assert_true(ResourceLoader.exists(WATER_SHADER_PATH), "%s must exist" % WATER_SHADER_PATH)
	var sh := load(WATER_SHADER_PATH) as Shader
	t.assert_true(sh != null, "water shader must load as a Shader resource")
	if sh == null:
		return
	var code := sh.code
	t.assert_true(code.contains("shader_type spatial"), "water shader must stay a spatial shader")
	t.assert_true(code.contains("render_mode cull_back"), "water shader must keep render_mode cull_back (opaque) in this job")
	t.assert_true(not code.contains("blend_mix"), "transparency (blend_mix) belongs to the NEXT job; this one stays opaque")
	for u in SHADER_UNIFORMS:
		t.assert_true(code.contains("uniform") and code.contains(u), "water shader must declare uniform '%s'" % u)
	# The moon block must live in EMISSION and must not be scaled by daylight_mul.
	var moon_block := code.find("moon_emit")
	t.assert_true(moon_block >= 0, "water shader must compute the moon emission")
	if moon_block >= 0:
		var emit_line := code.find("EMISSION += moon_emit", moon_block)
		t.assert_true(emit_line >= 0, "the moon term must be added in EMISSION (all reflections stay emission)")
		if emit_line >= 0:
			t.assert_true(not code.get_slice("\n", emit_line).contains("daylight_mul"), "the moon emission must never be scaled by daylight_mul")


## 2. look.json carries every phase-1 water tunable.
func test_look_json_has_water_rework_keys(t) -> void:
	var look := _load_look()
	t.assert_true(not look.is_empty(), "data/look.json must parse")
	if look.is_empty():
		return
	for key in LOOK_REWORK_KEYS:
		t.assert_true(look.has(key), "data/look.json must contain key '%s'" % key)


## 3. Pond and stream presets differ: flow (0 vs data-driven), wave-normal
## relief and stretch, and the moon disc crispness/brokenness.
func test_pond_and_stream_presets_differ(t) -> void:
	var look := _load_look()
	if look.is_empty():
		return
	var pond := _mat(t, "pond")
	var stream := _mat(t, "stream")
	if pond == null or stream == null:
		return
	# Flow: pond is still, stream drifts at water_flow_speed.
	t.assert_near(float(pond.get_shader_parameter("flow_speed")), 0.0, EPS, "pond flow_speed must be 0.0")
	t.assert_near(float(stream.get_shader_parameter("flow_speed")), float(look.get("water_flow_speed", 0.0)), EPS, "stream flow_speed must come from look.json")
	# Wave normals: strengths and stretch differ per kind, values from look.json.
	var pond_ws: Variant = pond.get_shader_parameter("wave_normal_strength")
	var stream_ws: Variant = stream.get_shader_parameter("wave_normal_strength")
	t.assert_true(pond_ws != null and stream_ws != null, "both presets must expose wave_normal_strength")
	if pond_ws == null or stream_ws == null:
		return
	t.assert_near(float(pond_ws), float(look.get("water_wave_normal_strength_pond", 0.0)), EPS, "pond wave_normal_strength must come from look.json")
	t.assert_near(float(stream_ws), float(look.get("water_wave_normal_strength_stream", 0.0)), EPS, "stream wave_normal_strength must come from look.json")
	t.assert_true(float(stream_ws) > float(pond_ws), "stream wave relief must be stronger than the pond's (gentle vs livelier)")
	t.assert_near(float(pond.get_shader_parameter("wave_normal_x_stretch")), 1.0, EPS, "pond wave normals must stay isotropic (x_stretch 1.0)")
	t.assert_true(float(stream.get_shader_parameter("wave_normal_x_stretch")) < 1.0, "stream wave normals must stretch downstream along +x (x_stretch < 1)")
	# Moon disc: crisp/round on the pond, softer/broken on the stream.
	var pond_cos: Variant = pond.get_shader_parameter("moon_disc_cos")
	var stream_cos: Variant = stream.get_shader_parameter("moon_disc_cos")
	t.assert_true(pond_cos != null and stream_cos != null, "both presets must expose moon_disc_cos")
	if pond_cos == null or stream_cos == null:
		return
	t.assert_near(float(pond_cos), float(look.get("water_moon_disc_cos_pond", 0.995)), EPS, "pond moon_disc_cos must come from look.json")
	t.assert_near(float(stream_cos), float(look.get("water_moon_disc_cos_stream", 0.995)), EPS, "stream moon_disc_cos must come from look.json")
	t.assert_true(float(stream_cos) < float(pond_cos), "the stream moon disc must be softer/broken (lower cos) than the pond's crisp disc")


## 4. The seamless wave-normal tile is bound on both presets (the tile ships
## in the repo; strength 0 would mean the optional path stayed dark).
func test_wave_normal_texture_is_bound(t) -> void:
	for kind in ["pond", "stream"]:
		var sm := _mat(t, kind)
		if sm == null:
			continue
		var tex: Variant = sm.get_shader_parameter("wave_normal_tex")
		t.assert_true(tex is Texture2D, "%s water material must have the wave_normal_tex tile bound" % kind)
		t.assert_true(float(sm.get_shader_parameter("wave_normal_strength")) > 0.0, "%s water material must have a non-zero wave_normal_strength" % kind)


## 5. moon_glow is DECOUPLED from daylight_mul: at night daylight_mul sits at
## its ~0.08 floor while moon_glow reaches 1.0; at noon the reverse. The
## moon_direction uniform tracks SceneLook.moon_direction() (never sun_path).
func test_moon_glow_is_decoupled_from_daylight_mul(t) -> void:
	var look := SceneLook.new()
	t.assert_true(look != null, "SceneLook must instantiate")
	if look == null:
		return
	var sm := _mat(t, "pond")
	if sm == null:
		return
	look.water_mats.append(sm)
	# Night: moon full, daylight floor.
	look.apply_daylight(22.0)
	var night_glow: Variant = sm.get_shader_parameter("moon_glow")
	var night_mul: Variant = sm.get_shader_parameter("daylight_mul")
	t.assert_true(night_glow != null and night_mul != null, "apply_daylight must push moon_glow and daylight_mul")
	if night_glow == null or night_mul == null:
		return
	t.assert_near(float(night_glow), SceneLook.moon_glow_at(22.0), EPS, "night moon_glow must equal SceneLook.moon_glow_at(22)")
	t.assert_true(float(night_glow) > 0.9, "moon_glow must be ~1.0 deep at night (22:00)")
	t.assert_true(float(night_mul) < 0.2, "daylight_mul must sit at its midnight floor (< 0.2) while the moon stays full")
	var night_dir: Variant = sm.get_shader_parameter("moon_direction")
	t.assert_true(night_dir is Vector3 and (night_dir as Vector3).distance_to(SceneLook.moon_direction()) < 0.001, "moon_direction uniform must track SceneLook.moon_direction()")
	# Noon: no moon, full daylight — the two curves are independent.
	look.apply_daylight(12.0)
	t.assert_near(float(sm.get_shader_parameter("moon_glow")), 0.0, EPS, "moon_glow must be 0.0 at noon")
	t.assert_true(float(sm.get_shader_parameter("daylight_mul")) > 0.9, "daylight_mul must be ~1.0 at noon")
	# The moon direction must not have moved with the sun (decoupling).
	t.assert_true((sm.get_shader_parameter("moon_direction") as Vector3).distance_to(SceneLook.moon_direction()) < 0.001, "moon_direction must stay fixed regardless of the hour")