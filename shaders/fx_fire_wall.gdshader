shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// A long low wall of fire: ragged tongues that climb, thin out and tear off.

uniform float width_m = 21.0;
uniform float height_m = 2.4;
uniform float seed = 0.0;
uniform float u_time = 0.0;
uniform float motion_scale = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.54 + noise(p * 2.1 + 7.3) * 0.29 + noise(p * 4.3 + 19.1) * 0.17;
}

void fragment() {
	float t = u_time * motion_scale;
	vec2 p = vec2(UV.x * width_m + seed * 13.7, (1.0 - UV.y) * height_m);
	float y = 1.0 - UV.y;
	// Tongues lean and wander, faster the higher they get.
	float lean = (fbm(vec2(p.x * 0.7, p.y * 0.8 - t * 1.6)) - 0.5) * 1.1 * y;
	float body = fbm(vec2((p.x + lean) * 1.9, p.y * 1.15 - t * 3.1));
	float tall = 0.45 + 0.62 * noise(vec2(p.x * 0.85, t * 0.9 + seed));
	float heat = body + 0.52 - y / tall * 0.98;
	heat *= smoothstep(0.0, 0.03, UV.x) * smoothstep(0.0, 0.03, 1.0 - UV.x);
	float a = smoothstep(0.30, 0.50, heat);
	vec3 deep = vec3(0.36, 0.035, 0.008);
	vec3 mid = vec3(0.80, 0.15, 0.012);
	vec3 hot = vec3(1.0, 0.43, 0.09);
	vec3 col = mix(deep, mid, smoothstep(0.34, 0.62, heat));
	col = mix(col, hot, smoothstep(0.74, 1.25, heat));
	ALBEDO = col * 1.1;
	ALPHA = a * 0.9 * (1.0 - smoothstep(0.82, 1.0, y));
}
