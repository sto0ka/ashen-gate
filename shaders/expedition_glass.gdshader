shader_type spatial;
// Grown glass: near black where it leaves the wood, coloured and clear towards the point.
// COLOR.r runs from root to tip, COLOR.g picks the hue, COLOR.b says how much light it holds.
uniform vec3 cold : source_color = vec3(0.10, 0.36, 0.40);
uniform vec3 warm : source_color = vec3(0.46, 0.13, 0.19);
uniform vec3 dusk : source_color = vec3(1.0, 0.55, 0.36);
uniform float glow = 1.0;
uniform float grain = 1.0; // smaller for big pieces

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float up = COLOR.r;
	vec3 hue = mix(cold, warm, COLOR.g);
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 3.0);
	// Flaws inside the shard slide against its faces as the eye moves.
	vec3 look = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 deep = (at - look * 0.16 / grain) * grain;
	float flaw = smoothstep(0.62, 1.0, sin(deep.x * 5.3 + deep.y * 2.1) * sin(deep.y * 3.7 - deep.z * 6.1) * 0.5 + 0.5);
	ALBEDO = mix(hue * 0.12, hue * 0.75, up);
	METALLIC = 0.25;
	ROUGHNESS = mix(0.34, 0.12, up);
	SPECULAR = 0.75;
	EMISSION = glow * (hue * (0.10 + 0.55 * up * up + 0.9 * flaw * up) * (0.35 + 2.4 * COLOR.b) + dusk * rim * 0.16 * up);
}
