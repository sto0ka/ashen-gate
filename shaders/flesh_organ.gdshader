shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Ashen Gate XIV: The Fleshworks — Monumental Beating Organ & Hanging Cardiac Bells Shader.
// Calibrated for rich ACES shading: warm carved bone-ivory ribs, gleaming burnished brass,
// translucent backlit alabaster-rose vellum with flowing teal veins, and deep jewel-like
// sculpted luminous teal bell cavities with concentric bronze acoustic rings (zero white blowout!).

uniform float u_time = 0.0;
uniform float u_pulse = 0.0;
uniform float u_breath = 0.0;
uniform float u_systole = 0.0;
uniform float u_done = 0.0;
uniform bool u_use_instance_custom = false;

uniform vec3 u_teal_glow : source_color = vec3(0.08, 0.74, 0.66);
uniform vec3 u_teal_deep : source_color = vec3(0.018, 0.18, 0.22);
uniform vec3 u_wine_accent : source_color = vec3(0.46, 0.045, 0.095);
uniform vec3 u_brass_lit : source_color = vec3(0.88, 0.64, 0.24);
uniform vec3 u_gold_done : source_color = vec3(0.96, 0.74, 0.30);
uniform vec3 u_haze_deep : source_color = vec3(0.028, 0.038, 0.052);

varying vec3 v_world_pos;
varying vec3 v_local_pos;
varying vec3 v_world_nrm;
varying vec4 v_surf_data;
varying float v_local_beat;
varying float v_height_u;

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

float cardiac_wave(float ph) {
	float b1 = exp(-pow((ph - 0.50) * 14.0, 2.0));
	float b2 = exp(-pow((ph - 0.63) * 18.0, 2.0)) * 0.62;
	return clamp(b1 + b2, 0.0, 1.0);
}

void vertex() {
	vec3 lp = VERTEX;
	vec3 ln = NORMAL;

	float phase_off = 0.0;
	float swing_amp = 0.0;
	float pulse_amp = 1.0;
	float seed = 0.35;

	if (u_use_instance_custom) {
		phase_off = INSTANCE_CUSTOM.x;
		swing_amp = INSTANCE_CUSTOM.y;
		pulse_amp = max(0.35, INSTANCE_CUSTOM.z);
		seed = INSTANCE_CUSTOM.w;
	}

	float local_p = fract(u_pulse - phase_off + 1.0);
	float local_breath = 0.5 - 0.5 * cos(local_p * 6.283185);
	float local_sys = cardiac_wave(local_p);
	float relax = mix(1.0, 0.72, u_done);

	// Peristaltic traveling beat wave along vertical bell/organ height (UV.y: 0 bottom -> 1 crown).
	float wave_ph = fract(local_p - (1.0 - UV.y) * 0.14 + 1.0);
	float peri = cardiac_wave(wave_ph);
	float expand_w = clamp(COLOR.a, 0.0, 1.0);

	// Organic radial expansion & subtle vertical lift during inhale + systole.
	float rad_scale = 1.0 + expand_w * pulse_amp * relax * (local_breath * 0.115 + peri * 0.085);
	float y_lift = expand_w * pulse_amp * relax * (local_breath * 0.06 - peri * 0.035);
	lp.x *= rad_scale;
	lp.z *= rad_scale;
	lp.y *= (1.0 - y_lift * 0.35);
	lp.y += y_lift * 0.42;

	// Pendulum tolling sway for MultiMesh hanging cardiac bells (pivot at local origin y = 0).
	if (u_use_instance_custom && swing_amp > 0.005) {
		float sw_x = sin(u_time * 0.72 + phase_off * 6.283185 + seed * 11.0) * 0.085 * swing_amp;
		float sw_z = cos(u_time * 0.58 + phase_off * 6.283185 + seed * 7.0) * 0.055 * swing_amp;
		sw_x += sin(local_p * 6.283185) * 0.032 * swing_amp * relax;
		float cx = cos(sw_x);
		float sx = sin(sw_x);
		float cz = cos(sw_z);
		float sz = sin(sw_z);

		vec3 p1 = vec3(lp.x * cz - lp.y * sz, lp.x * sz + lp.y * cz, lp.z);
		lp = vec3(p1.x, p1.y * cx - p1.z * sx, p1.y * sx + p1.z * cx);

		vec3 n1 = vec3(ln.x * cz - ln.y * sz, ln.x * sz + ln.y * cz, ln.z);
		ln = normalize(vec3(n1.x, n1.y * cx - n1.z * sx, n1.y * sx + n1.z * cx));
	}

	VERTEX = lp;
	NORMAL = ln;

	vec4 wp = MODEL_MATRIX * vec4(lp, 1.0);
	v_local_pos = lp;
	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(ln, 0.0)).xyz);
	v_surf_data = vec4(UV2.x, UV2.y, expand_w, seed);
	v_local_beat = clamp(local_breath * 0.55 + local_sys * 0.65 + peri * 0.35, 0.0, 1.25);
	v_height_u = clamp(UV.y, 0.0, 1.0);
}

