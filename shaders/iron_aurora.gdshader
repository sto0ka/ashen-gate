shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Ashen Gate XIII: The Iron Pilgrimage — Billowing Boreal Aurora Curtains over Twilight Sky.
// UV.x = along ribbon [0..1], UV.y = vertical curtain altitude [0=lower bright edge, 1=upper tips].
// COLOR.r = ribbon brightness weight, COLOR.g = hue offset [0..1], COLOR.b = phase seed, COLOR.a = wave flexibility.

uniform float u_time = 0.0;
uniform float u_travel = 0.0;
uniform float u_speed = 1.0;

uniform vec3 u_emerald : source_color = vec3(0.02, 0.98, 0.50);
uniform vec3 u_teal : source_color = vec3(0.04, 0.64, 1.00);
uniform vec3 u_violet : source_color = vec3(0.54, 0.10, 1.00);
uniform vec3 u_rose : source_color = vec3(0.96, 0.12, 0.44);

varying vec2 v_uv;
varying vec4 v_col;
varying vec3 v_world_pos;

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
	v_uv = UV;
	v_col = COLOR;
	float phase = COLOR.b * 23.0;
	float flex = COLOR.a * sin(UV.x * 3.14159265);
	float t = u_time * 0.42;

	// Gentle celestial billowing perpendicular to the ribbon's local normal
	float wave = sin(UV.x * 9.0 + t + phase) * 3.8 + cos(UV.x * 16.0 - t * 1.3 + phase * 1.7) * 1.9;
	float lift = sin(UV.x * 6.0 - t * 0.7 + phase) * 2.2 * UV.y;
	vec3 disp = NORMAL * (wave * flex * (0.45 + 0.55 * UV.y)) + vec3(0.0, lift * flex, 0.0);

	vec3 pos = VERTEX + disp;
	vec4 wp = MODEL_MATRIX * vec4(pos, 1.0);
	v_world_pos = wp.xyz;
	VERTEX = pos;
}

void fragment() {
	float phase = v_col.b * 31.0;
	float t = u_time;
	// Subtle parallax drift so the curtains feel subtly responsive to the pilgrimage's progress
	float x_coord = v_uv.x * 8.5 + u_travel * 0.00045 + phase * 0.13;

	// Multi-octave vertical plasma curtains
	float fold1 = sin(x_coord * 2.4 + t * 0.55 + sin(x_coord * 1.1 - t * 0.32) * 1.8) * 0.5 + 0.5;
	float fold2 = sin(x_coord * 5.8 - t * 0.85 + cos(x_coord * 2.7 + t * 0.44) * 1.4) * 0.5 + 0.5;
	float fine_rays = noise2d(vec2(x_coord * 9.5 + t * 0.25, v_uv.y * 1.4 - t * 0.12));
	float micro_rays = noise2d(vec2(x_coord * 24.0 - t * 0.48, v_uv.y * 2.2));

	float ray_mask = pow(clamp(fold1 * 0.55 + fold2 * 0.45, 0.0, 1.0), 1.45);
	ray_mask *= (0.42 + 0.58 * fine_rays) * (0.65 + 0.35 * micro_rays);

	// Crisp luminous lower skirt fading smoothly upward into wispy tips
	float bottom_edge = smoothstep(0.0, 0.16, v_uv.y);
	float top_fade = pow(1.0 - smoothstep(0.14, 1.0, v_uv.y), 1.65);
	float edge_x = smoothstep(0.0, 0.14, v_uv.x) * (1.0 - smoothstep(0.86, 1.0, v_uv.x));

	// Vertical spectral gradient: emerald -> glacial teal -> violet -> amethyst-rose
	float h_shift = v_col.g * 0.22;
	float alt = clamp(v_uv.y + h_shift * (0.5 - v_uv.y), 0.0, 1.0);
	vec3 col = mix(u_emerald, u_teal, smoothstep(0.12, 0.42, alt));
	col = mix(col, u_violet, smoothstep(0.36, 0.72, alt));
	col = mix(col, u_rose, smoothstep(0.68, 0.96, alt) * (0.55 + 0.45 * fold2));

	// Extra luminous ribbon hem right at the bottom curtain edge
	float hem_glow = exp(-pow((v_uv.y - 0.15) * 8.0, 2.0)) * (0.55 + 0.45 * fold1);
	col = mix(col, u_emerald, hem_glow * 0.65);

	float shimmer = 0.82 + 0.18 * sin(t * 1.4 + x_coord * 1.8 + phase);
	float alpha = bottom_edge * top_fade * edge_x * (ray_mask * 0.92 + hem_glow * 0.42) * shimmer * v_col.r;

	// Gentle distance fade near 175m so ribbons never hard-clip
	float dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float far_fade = 1.0 - smoothstep(148.0, 178.0, dist);
	alpha *= far_fade;

	if (alpha < 0.004) {
		discard;
	}

	ALBEDO = col * (0.95 + hem_glow * 0.35);
	ALPHA = clamp(alpha, 0.0, 0.76);
}
