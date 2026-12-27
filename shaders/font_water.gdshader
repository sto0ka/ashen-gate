shader_type spatial;
// Healing water in a stone bowl: dark in the depth, with light that crawls over the
// bottom and rings that travel out from the middle. Local space, radius 1.
uniform vec3 deep : source_color = vec3(0.008, 0.07, 0.10);
uniform vec3 light : source_color = vec3(0.30, 0.86, 0.94);

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float web(vec2 p, float t) {
	float v = 0.0;
	for (int i = 0; i < 3; i++) {
		p += vec2(sin(p.y * 1.7 + t), cos(p.x * 1.5 - t * 0.8)) * 0.42;
		v += abs(sin(p.x * 1.9 + p.y * 1.3 + t * 0.6));
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 1.35;
	}
	return pow(1.0 - clamp(v / 3.0, 0.0, 1.0), 3.0);
}

void fragment() {
	vec3 look = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	// The bottom lies a hand below the surface and slides as the eye moves.
	vec2 bed = at.xz - look.xz / max(look.y, 0.3) * 0.22;
	float r = length(at.xz);
	float rings = sin(r * 26.0 - TIME * 2.1) * exp(-r * 1.6);
	vec3 n = normalize(vec3(at.x * rings * 0.35, 1.0, at.z * rings * 0.35));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float caustic = web(bed * 4.2, TIME * 0.5);
	float well = smoothstep(1.0, 0.15, length(bed));
	float rim = smoothstep(0.86, 1.0, r);
	ALBEDO = deep;
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
	EMISSION = light * (0.10 + 0.34 * well + 2.6 * caustic * (0.35 + well) + 0.55 * rim + 0.10 * rings);
}
