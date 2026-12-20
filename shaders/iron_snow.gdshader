shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Ashen Gate XIII: The Iron Pilgrimage — Kinetic Blizzard Snow Streaks, Spindrift & Rail Sparks.
// Driven by integrated u_travel (monotonic distance along +Z) and u_speed (0..1 deceleration):
//   - At u_speed = 1.0: driving snow streaks lash horizontally past the cathedral train windows
//     and molten sparks spray backward from the steel rails beneath the bogies.
//   - At u_speed = 0.0: streaks settle into gently falling snowflakes and rail sparks fade out.
// Strictly excluded from the train clearance envelope (|x| <= 6.75, y > -1.0, z in [-66, 36]).
//
// INSTANCE_CUSTOM:
//   x, y, z = normalized seed [0..1]^3
//   w       = particle kind (< 0.72 snow streak, 0.72..0.86 low spindrift wisp, > 0.86 rail spark)

uniform float u_time = 0.0;
uniform float u_travel = 0.0;
uniform float u_speed = 1.0;

varying float v_alpha;
varying float v_kind;
varying float v_seed;
varying float v_streak;

// Smooth signed-distance mask: 0.0 inside train envelope (|x|<=6.75, y>-1.0, z in [-66, 36]), 1.0 outside.
float outside_train(vec3 p) {
	float dx = abs(p.x) - 6.75;
	float dy = -1.0 - p.y; // > 0 when y < -1.0 (safely below train floor/undercarriage)
	float dz = max(-66.0 - p.z, p.z - 36.0);
	float d_out = max(max(dx, dy), dz);
	return smoothstep(0.0, 1.35, d_out);
}

