shader_type spatial;
// Tall shore reeds. COLOR.r marks a plumed stem, COLOR.g varies the straw, UV.y runs down the stem.
render_mode cull_disabled, diffuse_lambert_wrap;

uniform vec3 stalk : source_color = vec3(0.24, 0.22, 0.07);
uniform vec3 blade : source_color = vec3(0.42, 0.36, 0.11);
uniform vec3 plume : source_color = vec3(0.80, 0.66, 0.40);

// Beds that bend in gusts: INSTANCE_CUSTOM holds lean, phase and height over width.
uniform float swing = 0.0;
uniform float clock = 0.0;

varying vec3 tone;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float height = 1.0 - UV.y;
	VERTEX.x += sin(TIME * 1.7 + at.x * 0.7 + at.z * 0.5 + COLOR.g * 3.0) * 0.045 * height * height;
	if (INSTANCE_CUSTOM.b > 0.0) {
		float bend = INSTANCE_CUSTOM.r + sin(clock * 2.2 + INSTANCE_CUSTOM.g) * swing;
		VERTEX.xy = vec2(cos(bend) * VERTEX.x - sin(bend) * INSTANCE_CUSTOM.b * VERTEX.y, sin(bend) / INSTANCE_CUSTOM.b * VERTEX.x + cos(bend) * VERTEX.y);
	}
	tone = COLOR.rgb;
}

void fragment() {
	float height = 1.0 - UV.y;
	float across = UV.x * 2.0 - 1.0;
	float width = abs(across);
	float edge;
	vec3 paint;
	if (tone.r > 0.5) {
		float along = clamp((height - 0.66) / 0.34, 0.0, 1.0);
		// Hairs of uneven length, combed upwards from the stem.
		float hair = height * 210.0 - width * 26.0;
		float strand = mix(fract(sin(floor(hair) * 91.7 + tone.g * 40.0) * 4375.5), fract(sin(floor(hair * 0.31 + sign(across) * 0.5) * 47.3) * 917.5), 0.45);
		float head = sin(pow(along, 0.66) * 3.14159) * (0.36 + 0.62 * strand);
		edge = max(0.07, head * step(0.66, height));
		paint = mix(stalk, plume * mix(0.62, 1.02, strand) * mix(1.0, 0.82, width), smoothstep(0.62, 0.72, height));
	} else {
		edge = 1.0 - pow(height, 2.2);
		paint = mix(stalk, blade, height) * (1.0 - 0.28 * smoothstep(0.35, 0.0, width));
	}
	// Stems right in front of the eye part, so hiding in the reeds never blinds the player.
	float near = smoothstep(0.55, 1.5, length(VERTEX));
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (width > edge || dither > near) {
		discard;
	}
	ALBEDO = paint * mix(0.75, 1.18, tone.g);
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.65));
	BACKLIGHT = ALBEDO * 0.45;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
