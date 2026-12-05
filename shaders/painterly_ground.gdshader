// The ground, painted (M8): the scenery's colour from the mesh (COLOR), with patterns worked out from
// where each point is in the world, so there's no picture to tile and nothing repeats. Each vertex
// says how much of each kind of ground it is (CUSTOM0: moor, fields, woods, sand; the rest is grass):
// - grass: big lush and dry patches, clumps, brush strokes, pale speckles, a few flowers, worn earth;
// - moor: heather in purple-brown drifts, grey stones;
// - fields: a patchwork, each field its own crop (wheat, green, ploughed) in rows its own way,
//   darker where fields meet;
// - woods: leaf litter, dark earth, fallen leaves;
// - sand: ripples and grains.
// Fine detail fades with distance, where it would only shimmer.
shader_type spatial;

#include "res://shaders/painterly.gdshaderinc"

varying vec4 kinds;
varying vec2 road;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kinds = CUSTOM0;
	road = CUSTOM1.xy;
}

// A colour given as it looks (sRGB), as the shader works in it (linear).
vec3 lin(vec3 c) {
	return pow(c, vec3(2.2));
}

// Dots on a grid of cells `size` across: 1 inside a dot (radius `r` of the cell), in a share
// `chance` of the cells. `which` gets a random number for the dot, to colour it by.
float dots(vec2 p, float size, float chance, float r, out float which) {
	vec2 cell = floor(p / size);
	vec2 at = fract(p / size) - 0.5;
	float h = painterly_hash(cell + 17.0);
	which = painterly_hash(cell + 91.0);
	vec2 jitter = vec2(painterly_hash(cell + 3.0), painterly_hash(cell + 5.0)) - 0.5;
	float d = length(at - jitter * (1.0 - 2.0 * r));
	return step(1.0 - chance, h) * (1.0 - smoothstep(r * 0.7, r, d));
}

vec3 grass(vec3 base, vec2 w, float near) {
	vec3 c = base;
	// Big patches: lusher here, drier and yellower there.
	float dry = smoothstep(0.35, 0.8, painterly_noise(w * 0.03 + 11.0));
	c = mix(c, c * lin(vec3(1.25, 1.12, 0.62)), dry * 0.55);
	// Clumps.
	c *= 0.86 + 0.26 * painterly_noise(w * 0.38 + 2.0);
	// Brush strokes: noise stretched one way, like dabs of paint.
	vec2 s = vec2(w.x * 0.7 + w.y * 0.35, w.y * 3.2 - w.x * 1.1);
	c *= 1.0 + (painterly_noise(s) - 0.5) * 0.22 * near;
	// Worn earth, here and there.
	float bare = smoothstep(0.74, 0.82, painterly_noise(w * 0.07 + 31.0));
	c = mix(c, lin(vec3(0.45, 0.38, 0.27)), bare * 0.75);
	// Pale speckles, and the odd flower.
	float which;
	float speck = dots(w, 0.3, 0.2, 0.18, which) * near;
	c = mix(c, c * lin(vec3(1.3, 1.3, 0.95)), speck * 0.4);
	float flower = dots(w + 0.3, 1.1, 0.04, 0.09, which) * near * (1.0 - dry);
	vec3 petal = which < 0.4 ? vec3(0.95, 0.93, 0.85) : (which < 0.75 ? vec3(0.95, 0.82, 0.25) : vec3(0.62, 0.45, 0.78));
	c = mix(c, lin(petal), flower);
	return c;
}

vec3 moor(vec3 base, vec2 w, float near) {
	vec3 c = base * (0.85 + 0.3 * painterly_noise(w * 0.3));
	float heather = smoothstep(0.42, 0.62, painterly_noise(w * 0.12 + 5.0));
	vec3 bloom = lin(vec3(0.42, 0.29, 0.38)) * (0.8 + 0.4 * painterly_noise(w * 1.3));
	c = mix(c, bloom, heather * 0.8);
	float which;
	float stone = dots(w, 0.9, 0.12, 0.28, which) * near;
	c = mix(c, lin(vec3(0.5, 0.5, 0.48)) * (0.8 + 0.3 * which), stone);
	return c;
}

