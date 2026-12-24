shader_type spatial;
// Additive canopy god-rays (docs/design/2026-12-23 HD-2D atmosphere research).
// Tilted quad hanging from the canopy, blending additively over the scene.
// STRICTLY zero-texture: no texture(), no depth buffer, no screen texture.
// Rays are procedural value noise; the whole look is uniform-driven.
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Warm pale ivory, never saturated orange: default R-B = 0.16 (<= 42/255).
uniform vec4 ray_color : source_color = vec4(1.0, 0.94, 0.84, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.6;
uniform float ray_count = 7.0;
uniform float ray_contrast : hint_range(0.0, 1.0) = 0.55;
uniform float sway_speed = 0.35;
uniform float edge_softness : hint_range(0.0, 0.5) = 0.22;
uniform float length_falloff : hint_range(0.0, 1.0) = 0.45;
uniform float near_fade_start = 1.5;
uniform float near_fade_end = 4.0;

varying vec2 v_uv;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Bilinear value noise (pure math, zero texture reads).
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_uv = UV;
}

void fragment() {
	// Band coordinate along the quad width, swayed slowly downward so the
	// shafts drift without any texture scrolling.
	float sway = sin(TIME * sway_speed + v_uv.y * 4.0) * 0.18;
	float x = v_uv.x * ray_count + sway;
	// Slow vertical drift: the noise pattern creeps down the shaft.
	float n = value_noise(vec2(x * 3.0, v_uv.y * 2.5 + TIME * sway_speed * 0.4));

	// Contrast carves the bright core out of the noise: high contrast =
	// thin crisp shafts, low contrast = broad soft haze. The band width is
	// 1 - 0.99 * ray_contrast, so ray_contrast == 0 gives the full 0..1 ramp
	// (smoothstep(0, 1, n) = broad soft haze) and ray_contrast == 1 narrows
	// to a 0.01-wide spike. The smoothstep edges never coincide, and the
	// clamp keeps out-of-range values from degenerating them.
	float band = 1.0 - 0.99 * clamp(ray_contrast, 0.0, 1.0);
	float ray = smoothstep(1.0 - band, 1.0, n);

	// Side-edge softness: fades to zero along both quad borders. The right
	// edge is written as 1.0 - smoothstep(1.0 - s, 1.0, x) because GLSL
	// smoothstep is undefined when edge0 >= edge1.
	float es = max(edge_softness, 0.001);
	float edge = smoothstep(0.0, es, v_uv.x) * (1.0 - smoothstep(1.0 - es, 1.0, v_uv.x));
	// Bottom-tip length falloff: UV.y = 0 is the tip, so rays die out there
	// over length_falloff of the quad height instead of cutting hard.
	float len = smoothstep(0.0, max(length_falloff, 0.001), v_uv.y);
	// Near-camera fade: Godot view space runs along NEGATIVE Z, so the
	// positive view-space depth of a fragment is -VERTEX.z (same convention
	// as occlusion_cutout.gdshader / water.gdshader). Shafts inside
	// near_fade_start..near_fade_end ramp in so the quad never slaps the
	// lens when the angler walks through it.
	float near = smoothstep(near_fade_start, max(near_fade_end, near_fade_start + 0.001), -VERTEX.z);

	float alpha = ray * edge * len * near * intensity;
	// blend_add multiplies source RGB by src.a itself, so ALBEDO is emitted
	// unpremultiplied; premultiplying here would square alpha (ray_color *
	// alpha^2) and make intensity non-linear.
	ALBEDO = ray_color.rgb;
	ALPHA = alpha;
}