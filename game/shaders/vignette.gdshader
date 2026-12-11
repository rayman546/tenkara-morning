shader_type canvas_item;

// Full-screen vignette for the HD-2D low-key look (data/look.json):
// strength = opacity at the screen corners; softness = how far the
// darkening reaches toward the centre. scene_look.gd sets strength/softness
// from look.json (vignette_strength / vignette_softness) and `aspect` from
// the viewport so the falloff is circular in screen space.
uniform float strength : hint_range(0.0, 1.0) = 0.8;
uniform float softness : hint_range(0.01, 0.99) = 0.45;
uniform float aspect = 1.7778;

void fragment() {
	// Distance from screen centre in aspect-corrected space, normalised so
	// d = 0.0 at the centre and d = 1.0 exactly at the screen corners.
	vec2 p = SCREEN_UV - vec2(0.5);
	p.x *= aspect;
	float d = length(p) / length(vec2(aspect, 1.0)) * 2.0;
	// Larger softness = the darkening starts closer to the centre with a
	// gentler gradient; smaller softness = only the extreme corners darken.
	float v = smoothstep(1.0 - softness, 1.0, d) * strength;
	COLOR = vec4(0.0, 0.0, 0.0, v);
}
