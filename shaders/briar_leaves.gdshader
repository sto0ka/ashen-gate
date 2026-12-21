shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Chapter XVII (ch17_briars) — Camera-Wrapping Windblown Briar Leaves, Thorn-Petals & Copper Embers.
// INSTANCE_CUSTOM:
//   x, y, z = normalized seed position inside camera-wrapping box [0..1]^3
//   w       = particle class:
//             0.00..0.58  Tumbling autumn/copper-russet windblown briar leaves
//             0.58..0.82  Dark storm-whipped thorn-petals & withered ash leaves
//             0.82..1.00  Buoyant copper-gold storm embers & sunlit dusk motes

uniform float u_time = 0.0;
uniform float u_done = 0.0;

varying float v_alpha;
varying float v_kind;
varying float v_seed;
varying float v_glint;

void vertex() {
	vec3 seed3 = INSTANCE_CUSTOM.xyz;
	float kind = INSTANCE_CUSTOM.w;
	v_kind = kind;
	v_seed = fract(seed3.x * 19.7 + seed3.y * 37.3 + seed3.z * 13.1);

	float is_petal = step(0.58, kind) * (1.0 - step(0.82, kind));
	float is_ember = step(0.82, kind);
	float is_leaf = 1.0 - step(0.58, kind);

	// Sweeping highland wind gusts carrying leaves diagonally across the kingdom
	vec3 box = vec3(74.0, 34.0, 74.0);
	float gale = mix(1.0, 0.52, u_done);
	float wind_x = (3.4 + 2.2 * v_seed) * gale;
	float wind_z = (1.65 + 1.15 * sin(v_seed * 23.0)) * gale;
	float fall_spd = mix(0.82, 0.56, is_petal) * (0.65 + 0.35 * gale);
	fall_spd = mix(fall_spd, -0.58, is_ember); // warm embers & sunlit motes drift upward

	float swirl_t = u_time * (0.9 + 0.6 * v_seed) + seed3.y * 21.0;
	vec3 drift = vec3(
		u_time * wind_x + sin(swirl_t) * 2.6 * gale,
		-u_time * fall_spd + cos(swirl_t * 0.82 + seed3.x * 17.0) * 1.4,
		u_time * wind_z + cos(swirl_t * 0.91 + seed3.z * 19.0) * 2.1 * gale
	);
	vec3 moved = seed3 * box + drift;

	vec2 rel_xz = mod(moved.xz - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5;
	float rel_y = mod(moved.y, box.y) + 0.45;
	vec3 center = vec3(CAMERA_POSITION_WORLD.x + rel_xz.x, rel_y, CAMERA_POSITION_WORLD.z + rel_xz.y);

	float cam_dist = length(center - CAMERA_POSITION_WORLD);
	float near_fade = smoothstep(2.6, 6.4, cam_dist);
	float far_fade = 1.0 - smoothstep(25.0, 36.0, cam_dist);
	float ground_fade = smoothstep(0.45, 1.45, center.y);

	// 3D tumbling orientation for windblown leaves & petals
	vec3 cam_r = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_u = normalize(INV_VIEW_MATRIX[1].xyz);
	float rot = u_time * (1.8 + v_seed * 3.4) * (0.65 + 0.35 * gale) + v_seed * 31.0;
	float c = cos(rot);
	float s = sin(rot);
	float tumble = 0.26 + 0.74 * abs(sin(u_time * (2.4 + v_seed * 2.8) + v_seed * 19.0));

	vec2 q = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
	float leaf_sz = (0.17 + 0.13 * v_seed) * mix(1.0, 0.78, is_petal);
	float sx = mix(leaf_sz, 0.11, is_ember);
	float sy = mix(leaf_sz * 1.48 * tumble, 0.11, is_ember);

	vec3 world_pos = center + cam_r * (q.x * sx) + cam_u * (q.y * sy);

	// Catching copper-gold dusk glints as leaves flip into the eclipsed sun
	v_glint = 0.55 + 0.45 * sin(u_time * (3.2 + v_seed * 3.6) + v_seed * 43.0);
	float base_vis = mix(0.86, 0.82, is_petal);
	base_vis = mix(base_vis, mix(0.88, 1.0, u_done), is_ember);
	v_alpha = near_fade * far_fade * ground_fade * base_vis * (0.90 + 0.10 * is_leaf);

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (v_alpha < 0.008) {
		discard;
	}
	float is_petal = step(0.58, v_kind) * (1.0 - step(0.82, v_kind));
	float is_ember = step(0.82, v_kind);

	vec2 d = UV - vec2(0.5);
	float shape = 0.0;
	float vein = 0.0;

	if (is_ember > 0.5) {
		float r = length(d) * 2.0;
		if (r > 1.0) {
			discard;
		}
		shape = exp(-r * r * 4.2);
	} else {
		// Pointed serrated briar leaf / thorn-petal silhouette with curved spine
		float y_norm = clamp(UV.y, 0.0, 1.0);
		float curve_x = d.x + sin(y_norm * 3.14159) * (0.08 * (v_seed - 0.5));
		float width = sin(y_norm * 3.14159) * mix(0.36, 0.28, is_petal);
		// Subtle briar serration along leaf edges
		width *= (0.88 + 0.12 * sin(y_norm * 24.0));
		float edge = 1.0 - smoothstep(width - 0.04, width + 0.03, abs(curve_x));
		float ends = smoothstep(0.04, 0.14, y_norm) * (1.0 - smoothstep(0.86, 0.98, y_norm));
		shape = edge * ends;
		if (shape < 0.05) {
			discard;
		}
		vein = exp(-abs(curve_x) * 32.0) * 0.35;
	}

	// Rich autumn-copper & burnt-crimson mountain leaves; shifts warmer & golden on briars_done
	vec3 leaf_a = mix(vec3(0.62, 0.24, 0.09), vec3(0.86, 0.52, 0.18), v_seed * 0.65 + u_done * 0.35);
	vec3 leaf_b = mix(vec3(0.44, 0.11, 0.07), vec3(0.76, 0.34, 0.14), u_done * 0.65);
	vec3 c_leaf = mix(leaf_a, leaf_b, step(0.52, fract(v_seed * 7.3))) * (1.0 - vein);
	c_leaf += mix(vec3(0.36, 0.16, 0.05), vec3(0.45, 0.34, 0.12), u_done) * v_glint * 0.55;

	vec3 c_petal = mix(vec3(0.18, 0.09, 0.08), vec3(0.48, 0.20, 0.11), v_glint * 0.55 + u_done * 0.35);
	vec3 c_ember = mix(vec3(1.00, 0.48, 0.14), vec3(1.00, 0.84, 0.44), v_glint * 0.5 + u_done * 0.5);

	vec3 col = mix(c_leaf, c_petal, is_petal);
	col = mix(col, c_ember, is_ember);
	col *= mix(1.0, 1.55, is_ember) * (0.86 + 0.34 * v_glint);

	ALBEDO = col;
	ALPHA = clamp(shape * v_alpha, 0.0, 0.86);
}
