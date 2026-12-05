// The painterly look, shared by every material in the world (painterly.gdshader for buildings and
// props, painterly_foliage.gdshader for plants): soft wrapped light in a few gently blended bands, no
// shine, no outlines, and a faint mottling in world space, like paint laid on unevenly.
// The weather reaches every material through global uniforms (project.godot, set by atmosphere.gd).

global uniform float wetness;

uniform float wrap = 0.4;           // light wraps round the shadow side: softer, flatter forms
uniform float bands = 3.0;          // how many steps of light
uniform float band_softness = 0.6;  // 0: hard steps (cartoon), 1: smooth
uniform float mottle = 0.12;        // how uneven the paint is

varying vec3 world_position;

// A hash without sin(), which loses precision far from the origin and makes blocks.
float painterly_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float painterly_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(painterly_hash(i), painterly_hash(i + vec2(1.0, 0.0)), u.x),
			mix(painterly_hash(i + vec2(0.0, 1.0)), painterly_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// The colour as painted: mottled, and darker when wet.
vec3 painterly_colour(vec3 colour, vec3 at) {
	float n = painterly_noise(at.xz * 0.45 + at.y * 0.3) * 0.6 + painterly_noise(at.xy * 1.7 + at.z * 1.1) * 0.4;
	float broad = painterly_noise(at.xz * 0.06 + 7.0);  // big patches, for wide flat things like the ground
	colour *= (1.0 + (n - 0.5) * 2.0 * mottle) * (1.0 + (broad - 0.5) * 0.35);
	return colour * mix(1.0, 0.78, wetness);
}

float painterly_ramp(float x) {
	float scaled = x * bands;
	float step_low = floor(scaled);
	float within = scaled - step_low;
	float width = max(band_softness, 0.001) * 0.5;
	return (step_low + smoothstep(0.5 - width, 0.5 + width, within)) / bands;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrapped = clamp((facing + wrap) / (1.0 + wrap), 0.0, 1.0);
	float lit = painterly_ramp(wrapped * ATTENUATION);
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
	if (wetness > 0.0) {
		// Wet things catch a soft sheen, nothing sharper.
		vec3 halfway = normalize(LIGHT + VIEW);
		float sheen = pow(max(dot(NORMAL, halfway), 0.0), 24.0) * wetness * 0.25 * ATTENUATION;
		SPECULAR_LIGHT += sheen * LIGHT_COLOR / PI;
	}
}
