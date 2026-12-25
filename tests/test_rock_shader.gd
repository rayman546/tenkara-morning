extends RefCounted

# Rock highlight ceiling + splash wetness (2026-12-23 HD-2D atmosphere
# research): the rock shader's lit-plane light_tone ceiling was lowered from
# 1.5 to 1.15 so sunlit cascade cliffs stop clipping into hot white
# highlights, dark_tone stays the cool grey-brown so crevices keep depth, and
# optional splash-wetness uniforms darken/gloss rocks near the water without
# touching rocks far from it (default splash_wetness 0.0 / water_surface_y
# -999.0 = disabled). SceneLook.rock_material() must wire light_tone and the
# splash uniforms from data/look.json, and the shader source must load as a
# clean Shader resource (the runner's ErrorTrap fails the test on any
# ERROR_TYPE_SHADER/SCRIPT error raised while these run).

const ROCK_SHADER := "res://game/shaders/rock.gdshader"
const LOOK_PATH := "res://data/look.json"


func _load_look(t) -> Dictionary:
	var f := FileAccess.open(LOOK_PATH, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % LOOK_PATH)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object" % LOOK_PATH)
	if not (parsed is Dictionary):
		return {}
	return parsed as Dictionary


func _shader_code(t) -> String:
	t.assert_true(ResourceLoader.exists(ROCK_SHADER), "%s must exist" % ROCK_SHADER)
	var sh := load(ROCK_SHADER) as Shader
	t.assert_true(sh != null, "%s must load as a Shader resource" % ROCK_SHADER)
	if sh == null:
		return ""
	t.assert_true(not sh.code.is_empty(), "the rock shader must carry source code")
	return sh.code


## The numeric default of `uniform float <name> ... = <number>;`, or NAN.
func _uniform_default(code: String, name: String) -> float:
	var re := RegEx.new()
	re.compile("uniform float " + name + "[^=]*=[ \\t]*(-?[0-9]+(?:\\.[0-9]+)?)")
	var m := re.search(code)
	if m == null:
		return NAN
	return float(m.get_string(1))


## test_reed_marsh (and any other area test) may leave a per-area look
## override in SceneLook._area_look (static); load_look() overlays it on
## data/look.json, so rock_material() would read e.g. Heron Reach's
## rock_light_tone 2.2 instead of the global ~1.15. Capture the current
## overrides, run `body` with them cleared through the public
## SceneLook.set_area_look({}), and restore them on every path — including
## early returns inside `body` — so this file neither reads a previous
## test's leak nor leaks its own overrides into later tests.
func _with_clean_area_look(body: Callable) -> void:
	var prev: Dictionary = SceneLook._area_look.duplicate(true)
	SceneLook.set_area_look({})
	body.call()
	SceneLook.set_area_look(prev)


## 1) The lit-plane ceiling is lowered: look.json rock_light_tone and the
## shader default are both <= 1.2 (was 1.5, which clipped hot on sunlit
## cascade cliffs), dark_tone stays in the cool grey-brown band so crevices
## keep depth, and SceneLook.rock_material() wires the same value through.
## Isolated from any earlier test's area look overrides (see
## _with_clean_area_look).
func test_light_tone_ceiling_is_low_and_wired(t) -> void:
	_with_clean_area_look(func() -> void: _light_tone_ceiling_checks(t))


func _light_tone_ceiling_checks(t) -> void:
	var code := _shader_code(t)
	if code.is_empty():
		return
	var look := _load_look(t)
	if look.is_empty():
		return
	var lit := float(look.get("rock_light_tone", NAN))
	t.assert_true(is_finite(lit) and lit <= 1.2, "rock_light_tone must be <= 1.2 (got %s)" % str(lit))
	var dark := float(look.get("rock_dark_tone", NAN))
	t.assert_true(is_finite(dark) and dark >= 0.4 and dark <= 0.6, "rock_dark_tone must stay a cool grey-brown ~0.5 (got %s)" % str(dark))
	var shader_lit := _uniform_default(code, "light_tone")
	t.assert_true(not is_nan(shader_lit) and shader_lit <= 1.2, "the shader light_tone default must be <= 1.2 (got %s)" % str(shader_lit))
	var sm := SceneLook.rock_material()
	t.assert_true(sm != null and sm.shader != null, "SceneLook.rock_material() must return a ShaderMaterial")
	if sm == null or sm.shader == null:
		return
	t.assert_near(float(sm.get_shader_parameter("light_tone")), lit, 0.0001, "rock_material() light_tone must match look.json")


