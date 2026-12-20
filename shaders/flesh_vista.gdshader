shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Ashen Gate XIV: The Fleshworks — Master Kinetic Cavern Architecture Shader.
// Tuned for ACES tonemapping: warm carved bone-ivory, burnished antique brass,
// deep stratified cavern basalt, sumptuous wine-red braided cable networks,
// backlit alabaster vellum, and rich non-blown-out luminous teal conduits.
//
// Material encoding (v_mat_data):
//   x = mat_type : 0.00 Carved Bone-Ivory / Fluted Calcified Travertine Buttresses & Ribs
//                  0.20 Burnished & Oxidized Alchemical Brass Collars, Pipes & Manifolds
//                  0.40 Deep Hollow Cavern Basalt / Stratified Bedrock Shell
//                  0.60 Wine-Red Braided Fibrous Tension Cable Networks
//                  0.80 Translucent Alabaster Vellum / Acoustic Bellows Panels
//                  1.00 Luminous Teal Perfusion Glass-Vein Conduits & Flutes
//   y = em_mode  : 0.00 Non-emissive (analytical warm-ivory cathedral light + teal up-bounce)
//                  0.25 Luminous Teal Fluid Conduit / Perfusion Flute
//                  0.50 Great North Apse Luminous Teal-and-Brass Rose-Valve Mandala
//                  0.75 Warm Antique Brass-Amber Cathedral Pressure Lanterns / Gauges
//                  0.95 Wine-Red Braided Arterial Cable Peristaltic Pulse
//   z = aux      : Sway / breath expansion weight [0..1]
//   w = seed     : Deterministic per-element variation [0..1]

uniform float u_time = 0.0;
uniform float u_pulse = 0.0;
uniform float u_breath = 0.0;
uniform float u_systole = 0.0;
uniform float u_done = 0.0;
uniform float u_done_wave = 0.0;
uniform bool u_use_instance_custom = false;

