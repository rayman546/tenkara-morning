shader_type spatial;
// Transparent depth-safe water (docs/design/2026-12-23-water-rework-design.md
// 5.1): blends over the bed, never writes depth (fish shadows and wading
// stay clean), back faces culled.
render_mode blend_mix, depth_draw_never, cull_back;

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
// NOTE: the moon block below is deliberately NOT scaled by daylight_mul
// (docs/design/2026-12-23-water-rework-design.md 5.5): moonlight is driven
// by its own moon_glow curve so the moon reflects cleanly even when the
// daylight term is at its midnight floor.
uniform float daylight_mul : hint_range(0.0, 2.0) = 1.0;

// Wave-normal perturbation (water-rework 5.2/5.3): an optional seamless
// normal tile sampled twice with offset scrolling (streams stretch the taps
// downstream along +x, ponds drift them gently and isotropically). Optional:
// wave_normal_strength 0 keeps the flat up-normal (no texture required).
uniform sampler2D wave_normal_tex : repeat_enable, filter_linear_mipmap;
uniform float wave_normal_strength : hint_range(0.0, 4.0) = 0.0;
uniform float wave_normal_scale : hint_range(0.1, 64.0) = 3.0;
uniform float wave_normal_speed : hint_range(0.0, 8.0) = 1.0;
uniform float wave_normal_x_stretch : hint_range(0.05, 4.0) = 1.0;

// Reverse-Z depth reconstruction (water-rework 5.1): engine-provided scene
// depth buffer. Raw depth goes straight into INV_PROJECTION_MATRIX (NO
// * 2.0 - 1.0 remap) to recover the view-space position of whatever was
// drawn at this pixel; the gap to the water surface is water_depth.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

// Depth gradient, shoreline foam and shallow caustics (water-rework
// 5.1/5.3/5.4); every tunable driven from data/look.json via
// SceneLook.water_material().
uniform float depth_range = 1.5;      // shallow -> deep blend span, metres
uniform float feather_depth = 0.08;   // alpha laps to 0 below this depth
uniform float foam_width = 0.17;      // foam collar width, metres
uniform float foam_scale = 1.6;       // foam noise tile scale
uniform float foam_strength = 0.9;    // foam brightness into the albedo
uniform float caustic_depth = 0.4;    // caustic fade-out depth, metres
uniform float caustic_strength = 0.55;
uniform float caustic_scale = 1.2;
uniform sampler2D caustic_foam_tex : repeat_enable, filter_linear_mipmap;

// Decoupled moon reflection (water-rework 5.5): moon_direction/moon_glow are
// pushed by SceneLook.apply_daylight from data/daylight.json (never derived
// from sun_path, never scaled by daylight_mul). The disc core stays inside
// the AgX pre-tonemap Glow cap (~0.75-1.15; moon_color max channel 1.0 and
// disc peaks at 1.0), only sparse shimmer tips may cross into 1.15-1.45.
uniform vec3 moon_direction = vec3(-0.35, 0.42, -0.84);
uniform vec4 moon_color : source_color = vec4(0.72, 0.84, 1.0, 1.0);
uniform float moon_glow : hint_range(0.0, 2.0) = 0.0;
uniform float moon_disc_cos : hint_range(0.9, 0.99999) = 0.995;
uniform float moon_disc_softness : hint_range(0.0001, 0.5) = 0.004;
uniform float moon_column_strength : hint_range(0.0, 2.0) = 0.0;
uniform float moon_column_exp : hint_range(1.0, 128.0) = 24.0;

// Custom rippled SSR (water-rework 5.6): screen texture + quality toggle.
// ssr_enabled gates the whole ray-march so low-end players (or A/B frames)
// can skip it cleanly while keeping normals, depth, foam and the analytical
// sun/moon. The march budget/thickness are fixed consts (SSR_* below).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform bool ssr_enabled = true;
uniform float ssr_strength : hint_range(0.0, 2.0) = 0.45;
uniform vec3 ssr_tint : source_color = vec3(0.62, 0.70, 0.76);
uniform float ssr_ripple_strength : hint_range(0.0, 2.0) = 0.45;
const float SSR_MAX_DIST = 12.0;    // march span, metres (view space)
const float SSR_THICKNESS = 0.35;   // hit thickness tolerance, metres
const int SSR_STEPS = 20;           // coarse steps (fixed cap)
const int SSR_REFINE = 3;           // binary refinement steps

