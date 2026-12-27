shader_type spatial;
// The diving bell's thick glass with a lamp burning inside: a soft core, old
// scratches, and a bright edge where the glass is seen side-on.
uniform vec3 tint : source_color = vec3(0.32, 0.87, 0.80);

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float turn = atan(at.z, at.x);
	float core = pow(facing, 7.0) * exp(-pow((at.y + 0.1) / 0.42, 2.0));
	float bench = smoothstep(-0.46, -0.40, at.y);
	float wave = 0.5 + 0.5 * sin(turn * 23.0 + sin(at.y * 6.0) * 1.6);
	float scratch = smoothstep(0.985, 1.0, sin(at.y * 47.0 + turn * 11.0) * sin(turn * 61.0 - at.y * 13.0));
	ALBEDO = tint * 0.05;
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	EMISSION = tint * ((0.16 + 0.07 * wave) * (0.35 + 0.65 * bench) + 0.45 * pow(1.0 - facing, 3.0) + 0.25 * scratch)
		+ vec3(1.0, 0.78, 0.46) * 2.3 * core * (0.93 + 0.07 * sin(TIME * 1.9));
}
