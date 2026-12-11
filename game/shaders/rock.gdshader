shader_type spatial;
render_mode diffuse_burley;

// Plain rock for the Boulder_/Stone_ props: a lit, untextured surface that
// matches the old StandardMaterial3D (albedo + roughness, Burley diffuse
// mode -- the engine default) so the frames look the same while the plumbing
// for real rock detail is in place (tests/test_look_ground.gd). base_color
// comes from SceneLook.rock_material(); roughness from data/look.json.
uniform vec4 base_color : source_color = vec4(0.50, 0.50, 0.52, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.9;

void fragment() {
	ALBEDO = base_color.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.5; // StandardMaterial3D default.
	METALLIC = 0.0;
}
