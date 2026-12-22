shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform float surge : hint_range(0.0, 1.0) = 0.0;
uniform float frost_mix : hint_range(0.0, 1.0) = 0.0;

varying vec2 world_xz;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_xz = wp.xz;
	float wave = sin(wp.x * 1.15 + TIME * (1.2 + surge * 2.1)) * cos(wp.z * 0.95 - TIME * (0.9 + surge * 1.6));
	VERTEX.y += wave * (0.03 + 0.065 * surge) * (1.0 - frost_mix * 0.92);
}

void fragment() {
	float t = TIME * (0.45 + 0.55 * surge) * (1.0 - frost_mix * 0.85);
	vec2 p = world_xz * 0.62;
	float r1 = sin(p.x * 1.7 + sin(p.y * 1.3 + t)) * cos(p.y * 1.5 - t * 1.1);
	float r2 = sin(p.x * 3.1 - t * 1.4) * sin(p.y * 2.8 + t * 0.9);
	float crest = pow(clamp(1.0 - abs(r1 + r2 * 0.45), 0.0, 1.0), 6.0);
	float frost_vein = pow(clamp(1.0 - abs(sin(p.x * 4.2 + p.y * 3.6) * cos(p.x * 2.7 - p.y * 4.1)), 0.0, 1.0), 5.0);

	vec3 calm_col = vec3(0.03, 0.11, 0.14);
	vec3 warn_col = vec3(0.11, 0.14, 0.13);
	vec3 rise_col = vec3(0.08, 0.13, 0.24);
	vec3 water_base = mix(calm_col, warn_col, clamp(surge * 2.0, 0.0, 1.0));
	water_base = mix(water_base, rise_col, clamp((surge - 0.5) * 2.0, 0.0, 1.0));
	vec3 foam = mix(vec3(0.24, 0.62, 0.68), vec3(0.58, 0.78, 0.98), surge);
	vec3 brine = water_base + foam * crest * (0.24 + 0.46 * surge);

	vec3 ice_col = vec3(0.42, 0.82, 0.95) + vec3(0.32, 0.42, 0.48) * frost_vein;
	ALBEDO = mix(brine, ice_col, frost_mix);
	ROUGHNESS = mix(0.18, 0.08, frost_mix);
	METALLIC = mix(0.12, 0.18, frost_mix);
	EMISSION = mix(foam * crest * (0.12 + 0.38 * surge), vec3(0.16, 0.48, 0.62) * (0.45 + 0.55 * frost_vein), frost_mix);
	ALPHA = mix(0.86, 0.94, frost_mix);
}
