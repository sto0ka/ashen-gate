shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 core_color : source_color = vec3(1.0, 0.92, 0.62);
uniform vec3 outer_color : source_color = vec3(1.0, 0.34, 0.06);

varying float phase;

void vertex() {
	// Y-axis cylindrical billboard so flame always faces camera smoothly
	vec3 cam_right = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
	if (length(cam_right) > 0.001) {
		cam_right = normalize(cam_right);
	} else {
		cam_right = vec3(1.0, 0.0, 0.0);
	}
	vec3 world_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	phase = world_pos.x * 2.3 + world_pos.z * 1.9;
	float sway = sin(TIME * 6.5 + phase) * 0.042 * (1.0 - UV.y);
	vec3 displaced = cam_right * (VERTEX.x + sway) + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos + displaced, 1.0);
}

float tongue(vec2 p, float t, float height, float width) {
	float y = p.y / height;
	float curl = sin(y * 9.0 - t) * .14 + sin(y * 16.0 - t * 1.7) * .07;
	float edge = width * (1.0 - smoothstep(.08, 1.0, y));
	float body = 1.0 - smoothstep(edge * .12, edge + .025, abs(p.x + curl * y));
	return body * smoothstep(.0, .12, y) * (1.0 - smoothstep(.58, 1.0, y));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = TIME * 8.0 + phase;
	float fire = tongue(p, t, .89 + .10 * sin(t), .43);
	fire += .75 * tongue(p - vec2(.32,.0), t + 1.4, .53 + .14 * cos(t), .26);
	fire += .64 * tongue(p + vec2(.29,.0), t - 2.7, .62 + .09 * sin(t * 1.7), .30);
	float heat = tongue(p, t, .56, .23);
	float halo = max(0.0, 1.0 - length(vec2(p.x, (p.y - .32) * 1.8)));
	ALBEDO = mix(outer_color, core_color, clamp(heat + .19 * fire, 0.0, 1.0)) * 2.8;
	ALPHA = clamp(fire + halo * halo * .20, 0.0, 1.0);
}
