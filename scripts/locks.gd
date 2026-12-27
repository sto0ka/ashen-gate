extends RefCounted
## Locks you can see are locks. Both face their own +z; `yaw` turns them.

const L = preload("res://scripts/level_builder.gd")


## The iron case of a door lock, with a brass keyhole plate, rivets and its bolt.
static func rim(parent: Node3D, node_name: String, pos: Vector3, yaw: float, m: Dictionary, size := Vector2(.26, .3)) -> Node3D:
	var lock := _holder(parent, node_name, pos, yaw)
	var iron: Material = m.iron
	L.box(lock, "case", Vector3.ZERO, Vector3(size.x, size.y, .07), iron, false)
	L.box(lock, "case_lip", Vector3(0, 0, -.025), Vector3(size.x + .05, size.y + .05, .025), m.brass, false)
	for x: float in [-1., 1.]:
		for y: float in [-1., 1.]:
			_disc(lock, "rivet", Vector3(x * (size.x * .5 - .035), y * (size.y * .5 - .035), .038), .013, .014, m.brass)
	_disc(lock, "keyplate", Vector3(0, .025, .038), .048, .012, m.brass)
	L.box(lock, "keyplate_tail", Vector3(0, -.045, .038), Vector3(.05, .1, .012), m.brass, false)
	_keyhole(lock, Vector3(0, .02, .046))
	var bolt := L.cylinder(lock, "bolt", Vector3(-size.x * .5 - .05, .02, -.005), .022, .16, m.brass, false, 8)
	bolt.rotation.z = PI * .5
	return lock


## A round hanging padlock. Its shackle rises `.13` above the middle of the body.
static func padlock(parent: Node3D, node_name: String, pos: Vector3, yaw: float, m: Dictionary, radius := .11) -> Node3D:
	var lock := _holder(parent, node_name, pos, yaw)
	_disc(lock, "body", Vector3.ZERO, radius, .07, m.brass, 16)
	_ring(lock, "body_rim", Vector3(0, 0, .034), radius - .018, radius, m.iron)
	_ring(lock, "shackle", Vector3(0, radius * .9, 0), radius * .5, radius * .5 + .024, m.iron)
	_keyhole(lock, Vector3(0, -radius * .42, .037))
	return lock


static func link(parent: Node3D, node_name: String, pos: Vector3, yaw: float, iron: Material) -> void:
	var node := _holder(parent, node_name, pos, yaw)
	node.scale = Vector3(.72, 1.15, 1.)
	_ring(node, "link", Vector3.ZERO, .042, .062, iron)


static func _holder(parent: Node3D, node_name: String, pos: Vector3, yaw: float) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	return node


static func _disc(parent: Node3D, node_name: String, pos: Vector3, radius: float, depth: float, mat: Material, sides := 10) -> void:
	L.cylinder(parent, node_name, pos, radius, depth, mat, false, sides).rotation.x = PI * .5


static func _ring(parent: Node3D, node_name: String, pos: Vector3, inner: float, outer: float, mat: Material) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = 18
	torus.ring_segments = 6
	var ring := MeshInstance3D.new()
	ring.name = node_name
	ring.mesh = torus
	ring.material_override = mat
	ring.position = pos
	ring.rotation.x = PI * .5
	parent.add_child(ring)


static func _keyhole(parent: Node3D, pos: Vector3) -> void:
	var hole := StandardMaterial3D.new()
	hole.albedo_color = Color(.01, .01, .012)
	hole.roughness = 1.0
	_disc(parent, "keyhole", pos, .013, .006, hole)
	L.box(parent, "keyhole_slot", pos + Vector3(0, -.022, 0), Vector3(.012, .036, .006), hole, false)
