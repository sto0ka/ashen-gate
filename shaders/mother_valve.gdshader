shader_type spatial;
uniform float beat;
varying vec3 tissue;
void vertex() {
	tissue = VERTEX;
}
void fragment() {
	vec3 p = tissue * 2.8;
	p += .28*sin(p.yzx*1.7+sin(p.zxy*2.2));
	float grain = sin(36.*p.y+6.*sin(p.x*4.)+3.*sin(p.z*5.));
	float flow = sin(p.x+sin(p.y)) + sin(p.y+p.z*.7)+cos(p.z+p.x*.5);
	float fiber = 1.-smoothstep(.015,.09+fwidth(flow),abs(flow));
	float branch = (1.-smoothstep(.0,.075+fwidth(flow),abs(sin(p.x*3.+p.z+flow)+cos(p.y*2.)))) * exp(-abs(flow)*2.);
	float veins = max(fiber,branch);
	ALBEDO = mix(vec3(.36,.038,.065),vec3(.11,.012,.036),veins) * (.88+.12*grain);
	ROUGHNESS = .26 + .09*grain;
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	EMISSION = vec3(.92,.115,.045)*(.11+.19*beat+veins*(.22+.7*beat)+.38*rim);
}
