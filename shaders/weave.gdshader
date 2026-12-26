shader_type spatial;
render_mode cull_disabled;
// Woven cloth, laid out in metres from the middle of its mesh. kind 0: carpet runner along z,
// 1: checked wool blanket, 2: plain velvet for hangings.
uniform int kind = 0;
uniform vec2 half_size = vec2(1.5, 17.0);
uniform vec4 ground : source_color = vec4(0.36, 0.07, 0.08, 1.0);
uniform vec4 border : source_color = vec4(0.05, 0.07, 0.15, 1.0);
uniform vec4 thread : source_color = vec4(0.74, 0.55, 0.28, 1.0);

varying vec3 at;
varying vec3 up;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9173.7);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

float band(float d, float half_width, float soft) {
	return 1.0 - smoothstep(half_width - soft, half_width + soft, abs(d));
}

void vertex() {
	at = VERTEX;
	up = NORMAL;
}

void fragment() {
	vec2 p = abs(up.y) > 0.5 ? at.xz : abs(up.x) > 0.5 ? at.zy : at.xy;
	float soft = clamp(fwidth(p.x) + fwidth(p.y), 0.004, 0.2);
	float yarn = (hash(floor(p * 90.0)) - 0.5) * (1.0 - smoothstep(0.006, 0.02, soft));
	float worn = noise(p * 1.7) * 0.6 + noise(p * 6.0) * 0.4;
	vec3 color = ground.rgb;
	float gold = 0.0;
	if (kind == 0) {
		float edge = half_size.x - abs(p.x);
		color = mix(color, border.rgb, band(edge - 0.17, 0.10, soft));
		gold = max(band(edge - 0.05, 0.012, soft), band(edge - 0.30, 0.012, soft));
		// Stepped diamonds down the middle, a small lozenge between each pair.
		vec2 q = vec2(abs(p.x), abs(mod(p.y, 2.0) - 1.0));
		vec2 stepped = floor(q * 16.0) / 16.0;
		float diamond = stepped.x * 1.35 + stepped.y;
		color = mix(color, border.rgb, (1.0 - step(0.70, diamond)) * step(edge, 9.0));
		color = mix(color, ground.rgb * 1.5, 1.0 - step(0.42, diamond));
		gold = max(gold, step(0.62, diamond) * (1.0 - step(0.72, diamond)));
		gold = max(gold, 1.0 - step(0.13, diamond));
		vec2 lozenge = floor(vec2(q.x, 1.0 - q.y) * 16.0) / 16.0;
		gold = max(gold, 1.0 - step(0.15, lozenge.x + lozenge.y));
		// Teeth in the border.
		gold = max(gold, band(edge - 0.17, 0.035, soft) * step(0.5, fract(p.y * 4.0)));
		// The walked line is paler and flatter.
		color = mix(color, color * 1.35 + 0.02, (1.0 - smoothstep(0.2, 0.7, abs(p.x))) * 0.45 * worn);
	} else if (kind == 1) {
		vec2 cell = abs(fract(p / 0.46) - 0.5);
		float wide = (step(cell.x, 0.16) + step(cell.y, 0.16)) * 0.5;
		color = mix(color, border.rgb, wide * 0.85);
		gold = max(step(abs(cell.x - 0.30), 0.018), step(abs(cell.y - 0.30), 0.018)) * 0.7;
	}
	color = mix(color, thread.rgb, gold * (0.55 + 0.35 * worn));
	ALBEDO = color * (0.78 + worn * 0.34 + yarn * 0.22);
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
}
