extends RefCounted

# Fake canopy god-rays (docs/design/2026-12-23 HD-2D atmosphere research):
# game/shaders/fake_god_rays.gdshader must be a pure-math additive shader —
# blend_add, no depth writes, no shadows/fog, ZERO texture reads of any kind
# (no sampler2D, no hint_depth_texture, no hint_screen_texture, no texture())
# — exposing the documented uniform set (ray_color, intensity, ray_count,
# ray_contrast, sway_speed, edge_softness, length_falloff, near_fade_start,
# near_fade_end) with a warm pale ivory default that keeps R-B <= 42/255.

const GOD_RAYS_SHADER_PATH := "res://game/shaders/fake_god_rays.gdshader"

const GOD_RAYS_UNIFORMS: Array[String] = [
	"ray_color",
	"intensity",
	"ray_count",
	"ray_contrast",
	"sway_speed",
	"edge_softness",
	"length_falloff",
	"near_fade_start",
	"near_fade_end",
]


## Shader source with // and /* */ comments stripped, so substring checks
## cannot be fooled by documentation text.
static func _code_without_comments(code: String) -> String:
	var out := ""
	var i := 0
	var in_block_comment := false
	while i < code.length():
		if in_block_comment:
			var end := code.find("*/", i)
			if end < 0:
				break
			in_block_comment = false
			i = end + 2
		elif code[i] == "/" and i + 1 < code.length() and code[i + 1] == "/":
			var nl := code.find("\n", i)
			i = code.length() if nl < 0 else nl
		elif code[i] == "/" and i + 1 < code.length() and code[i + 1] == "*":
			in_block_comment = true
			i += 2
		else:
			out += code[i]
			i += 1
	return out


func test_god_rays_shader_loads_with_expected_modes(t) -> void:
	# NOTE: ResourceLoader.load() only parses the source into a Shader
	# resource; under the headless dummy renderer the GLSL is NOT actually
	# compiled, so "loads" does not prove the fragment shader compiles on a
	# real GPU. Everything asserted here is a static source check (on the
	# comment-stripped code, so documentation text cannot satisfy them).
	t.assert_true(ResourceLoader.exists(GOD_RAYS_SHADER_PATH), "%s must exist" % GOD_RAYS_SHADER_PATH)
	var sh := ResourceLoader.load(GOD_RAYS_SHADER_PATH) as Shader
	t.assert_true(sh != null, "%s must load as a Shader resource" % GOD_RAYS_SHADER_PATH)
	if sh == null:
		return
	t.assert_eq(sh.resource_path, GOD_RAYS_SHADER_PATH, "shader must be loaded from %s" % GOD_RAYS_SHADER_PATH)
	var code := _code_without_comments(sh.code)
	t.assert_true(code.contains("shader_type spatial"), "god-rays shader must be shader_type spatial")
	for mode in ["blend_add", "depth_draw_never", "cull_disabled", "unshaded", "shadows_disabled", "fog_disabled"]:
		t.assert_true(code.contains(mode), "god-rays render_mode must contain '%s'" % mode)


func test_god_rays_shader_uses_zero_texture_reads(t) -> void:
	var sh := ResourceLoader.load(GOD_RAYS_SHADER_PATH) as Shader
	t.assert_true(sh != null, "%s must load as a Shader" % GOD_RAYS_SHADER_PATH)
	if sh == null:
		return
	var code := _code_without_comments(sh.code)
	t.assert_true(not code.contains("sampler2D"), "god-rays shader must declare no sampler2D uniforms")
	t.assert_true(not code.contains("hint_depth_texture"), "god-rays shader must not read the depth buffer (hint_depth_texture)")
	t.assert_true(not code.contains("hint_screen_texture"), "god-rays shader must not read a screen texture (hint_screen_texture)")
	# Match texture*() broadly (texture, textureLod, textureCube, textureTV,
	# textureProj, ...) so no sampler family slips through.
	var rx := RegEx.new()
	rx.compile("texture\\w*\\(")
	t.assert_true(rx.search(code) == null, "god-rays shader must not call any texture*() function (regex texture\\w*\\()")


