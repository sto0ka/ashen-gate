shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Ashen Gate XI: Batched GPU-Animated Sea Flora (Giant Kelp, Sea Fans, Glowing Anemones).
// INSTANCE_CUSTOM:
//   x = flora_type (0.0 = giant kelp ribbon, 0.5 = lacy sea fan coral, 1.0 = bioluminescent anemone)
//   y = deterministic phase [0..1]
//   z = sway amplitude [0.2..1.5]
//   w = tint variation [0..1]

uniform float u_time = 0.0;
uniform float u_done = 0.0;

varying vec4 v_custom;
varying vec2 v_uv;
varying vec3 v_world_pos;
varying vec3 v_world_nrm;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_uv = UV;

	float ftype = v_custom.x;
	float phase = v_custom.y * 6.2831853;
	float amp = v_custom.z;

	float h = clamp(UV.y, 0.0, 1.0);
	float bend = h * h;

	float slow_sway = sin(u_time * 0.85 + phase + h * 2.2) * amp;
	float cross_sway = cos(u_time * 0.62 + phase * 1.3 + h * 1.8) * amp * 0.55;
	float flutter = sin(u_time * 2.3 + phase * 2.1 + h * 5.2 + VERTEX.x * 2.5) * 0.14 * h;

	float scale_w = mix(1.0, 0.42, step(0.35, ftype));
	VERTEX.x += (slow_sway + flutter) * bend * scale_w;
	VERTEX.z += cross_sway * bend * scale_w;
	VERTEX.y -= abs(slow_sway) * 0.06 * bend;

	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float ftype = v_custom.x;
	float phase = v_custom.y;
	float tint = v_custom.w;

	float h = clamp(v_uv.y, 0.0, 1.0);
	float edge_x = abs(v_uv.x - 0.5) * 2.0;

	if (ftype < 0.30) {
		float lobe = 0.56 + 0.36 * sin(h * 24.0 + phase * 12.0) * smoothstep(0.06, 0.24, h);
		float taper = 1.0 - smoothstep(0.74, 1.0, h) * 0.76;
		if (edge_x > lobe * taper) {
			discard;
		}
	} else if (ftype < 0.72) {
		float fan_r = length(vec2((v_uv.x - 0.5) * 1.9, max(0.0, h - 0.08)));
		float ang = atan(v_uv.x - 0.5, max(0.05, h));
		float ribs = abs(sin(ang * 14.0 + sin(fan_r * 9.0) * 0.8));
		float cross_web = abs(sin(fan_r * 24.0 + ang * 4.0));
		float branch = max(smoothstep(0.62, 0.88, ribs), smoothstep(0.78, 0.94, cross_web) * 0.8);
		float silhouette = (1.0 - smoothstep(0.72, 0.98, fan_r)) * smoothstep(0.0, 0.08, h);
		if (branch * silhouette < 0.22) {
			discard;
		}
	} else {
		float tent = abs(sin((v_uv.x - 0.5) * 24.0 + sin(h * 6.0 + phase * 9.0) * 0.6));
		float env = (1.0 - smoothstep(0.68, 1.0, h)) * (1.0 - smoothstep(0.70, 0.98, edge_x));
		if (tent * env < 0.20) {
			discard;
		}
	}

	vec3 wn = normalize(v_world_nrm);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - clamp(abs(dot(wn, view_dir)), 0.0, 1.0), 1.9);

	// 3D veined kelp shading: dark olive-emerald central stem + translucent sunlit blade edges!
	float midrib = exp(-edge_x * edge_x * 16.0);
	float leaf_edge = smoothstep(0.28, 0.88, edge_x);
	vec3 kelp_col = mix(vec3(0.028, 0.11, 0.085), vec3(0.085, 0.27, 0.175), h * 0.65 + leaf_edge * 0.35);
	kelp_col *= (1.0 - midrib * 0.38);

	vec3 fan_col = mix(vec3(0.30, 0.11, 0.16), vec3(0.56, 0.25, 0.14), tint);
	vec3 anem_col = mix(vec3(0.12, 0.52, 0.56), vec3(0.78, 0.40, 0.22), step(0.55, tint));

	vec3 base_col = kelp_col;
	if (ftype >= 0.30 && ftype < 0.72) {
		base_col = fan_col;
	} else if (ftype >= 0.72) {
		base_col = anem_col;
	}

	float tip_glow = smoothstep(0.58, 0.98, h);
	float pulse = 0.80 + 0.20 * sin(u_time * 1.8 + phase * 11.0 + h * 3.0);
	vec3 subsurf = vec3(0.10, 0.38, 0.34) * (0.08 + 0.18 * leaf_edge * h + 0.22 * fresnel);

	vec3 bio = vec3(0.0);
	if (ftype >= 0.72) {
		vec3 glow_c = mix(vec3(0.24, 0.88, 0.86), vec3(1.0, 0.68, 0.26), step(0.50, tint) * 0.75 + u_done * 0.45);
		bio = glow_c * tip_glow * (1.55 + u_done * 1.15) * pulse;
	} else if (ftype >= 0.30) {
		vec3 fan_glow = mix(vec3(0.76, 0.38, 0.22), vec3(0.98, 0.74, 0.36), u_done * 0.55);
		bio = fan_glow * tip_glow * (0.30 + u_done * 0.52) * pulse;
	} else {
		bio = vec3(0.16, 0.54, 0.44) * tip_glow * leaf_edge * (0.12 + u_done * 0.28);
	}

	ALBEDO = base_col * COLOR.rgb;
	ROUGHNESS = 0.56;
	METALLIC = 0.04;
	EMISSION = subsurf * (1.0 + u_done * 0.40) + bio;
}
