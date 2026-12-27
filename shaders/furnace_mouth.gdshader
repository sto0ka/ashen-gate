shader_type spatial;
// Looking into a fire through an opening: coals heaped at the bottom, tongues above
// them, soot closing in from the edges. `size` is the width and height of the opening.
uniform vec2 size = vec2(1.8, 2.8);

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = at.xy / size + 0.5;
	vec2 p = at.xy * 2.2;
	float sway = noise(vec2(p.y * 0.8 - TIME * 1.1, 3.0)) - 0.5;
	float flame = noise(vec2(p.x * 1.6 + sway * 1.4, p.y * 0.75 - TIME * 1.7));
	flame = 0.6 * flame + 0.4 * noise(vec2(p.x * 3.7 - sway, p.y * 1.7 - TIME * 2.9));
	float rise = smoothstep(1.05, 0.05, uv.y + (0.5 - flame) * 0.9);
	// Coals, each with its own dark skin.
	vec2 heap = at.xy * vec2(4.2, 5.2);
	vec2 base = floor(heap);
	float near = 9.0;
	float next = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = base + vec2(float(x), float(y));
			float d = distance(heap, c + 0.15 + 0.7 * vec2(hash(c), hash(c + 17.0)));
			if (d < near) {
				next = near;
				near = d;
				id = hash(c + 5.0);
			} else {
				next = min(next, d);
			}
		}
	}
	// Bright between the lumps, some of them burning right through.
	float lump = (1.0 - smoothstep(0.0, 0.34, next - near)) * 0.9 + 0.45 * smoothstep(0.6, 1.0, id);
	float bed = smoothstep(0.34, 0.20, uv.y + 0.10 * noise(vec2(at.x * 3.0, 7.0)));
	float glow = mix(rise * (0.35 + 0.9 * flame), 0.10 + 0.85 * lump * (0.7 + 0.3 * sin(TIME * 1.3 + id * 30.0)) + 0.12 * noise(at.xy * 14.0), bed);
	vec2 edge = min(uv, 1.0 - uv) * size;
	glow *= smoothstep(0.0, 0.32, min(edge.x, edge.y) + 0.1 * noise(at.xy * 6.0));
	vec3 heat = mix(vec3(0.30, 0.018, 0.0), vec3(1.0, 0.26, 0.03), smoothstep(0.08, 0.55, glow));
	heat = mix(heat, vec3(1.0, 0.74, 0.34), smoothstep(0.55, 1.15, glow));
	ALBEDO = vec3(0.012);
	ROUGHNESS = 1.0;
	EMISSION = heat * (0.12 + 2.1 * glow);
}