uniform vec3 u_teal_glow : source_color = vec3(0.10, 0.78, 0.68);
uniform vec3 u_teal_deep : source_color = vec3(0.025, 0.24, 0.28);
uniform vec3 u_wine_cable : source_color = vec3(0.30, 0.024, 0.056);
uniform vec3 u_wine_pulse : source_color = vec3(0.58, 0.055, 0.11);
uniform vec3 u_brass_warm : source_color = vec3(0.86, 0.62, 0.24);
uniform vec3 u_gold_done : source_color = vec3(0.96, 0.72, 0.28);
uniform vec3 u_haze_deep : source_color = vec3(0.028, 0.038, 0.052);
uniform vec3 u_haze_done : source_color = vec3(0.056, 0.078, 0.074);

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
		float w_seed = fract(sin(dot(floor(wp.xz * 0.11), vec2(12.9898, 78.233))) * 43758.5453);
		v_mat_data = vec4(UV2.x, UV2.y, clamp(COLOR.a, 0.0, 1.0), w_seed);
	}

	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float aux = clamp(v_mat_data.z, 0.0, 1.0);
	float seed = v_mat_data.w;

	// 1. Subtle tension sway & inhale tautening on wine-red braided cable networks.
	if (mat_type > 0.50 && mat_type < 0.70 && aux > 0.01) {
		float sway_t = sin(u_time * 0.85 + seed * 23.0 + wp.z * 0.08 + wp.x * 0.06);
		float breath_lift = (u_breath - 0.5) * 0.34 + u_systole * 0.10;
		float side_disp = clamp(sway_t * 0.16 * aux, -0.22, 0.22);
		wp.x += side_disp * 0.65;
		wp.z += side_disp * 0.55;
		wp.y += breath_lift * aux;
		VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
	} else if (mat_type < 0.12 && aux > 0.01 && wp.y > 14.0) {
		// 2. Monumental upper cathedral ivory ribs breathe gently outward on inhale (strictly overhead y > 14).
		float relax = mix(1.0, 0.68, u_done);
		float expand = (u_breath * 0.36 + u_systole * 0.10) * aux * relax;
		vec2 radial = wp.xz;
		float rlen = max(length(radial), 0.001);
		vec2 rdir = radial / rlen;
		wp.x += rdir.x * expand;
		wp.z += rdir.y * expand * 0.5;
		wp.y += expand * 0.42;
		VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
	}

	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mat_type = clamp(v_mat_data.x, 0.0, 1.0);
	float em_mode = clamp(v_mat_data.y, 0.0, 1.0);
	float seed = v_mat_data.w;

	vec3 wn = normalize(v_world_nrm);
	vec3 awn = abs(wn);
	vec2 tri_uv = awn.y > 0.64 ? v_world_pos.xz : (awn.x > awn.z ? v_world_pos.zy : v_world_pos.xy);

	float n_macro = noise2d(tri_uv * 0.16 + vec2(seed * 6.7, seed * 3.9));
	float n_mid = noise2d(tri_uv * 0.64 + vec2(2.1, seed * 7.3));
	float n_fine = noise2d(tri_uv * 2.60 + vec2(seed * 9.1, 4.2));

	// 1. Carved Bone-Ivory / Warm Fluted Travertine (mat ~ 0.00)
	float flute = 0.5 + 0.5 * sin(tri_uv.x * 3.8 + n_macro * 1.1);
	float lamella = 0.5 + 0.5 * sin(v_world_pos.y * 0.95 + n_mid * 1.8);
	float rib_groove = smoothstep(0.16, 0.84, flute);
	vec3 ivory_dark = vec3(0.32, 0.26, 0.205);
	vec3 ivory_mid = vec3(0.68, 0.59, 0.47);
	vec3 ivory_lit = vec3(0.88, 0.80, 0.66);
	vec3 ivory_col = mix(ivory_dark, ivory_mid, rib_groove * 0.65 + n_macro * 0.35);
	ivory_col = mix(ivory_col, ivory_lit, smoothstep(0.42, 0.92, lamella * 0.55 + n_fine * 0.45) * 0.52);
	// Subtle verdigris mineral tint only deep near waterlines (y < -4)
	float low_patina = 1.0 - smoothstep(-14.0, -3.5, v_world_pos.y);
	ivory_col = mix(ivory_col, vec3(0.14, 0.28, 0.28), low_patina * 0.48);

	// 2. Burnished & Oxidized Alchemical Brass (mat ~ 0.20)
	float seam_y = abs(fract(v_world_pos.y * 0.72) - 0.5);
	float rivet = smoothstep(0.84, 0.96, sin(tri_uv.x * 14.0) * sin(tri_uv.y * 14.0));
	float seam_groove = smoothstep(0.44, 0.495, seam_y);
	vec3 brass_dark = vec3(0.28, 0.17, 0.065);
	vec3 brass_bright = vec3(0.86, 0.62, 0.24);
	vec3 brass_col = mix(brass_dark, brass_bright, n_mid * 0.56 + n_fine * 0.44);
	brass_col *= (1.0 - seam_groove * 0.34);
	brass_col += vec3(0.18, 0.13, 0.05) * rivet;
	brass_col = mix(brass_col, vec3(0.10, 0.30, 0.28), smoothstep(0.68, 0.94, n_macro) * 0.28);

	// 3. Deep Hollow Cavern Basalt / Stratified Bedrock (mat ~ 0.40)
	float strata = 0.5 + 0.5 * sin(v_world_pos.y * 0.36 + n_macro * 4.2);
	float rib_carve = 0.5 + 0.5 * sin((v_world_pos.x + v_world_pos.z) * 0.28 + n_mid * 1.6);
	vec3 cavern_col = mix(vec3(0.055, 0.048, 0.072), vec3(0.145, 0.118, 0.152), strata * 0.55 + rib_carve * 0.25 + n_mid * 0.20);
	cavern_col = mix(cavern_col, vec3(0.04, 0.14, 0.16), low_patina * 0.42);

	// 4. Wine-Red Braided Fibrous Tension Cables (mat ~ 0.60)
	float helix_a = 0.5 + 0.5 * sin((tri_uv.x + tri_uv.y) * 10.0);
	float helix_b = 0.5 + 0.5 * sin((tri_uv.x - tri_uv.y) * 10.0);
	float braid = clamp(helix_a * 0.55 + helix_b * 0.45, 0.0, 1.0);
	vec3 cable_base = mix(vec3(0.14, 0.014, 0.036), u_wine_cable * 1.55, braid * 0.72 + n_fine * 0.28);
	cable_base = mix(cable_base, vec3(0.46, 0.24, 0.16), u_done * 0.48);

	// 5. Translucent Alabaster Membrane-Vellum (mat ~ 0.80)
	float vein_net = smoothstep(0.62, 0.94, abs(noise2d(tri_uv * 0.85 + vec2(0.0, u_time * 0.05)) - 0.5) * 2.0);
	vec3 vellum_col = mix(vec3(0.48, 0.36, 0.30), vec3(0.72, 0.60, 0.48), n_macro * 0.6 + n_mid * 0.4);
	vellum_col = mix(vellum_col, vec3(0.36, 0.08, 0.12), vein_net * 0.34 * (1.0 - u_done * 0.5));

	// 6. Luminous Teal Perfusion Glass-Vein Conduits (mat ~ 1.00)
	float flow_dir = mix(-1.0, 1.0, smoothstep(0.42, 0.58, u_pulse));
	float conduit_band = 0.5 + 0.5 * sin(v_world_pos.y * 0.85 - u_time * 2.0 * flow_dir + n_mid * 2.2);
	float rib_strap = smoothstep(0.84, 0.96, abs(sin(v_world_pos.y * 2.4)));
	vec3 conduit_col = mix(u_teal_deep, u_teal_glow, 0.42 + 0.58 * conduit_band);
	conduit_col = mix(conduit_col, brass_dark, rib_strap * 0.82);

	// Smooth material band selection
	float w_ivory = 1.0 - smoothstep(0.06, 0.14, mat_type);
	float w_brass = smoothstep(0.10, 0.18, mat_type) * (1.0 - smoothstep(0.26, 0.34, mat_type));
	float w_cavern = smoothstep(0.30, 0.38, mat_type) * (1.0 - smoothstep(0.46, 0.54, mat_type));
	float w_cable = smoothstep(0.50, 0.58, mat_type) * (1.0 - smoothstep(0.66, 0.74, mat_type));
	float w_vellum = smoothstep(0.70, 0.78, mat_type) * (1.0 - smoothstep(0.86, 0.93, mat_type));
	float w_conduit = smoothstep(0.90, 0.97, mat_type);

	vec3 base_col =
		ivory_col * w_ivory +
		brass_col * w_brass +
		cavern_col * w_cavern +
		cable_base * w_cable +
		vellum_col * w_vellum +
		conduit_col * w_conduit;

	base_col *= mix(vec3(1.0), COLOR.rgb * 1.22, 0.38);

	float rough =
		0.52 * w_ivory +
		mix(0.28, 0.48, seam_groove) * w_brass +
		0.86 * w_cavern +
		0.40 * w_cable +
		0.46 * w_vellum +
		mix(0.16, 0.44, rib_strap) * w_conduit;
	rough = clamp(rough + (n_mid - 0.5) * 0.10, 0.12, 0.96);

	float metal =
		0.05 * w_ivory +
		0.84 * w_brass +
		0.04 * w_cavern +
		0.18 * w_cable +
		0.04 * w_vellum +
		mix(0.12, 0.80, rib_strap) * w_conduit;

	// Awakening wave radiating outward from the Great Beating Organ (0, 23, -3.5)
	vec3 organ_pos = vec3(0.0, 23.0, -3.5);
	float dist_organ = length(v_world_pos - organ_pos);
	float wave_front = u_done_wave * 175.0 - 15.0;
	float awaken = smoothstep(-24.0, 18.0, wave_front - dist_organ * 0.90);
	float done_eff = u_done * (0.28 + 0.72 * awaken);

	// Analytical Cathedral Lighting (balanced warm ivory/brass key + cool teal up-bounce, zero blowout!)
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - clamp(abs(dot(wn, view_dir)), 0.0, 1.0), 2.4);

	// 1. Warm cathedral parchment/brass sculptural key light so ivory buttresses & brass gleam warmly!
	vec3 key_dir = normalize(vec3(0.32, 0.78, 0.48));
	float key_ndotl = clamp(dot(wn, key_dir) * 0.55 + 0.45, 0.0, 1.0);
	vec3 warm_key_col = mix(vec3(0.84, 0.72, 0.54), vec3(1.00, 0.84, 0.52), done_eff * 0.65);
	vec3 warm_fill = warm_key_col * key_ndotl * (0.14 * w_ivory + 0.22 * w_brass + 0.04 * w_cavern + 0.09 * w_cable);

	// 2. Subtle luminous teal fluid up-bounce from the sunken canals & abyssal sea
	float down_catch = clamp(-wn.y * 0.65 + 0.35, 0.0, 1.0);
	float res_prox = exp(-max(0.0, v_world_pos.y + 8.0) * 0.048);
	float caust = pow(0.5 + 0.5 * sin(v_world_pos.x * 0.36 + u_time * 0.70 + sin(v_world_pos.z * 0.30 - u_time * 0.52)), 2.8);
	vec3 teal_tint = mix(u_teal_glow, vec3(0.28, 0.86, 0.70), done_eff * 0.55);
	vec3 teal_bounce = teal_tint * down_catch * res_prox * (0.09 + 0.14 * caust) * (0.85 + 0.30 * u_breath);

	// 3. Sculptural Fresnel rim & warm-teal organ bounce
	vec3 rim_col = mix(mix(u_teal_glow * 0.32, u_brass_warm * 0.44, w_ivory * 0.55 + w_brass * 0.85), u_gold_done * 0.48, done_eff * 0.65);
	vec3 cathedral_rim = rim_col * fresnel * (0.18 + 0.24 * w_ivory + 0.34 * w_brass + 0.14 * w_cavern);

	float organ_rad = exp(-dist_organ * 0.040) * (0.12 + 0.18 * u_breath + 0.14 * u_systole);
	float apse_rad = exp(-length(v_world_pos - vec3(0.0, 34.0, -72.0)) * 0.032) * (0.14 + 0.12 * u_breath);
	vec3 heart_bounce = mix(u_teal_glow * 0.52, u_gold_done * 0.72, done_eff * 0.68) * (organ_rad + apse_rad) * (0.38 + 0.62 * fresnel);

	vec3 em_col = warm_fill + teal_bounce + cathedral_rim + heart_bounce;

	// Selective Emissive Modes (carefully calibrated for ACES — rich jewel saturation, zero white clipping!)
	if (em_mode > 0.12 && em_mode < 0.38) {
		// Luminous Teal Fluid Conduits & Recessed Perfusion Flutes
		float wave = 0.5 + 0.5 * sin(v_world_pos.y * 0.42 - u_pulse * 6.283185 + seed * 12.0);
		float surge = 0.66 + 0.26 * u_breath + 0.30 * u_systole + 0.22 * wave;
		vec3 f_col = mix(u_teal_glow, mix(u_teal_glow, u_gold_done, 0.44), done_eff);
		float mask = 1.0 - rib_strap * w_conduit * 0.88;
		em_col += f_col * (0.68 * surge * mask);
		base_col = mix(base_col, f_col * 0.55, 0.55 * mask);
	} else if (em_mode >= 0.38 && em_mode < 0.64) {
		// Great North Apse & Wing Luminous Teal-and-Brass Rose-Valve Mandala
		vec2 rel = abs(wn.x) > 0.6 ? vec2(v_world_pos.z, v_world_pos.y - 20.0) : (v_world_pos.xy - vec2(0.0, 34.0));
		float r = length(rel);
		float ang = atan(rel.y, rel.x);
		float swirl = ang + (u_breath * 0.32 + sin(u_time * 0.24) * 0.12) * (1.0 - clamp(r / 15.0, 0.0, 1.0));
		float petal = 0.5 + 0.5 * cos(swirl * 12.0);
		float rings = 0.5 + 0.5 * sin(r * 1.15 - u_pulse * 6.283185);
		float rib_spoke = smoothstep(0.08, 0.22, abs(sin(ang * 6.0)));
		float rib_ring = smoothstep(0.06, 0.18, abs(fract(r * 0.22) - 0.5));
		float tracery = 0.24 + 0.76 * rib_spoke * rib_ring;
		float rad_grad = clamp(1.0 - r / 14.5, 0.0, 1.0);

		vec3 core_teal = mix(u_teal_deep, u_teal_glow, 0.35 + 0.65 * petal * (0.55 + 0.45 * rings));
		vec3 accent_wine = mix(u_wine_pulse * 0.85, u_gold_done, done_eff * 0.85);
		vec3 rose_col = mix(core_teal, accent_wine, smoothstep(0.60, 0.94, (1.0 - petal) * rings) * 0.46);
		rose_col = mix(rose_col, u_gold_done, done_eff * (0.48 + 0.26 * petal));

		float energy = (0.68 + 0.36 * rad_grad + 0.28 * u_breath + 0.24 * u_systole + done_eff * 0.35) * tracery;
		em_col += rose_col * energy;
		base_col = mix(base_col, rose_col * 0.45, 0.68);
	} else if (em_mode >= 0.64 && em_mode < 0.86) {
		// Warm Antique Brass-Amber Cathedral Pressure Lanterns & Gauges
		float hum = 0.88 + 0.12 * sin(u_time * 3.8 + seed * 29.0) + 0.15 * u_systole;
		vec3 lamp_col = mix(vec3(0.96, 0.56, 0.16), u_gold_done, done_eff * 0.60);
		em_col += lamp_col * (1.10 * hum);
		base_col = mix(base_col, lamp_col * 0.68, 0.65);
	} else if (em_mode >= 0.86) {
		// Wine-Red Braided Arterial Cable Peristaltic Pulse (rich dark claret-garnet, never pastel pink!)
		float dist_travel = length(v_world_pos - organ_pos) * 0.16;
		float wave = pow(0.5 + 0.5 * sin(dist_travel - u_pulse * 6.283185 + seed * 6.28), 4.0);
		vec3 p_col = mix(u_wine_pulse, mix(u_gold_done, u_brass_warm, 0.45), done_eff * 0.85);
		em_col += p_col * (0.14 + wave * (0.46 + 0.32 * u_systole));
	}

	// Cavern depth haze well inside camera.far = 180m
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float fog_f = smoothstep(58.0, 168.0, cam_dist);
	vec3 haze = mix(u_haze_deep, u_haze_done, done_eff);
	haze = mix(haze, u_teal_deep * 0.38, clamp(1.0 - smoothstep(-22.0, 18.0, v_world_pos.y), 0.0, 1.0) * 0.50);

	ALBEDO = mix(base_col, haze, fog_f * 0.84);
	ROUGHNESS = clamp(mix(rough, 0.92, fog_f), 0.10, 0.98);
	METALLIC = clamp(metal * (1.0 - fog_f), 0.0, 0.92);
	EMISSION = mix(em_col, haze * 0.55, fog_f * 0.82);
}
