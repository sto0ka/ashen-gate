shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Chapter VI ("The Register" — Receiving Floor) diegetic sorting-stream shader.
//
// Mode 0.0: Physical name slip (inked ledger entry vs stark blank proof slip)
// Mode 1.0: Brass conduit / sorting guide lens / redirect bypass indicator
// Mode 2.0: Occupied berth cage lamp glass & warm filament core
// Mode 3.0: Occupied berth slatted grille with knock-vibration highlight

uniform float mode : hint_range(0.0, 3.0) = 0.0;
uniform float blank_mix : hint_range(0.0, 1.0) = 0.0;
uniform float lit_level : hint_range(0.0, 1.0) = 0.9;
uniform float flow_state : hint_range(0.0, 1.0) = 0.0;
uniform float knock_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float sim_time = 0.0;
uniform float phase_offset = 0.0;
uniform float reduced_fx : hint_range(0.0, 1.0) = 0.0;
uniform float reduced_motion : hint_range(0.0, 1.0) = 0.0;
uniform vec3 warm_color : source_color = vec3(1.0, 0.82, 0.49);

varying vec2 v_uv;
varying vec3 v_world;

void vertex() {
	v_uv = UV;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (mode < 0.5) {
		float motion_scale = mix(1.0, 0.18, max(reduced_motion, reduced_fx * 0.6));
		float hang = clamp(UV.y, 0.0, 1.0);
		float jam_band = 1.0 - abs(flow_state * 2.0 - 1.0);
		float freq = mix(3.4, 10.5, jam_band);
		float amp = mix(0.018, 0.011, jam_band) * motion_scale;
		float wave = sin(sim_time * freq + phase_offset * 4.3 + hang * 3.8);
		VERTEX.z += wave * amp * hang * hang;
		VERTEX.x += cos(sim_time * (freq * 0.78) + phase_offset * 2.7) * amp * 0.42 * hang;
	}
}

