shader_type spatial;
// A spare eye out of its socket: the pupil looks along +Z of the mesh.
// Wet, yellowed and veined, with a fibrous iris under a clouded lens.
uniform vec3 iris : source_color = vec3(.16, .33, .33);
uniform float seed = 0.0;
varying vec3 n;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	n = normalize(VERTEX);
}

void fragment() {
	vec3 d = normalize(n);
	vec3 q = d + seed;
	float off = acos(clamp(d.z, -1.0, 1.0));
	float turn = atan(d.y, d.x);
	float cloud = noise(q * 3.0) * .6 + noise(q * 8.0) * .4;
	vec3 ball = mix(vec3(.43, .33, .24), vec3(.60, .52, .40), cloud);
	// Veins wander in from the back and thin out before the iris.
	float bend = noise(q * 6.0) * .5 + noise(q * 15.0) * .22;
	float vein = 1.0 - smoothstep(.0, .055, abs(noise(q * 4.6 + bend * 2.0) - .5));
	float fine = 1.0 - smoothstep(.0, .05, abs(noise(q * 11.0 + bend * 3.0) - .5));
	float back = smoothstep(.52, 1.35, off);
	ball = mix(ball, vec3(.29, .035, .03), clamp(vein * back * .85 + fine * back * .4, 0.0, .9));
	ball = mix(ball, vec3(.25, .05, .045), smoothstep(1.0, 2.0, off) * .75);
	float fibre = noise(vec3(cos(turn) * 13.0, sin(turn) * 13.0, off * 4.0 + seed));
	vec3 ring = iris * mix(.35, 1.25, fibre) * mix(1.15, .3, smoothstep(.2, .46, off));
	ring = mix(vec3(.31, .19, .07) * (.6 + fibre), ring, smoothstep(.17, .27, off + fibre * .05));
	float edge = off + (fibre - .5) * .025;
	vec3 colour = mix(ring, ball, smoothstep(.42, .5, edge));
	float pupil = 1.0 - smoothstep(.17, .195, edge);
	colour = mix(colour, vec3(.006, .005, .006), pupil);
	// The lens has begun to turn milky.
	colour = mix(colour, vec3(.32, .35, .33), (1.0 - smoothstep(.1, .5, off)) * smoothstep(.45, .8, noise(q * 5.0 + 3.0)) * .3);
	ALBEDO = colour;
	ROUGHNESS = mix(.12, .3, smoothstep(.4, .6, off)) + cloud * .1;
	SPECULAR = .65;
}
