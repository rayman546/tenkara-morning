// Soft radial shade blob placed under tree canopies: a dark, unshaded, depth-
// write-free quad that fakes contact shadow without lights or shadow maps.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform vec3 shade_color : source_color = vec3(0.05, 0.08, 0.13);
uniform float shade_alpha : hint_range(0.0, 1.0) = 0.42;

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float a = (1.0 - smoothstep(0.15, 1.0, r)) * shade_alpha;
	if (a < 0.01) {
		discard;
	}
	ALBEDO = shade_color;
	ALPHA = a;
}