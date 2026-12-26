shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Mode 0.0: Brass tide gauge sight-glass column (meniscus fill + subtle capillary rise)
// Mode 1.0: Updraft telltale pennant / well-rim brine sheen (gentle flutter + rising surge threads)
uniform float mode : hint_range(0.0, 1.0) = 0.0;
uniform float phase_mix : hint_range(0.0, 1.0) = 0.0;
uniform float fill_level : hint_range(0.0, 1.0) = 0.18;
uniform float reduced_fx : hint_range(0.0, 1.0) = 0.0;
uniform float reduced_motion : hint_range(0.0, 1.0) = 0.0;
uniform vec3 accent_color : source_color = vec3(0.48, 0.91, 1.0);

varying vec3 local_pos;
varying vec3 world_pos;

void vertex() {
	local_pos = VERTEX;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_pos = wp;
	if (mode > 0.5) {
		float motion_scale = mix(1.0, 0.22, max(reduced_motion, reduced_fx * 0.75));
		float freq = mix(2.2, 6.4, phase_mix);
		float amp = mix(0.008, 0.048, phase_mix) * motion_scale;
		float tip = clamp(UV.y, 0.0, 1.0);
		float wave = sin(TIME * freq + wp.x * 2.1 + wp.z * 1.9 + tip * 5.0);
		VERTEX.x += wave * amp * tip;
		VERTEX.z += cos(TIME * (freq * 0.83) - wp.z * 2.4 + tip * 4.2) * amp * 0.7 * tip;
	}
}

void fragment() {
	float speed = mix(1.0, 0.28, max(reduced_fx, reduced_motion * 0.75));
	float t = TIME * speed;
	vec3 calm_col = vec3(0.11, 0.24, 0.30);
	vec3 warn_col = vec3(0.95, 0.66, 0.28);
	vec3 rise_col = accent_color;

	vec3 phase_col = mix(calm_col, warn_col, clamp(phase_mix * 2.0, 0.0, 1.0));
	phase_col = mix(phase_col, rise_col, clamp((phase_mix - 0.5) * 2.0, 0.0, 1.0));

	float warn_band = 1.0 - abs(phase_mix * 2.0 - 1.0);
	float pulse = 0.5 + 0.5 * sin(t * mix(2.2, 5.2, warn_band));
	float pulse_amp = mix(1.0, 0.12, reduced_fx);
	float glow_scale = mix(1.0, 0.42, reduced_fx);

	if (mode < 0.5) {
		// Sight-glass tube: UV.y runs 0 at top to 1 at bottom on CylinderMesh side.
		float h = clamp(1.0 - UV.y, 0.0, 1.0);
		float ripple = sin(world_pos.x * 7.0 + UV.x * 12.566 + t * 2.4) * 0.012 * mix(1.0, 0.2, reduced_fx);
		float meniscus_h = clamp(fill_level + ripple, 0.04, 0.96);
		float submerged = smoothstep(meniscus_h + 0.03, meniscus_h - 0.025, h);
		float meniscus = exp(-pow((h - meniscus_h) * 26.0, 2.0));
		float bubbles = pow(max(0.0, sin(UV.x * 25.132 + sin(h * 14.0 - t * 2.8)) * cos(h * 22.0 - t * 3.4)), 6.0);

		vec3 glass_dry = vec3(0.07, 0.10, 0.12);
		vec3 brine_col = mix(calm_col * 0.85, phase_col, 0.68) + phase_col * bubbles * 0.32 * submerged;
		vec3 base = mix(glass_dry, brine_col, submerged);
		base += phase_col * meniscus * 0.65;

		ALBEDO = base;
		ROUGHNESS = mix(0.24, 0.10, submerged);
		METALLIC = mix(0.22, 0.08, submerged);
		float emit_strength = (0.14 + 0.46 * phase_mix + 0.32 * warn_band * pulse * pulse_amp) * glow_scale;
		EMISSION = phase_col * (submerged * 0.45 + meniscus * 1.15 + bubbles * 0.35 * submerged) * emit_strength;
	} else {
		// Updraft ribbon / well-rim brine sheen.
		float streak = sin(UV.x * 16.0 + world_pos.x * 1.7 + sin(UV.y * 8.0 + t * 2.6));
		float thread = pow(clamp(1.0 - abs(streak), 0.0, 1.0), 5.0);
		float drift = 0.5 + 0.5 * sin(UV.y * 10.0 + t * mix(1.4, 4.0, phase_mix));
		vec3 cloth_base = mix(vec3(0.14, 0.18, 0.20), phase_col * 0.62, 0.32 + 0.48 * phase_mix);
		ALBEDO = cloth_base + phase_col * thread * (0.18 + 0.45 * phase_mix);
		ROUGHNESS = mix(0.72, 0.26, phase_mix);
		METALLIC = 0.06;
		float emit_strength = (0.08 + 0.55 * phase_mix + 0.28 * warn_band * pulse * pulse_amp) * glow_scale;
		EMISSION = phase_col * (0.18 + 0.82 * thread * drift) * emit_strength;
	}
}
