shader_type canvas_item;
// Somebody in the lantern light. Those who are not coming are only a shape.
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float shown : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	vec4 s = texture(TEXTURE, UV);
	float side = smoothstep(1.05, 0.1, UV.x);
	vec3 lit = s.rgb * mix(vec3(0.34, 0.40, 0.48), vec3(1.25, 0.98, 0.70), side) * 1.12;
	// A thin edge of lantern light on the side it falls from.
	float edge = 0.0;
	for (float k = 0.6; k < 3.2; k += 0.6) {
		edge += (1.0 - texture(TEXTURE, UV - vec2(k, k * 0.45) * TEXTURE_PIXEL_SIZE).a) * 0.2;
	}
	vec3 shape = vec3(0.012, 0.018, 0.024) + vec3(0.40, 0.23, 0.10) * smoothstep(0.0, 1.0, edge) * (1.0 - 0.5 * UV.y);
	COLOR = vec4(mix(lit, shape, gone), s.a * smoothstep(1.0, 0.80, UV.y) * shown);
}
