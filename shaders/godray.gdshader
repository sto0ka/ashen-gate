shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 shaft_color : source_color = vec4(0.65, 0.78, 1.0, 0.22);

void fragment() {
	// The open cylinder's wall occupies the upper half of its UV atlas.
	float depth = UV.y * 2.0;
	float edge = abs(dot(normalize(NORMAL), VIEW));
	float fade = smoothstep(0.0, .09, depth) * (1.0 - smoothstep(.04, 1.0, depth));
	// Uneven panes split the light along its length. Integer frequencies
	// keep the bands continuous at the seam, even viewed from inside.
	float angle = UV.x * 6.283185;
	float panes = .72 + .17 * cos(5.0 * angle) + .11 * cos(13.0 * angle + .7);
	ALBEDO = shaft_color.rgb;
	ALPHA = shaft_color.a * edge * edge * fade * panes * .64;
}
