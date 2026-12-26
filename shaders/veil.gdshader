shader_type spatial;
// A threshold: hanging folds of violet light over darkness, brightest at the frame and the ground.
render_mode unshaded, shadows_disabled;

uniform vec2 size = vec2(7.0, 8.0);
uniform vec4 deep : source_color = vec4(0.045, 0.018, 0.085, 1.0);
uniform vec4 light : source_color = vec4(0.60, 0.30, 0.86, 1.0);

varying vec3 at;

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
}

void fragment() {
	vec2 p = at.xy + size * 0.5;
	float drift = noise(vec2(p.x * 0.5, p.y * 0.22 - TIME * 0.09)) - 0.5;
	float x = p.x + drift * 1.6;
	float folds = sin(x * 3.1 + noise(vec2(x * 1.3, p.y * 0.12)) * 5.0) * 0.5 + 0.5;
	float threads = pow(noise(vec2(x * 9.0, p.y * 0.35 + TIME * 0.16)), 3.0);
	float mist = noise(p * 0.8 + vec2(TIME * 0.07, -TIME * 0.12));
	float side = min(p.x, size.x - p.x);
	float frame = exp(-side * 1.9) + exp(-p.y * 0.75) * 0.75;
	float glow = folds * folds * 0.26 + threads * 0.55 + mist * 0.12 + frame * 0.55;
	ALBEDO = mix(deep.rgb, light.rgb, clamp(glow, 0.0, 1.0)) * (0.75 + 0.6 * glow);
}
