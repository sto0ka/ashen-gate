shader_type spatial;
render_mode cull_back, specular_schlick_ggx, fog_disabled;

// Ashen Gate VII: The Long Relay — Kinetic Subterranean City Vista Shader
// Unified procedural PBR + atmospheric teal depth haze + shift-light & disaster reactivity.
// Supports both MultiMesh batches (u_use_instance_custom = true) and merged SurfaceTool
// hero assemblies (u_use_instance_custom = false, reading material/emissive from UV2).

uniform float u_time = 0.0;
uniform float u_disaster = 0.0;
uniform float u_recovery = 0.0;
uniform float u_shock = 0.0;
uniform bool u_use_instance_custom = true;
uniform float u_haze_strength = 1.0;

uniform vec3 u_haze_deep : source_color = vec3(0.030, 0.105, 0.138);
uniform vec3 u_haze_mid : source_color = vec3(0.062, 0.190, 0.236);
uniform vec3 u_shift_normal : source_color = vec3(1.00, 0.58, 0.19);
uniform vec3 u_shift_alarm : source_color = vec3(1.00, 0.21, 0.07);
uniform vec3 u_shift_restored : source_color = vec3(1.00, 0.72, 0.30);
uniform vec3 u_relay_cyan : source_color = vec3(0.24, 0.92, 0.86);

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying vec4 v_mat_data; // x=mat_type, y=emissive_mode, z=stress, w=seed

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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
		v_mat_data = vec4(UV2.x, UV2.y, 0.25, fract(MODEL_MATRIX[3].x * 0.07 + MODEL_MATRIX[3].z * 0.11));
	}

	// Subtle disaster tremor on stressed industrial structures (tiny local amplitude <= 0.05m).
	float stress = v_mat_data.z * (u_disaster * (1.0 - u_recovery) * 0.8 + u_shock * 1.4);
	if (stress > 0.001) {
		float t = u_time * 19.0 + v_mat_data.w * 43.0;
		vec3 jitter = vec3(sin(t), cos(t * 1.37), sin(t * 0.83 + 1.1)) * (0.025 * clamp(stress, 0.0, 1.5));
		VERTEX += jitter;
	}

	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float em_mode = v_mat_data.y;
	float seed = v_mat_data.w;

	// Triplanar-style world coordinates so giant piers, arches, and pipes carry crisp detail.
	vec3 wn = abs(normalize(v_world_nrm));
	vec2 tri_uv = wn.y > 0.65 ? v_world_pos.xz : (wn.x > wn.z ? v_world_pos.zy : v_world_pos.xy);
	float macro_n = noise2d(tri_uv * 0.18 + vec2(seed * 7.1, 0.0));
	float micro_n = noise2d(tri_uv * 1.35 + vec2(0.0, seed * 3.7));

	// Architectural masonry courses, buttress ribs, cornices & riveted metal plate seams.
	float course_y = abs(fract(v_world_pos.y * 0.42) - 0.5);
	float course_h = abs(fract((tri_uv.x + floor(v_world_pos.y * 0.42) * 0.5) * 0.24) - 0.5);
	float mortar = smoothstep(0.43, 0.495, course_y) + smoothstep(0.45, 0.498, course_h) * 0.75;
	float pilaster = smoothstep(0.38, 0.48, abs(fract(tri_uv.x * 0.22 + seed * 3.0) - 0.5));
	float cornice = smoothstep(0.44, 0.495, abs(fract(v_world_pos.y * 0.11) - 0.5));
	float panel_seam = smoothstep(0.455, 0.498, abs(fract(tri_uv.x * 0.55) - 0.5))
		+ smoothstep(0.455, 0.498, abs(fract(tri_uv.y * 0.55) - 0.5));
	float rivet = smoothstep(0.06, 0.02, length(fract(tri_uv * 2.2) - vec2(0.5)));

	// Vertical moisture & verdigris patina drip streaks.
	float streak = noise2d(vec2(tri_uv.x * 0.95 + seed * 5.0, v_world_pos.y * 0.14));
	float damp_low = 1.0 - smoothstep(-26.0, 10.0, v_world_pos.y);

	// 4 material archetypes blended smoothly across mat_type [0..1]:
	// 0.00 = Damp Basalt Masonry | 0.33 = Riveted Dark Iron | 0.66 = Patina Copper | 1.00 = Burnished Brass
	float arch_relief = 1.0 - mortar * 0.34 + pilaster * 0.24 - cornice * 0.34;
	vec3 basalt_col = vec3(0.058, 0.088, 0.106) * (0.72 + 0.42 * macro_n) * arch_relief;
	basalt_col = mix(basalt_col, vec3(0.048, 0.118, 0.132), damp_low * 0.32 + streak * 0.14);

	vec3 iron_col = vec3(0.12, 0.16, 0.19) * (0.78 + 0.32 * micro_n - panel_seam * 0.32 + rivet * 0.16 + pilaster * 0.14);
	iron_col = mix(iron_col, vec3(0.08, 0.17, 0.18), streak * 0.20);

	vec3 patina_col = mix(vec3(0.075, 0.21, 0.205), vec3(0.15, 0.33, 0.31), macro_n * 0.68 + streak * 0.32);
	patina_col *= (0.82 + 0.28 * micro_n - panel_seam * 0.26 + rivet * 0.14 - cornice * 0.22 + pilaster * 0.16);

	vec3 brass_col = mix(vec3(0.62, 0.42, 0.17), vec3(0.90, 0.70, 0.35), macro_n * 0.65 + micro_n * 0.35);
	brass_col = mix(brass_col, vec3(0.16, 0.35, 0.31), smoothstep(0.64, 0.90, streak) * 0.34);
	brass_col *= (1.0 - panel_seam * 0.24 + rivet * 0.16);

	float w_iron = smoothstep(0.12, 0.33, mat_type) * (1.0 - smoothstep(0.38, 0.60, mat_type));
	float w_patina = smoothstep(0.42, 0.66, mat_type) * (1.0 - smoothstep(0.70, 0.92, mat_type));
	float w_brass = smoothstep(0.72, 0.98, mat_type);
	float w_basalt = clamp(1.0 - w_iron - w_patina - w_brass, 0.0, 1.0);

	// Directional side-contrast so distant towers separate cleanly into lit and shaded faces.
	float face_key = 0.56 + 0.54 * clamp(dot(normalize(v_world_nrm), normalize(vec3(0.45, 0.65, 0.55))) * 0.5 + 0.5, 0.0, 1.0);
	vec3 surf_col = (basalt_col * w_basalt + iron_col * w_iron + patina_col * w_patina + brass_col * w_brass) * face_key;
	surf_col *= COLOR.rgb;

	float metal = w_basalt * 0.06 + w_iron * 0.80 + w_patina * 0.56 + w_brass * 0.88;
	float rough = w_basalt * 0.86 + w_iron * 0.46 + w_patina * 0.50 + w_brass * 0.34;
	rough = clamp(rough + (macro_n - 0.5) * 0.14 + mortar * 0.08 - damp_low * 0.12, 0.18, 0.95);

	// Emissive systems:
	// em_mode ~ 0.00..0.08 : non-emissive architecture (gets subtle ambient rim & bounce)
	// em_mode ~ 0.20..0.45 : shaft-city shift-light window bank (procedural lit panes + brownouts)
	// em_mode ~ 0.50..0.75 : bright orange shift beacon / dispatch lantern / dial lamp
	// em_mode ~ 0.80..1.00 : pneumatic relay indicator / aqueduct turquoise glow band
	vec3 emission = vec3(0.0);
	float active_disaster = clamp(u_disaster * (1.0 - u_recovery), 0.0, 1.0);
	float restored = clamp(u_recovery, 0.0, 1.0);

	if (em_mode > 0.12) {
		float flicker_raw = sin(u_time * (9.0 + seed * 14.0) + seed * 31.0)
			* sin(u_time * (23.0 + seed * 11.0) + seed * 17.0);
		float brownout = step(0.42, fract(seed * 7.31 + floor(u_time * 0.65 + seed * 3.0) * 0.23));
		float alarm_strobe = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(u_time * 6.8 + seed * 9.0 + v_world_pos.x * 0.08), 2.4);

		if (em_mode < 0.48) {
			// Window bank: taller mullioned lancets with warm varied amber shift lights.
			vec2 cell = floor(tri_uv * vec2(0.95, 0.56));
			vec2 sub = fract(tri_uv * vec2(0.95, 0.56));
			float frame = step(0.22, sub.x) * step(sub.x, 0.78) * step(0.14, sub.y) * step(sub.y, 0.86);
			float mullion = 1.0 - step(0.45, sub.x) * step(sub.x, 0.55) * 0.55;
			float pane_seed = hash21(cell + vec2(seed * 19.0, seed * 11.0));
			float lit_normal = step(0.32, pane_seed);
			float lit_disaster = step(0.66, pane_seed) * (0.35 + 0.65 * step(-0.2, flicker_raw));
			float restore_wave = smoothstep(-28.0, 42.0, v_world_pos.y + restored * 90.0 - 30.0);
			float lit = mix(lit_normal, lit_disaster, active_disaster);
			lit = mix(lit, step(0.20, pane_seed) * restore_wave, restored);

			vec3 w_col = mix(u_shift_normal, u_shift_alarm, active_disaster * 0.65);
			w_col = mix(w_col, u_shift_restored, restored * 0.8);
			float warmth = 0.72 + 0.45 * pane_seed;
			emission = w_col * frame * mullion * lit * warmth * (1.75 + 0.55 * restored);
			surf_col = mix(surf_col, w_col * 0.42, frame * lit * 0.65);
		} else if (em_mode < 0.78) {
			// Hero shift lanterns, dial bars, crane beacons.
			vec3 l_col = mix(u_shift_normal, u_shift_alarm, active_disaster);
			l_col = mix(l_col, u_shift_restored, restored);
			float pulse = 0.88 + 0.12 * sin(u_time * 2.4 + seed * 6.28);
			float d_pulse = mix(alarm_strobe, 0.18 + 0.82 * brownout, 0.35);
			float energy = mix(2.8 * pulse, 4.2 * d_pulse, active_disaster);
			energy = mix(energy, 3.6 * (0.9 + 0.1 * sin(u_time * 3.0 + seed * 4.0)), restored);
			emission = l_col * energy;
			surf_col = mix(surf_col, l_col * 0.65, 0.6);
		} else {
			// Pneumatic relay telemetry / cyan-teal conduit accent rings.
			float flow = 0.65 + 0.35 * sin(u_time * 4.8 - v_world_pos.y * 0.45 + v_world_pos.x * 0.12 + seed * 8.0);
			vec3 r_col = mix(u_relay_cyan, u_shift_alarm, active_disaster * 0.82);
			r_col = mix(r_col, mix(u_relay_cyan, u_shift_restored, 0.28), restored);
			float r_e = mix(2.2 * flow, 3.4 * alarm_strobe, active_disaster);
			r_e = mix(r_e, 3.8 * (0.75 + 0.25 * sin(u_time * 5.5 - v_world_pos.y * 0.6)), restored);
			emission = r_col * r_e;
		}
	}

	// Analytical subterranean cavern lighting cues (teal top-shaft rim + warm orange under-bounce).
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.2);
	float up_catch = clamp(v_world_nrm.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 teal_rim = u_haze_mid * fresnel * (0.28 + 0.32 * up_catch) * (1.0 - active_disaster * 0.32);

	// Local warm bounce near Vista Island (31.5, 8, 29), North Governor (0, 26, -70), West Siphon (-66, 18, 52).
	float b_island = exp(-length(v_world_pos - vec3(31.5, 10.0, 29.0)) * 0.055);
	float b_north = exp(-length(v_world_pos - vec3(0.0, 24.0, -70.0)) * 0.028);
	float b_west = exp(-length(v_world_pos - vec3(-66.0, 18.0, 52.0)) * 0.030);
	float warm_bounce = clamp(b_island * 0.55 + b_north * 0.48 + b_west * 0.48, 0.0, 0.85);
	vec3 bounce_col = mix(u_shift_normal, u_shift_alarm * (0.55 + 0.45 * sin(u_time * 7.2)), active_disaster);
	bounce_col = mix(bounce_col, u_shift_restored, restored);
	emission += surf_col * bounce_col * warm_bounce * (0.30 + 0.24 * w_brass) + teal_rim * 0.24;

	// Deep teal atmospheric perspective + abyssal bottom mist (replaces double world fog).
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float dist_haze = smoothstep(22.0, 150.0, cam_dist) * 0.80 * u_haze_strength;
	float abyss_haze = (1.0 - smoothstep(-38.0, -4.0, v_world_pos.y)) * 0.80 * u_haze_strength;
	float height_fade = smoothstep(46.0, 96.0, v_world_pos.y) * 0.34 * u_haze_strength;
	float haze = clamp(max(dist_haze, max(abyss_haze, height_fade)), 0.0, 0.84);

	vec3 haze_col = mix(u_haze_deep, u_haze_mid, smoothstep(-30.0, 35.0, v_world_pos.y));
	haze_col = mix(haze_col, vec3(0.11, 0.09, 0.10), active_disaster * 0.26);
	haze_col = mix(haze_col, vec3(0.05, 0.18, 0.21), restored * 0.22);

	ALBEDO = mix(surf_col, haze_col, haze);
	METALLIC = metal * (1.0 - haze * 0.65);
	ROUGHNESS = mix(rough, 0.92, haze * 0.75);
	SPECULAR = 0.55;
	// Preserve emissive glow beacons cutting cleanly through the deep teal haze!
	EMISSION = emission * (1.0 - haze * 0.30) + haze_col * haze * 0.16;
}
