extends RefCounted
## Every torch hangs on something. One that is short of its wall gets an iron
## arm, one in the open gets a post. Run before the level is batched.
const L = preload("res://scripts/level_builder.gd")
const ARM := 1.0
const POST := 7.0
const LEG := 2.6
const ROD := 9.0


static func fit(level: Node3D, mats: Dictionary) -> Dictionary:
	var torches := level.get_children().filter(func(n): return n.get_meta(&"torch", "") == "bracket")
	var count := {"held": 0, "arm": 0, "post": 0, "loose": []}
	if torches.is_empty():
		return count
	var solids := _boxes(level)
	for torch: Node3D in torches:
		var at := torch.global_position
		var near := solids.filter(func(b): return b.mid.distance_to(at) < b.reach + POST)
		if _inside(near, at, .2):
			count.held += 1
			continue
		var best := Vector3.ZERO
		var gap := ARM
		for i in 16:
			var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0)
			var far := _reach(near, at, way, gap)
			if far < gap - .01:
				gap = far
				best = way
		if best != Vector3.ZERO:
			_arm(level, at, best, gap, mats)
			count.arm += 1
			continue
		var foot := at + Vector3.DOWN * .4
		var drop := _reach(near, foot, Vector3.DOWN, POST)
		if drop < POST:
			_post(level, foot, drop, mats)
			count.post += 1
		else:
			count.loose.append(at)
	return count


## Speaking tubes too: two stays to a wall within reach, otherwise a stand.
static func fit_tubes(level: Node3D, mats: Dictionary) -> Dictionary:
	var count := {"held": 0, "stay": 0, "stand": 0, "loose": []}
	var solids: Array = []
	for tube: Node3D in level.get_tree().get_nodes_in_group("speaking_tubes"):
		if not level.is_ancestor_of(tube):
			continue
		if solids.is_empty():
			solids = _boxes(level)
		var at := tube.global_transform * Vector3(0, .35, -.02)
		var back := -tube.global_basis.z.normalized()
		var near := solids.filter(func(b): return not tube.is_ancestor_of(b.of) and b.mid.distance_to(at) < b.reach + POST)
		var gap := maxf(_reach(near, at, back, ARM), _reach(near, at + Vector3.UP * .4, back, ARM))
		if gap < .12:
			count.held += 1
		elif gap < ARM:
			for y: float in [-.02, .68]:
				var stay := L.cylinder(tube, "tube_stay", Vector3(0, y, -gap * .5), .045, gap + .06, mats.iron, false, 6)
				stay.rotation.x = PI * .5
				L.box(tube, "stay_plate", Vector3(0, y, -gap + .01), Vector3(.2, .2, .04), mats.iron, false)
			count.stay += 1
		else:
			var drop := _reach(near, at, Vector3.DOWN, POST)
			if drop >= POST:
				count.loose.append(at)
				continue
			L.cylinder(tube, "tube_post", Vector3(0, .85 - (drop + .5) * .5, -.05), .06, drop + .5, mats.iron, false, 8)
			L.cylinder(tube, "tube_foot", Vector3(0, .4 - drop, -.05), .28, .1, mats.iron, false, 10)
			count.stand += 1
	return count


## Sign plates in the group "hung_plates" that touch nothing: stays to the wall
## behind, posts when the floor is near, rods when there is a beam above.
static func fit_plates(level: Node3D, mats: Dictionary) -> Dictionary:
	var count := {"held": 0, "stay": 0, "post": 0, "rod": 0, "loose": []}
	var solids: Array = []
	for plate: Node3D in level.get_tree().get_nodes_in_group(&"hung_plates"):
		if not level.is_ancestor_of(plate) or not plate.is_visible_in_tree():
			continue
		if solids.is_empty():
			solids = _boxes(level)
		var size: Vector3 = (plate.get_child(0) as MeshInstance3D).mesh.get_aabb().size
		var middle := plate.global_position
		var near := solids.filter(func(b): return not plate.is_ancestor_of(b.of) and b.mid.distance_to(middle) < b.reach + ROD)
		var ends: Array[Vector3] = []
		for x: float in [-.5, .5]:
			ends.append(plate.global_transform * Vector3(x * (size.x - .5), 0, 0))
		if _touches(near, plate, size):
			count.held += 1
			continue
		var back := -plate.global_basis.z.normalized()
		var behind := [_reach(near, ends[0], back, ARM), _reach(near, ends[1], back, ARM)]
		var below := [_reach(near, ends[0], Vector3.DOWN, ROD), _reach(near, ends[1], Vector3.DOWN, ROD)]
		var above := [_reach(near, ends[0], Vector3.UP, ROD), _reach(near, ends[1], Vector3.UP, ROD)]
		var way := Vector3.ZERO
		var far: Array = []
		var kind := ""
		if maxf(behind[0], behind[1]) < ARM:
			way = back; far = behind; kind = "stay"
		elif maxf(below[0], below[1]) < LEG:
			way = Vector3.DOWN; far = below; kind = "post"
		elif maxf(above[0], above[1]) < ROD:
			way = Vector3.UP; far = above; kind = "rod"
		elif maxf(below[0], below[1]) < ROD:
			way = Vector3.DOWN; far = below; kind = "post"
		else:
			count.loose.append(middle)
			continue
		for i in 2:
			var bar := L.cylinder(level, "plate_" + kind, ends[i] + way * far[i] * .5 + back * .02, .035, far[i] + .04, mats.iron, false, 6)
			bar.global_basis = Basis(Quaternion(Vector3.UP, way)) if way != Vector3.DOWN else Basis()
			bar.set_meta(&"plate", kind)
		count[kind] += 1
	return count


