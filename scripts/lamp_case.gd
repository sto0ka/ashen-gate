extends RefCounted

## Gives plain glowing boxes and drums a lamp's frame and glass.
const CASE := preload("res://shaders/fx_lamp_case.gdshader")
const NAMES := ["face", "body", "globe", "mantle", "toro_box", "gaslight", "gas", "pilot", "counter_lens", "landing_glass", "watch_light", "core_sconce_glow", "counter_glow", "pylon_glass"]
# These are read as signals, coals or gems, or already have their own case.
const LEAVE := ["clamp", "coal", "flame", "ember", "warning", "headlamp", "splice", "gill", "surgery", "engine", "sleeper"]

static var _cases := {}


static func dress(visual: MeshInstance3D, node_name: String, size: Vector3, mat: Material, round_case: bool) -> void:
	var glow := mat as StandardMaterial3D
	if not glow or not glow.emission_enabled or glow.transparency or not is_lamp(node_name):
		return
	if size[size.min_axis_index()] < 0.11 or size[size.max_axis_index()] > 1.3:
		return
	var key := [size, round_case]
	if not _cases.has(key):
		var case := ShaderMaterial.new()
		case.shader = CASE
		case.set_shader_parameter("half_size", size * 0.5)
		case.set_shader_parameter("round_case", round_case)
		case.set_shader_parameter("open_below", size.y < size.x * 0.8)
		_cases[key] = case
	visual.material_overlay = _cases[key]


static func is_lamp(node_name: String) -> bool:
	for word: String in LEAVE:
		if word in node_name:
			return false
	return node_name in NAMES or "lamp" in node_name or "lantern" in node_name or "beacon" in node_name
