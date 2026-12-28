extends Node3D
## The fox of the Isle: one skin over a lean body, four legs that walk when it moves.

const COAT := Color("94491f")
const CREAM := Color("cdb995")
const SOCK := Color("1e1917")

var legs: Array[Node3D] = []
var tail: Node3D
var _last := Vector3.INF
var _pace := 0.0
var _stride := 0.0


func _init() -> void:
	name = "fox"
	var fur := StandardMaterial3D.new()
	fur.vertex_color_use_as_albedo = true
	fur.vertex_color_is_srgb = true
	fur.roughness = .92
	fur.cull_mode = BaseMaterial3D.CULL_DISABLED
	var noise := FastNoiseLite.new()
	noise.frequency = .045
	noise.fractal_octaves = 3
	var shades := Gradient.new()
	shades.set_color(0, Color(.5, .47, .45))
	shades.set_color(1, Color.WHITE)
	var hairs := NoiseTexture2D.new()
	hairs.width = 128
	hairs.height = 128
	hairs.seamless = true
	hairs.noise = noise
	hairs.color_ramp = shades
	fur.albedo_texture = hairs
	fur.uv1_triplanar = true
	fur.uv1_scale = Vector3(9, 9, 2.6)
	# Rump to throat, then the head. Each ring: middle, half as wide, half as high.
	_skin(self, "body", fur, [[Vector3(0, .43, -.33), .02, .02], [Vector3(0, .43, -.31), .065, .075], [Vector3(0, .425, -.22), .098, .118],
		[Vector3(0, .43, -.08), .092, .108], [Vector3(0, .42, .08), .100, .125], [Vector3(0, .44, .20), .094, .128],
		[Vector3(0, .51, .29), .076, .100], [Vector3(0, .575, .345), .066, .076], [Vector3(0, .60, .37), .03, .03]], .35)
	_skin(self, "head", fur, [[Vector3(0, .625, .27), .02, .02], [Vector3(0, .632, .295), .078, .066], [Vector3(0, .63, .35), .108, .082],
		[Vector3(0, .615, .405), .096, .070], [Vector3(0, .598, .45), .056, .046], [Vector3(0, .588, .51), .036, .031],
		[Vector3(0, .583, .565), .023, .021], [Vector3(0, .583, .575), .004, .004]], .62)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("0d0b0b")
	dark.roughness = .3
	_ball(self, "nose", Vector3(0, .593, .572), Vector3(.026, .021, .02), dark)
	for side: float in [-1.0, 1.0]:
		_ball(self, "eye", Vector3(side * .071, .646, .418), Vector3(.022, .017, .02), dark)
		_ear(fur, side)
		for front: bool in [true, false]:
			legs.append(_leg(fur, side, front))
	tail = Node3D.new()
	tail.name = "tail"
	add_child(tail)
	tail.position = Vector3(0, .46, -.30)
	var brush: Array = []
	for i in 10:
		var t := i / 9.0
		var wide := .02 + .078 * sin(PI * pow(t, .8)) if i < 9 else .004
		brush.append([Vector3(0, -.10 * sin(t * PI * .8) - .10 * t, -.56 * t), wide, wide])
	_skin(tail, "brush", fur, brush, -2.0, .74)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	if _last == Vector3.INF:
		_last = position
	var speed := (position - _last).length() / delta
	_last = position
	_pace = lerpf(_pace, clampf(speed / 2.6, 0.0, 1.0), minf(1.0, delta * 8.0))
	_stride += delta * 11.0
	for i in legs.size():
		# Opposite corners go together: a trot.
		legs[i].rotation.x = _pace * .62 * sin(_stride + (PI if i == 1 or i == 2 else 0.0))


