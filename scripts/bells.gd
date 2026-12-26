extends RefCounted

## Cast bells and warding crystals. A bell is turned from one profile: thick lip, bead
## mouldings, a waist that draws in, a round shoulder, canons, and a clapper inside.
# Radius and height as parts of the lip's radius and the whole height.
const OUTSIDE: Array[Vector2] = [
	Vector2(.97, 0), Vector2(1, .02), Vector2(.99, .06), Vector2(.935, .11), Vector2(.94, .125), Vector2(.915, .14),
	Vector2(.86, .18), Vector2(.76, .27), Vector2(.68, .38), Vector2(.625, .50), Vector2(.59, .62), Vector2(.575, .68),
	Vector2(.59, .69), Vector2(.59, .705), Vector2(.565, .715), Vector2(.56, .77), Vector2(.575, .78), Vector2(.575, .795),
	Vector2(.545, .805), Vector2(.52, .85), Vector2(.45, .895), Vector2(.33, .925), Vector2(.16, .935), Vector2(.0, .935),
]
const INSIDE: Array[Vector2] = [
	Vector2(.97, 0), Vector2(.88, .05), Vector2(.80, .15), Vector2(.62, .35), Vector2(.53, .58), Vector2(.47, .78), Vector2(.0, .86),
]
static var _cast := {}


## True for the plain cones that chapters use as bells.
static func is_bell(label: String, bottom: float, top: float) -> bool:
	if not label.contains("bell") or bottom < top * 1.5:
		return false
	for other: String in ["mold", "tooth", "horn", "crown", "skirt", "shoulder", "waist", "lip", "vista", "finial"]:
		if label.contains(other):
			return false
	return true


## A bell centred on its own middle, as a cone of the same radius and height would be.
static func mesh(radius: float, height: float, clapper := true) -> ArrayMesh:
	var key := [snappedf(radius, .001), snappedf(height, .001), clapper]
	if _cast.has(key):
		return _cast[key]
	var sides := clampi(int(radius * 26.0), 16, 48)
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size := Vector2(radius, height)
	_turn(out, OUTSIDE, size, sides, false)
	_turn(out, INSIDE, size, sides, true)
	# Canons: two crossed loops the headstock is strapped to.
	for quarter in 2:
		var turn := Basis(Vector3.UP, PI * .5 * quarter)
		var loop: Array[Vector3] = []
		for i in 7:
			var a := PI * i / 6.0
			loop.append(turn * Vector3(cos(a) * radius * .17, (.435 + sin(a) * .075) * height, 0))
		for i in 6:
			_rod(out, loop[i], loop[i + 1], radius * .05, radius * .05, 6)
	if clapper:
		_rod(out, Vector3(0, .34 * height, 0), Vector3(0, -.42 * height, 0), radius * .035, radius * .05, 6)
		_rod(out, Vector3(0, -.36 * height, 0), Vector3(0, -.43 * height, 0), radius * .07, radius * .15, 10)
		_rod(out, Vector3(0, -.43 * height, 0), Vector3(0, -.51 * height, 0), radius * .15, radius * .06, 10)
	var made := out.commit()
	_cast[key] = made
	return made


## A small bell for a shelf across the room: the same outline in 160 triangles, nothing inside.
static func small(radius: float, height: float) -> ArrayMesh:
	var line: Array[Vector2] = []
	for i: int in [0, 2, 6, 8, 11, 16, 20, 21, 23]:
		line.append(OUTSIDE[i])
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	_turn(out, line, Vector2(radius, height), 10, false)
	return out.commit()


## The outer radius at a height given from 0 at the lip to 1 at the top.
static func radius_at(up: float) -> float:
	for i in OUTSIDE.size() - 1:
		if up <= OUTSIDE[i + 1].y:
			var step := OUTSIDE[i + 1].y - OUTSIDE[i].y
			return lerpf(OUTSIDE[i].x, OUTSIDE[i + 1].x, (up - OUTSIDE[i].y) / step if step > 0.0 else 1.0)
	return 0.0