func test_god_rays_shader_exposes_documented_uniforms(t) -> void:
	var sh := ResourceLoader.load(GOD_RAYS_SHADER_PATH) as Shader
	t.assert_true(sh != null, "%s must load as a Shader" % GOD_RAYS_SHADER_PATH)
	if sh == null:
		return
	var uniforms: Array = sh.get_shader_uniform_list()
	for name in GOD_RAYS_UNIFORMS:
		var found := false
		for u in uniforms:
			var ud := u as Dictionary
			if ud != null and ud.get("name", "") == name:
				found = true
				break
		t.assert_true(found, "god-rays shader must expose a '%s' uniform" % name)


func test_god_rays_ray_color_is_warm_pale_ivory(t) -> void:
	var sh := ResourceLoader.load(GOD_RAYS_SHADER_PATH) as Shader
	t.assert_true(sh != null, "%s must load as a Shader" % GOD_RAYS_SHADER_PATH)
	if sh == null:
		return
	t.assert_eq(_uniform_type(sh, "ray_color"), 20,
			"ray_color must be declared as a vec4 color uniform (TYPE_COLOR = 20)")
	var args := _vec4_default(sh.code, "ray_color")
	t.assert_true(args.size() == 4, "ray_color must declare a vec4(...) default (got '%s')" % str(args))
	if args.size() != 4:
		return
	var r := float(args[0])
	var b := float(args[2])
	var rb := (r - b) * 255.0
	t.assert_true(rb <= 42.0, "ray_color default must keep R-B <= 42/255 (got %.1f)" % rb)
	t.assert_true(r > float(args[1]) and float(args[1]) > b, "ray_color default must be warm ivory (r > g > b)")


func test_god_rays_intensity_defaults_in_range(t) -> void:
	var sh := ResourceLoader.load(GOD_RAYS_SHADER_PATH) as Shader
	t.assert_true(sh != null, "%s must load as a Shader" % GOD_RAYS_SHADER_PATH)
	if sh == null:
		return
	t.assert_eq(_uniform_type(sh, "intensity"), 3,
			"intensity must be declared as a float uniform (TYPE_FLOAT = 3)")
	var code := _code_without_comments(sh.code)
	var f: Variant = _default_float(code, "intensity")
	t.assert_true(f != null, "intensity must declare a numeric default")
	if f == null:
		return
	t.assert_true(f >= 0.0 and f <= 1.0, "intensity default must be within 0.0..1.0 (got %.2f)" % f)
	t.assert_true(f > 0.0, "intensity default must be > 0 so the effect is visible by default")


func test_god_rays_fades_use_defined_godot_math(t) -> void:
	# Static guards for the three GLSL/Godot footguns the reviewer flagged:
	# view space runs along negative Z, smoothstep needs edge0 < edge1, and
	# ray_contrast == 0 must not collapse the smoothstep edges together.
	var sh := ResourceLoader.load(GOD_RAYS_SHADER_PATH) as Shader
	t.assert_true(sh != null, "%s must load as a Shader" % GOD_RAYS_SHADER_PATH)
	if sh == null:
		return
	var code := _code_without_comments(sh.code)
	t.assert_true(code.contains("-VERTEX.z"),
			"near-camera fade must use negated view depth (-VERTEX.z): Godot view space runs along negative Z, so VERTEX.z is 0 (and the fade dead) for every visible fragment")
	t.assert_true(not code.contains("smoothstep(1.0, 1.0 -"),
			"right-edge fade must not call smoothstep with edge0 > edge1 (undefined in GLSL)")
	t.assert_true(code.contains("1.0 - 0.99 * clamp(ray_contrast, 0.0, 1.0)"),
			"ray_contrast must map to band width 1 - 0.99 * clamp(ray_contrast, 0, 1): 0 gives the full-range broad-haze ramp, 1 a 0.01-wide spike, and the smoothstep edges never coincide")


