shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Ashen Gate XI: Batched GPU-Driven Swimming Fish Shoals.
// Instance MODEL_MATRIX encodes the shoal orbit ellipse:
//   origin  = orbit center C
//   basis.x = major-axis half-vector A (orthogonal, length >= 2.0)
//   basis.y = vertical bob axis U (unit up)
//   basis.z = minor-axis half-vector B (orthogonal, length >= 2.0)
// INSTANCE_CUSTOM:
//   x = orbit phase [0..TAU]
//   y = angular speed (rad/sec, signed for CW/CCW)
//   z = fish body scale [0.45..1.45]
//   w = iridescent tint & wiggle seed [0..1]

uniform float u_time = 0.0;
uniform float u_done = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying float v_seed;
varying float v_local_z;
varying float v_local_y;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float spd = INSTANCE_CUSTOM.y;
	float fscale = INSTANCE_CUSTOM.z;
	float seed = INSTANCE_CUSTOM.w;
	v_seed = seed;
	v_local_z = VERTEX.z;
	v_local_y = VERTEX.y;

	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 axis_a = MODEL_MATRIX[0].xyz;
	vec3 axis_u = normalize(MODEL_MATRIX[1].xyz);
	vec3 axis_b = MODEL_MATRIX[2].xyz;

	float rate = spd * mix(1.0, 1.25, u_done);
	float ang = phase + u_time * rate;
	float sgn = spd >= 0.0 ? 1.0 : -1.0;

	// Smooth elliptical schooling orbit with individual vertical weave.
	float bob = sin(ang * 2.0 + seed * 19.0) * 0.72 + cos(u_time * 1.1 + seed * 11.0) * 0.24;
	vec3 fish_pos = center + axis_a * cos(ang) + axis_b * sin(ang) + axis_u * bob;

	// Analytical velocity tangent along the orbit.
	vec3 vel = (-axis_a * sin(ang) + axis_b * cos(ang) + axis_u * (cos(ang * 2.0 + seed * 19.0) * 1.44)) * sgn;
	vec3 fwd = length(vel) > 0.001 ? normalize(vel) : vec3(0.0, 0.0, 1.0);
	vec3 raw_r = cross(fwd, vec3(0.0, 1.0, 0.0));
	vec3 right = length(raw_r) > 0.001 ? normalize(raw_r) : vec3(1.0, 0.0, 0.0);
	vec3 up = normalize(cross(right, fwd));

	// High-frequency sinusoidal tail propulsion wiggle (local mesh nose at +Z, tail at -Z).
	float tail_w = clamp(0.52 - VERTEX.z, 0.0, 1.0);
	float swim_freq = 8.5 + abs(spd) * 5.0 + seed * 3.0;
	float wiggle = sin(u_time * swim_freq + seed * 37.0 - VERTEX.z * 5.2) * 0.16 * tail_w * tail_w;

	vec3 lp = vec3(VERTEX.x + wiggle, VERTEX.y, VERTEX.z) * fscale;
	vec3 world_pos = fish_pos + right * lp.x + up * lp.y + fwd * lp.z;
	vec3 world_nrm = normalize(right * NORMAL.x + up * NORMAL.y + fwd * NORMAL.z);

	mat4 inv_m = inverse(MODEL_MATRIX);
	VERTEX = (inv_m * vec4(world_pos, 1.0)).xyz;
	NORMAL = normalize((inv_m * vec4(world_nrm, 0.0)).xyz);

	v_world_pos = world_pos;
	v_world_nrm = world_nrm;
}

void fragment() {
	vec3 wn = normalize(v_world_nrm);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = clamp(abs(dot(wn, view_dir)), 0.0, 1.0);
	float flash = pow(ndv, 3.0);
	float rim = pow(1.0 - ndv, 2.0);

	// Silvery-teal pelagics with subtle warm golden-amber dorsal/tail glints.
	float belly = smoothstep(-0.18, 0.16, -v_local_y);
	vec3 dorsal_c = mix(vec3(0.08, 0.24, 0.30), vec3(0.18, 0.42, 0.48), v_seed);
	vec3 silver_c = mix(vec3(0.55, 0.86, 0.90), vec3(0.95, 0.86, 0.56), step(0.68, v_seed) * 0.65 + u_done * 0.45);
	vec3 base_col = mix(dorsal_c, silver_c, belly * 0.72 + flash * 0.45);

	// Sparkling caustic scale glint as fish turn through the shafts.
	float glint = pow(max(0.0, sin(u_time * 3.2 + v_seed * 29.0 + v_world_pos.x * 0.35)), 6.0);
	vec3 bio_stripe = mix(vec3(0.32, 0.94, 0.96), vec3(1.00, 0.84, 0.44), step(0.58, v_seed) * 0.5 + u_done * 0.55);
	float stripe_mask = smoothstep(0.08, 0.0, abs(v_local_y - 0.02)) * smoothstep(-0.38, 0.25, v_local_z);

	ALBEDO = base_col * COLOR.rgb;
	METALLIC = 0.62;
	ROUGHNESS = 0.24;
	SPECULAR = 0.85;
	EMISSION = silver_c * (0.26 + flash * 0.55 + glint * 1.15)
		+ bio_stripe * (stripe_mask * (0.95 + u_done * 1.1) + rim * 0.42);
}
