extends RefCounted

## Leafy crowns made of a few dozen cards. Every crown shares one mesh.
const SHADER := preload("res://shaders/foliage.gdshader")
const Canopy = preload("res://scripts/chapters/orchard_canopy.gd")

static var _sprig: ImageTexture
static var _crowns: Dictionary[Vector2, ArrayMesh] = {}
static var _clumps: Dictionary[Vector3i, ArrayMesh] = {}
static var _snags: Dictionary[int, ArrayMesh] = {}


static func sprig() -> ImageTexture:
	if not _sprig:
		_sprig = Canopy._make_leaf_sprig_texture()
	return _sprig


static func material(leaf: Color, shade: Color, sway := 0.05, glow := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("sprig", sprig())
	mat.set_shader_parameter("leaf", leaf)
	mat.set_shader_parameter("shade", shade)
	mat.set_shader_parameter("sway", sway)
	mat.set_shader_parameter("glow", glow)
	return mat


## A crown of radius one. Scale the node to the size of the tree.
static func crown(cards := 64, card := 1.0) -> ArrayMesh:
	var key := Vector2(cards, card)
	if _crowns.has(key):
		return _crowns[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1187 + cards
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in cards:
		var y := 1.0 - 2.0 * (i + 0.5) / cards
		var turn := i * 2.39996
		var outward := Vector3(cos(turn) * sqrt(1.0 - y * y), y, sin(turn) * sqrt(1.0 - y * y))
		# An inner third keeps the sky from showing through the middle.
		var depth := rng.randf_range(0.62, 0.88) if i % 3 else rng.randf_range(0.25, 0.5)
		var middle := outward * depth
		var facing := (outward + Vector3(rng.randf_range(-.7, .7), rng.randf_range(-.4, .7), rng.randf_range(-.7, .7))).normalized()
		var across := facing.cross(Vector3.UP if absf(facing.y) < .9 else Vector3.RIGHT).normalized().rotated(facing, rng.randf() * TAU)
		var along := facing.cross(across)
		var half := rng.randf_range(0.30, 0.44) * card
		var tone := rng.randf()
		var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
		for c: Vector2 in corners:
			var v := middle + (across * c.x + along * c.y) * half
			surface.set_uv(c * 0.5 + Vector2(0.5, 0.5))
			surface.set_normal((outward * 1.2 + v).normalized())
			surface.set_color(Color(clampf(v.length() * .8 + v.y * .25, 0, 1), tone, 0, clampf(v.length(), 0, 1)))
			surface.add_vertex(v)
	_crowns[key] = surface.commit()
	return _crowns[key]


## One planting, a metre tall: plumed stems over a skirt of leaves.
static func reed_clump(stems := 5, leaves := 8, joints := 3) -> ArrayMesh:
	var key := Vector3i(stems, leaves, joints)
	if _clumps.has(key):
		return _clumps[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1849
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in stems + leaves:
		var stem := i < stems
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		var foot := turn * Vector3(rng.randf_range(.02, .24), 0, 0)
		var tall := rng.randf_range(.78, 1.05) if stem else rng.randf_range(.38, .74)
		var half := .085 if stem else .022
		var lean := rng.randf_range(.05, .16) if stem else rng.randf_range(.18, .42)
		var shade := rng.randf()
		for k in joints:
			var ends: Array[Array] = []
			for t: float in [float(k) / joints, (k + 1.0) / joints]:
				var middle := foot + turn * Vector3(lean * t * t, tall * (t - .22 * lean * t * t), 0)
				# The card is cut close to what the shader paints, so empty air costs nothing.
				var wide := 1.0
				if stem and t < .7 and k < joints - 1:
					wide = .12
				elif not stem:
					wide = clampf(1.12 - pow(t, 2.2), .15, 1.0)
				ends.append([middle - turn.z * half * wide, middle + turn.z * half * wide, 1.0 - t, wide])
			for c: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				surface.set_uv(Vector2(.5 + (c[1] - .5) * ends[c[0]][3], ends[c[0]][2]))
				surface.set_color(Color(1.0 if stem else 0.0, shade, 0))
				surface.set_normal(turn.x)
				surface.add_vertex(ends[c[0]][c[1]])
	_clumps[key] = surface.commit()
	return _clumps[key]


static func reed_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/grass.gdshader")
	return mat


## A bare dead tree, one metre tall, in a few shapes. Scale it to the height you want.
## `light` keeps the shape with a third of the triangles, for many small ones.
static func snag(shape: int, light := false) -> ArrayMesh:
	var key := shape + (100 if light else 0)
	if _snags.has(key):
		return _snags[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 733 + shape * 37
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_limb(surface, rng, Vector3.ZERO, Vector3(rng.randf_range(-.12, .12), 1, rng.randf_range(-.12, .12)).normalized(), .92, .034, 0, light)
	for i in 0 if light else 5:
		var turn := Basis(Vector3.UP, i * TAU / 5.0 + rng.randf_range(-.3, .3))
		_tube(surface, [Vector3(0, .075, 0), turn * Vector3(.035, .03, 0), turn * Vector3(.095, -.02, 0)], [.02, .017, .006], 5)
	surface.generate_tangents()
	_snags[key] = surface.commit()
	return _snags[key]


static func _limb(surface: SurfaceTool, rng: RandomNumberGenerator, from: Vector3, heading: Vector3, length: float, girth: float, order: int, light := false) -> void:
	var points: Array[Vector3] = [from]
	var radii: Array[float] = [girth * (1.35 if order == 0 else 1.0)]
	var joints: int = [7, 5, 3][order]
	for i in joints:
		var bend := .34 if order else .2
		# Branches sag, then turn up at the tip.
		heading = (heading + Vector3(rng.randf_range(-bend, bend), rng.randf_range(-.06, .16) if order else .1, rng.randf_range(-bend, bend))).normalized()
		points.append(points[-1] + heading * length / joints)
		var t := (i + 1.0) / joints
		radii.append(girth * lerpf(1.0, .12, pow(t, .8)))
		if order == 2 or t < (.38 if order == 0 else .3) or i == joints - 1:
			continue
		for k in 2 if order == 0 or rng.randf() < .5 else 1:
			var side := heading.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-.3, .3), rng.randf_range(-1, 1))).normalized()
			var out := (heading * rng.randf_range(.3, .7) + side).normalized()
			_limb(surface, rng, points[-1], out, length * rng.randf_range(.26, .46) * (1.25 - t * .6), radii[-1] * rng.randf_range(.45, .65), order + 1, light)
	if light and order == 2:
		points = [points[0], points[-1]]
		radii = [radii[0], radii[-1]]
	_tube(surface, points, radii, [4, 3, 3][order] if light else [8, 5, 3][order])


static func _tube(surface: SurfaceTool, points: Array, radii: Array, sides: int) -> void:
	var rings: Array[Array] = []
	for i in points.size():
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var across := along.cross(Vector3.RIGHT if absf(along.x) < .8 else Vector3.BACK).normalized()
		var other := along.cross(across)
		var ring := []
		for k in sides + 1:
			var turn := TAU * k / sides
			ring.append(across * cos(turn) + other * sin(turn))
		rings.append(ring)
	for i in points.size() - 1:
		for k in sides:
			for c: Array in [[0, 0], [1, 1], [0, 1], [0, 0], [1, 0], [1, 1]]:
				var normal: Vector3 = rings[i + c[0]][k + c[1]]
				surface.set_normal(normal)
				surface.set_uv(Vector2(float(k + c[1]) / sides, float(i + c[0])))
				surface.add_vertex(points[i + c[0]] + normal * radii[i + c[0]])
