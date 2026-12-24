extends RefCounted

# Water rework phases 1 + 3 + 5.6 (docs/design/2026-12-23-water-rework-design.md
# 5.1/5.2/5.3/5.4/5.5 + 5.6): the water shader is now the transparent depth-safe
# surface (render_mode blend_mix, depth_draw_never, cull_back) with
# reverse-Z depth reconstruction (raw depth into INV_PROJECTION_MATRIX, no
# * 2.0 - 1.0 remap), a shallow->deep depth gradient, a lacy G-channel foam
# collar, R-channel dual-scrolling shallow caustics and an alpha feather that
# laps the water into the banks; pond vs stream keep distinct presets from
# data/look.json, the moon stays DECOUPLED from daylight_mul, and 5.6 adds the
# custom rippled SSR (screen texture, gated march, fishing_view_mix damping).
# All checks are dynamic so a missing API prints a FAIL line, never a SCRIPT ERROR.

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
	"water_depth_range",
	"water_feather_depth",
	"water_foam_width_pond",
	"water_foam_width_stream",
	"water_foam_scale",
	"water_foam_strength",
	"water_caustic_depth",
	"water_caustic_strength",
	"water_caustic_scale",
	"water_ssr_enabled",
	"water_ssr_strength_pond",
	"water_ssr_strength_stream",
	"water_ssr_tint",
	"water_ssr_ripple_strength",
]

# Uniforms the shader must expose (5.2/5.3 wave normals + 5.5 moon + 5.1/5.3/
# 5.4 depth gradient, foam and caustics + 5.6 custom rippled SSR).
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
	"depth_tex",
	"depth_range",
	"feather_depth",
	"foam_width",
	"foam_scale",
	"foam_strength",
	"caustic_depth",
	"caustic_strength",
	"caustic_scale",
	"caustic_foam_tex",
	"screen_tex",
	"ssr_enabled",
	"ssr_strength",
	"ssr_tint",
	"ssr_ripple_strength",
	"fishing_view_mix",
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


## 1. The shader is the transparent depth-safe spatial shader of this phase
## (blend_mix + depth_draw_never, water-rework 5.1) and carries every new
## uniform; the reverse-Z depth reconstruction feeds RAW depth into
## INV_PROJECTION_MATRIX (NO * 2.0 - 1.0 remap).
func test_shader_is_transparent_cull_back_with_new_uniforms(t) -> void:
	t.assert_true(ResourceLoader.exists(WATER_SHADER_PATH), "%s must exist" % WATER_SHADER_PATH)
	var sh := load(WATER_SHADER_PATH) as Shader
	t.assert_true(sh != null, "water shader must load as a Shader resource")
	if sh == null:
		return
	var code := sh.code
	t.assert_true(code.contains("shader_type spatial"), "water shader must stay a spatial shader")
	t.assert_true(code.contains("render_mode blend_mix"), "water shader must render with blend_mix (transparent)")
	t.assert_true(code.contains("depth_draw_never"), "water shader must never write depth (depth_draw_never)")
	t.assert_true(code.contains("cull_back"), "water shader must keep render_mode cull_back")
	for u in SHADER_UNIFORMS:
		t.assert_true(code.contains("uniform") and code.contains(u), "water shader must declare uniform '%s'" % u)
	# Reverse-Z depth reconstruction (5.1): hint_depth_texture + raw depth into
	# INV_PROJECTION_MATRIX, and the depth gap formula.
	t.assert_true(code.contains("hint_depth_texture"), "depth_tex must use hint_depth_texture (engine depth buffer)")
	var inv_line := code.find("INV_PROJECTION_MATRIX")
	t.assert_true(inv_line >= 0, "reverse-Z depth must reconstruct the view position with INV_PROJECTION_MATRIX")
	if inv_line >= 0:
		t.assert_true(
			not code.get_slice("\n", inv_line).contains("2.0 - 1.0"),
			"raw depth must go straight into INV_PROJECTION_MATRIX (no * 2.0 - 1.0 remap)"
		)
	t.assert_true(code.contains("water_depth = max("), "water_depth must be the clamped surface-to-bed gap")
	t.assert_true(code.contains("ALPHA ="), "alpha must feather at the shoreline (water_depth < feather_depth)")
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


