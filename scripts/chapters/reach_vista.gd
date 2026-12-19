extends RefCounted

## Chapter VIII, The Grey Reach (ch8_reach): STALKER-inspired melancholic wet lowland
## panorama outside the walled city, rendered in dark medieval-industrial gaslamp fantasy.
##
## Features:
##   - 360-degree wet lowland basin, dark rain-rippled fen water, peat mudbanks & distant ridges.
##   - Monumental broken Gothic-industrial stone aqueduct spanning the northern fen with a
##     colossal collapsed center gap, tumbled masonry stumps, leakage waterfalls & sentinel lamps.
##   - Tall dead forest (~260 batched skeletal spires, split bog-oaks & drowned snags) + outer reeds.
##   - 10 rusting skeletal lattice signal towers with sagging catenary wires, snapped cables,
##     semaphore arms, corona-arcing insulators & phase-reactive gaslamp warning beacons.
##   - Distant walled medieval-industrial city skyline (curtain walls, cathedral spire, factory
##     chimneys with drifting smoke, gasometer & warm gaslamp window slits).
##   - Looming northern storm front with rolling thunderheads, rain curtains & internal lightning.
##   - Dramatic eerie sky anomaly ("The Grey Crown") high above the northern aqueduct gap:
##     vortex halo, dark void-eye rift, counter-rotating fractured shard rings & descending
##     ionized sky-curtains reacting vividly to "calm", "warning", and "storm".
##   - Non-obstructing camera-wrapping rain streaks and shifting ash/cinder motes within & around
##     the playable rectangle.
##
## Contract:
##   - Strictly non-colliding scenery: zero colliders, zero Light3D, zero WorldEnvironment edits.
##   - Playable rectangle: x[-52..52], z[-65..55], y=0. All solid vista geometry and zone AABBs
##     remain strictly outside this rectangle; only non-obstructing rain & ash enter it.
##   - Public API:
##       static func build(game, root: Node3D, st: Dictionary) -> void
##       static func step(game, st: Dictionary, delta: float, phase: String = "calm") -> void

const VISTA_SHADER := preload("res://shaders/reach_vista.gdshader")
const META := "reach_vista"

# Strict playable rectangle bounds (solid vista stays outside with safety margin).
const PLAY_MIN_X := -52.0
const PLAY_MAX_X := 52.0
const PLAY_MIN_Z := -65.0
const PLAY_MAX_Z := 55.0
const SAFE_MIN_X := -53.8
const SAFE_MAX_X := 53.8
const SAFE_MIN_Z := -66.8
const SAFE_MAX_Z := 56.8

# Material archetypes encoded in INSTANCE_CUSTOM.x / UV2.x
const MAT_PEAT := 0.00
const MAT_BARK := 0.20
const MAT_STONE := 0.40
const MAT_IRON := 0.65
const MAT_PATINA := 0.85
const MAT_WIRE := 1.00

# Emissive modes encoded in INSTANCE_CUSTOM.y / UV2.y
const EM_NONE := 0.00
const EM_WINDOWS := 0.30
const EM_BEACON := 0.60
const EM_CORONA := 0.90

# Sky anomaly anchor (high north-center, strictly z < -66.8 and < 168m from any playable corner).
const ANOMALY_POS := Vector3(0.0, 56.0, -93.0)


# --- Specialized Inline Shaders (Cached Statically) -------------------------

const FEN_WATER_SHADER_CODE := """shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform float u_time = 0.0;
uniform float u_warning = 0.0;
uniform float u_storm = 0.0;
uniform float u_flash = 0.0;
uniform vec2 u_wind_dir = vec2(0.76, 0.65);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float rain_ring_layer(vec2 uv, float t, float scale) {
	vec2 g = uv * scale;
	vec2 cell = floor(g);
	vec2 f = fract(g) - 0.5;
	float rnd = hash21(cell);
	vec2 center = (vec2(hash21(cell + 13.7), hash21(cell + 29.1)) - 0.5) * 0.45;
	float age = fract(t * (0.55 + rnd * 0.45) + rnd * 6.3);
	float d = length(f - center);
	float rad = age * 0.42;
	float ring = exp(-pow((d - rad) * 28.0, 2.0)) * (1.0 - age) * smoothstep(0.0, 0.08, age);
	return ring * step(0.32, rnd);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wdir = normalize(u_wind_dir);
	float wind_spd = 0.25 + u_warning * 0.35 + u_storm * 0.65;
	vec2 p = v_world_pos.xz;

	float w1 = noise2(p * 0.16 + wdir * (u_time * wind_spd * 0.65));
	float w2 = noise2(p * 0.48 - wdir.yx * (u_time * wind_spd * 0.45) + vec2(4.2, 1.7));
	float ripples = w1 * 0.6 + w2 * 0.4;

	float r1 = rain_ring_layer(p, u_time * (0.9 + u_storm * 0.7), 0.38);
	float r2 = rain_ring_layer(p + vec2(7.3, 3.1), u_time * (1.1 + u_storm * 0.8), 0.62);
	float rain_rings = (r1 + r2 * (0.45 + 0.55 * u_warning + 0.45 * u_storm)) * (0.45 + u_warning * 0.35 + u_storm * 0.55);

	// Dark melancholic peat-fen mirror base.
	vec3 deep_col = mix(vec3(0.032, 0.044, 0.048), vec3(0.025, 0.030, 0.042), u_warning);
	deep_col = mix(deep_col, vec3(0.020, 0.022, 0.034), u_storm);

	// Subtle sky & anomaly reflection streak across the northern water.
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - clamp(view_dir.y, 0.0, 1.0), 3.0);
	float north_band = exp(-abs(v_world_pos.x) * 0.022) * smoothstep(20.0, -95.0, v_world_pos.z);

	vec3 sky_refl = mix(vec3(0.14, 0.19, 0.20), vec3(0.16, 0.15, 0.21), u_warning);
	sky_refl = mix(sky_refl, vec3(0.14, 0.12, 0.20), u_storm);

	vec3 anom_refl = mix(vec3(0.24, 0.46, 0.42), vec3(0.60, 0.38, 0.54), u_warning);
	anom_refl = mix(anom_refl, vec3(0.76, 0.24, 0.52), u_storm);
	float anom_shimmer = north_band * (0.20 + u_warning * 0.22 + u_storm * 0.34 + u_flash * 0.65)
		* (0.72 + 0.28 * sin(p.x * 0.35 + u_time * 2.2 + ripples * 5.0));

	vec3 col = mix(deep_col, sky_refl, fresnel * 0.58 + ripples * 0.16);
	col += vec3(0.22, 0.26, 0.28) * rain_rings * (0.35 + 0.45 * fresnel);
	col += anom_refl * anom_shimmer * 0.55;
	col += vec3(0.55, 0.62, 0.78) * u_flash * (0.14 + 0.32 * fresnel);

	// Distance horizon mist blend harmonizing with chapter fog.
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float haze = clamp(smoothstep(52.0, 162.0, cam_dist) * (0.46 + u_storm * 0.10), 0.0, 0.68);
	vec3 mist = mix(vec3(0.30, 0.34, 0.32), vec3(0.24, 0.25, 0.28), u_warning);
	mist = mix(mist, vec3(0.16, 0.17, 0.22), u_storm);
	mist += anom_refl * clamp(-v_world_pos.z / 110.0, 0.0, 1.0) * (0.06 + u_storm * 0.16 + u_flash * 0.35);

	ALBEDO = mix(col, mist, haze);
	METALLIC = 0.14 * (1.0 - haze * 0.8);
	ROUGHNESS = clamp(0.16 + ripples * 0.14 + rain_rings * 0.22 + haze * 0.72, 0.12, 0.92);
	SPECULAR = 0.78;
	EMISSION = (anom_refl * anom_shimmer * 0.42 + vec3(0.32, 0.38, 0.48) * u_flash * fresnel * 0.35) * (1.0 - haze * 0.4)
		+ mist * haze * 0.18;
}
"""

const AQUEDUCT_LEAK_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float u_time = 0.0;
uniform float u_warning = 0.0;
uniform float u_storm = 0.0;
uniform float u_flash = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	float speed = 1.6 + u_warning * 0.7 + u_storm * 1.3;
	vec2 uv = vec2(UV.x * 5.0, UV.y * 8.0 - u_time * speed);
	float n = noise2(uv) * 0.65 + noise2(uv * 2.3 + vec2(1.4, -u_time * speed * 0.7)) * 0.35;
	float strand = smoothstep(0.28, 0.82, n);
	float edge = smoothstep(0.0, 0.18, UV.x) * (1.0 - smoothstep(0.82, 1.0, UV.x))
		* smoothstep(0.0, 0.08, UV.y) * (1.0 - smoothstep(0.74, 1.0, UV.y));
	vec3 col = mix(vec3(0.24, 0.30, 0.32), vec3(0.42, 0.48, 0.52), strand);
	col += vec3(0.35, 0.40, 0.52) * u_flash * 0.5;
	ALBEDO = col;
	ALPHA = clamp(edge * (0.20 + strand * 0.34) * (0.85 + u_storm * 0.35), 0.0, 0.62);
}
"""

const STORM_FRONT_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float u_time = 0.0;
uniform float u_warning = 0.0;
uniform float u_storm = 0.0;
uniform float u_flash = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.13, 311.71));
	p += dot(p, p + 41.37);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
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
		v += a * noise2(p);
		p = p * 2.04 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// COLOR.r < 0.5 => billowing thunderhead deck; COLOR.r >= 0.5 => descending rain curtain veil.
	float is_curtain = step(0.5, COLOR.r);
	float layer_seed = COLOR.g;

	float drift = u_time * (0.018 + u_warning * 0.022 + u_storm * 0.048);
	float edge_x = smoothstep(0.0, 0.16, UV.x) * (1.0 - smoothstep(0.84, 1.0, UV.x));
	float edge_y = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.76, 1.0, UV.y));

	if (is_curtain < 0.5) {
		vec2 q = vec2(UV.x * 5.2 + drift + layer_seed * 3.1, UV.y * 2.6 - drift * 0.25);
		float n = fbm(q);
		float n2 = fbm(q * 1.9 + vec2(n * 1.2, -u_time * 0.02));
		float density = smoothstep(0.28 - u_storm * 0.10, 0.78, n * 0.65 + n2 * 0.35);

		// Storm cloud coloration: cold melancholic slate -> bruised violet -> dark storm anvil.
		vec3 cloud_calm = mix(vec3(0.08, 0.105, 0.125), vec3(0.18, 0.22, 0.24), n2);
		vec3 cloud_warn = mix(vec3(0.065, 0.068, 0.105), vec3(0.17, 0.15, 0.21), n2);
		vec3 cloud_storm = mix(vec3(0.040, 0.038, 0.068), vec3(0.14, 0.10, 0.17), n2);
		vec3 col = mix(cloud_calm, cloud_warn, u_warning);
		col = mix(col, cloud_storm, u_storm);

		// Underbelly glow from northern anomaly + internal sheet lightning pockets.
		float anom_prox = exp(-length((v_world_pos - vec3(0.0, 56.0, -93.0)) * vec3(0.020, 0.032, 0.020)));
		vec3 anom_col = mix(vec3(0.24, 0.44, 0.40), vec3(0.58, 0.34, 0.52), u_warning);
		anom_col = mix(anom_col, vec3(0.78, 0.22, 0.48), u_storm);
		col += anom_col * anom_prox * (0.28 + u_warning * 0.35 + u_storm * 0.55) * (0.6 + 0.6 * n2);

		float bolt_pocket = smoothstep(0.45, 0.85, noise2(vec2(UV.x * 8.0 + floor(u_time * 3.5), UV.y * 4.0)));
		vec3 flash_col = mix(vec3(0.62, 0.72, 0.92), vec3(0.86, 0.70, 0.98), u_storm * 0.55);
		col += flash_col * u_flash * (0.28 + 0.95 * bolt_pocket) * (0.45 + 0.55 * n);

		float alpha = density * edge_x * edge_y * (0.46 + u_warning * 0.20 + u_storm * 0.24) * COLOR.b;
		ALBEDO = col;
		ALPHA = clamp(alpha, 0.0, 0.86);
	} else {
		// Slanted distant rain-shaft curtain hanging beneath the storm front.
		float slant = 0.22 + u_warning * 0.18 + u_storm * 0.32;
		vec2 ruv = vec2((UV.x + UV.y * slant) * 14.0 + layer_seed * 4.0, UV.y * 2.5 - u_time * (0.55 + u_storm * 0.85));
		float streaks = noise2(ruv) * 0.6 + noise2(ruv * vec2(2.4, 1.5)) * 0.4;
		float curtain = smoothstep(0.32, 0.82, streaks);
		vec3 c_col = mix(vec3(0.11, 0.14, 0.16), vec3(0.12, 0.12, 0.18), u_warning);
		c_col = mix(c_col, vec3(0.16, 0.13, 0.22), u_storm);
		c_col += vec3(0.55, 0.62, 0.82) * u_flash * 0.55;
		float alpha = curtain * edge_x * edge_y * (0.14 + u_warning * 0.14 + u_storm * 0.24) * COLOR.b;
		ALBEDO = c_col;
		ALPHA = clamp(alpha, 0.0, 0.58);
	}
}
"""

