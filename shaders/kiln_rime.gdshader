shader_type spatial;
// Hoarfrost on a cold wall: thick along the foot and in patches, brick showing through between.
render_mode blend_mix, depth_draw_never, shadows_disabled, cull_back;

uniform vec4 rime : source_color = vec4(0.62, 0.78, 0.92, 1.0);
uniform float floor_y = 0.0;
uniform float tall = 7.5;

varying vec3 at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9173.7);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(at.x + at.z, at.y);
	float up = clamp((at.y - floor_y) / tall, 0.0, 1.0);
	float cloud = noise(p * 0.55) * 0.6 + noise(p * 1.7) * 0.3 + noise(p * 5.0) * 0.1;
	float lean = floor(noise(p * 1.1) * 5.0) * 0.63;
	vec2 needle = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * p;
	float fine = noise(needle * vec2(44.0, 7.0)) * 0.6 + noise(needle.yx * vec2(60.0, 11.0)) * 0.4;
	float body = smoothstep(0.28, 0.85, cloud + (1.0 - up) * 0.55 - up * 0.30);
	// Frost settles first in the joints of the courses.
	float joint = 1.0 - smoothstep(0.0, 0.09, abs(fract(p.y / 0.62) - 0.5) - 0.41);
	ALPHA = clamp(body * (0.16 + 0.55 * mix(0.32, pow(fine, 2.0), 0.35)) + body * (1.0 - joint) * 0.10, 0.0, 0.62);
	ALBEDO = rime.rgb * (0.72 + 0.2 * fine);
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
}
