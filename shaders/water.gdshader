// Rivers in the painterly look: flat, slightly see-through water in two tones, darker in the
// middle, with slow ripples that catch the light, more of them in wind and rain.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;

global uniform float wind_strength;
global uniform float wetness;

uniform vec3 deep_color : source_color = vec3(0.14, 0.25, 0.29);
uniform vec3 shallow_color : source_color = vec3(0.3, 0.42, 0.4);

varying vec3 world_position;

float water_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float water_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(water_hash(i), water_hash(i + vec2(1.0, 0.0)), u.x),
			mix(water_hash(i + vec2(0.0, 1.0)), water_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world_position.xz;
	float flow = TIME * (0.12 + 0.2 * wind_strength);
	float a = water_noise(at * 0.35 + vec2(flow, flow * 0.6));
	float b = water_noise(at * 0.9 - vec2(flow * 1.3, -flow * 0.4));
	float tone = smoothstep(0.35, 0.65, a * 0.6 + b * 0.4);
	ALBEDO = mix(deep_color, shallow_color, tone);
	float ripples = 0.25 + 0.5 * wind_strength + 0.4 * wetness;
	vec2 slope = vec2(water_noise(at * 1.6 + flow) - 0.5, water_noise(at * 1.6 + 7.3 - flow) - 0.5) * ripples;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz);
	ROUGHNESS = 0.25;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = 0.9;
}
