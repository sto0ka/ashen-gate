shader_type spatial;
// A sentry's searchlight: soft along its sides, brightest at the lamp, with a clear pool where it lands.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 beam : source_color = vec4(0.9, 0.96, 1.0, 0.3);
// Off for a beam that ends in the air: no pool, and its narrow end is the bottom of the mesh.
uniform bool pool = true;

void fragment() {
	ALBEDO = beam.rgb;
	if (UV.y > 0.5) {
		// The two end discs sit side by side in the lower half of a cylinder's UVs.
		float out_from = length(UV - vec2(UV.x > 0.5 ? 0.75 : 0.25, 0.75)) * 4.0;
		ALPHA = beam.a * (0.35 + 0.65 * smoothstep(0.5, 0.95, out_from)) * (1.0 - smoothstep(0.97, 1.0, out_from)) * float(pool);
	} else {
		float down = pool ? UV.y * 2.0 : 1.0 - UV.y * 2.0;
		float edge = pow(abs(dot(normalize(NORMAL), VIEW)) + 0.0001, 1.5);
		float drift = 0.85 + 0.15 * sin(UV.x * 18.849556 + TIME * 0.4) * sin(down * 6.0 - TIME * 0.5);
		ALPHA = beam.a * edge * (pool ? mix(1.0, 0.42, smoothstep(0.0, 0.7, down)) : mix(1.0, 0.12, pow(down, 0.7))) * drift;
	}
}
