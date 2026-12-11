shader_type spatial;
render_mode diffuse_burley;

// Plain ground for the Bank/FarBank boxes: a lit, untextured surface that
// matches the old StandardMaterial3D (albedo_color + roughness, Burley
// diffuse mode -- the engine default) so the frames look the same while the
// plumbing for real ground detail is in place (tests/test_look_ground.gd).
// base_color/roughness/texel_density come from data/look.json via
// SceneLook.ground_material().
uniform vec4 base_color : source_color = vec4(0.42, 0.34, 0.24, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
// Reserved for the future ground texture/detail pass (look.ground_texel_density).
uniform float texel_density = 16.0;

void fragment() {
	ALBEDO = base_color.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.5; // StandardMaterial3D default.
	METALLIC = 0.0;
}
