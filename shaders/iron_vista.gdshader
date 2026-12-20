shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Ashen Gate XIII: The Iron Pilgrimage — Master Frozen Wilderness & Gothic Viaduct Shader.
// Supports both merged SurfaceTool assemblies (u_use_instance_custom = false, UV2 + COLOR)
// and MultiMesh batches (u_use_instance_custom = true, INSTANCE_CUSTOM + COLOR).
//
// Material encoding (v_mat_data):
//   x = mat_type : 0.00 Weathered Gothic Granite / Basalt Masonry (viaduct piers, ruins, giants)
//                  0.17 Wrought Pilgrimage Iron / Riveted Girders / Telegraph Masts / Armor
//                  0.33 Continuous Gleaming Steel Rails (UV/glint scrolls +Z by u_travel)
//                  0.50 Glacial Ice / Hanging Icicles / Frozen Giant Encrustation
//                  0.67 Snow-Laden Boreal Pines & Frosted Timber Sleepers
//                  0.83 Far Parallax Glacial Alpine Mountain Ridges
//                  1.00 Sagging Frost-Rimmed Telegraph Wires (subtle speed-reactive whip)
//   y = em_mode  : 0.00 Non-emissive (twilight + aurora rim lighting)
//                  0.25 Warm Amber Viaduct Lanterns & Signal Braziers
//                  0.50 Pulsing Crimson-Amber Pilgrimage Signal Beacons
//                  0.75 Eerie Glacial-Cyan / Frost-Fire Giant & Relic Glow
//                  0.95 Ruined Gothic Lancet Candle Slivers
//   z = aux      : Sway weight for wires (mat_type > 0.92) or frost/seed modulation
//   w = seed     : Deterministic per-element variation [0..1]

uniform float u_time = 0.0;
uniform float u_travel = 0.0;
uniform float u_speed = 1.0;
uniform bool u_use_instance_custom = false;

uniform vec3 u_haze_horizon : source_color = vec3(0.055, 0.078, 0.155);
uniform vec3 u_haze_aurora : source_color = vec3(0.06, 0.20, 0.24);
uniform vec3 u_aurora_emerald : source_color = vec3(0.06, 0.92, 0.56);
uniform vec3 u_aurora_violet : source_color = vec3(0.50, 0.18, 0.92);
uniform vec3 u_amber_lantern : source_color = vec3(1.00, 0.48, 0.08);
uniform vec3 u_crimson_beacon : source_color = vec3(1.00, 0.14, 0.04);
uniform vec3 u_glacial_cyan : source_color = vec3(0.24, 0.82, 0.98);
uniform vec3 u_snow_lit : source_color = vec3(0.46, 0.56, 0.72);

