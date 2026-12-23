shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// Diegetic combat anticipation, recovery, stagger-counter, and control-resistance cues.
// Depth test stays enabled so walls and masonry always occlude tells.
//
// u_mode:
//   0 = Melee frontal cleave arc (centered XZ plane, -Z forward => UV.y = 0)
//   1 = Directional charge / rush lane (XZ plane, UV.y = 1 at enemy, 0 at far tip)
//   2 = Radial AoE / nova floor pressure ring (centered XZ plane)
//   3 = Post-attack recovery drain arc (centered XZ plane)
//   4 = Stagger / interrupt counter halo (centered XZ plane)
//   5 = Ranged converging focus reticle (billboarded quad at launch height)
//   6 = Ranged aim sightline ribbon (crossed ribbon along -Z, UV.y = 1 at caster, 0 at tip)
//   7 = Chest sigil: u_aux < 0.5 => stagger/interrupt break crest; u_aux >= 0.5 => resisted ward burst
//   8 = Subtle tactical posture rim: u_aux < 0.5 => flank arc; u_aux >= 0.5 => braced poise octagon

uniform int u_mode = 0;
uniform float u_progress : hint_range(0.0, 1.0) = 0.0;
uniform float u_parry : hint_range(-1.0, 1.0) = 0.0;
uniform float u_burst : hint_range(0.0, 1.0) = 0.0;
uniform float u_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float u_motion : hint_range(0.0, 1.0) = 1.0;
uniform float u_time = 0.0;
uniform float u_aux = 0.0;
uniform float u_billboard = 0.0;
uniform vec3 u_color : source_color = vec3(0.95, 0.30, 0.16);
uniform vec3 u_accent : source_color = vec3(1.0, 0.86, 0.48);

const float PI_VAL = 3.14159265;

