shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

// Intersections of long and short swell. Anchor the reflection in world space
// so it runs continuously over the join between the tunnel and the crossing.
varying vec3 floor_pos;
varying float up;

void vertex() {
	floor_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec2 p = floor_pos.xz;
	float t = TIME * 0.52;
	vec2 lens = p * 2.26 + vec2(0.48,-0.32)*t;
	lens += 0.64*sin(lens.yx * 1.53 + vec2(t,-t));
	lens += 0.32*sin(2.1*lens.yx + vec2(-t,0.44*t));
	float focus = sin(lens.x) + cos(lens.y) + 0.43*sin(dot(lens, vec2(1.4,-1.27)) + t);
	float line = 1.0-smoothstep(0.02, 0.19, abs(focus));
	float patches = smoothstep(-0.44,1.42,sin(0.94*p.x + 0.35*p.y + t) + cos(0.8*p.y + 0.31*t));
	ALBEDO = vec3(0.12,0.82,0.78);
	ALPHA = max(0.0,up) * patches * (0.058+0.32*line);
}
