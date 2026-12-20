shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Chapter XV (ch15_watch) — Pale Airborne Ash, Tumbling Charred Paper Flakes & Warm Gas Embers.
// INSTANCE_CUSTOM:
//   x, y, z = normalized seed position inside camera-wrapping box [0..1]^3
//   w       = particle class:
//             0.00..0.52  Pale drifting chimney ash specks
//             0.52..0.82  Larger tumbling pale paper-ash / curfew-flyer flakes
//             0.82..1.00  Warm amber furnace embers & golden mist motes

uniform float u_time = 0.0;
uniform float u_curfew = 0.0;
uniform float u_verdict = 0.0;

varying float v_alpha;
varying float v_kind;
varying float v_seed;
varying float v_glint;

void vertex() {
	vec3 seed3 = INSTANCE_CUSTOM.xyz;
	float kind = INSTANCE_CUSTOM.w;
	v_kind = kind;
	v_seed = fract(seed3.x * 17.3 + seed3.y * 31.7 + seed3.z * 11.9);

	float is_flake = step(0.52, kind) * (1.0 - step(0.82, kind));
	float is_ember = step(0.82, kind);

	// Gentle eastward blue-hour wind drift + buoyant eddies
	vec3 box = vec3(68.0, 36.0, 68.0);
	float fall_spd = mix(0.55, 0.34, is_flake);
	fall_spd = mix(fall_spd, -0.42, is_ember); // embers float gently upward
	float wind_x = (1.35 + 0.75 * v_seed) * (1.0 + u_curfew * 0.35);
	float wind_z = 0.48 + 0.32 * sin(v_seed * 19.0);

	vec3 drift = vec3(
		u_time * wind_x + sin(u_time * 0.75 + seed3.y * 21.0) * 1.9,
		-u_time * fall_spd + cos(u_time * 0.62 + seed3.x * 15.0) * 0.9,
		u_time * wind_z + cos(u_time * 0.68 + seed3.z * 19.0) * 1.5
	);
	vec3 moved = seed3 * box + drift;

	vec2 rel_xz = mod(moved.xz - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5;
	float rel_y = mod(moved.y, box.y) + 0.45;
	vec3 center = vec3(CAMERA_POSITION_WORLD.x + rel_xz.x, rel_y, CAMERA_POSITION_WORLD.z + rel_xz.y);

	float cam_dist = length(center - CAMERA_POSITION_WORLD);
	float near_fade = smoothstep(2.8, 6.2, cam_dist);
	float far_fade = 1.0 - smoothstep(24.0, 34.0, cam_dist);
	float ground_fade = smoothstep(0.45, 1.50, center.y);

	// 3D tumbling orientation for paper-ash flakes; camera-facing for fine ash & embers
	vec3 cam_r = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_u = normalize(INV_VIEW_MATRIX[1].xyz);
	float rot = u_time * (1.2 + v_seed * 2.4) + v_seed * 27.0;
	float c = cos(rot);
	float s = sin(rot);
	float tumble = mix(1.0, 0.32 + 0.68 * abs(sin(u_time * (1.8 + v_seed * 1.9) + v_seed * 13.0)), is_flake);

	vec2 q = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
	float sx = mix(0.075, 0.185, is_flake) * (0.82 + 0.55 * v_seed);
	float sy = mix(sx, sx * 1.55 * tumble, is_flake);
	sx = mix(sx, 0.105, is_ember);
	sy = mix(sy, 0.105, is_ember);

	vec3 world_pos = center + cam_r * (q.x * sx) + cam_u * (q.y * sy);

	// Flakes glint softly when tumbling into blue-hour sky or searchlight rays
	v_glint = 0.65 + 0.35 * sin(u_time * (2.5 + v_seed * 3.0) + v_seed * 41.0);
	float base_vis = mix(0.68, 0.84, is_flake);
	base_vis = mix(base_vis, 0.92, is_ember);
	v_alpha = near_fade * far_fade * ground_fade * base_vis;

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (v_alpha < 0.008) {
		discard;
	}
	float is_flake = step(0.52, v_kind) * (1.0 - step(0.82, v_kind));
	float is_ember = step(0.82, v_kind);

	vec2 d = UV - vec2(0.5);
	float shape = 0.0;
	if (is_flake > 0.5) {
		// Irregular fluttering pale paper/ash scrap silhouette
		float edge_x = 1.0 - smoothstep(0.28, 0.48, abs(d.x));
		float edge_y = 1.0 - smoothstep(0.24, 0.46, abs(d.y + sin(UV.x * 9.0 + v_seed * 11.0) * 0.07));
		shape = edge_x * edge_y;
	} else {
		float r = length(d) * 2.0;
		if (r > 1.0) {
			discard;
		}
		shape = exp(-r * r * mix(3.6, 4.4, is_ember));
	}

	vec3 c_ash = mix(vec3(0.72, 0.79, 0.88), vec3(0.92, 0.90, 0.84), v_glint * 0.55);
	vec3 c_flake = mix(vec3(0.80, 0.84, 0.88), vec3(0.96, 0.91, 0.80), 0.35 + u_verdict * 0.45);
	vec3 c_ember = mix(vec3(1.00, 0.62, 0.24), vec3(1.00, 0.86, 0.52), v_glint * 0.6 + u_verdict * 0.3);

	vec3 col = mix(c_ash, c_flake, is_flake);
	col = mix(col, c_ember, is_ember);
	col *= mix(1.0, 1.45, is_ember) * (0.85 + 0.32 * v_glint);

	ALBEDO = col;
	ALPHA = clamp(shape * v_alpha, 0.0, 0.78);
}
