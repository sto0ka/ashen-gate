shader_type spatial;
// Soot and ash on a floor, ragged at the edge. Drawn on a thin box or plane.
render_mode blend_mix, depth_draw_never, shadows_disabled;

uniform vec2 half_size = vec2(1.5, 2.0);
uniform vec4 soot : source_color = vec4(0.018, 0.016, 0.017, 1.0);
uniform vec4 ash : source_color = vec4(0.30, 0.28, 0.27, 1.0);
uniform float ember = 0.0;

varying vec3 at;
varying vec2 ground;
varying float up;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9173.7);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
	up = NORMAL.y;
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = at.xz / half_size;
	float cloud = noise(ground * 1.7) * 0.55 + noise(ground * 5.3) * 0.3 + noise(ground * 17.0) * 0.15;
	float reach = 1.0 - length(p) + (cloud - 0.5) * 0.9;
	float flakes = smoothstep(0.60, 0.72, noise(ground * 11.0) * 0.6 + noise(ground * 31.0) * 0.4);
	ALPHA = step(0.5, up) * smoothstep(0.02, 0.45, reach) * 0.9;
	ALBEDO = mix(soot.rgb, ash.rgb, flakes * 0.7);
	ROUGHNESS = 0.97;
	EMISSION = vec3(1.0, 0.27, 0.05) * ember * smoothstep(0.62, 0.85, cloud) * smoothstep(0.3, 0.7, reach) * (0.7 + 0.3 * sin(TIME * 1.3 + ground.x * 3.0));
}