func _leg(fur: Material, side: float, front: bool) -> Node3D:
	var leg := Node3D.new()
	leg.name = "leg"
	add_child(leg)
	leg.position = Vector3(side * .058, .40, .17 if front else -.22)
	if front:
		_skin(leg, "paw", fur, [[Vector3(0, .05, 0), .01, .01], [Vector3(0, .0, 0), .040, .052], [Vector3(0, -.16, -.012), .024, .028], [Vector3(0, -.33, .0), .018, .021],
			[Vector3(0, -.372, .012), .025, .032], [Vector3(0, -.392, .022), .022, .036], [Vector3(0, -.398, .022), .004, .004]], -2.0, .26, true)
	else:
		_skin(leg, "paw", fur, [[Vector3(0, .07, 0), .01, .01], [Vector3(0, .0, .01), .050, .085], [Vector3(0, -.13, .035), .034, .050], [Vector3(0, -.22, -.05), .020, .026], [Vector3(0, -.345, -.022), .018, .021],
			[Vector3(0, -.375, -.004), .025, .032], [Vector3(0, -.392, .008), .022, .036], [Vector3(0, -.398, .008), .004, .004]], -2.0, .42, true)
	return leg


func _ear(fur: Material, side: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foot := Vector3(side * .066, .685, .325)
	var tip := foot + Vector3(side * .030, .135, -.012)
	var inner := foot + Vector3(-side * .038, .012, .012)
	var outer := foot + Vector3(side * .040, -.022, .0)
	var back := foot + Vector3(0, -.01, -.045)
	var fold := foot + Vector3(0, .0, .002)
	for tri: Array in [[inner, tip, back, SOCK], [back, tip, outer, SOCK], [inner, fold, tip, CREAM], [fold, outer, tip, CREAM]]:
		for i in 3:
			var c: Color = tri[3]
			if c == SOCK and tri[i] != tip:
				c = COAT
			tool.set_color(c.darkened(.25) if c == CREAM else c)
			tool.add_vertex(tri[i])
	tool.generate_normals()
	_put(self, "ear", tool.commit(), fur)


## `belly`: how far down a ring turns to cream (-2 never). `end`: from there along
## the skin the last colour starts, dark for a leg and cream for the brush.
func _skin(parent: Node3D, title: String, fur: Material, rings: Array, belly: float, end := 2.0, sock := false) -> void:
	const SIDES := 14
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var turned := false
	for r in rings.size():
		var before: Vector3 = rings[maxi(r - 1, 0)][0]
		var after: Vector3 = rings[mini(r + 1, rings.size() - 1)][0]
		var along := (after - before).normalized()
		var up := along.cross(Vector3.RIGHT).normalized()
		if up.y < -.01 or (absf(up.y) <= .01 and up.z < 0.0):
			up = -up
		turned = Vector3.RIGHT.cross(up).dot(along) > 0.0
		var far := float(r) / (rings.size() - 1)
		for i in SIDES:
			var a := TAU * i / SIDES
			var tint := COAT
			if sin(a) < belly - .75:
				tint = CREAM
			elif sin(a) > .8 and belly > -1.0:
				tint = COAT.darkened(.22)
			if far >= end:
				tint = SOCK if sock else CREAM
			tool.set_color(tint)
			tool.add_vertex(rings[r][0] + Vector3.RIGHT * cos(a) * rings[r][1] + up * sin(a) * rings[r][2])
	for r in rings.size() - 1:
		for i in SIDES:
			var n := (i + 1) % SIDES
			var a := r * SIDES
			var b := a + SIDES
			# Clockwise seen from outside, whichever way the skin runs.
			for v: int in ([a + i, b + i, b + n, a + i, b + n, a + n] if turned else [a + i, b + n, b + i, a + i, a + n, b + n]):
				tool.add_index(v)
	tool.generate_normals()
	_put(parent, title, tool.commit(), fur)


func _ball(parent: Node3D, title: String, at: Vector3, size: Vector3, mat: Material) -> void:
	var ball := SphereMesh.new()
	ball.radial_segments = 10
	ball.rings = 6
	var node := _put(parent, title, ball, mat)
	node.position = at
	node.scale = size


func _put(parent: Node3D, title: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	return node