## A cluster of cut crystal: one tall point and four leaning ones, in the space of a box.
static func crystal(size: Vector3) -> ArrayMesh:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := -size.y * .5
	_shard(out, Vector3(0, low, 0), Vector3(.03, size.y * .62, -.02), size.x * .34)
	for i in 4:
		var way := Basis(Vector3.UP, TAU * i / 4.0 + .5) * Vector3.RIGHT
		var tall: float = size.y * [.62, .44, .54, .36][i]
		_shard(out, Vector3(way.x * size.x * .22, low, way.z * size.z * .22), Vector3(way.x * size.x * .5, low + tall, way.z * size.z * .5), size.x * [.19, .16, .17, .2][i])
	return out.commit()


static func _shard(out: SurfaceTool, foot: Vector3, tip: Vector3, wide: float) -> void:
	var up := foot.direction_to(tip)
	var u := up.cross(Vector3.FORWARD).normalized()
	var v := up.cross(u)
	var waist := foot.lerp(tip, .68)
	for i in 6:
		var a := u * cos(TAU * i / 6.0) + v * sin(TAU * i / 6.0)
		var b := u * cos(TAU * (i + 1) / 6.0) + v * sin(TAU * (i + 1) / 6.0)
		var side := (a + b).normalized()
		var a0 := foot + a * wide * .72
		var b0 := foot + b * wide * .72
		var a1 := waist + a * wide * (1.0 + .12 * (i % 2))
		var b1 := waist + b * wide * (1.0 + .12 * ((i + 1) % 2))
		for tri: Array in [[a0, b0, a1], [b0, b1, a1], [a1, b1, tip]]:
			_flat(out, tri, side)


static func _flat(out: SurfaceTool, tri: Array, away: Vector3) -> void:
	var normal: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
	var order := [0, 2, 1]
	if normal.dot(away) < 0.0:
		normal = -normal
		order = [0, 1, 2]
	for k: int in order:
		out.set_normal(normal)
		out.add_vertex(tri[k])


static func _turn(out: SurfaceTool, line: Array[Vector2], size: Vector2, sides: int, inward: bool) -> void:
	var face := -1.0 if inward else 1.0
	for r in line.size() - 1:
		var low := line[r] * size - Vector2(0, size.y * .5)
		var high := line[r + 1] * size - Vector2(0, size.y * .5)
		var before := _lean(line, r, size)
		var after := _lean(line, r + 1, size)
		for i in sides:
			var a := TAU * i / sides
			var b := TAU * (i + 1) / sides
			var corners := [[low, before, a], [low, before, b], [high, after, a], [high, after, b]]
			for k: int in ([0, 1, 2, 1, 3, 2] if not inward else [0, 2, 1, 1, 2, 3]):
				var c: Array = corners[k]
				var way := Vector3(cos(c[2]), 0, sin(c[2]))
				out.set_normal((way * c[1].x + Vector3.UP * c[1].y) * face)
				out.add_vertex(way * c[0].x + Vector3.UP * c[0].y)


# The outward normal of the turned line at one point, averaged over both neighbours.
static func _lean(line: Array[Vector2], at: int, size: Vector2) -> Vector2:
	var along := (line[mini(at + 1, line.size() - 1)] - line[maxi(at - 1, 0)]) * size
	return Vector2(along.y, -along.x).normalized()


static func _rod(out: SurfaceTool, from: Vector3, to: Vector3, wide: float, end: float, sides: int) -> void:
	var up := from.direction_to(to)
	var u := up.cross(Vector3.UP if absf(up.y) < .9 else Vector3.RIGHT).normalized()
	var v := up.cross(u)
	for i in sides:
		var a := u * cos(TAU * i / sides) + v * sin(TAU * i / sides)
		var b := u * cos(TAU * (i + 1) / sides) + v * sin(TAU * (i + 1) / sides)
		for corner: Array in [[from + a * wide, a], [to + b * end, b], [from + b * wide, b], [from + a * wide, a], [to + a * end, a], [to + b * end, b]]:
			out.set_normal(corner[1])
			out.add_vertex(corner[0])
