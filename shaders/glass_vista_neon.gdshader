shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Ashen Gate IX: The Glass Parish — Bright Magenta / Cyan Vertical Neon Signage Shader
// Procedural original animated Glass-Parish sigils, Art Nouveau ideograms, neon tube borders,
// chase lights, rain glass sheen, rolling blackout failures, and finale harmonic surge.
//
// Per-instance / per-sign data via INSTANCE_CUSTOM (or UV2 fallback):
//   x = sigil_style : 0.00..1.00 selects among 6 original Glass-Parish vertical sigil motifs
//   y = palette     : 0.00 Magenta+Cyan | 0.33 Cyan+Magenta | 0.66 Violet+Cyan | 1.00 Rose+Gold
//   z = sector_id   : Grid outage cluster [0..1]
//   w = seed        : Deterministic phase / animation seed [0..1]

uniform float u_time = 0.0;
uniform float u_blackout = 0.0;
uniform float u_blackout_surge = 0.0;
uniform float u_free = 0.0;
uniform float u_free_wave = 0.0;
uniform bool u_use_instance_custom = true;

varying vec3 v_world_pos;
varying vec4 v_sig_data;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.13, 311.71));
	p += dot(p, p + 41.37);
	return fract(p.x * p.y);
}

float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_ring(vec2 p, float r, float w) {
	return abs(length(p) - r) - w;
}

// Original Glass-Parish vertical sigil glyph SDF (local cell p in [-1..1] x [-1..1]).
float glyph_sdf(vec2 p, float gid, float t) {
	float kind = floor(mod(gid, 6.0));
	float d = 10.0;

	if (kind < 0.5) {
		// 0: Ornate Parish Key sigil (bow ring + shaft + dual teeth + crossguard).
		d = min(d, sd_ring(p - vec2(0.0, 0.42), 0.28, 0.055));
		d = min(d, sd_seg(p, vec2(0.0, 0.14), vec2(0.0, -0.68)));
		d = min(d, sd_seg(p, vec2(-0.26, 0.02), vec2(0.26, 0.02)));
		d = min(d, sd_seg(p, vec2(0.0, -0.36), vec2(0.32, -0.36)));
		d = min(d, sd_seg(p, vec2(0.0, -0.58), vec2(0.24, -0.58)));
		d = min(d, sd_seg(p, vec2(0.0, -0.47), vec2(-0.20, -0.47)));
		d -= 0.045;
	} else if (kind < 1.5) {
		// 1: Gothic Lancet Eye / Watch-Parish Seal.
		vec2 q = vec2(abs(p.x), p.y);
		d = min(d, sd_seg(q, vec2(0.0, 0.68), vec2(0.50, 0.06)));
		d = min(d, sd_seg(q, vec2(0.50, 0.06), vec2(0.0, -0.68)));
		d = min(d, sd_ring(p, 0.24 + 0.03 * sin(t * 2.5), 0.045));
		d = min(d, length(p) - 0.09);
		d -= 0.04;
	} else if (kind < 2.5) {
		// 2: Glass Bell & Resonance Chime.
		vec2 q = vec2(abs(p.x), p.y);
		d = min(d, sd_seg(q, vec2(0.0, 0.62), vec2(0.34, 0.22)));
		d = min(d, sd_seg(q, vec2(0.34, 0.22), vec2(0.48, -0.42)));
		d = min(d, sd_seg(p, vec2(-0.56, -0.42), vec2(0.56, -0.42)));
		d = min(d, sd_seg(p, vec2(0.0, 0.62), vec2(0.0, -0.64)));
		d = min(d, length(p - vec2(0.0, -0.60)) - 0.10);
		d -= 0.042;
	} else if (kind < 3.5) {
		// 3: Art Nouveau Rose Mandala / Quatrefoil Crest.
		vec2 q = abs(p);
		float d_dia = abs(q.x + q.y - 0.56) - 0.05;
		d = min(d, max(d_dia, max(q.x - 0.62, q.y - 0.62)));
		d = min(d, sd_ring(p, 0.30, 0.048));
		d = min(d, sd_seg(p, vec2(-0.62, 0.0), vec2(0.62, 0.0)) - 0.038);
		d = min(d, sd_seg(p, vec2(0.0, -0.62), vec2(0.0, 0.62)) - 0.038);
	} else if (kind < 4.5) {
		// 4: Stylized Cyberpunk Vertical Parish Ideogram (geometric calligraphic stroke).
		d = min(d, sd_seg(p, vec2(-0.46, 0.56), vec2(0.46, 0.56)));
		d = min(d, sd_seg(p, vec2(0.0, 0.68), vec2(0.0, -0.66)));
		d = min(d, sd_seg(p, vec2(-0.38, 0.14), vec2(0.42, 0.14)));
		d = min(d, sd_seg(p, vec2(-0.42, 0.14), vec2(-0.42, -0.34)));
		d = min(d, sd_seg(p, vec2(0.42, 0.14), vec2(0.24, -0.58)));
		d = min(d, sd_seg(p, vec2(-0.48, -0.54), vec2(0.48, -0.54)));
		d -= 0.048;
	} else {
		// 5: Transit Chevron & Circuit Gate.
		vec2 q = vec2(abs(p.x), p.y);
		d = min(d, sd_seg(q, vec2(0.0, 0.56), vec2(0.48, 0.12)));
		d = min(d, sd_seg(q, vec2(0.0, 0.14), vec2(0.48, -0.30)));
		d = min(d, sd_seg(q, vec2(0.0, -0.28), vec2(0.36, -0.62)));
		d = min(d, sd_seg(p, vec2(-0.54, 0.64), vec2(0.54, 0.64)));
		d -= 0.046;
	}
	return d;
}