## 6. Depth gradient, foam and caustic tunables (water-rework 5.1/5.3/5.4)
## reach the material from look.json, the caustic/foam tile is bound on both
## presets, streams get the wider foam collar, and depth_range sits in the
## design's 1.2-1.8 m window.
func test_depth_foam_caustic_params_come_from_look_json(t) -> void:
	var look := _load_look()
	if look.is_empty():
		return
	for kind in ["pond", "stream"]:
		var sm := _mat(t, kind)
		if sm == null:
			continue
		t.assert_near(float(sm.get_shader_parameter("depth_range")), float(look.get("water_depth_range", 1.5)), EPS, "%s depth_range must come from look.json water_depth_range" % kind)
		t.assert_near(float(sm.get_shader_parameter("feather_depth")), float(look.get("water_feather_depth", 0.08)), EPS, "%s feather_depth must come from look.json water_feather_depth" % kind)
		var foam_key := "water_foam_width_pond" if kind == "pond" else "water_foam_width_stream"
		t.assert_near(float(sm.get_shader_parameter("foam_width")), float(look.get(foam_key, 0.17)), EPS, "%s foam_width must come from look.json %s" % [kind, foam_key])
		t.assert_near(float(sm.get_shader_parameter("caustic_depth")), float(look.get("water_caustic_depth", 0.4)), EPS, "%s caustic_depth must come from look.json water_caustic_depth" % kind)
		t.assert_near(float(sm.get_shader_parameter("caustic_strength")), float(look.get("water_caustic_strength", 0.55)), EPS, "%s caustic_strength must come from look.json water_caustic_strength" % kind)
		var tex: Variant = sm.get_shader_parameter("caustic_foam_tex")
		t.assert_true(tex is Texture2D, "%s water material must have the caustic_foam tile bound" % kind)
	var pond_sm := _mat(t, "pond")
	var stream_sm := _mat(t, "stream")
	if pond_sm == null or stream_sm == null:
		return
	t.assert_true(float(pond_sm.get_shader_parameter("depth_range")) >= 1.2 and float(pond_sm.get_shader_parameter("depth_range")) <= 1.8, "depth_range must sit in the design's 1.2-1.8 m window")
	t.assert_true(float(pond_sm.get_shader_parameter("feather_depth")) > 0.0 and float(pond_sm.get_shader_parameter("feather_depth")) < 0.2, "feather_depth must feather within the bank line (< 0.2 m)")
	t.assert_true(float(stream_sm.get_shader_parameter("foam_width")) > float(pond_sm.get_shader_parameter("foam_width")), "stream foam collar must be wider (broken streaks) than the pond's")


