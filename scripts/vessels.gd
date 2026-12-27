extends RefCounted

## Turned things the player meets in nearly every chapter: the healing font and
## the cask of bottled fire. Shapes and materials are made once and shared.
const Bells = preload("res://scripts/bells.gd")

## Radius and height, from the foot up, over the lip and down into the bowl.
const FONT: Array[Vector2] = [
	Vector2(.84, 0), Vector2(.84, .10), Vector2(.74, .13), Vector2(.70, .20), Vector2(.50, .30), Vector2(.43, .46),
	Vector2(.43, .60), Vector2(.52, .66), Vector2(.52, .72), Vector2(.46, .76), Vector2(.60, .88), Vector2(.80, 1.0),
	Vector2(.88, 1.12), Vector2(.90, 1.26), Vector2(.86, 1.29), Vector2(.80, 1.27), Vector2(.77, 1.10), Vector2(.60, 1.0), Vector2(0, .98),
]
const RINGS: Array[Vector2] = [Vector2(.86, 1.27), Vector2(.53, .69), Vector2(.80, .12)]
const WATER := .78
const LEVEL := 1.19
const CASK: Array[Vector2] = [
	Vector2(0, .025), Vector2(.31, .025), Vector2(.32, 0), Vector2(.355, 0), Vector2(.40, .18), Vector2(.432, .38), Vector2(.44, .5),
	Vector2(.432, .62), Vector2(.40, .82), Vector2(.355, 1), Vector2(.32, 1), Vector2(.31, .975), Vector2(0, .975),
]
const HOOPS: Array[Vector2] = [Vector2(.373, .07), Vector2(.424, .29), Vector2(.424, .71), Vector2(.373, .93)]

static var _made := {}


static func _shader(path: String) -> ShaderMaterial:
	if not _made.has(path):
		var mat := ShaderMaterial.new()
		mat.shader = load(path)
		_made[path] = mat
	return _made[path]


## Each facet of the outline gets its own normal, so edges stay cut.
static func turned(key: String, line: Array[Vector2], size: Vector2, sides: int) -> ArrayMesh:
	if _made.has(key):
		return _made[key]
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size() - 1:
		_strip(out, line[i] * size - Vector2(0, size.y * .5), line[i + 1] * size - Vector2(0, size.y * .5), sides)
	_made[key] = out.commit()
	return _made[key]


## Flat bands round a turned shape, all in one mesh.
static func bands(key: String, at: Array[Vector2], size: Vector2, wide: float, thick: float, sides: int) -> ArrayMesh:
	if _made.has(key):
		return _made[key]
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in at:
		var y := p.y * size.y - size.y * .5
		var inner := p.x * size.x - thick * .5
		var outer := p.x * size.x + thick
		var low := y - wide * .5
		var high := y + wide * .5
		_strip(out, Vector2(inner, low), Vector2(outer, low), sides)
		_strip(out, Vector2(outer, low), Vector2(outer, high), sides)
		_strip(out, Vector2(outer, high), Vector2(inner, high), sides)
	_made[key] = out.commit()
	return _made[key]


static func _strip(out: SurfaceTool, low: Vector2, high: Vector2, sides: int) -> void:
	var along := high - low
	var lean := Vector2(along.y, -along.x).normalized()
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var corners := [[low, a], [low, b], [high, a], [high, b]]
		for k: int in [0, 1, 2, 1, 3, 2]:
			var way := Vector3(cos(corners[k][1]), 0, sin(corners[k][1]))
			var p: Vector2 = corners[k][0]
			out.set_normal(way * lean.x + Vector3.UP * lean.y)
			out.set_uv(Vector2(float(corners[k][1]) / TAU * 4.0, p.y))
			out.add_vertex(way * p.x + Vector3.UP * p.y)


static func _look(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var look := MeshInstance3D.new()
	look.name = node_name
	look.mesh = mesh
	look.material_override = mat
	look.position = pos
	parent.add_child(look)
	return look


static func dress_font(base: Node3D, mats: Dictionary) -> void:
	# The bowl replaces the plain drum it is solid as.
	var stone := base.get_child(0) as MeshInstance3D
	stone.mesh = turned("font", FONT, Vector2.ONE, 20)
	stone.position.y = .5 - base.position.y
	var holder := base.get_parent() as Node3D
	_look(holder, "font_rings", bands("font_rings", RINGS, Vector2.ONE, .05, .022, 20), mats.brass, Vector3.UP * .5)
	if not _made.has("water"):
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = .01
		disc.radial_segments = 20
		disc.rings = 0
		disc.cap_bottom = false
		_made.water = disc
	var water := _look(holder, "font_liquid", _made.water, _shader("res://shaders/font_water.gdshader"), Vector3.UP * LEVEL)
	water.scale = Vector3(WATER, 1, WATER)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func dress_cask(cask: Node3D, mats: Dictionary) -> void:
	_look(cask, "cask_body", turned("cask", CASK, Vector2(1, 1.05), 14), _shader("res://shaders/cask_staves.gdshader"))
	_look(cask, "cask_hoops", bands("cask_hoops", HOOPS, Vector2(1, 1.05), .06, .014, 14), mats.iron)
