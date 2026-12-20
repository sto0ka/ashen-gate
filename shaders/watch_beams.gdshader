shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Chapter XV (ch15_watch) — Volumetric Searchlight Beams, Gaslamp Fog Halos & Blue-Hour Mist Shafts.
// COLOR.rgb = beam / shaft base color
// COLOR.a   = mode:
//   0.00..0.34  Primary Panopticon Eye Volumetric Searchlight Cone (UV.y = 0 at lens, 1 at far end)
//   0.35..0.68  Manual Searchlight Tower & Airship Belly Sweep Cones (UV.y = 0 at drum, 1 at far end)
//   0.69..0.88  Warm Gaslamp Fog Halos & Streetlight Mist Cones
//   0.89..1.00  Diagonal Blue-Hour Twilight Atmospheric Fog Shafts between tenements

uniform float u_time = 0.0;
uniform float u_curfew = 0.0;
uniform float u_verdict = 0.0;
uniform float u_blind = 0.0;
uniform float u_eye_power = 1.0;
uniform float u_manual_power = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 43.21);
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

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mode = COLOR.a;
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = abs(dot(normalize(v_world_nrm), view_dir));

	float near_fade = smoothstep(3.2, 10.5, cam_dist);
	float far_fade = 1.0 - smoothstep(125.0, 178.0, cam_dist);

	// Swirling blue-hour fog texture illuminated inside light cones
	float fog1 = vnoise(vec2(UV.x * 10.0 + u_time * 0.14, UV.y * 5.0 - u_time * 0.18));
	float fog2 = vnoise(vec2(UV.x * 20.0 - u_time * 0.10, UV.y * 11.0 + u_time * 0.12));
	float mist_grain = 0.64 + 0.36 * (fog1 * 0.62 + fog2 * 0.38);

	if (mode < 0.35) {
		// Monumental Panopticon Eye Searchlight Beam
		float power = u_eye_power * (1.0 - u_blind);
		if (power < 0.01) {
			discard;
		}
		float edge = pow(smoothstep(0.08, 0.88, ndv), 1.65);
		float along = smoothstep(0.0, 0.06, UV.y) * pow(1.0 - clamp(UV.y, 0.0, 1.0), 1.35);
		float ribs = 0.72 + 0.28 * sin(UV.x * 37.699 + u_time * 0.45 + fog1 * 2.5);
		float motes = smoothstep(0.76, 0.96, fog2) * 0.35;

		vec3 beam_col = mix(COLOR.rgb, vec3(0.98, 0.90, 0.72), u_curfew * 0.22 * (1.0 - u_verdict));
		beam_col = mix(beam_col, vec3(1.00, 0.78, 0.44), u_verdict * 0.76);
		float boost = (0.22 + 0.10 * u_curfew) * mix(1.0, 0.82, u_verdict);

		ALBEDO = beam_col * (1.12 + motes + u_curfew * 0.30);
		ALPHA = clamp(edge * along * ribs * mist_grain * boost * power * near_fade * far_fade, 0.0, 0.36);
	} else if (mode < 0.69) {
		// Manual Searchlight Tower & Police Airship Beams
		float is_airship = step(0.52, mode);
		float power = mix(u_manual_power, 0.82 + 0.35 * u_curfew, is_airship);
		if (power < 0.01) {
			discard;
		}
		float edge = pow(smoothstep(0.10, 0.86, ndv), 1.80);
		float along = smoothstep(0.0, 0.08, UV.y) * pow(1.0 - clamp(UV.y, 0.0, 1.0), 1.50);
		vec3 col = mix(COLOR.rgb, vec3(1.00, 0.80, 0.46), u_verdict * 0.68);
		float strength = mix(0.135, 0.095, is_airship) * (1.0 + u_curfew * 0.38) * mix(1.0, 0.52, u_verdict * is_airship);

		ALBEDO = col * (0.98 + mist_grain * 0.22);
		ALPHA = clamp(edge * along * mist_grain * strength * power * near_fade * far_fade, 0.0, 0.22);
	} else if (mode < 0.89) {
		// Warm Gaslamp Fog Halos & Streetlight Mist Cones
		float edge = pow(smoothstep(0.08, 0.82, ndv), 1.55);
		float along = smoothstep(0.0, 0.14, UV.y) * (1.0 - smoothstep(0.32, 1.0, UV.y));
		float flick = 0.93 + 0.07 * sin(u_time * 4.4 + v_world_pos.x * 0.37 + v_world_pos.z * 0.29);
		float level = mix(0.115, 0.082, u_curfew * 0.55) + u_verdict * 0.042;
		float near_lamp = smoothstep(2.2, 6.5, cam_dist);

		ALBEDO = COLOR.rgb * (1.06 + mist_grain * 0.20);
		ALPHA = clamp(edge * along * mist_grain * flick * level * near_lamp * far_fade, 0.0, 0.20);
	} else {
		// Diagonal Blue-Hour Twilight Atmospheric Fog Shafts between tenements
		float edge = pow(smoothstep(0.12, 0.85, ndv), 1.85);
		float along = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.45, 1.0, UV.y));
		vec3 col = mix(COLOR.rgb, vec3(0.84, 0.68, 0.44), u_verdict * 0.55);
		float level = 0.082 * (0.85 + 0.25 * mist_grain);

		ALBEDO = col;
		ALPHA = clamp(edge * along * mist_grain * level * near_fade * far_fade, 0.0, 0.14);
	}
}
