shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Chapter XVII (ch17_briars) — GPU-Animated Wind-Whipped Swaying Highland Grasses & Briar Sedge.
// INSTANCE_CUSTOM:
//   x = species palette (0.00..0.45 autumn copper-gold grass, 0.45..0.78 weathered bronze-olive sedge,
//                        0.78..1.00 dark thorny briar bramble shoots)
//   y = deterministic wind phase [0..1]
//   z = wind flexibility [0.5..1.4]
//   w = tint variation [0..1]

uniform float u_time = 0.0;
uniform float u_done = 0.0;
uniform vec3 u_sun_dir = vec3(0.0, 0.40, -0.9165);

varying vec4 v_custom;
varying vec2 v_uv;
varying vec3 v_world_pos;
varying vec3 v_world_nrm;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_uv = UV;

	float h = clamp(UV.y, 0.0, 1.0);
	float bend = h * h;
	float phase = v_custom.y * 6.2831853;
	float flex = v_custom.z;

	vec4 base_wp = MODEL_MATRIX * vec4(VERTEX, 1.0);

	// Sweeping mountain gale fronts traveling across the highland crags (+X / +Z diagonal)
	float gale = mix(1.0, 0.48, u_done);
	float front = sin(u_time * 1.95 - base_wp.x * 0.14 - base_wp.z * 0.11) * 0.5 + 0.5;
	float gust_wave = sin(u_time * 3.15 + phase + base_wp.x * 0.24 - base_wp.z * 0.18);
	float flutter = sin(u_time * 7.4 + phase * 2.3 + h * 4.8) * 0.14;

	float lean = (0.34 * gale + 0.46 * front * gale + 0.28 * gust_wave * (0.65 + 0.35 * gale) + flutter) * flex * bend;
	float cross_sway = cos(u_time * 2.35 + phase * 1.4 + base_wp.z * 0.22) * 0.22 * flex * bend * (0.6 + 0.4 * gale);

	base_wp.x += lean * 0.72;
	base_wp.z += lean * 0.42 + cross_sway;
	// Subtle arc length conservation so tall blades bow naturally instead of stretching
	base_wp.y -= clamp(lean * lean * 0.28, 0.0, 0.45) * h;

	VERTEX = (inverse(MODEL_MATRIX) * base_wp).xyz;
	v_world_pos = base_wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float species = v_custom.x;
	float tint = v_custom.w;
	float h = clamp(v_uv.y, 0.0, 1.0);
	float edge_x = abs(v_uv.x - 0.5) * 2.0;

	// Tapered blade silhouette with crisp pointed tips (plus subtle thorn notches on briar shoots)
	float taper = pow(1.0 - smoothstep(0.18, 1.0, h), 0.78);
	float notch = 1.0;
	if (species >= 0.78) {
		notch = 0.76 + 0.28 * smoothstep(0.75, 0.96, sin(h * 26.0 + tint * 12.0));
	}
	if (edge_x > taper * notch * 0.92 + 0.04) {
		discard;
	}

	vec3 wn = normalize(v_world_nrm);
	vec3 sun_d = normalize(u_sun_dir);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fres = pow(1.0 - clamp(abs(dot(wn, view_dir)), 0.0, 1.0), 1.8);
	float back_sun = pow(clamp(dot(-view_dir, sun_d), 0.0, 1.0), 2.0);

	// 3 highland flora palettes: russet-amber grass, olive-bronze sedge, dark crimson-bark briar shoots
	vec3 root_c;
	vec3 tip_c;
	if (species < 0.45) {
		root_c = vec3(0.12, 0.08, 0.045);
		tip_c = mix(vec3(0.46, 0.27, 0.11), vec3(0.66, 0.45, 0.18), tint * 0.5 + u_done * 0.5);
	} else if (species < 0.78) {
		root_c = vec3(0.08, 0.09, 0.05);
		tip_c = mix(vec3(0.28, 0.26, 0.12), vec3(0.44, 0.38, 0.16), tint * 0.5 + u_done * 0.5);
	} else {
		root_c = vec3(0.09, 0.05, 0.045);
		tip_c = mix(vec3(0.36, 0.12, 0.08), vec3(0.56, 0.24, 0.12), tint * 0.45 + u_done * 0.55);
	}

	float midrib = exp(-edge_x * edge_x * 18.0);
	vec3 base_col = mix(root_c, tip_c, smoothstep(0.05, 0.92, h)) * COLOR.rgb;
	base_col *= (1.0 - midrib * 0.22);

	// Translucent copper-gold backlighting from the northern eclipsed sun!
	vec3 rim_col = mix(vec3(1.00, 0.46, 0.14), vec3(1.00, 0.80, 0.36), u_done * 0.82);
	float trans = smoothstep(0.22, 0.96, h) * (0.24 + 0.58 * back_sun + 0.36 * fres);
	vec3 emission = base_col * mix(0.26, 0.46, u_done) + rim_col * trans * mix(0.42, 0.68, u_done);

	// Soft aerial perspective fade for far cliff grasses
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float fog_t = clamp((cam_dist - 36.0) / 130.0, 0.0, 1.0) * 0.52;
	vec3 haze = mix(vec3(0.36, 0.17, 0.11), vec3(0.64, 0.42, 0.22), u_done);

	ALBEDO = mix(base_col, haze, fog_t);
	ROUGHNESS = 0.66;
	METALLIC = 0.02;
	EMISSION = mix(emission, haze * 0.55, fog_t);
}
