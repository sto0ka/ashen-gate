shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Ashen Gate XIV: The Fleshworks — Drifting Bioluminescent Teal Spores, Brass Motes & Harmonic Embers.
// INSTANCE_CUSTOM:
//   x, y, z = normalized seed position inside camera-wrapping box [0..1]^3
//   w       = particle kind (< 0.58 = luminous teal spore, 0.58..0.84 = warm brass-gold mote, > 0.84 = wine-rose harmonic spark)

uniform float u_time = 0.0;
uniform float u_pulse = 0.0;
uniform float u_breath = 0.0;
uniform float u_systole = 0.0;
uniform float u_done = 0.0;

varying float v_alpha;
varying float v_kind;
varying float v_seed;

void vertex() {
	vec3 seed3 = INSTANCE_CUSTOM.xyz;
	float kind = INSTANCE_CUSTOM.w;
	v_kind = kind;
	v_seed = fract(seed3.x * 13.7 + seed3.y * 29.3 + seed3.z * 7.1);

	vec3 box = vec3(76.0, 44.0, 76.0);
	float is_gold = step(0.58, kind) * (1.0 - step(0.84, kind));
	float is_wine = step(0.84, kind);

	// Gentle vertical inhalation lift + continuous buoyant drift
	float rise_spd = mix(0.45, 0.88, is_gold) + is_wine * 0.32;
	float breath_swell = (u_breath - 0.5) * 1.45;
	vec3 drift = vec3(
		sin(u_time * 0.34 + seed3.y * 19.0) * 1.8,
		u_time * rise_spd + breath_swell,
		cos(u_time * 0.30 + seed3.x * 17.0) * 1.8
	);
	vec3 moved = seed3 * box + drift;

	vec2 rel_xz = mod(moved.xz - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5;
	float rel_y = mod(moved.y, box.y) - 4.0;
	vec3 center = vec3(CAMERA_POSITION_WORLD.x + rel_xz.x, rel_y, CAMERA_POSITION_WORLD.z + rel_xz.y);

	// Keep motes slightly rarer right at player eye-level inside central hall to preserve pristine sightlines
	float cam_dist = length(center - CAMERA_POSITION_WORLD);
	float near_fade = smoothstep(3.4, 7.2, cam_dist);
	float far_fade = 1.0 - smoothstep(28.0, 38.0, cam_dist);
	// Slightly denser up high around the Great Organ and out in the side vistas
	float height_boost = mix(0.62, 1.0, smoothstep(2.0, 14.0, center.y));
	float side_boost = mix(height_boost, 1.0, smoothstep(10.0, 15.0, abs(center.x)));

	float sz = mix(0.095, 0.165, v_seed) * mix(1.0, 1.22, is_gold) * (1.0 + u_systole * 0.18);
	vec3 cam_r = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_u = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 world_pos = center + cam_r * (VERTEX.x * sz) + cam_u * (VERTEX.y * sz);

	float twinkle = 0.62 + 0.38 * sin(u_time * (1.6 + v_seed * 2.4) + v_seed * 31.0);
	float vis = mix(0.36, 0.52, is_gold) * (0.85 + 0.30 * u_breath + u_done * 0.25);
	v_alpha = side_boost * near_fade * far_fade * twinkle * vis;

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (v_alpha < 0.005) {
		discard;
	}
	vec2 d = UV - vec2(0.5);
	float r = length(d) * 2.0;
	if (r > 1.0) {
		discard;
	}

	float is_gold = step(0.58, v_kind) * (1.0 - step(0.84, v_kind));
	float is_wine = step(0.84, v_kind);

	float soft_disc = exp(-r * r * 4.2);
	vec3 c_teal = mix(vec3(0.24, 0.94, 0.80), vec3(0.46, 0.98, 0.86), u_done * 0.55);
	vec3 c_gold = mix(vec3(0.96, 0.72, 0.32), vec3(1.00, 0.88, 0.54), u_done * 0.65);
	vec3 c_wine = mix(vec3(0.84, 0.22, 0.34), vec3(1.00, 0.74, 0.44), u_done * 0.80);

	vec3 col = mix(c_teal, c_gold, is_gold);
	col = mix(col, c_wine, is_wine);

	ALBEDO = col * (1.12 + is_gold * 0.48);
	ALPHA = clamp(soft_disc * v_alpha, 0.0, 0.56);
}
