shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Chapter XVIII (ch18_isle) — The Isle of Two Blades: Master Maritime Mountain Landscape Shader.
// Stratified volcanic coastal sea cliffs, organic snow-striped stratovolcano, golden autumn
// hillsides, gnarled cedar/maple trunks, dark timber curved-eave pagodas, weathered stone
// bastions & lanterns, wooden coastal boat hulls, and gust-billowing ribbed sails under a
// pale blue & honey autumn sky (shifting to warm rose-apricot & golden dawn on u_done).
//
// Material encoding (UV2.x):
//   0.00  Volcanic peak & stratified coastal basalt cliffs (organic snow-striped ridges on peak)
//   0.18  Autumn maritime hillside turf & mossy cliff terraces
//   0.36  Gnarled dark cedar & maple bark
//   0.52  Weathered dark-cedar pagoda timber & slate-charcoal curved roof tiles
//   0.68  Weathered volcanic ishigaki stone bastions, terraces & lanterns
//   0.82  Coastal boat hull cedar & deep muted vermilion lacquer accents
//   0.94  Gust-billowing ribbed canvas sails (billows toward -Z via COLOR.a)
//
// Emissive encoding (UV2.y):
//   0.00  Standard lit surface
//   0.35  Pagoda shoji screens (subtle warm amber by day, glowing golden sanctuary at dawn)
//   0.75  Cliffside stone beacon lanterns

uniform float u_time = 0.0;
uniform float u_gust = 0.0;
uniform float u_wind_dist = 0.0;
uniform float u_done = 0.0;

uniform vec3 u_sun_dir = vec3(0.32, 0.28, -0.905);
uniform vec3 u_day_horizon : source_color = vec3(0.95, 0.84, 0.64);
uniform vec3 u_day_zenith : source_color = vec3(0.50, 0.72, 0.92);
uniform vec3 u_dawn_horizon : source_color = vec3(1.00, 0.62, 0.36);
uniform vec3 u_dawn_zenith : source_color = vec3(0.42, 0.44, 0.72);
uniform vec3 u_sun_col_day : source_color = vec3(1.00, 0.90, 0.68);
uniform vec3 u_sun_col_dawn : source_color = vec3(1.00, 0.66, 0.38);

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying vec4 v_mat;