const ANOMALY_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float u_time = 0.0;
uniform float u_warning = 0.0;
uniform float u_storm = 0.0;
uniform float u_flash = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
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
		v += a * noise2(p);
		p = p * 2.05 + vec2(11.7, 5.3);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// COLOR.r encodes sub-layer:
	//   < 0.35 : Outer atmospheric rift vortex disc + dark hollow eclipse eye
	//   0.35..0.70 : Inner radiant corona & static lightning tendrils
	//   > 0.70 : Descending ionized sky-curtain tendrils
	float mode = COLOR.r;

	if (mode < 0.70) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y, p.x);
		float spin_spd = 0.16 + u_warning * 0.34 + u_storm * 0.78;
		float swirl = ang + (1.0 - r) * (2.6 + u_warning * 1.4 + u_storm * 2.8) - u_time * spin_spd;

		vec2 polar_uv = vec2(cos(swirl), sin(swirl)) * (r * 2.6) + vec2(u_time * 0.08, -u_time * 0.06);
		float n = fbm(polar_uv);
		float n2 = fbm(polar_uv * 2.1 + vec2(n * 1.4, u_time * 0.18));

		// Phase-reactive eerie palette:
		//   calm    : ghostly pale jade-ash & cold silver halo around an obsidian sky-void
		//   warning : bruised violet-ochre agitation with creeping sulfur-amber corona
		//   storm   : violent crimson-magenta blowout rim + cold ionized cyan lightning filaments
		vec3 halo_calm = vec3(0.32, 0.56, 0.50);
		vec3 halo_warn = vec3(0.76, 0.44, 0.56);
		vec3 halo_storm = vec3(0.96, 0.22, 0.48);
		vec3 halo_col = mix(halo_calm, halo_warn, u_warning);
		halo_col = mix(halo_col, halo_storm, u_storm);

		vec3 rim_calm = vec3(0.68, 0.86, 0.80);
		vec3 rim_warn = vec3(1.00, 0.68, 0.34);
		vec3 rim_storm = vec3(0.46, 0.94, 1.00);
		vec3 rim_col = mix(rim_calm, rim_warn, u_warning);
		rim_col = mix(rim_col, rim_storm, u_storm);

		// Expanding concentric shockwave pulse rings.
		float wave_rate = 0.22 + u_warning * 0.35 + u_storm * 0.75;
		float wave = fract(r * 2.2 - u_time * wave_rate);
		float pulse_ring = exp(-pow((wave - 0.5) * 14.0, 2.0)) * (0.25 + u_warning * 0.45 + u_storm * 0.85);

		// Radial tearing static filaments around the eye.
		float rays = pow(abs(sin(ang * 9.0 + n * 5.0 - u_time * (1.2 + u_storm * 3.5))), 5.0);
		float arc_vis = (0.08 + u_warning * 0.38 + u_storm * 0.92 + u_flash * 0.85) * smoothstep(0.18, 0.52, r) * (1.0 - smoothstep(0.55, 0.98, r));

		if (mode < 0.35) {
			// Outer vortex cloud + dark hollow void-eye core.
			float eye_rad = 0.22 + u_warning * 0.04 + u_storm * 0.07 + sin(u_time * (1.8 + u_storm * 4.0)) * (0.012 + u_storm * 0.024);
			float eye_mask = 1.0 - smoothstep(eye_rad * 0.72, eye_rad * 1.18, r);
			float corona_band = exp(-pow((r - eye_rad * 1.24) * 9.5, 2.0));
			float outer_ring = smoothstep(eye_rad * 0.9, 0.46, r) * (1.0 - smoothstep(0.46, 0.98, r));

			vec3 void_col = mix(vec3(0.015, 0.022, 0.026), vec3(0.028, 0.012, 0.032), u_storm);
			vec3 body_col = mix(halo_col * 0.42, halo_col * 1.18, n * 0.7 + n2 * 0.3);
			body_col += rim_col * (corona_band * (0.95 + u_warning * 0.55 + u_storm * 1.15 + u_flash * 1.2)
				+ pulse_ring * 0.65 + rays * arc_vis * 1.1);

			vec3 col = mix(body_col, void_col, eye_mask * 0.94);
			float alpha = clamp(
				eye_mask * (0.72 + u_warning * 0.14 + u_storm * 0.12)
				+ outer_ring * (0.28 + n * 0.48 + u_warning * 0.14 + u_storm * 0.18)
				+ corona_band * (0.55 + u_storm * 0.35)
				+ pulse_ring * 0.24 * (1.0 - r),
				0.0, 0.95
			) * (1.0 - smoothstep(0.84, 1.0, r));

			ALBEDO = col;
			ALPHA = alpha;
		} else {
			// Inner glowing corona halo & forked static arcs.
			float ring_r = 0.36 + sin(u_time * 2.4 + ang * 3.0) * 0.025 * (0.4 + u_storm);
			float thin_ring = exp(-pow((r - ring_r) * 16.0, 2.0));
			float outer_ring2 = exp(-pow((r - 0.68) * 12.0, 2.0)) * (0.35 + 0.65 * n);
			float bolt = pow(max(0.0, 1.0 - abs(sin(ang * 6.0 + n2 * 7.5 + u_time * 2.5))), 10.0)
				* smoothstep(0.24, 0.42, r) * (1.0 - smoothstep(0.60, 0.96, r));

			float intensity = thin_ring * (1.1 + u_warning * 0.6 + u_storm * 1.2 + u_flash * 1.1)
				+ outer_ring2 * (0.55 + u_warning * 0.45 + u_storm * 0.75)
				+ bolt * (0.12 + u_warning * 0.55 + u_storm * 1.35 + u_flash * 1.2)
				+ rays * arc_vis * 0.6;

			vec3 col = mix(halo_col, rim_col, clamp(thin_ring + bolt * 0.8 + u_flash * 0.5, 0.0, 1.0));
			float alpha = clamp(intensity * (0.48 + u_warning * 0.18 + u_storm * 0.28), 0.0, 0.88)
				* (1.0 - smoothstep(0.86, 1.0, r));
			ALBEDO = col * (1.15 + u_storm * 0.55 + u_flash * 0.75);
			ALPHA = alpha;
		}
	} else {
		// Descending ionized sky-curtains hanging beneath the rift toward the broken aqueduct.
		float v_fade = smoothstep(0.0, 0.14, UV.y) * (1.0 - smoothstep(0.26, 1.0, UV.y));
		float view_soft = pow(smoothstep(0.04, 0.72, abs(dot(normalize(NORMAL), normalize(VIEW)))), 1.15);

		float spd = 0.25 + u_warning * 0.35 + u_storm * 0.85;
		float ribbon = fbm(vec2(UV.x * 11.0 + sin(u_time * 0.35) * 0.5, UV.y * 2.2 - u_time * spd));
		float filaments = pow(smoothstep(0.32, 0.86, ribbon), 1.6);

		vec3 c_calm = vec3(0.34, 0.58, 0.52);
		vec3 c_warn = vec3(0.76, 0.48, 0.56);
		vec3 c_storm = mix(vec3(0.88, 0.24, 0.52), vec3(0.42, 0.90, 0.98), smoothstep(0.55, 0.85, ribbon));
		vec3 col = mix(c_calm, c_warn, u_warning);
		col = mix(col, c_storm, u_storm);
		col += vec3(0.85, 0.88, 1.0) * u_flash * 0.65;

		float phase_vis = 0.16 + u_warning * 0.22 + u_storm * 0.38 + u_flash * 0.25;
		ALBEDO = col * (1.05 + u_storm * 0.55);
		ALPHA = clamp(filaments * v_fade * view_soft * phase_vis, 0.0, 0.64);
	}
}
"""

const RAIN_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float u_time = 0.0;
uniform float u_warning = 0.0;
uniform float u_storm = 0.0;
uniform float u_flash = 0.0;
uniform vec2 u_wind_dir = vec2(0.76, 0.65);

varying float v_alpha;

void vertex() {
	vec3 seed3 = INSTANCE_CUSTOM.xyz;
	float speed_var = INSTANCE_CUSTOM.w;

	// Gate raindrop density smoothly: drizzle in calm, steady in warning, torrent in storm.
	float density_cut = mix(0.44, 0.20, u_warning);
	density_cut = mix(density_cut, 0.0, u_storm);
	float active = step(density_cut, seed3.y);

	vec2 wdir = normalize(u_wind_dir);
	float fall_spd = (13.5 + u_warning * 5.5 + u_storm * 9.5) * (0.82 + speed_var * 0.36);
	float slant_spd = (1.4 + u_warning * 3.8 + u_storm * 7.8) * (0.85 + speed_var * 0.30);
	vec3 vel = vec3(wdir.x * slant_spd, -fall_spd, wdir.y * slant_spd);

	vec3 box = vec3(48.0, 24.0, 48.0);
	vec3 base_pos = seed3 * box;
	vec3 moved = base_pos + vel * u_time;

	// Wrap horizontally around camera; keep vertical span strictly above playable floor y=0.
	vec2 rel_xz = mod(moved.xz - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5;
	float rel_y = mod(moved.y, box.y) + 0.25;
	vec3 center = vec3(CAMERA_POSITION_WORLD.x + rel_xz.x, rel_y, CAMERA_POSITION_WORLD.z + rel_xz.y);

	float cam_dist = length(center - CAMERA_POSITION_WORLD);
	// Strictly non-obstructing: invisible within 2.3m of the camera lens, fades smoothly at box edge.
	float near_fade = smoothstep(2.3, 5.2, cam_dist);
	float far_fade = 1.0 - smoothstep(16.0, 23.0, cam_dist);
	float ground_fade = smoothstep(0.25, 1.1, center.y);

	vec3 cam_fwd = normalize(-INV_VIEW_MATRIX[2].xyz);
	vec3 dir_proj = vel - cam_fwd * dot(vel, cam_fwd);
	float dlen = length(dir_proj);
	vec3 along = dlen > 0.001 ? (dir_proj / dlen) : vec3(0.0, -1.0, 0.0);
	vec3 across = normalize(cross(cam_fwd, along));

	float streak_len = (0.72 + u_warning * 0.32 + u_storm * 0.56) * (0.8 + speed_var * 0.4) * active;
	float streak_w = (0.015 + u_storm * 0.008) * active;

	vec3 world_pos = center + across * (VERTEX.x * streak_w) + along * (VERTEX.y * streak_len);
	v_alpha = active * near_fade * far_fade * ground_fade * (0.14 + u_warning * 0.09 + u_storm * 0.14 + u_flash * 0.12);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (v_alpha < 0.004) {
		discard;
	}
	float core_x = 1.0 - smoothstep(0.0, 0.5, abs(UV.x - 0.5));
	float taper_y = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	vec3 rain_col = mix(vec3(0.48, 0.56, 0.60), vec3(0.56, 0.58, 0.68), u_warning);
	rain_col = mix(rain_col, vec3(0.64, 0.60, 0.76), u_storm);
	rain_col += vec3(0.45, 0.52, 0.68) * u_flash;

	ALBEDO = rain_col;
	ALPHA = clamp(core_x * taper_y * v_alpha, 0.0, 0.38);
}
"""

const ASH_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float u_time = 0.0;
uniform float u_warning = 0.0;
uniform float u_storm = 0.0;
uniform float u_flash = 0.0;
uniform vec2 u_wind_dir = vec2(0.76, 0.65);

varying float v_alpha;
varying float v_ember;

void vertex() {
	vec3 seed3 = INSTANCE_CUSTOM.xyz;
	float sp = INSTANCE_CUSTOM.w;

	vec2 wdir = normalize(u_wind_dir);
	float wind_spd = 1.3 + u_warning * 2.8 + u_storm * 6.2;
	float sink_spd = 0.38 + u_warning * 0.22 + u_storm * 0.45;
	vec3 drift = vec3(wdir.x * wind_spd, -sink_spd, wdir.y * wind_spd) * (0.75 + sp * 0.5);

	vec3 box = vec3(44.0, 19.0, 44.0);
	vec3 moved = seed3 * box + drift * u_time;

	// Organic turbulent ash curl eddies.
	float t = u_time * (0.9 + u_warning * 0.6 + u_storm * 1.4) + seed3.x * 19.0;
	vec3 eddy = vec3(
		sin(t + seed3.z * 11.0) * (0.9 + u_storm * 1.1),
		cos(t * 0.78 + seed3.x * 17.0) * (0.45 + u_storm * 0.65),
		sin(t * 1.13 + seed3.y * 13.0) * (0.9 + u_storm * 1.1)
	);
	moved += eddy;

	vec2 rel_xz = mod(moved.xz - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5;
	float rel_y = mod(moved.y, box.y) + 0.3;
	vec3 center = vec3(CAMERA_POSITION_WORLD.x + rel_xz.x, rel_y, CAMERA_POSITION_WORLD.z + rel_xz.y);

	float cam_dist = length(center - CAMERA_POSITION_WORLD);
	float near_fade = smoothstep(1.8, 4.2, cam_dist);
	float far_fade = 1.0 - smoothstep(14.5, 21.0, cam_dist);

	// Some ash flakes catch eerie ember/anomalous cinder glow in warning & storm.
	float ember_chance = step(mix(0.94, 0.68, u_warning), sp) * (0.20 + u_warning * 0.55 + u_storm * 0.85);
	v_ember = clamp(ember_chance * (0.65 + 0.35 * sin(u_time * 7.5 + seed3.y * 27.0)), 0.0, 1.0);

	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	float spin = seed3.x * 6.283 + u_time * (0.8 + sp * 1.6);
	float cs = cos(spin);
	float sn = sin(spin);
	vec2 rv = vec2(VERTEX.x * cs - VERTEX.y * sn, VERTEX.x * sn + VERTEX.y * cs);
	float sz = (0.045 + sp * 0.055) * (1.0 + u_storm * 0.25);

	vec3 world_pos = center + (cam_right * rv.x + cam_up * rv.y) * sz;
	v_alpha = near_fade * far_fade * (0.34 + u_warning * 0.14 + u_storm * 0.16);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0 || v_alpha < 0.005) {
		discard;
	}
	float soft = exp(-r2 * 3.4) * (1.0 - smoothstep(0.55, 1.0, r2));
	vec3 ash_col = vec3(0.42, 0.44, 0.45);
	vec3 ember_col = mix(vec3(1.00, 0.56, 0.18), vec3(0.96, 0.34, 0.68), u_storm * 0.55);
	vec3 col = mix(ash_col, ember_col * 1.65, v_ember);
	col += vec3(0.32, 0.36, 0.44) * u_flash * 0.45;
	ALBEDO = col;
	ALPHA = clamp(soft * v_alpha * (1.0 + v_ember * 0.45), 0.0, 0.58);
}
"""

const MIST_PLUME_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float u_time = 0.0;
uniform float u_warning = 0.0;
uniform float u_storm = 0.0;
uniform float u_flash = 0.0;
uniform vec2 u_wind_dir = vec2(0.76, 0.65);

varying float v_alpha;
varying float v_seed;
varying float v_kind; // 0 = low fen mist, 1 = distant city chimney smoke

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float speed = INSTANCE_CUSTOM.y;
	float base_size = INSTANCE_CUSTOM.z;
	float kind = INSTANCE_CUSTOM.w;

	v_kind = kind;
	v_seed = phase * 23.7;

	float age = fract(phase + u_time * speed * (1.0 + u_warning * 0.35 + u_storm * 0.75));
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 wdir = normalize(u_wind_dir);

	vec3 center;
	float sz;
	float env = smoothstep(0.0, 0.22, age) * (1.0 - smoothstep(0.58, 1.0, age));
	if (kind < 0.5) {
		// Low fen mist drifting lazily across outer marsh (strictly bounded <= 2.4m from origin).
		float drift = (age - 0.5) * 4.2;
		float bob = sin(u_time * 0.45 + phase * 11.0) * 0.45;
		center = origin + vec3(wdir.x * drift, bob, wdir.y * drift);
		sz = base_size * mix(0.82, 1.25, age);
		v_alpha = env * (0.14 + u_warning * 0.04 + u_storm * 0.05);
	} else {
		// Distant city chimney smoke rising and bending leeward with storm wind.
		float rise = age * 14.0;
		float bend = age * age * (5.5 + u_warning * 5.0 + u_storm * 9.5);
		center = origin + vec3(wdir.x * bend, rise, wdir.y * bend);
		sz = base_size * mix(0.45, 2.25, age);
		v_alpha = env * 0.24;
	}

	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	float spin = phase * 6.283 + age * 0.7;
	float cs = cos(spin);
	float sn = sin(spin);
	vec2 rv = vec2(VERTEX.x * cs - VERTEX.y * sn, VERTEX.x * sn + VERTEX.y * cs);
	vec3 world_pos = center + (cam_right * rv.x + cam_up * rv.y) * sz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0 || v_alpha < 0.003) {
		discard;
	}
	float wisp = 0.80 + 0.20 * sin(p.x * 3.6 + v_seed) * cos(p.y * 3.2 - v_seed * 0.6);
	float soft = exp(-r2 * 2.6) * (1.0 - smoothstep(0.48, 1.0, r2)) * wisp;

	vec3 mist_col = mix(vec3(0.20, 0.24, 0.26), vec3(0.18, 0.18, 0.24), u_warning);
	mist_col = mix(mist_col, vec3(0.15, 0.14, 0.22), u_storm);
	vec3 smoke_col = vec3(0.08, 0.085, 0.095);
	vec3 col = mix(mist_col, smoke_col, v_kind) + vec3(0.26, 0.30, 0.42) * u_flash * (1.0 - v_kind * 0.5);

	ALBEDO = col;
	ALPHA = clamp(soft * v_alpha, 0.0, 0.42);
}
"""


