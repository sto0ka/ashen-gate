shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float depth_fade_dist = 0.85;
uniform float max_brightness = 0.52;
uniform float alpha_scale = 0.62;
uniform float swirl_speed = 0.16;
uniform vec3 underglow : source_color = vec3(0.0);
uniform float motion_scale = 1.0;

varying float v_age;
varying vec2 v_seed;

void vertex() {
	vec3 scale = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	float ang = INSTANCE_CUSTOM.x;
	float c = cos(ang);
	float s = sin(ang);
	mat4 bm = mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	bm = bm * mat4(
		vec4(c * scale.x, -s * scale.y, 0.0, 0.0),
		vec4(s * scale.x,  c * scale.y, 0.0, 0.0),
		vec4(0.0,          0.0,         scale.z, 0.0),
		vec4(0.0,          0.0,         0.0, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bm;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	v_age = INSTANCE_CUSTOM.y;
	v_seed = vec2(
		INSTANCE_CUSTOM.z * 7.31 + fract(MODEL_MATRIX[3].x * 0.37) * 0.25,
		fract(INSTANCE_CUSTOM.z * 19.47) * 5.13 + fract(MODEL_MATRIX[3].z * 0.29) * 0.25
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float dist = length(p);
	if (dist > 1.0) {
		discard;
	}
	float t = TIME * swirl_speed * motion_scale;
	vec2 nuv1 = UV * 1.3 + v_seed + vec2(t * 0.32, -t * 0.72 - v_age * 0.28);
	float n1 = texture(noise_tex, nuv1).r;
	vec2 nuv2 = UV * 2.5 - v_seed * 1.35 + vec2((n1 - 0.5) * 0.44 - t * 0.22, -t * 1.05 - v_age * 0.50);
	float n2 = texture(noise_tex, nuv2).r;
	float fbm = n1 * 0.60 + n2 * 0.40;

	// Warp radial silhouette with turbulence so no round blob outline remains.
	float r = dist + (fbm - 0.5) * 0.64;
	float age_erode = smoothstep(0.52, 1.0, v_age) * 0.34;
	float puff = smoothstep(0.95 - age_erode, 0.14, r);
	float wisp = smoothstep(0.18, 0.86, fbm + (1.0 - dist) * 0.34);
	float border = smoothstep(1.0, 0.74, max(abs(p.x), abs(p.y)));
	float shape = puff * mix(0.38, 1.0, wisp) * border;

	// Soft depth fade where smoke meets walls/floors and near the lens.
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth * 2.0 - 1.0);
	#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	#endif
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_pos.xyz /= max(abs(view_pos.w), 0.0001);
	float scene_z = -view_pos.z;
	float frag_z = -VERTEX.z;
	float wall_fade = clamp((scene_z - frag_z) / max(depth_fade_dist, 0.05), 0.0, 1.0);
	float near_fade = smoothstep(0.35, 1.45, frag_z);

	// Soft turbulent view-space normal so surroundings and nearby lamps model the puff.
	vec2 nxy = p * vec2(0.56, -0.56) + vec2(n1 - 0.5, n2 - 0.5) * 0.55;
	NORMAL = normalize(vec3(nxy, 0.82));

	// Clamp caller tint luminance so smoke never outshines lamps beside it.
	vec3 tint = COLOR.rgb;
	float lum = dot(tint, vec3(0.299, 0.587, 0.114));
	if (lum > max_brightness) {
		tint *= max_brightness / max(lum, 0.001);
	}
	ALBEDO = tint * mix(0.66, 1.0, fbm);
	ROUGHNESS = 1.0;
	EMISSION = underglow * (1.0 - smoothstep(0.0, 0.42, v_age)) * smoothstep(0.22, 0.85, shape);
	ALPHA = clamp(shape * COLOR.a * alpha_scale * wall_fade * near_fade, 0.0, 0.52);
}