static func _touches(boxes: Array, plate: Node3D, size: Vector3) -> bool:
	for x: float in [-.5, -.25, 0.0, .25, .5]:
		for y: float in [-.5, 0.0, .5]:
			var at := plate.global_transform * Vector3(size.x * x, size.y * y, 0)
			for b in boxes:
				var scale: Vector3 = b.back.basis.get_scale()
				if (b.box as AABB).grow(.09 * scale.x).has_point(b.back * at):
					return true
	return false


static func _arm(level: Node3D, at: Vector3, way: Vector3, gap: float, mats: Dictionary) -> void:
	var arm := L.cylinder(level, "torch_arm", at + way * gap * .5 + Vector3.UP * .12, .04, gap + .04, mats.iron, false, 6)
	arm.global_basis = Basis(Quaternion(Vector3.UP, way))
	var low := at + Vector3.DOWN * .3
	var high := at + way * gap + Vector3.UP * .08
	var strut := L.cylinder(level, "torch_strut", (low + high) * .5, .025, low.distance_to(high), mats.iron, false, 6)
	strut.global_basis = Basis(Quaternion(Vector3.UP, (high - low).normalized()))
	arm.set_meta(&"torch", "arm")
	var plate := L.box(level, "torch_plate", at + way * (gap - .02) + Vector3.UP * .1, Vector3(.2, .42, .06), mats.iron, false)
	plate.global_basis = Basis.looking_at(way)


static func _post(level: Node3D, top: Vector3, drop: float, mats: Dictionary) -> void:
	L.cylinder(level, "torch_post", top + Vector3.DOWN * drop * .5, .06, drop + .1, mats.iron, false, 8).set_meta(&"torch", "post")
	L.cylinder(level, "torch_foot", top + Vector3.DOWN * (drop - .05), .26, .1, mats.iron, false, 10)
	L.cylinder(level, "torch_collar", top + Vector3.DOWN * drop * .45, .1, .08, mats.brass, false, 10)


## Walls as they stop a body, and every plain shape that is drawn.
static func _boxes(level: Node3D) -> Array:
	var out := []
	for n: CollisionShape3D in level.find_children("*", "CollisionShape3D", true, false):
		var size := Vector3.ZERO
		if n.shape is BoxShape3D:
			size = n.shape.size
		elif n.shape is CylinderShape3D:
			size = Vector3(n.shape.radius * 2.0, n.shape.height, n.shape.radius * 2.0)
		if size != Vector3.ZERO and n.get_parent() is StaticBody3D and not n.get_parent().has_meta(&"torch"):
			_add(out, n, AABB(-size * .5, size))
	for n: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if (n.mesh is BoxMesh or n.mesh is CylinderMesh) and n.is_visible_in_tree() \
				and not n.get_parent() is StaticBody3D and not n.get_parent().has_meta(&"torch") and not _light(n):
			_add(out, n, n.mesh.get_aabb())
	return out


## A shaft of light holds nothing up, and neither does the mist round a city.
static func _light(n: MeshInstance3D) -> bool:
	var size := n.mesh.get_aabb().size
	if minf(size.x, minf(size.y, size.z)) > 30.0:
		return true
	var mat := n.material_override if n.material_override else n.mesh.surface_get_material(0)
	if mat is BaseMaterial3D:
		return mat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
	return mat is ShaderMaterial and mat.shader and "blend_add" in mat.shader.code


static func _add(out: Array, n: Node3D, box: AABB) -> void:
	out.append({"of": n, "back": n.global_transform.affine_inverse(), "box": box, "mid": n.global_transform * box.get_center(),
		"reach": (box.size * n.global_basis.get_scale()).length() * .5})


static func _inside(boxes: Array, at: Vector3, slack: float) -> bool:
	for y: float in [0.0, -.36]:
		for b in boxes:
			var scale: Vector3 = b.back.basis.get_scale()
			var box: AABB = b.box
			box.position -= Vector3.ONE * slack * scale
			box.size += Vector3.ONE * slack * scale * 2.0
			if box.has_point(b.back * (at + Vector3.UP * y)):
				return true
	return false


static func _reach(boxes: Array, at: Vector3, way: Vector3, most: float) -> float:
	var best := most
	for b in boxes:
		var hit: Variant = b.box.intersects_segment(b.back * at, b.back * (at + way * most))
		if hit != null:
			best = minf(best, (b.back.affine_inverse() * hit).distance_to(at))
	return best
