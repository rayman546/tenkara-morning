shader_type spatial;
render_mode diffuse_burley;

// Rock for the Boulder_/Stone_ props (docs/art/look-notes/look-rocks.md,
// look-polish.md):
//   1) LUMPY SHAPE by vertex displacement — value-noise fbm of the object-space
//      vertex position, seeded per rock from MODEL_MATRIX[3] (the instance
//      translation) so no two rocks displace the same way. The base is
//      flattened (rock_base_flat / rock_base_compress, object space of the
//      unit sphere mesh the builder uses) so every rock sits INTO the ground
//      or water instead of balancing on a point.
//   2) STONE PLANES, not texels (the m6 polish fix): cellular (worley/Voronoi)
//      noise in the sheared world space, cells about rock_cell_scale_m across
//      (0.22 m = 7 texels at density 32), sampled at texel centres so cell
//      borders stay crisp texels. Each cell takes ONE tone, and the tone comes
//      from LIGHTING: dot(world_normal, sun_direction) plus a top_lift term is
//      banded into three steps (lit plane / mid / shadow side) so the rock
//      reads as chunky planes under a low sun, with at most a small per-cell
//      hash nudge. 1-texel dark cracks on the cell borders (F2-F1 small).
//      Moss: green caps on up-facing cells of the LARGER rocks, per-rock
//      amount and size seeded from MODEL_MATRIX[3] like the vertex lumps.
// Every tunable comes from data/look.json via SceneLook.rock_material().
uniform vec4 base_color : source_color = vec4(0.47, 0.43, 0.37, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.9;

// Texels per metre — keep equal to ground_texel_density so a rock texel and a
// grass texel are the same size on screen.
uniform float texel_density = 32.0;
// Stone-plane cell size in METRES (the visible tone unit): 0.22 m = 7 texels
// at density 32. Cells 0.15-0.30 m read as stone planes, never as texel
// mosaic (that was the noise-static failure mode).
uniform float cell_scale_m = 0.22;
// Small per-cell hash nudge on the sun response (0..1 of a band step): keeps
// neighbouring cells from banding perfectly flat without breaking the planes.
uniform float cell_nudge : hint_range(0.0, 0.5) = 0.05;

// Palette tone multipliers around base_color: dark shade-side plane and the
// lit plane. Cool grey-brown stone: the light multiplier is only slightly
// warm, never cream.
uniform float dark_tone = 0.5;
// Lit-plane ceiling: lowered 1.5 -> 1.15 (2026-12-23 HD-2D atmosphere
// research) so sunlit cascade cliffs stop clipping into hot white highlights;
// dark_tone stays the cool grey-brown so crevices keep their depth.
uniform float light_tone = 1.15;
// Splash wetness (2026-12-23 research): rocks inside the water/cascade splash
// zone darken their albedo up to *0.65 and drop roughness toward 0.35 (wet
// stone). splash_wetness 0.0 (default) disables the effect, so rocks far from
// water are untouched; water_surface_y -999.0 (default) is the second guard
// (surface far below every rock).
uniform float splash_wetness : hint_range(0.0, 1.0) = 0.0;
// Splash-zone height above the water surface in metres: wetness is full at
// the surface and fades to zero at this height (rocks below the surface stay
// fully wet).
uniform float splash_height_m = 0.65;
// World y of the water surface; -999.0 (default) disables the effect.
uniform float water_surface_y = -999.0;
// 1-texel dark cracks on the cell borders: where worley F2-F1 is below this
// width (in cell units; crack_width 0.17 cells ~ 1.2 texels at density 32 /
// cell 0.22 m, so the dark line is never thinner than one texel).
uniform float crack_amount : hint_range(0.0, 1.0) = 0.7;
uniform float crack_width = 0.17;
// Moss on upward faces: world normal.y above this starts the moss, patches
// from ~1 m noise; amount is how much of a fully-mossed cell turns green,
// scaled per rock (seeded from the instance translation) and by rock size, so
// only the larger rocks carry clearly green caps.
uniform float moss_amount : hint_range(0.0, 1.0) = 0.8;
uniform float moss_up = 0.35;
uniform vec4 moss_tint : source_color = vec4(0.24, 0.33, 0.16, 1.0);
// Whole-rock albedo scale (frame-contrast knob). Tone box p90 must stay
// <= 215: the lit plane is the brightest part of the rock but never blooms.
uniform float albedo_scale = 1.0;
// Wet-base ramp: how dark the rock's lower part goes (bright-top / dark-base
// read; survives DOF blur).
uniform float wet_amount : hint_range(0.0, 1.0) = 0.40;
// Sunlit-TOP lift, added to the sun response before the 3-band split: the
// low sun (dot(N, sun) ~ 0.2 on an up-facing cell) barely lights upward
// faces, so up-facing cells get their own lift (the references' rock tops).
uniform float top_lift : hint_range(0.0, 2.0) = 0.75;
// Band thresholds on the sun response: above band_lit = lit plane, below
// band_shadow = shadow side, between = mid.
uniform float band_lit = 0.45;
uniform float band_shadow = -0.15;
// Terrain (never a unit sphere): take the per-cell tone from the fragment's
// REAL mesh normal instead of the unit-sphere normal. Boulders keep false so
// their per-cell tone is unchanged.
uniform bool use_mesh_normal = false;
// Horizontal strata: cells stretched this much along x (the cliff runs along
// x) and made to shift with world height, so the layers read as beds. Both
// defaults reproduce the old round-cell pattern exactly.
uniform float strata_stretch = 1.0;
uniform float strata_y = 0.0;
// World-space soft canopy dapple (2026-12-23 HD-2D atmosphere research):
// two octaves of world-XZ value noise light/shade the rock like canopy
// gaps; pure math, zero extra shadow maps. 0.0 (default) disables it;
// outdoor proof zones run 0.14-0.20 via data/look.json rock_dapple_strength.
uniform float dapple_strength : hint_range(0.0, 0.5) = 0.0;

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
// The fragment's real world-space normal (final NORMAL after any vertex
// displacement). Only consumed when use_mesh_normal is on (terrain).
varying vec3 world_normal;
// Object-space y on the unit sphere mesh (-0.5 bottom .. 0.5 top): drives the
// waterline stain that darkens the base of every rock.
varying float obj_y;
// Per-rock identity: the instance translation (moss amount seed) and the
// instance scale (moss only on the larger rocks).
varying vec2 rock_id;
varying float rock_size;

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

// Worley cellular noise: returns F1 (and F2 via `f2_out`) in CELL units.
// Sampled at the texel centre (caller's job) so every cell border falls
// between texels — crisp texel edges, whole-cell tone.
void worley(vec2 p, out float f1_out, out float f2_out) {
	vec2 ci = floor(p);
	vec2 cf = p - ci;
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = vec2(
				hash12(ci + g + vec2(7.31, 2.17)),
				hash12(ci + g - vec2(3.97, 9.13)));
			vec2 r = g + o - cf;
			float d = dot(r, r); // squared distance, monotonic with length
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	f1_out = sqrt(d1);
	f2_out = sqrt(d2);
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

	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	obj_y = VERTEX.y;
	world_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	rock_id = MODEL_MATRIX[3].xz * 0.37;
	rock_size = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float density = max(texel_density, 0.001);
	// World-space texel ids: the same grid the ground uses, so rock texels and
	// grass texels are the same size on screen.
	vec2 q = floor(world_pos.xz * density);
	vec2 wc = (q + 0.5) / density; // texel centre, world metres

	// Stone planes: worley cells in the SHEARED world space (sheared by world
	// y so no cell column repeats up a boulder's whole flank), sampled at the
	// texel centre so cell borders stay crisp 1-texel lines.
	vec2 y_shear = vec2(world_pos.y * 0.42, -world_pos.y * 0.30);
	float cell = max(cell_scale_m, 0.02);
	vec2 cs_p = (wc + y_shear) / cell;
	cs_p.x /= max(strata_stretch, 0.01);
	cs_p.y += world_pos.y * strata_y / cell;
	float f1;
	float f2;
	worley(cs_p, f1, f2);
	vec2 ci = floor(cs_p);

	// ---- tone from LIGHTING, evaluated ONCE PER CELL so the band steps
	// coincide with the crack borders: the cell-centre world position ->
	// object space (inverse of the instance matrix) -> the unit sphere's normal
	// at that point -> world normal. Every fragment of a cell shares one
	// response, so each stone plane takes ONE tone (at most the small hash
	// nudge below) instead of smooth per-texel lighting contours cutting
	// through the cells.
	vec2 cc = (ci + 0.5) * cell; // cell centre in cell space
	vec3 wc_c = vec3(cc.x - y_shear.x, world_pos.y, cc.y - y_shear.y);
	vec4 oc = inverse(MODEL_MATRIX) * vec4(wc_c, 1.0);
	vec3 n_cell = normalize(oc.xyz); // unit sphere centred on the object origin
	// Object direction -> world normal (inverse-transpose for a pure scale).
	vec3 inv_scale = vec3(
		1.0 / max(length(MODEL_MATRIX[0].xyz), 0.00001),
		1.0 / max(length(MODEL_MATRIX[1].xyz), 0.00001),
		1.0 / max(length(MODEL_MATRIX[2].xyz), 0.00001));
	vec3 wn = normalize((MODEL_MATRIX * vec4(n_cell * inv_scale, 0.0)).xyz);
	if (use_mesh_normal) {
		// Terrain: the unit-sphere trick picks random dark faces on flat walls;
		// use the fragment's real face normal instead (per-cell, at the texel
		// centre, so the band steps still sit on the crack borders).
		wn = normalize(world_normal);
	}
	float sd = dot(wn, normalize(sun_direction));
	float up = clamp(wn.y, 0.0, 1.0);
	float resp = sd + top_lift * smoothstep(0.45, 0.92, up);
	float nudge = (hash12(ci + vec2(3.7, 11.9)) - 0.5) * 2.0 * cell_nudge;
	resp += nudge;

	// Cool grey-brown stone: the shade side is cool, the lit plane is only
	// slightly warm (never cream — cream + albedo 4.2 was the AgX-shoulder
	// popcorn failure mode).
	vec3 mid = base_color.rgb;
	vec3 dark = base_color.rgb * dark_tone * vec3(0.82, 0.94, 1.10); // cool shade
	vec3 light = base_color.rgb * light_tone * vec3(1.04, 1.0, 0.93); // faintly warm

	vec3 col;
	if (resp > band_lit) {
		col = light;
	} else if (resp < band_shadow) {
		col = dark;
	} else {
		col = mid;
	}
	// Small per-cell grain so a plane is not dead flat (still per CELL).
	col *= 0.94 + 0.12 * hash12(ci + vec2(13.1, 5.7));

	// Cracks: 1-texel dark lines where F2-F1 is small (cell borders), sampled
	// at texel centres so they stay crisp texels.
	float crack = (1.0 - smoothstep(crack_width * 0.55, crack_width, f2 - f1)) * crack_amount;
	col *= 1.0 - 0.72 * crack;

	// Moss: green caps on the upward cells of the LARGER rocks — the up gate is
	// the per-CELL normal and membership is per cell, so a cap is a clump of
	// cells, never texel speckle. Per-rock amount and a size gate, both seeded
	// from the instance translation/scale (the same per-rock identity the
	// vertex lumps use), so not every rock carries the same moss.
	float rv = hash12(rock_id + vec2(17.7, 5.9));
	float size_gate = smoothstep(0.16, 0.30, rock_size);
	float mm = hash12(ci * 1.13 + vec2(27.1, 8.9));
	float moss = smoothstep(moss_up, moss_up + 0.30, up)
		* smoothstep(0.22, 0.52, mm)
		* moss_amount * size_gate * (0.35 + 0.65 * rv);
	if (moss > 0.01) {
		col = mix(col, moss_tint.rgb * (0.85 + 0.4 * hash12(ci + vec2(9.1, 3.3))), moss);
	}

	// Waterline stain: the lower part of the rock (where it sits in the ground
	// or water) darkens, so every rock reads bright-top / dark-base even when
	// the camera's DOF blurs its cell texture away.
	float wet = 1.0 - smoothstep(-0.42, -0.05, obj_y);
	col *= 1.0 - wet_amount * wet;

	// Soft canopy dapple (the same world-XZ field as the ground shader, both
	// sampling the RAW texel centre without patch_offset so ground and rocks
	// share one canopy phase): dapple_strength 0 leaves col untouched.
	if (dapple_strength > 0.0) {
		vec2 dp = wc * 0.30;
		float dn = 0.62 * vnoise2(dp) + 0.38 * vnoise2(dp * 2.3 + vec2(17.3, 5.1));
		col *= 1.0 + dapple_strength * (smoothstep(0.38, 0.72, dn) - 0.5) * 2.0;
	}

	// Splash wetness: 0 above the splash band, full splash_wetness at (and
	// below) the water surface. Albedo darkens up to *0.65 and roughness drops
	// toward 0.35 (wet stone reads glossier); at the splash_wetness 0.0 default
	// splash_f is 0 everywhere and dry rocks keep their dry look.
	float splash_f = splash_wetness * (1.0 - clamp((world_pos.y - water_surface_y) / max(splash_height_m, 0.01), 0.0, 1.0));
	ALBEDO = col * albedo_scale * mix(1.0, 0.65, splash_f);
	ROUGHNESS = mix(roughness, 0.35, splash_f);
	SPECULAR = 0.3;
	METALLIC = 0.0;
}