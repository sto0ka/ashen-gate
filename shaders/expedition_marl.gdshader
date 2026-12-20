shader_type spatial;
uniform float radius = -10.0;
uniform float answer = 0.0;
varying vec2 basin;
void vertex(){
	basin = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float field(vec2 p) {
	vec2 a = floor(p);
	vec2 b = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(a),grain(a+vec2(1,0)),b.x),
		mix(grain(a+vec2(0,1)),grain(a+1.),b.x),b.y);
}
void fragment(){
	float coal = field(basin*.47);
	float silt = field(basin*2.8);
	float veins = abs(sin(basin.x*.95+coal*4.+silt*.75+sin(basin.y*.64)));
	float mica = smoothstep(.94,1.,veins);
	vec3 rock = mix(vec3(.019,.014,.029),vec3(.126,.081,.092),coal*silt);
	float wet = smoothstep(.59,.82,coal);
	ALBEDO = rock + .034*mica;
	ROUGHNESS = mix(.73,.19,wet);
	METALLIC = .28;
	float wave = 1.-smoothstep(.05,1.3,abs(length(basin-vec2(0.,1.))-radius));
	float axis = abs(abs(basin.x)-1.8);
	float road = (1.-smoothstep(.02,.09,axis))*step(basin.y,-24.);
	EMISSION = vec3(.95,.24,.05)*wave*(.26+mica*1.5)
		+ vec3(.03,.2,.21)*mica*wet
		+ road*mix(vec3(.034,.2,.24),vec3(1.,.46,.12),answer);
}
