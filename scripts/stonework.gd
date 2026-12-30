extends RefCounted

## Dresses big bare stone walls once a chapter stands: a plinth, pilasters, a string
## course and a cornice. Pieces that would touch a sign, door, lamp or pipe are left out.
## Nothing here collides, and each wall carries its own trim, so moving a wall moves it all.
const LENGTH := 7.0
const HEIGHT := 3.8
const REACH := .20
# These have their own masonry, or walls that should stay bare.
const DONE := ["ch6_register", "ch18_isle"]
const MOVES := ["door", "gate_leaf", "shutter", "lift", "press", "ram", "hatch", "slab", "floor", "ceiling", "roof"]


static func dress(level: Node3D, chapter: String, mats: Dictionary) -> int:
	if chapter in DONE:
		return 0
	var walls: Array[MeshInstance3D] = []
	var things: Array[AABB] = []
	var owners: Array[Node] = []
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		if not (node is MeshInstance3D or node is Label3D or node is Sprite3D):
			continue
		var mesh := node as MeshInstance3D
		if mesh and not mesh.mesh:
			continue
		var bounds := node.global_transform * (_words(node) if node is Label3D else node.get_aabb())
		if mesh and mesh.mesh is BoxMesh and _is_wall(mesh):
			walls.append(mesh)
		elif mesh and not mesh.mesh is BoxMesh and bounds.size.x > 14 and bounds.size.z > 14:
			continue
		things.append(bounds)
		owners.append(node)
	# Nothing goes up behind a way out.
	for zone: Area3D in level.find_children("*", "Area3D", true, false):
		for col: CollisionShape3D in zone.find_children("*", "CollisionShape3D", true, false):
			var shape := col.shape as BoxShape3D
			if shape and zone.has_meta("aperture"):
				things.append((col.global_transform * AABB(-shape.size * .5, shape.size)).grow(1.4))
				owners.append(zone)
	var trims := {
		"stone": _tint(mats.stone, .74), "clay": _tint(mats.stone, .82), "dark": _tint(mats.stone, .60), "basalt": _tint(mats.stone, .58),
	}
	var block := BoxMesh.new()
	var count := 0
	for wall in walls:
		var near: Array[AABB] = []
		var area := (wall.global_transform * wall.get_aabb()).grow(.5)
		for i in things.size():
			if owners[i] != wall and things[i].intersects(area):
				near.append(things[i])
		var pieces := _pieces(wall, near)
		if pieces.is_empty():
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = block
		batch.instance_count = pieces.size()
		for i in pieces.size():
			batch.set_instance_transform(i, pieces[i])
		var trim := MultiMeshInstance3D.new()
		trim.name = "stonework"
		trim.multimesh = batch
		trim.set_meta(&"pieces", pieces)
		trim.material_override = trims[wall.material_override.get_meta(&"surface_kind")]
		wall.add_child(trim)
		count += pieces.size()
	return count


## A new sign does not know its own size until it has been drawn once.
static func _words(label: Label3D) -> AABB:
	var font := label.font if label.font else ThemeDB.fallback_font
	var room := font.get_multiline_string_size(label.text, label.horizontal_alignment, -1, label.font_size) * label.pixel_size
	if label.horizontal_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		room.x *= 2.0
	return AABB(Vector3(-room.x, -room.y, 0) * .5, Vector3(room.x, room.y, 0))


static func _tint(source: StandardMaterial3D, shade: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = source.duplicate()
	mat.albedo_color = Color(source.albedo_color.r * shade, source.albedo_color.g * shade, source.albedo_color.b * shade)
	return mat


static func _is_wall(mesh: MeshInstance3D) -> bool:
	var mat := mesh.material_override as StandardMaterial3D
	if not mat or not mat.has_meta(&"surface_kind") or mat.transparency or mat.emission_enabled:
		return false
	if mat.get_meta(&"surface_kind") not in ["stone", "dark", "clay", "basalt"]:
		return false
	var size: Vector3 = (mesh.mesh as BoxMesh).size
	if size.y < HEIGHT or maxf(size.x, size.z) < LENGTH or minf(size.x, size.z) > 3.0:
		return false
	var body := mesh.get_parent() as StaticBody3D
	if not body or body is AnimatableBody3D or not mesh.is_visible_in_tree():
		return false
	if not mesh.global_basis.is_equal_approx(mesh.global_basis.orthonormalized()) or absf(mesh.global_basis.y.y) < .999:
		return false
	var label := str(body.name).to_lower()
	for word: String in MOVES:
		if word in label:
			return false
	return true


static func _pieces(wall: MeshInstance3D, near: Array[AABB]) -> Array[Transform3D]:
	var size: Vector3 = (wall.mesh as BoxMesh).size
	var along := Vector3.RIGHT if size.x > size.z else Vector3.BACK
	var out := Vector3.BACK if size.x > size.z else Vector3.RIGHT
	var length := maxf(size.x, size.z)
	var half := minf(size.x, size.z) * .5
	var tall := size.y
	var bays := maxi(1, roundi(length / 5.2))
	var bay := length / bays
	var result: Array[Transform3D] = []
	for face: float in [-1.0, 1.0]:
		var add := func(at: float, up: float, wide: float, high: float, deep: float) -> void:
			# Stop just short of the wall's own top and ends: level faces flicker.
			var from := maxf(at - wide * .5, -length * .5 + .012) if at - wide * .5 > -length * .5 - .01 else at - wide * .5
			var to := minf(at + wide * .5, length * .5 - .012) if at + wide * .5 < length * .5 + .01 else at + wide * .5
			var top := minf(up + high * .5, tall - .012)
			high = top - (up - high * .5)
			up = top - high * .5
			at = (from + to) * .5
			wide = to - from
			var middle := along * at + Vector3.UP * (up - tall * .5) + out * face * (half + deep * .5 - .02)
			var box := (along * wide + Vector3.UP * high + out * (deep + .04)).abs()
			# Leave room in front, and ignore the ground the wall stands on.
			var room := AABB(middle - box * .5, box)
			room = room.expand(middle + out * face * (deep * .5 + REACH))
			room.position.y += .08
			room.size.y -= .16
			var taken := wall.global_transform * room.grow(-.01)
			for other in near:
				if other.intersects(taken):
					return
			result.append(Transform3D(Basis.from_scale(box), middle))
		for i in bays + 1:
			var at := clampf(-length * .5 + i * bay, -length * .5 + .4, length * .5 - .4)
			add.call(at, tall * .5, .72, tall, .17)
			add.call(at, .55, .98, 1.1, .23)
		for i in bays:
			# Short lengths, so a doorway only interrupts the piece beside it.
			for part in 2:
				var at := -length * .5 + (i + .25 + part * .5) * bay
				add.call(at, .36, bay * .5, .72, .11)
				if tall > 5.5:
					add.call(at, tall * .62, bay * .5, .20, .12)
				add.call(at, tall - .20, bay * .5, .40, .20)
	return result