## 2) The shader source is a clean spatial shader: it loads as a Shader
## resource with vertex + fragment stages, and every declared uniform can be
## applied to a ShaderMaterial without a shader error (the runner's ErrorTrap
## turns any ERROR_TYPE_SHADER hit into a failure).
func test_shader_compiles_clean_with_zero_errors(t) -> void:
	var code := _shader_code(t)
	if code.is_empty():
		return
	t.assert_true(code.contains("shader_type spatial"), "the rock shader must stay a spatial shader")
	t.assert_true(code.contains("void vertex()"), "the rock shader must keep its vertex stage")
	t.assert_true(code.contains("void fragment()"), "the rock shader must keep its fragment stage")
	var sh := load(ROCK_SHADER) as Shader
	if sh == null:
		return
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var uniforms := sh.get_shader_uniform_list()
	t.assert_true(not uniforms.is_empty(), "the rock shader must declare uniforms")
	var names: Array[String] = []
	for u in uniforms:
		names.append(String((u as Dictionary).get("name", "")))
	for wanted in ["base_color", "roughness", "light_tone", "splash_wetness", "splash_height_m", "water_surface_y"]:
		t.assert_true(wanted in names, "the rock shader must declare uniform '%s'" % wanted)
	t.assert_true(sm.shader == sh, "the rock material must compile against the rock shader")


## 3) The splash-wetness uniforms exist with dry defaults, and at those
## defaults a rock is untouched: splash_wetness 0.0 gates the whole effect and
## water_surface_y -999.0 sits far below every rock, so the albedo stays at
## *albedo_scale and the roughness at the dry value. Isolated from any
## earlier test's area look overrides (see _with_clean_area_look).
func test_splash_defaults_leave_dry_rocks_untouched(t) -> void:
	_with_clean_area_look(func() -> void: _splash_defaults_checks(t))


func _splash_defaults_checks(t) -> void:
	var code := _shader_code(t)
	if code.is_empty():
		return
	t.assert_true(
		code.contains("uniform float splash_wetness : hint_range(0.0, 1.0) = 0.0;"),
		"the shader must declare splash_wetness (hint_range 0..1) defaulting to 0.0 (disabled)"
	)
	t.assert_true(
		code.contains("uniform float splash_height_m = 0.65;"),
		"the shader must declare splash_height_m = 0.65"
	)
	t.assert_true(
		code.contains("uniform float water_surface_y = -999.0;"),
		"the shader must declare water_surface_y = -999.0 (disabled by default)"
	)
	# The effect is gated on splash_wetness and only darkens up to *0.65 /
	# roughness toward 0.35, so splash_f == 0 (the defaults) changes nothing.
	t.assert_true(code.contains("splash_wetness * (1.0 - clamp("), "splash_f must be gated by splash_wetness")
	t.assert_true(code.contains("mix(1.0, 0.65, splash_f)"), "the albedo must darken up to *0.65 by splash_f")
	t.assert_true(code.contains("mix(roughness, 0.35, splash_f)"), "the roughness must drop toward 0.35 by splash_f")
	var sm := SceneLook.rock_material()
	if sm == null:
		return
	t.assert_near(float(sm.get_shader_parameter("splash_wetness")), 0.0, 0.0001, "splash_wetness must default to 0.0 (dry rocks untouched)")
	t.assert_near(float(sm.get_shader_parameter("water_surface_y")), -999.0, 0.0001, "water_surface_y must default to -999.0 (effect disabled)")
	t.assert_near(float(sm.get_shader_parameter("splash_height_m")), 0.65, 0.0001, "splash_height_m must default to 0.65")


## 4) Per-area overrides are intended behaviour: an area's "look" dictionary
## replaces keys of data/look.json (Heron Reach rides it with rock_light_tone
## 2.2), so rock_material() must pick the override up — then the previous
## overrides are restored so this test leaks nothing.
func test_area_look_override_reaches_rock_material(t) -> void:
	var prev: Dictionary = SceneLook._area_look.duplicate(true)
	SceneLook.set_area_look({"rock_light_tone": 2.2})
	var sm := SceneLook.rock_material()
	t.assert_true(sm != null and sm.shader != null, "SceneLook.rock_material() must return a ShaderMaterial")
	if sm != null and sm.shader != null:
		t.assert_near(float(sm.get_shader_parameter("light_tone")), 2.2, 0.0001, "rock_material() must pick up a per-area rock_light_tone override")
	SceneLook.set_area_look(prev)