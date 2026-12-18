// Screen-space dithered occlusion bubble (m16-t5): when a fragment hides the
// player and lies beyond depth_margin_m behind them, punch a dithered hole in
// it so the angler stays readable (pillars 3 + 5). The hole only exists in the
// perspective camera pass; the ortho sun shadow pass keeps full coverage.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

global uniform vec3 player_world_pos;
global uniform float occlusion_active;
// Interior cutaway (Option A): world-Y clip plane for indoor shells; 0.0 = off
// (outdoor areas keep every pixel).
uniform float cutaway_y = 0.0;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform bool use_albedo_texture = false;
uniform bool use_vertex_color = false;
uniform bool use_alpha_scissor = false;
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.5;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.0;
uniform float specular_value : hint_range(0.0, 1.0) = 0.5;
uniform float cutout_screen_fraction : hint_range(0.05, 0.90) = 0.40;
uniform float cutout_core_ratio : hint_range(0.10, 0.95) = 0.60;
uniform float depth_margin_m : hint_range(0.0, 2.0) = 0.35;
uniform float near_cam_fade_dist : hint_range(0.0, 20.0) = 0.0;
uniform float near_cam_fade_band : hint_range(0.1, 10.0) = 2.5;

const vec4 BAYER_ROW0 = vec4(0.0, 8.0, 2.0, 10.0);
const vec4 BAYER_ROW1 = vec4(12.0, 4.0, 14.0, 6.0);
const vec4 BAYER_ROW2 = vec4(3.0, 11.0, 1.0, 9.0);
const vec4 BAYER_ROW3 = vec4(15.0, 7.0, 13.0, 5.0);

float bayer4(ivec2 p) {
	vec4 row;
	int ry = p.y & 3;
	if (ry == 0) {
		row = BAYER_ROW0;
	} else if (ry == 1) {
		row = BAYER_ROW1;
	} else if (ry == 2) {
		row = BAYER_ROW2;
	} else {
		row = BAYER_ROW3;
	}
	int rx = p.x & 3;
	if (rx == 0) {
		return row.x;
	} else if (rx == 1) {
		return row.y;
	} else if (rx == 2) {
		return row.z;
	}
	return row.w;
}

void fragment() {
	vec4 tex = use_albedo_texture ? texture(albedo_texture, UV) : vec4(1.0);
	if (use_alpha_scissor && (tex.a * albedo_color.a) < alpha_scissor_threshold) {
		discard;
	}
	vec3 col = albedo_color.rgb * tex.rgb;
	if (use_vertex_color) {
		col *= COLOR.rgb;
	}
	// Cutaway clip, perspective pass only: checked independently of
	// occlusion_active so indoor cutaway_y clips even with the bubble off.
	if (cutaway_y > 0.0 && PROJECTION_MATRIX[3][3] < 0.5) {
		float world_y = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
		if (world_y > cutaway_y) {
			discard;
		}
	}
	// Cutout only in the perspective pass: PROJECTION_MATRIX[3][3] < 0.5, so
	// the ortho sun-shadow pass keeps drawing every pixel (shadows intact).
	if (occlusion_active > 0.5 && PROJECTION_MATRIX[3][3] < 0.5) {
		vec4 p_view = VIEW_MATRIX * vec4(player_world_pos, 1.0);
		float player_depth = -p_view.z;
		float frag_depth = -VERTEX.z;
		// Dithered fade-out for geometry right in front of the camera (trees):
		// between (dist - band) and dist the fragment drops out pixel by pixel.
		if (near_cam_fade_dist > 0.0 && frag_depth < near_cam_fade_dist) {
			float nf_t = clamp((frag_depth - (near_cam_fade_dist - near_cam_fade_band)) / max(0.001, near_cam_fade_band), 0.0, 1.0);
			if (nf_t < (bayer4(ivec2(floor(FRAGCOORD.xy * 0.5)) & ivec2(3)) + 0.5) / 16.0) {
				discard;
			}
		}
		if (player_depth > 0.1 && frag_depth < player_depth - depth_margin_m) {
			vec4 p_clip = PROJECTION_MATRIX * p_view;
			vec4 f_clip = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
			if (p_clip.w > 0.001 && f_clip.w > 0.001) {
				// Hole = ellipse in normalized screen space (x / width, y / height,
				// no aspect scaling): pi * outer_r^2 = cutout_screen_fraction, so the
				// bubble covers a fixed fraction of the screen area on any aspect.
				vec2 d_norm = (f_clip.xy / f_clip.w - p_clip.xy / p_clip.w) * 0.5;
				float outer_r = sqrt(clamp(cutout_screen_fraction, 0.01, 0.95) / 3.14159265);
				float inner_r = outer_r * clamp(cutout_core_ratio, 0.0, 0.99);
				float dist = length(d_norm);
				if (dist < outer_r) {
					float t = clamp((dist - inner_r) / max(0.001, outer_r - inner_r), 0.0, 1.0);
					ivec2 cell = ivec2(floor(FRAGCOORD.xy * 0.5)) & ivec2(3);
					float bayer = bayer4(cell);
					if (t < (bayer + 0.5) / 16.0) {
						discard;
					}
				}
			}
		}
	}
	ALBEDO = col;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
	SPECULAR = specular_value;
}