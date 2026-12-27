shader_type canvas_item;
// The water between the island and home, by one lantern in the bow.
uniform float t = 0.0;
uniform float aspect = 1.78;
uniform float glow = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.7, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + 1.0), f.x), f.y);
}
void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	float sea = 0.66 + 0.004 * sin(t * 0.5);
	vec3 c;
	if (UV.y < sea) {
		float h = UV.y / sea;
		c = mix(vec3(0.012, 0.018, 0.030), vec3(0.050, 0.068, 0.082), pow(h, 3.0));
		float cloud = noise(p * vec2(2.2, 7.0) + vec2(t * 0.012, 0.0)) * noise(p * vec2(5.0, 13.0) - vec2(t * 0.02, 0.0));
		c += vec3(0.030, 0.036, 0.044) * cloud * h;
		vec2 cell = floor(p * 90.0);
		vec2 dot_ = fract(p * 90.0) - 0.5;
		float star = step(0.9965, hash(cell)) * smoothstep(0.30, 0.05, length(dot_)) * (0.5 + 0.5 * sin(t * 1.3 + hash(cell + 3.0) * 40.0));
		c += vec3(0.55, 0.57, 0.55) * star * (1.0 - h) * (1.0 - cloud);
	} else {
		float d = (UV.y - sea) / (1.0 - sea);
		float z = 1.0 / (d + 0.05);
		float w = noise(vec2(p.x * z * 1.4 + t * 0.16, z * 3.4 - t * 0.55));
		w = w * 0.6 + 0.4 * noise(vec2(p.x * z * 3.1 - t * 0.22, z * 8.0 - t * 0.9));
		c = mix(vec3(0.050, 0.068, 0.082), vec3(0.008, 0.014, 0.020), sqrt(d));
		c += vec3(0.05, 0.065, 0.07) * smoothstep(0.62, 0.9, w) * (1.0 - d);
		// The lantern on the water.
		float x = (p.x - 0.27 * aspect) / (0.10 + 0.20 * d);
		c += vec3(0.85, 0.50, 0.20) * smoothstep(0.52, 0.86, w) * exp(-x * x) * (0.16 + 0.36 * d) * glow;
	}
	vec2 lamp = p - vec2(0.27 * aspect, 0.50);
	c += vec3(0.30, 0.17, 0.07) * exp(-dot(lamp, lamp) * 5.5) * 0.34 * glow * (0.94 + 0.06 * sin(t * 7.0) * sin(t * 3.1));
	c += (hash(UV * 713.0 + fract(t)) - 0.5) * 0.008;
	COLOR = vec4(c, 1.0) * COLOR.a;
	COLOR.a = 1.0;
}
