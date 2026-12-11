shader_type spatial;
render_mode diffuse_burley;

// Rock for the Boulder_/Stone_ props (docs/art/look-notes/look-rocks.md):
//   1) LUMPY SHAPE by vertex displacement — value-noise fbm of the object-space
//      vertex position, seeded per rock from MODEL_MATRIX[3] (the instance
//      translation) so no two rocks displace the same way. The base is
//      flattened (rock_base_flat / rock_base_compress, object space of the
//      unit sphere mesh the builder uses) so every rock sits INTO the ground
//      or water instead of balancing on a point.
//   2) The crisp world-space texel look of ground.gdshader: a texel grid at
//      ground_texel_density, grey-brown stone tones picked per FACET (a few
//      texels square, never a per-texel hash — that is the "noise static"
//      failure mode), darker cracks along ridged noise, moss on the upward
//      faces (world NORMAL.y), a sunlit-top highlight bright enough to read as
//      a highlight and a dark side away from the sun.
// Every tunable comes from data/look.json via SceneLook.rock_material().
uniform vec4 base_color : source_color = vec4(0.47, 0.43, 0.37, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.9;

// Texels per metre — keep equal to ground_texel_density so a rock texel and a
// grass texel are the same size on screen.
uniform float texel_density = 32.0;
// Texels per stone facet (the tone unit). 2 = 6 cm clumps at density 32.
uniform float facet_texels = 2.0;

// Palette tone multipliers around base_color: dark facet tone and the warm
// sunlit facet tone.
uniform float dark_tone = 0.55;
uniform float light_tone = 1.5;
// Darker cracks: ridged noise lines (|noise - 0.5| thin bands), sampled at
// texel centres so they stay crisp texels.
uniform float crack_amount : hint_range(0.0, 1.0) = 0.6;
uniform float crack_scale_m = 0.28;
// Moss on upward faces: world normal.y above this starts the moss, patches
// from ~1 m noise; amount is how much of a fully-mossed facet turns green.
uniform float moss_amount : hint_range(0.0, 1.0) = 0.6;
uniform float moss_up = 0.45;
uniform vec4 moss_tint : source_color = vec4(0.24, 0.33, 0.16, 1.0);
// Albedo-level sun response (same doctrine as the ground shader): sunlit tops
// brighten into highlights, the side away from the sun darkens.
uniform float highlight_amount : hint_range(0.0, 1.0) = 0.7;
uniform float shade_amount : hint_range(0.0, 1.0) = 0.5;
// Whole-rock albedo scale (frame-contrast knob).
uniform float albedo_scale = 1.0;
// Wet-base ramp: how dark the rock's lower part goes (bright-top / dark-base
// read; survives DOF blur).
uniform float wet_amount : hint_range(0.0, 1.0) = 0.40;
// Sunlit-TOP lift: the low sun barely lights upward faces via dot(N, sun),
// so up-facing texels get their own warm lift (references' rock tops).
uniform float top_lift : hint_range(0.0, 2.0) = 0.55;

// Vertex lumps: noise features across the unit sphere and displacement
// amplitude (object space). The builder uses a radius-0.5 sphere mesh, so
// 0.13 is a quarter of the radius — lumpy, never an asteroid.
uniform float noise_scale = 2.3;
uniform float noise_amount = 0.13;
// Flatter base: object-space y below this is compressed toward the plane.
uniform float base_flat = -0.26;
uniform float base_compress : hint_range(0.05, 1.0) = 0.45;
// Where the sun sits (world space, TOWARD the sun), from look.json
// sun_rotation_deg via SceneLook.
uniform vec3 sun_direction = vec3(0.24, 0.96, 0.13);

varying vec3 world_pos;
varying vec3 world_normal;
// Object-space y on the unit sphere mesh (-0.5 bottom .. 0.5 top): drives the
// waterline stain that darkens the base of every rock.
varying float obj_y;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), u.x),
		mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), u.x), u.y),
		mix(mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), u.x),
		mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), u.x), u.y), u.z);
}

float fbm3(vec3 p) {
	return 0.60 * vnoise3(p) + 0.27 * vnoise3(p * 2.17 + vec3(7.7, 3.1, 9.2))
		+ 0.13 * vnoise3(p * 4.71 + vec3(3.3, 8.4, 1.7));
}

// Radial displacement field: per-rock seed from the instance translation.
float rock_disp(vec3 p, vec3 off) {
	return (fbm3(p * noise_scale + off) - 0.5) * 2.0 * noise_amount;
}