varying vec3 v_world_pos;
varying vec3 v_local_pos;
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
	vec3 lp = VERTEX;
	vec4 wp = MODEL_MATRIX * vec4(lp, 1.0);
	if (u_use_instance_custom) {
		v_mat_data = INSTANCE_CUSTOM;
	} else {
		float w_seed = fract(sin(dot(floor(lp.xz * 0.17), vec2(12.9898, 78.233))) * 43758.5453);
		v_mat_data = vec4(UV2.x, UV2.y, clamp(COLOR.a, 0.0, 1.0), w_seed);
	}

	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float sway_w = clamp(v_mat_data.z, 0.0, 1.0);
	float seed = v_mat_data.w;

	// Subtle wind & slipstream vibration on telegraph wires (strictly outside |x| <= 9.0).
	if (mat_type > 0.92 && sway_w > 0.01) {
		float spd_amp = 0.04 + u_speed * 0.12;
		float whip = sin(u_time * (2.6 + u_speed * 5.4) + seed * 19.0 + wp.z * 0.18);
		float gust = cos(u_time * 1.45 + wp.z * 0.07) * 0.5;
		float disp = clamp((whip * 0.72 + gust * 0.28) * sway_w * spd_amp, -0.18, 0.18);
		lp.x += disp;
		lp.y += abs(disp) * 0.25;
		wp = MODEL_MATRIX * vec4(lp, 1.0);
		VERTEX = lp;
	}

	v_local_pos = lp;
	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float em_mode = clamp(v_mat_data.y, 0.0, 1.0);
	float aux = clamp(v_mat_data.z, 0.0, 1.0);
	float seed = v_mat_data.w;

	vec3 wn = normalize(v_world_nrm);
	vec3 awn = abs(wn);
	// Object-space triplanar coordinates stay locked to moving chunks!
	vec3 sample_p = v_local_pos;
	// Static continuous rails scroll their surface texture +Z with integrated u_travel.
	if (mat_type > 0.25 && mat_type < 0.42) {
		sample_p = v_world_pos;
		sample_p.z -= u_travel;
	}
	vec2 tri_uv = awn.y > 0.62 ? sample_p.xz : (awn.x > awn.z ? sample_p.zy : sample_p.xy);

	float n_macro = noise2d(tri_uv * 0.18 + vec2(seed * 5.1, seed * 3.7));
	float n_mid = noise2d(tri_uv * 0.75 + vec2(1.7, seed * 6.3));
	float n_fine = noise2d(tri_uv * 2.80 + vec2(seed * 8.9, 2.4));

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - max(dot(wn, view_dir), 0.0), 3.0);
	float up_snow = smoothstep(0.38, 0.82, wn.y + (n_mid - 0.5) * 0.34);

	// 1. Weathered Gothic Granite / Basalt Masonry (mat ~ 0.00)
	float course_y = abs(fract(sample_p.y * 0.52) - 0.5);
	float course_x = abs(fract((tri_uv.x + floor(sample_p.y * 0.52) * 0.5) * 0.28) - 0.5);
	float mortar = smoothstep(0.45, 0.495, course_y) + smoothstep(0.46, 0.496, course_x) * 0.55;
	vec3 stone_col = mix(vec3(0.11, 0.135, 0.19), vec3(0.24, 0.275, 0.34), n_macro * 0.62 + n_fine * 0.38);
	stone_col *= (1.0 - mortar * 0.36);
	stone_col = mix(stone_col, u_snow_lit * 0.90, up_snow * 0.80);

	// 2. Wrought Pilgrimage Iron / Telegraph Masts / Armor (mat ~ 0.17)
	float rivet_g = smoothstep(0.84, 0.96, sin(tri_uv.x * 16.0) * sin(tri_uv.y * 16.0));
	vec3 iron_col = mix(vec3(0.08, 0.095, 0.125), vec3(0.18, 0.20, 0.24), n_mid * 0.65 + n_fine * 0.35);
	iron_col = mix(iron_col, vec3(0.26, 0.14, 0.10), smoothstep(0.68, 0.92, n_macro) * 0.28);
	iron_col = mix(iron_col, u_snow_lit * 0.88, up_snow * 0.58);
	iron_col += vec3(0.06, 0.08, 0.10) * rivet_g;

	// 3. Gleaming Continuous Steel Rails (mat ~ 0.33)
	float rail_streak = noise2d(vec2(sample_p.x * 8.0, sample_p.z * (0.65 / (1.0 + u_speed * 2.4))));
	float rail_top = smoothstep(0.65, 0.95, wn.y);
	vec3 rail_col = mix(vec3(0.14, 0.15, 0.19), vec3(0.56, 0.64, 0.74), rail_top * (0.65 + 0.35 * rail_streak));
	rail_col += u_amber_lantern * (1.0 - rail_top) * u_speed * 0.14 * (0.5 + 0.5 * sin(sample_p.z * 0.45 + u_time * 18.0));

	// 4. Glacial Ice & Frozen Encrustation (mat ~ 0.50)
	float ice_vein = smoothstep(0.64, 0.92, abs(n_mid - 0.5) * 2.0 + n_fine * 0.35);
	vec3 ice_col = mix(vec3(0.16, 0.40, 0.58), vec3(0.66, 0.90, 0.98), ice_vein * 0.55 + fresnel * 0.55);

	// 5. Snow-Laden Boreal Pines & Timber (mat ~ 0.67)
	vec3 pine_col = mix(vec3(0.055, 0.115, 0.12), vec3(0.11, 0.19, 0.185), n_fine * 0.6 + n_mid * 0.4);
	pine_col = mix(pine_col, u_snow_lit * 0.94, smoothstep(0.16, 0.68, wn.y + (n_mid - 0.5) * 0.25) * 0.88);

	// 6. Far Parallax Glacial Alpine Mountain Ridges (mat ~ 0.83)
	float alt_snow = smoothstep(8.0, 42.0, v_world_pos.y + n_macro * 16.0);
	float ridge_snow = smoothstep(0.34, 0.78, wn.y + alt_snow * 0.36 + (n_mid - 0.5) * 0.32);
	vec3 mtn_rock = mix(vec3(0.055, 0.072, 0.145), vec3(0.12, 0.15, 0.25), n_macro * 0.65 + n_mid * 0.35);
	vec3 mtn_snow = mix(vec3(0.26, 0.36, 0.54), vec3(0.48, 0.58, 0.74), alt_snow);
	vec3 mtn_col = mix(mtn_rock, mtn_snow, ridge_snow);

	// 7. Frost-Rimmed Telegraph Wires (mat ~ 1.00)
	vec3 wire_col = mix(vec3(0.20, 0.24, 0.30), u_snow_lit, 0.45 + fresnel * 0.45);

	// Weight selection across material bands
	float w_stone = 1.0 - smoothstep(0.06, 0.13, mat_type);
	float w_iron = smoothstep(0.08, 0.15, mat_type) * (1.0 - smoothstep(0.21, 0.28, mat_type));
	float w_rail = smoothstep(0.24, 0.31, mat_type) * (1.0 - smoothstep(0.38, 0.45, mat_type));
	float w_ice = smoothstep(0.42, 0.48, mat_type) * (1.0 - smoothstep(0.55, 0.62, mat_type));
	float w_pine = smoothstep(0.58, 0.64, mat_type) * (1.0 - smoothstep(0.72, 0.78, mat_type));
	float w_mtn = smoothstep(0.75, 0.81, mat_type) * (1.0 - smoothstep(0.89, 0.94, mat_type));
	float w_wire = smoothstep(0.91, 0.97, mat_type);

	vec3 base_col =
		stone_col * w_stone +
		iron_col * w_iron +
		rail_col * w_rail +
		ice_col * w_ice +
		pine_col * w_pine +
		mtn_col * w_mtn +
		wire_col * w_wire;

	vec3 tint = mix(vec3(1.0), COLOR.rgb * 1.45, 0.48);
	base_col *= tint;

	float rough =
		mix(0.86, 0.42, up_snow) * w_stone +
		mix(0.42, 0.56, up_snow) * w_iron +
		mix(0.34, 0.14, rail_top) * w_rail +
		0.14 * w_ice +
		0.78 * w_pine +
		mix(0.82, 0.46, ridge_snow) * w_mtn +
		0.28 * w_wire;

	float metal =
		0.05 * w_stone +
		(0.68 * (1.0 - up_snow * 0.7)) * w_iron +
		(0.88 * rail_top + 0.52 * (1.0 - rail_top)) * w_rail +
		0.08 * w_ice +
		0.02 * w_pine +
		0.04 * w_mtn +
		0.55 * w_wire;

	// Analytical Boreal Aurora & Twilight Rim Lighting so frozen silhouettes pop vividly!
	float aurora_wave = 0.5 + 0.5 * sin(u_time * 0.55 + v_world_pos.x * 0.025 + v_world_pos.z * 0.018);
	vec3 aurora_col = mix(u_aurora_emerald, u_aurora_violet, aurora_wave * 0.55 + smoothstep(10.0, 58.0, v_world_pos.y) * 0.35);
	float sky_face = clamp(wn.y * 0.65 + 0.35, 0.0, 1.0);
	vec3 rim_em = aurora_col * (fresnel * 0.24 + sky_face * 0.09) * (0.45 + 0.55 * (up_snow + w_ice + w_mtn));
	// Ice & far mountain crests catch extra ethereal aurora & twilight alpenglow!
	rim_em += u_glacial_cyan * w_ice * (0.14 + fresnel * 0.34);
	rim_em += mix(u_aurora_emerald * 0.22, vec3(0.48, 0.28, 0.52) * 0.30, smoothstep(22.0, 56.0, v_world_pos.y)) * w_mtn * (0.35 + ridge_snow * 0.75);
	// Kinetic steel rail specular shimmer beneath the train!
	float rail_glint = pow(max(0.0, sin(sample_p.z * 0.85 + u_time * 3.0) * 0.5 + 0.5), 6.0);
	rim_em += mix(u_snow_lit, u_amber_lantern, u_speed * 0.45) * w_rail * rail_top * (0.12 + rail_glint * 0.24);

	// Selective Emissive Modes
	vec3 em_col = rim_em;
	if (em_mode > 0.14 && em_mode < 0.38) {
		// Warm Amber Viaduct Lantern / Brazier (rich saturated gold-orange under ACES)
		float flicker = 0.88 + 0.12 * sin(u_time * (7.5 + seed * 4.0) + seed * 31.0);
		em_col += u_amber_lantern * (1.85 * flicker);
		base_col = u_amber_lantern * 0.75;
	} else if (em_mode >= 0.38 && em_mode < 0.62) {
		// Pulsing Crimson-Amber Railway Signal Beacon
		float pulse = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(u_time * 3.1 + seed * 18.0), 2.0);
		vec3 sig = mix(u_crimson_beacon, u_amber_lantern, 0.15);
		em_col += sig * (2.15 * pulse);
		base_col = sig * 0.75;
	} else if (em_mode >= 0.62 && em_mode < 0.86) {
		// Frozen Giant Visor / Relic Frost-Fire Core
		float breath = 0.72 + 0.28 * sin(u_time * 1.35 + seed * 23.0);
		vec3 relic = mix(u_glacial_cyan, u_amber_lantern, aux * 0.85);
		em_col += relic * (1.95 * breath);
		base_col = mix(base_col, relic, 0.68);
	} else if (em_mode >= 0.86) {
		// Ruined Gothic Abbey Lancet Slivers (clean quantized per-pane pick, zero speckle)
		vec2 w_grid = vec2(tri_uv.x * 0.30, sample_p.y * 0.22);
		vec2 cell_id = floor(w_grid);
		vec2 cell = fract(w_grid);
		float arch_x = abs(cell.x - 0.5);
		float lancet = (1.0 - smoothstep(0.14, 0.20, arch_x)) * smoothstep(0.16, 0.24, cell.y) * (1.0 - smoothstep(0.76, 0.86, cell.y + arch_x * 0.9));
		float lit_pick = step(0.42, hash21(cell_id + vec2(3.7, 9.1)));
		float flame = 0.84 + 0.16 * sin(u_time * 4.2 + hash21(cell_id) * 27.0);
		float grad = 0.55 + 0.45 * (1.0 - cell.y);
		em_col += u_amber_lantern * lancet * lit_pick * (1.65 * flame * grad);
	}

	// Smooth twilight distance haze well inside camera.far = 180m
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float fog_f = smoothstep(82.0, 174.0, cam_dist);
	// Reduce fog slightly on high mountain peaks so aurora-rimmed silhouettes stay dramatic
	fog_f *= (1.0 - w_mtn * 0.32 * smoothstep(16.0, 56.0, v_world_pos.y));
	vec3 haze = mix(u_haze_horizon, u_haze_aurora, clamp(smoothstep(-8.0, 48.0, v_world_pos.y), 0.0, 1.0) * 0.55);

	ALBEDO = mix(base_col, haze, fog_f * 0.86);
	ROUGHNESS = clamp(mix(rough, 0.92, fog_f), 0.08, 0.98);
	METALLIC = clamp(metal * (1.0 - fog_f), 0.0, 0.95);
	EMISSION = mix(em_col, haze * 0.65, fog_f * 0.84);
}
