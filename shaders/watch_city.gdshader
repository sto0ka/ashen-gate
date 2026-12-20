shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Chapter XV (ch15_watch) — The City That Watches: Master Gaslit Blue-Hour City Shader.
// Procedural brickwork, damp slate mansard roofs, dressed limestone, riveted cast iron,
// tarnished clockwork brass, verdigris copper domes, and shuttering gaslit tenement windows.
//
// Material encoding (UV2.x / INSTANCE_CUSTOM.x):
//   0.00  Soot-stained industrial brick & dressed stone tenements
//   0.18  Damp blue-hour Mansard slate shingles & pitched gables
//   0.36  Riveted dark cast-iron trusses, pylons, airship frames & watch towers
//   0.54  Tarnished antique brass clockwork, bezel rings & iris shutters
//   0.72  Verdigris oxidized copper domes, cupolas & cistern roofs
//   0.88  Weathered dark timber eaves, shutter frames & tram cables
//   1.00  Backlit frosted clock-dial glass & surveillance optics housing
//
// Emissive encoding (UV2.y / INSTANCE_CUSTOM.y):
//   0.00  Architectural masonry / metal (no self-emission beyond subtle blue-hour rim & gas bounce)
//   0.20  Multi-pane gaslit tenement windows (warm amber mullions, dims partially on curfew, blooms on verdict)
//   0.40  Wrought-iron gas streetlamp globes & tramcar passenger windows
//   0.60  Monumental Panopticon clock dial frosted glass & hour notches
//   0.80  Carbon-arc surveillance searchlight lens / active mechanical eye iris core
//   0.96  Curfew warning crimson-amber beacons, semaphore lamps & airship strobes

uniform float u_time = 0.0;
uniform float u_phase = 0.0;
uniform float u_curfew = 0.0;
uniform float u_verdict = 0.0;
uniform float u_blind = 0.0;
uniform bool u_use_instance_custom = false;