# --- Static Procedural Asset Cache ------------------------------------------

static var _unit_quad: QuadMesh
static var _tree_spire_mesh: ArrayMesh
static var _tree_fork_mesh: ArrayMesh
static var _tree_snag_mesh: ArrayMesh
static var _reed_mesh: ArrayMesh
static var _fen_water_shader: Shader
static var _leak_shader: Shader
static var _storm_front_shader: Shader
static var _anomaly_shader: Shader
static var _rain_shader: Shader
static var _ash_shader: Shader
static var _mist_shader: Shader
static var _last_runtime: Dictionary = {}


# --- Public API -------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_ensure_cached_assets()

	var container := Node3D.new()
	container.name = "reach_vista"
	root.add_child(container)

	var rng := RandomNumberGenerator.new()
	rng.seed = 80819

	var inst_mat := ShaderMaterial.new()
	inst_mat.shader = VISTA_SHADER
	inst_mat.set_shader_parameter("u_use_instance_custom", true)

	var hero_mat := ShaderMaterial.new()
	hero_mat.shader = VISTA_SHADER
	hero_mat.set_shader_parameter("u_use_instance_custom", false)

	var water_mat := ShaderMaterial.new()
	water_mat.shader = _fen_water_shader

	var leak_mat := ShaderMaterial.new()
	leak_mat.shader = _leak_shader

	var storm_mat := ShaderMaterial.new()
	storm_mat.shader = _storm_front_shader

	var anomaly_mat := ShaderMaterial.new()
	anomaly_mat.shader = _anomaly_shader

	var rain_mat := ShaderMaterial.new()
	rain_mat.shader = _rain_shader

	var ash_mat := ShaderMaterial.new()
	ash_mat.shader = _ash_shader

	var mist_mat := ShaderMaterial.new()
	mist_mat.shader = _mist_shader

	# Per-sector accumulators guarantee no static AABB ever crosses the playable rect.
	var sectors := {
		"north": _new_sector(),
		"south": _new_sector(),
		"west": _new_sector(),
		"east": _new_sector(),
	}

	# 1. Wet lowland terrain, sodden peat banks, distant ridges & mirror-dark fen water.
	_build_lowland_basin(container, sectors, hero_mat, water_mat, rng)

	# 2. Monumental broken Gothic-industrial stone aqueduct across the northern fen.
	_build_broken_aqueduct(container, sectors.north, hero_mat, leak_mat, rng)

	# 3. Tall dead STALKER-esque forest & outer bog reeds across all 4 perimeter sectors.
	_build_dead_forest(sectors, rng)

	# 4. Rusting skeletal signal towers & drooping catenary wires (+ snapped dangling cables).
	_build_signal_network(sectors, rng)

	# 5. Distant walled city skyline (southern horizon) + outlying industrial stacks.
	_build_distant_city(sectors, rng)

	# 6. Low fen-mist wisps along outer margins (strictly outside playable rect).
	_build_fen_mist(sectors, rng)

	# Commit per-sector batched static meshes, tree/reed MultiMeshes, and mist plumes.
	for sname: String in sectors.keys():
		_commit_sector(container, sname, sectors[sname], hero_mat, inst_mat, mist_mat)

	# 7. Looming northern storm front (layered curved thunderheads & descending rain curtains).
	var storm_rig := _build_storm_front(container, storm_mat)

	# 8. Dramatic eerie sky anomaly ("The Grey Crown") high above the northern aqueduct chasm.
	var anomaly_nodes := _build_sky_anomaly(container, anomaly_mat, hero_mat, rng)

	# 9. Non-obstructing camera-wrapping rain streaks & shifting ash within/around playable area.
	_build_weather_volumes(container, rain_mat, ash_mat, rng)

	var init_phase := _normalize_phase(str(st.get("phase", st.get("storm_phase", "calm"))))
	var init_warn := 1.0 if (init_phase == "warning" or init_phase == "storm") else 0.0
	var init_storm := 1.0 if init_phase == "storm" else 0.0

	var runtime := {
		"container": container,
		"inst_mat": inst_mat,
		"hero_mat": hero_mat,
		"water_mat": water_mat,
		"leak_mat": leak_mat,
		"storm_mat": storm_mat,
		"anomaly_mat": anomaly_mat,
		"rain_mat": rain_mat,
		"ash_mat": ash_mat,
		"mist_mat": mist_mat,
		"storm_rig": storm_rig,
		"anomaly_rig": anomaly_nodes.rig,
		"ring_inner": anomaly_nodes.ring_inner,
		"ring_outer": anomaly_nodes.ring_outer,
		"curtain_node": anomaly_nodes.curtain,
		"time": 0.0,
		"warning": init_warn,
		"storm": init_storm,
		"flash": 0.0,
		"flash_cd": 2.4,
		"flash_echo": 0.0,
		"ring_phase": 0.0,
		"prev_phase": init_phase,
		"wind_dir": Vector2(0.76, 0.65).normalized(),
	}

	root.set_meta(META, runtime)
	if game != null and game is Object:
		var lr = game.get("level_root")
		if lr is Node3D and is_instance_valid(lr) and lr != root:
			lr.set_meta(META, runtime)
	_last_runtime = runtime

	_apply_runtime(runtime, 0.0)


static func step(game, st: Dictionary, delta: float, phase: String = "calm") -> void:
	var runtime := _resolve_runtime(game)
	if runtime.is_empty():
		return
	var container: Node3D = runtime.get("container")
	if not is_instance_valid(container):
		return

	var dt := clampf(delta, 0.0, 0.1)
	var raw_phase := phase if not phase.strip_edges().is_empty() else str(st.get("phase", "calm"))
	var norm_phase := _normalize_phase(raw_phase)

	var target_warn := 1.0 if (norm_phase == "warning" or norm_phase == "storm") else 0.0
	var target_storm := 1.0 if norm_phase == "storm" else 0.0

	# Trigger an immediate atmospheric surge flash when escalating phases.
	var prev_phase: String = str(runtime.prev_phase)
	if norm_phase != prev_phase:
		if norm_phase == "warning" and prev_phase == "calm":
			runtime.flash = maxf(float(runtime.flash), 0.48)
		elif norm_phase == "storm":
			runtime.flash = 1.0
			runtime.flash_echo = 0.22
		runtime.prev_phase = norm_phase

	var warn_rate := 0.58 if target_warn > float(runtime.warning) else 0.45
	var storm_rate := 0.68 if target_storm > float(runtime.storm) else 0.48
	runtime.warning = move_toward(float(runtime.warning), target_warn, dt * warn_rate)
	runtime.storm = move_toward(float(runtime.storm), target_storm, dt * storm_rate)
	runtime.time = float(runtime.time) + dt

	# Organic sheet-lightning & anomalous discharge envelope.
	var w: float = float(runtime.warning)
	var s: float = float(runtime.storm)
	runtime.flash = maxf(0.0, float(runtime.flash) - dt * (2.6 - s * 0.5))

	if float(runtime.flash_echo) > 0.0:
		runtime.flash_echo = float(runtime.flash_echo) - dt
		if float(runtime.flash_echo) <= 0.0:
			runtime.flash = maxf(float(runtime.flash), 0.62 + 0.32 * s)

	runtime.flash_cd = float(runtime.flash_cd) - dt * (0.18 + w * 0.45 + s * 1.15)
	if float(runtime.flash_cd) <= 0.0:
		var t: float = float(runtime.time)
		var jitter := 0.5 + 0.5 * sin(t * 17.31 + cos(t * 7.13) * 3.0)
		if s > 0.35:
			runtime.flash = maxf(float(runtime.flash), 0.72 + 0.28 * jitter)
			runtime.flash_echo = 0.14 + 0.10 * jitter
			runtime.flash_cd = 1.55 + jitter * 1.9
		elif w > 0.35:
			runtime.flash = maxf(float(runtime.flash), 0.28 + 0.26 * jitter)
			runtime.flash_cd = 3.2 + jitter * 2.8
		else:
			# Subtle distant horizon glimmer during calm.
			runtime.flash = maxf(float(runtime.flash), 0.04)
			runtime.flash_cd = 9.0 + jitter * 5.0

	_apply_runtime(runtime, dt)


static func _apply_runtime(runtime: Dictionary, dt: float) -> void:
	var t: float = float(runtime.time)
	var w: float = _smoothstep(0.0, 1.0, float(runtime.warning))
	var s: float = _smoothstep(0.0, 1.0, float(runtime.storm))
	var flash: float = clampf(float(runtime.flash), 0.0, 1.0)

	# Slowly shifting lowland wind vector (veers slightly sharper in storm).
	var wind_ang := 0.68 + sin(t * 0.11) * (0.12 + 0.18 * s) + s * 0.16
	var wind_dir := Vector2(cos(wind_ang), sin(wind_ang)).normalized()
	runtime.wind_dir = wind_dir

	for key in ["inst_mat", "hero_mat", "water_mat", "rain_mat", "ash_mat", "mist_mat"]:
		var mat: ShaderMaterial = runtime[key]
		mat.set_shader_parameter("u_time", t)
		mat.set_shader_parameter("u_warning", w)
		mat.set_shader_parameter("u_storm", s)
		mat.set_shader_parameter("u_flash", flash)
		mat.set_shader_parameter("u_wind_dir", wind_dir)

	for key in ["leak_mat", "storm_mat", "anomaly_mat"]:
		var mat: ShaderMaterial = runtime[key]
		mat.set_shader_parameter("u_time", t)
		mat.set_shader_parameter("u_warning", w)
		mat.set_shader_parameter("u_storm", s)
		mat.set_shader_parameter("u_flash", flash)

	# Animate sky anomaly floating shard rings, breathing heave & storm precession.
	var ring_spd := 0.10 + w * 0.28 + s * 0.82
	runtime.ring_phase = float(runtime.ring_phase) + dt * ring_spd
	var rp: float = float(runtime.ring_phase)

	var anom_rig: Node3D = runtime.get("anomaly_rig")
	if is_instance_valid(anom_rig):
		var heave := sin(t * (0.55 + s * 1.25)) * (0.85 + w * 0.55 + s * 1.15)
		anom_rig.position = ANOMALY_POS + Vector3(0.0, heave - s * 2.4, 0.0)
		var base_scale := 1.0 + w * 0.08 + s * 0.14 + flash * 0.03
		anom_rig.scale = Vector3.ONE * base_scale

	var ring_inner: Node3D = runtime.get("ring_inner")
	if is_instance_valid(ring_inner):
		ring_inner.rotation.z = rp * 1.25
		ring_inner.rotation.x = sin(t * (0.7 + s * 1.3)) * (0.08 + w * 0.08 + s * 0.14)
		ring_inner.rotation.y = cos(t * (0.5 + s * 0.9)) * (0.06 + s * 0.12)

	var ring_outer: Node3D = runtime.get("ring_outer")
	if is_instance_valid(ring_outer):
		ring_outer.rotation.z = -rp * 0.72
		ring_outer.rotation.x = cos(t * (0.55 + s * 1.1)) * (0.08 + w * 0.08 + s * 0.14)
		ring_outer.rotation.y = sin(t * (0.45 + s * 0.85)) * (0.06 + s * 0.12)

	var curtain_node: Node3D = runtime.get("curtain_node")
	if is_instance_valid(curtain_node):
		curtain_node.rotation.y = sin(t * 0.28) * 0.12
		var c_scale_xz := 1.0 + w * 0.08 + s * 0.14
		curtain_node.scale = Vector3(c_scale_xz, 1.0 + s * 0.10, c_scale_xz)

	# Storm front subtly lowers and advances closer as calm -> warning -> storm (staying strictly z < -68).
	var storm_rig: Node3D = runtime.get("storm_rig")
	if is_instance_valid(storm_rig):
		storm_rig.position = Vector3(0.0, -(w * 2.6 + s * 4.2), w * 2.5 + s * 4.2)


# --- 1. Lowland Basin, Peat Banks, Distant Ridges & Fen Water ---------------

static func _build_lowland_basin(
	container: Node3D,
	sectors: Dictionary,
	_hero_mat: ShaderMaterial,
	water_mat: ShaderMaterial,
	rng: RandomNumberGenerator
) -> void:
	# Mirror-dark fen water planes strictly outside the playable rectangle (zero overlap).
	var water_specs := [
		["fen_water_north", Vector3(0.0, -0.32, -104.0), Vector2(280.0, 74.4)],
		["fen_water_south", Vector3(0.0, -0.32, 95.0), Vector2(280.0, 76.4)],
		["fen_water_west", Vector3(-97.0, -0.32, -5.0), Vector2(86.4, 123.6)],
		["fen_water_east", Vector3(97.0, -0.32, -5.0), Vector2(86.4, 123.6)],
	]
	for spec: Array in water_specs:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c: Vector3 = spec[1]
		var sz: Vector2 = spec[2]
		var hx := sz.x * 0.5
		var hz := sz.y * 0.5
		var p0 := Vector3(c.x - hx, c.y, c.z - hz)
		var p1 := Vector3(c.x + hx, c.y, c.z - hz)
		var p2 := Vector3(c.x + hx, c.y, c.z + hz)
		var p3 := Vector3(c.x - hx, c.y, c.z + hz)
		_st_tri_uv(st, p0, p1, p2, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Color.WHITE)
		_st_tri_uv(st, p0, p2, p3, Vector2(0, 0), Vector2(1, 1), Vector2(0, 1), Color.WHITE)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = spec[0]
		mi.mesh = st.commit()
		mi.material_override = water_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(mi)

	# Procedural outer peat mudbanks, drowned hummocks & distant lowland ridges per sector.
	# Each grid stays strictly inside its sector bounds.
	_add_terrain_grid(sectors.north.st, -138.0, 138.0, -136.0, -67.2, 34, 14, "north", rng)
	_add_terrain_grid(sectors.south.st, -138.0, 138.0, 57.2, 132.0, 34, 14, "south", rng)
	_add_terrain_grid(sectors.west.st, -136.0, -54.2, -67.0, 57.0, 14, 24, "west", rng)
	_add_terrain_grid(sectors.east.st, 54.2, 136.0, -67.0, 57.0, 14, 24, "east", rng)


