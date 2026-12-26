shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, unshaded;

// Chapter V Mother Tree amphitheatre rehearsal resonance shader.
// Differentiates the two reversible rehearsals by spatial pattern & direction as well as colour:
//   0.0 = Caelen water disc: concentric hush rings contracting INWARD toward Caelen's root socket.
//   1.0 = Caelen voice filaments: ascending golden sap threads climbing UPWARD into the canopy.
//   2.0 = Caelen hearth halo: steady, warm grounded presence ring around Ilse.
//   3.0 = Ilse water bowl: wide 5-lobed ripples radiating OUTWARD across the black water toward the tiers.
//   4.0 = Ilse answering root arc: staggered horizontal pulse travelling OUTWARD along each root spoke.
//   5.0 = Ilse absence trace: hollow broken ring at her empty place (accent_mix < 0.5)
//         or wisps drifting sideways from her empty place into the heart seam (accent_mix >= 0.5).

uniform float effect_mode = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float sim_time = 0.0;
uniform float phase_offset = 0.0;
uniform float accent_mix : hint_range(0.0, 1.0) = 0.0;
uniform float reduced_fx : hint_range(0.0, 1.0) = 0.0;
uniform float reduced_motion : hint_range(0.0, 1.0) = 0.0;
uniform vec3 primary_color : source_color = vec3(1.0, 0.80, 0.53);
uniform vec3 secondary_color : source_color = vec3(0.90, 0.85, 1.0);

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	float motion_scale = mix(1.0, 0.22, max(reduced_motion, reduced_fx * 0.5));
	float t = sim_time;
	if (effect_mode > 0.5 && effect_mode < 1.5) {
		// Caelen ascending filament: gentle helical sway rising upward.
		float h = clamp(UV.y, 0.0, 1.0);
		float sway = sin(t * 1.65 - h * 5.2 + phase_offset) * 0.055 * h * motion_scale * intensity;
		VERTEX.x += sway;
		VERTEX.z += cos(t * 1.42 - h * 4.6 + phase_offset) * 0.045 * h * motion_scale * intensity;
	} else if (effect_mode > 3.5 && effect_mode < 4.5) {
		// Ilse answering root arc: delicate low lateral breathing over the water.
		float u = clamp(UV.y, 0.0, 1.0);
		float env = sin(u * 3.14159265);
		VERTEX.y += sin(t * 1.9 - u * 4.8 + phase_offset) * 0.032 * env * motion_scale * intensity;
	} else if (effect_mode > 4.5 && accent_mix >= 0.5) {
		// Ilse absence drift veil: faint lateral drift toward the heart seam.
		float u = clamp(UV.y, 0.0, 1.0);
		float env = sin(u * 3.14159265);
		VERTEX.y += sin(t * 1.35 - u * 3.6 + phase_offset) * 0.04 * env * motion_scale * intensity;
	}
}

