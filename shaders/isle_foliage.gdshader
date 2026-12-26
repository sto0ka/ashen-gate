shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Chapter XVIII (ch18_isle) — Sweeping Red Maple & Golden Autumn Tree Groves.
// GPU-animated wind-swept bough clusters swaying & shivering toward -Z in sync with u_gust
// (0..1 repeating every 12s, strongest 0.65..1.0), with scalloped painterly leaf-cluster silhouettes,
// warm translucent honey-gold backlighting, and glowing dawn radiance on u_done.
//
// INSTANCE_CUSTOM:
//   x = species palette:
//       0.00..0.44  Blazing crimson / scarlet / vermilion Japanese red maple
//       0.44..0.82  Luminous golden / honey / amber ginkgo & autumn birch
//       0.82..1.00  Burnt persimmon / fiery copper-orange autumn blend
//   y = deterministic wind phase [0..1]
//   z = wind flexibility / canopy exposure [0.6..1.5]
//   w = per-bough tint & warmth variation [0..1]

uniform float u_time = 0.0;
uniform float u_gust = 0.0;
uniform float u_wind_dist = 0.0;
uniform float u_done = 0.0;
uniform sampler2D u_sprig : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 u_sun_dir = vec3(0.32, 0.28, -0.905);

varying vec4 v_custom;
varying vec2 v_uv;
varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying float v_crown_ao;

