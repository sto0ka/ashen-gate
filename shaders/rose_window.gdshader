shader_type spatial;
// A round window of twelve petals round an open eye, for a disc one unit across its local xz.
render_mode shadows_disabled;

uniform float radius = 1.8;
uniform vec3 inner : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 petal : source_color = vec3(0.56, 0.30, 1.0);
uniform vec3 outer : source_color = vec3(0.20, 0.34, 0.95);
uniform float strength = 1.6;

varying vec2 at;

void vertex() {
	at = VERTEX.xz / radius;
}

float edge(float d, float width) {
	float soft = fwidth(d) + 0.004;
	return 1.0 - smoothstep(width - soft, width + soft, abs(d));
}

void fragment() {
	float r = length(at);
	float a = atan(at.y, at.x) / TAU * 12.0;
	float slice = abs(fract(a) - 0.5) * 2.0;     // 0 in the middle of a petal, 1 at its edge
	float across = (1.0 - slice) * r * TAU / 24.0; // distance to the nearest spoke
	float stone = 1.0 - smoothstep(0.018, 0.028, across);
	stone *= step(0.24, r) * step(r, 0.74);
	// Round heads where the petals meet the rim, and a ring of small lights beyond them.
	float head = length(vec2(slice * 0.74 * TAU / 24.0, r - 0.68));
	stone = max(stone, step(0.68, r) * smoothstep(0.145, 0.16, head) * step(r, 0.80));
	stone = max(stone, edge(r - 0.24, 0.03));
	stone = max(stone, edge(r - 0.80, 0.022));
	stone = max(stone, smoothstep(0.95, 0.965, r));
	float small = abs(fract(a * 2.0) - 0.5) * 2.0;
	stone = max(stone, step(0.80, r) * (1.0 - smoothstep(0.05, 0.09, 1.0 - small)));
	vec3 tone = r < 0.24 ? inner : (r < 0.80 ? mix(petal, petal * vec3(1.5, 0.7, 0.9), step(0.5, fract(floor(a) * 0.5))) : outer);
	// Quarries of slightly different glass, leaded together.
	vec2 pane = floor(vec2(a * 2.0, r * 13.0));
	float odd = fract(sin(dot(pane, vec2(12.9898, 78.233))) * 43758.5453);
	float lead = 1.0 - smoothstep(0.03, 0.07, min(fract(r * 13.0), 1.0 - fract(r * 13.0)));
	float light = (0.45 + 0.75 * odd) * (1.0 - 0.6 * lead) * mix(1.25, 0.7, r);
	light *= 0.94 + 0.06 * sin(TIME * 0.8);
	ALBEDO = mix(vec3(0.03), vec3(0.20, 0.21, 0.24), stone);
	ROUGHNESS = 0.7;
	EMISSION = tone * light * strength * (1.0 - stone);
}
