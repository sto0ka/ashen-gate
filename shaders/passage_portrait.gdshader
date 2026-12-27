shader_type canvas_item;
// Somebody in the lantern light. Those who are not coming are only a shape.
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float shown : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	vec4 s = texture(TEXTURE, UV);
	float side = smoothstep(1.05, 0.1, UV.x);
	vec3 lit = s.rgb * mix(vec3(0.34, 0.40, 0.48), vec3(1.25, 0.98, 0.70), side) * 1.12;
	// A thin edge of lantern light on the side it falls from.
	float edge = s.a - texture(TEXTURE, UV - vec2(5.0, 2.0) * TEXTURE_PIXEL_SIZE).a;
	vec3 shape = vec3(0.012, 0.018, 0.024) + vec3(0.62, 0.36, 0.16) * smoothstep(0.1, 0.9, edge);
	COLOR = vec4(mix(lit, shape, gone), s.a * smoothstep(1.0, 0.80, UV.y) * shown);
}
