// Buildings, props and ground in the painterly look (see painterly.gdshaderinc). painterly.gd makes
// one of these from each kit material, copying its texture, colour and normal map.
shader_type spatial;

#include "res://shaders/painterly.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_texture = false;
uniform bool use_vertex_color = false;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal = false;
uniform float normal_strength = 0.5;  // the kit's normal maps, softened
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);

void vertex() {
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
	if (has_normal) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
