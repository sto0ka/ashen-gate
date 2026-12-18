shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The tailoring coordinates travel with the skin, including on bent sleeves.
varying vec3 tailoring;

void vertex() {
	tailoring = UV.xyx;
	tailoring.z = UV2.x;
}

float grain(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 p = tailoring;
	float fibre = grain(floor(p * 280.0));
	float fleck = grain(floor(p * 89.0));
	float nap = sin(p.y * 1100.0 + sin(230.0 * p.x + p.z * 45.0));
	float dye = .86 + .18 * fibre + .12 * fleck + .024 * nap;
	ALBEDO = (OUTPUT_IS_SRGB ? sqrt(COLOR.rgb) : COLOR.rgb) * dye;
	ROUGHNESS = .84;
	SPECULAR = .22;
}