static func _add_terrain_grid(
	st: SurfaceTool,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	nx: int,
	nz: int,
	side: String,
	_rng: RandomNumberGenerator
) -> void:
	var pts: Array[Vector3] = []
	pts.resize((nx + 1) * (nz + 1))
	for iz in (nz + 1):
		var vz := float(iz) / float(nz)
		var z := lerpf(z0, z1, vz)
		for ix in (nx + 1):
			var vx := float(ix) / float(nx)
			var x := lerpf(x0, x1, vx)
			var y := _terrain_height(x, z, side)
			pts[iz * (nx + 1) + ix] = Vector3(x, y, z)

	var col := Color(0.92, 0.94, 0.92, 0.0)
	var uv2 := Vector2(MAT_PEAT, EM_NONE)
	for iz in nz:
		for ix in nx:
			var i00 := iz * (nx + 1) + ix
			var i10 := i00 + 1
			var i01 := i00 + (nx + 1)
			var i11 := i01 + 1
			var p00 := pts[i00]
			var p10 := pts[i10]
			var p01 := pts[i01]
			var p11 := pts[i11]
			# Skip fully submerged deep flat cells only if far below water? Keep all so hills rise cleanly.
			_st_tri_mat(st, p00, p10, p11, col, uv2)
			_st_tri_mat(st, p00, p11, p01, col, uv2)


static func _terrain_height(x: float, z: float, side: String) -> float:
	# Distance outside the playable rectangle edge.
	var dx := maxf(0.0, maxf(PLAY_MIN_X - x, x - PLAY_MAX_X))
	var dz := maxf(0.0, maxf(PLAY_MIN_Z - z, z - PLAY_MAX_Z))
	var edge_d := sqrt(dx * dx + dz * dz)

	# Multi-octave deterministic lowland ripples.
	var w1 := sin(x * 0.045 + z * 0.032) * cos(x * 0.024 - z * 0.051)
	var w2 := sin(x * 0.11 - z * 0.09 + 1.3) * 0.5 + cos(x * 0.08 + z * 0.13) * 0.5
	var w3 := sin(x * 0.23 + z * 0.19) * 0.28

	# Near perimeter (edge_d < 12m): sodden marsh banks dipping in and out of the fen water (-0.32).
	var near_bank := exp(-pow((edge_d - 3.6) * 0.24, 2.0)) * (0.95 + 0.75 * w2)
	var mire_flats := -0.78 + w1 * 0.72 + w2 * 0.55 + w3 * 0.25 + near_bank

	# Distant melancholic lowland ridges & peat bluffs starting ~42m beyond playable edge.
	var ridge_t := _smoothstep(38.0, 74.0, edge_d)
	var ridge_wave := 0.55 + 0.45 * sin(atan2(z + 5.0, x) * 5.0 + 0.7) * cos(x * 0.03 - z * 0.025)
	var ridge_h := ridge_t * (10.5 + 14.5 * ridge_wave + 4.5 * absf(w1))

	# Carve a dramatic low flooded valley in the north-center so the broken aqueduct piers rise out of water.
	if side == "north":
		var aqueduct_channel := exp(-pow((z + 88.0) * 0.085, 2.0)) * exp(-pow(x * 0.016, 2.0))
		ridge_h *= (1.0 - aqueduct_channel * 0.75)
		mire_flats -= aqueduct_channel * 0.65

	# Keep the southern city plinth level enough for the curtain walls and towers at z ~ 84..116.
	if side == "south":
		var city_plateau := _smoothstep(24.0, 42.0, dz) * exp(-pow(x * 0.011, 2.0))
		ridge_h = maxf(ridge_h * 0.72, city_plateau * 4.2)

	return mire_flats + ridge_h


# --- 2. Monumental Broken Gothic-Industrial Aqueduct (North Sector) ---------

static func _aqueduct_z(x: float) -> float:
	return -88.0 - 0.0012 * x * x


static func _build_broken_aqueduct(
	container: Node3D,
	north: Dictionary,
	_hero_mat: ShaderMaterial,
	leak_mat: ShaderMaterial,
	rng: RandomNumberGenerator
) -> void:
	var st: SurfaceTool = north.st
	var stone_col := Color(0.90, 0.92, 0.94, 0.0)
	var dark_stone := Color(0.68, 0.71, 0.74, 0.0)
	var iron_col := Color(0.84, 0.80, 0.78, 0.0)
	var patina_col := Color(0.88, 0.94, 0.90, 0.0)
	var lamp_col := Color(1.0, 0.88, 0.72, 0.0)

	var pier_xs: Array[float] = []
	for i in range(-9, 10):
		pier_xs.append(float(i) * 12.0)

	# Central collapse zone: piers -1 (-12), 0 (0), +1 (+12) are shattered stumps!
	for idx in pier_xs.size():
		var px := pier_xs[idx]
		var pz := _aqueduct_z(px)
		var yaw := atan2(_aqueduct_z(px + 2.0) - _aqueduct_z(px - 2.0), 4.0)
		var rot := Vector3(0.0, -yaw, 0.0)
		var broken := (px >= -14.0 and px <= 14.0)

		if broken:
			# Jagged shattered pier stump rising from the flooded northern bog.
			var stump_h := 5.2 if absf(px) < 2.0 else (9.6 if px < 0.0 else 7.8)
			_st_box(st, Vector3(px, stump_h * 0.5 - 1.0, pz), Vector3(3.8, stump_h + 2.0, 5.2), rot, dark_stone, MAT_STONE, EM_NONE)
			# Jagged fractured masonry crown & submerged fallen blocks around the stump.
			for k in 5:
				var off := Vector3(rng.randf_range(-1.6, 1.6), stump_h - 0.4 + rng.randf_range(-0.8, 1.4), rng.randf_range(-2.0, 2.0))
				var bsz := Vector3(rng.randf_range(0.9, 1.8), rng.randf_range(1.0, 2.4), rng.randf_range(1.1, 2.1))
				var brot := Vector3(rng.randf_range(-0.22, 0.22), rot.y + rng.randf_range(-0.4, 0.4), rng.randf_range(-0.22, 0.22))
				_st_box(st, Vector3(px, 0.0, pz) + off, bsz, brot, stone_col, MAT_STONE, EM_NONE)
			for k in 4:
				var fall_p := Vector3(px + rng.randf_range(-5.2, 5.2), rng.randf_range(-0.15, 0.85), pz + rng.randf_range(-4.8, 4.8))
				var fsz := Vector3(rng.randf_range(1.6, 3.4), rng.randf_range(1.2, 2.2), rng.randf_range(1.4, 2.8))
				var frot := Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0.0, TAU), rng.randf_range(-0.35, 0.35))
				_st_box(st, fall_p, fsz, frot, dark_stone, MAT_STONE, EM_NONE)
		else:
			# Full monumental Gothic-industrial pier (height 25.5m).
			# Stepped flooded plinth + battered main shaft + flanking buttresses.
			_st_box(st, Vector3(px, 1.8, pz), Vector3(4.6, 6.0, 6.4), rot, dark_stone, MAT_STONE, EM_NONE)
			_st_box(st, Vector3(px, 11.5, pz), Vector3(3.3, 18.0, 4.8), rot, stone_col, MAT_STONE, EM_NONE)
			_st_box(st, Vector3(px, 22.8, pz), Vector3(3.7, 5.4, 5.2), rot, stone_col, MAT_STONE, EM_NONE)
			# Fore/aft triangular stone cutwater buttresses.
			var fwd := Basis.from_euler(rot) * Vector3(0.0, 0.0, 1.0)
			for side_s in [-1.0, 1.0]:
				_st_box(st, Vector3(px, 6.5, pz) + fwd * (side_s * 2.8), Vector3(1.6, 13.5, 1.8), rot, dark_stone, MAT_STONE, EM_NONE)
				_st_box(st, Vector3(px, 14.5, pz) + fwd * (side_s * 2.5), Vector3(1.2, 7.5, 1.2), rot, stone_col, MAT_STONE, EM_NONE)
			# Iron tie-rod bands clamping the pier masonry.
			for ty in [8.5, 16.5, 23.0]:
				_st_box(st, Vector3(px, ty, pz), Vector3(3.6, 0.32, 5.1), rot, iron_col, MAT_IRON, EM_NONE)

			# Flickering gaslamp sentinel lantern hanging on south face of every 2nd pier.
			if idx % 2 == 0 and absf(px) <= 84.0:
				var lpos := Vector3(px, 17.5, pz) + fwd * 3.1
				_st_box(st, lpos + Vector3(0.0, 0.75, -0.35), Vector3(0.20, 0.20, 1.1), rot, iron_col, MAT_IRON, EM_NONE)
				_st_box(st, lpos, Vector3(0.55, 0.95, 0.55), rot, lamp_col, MAT_PATINA, EM_BEACON)

	# Build double-tier arches between adjacent intact piers + jagged cantilevered ruins at gap edges.
	for idx in (pier_xs.size() - 1):
		var x0 := pier_xs[idx]
		var x1 := pier_xs[idx + 1]
		var b0 := (x0 >= -14.0 and x0 <= 14.0)
		var b1 := (x1 >= -14.0 and x1 <= 14.0)
		if b0 and b1:
			continue
		var p0 := Vector3(x0, 0.0, _aqueduct_z(x0))
		var p1 := Vector3(x1, 0.0, _aqueduct_z(x1))
		var mid := (p0 + p1) * 0.5
		var span_vec := p1 - p0
		var span_len := span_vec.length()
		var yaw := atan2(span_vec.z, span_vec.x)
		var rot := Vector3(0.0, -yaw, 0.0)
		var basis := Basis.from_euler(rot)

		if not b0 and not b1:
			# Intact lower grand arch (7 voussoir segments curving from y=14 to y=19.2).
			for s_i in 7:
				var u0 := float(s_i) / 7.0
				var u1 := float(s_i + 1) / 7.0
				var um := (u0 + u1) * 0.5
				var ax := (um - 0.5) * (span_len - 2.4)
				var ay := 14.0 + sin(um * PI) * 4.9
				var slope := cos(um * PI) * 0.78
				var seg_pos := mid + basis * Vector3(ax, ay, 0.0)
				var seg_rot := Vector3(0.0, rot.y, slope)
				_st_box(st, seg_pos, Vector3(2.15, 1.65, 4.1), seg_rot, stone_col, MAT_STONE, EM_NONE)
			# Upper spandrel deck & stone water trough parapet (y = 19.8..25.8).
			_st_box(st, mid + Vector3(0.0, 20.6, 0.0), Vector3(span_len, 2.2, 4.3), rot, stone_col, MAT_STONE, EM_NONE)
			# Upper small arcade colonnade + channel crown.
			for sub_i in [-1.0, 0.0, 1.0]:
				var sub_p := mid + basis * Vector3(sub_i * 3.1, 23.0, 0.0)
				_st_box(st, sub_p, Vector3(0.85, 3.0, 3.6), rot, dark_stone, MAT_STONE, EM_NONE)
			_st_box(st, mid + Vector3(0.0, 25.0, 0.0), Vector3(span_len + 0.4, 1.65, 4.9), rot, stone_col, MAT_STONE, EM_NONE)
			# Stone conduit walls along top.
			for side_w in [-1.0, 1.0]:
				var cw := mid + basis * Vector3(0.0, 26.3, side_w * 2.05)
				_st_box(st, cw, Vector3(span_len + 0.3, 1.25, 0.65), rot, dark_stone, MAT_STONE, EM_NONE)
		else:
			# Fractured half-arch cantilevering out into the collapse chasm!
			var anchor_left := not b0
			var anchor_p := p0 if anchor_left else p1
			var dir_sign := 1.0 if anchor_left else -1.0
			for s_i in 3:
				var t := (float(s_i) + 0.5) / 6.5
				var ax := dir_sign * (1.5 + t * (span_len * 0.52))
				var ay := 14.2 + sin(t * PI) * 4.5
				var slope := dir_sign * cos(t * PI) * 0.72
				var seg_pos := anchor_p + basis * Vector3(ax, ay, 0.0)
				_st_box(st, seg_pos, Vector3(2.1, 1.55, 4.0), Vector3(0.0, rot.y, slope), stone_col, MAT_STONE, EM_NONE)
			# Ruptured jagged channel overhang & bent dangling iron tie-bars.
			var stub_p := anchor_p + basis * Vector3(dir_sign * 3.1, 23.8, 0.0)
			_st_box(st, stub_p, Vector3(4.6, 2.4, 4.4), Vector3(0.0, rot.y, -dir_sign * 0.08), dark_stone, MAT_STONE, EM_NONE)
			for bar_i in 3:
				var bp := anchor_p + basis * Vector3(dir_sign * (5.2 + float(bar_i) * 0.5), 22.8 - float(bar_i) * 1.1, (float(bar_i) - 1.0) * 1.3)
				_st_box(st, bp, Vector3(3.2, 0.16, 0.16), Vector3(0.0, rot.y, -dir_sign * 0.65), iron_col, MAT_IRON, EM_NONE)

	# Monumental Sluice Gatehouse Tower on West-North span (x=-48) & Bell-Turret on East-North span (x=+60).
	var gh_x := -48.0
	var gh_z := _aqueduct_z(gh_x)
	_st_box(st, Vector3(gh_x, 22.0, gh_z), Vector3(8.4, 24.0, 8.8), Vector3.ZERO, dark_stone, MAT_STONE, EM_NONE)
	_st_box(st, Vector3(gh_x, 34.8, gh_z), Vector3(9.4, 2.2, 9.8), Vector3.ZERO, stone_col, MAT_STONE, EM_NONE)
	_st_cyl(st, Vector3(gh_x, 40.5, gh_z), 5.6, 0.45, 9.6, 4, Vector3(0.0, PI * 0.25, 0.0), patina_col, MAT_PATINA, EM_NONE)
	_st_box(st, Vector3(gh_x, 30.5, gh_z + 4.55), Vector3(3.2, 4.4, 0.25), Vector3.ZERO, lamp_col, MAT_PATINA, EM_WINDOWS)
	_st_cyl(st, Vector3(gh_x, 46.2, gh_z), 0.16, 0.06, 3.8, 6, Vector3.ZERO, iron_col, MAT_IRON, EM_NONE)

	var bt_x := 60.0
	var bt_z := _aqueduct_z(bt_x)
	_st_box(st, Vector3(bt_x, 25.0, bt_z), Vector3(6.2, 16.0, 6.4), Vector3.ZERO, stone_col, MAT_STONE, EM_NONE)
	_st_cyl(st, Vector3(bt_x, 36.2, bt_z), 4.0, 0.3, 6.8, 4, Vector3(0.0, PI * 0.25, 0.0), patina_col, MAT_PATINA, EM_NONE)
	_st_box(st, Vector3(bt_x, 30.2, bt_z + 3.35), Vector3(0.85, 1.4, 0.4), Vector3.ZERO, lamp_col, MAT_PATINA, EM_BEACON)

	# Ruptured rainwater leakage curtains pouring from both broken ends of the aqueduct chasm.
	var leak_st := SurfaceTool.new()
	leak_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side_x: float in [-19.5, 19.5]:
		var lz := _aqueduct_z(side_x)
		var top_y := 24.4
		var bot_y := -0.35
		var hw := 1.8
		var a := Vector3(side_x - hw, top_y, lz + 0.5)
		var b := Vector3(side_x + hw, top_y, lz + 0.5)
		var c := Vector3(side_x + hw * 1.45, bot_y, lz + 1.8)
		var d := Vector3(side_x - hw * 1.45, bot_y, lz + 1.8)
		_st_tri_uv(leak_st, a, b, c, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Color.WHITE)
		_st_tri_uv(leak_st, a, c, d, Vector2(0, 0), Vector2(1, 1), Vector2(0, 1), Color.WHITE)
	leak_st.generate_normals()
	var leak_mi := MeshInstance3D.new()
	leak_mi.name = "aqueduct_leak_curtains"
	leak_mi.mesh = leak_st.commit()
	leak_mi.material_override = leak_mat
	leak_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	container.add_child(leak_mi)


