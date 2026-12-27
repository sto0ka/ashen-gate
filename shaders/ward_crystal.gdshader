shader_type spatial;
// Cut crystal with light caught in it: bright along the edges and through slow inner veils.
uniform vec3 tint : source_color = vec3(0.69, 0.35, 0.88);
uniform float strength = 1.5;
// How much finer the veils are than in a waist-high crystal.
uniform float grain = 1.0;

varying vec3 at;

void vertex() {
	at = VERTEX * grain;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	// Look a little way in along the view, so the veils shift as the eye moves.
	vec3 look = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 deep = at - look * 0.22;
	float veil = sin(deep.y * 9.0 + sin(deep.x * 11.0 + TIME * 0.4) * 1.7 + deep.z * 6.0);
	veil = smoothstep(0.35, 1.0, veil);
	float core = smoothstep(0.7, -0.5, at.y);
	// Every cut face takes the light its own way.
	vec3 side = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float facet = 0.35 + 0.65 * pow(0.5 + 0.5 * dot(side, normalize(vec3(0.5, 0.55, 0.67))), 1.6);
	// Old fractures, at three depths.
	float flaw = 0.0;
	for (int i = 0; i < 3; i++) {
		vec3 q = at - look * (0.04 + 0.13 * float(i));
		vec3 lean = normalize(vec3(sin(float(i) * 2.4 + 0.6), 0.55, cos(float(i) * 2.4 + 0.6)));
		float cut = abs(sin(dot(q, lean) * (6.5 + float(i) * 2.0) + 0.5 * sin(q.y * 5.0 + q.x * 7.0) + float(i)));
		float line = 1.0 - smoothstep(0.0, 0.035 + fwidth(cut), cut);
		flaw += line * smoothstep(-0.2, 0.9, sin(q.x * 9.0 + q.y * 4.0 + float(i) * 1.7)) * (1.0 - 0.27 * float(i));
	}
	ALBEDO = tint * 0.35;
	METALLIC = 0.1;
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
	EMISSION = tint * strength * (facet * (0.10 + 0.34 * core + 0.30 * veil) + 0.7 * rim + 0.55 * flaw) * (0.92 + 0.08 * sin(TIME * 1.3));
}
