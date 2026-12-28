extends RefCounted
## The gillwrights of Merrow as you see them through the apse glass: painted people
## in the deep, a lantern at the throat, their hems lost in the dark water.

const FOLK := ["cantor_drowned", "fishwife", "cantor_drowned", "chandler", "cantor_drowned", "old_salt"]
const TALL := 1.85

const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 rim;        // the painted figure inside its sheet: left, top, right, bottom
uniform bool turned = false;
uniform float throat = 0.27;
varying float sunk;
void vertex() {
	// Upright, and always towards the eye.
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 way = CAMERA_POSITION_WORLD - at;
	way.y = 0.0;
	way = normalize(way + vec3(0.0, 0.0, 0.0001));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), way));
	float low = UV.y * UV.y;
	float t = TIME * 1.1 + at.x * 1.7;
	float sway = (sin(t + UV.y * 3.5) * 0.13 + sin(t * 0.6) * 0.05) * low;
	vec3 p = at + side * (VERTEX.x + sway) + vec3(0.0, VERTEX.y, 0.0) + way * sin(t * 0.8 + UV.y * 2.5) * 0.08 * low;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	NORMAL = normalize(mat3(inverse(MODEL_MATRIX)) * way);
	sunk = UV.y;
}
float speck(vec2 p) { return fract(52.98 * fract(dot(floor(p), vec2(0.0671, 0.00584)))); }
void fragment() {
	vec2 uv = mix(rim.xy, rim.zw, vec2(turned ? 1.0 - UV.x : UV.x, UV.y));
	vec4 c = texture(paint, uv);
	float whole = 1.0 - smoothstep(0.62, 1.0, sunk);
	if (c.a < 0.5 || speck(FRAGCOORD.xy) > whole + 0.04) discard;
	float light = exp(-pow(distance(vec2(UV.x * 0.5, UV.y), vec2(0.25, throat)) * 4.2, 2.0));
	vec3 deep = c.rgb * vec3(0.42, 0.72, 0.72) + vec3(0.0, 0.012, 0.016);
	ALBEDO = deep;
	EMISSION = deep * 0.22 + c.rgb * vec3(1.0, 0.72, 0.40) * light * 1.5;
	ROUGHNESS = 1.0;
}
"""

static var _shader: Shader
static var _looks := {}


static func add(lantern: Node3D, i: int) -> MeshInstance3D:
	var who: String = FOLK[i % FOLK.size()]
	var key := "%s%d" % [who, (i / FOLK.size()) % 2]
	if not _looks.has(key):
		_looks[key] = _look(who, (i / FOLK.size()) % 2 == 1)
	var quad := QuadMesh.new()
	quad.size = Vector2(TALL * _looks[key].get_meta("wide"), TALL)
	quad.subdivide_depth = 9
	var body := MeshInstance3D.new()
	body.name = "gillwright_body"
	body.mesh = quad
	body.material_override = _looks[key]
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.custom_aabb = AABB(Vector3(-1, -1.2, -1), Vector3(2, 2.4, 2))
	# The lantern hangs where the painted one does.
	body.position.y = .05 - TALL * (.5 - .27)
	lantern.add_child(body)
	return body


static func _look(who: String, turned: bool) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var baked := load("res://art/cast/%s.res" % who)
	var paint: Texture2D = baked.get_meta("albedo")
	var bounds := Rect2(baked.get_meta("bounds"))
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("paint", paint)
	mat.set_shader_parameter("rim", Vector4(bounds.position.x / paint.get_width(), bounds.position.y / paint.get_height(),
		bounds.end.x / paint.get_width(), bounds.end.y / paint.get_height()))
	mat.set_shader_parameter("turned", turned)
	mat.set_meta("wide", bounds.size.x / bounds.size.y)
	return mat
