shader_type spatial;
render_mode cull_disabled;
// Barrel tiles: rounded columns running down the slope, lapped in rows, no two fired alike.
uniform vec3 clay : source_color = vec3(0.33, 0.16, 0.10);

varying vec3 at;
varying vec3 lie;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lie = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 n = normalize(lie);
	vec3 across = normalize(cross(abs(n.y) > 0.999 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), n));
	vec3 down = cross(n, across);
	vec2 p = vec2(dot(at, across) / 0.24, dot(at, down) / 0.42);
	float column = floor(p.x);
	p.y += hash(vec2(column, 3.0)) * 0.22;
	vec2 cell = vec2(column, floor(p.y));
	vec2 f = fract(p) - vec2(0.5, 0.0);
	float seen = 1.0 - smoothstep(0.25, 0.9, length(fwidth(p)));
	float tone = hash(cell);
	float gutter = smoothstep(0.30, 0.5, abs(f.x)) * seen;
	float lap = (1.0 - smoothstep(0.0, 0.16, min(f.y, 1.0 - f.y))) * seen;
	vec3 colour = clay * (0.80 + tone * 0.38);
	colour = mix(colour, vec3(0.12, 0.13, 0.08), step(0.86, hash(cell + 7.0)) * 0.4);
	ALBEDO = colour * (1.0 - gutter * 0.72) * (1.0 - lap * 0.38);
	ROUGHNESS = 0.86;
	vec3 bend = across * f.x * 1.5 * seen * (1.0 - smoothstep(0.40, 0.5, abs(f.x)));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bend, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0));
	vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	if (dot(eye, n.y < 0.0 ? -n : n) < 0.0) {
		// From below it is boards on rafters, not the backs of tiles.
		vec2 b = vec2(dot(at, across), dot(at, down));
		float board = floor(b.y / 0.21);
		float gap = 1.0 - smoothstep(0.01, 0.03 + fwidth(b.y), abs(fract(b.y / 0.21) - 0.5) * -0.21 + 0.105);
		float beam = 1.0 - smoothstep(0.08, 0.085 + fwidth(b.x), abs(fract(b.x / 1.3) - 0.5) * 1.3);
		vec3 wood = vec3(0.115, 0.072, 0.045) * (0.7 + 0.6 * hash(vec2(board, floor(b.x / 2.6 + board * 0.37))));
		wood *= 0.9 + 0.2 * hash(vec2(floor(b.y * 90.0), floor(b.x * 3.0))) * seen;
		ALBEDO = mix(wood * (1.0 - gap * 0.75), vec3(0.06, 0.038, 0.025), beam);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
	}
}
