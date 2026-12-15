shader_type sky;

// Static sky so reflection probes can reuse the same radiance map.
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform vec3 corona : source_color;
uniform float moon_strength = 1.0;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x),
		mix(hash(i+vec2(0,1)), hash(i+vec2(1)), f.x), f.y);
}

float cloud(vec2 p) {
	float n = 0.0;
	float weight = .53;
	for (int i = 0; i < 5; i++) {
		n += weight * noise(p);
		p = mat2(vec2(1.72,1.13), vec2(-1.13,1.72)) * p + 11.4;
		weight *= .5;
	}
	return n;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 axis = normalize(vec3(-.55, .145, -1.0));
	float r = distance(d, axis);
	vec2 p = d.xz / (max(d.y, 0.0) + .15);
	float veil = mix(.38, cloud(p * vec2(1.5, 2.9) + 8.6), smoothstep(.0,.105,d.y));
	vec3 base = mix(horizon, zenith, smoothstep(-.08, .46, d.y));
	base *= .45 + .92 * smoothstep(.26,.74,veil);
	float glow = exp(-r * 6.0);
	base += corona * glow * (.13 + .8 * veil) * moon_strength;
	float disc = 1.0 - smoothstep(.063,.065,r);
	float craters = cloud(d.xy * 63.0);
	base += corona * disc * (1.0 + craters * 2.1) * moon_strength;
	base *= 1.0 - .78 * smoothstep(.52,.75,veil);
	vec2 stars = d.xz / (.35 + max(d.y,0.0)) * 190.0;
	float star = step(.994,hash(floor(stars))) * (1.0 - smoothstep(.04,.27,length(fract(stars)-.5)));
	base += star * smoothstep(.05,.36,d.y) * (1.0-veil) * moon_strength;
	// The low bank of mist hides the join between the sky and the abyss.
	COLOR = mix(horizon * .24, base, smoothstep(-.22, .025, d.y));
}
