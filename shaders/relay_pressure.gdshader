shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Chapter VII ("The Long Relay — Relay Exchange") spatial pressure & condensation shader.
//   mode 0.0: Pipework & condenser seam condensation jacket (glistening beads, downward
//             rivulets, hot steam sheen during warning/blowback, crystalline rime when frozen).
//   mode 1.0: Floor condensation slick & blowback corridor mist band (spreads outward from
//             the vent nozzle across the danger zone during warning, flares during blowback).
//   mode 2.0: Dot Ferrance's upstream Dispatch tie-in signal & traveling trunk pulse wave
//             (warm rose-brass upstream signal distinct from local red-orange blowback).

uniform float mode : hint_range(0.0, 2.0) = 0.0;
uniform float warning_mix : hint_range(0.0, 1.0) = 0.0;
uniform float blowback_mix : hint_range(0.0, 1.0) = 0.0;
uniform float upstream_mix : hint_range(0.0, 1.0) = 0.0;
uniform float freeze_mix : hint_range(0.0, 1.0) = 0.0;
uniform float calm_mix : hint_range(0.0, 1.0) = 0.0;
uniform float reduced_fx : hint_range(0.0, 1.0) = 0.0;
uniform float reduced_motion : hint_range(0.0, 1.0) = 0.0;

uniform vec3 dot_color : source_color = vec3(0.95, 0.64, 0.71);
uniform vec3 warn_color : source_color = vec3(1.00, 0.75, 0.41);
uniform vec3 blow_color : source_color = vec3(1.00, 0.36, 0.17);
uniform vec3 frost_color : source_color = vec3(0.53, 0.91, 0.96);
uniform vec3 flow_color : source_color = vec3(0.36, 0.91, 0.86);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_pos = wp;
	float motion_scale = mix(1.0, 0.20, max(reduced_motion, reduced_fx * 0.75));
	float active = (1.0 - calm_mix) * (1.0 - freeze_mix);

	if (mode < 0.5) {
		// Subtle high-frequency condensation jacket shudder on stressed pipework.
		float stress = clamp(warning_mix * 0.55 + blowback_mix, 0.0, 1.0) * active;
		float freq = mix(12.0, 26.0, blowback_mix);
		float amp = (0.004 + 0.012 * stress) * motion_scale * stress;
		VERTEX.x += sin(TIME * freq + wp.y * 5.0 + wp.z * 3.1) * amp;
		VERTEX.z += cos(TIME * (freq * 1.13) + wp.x * 4.7) * amp;
	} else if (mode < 1.5) {
		// Gentle rising steam ripple across floor condensation strip.
		float surge = clamp(warning_mix * 0.45 + blowback_mix, 0.0, 1.0) * active;
		float wave = sin(TIME * mix(2.4, 7.0, blowback_mix) + wp.x * 2.5 - wp.z * 3.2);
		VERTEX.y += wave * 0.014 * surge * motion_scale;
	} else {
		// Upstream Dispatch signal sleeve gentle axial pulse.
		float up = upstream_mix * (1.0 - calm_mix);
		float swell = (0.5 + 0.5 * sin(TIME * 4.2 + UV.y * 6.283)) * 0.016 * up * motion_scale;
		VERTEX += NORMAL * swell;
	}
}