# --- 3. Tall Dead Forest & Outer Bog Reeds ----------------------------------

static func _build_dead_forest(sectors: Dictionary, rng: RandomNumberGenerator) -> void:
	# West dense skeletal forest wall (x = -58.0..-108, z = -64..54).
	for i in 92:
		var x := rng.randf_range(-108.0, -58.0)
		var z := rng.randf_range(-64.0, 54.0)
		if _near_signal_tower(x, z, 6.2):
			continue
		_push_dead_tree(sectors.west, x, z, "west", rng)

	# East dense skeletal forest wall (x = 58.0..106, z = -64..54).
	for i in 82:
		var x := rng.randf_range(58.0, 106.0)
		var z := rng.randf_range(-64.0, 54.0)
		if _near_signal_tower(x, z, 6.2):
			continue
		_push_dead_tree(sectors.east, x, z, "east", rng)

	# North-West and North-East flooded woodland flanking the central aqueduct sightline.
	for i in 48:
		var x := rng.randf_range(-108.0, -24.0)
		var z := rng.randf_range(-82.5, -71.0)
		if _near_signal_tower(x, z, 6.5):
			continue
		_push_dead_tree(sectors.north, x, z, "north", rng)
	for i in 40:
		var x := rng.randf_range(24.0, 106.0)
		var z := rng.randf_range(-82.5, -71.0)
		if _near_signal_tower(x, z, 6.5):
			continue
		_push_dead_tree(sectors.north, x, z, "north", rng)

	# Sparse drowned groves in South-West & South-East (framing distant city without hiding it).
	for i in 26:
		var side_sign := -1.0 if (i % 2 == 0) else 1.0
		var x := side_sign * rng.randf_range(44.0, 96.0)
		var z := rng.randf_range(61.0, 78.0)
		if _near_signal_tower(x, z, 6.2):
			continue
		_push_dead_tree(sectors.south, x, z, "south", rng)

	# Outer mudbank dead reed & bog sedge tussocks just outside playable edges.
	for i in 90:
		var x := rng.randf_range(-66.0, -55.2)
		var z := rng.randf_range(-64.0, 54.0)
		_push_reed(sectors.west, x, z, "west", rng)
	for i in 90:
		var x := rng.randf_range(55.2, 66.0)
		var z := rng.randf_range(-64.0, 54.0)
		_push_reed(sectors.east, x, z, "east", rng)
	for i in 80:
		var x := rng.randf_range(-64.0, 64.0)
		var z := rng.randf_range(-78.0, -68.4)
		_push_reed(sectors.north, x, z, "north", rng)
	for i in 70:
		var x := rng.randf_range(-64.0, 64.0)
		var z := rng.randf_range(58.4, 69.0)
		_push_reed(sectors.south, x, z, "south", rng)


static func _push_dead_tree(sector: Dictionary, x: float, z: float, side: String, rng: RandomNumberGenerator) -> void:
	var roll := rng.randf()
	var kind := 0 if roll < 0.56 else (1 if roll < 0.84 else 2)
	var h: float
	var r_scale: float
	if kind == 0:
		h = rng.randf_range(16.0, 31.0)
		r_scale = rng.randf_range(0.85, 1.35)
	elif kind == 1:
		h = rng.randf_range(13.0, 23.0)
		r_scale = rng.randf_range(0.95, 1.45)
	else:
		h = rng.randf_range(7.5, 15.5)
		r_scale = rng.randf_range(0.80, 1.30)

	var ground_y := maxf(-0.45, _terrain_height(x, z, side)) - 0.35
	var yaw := rng.randf_range(0.0, TAU)
	var lean_x := rng.randf_range(-0.08, 0.08)
	var lean_z := rng.randf_range(-0.08, 0.08)
	var basis := Basis.from_euler(Vector3(lean_x, yaw, lean_z)).scaled(Vector3(r_scale, h, r_scale))
	var xf := Transform3D(basis, Vector3(x, ground_y, z))

	var shade := rng.randf_range(0.72, 1.08)
	var col := Color(shade * 0.96, shade * 0.99, shade, 1.0)
	var sway := rng.randf_range(0.45, 0.92)
	var custom := Color(MAT_BARK, EM_NONE, sway, rng.randf())

	var bucket: Dictionary = sector.trees[kind]
	bucket.frames.append(xf)
	bucket.colors.append(col)
	bucket.customs.append(custom)


static func _push_reed(sector: Dictionary, x: float, z: float, side: String, rng: RandomNumberGenerator) -> void:
	var gy := _terrain_height(x, z, side)
	if gy > 2.2:
		return
	var y := maxf(-0.36, gy) - 0.08
	var h := rng.randf_range(1.15, 2.55)
	var w := rng.randf_range(0.85, 1.55)
	var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(w, h, w))
	var xf := Transform3D(basis, Vector3(x, y, z))
	var shade := rng.randf_range(0.58, 0.92)
	sector.reeds.frames.append(xf)
	sector.reeds.colors.append(Color(shade * 0.92, shade * 0.96, shade * 0.82, 1.0))
	sector.reeds.customs.append(Color(MAT_BARK, EM_NONE, 0.95, rng.randf()))


# --- 4. Rusting Skeletal Signal Towers & Drooping Catenary Wires ------------

const SIGNAL_TOWERS := [
	# [id, sector, x, z, height, yaw, lean_x, lean_z]
	["W1", "west", -63.0, -48.0, 31.0, 0.25, 0.02, 0.04],
	["W2", "west", -69.0, -2.0, 38.0, -0.10, -0.01, 0.02],
	["W3", "west", -64.0, 44.0, 29.0, 0.42, 0.05, -0.04],
	["N1", "north", -39.0, -74.5, 34.0, 0.08, -0.02, 0.02],
	["N2", "north", 36.0, -75.0, 36.0, -0.14, 0.02, -0.01],
	["E1", "east", 63.0, -42.0, 32.0, -0.22, -0.03, 0.02],
	["E2", "east", 68.5, 8.0, 39.0, 0.12, 0.02, -0.02],
	["E3", "east", 62.5, 46.0, 28.0, -0.35, -0.04, 0.03],
	["S1", "south", -34.0, 68.5, 27.5, 0.18, 0.02, 0.03],
	["S2", "south", 36.0, 69.0, 29.5, -0.15, -0.02, 0.02],
]


static func _near_signal_tower(x: float, z: float, min_dist: float) -> bool:
	var m2 := min_dist * min_dist
	for t: Array in SIGNAL_TOWERS:
		var dx := x - float(t[2])
		var dz := z - float(t[3])
		if dx * dx + dz * dz < m2:
			return true
	return false


static func _build_signal_network(sectors: Dictionary, rng: RandomNumberGenerator) -> void:
	var anchors := {}
	for spec: Array in SIGNAL_TOWERS:
		var tid: String = spec[0]
		var sname: String = spec[1]
		var tx: float = float(spec[2])
		var tz: float = float(spec[3])
		var th: float = float(spec[4])
		var yaw: float = float(spec[5])
		var lx: float = float(spec[6])
		var lz: float = float(spec[7])
		var st: SurfaceTool = sectors[sname].st
		anchors[tid] = _add_signal_tower(st, Vector3(tx, -0.4, tz), th, yaw, lx, lz)

	# Drooping catenary wires strictly within their own exterior sectors!
	# West corridor line (x <= -63).
	_add_wire_bundle(sectors.west.st, anchors.W1, anchors.W2, 5.8, 3, rng)
	_add_wire_bundle(sectors.west.st, anchors.W2, anchors.W3, 6.4, 3, rng)
	# Snapped dangling cables hanging down from W2 & W3 into the bog mist.
	_add_snapped_wire(sectors.west.st, anchors.W2[1], Vector3(-66.5, 2.2, 5.5), 2.4)
	_add_snapped_wire(sectors.west.st, anchors.W3[0], Vector3(-61.5, 1.5, 36.0), 2.0)

	# East corridor line (x >= 62.5).
	_add_wire_bundle(sectors.east.st, anchors.E1, anchors.E2, 6.2, 3, rng)
	_add_wire_bundle(sectors.east.st, anchors.E2, anchors.E3, 5.6, 3, rng)
	_add_snapped_wire(sectors.east.st, anchors.E2[0], Vector3(65.5, 2.8, -1.5), 2.6)
	_add_snapped_wire(sectors.east.st, anchors.E1[1], Vector3(61.0, 2.0, -33.0), 2.2)

	# North line across the northern approach (z <= -74).
	_add_wire_bundle(sectors.north.st, anchors.N1, anchors.N2, 8.8, 2, rng)
	# Outer continuation cables disappearing west & east into the northern mist.
	var nw_far: Array[Vector3] = [Vector3(-92.0, 24.0, -76.5), Vector3(-92.0, 20.5, -76.5)]
	var ne_far: Array[Vector3] = [Vector3(90.0, 25.0, -77.0), Vector3(90.0, 21.0, -77.0)]
	_add_wire_bundle(sectors.north.st, anchors.N1, nw_far, 6.2, 2, rng)
	_add_wire_bundle(sectors.north.st, anchors.N2, ne_far, 6.4, 2, rng)
	# Snapped cables drooping dramatically toward the flooded chasm.
	_add_snapped_wire(sectors.north.st, anchors.N1[1], Vector3(-25.0, 3.0, -75.0), 3.4)
	_add_snapped_wire(sectors.north.st, anchors.N2[1], Vector3(22.0, 2.5, -75.5), 3.2)

	# South line linking back toward the distant walled city (z >= 68).
	_add_wire_bundle(sectors.south.st, anchors.S1, anchors.S2, 7.6, 2, rng)
	var sw_city: Array[Vector3] = [Vector3(-42.0, 22.0, 90.0), Vector3(-42.0, 18.5, 90.0)]
	var se_city: Array[Vector3] = [Vector3(44.0, 23.0, 91.0), Vector3(44.0, 19.5, 91.0)]
	_add_wire_bundle(sectors.south.st, anchors.S1, sw_city, 4.6, 2, rng)
	_add_wire_bundle(sectors.south.st, anchors.S2, se_city, 4.8, 2, rng)


static func _add_signal_tower(
	st: SurfaceTool,
	base_pos: Vector3,
	height: float,
	yaw: float,
	lean_x: float,
	lean_z: float
) -> Array[Vector3]:
	var basis := Basis.from_euler(Vector3(lean_x, yaw, lean_z))
	var stone_col := Color(0.76, 0.78, 0.80, 0.0)
	var iron_col := Color(0.92, 0.86, 0.82, 0.0)
	var dark_iron := Color(0.72, 0.70, 0.70, 0.0)
	var patina_col := Color(0.86, 0.94, 0.90, 0.0)
	var beacon_col := Color(1.0, 0.92, 0.80, 0.0)
	var corona_col := Color(0.88, 0.96, 1.0, 0.0)

	# Flooded stone concrete plinth.
	_st_box(st, base_pos + Vector3(0.0, 1.2, 0.0), Vector3(5.6, 3.0, 5.6), Vector3(0.0, yaw, 0.0), stone_col, MAT_STONE, EM_NONE)

	var r_bot := 2.45
	var r_top := 0.62
	var tiers := 6
	var leg_corners := [
		Vector2(-1.0, -1.0),
		Vector2(1.0, -1.0),
		Vector2(1.0, 1.0),
		Vector2(-1.0, 1.0),
	]

	# 4 tapered lattice legs + horizontal tie rings + X-bracing per tier.
	for ti in tiers:
		var u0 := float(ti) / float(tiers)
		var u1 := float(ti + 1) / float(tiers)
		var y0 := 2.2 + u0 * (height - 4.2)
		var y1 := 2.2 + u1 * (height - 4.2)
		var r0 := lerpf(r_bot, r_top, pow(u0, 0.88))
		var r1 := lerpf(r_bot, r_top, pow(u1, 0.88))
		var leg_r := lerpf(0.20, 0.11, u0)

		for ci in 4:
			var c0: Vector2 = leg_corners[ci]
			var c1: Vector2 = leg_corners[(ci + 1) % 4]
			var p00 := base_pos + basis * Vector3(c0.x * r0, y0, c0.y * r0)
			var p01 := base_pos + basis * Vector3(c0.x * r1, y1, c0.y * r1)
			var p10 := base_pos + basis * Vector3(c1.x * r0, y0, c1.y * r0)
			var p11 := base_pos + basis * Vector3(c1.x * r1, y1, c1.y * r1)

			_st_beam(st, p00, p01, leg_r, iron_col, MAT_IRON, EM_NONE)
			_st_beam(st, p01, p11, 0.09, dark_iron, MAT_IRON, EM_NONE)
			_st_beam(st, p00, p11, 0.075, dark_iron, MAT_IRON, EM_NONE)
			_st_beam(st, p10, p01, 0.075, dark_iron, MAT_IRON, EM_NONE)

	# Mid-height riveted maintenance catwalk ring & rusted acoustic listening horn.
	var deck_y := height * 0.56
	var deck_r := lerpf(r_bot, r_top, 0.56) * 2.55
	_st_box(st, base_pos + basis * Vector3(0.0, deck_y, 0.0), Vector3(deck_r, 0.36, deck_r), Vector3(lean_x, yaw, lean_z), dark_iron, MAT_IRON, EM_NONE)

	# Upper gaslamp semaphore & wire insulator cross-arms (2 tiers).
	var arm_y1 := height - 2.6
	var arm_y2 := height - 6.2
	var arm_w1 := 6.6
	var arm_w2 := 8.4
	_st_box(st, base_pos + basis * Vector3(0.0, arm_y1, 0.0), Vector3(arm_w1, 0.30, 0.34), Vector3(lean_x, yaw, lean_z), iron_col, MAT_IRON, EM_NONE)
	_st_box(st, base_pos + basis * Vector3(0.0, arm_y2, 0.0), Vector3(arm_w2, 0.32, 0.36), Vector3(lean_x, yaw, lean_z), iron_col, MAT_IRON, EM_NONE)

	# Angled semaphore blades + patina ceramic insulators + storm corona spark rings.
	for sx in [-1.0, 1.0]:
		var ins1 := base_pos + basis * Vector3(sx * (arm_w1 * 0.44), arm_y1 - 0.55, 0.0)
		var ins2 := base_pos + basis * Vector3(sx * (arm_w2 * 0.45), arm_y2 - 0.55, 0.0)
		_st_cyl(st, ins1, 0.22, 0.14, 0.72, 6, Vector3(lean_x, yaw, lean_z), patina_col, MAT_PATINA, EM_NONE)
		_st_cyl(st, ins2, 0.22, 0.14, 0.72, 6, Vector3(lean_x, yaw, lean_z), patina_col, MAT_PATINA, EM_NONE)
		_st_cyl(st, ins1 - Vector3(0.0, 0.18, 0.0), 0.26, 0.26, 0.18, 6, Vector3.ZERO, corona_col, MAT_PATINA, EM_CORONA)

	# Asymmetric industrial semaphore paddle jutting from upper mast.
	var sem_p := base_pos + basis * Vector3(2.2, arm_y1 + 1.15, 0.4)
	_st_box(st, sem_p, Vector3(2.6, 0.55, 0.14), Vector3(lean_x, yaw, 0.34), patina_col, MAT_PATINA, EM_NONE)

	# Lightning arrester needle + glowing phase-reactive gaslamp signal beacon at crown.
	var top_p := base_pos + basis * Vector3(0.0, height + 1.4, 0.0)
	_st_cyl(st, base_pos + basis * Vector3(0.0, height + 2.5, 0.0), 0.11, 0.03, 5.2, 6, Vector3(lean_x, yaw, lean_z), iron_col, MAT_IRON, EM_NONE)
	_st_box(st, top_p, Vector3(0.95, 1.35, 0.95), Vector3(lean_x, yaw, lean_z), beacon_col, MAT_PATINA, EM_BEACON)
	# Hood cap above the gaslamp beacon.
	_st_cyl(st, top_p + Vector3(0.0, 0.92, 0.0), 0.85, 0.18, 0.55, 6, Vector3(lean_x, yaw, lean_z), dark_iron, MAT_IRON, EM_NONE)

	# Return wire anchor points (upper and lower insulator tips).
	return [
		base_pos + basis * Vector3(arm_w1 * 0.42, arm_y1 - 0.85, 0.0),
		base_pos + basis * Vector3(-arm_w2 * 0.42, arm_y2 - 0.85, 0.0),
	]