void fragment() {
	float glow_scale = mix(1.0, 0.46, reduced_fx);
	float pulse_scale = mix(1.0, 0.14, reduced_fx);
	float t = sim_time * mix(1.0, 0.35, max(reduced_fx, reduced_motion * 0.7));

	if (mode < 0.5) {
		// Mode 0: Physical name slip (UV.x across width, UV.y 0 top clip -> 1 bottom edge).
		vec2 uv = clamp(v_uv, vec2(0.0), vec2(1.0));
		float grain = sin(uv.x * 38.0 + phase_offset * 5.0) * sin(uv.y * 54.0 - phase_offset * 3.0) * 0.025;
		float edge_x = min(uv.x, 1.0 - uv.x);
		float edge_y = min(uv.y, 1.0 - uv.y);
		float border = smoothstep(0.0, 0.085, min(edge_x, edge_y));

		// Inked slip: warm aged parchment with ruled dark ink name lines and vermilion tally mark.
		vec3 parchment = mix(vec3(0.76, 0.65, 0.48), vec3(0.95, 0.87, 0.71), border) + vec3(grain);
		float margin_x = smoothstep(0.11, 0.14, uv.x) * smoothstep(0.89, 0.86, uv.x);
		float header_bar = smoothstep(0.16, 0.18, uv.y) * smoothstep(0.27, 0.25, uv.y) * margin_x;
		float line_a = smoothstep(0.37, 0.385, uv.y) * smoothstep(0.435, 0.42, uv.y) * margin_x;
		float line_b = smoothstep(0.51, 0.525, uv.y) * smoothstep(0.575, 0.56, uv.y) * margin_x;
		float line_c = smoothstep(0.65, 0.665, uv.y) * smoothstep(0.71, 0.695, uv.y) * margin_x;

		// Slight per-slip stroke breakup so each entry looks handwritten/typeset.
		float var_len_a = smoothstep(0.84 - fract(phase_offset * 0.37) * 0.22, 0.78 - fract(phase_offset * 0.37) * 0.22, uv.x);
		float var_len_b = smoothstep(0.86 - fract(phase_offset * 0.61) * 0.28, 0.80 - fract(phase_offset * 0.61) * 0.28, uv.x);
		float stroke_tex = 0.72 + 0.28 * sin(uv.x * 46.0 + phase_offset * 11.0);
		float ink_mask = clamp(header_bar * 0.95 + (line_a * var_len_a + line_b * var_len_b + line_c * 0.75) * stroke_tex, 0.0, 1.0);

		// Small dark brass clip eyelet near top center and crimson counter-mark in lower corner.
		float eyelet = smoothstep(0.085, 0.045, length(uv - vec2(0.5, 0.085)));
		float stamp_mark = smoothstep(0.095, 0.055, length((uv - vec2(0.76, 0.82)) * vec2(1.0, 1.35)));

		vec3 ink_col = vec3(0.11, 0.06, 0.07);
		vec3 mark_col = vec3(0.68, 0.18, 0.12);
		vec3 inked_sheet = mix(parchment, ink_col, ink_mask * 0.92);
		inked_sheet = mix(inked_sheet, mark_col, stamp_mark * 0.78);
		inked_sheet = mix(inked_sheet, vec3(0.24, 0.18, 0.11), eyelet * 0.85);

		// Blank proof slip: stark bone-white unmarked sheet with only a dry-pressed hairline rule.
		float dry_frame = (1.0 - smoothstep(0.09, 0.11, min(edge_x, edge_y))) * smoothstep(0.065, 0.085, min(edge_x, edge_y));
		vec3 blank_sheet = mix(vec3(0.88, 0.88, 0.86), vec3(0.98, 0.97, 0.95), border) - vec3(dry_frame * 0.07);
		blank_sheet = mix(blank_sheet, vec3(0.45, 0.43, 0.40), eyelet * 0.65);

		vec3 sheet = mix(inked_sheet, blank_sheet, blank_mix);
		ALBEDO = sheet;
		ROUGHNESS = mix(0.86, 0.76, blank_mix);
		METALLIC = 0.02;

		// Gentle legibility glow so slips stay readable against dark foundry shadow.
		float paper_emit = mix(0.22, 0.44, blank_mix) * glow_scale;
		vec3 emit_tint = mix(vec3(0.92, 0.78, 0.56), vec3(0.96, 0.96, 0.94), blank_mix);
		EMISSION = emit_tint * (1.0 - ink_mask * (1.0 - blank_mix) * 0.78) * paper_emit;
	} else if (mode < 1.5) {
		// Mode 1: Brass signal conduit / redirect bypass indicator.
		float travel = 0.5 + 0.5 * sin(v_uv.y * 18.0 - t * 3.6 + phase_offset);
		float band = pow(travel, 3.0);
		float breath = 0.84 + 0.16 * sin(t * 2.0 + phase_offset) * pulse_scale;
		vec3 cold_col = vec3(0.11, 0.10, 0.11);
		vec3 active_col = mix(warm_color, vec3(1.0, 0.90, 0.62), flow_state * 0.45);
		ALBEDO = mix(cold_col, active_col * 0.72, lit_level);
		ROUGHNESS = mix(0.55, 0.18, lit_level);
		METALLIC = mix(0.45, 0.20, lit_level);
		float e_str = (0.28 + 0.72 * mix(0.55, band, pulse_scale)) * lit_level * breath * glow_scale;
		EMISSION = active_col * e_str * 1.15;
	} else if (mode < 2.5) {
		// Mode 2: Occupied berth cage lamp glass & warm filament core.
		float y_core = exp(-pow((v_uv.y - 0.52) * 3.6, 2.0));
		float breath = 0.90 + 0.10 * sin(t * 2.1 + phase_offset) * pulse_scale;
		vec3 dark_glass = vec3(0.08, 0.08, 0.09);
		vec3 lit_glass = mix(warm_color * 0.72, vec3(1.0, 0.96, 0.84), y_core * 0.75);
		ALBEDO = mix(dark_glass, lit_glass, lit_level);
		ROUGHNESS = mix(0.32, 0.12, lit_level);
		METALLIC = mix(0.28, 0.08, lit_level);
		float emit_e = (0.55 + 0.95 * y_core) * lit_level * breath * mix(1.35, 0.85, reduced_fx);
		EMISSION = mix(warm_color, vec3(1.0, 0.95, 0.82), y_core * 0.6) * emit_e;
	} else {
		// Mode 3: Occupied berth slatted grille with knock-vibration seam highlight.
		float slats = smoothstep(0.18, 0.52, abs(sin(v_uv.y * 44.0)));
		float seam = 1.0 - slats;
		float radial = length((v_uv - vec2(0.5, 0.50)) * vec2(1.15, 1.0));
		float ripple = exp(-pow((radial - (1.0 - knock_pulse) * 0.48) * 7.5, 2.0));
		float knock_vis = knock_pulse * (0.25 + 0.75 * ripple) * (0.35 + 0.65 * seam);
		vec3 iron_base = mix(vec3(0.04, 0.04, 0.05), vec3(0.14, 0.13, 0.15), slats);
		vec3 knock_tint = vec3(0.86, 0.80, 0.70);
		ALBEDO = mix(iron_base, knock_tint, knock_vis * 0.45);
		ROUGHNESS = mix(0.75, 0.52, slats);
		METALLIC = 0.62 * slats;
		EMISSION = knock_tint * knock_vis * mix(0.68, 0.34, reduced_fx);
	}
}
