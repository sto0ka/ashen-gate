shader_type spatial;
// Sprigs of leaves on flat cards. The normals point out of the crown, so it lights as one soft mass.
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D sprig : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 leaf : source_color = vec3(0.6, 0.7, 0.8);
uniform vec3 shade : source_color = vec3(0.2, 0.25, 0.35);
uniform float sway = 0.05;
uniform float glow = 0.0;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.1 + at.x * 0.6 + at.z * 0.4) + 0.4 * sin(TIME * 2.7 + at.y * 2.1 + at.x);
	VERTEX.x += gust * sway * COLOR.a;
	VERTEX.y += gust * sway * 0.35 * COLOR.a;
}

void fragment() {
	vec4 card = texture(sprig, UV);
	ALPHA = card.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// COLOR.r is how far out the card sits, COLOR.g varies leaf by leaf.
	vec3 tone = mix(shade, leaf, COLOR.r) * mix(0.72, 1.15, COLOR.g);
	ALBEDO = tone * card.rgb;
	ROUGHNESS = 0.74;
	SPECULAR = 0.25;
	BACKLIGHT = tone * 0.35;
	EMISSION = leaf * card.rgb * glow * COLOR.r;
}
