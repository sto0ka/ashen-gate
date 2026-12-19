shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Ashen Gate XI: Enormous Seamlessly Articulated Abyssal Whale-Like Leviathan Shader.
// Supports continuous GPU spine-skinning along a 12-point 3D spline (u_use_spine = true)
// so the entire 35-meter sculpted body curves & undulates like living muscle with ZERO
// segment seams, while child appendages (jaw, scalloped pectoral wings, crescent tail fluke)
// share the exact same abyssal hide, barnacles, caustics & rim lighting (u_use_spine = false).
//
// Vertex COLOR encoding:
//   COLOR.r = dorsal-to-ventral mask (0.0 = dark dorsal back, 1.0 = pleated pale underside)
//   COLOR.g = bioluminescent / eye mask (0.0 = skin, 0.45 = lateral constellation zone, 1.0 = recessed eye)
//   COLOR.b = barnacle / weathered keel ridge mask (0.0 = smooth hide, 1.0 = pale encrusted ridge)
//   COLOR.a = trailing-edge fin flex / translucency weight [0..1]

uniform float u_time = 0.0;
uniform float u_done = 0.0;
uniform float u_swim_phase = 0.0;
uniform bool u_use_spine = true;

// 12 spine control points along the whale's exact 3D arc-length trajectory:
//   u_spine_pos[0] = snout (+Z), u_spine_pos[11] = caudal peduncle (-Z).
//   u_spine_up[i].xyz = rolled dorsal up vector at station i.
uniform vec4 u_spine_pos[12];
uniform vec4 u_spine_up[12];
uniform float u_body_z_front = 6.2;
uniform float u_body_z_back = -24.8;

uniform vec3 u_hide_dorsal : source_color = vec3(0.024, 0.056, 0.082);
uniform vec3 u_hide_ventral : source_color = vec3(0.105, 0.175, 0.198);
uniform vec3 u_barnacle_col : source_color = vec3(0.26, 0.33, 0.31);
uniform vec3 u_rim_teal : source_color = vec3(0.24, 0.76, 0.82);
uniform vec3 u_bio_col : source_color = vec3(0.28, 0.90, 0.88);
uniform vec3 u_done_gold : source_color = vec3(1.00, 0.80, 0.40);

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying vec3 v_local_pos;
varying vec4 v_vcol;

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

float caustic_dapple(vec2 p, float t) {
	vec2 q1 = p * 0.24 + vec2(t * 0.22, -t * 0.16);
	vec2 q2 = p * 0.36 + vec2(-t * 0.18, t * 0.25);
	float w1 = sin(q1.x * 2.3 + sin(q1.y * 2.0 + t * 0.65));
	float w2 = sin(q2.y * 2.5 + cos(q2.x * 2.2 - t * 0.55));
	float ridge = 1.0 - abs(w1 + w2 * 0.85) * 0.46;
	return pow(clamp(ridge, 0.0, 1.0), 3.6);
}

void sample_spine(float u_norm, out vec3 out_pos, out vec3 out_fwd, out vec3 out_up) {
	float s = clamp(u_norm, 0.0, 1.0) * 11.0;
	int i0 = clamp(int(floor(s)), 0, 10);
	int i1 = i0 + 1;
	float f = fract(s);
	// Smoothstep blending within segment for silky curvature.
	out_pos = mix(u_spine_pos[i0].xyz, u_spine_pos[i1].xyz, f);
	out_up = normalize(mix(u_spine_up[i0].xyz, u_spine_up[i1].xyz, f));

	// Central-difference tangent across neighboring spine stations.
	int im = max(i0 - 1, 0);
	int ip = min(i1 + 1, 11);
	vec3 tan0 = u_spine_pos[im].xyz - u_spine_pos[i1].xyz;
	vec3 tan1 = u_spine_pos[i0].xyz - u_spine_pos[ip].xyz;
	vec3 fwd_raw = mix(tan0, tan1, f);
	out_fwd = length(fwd_raw) > 0.0001 ? normalize(fwd_raw) : vec3(0.0, 0.0, 1.0);
}