void fragment() {
	float vis = clamp(intensity, 0.0, 1.0);
	if (vis <= 0.001) {
		ALBEDO = vec3(0.0);
		ALPHA = 0.0;
	} else {
		float t = sim_time;
		float glow_scale = mix(1.0, 0.45, reduced_fx);
		float pulse_amp = mix(1.0, 0.18, reduced_fx);
		vec3 col = primary_color;
		float alpha = 0.0;

		if (effect_mode < 0.5) {
			// Mode 0: Caelen water disc — INWARD-contracting concentric hush ripples.
			vec2 p = v_uv * 2.0 - vec2(1.0);
			float r = length(p);
			float edge = smoothstep(1.0, 0.55, r) * smoothstep(0.06, 0.22, r);
			// Positive +t pulls ring crests inward toward r = 0.
			float wave_a = sin(r * 24.0 + t * 2.15 + phase_offset);
			float wave_b = sin(r * 13.0 + t * 1.25 - 0.7);
			float rings = pow(clamp(0.5 + 0.5 * wave_a, 0.0, 1.0), 4.0) * 0.75
				+ pow(clamp(0.5 + 0.5 * wave_b, 0.0, 1.0), 3.0) * 0.30;
			// Quiet inner hush ring right beneath Caelen's socket.
			float inner_band = exp(-pow((r - 0.26) * 10.5, 2.0)) * (0.78 + 0.22 * sin(t * 1.5) * pulse_amp);
			// Subtle tuning-fork two-fold standing nodal hint.
			float ang = atan(p.y, p.x);
			float nodal = 0.82 + 0.18 * cos(ang * 2.0 + 0.4);
			float pattern = (rings * edge * nodal + inner_band * 0.65);
			col = mix(secondary_color, primary_color, clamp(inner_band + 0.45, 0.0, 1.0));
			alpha = clamp(pattern * 0.52 * vis * glow_scale, 0.0, 0.58);
		} else if (effect_mode < 1.5) {
			// Mode 1: Caelen ascending voice filaments — scrolling STRICTLY UPWARD.
			float u = clamp(v_uv.x, 0.0, 1.0);
			float h = clamp(v_uv.y, 0.0, 1.0);
			float width_env = pow(sin(u * 3.14159265), 1.6);
			float len_env = smoothstep(0.0, 0.12, h) * smoothstep(1.0, 0.72, h);
			float strand_a = sin(h * 15.0 - t * 2.75 + phase_offset + u * 3.14159);
			float strand_b = sin(h * 25.0 - t * 4.10 + phase_offset * 1.7 - u * 4.2);
			float thread = pow(clamp(0.5 + 0.5 * strand_a, 0.0, 1.0), 3.0) * 0.75
				+ pow(clamp(0.5 + 0.5 * strand_b, 0.0, 1.0), 4.0) * 0.45;
			float core = exp(-pow((u - 0.5) * 4.5, 2.0));
			float breath = 0.80 + 0.20 * sin(t * 1.6 + phase_offset) * pulse_amp;
			col = mix(secondary_color, primary_color, clamp(0.35 + h * 0.55 + core * 0.2, 0.0, 1.0));
			alpha = clamp((0.18 * core + 0.82 * thread) * width_env * len_env * breath * 0.56 * vis * glow_scale, 0.0, 0.62);
		} else if (effect_mode < 2.5) {
			// Mode 2: Caelen warm hearth halo — steady, anchored living glow at Ilse's feet.
			vec2 p = v_uv * 2.0 - vec2(1.0);
			float r = length(p);
			float ring = exp(-pow((r - 0.66) * 7.2, 2.0));
			float soft_fill = smoothstep(0.95, 0.15, r) * 0.22;
			float breath = 0.84 + 0.16 * sin(t * 1.35 + phase_offset) * pulse_amp;
			col = mix(secondary_color, primary_color, clamp(ring * 0.75 + 0.25, 0.0, 1.0));
			alpha = clamp((ring * 0.72 + soft_fill) * breath * 0.58 * vis * glow_scale, 0.0, 0.62);
		} else if (effect_mode < 3.5) {
			// Mode 3: Ilse water bowl — wide OUTWARD-spreading 5-lobed answering ripples.
			vec2 p = v_uv * 2.0 - vec2(1.0);
			float r = length(p);
			float ang = atan(p.y, p.x); // PlaneMesh XZ: p.x -> +X, p.y -> +Z
			float radial_env = smoothstep(0.22, 0.36, r) * smoothstep(1.0, 0.68, r);
			// Negative -t pushes wave crests OUTWARD from trunk toward the amphitheatre tiers.
			float outward_a = sin(r * 26.0 - t * 2.35);
			float outward_b = sin(r * 12.5 - t * 1.15 + 1.2);
			float ripples = pow(clamp(0.5 + 0.5 * outward_a, 0.0, 1.0), 3.6) * 0.72
				+ pow(clamp(0.5 + 0.5 * outward_b, 0.0, 1.0), 2.8) * 0.34;
			// Soft 5-lobe angular resonance emphasizing the five root knots (200..340 deg, north semicircle p.y < 0).
			float north_bias = smoothstep(0.45, -0.25, p.y);
			float lobe = 0.62 + 0.38 * pow(clamp(0.5 + 0.5 * cos((ang + 1.5707963) * 5.0 - t * 0.45), 0.0, 1.0), 1.6);
			float answer_chord = mix(0.65, lobe * 1.18, north_bias);
			float pulse = 0.82 + 0.18 * sin(t * 1.4 - r * 3.0) * pulse_amp;
			col = mix(secondary_color, primary_color, clamp(ripples * 0.8 + 0.25, 0.0, 1.0));
			alpha = clamp(ripples * radial_env * answer_chord * pulse * 0.48 * vis * glow_scale, 0.0, 0.52);
		} else if (effect_mode < 4.5) {
			// Mode 4: Ilse answering root arc — travelling OUTWARD along each of the 5 root spokes.
			float u = clamp(v_uv.x, 0.0, 1.0);
			float d = clamp(v_uv.y, 0.0, 1.0);
			float width_env = pow(sin(u * 3.14159265), 1.5);
			float len_env = smoothstep(0.0, 0.10, d) * smoothstep(1.0, 0.78, d);
			// Staggered answering wave packet moving outward (d increases with t).
			float packet_phase = fract(d * 0.85 - t * 0.28 + phase_offset);
			float packet = exp(-pow((packet_phase - 0.45) * 4.4, 2.0));
			float shimmer = pow(clamp(0.5 + 0.5 * sin(d * 18.0 - t * 3.2 + phase_offset * 6.28318), 0.0, 1.0), 3.0);
			float spine = exp(-pow((u - 0.5) * 4.2, 2.0));
			float breath = 0.78 + 0.22 * sin(t * 1.8 + phase_offset * 6.28318) * pulse_amp;
			col = mix(secondary_color, primary_color, clamp(packet * 0.85 + 0.2, 0.0, 1.0));
			alpha = clamp((0.20 * spine + 0.68 * packet + 0.30 * shimmer * spine) * width_env * len_env * breath * 0.66 * vis * glow_scale, 0.0, 0.68);
		} else {
			// Mode 5: Ilse absence trace.
			if (accent_mix < 0.5) {
				// Hollow broken ring on the water at her absent spot (empty center).
				vec2 p = v_uv * 2.0 - vec2(1.0);
				float r = length(p);
				float ang = atan(p.y, p.x);
				float ring = exp(-pow((r - 0.68) * 9.5, 2.0));
				float gaps = smoothstep(-0.18, 0.42, sin(ang * 3.0 - t * 0.55 + phase_offset) * cos(ang * 2.0 + t * 0.32));
				float fade = 0.72 + 0.28 * sin(t * 1.2 + phase_offset) * pulse_amp;
				col = mix(secondary_color, primary_color, 0.60);
				alpha = clamp(ring * (0.34 + 0.66 * gaps) * fade * 0.62 * vis * glow_scale, 0.0, 0.64);
			} else {
				// Gossamer drift wisp curving sideways from her empty spot into the heart seam.
				float u = clamp(v_uv.x, 0.0, 1.0);
				float d = clamp(v_uv.y, 0.0, 1.0);
				float width_env = pow(sin(u * 3.14159265), 1.5);
				float len_env = smoothstep(0.0, 0.14, d) * smoothstep(1.0, 0.74, d);
				float drift = pow(clamp(0.5 + 0.5 * sin(d * 13.0 - t * 2.1 + phase_offset), 0.0, 1.0), 2.8);
				float wisp = (0.24 + 0.76 * drift) * width_env * len_env;
				col = mix(secondary_color, primary_color, clamp(d * 0.7 + 0.25, 0.0, 1.0));
				alpha = clamp(wisp * 0.58 * vis * glow_scale, 0.0, 0.60);
			}
		}

		float lum_boost = mix(1.18, 0.92, reduced_fx);
		ALBEDO = col * lum_boost;
		ALPHA = alpha;
	}
}
