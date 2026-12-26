shader_type spatial;
// Clear ice with cloud and cracks frozen into it. What is inside stays visible.
render_mode blend_mix, depth_draw_opaque, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.45, 0.72, 0.88, 1.0);

varying vec3 at;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(41.3, 289.1, 113.7))) * 9173.7);
}

float noise(vec3 p) {
	vec3 c = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(c), hash(c + vec3(1, 0, 0)), f.x), mix(hash(c + vec3(0, 1, 0)), hash(c + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(c + vec3(0, 0, 1)), hash(c + vec3(1, 0, 1)), f.x), mix(hash(c + vec3(0, 1, 1)), hash(c + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 look = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 deep = at - look * 0.16;
	float cloud = noise(deep * vec3(3.0, 1.6, 3.0)) * 0.7 + noise(deep * 8.0) * 0.3;
	float crack = 1.0 - smoothstep(0.0, 0.014, abs(noise(deep * vec3(2.2, 1.5, 2.2) + 4.0) - 0.5));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = mix(tint.rgb * 0.5, vec3(0.86, 0.94, 1.0), cloud * 0.3 + crack * 0.35);
	ALPHA = clamp(0.12 + cloud * 0.22 + crack * 0.25 + rim * 0.4, 0.0, 0.85);
	ROUGHNESS = 0.08 + cloud * 0.25;
	SPECULAR = 0.7;
	EMISSION = tint.rgb * (rim * 0.10 + crack * 0.08);
	NORMAL_MAP = vec3(0.5 + (noise(at * 11.0) - 0.5) * 0.25, 0.5 + (noise(at * 11.0 + 9.0) - 0.5) * 0.25, 1.0);
}
