shader_type spatial;

uniform sampler2D base_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D weather : filter_linear_mipmap, repeat_enable;
uniform sampler2D courses : filter_nearest, repeat_enable;
uniform sampler2D flags : filter_nearest, repeat_enable;
uniform vec4 tint : source_color;
uniform float rough;
uniform float metal;
uniform float scale_uv;
uniform bool rubble;
uniform bool brick;

varying flat float paving;
varying flat float patterned;
varying vec2 face;
varying vec2 limits;
varying vec2 vertical;

void vertex() {
	// An orthonormal basis keeps the scale along a slope. Adjacent treads
	// and adjacent slabs share an origin, regardless of box proportions.
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	paving = float(n.y > 0.68);
	vec3 reference = abs(n.y) > 0.68 ? vec3(0., 0., 1.) : vec3(0., 1., 0.);
	vec3 u = normalize(cross(reference, n));
	vec3 v = cross(n, u);
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	UV = vec2(dot(p, u), dot(p, v));
	TANGENT = transpose(MODEL_NORMAL_MATRIX) * u;
	BINORMAL = transpose(MODEL_NORMAL_MATRIX) * v;
	vec3 local = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	face = abs(NORMAL.y) > 0.5 ? local.xz : (abs(NORMAL.x) > 0.5 ? local.zy : local.xy);
	limits = abs(face);
	vec3 extent = abs(VERTEX);
	float half_height = dot(extent, abs(vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y)));
	vertical = vec2(p.y - MODEL_MATRIX[3].y, half_height);
	patterned = float(max(limits.x, limits.y) > 0.96 && min(limits.x, limits.y) > 0.25 && n.y > -0.65);
#ifdef WHOLE
	// One mesh for a whole building: no box to take edges from, so lay stones everywhere.
	patterned = 1.0;
	face = vec2(0.0);
	limits = vec2(10.0);
	vertical = vec2(p.y, 0.0);
#endif
}

void fragment() {
	vec2 meters = UV * scale_uv / (brick ? 0.55 : 0.32);
	vec4 stain = texture(weather, meters * vec2(0.127, 0.079));
	vec4 wear = texture(weather, meters * 0.69);
	vec3 rock = texture(base_map, UV * scale_uv).rgb;
	vec2 bump = texture(relief, UV * scale_uv).rg * 2.0 - 1.0;
	float dirt = smoothstep(0.36, 0.72, stain.r + wear.g * 0.14);
	float age = rubble ? 1.0 : (paving > 0.5 ? 0.76 : 0.33);
	float unit = brick ? 0.085 : (rubble ? 0.14 : 0.151);
	vec2 warp = (stain.gb - 0.5) * 0.082 + (wear.rb - 0.5) * 0.044;
	vec2 pos = (meters + warp * age) / unit;
	vec2 cell = floor(pos);
	vec2 lookup = (cell + 0.5) / 64.0;
	vec4 block = (paving > 0.5 && !brick ? texture(flags, lookup) : texture(courses, lookup)) * 255.0;
	vec2 center = (fract(pos) + block.xy - 0.5 * block.zw) * unit;
	vec2 edge = 0.5 * block.zw * unit - abs(center);
	float cut = max(0.0, wear.a - 0.56) * 0.063 * age;
	float distance_to_joint = min(min(edge.x, edge.y), (edge.x + edge.y - 0.055 * age) * 0.707) - cut;
	float pixel = max(0.001, length(fwidth(meters)) * 0.35);
	float joint = (1.0 - smoothstep(0.002 - pixel, 0.010 + pixel, distance_to_joint)) * patterned;
	float bevel = (1.0 - smoothstep(0.004, 0.026 + 0.017 * age, distance_to_joint)) * patterned;
	bevel *= 1.0 - smoothstep(0.015, 0.085, pixel);
	vec2 slope = edge.x < edge.y ? vec2(sign(center.x), 0.) : vec2(0., sign(center.y));
	bump += slope * (bevel - joint * 0.63) * 0.49;

	// The block ID includes the tile offset, so successive walls don't
	// repeat the same sequence of light and dark stones.
	vec2 id = cell - round(block.xy);
	vec2 shade = fract(vec2(dot(id, vec2(0.75488, 0.56984)), dot(id, vec2(0.3183, 0.4142)))) - 0.5;
	rock *= 1.0 + (shade.x * 0.41 + shade.y * vec3(0.17, 0.01, -0.14)) * patterned;
	rock *= 1.0 - 0.44 * joint + 0.070 * bevel;
	float bottom = vertical.x + vertical.y;
	float damp = (1.0 - smoothstep(0.0, 0.38 + dirt * 0.85, bottom)) * (1.0 - paving);
	float soot = (1.0 - smoothstep(0.0, 0.28, vertical.y - vertical.x)) * (1.0 - paving);
#ifdef WHOLE
	soot = 0.0;
#endif
	float moss = damp * smoothstep(0.55, 0.83, stain.b + wear.a * 0.28) * (brick ? 0.0 : 1.0);
	rock *= 1.16 - dirt * 0.28 - damp * 0.27 - soot * 0.14;
	rock *= mix(vec3(1.0), vec3(0.72, 0.86, 0.52), moss);
	vec2 rim = limits - abs(face);
	float lip = 1.0 - smoothstep(0.0, 0.026, min(rim.x, rim.y));
	ALBEDO = rock * tint.rgb * (1.0 + lip * 0.12);
	ROUGHNESS = clamp(rough - paving * 0.062 - damp * 0.13 + joint * 0.22 + 0.29 * (wear.r - 0.5) - 0.095 * dirt, 0.32, 0.98);
	METALLIC = metal;
	NORMAL = normalize(NORMAL + TANGENT * bump.x - BINORMAL * bump.y);
}
