extends RefCounted

## Collects small dressing (straps, rivets, pipes, luggage) and draws it as one mesh per
## material. Nothing here collides. Colours tint the material's own colour.
var _surfaces := {}


func box(kind: String, middle: Vector3, size: Vector3, turn := Basis.IDENTITY, tint := Color.WHITE) -> void:
	var out := _surface(kind)
	for axis in 3:
		for face: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = face
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := normal.cross(u)
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				_point(out, middle + turn * ((normal + u * c.x + v * c.y) * size * .5), turn * normal, tint)


func rod(kind: String, from: Vector3, to: Vector3, radius: float, sides := 6, tint := Color.WHITE, end_radius := -1.0) -> void:
	var out := _surface(kind)
	var along := from.direction_to(to)
	var across := along.cross(Vector3.UP if absf(along.y) < .9 else Vector3.RIGHT).normalized()
	var other := along.cross(across)
	var tip := radius if end_radius < 0.0 else end_radius
	for i in sides:
		var a := across * cos(TAU * i / sides) + other * sin(TAU * i / sides)
		var b := across * cos(TAU * (i + 1) / sides) + other * sin(TAU * (i + 1) / sides)
		for corner: Array in [[from + a * radius, a], [to + b * tip, b], [from + b * radius, b], [from + a * radius, a], [to + a * tip, a], [to + b * tip, b]]:
			_point(out, corner[0], corner[1], tint)
		for corner: Vector3 in [to, to + b * tip, to + a * tip]:
			_point(out, corner, along, tint)
		for corner: Vector3 in [from, from + a * radius, from + b * radius]:
			_point(out, corner, -along, tint)


## A bent pipe through several points, with a collar at each bend.
func pipe(kind: String, points: Array, radius: float, sides := 8, tint := Color.WHITE) -> void:
	for i in points.size() - 1:
		rod(kind, points[i], points[i + 1], radius, sides, tint)
		if i:
			var along: Vector3 = points[i].direction_to(points[i + 1])
			rod(kind, points[i] - along * radius * 1.2, points[i] + along * radius * 1.2, radius * 1.3, sides, tint)


func rivet(kind: String, at: Vector3, out: Vector3, radius := .035) -> void:
	rod(kind, at, at + out * radius * .8, radius, 5, Color.WHITE, radius * .45)


## A hoop of flat bar around an upright drum.
func hoop(kind: String, middle: Vector3, radius: float, tall: float, deep: float, sides := 24, rivets := 0) -> void:
	for i in sides:
		var turn := Basis(Vector3.UP, TAU * i / sides)
		box(kind, middle + turn * Vector3(radius, 0, 0), Vector3(deep, tall, TAU * radius / sides * 1.03), turn)
	for i in rivets:
		var way := Basis(Vector3.UP, TAU * (i + .5) / rivets) * Vector3.RIGHT
		rivet(kind, middle + way * (radius + deep * .5), way)


## A gothic pinnacle: square shaft, a small gable on each face, a crocketed spirelet and a finial.
func pinnacle(kind: String, foot: Vector3, wide: float, tall: float, turn := Basis.IDENTITY) -> void:
	var shaft := tall * .42
	box(kind, foot + Vector3.UP * shaft * .5, Vector3(wide * .82, shaft, wide * .82), turn)
	box(kind, foot + Vector3.UP * wide * .12, Vector3(wide * 1.12, wide * .24, wide * 1.12), turn)
	box(kind, foot + Vector3.UP * shaft, Vector3(wide * 1.08, wide * .14, wide * 1.08), turn)
	for i in 4:
		var side := turn * Basis(Vector3.UP, PI * .5 * i)
		for lean: float in [-1.0, 1.0]:
			box(kind, foot + Vector3.UP * (shaft + wide * .28) + side * Vector3(lean * wide * .24, 0, wide * .46), Vector3(wide * .64, wide * .13, wide * .16), side * Basis(Vector3.BACK, lean * -.82))
			box(kind, foot + Vector3.UP * shaft * .52 + side * Vector3(lean * wide * .3, 0, wide * .41), Vector3(wide * .12, shaft * .7, wide * .1), side)
	var base := foot + Vector3.UP * shaft
	var top := foot + Vector3.UP * tall
	rod(kind, base, top, wide * .52, 4, Color.WHITE, wide * .05)
	for step in 4:
		var up := (step + 1.2) / 5.4
		for i in 4:
			# The four edges of the spirelet carry the leaves.
			var way := Vector3(1, 0, 0).rotated(Vector3.UP, PI * .5 * i)
			var at := base.lerp(top, up) + way * wide * lerpf(.52, .05, up)
			rod(kind, at, at + way * wide * .15 + Vector3.UP * wide * .16, wide * .075, 5, Color.WHITE, wide * .03)
	rod(kind, top - Vector3.UP * wide * .1, top + Vector3.UP * wide * .12, wide * .14, 6, Color.WHITE, wide * .1)
	rod(kind, top + Vector3.UP * wide * .12, top + Vector3.UP * wide * .5, wide * .08, 5, Color.WHITE, .005)


## Bounds of everything already drawn in an area, for dressing that must keep clear of it.
static func things(level: Node3D, area: AABB, skip: Node = null) -> Array[AABB]:
	var found: Array[AABB] = []
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		if node is GPUParticles3D or (skip and skip.is_ancestor_of(node)):
			continue
		var bounds := node.global_transform * node.get_aabb()
		if bounds.intersects(area) and bounds.size.x * bounds.size.z < 200:
			found.append(bounds)
	return found


## True if a box given by two corners in a wall's own axes touches none of them.
static func clear(near: Array[AABB], at: Vector3, turn: Basis, from: Vector3, to: Vector3) -> bool:
	var room := AABB(at + turn * from, Vector3.ZERO).expand(at + turn * to)
	for thing in near:
		if thing.intersects(room):
			return false
	return true


func _surface(kind: String) -> SurfaceTool:
	if not _surfaces.has(kind):
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[kind] = out
	return _surfaces[kind]


func _point(out: SurfaceTool, at: Vector3, normal: Vector3, tint: Color) -> void:
	out.set_normal(normal)
	out.set_color(tint)
	out.set_uv(Vector2(at.x + at.z, at.y))
	out.add_vertex(at)


func build(parent: Node3D, mats: Dictionary, label: String, shadows := false, far := 0.0) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	for kind: String in _surfaces:
		var visual := MeshInstance3D.new()
		visual.name = "%s_%s" % [label, kind]
		visual.mesh = _surfaces[kind].commit()
		visual.material_override = mats[kind]
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.visibility_range_end = far
		parent.add_child(visual)
		made.append(visual)
	_surfaces.clear()
	return made


## Plain paint that takes its colour from each piece.
static func paint(rough := .85) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = rough
	return mat
