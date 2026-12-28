shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// A slow ripple through the veins first, then a rush of fine threads in the same direction.
uniform float stroke;
uniform float direction;
uniform float rush;
uniform float strength;
uniform vec3 tint : source_color;

void fragment() {
	vec2 p = UV * vec2(25.5, 18.0);
	p.x *= direction;
	float z = p.y + 0.14 * sin(p.x * 1.3 + p.y) + 0.08 * sin(p.x * 2.8 - p.y);
	float vein = abs(fract(z / 3.0) - 0.5);
	float wave = fract((stroke - p.x - 1.7 * vein) * 0.27);
	float pulse = smoothstep(0.0, 0.08, wave) * exp(-wave * 6.0);
	float glow = (0.17 + pulse) * (exp(-vein * 48.0) + 0.36 * exp(-vein * 7.0));
	float row = floor(z * 6.0);
	float offset = fract(sin(row * 78.32) * 751.1);
	float trail = fract((stroke * (1.2 + offset) - p.x) * 0.16 + offset);
	float thread = exp(-abs(fract(z * 6.0) - 0.5) * 11.0);
	glow += rush * (0.04 + 1.15 * thread) * smoothstep(0.0, 0.10, trail) * exp(-trail * 7.0);
	vec2 edge = smoothstep(vec2(0.0), vec2(0.07), min(UV, 1.0 - UV));
	ALBEDO = tint * glow * edge.x * edge.y * strength;
	ALPHA = 1.0;
}
