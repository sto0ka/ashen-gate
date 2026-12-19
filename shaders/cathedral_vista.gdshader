shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Ashen Gate XI: The Drowned Cathedral — Master Underwater Gothic Architecture & Seabed Shader.
// Supports both merged SurfaceTool sector assemblies (u_use_instance_custom = false, UV2 + COLOR)
// and MultiMesh batched props (u_use_instance_custom = true, INSTANCE_CUSTOM + COLOR).
//
// Material encoding (v_mat_data):
//   x = mat_type : 0.00 Barnacled Drowned Gothic Limestone / Ashlar Masonry
//                  0.25 Weathered Blue-Slate Roof Shingles & Steep Gables
//                  0.50 Tarnished Verdigris Bronze / Wrought-Iron Spire Filigree
//                  0.75 Abyssal Seabed Cobblestones & Rippled Silt
//                  1.00 Swaying Submerged Anchor Chain / Lantern Cable
//   y = em_mode  : 0.00 Non-emissive drowned architecture (lit by analytical caustics & rim)
//                  0.25 Procedural Gothic Lancet / Pointed-Arch Golden Windows (moody selective glow)
//                  0.50 Grand Cathedral Stained-Glass Rose & Sanctuary Tracery
//                  0.75 Sunken Golden Street Lanterns / Belfry Sanctuary Cores
//                  0.95 Subtle Bioluminescent Coral / Carved Abyssal Rune Glow
//   z = aux      : Sway weight for chains (mat_type > 0.90), OR district awakening group [0..1]
//   w = seed     : Deterministic per-building / per-instance seed [0..1]

uniform float u_time = 0.0;
uniform float u_done = 0.0;
uniform float u_done_wave = 0.0;
uniform bool u_use_instance_custom = false;

uniform vec3 u_gold_warm : source_color = vec3(1.00, 0.66, 0.22);
uniform vec3 u_gold_bright : source_color = vec3(1.00, 0.84, 0.44);
uniform vec3 u_amber_deep : source_color = vec3(0.92, 0.42, 0.12);
uniform vec3 u_teal_caustic : source_color = vec3(0.24, 0.80, 0.82);
uniform vec3 u_bio_cyan : source_color = vec3(0.20, 0.88, 0.84);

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

