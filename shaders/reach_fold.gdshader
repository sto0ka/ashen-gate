shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
varying vec3 local;
void vertex(){
	local=VERTEX;
	float ripple=sin(TIME*2.+VERTEX.y*4.)*.08+cos(TIME*3.+VERTEX.x*4.)*.08;
	VERTEX+=NORMAL*ripple;
}
void fragment(){
	float edge=1.-clamp(dot(NORMAL,VIEW),0.,1.);
	float flux=sin(local.y*19.+TIME*2.+sin(local.x*4.-TIME)+cos(local.z*6.));
	float belt=pow(max(0.,flux),17.)*pow(edge,1.3);
	vec2 shift=NORMAL.xy*(.025+.017*flux)*(1.-smoothstep(.24,.95,edge));
	vec3 color=texture(scene,SCREEN_UV+shift).rgb;
	color.r=texture(scene,SCREEN_UV+shift*1.38).r;
	ALBEDO=color*vec3(.73,.95,1.)+vec3(.18,.68,.89)*(.11*edge+belt*2.4);
	ALPHA=.76*(1.-smoothstep(.82,.99,edge));
}
