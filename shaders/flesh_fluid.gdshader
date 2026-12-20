shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Ashen Gate XIV: The Fleshworks — Luminous Teal Fluid Reservoirs, Side Canals & Cascades.
// Tuned for rich jewel-like abyssal teal contrast under ACES (deep sapphire-teal basins with
// crisp glowing seafoam-turquoise caustic webs and breathing pressure rings — zero white clipping!).
// COLOR.a < 0.50 : Horizontal luminous teal reservoir / side-canal fluid surface
// COLOR.a >= 0.50: Vertical cascading luminous teal fluid falls

uniform float u_time = 0.0;
uniform float u_pulse = 0.0;
uniform float u_breath = 0.0;
uniform float u_systole = 0.0;
uniform float u_done = 0.0;

uniform vec3 u_teal_deep : source_color = vec3(0.012, 0.10, 0.14);
uniform vec3 u_teal_mid : source_color = vec3(0.04, 0.40, 0.44);
uniform vec3 u_teal_bright : source_color = vec3(0.14, 0.86, 0.74);
uniform vec3 u_gold_done : source_color = vec3(0.94, 0.76, 0.34);
uniform vec3 u_haze_deep : source_color = vec3(0.028, 0.038, 0.052);

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying float v_mode;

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

float caustic_net(vec2 p, float t) {
	vec2 q1 = p * 0.26 + vec2(t * 0.20, -t * 0.15);
	vec2 q2 = p * 0.40 + vec2(-t * 0.16, t * 0.24);
	float w1 = sin(q1.x * 2.3 + sin(q1.y * 2.1 + t * 0.62));
	float w2 = sin(q2.y * 2.4 + cos(q2.x * 2.2 - t * 0.48));
	float w3 = sin((q1.x + q2.y) * 1.9 + t * 0.40);
	float ridge = 1.0 - abs(w1 + w2 * 0.82 + w3 * 0.44) * 0.44;
	return pow(clamp(ridge, 0.0, 1.0), 4.0);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_mode = COLOR.a;

	if (COLOR.a < 0.50) {
		float r = length(wp.xz - vec2(0.0, -3.5));
		float ripple = sin(r * 0.28 - u_pulse * 6.283185) * 0.16 + sin(wp.x * 0.22 + u_time * 0.85) * 0.07;
		wp.y += ripple + (u_breath - 0.5) * 0.18;
		VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
	}

	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 wn = normalize(v_world_nrm);
	float fresnel = pow(1.0 - clamp(abs(dot(wn, view_dir)), 0.0, 1.0), 2.8);

	vec3 c_deep = mix(u_teal_deep, vec3(0.025, 0.16, 0.20), u_done * 0.55);
	vec3 c_mid = mix(u_teal_mid, vec3(0.12, 0.58, 0.52), u_done * 0.55);
	vec3 c_bright = mix(u_teal_bright, mix(u_teal_bright, u_gold_done, 0.46), u_done);

	vec3 surf_col = c_deep;
	vec3 em_col = vec3(0.0);

	if (v_mode < 0.50) {
		vec2 p = v_world_pos.xz;
		float caust = caustic_net(p, u_time);
		float caust2 = caustic_net(p * 1.48 + vec2(4.2, -2.8), -u_time * 0.74);
		float web = clamp(caust * 0.70 + caust2 * 0.44, 0.0, 1.0);

		float r = length(p - vec2(0.0, -3.5));
		float ring_wave = pow(0.5 + 0.5 * sin(r * 0.34 - u_pulse * 6.283185), 5.0);
		float n_var = noise2d(p * 0.08 + vec2(u_time * 0.05, -u_time * 0.04));

		surf_col = mix(c_deep, c_mid, 0.32 + 0.42 * n_var + 0.28 * web);
		surf_col = mix(surf_col, c_bright, web * 0.48 + fresnel * 0.28);

		float lum = (0.16 + web * 0.54 + ring_wave * (0.22 + 0.26 * u_systole)) * (0.86 + 0.22 * u_breath);
		em_col = mix(c_mid, c_bright, clamp(web * 0.75 + ring_wave * 0.45, 0.0, 1.0)) * lum;
		em_col += mix(c_bright, u_gold_done, u_done * 0.65) * fresnel * 0.20;
	} else {
		vec2 fuv = vec2(UV.x * 6.0, UV.y * 3.4 - u_time * 1.50);
		float streak1 = noise2d(fuv * vec2(1.8, 0.85));
		float streak2 = noise2d(fuv * vec2(3.6, 1.5) + vec2(2.7, -u_time * 0.82));
		float flow = clamp(streak1 * 0.62 + streak2 * 0.52, 0.0, 1.0);
		float surge = 0.70 + 0.22 * sin(UV.y * 8.0 - u_pulse * 6.283185) + 0.24 * u_systole;
		float edge_fade = smoothstep(0.0, 0.18, UV.x) * (1.0 - smoothstep(0.82, 1.0, UV.x));

		surf_col = mix(c_deep, c_mid, 0.45 + 0.55 * flow);
		em_col = mix(c_mid, c_bright, smoothstep(0.32, 0.90, flow)) * (0.42 + 0.46 * flow) * surge * (0.38 + 0.62 * edge_fade);
	}

	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float fog_f = smoothstep(64.0, 168.0, cam_dist);
	vec3 haze = mix(u_haze_deep, vec3(0.056, 0.078, 0.074), u_done);

	ALBEDO = mix(surf_col, haze, fog_f * 0.82);
	ROUGHNESS = mix(0.14, 0.82, fog_f);
	METALLIC = 0.08;
	EMISSION = mix(em_col, haze * 0.5, fog_f * 0.80);
}
