shader_type spatial;
// Frost creeping up a carriage window from the sill and in from the mullions.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float cover = 1.0;
uniform vec2 half_size = vec2(3.8, 0.9);
uniform vec4 rime : source_color = vec4(0.66, 0.80, 0.95, 1.0);

varying vec3 at;
varying float along;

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
	at = VERTEX;
	along = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	vec2 p = vec2(along, at.y + half_size.y);
	float post = abs(mod(along + 1.0, 4.0) - 2.0);
	float edge = min(p.y * 1.15, post * 0.95);
	// Ferns: thin ridges, bent by a slower noise.
	vec2 q = p + (vec2(noise(p * 3.1), noise(p * 3.1 + 7.0)) - 0.5) * 0.35;
	float ridge = noise(q * 2.6) * 0.65 + noise(q * 7.0) * 0.35;
	// Needles fan out in patches that each lean their own way.
	float lean = floor(noise(p * 1.9) * 5.0) * 0.63;
	vec2 needle = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * q;
	float fine = noise(needle * vec2(42.0, 5.0)) * 0.6 + noise(needle.yx * vec2(60.0, 9.0)) * 0.4;
	float reach = cover * 0.95 + (ridge - 0.5) * 0.75 + (fine - 0.5) * 0.3;
	float body = smoothstep(0.0, 0.7, reach - edge);
	float veins = pow(fine, 3.0) * 0.9 + ridge * 0.12;
	float top = 1.0 - smoothstep(half_size.y * 1.7, half_size.y * 2.0, p.y);
	ALPHA = clamp(body * (0.42 + veins), 0.0, 0.8) * top * smoothstep(0.0, 0.15, cover);
	ALBEDO = rime.rgb * (0.42 + veins * 0.75);
}
