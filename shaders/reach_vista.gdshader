shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Ashen Gate VIII: The Grey Reach — Lowland Panorama Shader
// STALKER-inspired melancholic wet lowland outside the city in dark medieval-industrial
// gaslamp fantasy. Supports both MultiMesh batches (u_use_instance_custom = true) and
// merged SurfaceTool assemblies (u_use_instance_custom = false, reading UV2).
//
// Material encoding (v_mat_data):
//   x = mat_type : 0.00 Wet Peat/Lowland | 0.20 Dead Bark/Timber | 0.40 Weathered Masonry
//                  0.65 Rusting Signal Iron | 0.85 Patina Copper/Brass | 1.00 Drooping Wire
//   y = em_mode  : 0.00 None | 0.30 Distant City Windows | 0.60 Signal Beacons/Gaslamps
//                  0.90 Storm Corona / Anomalous Insulator Arcs
//   z = sway     : local wind-flex weight (0.0 rigid .. 1.0 flexible tip / wire mid-span)
//   w = seed     : per-instance / per-assembly phase seed [0..1]

uniform float u_time = 0.0;
uniform float u_warning = 0.0;
uniform float u_storm = 0.0;
uniform float u_flash = 0.0;
uniform vec2 u_wind_dir = vec2(0.76, 0.65);
uniform bool u_use_instance_custom = true;
uniform float u_haze_strength = 1.0;