func test_god_rays_probe_alpha_is_nonzero_mid_quad_and_zero_at_fades(t) -> void:
	# Headless cannot render, so this probe re-implements the fragment math
	# 1:1 (hash12 / value_noise / ray / edge / len / near) with the shader's
	# own parsed defaults and asserts the alpha shape: bright somewhere in
	# the quad interior, exactly zero at both side edges, the bottom tip and
	# inside near_fade_start, and ramping up across the near-fade band.
	var sh := ResourceLoader.load(GOD_RAYS_SHADER_PATH) as Shader
	t.assert_true(sh != null, "%s must load as a Shader" % GOD_RAYS_SHADER_PATH)
	if sh == null:
		return
	var code := _code_without_comments(sh.code)
	var p := {}
	for name in ["intensity", "ray_count", "ray_contrast", "sway_speed", "edge_softness", "length_falloff", "near_fade_start", "near_fade_end"]:
		var v: Variant = _default_float(code, name)
		t.assert_true(v != null, "probe needs a numeric default for '%s'" % name)
		if v == null:
			return
		p[name] = float(v)
	var far_depth := 10.0
	var best := 0.0
	var best_uv := Vector2(0.5, 0.5)
	var i := 50
	while i >= 0:
		var j := 50
		while j >= 0:
			var a := _probe_alpha(float(i) * 0.02, float(j) * 0.02, far_depth, p, 0.0)
			if a > best:
				best = a
				best_uv = Vector2(float(i) * 0.02, float(j) * 0.02)
			j -= 1
		i -= 1
	t.assert_true(best > 0.05, "some quad pixel must be visibly lit at far depth (max alpha %.3f)" % best)
	t.assert_eq(_probe_alpha(0.0, 0.5, far_depth, p, 0.0), 0.0, "left-edge alpha must be 0")
	t.assert_eq(_probe_alpha(1.0, 0.5, far_depth, p, 0.0), 0.0, "right-edge alpha must be 0")
	t.assert_eq(_probe_alpha(0.5, 0.0, far_depth, p, 0.0), 0.0, "bottom-tip alpha must be 0")
	t.assert_eq(_probe_alpha(best_uv.x, best_uv.y, p["near_fade_start"], p, 0.0), 0.0,
			"alpha at near_fade_start must be 0 (near-camera fade)")
	var mid_depth := (float(p["near_fade_start"]) + float(p["near_fade_end"])) * 0.5
	var a_mid := _probe_alpha(best_uv.x, best_uv.y, mid_depth, p, 0.0)
	t.assert_true(a_mid > 0.0 and a_mid < best,
			"alpha must ramp through the near-fade band (mid %.3f < far %.3f)" % [a_mid, best])


func test_god_rays_fragment_output_is_linear_in_alpha(t) -> void:
	# blend_add multiplies source RGB by src.a itself, so the fragment must
	# emit ALBEDO WITHOUT alpha premultiplication — doing both squares alpha
	# (ray_color * alpha^2) and makes intensity non-linear. Asserts the
	# emitted colour/alpha relationship from the comment-stripped source:
	# ALBEDO driven by ray_color only, ALPHA carrying the computed alpha.
	var sh := ResourceLoader.load(GOD_RAYS_SHADER_PATH) as Shader
	t.assert_true(sh != null, "%s must load as a Shader" % GOD_RAYS_SHADER_PATH)
	if sh == null:
		return
	var code := _code_without_comments(sh.code)
	var albedo := _assignment_rhs(code, "ALBEDO")
	var alpha_out := _assignment_rhs(code, "ALPHA")
	t.assert_true(albedo.contains("ray_color"), "ALBEDO must be driven by ray_color (got '%s')" % albedo)
	t.assert_true(not albedo.contains("alpha"),
			"ALBEDO must NOT be premultiplied by alpha under blend_add (would square alpha; got '%s')" % albedo)
	t.assert_true(alpha_out.contains("alpha"), "ALPHA must carry the computed alpha (got '%s')" % alpha_out)


## Uniform type enum value for `name` (TYPE_*), or -1 when missing.
static func _uniform_type(sh: Shader, name: String) -> int:
	for u in sh.get_shader_uniform_list():
		var ud := u as Dictionary
		if ud != null and ud.get("name", "") == name:
			return int(ud.get("type", -1))
	return -1