## 7. Custom rippled SSR (water-rework 5.6): the shader samples the screen
## texture with the right hints, gates the ray-march behind uniform bool
## ssr_enabled (disabling skips it cleanly), marches along reflect(view_dir,
## view_normal) with a thickness tolerance and a fixed step budget, compares
## hit depths in view space (-pos.z) for reverse-Z safety, perturbs the hit UV
## by ssr_ripple_strength and blends everything inside EMISSION. fishing_view_mix
## damps SSR (mix(1.0, 0.35, ...)) and peak foam brightness (mix(1.0, 0.72,
## ...)) in the overhead fishing view.
func test_ssr_march_is_gated_and_view_space_safe(t) -> void:
	t.assert_true(ResourceLoader.exists(WATER_SHADER_PATH), "%s must exist" % WATER_SHADER_PATH)
	var sh := load(WATER_SHADER_PATH) as Shader
	t.assert_true(sh != null, "water shader must load as a Shader resource")
	if sh == null:
		return
	var code := sh.code
	# Screen texture sampling hints (5.6).
	t.assert_true(code.contains("hint_screen_texture"), "SSR must sample the screen texture (hint_screen_texture)")
	t.assert_true(code.contains("filter_linear_mipmap"), "the screen texture must be filter_linear_mipmap")
	t.assert_true(code.contains("repeat_disable"), "the screen texture must be repeat_disable")
	t.assert_true(code.contains("uniform sampler2D screen_tex"), "the shader must declare the screen_tex sampler")
	# Quality toggle gates the march.
	t.assert_true(code.contains("uniform bool ssr_enabled"), "the shader must expose uniform bool ssr_enabled (quality toggle)")
	var gate := code.find("if (ssr_enabled)")
	if gate < 0:
		gate = code.find("if ssr_enabled")
	t.assert_true(gate >= 0, "the SSR ray-march must be gated by ssr_enabled so disabling skips it cleanly")
	# View-space march along the reflected view direction with a thickness.
	t.assert_true(code.contains("reflect(view_dir"), "SSR must march along reflect(view_dir, view_normal)")
	t.assert_true(code.contains("SSR_THICKNESS"), "SSR must apply a thickness tolerance on the hit")
	t.assert_true(code.contains("SSR_STEPS") and code.contains("SSR_REFINE"), "SSR must use a fixed coarse+refine step budget")
	# Reverse-Z safe: hit depths compared in view space (-pos.z).
	t.assert_true(code.contains("d_march = -p.z") and code.contains("d_scene = -sv.z"), "SSR hit depths must compare in view space (-pos.z) for reverse-Z safety")
	# Ripple perturbation + fishing-view damping formulas land in the shader.
	t.assert_true(code.contains("ssr_ripple_strength"), "SSR hit UV must be perturbed by ssr_ripple_strength")
	t.assert_true(code.contains("uniform float fishing_view_mix : hint_range(0.0, 1.0)"), "fishing_view_mix must be a 0..1 uniform")
	t.assert_true(code.contains("mix(1.0, 0.35, fishing_view_mix)"), "SSR strength must damp by mix(1.0, 0.35, fishing_view_mix) in the fishing view")
	t.assert_true(code.contains("mix(1.0, 0.72, fishing_view_mix)"), "peak foam brightness must damp by mix(1.0, 0.72, fishing_view_mix) in the fishing view")
	# SSR blends inside EMISSION (all reflections stay emission).
	var ssr_emit := code.find("EMISSION += ssr_col")
	t.assert_true(ssr_emit >= 0, "the SSR term must be added in EMISSION (reflections stay emission)")
	if ssr_emit >= 0:
		t.assert_true(not code.get_slice("\n", ssr_emit).contains("daylight_mul"), "the SSR emission line must not scale by daylight_mul")


## 8. SSR tunables come from data/look.json: the pond keeps steadier, stronger
## reflections than the (lower/fragmented) stream, ssr_enabled defaults on, the
## soft darkened tint and ripple strength are data-driven, and fishing_view_mix
## starts at 0.0 (walking view) until area_base pushes the camera blend.
func test_ssr_params_come_from_look_json(t) -> void:
	var look := _load_look()
	if look.is_empty():
		return
	for key in ["water_ssr_enabled", "water_ssr_strength_pond", "water_ssr_strength_stream", "water_ssr_tint", "water_ssr_ripple_strength"]:
		t.assert_true(look.has(key), "data/look.json must contain key '%s'" % key)
	var pond := _mat(t, "pond")
	var stream := _mat(t, "stream")
	if pond == null or stream == null:
		return
	# Quality toggle: on by default on both presets.
	for sm in [pond, stream]:
		var on: Variant = sm.get_shader_parameter("ssr_enabled")
		var on_ok := false
		if on is bool:
			on_ok = on as bool
		elif on is int:
			on_ok = (on as int) != 0
		t.assert_true(on_ok, "ssr_enabled must default to true")
	# Strength per kind from look.json; pond steadier/stronger than stream.
	var pond_ssr: Variant = pond.get_shader_parameter("ssr_strength")
	var stream_ssr: Variant = stream.get_shader_parameter("ssr_strength")
	t.assert_true(pond_ssr != null and stream_ssr != null, "both presets must expose ssr_strength")
	if pond_ssr == null or stream_ssr == null:
		return
	t.assert_near(float(pond_ssr), float(look.get("water_ssr_strength_pond", 0.45)), EPS, "pond ssr_strength must come from look.json water_ssr_strength_pond")
	t.assert_near(float(stream_ssr), float(look.get("water_ssr_strength_stream", 0.3)), EPS, "stream ssr_strength must come from look.json water_ssr_strength_stream")
	t.assert_true(float(pond_ssr) > float(stream_ssr), "pond SSR must be stronger (steadier) than the stream's (lower/fragmented)")
	# Tint + ripple strength are data-driven.
	var tint: Variant = pond.get_shader_parameter("ssr_tint")
	t.assert_true(tint is Vector3, "ssr_tint must be a vec3 uniform")
	if tint is Vector3:
		var arr: Variant = look.get("water_ssr_tint")
		if arr is Array and (arr as Array).size() == 3:
			var tc := Vector3(float((arr as Array)[0]), float((arr as Array)[1]), float((arr as Array)[2]))
			t.assert_true((tint as Vector3).distance_to(tc) < 0.01, "ssr_tint must come from look.json water_ssr_tint")
	t.assert_near(float(pond.get_shader_parameter("ssr_ripple_strength")), float(look.get("water_ssr_ripple_strength", 0.45)), EPS, "ssr_ripple_strength must come from look.json water_ssr_ripple_strength")
	# fishing_view_mix starts at 0.0 (walking view) on both presets.
	t.assert_near(float(pond.get_shader_parameter("fishing_view_mix")), 0.0, EPS, "fishing_view_mix must start at 0.0 (walking view)")
	t.assert_near(float(stream.get_shader_parameter("fishing_view_mix")), 0.0, EPS, "fishing_view_mix must start at 0.0 (walking view)")


