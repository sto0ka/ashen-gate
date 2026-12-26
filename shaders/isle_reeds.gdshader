shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform vec2 goal;
uniform float clock;
uniform float gale;
varying float height;
varying float gold;
void vertex() {
    height = 1.0 - UV.y;
    vec2 base = (MODEL_MATRIX * vec4(0.,0.,0.,1.)).xz;
    gold = fract(sin(dot(floor(base*1.5),vec2(12.9898,78.233)))*4375.5453);
    vec2 wind = normalize(goal-base+vec2(.0001));
    float wave = sin(clock*3.5+length(goal-base)*1.4);
    float bow = (.14+.06*wave+gale*(.56+.18*wave))*height*height;
    VERTEX.xz += bow*wind;
    VERTEX.y -= bow*bow*.45;
    VERTEX.x += .07*height*sin(base.y+clock*2.);
}
void fragment() {
    // A thin stalk under a feathered plume, combed downwind.
    float across = (UV.x-.5)*2.;
    float width = abs(across);
    float along = clamp((height-.56)/.43,0.,1.);
    float plume = step(.56,height);
    float hair = height*88.-width*11.;
    float strand = mix(fract(sin(floor(hair)*91.7+gold*40.)*4375.5),fract(sin(floor(hair*.31+sign(across)*.5)*47.3)*917.5),.45);
    float feather = sin(pow(along,.72)*3.14159)*(.32+.62*strand);
    float leaf = smoothstep(.10,.30,height)*(1.-smoothstep(.34,.56,height))*step(0.,across*(gold-.5));
    float edge = max(mix(.11,feather,plume), leaf*(.75-abs(height-.30)*2.6));
    if (width > edge) discard;
    vec3 straw = mix(vec3(.045,.050,.014),vec3(.36,.25,.055),height);
    vec3 seed = mix(vec3(.30,.17,.045),vec3(.62,.47,.24),gold);
    seed *= mix(.62,1.12,strand)*mix(.8,1.1,1.-width);
    ALBEDO = mix(straw,seed,plume);
    EMISSION = seed*plume*(.05+.14*gale);
    NORMAL = normalize(vec3(across*.5,.8,.4));
    BACKLIGHT = ALBEDO*.5;
    ROUGHNESS = .9;
}
