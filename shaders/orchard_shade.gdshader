shader_type spatial;
render_mode cull_disabled, unshaded;
// The canopy's shadow. It sways with orchard_canopy.gdshader, but its leaves are
// cut from solid shapes: testing every shadow pixel against a picture is slow.

uniform float wind_time = 0.0;
uniform float wind_strength = 1.0;
uniform float warning_energy = 0.0;
uniform float chorus_energy = 0.0;

void vertex() {
	float inst_phase = INSTANCE_CUSTOM.x;
	float gust_scale = INSTANCE_CUSTOM.w;

	float tip_flex = UV2.x;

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