## The full source line containing character offset `idx`.
func _line_of(code: String, idx: int) -> String:
	var start := code.rfind("\n", idx) + 1
	var end := code.find("\n", idx)
	if end < 0:
		end = code.length()
	return code.substr(start, end - start)


## 9. Night gate (night-moon-and-ssr): the sun sparkle term AND the sun_band
## term are both multiplied by clamp(1.0 - moon_glow, 0.0, 1.0) so daytime
## sun glitter smoothly clears out as moon_glow ramps up at dusk, while the
## sky Fresnel lift stays unscaled. The moon column is damped inside the disc
## core ((1.0 - moon_disc)) so the core emission never crosses the AgX
## pre-tonemap Glow threshold into a milky halo.
func test_sun_terms_are_gated_by_moon_glow(t) -> void:
	t.assert_true(ResourceLoader.exists(WATER_SHADER_PATH), "%s must exist" % WATER_SHADER_PATH)
	var sh := load(WATER_SHADER_PATH) as Shader
	t.assert_true(sh != null, "water shader must load as a Shader resource")
	if sh == null:
		return
	var code := sh.code
	# The gate itself.
	t.assert_true(
		code.contains("sun_gate = clamp(1.0 - moon_glow, 0.0, 1.0)"),
		"the shader must define sun_gate = clamp(1.0 - moon_glow, 0.0, 1.0)"
	)
	if not code.contains("sun_gate = clamp(1.0 - moon_glow, 0.0, 1.0)"):
		return
	# The sun sparkle line carries the gate ...
	var sparkle_line := code.find("sparkle * glitter_strength")
	t.assert_true(sparkle_line >= 0, "the sun sparkle emission line must exist")
	if sparkle_line >= 0:
		t.assert_true(
			_line_of(code, sparkle_line).contains("sun_gate"),
			"the sun sparkle term must be multiplied by sun_gate (1.0 - moon_glow)"
		)
	# ... and so does the sun_band line (match the EMISSION term, not the
	# uniform declaration).
	var band_line := code.find("* sun_band_strength *")
	t.assert_true(band_line >= 0, "the sun_band emission line must exist")
	if band_line >= 0:
		t.assert_true(
			_line_of(code, band_line).contains("sun_gate"),
			"the sun_band term must be multiplied by sun_gate (1.0 - moon_glow)"
		)
	# The sky Fresnel lift is NOT gated (it stays through the night).
	var refl_def := code.find("vec3 refl_col = sky_color.rgb * fres * refl")
	t.assert_true(refl_def >= 0, "the sky Fresnel lift (refl_col) must stay defined")
	if refl_def >= 0:
		t.assert_true(
			not _line_of(code, refl_def).contains("sun_gate") and not _line_of(code, refl_def).contains("moon_glow"),
			"the sky Fresnel lift must not be gated by moon_glow/sun_gate"
		)
	# Moon column damped inside the disc core: disc + col <= 1.0 so the core
	# emission stays <= max moon_color channel * moon_glow (AgX Glow cap).
	t.assert_true(
		code.contains("* (1.0 - moon_disc)"),
		"the moon column must be damped by (1.0 - moon_disc) so the core emission stays inside the Glow cap"
	)