static func _add_wire_bundle(
	st: SurfaceTool,
	a_pts: Array[Vector3],
	b_pts: Array[Vector3],
	sag: float,
	count: int,
	rng: RandomNumberGenerator
) -> void:
	for k in count:
		var p0: Vector3 = a_pts[k % a_pts.size()]
		var p1: Vector3 = b_pts[k % b_pts.size()]
		var off := Vector3(rng.randf_range(-0.6, 0.6), -float(k) * 0.75, rng.randf_range(-0.6, 0.6))
		_add_catenary_wire(st, p0 + off, p1 + off, sag + float(k) * 0.85, 14, 0.068)


static func _add_snapped_wire(st: SurfaceTool, p0: Vector3, p1: Vector3, droop: float) -> void:
	_add_catenary_wire(st, p0, p1, droop, 10, 0.062, true)


static func _add_catenary_wire(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	sag: float,
	segs: int,
	radius: float,
	snapped: bool = false
) -> void:
	var uv2 := Vector2(MAT_WIRE, EM_NONE)
	var prev_p := p0
	var prev_col := Color(0.85, 0.88, 0.90, 0.0)
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var drop := (4.0 * t * (1.0 - t) * sag) if not snapped else (t * t * droop_scale(sag))
		var cur_p := p0.lerp(p1, t) - Vector3(0.0, drop, 0.0)
		var sway_w := (4.0 * t * (1.0 - t)) if not snapped else (t * 0.85)
		var cur_col := Color(0.85, 0.88, 0.90, clampf(sway_w, 0.0, 1.0))
		_st_wire_seg(st, prev_p, cur_p, radius, prev_col, cur_col, uv2)
		prev_p = cur_p
		prev_col = cur_col


static func droop_scale(sag: float) -> float:
	return sag * 1.15


# --- 5. Distant Walled City Skyline & Outlying Industrial Towers ------------

static func _build_distant_city(sectors: Dictionary, rng: RandomNumberGenerator) -> void:
	var st_s: SurfaceTool = sectors.south.st
	var stone_dark := Color(0.68, 0.70, 0.74, 0.0)
	var stone_mid := Color(0.84, 0.86, 0.88, 0.0)
	var patina_col := Color(0.84, 0.92, 0.88, 0.0)
	var iron_col := Color(0.76, 0.74, 0.76, 0.0)
	var win_col := Color(1.0, 0.90, 0.76, 0.0)

	# Massive medieval-industrial city curtain wall along z ~ 88..93 (south horizon).
	for wx in range(-84, 90, 18):
		var wz := 89.5 + absf(float(wx)) * 0.08
		_st_box(st_s, Vector3(float(wx), 9.0, wz), Vector3(18.5, 19.0, 4.4), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
		# Bastion buttress tower at wall joints.
		_st_cyl(st_s, Vector3(float(wx) + 9.0, 11.5, wz - 1.2), 3.4, 3.1, 24.0, 8, Vector3.ZERO, stone_mid, MAT_STONE, EM_NONE)
		_st_cyl(st_s, Vector3(float(wx) + 9.0, 25.0, wz - 1.2), 3.6, 0.35, 5.2, 8, Vector3.ZERO, patina_col, MAT_PATINA, EM_NONE)

	# Monumental Gothic-industrial Cathedral / Citadel Spire (x=12, z=104).
	var cx := 12.0
	var cz := 104.0
	_st_box(st_s, Vector3(cx, 18.0, cz), Vector3(18.0, 36.0, 14.0), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
	_st_box(st_s, Vector3(cx, 38.0, cz), Vector3(9.5, 18.0, 9.5), Vector3.ZERO, stone_mid, MAT_STONE, EM_NONE)
	_st_cyl(st_s, Vector3(cx, 54.5, cz), 5.2, 0.25, 18.0, 6, Vector3.ZERO, patina_col, MAT_PATINA, EM_NONE)
	_st_box(st_s, Vector3(cx, 26.0, cz - 7.15), Vector3(6.8, 12.0, 0.25), Vector3.ZERO, win_col, MAT_STONE, EM_WINDOWS)
	_st_box(st_s, Vector3(cx, 41.0, cz - 4.9), Vector3(2.4, 4.6, 0.25), Vector3.ZERO, win_col, MAT_PATINA, EM_BEACON)

	# Gasometer iron lattice dome (x=-44, z=99).
	var gx := -44.0
	var gz := 99.0
	_st_cyl(st_s, Vector3(gx, 14.0, gz), 11.5, 11.5, 24.0, 12, Vector3.ZERO, iron_col, MAT_IRON, EM_NONE)
	_st_cyl(st_s, Vector3(gx, 28.0, gz), 11.4, 5.2, 5.2, 12, Vector3.ZERO, patina_col, MAT_PATINA, EM_NONE)
	for gi in 8:
		var ga := TAU * float(gi) / 8.0
		var gp := Vector3(gx + cos(ga) * 12.2, 16.5, gz + sin(ga) * 12.2)
		_st_box(st_s, gp, Vector3(0.75, 31.0, 0.75), Vector3(0.0, -ga, 0.0), iron_col, MAT_IRON, EM_NONE)

	# Tiered dark industrial tenements, clock-towers & gaslamp-lit city blocks behind the curtain wall.
	for i in 26:
		var bx := lerpf(-84.0, 84.0, float(i) / 25.0) + rng.randf_range(-2.6, 2.6)
		var bz := rng.randf_range(95.0, 115.0)
		var bw := rng.randf_range(7.0, 14.5)
		var bd := rng.randf_range(7.0, 13.0)
		var bh := rng.randf_range(18.0, 39.0)
		var b_mat := MAT_STONE if (i % 3 != 0) else MAT_IRON
		_st_box(st_s, Vector3(bx, bh * 0.5, bz), Vector3(bw, bh, bd), Vector3.ZERO, stone_dark, b_mat, EM_NONE)
		# Pitched roof or spire crown.
		if i % 2 == 0:
			_st_cyl(st_s, Vector3(bx, bh + 3.8, bz), bw * 0.52, 0.35, 7.6, 4, Vector3(0.0, PI * 0.25, 0.0), patina_col, MAT_PATINA, EM_NONE)
		# Warm gaslamp window facade facing north toward the Reach.
		if rng.randf() > 0.22:
			_st_box(
				st_s,
				Vector3(bx, bh * 0.56, bz - bd * 0.51),
				Vector3(bw * 0.76, bh * 0.52, 0.24),
				Vector3.ZERO,
				win_col,
				MAT_STONE,
				EM_WINDOWS
			)

	# Tall smoking foundry chimneys along southern industrial fringe + drifting coal-smoke plumes.
	var chimneys := [
		Vector3(-24.0, 44.0, 97.0),
		Vector3(-16.0, 38.0, 102.0),
		Vector3(38.0, 46.0, 99.0),
		Vector3(48.0, 36.0, 104.0),
		Vector3(-64.0, 40.0, 101.0),
	]
	for ch: Vector3 in chimneys:
		var ch_h := ch.y
		_st_cyl(st_s, Vector3(ch.x, ch_h * 0.5, ch.z), 2.55, 1.35, ch_h, 8, Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
		_st_cyl(st_s, Vector3(ch.x, ch_h - 0.5, ch.z), 1.65, 1.65, 1.2, 8, Vector3.ZERO, iron_col, MAT_IRON, EM_NONE)
		# Glowing furnace warning beacon near stack crown.
		_st_box(st_s, Vector3(ch.x, ch_h - 2.4, ch.z - 1.65), Vector3(0.75, 0.75, 0.4), Vector3.ZERO, win_col, MAT_PATINA, EM_BEACON)
		# Drifting smoke puffs rising from chimney mouth.
		for pi in 6:
			sectors.south.mist.frames.append(Transform3D(Basis.IDENTITY, Vector3(ch.x, ch_h + 0.8, ch.z)))
			sectors.south.mist.colors.append(Color.WHITE)
			sectors.south.mist.customs.append(Color(float(pi) / 6.0, 0.065, 5.2, 1.0))

	# Outlying ruined pumping tower & smokestack on far East (x=94, z=-22) and far West ridge (x=-98, z=-30).
	var st_e: SurfaceTool = sectors.east.st
	_st_box(st_e, Vector3(94.0, 15.0, -22.0), Vector3(11.0, 30.0, 10.0), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
	_st_cyl(st_e, Vector3(94.0, 33.5, -22.0), 6.2, 0.4, 7.6, 4, Vector3(0.0, PI * 0.25, 0.0), patina_col, MAT_PATINA, EM_NONE)
	_st_cyl(st_e, Vector3(101.0, 22.0, -15.0), 2.1, 1.2, 44.0, 8, Vector3.ZERO, iron_col, MAT_IRON, EM_NONE)
	_st_box(st_e, Vector3(88.4, 21.0, -22.0), Vector3(0.25, 5.5, 4.2), Vector3.ZERO, win_col, MAT_STONE, EM_WINDOWS)
	for pi in 5:
		sectors.east.mist.frames.append(Transform3D(Basis.IDENTITY, Vector3(101.0, 44.5, -15.0)))
		sectors.east.mist.colors.append(Color.WHITE)
		sectors.east.mist.customs.append(Color(float(pi) / 5.0, 0.07, 4.8, 1.0))

	var st_w: SurfaceTool = sectors.west.st
	_st_box(st_w, Vector3(-98.0, 13.0, -30.0), Vector3(9.5, 26.0, 9.5), Vector3(0.0, 0.24, 0.04), stone_dark, MAT_STONE, EM_NONE)
	_st_cyl(st_w, Vector3(-98.0, 29.0, -30.0), 5.4, 0.45, 7.2, 4, Vector3(0.0, 0.78, 0.04), patina_col, MAT_PATINA, EM_NONE)
	_st_box(st_w, Vector3(-93.1, 18.0, -29.0), Vector3(0.3, 1.4, 0.9), Vector3.ZERO, win_col, MAT_PATINA, EM_BEACON)


# --- 6. Low Fen-Mist Billows (Strictly Outside Playable Rect) ---------------

static func _build_fen_mist(sectors: Dictionary, rng: RandomNumberGenerator) -> void:
	for i in 26:
		var x := rng.randf_range(-88.0, 88.0)
		var z := rng.randf_range(-86.0, -76.5)
		_push_mist(sectors.north, Vector3(x, rng.randf_range(1.2, 3.8), z), rng.randf_range(9.0, 15.0), rng)
	for i in 22:
		var x := rng.randf_range(-84.0, -63.0)
		var z := rng.randf_range(-62.0, 52.0)
		_push_mist(sectors.west, Vector3(x, rng.randf_range(1.0, 3.4), z), rng.randf_range(8.5, 14.0), rng)
	for i in 22:
		var x := rng.randf_range(63.0, 84.0)
		var z := rng.randf_range(-62.0, 52.0)
		_push_mist(sectors.east, Vector3(x, rng.randf_range(1.0, 3.4), z), rng.randf_range(8.5, 14.0), rng)
	for i in 18:
		var x := rng.randf_range(-78.0, 78.0)
		var z := rng.randf_range(66.5, 82.0)
		_push_mist(sectors.south, Vector3(x, rng.randf_range(1.2, 3.6), z), rng.randf_range(9.0, 14.5), rng)


static func _push_mist(sector: Dictionary, pos: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	sector.mist.frames.append(Transform3D(Basis.IDENTITY, pos))
	sector.mist.colors.append(Color.WHITE)
	sector.mist.customs.append(Color(rng.randf(), rng.randf_range(0.032, 0.055), size, 0.0))


# --- 7. Looming Storm Front (Northern Horizon Curved Thunderhead Wall) ------

static func _build_storm_front(container: Node3D, storm_mat: ShaderMaterial) -> Node3D:
	var rig := Node3D.new()
	rig.name = "storm_front"
	container.add_child(rig)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 3 stacked curved thunderhead cloud ribbons sweeping across the northern sky
	# (strictly z <= -78 and within camera.far = 180m from the entire playable arena).
	var decks := [
		# [radius, y_bot, y_top, arc_half_rad, seed, opacity]
		[104.0, 26.0, 76.0, 1.15, 0.11, 0.92],
		[95.0, 20.0, 62.0, 1.05, 0.47, 0.78],
		[86.0, 34.0, 72.0, 0.92, 0.83, 0.68],
	]
	var center_z := -5.0
	for deck: Array in decks:
		var rad: float = float(deck[0])
		var y_bot: float = float(deck[1])
		var y_top: float = float(deck[2])
		var half_a: float = float(deck[3])
		var l_seed: float = float(deck[4])
		var opac: float = float(deck[5])
		var segs := 20
		var col := Color(0.1, l_seed, opac, 1.0)
		for i in segs:
			var u0 := float(i) / float(segs)
			var u1 := float(i + 1) / float(segs)
			var a0 := lerpf(-half_a, half_a, u0)
			var a1 := lerpf(-half_a, half_a, u1)
			# Keep strictly north of z <= -78.
			var z0 := minf(-78.5, center_z - cos(a0) * rad)
			var z1 := minf(-78.5, center_z - cos(a1) * rad)
			var x0 := sin(a0) * rad
			var x1 := sin(a1) * rad
			var top_pull := 0.88
			var p00 := Vector3(x0, y_bot, z0)
			var p10 := Vector3(x1, y_bot, z1)
			var p11 := Vector3(x1 * top_pull, y_top, minf(-76.0, z1 + 7.0))
			var p01 := Vector3(x0 * top_pull, y_top, minf(-76.0, z0 + 7.0))
			_st_tri_uv(st, p00, p10, p11, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), col)
			_st_tri_uv(st, p00, p11, p01, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0), col)

	# 2 descending translucent rain-curtain sheets hanging below the storm shelf.
	var curtains := [
		[96.0, 2.0, 44.0, 0.88, 0.25, 0.85],
		[88.0, 4.0, 38.0, 0.72, 0.69, 0.72],
	]
	for cur: Array in curtains:
		var rad: float = float(cur[0])
		var y_bot: float = float(cur[1])
		var y_top: float = float(cur[2])
		var half_a: float = float(cur[3])
		var l_seed: float = float(cur[4])
		var opac: float = float(cur[5])
		var segs := 16
		var col := Color(0.9, l_seed, opac, 1.0)
		for i in segs:
			var u0 := float(i) / float(segs)
			var u1 := float(i + 1) / float(segs)
			var a0 := lerpf(-half_a, half_a, u0)
			var a1 := lerpf(-half_a, half_a, u1)
			var z0 := minf(-80.0, center_z - cos(a0) * rad)
			var z1 := minf(-80.0, center_z - cos(a1) * rad)
			var x0 := sin(a0) * rad
			var x1 := sin(a1) * rad
			var p00 := Vector3(x0, y_bot, z0)
			var p10 := Vector3(x1, y_bot, z1)
			var p11 := Vector3(x1, y_top, z1)
			var p01 := Vector3(x0, y_top, z0)
			_st_tri_uv(st, p00, p10, p11, Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0), col)
			_st_tri_uv(st, p00, p11, p01, Vector2(u0, 1.0), Vector2(u1, 0.0), Vector2(u0, 0.0), col)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "storm_front_clouds"
	mi.mesh = st.commit()
	mi.material_override = storm_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(mi)
	return rig


# --- 8. Dramatic Eerie Sky Anomaly ("The Grey Crown") -----------------------

static func _build_sky_anomaly(
	container: Node3D,
	anomaly_mat: ShaderMaterial,
	hero_mat: ShaderMaterial,
	rng: RandomNumberGenerator
) -> Dictionary:
	var rig := Node3D.new()
	rig.name = "sky_anomaly"
	rig.position = ANOMALY_POS
	container.add_child(rig)

	# Tilted face oriented downward toward the playable lowlands so the rift looms overhead.
	var face := Node3D.new()
	face.name = "rift_face"
	face.rotation.x = deg_to_rad(20.0)
	rig.add_child(face)

	# Layer A: Outer atmospheric vortex disc + hollow dark void-eye (radius 30m).
	var outer_mi := MeshInstance3D.new()
	outer_mi.name = "anomaly_vortex_disc"
	outer_mi.mesh = _make_dished_disc_mesh(30.0, 4.8, 24, Color(0.15, 0.0, 0.0, 1.0))
	outer_mi.material_override = anomaly_mat
	outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(outer_mi)

	# Layer B: Inner razor corona & forked static arcs (radius 21m, offset slightly forward).
	var corona_mi := MeshInstance3D.new()
	corona_mi.name = "anomaly_corona_halo"
	corona_mi.position = Vector3(0.0, 0.0, 1.8)
	corona_mi.mesh = _make_dished_disc_mesh(21.0, 2.0, 22, Color(0.52, 0.0, 0.0, 1.0))
	corona_mi.material_override = anomaly_mat
	corona_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(corona_mi)

	# Layer C: Counter-rotating rings of suspended jagged iron & stone debris shards.
	var ring_inner := MeshInstance3D.new()
	ring_inner.name = "anomaly_shards_inner"
	ring_inner.position = Vector3(0.0, 0.0, 2.4)
	ring_inner.mesh = _make_shard_ring_mesh(11.0, 14.5, 22, 1.15, rng)
	ring_inner.material_override = hero_mat
	ring_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(ring_inner)

	var ring_outer := MeshInstance3D.new()
	ring_outer.name = "anomaly_shards_outer"
	ring_outer.position = Vector3(0.0, 0.0, 1.0)
	ring_outer.mesh = _make_shard_ring_mesh(16.0, 20.5, 28, 1.35, rng)
	ring_outer.material_override = hero_mat
	ring_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(ring_outer)

	# Layer D: Descending ionized sky-curtains hanging down toward the broken aqueduct (y 28..54).
	var curtain := MeshInstance3D.new()
	curtain.name = "anomaly_sky_curtains"
	curtain.mesh = _make_sky_curtain_mesh(10.0, 15.5, 25.0, 24)
	curtain.material_override = anomaly_mat
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(curtain)

	return {
		"rig": rig,
		"ring_inner": ring_inner,
		"ring_outer": ring_outer,
		"curtain": curtain,
	}


static func _make_dished_disc_mesh(radius: float, dish_depth: float, segs: int, col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 5
	for ri in rings:
		var r0 := radius * float(ri) / float(rings)
		var r1 := radius * float(ri + 1) / float(rings)
		var z0 := -dish_depth * (1.0 - pow(float(ri) / float(rings), 2.0))
		var z1 := -dish_depth * (1.0 - pow(float(ri + 1) / float(rings), 2.0))
		for si in segs:
			var a0 := TAU * float(si) / float(segs)
			var a1 := TAU * float(si + 1) / float(segs)
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, z0)
			var p10 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
			var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)
			var p01 := Vector3(cos(a0) * r1, sin(a0) * r1, z1)
			var uv00 := Vector2(0.5 + (p00.x / radius) * 0.5, 0.5 + (p00.y / radius) * 0.5)
			var uv10 := Vector2(0.5 + (p10.x / radius) * 0.5, 0.5 + (p10.y / radius) * 0.5)
			var uv11 := Vector2(0.5 + (p11.x / radius) * 0.5, 0.5 + (p11.y / radius) * 0.5)
			var uv01 := Vector2(0.5 + (p01.x / radius) * 0.5, 0.5 + (p01.y / radius) * 0.5)
			if ri == 0:
				_st_tri_uv(st, p00, p11, p01, uv00, uv11, uv01, col)
			else:
				_st_tri_uv(st, p00, p10, p11, uv00, uv10, uv11, col)
				_st_tri_uv(st, p00, p11, p01, uv00, uv11, uv01, col)
	st.generate_normals()
	return st.commit()


static func _make_shard_ring_mesh(
	r_min: float,
	r_max: float,
	count: int,
	scale_mul: float,
	rng: RandomNumberGenerator
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var a := TAU * float(i) / float(count) + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(r_min, r_max)
		var pos := Vector3(cos(a) * r, sin(a) * r, rng.randf_range(-1.8, 1.8))
		var sz := Vector3(
			rng.randf_range(0.55, 1.65) * scale_mul,
			rng.randf_range(1.6, 4.2) * scale_mul,
			rng.randf_range(0.45, 1.25) * scale_mul
		)
		var rot := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6), a + PI * 0.5 + rng.randf_range(-0.25, 0.25))
		var mat_t := MAT_IRON if (i % 2 == 0) else MAT_STONE
		var em_t := EM_CORONA if (i % 5 == 0) else EM_NONE
		var col := Color(0.55, 0.58, 0.65, 0.0) if em_t == EM_NONE else Color(0.95, 0.90, 1.0, 0.0)
		_st_box(st, pos, sz, rot, col, mat_t, em_t)
	st.generate_normals()
	return st.commit()


