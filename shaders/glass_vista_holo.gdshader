shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Ashen Gate IX: The Glass Parish — Monumental Holographic Civic Saint & Great Key Shader
// Multi-layer volumetric projection (COLOR.r encodes layer depth role):
//   COLOR.r < 0.35 : Back Aura & Sacred Geometry Astrolabe / Stained-Glass Wings
//   0.35 <= COLOR.r < 0.70 : Main Civic Saint Silhouette & Hooded Robe + Nimbus Halo
//   COLOR.r >= 0.70 : Front Great Key of the Glass Parish + Telemetry Brackets & Orbital Sigils

uniform float u_time = 0.0;
uniform float u_blackout = 0.0;
uniform float u_blackout_surge = 0.0;
uniform float u_free = 0.0;

varying vec3 v_world_pos;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sd_ring(vec2 p, float r, float w) {
	return abs(length(p) - r) - w;
}

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float layer = COLOR.r;
	// Map UV (0..1) -> centered aspect-corrected canvas p in [-1..1] x [-1..1] (tall 0.65:1 portrait).
	vec2 uv = UV;
	vec2 p = vec2((uv.x - 0.5) * 1.45, (uv.y - 0.5) * 2.0);

	// Glitch tearing during blackout phase (horizontal band shear + frame drop).
	float glitch_band = floor(uv.y * 26.0 + floor(u_time * 18.0));
	float g_rnd = hash11(glitch_band + floor(u_time * 14.0) * 7.3);
	float g_active = u_blackout * step(0.62 - u_blackout_surge * 0.35, g_rnd);
	float shear = (hash11(glitch_band * 3.1) - 0.5) * 0.32 * g_active;
	p.x += shear;

	// Vertical scanlines & volumetric refresh sweep.
	float scan = 0.72 + 0.28 * sin(uv.y * 240.0 - u_time * 14.0);
	float sweep_y = fract(u_time * 0.22);
	float sweep_band = exp(-abs(uv.y - sweep_y) * 22.0) * 0.55;
	// Subtle floating breath.
	float bob = sin(u_time * 1.35) * 0.015;
	vec2 ps = p - vec2(0.0, bob);

	// Palette: electric cyan + hot magenta + golden-white key heart (lifts into opalescent gold-cyan in finale).
	vec3 c_cyan = vec3(0.08, 0.94, 1.00);
	vec3 c_mag = vec3(1.00, 0.14, 0.64);
	vec3 c_vio = vec3(0.66, 0.28, 1.00);
	vec3 c_gold = vec3(1.00, 0.86, 0.48);

	vec3 col = vec3(0.0);
	float alpha = 0.0;

	// === LAYER 0: SACRED GEOMETRY ASTROLABE, GOTHIC LANCET ARCH & STAINED-GLASS WINGS ===
	if (layer < 0.35) {
		vec2 q = vec2(abs(ps.x), ps.y);

		// Pointed Gothic outer framing arch.
		float arch_r = sd_seg(q, vec2(0.58, -0.82), vec2(0.58, 0.24));
		float arch_top = sd_seg(q, vec2(0.58, 0.24), vec2(0.0, 0.90));
		float arch_d = min(arch_r, arch_top);
		float arch_line = 1.0 - smoothstep(0.008, 0.026, arch_d);

		// Rotating Art Nouveau astrolabe halo centered behind Saint's head (0, 0.46).
		vec2 hp = ps - vec2(0.0, 0.46);
		float hr = length(hp);
		float ha = atan(hp.y, hp.x);
		float ring_outer = 1.0 - smoothstep(0.006, 0.024, sd_ring(hp, 0.44, 0.006));
		float ring_mid = 1.0 - smoothstep(0.006, 0.022, sd_ring(hp, 0.33, 0.005));
		float spokes = pow(0.5 + 0.5 * cos(ha * 12.0 + u_time * 0.45), 14.0)
			* smoothstep(0.16, 0.22, hr) * (1.0 - smoothstep(0.42, 0.46, hr));
		float ticks = pow(0.5 + 0.5 * cos(ha * 36.0 - u_time * 0.85), 12.0)
			* smoothstep(0.32, 0.35, hr) * (1.0 - smoothstep(0.42, 0.45, hr));
		float aura_glow = exp(-hr * 3.8) * (0.45 + 0.25 * u_free);

		// Stylized geometric Art Nouveau glass-wings fanning outward from shoulders.
		float wing_d = 10.0;
		for (int i = 0; i < 4; i++) {
			float fi = float(i);
			vec2 a = vec2(0.16, 0.24 - fi * 0.13);
			vec2 b = vec2(0.62 - fi * 0.06, 0.46 - fi * 0.22);
			wing_d = min(wing_d, sd_seg(q, a, b));
		}
		float wing_lines = (1.0 - smoothstep(0.006, 0.022, wing_d)) * 0.82;
		float wing_fill = exp(-wing_d * 10.0) * 0.28;

		// Soft projector vertical light cone fading at bottom.
		float base_fade = smoothstep(-0.96, -0.58, ps.y) * (1.0 - smoothstep(0.84, 0.98, ps.y));
		vec3 aura_c = mix(c_mag, c_cyan, smoothstep(-0.6, 0.7, ps.y));
		aura_c = mix(aura_c, mix(c_cyan, c_gold, 0.45), u_free * 0.65);

		float intensity = arch_line * 0.9 + ring_outer * 1.1 + ring_mid * 0.85
			+ spokes * 0.95 + ticks * 0.75 + wing_lines + wing_fill + aura_glow;
		col = aura_c * intensity * 1.45;
		alpha = clamp(intensity * base_fade * 0.62, 0.0, 0.92);
	}
	// === LAYER 1: MONUMENTAL CIVIC SAINT OF THE GLASS PARISH ===
	else if (layer < 0.70) {
		vec2 q = vec2(abs(ps.x), ps.y);

		// Hooded head & serene veiled face contour around (0, 0.46).
		vec2 head_p = ps - vec2(0.0, 0.46);
		float hood_outer = length(vec2(head_p.x * 1.25, head_p.y * 0.95)) - 0.19;
		float hood_inner = length(vec2(head_p.x * 1.55, (head_p.y + 0.02) * 1.15)) - 0.115;
		float hood_rim = 1.0 - smoothstep(0.006, 0.024, abs(hood_outer));
		float face_rim = 1.0 - smoothstep(0.006, 0.022, abs(hood_inner));
		// Crown diadem / Glass-Parish brow jewel.
		float crown_d = sd_seg(q, vec2(0.0, 0.68), vec2(0.11, 0.56));
		float crown = 1.0 - smoothstep(0.005, 0.020, crown_d);

		// Sweeping Art Nouveau robed shoulders & columnar gown descending to y = -0.86.
		float shoulder_d = sd_seg(q, vec2(0.08, 0.28), vec2(0.34, 0.18));
		float cloak_outer = sd_seg(q, vec2(0.34, 0.18), vec2(0.42, -0.84));
		float cloak_inner = sd_seg(q, vec2(0.14, 0.24), vec2(0.20, -0.84));
		float fold_mid = sd_seg(q, vec2(0.24, 0.16), vec2(0.31, -0.84));
		float robe_d = min(min(shoulder_d, cloak_outer), min(cloak_inner, fold_mid));
		float robe_lines = 1.0 - smoothstep(0.006, 0.024, robe_d);

		// Raised forearms framing the Great Key.
		float arm_u = sd_seg(q, vec2(0.32, 0.14), vec2(0.26, -0.08));
		float arm_f = sd_seg(q, vec2(0.26, -0.08), vec2(0.13, 0.06));
		float arm_lines = 1.0 - smoothstep(0.006, 0.022, min(arm_u, arm_f));

		// Translucent volumetric body fill inside the silhouette so Saint reads solidly from 140m!
		float width_at_y = mix(0.40, 0.30, smoothstep(-0.84, 0.20, ps.y));
		float body_fill = (1.0 - smoothstep(width_at_y - 0.08, width_at_y + 0.03, q.x))
			* smoothstep(-0.88, -0.68, ps.y) * (1.0 - smoothstep(0.18, 0.30, ps.y));
		float head_fill = (1.0 - smoothstep(-0.02, 0.04, hood_outer)) * 0.65;
		// Vertical cathedral glass pleat shimmer inside the robe.
		float pleats = 0.55 + 0.45 * sin(ps.x * 46.0) * cos(ps.y * 8.0 - u_time * 1.4);

		vec3 saint_c = mix(c_cyan, c_mag, smoothstep(-0.75, 0.55, ps.y) * 0.55);
		saint_c = mix(saint_c, c_vio, (1.0 - smoothstep(-0.85, -0.1, ps.y)) * 0.35);
		saint_c = mix(saint_c, mix(c_cyan, c_gold, 0.42), u_free * 0.58);

		float wire = (hood_rim * 1.25 + face_rim * 0.95 + crown * 1.4 + robe_lines * 1.1 + arm_lines * 1.15);
		float fill = (body_fill * 0.34 * pleats + head_fill * 0.38);

		col = saint_c * (wire * 1.55 + fill * 1.25) + vec3(1.0, 0.95, 1.0) * (crown + hood_rim * 0.45) * 0.85;
		alpha = clamp((wire * 0.85 + fill * 0.58), 0.0, 0.95);
	}
	// === LAYER 2: THE GREAT KEY OF THE GLASS PARISH & TELEMETRY HUD ===
	else {
		// Centered heroic Art Nouveau Skeleton Key at (0, -0.08), large & unmistakable from z = +40!
		vec2 kp = ps - vec2(0.0, -0.06);
		// Gentle harmonic pulse scale.
		float kpulse = 1.0 + 0.025 * sin(u_time * 2.6) + u_free * 0.05;
		kp /= kpulse;

		// Ornate Quatrefoil Bow (top handle of the Great Key at y = +0.26).
		vec2 bp = kp - vec2(0.0, 0.28);
		float bow_main = sd_ring(bp, 0.16, 0.018);
		float bow_l = sd_ring(bp - vec2(-0.12, 0.0), 0.085, 0.012);
		float bow_r = sd_ring(bp - vec2(0.12, 0.0), 0.085, 0.012);
		float bow_t = sd_ring(bp - vec2(0.0, 0.12), 0.085, 0.012);
		float bow_d = min(min(bow_main, bow_l), min(bow_r, bow_t));

		// Fluted central Key Shaft & Art Nouveau Collar.
		float shaft = sd_seg(kp, vec2(0.0, 0.12), vec2(0.0, -0.58)) - 0.024;
		float collar1 = sd_seg(kp, vec2(-0.11, 0.06), vec2(0.11, 0.06)) - 0.018;
		float collar2 = sd_seg(kp, vec2(-0.08, -0.02), vec2(0.08, -0.02)) - 0.014;

		// Ornate Warded Key Bit (teeth projecting right & left at bottom of shaft).
		float bit1 = sd_seg(kp, vec2(0.0, -0.34), vec2(0.22, -0.34)) - 0.022;
		float bit2 = sd_seg(kp, vec2(0.22, -0.34), vec2(0.22, -0.46)) - 0.018;
		float bit3 = sd_seg(kp, vec2(0.0, -0.46), vec2(0.16, -0.46)) - 0.020;
		float bit4 = sd_seg(kp, vec2(0.0, -0.56), vec2(0.24, -0.56)) - 0.022;
		float bit_l = sd_seg(kp, vec2(0.0, -0.42), vec2(-0.13, -0.42)) - 0.016;
		float key_d = min(min(bow_d, shaft), min(min(collar1, collar2), min(min(bit1, bit2), min(min(bit3, bit4), bit_l))));

		float key_core = 1.0 - smoothstep(0.0, 0.022, key_d);
		float key_halo = exp(-max(key_d, 0.0) * 14.0) * 0.72;

		// Orbiting holographic telemetry ring around the Great Key.
		vec2 rp = rot2(kp, u_time * (0.55 + u_free * 0.45));
		float orbit_d = sd_ring(rp, 0.48, 0.006);
		float orbit_dash = step(0.15, sin(atan(rp.y, rp.x) * 8.0));
		float orbit_ring = (1.0 - smoothstep(0.0, 0.018, orbit_d)) * orbit_dash;

		// Corporate / Civic framing corner brackets & vertical ticker bars.
		vec2 q = abs(ps);
		float brk_h = sd_seg(q, vec2(0.56, 0.88), vec2(0.68, 0.88));
		float brk_v = sd_seg(q, vec2(0.68, 0.72), vec2(0.68, 0.88));
		float brackets = 1.0 - smoothstep(0.005, 0.020, min(brk_h, brk_v));

		// Animated vertical telemetry bars on left/right borders.
		float bar_x = step(0.60, q.x) * step(q.x, 0.65);
		float bar_cell = floor((ps.y + 1.0) * 14.0);
		float bar_on = step(0.35, sin(bar_cell * 1.7 - u_time * 3.8 + sign(ps.x) * 2.0));
		float bar_y = step(0.18, fract((ps.y + 1.0) * 14.0)) * step(fract((ps.y + 1.0) * 14.0), 0.78);
		float bars = bar_x * bar_y * bar_on * step(abs(ps.y), 0.62) * 0.65;

		vec3 key_c = mix(c_gold, c_cyan, 0.30 + 0.25 * sin(u_time * 1.8));
		key_c = mix(key_c, vec3(1.00, 0.94, 0.72), u_free * 0.65);
		vec3 hud_c = mix(c_mag, c_cyan, step(0.0, ps.x));

		col = mix(key_c, vec3(1.0, 0.98, 1.0), 0.45) * key_core * 2.9
			+ mix(c_mag, key_c, 0.55) * key_halo * 1.45
			+ c_cyan * orbit_ring * 1.55
			+ hud_c * (brackets * 1.6 + bars * 1.1);
		alpha = clamp(key_core + key_halo * 0.75 + orbit_ring * 0.7 + brackets * 0.8 + bars * 0.5, 0.0, 0.98);
	}

	// Blackout sputtering & projector drop-out.
	float drop_pulse = step(0.24, fract(sin(floor(u_time * 11.0) * 91.7) * 43758.5453));
	float black_gate = mix(1.0, (0.08 + 0.52 * drop_pulse) * (1.0 - u_blackout_surge * 0.82), u_blackout);
	// Chromatic magenta/cyan static noise flare during blackout glitches.
	vec3 glitch_tint = mix(c_mag, c_cyan, step(0.5, g_rnd));
	col = mix(col, glitch_tint * 2.2, g_active * 0.65);

	// Soft camera-angle grazing enhancement + scanline modulation.
	float mod_scan = mix(scan, 0.90 + 0.10 * scan, u_free);
	float final_boost = (1.0 + sweep_band + u_free * 0.52) * black_gate;

	// Edge vignette so projection plane edges are never visible as hard rectangles!
	float edge_fade = smoothstep(0.0, 0.08, uv.x) * (1.0 - smoothstep(0.92, 1.0, uv.x))
		* smoothstep(0.0, 0.06, uv.y) * (1.0 - smoothstep(0.94, 1.0, uv.y));

	ALBEDO = col * mod_scan * final_boost;
	ALPHA = clamp(alpha * edge_fade * black_gate * (0.82 + u_free * 0.18), 0.0, 0.96);
}
