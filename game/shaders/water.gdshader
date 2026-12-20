shader_type spatial;
render_mode cull_back;

// Dark, reflective HD-2D water with sun glitter (docs/archive/art/hd2d-look-target.md
// trait 7). All tunables come from data/look.json via SceneLook.water_material().
uniform vec4 deep_color : source_color = vec4(0.018, 0.075, 0.095, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.05, 0.21, 0.23, 1.0);
uniform vec4 sky_color : source_color = vec4(0.62, 0.78, 0.86, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.92, 0.78, 1.0);
uniform vec3 sun_direction = vec3(0.45, 0.72, 0.53);
uniform float reflect_strength : hint_range(0.0, 1.0) = 0.35;
uniform float glitter_strength : hint_range(0.0, 4.0) = 1.2;
uniform float glitter_scale : hint_range(1.0, 400.0) = 42.0;
uniform float glitter_threshold : hint_range(0.9, 0.9999) = 0.982;
uniform float glitter_bands : hint_range(0.0, 1.0) = 0.8;
uniform float glitter_aspect : hint_range(0.25, 8.0) = 2.5;
uniform float shimmer_speed = 2.2;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.1;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;
uniform float sun_glint_exponent = 8.0;
uniform float flow_speed = 0.3;
uniform float fresnel_power : hint_range(1.0, 16.0) = 4.0;
uniform float pattern_blend : hint_range(0.0, 1.0) = 0.16;
uniform float pond_darken : hint_range(0.0, 1.0) = 0.55;
uniform float pond_reflect_scale : hint_range(0.0, 1.0) = 0.5;
uniform float sun_band_strength = 0.0;
uniform float sun_band_exponent = 6.0;
// Daylight multiplier on every emission term (polish-1219): SceneLook drives
// it from the daylight keyframes so midnight water stays calm and dark with
// only a faint moonlit shimmer. Default 1.0 keeps daytime unchanged.
uniform float daylight_mul : hint_range(0.0, 2.0) = 1.0;

varying vec3 world_pos;
varying vec3 cam_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Camera position in world space (INV_VIEW_MATRIX is vertex-only).
	cam_pos = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	// Water surfaces here are flat, so a constant up normal is enough (no
	// screen-space reflections, no normal sampling: cheap on purpose).
	vec3 n = vec3(0.0, 1.0, 0.0);
	vec3 V = normalize(cam_pos - world_pos);
	float ndv = clamp(dot(n, V), 0.0, 1.0);
	float fres = pow(1.0 - ndv, fresnel_power);

	// Surface pattern drifts downstream (+x) at flow_speed. flow_speed == 0
	// (the pond) freezes every pattern phase: only the sparkle twinkle stays
	// alive (decided: sun glitter twinkles even on still water).
	vec2 fp = vec2(world_pos.x - TIME * flow_speed, world_pos.z);
	float anim = step(0.0001, abs(flow_speed));
	float w1 = sin(fp.x * 1.7 + fp.y * 2.3 + TIME * 0.9 * anim);
	float w2 = sin(fp.x * 0.6 - fp.y * 1.1 + TIME * 0.5 * anim);
	float band = w1 * 0.35 + w2 * 0.65;
	// Small deep-to-shallow blend (pattern_blend): the area's water colour is
	// lerped into shallow_color by SceneLook, so a wide blend would wash the
	// surface out.
	vec3 base = mix(deep_color.rgb, shallow_color.rgb, clamp(0.5 + band * 0.5, 0.0, 1.0) * pattern_blend);

	// The pond (flow_speed 0) is the deeper, stiller water: darker and calmer
	// than the stream, the way the reference orders them. Both factors are
	// data-driven (water_pond_darken / water_pond_reflect_scale).
	float still = 1.0 - step(0.0001, abs(flow_speed));
	base = mix(base, deep_color.rgb, still * pond_darken);

	// Fresnel lift toward the sky at grazing angles, scaled down on still water.
	float refl = reflect_strength * (1.0 - still * (1.0 - pond_reflect_scale));
	// Real water reflects the sky without being lit by it: the reflection is
	// emission (unlit), never mixed into the albedo (docs/art/look-notes/
	// water-retune-2.md). Mixing it into the albedo let the warm dawn light
	// paint the reflection khaki/olive.
	vec3 refl_col = sky_color.rgb * fres * refl;

	// Sun glitter: sparse tiny cells from a high-frequency hash, thresholded
	// and twinkling with TIME; clumped into drifting bands and brighter where
	// the reflection aims at the sun (see docs/archive/art/hd2d-look-target.md #7).
	vec2 cell = floor(vec2(fp.x * glitter_scale / glitter_aspect, fp.y * glitter_scale));
	float h = hash12(cell);
	float twinkle = 0.5 + 0.5 * sin(TIME * shimmer_speed * (1.0 + 4.0 * fract(h * 13.7)) + h * 43.0);
	float sparkle = smoothstep(glitter_threshold, 1.0, h) * twinkle * twinkle;
	// Low-frequency mask so the sparkles gather in patches with dark water
	// between them instead of covering the surface evenly.
	float bm = 0.5 + 0.5 * sin(fp.x * 0.9 + sin(fp.y * 1.7) * 2.0 + TIME * 0.2 * anim);
	sparkle *= mix(1.0, smoothstep(0.45, 0.85, bm), glitter_bands);
	vec3 R = reflect(-V, n);
	float sun_glint = pow(max(dot(R, normalize(sun_direction)), 0.0), sun_glint_exponent);
	float sunward = 0.3 + 1.4 * sun_glint;


	ALBEDO = base;
	// Emission carries everything that must not be lit like paint: the sky
	// reflection, the hot sparkle cells (the glow/DOF pass turns them into
	// bokeh) and a broad warm sun sheen toward the sun direction.
	EMISSION = (refl_col + sun_color.rgb * sparkle * glitter_strength * sunward * 2.0) * daylight_mul;
	EMISSION += sun_color.rgb * pow(max(dot(R, normalize(sun_direction)), 0.0), sun_band_exponent) * sun_band_strength * (0.6 + 0.4 * twinkle) * daylight_mul;
	ROUGHNESS = surface_roughness;
	SPECULAR = specular_amount;
	METALLIC = 0.0;
}