static func _make_sky_curtain_mesh(r_top: float, r_bot: float, drop_h: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.90, 0.0, 0.0, 1.0)
	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := TAU * u0
		var a1 := TAU * u1
		var p00 := Vector3(cos(a0) * r_top, -1.5, sin(a0) * r_top * 0.34)
		var p10 := Vector3(cos(a1) * r_top, -1.5, sin(a1) * r_top * 0.34)
		var p11 := Vector3(cos(a1) * r_bot, -1.5 - drop_h, sin(a1) * r_bot * 0.34)
		var p01 := Vector3(cos(a0) * r_bot, -1.5 - drop_h, sin(a0) * r_bot * 0.34)
		_st_tri_uv(st, p00, p10, p11, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), col)
		_st_tri_uv(st, p00, p11, p01, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0), col)
	st.generate_normals()
	return st.commit()


# --- 9. Non-Obstructing Weather Volumes (Rain Streaks & Shifting Ash) -------

static func _build_weather_volumes(
	container: Node3D,
	rain_mat: ShaderMaterial,
	ash_mat: ShaderMaterial,
	rng: RandomNumberGenerator
) -> void:
	var weather_aabb := AABB(Vector3(-82.0, -2.0, -96.0), Vector3(164.0, 42.0, 182.0))

	# Rain streaks (760 camera-wrapping non-obstructing rain streaks).
	var rain_count := 760
	var rain_mm := MultiMesh.new()
	rain_mm.transform_format = MultiMesh.TRANSFORM_3D
	rain_mm.use_custom_data = true
	rain_mm.mesh = _unit_quad
	rain_mm.instance_count = rain_count
	for i in rain_count:
		rain_mm.set_instance_transform(i, Transform3D.IDENTITY)
		rain_mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var rain_mmi := MultiMeshInstance3D.new()
	rain_mmi.name = "weather_rain_streaks"
	rain_mmi.multimesh = rain_mm
	rain_mmi.material_override = rain_mat
	rain_mmi.custom_aabb = weather_aabb
	rain_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	container.add_child(rain_mmi)

	# Shifting lowland ash & anomalous ember-spores (440 camera-wrapping motes).
	var ash_count := 440
	var ash_mm := MultiMesh.new()
	ash_mm.transform_format = MultiMesh.TRANSFORM_3D
	ash_mm.use_custom_data = true
	ash_mm.mesh = _unit_quad
	ash_mm.instance_count = ash_count
	for i in ash_count:
		ash_mm.set_instance_transform(i, Transform3D.IDENTITY)
		ash_mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var ash_mmi := MultiMeshInstance3D.new()
	ash_mmi.name = "weather_shifting_ash"
	ash_mmi.multimesh = ash_mm
	ash_mmi.material_override = ash_mat
	ash_mmi.custom_aabb = weather_aabb
	ash_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	container.add_child(ash_mmi)


# --- Sector Batching & Commit -----------------------------------------------

static func _new_sector() -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return {
		"st": st,
		"trees": [
			{"frames": [] as Array[Transform3D], "colors": [] as Array[Color], "customs": [] as Array[Color]},
			{"frames": [] as Array[Transform3D], "colors": [] as Array[Color], "customs": [] as Array[Color]},
			{"frames": [] as Array[Transform3D], "colors": [] as Array[Color], "customs": [] as Array[Color]},
		],
		"reeds": {"frames": [] as Array[Transform3D], "colors": [] as Array[Color], "customs": [] as Array[Color]},
		"mist": {"frames": [] as Array[Transform3D], "colors": [] as Array[Color], "customs": [] as Array[Color]},
	}


static func _commit_sector(
	container: Node3D,
	sname: String,
	sec: Dictionary,
	hero_mat: ShaderMaterial,
	inst_mat: ShaderMaterial,
	mist_mat: ShaderMaterial
) -> void:
	var st: SurfaceTool = sec.st
	st.generate_normals()
	var static_mesh := st.commit()
	if static_mesh != null and static_mesh.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.name = "reach_%s_static" % sname
		mi.mesh = static_mesh
		mi.material_override = hero_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(mi)

	var tree_meshes: Array[Mesh] = [_tree_spire_mesh, _tree_fork_mesh, _tree_snag_mesh]
	for kind in 3:
		var b: Dictionary = sec.trees[kind]
		if not (b.frames as Array).is_empty():
			_spawn_multimesh(
				container,
				"reach_%s_trees_%d" % [sname, kind],
				tree_meshes[kind],
				inst_mat,
				b.frames,
				b.colors,
				b.customs,
				false,
				Vector3(0.65, 0.5, 0.65)
			)

	var r: Dictionary = sec.reeds
	if not (r.frames as Array).is_empty():
		_spawn_multimesh(
			container,
			"reach_%s_reeds" % sname,
			_reed_mesh,
			inst_mat,
			r.frames,
			r.colors,
			r.customs,
			false,
			Vector3(0.5, 0.4, 0.5)
		)

	var m: Dictionary = sec.mist
	if not (m.frames as Array).is_empty():
		_spawn_multimesh(
			container,
			"reach_%s_mist" % sname,
			_unit_quad,
			mist_mat,
			m.frames,
			m.colors,
			m.customs,
			false,
			Vector3(8.5, 16.0, 8.5)
		)


# --- Original Procedural Dead Tree & Reed Mesh Builders ---------------------

static func _ensure_cached_assets() -> void:
	if _unit_quad == null:
		_unit_quad = QuadMesh.new()
		_unit_quad.size = Vector2.ONE
	if _tree_spire_mesh == null:
		_tree_spire_mesh = _make_dead_spire_mesh()
	if _tree_fork_mesh == null:
		_tree_fork_mesh = _make_dead_fork_mesh()
	if _tree_snag_mesh == null:
		_tree_snag_mesh = _make_dead_snag_mesh()
	if _reed_mesh == null:
		_reed_mesh = _make_reed_clump_mesh()
	if _fen_water_shader == null:
		_fen_water_shader = Shader.new()
		_fen_water_shader.code = FEN_WATER_SHADER_CODE
	if _leak_shader == null:
		_leak_shader = Shader.new()
		_leak_shader.code = AQUEDUCT_LEAK_SHADER_CODE
	if _storm_front_shader == null:
		_storm_front_shader = Shader.new()
		_storm_front_shader.code = STORM_FRONT_SHADER_CODE
	if _anomaly_shader == null:
		_anomaly_shader = Shader.new()
		_anomaly_shader.code = ANOMALY_SHADER_CODE
	if _rain_shader == null:
		_rain_shader = Shader.new()
		_rain_shader.code = RAIN_SHADER_CODE
	if _ash_shader == null:
		_ash_shader = Shader.new()
		_ash_shader.code = ASH_SHADER_CODE
	if _mist_shader == null:
		_mist_shader = Shader.new()
		_mist_shader.code = MIST_PLUME_SHADER_CODE


