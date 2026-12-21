shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Chapter XVII (ch17_briars) — Copper Dusk Eclipsed Sun Corona & Storm-Lit Mountain Cloud Veils.
// COLOR.a < 0.50:  Eclipsed Sun Disc, Molten Copper Corona, Solar Prominences & Dusk Aureole
//                  (transitions on u_done into a breaking golden-amber diamond-ring dawn!)
// COLOR.a >= 0.50: Layered Storm-Lit Cloud Veils drifting across the crags
//                  (COLOR.r = opacity scale, COLOR.g = copper rim weight, COLOR.b = cloud seed)

uniform float u_time = 0.0;
uniform float u_done = 0.0;
uniform float u_storm_flash = 0.0;

uniform vec3 u_sun_pos = vec3(0.0, 56.0, -114.0);
uniform vec3 u_copper_core : source_color = vec3(1.00, 0.58, 0.22);
uniform vec3 u_copper_outer : source_color = vec3(0.88, 0.26, 0.08);
uniform vec3 u_gold_core : source_color = vec3(1.00, 0.90, 0.62);
uniform vec3 u_cloud_dark : source_color = vec3(0.055, 0.052, 0.088);
uniform vec3 u_cloud_done : source_color = vec3(0.22, 0.17, 0.20);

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
		p = p * 2.04 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
}

