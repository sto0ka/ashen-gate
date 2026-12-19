shader_type spatial;
varying vec3 wp;
uniform float power = 1.0;
float hash(vec2 p) {
    vec3 q = fract(p.xyx * vec3(.1031,.11369,.13787));
    q += dot(q, q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
    vec2 p=wp.xz;
    vec2 row=p*vec2(1.3,2.6);
    row.x+=.5*mod(floor(row.y),2.);
    vec2 joint=abs(fract(row)-.5);
    float brick=1.-smoothstep(.46,.5,max(joint.x,joint.y));
    float grain=hash(floor(p*85.));
    float stone=hash(floor(row));
    float puddle=smoothstep(.05,.32,sin(p.x*1.9+sin(p.y))+sin(p.y*3.+p.x)+.2*grain);
    vec2 tile=p*2.8;
    vec2 center=floor(tile);
    float age=fract(TIME*1.73+hash(center));
    float ring=length(fract(tile)-.5);
    float ripple=(1.-smoothstep(.0,.043,abs(ring-.48*age)))*(1.-age)*puddle;
    float x=abs(p.x)+.16*sin(p.y*43.)+.34*grain+ripple;
    float stripe=(1.-smoothstep(.025,.06,abs(x-.35*grain-2.8)))*step(.25,fract(p.y*.45));
    vec3 neon=mix(vec3(1.,.012,.27),vec3(.015,.69,1.),smoothstep(-1.,1.,p.x));
    float pool=exp(-abs(x-4.4)*.73)*(.44+.36*sin(p.y*.77)+.2*grain);
    vec3 tint=vec3(.052,.060,.09)*(.3+stone*.6+grain*.32)*(.3+.7*brick);
    ALBEDO=tint+vec3(.35,.25,.10)*stripe;
    EMISSION=power*neon*(.022+.45*puddle)*pool+vec3(.025,.042,.06)*ripple;
    ROUGHNESS=mix(.59,.15,puddle)+.068*grain;
    METALLIC=.36;
    NORMAL=normalize(NORMAL+vec3((grain-.5)*.038,ripple*.1,0.));
}
