shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec2 sea;
uniform float surge = 0.0;
void vertex() {
	sea = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
float wave(vec2 p) {
	return sin(p.x + sin(p.y * .87)) * cos(p.y * .68 + sin(p.x * .57));
}
void fragment() {
	vec2 p = sea * .43;
	float t = TIME * .35;
	float swell = wave(p * .36 + t*.4);
	float ripple = wave(p + swell + t) + .55*wave(p.yx * 2.1 - t);
	float thread = pow(max(0., 1. - abs(ripple)*.9), 9.);
	vec3 deep = mix(vec3(.006,.008,.035),vec3(.042,.13,.19),swell*.5+.5);
	ALBEDO = deep + vec3(.16,.64,.82)*thread*(.14 + .6*surge) + vec3(.12,.04,.025)*surge;
}
