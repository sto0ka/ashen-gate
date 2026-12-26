shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec3 glass_tint : source_color = vec3(0.95, 0.62, 0.24);
uniform float motion_scale = 1.0;

varying float v_phase;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_phase = wp.x * 2.3 + wp.z * 1.9;
}

void fragment() {
	// Cylinder side UV.y occupies the upper half (0..0.5) on CylinderMesh.
	float h = clamp(UV.y * 2.0, 0.0, 1.0);
	// Six vertical leaded pane seams matching the hexagonal cage.
	float pane_pos = abs(fract(UV.x * 6.0) - 0.5);
	float lead = smoothstep(0.42, 0.48, pane_pos);
	// Soot accumulation near top hood and bottom oil pan.
	float soot = smoothstep(0.22, 0.0, h) * 0.72 + smoothstep(0.76, 1.0, h) * 0.58;
	// Warm glow strongest around the flame's belly, gently synced to flame phase.
	float flick = 0.92 + 0.08 * (
		sin(TIME * 3.8 * motion_scale + v_phase) * 0.6 +
		sin(TIME * 6.7 * motion_scale + v_phase * 1.7) * 0.4
	);
	float belly = exp(-pow((h - 0.48) * 2.6, 2.0));
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.5);

	vec3 soot_col = vec3(0.08, 0.06, 0.05);
	vec3 glass_col = mix(glass_tint * 0.48, soot_col, clamp(soot, 0.0, 0.85));
	glass_col = mix(glass_col, vec3(0.06, 0.05, 0.05), lead);

	ALBEDO = glass_col;
	ROUGHNESS = mix(0.16, 0.72, clamp(soot + lead, 0.0, 1.0));
	METALLIC = lead * 0.55;
	SPECULAR = 0.72;
	// Warm internal scatter through smoked glass without blowing out to white.
	float glow = belly * (1.0 - soot * 0.74) * (1.0 - lead) * flick;
	EMISSION = glass_tint * (0.42 + 0.58 * glow) * (1.0 - lead);
	// Translucent center so the inner sculpted flame reads clearly through the glass.
	float glass_alpha = mix(0.30, 0.68, fresnel) + soot * 0.24;
	ALPHA = clamp(mix(glass_alpha, 0.92, lead), 0.0, 0.95);
}
