shader_type spatial;
render_mode cull_disabled;
uniform vec3 dye : source_color = vec3(.37, .035, .085);
uniform vec3 braid : source_color = vec3(.87, .64, .29);
uniform float repeats = 1.0;
uniform bool hanging = true;

void vertex() {
	if (hanging) {
		float t = TIME * 1.6 + MODEL_MATRIX[3].x;
		VERTEX.z += (.07 * sin(UV.x * 17.0 + UV.y * 2.5) + .10 * UV.y * sin(t + 4.0 * UV.y + 2.0 * UV.x));
		VERTEX.y += UV.y * UV.y * (.48 * abs(UV.x - .5) + .045 * sin(37.0 * UV.x));
	}
}

float stroke(float d, float w) {
	float aa = max(.0002, fwidth(d) * .6);
	return 1.0 - smoothstep(w - aa, w + aa, abs(d));
}

void fragment() {
	vec2 p = vec2(abs(UV.x - .5), fract(UV.y * repeats) - .5);
	float hem = stroke(p.x-.46,.007) + stroke(p.x-.41,.003);
	float knot = abs(fract(p.y * 12.0)-.5);
	hem += stroke(abs(p.x-.435) + knot*.04 - .018, .003);
	// A pointed aureole, suspended bell and a single drop of metal.
	vec2 q = p * vec2(1.0, hanging ? 2.25 : 1.0);
	float radius = length(q);
	float mark = stroke(radius-.258,.007) + stroke(radius-.276,.002);
	mark += stroke(q.x + abs(q.y)*.76-.27,.006);
	mark += stroke(q.x-.068-.85*pow(max(q.y+.09,0.0),2.0),.011) * step(-.09,q.y)*step(q.y,.095);
	mark += stroke(length(vec2(q.x,q.y+.09))-.068,.011)*step(q.y,-.09);
	mark += stroke(q.y-.105,.012)*step(q.x,.136) + 1.0-smoothstep(.022,.029,length(q-vec2(0,.15)));
	float wear = .78 + .05*sin(UV.x*73.0 + sin(p.y*43.0)) + .04*cos(p.y*135.0);
	if (!hanging) {
		float aisle = smoothstep(.06, .36, p.x);
		float dist = abs(UV.y-.5);
		mark *= mix(.12, .64, smoothstep(.28,.32,dist));
		wear *= .66 + .34 * aisle;
	}
	float gold = clamp(mark + hem,0.0,1.0) * wear;
	float fold = hanging ? .8+.2*cos(UV.x*17.0+UV.y*2.5) : 1.0;
	ALBEDO = mix(dye * wear, braid, gold) * fold;
	ROUGHNESS = mix(.94,.44,gold);
	METALLIC = gold*.52;
	EMISSION = braid * gold * .09;
}
