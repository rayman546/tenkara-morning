shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// Horizontal waterline ripple collar around the angler's boots. 2-3 soft concentric
// rings expand outward from the UV centre using TIME; they fade to 0 at r > 0.48 and
// r < 0.08. move_boost = 0 when standing still, 1 when wading/moving (stronger, faster).

uniform float move_boost = 0.0;
uniform vec4 ring_color : source_color = vec4(0.82, 0.94, 1.0, 0.72);

void fragment() {
	vec2 c = UV - vec2(0.5);
	float r = length(c);

	// Standing still: slow, faint rings. Wading: faster, stronger rings.
	float boost = step(0.5, move_boost);
	float speed = mix(0.6, 1.6, boost);
	float amp = mix(0.45, 1.0, boost);

	float a = 0.0;
	for (int i = 0; i < 3; i++) {
		// Each ring cycles 0 -> 1 over TIME*speed, staggered by a third of the period,
		// so three rings sit evenly spaced and expand outward.
		float t = fract(TIME * speed + float(i) / 3.0);
		float ring_r = t * 0.48;
		float band = smoothstep(0.055, 0.0, abs(r - ring_r));
		// Each ring expands outward from the centre as t grows, fading as it ages (1.0 - t).
		a += band * (1.0 - t);
	}

	// Fade smoothly to 0 near the centre (r < 0.08) and at the rim (r > 0.48).
	a *= smoothstep(0.08, 0.16, r);
	a *= 1.0 - smoothstep(0.40, 0.48, r);
	a = clamp(a * amp, 0.0, 1.0);

	ALBEDO = ring_color.rgb;
	ALPHA = a * ring_color.a;
	EMISSION = ring_color.rgb * a * 0.5;
}
