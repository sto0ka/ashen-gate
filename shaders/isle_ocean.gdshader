shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Chapter XVIII (ch18_isle) — Rolling Azure Maritime Ocean, Gust-Driven Whitecaps & Cliff Surf.
// Rich saturated cobalt-azure rolling swells traveling toward -Z, turquoise coastal shallows,
// crisp localized whitecaps surging dynamically when u_gust rises into 0.65..1.0, foaming cliff
// breakers, pale blue & honey Fresnel sky reflections, and golden dawn sun-glitter on u_done.
//
// Vertex COLOR channels:
//   r = coastal shallows factor (0 = deep open azure sea, 1 = turquoise coastal cove)
//   g = cliffside surf breaker zone (0 = open water, 1 = rocky sea-cliff shoreline foam)

uniform float u_time = 0.0;
uniform float u_gust = 0.0;
uniform float u_wind_dist = 0.0;
uniform float u_done = 0.0;
uniform vec3 u_sun_dir = vec3(0.32, 0.28, -0.905);

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying float v_crest;
varying float v_shallow;
varying float v_surf;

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.05 + vec2(11.3, 5.7);
		a *= 0.5;
	}
	return v;
}

vec3 eval_ocean(vec2 xz, float t, float wdist, float gust) {
	float chop = 1.0 + 0.62 * gust + 0.38 * smoothstep(0.65, 1.0, gust);
	float h = 0.0;
	float dx = 0.0;
	float dz = 0.0;

	// Wave 1: broad primary maritime swell rolling toward -Z
	vec2 d1 = normalize(vec2(0.14, -0.99));
	float k1 = 0.16;
	float p1 = dot(xz, d1) * k1 - (t * 1.45 + wdist * 0.24);
	float a1 = 0.55 * chop;
	h += sin(p1) * a1;
	float c1 = cos(p1) * a1 * k1;
	dx += c1 * d1.x;
	dz += c1 * d1.y;

	// Wave 2: cross-swell from SE toward NW
	vec2 d2 = normalize(vec2(-0.36, -0.93));
	float k2 = 0.26;
	float p2 = dot(xz, d2) * k2 - (t * 1.95 + wdist * 0.30);
	float a2 = 0.32 * chop;
	h += sin(p2) * a2;
	float c2 = cos(p2) * a2 * k2;
	dx += c2 * d2.x;
	dz += c2 * d2.y;

	// Wave 3: wind-whipped steep chop toward -Z
	vec2 d3 = normalize(vec2(0.28, -0.96));
	float k3 = 0.48;
	float p3 = dot(xz, d3) * k3 - (t * 2.85 + wdist * 0.48);
	float a3 = 0.17 * chop;
	h += sin(p3) * a3;
	float c3 = cos(p3) * a3 * k3;
	dx += c3 * d3.x;
	dz += c3 * d3.y;

	// Wave 4: short cross-chop
	vec2 d4 = normalize(vec2(-0.60, -0.80));
	float k4 = 0.78;
	float p4 = dot(xz, d4) * k4 - (t * 3.45 + wdist * 0.54);
	float a4 = 0.09 * chop;
	h += sin(p4) * a4;
	float c4 = cos(p4) * a4 * k4;
	dx += c4 * d4.x;
	dz += c4 * d4.y;

	return vec3(h, dx, dz);
}

