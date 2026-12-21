shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Chapter XVIII (ch18_isle) — Pale Blue & Honey Sky Wash, High White Clouds, Autumn Sun & Drifting Mist.
// Pure luminous pale cerulean & warm honey palette with crisp sunlit high white clouds and silky
// drifting coastal/volcanic mist ribbons streaming toward -Z with u_gust (transforming into warm
// rose-apricot & golden dawn on u_done).
//
// COLOR.a mode encoding:
//   0.00..0.24  Panoramic pale-blue & warm-honey sky-horizon backdrop wash (soft feathered blend)
//   0.25..0.49  Delicate radiant honey autumn sun & warm dawn solar aureole
//   0.50..0.74  High wind-combed white clouds (COLOR.r = opacity, COLOR.g = honey rim, COLOR.b = seed)
//   0.75..1.00  Silky coastal & volcanic-foot mist ribbons streaming toward -Z with u_gust

uniform float u_time = 0.0;
uniform float u_gust = 0.0;
uniform float u_wind_dist = 0.0;
uniform float u_done = 0.0;

uniform vec3 u_sun_pos = vec3(52.0, 48.0, -96.0);
uniform vec3 u_day_horizon : source_color = vec3(0.98, 0.86, 0.62);
uniform vec3 u_day_mid : source_color = vec3(0.68, 0.84, 0.96);
uniform vec3 u_day_zenith : source_color = vec3(0.36, 0.64, 0.92);
uniform vec3 u_dawn_horizon : source_color = vec3(1.00, 0.62, 0.36);
uniform vec3 u_dawn_mid : source_color = vec3(0.96, 0.68, 0.58);
uniform vec3 u_dawn_zenith : source_color = vec3(0.36, 0.44, 0.74);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.13, 311.71));
	p += dot(p, p + 41.37);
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
		p = p * 2.04 + vec2(15.3, 8.7);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
}

