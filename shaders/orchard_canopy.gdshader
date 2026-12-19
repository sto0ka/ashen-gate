shader_type spatial;
render_mode cull_disabled;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind_time = 0.0;
uniform float wind_strength = 1.0;
uniform float warning_energy = 0.0;
uniform float chorus_energy = 0.0;
uniform vec3 twilight_tint : source_color = vec3(0.24, 0.58, 0.56);
uniform vec3 chorus_glow : source_color = vec3(1.0, 0.72, 0.34);

varying float v_ao;
varying float v_fruit_glow;
varying float v_height;
varying float v_phase;

void vertex() {
	float inst_phase = INSTANCE_CUSTOM.x;
	v_fruit_glow = INSTANCE_CUSTOM.y;
	v_height = INSTANCE_CUSTOM.z;
	float gust_scale = INSTANCE_CUSTOM.w;
	v_phase = inst_phase;

	float tip_flex = UV2.x;
	v_ao = UV2.y;

	vec3 inst_world = MODEL_MATRIX[3].xyz;
	float t = wind_time + TIME * 0.25;

	// Traveling orchard breeze across the canopy + rapid local leaf flutter.
	float wave_a = sin(t * 1.15 + inst_world.x * 0.14 + inst_world.z * 0.11 + inst_phase);
	float wave_b = cos(t * 1.85 - inst_world.x * 0.09 + inst_world.z * 0.17 + inst_phase * 1.7);
	float flutter = sin(t * 4.4 + inst_phase * 3.1 + VERTEX.x * 5.2 + VERTEX.z * 4.7);

	float amp = (0.095 + 0.055 * warning_energy + 0.045 * chorus_energy) * wind_strength * gust_scale;
	vec3 world_disp = vec3(
		(wave_a * 0.78 + flutter * 0.24) * amp,
		(wave_b * 0.36 + flutter * 0.18) * amp * 0.65,
		(wave_b * 0.72 - flutter * 0.22) * amp
	) * tip_flex;

	// Project world wind into instance local axes so scale/rotation stay crisp.
	vec3 ax = MODEL_MATRIX[0].xyz;
	vec3 ay = MODEL_MATRIX[1].xyz;
	vec3 az = MODEL_MATRIX[2].xyz;
	vec3 local_disp = vec3(
		dot(world_disp, ax) / max(dot(ax, ax), 0.0001),
		dot(world_disp, ay) / max(dot(ay, ay), 0.0001),
		dot(world_disp, az) / max(dot(az, az), 0.0001)
	);
	VERTEX += local_disp;
}

void fragment() {
	vec4 tex = texture(leaf_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;

	float ao = mix(0.60, 1.12, v_ao);
	vec3 base_leaf = COLOR.rgb * tex.rgb * ao;

	// Subtle cool blue-green twilight catching outer canopy edges.
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.4);
	float crown_catch = smoothstep(0.25, 0.95, v_height);
	vec3 twilight_rim = twilight_tint * fresnel * (0.28 + 0.30 * crown_catch);

	// Warm under-canopy bounce when hanging voice fruits brighten in warning/chorus.
	float shimmer = 0.85 + 0.15 * sin(TIME * 3.2 + v_phase * 2.3);
	float under_mask = mix(1.0, 0.35, crown_catch);
	float glow_amount = v_fruit_glow * under_mask * (0.14 + 0.32 * warning_energy + 0.82 * chorus_energy) * shimmer;
	vec3 warm_tint = mix(vec3(1.0, 0.56, 0.22), chorus_glow, chorus_energy);

	ALBEDO = base_leaf + twilight_rim * 0.38;
	ROUGHNESS = mix(0.72, 0.52, crown_catch);
	SPECULAR = 0.34;
	BACKLIGHT = base_leaf * vec3(0.46, 0.23, 0.09) * (0.65 + 0.45 * chorus_energy + 0.20 * warning_energy);
	EMISSION = warm_tint * base_leaf * glow_amount + twilight_rim * 0.16;
}
