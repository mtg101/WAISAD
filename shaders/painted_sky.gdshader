// The painted sky: a soft gradient from the horizon up, broad clouds in a few flat tones (lit on the
// sun's side), a soft sun or moon, and stars at night. atmosphere.gd sets every colour for the time
// of day and the weather; the clouds drift slowly.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.33, 0.53, 0.82);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.85, 0.9);
uniform vec3 ground_color : source_color = vec3(0.4, 0.42, 0.38);
uniform vec3 cloud_color : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_shade : source_color = vec3(0.7, 0.74, 0.82);
uniform float cloud_cover = 0.35;
uniform float stars = 0.0;
uniform float sun_size = 0.025;

// A hash without sin(), which loses precision far from the origin and makes blocks.
float sky_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float sky_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(sky_hash(i), sky_hash(i + vec2(1.0, 0.0)), u.x),
			mix(sky_hash(i + vec2(0.0, 1.0)), sky_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float sky_fbm(vec2 p) {
	float total = 0.0;
	float amount = 0.5;
	for (int i = 0; i < 5; i++) {
		total += sky_noise(p) * amount;
		p = p * 2.03 + vec2(1.7, 9.2);
		amount *= 0.5;
	}
	return total;
}

void sky() {
	vec3 d = EYEDIR;
	float up = d.y;
	vec3 colour;
	if (up >= 0.0) {
		colour = mix(horizon_color, top_color, pow(up, 0.5));
	} else {
		colour = mix(horizon_color, ground_color, clamp(-up * 5.0, 0.0, 1.0));
	}

	vec3 toward_light = vec3(0.0, 1.0, 0.0);
	if (LIGHT0_ENABLED) {
		toward_light = LIGHT0_DIRECTION;
		float facing = max(dot(d, toward_light), 0.0);
		colour += LIGHT0_COLOR * pow(facing, 6.0) * 0.25;
		float disc = smoothstep(1.0 - sun_size, 1.0 - sun_size * 0.6, facing);
		colour = mix(colour, LIGHT0_COLOR * 1.6 + vec3(0.2), disc * smoothstep(-0.02, 0.03, up));
	}

	if (stars > 0.0 && up > 0.0) {
		vec2 cell = floor(vec2(atan(d.x, d.z), asin(up)) * 220.0);
		float star = step(0.9975, sky_hash(cell));
		colour += vec3(star * stars * smoothstep(0.0, 0.3, up) * (0.6 + 0.4 * sky_hash(cell + 3.1)));
	}

	if (up > 0.0) {
		vec2 at = d.xz / (up + 0.12) * 0.6 + vec2(TIME * 0.004, TIME * 0.0015);
		float shape = sky_fbm(at);
		// Little cover means little cloud: the shape's lift shrinks with it, and none at all is none
		// (a "clear" sky at 0.14 was still a quarter cloud, mostly low down: M8).
		float cover = smoothstep(1.0 - cloud_cover - 0.08, 1.0 - cloud_cover + 0.12, shape + 0.25 * smoothstep(0.0, 0.5, cloud_cover));
		cover *= smoothstep(0.0, 0.08, cloud_cover);
		// Light from the sun's side: compare with a sample shifted toward it, in two flat-ish tones.
		float toward = sky_fbm(at + toward_light.xz * 0.08);
		float lit = smoothstep(-0.04, 0.06, toward - shape + 0.02);
		vec3 cloud = mix(cloud_shade, cloud_color, lit);
		colour = mix(colour, cloud, cover * smoothstep(0.0, 0.15, up) * 0.95);
	}
	COLOR = colour;
}
