shader_type spatial;
render_mode diffuse_burley;

// Chunky pixel-art ground (docs/art/hd2d-look-target.md trait 6, Topher
// 2026-12-11): a texel grid in WORLD space so the texture is crisp square
// texels fixed to the ground (never sliding or shimmering with the camera),
// per-texel value noise quantised to a small palette built from base_color
// (deep shadow, base, light tip, plus dirt and moss), large soft patches of
// darker grass and bare dirt, and per-tuft sun-facing tips / shaded sides so
// the low sun has something to catch. No image files; every tunable comes
// from data/look.json via SceneLook.ground_material().
uniform vec4 base_color : source_color = vec4(0.42, 0.34, 0.24, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
uniform float texel_density = 16.0;

// Large soft patches (metres across, ~2-4): darker grass and bare dirt.
uniform float patch_scale_m = 3.0;
uniform float patch_amount : hint_range(0.0, 1.0) = 0.8;
// Palette tone multipliers around base_color: deep shadow grass and the
// warm light tip.
uniform float dark_tone = 0.60;
uniform float light_tone = 1.38;
// Absolute palette tones for bare dirt and moss (mixed over base).
uniform vec4 dirt_tint : source_color = vec4(0.34, 0.25, 0.17, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.28, 0.38, 0.20, 1.0);
// How hard sun-facing tuft tips brighten / shaded sides darken.
uniform float highlight_amount : hint_range(0.0, 1.0) = 0.55;
// Overall albedo scale for the whole bank (look.ground_albedo_scale): the
// headroom knob for the frame contrast floors, separate from the palette
// tone spread (raising light_tone alone saturates in AgX and does nothing).
uniform float albedo_scale = 1.0;
// Where the sun sits (world space, pointing FROM the ground TOWARD the sun;
// SceneLook derives it from look.json sun_rotation_deg). Only the horizontal
// aim matters for the tuft sides.
uniform vec3 sun_direction = vec3(0.45, 0.72, 0.53);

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
	// Crisp texel ids and a tuft grid: a tuft is 3x3 texels so a sun-facing
	// tip / shaded side covers a readable clump, not single-pixel noise.
	vec2 cell = floor(world_pos.xz * density);
	vec2 tuft = floor(cell / 3.0);

	// ---- large soft patches (darker grass, bare dirt), sampled per texel
	// at the texel centre so patch edges stay crisp texels too.
	float ps = max(patch_scale_m, 0.5);
	vec2 wc = (cell + 0.5) / density;
	float p_dirt = vnoise(wc / (ps * 1.6) + vec2(41.3, 7.9));
	float p_dark = vnoise(wc / (ps * 0.9) + vec2(-13.1, 53.7));
	float dirt = smoothstep(0.60, 0.76, p_dirt) * patch_amount;
	float shade_patch = (1.0 - smoothstep(0.18, 0.34, p_dark)) * patch_amount;
	// ---- palette built from base_color: deep shadow, base, light tip,
	// plus dirt and moss. The band is picked PER TUFT (not per texel: per-
	// texel hashes are white noise quantised to tones = the "noise static"
	// failure mode), so the visible unit is a clump of one tone; a small
	// per-texel grain keeps the pixel-art feel without speckle.
	vec3 deep = base_color.rgb * dark_tone * vec3(0.88, 1.0, 0.96); // cool green shade
	vec3 mid = base_color.rgb;
	vec3 tip = base_color.rgb * light_tone * vec3(1.06, 1.0, 0.86); // warm lit tip
	float t = hash12(tuft + vec2(5.3, 11.7));
	vec3 col = mid;
	if (t < 0.32) {
		col = deep;
	} else if (t > 0.72) {
		col = tip;
	}
	// Moss: sparse clumps, membership per tuft.
	float m = hash12(tuft + vec2(23.1, 3.7));
	if (m > 0.80) {
		col = mix(col, moss_tint.rgb * (0.7 + 0.5 * hash12(tuft + 9.1)), 0.75);
	}
	// Patches: darker grass and bare dirt on top.
	col = mix(col, col * 0.72, shade_patch);
	if (dirt > 0.01) {
		vec3 dirt_col = dirt_tint.rgb * (0.85 + 0.3 * hash12(tuft + vec2(31.4, 17.2)));
		col = mix(col, dirt_col, dirt);
	}
	// Fine pixel grain: small, so the clump (not the texel) reads as the unit.
	col *= 0.94 + 0.12 * hash12(cell + vec2(3.1, 9.7));

	// ---- sun response inside each tuft: project the texel's offset within
	// the tuft on the sun's horizontal aim, so the sunward edge of every
	// clump gets a brightened tip and the opposite edge a darker side (the
	// clump as a whole also leans a LITTLE toward/away with its frozen aim,
	// but never flips wholly bright or dark any more).
	vec2 sd = normalize(sun_direction.xz + vec2(0.0001, 0.0));
	vec2 ft = fract(cell / 3.0) - 0.5; // within-tuft texel offset, -0.5..0.5
	float lit = dot(ft, sd) * 2.0; // edges of the tuft strongest: -1..1
	float ang = hash12(tuft + vec2(61.2, 27.9)) * 6.2831853;
	float facing = (cos(ang) * sd.x + sin(ang) * sd.y) * 0.10 * highlight_amount;
	col *= 1.0 + facing;
	col = mix(col, col * 1.35 + vec3(0.06, 0.05, 0.02), clamp(lit, 0.0, 1.0) * highlight_amount);
	col = mix(col, col * 0.58, clamp(-lit, 0.0, 1.0) * highlight_amount);

	ALBEDO = col * albedo_scale;
	ROUGHNESS = roughness;
	SPECULAR = 0.5; // StandardMaterial3D default.
	METALLIC = 0.0;
}