void vertex() {
	v_local_pos = VERTEX;
	v_vcol = COLOR;

	// Subtle organic trailing-edge fin flutter.
	float flex = clamp(COLOR.a, 0.0, 1.0);
	vec3 lp = VERTEX;
	if (flex > 0.02) {
		float wave = sin(u_swim_phase * 2.0 + lp.z * 0.65 + abs(lp.x) * 0.50) * 0.20 * flex;
		lp.y += wave;
	}

	if (u_use_spine) {
		// Map local Z from [u_body_z_front (0.0) .. u_body_z_back (1.0)] onto the 12-station 3D spine!
		float u_norm = clamp((u_body_z_front - lp.z) / max(u_body_z_front - u_body_z_back, 0.001), 0.0, 1.0);
		vec3 sp_pos;
		vec3 sp_fwd;
		vec3 sp_up;
		sample_spine(u_norm, sp_pos, sp_fwd, sp_up);

		vec3 sp_right = normalize(cross(sp_up, sp_fwd));
		vec3 ortho_up = normalize(cross(sp_fwd, sp_right));

		vec3 world_pos = sp_pos + sp_right * lp.x + ortho_up * lp.y;
		vec3 world_nrm = normalize(sp_right * NORMAL.x + ortho_up * NORMAL.y + sp_fwd * NORMAL.z);

		VERTEX = (inverse(MODEL_MATRIX) * vec4(world_pos, 1.0)).xyz;
		NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(world_nrm, 0.0)).xyz);
		v_world_pos = world_pos;
		v_world_nrm = world_nrm;
	} else {
		VERTEX = lp;
		vec4 wp = MODEL_MATRIX * vec4(lp, 1.0);
		v_world_pos = wp.xyz;
		v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	}
}

void fragment() {
	vec3 wn = normalize(v_world_nrm);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = clamp(abs(dot(wn, view_dir)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.3);

	vec2 skin_uv = vec2(v_local_pos.z * 0.55 + v_local_pos.x * 0.32, v_local_pos.y * 0.55);
	float n_macro = noise2d(skin_uv * 1.15 + vec2(3.1, 1.7));
	float n_fine = noise2d(skin_uv * 5.4 + vec2(7.4, 2.9));

	// Ventral baleen throat pleats (fine longitudinal ridges along underside).
	float ventral_w = clamp(v_vcol.r, 0.0, 1.0);
	float pleat = 0.5 + 0.5 * sin(v_local_pos.x * 13.0 + v_local_pos.y * 5.0);
	float pleat_shade = mix(1.0, 0.70 + 0.30 * pleat, ventral_w * 0.85);

	// Barnacle & ancient scar crusting along brow, dorsal keel, and flipper knuckles.
	float barnacle_zone = clamp(v_vcol.b, 0.0, 1.0);
	float barnacle_spots = smoothstep(0.46, 0.84, n_fine * 0.65 + n_macro * 0.35) * barnacle_zone;
	float scar = smoothstep(0.84, 0.94, noise2d(vec2(skin_uv.x * 0.85, skin_uv.y * 6.2))) * 0.32;

	vec3 hide = mix(u_hide_dorsal, u_hide_ventral, ventral_w * (0.72 + 0.28 * n_macro));
	hide *= pleat_shade;
	hide = mix(hide, u_barnacle_col, clamp(barnacle_spots * 0.72 + scar, 0.0, 0.82));

	// Flowing sunlit underwater caustics rippling seamlessly across the Leviathan's back!
	float caust = caustic_dapple(v_world_pos.xz, u_time);
	float dorsal_up = clamp(wn.y * 0.85 + 0.22, 0.0, 1.0);
	vec3 caustic_col = mix(u_rim_teal, u_done_gold, u_done * 0.40);
	vec3 dorsal_caustics = caustic_col * caust * dorsal_up * (0.42 + u_done * 0.36);

	// Pelagic turquoise rim back-scatter so the colossal silhouette gleams through teal fog.
	float fin_thin = clamp(v_vcol.a, 0.0, 1.0);
	vec3 rim_tint = mix(u_rim_teal, mix(u_rim_teal, u_done_gold, 0.42), u_done);
	vec3 rim_glow = rim_tint * (fresnel * 0.52 + fin_thin * (0.14 + 0.28 * fresnel));

	// Subtle bioluminescent lateral constellation pores & haunting recessed amber eye.
	float bio_mask = clamp(v_vcol.g, 0.0, 1.0);
	float spot_grid = noise2d(vec2(v_local_pos.z * 2.2, v_local_pos.y * 2.6 + 1.3));
	float constellation = smoothstep(0.70, 0.90, spot_grid) * smoothstep(0.18, 0.55, bio_mask) * (1.0 - smoothstep(0.72, 0.86, bio_mask));
	float eye_core = smoothstep(0.80, 0.96, bio_mask);
	float breathe = 0.74 + 0.26 * sin(u_time * 1.35 - v_local_pos.z * 0.32);

	vec3 bio_tint = mix(u_bio_col, u_done_gold, u_done * 0.65);
	vec3 eye_tint = mix(vec3(0.95, 0.72, 0.32), u_done_gold, 0.5);
	vec3 bio_em = bio_tint * constellation * (0.95 + u_done * 1.45) * breathe
		+ eye_tint * eye_core * (1.85 + u_done * 1.10);

	ALBEDO = hide;
	METALLIC = 0.08;
	ROUGHNESS = mix(0.44, 0.76, barnacle_spots);
	SPECULAR = 0.55;
	EMISSION = dorsal_caustics + rim_glow + bio_em;
}