void fragment() {
	float mode = COLOR.a;
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float far_fade = 1.0 - smoothstep(168.0, 179.5, cam_dist);

	if (mode < 0.25) {
		// --- Pure Pale-Blue & Honey Panoramic Sky Wash ---
		float elev = clamp(UV.y, 0.0, 1.0);
		vec3 hor = mix(u_day_horizon, u_dawn_horizon, u_done);
		vec3 mid = mix(u_day_mid, u_dawn_mid, u_done);
		vec3 zen = mix(u_day_zenith, u_dawn_zenith, u_done);

		vec3 sky_c = mix(hor, mid, smoothstep(0.04, 0.42, elev));
		sky_c = mix(sky_c, zen, smoothstep(0.36, 0.96, elev));

		float sun_d = length(v_world_pos - u_sun_pos);
		float sun_glow = exp(-sun_d * 0.015);
		sky_c += mix(vec3(0.24, 0.16, 0.06), vec3(0.42, 0.18, 0.07), u_done) * sun_glow;

		// Subtle high-altitude pearlescent cirrus wisps
		float wisp = fbm(vec2(UV.x * 9.0 + u_time * 0.005, elev * 4.0));
		sky_c = mix(sky_c, vec3(0.99, 0.99, 0.98), smoothstep(0.56, 0.84, wisp) * smoothstep(0.18, 0.74, elev) * 0.28);

		float edge_y = smoothstep(0.0, 0.07, elev) * (1.0 - smoothstep(0.86, 1.0, elev));
		float alpha = COLOR.r * edge_y * far_fade;
		if (alpha < 0.005) {
			discard;
		}
		ALBEDO = sky_c;
		ALPHA = clamp(alpha, 0.0, 0.88);
	} else if (mode < 0.50) {
		// --- Delicate Radiant Honey Sun & Warm Dawn Aureole ---
		vec2 d = (UV - vec2(0.5)) * 2.0;
		float r = length(d);
		if (r > 0.995) {
			discard;
		}
		float edge_fade = pow(1.0 - smoothstep(0.15, 0.98, r), 2.4);
		float disc = 1.0 - smoothstep(0.065, 0.105, r);
		float inner_halo = exp(-r * r * mix(22.0, 12.0, u_done));
		float outer_aureole = exp(-r * mix(3.8, 2.6, u_done)) * edge_fade;

		vec3 core_c = mix(vec3(1.00, 0.97, 0.86), vec3(1.00, 0.86, 0.62), u_done);
		vec3 halo_c = mix(vec3(1.00, 0.86, 0.56), vec3(1.00, 0.58, 0.30), u_done);

		vec3 col = halo_c * (outer_aureole * 0.85 + inner_halo * 1.15) + core_c * (disc * 1.85 + inner_halo * 0.55);
		float alpha = clamp((outer_aureole * 0.54 + inner_halo * 0.72 + disc * 0.92) * far_fade, 0.0, 0.92);
		if (alpha < 0.005) {
			discard;
		}
		ALBEDO = col;
		ALPHA = alpha;
	} else if (mode < 0.75) {
		// --- Crisp High Wind-Combed White Clouds (luminous ivory tops, pure pale-blue shadows!) ---
		float seed = COLOR.b * 43.0;
		float drift = u_time * 0.011 + u_wind_dist * 0.004;
		vec2 cuv = vec2(UV.x * 3.6 + drift + seed * 0.19, UV.y * 2.2 + seed * 0.11);
		float c1 = fbm(cuv);
		float c2 = fbm(cuv * 2.35 + vec2(-drift * 1.4, 1.3));
		float billow = c1 * 0.66 + c2 * 0.34;

		float edge_x = smoothstep(0.0, 0.22, UV.x) * (1.0 - smoothstep(0.78, 1.0, UV.x));
		float edge_y = smoothstep(0.0, 0.26, UV.y) * (1.0 - smoothstep(0.74, 1.0, UV.y));
		float density = smoothstep(0.36, 0.74, billow) * edge_x * edge_y;
		if (density < 0.006) {
			discard;
		}

		float sun_d = length(v_world_pos - u_sun_pos);
		float sun_prox = exp(-sun_d * 0.014);
		float top_lit = smoothstep(0.16, 0.80, UV.y * 0.68 + billow * 0.32);
		float thin_rim = smoothstep(0.30, 0.54, billow) * (1.0 - smoothstep(0.60, 0.86, billow));

		// Pure luminous pearl-white & clean pale-cerulean shadow bellies (zero muddy grey!)
		vec3 cloud_shadow = mix(vec3(0.76, 0.85, 0.95), vec3(0.88, 0.62, 0.62), u_done);
		vec3 cloud_bright = mix(vec3(1.00, 1.00, 0.99), vec3(1.00, 0.92, 0.82), u_done);
		vec3 cloud_honey = mix(vec3(1.00, 0.92, 0.72), vec3(1.00, 0.68, 0.40), u_done);

		vec3 col = mix(cloud_shadow, cloud_bright, top_lit);
		col = mix(col, cloud_honey, clamp((thin_rim * 0.68 + (1.0 - UV.y) * 0.32) * (0.30 + 0.85 * sun_prox) * COLOR.g, 0.0, 0.82));

		float alpha = density * COLOR.r * far_fade;
		ALBEDO = col;
		ALPHA = clamp(alpha, 0.0, 0.88);
	} else {
		// --- Silky Drifting Coastal & Volcanic-Foot Mist Ribbons (streams toward -Z with u_gust!) ---
		float seed = COLOR.b * 31.0;
		float scroll_u = u_wind_dist * 0.032 + u_time * 0.025;
		float m1 = fbm(vec2(UV.x * 3.8 + scroll_u + seed * 0.13, UV.y * 2.2 + seed * 0.09));
		float m2 = vnoise(vec2(UV.x * 9.5 + scroll_u * 1.6, UV.y * 4.5 - u_time * 0.06));
		float wisp = smoothstep(0.30, 0.82, m1 * 0.68 + m2 * 0.32);

		float edge_x = smoothstep(0.0, 0.24, UV.x) * (1.0 - smoothstep(0.76, 1.0, UV.x));
		float edge_y = smoothstep(0.0, 0.30, UV.y) * (1.0 - smoothstep(0.62, 1.0, UV.y));
		float near_fade = smoothstep(8.0, 22.0, cam_dist);

		vec3 mist_day = mix(vec3(0.86, 0.92, 0.98), vec3(0.98, 0.91, 0.78), COLOR.g);
		vec3 mist_dawn = mix(vec3(0.98, 0.76, 0.64), vec3(1.00, 0.80, 0.56), COLOR.g);
		vec3 col = mix(mist_day, mist_dawn, u_done);

		float gust_thin = mix(1.0, 0.82, smoothstep(0.65, 1.0, u_gust));
		float alpha = wisp * edge_x * edge_y * COLOR.r * gust_thin * near_fade * far_fade;
		if (alpha < 0.005) {
			discard;
		}
		ALBEDO = col;
		ALPHA = clamp(alpha, 0.0, 0.36);
	}
}