float hash21(vec2 p) {
	p = fract(p * vec2(127.34, 456.21));
	p += dot(p, p + 34.45);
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
		p = p * 2.04 + vec2(13.7, 7.9);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float wseed = hash21(floor(wp.xz * 0.14) + floor(wp.y * 0.12));
	v_mat = vec4(UV2.x, UV2.y, clamp(COLOR.a, 0.0, 1.0), wseed);

	// Gust-reactive billowing sails (mat >= 0.88, COLOR.a > 0.02), streaming toward -Z
	if (v_mat.x > 0.88 && v_mat.z > 0.02) {
		float flex = v_mat.z;
		float surge = smoothstep(0.62, 1.0, u_gust);
		float luff = sin(u_time * (3.2 + 3.0 * u_gust) + wp.y * 0.9 + wp.x * 0.45 + wseed * 19.0);
		float ripple = cos(u_time * (5.8 + 4.6 * u_gust) - wp.z * 0.8 + wp.y * 1.4);
		float billow = (0.45 + 0.90 * u_gust + 0.50 * surge) * flex;
		wp.z -= billow * 0.95 + (luff * 0.22 + ripple * 0.12) * flex * (0.55 + 0.85 * u_gust);
		wp.x += (luff * 0.26 + ripple * 0.14) * flex * (0.45 + 0.75 * u_gust);
		wp.y += abs(luff) * 0.08 * flex * u_gust;
		VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
	} else if (v_mat.x > 0.76 && v_mat.x <= 0.88 && v_mat.z > 0.04) {
		// Gentle maritime swell bobbing for coastal wooden boats
		float wave_p = u_time * 1.35 + wp.x * 0.09 + wp.z * 0.11;
		float bob = sin(wave_p) * (0.18 + 0.16 * u_gust);
		float rock = cos(wave_p * 1.15 + wseed * 6.0) * (0.10 + 0.12 * u_gust);
		wp.y += bob * v_mat.z;
		wp.x += rock * v_mat.z * 0.30;
		VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
	}

	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mat_id = clamp(v_mat.x, 0.0, 1.0);
	float em_id = clamp(v_mat.y, 0.0, 1.0);
	float aux = clamp(v_mat.z, 0.0, 1.0);
	float seed = v_mat.w;

	vec3 wn = normalize(v_world_nrm);
	vec3 awn = abs(wn);
	vec2 tri = awn.y > 0.68 ? v_world_pos.xz : (awn.x > awn.z ? v_world_pos.zy : v_world_pos.xy);

	float n_big = fbm(tri * 0.075 + vec2(1.7, 3.1));
	float n_med = fbm(tri * 0.28 + vec2(5.9, 2.3));
	float n_fin = vnoise(tri * 1.45 + vec2(8.3, 4.1));

	vec3 base_col = COLOR.rgb;
	float rough = 0.86;
	float metal = 0.04;
	float snow_mask = 0.0;

	if (mat_id < 0.09) {
		// 0.00: Stratified volcanic coastal sea-cliff basalt & snow-striped volcanic massif
		// Horizontal & gently tilted sedimentary/lava basalt ledges (organic rock, never cartoon stripes!)
		float ledge_y = v_world_pos.y * 0.48 + n_big * 3.4 + sin(v_world_pos.x * 0.045 + v_world_pos.z * 0.04) * 1.2;
		float strata = 0.5 + 0.5 * sin(ledge_y * 2.2) * (0.65 + 0.35 * sin(ledge_y * 5.1));
		float crevice = smoothstep(0.24, 0.66, n_med * 0.65 + n_fin * 0.35);

		vec3 rock_dark = base_col * 0.62;
		vec3 rock_warm = base_col * vec3(1.18, 1.08, 0.96);
		vec3 rock = mix(rock_dark, rock_warm, strata * 0.55 + n_big * 0.45);
		rock *= mix(0.76, 1.08, crevice);

		// Dark wet sea-spray tide-line right above ocean surface (SEA_Y = -5.8)
		float wet_band = 1.0 - smoothstep(-5.5, -1.8, v_world_pos.y + n_med * 1.2);
		rock *= mix(1.0, 0.42, wet_band);

		// Lush golden-olive & autumn russet cliff-shelf grass/moss on upward-facing cliff ledges
		float shelf_moss = smoothstep(0.46, 0.80, wn.y)
			* smoothstep(0.30, 0.74, n_big)
			* smoothstep(-1.5, 2.5, v_world_pos.y)
			* (1.0 - smoothstep(16.0, 26.0, v_world_pos.y));
		vec3 moss_c = mix(vec3(0.32, 0.28, 0.11), vec3(0.46, 0.24, 0.10), n_med);
		rock = mix(rock, moss_c, shelf_moss * 0.68);

		// Iconic ORGANIC SNOW-STRIPED VOLCANIC PEAK (northern volcanic massif z < -76!)
		float north_volcano = smoothstep(-74.0, -83.0, v_world_pos.z);
		// Domain-warped organic ravines & radial volcanic gullies (meandering snow ribbons!)
		vec2 v_rel = v_world_pos.xz - vec2(2.0, -104.0);
		float v_ang = atan(v_rel.y, v_rel.x);
		float warp = (fbm(v_world_pos.xy * 0.055 + vec2(3.1, 7.4)) - 0.5) * 0.36;
		float ravine1 = 0.5 + 0.5 * sin((v_ang + warp) * 14.0 + v_world_pos.y * 0.045);
		float ravine2 = 0.5 + 0.5 * sin((v_ang - warp * 0.8) * 26.0 - v_world_pos.y * 0.06);
		float snow_chute = clamp(ravine1 * 0.58 + ravine2 * 0.26 + aux * 0.34 + (n_med - 0.5) * 0.28, 0.0, 1.0);

		// Rich volcanic dark obsidian/charcoal contrast against luminous wind-packed snow stripes!
		vec3 lava_rock = mix(vec3(0.11, 0.12, 0.16), vec3(0.22, 0.21, 0.25), strata * 0.5 + n_big * 0.5);
		rock = mix(rock, lava_rock, north_volcano * smoothstep(8.0, 22.0, v_world_pos.y));

		// Lower jagged snow fingers descend into ravines down to y ~ 15; upper cap blankets above y ~ 36
		float alt_stripe = smoothstep(13.0, 28.0, v_world_pos.y + (n_big - 0.5) * 9.0);
		float alt_cap = smoothstep(35.0, 48.0, v_world_pos.y + (n_big - 0.5) * 7.0);
		float stripe_snow = smoothstep(0.48, 0.70, snow_chute) * alt_stripe;
		float cap_snow = smoothstep(0.26, 0.62, snow_chute + 0.22) * alt_cap;
		snow_mask = clamp(max(stripe_snow, cap_snow), 0.0, 1.0) * north_volcano;

		vec3 snow_col = mix(vec3(0.88, 0.92, 0.98), vec3(0.98, 0.90, 0.86), u_done * 0.65);
		snow_col *= (0.94 + 0.08 * n_fin);

		base_col = mix(rock, snow_col, snow_mask);
		rough = mix(mix(0.88, 0.26, wet_band), 0.48, snow_mask);
		metal = mix(0.04, 0.02, snow_mask);
	} else if (mat_id < 0.27) {
		// 0.18: Sweeping golden autumn hillside turf & fallen red maple leaf drift
		float wave_n = fbm(v_world_pos.xz * 0.18 + vec2(0.0, u_wind_dist * 0.12));
		float leaf_drift = smoothstep(0.50, 0.78, n_big);
		vec3 gold_turf = base_col * (0.76 + 0.34 * wave_n);
		vec3 fallen_red = vec3(0.46, 0.13, 0.07) * (0.80 + 0.28 * n_med);
		base_col = mix(gold_turf, fallen_red, leaf_drift * 0.46);
		rough = 0.88;
		metal = 0.01;
	} else if (mat_id < 0.44) {
		// 0.36: Gnarled dark cedar & Japanese maple bark
		float bark_grain = 0.5 + 0.5 * sin(tri.x * 8.0 + n_med * 4.0 + tri.y * 1.2);
		base_col = base_col * (0.64 + 0.40 * bark_grain) * (0.85 + 0.22 * n_fin);
		rough = 0.92;
		metal = 0.02;
	} else if (mat_id < 0.60) {
		// 0.52: Weathered dark-cedar pagoda timber & slate-charcoal curved roof tiles
		float tile_y = fract(tri.y * 2.4);
		float tile_x = fract(tri.x * 1.8);
		float flute = 0.80 + 0.20 * sin(tile_x * 6.283185) * smoothstep(0.0, 0.22, tile_y);
		base_col = base_col * flute * (0.82 + 0.24 * n_med);
		rough = mix(0.48, 0.76, n_fin);
		metal = 0.08;
	} else if (mat_id < 0.75) {
		// 0.68: Weathered volcanic ishigaki stone bastions & coastal lanterns
		float row = floor(tri.y * 1.25);
		float bx = fract(tri.x * 0.62 + mod(row, 2.0) * 0.5);
		float by = fract(tri.y * 1.25);
		float mortar = smoothstep(0.04, 0.09, bx) * smoothstep(0.04, 0.09, 1.0 - bx)
			* smoothstep(0.05, 0.11, by) * smoothstep(0.05, 0.11, 1.0 - by);
		float moss = smoothstep(0.50, 0.82, wn.y) * smoothstep(0.42, 0.76, n_med) * 0.42;
		vec3 st = base_col * (0.74 + 0.28 * n_med) * mix(0.58, 1.06, mortar);
		base_col = mix(st, vec3(0.22, 0.25, 0.12), moss);
		rough = 0.86;
		metal = 0.04;
	} else if (mat_id < 0.88) {
		// 0.82: Coastal wooden boat hull & muted deep vermilion timber
		float plank = 0.84 + 0.16 * smoothstep(0.05, 0.14, fract(tri.y * 3.0));
		base_col = base_col * plank * (0.86 + 0.20 * n_fin);
		rough = 0.66;
		metal = 0.05;
	} else {
		// 0.94: Sun-bleached ribbed maritime sails
		float batten = smoothstep(0.04, 0.11, fract(UV.y * 6.0));
		float weave = 0.92 + 0.08 * sin(UV.x * 48.0) * sin(UV.y * 48.0);
		base_col = base_col * weave * mix(0.66, 1.04, batten);
		rough = 0.82;
		metal = 0.01;
	}

	// --- Analytical Pale-Blue & Honey Autumn Lighting (Warm Rose-Gold Alpenglow Dawn on u_done) ---
	vec3 sun_d = normalize(u_sun_dir);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = clamp(dot(wn, view_dir), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.8);

	float ndl = clamp(dot(wn, sun_d), 0.0, 1.0);
	float wrap_sun = clamp((dot(wn, sun_d) + 0.22) / 1.22, 0.0, 1.0);
	float back_sun = pow(clamp(dot(-view_dir, sun_d), 0.0, 1.0), 2.4);

	// Crisp cool pale-blue sky shadow fill vs warm honey-gold sun key (strong sculptural relief!)
	vec3 sky_low = mix(vec3(0.24, 0.26, 0.30), vec3(0.36, 0.22, 0.24), u_done);
	vec3 sky_high = mix(vec3(0.18, 0.34, 0.56), vec3(0.24, 0.24, 0.46), u_done);
	vec3 sky_fill = mix(sky_low, sky_high, clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));

	vec3 sun_col = mix(u_sun_col_day, u_sun_col_dawn, u_done);
	float alpenglow = snow_mask * smoothstep(20.0, 48.0, v_world_pos.y);
	vec3 snow_sun = mix(vec3(1.00, 0.95, 0.84), vec3(1.00, 0.62, 0.42), u_done * 0.88);
	vec3 effective_sun = mix(sun_col, snow_sun, alpenglow);

	float is_sail = step(0.88, mat_id);
	float sail_trans = is_sail * (0.24 + 0.52 * back_sun);

	float rim_str = fres * (0.24 + 0.54 * wrap_sun) * (0.50 + 0.50 * back_sun);
	vec3 direct_lit = effective_sun * (ndl * mix(0.68, 0.88, u_done) + pow(wrap_sun, 1.8) * 0.20);

	vec3 emission = base_col * (sky_fill * mix(0.44, 0.46, u_done) + direct_lit)
		+ effective_sun * (rim_str * (0.18 + 0.42 * snow_mask) + sail_trans * 0.48);

	// Emissive architectural accents: warm pagoda shoji screens & cliffside stone lanterns
	if (em_id > 0.20 && em_id < 0.55) {
		float flick = 0.94 + 0.06 * sin(u_time * 2.4 + seed * 29.0);
		vec3 shoji_c = mix(vec3(0.95, 0.68, 0.32), vec3(1.00, 0.74, 0.34), u_done);
		float power = mix(0.32, 1.75, u_done) * flick;
		base_col = mix(base_col, shoji_c * 0.70, 0.55);
		emission += shoji_c * power;
	} else if (em_id >= 0.55) {
		float flick = 0.88 + 0.12 * sin(u_time * 6.5 + seed * 41.0 + v_world_pos.x * 0.5);
		vec3 lan_c = mix(vec3(1.00, 0.66, 0.26), vec3(1.00, 0.76, 0.36), u_done);
		float power = mix(1.25, 2.35, u_done) * flick;
		base_col = lan_c * 0.55;
		emission += lan_c * power;
	}

	// --- Layered Pale-Blue & Honey Maritime Aerial Perspective ---
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float fog_t = clamp((cam_dist - 42.0) / 148.0, 0.0, 1.0);
	fog_t = fog_t * fog_t * (3.0 - 2.0 * fog_t) * mix(0.46, 0.42, u_done);
	// Keep the snow-striped volcanic massif crisp & dramatic through coastal mist!
	fog_t *= (1.0 - snow_mask * 0.42);

	float h_mix = clamp((v_world_pos.y + 8.0) / 68.0, 0.0, 1.0);
	vec3 hor_col = mix(u_day_horizon, u_dawn_horizon, u_done);
	vec3 zen_col = mix(u_day_zenith, u_dawn_zenith, u_done);
	vec3 atm_col = mix(hor_col, zen_col, pow(h_mix, 0.70));
	float sun_scat = pow(clamp(dot(-view_dir, sun_d), 0.0, 1.0), 3.2);
	atm_col += mix(vec3(0.26, 0.20, 0.08), vec3(0.48, 0.22, 0.09), u_done) * sun_scat * 0.58;

	ALBEDO = mix(base_col, atm_col, fog_t * 0.62);
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = mix(emission, atm_col * 0.54, fog_t * 0.48);
}
