shader_type spatial;
// A cask of bottled fire: red-washed staves, with the light showing through the gaps.
uniform vec3 wash : source_color = vec3(0.36, 0.085, 0.055);
uniform vec3 fire : source_color = vec3(1.0, 0.36, 0.08);
const float STAVES = 14.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float roll(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	float turn = atan(at.z, at.x) / TAU + 0.5;
	float stave = floor(turn * STAVES);
	float across = fract(turn * STAVES);
	float id = roll(stave + 3.0);
	bool top = abs(at.y) > 0.515 || length(at.xz) < 0.3;
	if (top) {
		// The lid: boards laid side by side.
		float board = (at.x + 0.5) * 6.0;
		across = fract(board);
		id = roll(floor(board) + 41.0);
	}
	float grain = 0.5 + 0.5 * sin((top ? at.x : turn * 3.0) * 210.0 + sin((top ? at.z : at.y) * 9.0 + id * 40.0) * 2.2 + id * 60.0);
	float gap = min(across, 1.0 - across);
	float seam = 1.0 - smoothstep(0.03, 0.07, gap);
	float middle = exp(-pow(at.y / 0.2, 2.0));
	float worn = smoothstep(0.55, 0.95, sin(at.y * 17.0 + id * 30.0) * 0.5 + 0.5 * grain);
	vec3 wood = mix(wash, vec3(0.17, 0.095, 0.05), 0.55 * worn) * (0.62 + 0.5 * id + 0.16 * grain);
	ALBEDO = wood * (1.0 - 0.85 * seam);
	ROUGHNESS = 0.82;
	float beat = 0.78 + 0.22 * sin(TIME * 2.6 + at.y * 5.0) * sin(TIME * 1.1);
	float leak = (top ? 0.25 : middle) * seam;
	// A burnt ring where the heat sits.
	float char_ring = top ? 0.0 : middle;
	ALBEDO *= 1.0 - 0.6 * char_ring;
	EMISSION = fire * beat * (3.2 * leak + 0.10 * char_ring * (0.4 + grain));
}
