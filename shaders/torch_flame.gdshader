shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 core_color : source_color = vec3(1.0, 0.88, 0.48);
uniform vec3 mid_color : source_color = vec3(0.98, 0.48, 0.07);
uniform vec3 outer_color : source_color = vec3(0.78, 0.15, 0.02);
uniform float u_time = -1.0;
uniform float motion_scale = 1.0;

varying float phase;
varying float v_flick;
varying float v_time;

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void vertex() {
	// Y-axis cylindrical billboard so flame faces the viewer smoothly on quads or cylinders.
	vec3 cam_right = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
	if (length(cam_right) > 0.001) {
		cam_right = normalize(cam_right);
	} else {
		cam_right = vec3(1.0, 0.0, 0.0);
	}
	vec3 world_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	phase = world_pos.x * 2.3 + world_pos.z * 1.9;
	v_time = (u_time >= 0.0 ? u_time : TIME);
	float tm = v_time * motion_scale;
	// Gentle multi-harmonic flicker shared verbatim with main.gd torch lights.
	v_flick = sin(tm * 3.8 + phase) * 0.55
		+ sin(tm * 6.7 + phase * 1.7) * 0.30
		+ sin(tm * 11.3 + phase * 0.6) * 0.15;

	float tip = 1.0 - UV.y;
	float sway = (sin(tm * 3.6 + phase) * 0.026 + sin(tm * 6.4 + phase * 1.3) * 0.012) * tip * tip;
	vec3 displaced = cam_right * (VERTEX.x + sway) + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos + displaced, 1.0);
}

float tongue(vec2 p, float t, float height, float width, float curl_amp) {
	float y = p.y / max(height, 0.05);
	if (y <= 0.0 || y >= 1.0) {
		return 0.0;
	}
	float curl = (sin(y * 7.2 - t) * 0.65 + sin(y * 13.5 - t * 1.65) * 0.35) * curl_amp * y;
	// Classic teardrop pinch at base, wide belly near y=0.22, tapered licking point at top.
	float profile = sin(pow(y, 0.68) * 3.14159);
	float edge = width * profile * (1.0 - 0.32 * smoothstep(0.45, 1.0, y));
	float d = abs(p.x + curl);
	float body = 1.0 - smoothstep(edge * 0.16, edge + 0.045, d);
	return body * smoothstep(0.0, 0.09, y) * (1.0 - smoothstep(0.66, 1.0, y));
}

float spark_fleck(vec2 p, float t, float seed_id) {
	float period = 1.45 + hash1(seed_id + phase * 0.31) * 1.35;
	float cycle = floor(t / period);
	float u = fract(t / period);
	float h = hash1(cycle * 17.3 + seed_id * 5.7 + phase);
	// Only some cycles release a visible spark so they feel occasional and natural.
	if (h < 0.38) {
		return 0.0;
	}
	float x0 = (hash1(cycle * 9.1 + seed_id * 11.3) - 0.5) * 0.34;
	float drift = sin(u * 5.5 + h * 6.28) * 0.16 * u + (h - 0.68) * 0.28 * u;
	vec2 sp = vec2(x0 + drift, 0.44 + u * 0.52);
	float sz = mix(0.032, 0.016, u);
	float d = length((p - sp) * vec2(1.0, 0.68));
	float fade = smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.62, 1.0, u));
	return (1.0 - smoothstep(sz * 0.3, sz, d)) * fade;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = v_time * 5.2 * motion_scale + phase;
	float h_boost = v_flick * 0.055;

	// Main sculpted flame body + lively asymmetric licking side tongues + detached tip lick.
	float main_t = tongue(p, t, 0.76 + h_boost, 0.46, 0.22);
	float left_t = tongue(p - vec2(-0.22, 0.04), t * 1.16 + 1.7, 0.58 + 0.08 * sin(t * 0.85), 0.27, 0.28);
	float right_t = tongue(p - vec2(0.21, 0.05), t * 0.96 - 2.3, 0.62 + 0.08 * cos(t * 0.78), 0.28, 0.26);
	float lick = tongue(p - vec2(sin(t * 0.85) * 0.12, 0.40), t * 1.42 + 0.9, 0.42 + h_boost, 0.19, 0.34);

	float fire = clamp(main_t + left_t * 0.78 + right_t * 0.74 + lick * 0.64, 0.0, 1.0);
	// Compact warm inner core tucked inside the lower belly.
	float core = tongue(p - vec2(0.0, 0.03), t * 0.92, 0.46 + h_boost * 0.5, 0.24, 0.10);
	// Warm coal-bed base glow right where flame seats into the bowl.
	float coal_base = exp(-pow(p.x * 2.3, 2.0)) * (1.0 - smoothstep(0.02, 0.15, p.y)) * smoothstep(0.0, 0.04, p.y);

	// Occasional rising sparks above the flame tips.
	float sparks = 0.0;
	sparks += spark_fleck(p, v_time * motion_scale + 0.0, 1.0);
	sparks += spark_fleck(p, v_time * motion_scale + 0.7, 2.0);
	sparks += spark_fleck(p, v_time * motion_scale + 1.3, 3.0);
	sparks = clamp(sparks, 0.0, 1.0);

	// Rich fire gradient with NO white-out in the core.
	vec3 col = mix(outer_color, mid_color, smoothstep(0.16, 0.70, fire));
	col = mix(col, core_color, smoothstep(0.26, 0.84, core));
	col = mix(col, vec3(0.95, 0.32, 0.05), coal_base * 0.45);

	// Gentle restrained HDR boost (keeps golden core colorful under ACES).
	float energy = 1.24 + v_flick * 0.16;
	vec3 flame_rgb = col * energy;
	vec3 spark_rgb = mix(mid_color, core_color, 0.65) * 1.50;

	// Subtle warm ambient edge halo around the belly.
	float halo = max(0.0, 1.0 - length(vec2(p.x * 1.12, (p.y - 0.26) * 1.80)));
	float halo_a = halo * halo * 0.16;

	float flame_a = smoothstep(0.05, 0.58, max(fire, coal_base * 0.75));
	float out_a = clamp(max(flame_a, sparks * 0.92) + halo_a, 0.0, 0.96);
	vec3 out_rgb = mix(outer_color * 0.75, flame_rgb, clamp(flame_a / max(flame_a + halo_a, 0.001), 0.0, 1.0));
	out_rgb = mix(out_rgb, spark_rgb, sparks * (1.0 - flame_a * 0.65));

	ALBEDO = out_rgb;
	ALPHA = out_a;
}