## Right-hand side of the first `<lhs> = ...;` assignment in `code`.
static func _assignment_rhs(code: String, lhs: String) -> String:
	var i := code.find(lhs + " =")
	if i < 0:
		return ""
	var start := i + lhs.length() + 3
	var end := code.find(";", start)
	if end < 0:
		return ""
	return code.substr(start, end - start).strip_edges()


## The four float literals inside `uniform vec4 <name> ... = vec4(a,b,c,d)`.
static func _vec4_default(code: String, name: String) -> Array:
	var i := code.find("uniform vec4 " + name + " ")
	if i < 0:
		return []
	var open := code.find("vec4(", i)
	if open < 0:
		return []
	var close := code.find(")", open)
	if close < 0:
		return []
	var out: Array = []
	for part in code.substr(open + 5, close - open - 5).split(","):
		out.append(part.strip_edges())
	return out


## The first numeric literal after `<name> ... = ` on a uniform declaration.
static func _default_float(code: String, name: String) -> Variant:
	var i := code.find("uniform float " + name + " ")
	if i < 0:
		return null
	var j := i
	while j < code.length() and code[j] != '=':
		j += 1
	j += 1
	while j < code.length() and code[j] in " \t":
		j += 1
	var start := j
	while j < code.length() and (code[j].is_valid_int() or code[j] == "." or code[j] == "-"):
		j += 1
	if start == j:
		return null
	return code.substr(start, j - start).to_float()


# --- Alpha probe: a GDScript mirror of fake_god_rays.gdshader fragment() ---

static func _fract(x: float) -> float:
	return x - floor(x)


static func _hash12(p: Vector2) -> float:
	# Shader: vec3 p3 = fract(vec3(p.xyx) * 0.1031); fract applies AFTER the
	# multiply, so fract each component of the scaled vector.
	var p3 := Vector3(_fract(p.x * 0.1031), _fract(p.y * 0.1031), _fract(p.x * 0.1031))
	# Shader: p3 += dot(p3, p3.yzx + 33.33) adds the scalar to all components.
	var s := p3.dot(Vector3(p3.y, p3.z, p3.x) + Vector3(33.33, 33.33, 33.33))
	p3 += Vector3(s, s, s)
	return _fract((p3.x + p3.y) * p3.z)


static func _value_noise(p: Vector2) -> float:
	var i := Vector2(floor(p.x), floor(p.y))
	var f := p - i
	f = f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	var a := _hash12(i)
	var b := _hash12(i + Vector2(1.0, 0.0))
	var c := _hash12(i + Vector2(0.0, 1.0))
	var d := _hash12(i + Vector2(1.0, 1.0))
	return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y)


static func _smooth(e0: float, e1: float, x: float) -> float:
	if e1 <= e0:
		return 1.0
	var tt: float = clamp((x - e0) / (e1 - e0), 0.0, 1.0)
	return tt * tt * (3.0 - 2.0 * tt)


## Mirrors fragment(): returns alpha for quad UV (u, v), positive view-space
## depth, uniform defaults p, and shader TIME.
static func _probe_alpha(u: float, v: float, depth: float, p: Dictionary, time: float) -> float:
	var intensity: float = p["intensity"]
	var ray_count: float = p["ray_count"]
	var ray_contrast: float = p["ray_contrast"]
	var sway_speed: float = p["sway_speed"]
	var edge_softness: float = p["edge_softness"]
	var length_falloff: float = p["length_falloff"]
	var near_fade_start: float = p["near_fade_start"]
	var near_fade_end: float = p["near_fade_end"]
	var sway := sin(time * sway_speed + v * 4.0) * 0.18
	var x := u * ray_count + sway
	var n := _value_noise(Vector2(x * 3.0, v * 2.5 + time * sway_speed * 0.4))
	var band: float = 1.0 - 0.99 * clamp(ray_contrast, 0.0, 1.0)
	var ray := _smooth(1.0 - band, 1.0, n)
	var es: float = max(edge_softness, 0.001)
	var edge := _smooth(0.0, es, u) * (1.0 - _smooth(1.0 - es, 1.0, u))
	var len := _smooth(0.0, max(length_falloff, 0.001), v)
	var near := _smooth(near_fade_start, max(near_fade_end, near_fade_start + 0.001), depth)
	return ray * edge * len * near * intensity