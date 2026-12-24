shader_type spatial;
render_mode diffuse_burley;

// Pixel-art grass-stroke ground (docs/archive/art/hd2d-look-target.md trait 6,
// Topher/orchestrator 2026-12-12 round 2): the texel grid is at the sprite's
// pixel size (look.ground_texel_density 32 = the angler's ppu, so a ground
// texel and a sprite pixel are the same size on screen — never coarser), and
// the visible unit is a grass STROKE, not a square: a blade 1 texel wide,
// 2-4 texels long, leaning one way (stroke_lean), with a lit tip and a dark
// base; the ground between blades is the dark understorey. Tone bands and
// moss membership are picked per BLADE from the blade's cell id (plus large
// low-frequency dirt/shade patches) — never from an independent per-texel
// hash, which was the "noise static" failure mode. Light inside a blade
// varies by projecting the texel's position along the blade on the sun's
// horizontal aim (brighter on the sunward end). Every tunable comes from
// data/look.json via SceneLook.ground_material().
uniform vec4 base_color : source_color = vec4(0.42, 0.34, 0.24, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
// Texels per metre. The angler sprite is 32 px per metre (ppu 32): keep this
// at 32 or finer so ground texels never out-scale sprite pixels.
uniform float texel_density = 32.0;

// Which way the grass blades lean (world xz direction); SceneLook passes
// look.json ground_stroke_lean. Only the direction matters.
uniform vec2 stroke_lean = vec2(0.72, 0.69);
// Fraction of blade cells that actually grow a blade (0..1); the rest is
// dark understorey between strokes.
uniform float stroke_coverage : hint_range(0.0, 1.0) = 0.92;

// Large metre-scale patches (2-8 m features, two octaves): a low-frequency
// field shifts tone AND hue — darker cooler lush grass, lighter warmer dry
// grass — plus a few small bare-dirt spots. Sampled at texel centres so patch
// edges stay crisp texels; never a per-texel hash (that was the "noise
// static" failure mode). The texel-scale strokes stay exactly as they are on
// top.
uniform float patch_scale_m = 3.5;
uniform float patch_amount : hint_range(0.0, 1.0) = 0.9;
// Lush (dark, cool) and dry (light, warm) hue/tone shifts around the current
// colour; both scaled by patch_amount.
uniform float lush_darken = 0.75;
uniform float field_bias = 0.14;
uniform float dry_lighten = 1.26;
// Where the small bare-dirt spots appear on the third, finer noise (higher =
// fewer spots); 0..1.
uniform float dirt_threshold = 0.76;
// How strongly a dirt spot dries the grass palette (cap well below 1: the
// spot is thinned, DRIED grass, never paint — the texel strokes keep running
// through it). Also scales how many blade cells drop out.
uniform float dirt_mix : hint_range(0.0, 0.9) = 0.62;
// Palette tone multipliers around base_color: deep shadow grass and the
// warm light tip.
uniform float dark_tone = 0.66;
uniform float light_tone = 1.65;
// Absolute palette tones for bare dirt and moss (mixed over base).
uniform vec4 dirt_tint : source_color = vec4(0.34, 0.25, 0.17, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.28, 0.38, 0.20, 1.0);
// How hard lit blade tips brighten / shaded ends darken, and how much of
// that leans with the sun's horizontal aim.
uniform float highlight_amount : hint_range(0.0, 1.0) = 0.65;
// Overall albedo scale for the whole bank (look.ground_albedo_scale): the
// frame-contrast knob, kept near 1.0 so the bank's mean brightness matches
// the flat-colour bank from before m6.
uniform float albedo_scale = 1.0;
// Chroma boost on the finished ground colour (luma-preserving): the high
// albedo_scale + AgX desaturates bright dry zones towards white, so the
// saturation comes back here instead of via more light.
uniform float saturation = 1.0;
// Where the sun sits (world space, pointing FROM the ground TOWARD the sun;
// SceneLook derives it from look.json sun_rotation_deg). Only the horizontal
// aim matters for the blade light gradient.
uniform vec3 sun_direction = vec3(0.45, 0.72, 0.53);
// Per-area world-space offset (metres) added to the patch/dirt noise sampling
// coordinates: SceneLook derives it deterministically from the area scene's
// file path, so stream/pond/hub (which spawn the angler at the same world
// coordinates) never share the same patch layout (m6 polish fix).
uniform vec2 patch_offset = vec2(0.0);
// World-space soft canopy dapple (2026-12-23 HD-2D atmosphere research):
// broad light/shade patches from two octaves of world-XZ value noise — pure
// math, zero extra shadow maps. 0.0 (default) disables it; outdoor proof
// zones run 0.14-0.20 via data/look.json ground_dapple_strength.
uniform float dapple_strength : hint_range(0.0, 0.5) = 0.0;

varying vec3 world_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	// World-space texel coordinates: fixed to the ground for the life of the
	// scene, independent of the camera.
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float density = max(texel_density, 0.001);
	// Texel ids in world xz. The blade lattice is 2 texels wide, 3 tall:
	// one blade per cell, so blades sit ~2 texels apart (dense strokes with
	// dark gaps, not a carpet and not noise).
	vec2 q = floor(world_pos.xz * density);

	// Blade direction in texel space (leaning one way, from look.json).
	vec2 d = normalize(vec2(stroke_lean.x, stroke_lean.y) + vec2(0.0001, 0.0));
	vec2 sd = normalize(sun_direction.xz + vec2(0.0001, 0.0));

	// ---- metre-scale field, sampled at the texel centre: computed before the
	// blade loop because a dirt spot thins the stroke coverage, applied after
	// it to shift tone and hue. Everything is per patch_offset (metres), which
	// SceneLook seeds per area from the scene file path.
	float ps = max(patch_scale_m, 0.5);
	vec2 wc = (q + 0.5) / density + patch_offset;
	float n1 = vnoise(wc / (ps * 1.7) + vec2(41.3, 7.9)); // ~4 m features
	float n2 = vnoise(wc / (ps * 0.85) + vec2(-13.1, 53.7)); // ~2 m features
	float n3 = vnoise(wc / (ps * 0.85) + vec2(67.7, -29.4)); // a second ~2 m octave,
	// independent phase: more high-frequency energy at the 2 m scale without
	// going below the brief's 2-8 m feature floor.
	// NOT clamped to 0..1: a hard clamp turns every strong zone into a flat
	// plateau (the patch metric reads it as dead carpet). The smoothstep bands
	// saturate on their own; the wobble keeps varying past the ends.
	float field = 0.5 + (0.40 * n1 + 0.32 * n2 + 0.28 * n3 - 0.5) * 2.4 + field_bias;
	// Small bare-dirt spots on a finer, higher-threshold noise (fewer and
	// smaller than before); they DRY the grass, they never paint over it.
	float p_dirt = vnoise(wc / (ps * 0.34) + vec2(97.2, 3.4));
	float dirt = smoothstep(dirt_threshold, dirt_threshold + 0.10, p_dirt) * patch_amount * dirt_mix;

	// ---- find the blade covering this texel: candidate cell bases within
	// reach of a blade of length <= 4 (cells are 3 texels tall, so the base
	// is at most one cell below). Blade params come from the CELL id only.
	float best_k = -1.0; // height of this texel inside its blade; -1 = none
	vec2 best_base = vec2(0.0);
	float best_len = 0.0;
	for (int i = int(floor((q.x - 1.0) / 2.0)); i <= int(floor((q.x + 1.0) / 2.0)); i++) {
		for (int m = int(floor((q.y - 4.0) / 3.0)); m <= int(floor(q.y / 3.0)); m++) {
			vec2 cid = vec2(float(i), float(m));
			// Inside a dirt spot more blade cells simply do not grow: the
			// strokes thin out instead of being covered by paint.
			if (hash12(cid * 2.017 + vec2(5.7, 17.3)) > stroke_coverage * (1.0 - 0.45 * dirt)) {
				continue; // empty cell: understorey shows through
			}
			float bx = 2.0 * float(i) + (hash12(cid + vec2(91.3, 7.1)) > 0.5 ? 1.0 : 0.0);
			float len = 2.0 + floor(hash12(cid * 1.31 + vec2(31.7, 11.9)) * 2.999); // 2..4
			float by = 3.0 * float(m) + floor(hash12(cid + vec2(13.2, 53.5)) * (4.0 - len));
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				if (fk >= len) {
					break;
				}
				vec2 rp = floor(vec2(bx, by) + d * fk + 0.5); // rounded texel of the blade
				if (rp.x == q.x && rp.y == q.y && fk > best_k) {
					best_k = fk;
					best_base = cid;
					best_len = len;
				}
			}
		}
	}

	// ---- palette built from base_color: deep shadow, base, warm lit tip.
	// Band and moss membership are per BLADE (cell id), never per texel.
	vec3 deep = base_color.rgb * dark_tone * vec3(0.88, 1.0, 0.96); // cool green shade
	vec3 mid = base_color.rgb;
	vec3 tip = base_color.rgb * light_tone * vec3(1.06, 1.0, 0.86); // warm lit tip
	// A dirt spot dries the whole three-tone palette toward a muted khaki-
	// brown instead of mixing paint on top: the dark base / lit tip contrast
	// survives, so the spot keeps the same texel detail as the grass around
	// it (dirt is capped well below 1 by dirt_mix).
	if (dirt > 0.0) {
		deep = mix(deep, dirt_tint.rgb * dark_tone * vec3(0.94, 0.98, 0.88), dirt);
		mid = mix(mid, dirt_tint.rgb, dirt);
		tip = mix(tip, dirt_tint.rgb * light_tone * 0.9 * vec3(1.05, 1.0, 0.92), dirt);
	}

	vec3 col;
	float k_norm = 0.0;
	if (best_k < 0.0) {
		// No blade here: dark understorey between strokes (the "dark base"
		// the low sun never catches).
		col = deep * 0.92;
	} else {
		float band = hash12(best_base * 1.71 + vec2(41.9, 3.1));
		if (band < 0.26) {
			col = deep;
		} else if (band > 0.64) {
			col = tip;
		} else {
			col = mid;
		}
		if (hash12(best_base + vec2(23.1, 3.7)) > 0.86) {
			col = mix(col, moss_tint.rgb * (0.7 + 0.5 * hash12(best_base + 9.1)), 0.75 * (1.0 - dirt));
		}
		k_norm = best_k / max(best_len - 1.0, 1.0); // 0 at the base, 1 at the tip
		// Lit tip / dark base along the blade.
		col *= mix(1.0 - 0.36 * highlight_amount, 1.0 + 0.34 * highlight_amount, k_norm);
		// Within-blade sun response: project the texel's offset along the
		// blade (base -> tip) on the sun's horizontal aim, so the sunward end
		// of every blade brightens and the far end stays dark.
		float along = dot(d, sd);
		col *= 1.0 + 0.34 * highlight_amount * along * (k_norm - 0.5) * 2.0;
	}

	// ---- lush / dry bands from the field above: darker+cooler vs lighter+
	// warmer, smooth transitions, a few metres across (m6 polish: the contrast
	// is pushed until the zones read at a glance in the frame, the way an OT2
	// grass shelf / bank varies). Still low-frequency only, no per-texel hash.
	float lush_a = smoothstep(0.62, 0.30, field) * patch_amount;
	float dry_a = smoothstep(0.44, 0.71, field) * patch_amount;
	col = mix(col, col * lush_darken * vec3(0.75, 0.90, 0.78), lush_a);
	col = mix(col, col * dry_lighten * vec3(1.12, 1.04, 0.80), dry_a);
	// Gentle always-on tone wobble (no hue shift): no region is dead flat.
	col *= 1.0 + 0.40 * (field - 0.5);
	// Soft canopy dapple: low-frequency world-XZ field, smoothstepped into
	// broad light/shade patches; dapple_strength 0 leaves col untouched.
	if (dapple_strength > 0.0) {
		// Raw world texel centre WITHOUT patch_offset: the same phase
		// rock.gdshader samples, so ground and rocks in one area share the
		// canopy dapple phase (local-mist-and-dapple-fix review).
		vec2 rw = (q + 0.5) / density;
		vec2 dp = rw * 0.30;
		float dn = 0.62 * vnoise(dp) + 0.38 * vnoise(dp * 2.3 + vec2(17.3, 5.1));
		col *= 1.0 + dapple_strength * (smoothstep(0.38, 0.72, dn) - 0.5) * 2.0;
	}
	// Fine pixel grain: tiny, so the blade (not the texel) reads as the unit.
	col *= 0.96 + 0.08 * hash12(q + vec2(3.1, 9.7));
	// Chroma back (luma-preserving mix towards full saturation).
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);

	ALBEDO = col * albedo_scale;
	ROUGHNESS = roughness;
	SPECULAR = 0.5; // StandardMaterial3D default.
	METALLIC = 0.0;
}