shader_type spatial;
render_mode diffuse_burley;

// Breath sacs: wet skin, dark at the rim, with the green of the lung showing through.
uniform vec3 skin : source_color = vec3(.34, .12, .15);
uniform vec3 breath : source_color = vec3(.42, .95, .62);
varying float seed;

void vertex() {
	seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	VERTEX *= 1.0 + .06 * sin(TIME * .785 + seed * 1.6);
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float veins = smoothstep(.72, 1.0, abs(sin(UV.x * 31.0 + 3.0 * sin(UV.y * 9.0 + seed * 6.0))));
	ALBEDO = mix(skin, skin * 2.1, veins * .5);
	ROUGHNESS = .22;
	SPECULAR = .6;
	EMISSION = breath * pow(face, 2.6) * (.12 + .3 * seed * seed) * (1.0 - .5 * veins);
}
