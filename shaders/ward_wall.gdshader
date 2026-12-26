shader_type spatial;
// The Hospital of the Graft: glazed tile, a dark moulding, limewash over brick.
render_mode cull_back;

uniform vec3 glaze : source_color = vec3(0.47, 0.56, 0.49);
uniform vec3 trim : source_color = vec3(0.10, 0.20, 0.17);
uniform vec3 lime : source_color = vec3(0.56, 0.55, 0.48);
uniform float dado = 1.55;

varying vec3 at;
varying vec3 out_way;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9173.7);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.3 + 7.1) * 0.3 + noise(p * 5.1 + 3.7) * 0.15;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = abs(out_way.x) > 0.5 ? vec2(at.z, at.y) : abs(out_way.z) > 0.5 ? vec2(at.x, at.y) : at.xz + vec2(0.0, 3.0);
	float far = smoothstep(9.0, 26.0, length(VERTEX));
	float damp = cloud(p * vec2(0.55, 0.4));
	// Brick under everything.
	vec2 b = vec2(p.x + 0.13 * mod(floor(p.y / 0.085), 2.0), p.y) / vec2(0.26, 0.085);
	vec2 e = min(fract(b), 1.0 - fract(b)) * vec2(0.26, 0.085);
	float joint = 1.0 - smoothstep(0.004, 0.010, min(e.x, e.y));
	vec3 brick = mix(vec3(0.20, 0.10, 0.07), vec3(0.34, 0.18, 0.12), hash(floor(b)));
	brick = mix(brick, vec3(0.26, 0.24, 0.21), joint * (1.0 - far));
	// Limewash, grey runs from the top, peeled in patches.
	float run = noise(vec2(p.x * 3.4, p.y * 0.18)) * smoothstep(1.4, 7.0, p.y);
	vec3 wash = lime * (0.74 + 0.36 * cloud(p * 1.9));
	wash = mix(wash, wash * vec3(0.42, 0.50, 0.46), clamp(run * 0.75 + smoothstep(0.52, 0.85, damp) * 0.6, 0.0, 0.85));
	float edge = cloud(p * 1.35 + 11.0);
	float peel = smoothstep(0.62, 0.635, edge);
	float lip = smoothstep(0.590, 0.62, edge) * (1.0 - peel);
	vec3 upper = mix(wash * (1.0 - lip * 0.35), brick, peel);
	// Tiles.
	vec2 t = p / 0.152;
	vec2 id = floor(t);
	vec2 g = min(fract(t), 1.0 - fract(t)) * 0.152;
	float grout = 1.0 - smoothstep(0.0025, 0.0055, min(g.x, g.y));
	float gone = step(0.955, hash(id + 3.0)) + step(0.80, hash(id + 9.0)) * step(0.60, cloud(p * 0.9 + 4.0));
	gone = clamp(gone, 0.0, 1.0);
	float craze = 1.0 - smoothstep(0.0, 0.05, abs(noise(p * 21.0 + hash(id) * 40.0) - 0.5));
	vec3 tile = glaze * (0.80 + 0.30 * hash(id)) * (1.0 - craze * 0.10 * (1.0 - far));
	tile = mix(tile, tile * vec3(0.62, 0.55, 0.42), smoothstep(0.45, 0.75, damp) * 0.6 + smoothstep(0.35, 0.0, p.y) * 0.5);
	vec3 lower = mix(tile, vec3(0.13, 0.14, 0.12), grout * mix(1.0, 0.25, far));
	lower = mix(lower, vec3(0.21, 0.20, 0.17) * (0.8 + 0.4 * noise(p * 30.0)), gone);
	// A dark glazed rail closes the tiling, one more runs along the floor.
	float rail = step(dado - 0.02, p.y) * step(p.y, dado + 0.09);
	float low = step(p.y, dado) * step(-0.5, p.y);
	float foot = step(p.y, 0.20) * low;
	float shine = low * (1.0 - gone) * (1.0 - grout);
	ALBEDO = mix(upper, lower, low);
	ALBEDO = mix(ALBEDO, trim * (0.85 + 0.3 * hash(vec2(floor(p.x / 0.30), 1.0))), max(rail, foot));
	shine = max(shine, max(rail, foot));
	ROUGHNESS = mix(0.95, 0.30 + 0.25 * damp, shine);
	SPECULAR = mix(0.2, 0.55, shine);
	// The moulding is round, the tiles sit a little proud.
	float bend = rail * ((p.y - dado - 0.035) / 0.055) * 0.7;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(NORMAL + up * bend + up * (hash(id) - 0.5) * 0.05 * low);
}