uniform vec3 u_mist_calm : source_color = vec3(0.30, 0.34, 0.32);
uniform vec3 u_mist_warn : source_color = vec3(0.24, 0.25, 0.28);
uniform vec3 u_mist_storm : source_color = vec3(0.16, 0.17, 0.22);
uniform vec3 u_gaslamp_col : source_color = vec3(1.00, 0.68, 0.28);
uniform vec3 u_beacon_warn : source_color = vec3(1.00, 0.44, 0.12);
uniform vec3 u_beacon_storm : source_color = vec3(1.00, 0.18, 0.09);
uniform vec3 u_anom_calm : source_color = vec3(0.46, 0.64, 0.58);
uniform vec3 u_anom_warn : source_color = vec3(0.82, 0.58, 0.48);
uniform vec3 u_anom_storm : source_color = vec3(0.62, 0.78, 0.96);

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
	if (u_use_instance_custom) {
		v_mat_data = INSTANCE_CUSTOM;
	} else {
		float w_seed = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9898, 78.233))) * 43758.5453);
		v_mat_data = vec4(UV2.x, UV2.y, clamp(COLOR.a, 0.0, 1.0), w_seed);
	}

	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float sway_w = clamp(v_mat_data.z, 0.0, 1.0);
	float seed = v_mat_data.w;

	// Wind sway for dead forest crowns, reeds, and drooping catenary wires.
	// Amplitudes are tightly bounded so outer geometry never enters the playable rect.
	float wind_power = 0.18 + u_warning * 0.42 + u_storm * 0.85;
	vec2 wdir = normalize(u_wind_dir);
	vec3 world_offset = vec3(0.0);

	if (mat_type > 0.12 && mat_type < 0.30 && sway_w > 0.01) {
		// Dead tree / reed height-weighted sway (VERTEX.y is 0..1 normalized in tree meshes).
		float h_fac = clamp(VERTEX.y, 0.0, 1.0);
		float bend_w = h_fac * h_fac * sway_w;
		float gust = sin(u_time * (1.25 + u_storm * 1.45) + seed * 19.0 + wp.x * 0.04 + wp.z * 0.03);
		float flutter = sin(u_time * 4.3 + seed * 37.0) * 0.25 * u_storm;
		float disp = clamp((gust * 0.55 + 0.35 + flutter) * wind_power * bend_w * 0.55, -0.58, 0.58);
		world_offset.x = wdir.x * disp;
		world_offset.z = wdir.y * disp;
	} else if (mat_type > 0.93 && sway_w > 0.01) {
		// Drooping signal cable lateral wind whip.
		vec2 perp = vec2(-wdir.y, wdir.x);
		float wave = sin(u_time * (2.2 + u_warning * 1.3 + u_storm * 2.8) + seed * 29.0 + wp.x * 0.08 + wp.z * 0.08);
		float whip = clamp(wave * wind_power * sway_w * 0.42, -0.52, 0.52);
		world_offset.x = perp.x * whip;
		world_offset.z = perp.y * whip;
		world_offset.y = -abs(whip) * 0.14;
	}

	if (dot(world_offset, world_offset) > 0.000001) {
		wp.xyz += world_offset;
		VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
	}

	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float em_mode = clamp(v_mat_data.y, 0.0, 1.0);
	float seed = v_mat_data.w;

	vec3 wn = abs(normalize(v_world_nrm));
	vec2 tri_uv = wn.y > 0.62 ? v_world_pos.xz : (wn.x > wn.z ? v_world_pos.zy : v_world_pos.xy);
	float n_macro = noise2d(tri_uv * 0.14 + vec2(seed * 9.3, seed * 3.1));
	float n_mid = noise2d(tri_uv * 0.65 + vec2(seed * 4.7, 1.9));
	float n_fine = noise2d(tri_uv * 2.40 + vec2(2.3, seed * 7.1));

	// Wetness rises with warning & storm and near waterline y <= 3.0.
	float water_damp = 1.0 - smoothstep(-0.5, 4.5, v_world_pos.y);
	float rain_wet = clamp(0.38 + u_warning * 0.24 + u_storm * 0.34 + water_damp * 0.38, 0.0, 1.0);
	float drip = noise2d(vec2(tri_uv.x * 0.95 + seed * 6.0, v_world_pos.y * 0.16));

	// Architectural / natural procedural patterns.
	float course_y = abs(fract(v_world_pos.y * 0.38) - 0.5);
	float course_x = abs(fract((tri_uv.x + floor(v_world_pos.y * 0.38) * 0.5) * 0.22) - 0.5);
	float mortar = smoothstep(0.45, 0.496, course_y) + smoothstep(0.46, 0.498, course_x) * 0.65;
	float bark_grain = noise2d(vec2(tri_uv.x * 3.8 + seed * 11.0, v_world_pos.y * 0.32));
	float rust_patch = smoothstep(0.36, 0.74, n_mid * 0.65 + drip * 0.35);

	// 1. Wet Peat / Lowland Earth (mat ~ 0.00)
	vec3 peat_dark = vec3(0.065, 0.072, 0.070);
	vec3 peat_moss = vec3(0.115, 0.132, 0.112);
	vec3 peat_ridge = vec3(0.135, 0.150, 0.162);
	vec3 peat_col = mix(peat_dark, peat_moss, n_macro * 0.72 + n_mid * 0.28);
	peat_col = mix(peat_col, peat_ridge, smoothstep(4.0, 22.0, v_world_pos.y) * 0.55);
	peat_col *= (0.86 + 0.26 * n_fine) * mix(1.0, 0.68, water_damp);

	// 2. Dead Bark / Bleached Bog Timber (mat ~ 0.20)
	vec3 bark_wet = vec3(0.085, 0.082, 0.078);
	vec3 bark_ash = vec3(0.195, 0.205, 0.200);
	vec3 bark_col = mix(bark_wet, bark_ash, smoothstep(1.5, 16.0, v_world_pos.y) * 0.65 + bark_grain * 0.35);
	bark_col = mix(bark_col, vec3(0.11, 0.14, 0.11), water_damp * 0.45);

	// 3. Weathered Medieval-Industrial Masonry (mat ~ 0.40)
	vec3 stone_col = mix(vec3(0.145, 0.155, 0.165), vec3(0.225, 0.232, 0.238), n_macro * 0.7 + n_fine * 0.3);
	stone_col *= (1.0 - mortar * 0.26);
	stone_col = mix(stone_col, vec3(0.085, 0.115, 0.105), (water_damp * 0.48 + drip * 0.22));

	// 4. Rusting Skeletal Signal Iron (mat ~ 0.65)
	vec3 iron_raw = vec3(0.14, 0.155, 0.17) * (0.84 + 0.28 * n_fine);
	vec3 iron_rust = mix(vec3(0.24, 0.115, 0.075), vec3(0.36, 0.175, 0.095), n_mid);
	vec3 iron_col = mix(iron_raw, iron_rust, rust_patch * 0.72);

	// 5. Patina Copper / Tarnished Gaslamp Brass (mat ~ 0.85)
	vec3 patina_col = mix(vec3(0.13, 0.26, 0.24), vec3(0.34, 0.28, 0.17), n_macro * 0.6 + n_fine * 0.4);
	patina_col = mix(patina_col, vec3(0.11, 0.22, 0.20), drip * 0.32);

	// 6. Drooping Iron Signal Wire (mat ~ 1.00)
	vec3 wire_col = vec3(0.075, 0.082, 0.090) * (0.9 + 0.2 * n_fine);

	// Smooth archetype weights.
	float w_bark = smoothstep(0.08, 0.20, mat_type) * (1.0 - smoothstep(0.24, 0.34, mat_type));
	float w_stone = smoothstep(0.28, 0.40, mat_type) * (1.0 - smoothstep(0.46, 0.58, mat_type));
	float w_iron = smoothstep(0.52, 0.65, mat_type) * (1.0 - smoothstep(0.70, 0.80, mat_type));
	float w_patina = smoothstep(0.75, 0.85, mat_type) * (1.0 - smoothstep(0.90, 0.96, mat_type));
	float w_wire = smoothstep(0.92, 0.99, mat_type);
	float w_peat = clamp(1.0 - w_bark - w_stone - w_iron - w_patina - w_wire, 0.0, 1.0);

	vec3 surf_col = peat_col * w_peat
		+ bark_col * w_bark
		+ stone_col * w_stone
		+ iron_col * w_iron
		+ patina_col * w_patina
		+ wire_col * w_wire;
	surf_col *= COLOR.rgb;
	// Darken wet surfaces slightly for authentic sodden lowland PBR look.
	surf_col *= mix(1.0, 0.82, rain_wet * (w_peat * 0.8 + w_bark * 0.7 + w_stone * 0.6));

	float metal = w_peat * 0.03 + w_bark * 0.02 + w_stone * 0.05 + w_iron * 0.68 + w_patina * 0.72 + w_wire * 0.78;
	float rough = w_peat * 0.88 + w_bark * 0.90 + w_stone * 0.84 + w_iron * 0.58 + w_patina * 0.46 + w_wire * 0.44;
	rough = clamp(rough - rain_wet * 0.28 + (n_mid - 0.5) * 0.12, 0.18, 0.95);

	// Emissive systems reacting to calm / warning / storm.
	vec3 emission = vec3(0.0);
	if (em_mode > 0.12) {
		float flicker = 0.86 + 0.14 * sin(u_time * (7.0 + seed * 11.0) + seed * 27.0);
		if (em_mode < 0.45) {
			// Distant city gaslamp window slits.
			vec2 grid = tri_uv * vec2(0.55, 0.48);
			vec2 cell = floor(grid);
			vec2 sub = fract(grid);
			float slit = step(0.24, sub.x) * step(sub.x, 0.76) * step(0.18, sub.y) * step(sub.y, 0.82);
			float ps = hash21(cell + vec2(seed * 17.0, seed * 23.0));
			float lit = step(0.46, ps);
			float brownout = mix(1.0, step(0.32, fract(ps * 5.7 + floor(u_time * 1.1) * 0.19)), u_storm * 0.65);
			float warm_var = 0.8 + 0.35 * ps;
			vec3 w_col = mix(u_gaslamp_col, vec3(1.0, 0.48, 0.18), u_storm * 0.45);
			emission = w_col * slit * lit * brownout * warm_var * (1.85 + 0.35 * flicker);
			surf_col = mix(surf_col, w_col * 0.4, slit * lit * 0.55);
		} else if (em_mode < 0.78) {
			// Signal tower & aqueduct gaslamp beacons.
			float calm_pulse = 0.78 + 0.22 * sin(u_time * 1.4 + seed * 6.283);
			float warn_pulse = 0.30 + 0.70 * pow(0.5 + 0.5 * sin(u_time * 4.4 + seed * 9.0), 2.2);
			float storm_strobe = 0.15 + 0.85 * pow(0.5 + 0.5 * sin(u_time * 9.6 + seed * 15.0), 3.0)
				* (0.55 + 0.45 * sin(u_time * 23.0 + seed * 31.0));
			vec3 b_col = mix(u_gaslamp_col, u_beacon_warn, u_warning);
			b_col = mix(b_col, u_beacon_storm, u_storm);
			float b_e = mix(2.2 * calm_pulse, 3.3 * warn_pulse, u_warning);
			b_e = mix(b_e, 4.6 * storm_strobe, u_storm);
			emission = b_col * b_e;
			surf_col = mix(surf_col, b_col * 0.6, 0.65);
		} else {
			// Signal tower insulator corona / wire static arcs (peaks in storm + flash).
			float spark = pow(max(0.0, sin(u_time * (14.0 + seed * 18.0) + seed * 41.0 + v_world_pos.x * 0.4)), 6.0);
			float gate = clamp(u_warning * 0.32 + u_storm * 0.95 + u_flash * 0.85, 0.0, 1.4);
			vec3 arc_col = mix(vec3(0.55, 0.85, 0.96), vec3(0.92, 0.56, 0.98), u_storm * 0.55);
			emission = arc_col * spark * gate * 3.8;
		}
	}

	// Subtle anomalous sky-glow & storm-lightning illumination on upper/north-facing wet surfaces.
	vec3 anom_dir = normalize(vec3(0.0, 56.0, -93.0) - v_world_pos);
	float anom_catch = clamp(dot(normalize(v_world_nrm), anom_dir) * 0.6 + 0.4, 0.0, 1.0);
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.4);
	vec3 anom_tint = mix(u_anom_calm, u_anom_warn, u_warning);
	anom_tint = mix(anom_tint, u_anom_storm, u_storm);
	float anom_strength = 0.09 + u_warning * 0.14 + u_storm * 0.24 + u_flash * 0.55;
	vec3 sky_rim = anom_tint * (anom_catch * 0.55 + fresnel * 0.65) * anom_strength * (0.5 + 0.5 * rain_wet);

	// Distance atmospheric perspective harmonizing with chapter fog (no WorldEnvironment overrides).
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float dist_haze = smoothstep(52.0, 165.0, cam_dist) * (0.44 + u_storm * 0.12) * u_haze_strength;
	float low_mist = (1.0 - smoothstep(-1.0, 8.5, v_world_pos.y))
		* smoothstep(54.0, 112.0, cam_dist) * (0.36 + u_warning * 0.08 + u_storm * 0.10) * u_haze_strength;
	float haze = clamp(max(dist_haze, low_mist), 0.0, 0.66);

	vec3 mist_col = mix(u_mist_calm, u_mist_warn, u_warning);
	mist_col = mix(mist_col, u_mist_storm, u_storm);
	// Subtle warm horizon lift + northern storm flash and anomaly tint.
	float north_bias = clamp(-v_world_pos.z / 110.0, 0.0, 1.0);
	mist_col += anom_tint * north_bias * (0.06 + u_warning * 0.10 + u_storm * 0.18 + u_flash * 0.42);

	ALBEDO = mix(surf_col, mist_col, haze);
	METALLIC = metal * (1.0 - haze * 0.65);
	ROUGHNESS = mix(rough, 0.90, haze * 0.70);
	SPECULAR = mix(0.55, 0.72, rain_wet);
	// Preserve warm gaslamp/beacon pinpricks cutting cleanly through wet lowland fog!
	EMISSION = emission * (1.0 - haze * 0.22) + sky_rim * (1.0 - haze * 0.40) + mist_col * haze * 0.14;
}
