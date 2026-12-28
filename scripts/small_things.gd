extends RefCounted
## Small things people left behind. None of them is solid.

const Foliage = preload("res://scripts/foliage.gd")
## Heel to toe: how far along, half the width, height at the crown of the foot.
const LAST := [[.50, .20, .62], [.46, .34, .90], [.34, .42, 1.0], [.16, .41, .96], [.0, .42, .78], [-.18, .48, .60], [-.34, .46, .50], [-.44, .34, .40], [-.50, .12, .24]]


## A shoe standing on `at`, its toe towards -Z. `shaft` above 0 makes it a boot.
static func shoe(parent: Node3D, title: String, at: Vector3, size: Vector3, tint: Color, shaft := 0.0) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var sides := 14
	for s: Array in LAST:
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * i / sides
			var up := .5 + .5 * sin(a)
			ring.append(Vector3(signf(cos(a)) * pow(absf(cos(a)), .6) * s[1] * size.x, pow(up, .75) * s[2] * size.y, s[0] * size.z))
		rings.append(ring)
	var sole := tint.darkened(.55)
	for r in rings.size() - 1:
		for i in sides:
			var n := (i + 1) % sides
			for v: Vector3 in [rings[r][i], rings[r + 1][i], rings[r + 1][n], rings[r][i], rings[r + 1][n], rings[r][n]]:
				tool.set_color(sole if v.y < size.y * .16 else tint)
				tool.add_vertex(v)
	var mouth := Vector3(0, size.y * 1.01, size.z * .25)
	var wide := Vector2(size.x * .33, size.z * .19)
	if shaft > 0.0:
		mouth.y = size.y * .7 + shaft
		wide = Vector2(size.x * .44, size.z * .24)
		var low := PackedVector3Array(); var top := PackedVector3Array()
		for i in sides:
			var round := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
			low.append(Vector3(round.x * size.x * .40, size.y * .62, size.z * .25 + round.z * size.z * .22))
			top.append(mouth + Vector3(round.x * wide.x, .012 * sin(TAU * i / sides + 1.0), round.z * wide.y))
		for i in sides:
			var n := (i + 1) % sides
			for v: Vector3 in [low[i], low[n], top[n], low[i], top[n], top[i]]:
				tool.set_color(tint)
				tool.add_vertex(v)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		for v: Vector3 in [mouth, mouth + Vector3(cos(a) * wide.x, 0, sin(a) * wide.y), mouth + Vector3(cos(b) * wide.x, 0, sin(b) * wide.y)]:
			tool.set_color(tint.darkened(.85))
			tool.add_vertex(v)
	tool.index()
	tool.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .62
	return _put(parent, title, at, tool.commit(), mat)


## An open hand, fingers up, the palm towards +Z. `tall` is wrist to fingertip.
static func hand(parent: Node3D, title: String, at: Vector3, tall: float, mat: Material) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	Foliage._tube(tool, [Vector3(0, -.46, 0) * tall, Vector3(0, -.44, 0) * tall, Vector3(0, -.30, 0) * tall, Vector3(0, -.14, 0) * tall, Vector3(0, .02, 0) * tall, Vector3(0, .07, 0) * tall],
		[.01 * tall, .085 * tall, .10 * tall, .155 * tall, .15 * tall, .02 * tall], 10)
	for f: Array in [[-.115, .30, -.10], [-.04, .40, -.03], [.035, .37, .04], [.105, .28, .12]]:
		var root := Vector3(f[0], .0, 0) * tall
		var tip := Vector3(f[0] + f[2] * .6, f[1], .05) * tall
		Foliage._tube(tool, [root, root.lerp(tip, .5) + Vector3(0, 0, -.012) * tall, root.lerp(tip, .93), tip], [.046 * tall, .038 * tall, .030 * tall, .004 * tall], 8)
	Foliage._tube(tool, [Vector3(-.09, -.20, .02) * tall, Vector3(-.20, -.08, .05) * tall, Vector3(-.245, .03, .06) * tall, Vector3(-.25, .06, .06) * tall], [.055 * tall, .046 * tall, .032 * tall, .004 * tall], 8)
	return _put(parent, title, at, tool.commit(), mat)


## A sword blade standing on `at`: ridged down the middle, drawn to a point.
## `curve` leans the tip back (one edge only), `nicks` bites pieces out of the edge.
static func blade(parent: Node3D, title: String, at: Vector3, length: float, width: float, mat: Material, curve := 0.0, nicks := 0.0) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(title)
	const STEPS := 44
	var rings: Array[PackedVector3Array] = []
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var half := width * .5 * lerpf(1.0, .72, t)
		if t > .88:
			half *= sqrt(maxf(0.0, (1.0 - t) / .12))
		var bite := width * nicks * pow(rng.randf(), 7.0) if t < .88 else 0.0
		var lean := curve * t * t
		var thick := width * .15 * lerpf(1.0, .6, t) * (1.0 if t < 1.0 else 0.0)
		var ridge := -.18 * width if curve != 0.0 else 0.0
		rings.append(PackedVector3Array([Vector3(half - bite + lean, t * length, 0), Vector3(ridge + lean, t * length, thick),
			Vector3(-half + (bite * .6 if curve == 0.0 else 0.0) + lean, t * length, 0), Vector3(ridge + lean, t * length, -thick)]))
	for r in STEPS:
		for i in 4:
			var n := (i + 1) % 4
			for v: Vector3 in [rings[r][i], rings[r + 1][n], rings[r + 1][i], rings[r][i], rings[r][n], rings[r + 1][n]]:
				tool.set_uv(Vector2(v.x / width + .5, v.y / width))
				tool.add_vertex(v)
	tool.generate_normals()
	tool.generate_tangents()
	return _put(parent, title, at, tool.commit(), mat)


static func ball(parent: Node3D, title: String, at: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var round := SphereMesh.new()
	round.radius = radius
	round.height = radius * 2.0
	round.radial_segments = 12
	round.rings = 7
	return _put(parent, title, at, round, mat)


static func _put(parent: Node3D, title: String, at: Vector3, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = at
	return node
