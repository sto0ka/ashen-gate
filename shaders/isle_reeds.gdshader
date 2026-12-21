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
    float width = abs(UV.x-.5)*2.;
    float plume = smoothstep(.68,.75,height);
    float edge = mix(.23,1.-abs(height-.84)*5.,plume);
    if (width > edge+.065*sin(height*160.)) discard;
    vec3 straw = mix(vec3(.075,.069,.013),vec3(.56,.35,.062),height);
    vec3 seed = mix(vec3(.52,.26,.043),vec3(.95,.75,.41),gold);
    ALBEDO = mix(straw,seed,plume);
    EMISSION = seed*plume*(.09+.18*gale);
    NORMAL = normalize(vec3(0.,.8,.4));
    ROUGHNESS = .9;
}
