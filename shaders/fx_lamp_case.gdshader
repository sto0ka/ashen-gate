shader_type spatial;
// Drawn over a glowing box or drum: iron frame, sooty panes and a flame-shaped clear patch.
// The lamp's own material stays untouched, so dimming it still dims the lamp.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 half_size = vec3(0.2);
uniform bool round_case = false;
uniform bool open_below = false;

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX / half_size;
	facing = NORMAL;
}

float bar(float distance_to_edge, float width) {
	float soft = fwidth(distance_to_edge) + 0.004;
	return 1.0 - smoothstep(width - soft, width + soft, distance_to_edge);
}

void fragment() {
	vec3 side = abs(facing);
	bool lid = side.y > 0.8;
	float across;
	float iron;
	float up = at.y;
	if (lid) {
		float rim = round_case ? 1.0 - length(at.xz) : 1.0 - max(abs(at.x), abs(at.z));
		iron = facing.y > 0.0 || !open_below ? 1.0 : bar(rim, 0.16);
		across = 1.0 - rim;
		up = -0.2;
	} else {
		if (round_case) {
			float turn = fract(atan(at.z, at.x) / TAU * 6.0);
			iron = bar(min(turn, 1.0 - turn), 0.09);
			// The flame faces whoever looks at the lamp.
			across = clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0) * 1.15;
		} else {
			float u = side.x > side.z ? at.z : at.x;
			iron = max(bar(1.0 - abs(u), 0.15), bar(abs(u), 0.045));
			across = abs(u);
		}
		iron = max(iron, bar(1.0 - abs(at.y), 0.15));
	}
	// A teardrop, wide near the wick and drawn out above it.
	float h = up + 0.25;
	float reach = h > 0.0 ? h * 0.72 : h * 1.5;
	float heart = 1.0 - smoothstep(0.18, 1.0, length(vec2(across * 1.15, reach)));
	float soot = mix(0.80, 0.0, heart);
	soot = max(soot, smoothstep(0.35, 1.0, up) * 0.82);

	ALBEDO = mix(vec3(0.05, 0.025, 0.012), vec3(0.035, 0.03, 0.028), iron);
	METALLIC = iron * 0.6;
	ROUGHNESS = mix(0.25, 0.62, iron);
	SPECULAR = 0.4;
	ALPHA = max(soot, iron);
}
