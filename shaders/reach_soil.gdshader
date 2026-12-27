shader_type spatial;
uniform float dry : hint_range(0.0, 1.0) = 0.0;
varying vec2 ground;
float hash(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 i=floor(p), u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+1.),u.x),u.y);
}
void vertex(){ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
	vec2 p=ground;
	float hill=noise(p*.16)*.7+noise(p*.49)*.3;
	float grit=noise(p*9.)*.6+noise(p*32.)*.4;
	float x=abs(p.x+2.*sin(p.y*.124)+.5*sin(p.y*.35));
	float lane=min(x,abs(p.y-10.+3.*sin(p.x*.15)));
	float road=1.-smoothstep(1.8,3.9,lane+hill);
	float ruts=1.-smoothstep(.07,.27,abs(lane-1.05)+grit*.1);
	float wet=smoothstep(.57,.61,hill+grit*.05+ruts*.1);
	wet*=1.-dry;
	vec3 earth=mix(vec3(.061,.066,.029),vec3(.155,.11,.066),road);
	ALBEDO=mix(earth*(.5+grit*.87+hill*.35),vec3(.035,.059,.061),wet*.87);
	ROUGHNESS=mix(.82,.13,wet);
	METALLIC=.19*wet;
	float h=(grit*.007+noise(p*1.7)*.035-ruts*.06)*(1.-.98*wet);
	NORMAL=normalize(NORMAL+vec3(dFdx(h),dFdy(h),0.)*5.);
}
