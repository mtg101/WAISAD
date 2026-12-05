// Plants in the painterly look: leaves cut out of their texture, seen from both sides, with light
// wrapping further round (leaves glow a little), and swaying in the wind. A tree sways as a whole,
// more at the top than the bottom (so the trunk stays put), and its leaves flutter.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/painterly.gdshaderinc"

global uniform float wind_strength;
global uniform vec2 wind_direction;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_texture = false;
uniform bool use_vertex_color = false;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal = false;
uniform float normal_strength = 0.4;
uniform float alpha_cut = 0.5;
uniform float sway = 1.0;     // 0 for things that don't move
uniform float flutter = 1.0;  // leaves' own small movement
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);

void vertex() {
	vec3 base = NODE_POSITION_WORLD;
	float height = max(VERTEX.y, 0.0);
	float phase = TIME * 1.3 + dot(base.xz, vec2(0.21, 0.17));
	float gust = sin(phase) * 0.6 + sin(phase * 2.3 + 1.7) * 0.4;
	vec3 wind_world = vec3(wind_direction.x, 0.0, wind_direction.y);
	vec3 wind_local = inverse(mat3(MODEL_MATRIX)) * wind_world;
	VERTEX += wind_local * (0.5 + 0.5 * gust) * wind_strength * sway * height * height * 0.012;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 4.1 + at.x * 3.0 + at.z * 2.0) * 0.015 * wind_strength * flutter * sway * min(height, 2.0);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	UV = UV * uv_scale.xy + uv_offset.xy;
}

void fragment() {
	vec4 colour = albedo_color;
	if (has_texture) {
		colour *= texture(albedo_texture, UV);
	}
	if (use_vertex_color) {
		colour.rgb *= COLOR.rgb;
	}
	ALBEDO = painterly_colour(colour.rgb, world_position);
	ALPHA = colour.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	if (has_normal) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
