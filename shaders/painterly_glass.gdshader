// Window glass: dark and faintly blue by day, glowing warm from inside as night comes on
// (window_glow, set by atmosphere.gd for the time of day).
shader_type spatial;
render_mode blend_mix, cull_back;

global uniform float window_glow;

uniform vec4 albedo_color : source_color = vec4(0.25, 0.3, 0.38, 0.6);
uniform vec3 glow_color : source_color = vec3(1.0, 0.62, 0.3);
uniform float glow_energy = 2.2;

void fragment() {
	ALBEDO = albedo_color.rgb * (1.0 - window_glow);
	EMISSION = glow_color * glow_energy * window_glow;
	ALPHA = mix(albedo_color.a, 0.95, window_glow);
	ROUGHNESS = 0.3;
	SPECULAR = 0.3;
}
