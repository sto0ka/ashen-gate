shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Chapter XVII (ch17_briars) — Copper-Dusk Crepuscular Godrays, Chasm Valley Mist & Brazier Halos.
// COLOR.rgb = base glow color
// COLOR.a   = mode:
//   0.00..0.39  Diagonal Crepuscular Copper-Dusk Godrays streaming through the Broken Crown
//   0.40..0.74  Drifting Chasm Valley Mist Ribbons curling below the collapsing bridges
//   0.75..1.00  Warm Watch-Brazier & Crown-Cleft Atmospheric Halos

uniform float u_time = 0.0;
uniform float u_done = 0.0;
uniform float u_storm_flash = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 43.21);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mode = COLOR.a;
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = abs(dot(normalize(v_world_nrm), view_dir));

	float near_fade = smoothstep(4.0, 14.0, cam_dist);
	float far_fade = 1.0 - smoothstep(145.0, 178.0, cam_dist);

	float n1 = vnoise(vec2(UV.x * 7.5 + u_time * 0.08, UV.y * 4.0 - u_time * 0.11));
	float n2 = vnoise(vec2(UV.x * 16.0 - u_time * 0.06, UV.y * 9.0 + u_time * 0.09));
	float mist = 0.62 + 0.38 * (n1 * 0.64 + n2 * 0.36);

	if (mode < 0.40) {
		// Crepuscular Copper-Dusk Sun Shafts streaming through the Broken Crown & mountain clefts
		float edge = pow(smoothstep(0.08, 0.85, ndv), 1.55);
		float along = smoothstep(0.0, 0.12, UV.y) * pow(1.0 - clamp(UV.y, 0.0, 1.0), 1.32);
		float rays = 0.68 + 0.32 * sin(UV.x * 31.4159 + n1 * 2.8 + u_time * 0.25);

		vec3 col = mix(COLOR.rgb, vec3(1.00, 0.78, 0.42), u_done * 0.72);
		col += vec3(0.42, 0.26, 0.14) * u_storm_flash * (1.0 - u_done) * 0.45;
		float strength = mix(0.145, 0.225, u_done);

		float alpha = clamp(edge * along * rays * mist * strength * near_fade * far_fade, 0.0, 0.28);
		if (alpha < 0.004) {
			discard;
		}
		ALBEDO = col * (1.05 + 0.25 * u_done);
		ALPHA = alpha;
	} else if (mode < 0.75) {
		// Drifting Chasm Valley Mist Ribbons curling around lower bridge piers & cliffs
		float edge_x = smoothstep(0.0, 0.24, UV.x) * (1.0 - smoothstep(0.76, 1.0, UV.x));
		float edge_y = smoothstep(0.0, 0.30, UV.y) * (1.0 - smoothstep(0.58, 1.0, UV.y));
		float scroll = vnoise(vec2(UV.x * 4.5 + u_time * 0.075, UV.y * 2.4 + v_world_pos.x * 0.02));
		float wisp = smoothstep(0.24, 0.82, scroll * 0.65 + n1 * 0.35);

		vec3 col = mix(COLOR.rgb, vec3(0.68, 0.46, 0.28), u_done * 0.62);
		float level = mix(0.115, 0.095, u_done);
		float alpha = clamp(edge_x * edge_y * wisp * (0.35 + 0.65 * ndv) * level * near_fade * far_fade, 0.0, 0.18);
		if (alpha < 0.004) {
			discard;
		}
		ALBEDO = col;
		ALPHA = alpha;
	} else {
		// Warm Watch-Brazier & Crown-Heart Atmospheric Glow Halos
		vec2 d = (UV - vec2(0.5)) * 2.0;
		float r = length(d);
		if (r > 1.0) {
			discard;
		}
		float core = exp(-r * r * 3.8);
		float flick = 0.88 + 0.12 * sin(u_time * 6.5 + v_world_pos.x * 0.4 + v_world_pos.z * 0.3);
		vec3 col = mix(COLOR.rgb, vec3(1.00, 0.80, 0.42), u_done * 0.58);
		float level = mix(0.26, 0.40, u_done);
		float alpha = clamp(core * flick * level * near_fade * far_fade, 0.0, 0.42);
		ALBEDO = col * (1.15 + 0.25 * u_done);
		ALPHA = alpha;
	}
}
