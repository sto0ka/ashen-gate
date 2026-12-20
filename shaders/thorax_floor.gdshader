shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform float pulse;
uniform vec2 restored;
varying vec2 ground;
void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	// Two branches turn north around the dial. Light travels back from each
	// restored wing on the same pulse as the hall lamps.
	float east = step(0.0, ground.x);
	vec2 p = vec2(abs(ground.x), -ground.y);
	float active_side = mix(restored.x, restored.y, east);
	vec3 tint = mix(vec3(.08,.95,.48),vec3(.06,.54,1.0),east);
	float path = min(length(p - vec2(max(p.x,4.6),0.0)),
		length(p - vec2(1.25,max(p.y,3.35))));
	vec2 bend = p - vec2(4.6,3.35);
	if (bend.x<0.0 && bend.y<0.0) {
		path = abs(length(bend)-3.35);
	}
	float d = 7.4 - bend.x;
	if (bend.x<0.0) {
		d = 7.4 + (bend.y<0.0 ? atan(-bend.x,-bend.y)*3.35 : 5.262+bend.y);
	}
	float phase = fract(d*.04-pulse);
	float wave = exp(-16.0*phase);
	float line = abs(path-.13);
	float edge = max(.008, fwidth(path));
	float rim = 1.0-smoothstep(.015,.015+edge,line);
	float vein = exp(-path*10.0);
	ALBEDO = tint * (.09*rim + (.12+active_side*(.32+wave*3.))*vein);
	ALPHA = 1.0;
}