vec3 fields(vec3 base, vec2 w, float near, float dist) {
	// Fields about 45 m across, warped so their edges aren't a grid.
	vec2 warp = vec2(painterly_noise(w * 0.02), painterly_noise(w * 0.02 + 9.0)) * 30.0;
	vec2 q = (w + warp) / 45.0;
	vec2 cell = floor(q);
	vec2 inside = fract(q);
	float pick = painterly_hash(cell + 41.0);
	vec3 crop = pick < 0.4 ? vec3(0.64, 0.57, 0.3) : (pick < 0.75 ? vec3(0.4, 0.5, 0.22) : vec3(0.4, 0.31, 0.21));
	float angle = painterly_hash(cell + 7.0) * 3.14159;
	float along = dot(w, vec2(cos(angle), sin(angle)));
	float rows = 0.5 + 0.5 * sin(along * 6.2832 / 1.4);
	float close = 1.0 - smoothstep(10.0, 45.0, dist);
	vec3 c = lin(crop) * (0.9 + 0.16 * (rows - 0.5) * close + 0.16 * (painterly_noise(w * 0.5) - 0.5));
	// Stalks and clods, close to.
	c *= 1.0 + (painterly_noise(w * vec2(9.0, 2.5)) - 0.5) * 0.2 * near;
	// Darker along the field's edges (headlands and hedge bottoms).
	float edge = 1.0 - smoothstep(0.0, 0.05, min(min(inside.x, inside.y), min(1.0 - inside.x, 1.0 - inside.y)));
	c = mix(c, base * 0.75, edge * 0.8);
	return mix(c, base, 0.15);
}

vec3 woods(vec3 base, vec2 w, float near) {
	vec3 earth = lin(vec3(0.33, 0.26, 0.17));
	vec3 c = mix(base, earth, 0.35 + 0.4 * smoothstep(0.3, 0.7, painterly_noise(w * 0.15 + 13.0)));
	c *= 0.85 + 0.3 * painterly_noise(w * 0.6);
	float which;
	float leaf = dots(w, 0.35, 0.35, 0.3, which) * near;
	vec3 fallen = which < 0.5 ? vec3(0.62, 0.42, 0.18) : vec3(0.48, 0.36, 0.2);
	c = mix(c, lin(fallen), leaf * 0.7);
	return c;
}

vec3 sand(vec3 base, vec2 w, float near) {
	float ripple = 0.5 + 0.5 * sin(w.x * 2.1 + painterly_noise(w * 0.2) * 6.0);
	vec3 c = base * (0.94 + 0.1 * ripple * near);
	float which;
	c *= 1.0 - dots(w, 0.25, 0.3, 0.25, which) * near * 0.15;
	return c;
}

void fragment() {
	vec2 w = world_position.xz;
	float dist = length(world_position - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(35.0, 110.0, dist);
	vec3 base = COLOR.rgb;
	vec4 k = clamp(kinds, 0.0, 1.0);
	float rest = clamp(1.0 - k.r - k.g - k.b - k.a, 0.0, 1.0);
	vec3 c = vec3(0.0);
	if (rest > 0.0) { c += grass(base, w, near) * rest; }
	if (k.r > 0.0) { c += moor(base, w, near) * k.r; }
	if (k.g > 0.0) { c += fields(base, w, near, dist) * k.g; }
	if (k.b > 0.0) { c += woods(base, w, near) * k.b; }
	if (k.a > 0.0) { c += sand(base, w, near) * k.a; }
	c /= max(rest + k.r + k.g + k.b + k.a, 0.001);
	// The verge (CUSTOM1: how far from the road's middle, and whether there's a road): worn, trodden
	// and dusty beside the road, in patches, fading out over a few metres.
	float verge = road.y * (1.0 - smoothstep(2.0, 4.6 + 1.5 * painterly_noise(w * 0.3), road.x));
	verge *= 0.55 + 0.45 * painterly_noise(w * 1.1 + 23.0);
	c = mix(c, mix(c, lin(vec3(0.47, 0.41, 0.29)), 0.6) * (0.9 + 0.2 * painterly_noise(w * 2.7)), verge);
	ALBEDO = painterly_colour(c, world_position);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
