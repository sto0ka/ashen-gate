shader_type sky;

// Static so the radiance map only needs rebuilding when the hour changes.
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform vec3 corona : source_color;
uniform float moon_strength = 1.0;
uniform vec3 moon_axis = vec3(-.43, .29, -.85);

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
	for (int i = 0; i < 4; i++) {
		n += weight * noise(p);
		p = mat2(vec2(1.72,1.13), vec2(-1.13,1.72)) * p + 11.4;
		weight *= .5;
	}
	return n;
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 base = mix(zenith, horizon, exp(-h * 7.0));
	// Long horizontal banks darken towards their crests. Let the low sun
	// catch their lower edges, even in chapters without a visible disc.
	vec2 p = d.xz / (h + .12);
	float bank = cloud(p * vec2(1.6, 3.4) + 8.6);
	float cover = smoothstep(.38,.68,bank) * smoothstep(.0,.09,h);
	vec3 shade = mix(zenith, horizon, .16 * exp(-h * 2.3));
	base = mix(base, shade, cover * .84);
	base += horizon * (.38 * cover * (1.0 - cover) + .12 * exp(-h * 27.0));

	if (moon_strength > 0.0) {
		float r = distance(d, moon_axis);
		float clear = 1.0 - .94 * cover;
		float halo = .21 / (1.0 + r*r * 88.0) + .25 * exp(-r * 5.0) * cover;
		float disc = 0.0;
		if (r < .052) {
			vec3 right = normalize(cross(moon_axis, vec3(0.0, 1.0, 0.0)));
			vec2 uv = vec2(dot(d, right), dot(d, cross(right, moon_axis))) * 20.0;
			float maria = noise(uv * 2.6) + .3 * noise(uv * 9.0);
			float limb = sqrt(max(0.0, 1.0 - dot(uv, uv)));
			float light = smoothstep(-.24, .48, limb + .6 * uv.x + .16 * uv.y);
			disc = (1.0 - smoothstep(.048,.051,r)) * (1.86 - maria) * clear * light;
		}
		base += corona * (halo + disc) * moon_strength;
		vec2 stars = d.xz / (.35 + h) * 168.0;
		float star = step(.993,hash(floor(stars))) * (1.0 - smoothstep(.04,.23,length(fract(stars)-.5)));
		base += corona * (star * smoothstep(.08,.36,h) * clear * moon_strength);
	}
	COLOR = mix(horizon * .18, base, smoothstep(-.18, .005, d.y));
}
