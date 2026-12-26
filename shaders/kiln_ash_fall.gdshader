shader_type spatial;
// Ash pouring down a chute: torn strands that fall and thin out toward the edge.
render_mode blend_mix, unshaded, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 ash : source_color = vec4(0.42, 0.38, 0.46, 1.0);
uniform vec4 name_light : source_color = vec4(0.66, 0.54, 1.0, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9173.7);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = vec2(UV.x * 9.0, UV.y * 5.0 - TIME * 2.6);
	float strand = noise(p * vec2(1.0, 0.7)) * 0.65 + noise(p * vec2(3.0, 1.6)) * 0.35;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float mote = step(0.965, hash(floor(vec2(UV.x * 26.0, UV.y * 30.0 - TIME * 9.0))));
	ALBEDO = mix(ash.rgb * (0.5 + strand * 0.6), name_light.rgb, mote * 0.8);
	ALPHA = clamp(smoothstep(0.25, 0.85, strand) * face * 0.75 + mote * face * 0.6, 0.0, 0.85);
}
