// Roads and lanes, painted (M8): a dirt road as a cart track is, not a flat brown strip. UV.x runs
// across the road, -1 at one edge to 1 at the other; the rest is worked out from where each point is
// in the world. Two wheel ruts, darker and smoother (and holding water when it's wet); a strip of
// grass and weeds down the middle; gravel; and ragged edges, where the grass beside the road shows
// through (the ground beside it is worn into a verge as well: painterly_ground.gdshader).
shader_type spatial;

#include "res://shaders/painterly.gdshaderinc"

varying float across;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	across = UV.x;
}

vec3 lin(vec3 c) {
	return pow(c, vec3(2.2));
}

void fragment() {
	vec2 w = world_position.xz;
	float x = abs(across);
	float dist = length(world_position - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(30.0, 90.0, dist);
	// Ragged edges: the road gives out unevenly into the grass.
	float ragged = x + (painterly_noise(w * 1.6) - 0.5) * 0.28 + (painterly_noise(w * 0.35) - 0.5) * 0.18;
	if (ragged > 0.86) {
		discard;
	}
	vec3 c = COLOR.rgb * (0.88 + 0.24 * painterly_noise(w * 0.5 + 3.0));
	// Toward the edge, the dirt is paler and dustier, with grass coming in.
	float edge = smoothstep(0.55, 0.86, ragged);
	c = mix(c, c * lin(vec3(1.12, 1.1, 1.0)), edge * 0.5);
	c = mix(c, lin(vec3(0.4, 0.45, 0.24)), edge * smoothstep(0.45, 0.7, painterly_noise(w * 2.3)) * 0.7);
	// Wheel ruts, a little apart either side of the middle, wandering slightly.
	float rut_at = 0.42 + (painterly_noise(w * 0.08) - 0.5) * 0.08;
	float rut = 1.0 - smoothstep(0.05, 0.14, abs(x - rut_at));
	c = mix(c, c * 0.72, rut * 0.8);
	// Grass and weeds down the middle, in patches.
	float middle = (1.0 - smoothstep(0.08, 0.2, x)) * smoothstep(0.35, 0.6, painterly_noise(w * 0.4 + 17.0));
	c = mix(c, lin(vec3(0.36, 0.42, 0.2)) * (0.8 + 0.4 * painterly_noise(w * 3.0)), middle * 0.75);
	// Gravel and small stones.
	// Round, each in its own cell but not at its middle, so they don't line up.
	vec2 cell = floor(w / 0.3);
	vec2 jitter = vec2(painterly_hash(cell + 3.0), painterly_hash(cell + 8.0)) - 0.5;
	float round_stone = 1.0 - smoothstep(0.1, 0.16, length(fract(w / 0.3) - 0.5 - jitter * 0.5));
	float stone = step(0.7, painterly_hash(cell + 5.0)) * round_stone * near * (1.0 - rut);
	c = mix(c, c * mix(0.7, 1.35, painterly_hash(cell + 9.0)), stone * 0.6);
	ALBEDO = painterly_colour(c, world_position);
	// Water stands in the ruts when it's wet: a little shine there.
	ROUGHNESS = 1.0 - rut * wetness * 0.6;
	METALLIC = 0.0;
	SPECULAR = rut * wetness * 0.4;
}