void vertex() {
	vec3 seed3 = INSTANCE_CUSTOM.xyz;
	float kind = INSTANCE_CUSTOM.w;
	v_kind = kind;
	v_seed = fract(seed3.x * 17.3 + seed3.y * 31.7 + seed3.z * 11.1);

	float is_spindrift = step(0.72, kind) * (1.0 - step(0.86, kind));
	float is_spark = step(0.86, kind);
	float is_snow = 1.0 - step(0.72, kind);

	vec3 center;
	vec3 vel;
	float base_w;
	float base_l;
	float vis;

	if (is_spark > 0.5) {
		// Incandescent wheel-rail sparks strictly under the train rails (y = -1.14..-1.75)
		float rail_pick = floor(seed3.x * 4.0);
		float rail_x = (rail_pick < 1.0) ? -4.85 : ((rail_pick < 2.0) ? -2.65 : ((rail_pick < 3.0) ? 2.65 : 4.85));
		float z_span = 104.0;
		float z_raw = seed3.z * z_span + u_travel * (1.15 + v_seed * 0.45) + u_time * 2.5;
		float z_pos = -66.0 + mod(z_raw, z_span);
		float life = fract(seed3.y + u_time * (1.6 + u_speed * 2.4) + v_seed * 3.7);
		float spray_x = sign(rail_x) * (0.08 + life * 0.85 * (0.4 + 0.6 * v_seed));
		float drop_y = -1.16 - life * 0.52 - sin(life * 3.14159) * 0.08;
		center = vec3(rail_x + spray_x, drop_y, z_pos);
		vel = vec3(spray_x * 2.5, -1.8, 36.0 * u_speed + 2.0);
		base_w = mix(0.035, 0.065, v_seed);
		base_l = base_w * (2.2 + u_speed * 13.5);
		float life_fade = sin(life * 3.14159);
		vis = clamp(u_speed * u_speed * 1.45, 0.0, 1.0) * life_fade * 0.92;
		v_streak = 0.55 + u_speed * 0.45;
	} else {
		// Camera-wrapping blizzard snow & viaduct spindrift
		vec3 box = is_spindrift > 0.5 ? vec3(64.0, 11.0, 96.0) : vec3(74.0, 34.0, 96.0);
		float cross_wind = sin(u_time * 0.55 + seed3.y * 13.0) * 1.6 + 2.4;
		float fall_spd = is_spindrift > 0.5 ? 0.55 : (2.6 + v_seed * 1.6);
		float z_drift = u_travel * (is_spindrift > 0.5 ? 1.05 : (0.95 + v_seed * 0.25)) + u_time * (2.4 + v_seed * 1.8);

		vec3 moved = vec3(
			seed3.x * box.x + u_time * cross_wind + sin(u_time * 1.2 + seed3.z * 21.0) * 1.2,
			seed3.y * box.y - u_time * fall_spd,
			seed3.z * box.z + z_drift
		);

		vec2 rel_xz = mod(moved.xz - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5;
		float rel_y = is_spindrift > 0.5
			? (-4.5 + mod(moved.y, box.y))
			: (-7.0 + mod(moved.y, box.y));
		center = vec3(CAMERA_POSITION_WORLD.x + rel_xz.x, rel_y, CAMERA_POSITION_WORLD.z + rel_xz.y);

		vel = vec3(cross_wind, -fall_spd, 34.0 * u_speed + 2.5);
		if (is_spindrift > 0.5) {
			base_w = mix(0.65, 1.35, v_seed);
			base_l = base_w * (1.25 + u_speed * 2.8);
			vis = 0.16 * (0.45 + 0.55 * u_speed);
			v_streak = u_speed * 0.45;
		} else {
			base_w = mix(0.055, 0.105, v_seed);
			base_l = base_w * (1.15 + u_speed * 9.5);
			vis = mix(0.36, 0.54, v_seed);
			v_streak = u_speed;
		}
		vis *= outside_train(center);
	}

	float cam_dist = length(center - CAMERA_POSITION_WORLD);
	float near_fade = smoothstep(2.2, 5.2, cam_dist);
	float far_fade = 1.0 - smoothstep(32.0, 47.0, cam_dist);

	// Velocity-aligned billboard with safe fallback when looking down the velocity axis
	vec3 cam_r = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_u = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - center);
	vec3 proj_vel = vel - to_cam * dot(vel, to_cam);
	float proj_len = length(proj_vel);

	vec3 axis_l;
	vec3 axis_w;
	float stretch_eff;
	if (proj_len > 0.15) {
		axis_l = proj_vel / proj_len;
		axis_w = normalize(cross(to_cam, axis_l));
		float align = clamp(proj_len / max(length(vel), 0.001), 0.0, 1.0);
		stretch_eff = mix(base_w, base_l, align);
	} else {
		axis_l = cam_u;
		axis_w = cam_r;
		stretch_eff = base_w;
	}

	vec3 world_pos = center + axis_w * (VERTEX.x * base_w) + axis_l * (VERTEX.y * stretch_eff);
	float twinkle = 0.72 + 0.28 * sin(u_time * (2.4 + v_seed * 3.8) + v_seed * 29.0);
	v_alpha = vis * near_fade * far_fade * twinkle * (is_snow + is_spindrift + is_spark);

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (v_alpha < 0.004) {
		discard;
	}
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r2 = dot(d, d);
	if (r2 > 1.0) {
		discard;
	}

	float is_spindrift = step(0.72, v_kind) * (1.0 - step(0.86, v_kind));
	float is_spark = step(0.86, v_kind);

	float core = exp(-r2 * mix(4.2, 2.4, is_spindrift));
	vec3 c_snow = mix(vec3(0.76, 0.88, 1.00), vec3(0.54, 0.90, 0.94), v_seed * 0.35);
	vec3 c_drift = vec3(0.60, 0.74, 0.92);
	vec3 c_spark = mix(vec3(1.00, 0.42, 0.08), vec3(1.00, 0.88, 0.48), core);

	vec3 col = mix(c_snow, c_drift, is_spindrift);
	col = mix(col, c_spark, is_spark);

	ALBEDO = col * (1.15 + is_spark * 1.45);
	ALPHA = clamp(core * v_alpha, 0.0, 0.75);
}
