// World-space 64 px/m ground tiles for the town terrain: 64x64 px tile = 1 m.
// One texture per pixel (never blends tile RGB colours, so every pixel stays in
// data/palette_master.gpl): tile_a base, tile_b noise patches, tile_inner inside
// inner_radius_m around the world origin. Optional triplanar sampling for cliffs.
shader_type spatial;
render_mode cull_back;

uniform sampler2D tile_a : source_color, filter_nearest, repeat_enable;
uniform sampler2D tile_b : source_color, filter_nearest, repeat_enable;
uniform sampler2D tile_inner : source_color, filter_nearest, repeat_enable;
uniform bool use_patch_b = false;
uniform bool use_inner_radius = false;
uniform float inner_radius_m = 18.0;
uniform bool use_triplanar = false;
uniform bool use_detile = false;
uniform bool use_wall_detile = false;
uniform bool use_spoke_uv = false;
uniform float patch_scale_m = 3.5;
uniform float tile_a_metres = 1.0; // tile_a covers this many metres per tile
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.95;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

// 2-octave value noise in [0,1] over the quantized texel grid.
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return a * (1.0 - f.x) * (1.0 - f.y)
		+ b * f.x * (1.0 - f.y)
		+ c * (1.0 - f.x) * f.y
		+ d * f.x * f.y;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 world_pos = v_world_pos;
	vec3 world_nrm = v_world_nrm;

	// World-space UV at 1 tile per metre (64 px = 1 m).
	vec2 uv = world_pos.xz;
	if (use_triplanar && abs(world_nrm.y) <= 0.55) {
		if (abs(world_nrm.x) > abs(world_nrm.z)) {
			uv = world_pos.zy;
		} else {
			uv = world_pos.xy;
		}
	}

	// Quantize to the 1/64 m texel grid, then 2-octave value noise for patches.
	vec2 q = (floor(world_pos.xz * 64.0) + 0.5) / 64.0;
	vec2 np = q / patch_scale_m;
	float n = 0.66 * vnoise(np) + 0.33 * vnoise(np * 2.7);

	// Detile: warp the texel grid with smooth value noise so 1 m tiles land in
	// organic curved ~1.35 m patches (never straight grid lines), then rotate
	// each patch by 0/90/180/270 deg and add a texel-snapped offset (both
	// exact multiples of 1/64 m, so every sample still hits one texel centre).
	if (use_detile) {
		vec2 w = q + vec2(vnoise(q * 0.85) - 0.5,
				vnoise(q * 0.85 + vec2(19.3, 41.7)) - 0.5) * 1.35;
		vec2 cid = floor(w / 1.35);
		vec2 off = floor(vec2(hash21(cid + vec2(11.1, 23.7)),
				hash21(cid + vec2(37.9, 17.3))) * 64.0) / 64.0;
		if (use_triplanar && abs(world_nrm.y) <= 0.55) {
			// Vertical wall: keep the triplanar projection (no axis swap),
			// just break its 1 m repeat with the per-cell texel-snapped offset.
			uv = uv + off;
		} else {
			int r = int(floor(hash21(cid + vec2(5.3, 1.7)) * 4.0)) % 4;
			vec2 cell;
			if (r == 1) {
				cell = vec2(q.y, -q.x);
			} else if (r == 2) {
				cell = -q;
			} else if (r == 3) {
				cell = vec2(-q.y, q.x);
			} else {
				cell = q;
			}
			uv = cell + off;
		}
	}

	// Wall detile (cliff-repeat): on triplanar WALL faces only, break the
	// obvious 1 m grid of the repeating stone tile. (a) Shift every 1 m-high
	// row sideways by a hashed whole number of texels (rows stop lining up).
	// (b) Multiply by a soft 0.82-1.08 brightness field of ~2-4 m patches,
	// evaluated on the 1/64 m texel grid so each texel keeps one flat value
	// (crisp pixels). No rotation, no blur, one sample; off = identical.
	// With tile_a_metres > 1 the row shift is skipped: whole-texel row
	// offsets would cut stones of a multi-metre tile in half.
	float wall_shade = 1.0;
	// Slope-aware projection for use_wall_detile surfaces: the fixed
	// |ny| <= 0.55 plane pick (zy vs xy) flips the projection mid-face on
	// diagonal banks (streak seams), and both picks foreshorten the face by
	// h = length(vec2(nx, nz)) along the slope, smearing stones into long
	// streaks. Replace uv with a continuous in-face metric instead:
	// f = horizontal in-face direction (no axis flip), and the second
	// coordinate measured ALONG the slope (divide the vertical coordinate by
	// h on wall faces; on floor faces project onto the slope's horizontal
	// run and divide by ny so a metre of face is a metre of texture).
	// On vertical faces facing +-x / +-z this reduces to the old world-axis
	// uv (up to mirror), so other areas and flat walls render identically.
	// World-space only: no camera term, so the pattern cannot swim.
	if (use_wall_detile && use_triplanar) {
		float h = length(vec2(world_nrm.x, world_nrm.z));
		vec3 f = vec3(-world_nrm.z, 0.0, world_nrm.x) / max(h, 0.001);
		if (abs(world_nrm.y) <= 0.55) {
			uv = vec2(dot(world_pos, f), world_pos.y / max(h, 0.001));
		} else if (h > 0.2) {
			float ny = world_nrm.y;
			uv = vec2(dot(world_pos, f),
					(-world_nrm.x * world_pos.x - world_nrm.z * world_pos.z) / (h * ny));
		}
	}
	if (use_wall_detile && use_triplanar && abs(world_nrm.y) <= 0.55) {
		if (tile_a_metres <= 1.0) {
			float row = floor(uv.y);
			float row_shift = floor(hash21(vec2(row, 17.7)) * 64.0);
			uv.x += row_shift / 64.0;
		}
		vec2 wq = (floor(uv * 64.0) + 0.5) / 64.0;
		float wv = vnoise(wq / 3.0 + vec2(7.9, 3.1));
		wall_shade = 0.82 + 0.26 * wv;
	}

	vec3 albedo;
	bool inside = use_inner_radius && length(q) + (n - 0.5) * 1.2 < inner_radius_m;
	if (inside) {
		// road_cobble stays on the plain world-space grid (world_pos.xz).
		vec2 plain_uv = world_pos.xz;
		albedo = texture(tile_inner, plain_uv).rgb;
	} else {
		// Spoke UV (outer dirt roads / trail): pick the nearest of the 4 road
		// axes so the wheel ruts in road_dirt_a/b (which run along V) follow
		// the road direction instead of crossing it like railroad ties, and
		// shift V by a texel-snapped phase per irregular ~1.8 m segment so the
		// rut pattern does not repeat every 1 m.
		if (use_spoke_uv) {
			vec2 nq = normalize(q + vec2(0.0001));
			vec2 best_a = vec2(1.0, 0.0);
			float best_d = abs(dot(nq, best_a));
			vec2 axes[4];
			axes[0] = vec2(1.0, 0.0);
			axes[1] = vec2(0.0, 1.0);
			axes[2] = normalize(vec2(1.0, 1.0));
			axes[3] = normalize(vec2(1.0, -1.0));
			for (int k = 1; k < 4; k++) {
				float d = abs(dot(nq, axes[k]));
				if (d > best_d) {
					best_d = d;
					best_a = axes[k];
				}
			}
			float along = dot(q, best_a);
			float across = dot(q, vec2(-best_a.y, best_a.x));
			uv = vec2(across, along);
			float seg = floor(along * 0.55 + (n - 0.5) * 1.4);
			uv.y += floor(hash21(vec2(seg, 7.7)) * 64.0) / 64.0;
		}
		if (use_patch_b && n > 0.52) {
			albedo = texture(tile_b, uv / tile_a_metres).rgb;
		} else {
			albedo = texture(tile_a, uv / tile_a_metres).rgb;
		}
	}
	if (wall_shade != 1.0) {
		albedo *= wall_shade;
	}
	ALBEDO = albedo;
	ROUGHNESS = surface_roughness;
	METALLIC = 0.0;
	SPECULAR = 0.08;
}