void fragment() {
	float speed = mix(1.0, 0.28, max(reduced_fx, reduced_motion * 0.75));
	float t = TIME * speed;
	float pulse_amp = mix(1.0, 0.14, reduced_fx);
	float glow_scale = mix(1.0, 0.42, reduced_fx);
	float active = 1.0 - calm_mix;

	if (mode < 0.5) {
		// Pipework & condenser condensation jacket: beading droplets + downward rivulets.
		float flow_rate = mix(0.22, 1.55, clamp(warning_mix * 0.75 + blowback_mix, 0.0, 1.0)) * (1.0 - freeze_mix);
		vec2 drip_uv = vec2(UV.x * 14.0, UV.y * 8.0 - t * flow_rate);
		float streaks = noise2d(drip_uv * vec2(1.6, 0.55));
		float beads = pow(noise2d(vec2(UV.x * 28.0, UV.y * 22.0 - t * flow_rate * 1.35)), 3.2);
		float rivulet = smoothstep(0.56, 0.84, streaks) * 0.65 + beads * 0.85;

		vec3 cool_wet = vec3(0.42, 0.62, 0.68);
		vec3 hot_tint = mix(cool_wet, warn_color, clamp(warning_mix * 0.85, 0.0, 1.0));
		hot_tint = mix(hot_tint, blow_color, clamp(blowback_mix, 0.0, 1.0));
		hot_tint = mix(hot_tint, frost_color, freeze_mix);
		hot_tint = mix(hot_tint, flow_color * 0.55, calm_mix * (1.0 - freeze_mix));

		float pulse = 0.5 + 0.5 * sin(t * mix(3.2, 8.0, blowback_mix) + v_world_pos.y * 3.0);
		float sheen = clamp((0.16 + 0.58 * warning_mix + 0.85 * blowback_mix) * active + freeze_mix * 0.75, 0.0, 1.0);

		ALBEDO = mix(vec3(0.18, 0.24, 0.27), hot_tint, 0.45 + 0.45 * rivulet);
		ROUGHNESS = mix(0.32, 0.06, clamp(rivulet + sheen * 0.5, 0.0, 1.0));
		METALLIC = mix(0.12, 0.35, freeze_mix);
		float alpha_base = (0.12 + 0.42 * warning_mix + 0.40 * blowback_mix) * active * (0.45 + 0.55 * rivulet);
		ALPHA = clamp(alpha_base + freeze_mix * 0.68, 0.04, 0.88);
		float emit_p = (warning_mix * (0.28 + 0.22 * pulse * pulse_amp) + blowback_mix * 0.88) * active;
		EMISSION = hot_tint * (emit_p * (0.55 + 0.65 * rivulet) + freeze_mix * 0.32) * glow_scale;
	} else if (mode < 1.5) {
		// Floor condensation slick & blowback corridor steam sheet.
		// UV.y = 0 near nozzle, UV.y = 1 at far edge of danger lane.
		float reach = clamp(0.18 + warning_mix * 0.78 + blowback_mix * 0.30, 0.15, 1.0);
		float in_reach = smoothstep(reach + 0.12, reach - 0.18, UV.y);
		float edge_x = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
		float edge_y = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.86, UV.y);
		float mask = edge_x * edge_y * in_reach;

		float drift = t * mix(0.55, 2.8, clamp(warning_mix * 0.5 + blowback_mix, 0.0, 1.0));
		float puddle = noise2d(vec2(UV.x * 7.5, UV.y * 9.0 - drift * 0.35));
		float steam = noise2d(vec2(UV.x * 11.0 + sin(UV.y * 5.0 - drift) * 0.45, UV.y * 14.0 - drift * 1.4));
		float front_wave = exp(-pow((UV.y - reach * 0.92) * 10.0, 2.0)) * warning_mix * (1.0 - blowback_mix * 0.6);

		vec3 wet_col = vec3(0.46, 0.66, 0.72);
		vec3 lane_col = mix(wet_col, warn_color, clamp(warning_mix * 0.78, 0.0, 1.0));
		lane_col = mix(lane_col, blow_color, clamp(blowback_mix * 0.95, 0.0, 1.0));
		lane_col = mix(lane_col, frost_color, freeze_mix);

		float pulse = 0.5 + 0.5 * sin(t * mix(3.6, 9.0, blowback_mix) - UV.y * 7.0);
		float intensity = clamp(0.08 + warning_mix * 0.55 + blowback_mix * 0.88, 0.0, 1.0) * active * (1.0 - freeze_mix * 0.65);

		ALBEDO = mix(wet_col * 0.55, lane_col, 0.35 + 0.55 * steam);
		ROUGHNESS = mix(0.38, 0.05, clamp(puddle * 0.8 + warning_mix * 0.4, 0.0, 1.0));
		METALLIC = 0.08;
		float a = mask * intensity * (0.38 + 0.52 * puddle + 0.35 * steam + front_wave * 0.55);
		ALPHA = clamp(a, 0.0, 0.84);
		float emit_f = (warning_mix * (0.26 + 0.24 * pulse * pulse_amp) + blowback_mix * 0.92 + front_wave * 0.45) * active * (1.0 - freeze_mix);
		EMISSION = lane_col * emit_f * (0.45 + 0.65 * steam) * glow_scale;
	} else {
		// Dot Ferrance's upstream Dispatch signal & traveling trunk wave (rose-brass).
		float band = 0.5 + 0.5 * sin(UV.y * 12.566 - t * 6.4);
		float wave = pow(band, 2.4);
		float pulse = 0.5 + 0.5 * sin(t * 5.2);
		vec3 base_col = mix(flow_color * 0.48, dot_color, clamp(upstream_mix + (1.0 - calm_mix) * 0.35, 0.0, 1.0));
		base_col = mix(base_col, warn_color, warning_mix * 0.35 * (1.0 - upstream_mix));

		ALBEDO = mix(vec3(0.24, 0.18, 0.20), base_col, 0.55 + 0.45 * wave);
		ROUGHNESS = 0.20;
		METALLIC = 0.22;
		float vis = mix(0.22, 0.90, clamp(upstream_mix + warning_mix * 0.35, 0.0, 1.0));
		ALPHA = clamp(mix(vis, 0.26, calm_mix), 0.08, 0.92);
		float emit_u = (0.14 + upstream_mix * (0.88 + 0.35 * pulse * pulse_amp) + warning_mix * 0.28) * (1.0 - calm_mix) + calm_mix * 0.18;
		EMISSION = base_col * emit_u * (0.55 + 0.55 * wave) * glow_scale;
	}
}
