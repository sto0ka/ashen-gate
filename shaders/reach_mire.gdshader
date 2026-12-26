shader_type spatial;
// The mire vortex: threads of light winding into a sink, and a thin column of mist above it.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.3, 0.88, 0.77, 0.5);
uniform float radius = 4.0;
uniform float tall = 0.0;
uniform float spin = 0.6;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float strength = tint.a;
	if (tall > 0.0) {
		float h = at.y / tall + 0.5;
		float turn = atan(at.z, at.x);
		float wisp = sin(turn * 3.0 + h * 9.0 - TIME * spin * 4.0) * 0.5 + 0.5;
		wisp *= sin(turn * 5.0 - h * 14.0 - TIME * spin * 2.7) * 0.5 + 0.5;
		float face = abs(dot(NORMAL, VIEW));
		ALPHA = strength * 1.1 * wisp * smoothstep(0.0, 0.55, face) * smoothstep(0.0, 0.18, h) * (1.0 - smoothstep(0.45, 1.0, h));
		ALBEDO = tint.rgb * (0.8 + 0.7 * wisp);
	} else {
		float r = length(at.xz) / radius;
		float turn = atan(at.z, at.x);
		float swirl = sin(turn * 5.0 + log(r + 0.06) * 7.0 + TIME * spin * 2.4) * 0.5 + 0.5;
		float thread = pow(swirl, 9.0) * smoothstep(0.10, 0.4, r);
		float rim = 1.0 - smoothstep(0.0, 0.022 + fwidth(r), abs(r - 0.965));
		float sink = 1.0 - smoothstep(0.0, 0.55, r);
		ALPHA = clamp(strength * (thread * 0.75 * (1.0 - r * 0.45) + rim * 1.2 + 0.05) + sink * 0.55, 0.0, 0.92) * (1.0 - smoothstep(0.98, 1.0, r));
		ALBEDO = mix(tint.rgb * (0.75 + thread * 0.8), vec3(0.012, 0.03, 0.03), sink * (1.0 - thread));
	}
}