void fragment() {
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float far_fade = 1.0 - smoothstep(156.0, 178.0, cam_dist);

	if (COLOR.a < 0.50) {
		// --- Monumental Copper Dusk Eclipsed Sun & Breaking Golden Corona ---
		vec2 d = (UV - vec2(0.5)) * 2.0;
		float r = length(d);
		if (r > 0.995) {
			discard;
		}
		float ang = atan(d.y, d.x);

		// Swirling solar corona filaments & prominence tongues
		float n_rad1 = fbm(vec2(ang * 3.2 + u_time * 0.12, r * 5.2 - u_time * 0.18));
		float n_rad2 = vnoise(vec2(ang * 9.0 - u_time * 0.22, r * 9.0 - u_time * 0.34));
		float rays = 0.72 + 0.28 * sin(ang * 14.0 + n_rad1 * 4.2 + u_time * 0.35);
		float flare_wisp = (n_rad1 * 0.65 + n_rad2 * 0.35) * rays;

		// Sun disc radius = 0.255; dark occluder shifts & shrinks slightly when briars_done -> 1!
		float sun_r = 0.255;
		vec2 occ_off = vec2(-0.085, 0.055) * u_done;
		float occ_r = mix(0.244, 0.198, u_done);
		float r_occ = length(d - occ_off);

		// Obsidian eclipsing moon body (slightly dark copper-ash texture on limb)
		float occ_mask = 1.0 - smoothstep(occ_r - 0.014, occ_r + 0.012, r_occ);
		float occ_limb = smoothstep(occ_r - 0.045, occ_r, r_occ) * occ_mask;

		// Exposed bright solar crescent when eclipse begins to break (u_done > 0)
		float sun_disc = 1.0 - smoothstep(sun_r - 0.012, sun_r + 0.015, r);
		float crescent = sun_disc * (1.0 - occ_mask);

		// Tight blazing inner corona ring right around the eclipsed sun edge
		float ring_dist = abs(r - sun_r);
		float corona_ring = exp(-ring_dist * ring_dist * mix(165.0, 95.0, u_done)) * (0.78 + 0.42 * flare_wisp);
		// Outward licking prominence corona tongues
		float prom_band = exp(-max(r - sun_r, 0.0) * mix(5.8, 4.2, u_done)) * smoothstep(sun_r - 0.04, sun_r + 0.02, r);
		float prominences = prom_band * smoothstep(0.32, 0.88, flare_wisp) * (0.85 + 0.55 * u_done);

		// Asymmetric diamond-ring flare on the lower-right rim (intensifies strongly on briars_done)
		vec2 diamond_dir = normalize(vec2(0.76, -0.65));
		float dia_align = pow(clamp(dot(normalize(d + vec2(0.0001)), diamond_dir), 0.0, 1.0), 8.0);
		float dia_ring = exp(-pow(r - sun_r, 2.0) * 140.0) * dia_align * mix(0.38, 1.55, u_done);

		// Broad atmospheric copper-dusk aureole fading cleanly to 0 before quad edge
		float edge_fade = pow(1.0 - smoothstep(0.24, 0.98, r), 2.15);
		float aureole = exp(-r * mix(3.1, 2.35, u_done)) * edge_fade * (0.72 + 0.28 * n_rad1);

		vec3 c_inner = mix(u_copper_core, u_gold_core, u_done * 0.78);
		vec3 c_outer = mix(u_copper_outer, vec3(0.98, 0.56, 0.20), u_done * 0.75);
		vec3 c_obsidian = mix(vec3(0.018, 0.014, 0.022), vec3(0.055, 0.038, 0.045), occ_limb);

		vec3 glow = c_outer * (aureole * 1.15 + prominences * 1.25)
			+ c_inner * (corona_ring * 2.15 + dia_ring * 1.80 + crescent * 2.85);

		// Dark obsidian core occludes the sky behind it while blazing corona rims surround it
		vec3 final_col = mix(glow, c_obsidian + c_inner * occ_limb * 0.35, occ_mask * 0.94);
		float glow_alpha = clamp(aureole * 0.82 + prominences * 0.78 + corona_ring * 0.95 + crescent + dia_ring, 0.0, 1.0);
		float alpha = max(occ_mask * 0.96, glow_alpha) * edge_fade * far_fade;
		// Keep eclipse core solid even near center where edge_fade is 1.0
		alpha = max(alpha, occ_mask * 0.96 * far_fade);

		if (alpha < 0.005) {
			discard;
		}
		ALBEDO = final_col;
		ALPHA = clamp(alpha, 0.0, 0.98);
	} else {
		// --- Layered Storm-Lit Mountain Cloud Veils ---
		float seed = COLOR.b * 37.0;
		float drift_spd = mix(0.018, 0.010, u_done);
		vec2 cuv = vec2(UV.x * 3.6 + u_time * drift_spd + seed * 0.17, UV.y * 2.2 + seed * 0.09);

		float cloud1 = fbm(cuv);
		float cloud2 = fbm(cuv * 2.1 - vec2(u_time * drift_spd * 1.6, 0.4));
		float billow = cloud1 * 0.68 + cloud2 * 0.32;

		// Soft organic cloud silhouette fading cleanly at all 4 edges
		float edge_x = smoothstep(0.0, 0.22, UV.x) * (1.0 - smoothstep(0.78, 1.0, UV.x));
		float edge_y = smoothstep(0.0, 0.28, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y));
		float density = smoothstep(mix(0.36, 0.44, u_done), 0.78, billow) * edge_x * edge_y;
		if (density < 0.006) {
			discard;
		}

		// Silver-lining copper rim facing the eclipsed sun position!
		float sun_d = length(v_world_pos - u_sun_pos);
		float sun_prox = exp(-sun_d * 0.016);
		float thin_edge = smoothstep(0.28, 0.56, billow) * (1.0 - smoothstep(0.58, 0.84, billow));
		float rim = (thin_edge * 0.82 + (1.0 - UV.y) * 0.26) * (0.45 + 0.95 * sun_prox) * COLOR.g;

		// Subtle storm-lightning illumination deep inside thunderheads before briars_done
		float bolt_patch = smoothstep(0.58, 0.84, cloud2) * u_storm_flash * (1.0 - u_done);

		vec3 core_col = mix(u_cloud_dark, u_cloud_done, u_done);
		vec3 rim_col = mix(vec3(0.96, 0.40, 0.14), vec3(1.00, 0.78, 0.44), u_done * 0.78);
		vec3 col = mix(core_col, rim_col, clamp(rim, 0.0, 0.92));
		col += vec3(0.92, 0.66, 0.46) * bolt_patch * 0.78;
		col += mix(vec3(0.32, 0.12, 0.05), vec3(0.45, 0.28, 0.12), u_done) * sun_prox * 0.55;

		float alpha = density * COLOR.r * mix(0.76, 0.52, u_done) * far_fade;
		ALBEDO = col;
		ALPHA = clamp(alpha, 0.0, 0.82);
	}
}
