shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Chapter XVII (ch17_briars) — The Crown of Briars: Master Mountain Kingdom Shader.
// Procedural storm-carved basalt crags, weathered Gothic ashlar fortresses, collapsing stone
// bridges, damp slate roofs, twisted iron-bark thorns, rusted forged iron chains, and
// wind-whipped tattered banners under a copper-dusk eclipsed sun.
//
// Material encoding (UV2.x):
//   0.00  Storm-carved basalt & layered mountain crag rock (strata, wet ridges, highland moss)
//   0.18  Weathered Gothic ashlar masonry (fortresses, collapsing viaduct arches, piers)
//   0.36  Weathered dark fortress slate shingles & worn stone cornices
//   0.54  Twisted iron-bark giant briar wood & serrated thorns
//   0.72  Rusted forged iron chains, tie-rods & portcullis bars (sways when COLOR.a > 0.02)
//   0.88  Tattered weathered fortress banners & pennants (wind-whips when COLOR.a > 0.02)
//
// Emissive encoding (UV2.y):
//   0.00  Standard lit rock, masonry, iron or thorn
//   0.25  Ruined Gothic lancet windows (dark under eclipse, warmly rekindled on briars_done)
//   0.55  Fortress & bridge watch-braziers (flickering copper firelight, blooms on briars_done)
//   0.85  Broken Crown fracture veins (smoldering ember cracks -> radiant gilded sap on briars_done)

uniform float u_time = 0.0;
uniform float u_done = 0.0;
uniform float u_storm_flash = 0.0;

uniform vec3 u_sun_dir = vec3(0.0, 0.40, -0.9165);
uniform vec3 u_dusk_horizon : source_color = vec3(0.46, 0.20, 0.11);
uniform vec3 u_dusk_zenith : source_color = vec3(0.055, 0.060, 0.105);
uniform vec3 u_done_horizon : source_color = vec3(0.76, 0.48, 0.22);
uniform vec3 u_done_zenith : source_color = vec3(0.13, 0.145, 0.235);
uniform vec3 u_copper_rim : source_color = vec3(1.00, 0.44, 0.14);
uniform vec3 u_gold_rim : source_color = vec3(1.00, 0.80, 0.38);
uniform vec3 u_ember_col : source_color = vec3(1.00, 0.56, 0.18);

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying vec4 v_mat;