void vertex() {
	if (u_use_instance_custom) {
		v_sig_data = INSTANCE_CUSTOM;
	} else {
		v_sig_data = vec4(UV2.x, UV2.y, clamp(COLOR.a, 0.0, 1.0), fract(MODEL_MATRIX[3].x * 0.07 + MODEL_MATRIX[3].z * 0.11));
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float style = v_sig_data.x;
	float pal = v_sig_data.y;
	float sector = v_sig_data.z;
	float seed = v_sig_data.w;

	// Choose high-contrast primary + secondary neon tube colors.
	vec3 c_mag = vec3(1.00, 0.10, 0.58);
	vec3 c_cyn = vec3(0.04, 0.95, 1.00);
	vec3 c_vio = vec3(0.70, 0.22, 1.00);
	vec3 c_gld = vec3(1.00, 0.78, 0.28);

	vec3 col_pri = c_mag;
	vec3 col_sec = c_cyn;
	if (pal > 0.20 && pal <= 0.50) {
		col_pri = c_cyn;
		col_sec = c_mag;
	} else if (pal > 0.50 && pal <= 0.80) {
		col_pri = c_vio;
		col_sec = c_cyn;
	} else if (pal > 0.80) {
		col_pri = c_mag;
		col_sec = c_gld;
	}
	// Finale lifts palette with luminous gold-cyan sheen.
	col_pri = mix(col_pri, mix(col_pri, vec3(1.00, 0.90, 0.68), 0.26), u_free);
	col_sec = mix(col_sec, mix(col_sec, c_cyn, 0.35), u_free);

	// Vertical stacked glyph grid (6 tall sigil slots down the sign).
	float rows = mix(5.0, 7.0, step(0.5, fract(seed * 5.3)));
	vec2 uv = UV;
	// Subtle rain drip reflection over the dark glass sign box.
	float drip = hash21(floor(vec2(uv.x * 24.0, uv.y * 48.0 - u_time * 3.5)));

	// Outer neon border tube with Art Nouveau notched corners & animated chase lights.
	vec2 bp = uv * 2.0 - 1.0;
	float border_d = abs(sd_box(bp, vec2(0.88, 0.94)));
	float border_tube = 1.0 - smoothstep(0.012, 0.044, border_d);
	float border_halo = exp(-border_d * 18.0) * 0.45;
	float perim_phase = fract((uv.x + uv.y) * 3.0 - u_time * (0.65 + 0.35 * u_free) + seed * 4.0);
	float chase = 0.72 + 0.28 * sin(perim_phase * 6.28318 * 4.0);

	// Interior glyph slots (strictly inside border margin).
	float inner_mask = step(0.11, uv.x) * step(uv.x, 0.89) * step(0.05, uv.y) * step(uv.y, 0.95);
	float slot_y = (uv.y - 0.05) / 0.90 * rows;
	float row_idx = floor(slot_y);
	vec2 cell_p = vec2((uv.x - 0.5) / 0.36, fract(slot_y) * 2.0 - 1.0);

	// Deterministic original sigil per row + style offset.
	float gid = floor(style * 6.0) + row_idx + floor(seed * 11.0);
	// Slow animated glyph-wave cascade top-to-bottom.
	float wave_pos = fract(u_time * (0.28 + 0.14 * seed + u_free * 0.22) + seed * 3.7);
	float row_norm = (row_idx + 0.5) / rows;
	float wave_dist = abs(fract(row_norm - wave_pos + 0.5) - 0.5);
	float wave_glow = 0.74 + 0.52 * exp(-wave_dist * 9.5);

	float d_glyph = glyph_sdf(cell_p, gid, u_time + seed * 6.28);
	float glyph_core = (1.0 - smoothstep(0.0, 0.075, d_glyph)) * inner_mask;
	float glyph_halo = exp(-max(d_glyph, 0.0) * 7.5) * 0.55 * inner_mask;

	// Horizontal divider accent ticks between sigil slots.
	float div_d = abs(fract(slot_y) - 0.5);
	float div_line = smoothstep(0.47, 0.495, div_d) * step(0.22, uv.x) * step(uv.x, 0.78) * inner_mask;

	// Rolling blackout failure logic: some signs die completely, others buzz/sputter violently.
	float out_wave = fract(u_time * 0.19 + sector * 1.47 + seed * 0.83);
	float dead_window = smoothstep(0.12, 0.24, out_wave) * (1.0 - smoothstep(0.72, 0.86, out_wave));
	float ballast_buzz = step(0.0, sin(u_time * (28.0 + seed * 35.0) + seed * 17.0)
		* sin(u_time * (13.0 + sector * 19.0)));
	float row_fail = step(0.32, hash11(row_idx * 3.7 + seed * 19.0 + floor(u_time * 2.4)));
	float power_live = 1.0;
	float power_blackout = mix(0.03, 0.55 * ballast_buzz * row_fail, 1.0 - dead_window);
	power_blackout *= (1.0 - u_blackout_surge * 0.85);
	float power = mix(power_live, power_blackout, u_blackout);
	// Finale clean ignition wave.
	float free_ignite = smoothstep(0.0, 1.0, u_free_wave * 1.4 - sector * 0.35);
	power = mix(power, 1.25 * (0.9 + 0.1 * sin(u_time * 4.0 + row_idx)), u_free * free_ignite);

	// Alternate primary/secondary color on top/bottom badge slots for crisp cyberpunk hierarchy.
	float is_badge = step(row_idx, 0.5) + step(rows - 1.5, row_idx);
	vec3 g_col = mix(col_pri, col_sec, clamp(is_badge, 0.0, 1.0));
	vec3 b_col = mix(col_sec, col_pri, 0.25);

	// Combine hot white-core neon tubes + saturated colored halo.
	vec3 core_white = vec3(1.0, 0.96, 1.0);
	vec3 tube_em = mix(g_col, core_white, 0.42) * glyph_core * wave_glow * 3.6
		+ g_col * glyph_halo * wave_glow * 1.65
		+ mix(b_col, core_white, 0.30) * border_tube * chase * 2.9
		+ b_col * border_halo * 1.15
		+ b_col * div_line * 1.45;

	// Dark wet-glass sign casing behind the tubes.
	vec3 casing = vec3(0.032, 0.038, 0.062) + vec3(0.04, 0.06, 0.10) * drip * 0.25;
	// Dead-tube metallic glint visible when a sign fails in blackout.
	vec3 dead_glass = (g_col * 0.14 + vec3(0.12, 0.15, 0.20)) * (glyph_core + border_tube) * 0.45;

	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float haze = clamp(smoothstep(65.0, 174.0, cam_dist) * 0.32, 0.0, 0.38);

	ALBEDO = casing + dead_glass;
	METALLIC = 0.55;
	ROUGHNESS = 0.22;
	SPECULAR = 0.80;
	EMISSION = tube_em * power * (1.0 - haze * 0.22) * COLOR.rgb;
}
