shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Ashen Gate XI: Volumetric Underwater Sun-Shafts / Godrays & Overhead Caustic Ocean Surface Canopy.
// COLOR.rgb = tint color
// COLOR.a   = mode (< 0.50 = descending volumetric light shaft cone, >= 0.50 = overhead sunlit water surface canopy)

uniform float u_time = 0.0;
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
	float near_fade = smoothstep(3.5, 12.0, cam_dist);
	float far_fade = 1.0 - smoothstep(105.0, 174.0, cam_dist);

	if (COLOR.a >= 0.50) {
		// Soft organic multi-octave sunlit dappled ocean surface canopy far overhead (y ~ 76).
		vec2 p = v_world_pos.xz * 0.042;
		float n1 = noise2d(p * 2.2 + vec2(u_time * 0.16, -u_time * 0.12));
		float n2 = noise2d(p * 4.5 + vec2(-u_time * 0.14, u_time * 0.18) + n1 * 1.4);
		float n3 = noise2d(p * 9.0 + vec2(u_time * 0.22, u_time * 0.10));
		float ripple = clamp(n1 * 0.45 + n2 * 0.38 + n3 * 0.17, 0.0, 1.0);
		float sun_patch = smoothstep(0.42, 0.88, ripple);
		float radial = 1.0 - smoothstep(22.0, 124.0, length(v_world_pos.xz - vec2(0.0, -24.0)));

		vec3 surf_col = mix(vec3(0.12, 0.54, 0.62), vec3(0.42, 0.80, 0.72), u_done * 0.55);
		surf_col = mix(surf_col, vec3(0.95, 0.82, 0.48), sun_patch * (0.14 + u_done * 0.42));
		float a = (0.045 + sun_patch * 0.125) * radial * far_fade * (1.0 + u_done * 0.35);
		ALBEDO = surf_col * (0.75 + sun_patch * 0.65);
		ALPHA = clamp(a, 0.0, 0.24);
	} else {
		// Volumetric descending underwater sun-shaft cone (UV.y = 0 at top source, 1 at deep base).
		vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
		float edge = pow(smoothstep(0.08, 0.86, abs(dot(normalize(v_world_nrm), view_dir))), 1.70);
		float vertical = smoothstep(0.0, 0.16, UV.y) * (1.0 - smoothstep(0.24, 1.0, UV.y));

		float rib1 = 0.5 + 0.5 * sin(UV.x * 31.4159 + u_time * 0.42 + sin(UV.y * 5.0 - u_time * 0.28));
		float rib2 = 0.5 + 0.5 * sin(UV.x * 50.265 - u_time * 0.34 + UV.y * 8.0);
		float ribbons = 0.56 + 0.44 * (rib1 * 0.65 + rib2 * 0.35);

		float silt = noise2d(vec2(UV.x * 24.0 + u_time * 0.10, UV.y * 16.0 - u_time * 0.22));
		float glint = smoothstep(0.78, 0.96, silt) * 0.35;

		vec3 base_tint = COLOR.rgb;
		vec3 done_tint = mix(vec3(0.38, 0.82, 0.74), vec3(0.98, 0.78, 0.38), 0.52);
		vec3 shaft_col = mix(base_tint, done_tint, u_done * 0.65);

		float strength = (0.105 + u_done * 0.045) * ribbons;
		ALBEDO = shaft_col * (0.88 + glint + u_done * 0.28);
		ALPHA = clamp(edge * vertical * strength * near_fade * far_fade, 0.0, 0.22);
	}
}
