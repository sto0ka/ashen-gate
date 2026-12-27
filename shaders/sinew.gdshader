shader_type spatial;
// Muscle: bundles of fibre with dark seams between them, pale tendon and thin
// blue veins on top. Drawn in the piece's own space, so it moves with the piece.
uniform vec3 deep : source_color = vec3(.10, .015, .035);
uniform vec3 raw : source_color = vec3(.29, .045, .085);
uniform vec3 tendon : source_color = vec3(.60, .42, .33);
uniform float scale = 1.0;
varying vec3 at;
varying vec3 facing;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 n = abs(facing);
	vec2 p = (n.z > .6 ? at.xy : n.x > .6 ? at.zy : at.xz) * scale;
	// Fibres run across and sag in the middle, like something holding a weight.
	p.y += .16 * p.x * p.x + (noise(p * .8) - .5) * .5;
	float across = p.y * 2.6;
	float bundle = abs(fract(across + noise(vec2(p.x * .9, floor(across))) * .35) - .5) * 2.0;
	// Fibres blur into the bundle before they get finer than a pixel.
	float fine = 1.0 - smoothstep(.12, .45, fwidth(p.y * 46.0));
	float fibre = mix(.5, noise(vec2(p.x * 1.6 + floor(across) * 7.0, p.y * 46.0)), fine);
	float swell = 1.0 - bundle * bundle;
	float seam = smoothstep(.0, .42, swell);
	float vein = 1.0 - smoothstep(.0, .05, abs(noise(p * vec2(1.7, 2.3) + 9.0) - .5));
	vein *= smoothstep(.45, .7, noise(p * .9 + 31.0));
	float white = smoothstep(.62, .86, noise(vec2(p.x * .7, p.y * 9.0) + 17.0));
	vec3 col = mix(deep, raw, seam * (.55 + .45 * fibre));
	col = mix(col, tendon, white * .5 * seam);
	col = mix(col, vec3(.07, .06, .13), vein * .7);
	float height = swell * .05 + fibre * .008 + vein * .012;
	// Bump from the height itself: no texture and no tangents needed.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 lean = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	float far = smoothstep(26.0, 8.0, -VERTEX.z);
	NORMAL = normalize(mix(NORMAL, normalize(max(abs(det), 1e-7) * NORMAL - lean), .8 * far));
	ALBEDO = col;
	ROUGHNESS = mix(.62, .3, seam * (1.0 - white));
	SPECULAR = .55;
}