void vertex() {
	v_shallow = clamp(COLOR.r, 0.0, 1.0);
	v_surf = clamp(COLOR.g, 0.0, 1.0);

	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	vec3 w = eval_ocean(wp.xz, u_time, u_wind_dist, u_gust);
	wp.y += w.x;

	v_crest = clamp(w.x * 0.72 + 0.30, 0.0, 1.0);
	v_world_pos = wp.xyz;
	v_world_nrm = normalize(vec3(-w.y, 1.0, -w.z));
	VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	vec2 flow = vec2(0.08, -1.0) * (u_time * 1.15 + u_wind_dist * 0.42);

	// Multi-octave capillary ripple normal perturbation
	float r1 = fbm(xz * 0.24 - flow * 0.42);
	float r2 = fbm(xz * 0.56 + vec2(flow.y * 0.35, -flow.x * 0.35) + vec2(4.7, 9.2));
	float r3 = vnoise(xz * 1.35 - flow * 0.85);
	float rx = (r1 - 0.5) * 0.44 + (r3 - 0.5) * 0.20;
	float rz = (r2 - 0.5) * 0.44 + (r3 - 0.5) * 0.20;
	vec3 wn = normalize(v_world_nrm + vec3(rx, 0.0, rz) * (0.75 + 0.45 * u_gust));

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 sun_d = normalize(u_sun_dir);
	float ndv = clamp(dot(wn, view_dir), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.2);

	// Rich saturated rolling maritime azure & cobalt-cerulean swells (ACES-calibrated, never washed out!)
	vec3 deep_azure = mix(vec3(0.010, 0.078, 0.220), vec3(0.024, 0.068, 0.180), u_done);
	vec3 mid_azure = mix(vec3(0.025, 0.185, 0.410), vec3(0.060, 0.165, 0.340), u_done);
	vec3 coastal_teal = mix(vec3(0.045, 0.310, 0.440), vec3(0.095, 0.275, 0.380), u_done);

	float swell_band = smoothstep(0.28, 0.88, v_crest) * (0.45 + 0.55 * r1);
	vec3 water_col = mix(deep_azure, mid_azure, clamp(swell_band * 0.78 + v_shallow * 0.35, 0.0, 1.0));
	water_col = mix(water_col, coastal_teal, v_shallow * 0.62);

	// Subtle Fresnel sky reflection preserving deep azure water saturation!
	vec3 refl_dir = reflect(-view_dir, wn);
	float refl_h = clamp(refl_dir.y, 0.0, 1.0);
	vec3 sky_hor = mix(vec3(0.76, 0.68, 0.54), vec3(0.92, 0.54, 0.32), u_done);
	vec3 sky_zen = mix(vec3(0.22, 0.46, 0.74), vec3(0.28, 0.32, 0.58), u_done);
	vec3 sky_refl = mix(sky_hor, sky_zen, pow(refl_h, 0.50));

	// Shimmering honey-gold sun-glitter path dancing across wave slopes
	vec3 half_v = normalize(sun_d + view_dir);
	float spec_broad = pow(clamp(dot(wn, half_v), 0.0, 1.0), 56.0);
	float spec_sparkle = pow(clamp(dot(wn, half_v), 0.0, 1.0), 320.0);
	vec3 sun_glint_c = mix(vec3(1.00, 0.90, 0.66), vec3(1.00, 0.64, 0.36), u_done);

	// Crisp localized WHITECAPS on rolling wave crests (surging cleanly as u_gust hits 0.65..1.0!)
	float foam_pat = fbm(xz * 0.42 - flow * 0.58);
	float foam_lace = vnoise(xz * 1.45 - flow * 0.92);
	float gust_boost = 0.09 * u_gust + 0.11 * smoothstep(0.65, 1.0, u_gust);
	float crest_val = v_crest * 0.70 + foam_pat * 0.42;
	float crest_foam = smoothstep(0.80 - gust_boost, 0.96 - gust_boost * 0.5, crest_val)
		* smoothstep(0.38, 0.74, foam_lace + 0.18 * u_gust);

	// Foaming coastal surf line pulsing tightly along sea cliffs & sea stacks
	float surf_wave = 0.5 + 0.5 * sin(v_surf * 16.0 - u_time * 2.5 + foam_pat * 4.2);
	float cliff_foam = smoothstep(0.42, 0.88, v_surf * (0.78 + 0.42 * surf_wave) + (foam_pat - 0.50) * 0.34);
	float total_foam = clamp(max(crest_foam * 0.90, cliff_foam * 0.92), 0.0, 1.0);

	vec3 foam_col = mix(vec3(0.84, 0.90, 0.95), vec3(0.95, 0.80, 0.68), u_done * 0.65);

	vec3 surface = mix(water_col, sky_refl, clamp(fres * 0.46 + 0.05, 0.0, 0.50));
	surface = mix(surface, foam_col, total_foam);

	// Balanced PBR albedo + controlled analytical emission so deep azure NEVER clips to white!
	vec3 emission = surface * mix(0.30, 0.34, u_done)
		+ sun_glint_c * (spec_broad * 0.36 + spec_sparkle * 1.35) * (1.0 - total_foam * 0.80);

	// Gentle far-horizon azure-honey melt (starts far out at 76m so coastal bays stay deep cobalt-azure!)
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float fog_t = clamp((cam_dist - 76.0) / 104.0, 0.0, 1.0);
	fog_t = fog_t * fog_t * (3.0 - 2.0 * fog_t);
	vec3 hor_haze = mix(vec3(0.62, 0.72, 0.82), vec3(0.86, 0.56, 0.38), u_done);

	ALBEDO = mix(surface, hor_haze, fog_t * 0.68);
	ROUGHNESS = mix(0.16, 0.78, total_foam);
	METALLIC = mix(0.10, 0.02, total_foam);
	EMISSION = mix(emission, hor_haze * 0.34, fog_t * 0.56);
}
