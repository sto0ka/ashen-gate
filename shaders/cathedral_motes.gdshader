shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Ashen Gate XI: Underwater Marine Snow, Rising Micro-Bubbles & Golden Cathedral Motes.
// Strictly excluded from the dry playable interior (diving bell, south glass tunnel, hub,
// north nave, east/west wings below y = 22.0) so water particles dance right outside the glass
// without ever leaking into the dry interior rooms!
//
// INSTANCE_CUSTOM:
//   x, y, z = normalized seed position inside camera-wrapping box [0..1]^3
//   w       = particle kind (< 0.55 = drifting marine snow, 0.55..0.82 = rising bubble, > 0.82 = golden mote)

uniform float u_time = 0.0;
uniform float u_done = 0.0;

varying float v_alpha;
varying float v_kind;
varying float v_seed;

// Smooth signed-distance-like dry-interior exclusion mask (0.0 inside dry glass rooms, 1.0 in water).
float outside_dry_interior(vec3 p) {
	if (p.y > 22.8) {
		return 1.0;
	}
	// Smooth fade over 1.2m just outside dry glass walls.
	float y_out = smoothstep(21.4, 22.8, p.y);

	// 1. South glass tunnel + diving bell: abs(x) <= 5.6, z in [14..52]
	float d_tun = max(abs(p.x) - 5.6, max(14.0 - p.z, p.z - 52.0));
	// 2. Central Hub: abs(x) <= 17.5, abs(z) <= 17.5
	float d_hub = max(abs(p.x) - 17.5, abs(p.z) - 17.5);
	// 3. North Nave: abs(x) <= 17.5, z in [-65.5..-16.5]
	float d_nave = max(abs(p.x) - 17.5, max(-65.5 - p.z, p.z + 16.5));
	// 4. East & West Wings: abs(x) in [16.5..61.5], abs(z) <= 17.5
	float d_wing = max(abs(p.z) - 17.5, max(16.5 - abs(p.x), abs(p.x) - 61.5));

	float min_d = min(min(d_tun, d_hub), min(d_nave, d_wing));
	float xz_out = smoothstep(0.0, 1.4, min_d);
	return max(y_out, xz_out);
}

void vertex() {
	vec3 seed3 = INSTANCE_CUSTOM.xyz;
	float kind = INSTANCE_CUSTOM.w;
	v_kind = kind;
	v_seed = fract(seed3.x * 13.7 + seed3.y * 29.3 + seed3.z * 7.1);

	vec3 box = vec3(74.0, 42.0, 74.0);
	float is_bubble = step(0.55, kind) * (1.0 - step(0.82, kind));
	float is_gold = step(0.82, kind);

	// Gentle underwater current drift; bubbles & golden motes rise softly.
	float rise_spd = mix(0.28, 1.85, is_bubble) + is_gold * mix(0.35, 1.15, u_done);
	vec3 drift = vec3(
		sin(u_time * 0.42 + seed3.y * 19.0) * 1.4 + u_time * 0.35,
		u_time * rise_spd,
		cos(u_time * 0.36 + seed3.x * 17.0) * 1.4 - u_time * 0.22
	);
	vec3 moved = seed3 * box + drift;

	vec2 rel_xz = mod(moved.xz - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5;
	float rel_y = mod(moved.y, box.y) - 6.0;
	vec3 center = vec3(CAMERA_POSITION_WORLD.x + rel_xz.x, rel_y, CAMERA_POSITION_WORLD.z + rel_xz.y);

	float water_ok = outside_dry_interior(center);
	float cam_dist = length(center - CAMERA_POSITION_WORLD);
	float near_fade = smoothstep(2.6, 5.5, cam_dist);
	float far_fade = 1.0 - smoothstep(26.0, 36.5, cam_dist);

	float sz = mix(0.11, 0.17, v_seed) * mix(1.0, 1.25, is_gold) * (1.0 + u_done * is_gold * 0.35);
	vec3 cam_r = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_u = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 world_pos = center + cam_r * (VERTEX.x * sz) + cam_u * (VERTEX.y * sz);

	float twinkle = 0.65 + 0.35 * sin(u_time * (1.8 + v_seed * 2.5) + v_seed * 31.0);
	float vis = mix(0.34, 0.55, is_gold) * (1.0 + u_done * mix(0.25, 0.75, is_gold));
	v_alpha = water_ok * near_fade * far_fade * twinkle * vis;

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

	float is_bubble = step(0.55, v_kind) * (1.0 - step(0.82, v_kind));
	float is_gold = step(0.82, v_kind);

	// Soft glowing disc for marine snow & golden motes; bright crisp ring+highlight for micro-bubbles!
	float soft_disc = exp(-r * r * 3.8);
	float bubble_ring = smoothstep(0.45, 0.78, r) * (1.0 - smoothstep(0.80, 1.0, r)) * 1.15 + exp(-length(d - vec2(-0.14, 0.14)) * 14.0) * 0.9;
	float shape = mix(soft_disc, bubble_ring, is_bubble);

	vec3 c_snow = vec3(0.42, 0.84, 0.88);
	vec3 c_bubble = vec3(0.66, 0.95, 0.98);
	vec3 c_gold = mix(vec3(1.00, 0.76, 0.34), vec3(1.00, 0.90, 0.56), u_done * 0.65);

	vec3 col = mix(c_snow, c_bubble, is_bubble);
	col = mix(col, c_gold, is_gold);
	col = mix(col, c_gold, u_done * 0.32 * (1.0 - is_bubble));

	ALBEDO = col * (1.15 + is_gold * 0.65);
	ALPHA = clamp(shape * v_alpha, 0.0, 0.62);
}