// Two-view fishing damping (5.6): 0.0 walking view, 1.0 overhead fishing view
// (pushed by area_base). Scales SSR strength (mix(1.0, 0.35, mix)) and peak
// foam brightness (mix(1.0, 0.72, mix)) down so dark fish shadows stay crisp.
uniform float fishing_view_mix : hint_range(0.0, 1.0) = 0.0;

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
	// Flat up-normal base; the optional wave-normal taps below tilt it
	// (docs/design/2026-12-23-water-rework-design.md 5.2/5.3).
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
	// Reverse-Z depth (5.1): raw scene depth (NO * 2.0 - 1.0 remap) straight
	// into INV_PROJECTION_MATRIX gives the view-space position of whatever was
	// drawn at this pixel; the gap to the water surface is the water depth.
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	view_pos.xyz /= view_pos.w;
	float water_depth = max((-view_pos.z) - (-VERTEX.z), 0.0);
	// Depth gradient (5.1): shallow_color at the surface blending into
	// deep_color over depth_range metres; the band pattern stays a small
	// overlay (pattern_blend) so a wide blend cannot wash the surface out.
	float depth_t = clamp(water_depth / max(depth_range, 0.001), 0.0, 1.0);
	vec3 depth_col = mix(shallow_color.rgb, deep_color.rgb, depth_t);
	vec3 base = mix(depth_col, shallow_color.rgb, clamp(0.5 + band * 0.5, 0.0, 1.0) * pattern_blend);

	// The pond (flow_speed 0) is the deeper, stiller water: darker and calmer
	// than the stream, the way the reference orders them. Both factors are
	// data-driven (water_pond_darken / water_pond_reflect_scale).
	float still = 1.0 - step(0.0001, abs(flow_speed));
	base = mix(base, deep_color.rgb, still * pond_darken);

	// Dual-scrolling wave-normal perturbation (5.2/5.3). Optional: strength 0
	// (or no texture bound) keeps the flat up-normal. Tap A scrolls with the
	// flow (+x on streams, where wave_normal_x_stretch < 1 stretches the taps
	// downstream); tap B counter-drifts so the layers interfere into moving
	// crests/troughs. Ponds (flow_speed 0) get the gentle isotropic drift.
	float wave_ripple = 0.0;
	if (wave_normal_strength > 0.0001) {
		vec2 nuv = vec2(fp.x * wave_normal_x_stretch, fp.y) * wave_normal_scale;
		vec2 off_a = vec2(TIME * wave_normal_speed * (0.35 + flow_speed), TIME * wave_normal_speed * 0.22);
		vec2 off_b = vec2(-TIME * wave_normal_speed * 0.28, TIME * wave_normal_speed * 0.17);
		vec3 t_a = texture(wave_normal_tex, nuv + off_a).rgb * 2.0 - 1.0;
		vec3 t_b = texture(wave_normal_tex, nuv * 1.7 + off_b + vec2(0.37)).rgb * 2.0 - 1.0;
		vec3 perturb = (t_a + t_b) * 0.5;
		perturb.y = 0.0; // keep the normal horizontal; tilt in x/z only
		n = normalize(n + perturb * wave_normal_strength);
		wave_ripple = clamp(0.5 + perturb.x, 0.0, 1.0);
	}

	// Shoreline foam collar (5.4): a depth edge band modulated by the
	// scrolling G channel of the caustic/foam tile, so collars read organic
	// and lacy instead of a hard white outline. Streams get a wider
	// foam_width (look.json) for the broken streaks.
	float edge = 1.0 - smoothstep(0.0, max(foam_width, 0.001), water_depth);
	float foam_n = texture(caustic_foam_tex, vec2(fp.x, fp.y) * foam_scale + vec2(TIME * 0.12, TIME * 0.05)).g;
	// Peak foam brightness damps with the fishing view (5.6): mix(1.0, 0.72,
	// fishing_view_mix) keeps dark fish shadows crisp overhead.
	float foam_damp = mix(1.0, 0.72, fishing_view_mix);
	float foam = clamp(edge * smoothstep(0.3, 0.7, foam_n) * foam_strength * foam_damp, 0.0, 1.0);
	base = mix(base, vec3(0.88, 0.92, 0.94), foam);

	// Shallow caustics (5.3): dual-scrolling R-channel taps of the same tile,
	// masked by (1.0 - smoothstep(0.0, caustic_depth, water_depth)) and
	// attenuated at night via daylight_mul.
	float caustic_mask = 1.0 - smoothstep(0.0, max(caustic_depth, 0.001), water_depth);
	vec2 cuv = vec2(fp.x, fp.y) * caustic_scale;
	float c_a = texture(caustic_foam_tex, cuv + vec2(TIME * 0.21, TIME * 0.13)).r;
	float c_b = texture(caustic_foam_tex, cuv * 1.65 - vec2(TIME * 0.17, TIME * 0.29) + vec2(0.41)).r;
	float caustic = c_a * c_b * caustic_strength * caustic_mask * daylight_mul;
	base += vec3(caustic * 0.85, caustic, caustic);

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


	// Decoupled moon reflection (5.5): disc + horizontal shimmer column, both
	// pure EMISSION and both driven ONLY by moon_glow (never daylight_mul).
	// The disc is perturbed by the wave normals above, so streams (weaker disc
	// cos, softer edge) break it while ponds keep a crisp round one; the
	// column is modulated by the same ripple layer so it shimmers instead of
	// reading as a solid stripe.
	vec3 md = normalize(moon_direction);
	float mnd = max(dot(R, md), 0.0);
	float moon_disc = smoothstep(moon_disc_cos, min(moon_disc_cos + moon_disc_softness, 0.99999), mnd);
	// The column is damped INSIDE the disc core ((1.0 - moon_disc)) so the
	// core emission stays <= max moon_color channel * moon_glow <= 1.15: the
	// AgX pre-tonemap Glow threshold (1.0) never blooms into a milky halo.
	float moon_col = pow(mnd, moon_column_exp) * moon_column_strength * (0.55 + 0.9 * wave_ripple) * (1.0 - moon_disc);
	vec3 moon_emit = moon_color.rgb * moon_glow * (moon_disc + moon_col);

	// Custom rippled SSR (5.6): view-space ray-march along reflect(view_dir,
	// view_normal) against hint_depth_texture + the screen texture. Fixed
	// capped budget (SSR_STEPS coarse + SSR_REFINE binary refine), thickness
	// tolerance, per-pixel dither jitter and a smooth screen-edge fadeout.
	// Hit depths compare in view space (-pos.z) so reverse-Z never flips.
	// ssr_enabled gates the loop; the result blends inside EMISSION below.
	float ssr_amt = 0.0;
	vec3 ssr_col = vec3(0.0);
	if (ssr_enabled) {
		vec4 fv = VIEW_MATRIX * vec4(world_pos, 1.0);
		vec3 view_dir = normalize(fv.xyz);   // camera -> fragment, view space
		vec3 vn = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		vec3 refl = reflect(view_dir, vn);
		// Dither/jitter: per-pixel, per-frame offset of the start step so the
		// banding of a fixed march does not freeze on the surface.
		float jit = hash12(SCREEN_UV * 91.7 + fract(TIME) * 37.0);
		float step_len = SSR_MAX_DIST / float(SSR_STEPS);
		float t = step_len * (0.5 + jit);
		float hit_t = -1.0;
		vec2 hit_uv = vec2(0.0);
		for (int i = 0; i < SSR_STEPS; i++) {
			vec3 p = fv.xyz + refl * t;
			vec4 clip = PROJECTION_MATRIX * vec4(p, 1.0);
			if (clip.w > 0.0) {
				vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
				if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
					float raw = texture(depth_tex, uv).r;
					vec4 sp = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, raw, 1.0);
					vec3 sv = sp.xyz / sp.w;
					// Reverse-Z safe: compare view-space distances (-pos.z).
					float d_march = -p.z;
					float d_scene = -sv.z;
					if (d_scene > 0.0 && d_scene < d_march && d_march - d_scene < SSR_THICKNESS) {
						hit_t = t;
						hit_uv = uv;
						break;
					}
				}
			}
			t += step_len;
			if (t > SSR_MAX_DIST) {
				break;
			}
		}
		// Binary refinement between the last coarse step and the hit.
		if (hit_t >= 0.0) {
			float lo = hit_t - step_len;
			float hi = hit_t;
			for (int i = 0; i < SSR_REFINE; i++) {
				float mid = (lo + hi) * 0.5;
				vec3 p = fv.xyz + refl * mid;
				vec4 clip = PROJECTION_MATRIX * vec4(p, 1.0);
				bool hit = false;
				if (clip.w > 0.0) {
					vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
					if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
						float raw = texture(depth_tex, uv).r;
						vec4 sp = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, raw, 1.0);
						vec3 sv = sp.xyz / sp.w;
						float d_march = -p.z;
						float d_scene = -sv.z;
						hit = d_scene > 0.0 && d_scene < d_march && d_march - d_scene < SSR_THICKNESS;
						if (hit) {
							hit_uv = uv;
						}
					}
				}
				if (hit) {
					hi = mid;
				} else {
					lo = mid;
				}
			}
		}
		if (hit_t >= 0.0) {
			// Ripple perturbation: nudge the hit UV along the wave normal so
			// reflections read unmistakably Octopath-rippled (5.6).
			hit_uv = clamp(hit_uv + vec2(n.x, n.z) * (ssr_ripple_strength * 0.03), vec2(0.0), vec2(1.0));
			vec3 tex_col = texture(screen_tex, hit_uv).rgb;
			// Smooth screen-edge fadeout: clipped objects never hard-pop.
			float fade = smoothstep(0.0, 0.06, hit_uv.x) * smoothstep(1.0, 0.94, hit_uv.x)
				* smoothstep(0.0, 0.06, hit_uv.y) * smoothstep(1.0, 0.94, hit_uv.y);
			float dist_fade = 1.0 - clamp(hit_t / SSR_MAX_DIST, 0.0, 1.0);
			ssr_amt = fade * dist_fade;
			// Soft darkened Octopath tint (never mirror-bright, 5.6).
			ssr_col = tex_col * ssr_tint * 0.75;
		}
	}

	ALBEDO = base;
	// Soft shoreline lap (5.4): below feather_depth the alpha feathers to 0
	// so water laps softly into the banks instead of cutting a razor line.
	ALPHA = smoothstep(0.0, max(feather_depth, 0.001), water_depth);
	// Night gate (night-moon): both SUN terms fade out as moon_glow ramps up
	// through the dusk window (18:30-19:30), so midnight water keeps a clean
	// moon reflection instead of a uniform white speckle field eating it. The
	// sky Fresnel lift (refl_col) is deliberately NOT gated — grazing-angle
	// sky reflection stays through the night.
	float sun_gate = clamp(1.0 - moon_glow, 0.0, 1.0);
	// Emission carries everything that must not be lit like paint: the sky
	// reflection, the hot sparkle cells (the glow/DOF pass turns them into
	// bokeh) and a broad warm sun sheen toward the sun direction.
	EMISSION = (refl_col + sun_color.rgb * sparkle * glitter_strength * sunward * 2.0 * sun_gate) * daylight_mul;
	EMISSION += sun_color.rgb * pow(max(dot(R, normalize(sun_direction)), 0.0), sun_band_exponent) * sun_band_strength * (0.6 + 0.4 * twinkle) * daylight_mul * sun_gate;
	// Moon: no daylight_mul here — the midnight floor must not eat the moon.
	EMISSION += moon_emit;
	// Custom rippled SSR (5.6) stays inside EMISSION, soft darkened by the
	// tint; the overhead fishing view damps it via mix(1.0, 0.35, mix) so the
	// dark fish shadows stay crisp (5.6).
	EMISSION += ssr_col * ssr_amt * ssr_strength * mix(1.0, 0.35, fishing_view_mix);
	ROUGHNESS = surface_roughness;
	SPECULAR = specular_amount;
	METALLIC = 0.0;
}