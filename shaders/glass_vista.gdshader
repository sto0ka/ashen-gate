shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Ashen Gate IX: The Glass Parish (ch9_glass) — Midnight Cyberpunk Neo-Gothic / Art Nouveau Skyline Shader
// Supports both MultiMesh batches (u_use_instance_custom = true) and merged SurfaceTool
// sector assemblies (u_use_instance_custom = false, reading UV2 + COLOR).
//
// Material encoding (v_mat_data):
//   x = mat_type : 0.00 Wet Obsidian Slate / Gothic Masonry
//                  0.25 Cast Iron / Art Nouveau Filigree
//                  0.50 Midnight Glass Curtain Wall
//                  0.75 Tarnished Brass / Patina Arch Trim
//                  1.00 Overhead Power / Data Cable (wind sway)
//   y = em_mode  : 0.00 Non-emissive wet architecture
//                  0.22 Procedural high-rise window grid (cyan / magenta / amber / violet)
//                  0.45 Electric Cyan neon architectural rib / catwalk strip / train cabin
//                  0.65 Electric Magenta neon rib / rose tracery / buttress vein
//                  0.85 Warm Gold-Amber cathedral glass / emergency aircraft beacon
//                  0.98 Blazing Headlight / Taillight / Surge Arc core
//   z = aux      : Sway weight for cables (mat_type > 0.92), OR sector outage group [0..1]
//   w = seed     : Per-instance / per-building deterministic seed [0..1]

uniform float u_time = 0.0;
uniform float u_blackout = 0.0;
uniform float u_blackout_surge = 0.0;
uniform float u_free = 0.0;
uniform float u_free_wave = 0.0;
uniform bool u_use_instance_custom = true;
uniform float u_haze_strength = 1.0;

uniform vec3 u_cyan : source_color = vec3(0.06, 0.92, 1.00);
uniform vec3 u_magenta : source_color = vec3(1.00, 0.14, 0.62);
uniform vec3 u_violet : source_color = vec3(0.62, 0.24, 1.00);
uniform vec3 u_amber : source_color = vec3(1.00, 0.68, 0.24);
uniform vec3 u_gold_free : source_color = vec3(1.00, 0.88, 0.56);
uniform vec3 u_emergency : source_color = vec3(1.00, 0.14, 0.10);
uniform vec3 u_haze_midnight : source_color = vec3(0.055, 0.068, 0.128);
uniform vec3 u_haze_horizon : source_color = vec3(0.165, 0.105, 0.245);

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying vec4 v_mat_data;