float hash21(vec2 p) {
	p = fract(p * vec2(127.34, 456.21));
	p += dot(p, p + 34.45);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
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
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float wseed = hash21(floor(wp.xz * 0.13) + floor(wp.y * 0.11));
	v_mat = vec4(UV2.x, UV2.y, clamp(COLOR.a, 0.0, 1.0), wseed);

	// Mountain gale motion on dangling chains (mat ~ 0.72) & tattered banners (mat ~ 0.88)
	if (v_mat.x > 0.65 && v_mat.z > 0.02) {
		float gale = mix(1.0, 0.52, u_done);
		float is_banner = step(0.80, v_mat.x);
		float speed = mix(1.8, 4.6, is_banner);
		float wave1 = sin(u_time * speed + wp.y * 0.55 + wp.x * 0.22 + v_mat.w * 19.0);
		float wave2 = cos(u_time * (speed * 1.73) - wp.z * 0.31 + wp.y * 0.95);
		float gust = 0.68 + 0.32 * sin(u_time * 0.72 + wp.x * 0.04 + wp.z * 0.03);
		float amp = mix(0.28, 0.52, is_banner) * v_mat.z * gale * gust;

		wp.x += (wave1 * 0.72 + wave2 * 0.28 + 0.38 * is_banner * gale * v_mat.z) * amp;
		wp.z += (wave2 * 0.65 + wave1 * 0.25) * amp;
		wp.y -= abs(wave1) * 0.12 * amp;
		VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
	}

	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mat_id = clamp(v_mat.x, 0.0, 1.0);
	float em_id = clamp(v_mat.y, 0.0, 1.0);
	float aux = clamp(v_mat.z, 0.0, 1.0);
	float seed = v_mat.w;

	vec3 wn = normalize(v_world_nrm);
	vec3 awn = abs(wn);
	vec2 tri = awn.y > 0.68 ? v_world_pos.xz : (awn.x > awn.z ? v_world_pos.zy : v_world_pos.xy);

	float n_big = vnoise(tri * 0.09 + vec2(seed * 5.7, seed * 2.9));
	float n_med = vnoise(tri * 0.42 + vec2(3.1, seed * 8.3));
	float n_fin = vnoise(tri * 1.85 + vec2(seed * 12.4, 4.9));
	float streak = vnoise(vec2(tri.x * 1.15, tri.y * 0.14 + seed * 6.0));

	vec3 base_col = COLOR.rgb;
	float rough = 0.84;
	float metal = 0.04;

	if (mat_id < 0.09) {
		// 0.00: Storm-carved volcanic basalt & jagged mountain crags
		float strata_y = v_world_pos.y * 0.22 + n_big * 1.9 + sin(v_world_pos.x * 0.05 + v_world_pos.z * 0.05) * 0.45;
		float strata = 0.5 + 0.5 * sin(strata_y * 2.4);
		float crack = smoothstep(0.04, 0.12, abs(fract(tri.x * 0.28 + n_med * 0.48) - 0.5));
		float ridge_var = 0.72 + 0.28 * n_big;
		float shelf_moss = smoothstep(0.50, 0.80, wn.y) * smoothstep(0.32, 0.76, n_big)
			* (1.0 - smoothstep(24.0, 52.0, v_world_pos.y));
		float damp_sheen = smoothstep(0.45, 0.84, streak) * (1.0 - u_done * 0.40);
		float chasm_ao = clamp((v_world_pos.y + 22.0) / 38.0, 0.26, 1.0);

		vec3 rock = base_col * ridge_var * (0.76 + 0.16 * strata + 0.20 * n_med) * mix(0.62, 1.04, crack);
		vec3 moss_col = mix(vec3(0.11, 0.13, 0.07), vec3(0.22, 0.21, 0.10), u_done * 0.55 + n_fin * 0.45);
		rock = mix(rock, moss_col, shelf_moss * 0.48);
		rock *= mix(0.76, 1.0, chasm_ao);
		base_col = rock;
		rough = mix(0.92, 0.44, damp_sheen * 0.55 + n_fin * 0.18);
		metal = 0.06;
	} else if (mat_id < 0.27) {
		// 0.18: Weathered Souls-style Gothic ashlar masonry (fortresses & collapsing bridges)
		float row = floor(tri.y * 1.45);
		float bx = fract(tri.x * 0.72 + mod(row, 2.0) * 0.5);
		float by = fract(tri.y * 1.45);
		float mortar = smoothstep(0.035, 0.085, bx) * smoothstep(0.035, 0.085, 1.0 - bx)
			* smoothstep(0.05, 0.11, by) * smoothstep(0.05, 0.11, 1.0 - by);
		float block_var = hash21(vec2(floor(tri.x * 0.72 + mod(row, 2.0) * 0.5), row));
		float grime = smoothstep(0.32, 0.90, streak) * 0.34;
		float lichen = smoothstep(0.55, 0.84, wn.y) * smoothstep(0.42, 0.78, n_med) * 0.42;

		vec3 stone = base_col * (0.72 + 0.28 * block_var) * (0.76 + 0.28 * n_med) * mix(0.56, 1.08, mortar);
		stone = mix(stone, vec3(0.16, 0.17, 0.10), lichen);
		base_col = stone * (1.0 - grime * 0.42);
		rough = mix(0.88, 0.62, n_fin * 0.45 + (1.0 - grime) * 0.22);
		metal = 0.05;
	} else if (mat_id < 0.45) {
		// 0.36: Weathered dark slate fortress roofs & pitched spires
		float sy = fract(tri.y * 2.0);
		float sx = fract(tri.x * 1.4 + floor(tri.y * 2.0) * 0.5);
		float edge = smoothstep(0.0, 0.14, sy) * smoothstep(0.0, 0.10, sx);
		base_col = base_col * (0.68 + 0.36 * edge) * (0.80 + 0.26 * n_med);
		rough = mix(0.34, 0.60, n_fin);
		metal = 0.16;
	} else if (mat_id < 0.63) {
		// 0.54: Twisted iron-bark giant briar wood & colossal serrated thorns
		float twist = tri.x * 2.4 + tri.y * 0.85 + n_big * 3.6;
		float fiber = 0.5 + 0.5 * sin(twist * 4.2 + n_med * 3.0);
		float knot = smoothstep(0.62, 0.92, n_med);
		vec3 bark = base_col * (0.58 + 0.46 * fiber) * mix(1.0, 0.72, knot);
		// Subtle copper-iron mineral luster along raised briar ridges
		bark += vec3(0.07, 0.035, 0.02) * smoothstep(0.72, 0.96, fiber);
		base_col = bark;
		rough = mix(0.74, 0.38, fiber * 0.6 + n_fin * 0.2);
		metal = 0.24;
	} else if (mat_id < 0.80) {
		// 0.72: Rusted forged iron chains, bridge tie-rods & gate ironwork
		float rust = smoothstep(0.42, 0.82, n_med);
		vec3 iron = mix(base_col * (0.76 + 0.28 * n_fin), vec3(0.34, 0.15, 0.08), rust * 0.58);
		base_col = iron;
		rough = mix(0.36, 0.76, rust);
		metal = mix(0.84, 0.36, rust);
	} else {
		// 0.88: Tattered fortress banners & weathered cloth pennants
		float weave = 0.86 + 0.14 * sin(tri.x * 16.0) * sin(tri.y * 16.0);
		float fray = smoothstep(0.35, 0.85, n_med);
		base_col = base_col * weave * (0.72 + 0.34 * fray);
		rough = 0.88;
		metal = 0.02;
	}

	// --- Analytical Copper-Dusk Eclipse & Post-Completion Golden Twilight Lighting ---
	vec3 sun_d = normalize(u_sun_dir);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = clamp(dot(wn, view_dir), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.55);

	float ndl = clamp(dot(wn, sun_d), 0.0, 1.0);
	float wrap_sun = clamp((dot(wn, sun_d) + 0.32) / 1.32, 0.0, 1.0);
	// Backlit eclipse silhouette rim: surfaces grazing away from camera toward northern sun!
	float back_align = clamp(dot(-view_dir, sun_d) * 0.5 + 0.5, 0.0, 1.0);
	float sun_side = clamp(dot(wn, sun_d) * 0.5 + 0.5, 0.0, 1.0);
	float alt_catch = smoothstep(6.0, 58.0, v_world_pos.y);

	vec3 sky_low = mix(vec3(0.11, 0.075, 0.085), vec3(0.24, 0.165, 0.125), u_done);
	vec3 sky_high = mix(vec3(0.055, 0.068, 0.125), vec3(0.18, 0.185, 0.25), u_done);
	float sky_up = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 sky_fill = mix(sky_low, sky_high, sky_up);

	vec3 rim_col = mix(u_copper_rim, u_gold_rim, u_done * 0.82);
	float rim_power = fres * (0.48 + 0.65 * sun_side) * (0.62 + 0.58 * back_align) * (0.58 + 0.52 * alt_catch);
	float direct_power = mix(0.22, 0.58, u_done) * pow(wrap_sun, 1.45) + ndl * mix(0.14, 0.38, u_done);

	// Subtle distant storm-lightning sheet graze along high crags & fortress spires before briars_done
	vec3 storm_dir = normalize(vec3(-0.55, 0.72, -0.42));
	float storm_catch = clamp(dot(wn, storm_dir), 0.0, 1.0) * smoothstep(14.0, 52.0, v_world_pos.y);
	vec3 storm_light = vec3(0.86, 0.62, 0.44) * u_storm_flash * (1.0 - u_done) * (storm_catch * 0.85 + fres * 0.35);

	// Warm chasm/horizon under-bounce from copper twilight scattering
	float under_catch = clamp(-wn.y * 0.45 + 0.55, 0.0, 1.0);
	vec3 warm_bounce = mix(vec3(0.24, 0.10, 0.05), vec3(0.42, 0.24, 0.11), u_done) * under_catch * (0.22 + 0.18 * alt_catch);

	vec3 emission = base_col * (sky_fill * mix(0.56, 0.82, u_done) + rim_col * direct_power)
		+ rim_col * rim_power * (0.36 + base_col * 0.85)
		+ warm_bounce * (0.32 + base_col * 0.75)
		+ storm_light * (0.42 + base_col * 0.65);

	// --- Emissive Architectural & Crown Modes ---
	if (em_id > 0.12 && em_id < 0.40) {
		// 0.25: Tall narrow Souls-style Gothic cathedral lancet slits (widely spaced, monumental!)
		vec2 wuv = vec2(tri.x * 0.20, tri.y * 0.13);
		vec2 cell = floor(wuv);
		vec2 local = fract(wuv);
		float b_hash = hash21(floor(v_world_pos.xz * 0.07) + vec2(4.3, 9.1));
		float w_rnd = hash21(cell + vec2(b_hash * 41.0, b_hash * 23.0));

		// Tall recessed pointed Gothic lancet opening
		float dx = abs(local.x - 0.5) * 2.0;
		float arch_top = 0.84 - 0.34 * pow(dx / 0.28, 1.45);
		float in_w = smoothstep(0.30, 0.22, dx)
			* smoothstep(0.16, 0.21, local.y)
			* smoothstep(arch_top + 0.03, arch_top - 0.02, local.y);
		float mullion = smoothstep(0.022, 0.044, abs(local.x - 0.5))
			* smoothstep(0.02, 0.045, abs(local.y - 0.48));
		float pane = in_w * mix(0.16, 1.0, mullion);

		// Desolate abandoned ruins under eclipse (~10% faint dying ember); sparse sacred rekindling (~36%) on briars_done
		float thresh = mix(0.90, 0.64, u_done);
		float lit = step(thresh, w_rnd);
		float flick = 0.90 + 0.10 * sin(u_time * (2.0 + w_rnd * 2.8) + w_rnd * 37.0);
		vec3 win_col = mix(vec3(0.96, 0.34, 0.10), vec3(1.00, 0.68, 0.26), u_done * 0.72 + w_rnd * 0.28);
		float win_energy = mix(0.95, 1.75, u_done) * flick;

		vec3 dark_recess = mix(vec3(0.015, 0.018, 0.028), rim_col * 0.20, fres * 0.65);
		base_col = mix(base_col, mix(dark_recess, win_col * 0.42, lit), in_w);
		rough = mix(rough, 0.28, in_w);
		emission = mix(emission, emission * 0.22 + win_col * pane * lit * win_energy, in_w);
	} else if (em_id >= 0.40 && em_id < 0.70) {
		// 0.55: Watch-braziers & ruined viaduct fire bowls
		float flick = 0.84 + 0.16 * sin(u_time * 7.4 + seed * 31.0 + v_world_pos.x * 0.4)
			* (0.90 + 0.10 * cos(u_time * 13.1 + v_world_pos.z * 0.5));
		vec3 fire_c = mix(vec3(1.00, 0.42, 0.12), vec3(1.00, 0.78, 0.38), 0.30 + 0.55 * u_done + 0.15 * ndv);
		float power = mix(2.05, 2.95, u_done) * flick;
		base_col = fire_c * 0.45;
		emission += fire_c * power;
	} else if (em_id >= 0.70) {
		// 0.85: Broken Crown fractured thorn-tip veins (thin glowing ember cracks inside dark iron-bark)
		float crack_wave = abs(sin(v_world_pos.y * 0.95 + v_world_pos.x * 0.55 + n_med * 5.2));
		float vein_pat = smoothstep(0.84, 0.97, 1.0 - crack_wave);
		float pulse = 0.78 + 0.22 * sin(u_time * 1.9 + v_world_pos.y * 0.18 + seed * 17.0);
		vec3 vein_col = mix(vec3(1.00, 0.34, 0.08), vec3(1.00, 0.80, 0.34), u_done * 0.88);
		float vein_str = mix(0.55, 2.35, u_done) * vein_pat * pulse * (0.35 + 0.65 * aux);
		emission += vein_col * vein_str;
	}

	// --- Layered Copper-Dusk Aerial Perspective (clear foreground/midground/sovereign separation) ---
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float fog_t = clamp((cam_dist - 32.0) / 146.0, 0.0, 1.0);
	fog_t = fog_t * fog_t * (3.0 - 2.0 * fog_t) * mix(0.58, 0.48, u_done);

	float h_mix = clamp((v_world_pos.y + 10.0) / 88.0, 0.0, 1.0);
	vec3 hor_col = mix(u_dusk_horizon, u_done_horizon, u_done);
	vec3 zen_col = mix(u_dusk_zenith, u_done_zenith, u_done);
	vec3 atm_col = mix(hor_col, zen_col, pow(h_mix, 0.78));
	// Forward copper sun-scatter glow in haze when looking north toward the eclipsed sun
	float sun_scatter = pow(clamp(dot(-view_dir, sun_d), 0.0, 1.0), 3.2);
	atm_col += mix(vec3(0.48, 0.17, 0.06), vec3(0.58, 0.34, 0.12), u_done) * sun_scatter * 0.78;
	atm_col += vec3(0.24, 0.16, 0.12) * u_storm_flash * (1.0 - u_done) * 0.45;

	ALBEDO = mix(base_col, atm_col, fog_t * 0.72);
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = mix(emission, atm_col * 0.78, fog_t * 0.58);
}
