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


## A heap of something shovelled: steep sides, a lumpy top. Fills its size.
static func heap(size: Vector3, pick: int) -> ArrayMesh:
	const ACROSS := 9
	var rng := RandomNumberGenerator.new()
	rng.seed = pick
	var grid: Array[Vector3] = []
	for z in ACROSS + 1:
		for x in ACROSS + 1:
			var u := Vector2(x, z) / ACROSS * 2.0 - Vector2.ONE
			var rim := maxf(absf(u.x), absf(u.y))
			var up := (1.0 - pow(rim, 3.0)) * (.62 + rng.randf() * .38)
			var loose := Vector2.ZERO if rim >= 1.0 else Vector2(rng.randf() - .5, rng.randf() - .5) * .14
			grid.append(Vector3((u.x + loose.x) * .5, up - .5, (u.y + loose.y) * .5) * size)
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in ACROSS:
		for x in ACROSS:
			var i := z * (ACROSS + 1) + x
			var turn := (x + z) % 2 == 0
			for tri: Array in [[i, i + 1, i + ACROSS + 2], [i, i + ACROSS + 2, i + ACROSS + 1]] if turn else [[i, i + 1, i + ACROSS + 1], [i + 1, i + ACROSS + 2, i + ACROSS + 1]]:
				var side: Vector3 = (grid[tri[2]] - grid[tri[0]]).cross(grid[tri[1]] - grid[tri[0]])
				for k: int in tri:
					out.set_normal(side.normalized() if side.y > 0.0 else -side.normalized())
					out.set_uv(Vector2(grid[k].x, grid[k].z) * .8)
					out.add_vertex(grid[k])
	return out.commit()


## Canes that spring from one root, arch over and carry thorns. One mesh, about
## a metre across and as high as `tall`.
static func bramble(tall: float, pick: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = pick
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cane in 11:
		var way := Basis(Vector3.UP, TAU * cane / 11.0 + rng.randf_range(-.3, .3)) * Vector3.RIGHT
		var far := rng.randf_range(.35, .75)
		var high := tall * rng.randf_range(.55, 1.1)
		var from := way * .05
		for step in 7:
			var t := (step + 1) / 7.0
			var to := way * (.05 + far * t) + Vector3.UP * high * sin(t * 2.5) + Vector3(rng.randf() - .5, 0, rng.randf() - .5) * .09
			Bells._shard(out, from, from.lerp(to, 1.12), lerpf(.026, .009, t))
			if step > 0:
				var thorn := (Vector3(rng.randf() - .5, rng.randf() - .2, rng.randf() - .5)).normalized() * .11
				Bells._shard(out, to, to + thorn, .011)
			from = to
	return out.commit()


## A sign cut right through its plate, for the light behind it: moon, crown, seal.
static func cut_sign(kind: String) -> ImageTexture:
	var key := "sign " + kind
	if _made.has(key):
		return _made[key]
	const SIDE := 128
	var img := Image.create(SIDE, SIDE, true, Image.FORMAT_RGBA8)
	for y in SIDE:
		for x in SIDE:
			var p := Vector2(x + .5, y + .5) / SIDE * 2.0 - Vector2.ONE
			var far := p.length()
			# Below zero is inside the cut.
			var edge := absf(far - .88) - .035
			match kind:
				"moon":
					edge = minf(edge, maxf(far - .62, .56 - p.distance_to(Vector2(.3, -.08))))
				"crown":
					var up := .22 - .58 * absf(fposmod(p.x * 1.5 + .5, 1.0) - .5) * 2.0 * (1.0 if absf(p.x) < .62 else 0.0)
					edge = minf(edge, maxf(maxf(absf(p.x) - .56, p.y - .22), -p.y - .42 + (.22 - up)))
					edge = minf(edge, maxf(absf(p.x) - .56, absf(p.y - .36) - .045))
				"seal":
					var turned_p := p.rotated(PI * .25)
					for q: Vector2 in [p, turned_p]:
						edge = minf(edge, absf(maxf(absf(q.x), absf(q.y)) - .5) - .035)
					edge = minf(edge, far - .16)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(.5 - edge * SIDE * .5, 0.0, 1.0)))
	img.generate_mipmaps()
	_made[key] = ImageTexture.create_from_image(img)
	return _made[key]


## Puts such a sign on a face, lit in the material's own colour.
static func sign_plate(parent: Node3D, kind: String, wide: float, mat: StandardMaterial3D, at: Transform3D) -> MeshInstance3D:
	mat.albedo_texture = cut_sign(kind)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = .5
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * wide
	var look := _look(parent, "cut_sign", quad, mat)
	look.transform = at
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return look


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


static func gem(tint: Color, strength: float, grain: float) -> ShaderMaterial:
	var key := "gem %s %.1f %.1f" % [tint.to_html(), strength, grain]
	if not _made.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/ward_crystal.gdshader")
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("strength", strength)
		mat.set_shader_parameter("grain", grain)
		_made[key] = mat
	return _made[key]


## A splinter of somebody's voice, standing in the air with its chips round it.
static func dress_echo(holder: Node3D, tint: Color) -> void:
	if not _made.has("echo"):
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		Bells._shard(out, Vector3(-.04, -.28, 0), Vector3(.06, .62, .02), .165)
		Bells._shard(out, Vector3(.0, .26, 0), Vector3(-.09, -.56, -.01), .165)
		for i in 5:
			var way := Basis(Vector3.UP, TAU * i / 5.0 + .4) * Vector3.RIGHT
			var up: float = [-.30, .22, -.05, .40, -.42][i]
			var far: float = [.30, .33, .40, .27, .24][i]
			var foot := way * far + Vector3.UP * up
			Bells._shard(out, foot, foot + Vector3(way.z * .04, .17, -way.x * .04), .034)
		_made.echo = out.commit()
	var look := _look(holder, "echo_crystal", _made.echo, gem(tint, 1.5, 1.6), Vector3(0, 1.15, 0))
	look.rotation.z = .12


## A stone from the old kings, held in two crossed rings of brass.
static func dress_relic(holder: Node3D, tint: Color, mats: Dictionary) -> void:
	if not _made.has("relic"):
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		Bells._shard(out, Vector3(0, -.17, 0), Vector3(0, .30, 0), .22)
		Bells._shard(out, Vector3(0, .17, 0), Vector3(0, -.30, 0), .22)
		_made.relic = out.commit()
		var ring := TorusMesh.new()
		ring.inner_radius = .315
		ring.outer_radius = .35
		ring.rings = 28
		ring.ring_segments = 6
		_made.relic_ring = ring
	_look(holder, "relic_stone", _made.relic, gem(tint, 1.8, 2.2))
	for i in 3:
		var ring := _look(holder, "relic_halo", _made.relic_ring, mats.brass)
		ring.rotation = [Vector3(.2, 0, .12), Vector3(PI * .5, .5, 0), Vector3(PI * .5, .5 + PI * .5, 0)][i]
