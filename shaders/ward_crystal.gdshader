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
	ALBEDO = tint * 0.35;
	METALLIC = 0.1;
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
	EMISSION = tint * strength * (0.22 + 0.45 * core + 0.8 * rim + 0.5 * veil) * (0.92 + 0.08 * sin(TIME * 1.3));
}
