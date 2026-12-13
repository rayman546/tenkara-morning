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
uniform float patch_scale_m = 3.5;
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

	vec3 albedo;
	if (use_inner_radius && length(q) + (n - 0.5) * 1.2 < inner_radius_m) {
		albedo = texture(tile_inner, uv).rgb;
	} else if (use_patch_b && n > 0.52) {
		albedo = texture(tile_b, uv).rgb;
	} else {
		albedo = texture(tile_a, uv).rgb;
	}
	ALBEDO = albedo;
	ROUGHNESS = surface_roughness;
	METALLIC = 0.0;
	SPECULAR = 0.08;
}