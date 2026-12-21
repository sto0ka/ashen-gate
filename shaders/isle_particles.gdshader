shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Chapter XVIII (ch18_isle) — Camera-Wrapping Sweeping Maple/Ginkgo Leaves & Drifting Wind-Seeds.
// Streams decisively toward -Z reactive to st.gust (0..1 repeating every 12s, strongest 0.65..1.0),
// driven by monotonically integrated u_wind_dist so particles surge seamlessly in gusts without
// ever jumping backwards, and catch warm honey-apricot dawn radiance on u_done.
//
// INSTANCE_CUSTOM:
//   x, y, z = normalized seed position inside camera-wrapping box [0..1]^3
//   w       = particle species:
//             0.00..0.44  5-lobed crimson/scarlet Japanese maple leaves
//             0.44..0.72  Bilobed fan-shaped golden ginkgo leaves
//             0.72..1.00  Luminous pearl-white drifting pampas / dandelion wind-seeds

uniform float u_time = 0.0;
uniform float u_gust = 0.0;
uniform float u_wind_dist = 0.0;
uniform float u_done = 0.0;

varying float v_alpha;
varying float v_kind;
varying float v_seed;
varying float v_glint;
varying float v_surge;

void vertex() {
	vec3 seed3 = INSTANCE_CUSTOM.xyz;
	float kind = INSTANCE_CUSTOM.w;
	v_kind = kind;
	v_seed = fract(seed3.x * 23.7 + seed3.y * 41.3 + seed3.z * 17.1);

	float is_gold = step(0.44, kind) * (1.0 - step(0.72, kind));
	float is_seed = step(0.72, kind);
	float surge = smoothstep(0.62, 1.0, u_gust);
	v_surge = surge;

	// Camera-wrapping 3D particle volume; wind streams predominantly toward -Z!
	vec3 box = vec3(62.0, 24.0, 72.0);
	float speed_mul = mix(0.85, 1.34, v_seed) * mix(1.0, 1.28, is_seed);
	float travel_z = -u_wind_dist * (4.8 * speed_mul);

	float swirl_t = u_time * (1.15 + 0.75 * v_seed) + seed3.y * 23.0;
	float cross_amp = mix(1.5, 3.2, u_gust) * mix(1.0, 1.35, is_seed);
	float fall_rate = mix(0.58, 0.18, is_seed) * mix(1.0, 0.30, surge);
	float lift_gust = sin(swirl_t * 0.9 + seed3.x * 19.0) * (0.90 + 1.55 * u_gust);

	vec3 drift = vec3(
		sin(swirl_t + seed3.z * 17.0) * cross_amp + u_wind_dist * (0.24 * (v_seed - 0.5)),
		-u_time * fall_rate + lift_gust + surge * 1.5 * sin(seed3.x * 31.0 + u_time * 1.6),
		travel_z + cos(swirl_t * 0.85 + seed3.x * 13.0) * 1.4
	);
	vec3 moved = seed3 * box + drift;

	vec2 rel_xz = mod(moved.xz - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5;
	float rel_y = mod(moved.y, box.y) + 0.35;
	vec3 center = vec3(CAMERA_POSITION_WORLD.x + rel_xz.x, rel_y, CAMERA_POSITION_WORLD.z + rel_xz.y);

	float cam_dist = length(center - CAMERA_POSITION_WORLD);
	float near_fade = smoothstep(2.2, 5.6, cam_dist);
	float far_fade = 1.0 - smoothstep(24.0, 36.0, cam_dist);
	float ground_fade = smoothstep(0.35, 1.20, center.y);

	vec3 cam_r = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_u = normalize(INV_VIEW_MATRIX[1].xyz);

	float spin_rate = (1.6 + v_seed * 3.1) * (0.75 + 1.20 * u_gust);
	float rot = u_time * spin_rate + u_wind_dist * (0.55 + 0.5 * v_seed) + v_seed * 37.0;
	float c = cos(rot);
	float s = sin(rot);
	float tumble = 0.30 + 0.70 * abs(sin(u_time * (2.2 + v_seed * 2.5) + v_seed * 21.0));

	vec2 q = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
	float leaf_sz = (0.20 + 0.14 * v_seed) * mix(1.0, 0.90, is_gold);
	float seed_sz = 0.13 + 0.08 * v_seed;
	float sx = mix(leaf_sz, seed_sz * (1.0 + 0.55 * surge), is_seed);
	float sy = mix(leaf_sz * 1.15 * tumble, seed_sz * (1.0 + 0.25 * surge), is_seed);

	vec3 world_pos = center + cam_r * (q.x * sx) + cam_u * (q.y * sy);

	v_glint = 0.55 + 0.45 * sin(u_time * (3.0 + v_seed * 3.4) + v_seed * 47.0);
	float base_vis = mix(0.92, 0.90, is_gold);
	base_vis = mix(base_vis, 0.86 + 0.12 * surge, is_seed);
	v_alpha = near_fade * far_fade * ground_fade * base_vis;

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (v_alpha < 0.008) {
		discard;
	}
	float is_gold = step(0.44, v_kind) * (1.0 - step(0.72, v_kind));
	float is_seed = step(0.72, v_kind);

	vec2 d = (UV - vec2(0.5)) * 2.0;
	float shape = 0.0;
	float vein = 0.0;

	if (is_seed > 0.5) {
		// Delicate luminous silver-white pampas / dandelion wind-seed plume
		float r = length(d);
		if (r > 0.95) {
			discard;
		}
		float ang = atan(d.y, d.x);
		float plume = 0.68 + 0.32 * cos(ang * 7.0 + v_seed * 19.0);
		float core = exp(-r * r * 11.0);
		float wisp = exp(-r * r * 3.8) * plume * 0.62;
		shape = clamp(core + wisp, 0.0, 1.0);
	} else if (is_gold > 0.5) {
		// Graceful bilobed fan-shaped golden ginkgo leaf (never clips to quad edge!)
		vec2 p = d + vec2(0.0, 0.36);
		float r = length(p);
		float ang = atan(p.x, p.y); // 0 = top of fan
		float fan_ang = 0.80;
		float in_ang = 1.0 - smoothstep(fan_ang - 0.14, fan_ang + 0.04, abs(ang));
		float notch = 1.0 - 0.24 * exp(-ang * ang * 22.0);
		float wave = 1.0 + 0.05 * cos(ang * 10.0);
		float r_max = 0.86 * notch * wave;
		float outer = 1.0 - smoothstep(r_max - 0.08, r_max + 0.04, r);
		float inner = smoothstep(0.14, 0.24, r);
		float stem = (1.0 - smoothstep(0.04, 0.08, abs(p.x))) * smoothstep(-0.32, -0.24, p.y) * (1.0 - smoothstep(0.16, 0.24, p.y));
		shape = clamp(in_ang * outer * inner + stem * 0.65, 0.0, 1.0);
		if (shape < 0.10) {
			discard;
		}
		vein = 0.20 * (0.5 + 0.5 * cos(ang * 16.0));
	} else {
		// Crisp 5-lobed palmate Japanese red maple leaf (momiji)
		vec2 p = d + vec2(0.0, 0.08);
		float r = length(p);
		float ang = atan(p.x, p.y);
		float lobes = 0.42 + 0.34 * pow(max(0.0, cos(ang * 2.5)), 1.65)
			+ 0.13 * max(0.0, cos(ang * 5.0));
		float bottom_cut = smoothstep(-2.45, -1.65, -abs(ang));
		float rad_lim = mix(0.20, lobes, bottom_cut);
		shape = 1.0 - smoothstep(rad_lim - 0.08, rad_lim + 0.04, r);
		if (shape < 0.10) {
			discard;
		}
		vein = exp(-abs(sin(ang * 2.5)) * 12.0) * 0.25;
	}

	vec3 c_red = mix(vec3(0.88, 0.13, 0.06), vec3(0.98, 0.28, 0.09), v_seed * 0.65 + u_done * 0.35);
	c_red = c_red * (1.0 - vein * 0.45) + mix(vec3(0.32, 0.12, 0.04), vec3(0.50, 0.24, 0.08), u_done) * v_glint * 0.55;

	vec3 c_gold = mix(vec3(0.95, 0.68, 0.14), vec3(1.00, 0.86, 0.30), v_seed * 0.55 + u_done * 0.45);
	c_gold = c_gold * (1.0 - vein * 0.35) + vec3(0.34, 0.26, 0.10) * v_glint * 0.42;

	vec3 c_seed = mix(vec3(0.96, 0.98, 1.00), vec3(1.00, 0.88, 0.68), u_done * 0.68 + v_glint * 0.25);

	vec3 col = mix(c_red, c_gold, is_gold);
	col = mix(col, c_seed, is_seed);
	col *= mix(1.05, 1.35, is_seed) * (0.88 + 0.26 * v_glint);

	ALBEDO = col;
	ALPHA = clamp(shape * v_alpha, 0.0, 0.90);
}