uniform vec3 u_fog_twilight : source_color = vec3(0.085, 0.145, 0.235);
uniform vec3 u_fog_horizon : source_color = vec3(0.165, 0.235, 0.340);
uniform vec3 u_gas_amber : source_color = vec3(1.00, 0.67, 0.28);
uniform vec3 u_gas_core : source_color = vec3(1.00, 0.87, 0.58);
uniform vec3 u_arc_cyan : source_color = vec3(0.76, 0.94, 1.00);
uniform vec3 u_curfew_red : source_color = vec3(1.00, 0.27, 0.14);

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying vec4 v_mat;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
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
	if (u_use_instance_custom) {
		v_mat = INSTANCE_CUSTOM;
	} else {
		float wseed = hash21(floor(wp.xz * 0.17) + floor(wp.y * 0.13));
		v_mat = vec4(UV2.x, UV2.y, clamp(COLOR.a, 0.0, 1.0), wseed);
	}

	// Subtle high-altitude wind sway on overhead tram & telegraph cables (mat ~ 0.88, aux > 0.02)
	if (v_mat.x > 0.80 && v_mat.x < 0.94 && v_mat.z > 0.02 && wp.y > 15.0) {
		float wave = sin(u_time * 1.45 + wp.x * 0.11 + wp.z * 0.09 + v_mat.w * 19.0);
		float gust = sin(u_time * 0.58 + wp.z * 0.05) * 0.5 + 0.5;
		float sway = wave * (0.08 + 0.09 * gust) * v_mat.z;
		wp.x += sway * 0.55;
		wp.z += sway * 0.80;
		wp.y -= abs(sway) * 0.25;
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
	vec2 tri = awn.y > 0.65 ? v_world_pos.xz : (awn.x > awn.z ? v_world_pos.zy : v_world_pos.xy);

	float n_big = vnoise(tri * 0.14 + vec2(seed * 7.3, seed * 3.1));
	float n_med = vnoise(tri * 0.62 + vec2(3.7, seed * 9.4));
	float n_fin = vnoise(tri * 2.40 + vec2(seed * 11.2, 5.8));
	float streak = vnoise(vec2(tri.x * 1.45, tri.y * 0.16 + seed * 5.0));

	// --- Base Material Synthesis ---
	vec3 base_col = COLOR.rgb;
	float rough = 0.78;
	float metal = 0.06;

	if (mat_id < 0.10) {
		// 0.00: Industrial brick & soot-washed limestone masonry
		float row = floor(tri.y * 2.6);
		float bx = fract(tri.x * 1.3 + mod(row, 2.0) * 0.5);
		float by = fract(tri.y * 2.6);
		float mortar = smoothstep(0.05, 0.11, bx) * smoothstep(0.05, 0.11, 1.0 - bx)
			* smoothstep(0.07, 0.15, by) * smoothstep(0.07, 0.15, 1.0 - by);
		float quoin = smoothstep(0.45, 0.78, n_big) * 0.16;
		float soot = smoothstep(0.35, 0.92, streak) * 0.28 + clamp(1.0 - v_world_pos.y * 0.025, 0.0, 0.30);
		vec3 brick = base_col * (0.64 + 0.36 * n_med) * mix(0.62, 1.08, mortar);
		brick = mix(brick, brick * vec3(1.12, 1.08, 1.02), quoin);
		base_col = brick * (1.0 - soot * 0.45);
		rough = mix(0.88, 0.64, n_fin * 0.5 + (1.0 - soot) * 0.3);
		metal = 0.03;
	} else if (mat_id < 0.27) {
		// 0.18: Damp Mansard slate shingles (catches crisp blue-hour twilight sheen)
		float shingle_y = fract(tri.y * 2.2);
		float shingle_x = fract(tri.x * 1.6 + floor(tri.y * 2.2) * 0.5);
		float edge = smoothstep(0.0, 0.12, shingle_y) * smoothstep(0.0, 0.08, shingle_x);
		base_col = base_col * (0.72 + 0.34 * edge) * (0.82 + 0.28 * n_med);
		rough = mix(0.34, 0.58, n_fin); // rain-damp slate
		metal = 0.14;
	} else if (mat_id < 0.45) {
		// 0.36: Riveted dark cast-iron trusses, towers & airship armor
		float panel = smoothstep(0.03, 0.08, fract(tri.x * 0.55)) * smoothstep(0.03, 0.08, fract(tri.y * 0.55));
		float rivet = smoothstep(0.86, 0.96, sin(tri.x * 18.0) * sin(tri.y * 18.0));
		base_col = base_col * mix(0.68, 1.06, panel) + vec3(0.04, 0.05, 0.065) * rivet;
		rough = mix(0.36, 0.56, n_med);
		metal = 0.78;
	} else if (mat_id < 0.63) {
		// 0.54: Tarnished antique clockwork brass & iris shutter louvers
		float brushed = 0.5 + 0.5 * sin(tri.x * 11.0 + n_med * 3.0);
		float patina = smoothstep(0.58, 0.92, n_big) * 0.35;
		vec3 tarnished = mix(base_col * (0.80 + 0.26 * brushed), vec3(0.18, 0.28, 0.24), patina);
		base_col = tarnished;
		rough = mix(0.24, 0.48, patina + n_fin * 0.25);
		metal = 0.86;
	} else if (mat_id < 0.80) {
		// 0.72: Verdigris oxidized copper domes & roof ridges
		float seam = smoothstep(0.03, 0.09, abs(fract(tri.x * 0.9) - 0.5));
		vec3 pat = mix(vec3(0.14, 0.34, 0.32), vec3(0.24, 0.50, 0.44), n_med);
		base_col = mix(base_col, pat, 0.68) * (0.82 + 0.22 * seam);
		rough = mix(0.38, 0.62, n_fin);
		metal = 0.64;
	} else if (mat_id < 0.94) {
		// 0.88: Dark weathered timber, shutter slats & steel cables
		float grain = 0.5 + 0.5 * sin(tri.y * 9.0 + n_med * 4.5);
		base_col = base_col * (0.76 + 0.28 * grain);
		rough = 0.72;
		metal = 0.18;
	} else {
		// 1.00: Frosted clock dial glass & lens housings
		base_col = base_col * (0.88 + 0.14 * n_med);
		rough = 0.22;
		metal = 0.25;
	}

	// --- Analytical Blue-Hour Skylight & Low Gaslight Street Bounce ---
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = clamp(dot(wn, view_dir), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.6);

	// Cool blue-hour sky light from zenith & northward twilight horizon
	float sky_up = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 sky_dir = normalize(vec3(-0.32, 0.64, -0.70));
	float moon_rim = clamp(dot(wn, sky_dir), 0.0, 1.0);
	// High-altitude iron/slate (airships, spires, roofs) catch crisp silver-cerulean twilight rim!
	float hi_rim = smoothstep(26.0, 62.0, v_world_pos.y);
	vec3 blue_hour_fill = mix(vec3(0.042, 0.072, 0.125), vec3(0.155, 0.245, 0.375), sky_up);
	vec3 twilight_rim = vec3(0.20, 0.34, 0.52) * (fres * (0.62 + 0.58 * hi_rim) + moon_rim * (0.36 + 0.34 * hi_rim));

	// Warm gaslight bounce rising onto lower tenement eaves, masonry & airship undersides
	float street_band = exp(-pow((v_world_pos.y - 6.0) / 14.5, 2.0));
	float under_catch = clamp(-wn.y * 0.52 + 0.48, 0.0, 1.0);
	float gas_flicker = 0.94 + 0.06 * sin(u_time * 3.7 + v_world_pos.x * 0.25 + v_world_pos.z * 0.19);
	float bounce_level = mix(1.0, 0.68, u_curfew) + u_verdict * 0.42;
	vec3 warm_bounce = u_gas_amber * (0.14 * street_band + 0.045 * hi_rim) * under_catch * gas_flicker * bounce_level;

	vec3 emission = base_col * (blue_hour_fill * 0.54 + twilight_rim * 0.72) + warm_bounce * (0.38 + base_col);

	// --- Emissive Surface Modes ---
	if (em_id > 0.12 && em_id < 0.30) {
		// 0.20: Crisp Victorian gaslit tenement windows (100% discrete cell hash — ZERO pixel speckle!)
		vec2 wuv = vec2(tri.x * 0.44, tri.y * 0.32);
		vec2 cell = floor(wuv);
		vec2 local = fract(wuv);
		// Discrete building-block hash from snapped world position (constant across every pixel of a window!)
		float bldg_hash = hash21(floor(v_world_pos.xz * 0.09) + vec2(3.1, 7.7));
		float win_rnd = hash21(cell + vec2(bldg_hash * 53.0, bldg_hash * 29.0));
		float warm_var = hash21(cell * 1.73 + vec2(11.4, bldg_hash * 19.0));

		// Recessed tall Victorian window opening surrounded by solid soot-brick pier & stone sill/lintel
		float pad_x = 0.23;
		float pad_bot = 0.19;
		float pad_top = 0.18;
		// Subtle arched upper lintel curve
		float arch = 0.055 * (1.0 - pow((local.x - 0.5) / 0.27, 2.0));
		float in_x = smoothstep(pad_x - 0.02, pad_x + 0.02, local.x)
			* smoothstep(pad_x - 0.02, pad_x + 0.02, 1.0 - local.x);
		float in_y = smoothstep(pad_bot - 0.02, pad_bot + 0.02, local.y)
			* smoothstep(pad_top - 0.02, pad_top + 0.02, 1.0 - local.y + max(arch, 0.0));
		float opening = in_x * in_y;

		// Fine dark wrought-iron sash mullions (2x3 Victorian panes)
		float m_v = smoothstep(0.016, 0.032, abs(local.x - 0.50));
		float m_h1 = smoothstep(0.016, 0.032, abs(local.y - 0.44));
		float m_h2 = smoothstep(0.016, 0.032, abs(local.y - 0.67));
		float mullions = m_v * m_h1 * m_h2;
		float pane = opening * mix(0.22, 1.0, mullions);

		// Dressed limestone windowsill bar just below each opening
		float sill = smoothstep(0.18, 0.21, local.x) * smoothstep(0.18, 0.21, 1.0 - local.x)
			* smoothstep(0.11, 0.13, local.y) * (1.0 - smoothstep(0.17, 0.19, local.y));

		// Lit probability: warm lived-in dusk (~48% lit), shuttered on curfew (~18%), warmly relit on verdict (~80%)!
		float threshold = mix(0.52, 0.82, u_curfew);
		threshold = mix(threshold, 0.20, u_verdict);
		float lit = step(threshold, win_rnd);
		float flick = 0.92 + 0.08 * sin(u_time * (1.8 + warm_var * 2.6) + win_rnd * 43.0);

		// Cozy interior gas-lamp glow gradient (brighter amber below, soft warm dusk shadow above + draped curtain)
		float v_grad = mix(1.08, 0.64, clamp((local.y - 0.2) / 0.65, 0.0, 1.0));
		float drape = mix(1.0, 0.58, smoothstep(0.55, 0.78, local.x) * step(0.55, warm_var));
		vec3 wcol = mix(vec3(0.98, 0.54, 0.18), u_gas_core, warm_var * 0.62);
		// Rare cool bluish-white gas-mantle attic window for painterly color contrast
		wcol = mix(wcol, vec3(0.62, 0.82, 0.94), step(0.91, warm_var) * (1.0 - u_verdict) * 0.58);
		float energy = mix(1.65, 2.25, u_verdict) * flick * v_grad * drape;

		// Solid soot-brick masonry around each window + dark blue-hour reflective unlit glass
		vec3 masonry = base_col * (0.62 + 0.24 * n_med);
		masonry = mix(masonry, vec3(0.32, 0.34, 0.38), sill * 0.72);
		vec3 dark_glass = mix(vec3(0.04, 0.07, 0.12), vec3(0.10, 0.16, 0.24), fres * 0.6 + local.y * 0.3);
		base_col = mix(masonry, mix(dark_glass, wcol * 0.48, lit), opening);
		rough = mix(0.84, mix(0.20, 0.34, lit), opening);
		emission = mix(emission, emission * 0.35 + wcol * pane * lit * energy, opening);
	} else if (em_id >= 0.30 && em_id < 0.50) {
		// 0.40: Gas streetlamp globes, dormer lanterns & warm tramcar/airship cabin windows
		float flick = 0.93 + 0.07 * sin(u_time * 4.8 + seed * 37.0 + v_world_pos.x * 0.4);
		float glow_scale = mix(1.0, 0.82, u_curfew * 0.45) + u_verdict * 0.26;
		vec3 gcol = mix(vec3(1.00, 0.60, 0.22), u_gas_core, 0.36 + 0.22 * ndv);
		base_col = gcol * 0.52;
		emission += gcol * (1.78 * flick * glow_scale);
	} else if (em_id >= 0.50 && em_id < 0.70) {
		// 0.60: Monumental Panopticon Clock Dial frosted backlit glass
		vec2 dial = (v_world_pos.xy - vec2(0.0, 44.0)) / 15.0;
		float r = length(dial);
		float ang = atan(dial.x, dial.y); // 0 at 12 o'clock, clockwise positive
		float norm_ang = fract(ang / TAU);

		// Subtle frosted lead-caming radial spokes + concentric brass rings
		float spoke = 1.0 - smoothstep(0.025, 0.055, abs(fract(norm_ang * 12.0 + 0.5) - 0.5));
		float ring_inner = 1.0 - smoothstep(0.018, 0.040, abs(r - 0.76));
		float ring_outer = 1.0 - smoothstep(0.018, 0.040, abs(r - 0.92));
		float lead = clamp(max(spoke * step(0.46, r), max(ring_inner, ring_outer)), 0.0, 1.0);

		// Curfew quarter (9 o'clock to 12 o'clock -> norm_ang in [0.75, 1.0]) tinted subtly vermilion-amber!
		float in_curfew_arc = smoothstep(0.745, 0.755, norm_ang) * (1.0 - u_verdict * 0.85);
		// Sweeping radial highlight following u_phase!
		float delta_a = abs(fract(norm_ang - u_phase + 0.5) - 0.5);
		float sweep_glow = exp(-delta_a * delta_a * 110.0) * 0.55;

		vec3 dial_warm = mix(vec3(0.88, 0.72, 0.44), vec3(0.66, 0.82, 0.92), 0.28 * (1.0 - u_verdict));
		vec3 dial_curfew = mix(dial_warm, vec3(1.00, 0.42, 0.22), in_curfew_arc * (0.45 + 0.45 * u_curfew));
		vec3 dial_col = mix(dial_curfew, u_gas_core, u_verdict * 0.42);
		float radial_fall = smoothstep(1.04, 0.52, r) * (0.72 + 0.28 * sin(u_time * 0.9 + r * 6.0));
		float blind_dim = mix(1.0, 0.58, u_blind);
		float dial_energy = (1.35 + sweep_glow + u_curfew * 0.35 + u_verdict * 0.30) * radial_fall * blind_dim;

		base_col = mix(dial_col * 0.5, vec3(0.07, 0.08, 0.10), lead);
		emission = mix(dial_col * dial_energy, vec3(0.03, 0.04, 0.06), lead * 0.85);
	} else if (em_id >= 0.70 && em_id < 0.88) {
		// 0.80: Carbon-arc searchlight lens / active mechanical eye optic core
		float hum = 0.92 + 0.08 * sin(u_time * 18.0 + seed * 19.0);
		float focus = pow(ndv, 1.35);
		vec3 lens_col = mix(u_arc_cyan, vec3(1.00, 0.96, 0.86), focus * 0.65);
		lens_col = mix(lens_col, vec3(1.00, 0.82, 0.50), u_verdict * 0.72);
		lens_col = mix(lens_col, vec3(1.00, 0.78, 0.58), u_curfew * 0.25 * (1.0 - u_verdict));
		// aux modulates active strength (0 = default full glare, > 0 = explicit dim/bright multiplier)
		float power = (2.60 + 1.15 * u_curfew) * hum * (aux > 0.01 ? aux : 1.0);
		base_col = lens_col * 0.4;
		emission = lens_col * power;
	} else if (em_id >= 0.88) {
		// 0.96: Curfew warning crimson-amber beacons, semaphore lamps & airship strobes
		float strobe = pow(0.5 + 0.5 * sin(u_time * (2.6 + u_curfew * 4.2) + seed * 29.0), 3.0);
		float level = mix(0.45 + 0.55 * strobe, 0.85 + 0.95 * strobe, u_curfew);
		vec3 bcol = mix(u_curfew_red, u_gas_amber, u_verdict * 0.82);
		base_col = bcol * 0.45;
		emission = bcol * (1.65 * level * mix(1.0, 0.65, u_verdict));
	}

	// --- Blue-Hour Atmospheric Aerial Perspective (soft integration into distant twilight mist) ---
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float fog_t = clamp((cam_dist - 28.0) / 150.0, 0.0, 1.0);
	fog_t = fog_t * fog_t * (3.0 - 2.0 * fog_t) * 0.56;
	float h_mix = clamp((v_world_pos.y + 8.0) / 86.0, 0.0, 1.0);
	vec3 atm_col = mix(u_fog_horizon, u_fog_twilight, h_mix);
	atm_col = mix(atm_col, vec3(0.24, 0.25, 0.30), u_verdict * 0.32);

	ALBEDO = mix(base_col, atm_col, fog_t * 0.72);
	ROUGHNESS = clamp(rough, 0.14, 0.96);
	METALLIC = clamp(metal, 0.0, 0.94);
	// Preserve bright gaslights and searchlight optics punching through the blue-hour mist!
	float em_keep = em_id > 0.12 ? (1.0 - fog_t * 0.34) : (1.0 - fog_t * 0.68);
	EMISSION = emission * em_keep + atm_col * (fog_t * 0.26);
}