void vertex() {
	if (u_billboard > 0.5) {
		vec3 cam_right = normalize(MAIN_CAM_INV_VIEW_MATRIX[0].xyz);
		vec3 cam_up = normalize(MAIN_CAM_INV_VIEW_MATRIX[1].xyz);
		vec3 cam_fwd = normalize(MAIN_CAM_INV_VIEW_MATRIX[2].xyz);
		vec3 scl = vec3(
			length(MODEL_MATRIX[0].xyz),
			length(MODEL_MATRIX[1].xyz),
			length(MODEL_MATRIX[2].xyz)
		);
		// Sit just in front of the sculpted billboard sprite (within capsule radius)
		// while keeping full depth testing so walls and pillars always occlude cues.
		vec4 pos = MODEL_MATRIX[3];
		pos.xyz += cam_fwd * 0.42;
		mat4 bb = mat4(
			vec4(cam_right * scl.x, 0.0),
			vec4(cam_up * scl.y, 0.0),
			vec4(cam_fwd * scl.z, 0.0),
			pos
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	}
}

float sd_polygon(vec2 p, float radius, float sides) {
	float a = atan(p.y, p.x);
	float sector = (2.0 * PI_VAL) / sides;
	float d = cos(floor(0.5 + a / sector) * sector - a) * length(p);
	return d - radius;
}

void fragment() {
	vec3 col = u_color;
	float alpha = 0.0;
	float outline = 0.0;
	float hdr = 1.0;

	if (u_mode == 0) {
		// Melee frontal cleave arc (-Z is p.y < 0).
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 0.99 || r < 0.28) {
			discard;
		}
		float ang = atan(p.x, -p.y);
		float half_ang = mix(0.90, 1.08, clamp(u_aux, 0.0, 1.0));
		float abs_ang = abs(ang);
		float in_wedge = 1.0 - smoothstep(half_ang - 0.07, half_ang + 0.02, abs_ang);
		float inner_cut = smoothstep(0.32, 0.40, r);
		float outer_cut = 1.0 - smoothstep(0.93, 0.98, r);
		float mask = in_wedge * inner_cut * outer_cut;

		float sweep_r = mix(0.38, 0.92, u_progress);
		float filled = (1.0 - smoothstep(sweep_r - 0.03, sweep_r + 0.02, r)) * mask;
		float sweep_band = exp(-abs(r - sweep_r) * 34.0) * mask;
		float outer_rim = exp(-abs(r - 0.92) * 42.0) * in_wedge;
		float side_rails = exp(-abs(abs_ang - half_ang) * 26.0) * inner_cut * outer_cut * (0.45 + 0.55 * u_progress);
		float parry_k = clamp(u_parry, 0.0, 1.0);
		float pulse = 1.0 + 0.14 * u_motion * sin(u_time * 18.0);

		float body = filled * (0.20 + 0.24 * u_progress) + sweep_band * (0.72 + 0.26 * u_progress);
		float edges = (outer_rim * (0.64 + 0.36 * u_progress) + side_rails * 0.68) * pulse;
		outline = clamp((outer_rim + sweep_band) * 0.45, 0.0, 1.0);
		float gold_mask = clamp(parry_k * (0.30 + 0.70 * max(outer_rim, sweep_band)), 0.0, 1.0);
		col = mix(u_color, u_accent, gold_mask);
		hdr = 1.0 + 0.42 * parry_k * max(outer_rim, sweep_band) + 0.18 * sweep_band;
		alpha = clamp((body + edges) * (0.88 + 0.20 * parry_k), 0.0, 0.92);
	} else if (u_mode == 1) {
		// Directional charge / rush lane (UV.y = 1 near enemy, 0 at far tip).
		float x = UV.x * 2.0 - 1.0;
		float ax = abs(x);
		float y_fwd = 1.0 - UV.y;
		float rush_active = step(0.5, u_aux);
		float parry_k = clamp(u_parry, 0.0, 1.0);

		float end_fade = smoothstep(0.0, 0.07, y_fwd) * (1.0 - smoothstep(0.95, 1.0, y_fwd));
		float inside = (1.0 - smoothstep(0.84, 0.92, ax)) * end_fade;
		float rails = exp(-abs(ax - 0.86) * 28.0) * end_fade;
		float center_spine = exp(-ax * 18.0) * end_fade * 0.32;

		// Forward-pointing directional chevrons marching down the lane.
		float chev_phase = y_fwd * 3.2 - ax * 0.52 - u_time * mix(0.65, 2.5, u_motion) * mix(1.0, 1.65, rush_active);
		float chev = exp(-abs(fract(chev_phase) - 0.5) * 20.0) * (1.0 - smoothstep(0.76, 0.86, ax)) * end_fade;

		// Advancing windup surge wave (during anticipation) or live wake (during active rush).
		float fill_edge = mix(u_progress, 1.0, rush_active);
		float filled = (1.0 - smoothstep(fill_edge - 0.04, fill_edge + 0.03, y_fwd)) * inside;
		float front_wave = exp(-abs(y_fwd - u_progress) * 22.0) * inside * (1.0 - rush_active);
		float tip_cap = exp(-abs(y_fwd - 0.94 + ax * 0.08) * 32.0) * (1.0 - smoothstep(0.86, 0.95, ax));

		float wake_fade = mix(1.0, 0.35 + 0.65 * u_progress, rush_active);
		float lum = (filled * 0.17 + chev * (0.42 + 0.30 * u_progress) + rails * (0.66 + 0.28 * u_progress)
			+ front_wave * 0.72 + tip_cap * 0.58 + center_spine) * wake_fade;
		outline = clamp((rails + tip_cap) * 0.4, 0.0, 1.0);
		col = mix(u_color, u_accent, clamp(parry_k * 0.78 + front_wave * 0.45 + chev * 0.25, 0.0, 1.0));
		hdr = 1.0 + 0.48 * parry_k + 0.28 * front_wave;
		alpha = clamp(lum, 0.0, 0.90);
	} else if (u_mode == 2) {
		// Radial AoE / nova floor warning ring.
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 0.99 || r < 0.26) {
			discard;
		}
		float ang = atan(p.y, p.x);
		float outer_rim = exp(-abs(r - 0.92) * 38.0);
		float wave_r = mix(0.32, 0.92, u_progress);
		float wave = exp(-abs(r - wave_r) * 28.0);
		float spokes = pow(max(0.0, cos(ang * 8.0)), 14.0) * smoothstep(0.34, 0.46, r) * (1.0 - smoothstep(0.86, 0.93, r));
		float fill = (1.0 - smoothstep(wave_r - 0.03, wave_r + 0.03, r)) * smoothstep(0.30, 0.42, r) * 0.16;

		float pulse = 1.0 + 0.16 * u_motion * sin(u_time * 16.0);
		outline = clamp((outer_rim + wave) * 0.42, 0.0, 1.0);
		col = mix(u_color, u_accent, clamp(wave * 0.55 + u_progress * 0.25, 0.0, 1.0));
		hdr = 1.0 + 0.35 * wave;
		alpha = clamp((fill + outer_rim * 0.68 + wave * 0.80 + spokes * 0.34) * pulse, 0.0, 0.88);
	} else if (u_mode == 3) {
		// Post-attack recovery drain arc (restrained cool opening beat).
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 0.96 || r < 0.58) {
			discard;
		}
		float ang = abs(atan(p.x, -p.y));
		float sweep = PI_VAL * clamp(u_progress, 0.0, 1.0);
		float in_arc = 1.0 - smoothstep(sweep - 0.08, sweep + 0.03, ang);
		float ring = exp(-abs(r - 0.78) * 44.0);
		float tick = exp(-abs(ang - sweep) * 18.0) * exp(-abs(r - 0.78) * 16.0) * step(0.05, u_progress);
		float ghost = ring * 0.14;
		float active = ring * in_arc * 0.62 + tick * 0.50;
		outline = clamp(active * 0.35, 0.0, 1.0);
		col = mix(u_color, u_accent, clamp(tick * 0.65, 0.0, 1.0));
		hdr = 1.0;
		alpha = clamp(ghost + active, 0.0, 0.62);
	} else if (u_mode == 4) {
		// Stagger / interrupt counter opening ground halo.
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 0.99 || r < 0.28) {
			discard;
		}
		float ang = atan(p.x, -p.y);
		float abs_ang = abs(ang);
		float sweep = PI_VAL * clamp(u_progress, 0.0, 1.0);
		float in_arc = 1.0 - smoothstep(sweep - 0.09, sweep + 0.03, abs_ang);

		float main_ring = exp(-abs(r - 0.76) * 34.0);
		float inner_ring = exp(-abs(r - 0.58) * 48.0) * 0.38;
		float notches = pow(max(0.0, cos(ang * 4.0)), 18.0) * smoothstep(0.62, 0.70, r) * (1.0 - smoothstep(0.84, 0.92, r));

		// Expanding interrupt snap pulse when windup/rush was broken.
		float burst_r = mix(0.42, 0.95, 1.0 - u_burst);
		float snap = exp(-abs(r - burst_r) * 26.0) * u_burst;
		float pulse = 1.0 + 0.12 * u_motion * sin(u_time * 10.0);

		outline = clamp((main_ring * in_arc + snap) * 0.45, 0.0, 1.0);
		col = mix(u_color, u_accent, clamp(notches * 0.55 + snap * 0.75, 0.0, 1.0));
		hdr = 1.0 + 0.45 * snap + 0.15 * main_ring * in_arc;
		alpha = clamp((main_ring * (0.18 + 0.72 * in_arc) + inner_ring * in_arc + notches * 0.52 + snap * 0.90) * pulse, 0.0, 0.92);
	} else if (u_mode == 5) {
		// Ranged converging focus reticle (billboarded at launch height).
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 0.98) {
			discard;
		}
		float spin = u_time * mix(0.35, 1.4, u_motion);
		float ang = atan(p.y, p.x) + spin;
		float guide_ring = exp(-abs(r - 0.80) * 34.0) * 0.42;
		float focus_r = mix(0.80, 0.22, u_progress);
		float focus_ring = exp(-abs(r - focus_r) * 36.0);
		float ticks = pow(max(0.0, cos(ang * 4.0)), 22.0) * smoothstep(focus_r - 0.08, focus_r + 0.02, r) * (1.0 - smoothstep(focus_r + 0.14, focus_r + 0.26, r));
		float core = exp(-r * r * mix(24.0, 42.0, u_progress)) * (0.28 + 0.72 * u_progress * u_progress);

		outline = clamp((focus_ring + ticks) * 0.45, 0.0, 1.0);
		col = mix(u_color, u_accent, clamp(core * 0.85 + focus_ring * 0.35 * u_progress, 0.0, 1.0));
		hdr = 1.0 + 0.55 * core;
		alpha = clamp(guide_ring + focus_ring * (0.55 + 0.45 * u_progress) + ticks * 0.65 + core * 0.85, 0.0, 0.92);
	} else if (u_mode == 6) {
		// Ranged aim sightline ribbon (UV.y = 1 at caster, 0 at far end).
		float ax = abs(UV.x * 2.0 - 1.0);
		float y_fwd = 1.0 - UV.y;
		float end_fade = smoothstep(0.0, 0.08, y_fwd) * (1.0 - smoothstep(0.92, 1.0, y_fwd));
		float tightness = mix(8.0, 16.0, u_progress);
		float beam = exp(-ax * tightness) * end_fade;
		float bead_phase = fract(y_fwd * 1.8 - u_time * mix(0.5, 2.6, u_motion));
		float bead = exp(-pow(bead_phase - 0.2, 2.0) * 32.0) * exp(-ax * 6.0) * end_fade;
		float tip = exp(-abs(y_fwd - 0.95) * 28.0) * exp(-ax * 5.0) * u_progress;

		col = mix(u_color, u_accent, clamp(beam * 0.32 * u_progress + bead * 0.55 + tip * 0.65, 0.0, 1.0));
		hdr = 1.0 + 0.40 * u_progress + 0.32 * bead;
		alpha = clamp((beam * (0.42 + 0.52 * u_progress) + bead * 0.50 + tip * 0.54), 0.0, 0.88);
	} else if (u_mode == 7) {
		// Chest sigil: counter break crest (u_aux < 0.5) or resisted control ward (u_aux >= 0.5).
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 0.98) {
			discard;
		}
		if (u_aux < 0.5) {
			// Counter / interrupt opening diamond crest.
			float diamond = abs(p.x) + abs(p.y);
			float crest = exp(-abs(diamond - 0.54) * 32.0);
			float inner_dot = exp(-r * r * 36.0) * (0.45 + 0.55 * u_burst);
			float rays = max(exp(-abs(p.x) * 26.0 - abs(p.y) * 4.5), exp(-abs(p.y) * 26.0 - abs(p.x) * 4.5)) * (0.32 + 0.68 * u_burst);
			float pulse = 1.0 + 0.14 * u_motion * sin(u_time * 12.0);
			outline = clamp(crest * 0.5, 0.0, 1.0);
			col = mix(u_color, u_accent, clamp(inner_dot * 0.7 + u_burst * 0.5, 0.0, 1.0));
			hdr = 1.0 + 0.55 * u_burst;
			alpha = clamp((crest * 0.82 + inner_dot * 0.65 + rays * 0.58) * pulse, 0.0, 0.92);
		} else {
			// Resisted control impact hexagonal ward + deflection cross-bar.
			float env = smoothstep(0.0, 0.12, u_progress) * (1.0 - smoothstep(0.45, 1.0, u_progress));
			float hex_r = mix(0.40, 0.76, sqrt(u_progress));
			float hex_d = sd_polygon(p, hex_r, 6.0);
			float hex_rim = exp(-abs(hex_d) * 34.0);
			float hex_fill = (1.0 - smoothstep(-0.02, 0.03, hex_d)) * 0.16 * (1.0 - u_progress);
			// Crisp deflection cross-bar inside the ward.
			float slash_a = exp(-abs(p.x + p.y) * 24.0) * (1.0 - smoothstep(hex_r * 0.72, hex_r * 0.90, r));
			float slash_b = exp(-abs(p.x - p.y) * 24.0) * (1.0 - smoothstep(hex_r * 0.72, hex_r * 0.90, r));
			float ward = hex_rim * 0.92 + hex_fill + max(slash_a, slash_b) * 0.75;
			outline = clamp((hex_rim + max(slash_a, slash_b)) * 0.5, 0.0, 1.0);
			col = mix(u_color, u_accent, clamp(max(slash_a, slash_b) * 0.65 + (1.0 - u_progress) * 0.30, 0.0, 1.0));
			hdr = 1.0 + 0.45 * (1.0 - u_progress);
			alpha = clamp(ward * env, 0.0, 0.92);
		}
	} else {
		// Mode 8: Subtle tactical posture rim (flank arc or braced poise octagon).
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 0.98 || r < 0.48) {
			discard;
		}
		if (u_aux < 0.5) {
			// Lateral flank chevron crescent on strafe side (sign from u_parry).
			float side = u_parry >= 0.0 ? 1.0 : -1.0;
			float ang = atan(p.x * side, -p.y);
			float arc_band = exp(-abs(r - 0.78) * 36.0);
			float side_mask = smoothstep(0.15, 0.55, ang) * (1.0 - smoothstep(1.95, 2.35, ang));
			float arrow = exp(-abs(r - 0.78 + (ang - 1.25) * 0.18) * 28.0) * smoothstep(0.95, 1.25, ang) * (1.0 - smoothstep(1.25, 1.50, ang));
			float pulse = 0.85 + 0.15 * u_motion * sin(u_time * 6.0);
			alpha = clamp((arc_band * side_mask * 0.55 + arrow * 0.55) * pulse, 0.0, 0.58);
			col = mix(u_color, u_accent, clamp(arrow * 0.5, 0.0, 1.0));
		} else {
			// Braced poise octagonal rim.
			float oct_d = sd_polygon(p, 0.76, 8.0);
			float rim = exp(-abs(oct_d) * 38.0);
			float inner = exp(-abs(oct_d + 0.10) * 44.0) * 0.35;
			alpha = clamp((rim * 0.64 + inner) * (0.85 + 0.15 * u_motion * sin(u_time * 5.0)), 0.0, 0.68);
			col = mix(u_color, u_accent, rim * 0.28);
		}
	}

	// Dark obsidian contrast edge improves legibility on bright stone without harsh glow.
	float final_alpha = clamp(alpha * clamp(u_intensity, 0.0, 1.4), 0.0, 0.94);
	if (final_alpha < 0.008) {
		discard;
	}
	vec3 dark_edge = vec3(0.05, 0.04, 0.05);
	ALBEDO = mix(col * hdr, dark_edge, outline * 0.16 * (1.0 - alpha));
	ALPHA = final_alpha;
}