float hash21(vec2 p) {
	p = fract(p * vec2(127.13, 311.71));
	p += dot(p, p + 41.37);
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
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	if (u_use_instance_custom) {
		v_mat_data = INSTANCE_CUSTOM;
	} else {
		float w_seed = fract(sin(dot(floor(wp.xz * 0.08), vec2(12.9898, 78.233))) * 43758.5453);
		float aux_val = clamp(COLOR.a, 0.0, 1.0);
		v_mat_data = vec4(UV2.x, UV2.y, aux_val, w_seed);
	}

	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float sway_w = clamp(v_mat_data.z, 0.0, 1.0);
	float seed = v_mat_data.w;

	// Subtle bounded wind sway on overhead sagging cables (mat_type ~ 1.0).
	if (mat_type > 0.92 && sway_w > 0.01) {
		float gust = sin(u_time * 2.1 + seed * 23.0 + wp.x * 0.06 + wp.z * 0.05);
		float tremor = sin(u_time * 5.3 + seed * 37.0) * 0.25;
		float disp = clamp((gust * 0.75 + tremor) * sway_w * 0.28, -0.32, 0.32);
		wp.z += disp;
		wp.y -= abs(disp) * 0.08;
		VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
	}

	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float em_mode = clamp(v_mat_data.y, 0.0, 1.0);
	float sector_id = clamp(v_mat_data.z, 0.0, 1.0);
	float seed = v_mat_data.w;

	vec3 wn = normalize(v_world_nrm);
	vec3 awn = abs(wn);
	vec2 tri_uv = awn.y > 0.65 ? v_world_pos.xz : (awn.x > awn.z ? v_world_pos.zy : v_world_pos.xy);

	float n_macro = noise2d(tri_uv * 0.14 + vec2(seed * 9.3, seed * 3.7));
	float n_mid = noise2d(tri_uv * 0.68 + vec2(seed * 5.1, 2.3));
	float n_fine = noise2d(tri_uv * 2.60 + vec2(1.9, seed * 7.4));

	// Rain runoff streaks & Art Nouveau / Gothic stonework courses.
	float rain_streak = noise2d(vec2(tri_uv.x * 1.45 + seed * 7.0, v_world_pos.y * 0.14 + u_time * 0.35));
	float rain_sheen = smoothstep(0.42, 0.85, rain_streak);
	float course_y = abs(fract(v_world_pos.y * 0.36) - 0.5);
	float course_x = abs(fract((tri_uv.x + floor(v_world_pos.y * 0.36) * 0.5) * 0.20) - 0.5);
	float mortar = smoothstep(0.455, 0.496, course_y) + smoothstep(0.465, 0.498, course_x) * 0.65;

	// Art Nouveau fluted mullions / iron panel seams.
	float rib_x = smoothstep(0.44, 0.495, abs(fract(tri_uv.x * 0.62) - 0.5));
	float rib_y = smoothstep(0.45, 0.496, abs(fract(v_world_pos.y * 0.26) - 0.5));
	float seam = clamp(rib_x * 0.7 + rib_y * 0.55, 0.0, 1.0);

	// 1. Rain-slicked Obsidian Slate / Dark Gothic Masonry (mat ~ 0.00)
	vec3 slate_col = mix(vec3(0.058, 0.068, 0.098), vec3(0.115, 0.125, 0.165), n_macro * 0.65 + n_fine * 0.35);
	slate_col *= (1.0 - mortar * 0.28);
	slate_col = mix(slate_col, vec3(0.042, 0.056, 0.088), rain_sheen * 0.30);

	// 2. Cast Iron / Art Nouveau Filigree Metalwork (mat ~ 0.25)
	vec3 iron_col = mix(vec3(0.085, 0.102, 0.132), vec3(0.165, 0.195, 0.235), n_mid * 0.6 + n_fine * 0.4);
	iron_col *= (1.0 - seam * 0.22);
	iron_col = mix(iron_col, vec3(0.08, 0.17, 0.19), smoothstep(0.62, 0.90, n_macro) * 0.25);

	// 3. Midnight Curtain-Wall Glass (mat ~ 0.50)
	vec3 glass_col = mix(vec3(0.040, 0.068, 0.125), vec3(0.095, 0.135, 0.220), n_macro * 0.55 + rain_sheen * 0.45);
	glass_col *= (1.0 - seam * 0.42);

	// 4. Tarnished Art Nouveau Brass / Patina Crown Trim (mat ~ 0.75)
	vec3 brass_col = mix(vec3(0.36, 0.27, 0.15), vec3(0.68, 0.52, 0.27), n_macro * 0.55 + n_fine * 0.45);
	brass_col = mix(brass_col, vec3(0.14, 0.34, 0.33), smoothstep(0.60, 0.88, n_mid) * 0.36);

	// 5. Overhead Insulated Cable (mat ~ 1.00)
	vec3 cable_col = vec3(0.055, 0.062, 0.078);

	float w_iron = smoothstep(0.10, 0.25, mat_type) * (1.0 - smoothstep(0.30, 0.44, mat_type));
	float w_glass = smoothstep(0.36, 0.50, mat_type) * (1.0 - smoothstep(0.56, 0.68, mat_type));
	float w_brass = smoothstep(0.62, 0.75, mat_type) * (1.0 - smoothstep(0.82, 0.93, mat_type));
	float w_cable = smoothstep(0.88, 0.98, mat_type);
	float w_slate = clamp(1.0 - w_iron - w_glass - w_brass - w_cable, 0.0, 1.0);

	vec3 surf_col = slate_col * w_slate
		+ iron_col * w_iron
		+ glass_col * w_glass
		+ brass_col * w_brass
		+ cable_col * w_cable;
	surf_col *= COLOR.rgb;

	float metal = w_slate * 0.12 + w_iron * 0.78 + w_glass * 0.38 + w_brass * 0.86 + w_cable * 0.45;
	float rough = w_slate * 0.54 + w_iron * 0.36 + w_glass * 0.14 + w_brass * 0.32 + w_cable * 0.48;
	rough = clamp(rough - rain_sheen * 0.18 + (n_mid - 0.5) * 0.10, 0.08, 0.88);

	// Rolling city grid outage factor during blackout phase.
	// Sector cells flicker and drop out in cascading waves, leaving sparse backup cells alive.
	vec2 block_cell = floor(v_world_pos.xz * 0.045);
	float block_rnd = hash21(block_cell + vec2(sector_id * 11.3, 3.7));
	float wave_cycle = fract(u_time * 0.22 + block_rnd * 1.35 + v_world_pos.z * 0.005);
	float sector_out = smoothstep(0.18, 0.34, wave_cycle) * (1.0 - smoothstep(0.76, 0.92, wave_cycle));
	float buzz_flicker = step(-0.22, sin(u_time * (19.0 + block_rnd * 27.0) + block_rnd * 41.0)
		* sin(u_time * (37.0 + seed * 17.0)));
	float outage_dip = clamp(u_blackout * (0.62 + 0.38 * sector_out) + u_blackout_surge * 0.65, 0.0, 1.0);
	float grid_power = clamp(1.0 - outage_dip * (1.0 - 0.18 * buzz_flicker), 0.02, 1.0);

	// Finale ascending liberation wave (sweeps bottom-to-top and north-to-south).
	float free_sweep = smoothstep(-10.0, 78.0, v_world_pos.y * 0.75 + u_free_wave * 115.0 - 25.0);
	float free_boost = u_free * (0.45 + 0.55 * free_sweep);

	vec3 emission = vec3(0.0);

	if (em_mode > 0.10) {
		if (em_mode < 0.34) {
			// Procedural Gothic/Art-Nouveau high-rise window grid with arched lintels & varied room hues.
			vec2 win_uv = vec2(tri_uv.x * 0.54, v_world_pos.y * 0.34);
			vec2 cell = floor(win_uv);
			vec2 sub = fract(win_uv);

			// Pointed lancet / Art Nouveau arched window mask.
			float arch_top = 0.84 - pow(abs(sub.x - 0.5) * 2.0, 1.8) * 0.22;
			float mullion = 1.0 - smoothstep(0.46, 0.50, abs(sub.x - 0.5)) * 0.0;
			float center_bar = 1.0 - (1.0 - smoothstep(0.0, 0.055, abs(sub.x - 0.5))) * 0.45;
			float pane = step(0.16, sub.x) * step(sub.x, 0.84) * step(0.14, sub.y) * step(sub.y, arch_top) * center_bar * mullion;
			// Suppress windows on nearly-horizontal roof tops.
			pane *= (1.0 - smoothstep(0.55, 0.80, awn.y));

			float pr = hash21(cell + vec2(seed * 19.3, block_rnd * 7.1));
			float pr2 = hash21(cell * 1.37 + vec2(3.1, seed * 29.0));
			float lit_live = step(0.34, pr);
			// Floor bands of dark mechanical stories every ~7 floors for authentic skyline rhythm.
			float mech_band = step(0.16, fract(cell.y * 0.142 + seed * 0.3));
			lit_live *= mech_band;

			// In blackout, most windows fail; a few flicker or drop to dim red emergency stairwells.
			float backup_stair = step(0.91, pr) * step(0.42, pr2);
			float lit_blackout = step(0.84, pr) * buzz_flicker * 0.55;
			float lit_free = step(0.18, pr) * mech_band;

			float lit = mix(lit_live, lit_blackout, u_blackout);
			lit = mix(lit, lit_free, free_boost);

			// Rich cyberpunk interior palette: cool cyan-blue offices, warm amber flats, magenta/violet lounges.
			vec3 w_col = mix(u_cyan * 0.85, u_amber, step(0.42, pr2));
			w_col = mix(w_col, u_magenta, step(0.76, pr2));
			w_col = mix(w_col, u_violet, step(0.90, pr2));
			// Vertical gradient inside each room (brighter ceiling fixture).
			float room_grad = 0.68 + 0.42 * smoothstep(0.15, 0.82, sub.y);

			vec3 free_tint = mix(u_cyan, u_gold_free, smoothstep(0.35, 0.85, pr2));
			free_tint = mix(free_tint, u_magenta, step(0.82, pr2) * 0.65);
			w_col = mix(w_col, free_tint, free_boost * 0.55);

			float energy = (1.75 + 0.75 * pr) * mix(1.0, 1.48, free_boost);
			emission = w_col * pane * lit * room_grad * energy * mix(1.0, grid_power, u_blackout * 0.85);
			// Emergency red stairwell strips survive blackout.
			emission += u_emergency * pane * backup_stair * u_blackout * 1.65;
			surf_col = mix(surf_col, w_col * 0.38, pane * lit * 0.60);
		} else if (em_mode < 0.55) {
			// Electric Cyan Neon architectural rib / catwalk runner / train cabin glow.
			float pulse = 0.86 + 0.14 * sin(u_time * 3.1 - v_world_pos.y * 0.22 + seed * 9.0);
			float surge_spark = pow(max(0.0, sin(u_time * 24.0 + seed * 47.0)), 8.0) * u_blackout;
			vec3 c = mix(u_cyan, mix(u_cyan, u_gold_free, 0.28), free_boost);
			float e = mix(3.1 * pulse, 3.1 * grid_power * 0.32 + surge_spark * 2.8, u_blackout);
			e = mix(e, 4.2 * (0.9 + 0.1 * sin(u_time * 4.5 - v_world_pos.y * 0.3)), free_boost);
			emission = c * e;
			surf_col = mix(surf_col, c * 0.55, 0.65);
		} else if (em_mode < 0.75) {
			// Electric Magenta Neon rib / Art Nouveau arch / Gothic rose tracery.
			float pulse = 0.84 + 0.16 * sin(u_time * 2.7 + v_world_pos.x * 0.08 + seed * 11.0);
			float surge_spark = pow(max(0.0, sin(u_time * 29.0 + seed * 31.0)), 8.0) * u_blackout;
			vec3 c = mix(u_magenta, mix(u_magenta, u_gold_free, 0.22), free_boost);
			float e = mix(3.2 * pulse, 3.2 * grid_power * 0.26 + surge_spark * 2.6, u_blackout);
			e = mix(e, 4.3 * (0.88 + 0.12 * sin(u_time * 4.0 + v_world_pos.y * 0.25)), free_boost);
			emission = c * e;
			surf_col = mix(surf_col, c * 0.55, 0.65);
		} else if (em_mode < 0.92) {
			// Warm Gold-Amber cathedral rose / spire beacon (switches to crimson emergency strobe in blackout).
			float calm_pulse = 0.72 + 0.28 * sin(u_time * 2.2 + seed * 6.283);
			float strobe = 0.12 + 0.88 * pow(0.5 + 0.5 * sin(u_time * 5.8 + seed * 13.0), 3.0);
			vec3 c = mix(u_amber, u_emergency, u_blackout * 0.85);
			c = mix(c, u_gold_free, free_boost * 0.75);
			float e = mix(3.0 * calm_pulse, 4.2 * strobe, u_blackout);
			e = mix(e, 4.6 * (0.88 + 0.12 * sin(u_time * 3.4 + seed * 5.0)), free_boost);
			emission = c * e;
			surf_col = mix(surf_col, c * 0.65, 0.70);
		} else {
			// Blazing Transit Headlight / Taillight / High-voltage surge core (tinted by vertex COLOR).
			float hum = 0.90 + 0.10 * sin(u_time * 14.0 + seed * 19.0);
			float dim = mix(1.0, 0.45 + 0.55 * buzz_flicker, u_blackout * 0.65);
			emission = COLOR.rgb * (4.4 * hum * dim * (1.0 + free_boost * 0.25));
		}
	}

	// Analytical Cyberpunk Midnight Neon Rim & Wet Bounce Lighting (zero Light3D required!).
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - clamp(abs(dot(wn, view_dir)), 0.0, 1.0), 2.4);
	// Left/West faces catch electric magenta glow; Right/East & North-facing wet surfaces catch hyper-cyan.
	float side_mix = clamp(wn.x * 0.5 + 0.5, 0.0, 1.0);
	vec3 neon_rim_col = mix(u_magenta, u_cyan, side_mix);
	// North hero hologram spill centered at (0, 48, -68.5).
	float holo_spill = exp(-length(v_world_pos - vec3(0.0, 48.0, -68.5)) * 0.022);
	vec3 holo_col = mix(u_cyan, u_magenta, 0.35 + 0.25 * sin(u_time * 1.4 + v_world_pos.y * 0.08));
	holo_col = mix(holo_col, u_gold_free, free_boost * 0.45);
	// Under-city street-level warm sodium + neon upward bounce below y = 18.
	float street_bounce = (1.0 - smoothstep(-8.0, 22.0, v_world_pos.y)) * clamp(-wn.y * 0.5 + 0.55, 0.0, 1.0);
	vec3 street_col = mix(u_magenta * 0.7, u_cyan * 0.85, hash21(block_cell + 5.1));
	street_col = mix(street_col, u_amber * 0.85, 0.32);

	float neon_alive = mix(1.0, 0.16, u_blackout) * (1.0 + free_boost * 0.55);
	vec3 ambient_bounce = neon_rim_col * fresnel * (0.20 + rain_sheen * 0.28) * neon_alive
		+ holo_col * holo_spill * (0.28 + 0.34 * fresnel) * neon_alive
		+ street_col * street_bounce * 0.18 * neon_alive;
	// Subtle cold midnight moon rim that survives blackout so Gothic silhouettes remain crisp!
	float top_rim = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0) * fresnel;
	ambient_bounce += vec3(0.14, 0.20, 0.34) * top_rim * (0.18 + u_blackout * 0.22);

	// Distance atmospheric haze tuned cleanly for camera far = 180m:
	// nearer things stay darker and sharper, farther towers recede lighter and hazier.
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float dist_haze = smoothstep(46.0, 160.0, cam_dist) * 0.66 * u_haze_strength;
	float abyss_haze = (1.0 - smoothstep(-22.0, 2.0, v_world_pos.y)) * 0.56 * u_haze_strength;
	float haze = clamp(max(dist_haze, abyss_haze), 0.0, 0.72);

	vec3 haze_col = mix(u_haze_midnight, u_haze_horizon, smoothstep(-10.0, 62.0, v_world_pos.y) * 0.72);
	haze_col += mix(u_magenta, u_cyan, clamp(-v_world_pos.x * 0.008 + 0.5, 0.0, 1.0)) * 0.075 * neon_alive;
	haze_col = mix(haze_col, vec3(0.018, 0.024, 0.044), u_blackout * 0.72);
	haze_col = mix(haze_col, vec3(0.075, 0.125, 0.205), free_boost * 0.42);

	ALBEDO = mix(surf_col, haze_col, haze);
	METALLIC = metal * (1.0 - haze * 0.55);
	ROUGHNESS = mix(rough, 0.88, haze * 0.68);
	SPECULAR = mix(0.62, 0.86, rain_sheen);
	// Soften far window & neon intensity into the haze so foreground reads crisper than the far skyline.
	EMISSION = emission * (1.0 - haze * 0.48) + ambient_bounce * (1.0 - haze * 0.42) + haze_col * haze * 0.24;
}
