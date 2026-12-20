shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Ashen Gate XIV: The Fleshworks — Volumetric Luminous Breath-Shafts & High Cavern Oculus Mist.
// COLOR.rgb = tint color
// COLOR.a   = mode (< 0.50 = volumetric breath-shaft cone, >= 0.50 = overhead cavern oculus mist)

uniform float u_time = 0.0;
uniform float u_pulse = 0.0;
uniform float u_breath = 0.0;
uniform float u_systole = 0.0;
uniform float u_done = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.13, 311.71));
	p += dot(p, p + 41.37);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float near_fade = smoothstep(4.5, 13.5, cam_dist);
	float far_fade = 1.0 - smoothstep(105.0, 174.0, cam_dist);

	if (COLOR.a >= 0.50) {
		// High cavern oculus luminous mist canopy far overhead (y ~ 64)
		vec2 p = v_world_pos.xz * 0.036;
		float n1 = noise2d(p * 2.0 + vec2(u_time * 0.08, -u_time * 0.06));
		float n2 = noise2d(p * 4.2 + vec2(-u_time * 0.07, u_time * 0.09) + n1 * 1.2);
		float veil = smoothstep(0.34, 0.88, n1 * 0.55 + n2 * 0.45);
		float radial = 1.0 - smoothstep(18.0, 96.0, length(v_world_pos.xz - vec2(0.0, -8.0)));

		vec3 col = mix(vec3(0.14, 0.58, 0.58), vec3(0.76, 0.84, 0.62), u_done * 0.62);
		col = mix(col, vec3(0.96, 0.78, 0.42), veil * (0.12 + u_done * 0.45));
		float a = (0.038 + veil * 0.095) * radial * far_fade * (0.82 + 0.34 * u_breath + u_done * 0.24);
		ALBEDO = col * (0.78 + veil * 0.48);
		ALPHA = clamp(a, 0.0, 0.20);
	} else {
		// Volumetric luminous breath-shaft cone (UV.y = 0 at top source, 1 at deep base)
		vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
		float edge = pow(smoothstep(0.10, 0.86, abs(dot(normalize(v_world_nrm), view_dir))), 1.75);
		float vertical = smoothstep(0.0, 0.18, UV.y) * (1.0 - smoothstep(0.28, 1.0, UV.y));

		float drift_y = UV.y * 6.0 - u_time * 0.22 + (u_breath - 0.5) * 1.1;
		float rib1 = 0.5 + 0.5 * sin(UV.x * 25.1327 + u_time * 0.30 + sin(drift_y));
		float rib2 = 0.5 + 0.5 * sin(UV.x * 37.6991 - u_time * 0.24 + drift_y * 1.3);
		float ribbons = 0.56 + 0.44 * (rib1 * 0.62 + rib2 * 0.38);

		float mist = noise2d(vec2(UV.x * 16.0 + u_time * 0.08, UV.y * 10.0 - u_time * 0.16));
		float glint = smoothstep(0.74, 0.95, mist) * 0.30;

		vec3 base_tint = COLOR.rgb;
		vec3 done_tint = mix(vec3(0.32, 0.88, 0.76), vec3(0.98, 0.80, 0.42), 0.55);
		vec3 shaft_col = mix(base_tint, done_tint, u_done * 0.68);

		float pulse_boost = 0.78 + 0.36 * u_breath + 0.22 * u_systole;
		float strength = (0.082 + u_done * 0.036) * ribbons * pulse_boost;
		ALBEDO = shaft_col * (0.86 + glint + u_done * 0.26);
		ALPHA = clamp(edge * vertical * strength * near_fade * far_fade, 0.0, 0.18);
	}
}
