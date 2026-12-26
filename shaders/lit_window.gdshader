shader_type spatial;
// A lit room behind leaded glass, for the thin boxes that stand in for windows.
// Each window takes its own curtain, lamp height and warmth from where it stands.
render_mode shadows_disabled;

uniform vec3 glow : source_color = vec3(1.0, 0.56, 0.24);
uniform float strength = 1.5;
uniform bool leaded = false;

varying flat float seed;

void vertex() {
	seed = fract(sin(dot(floor(MODEL_MATRIX[3].xyz * 4.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float line(float d, float width) {
	float soft = fwidth(d) + 0.003;
	return 1.0 - smoothstep(width - soft, width + soft, abs(d));
}

void fragment() {
	// BoxMesh lays its six faces out three by two.
	vec2 at = fract(UV * vec2(3.0, 2.0));
	vec2 middle = at - vec2(0.5);
	float bars;
	if (leaded) {
		vec2 turn = vec2(middle.x * 1.2 + middle.y * 2.6, middle.x * 1.2 - middle.y * 2.6) * 2.6;
		vec2 cell = fract(turn) - 0.5;
		bars = max(line(cell.x, 0.05), line(cell.y, 0.05));
	} else {
		vec2 cell = vec2(fract(at.x * 2.0) - 0.5, fract(at.y * 3.0) - 0.5);
		bars = max(line(0.5 - abs(cell.x), 0.035), line(0.5 - abs(cell.y), 0.035));
	}
	float rim = min(min(at.x, 1.0 - at.x) * 0.62, min(at.y, 1.0 - at.y));
	bars = max(bars, 1.0 - smoothstep(0.03, 0.045, rim));
	// The lamp sits low in the room; curtains hang to either side.
	float lamp = 1.0 - smoothstep(0.05, 0.85, length((at - vec2(0.3 + 0.4 * seed, 0.66)) * vec2(0.8, 1.0)));
	float cloth = smoothstep(0.17 + 0.16 * seed, 0.34 + 0.12 * seed, abs(middle.x) + 0.1 * (1.0 - at.y));
	float pleat = 0.75 + 0.25 * sin(at.x * 60.0 + seed * 9.0);
	float light = mix(0.30 + 0.95 * lamp, 0.24 * pleat, cloth * 0.85);
	light *= 0.93 + 0.07 * sin(TIME * (1.7 + seed) + seed * 40.0);
	vec3 tone = mix(glow, glow * vec3(1.0, 1.25, 1.55), lamp * 0.45);
	ALBEDO = mix(vec3(0.05, 0.035, 0.03), vec3(0.03, 0.03, 0.035), bars);
	ROUGHNESS = mix(0.25, 0.7, bars);
	EMISSION = tone * light * strength * (1.0 - bars) * (0.72 + 0.5 * fract(seed * 7.0));
}
