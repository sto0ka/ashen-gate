shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Leaded quarries: small diamonds of old glass, most of them honey and smoke, some coloured.
uniform float strength = 1.0;
// Glass of mostly one colour, as in a tall chapel light.
uniform vec3 cast : source_color = vec3(1.0);
uniform float cast_mix = 0.0;

varying vec3 at;
varying flat vec3 lie;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lie = abs((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.31, 17.77))) * 9631.417);
}

void fragment() {
	vec2 p = vec2(lie.x > lie.z ? at.z : at.x, at.y);
	vec2 turn = vec2(p.x * 1.5 + p.y, p.x * 1.5 - p.y) * 3.4;
	vec2 cell = floor(turn);
	vec2 f = fract(turn) - 0.5;
	float wide = fwidth(turn.x) + fwidth(turn.y);
	float lead = smoothstep(0.42 - wide * 0.5, 0.47, max(abs(f.x), abs(f.y)));
	// Bars across, every half metre.
	float bar = 1.0 - smoothstep(0.018, 0.018 + fwidth(p.y) * 1.5, abs(fract(p.y * 1.7) - 0.5) / 1.7);
	float pick = hash(cell);
	vec3 pane = mix(vec3(0.95, 0.60, 0.27), vec3(0.78, 0.46, 0.20), hash(cell + 3.0));
	pane = mix(pane, vec3(0.62, 0.10, 0.07), step(0.80, pick));
	pane = mix(pane, vec3(0.10, 0.22, 0.44), step(0.88, pick));
	pane = mix(pane, vec3(0.14, 0.32, 0.16), step(0.95, pick));
	pane = mix(pane, cast * (0.45 + 0.9 * hash(cell + 7.0)), cast_mix * step(pick, 0.86));
	float swirl = 0.75 + 0.25 * sin(at.y * 7.0 + sin(p.x * 9.0) * 2.0 + pick * 20.0);
	float dark = max(lead, bar);
	ALBEDO = mix(pane * 0.25, vec3(0.02), dark);
	EMISSION = pane * swirl * (0.55 + 0.6 * hash(cell + 11.0)) * strength * (1.0 - dark);
	ROUGHNESS = 0.25;
	METALLIC = 0.0;
}