static func _make_dead_spire_mesh() -> ArrayMesh:
	# Tall stripped dead conifer/larch spire (normalized height = 1.0, radius ~ 0.35 at base).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color.WHITE
	# Root flare + tapered crooked 3-section trunk.
	_st_cyl(st, Vector3(0.0, 0.14, 0.0), 0.48, 0.28, 0.28, 6, Vector3.ZERO, c, MAT_BARK, EM_NONE)
	_st_cyl(st, Vector3(0.04, 0.44, -0.02), 0.28, 0.16, 0.34, 6, Vector3(0.03, 0.0, -0.04), c, MAT_BARK, EM_NONE)
	_st_cyl(st, Vector3(0.02, 0.78, 0.02), 0.16, 0.045, 0.38, 5, Vector3(-0.04, 0.0, 0.03), c, MAT_BARK, EM_NONE)

	# 12 asymmetric skeletal dead boughs + drooping twigs.
	for i in 12:
		var frac := 0.28 + float(i) * 0.056
		var ang := float(i) * 2.39996
		var blen := lerpf(2.35, 0.65, float(i) / 11.0) * (0.78 + 0.34 * sin(float(i) * 3.7))
		var droop := -0.025 if (i % 3 != 0) else 0.020
		var p0 := Vector3(0.02, frac, 0.0)
		var p1 := p0 + Vector3(cos(ang) * blen, droop, sin(ang) * blen)
		var brad := lerpf(0.085, 0.032, float(i) / 11.0)
		_st_taper_branch(st, p0, p1, brad, brad * 0.32, c)
		if i % 2 == 0 and blen > 1.0:
			var mid := p0.lerp(p1, 0.58)
			var twig_a := ang + (0.65 if i % 4 == 0 else -0.65)
			var p2 := mid + Vector3(cos(twig_a) * blen * 0.46, -0.02, sin(twig_a) * blen * 0.46)
			_st_taper_branch(st, mid, p2, brad * 0.55, brad * 0.18, c)

	st.generate_normals()
	return st.commit()


static func _make_dead_fork_mesh() -> ArrayMesh:
	# Gnarled lightning-blasted bog alder/oak forking into jagged limbs (normalized height = 1.0).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color.WHITE
	_st_cyl(st, Vector3(0.0, 0.16, 0.0), 0.58, 0.36, 0.32, 6, Vector3.ZERO, c, MAT_BARK, EM_NONE)
	_st_cyl(st, Vector3(0.06, 0.42, 0.03), 0.36, 0.25, 0.28, 6, Vector3(0.06, 0.0, -0.07), c, MAT_BARK, EM_NONE)

	var fork_base := Vector3(0.08, 0.52, 0.04)
	var limbs := [
		[Vector3(1.55, 0.88, 0.85), Vector3(2.45, 0.99, 1.30)],
		[Vector3(-1.35, 0.84, 0.95), Vector3(-2.25, 0.94, 1.55)],
		[Vector3(0.25, 0.86, -1.45), Vector3(0.65, 1.00, -2.30)],
	]
	for l: Array in limbs:
		var mid: Vector3 = l[0]
		var tip: Vector3 = l[1]
		_st_taper_branch(st, fork_base, mid, 0.19, 0.11, c)
		_st_taper_branch(st, mid, tip, 0.11, 0.035, c)
		var spur := mid + Vector3((tip.z - mid.z) * 0.65, 0.06, -(tip.x - mid.x) * 0.65)
		_st_taper_branch(st, mid, spur, 0.085, 0.025, c)

	st.generate_normals()
	return st.commit()


static func _make_dead_snag_mesh() -> ArrayMesh:
	# Crooked drowned mire snag / snapped stump (normalized height = 1.0).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color.WHITE
	_st_cyl(st, Vector3(0.0, 0.22, 0.0), 0.50, 0.28, 0.44, 6, Vector3(0.08, 0.0, -0.09), c, MAT_BARK, EM_NONE)
	_st_taper_branch(st, Vector3(0.08, 0.40, -0.04), Vector3(0.55, 0.96, -0.35), 0.24, 0.05, c)
	_st_taper_branch(st, Vector3(0.18, 0.56, -0.10), Vector3(-1.10, 0.82, 0.65), 0.13, 0.035, c)
	_st_taper_branch(st, Vector3(0.32, 0.72, -0.18), Vector3(1.35, 0.88, 0.45), 0.10, 0.03, c)
	st.generate_normals()
	return st.commit()


static func _make_reed_clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color.WHITE
	var uv2 := Vector2(MAT_BARK, EM_NONE)
	for i in 7:
		var a := TAU * float(i) / 7.0 + float(i % 2) * 0.25
		var dx := cos(a)
		var dz := sin(a)
		var px := -dz * 0.045
		var pz := dx * 0.045
		var h := 0.75 + 0.25 * sin(float(i) * 2.1)
		var lean := 0.26 + 0.12 * cos(float(i) * 1.7)
		var b0 := Vector3(dx * 0.14 - px, 0.0, dz * 0.14 - pz)
		var b1 := Vector3(dx * 0.14 + px, 0.0, dz * 0.14 + pz)
		var tip := Vector3(dx * (0.14 + lean), h, dz * (0.14 + lean))
		_st_tri_mat(st, b0, b1, tip, c, uv2)
		_st_tri_mat(st, b1, b0, tip, c, uv2)
	st.generate_normals()
	return st.commit()


# --- SurfaceTool Geometry Primitives ----------------------------------------

static func _st_taper_branch(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	r0: float,
	r1: float,
	col: Color
) -> void:
	var d := p1 - p0
	var length := d.length()
	if length < 0.001:
		return
	var up := d / length
	var ref := Vector3.UP if absf(up.y) < 0.92 else Vector3.RIGHT
	var side := up.cross(ref).normalized()
	var fwd := side.cross(up).normalized()
	var uv2 := Vector2(MAT_BARK, EM_NONE)
	var segs := 4
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var n0 := side * cos(a0) + fwd * sin(a0)
		var n1 := side * cos(a1) + fwd * sin(a1)
		var b0 := p0 + n0 * r0
		var b1 := p0 + n1 * r0
		var t0 := p1 + n0 * r1
		var t1 := p1 + n1 * r1
		_st_tri_mat(st, b0, t0, t1, col, uv2)
		_st_tri_mat(st, b0, t1, b1, col, uv2)


static func _st_beam(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	rad: float,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	var d := p1 - p0
	var length := d.length()
	if length < 0.001:
		return
	var up := d / length
	var ref := Vector3.UP if absf(up.y) < 0.92 else Vector3.RIGHT
	var side := up.cross(ref).normalized() * rad
	var fwd := side.cross(up).normalized() * rad
	var uv2 := Vector2(mat_type, em_mode)
	var ring0 := [p0 - side - fwd, p0 + side - fwd, p0 + side + fwd, p0 - side + fwd]
	var ring1 := [p1 - side - fwd, p1 + side - fwd, p1 + side + fwd, p1 - side + fwd]
	for i in 4:
		var ni := (i + 1) % 4
		_st_tri_mat(st, ring0[i], ring1[i], ring1[ni], col, uv2)
		_st_tri_mat(st, ring0[i], ring1[ni], ring0[ni], col, uv2)


static func _st_wire_seg(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	rad: float,
	col0: Color,
	col1: Color,
	uv2: Vector2
) -> void:
	var d := p1 - p0
	var length := d.length()
	if length < 0.001:
		return
	var up := d / length
	var ref := Vector3.UP if absf(up.y) < 0.92 else Vector3.RIGHT
	var side := up.cross(ref).normalized() * rad
	var fwd := side.cross(up).normalized() * rad
	# 3-sided prism tube with per-end sway color so cables stay pinned to insulators.
	var r0 := [p0 + side, p0 - side * 0.5 + fwd * 0.866, p0 - side * 0.5 - fwd * 0.866]
	var r1 := [p1 + side, p1 - side * 0.5 + fwd * 0.866, p1 - side * 0.5 - fwd * 0.866]
	for i in 3:
		var ni := (i + 1) % 3
		st.set_color(col0); st.set_uv2(uv2); st.add_vertex(r0[i])
		st.set_color(col1); st.set_uv2(uv2); st.add_vertex(r1[i])
		st.set_color(col1); st.set_uv2(uv2); st.add_vertex(r1[ni])
		st.set_color(col0); st.set_uv2(uv2); st.add_vertex(r0[i])
		st.set_color(col1); st.set_uv2(uv2); st.add_vertex(r1[ni])
		st.set_color(col0); st.set_uv2(uv2); st.add_vertex(r0[ni])


static func _st_box(
	st: SurfaceTool,
	center: Vector3,
	size: Vector3,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	var b := Basis.from_euler(rot_euler)
	var h := size * 0.5
	var uv2 := Vector2(mat_type, em_mode)
	var v000 := center + b * Vector3(-h.x, -h.y, -h.z)
	var v100 := center + b * Vector3(h.x, -h.y, -h.z)
	var v110 := center + b * Vector3(h.x, h.y, -h.z)
	var v010 := center + b * Vector3(-h.x, h.y, -h.z)
	var v001 := center + b * Vector3(-h.x, -h.y, h.z)
	var v101 := center + b * Vector3(h.x, -h.y, h.z)
	var v111 := center + b * Vector3(h.x, h.y, h.z)
	var v011 := center + b * Vector3(-h.x, h.y, h.z)
	# +Z, -Z, +X, -X, +Y, -Y faces (outward CCW winding).
	_st_quad_mat(st, v001, v101, v111, v011, col, uv2)
	_st_quad_mat(st, v100, v000, v010, v110, col, uv2)
	_st_quad_mat(st, v101, v100, v110, v111, col, uv2)
	_st_quad_mat(st, v000, v001, v011, v010, col, uv2)
	_st_quad_mat(st, v011, v111, v110, v010, col, uv2)
	_st_quad_mat(st, v000, v100, v101, v001, col, uv2)


static func _st_cyl(
	st: SurfaceTool,
	center: Vector3,
	r_bot: float,
	r_top: float,
	height: float,
	segs: int,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	var b := Basis.from_euler(rot_euler)
	var hh := height * 0.5
	var uv2 := Vector2(mat_type, em_mode)
	var top_c := center + b * Vector3(0.0, hh, 0.0)
	var bot_c := center + b * Vector3(0.0, -hh, 0.0)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var b0 := center + b * Vector3(cos(a0) * r_bot, -hh, sin(a0) * r_bot)
		var b1 := center + b * Vector3(cos(a1) * r_bot, -hh, sin(a1) * r_bot)
		var t0 := center + b * Vector3(cos(a0) * r_top, hh, sin(a0) * r_top)
		var t1 := center + b * Vector3(cos(a1) * r_top, hh, sin(a1) * r_top)
		_st_tri_mat(st, b0, t0, t1, col, uv2)
		_st_tri_mat(st, b0, t1, b1, col, uv2)
		if r_top > 0.001:
			_st_tri_mat(st, top_c, t1, t0, col, uv2)
		if r_bot > 0.001:
			_st_tri_mat(st, bot_c, b0, b1, col, uv2)


static func _st_quad_mat(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	col: Color,
	uv2: Vector2
) -> void:
	_st_tri_mat(st, a, b, c, col, uv2)
	_st_tri_mat(st, a, c, d, col, uv2)


static func _st_tri_mat(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, uv2: Vector2) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_uv2(uv2)
		st.add_vertex(p)


static func _st_tri_uv(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2,
	col: Color
) -> void:
	st.set_color(col)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_color(col)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_color(col)
	st.set_uv(uvc)
	st.add_vertex(c)


# --- MultiMesh & Utility Helpers --------------------------------------------

static func _spawn_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	mat: Material,
	frames: Array[Transform3D],
	colors: Array[Color],
	customs: Array[Color],
	cast_shadows: bool,
	aabb_pad: Vector3 = Vector3(0.35, 0.35, 0.35)
) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = colors.size() == frames.size() and not colors.is_empty()
	batch.use_custom_data = customs.size() == frames.size() and not customs.is_empty()
	batch.mesh = mesh
	batch.instance_count = frames.size()
	var laabb := mesh.get_aabb()
	var corners: Array[Vector3] = [
		laabb.position,
		laabb.position + Vector3(laabb.size.x, 0.0, 0.0),
		laabb.position + Vector3(0.0, laabb.size.y, 0.0),
		laabb.position + Vector3(0.0, 0.0, laabb.size.z),
		laabb.position + Vector3(laabb.size.x, laabb.size.y, 0.0),
		laabb.position + Vector3(laabb.size.x, 0.0, laabb.size.z),
		laabb.position + Vector3(0.0, laabb.size.y, laabb.size.z),
		laabb.position + laabb.size,
	]
	var bounds := AABB()
	var has_bounds := false
	for i in frames.size():
		var xf := frames[i]
		batch.set_instance_transform(i, xf)
		if batch.use_colors:
			batch.set_instance_color(i, colors[i])
		if batch.use_custom_data:
			batch.set_instance_custom_data(i, customs[i])
		for c in corners:
			var wp := xf * c
			if not has_bounds:
				bounds = AABB(wp, Vector3.ZERO)
				has_bounds = true
			else:
				bounds = bounds.expand(wp)
	var visual := MultiMeshInstance3D.new()
	visual.name = node_name
	visual.material_override = mat
	visual.multimesh = batch
	if has_bounds:
		bounds.position -= aabb_pad
		bounds.size += aabb_pad * 2.0
		visual.custom_aabb = bounds
	if not cast_shadows:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual


static func _normalize_phase(phase: String) -> String:
	var p := phase.strip_edges().to_lower()
	match p:
		"storm", "blowout", "emission", "tempest":
			return "storm"
		"warning", "warn", "alert", "building":
			return "warning"
		_:
			return "calm"


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.00001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _resolve_runtime(game) -> Dictionary:
	if game != null:
		if game is Node3D and is_instance_valid(game) and game.has_meta(META):
			return game.get_meta(META)
		if game is Object:
			var lr = game.get("level_root")
			if lr is Node3D and is_instance_valid(lr) and lr.has_meta(META):
				return lr.get_meta(META)
	if not _last_runtime.is_empty():
		var c = _last_runtime.get("container")
		if c is Node3D and is_instance_valid(c):
			return _last_runtime
	return {}
