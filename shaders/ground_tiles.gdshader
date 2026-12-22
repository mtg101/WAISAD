// The scene's ground and way (scene_drawer.gd): each ground's colour, as the storyteller said it, and over it
// the ground's own painted tile (scene_tiles.gd), repeated at TILE_M metres and tinted towards that
// colour, fading in when the tile arrives. Up to four grounds' tiles a strip; each corner says how
// much of each ground it is (CUSTOM0), so where grounds meet they blend over a cell. Over it all, the
// shadows of the sky's clouds drift with the wind (the ride sets cloud_cover and cloud_sun from the
// newest scene's light): none under a clear sky or at night, about as much ground shaded as the
// sky's cloud cover, sunny gaps under a heavy sky, fading out only when it's wholly overcast.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tile0 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// How much each tile shows (0 until it's painted, then fading to 1), and each tile's own mean colour (linear).
uniform vec4 shown = vec4(0.0);
uniform vec3 mean0 = vec3(0.5);
uniform vec3 mean1 = vec3(0.5);
uniform vec3 mean2 = vec3(0.5);
uniform vec3 mean3 = vec3(0.5);
uniform float tile_m = 6.0;
// The way: its tile runs along it (UV, already in tiles: across, along), not by where it lies.
uniform bool along_way = false;
// How far the tile's own colour is pulled towards the said colour (0: as painted, 1: the said colour's).
uniform float tint = 0.5;
global uniform float cloud_cover;
global uniform float cloud_sun;
global uniform vec2 wind_direction;
// How big a cloud's shadow is (m across, roughly), how fast it drifts (m/s), how dark at most.
const float CLOUD_M = 160.0;
const float DRIFT_M_S = 4.0;
const float SHADE = 0.45;

varying vec3 world;
varying vec4 weights;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	weights = CUSTOM0;
}

float cloud_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// How much a cloud shades this spot of ground now: 0 in sun, 1 in a cloud's shadow.
float cloud_shadow(vec2 xz, float time) {
	vec2 p = (xz - normalize(wind_direction + vec2(0.0001)) * DRIFT_M_S * time) / CLOUD_M;
	float shape = cloud_noise(p) * 0.55 + cloud_noise(p * 2.3 + 7.1) * 0.3 + cloud_noise(p * 5.1 + 3.7) * 0.15;
	// Spread out (it lies mostly between 0.3 and 0.7), so the share of ground shaded is about the cover:
	// 14% at 0.1, half at 0.5, 85% at 0.9 (unspread: none below 0.3 and all of it at 0.9; 22 Dec).
	shape = clamp((shape - 0.5) * 2.6 + 0.5, 0.0, 1.0);
	return smoothstep(1.0 - cloud_cover - 0.06, 1.0 - cloud_cover + 0.06, shape) * smoothstep(0.0, 0.08, cloud_cover);
}

vec3 tinted(vec3 painted, vec3 mean, vec3 said) {
	return mix(painted, painted * said / max(mean, vec3(0.02)), tint);
}

void fragment() {
	vec3 said = to_linear(COLOR.rgb);
	vec2 uv = along_way ? UV : world.xz / tile_m;
	vec4 w = weights * shown;
	vec3 tiles = tinted(texture(tile0, uv).rgb, mean0, said) * w.x
		+ tinted(texture(tile1, uv).rgb, mean1, said) * w.y
		+ tinted(texture(tile2, uv).rgb, mean2, said) * w.z
		+ tinted(texture(tile3, uv).rgb, mean3, said) * w.w;
	float covered = clamp(w.x + w.y + w.z + w.w, 0.0, 1.0);
	float sunlit = 1.0 - SHADE * smoothstep(0.0, 0.35, cloud_sun) * (1.0 - smoothstep(0.92, 1.0, cloud_cover)) * cloud_shadow(world.xz, TIME);
	ALBEDO = (said * (1.0 - covered) + tiles) * sunlit;
	ROUGHNESS = 0.95;
}