void vertex() {
	// Per-rock seed: the instance translation in world space. Two rocks at
	// different spots never share a lump pattern.
	vec3 off = MODEL_MATRIX[3].xyz * 0.37 + vec3(11.3, 5.2, 9.7);

	vec3 p = VERTEX;
	float d0 = rock_disp(p, off);
	p += NORMAL * d0;
	// Flatter base: compress everything below the cut toward the plane so the
	// rock sits into the ground or water instead of on a point.
	if (p.y < base_flat) {
		p.y = base_flat + (p.y - base_flat) * base_compress;
	}
	// Tilt the normal by the tangential gradient of the displacement so the
	// lumps shade like geometry (bottom faces stay rough; they are buried).
	vec3 n = normalize(NORMAL);
	vec3 up_ref = abs(n.y) > 0.98 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 t1 = normalize(cross(n, up_ref));
	vec3 t2 = cross(n, t1);
	float e = 0.06;
	vec3 grad = (t1 * (rock_disp(p + t1 * e, off) - d0)
		+ t2 * (rock_disp(p + t2 * e, off) - d0)) / e;
	VERTEX = p;
	NORMAL = normalize(n - grad);

	obj_y = VERTEX.y;
	world_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	// Correct normal transform for the scaled instances: normals need the
	// inverse-transpose, and for a pure scale that is divide-by-scale (the
	// instance scale columns of MODEL_MATRIX are the axes). Without this the
	// y of side normals is under-weighted and creeps toward the moss/sun
	// thresholds. (No NORMAL_MATRIX in Godot 4 vertex shaders.)
	vec3 inv_scale = vec3(
		1.0 / max(length(MODEL_MATRIX[0].xyz), 0.00001),
		1.0 / max(length(MODEL_MATRIX[1].xyz), 0.00001),
		1.0 / max(length(MODEL_MATRIX[2].xyz), 0.00001));
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL * inv_scale, 0.0)).xyz);
}

void fragment() {
	float density = max(texel_density, 0.001);
	// World-space texel ids: the same grid the ground uses, so rock texels and
	// grass texels are the same size on screen. Sheared by world y (a 3D prop,
	// not a vertical extrusion) so no facet column repeats up a boulder's
	// whole flank.
	vec2 y_shear = vec2(world_pos.y * 0.42, -world_pos.y * 0.30);
	vec2 q = floor((world_pos.xz + y_shear) * density);
	vec2 wc = (q + 0.5) / density; // texel centre, world metres

	// Facets: groups of facet_texels texels share one tone (per FACET band and
	// moss membership from the facet id — never a per-texel hash).
	float facet = max(facet_texels, 1.0);
	vec2 fc = floor(wc / (facet / density));
	float fh = hash12(fc * 1.37 + vec2(4.7, 8.3));

	vec3 mid = base_color.rgb;
	vec3 dark = base_color.rgb * dark_tone * vec3(0.88, 0.96, 1.02); // cool shade
	vec3 light = base_color.rgb * light_tone * vec3(1.05, 1.0, 0.92); // warm sunlit

	vec3 col = mid;
	if (fh < 0.28) {
		col = dark;
	} else if (fh > 0.68) {
		col = light;
	}
	// Fine grain inside a facet, quantised to the facet so the facet (not the
	// texel) stays the visible unit.
	col *= 0.90 + 0.20 * hash12(fc + vec2(3.7, 11.9));

	// Cracks: thin ridged-noise lines sampled at texel centres — crisp 1-2
	// texel dark lines, not blotches.
	float cr = abs(vnoise2(wc / max(crack_scale_m, 0.05) + vec2(23.7, 5.1)) - 0.5);
	float crack = (1.0 - smoothstep(0.04, 0.16, cr)) * crack_amount;
	col *= 1.0 - 0.72 * crack;

	// Moss on the upward faces: world normal.y above moss_up, in ~1 m patches.
	float up = clamp(world_normal.y, 0.0, 1.0);
	float mott = vnoise2(wc * 0.9 + vec2(-11.3, 41.7));
	float moss = smoothstep(moss_up, moss_up + 0.30, up)
		* smoothstep(0.30, 0.62, mott) * moss_amount;
	if (moss > 0.01) {
		col = mix(col, moss_tint.rgb * (0.75 + 0.5 * hash12(fc + vec2(9.1, 3.3))), moss);
	}

	// Albedo-level sun response: sunlit tops brighten into highlights, the
	// side away from the sun darkens.
	vec3 wn = normalize(world_normal);
	float sd = dot(wn, normalize(sun_direction));
	col *= 1.0 + highlight_amount * 0.55 * smoothstep(0.2, 0.95, sd);
	// Sunlit TOP edges: the sun sits low (look.json sun_rotation_deg), so a
	// pure dot(N, sun) highlight barely touches the upward faces. Up-facing
	// texels get their own warm lift, the way the references' rock tops catch
	// the sky/sun while their sides stay dark.
	col *= 1.0 + top_lift * highlight_amount * smoothstep(0.45, 0.92, up);
	col *= 1.0 - shade_amount * (1.0 - smoothstep(-0.85, 0.05, sd));

	// Waterline stain: the lower part of the rock (where it sits in the ground
	// or water) darkens, so every rock reads bright-top / dark-base even when
	// the camera's DOF blurs its facet texture away.
	float wet = 1.0 - smoothstep(-0.42, -0.05, obj_y);
	col *= 1.0 - wet_amount * wet;

	ALBEDO = col * albedo_scale;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
	METALLIC = 0.0;
}