shader_type spatial;
// Light hanging in dusty air: a searchlight's cone, or a flat shaft below a window.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 glow : source_color = vec3(1.0, 0.42, 0.3);
uniform float strength = 0.3;
uniform bool cone = true;

void fragment() {
	// The wall of a cylinder fills the upper half of its own UVs.
	float down = cone ? UV.y * 2.0 : UV.y;
	float edge = cone ? pow(abs(dot(normalize(NORMAL), VIEW)) + 0.0001, 1.7) : pow(max(sin(UV.x * PI), 0.0), 1.4);
	float fade = smoothstep(0.0, 0.05, down) * pow(max(1.0 - down, 0.0), 1.5);
	float drift = 0.8 + 0.2 * sin(UV.x * (cone ? 18.849556 : 21.0) + TIME * 0.23) * sin(down * 5.0 - TIME * 0.31);
	ALBEDO = glow;
	ALPHA = strength * edge * fade * drift;
}
