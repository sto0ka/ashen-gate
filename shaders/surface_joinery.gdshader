shader_type spatial;

uniform sampler2D base_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color;
uniform float rough;
uniform float metal;
uniform float scale_uv;
uniform bool timber;

varying vec2 limits;

void vertex() {
	// The longer axis of each face carries the grain, even on rotated beams.
	vec3 extent = abs(VERTEX) * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 face = extent * (1.0 - abs(NORMAL));
	vec3 along = face.x >= max(face.y, face.z) ? vec3(1., 0., 0.) : (face.y >= face.z ? vec3(0., 1., 0.) : vec3(0., 0., 1.));
	vec3 across = cross(NORMAL, along);
	TANGENT = along;
	BINORMAL = across;
	UV = vec2(dot(sign(VERTEX) * extent, along), dot(sign(VERTEX) * extent, across));
	limits = abs(UV);
}

void fragment() {
	vec2 uv = UV * scale_uv;
	vec3 base = texture(base_map, uv).rgb;
	vec2 bump = texture(relief, uv).rg * 2.0 - 1.0;
	vec2 edge = limits - abs(UV);
	float pixel = max(length(fwidth(UV)) * 0.35, 0.001);
	float lip = 1.0 - smoothstep(0., 0.013 + pixel, min(edge.x, edge.y));
	lip *= 1.0 - smoothstep(0.01, 0.05, pixel);
	bump += (edge.x < edge.y ? vec2(sign(UV.x), 0.) : vec2(0., sign(UV.y))) * lip * 0.48;
	if (timber) {
		float plank = UV.y / 0.305 + 0.5;
		float offset = fract(plank) - 0.5;
		float gap = (0.5 - abs(offset)) * 0.305;
		float seam = 1.0 - smoothstep(0.002 - pixel, 0.011 + pixel, gap);
		base *= 0.78 + 0.41 * fract(floor(plank) * 0.618 + 0.51) - seam * 0.65;
		bump.y += sign(offset) * (1.0 - smoothstep(0., 0.019, gap)) * 0.41;
	}
	ALBEDO = base * tint.rgb * (1.0 + lip * 0.22);
	ROUGHNESS = clamp(rough + (base.g - base.r) * 0.12 - lip * 0.10 + length(bump) * 0.15, 0.26, 1.0);
	METALLIC = metal;
	NORMAL = normalize(NORMAL + TANGENT * bump.x - BINORMAL * bump.y);
}
