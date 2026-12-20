shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Chapter XV (ch15_watch) — Wind-Whipped Pale Airborne Fabric Banners, Laundry Lines & Edict Streamers.
// UV.y = 0.0 at pinned top rod/rope -> 1.0 at free tattered hem.
// UV.x = across cloth width [0..1].
// COLOR.rgb = pale weathered linen / parchment / curfew-stripe tint.
// COLOR.a   = cloth phase & wind exposure seed [0..1].

uniform float u_time = 0.0;
uniform float u_curfew = 0.0;
uniform float u_verdict = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying float v_seed;
varying float v_flutter;

float hash21(vec2 p) {
	p = fract(p * vec2(91.7, 263.3));
	p += dot(p, p + 29.17);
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
	v_seed = COLOR.a;
	float pin = clamp(UV.y, 0.0, 1.0);
	float wind_pin = pin * pin;

	// Traveling blue-hour industrial gust waves propagating down the fabric
	float spd = 2.4 + v_seed * 1.4 + u_curfew * 0.9;
	float w1 = sin(u_time * spd - UV.y * 5.2 + UV.x * 2.4 + v_seed * 19.0);
	float w2 = sin(u_time * (spd * 1.85) - UV.y * 10.5 - UV.x * 4.8 + v_seed * 31.0);
	float gust = 0.65 + 0.35 * sin(u_time * 0.72 + v_seed * 13.0);

	float disp_n = (w1 * 0.44 + w2 * 0.16) * wind_pin * gust;
	float billow_x = (0.38 + 0.24 * gust) * wind_pin;

	vec3 local_p = VERTEX;
	local_p += NORMAL * disp_n;
	local_p.x += billow_x * (0.45 + 0.55 * w1);
	local_p.y += abs(w1) * 0.10 * wind_pin;

	VERTEX = local_p;
	v_flutter = w1 * 0.5 + 0.5;
	v_world_pos = (MODEL_MATRIX * vec4(local_p, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Tattered frayed lower hem silhouette
	float fray_noise = vnoise(vec2(UV.x * 14.0 + v_seed * 11.0, 2.3));
	float hem_cut = 1.0 - (0.04 + 0.14 * fray_noise);
	if (UV.y > hem_cut) {
		discard;
	}
	// Occasional small weathered slit near bottom edge
	float slit = vnoise(vec2(UV.x * 22.0 + v_seed * 7.0, UV.y * 6.0));
	if (UV.y > 0.76 && slit > 0.86) {
		discard;
	}

	// Woven pale linen fibers + soot-weathered bottom edge + subtle civic watch stripe
	float weave_x = 0.5 + 0.5 * sin(UV.x * 95.0);
	float weave_y = 0.5 + 0.5 * sin(UV.y * 130.0);
	float weave = 0.90 + 0.10 * (weave_x * 0.5 + weave_y * 0.5);
	float grunge = vnoise(UV * vec2(5.5, 9.0) + v_seed * 5.0);
	float soot_hem = smoothstep(0.55, 0.98, UV.y) * (0.28 + 0.24 * grunge);

	// Faint dark-indigo & ochre surveillance band near top quarter on long banners
	float band = smoothstep(0.16, 0.19, UV.y) * (1.0 - smoothstep(0.24, 0.27, UV.y))
		* step(0.42, v_seed);
	vec3 linen = COLOR.rgb * weave * (0.86 + 0.18 * grunge) * (1.0 - soot_hem);
	linen = mix(linen, vec3(0.14, 0.19, 0.28), band * 0.65);

	// Translucent backlit blue-hour sky glow & warm streetlamp catch
	vec3 wn = normalize(v_world_nrm);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float rim = pow(1.0 - abs(dot(wn, view_dir)), 2.0);
	float gas_catch = exp(-pow((v_world_pos.y - 16.0) / 14.0, 2.0));

	vec3 sky_back = vec3(0.32, 0.48, 0.68) * (0.24 + 0.34 * rim + 0.14 * v_flutter);
	vec3 warm_catch = vec3(0.98, 0.68, 0.34) * (0.14 * gas_catch + 0.18 * u_verdict);

	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float fog_t = clamp((cam_dist - 32.0) / 148.0, 0.0, 1.0) * 0.45;
	vec3 atm = vec3(0.14, 0.22, 0.33);

	ALBEDO = mix(linen, atm, fog_t);
	ROUGHNESS = 0.86;
	METALLIC = 0.0;
	EMISSION = (linen * (sky_back + warm_catch)) * (1.0 - fog_t * 0.5) + atm * (fog_t * 0.22);
}
