shader_type spatial;
// A puff of cold breath: thick in the middle, gone at the rim.
render_mode unshaded, depth_draw_never, shadows_disabled;

uniform vec4 mist : source_color = vec4(0.88, 0.95, 1.0, 0.4);

void fragment() {
	float middle = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	ALBEDO = mist.rgb;
	ALPHA = mist.a * middle * middle * middle;
}