float caustic_pattern(vec2 p, float t) {
	vec2 q1 = p * 0.22 + vec2(t * 0.20, -t * 0.15);
	vec2 q2 = p * 0.34 + vec2(-t * 0.17, t * 0.24);
	float w1 = sin(q1.x * 2.2 + sin(q1.y * 2.0 + t * 0.60));
	float w2 = sin(q2.y * 2.5 + cos(q2.x * 2.1 - t * 0.50));
	float w3 = sin((q1.x - q2.y) * 1.8 + t * 0.42);
	float ridge = 1.0 - abs(w1 + w2 * 0.85 + w3 * 0.42) * 0.43;
	return pow(clamp(ridge, 0.0, 1.0), 3.8);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	if (u_use_instance_custom) {
		v_mat_data = INSTANCE_CUSTOM;
	} else {
		float w_seed = fract(sin(dot(floor(wp.xz * 0.09), vec2(12.9898, 78.233))) * 43758.5453);
		float aux_val = clamp(COLOR.a, 0.0, 1.0);
		v_mat_data = vec4(UV2.x, UV2.y, aux_val, w_seed);
	}

	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float sway_w = clamp(v_mat_data.z, 0.0, 1.0);
	float seed = v_mat_data.w;

	if (mat_type > 0.90 && sway_w > 0.01) {
		float drift = sin(u_time * 0.90 + seed * 19.0 + wp.x * 0.05 + wp.z * 0.04);
		float eddy = cos(u_time * 1.6 + seed * 31.0 + wp.y * 0.12) * 0.3;
		float disp = clamp((drift * 0.7 + eddy) * sway_w * 0.34, -0.38, 0.38);
		wp.x += disp * 0.65;
		wp.z += disp * 0.75;
		wp.y -= abs(disp) * 0.06;
		VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
	}

	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float em_mode = clamp(v_mat_data.y, 0.0, 1.0);
	float group_id = clamp(v_mat_data.z, 0.0, 1.0);
	float seed = v_mat_data.w;

	vec3 wn = normalize(v_world_nrm);
	vec3 awn = abs(wn);
	vec2 tri_uv = awn.y > 0.65 ? v_world_pos.xz : (awn.x > awn.z ? v_world_pos.zy : v_world_pos.xy);

	float n_macro = noise2d(tri_uv * 0.15 + vec2(seed * 7.3, seed * 4.1));
	float n_mid = noise2d(tri_uv * 0.62 + vec2(seed * 5.7, 1.9));
	float n_fine = noise2d(tri_uv * 2.45 + vec2(2.3, seed * 8.9));

	// Gothic ashlar stone courses & mortar grooves.
	float course_y = abs(fract(v_world_pos.y * 0.42) - 0.5);
	float course_x = abs(fract((tri_uv.x + floor(v_world_pos.y * 0.42) * 0.5) * 0.24) - 0.5);
	float mortar = smoothstep(0.45, 0.495, course_y) + smoothstep(0.46, 0.496, course_x) * 0.65;

	// Algae / sea-moss & weathered barnacle crust.
	float moss_mask = smoothstep(0.32, 0.82, n_macro * 0.65 + n_mid * 0.35) * (0.35 + 0.65 * clamp(wn.y * 0.8 + 0.35, 0.0, 1.0));
	float barnacle = smoothstep(0.74, 0.92, n_fine * 0.7 + n_mid * 0.3) * (1.0 - smoothstep(-2.0, 26.0, v_world_pos.y) * 0.45);

	// 1. Drowned Gothic Limestone / Ashlar (mat ~ 0.00)
	vec3 stone_col = mix(vec3(0.09, 0.145, 0.165), vec3(0.20, 0.26, 0.275), n_macro * 0.6 + n_fine * 0.4);
	stone_col *= (1.0 - mortar * 0.34);
	stone_col = mix(stone_col, vec3(0.05, 0.155, 0.13), moss_mask * 0.54);
	stone_col = mix(stone_col, vec3(0.30, 0.34, 0.32), barnacle * 0.25);

	// 2. Weathered Blue-Slate Shingles (mat ~ 0.25)
	float shingle_row = abs(fract(v_world_pos.y * 1.15) - 0.5);
	float shingle_col = abs(fract((tri_uv.x + floor(v_world_pos.y * 1.15) * 0.5) * 0.95) - 0.5);
	float shingle_edge = smoothstep(0.43, 0.49, shingle_row) + smoothstep(0.44, 0.495, shingle_col) * 0.45;
	vec3 slate_col = mix(vec3(0.045, 0.085, 0.12), vec3(0.10, 0.16, 0.21), n_mid * 0.6 + n_fine * 0.4);
	slate_col *= (1.0 - shingle_edge * 0.30);
	slate_col = mix(slate_col, vec3(0.06, 0.18, 0.16), moss_mask * 0.40);

	// 3. Tarnished Verdigris Bronze / Wrought-Iron Filigree (mat ~ 0.50)
	vec3 bronze_base = mix(vec3(0.22, 0.18, 0.12), vec3(0.44, 0.34, 0.20), n_fine * 0.55 + n_mid * 0.45);
	vec3 verdigris = vec3(0.11, 0.34, 0.31);
	vec3 bronze_col = mix(bronze_base, verdigris, smoothstep(0.28, 0.76, n_macro * 0.7 + n_mid * 0.3) * 0.78);

	// 4. Abyssal Seabed Cobblestones & Silt (mat ~ 0.75)
	float ripple = 0.5 + 0.5 * sin(v_world_pos.x * 0.85 + v_world_pos.z * 0.45 + n_macro * 4.5);
	vec3 silt_col = mix(vec3(0.04, 0.085, 0.105), vec3(0.09, 0.165, 0.18), ripple * 0.55 + n_mid * 0.45);
	silt_col = mix(silt_col, vec3(0.025, 0.07, 0.08), smoothstep(0.35, 0.85, n_macro) * 0.45);

	// 5. Anchor Chain / Cable (mat ~ 1.00)
	vec3 chain_col = mix(vec3(0.07, 0.10, 0.12), vec3(0.15, 0.21, 0.21), n_fine);

	float w_slate = smoothstep(0.10, 0.25, mat_type) * (1.0 - smoothstep(0.30, 0.43, mat_type));
	float w_bronze = smoothstep(0.36, 0.50, mat_type) * (1.0 - smoothstep(0.56, 0.68, mat_type));
	float w_silt = smoothstep(0.62, 0.75, mat_type) * (1.0 - smoothstep(0.82, 0.92, mat_type));
	float w_chain = smoothstep(0.88, 0.97, mat_type);
	float w_stone = clamp(1.0 - w_slate - w_bronze - w_silt - w_chain, 0.0, 1.0);

	vec3 surf_col = stone_col * w_stone
		+ slate_col * w_slate
		+ bronze_col * w_bronze
		+ silt_col * w_silt
		+ chain_col * w_chain;
	surf_col *= COLOR.rgb;

	float metal = w_stone * 0.06 + w_slate * 0.14 + w_bronze * 0.74 + w_silt * 0.04 + w_chain * 0.62;
	float rough = w_stone * 0.72 + w_slate * 0.52 + w_bronze * 0.36 + w_silt * 0.84 + w_chain * 0.48;
	rough = clamp(rough + (n_mid - 0.5) * 0.14, 0.18, 0.94);

	// Ending awakening wave: golden tide sweeps upward and outward from the Great Cathedral.
	float dist_cath = length(v_world_pos - vec3(0.0, 26.0, -82.0));
	float wave_front = u_done_wave * 210.0 - 20.0;
	float awaken_sweep = smoothstep(-28.0, 18.0, wave_front - dist_cath * 0.85 + v_world_pos.y * 0.45);
	float done_boost = u_done * (0.30 + 0.70 * awaken_sweep);

	// Analytical Underwater Caustics & Pelagic Lighting (zero Light3D required!).
	float caust = caustic_pattern(v_world_pos.xz + vec2(v_world_pos.y * 0.16, -v_world_pos.y * 0.10), u_time);
	float up_catch = clamp(wn.y * 0.72 + 0.36, 0.0, 1.0);
	float depth_att = smoothstep(-24.0, 38.0, v_world_pos.y);
	vec3 caustic_tint = mix(u_teal_caustic, vec3(0.56, 0.90, 0.80), done_boost * 0.48);
	vec3 caustic_light = caustic_tint * caust * up_catch * (0.18 + 0.48 * depth_att) * (1.0 + done_boost * 0.45);

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - clamp(abs(dot(wn, view_dir)), 0.0, 1.0), 2.4);
	vec3 rim_col = mix(vec3(0.12, 0.42, 0.50), vec3(0.36, 0.76, 0.72), done_boost * 0.50);
	vec3 pelagic_rim = rim_col * fresnel * (0.18 + 0.28 * depth_att);

	// Subtle warm golden light bounce near the Great Drowned Cathedral & tunnel streets.
	float cath_glow = exp(-dist_cath * 0.032) * (0.18 + 0.22 * fresnel);
	float street_glow = exp(-abs(abs(v_world_pos.x) - 14.0) * 0.09) * smoothstep(62.0, 22.0, v_world_pos.z)
		* smoothstep(14.0, 24.0, v_world_pos.z) * (1.0 - smoothstep(12.0, 28.0, v_world_pos.y)) * 0.10;
	vec3 warm_bounce = u_gold_warm * (cath_glow + street_glow) * (1.0 + done_boost * 0.60);

	float abyss_dark = smoothstep(-26.0, -4.0, v_world_pos.y);
	surf_col *= mix(0.42, 1.0, abyss_dark);

	vec3 emission = vec3(0.0);

	if (em_mode > 0.10) {
		if (em_mode < 0.38) {
			// Moody, antialiased Gothic Pointed-Arch Lancet Windows (candlelit honey-gold & deep amber).
			vec2 win_uv = vec2(tri_uv.x * 0.34, v_world_pos.y * 0.22);
			vec2 cell = floor(win_uv);
			vec2 sub = fract(win_uv);

			// Smooth antialiased pointed Gothic lancet arch with thick masonry piers between bays!
			float dx = abs(sub.x - 0.5) * 2.0;
			float arch_top = 0.84 - pow(dx, 1.45) * 0.32;
			float pane = smoothstep(0.24, 0.28, sub.x) * (1.0 - smoothstep(0.72, 0.76, sub.x))
				* smoothstep(0.16, 0.20, sub.y) * (1.0 - smoothstep(arch_top - 0.04, arch_top, sub.y));

			// Clean vertical center mullion + horizontal Gothic transom (zero high-frequency sparkle!).
			float mid_mullion = smoothstep(0.025, 0.065, abs(sub.x - 0.5));
			float transom = smoothstep(0.025, 0.058, abs(sub.y - 0.48));
			float glass_mask = pane * (0.28 + 0.72 * mid_mullion * transom);
			// Suppress windows on horizontal roofs, cornices, or seabed.
			glass_mask *= (1.0 - smoothstep(0.42, 0.72, awn.y));

			// Dark recessed unlit Gothic window panes still darken the stone slightly for rich relief!
			surf_col *= (1.0 - pane * 0.55);

			float pr = hash21(cell + vec2(group_id * 13.7, 5.3));
			float pr2 = hash21(cell * 1.43 + vec2(4.1, group_id * 19.1));
			// Selective moody lighting (~28% lit normally -> ~58% lit during golden ending!).
			float floor_band = step(0.18, fract(cell.y * 0.25 + seed * 0.4));
			float lit_base = step(0.72, pr) * floor_band;
			float lit_done = step(0.42, pr) * floor_band;
			float lit = mix(lit_base, lit_done, done_boost);

			// Soft underwater candle / hearth shimmer.
			float flicker = 0.90 + 0.10 * sin(u_time * (1.5 + pr2 * 2.2) + pr * 31.0);
			vec3 w_col = mix(u_amber_deep, u_gold_warm, smoothstep(0.15, 0.82, pr2));
			w_col = mix(w_col, u_gold_bright, smoothstep(0.76, 0.98, pr2) * 0.65 + done_boost * 0.28);
			// Warm hearth gradient (brighter amber near bottom hearth, softer honey near pointed arch).
			float room_grad = 0.72 + 0.36 * (1.0 - smoothstep(0.20, 0.82, sub.y));

			float energy = (1.55 + 0.75 * pr) * (1.0 + done_boost * 0.42) * flicker;
			emission = w_col * glass_mask * lit * room_grad * energy;
			surf_col = mix(surf_col, w_col * 0.45, glass_mask * lit * 0.75);
		} else if (em_mode < 0.62) {
			// Grand Cathedral Stained-Glass Rose Window & Pointed Sanctuary Door Tracery.
			vec2 local_xy = v_world_pos.xy - vec2(0.0, 32.0);
			float r = length(local_xy);
			float ang = atan(local_xy.y, local_xy.x);
			float petal = 0.5 + 0.5 * cos(ang * 12.0);
			float ring = 0.5 + 0.5 * sin(r * 1.35);
			float lead_r = smoothstep(0.06, 0.18, abs(sin(ang * 6.0)));
			float lead_c = smoothstep(0.05, 0.16, abs(fract(r * 0.26) - 0.5));
			float stained = 0.38 + 0.62 * lead_r * lead_c;

			float shimmer = 0.92 + 0.08 * sin(u_time * 1.4 + ang * 3.0 + r * 0.35);
			// Rich medieval cathedral stained-glass jewel tones: molten amber, honey gold, deep ruby & sea-teal accents!
			vec3 ruby_amber = vec3(0.88, 0.30, 0.12);
			vec3 rose_col = mix(ruby_amber, u_gold_warm, petal * 0.58 + ring * 0.32);
			rose_col = mix(rose_col, u_gold_bright, smoothstep(0.68, 0.95, petal * ring) * 0.55 + done_boost * 0.32);
			rose_col = mix(rose_col, vec3(0.24, 0.82, 0.84), smoothstep(0.75, 0.96, (1.0 - petal) * ring) * 0.38);

			float energy = (2.65 + done_boost * 1.35) * shimmer * stained;
			emission = rose_col * energy;
			surf_col = mix(surf_col, rose_col * 0.55, 0.75);
		} else if (em_mode < 0.85) {
			// Sunken Golden Street Lanterns & Belfry Cores (warm rich amber, never blown-out white!).
			float pulse = 0.88 + 0.12 * sin(u_time * 2.2 + seed * 17.0 + v_world_pos.z * 0.15);
			vec3 l_col = mix(u_amber_deep, u_gold_warm, 0.65 + done_boost * 0.25);
			emission = l_col * (2.35 + done_boost * 1.15) * pulse;
			surf_col = l_col * 0.70;
		} else {
			// Subtle Bioluminescent Coral / Carved Abyssal Rune Accents.
			float pulse = 0.80 + 0.20 * sin(u_time * 1.8 + seed * 23.0 + v_world_pos.y * 0.3);
			vec3 b_col = mix(u_bio_cyan, u_gold_bright, done_boost * 0.50);
			emission = b_col * (1.85 + done_boost * 1.15) * pulse;
			surf_col = mix(surf_col, b_col * 0.5, 0.65);
		}
	}

	ALBEDO = surf_col;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = mix(0.42, 0.78, w_bronze + caust * 0.25);
	EMISSION = emission + (caustic_light + pelagic_rim + warm_bounce) * mix(0.55, 1.0, abyss_dark);
}