void fragment() {
	float mat_type = clamp(v_surf_data.x, 0.0, 1.0);
	float em_w = clamp(v_surf_data.y, 0.0, 1.0);
	float seed = v_surf_data.w;

	vec3 wn = normalize(v_world_nrm);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = clamp(abs(dot(wn, view_dir)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.2);

	float ang = atan(v_local_pos.z, v_local_pos.x);
	vec2 pat_uv = vec2(ang * 2.4, v_local_pos.y * 0.55);
	float n_macro = noise2d(pat_uv * 0.72 + vec2(seed * 7.1, 1.3));
	float n_fine = noise2d(pat_uv * 2.85 + vec2(3.7, seed * 5.9));

	// 1. Warm Sculpted Bone-Ivory Exoskeleton Ribs (mat ~ 0.00)
	float rib_flute = 0.5 + 0.5 * sin(ang * 16.0);
	vec3 ivory_col = mix(vec3(0.36, 0.28, 0.21), vec3(0.86, 0.78, 0.64), rib_flute * 0.55 + n_macro * 0.45);
	ivory_col = mix(ivory_col, vec3(0.94, 0.86, 0.72), fresnel * 0.32);

	// 2. Gleaming Burnished Alchemical Brass Cage / Rings / Organ Pipes (mat ~ 0.33)
	float ring_seam = smoothstep(0.84, 0.96, abs(sin(v_local_pos.y * 3.8)));
	vec3 brass_col = mix(vec3(0.32, 0.19, 0.07), u_brass_lit, 0.48 + 0.52 * (n_fine * 0.45 + fresnel * 0.55));
	brass_col *= (1.0 - ring_seam * 0.28);

	// 3. Translucent Backlit Alabaster-Vellum Ventricle with Flowing Teal & Wine Veins (mat ~ 0.66)
	float vein_a = smoothstep(0.54, 0.90, abs(noise2d(pat_uv * 1.65 - vec2(0.0, u_time * 0.20)) - 0.5) * 2.0);
	float vein_b = 0.5 + 0.5 * sin(v_local_pos.y * 1.8 - u_pulse * 6.283185 + sin(ang * 6.0) * 1.4);
	float rib_shade = 0.62 + 0.38 * sin(ang * 8.0 + 0.4);
	vec3 vellum_base = mix(vec3(0.32, 0.18, 0.18), vec3(0.64, 0.50, 0.42), (n_macro * 0.58 + n_fine * 0.42) * rib_shade);
	vec3 vein_col = mix(u_teal_glow, u_gold_done, u_done * 0.60);
	vellum_base = mix(vellum_base, vein_col * 0.72, vein_a * 0.48);

	// 4. Deep Sculpted Luminous Teal Bell Resonance Cavity & Clapper Jewel (mat ~ 1.00)
	// Concentric acoustic brass-dark rib rings & radial cathedral ribs inside the bell throat!
	float r_loc = length(v_local_pos.xz);
	float ac_ring = smoothstep(0.76, 0.94, abs(sin(v_height_u * 18.8495)));
	float ac_spoke = smoothstep(0.84, 0.96, abs(sin(ang * 6.0)));
	float bell_ribs = clamp(max(ac_ring * 0.72, ac_spoke * 0.58), 0.0, 0.85);
	float flow = 0.5 + 0.5 * sin(v_local_pos.y * 1.6 - u_time * 2.2 + ang * 3.0);
	// Deep abyssal teal near bell mouth, glowing brighter toward the deep central throat apex!
	float throat_depth = smoothstep(0.02, 0.95, v_height_u);
	vec3 core_col = mix(u_teal_deep, u_teal_glow, 0.25 + 0.55 * throat_depth + 0.20 * flow);
	core_col = mix(core_col, u_gold_done * 0.85, u_done * (0.42 + 0.32 * throat_depth));
	core_col = mix(core_col, vec3(0.16, 0.11, 0.06), bell_ribs * 0.82);

	float w_ivory = 1.0 - smoothstep(0.10, 0.22, mat_type);
	float w_brass = smoothstep(0.18, 0.30, mat_type) * (1.0 - smoothstep(0.42, 0.54, mat_type));
	float w_vellum = smoothstep(0.50, 0.62, mat_type) * (1.0 - smoothstep(0.76, 0.88, mat_type));
	float w_core = smoothstep(0.82, 0.95, mat_type);

	vec3 base_col = ivory_col * w_ivory + brass_col * w_brass + vellum_base * w_vellum + core_col * w_core;
	base_col *= mix(vec3(1.0), COLOR.rgb * 1.18, 0.30);

	float rough = 0.44 * w_ivory + 0.24 * w_brass + 0.42 * w_vellum + mix(0.22, 0.42, bell_ribs) * w_core;
	float metal = 0.06 * w_ivory + 0.90 * w_brass + 0.06 * w_vellum + mix(0.14, 0.78, bell_ribs) * w_core;

	// Analytical Warm Cathedral Key + Sculptural Rim (gives crisp 3D volume to ivory & brass!)
	vec3 key_dir = normalize(vec3(0.32, 0.75, 0.52));
	float key_ndotl = clamp(dot(wn, key_dir) * 0.55 + 0.45, 0.0, 1.0);
	vec3 warm_key = mix(vec3(0.88, 0.74, 0.52), u_gold_done, u_done * 0.65);
	vec3 em_col = warm_key * key_ndotl * (0.20 * w_ivory + 0.28 * w_brass);

	vec3 rim_tint = mix(u_teal_glow, u_gold_done, u_done * 0.65);
	em_col += rim_tint * fresnel * (0.22 + 0.16 * v_local_beat) * (0.45 * w_ivory + 0.40 * w_brass);

	// Subtle warm wine-crimson recessed shadow warmth inside ivory rib flutes
	em_col += mix(u_wine_accent * 0.36, u_gold_done * 0.32, u_done * 0.80) * w_ivory * (1.0 - rib_flute) * (0.22 + 0.34 * v_local_beat);

	// Translucent Vellum Ventricles: rich backlit jewel-toned wine-and-teal chamber glow (zero white blowout!)
	if (w_vellum > 0.05) {
		float pulse_e = 0.30 + 0.32 * v_local_beat + 0.16 * vein_b;
		vec3 v_inner = mix(mix(u_wine_accent * 0.95, u_teal_glow * 0.88, 0.32 + 0.68 * vein_a), u_gold_done * 0.84, u_done * 0.62);
		em_col += v_inner * w_vellum * pulse_e * (0.68 + 0.38 * (1.0 - ndv)) * rib_shade;
	}

	// Luminous Teal Resonance Cavity & Clapper Jewel (sculpted radial gradient, dark ribs stay crisp!)
	if (w_core > 0.05 || em_w > 0.65) {
		float cavity_mask = 1.0 - bell_ribs * w_core * 0.88;
		float rad_core = mix(0.42, 1.05, throat_depth * 0.7 + (1.0 - clamp(r_loc / 6.5, 0.0, 1.0)) * 0.3);
		float core_e = (0.46 + 0.36 * v_local_beat + u_done * 0.18) * rad_core * cavity_mask * max(w_core, em_w * 0.65);
		vec3 c_glow = mix(mix(u_teal_deep * 1.4, u_teal_glow, 0.45 + 0.55 * flow), mix(u_teal_glow, u_gold_done, 0.58), u_done);
		em_col += c_glow * core_e;
	}

	// Smooth cavern haze
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float fog_f = smoothstep(72.0, 170.0, cam_dist);
	vec3 haze = mix(u_haze_deep, vec3(0.056, 0.078, 0.074), u_done);

	ALBEDO = mix(base_col, haze, fog_f * 0.78);
	ROUGHNESS = clamp(mix(rough, 0.90, fog_f), 0.10, 0.96);
	METALLIC = clamp(metal * (1.0 - fog_f), 0.0, 0.94);
	EMISSION = mix(em_col, haze * 0.5, fog_f * 0.76);
}
