shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Chapter XV (ch15_watch) — Billowing Coal-Chimney Smoke Plumes Drifting Through Blue-Hour Fog.
// UV.y = 0.0 at chimney mouth -> 1.0 at dispersed upper tail.
// COLOR.rgb = cool slate-smoke tint.
// COLOR.a   = per-chimney phase seed [0..1].

uniform float u_time = 0.0;
uniform float u_curfew = 0.0;
uniform float u_verdict = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying float v_seed;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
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
	v_seed = COLOR.a;
	float h = clamp(UV.y, 0.0, 1.0);
	float sway_curve = h * h;

	// Prevailing blue-hour wind carries chimney plumes eastward & slightly southward
	float billow_x = sin(u_time * 0.65 - h * 4.5 + v_seed * 23.0) * 1.45 * sway_curve;
	float billow_z = cos(u_time * 0.52 - h * 3.8 + v_seed * 17.0) * 1.15 * sway_curve;
	vec3 wind_bend = vec3(5.8 * sway_curve + billow_x, 0.0, 2.2 * sway_curve + billow_z);

	vec3 p = VERTEX + wind_bend;
	// Expand plume radius softly as it rises
	p.xz += NORMAL.xz * (h * 0.75 * sin(u_time * 0.9 - h * 5.0 + v_seed * 11.0));

	VERTEX = p;
	v_world_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float near_fade = smoothstep(5.0, 14.0, cam_dist);
	float far_fade = 1.0 - smoothstep(115.0, 176.0, cam_dist);

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float edge = pow(smoothstep(0.06, 0.85, abs(dot(normalize(v_world_nrm), view_dir))), 1.4);

	float h = clamp(UV.y, 0.0, 1.0);
	float rise = u_time * (0.28 + 0.08 * v_seed);
	float n1 = vnoise(vec2(UV.x * 5.0 + v_seed * 7.0, h * 3.8 - rise));
	float n2 = vnoise(vec2(UV.x * 11.0 - rise * 0.35, h * 7.5 - rise * 1.6 + n1 * 1.1));
	float wisps = smoothstep(0.24, 0.86, n1 * 0.56 + n2 * 0.44);

	float vert = smoothstep(0.0, 0.14, h) * pow(1.0 - h, 1.25);

	// Lit with warm coal-furnace underglow near chimney lip, cool blue-hour silver mist aloft!
	vec3 furnace_glow = vec3(0.92, 0.46, 0.20) * exp(-h * 5.2) * (0.55 + 0.30 * u_curfew);
	vec3 twilight_smoke = mix(vec3(0.12, 0.18, 0.27), vec3(0.32, 0.44, 0.58), n2 * 0.75 + h * 0.25);
	twilight_smoke = mix(twilight_smoke, vec3(0.46, 0.42, 0.38), u_verdict * 0.38);

	ALBEDO = twilight_smoke * COLOR.rgb + furnace_glow;
	ALPHA = clamp(edge * vert * wisps * 0.42 * near_fade * far_fade, 0.0, 0.38);
}
