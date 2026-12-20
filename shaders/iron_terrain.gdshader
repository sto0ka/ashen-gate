shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Ashen Gate XIII: The Iron Pilgrimage — Glacial Gorge, Sastrugi Snowfields & Frozen River Shader.
// UV carries seamless periodic ground coordinates locked to each moving terrain tile.

uniform float u_time = 0.0;
uniform float u_travel = 0.0;
uniform float u_speed = 1.0;

uniform vec3 u_snow_bright : source_color = vec3(0.46, 0.58, 0.74);
uniform vec3 u_snow_shadow : source_color = vec3(0.14, 0.21, 0.36);
uniform vec3 u_basalt_dark : source_color = vec3(0.055, 0.072, 0.125);
uniform vec3 u_basalt_mid : source_color = vec3(0.13, 0.16, 0.24);
uniform vec3 u_ice_deep : source_color = vec3(0.04, 0.18, 0.30);
uniform vec3 u_ice_crack : source_color = vec3(0.44, 0.82, 0.96);
uniform vec3 u_aurora_emerald : source_color = vec3(0.06, 0.90, 0.56);
uniform vec3 u_aurora_violet : source_color = vec3(0.48, 0.18, 0.90);
uniform vec3 u_haze_horizon : source_color = vec3(0.055, 0.078, 0.155);

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying vec2 v_ground_uv;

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
	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_ground_uv = UV;
}

void fragment() {
	vec3 wn = normalize(v_world_nrm);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - max(dot(wn, view_dir), 0.0), 3.0);

	// Periodic ground coordinates (x, z in meters wrapped over 320m period)
	vec2 g = v_ground_uv;
	float n_macro = noise2d(g * 0.055);
	float n_mid = noise2d(g * 0.22 + vec2(n_macro * 1.4, -n_macro * 1.1));
	float n_fine = noise2d(g * 0.95);

	// Wind-carved sastrugi snow ripples (angled across the canyon wind)
	float sastrugi_p = g.x * 0.62 + g.y * 0.24 + n_macro * 4.5 + sin(g.y * 0.09817477) * 2.0;
	float sastrugi = sin(sastrugi_p * 1.65 + n_mid * 1.8) * 0.5 + 0.5;
	vec3 snow_col = mix(u_snow_shadow, u_snow_bright, 0.42 + sastrugi * 0.46 + n_fine * 0.12);

	// Delicate micro-crystal snow glitter (view-dependent twinkle as the train rushes past)
	vec2 glint_cell = floor(g * 6.4);
	float glint_h = hash21(glint_cell);
	float view_spark = sin(dot(view_dir.xz, vec2(19.0, 27.0)) + glint_h * 43.0 + u_time * 1.8);
	float snow_sparkle = step(0.955, glint_h) * smoothstep(0.74, 0.99, view_spark);

	// Stratified canyon basalt rock on steep slopes
	float strata = sin(v_world_pos.y * 1.35 + n_mid * 3.2) * 0.5 + 0.5;
	vec3 cliff_col = mix(u_basalt_dark, u_basalt_mid, strata * 0.65 + n_fine * 0.35);
	float snow_mask = smoothstep(0.42, 0.78, wn.y + (n_mid - 0.5) * 0.28);

	// Frozen turquoise-indigo glacial river in the deep viaduct chasm (y < -22.5)
	float river_mask = 1.0 - smoothstep(-25.5, -21.0, v_world_pos.y);
	float crack_a = abs(noise2d(g * 0.35 + vec2(3.1, 7.7)) - 0.5);
	float crack_b = abs(noise2d(g * 0.72 + vec2(-5.4, 2.2)) - 0.5);
	float ice_cracks = (1.0 - smoothstep(0.0, 0.045, crack_a)) + (1.0 - smoothstep(0.0, 0.032, crack_b)) * 0.65;
	vec3 river_col = mix(u_ice_deep, u_ice_crack, clamp(ice_cracks * 0.78 + fresnel * 0.42, 0.0, 1.0));

	vec3 terrain_col = mix(cliff_col, snow_col, snow_mask);
	terrain_col = mix(terrain_col, river_col, river_mask);

	// Subtle aurora reflection on snowfields & frozen gorge river
	float aurora_wave = 0.5 + 0.5 * sin(u_time * 0.52 + v_world_pos.x * 0.02 + v_world_pos.z * 0.015);
	vec3 aurora_tint = mix(u_aurora_emerald, u_aurora_violet, aurora_wave * 0.5);
	vec3 em_col = aurora_tint * (snow_mask * 0.10 + river_mask * (0.16 + fresnel * 0.32));
	em_col += vec3(0.75, 0.94, 1.0) * snow_sparkle * snow_mask * (1.0 - river_mask) * 0.85;

	float rough = mix(mix(0.88, 0.48, snow_mask), 0.12, river_mask);
	float metal = river_mask * 0.18;

	// Smooth twilight horizon haze well inside camera.far = 180m
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float fog_f = smoothstep(76.0, 172.0, cam_dist);

	ALBEDO = mix(terrain_col, u_haze_horizon, fog_f * 0.88);
	ROUGHNESS = clamp(mix(rough, 0.94, fog_f), 0.08, 0.98);
	METALLIC = clamp(metal * (1.0 - fog_f), 0.0, 0.5);
	EMISSION = mix(em_col, u_haze_horizon * 0.62, fog_f * 0.85);
}
