shader_type spatial;
// Trodden shore: packed earth on the lanes, loose rippled sand off them, and a few damp hollows.
uniform vec3 low : source_color = vec3(0.45, 0.39, 0.30);
uniform vec3 high : source_color = vec3(0.665, 0.60, 0.485);

varying vec3 at;
varying vec3 up;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float ground(vec2 p) {
	float broad = noise(p * 0.35) * 0.6 + noise(p * 1.1) * 0.4;
	float ripple = sin(p.y * 9.0 + noise(p * 0.8) * 7.0) * 0.5 + 0.5;
	return broad * 0.55 + ripple * 0.10 * smoothstep(0.42, 0.62, broad) + noise(p * 6.0) * 0.10;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = at.xz;
	float broad = noise(p * 0.35) * 0.6 + noise(p * 1.1) * 0.4;
	float grain = noise(p * 38.0);
	float near = 1.0 - smoothstep(8.0, 26.0, -VERTEX.z);
	float damp = smoothstep(0.36, 0.20, broad);
	vec2 cell = floor(p * 3.2);
	vec2 spot = fract(p * 3.2) - 0.5 - (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 0.6;
	float pebble = step(0.80, hash(cell + 3.0)) * (1.0 - smoothstep(0.08, 0.13, length(spot * vec2(1.0, 1.3))));

	vec3 earth = mix(low, high, smoothstep(0.25, 0.7, broad));
	earth *= mix(1.0, 0.82 + grain * 0.36, near);
	earth = mix(earth, vec3(0.075, 0.06, 0.045), damp * 0.75);
	earth = mix(earth, vec3(0.23, 0.23, 0.22) * (0.7 + 0.6 * hash(cell + 11.0)), pebble);
	ALBEDO = earth;
	ROUGHNESS = mix(0.95, 0.34, damp * (1.0 - pebble));
	SPECULAR = mix(0.15, 0.45, damp);

	if (up.y > 0.7) {
		float h = ground(p) * 0.35 + pebble * 0.03;
		float step_x = ground(p + vec2(0.06, 0.0)) * 0.35 - h;
		float step_z = ground(p + vec2(0.0, 0.06)) * 0.35 - h;
		vec3 bent = normalize(vec3(-step_x / 0.06, 1.0, -step_z / 0.06) * vec3(near, 1.0, near));
		NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	}
}