float hash21(vec2 p) {
	p = fract(p * vec2(127.34, 311.71));
	p += dot(p, p + 41.23);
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
	v_custom = INSTANCE_CUSTOM;
	v_uv = UV;
	v_crown_ao = clamp(COLOR.r, 0.25, 1.0);

	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float phase = v_custom.y * 6.2831853;
	float flex = v_custom.z;
	// COLOR.a encodes outer bough tip mobility [0..1]
	float tip = clamp(COLOR.a, 0.15, 1.0);

	// Sweeping maritime gust waves traveling decisively toward -Z!
	float surge = smoothstep(0.62, 1.0, u_gust);
	float gust_front = sin(u_wind_dist * 0.42 + wp.z * 0.11 + wp.x * 0.06 + phase) * 0.5 + 0.5;
	float sway_slow = sin(u_time * 1.85 + phase + wp.z * 0.18);
	float flutter = sin(u_time * (6.2 + 5.0 * u_gust) + phase * 2.7 + VERTEX.x * 3.1 + VERTEX.z * 2.7);

	float push_z = (0.28 + 1.05 * u_gust + 0.65 * surge + 0.45 * gust_front * (0.4 + 0.8 * u_gust)) * flex * tip;
	float sway_x = (sway_slow * 0.32 + flutter * 0.16 * (0.35 + 0.95 * u_gust)) * flex * tip;
	float lift_y = (flutter * 0.14 * (0.3 + 0.9 * u_gust) - push_z * 0.16) * tip;

	wp.z -= push_z;
	wp.x += sway_x;
	wp.y += lift_y;

	VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float species = v_custom.x;
	float tint = v_custom.w;

	// Every bough is a scatter of sprigs, thinning towards a ragged edge.
	vec2 d = (v_uv - vec2(0.5)) * 2.0;
	float r = length(d);
	float lobe_n = vnoise(v_uv * 7.5 + vec2(v_custom.y * 17.0, tint * 11.0));
	float fine_n = vnoise(v_uv * 18.0 + vec2(tint * 23.0, v_custom.y * 13.0));
	float leaf_mask = 0.0;
	float vein = 1.0;
	for (int layer = 0; layer < 2 && leaf_mask < 0.9; layer++) {
		vec2 g = v_uv * (layer == 0 ? 3.0 : 3.7) + vec2(v_custom.y * 5.0 + float(layer) * 0.47, tint * 3.0 + float(layer) * 0.31);
		vec2 cell = floor(g);
		float turn = hash21(cell + float(layer) * 9.0) * 6.2831853;
		vec2 q = fract(g) - 0.5;
		q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * q * 1.12 + 0.5;
		vec4 sprig = textureLod(u_sprig, q, clamp(log2(length(v_world_pos - CAMERA_POSITION_WORLD) * 0.16), 0.0, 3.0));
		float inside = step(0.0, min(min(q.x, q.y), min(1.0 - q.x, 1.0 - q.y)));
		if (sprig.a * inside > leaf_mask) {
			leaf_mask = sprig.a * inside;
			vein = sprig.r;
		}
	}
	leaf_mask *= 1.0 - smoothstep(0.62 + lobe_n * 0.36, 0.80 + lobe_n * 0.36, r);
	if (leaf_mask < 0.34) {
		discard;
	}

	// Rich Ghost of Tsushima / Yotei autumn maple & golden grove palettes
	vec3 deep_col;
	vec3 bright_col;
	if (species < 0.44) {
		// Blazing Crimson & Scarlet Red Maple
		deep_col = mix(vec3(0.32, 0.035, 0.030), vec3(0.42, 0.06, 0.035), tint);
		bright_col = mix(vec3(0.84, 0.14, 0.065), vec3(0.96, 0.26, 0.085), tint);
	} else if (species < 0.82) {
		// Luminous Golden Ginkgo & Honey Autumn Birch
		deep_col = mix(vec3(0.46, 0.25, 0.04), vec3(0.54, 0.32, 0.05), tint);
		bright_col = mix(vec3(0.98, 0.76, 0.16), vec3(1.00, 0.86, 0.30), tint);
	} else {
		// Fiery Persimmon & Burnt-Copper Transition Maple
		deep_col = vec3(0.44, 0.11, 0.035);
		bright_col = mix(vec3(0.94, 0.38, 0.075), vec3(0.98, 0.56, 0.12), tint);
	}

	float dapple = smoothstep(0.24, 0.78, lobe_n * 0.55 + fine_n * 0.45);
	vec3 leaf_col = mix(deep_col, bright_col, clamp(dapple * 0.75 + v_crown_ao * 0.45 - 0.15, 0.0, 1.0));
	leaf_col *= mix(0.66, 1.08, v_crown_ao) * mix(0.55, 1.12, vein);

	// Analytical honey sunlight + translucent subsurface glow when backlit!
	vec3 wn = normalize(v_world_nrm);
	vec3 sun_d = normalize(u_sun_dir);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float wrap_sun = clamp((dot(wn, sun_d) + 0.45) / 1.45, 0.0, 1.0);
	float back_sun = pow(clamp(dot(-view_dir, sun_d), 0.0, 1.0), 2.2);
	float fres = pow(1.0 - clamp(abs(dot(wn, view_dir)), 0.0, 1.0), 2.0);
	float gust_shimmer = 0.08 * u_gust * fine_n;

	vec3 sky_fill = mix(vec3(0.30, 0.42, 0.58), vec3(0.42, 0.30, 0.44), u_done);
	vec3 sun_c = mix(vec3(1.00, 0.88, 0.60), vec3(1.00, 0.66, 0.36), u_done);

	// Subsurface translucent leaf glow (makes red maples & golden canopies glow like stained glass!)
	float sss = (0.34 + 0.66 * back_sun + 0.32 * fres) * v_crown_ao;
	vec3 emission = leaf_col * (sky_fill * 0.52 + sun_c * (wrap_sun * 0.68 + sss * mix(0.48, 0.74, u_done) + gust_shimmer));

	// Maritime pale-blue & honey aerial perspective
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float fog_t = clamp((cam_dist - 40.0) / 142.0, 0.0, 1.0);
	fog_t = fog_t * fog_t * (3.0 - 2.0 * fog_t) * mix(0.50, 0.44, u_done);
	vec3 haze = mix(vec3(0.80, 0.74, 0.64), vec3(0.94, 0.62, 0.42), u_done);

	ALBEDO = mix(leaf_col, haze, fog_t * 0.68);
	ROUGHNESS = 0.62;
	METALLIC = 0.02;
	EMISSION = mix(emission, haze * 0.68, fog_t * 0.55);
}
