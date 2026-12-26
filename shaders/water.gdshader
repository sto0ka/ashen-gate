shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

uniform vec4 deep_color : source_color = vec4(0.010, 0.042, 0.068, 0.96);
uniform vec4 shallow_color : source_color = vec4(0.032, 0.088, 0.118, 0.78);
uniform vec4 foam_color : source_color = vec4(0.24, 0.33, 0.40, 1.0);
uniform vec2 flow_dir = vec2(0.0, 0.45);
uniform float wave_scale = 5.5;
uniform float speed = 1.4;
uniform float motion_scale = 1.0;

uniform vec3 wake = vec3(0.0);
uniform float wake_age = 2.0;

varying vec2 world_xz;
varying vec3 world_normal;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float is_flat = smoothstep(0.75, 0.98, abs(world_normal.y));
	vec2 surface = mix(UV * 2.0, world_xz * 0.24, is_flat);
	// Calm, slow nocturnal drift for flooded streets and cisterns.
	float t = TIME * speed * 0.34 * motion_scale;
	vec2 dir = flow_dir * 0.65;

	vec2 uv1 = surface * (wave_scale * 0.55) + dir * t;
	vec2 uv2 = surface * (wave_scale * 1.15) - vec2(dir.y, -dir.x) * (t * 0.62) + vec2(3.7, 1.9);
	float n1 = noise(uv1);
	float n2 = noise(uv2);
	float ripple = n1 * 0.62 + n2 * 0.38;

	// True scene depth behind the water for depth color and soft wall edges.
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth * 2.0 - 1.0);
	#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	#endif
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_pos.xyz /= max(abs(view_pos.w), 0.0001);
	float water_depth = max(0.0, (-view_pos.z) - (-VERTEX.z));

	// Soft contact edge against walls, steps and piers; streams keep body.
	float edge_fade = mix(1.0, smoothstep(0.0, 0.16, water_depth), is_flat);
	float depth_t = 1.0 - exp(-water_depth * 1.9);
	// Faint broken waterline meniscus right where water laps masonry.
	float shore_lap = (1.0 - smoothstep(0.03, 0.24, water_depth)) * edge_fade * is_flat;
	shore_lap *= smoothstep(0.42, 0.78, n2);

	// Expanding ripple ring from raft/body impacts (in world metres).
	vec2 slope = vec2(0.0);
	float wake_ring = 0.0;
	if (wake_age < 2.0) {
		vec2 offset = world_xz - wake.xy;
		float radius = length(offset);
		float front = radius - wake_age * 3.6 + (n2 - 0.5) * 0.10;
		float envelope = wake.z * (1.0 - smoothstep(0.35, 2.0, wake_age))
			* smoothstep(-1.5, -0.4, front) * (1.0 - smoothstep(-0.08, 0.28, front));
		wake_ring = envelope * (0.20 + n1 * 0.45) * smoothstep(0.45, 1.0, cos(front * 12.0));
		slope = offset / max(radius, 0.01) * sin(front * 12.0) * envelope * 0.28;
	}

	// Calm analytic normal perturbation with slow cross-swell for liquid night reflections.
	float eps = 0.11;
	float nx1 = noise(uv1 + vec2(eps, 0.0)) - n1;
	float ny1 = noise(uv1 + vec2(0.0, eps)) - n1;
	float nx2 = noise(uv2 + vec2(eps, 0.0)) - n2;
	float ny2 = noise(uv2 + vec2(0.0, eps)) - n2;
	float swell = cos(surface.x * 2.4 + surface.y * 1.7 + t * 1.35) * 0.09;
	vec2 wave_slope = (vec2(nx1, ny1) * 1.65 + vec2(nx2, ny2) * 0.85 + vec2(swell, swell * 0.6)) + slope;
	NORMAL_MAP = normalize(vec3(-wave_slope, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(0.55, 0.56, is_flat);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.6);

	// Dark flooded-city depth colour + cool nocturnal sky reflection at grazing angles.
	vec3 base_col = mix(shallow_color.rgb, deep_color.rgb, clamp(depth_t, 0.0, 1.0));
	// Very subtle nocturnal sky/moon bounce so dark water separates from dark stone.
	vec3 night_reflect = vec3(0.065, 0.115, 0.175);
	vec3 col = mix(base_col, night_reflect, fresnel * 0.68);
	// Subtle muted waterline & wake catch (no white blotches anywhere).
	col = mix(col, foam_color.rgb, clamp(shore_lap * 0.24 + wake_ring * 0.45, 0.0, 0.48));
	// Vertical spouts/streams get delicate flow streaks so they read clearly.
	if (is_flat < 0.5) {
		float streak = smoothstep(0.45, 0.85, noise(vec2(UV.x * 10.0, UV.y * 4.0 - TIME * 2.4 * motion_scale)));
		col = mix(col, foam_color.rgb * 0.85, streak * 0.22);
	}

	ALBEDO = col;
	float body_alpha = mix(shallow_color.a, deep_color.a, clamp(depth_t + fresnel * 0.48, 0.0, 1.0));
	ALPHA = clamp(mix(0.76, body_alpha * edge_fade, is_flat) + wake_ring * 0.14, 0.0, 0.97);
	ROUGHNESS = mix(0.10, 0.035, fresnel) + shore_lap * 0.08;
	METALLIC = 0.08;
	SPECULAR = 0.78;
	EMISSION = vec3(0.0);
}
