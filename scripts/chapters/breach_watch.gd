extends RefCounted
## The Wardens' signal towers and the last lit windows beyond the fighting.
## Dressing only. Keep the firing lanes, broken rails and both return paths clear.
const L = preload("res://scripts/level_builder.gd")


static func build(game, root: Node3D, m: Dictionary) -> void:
	var lit: Material = game._material(Color("ffac55"), true)
	var cloth: Material = game._material(Color("8b1833"))
	var crest: Material = game._material(Color("da953b"), true)
	var hall := Node3D.new()
	hall.name = "watch_gallery"
	root.add_child(hall)
	# Lanterns on the wall walk need standards where there is no wall bracket.
	for torch in game.torches:
		var pos: Vector3 = torch.position - Vector3.UP * .92
		L.cylinder(hall, "standard", Vector3(pos.x, pos.y * .5, pos.z), .095, pos.y, m.iron)
		L.cone(hall, "shoe", Vector3(pos.x, .28, pos.z), .31, .14, .55, m.brass, 8)
		L.cylinder(hall, "collar", pos - Vector3.UP * .38, .18, .09, m.brass)

	for side in [-1, 1]:
		var x: float = 7.2 * side
		# Twin watch banners. A vertical sword through a ring repeats the seal.
		L.box(hall, "staff", Vector3(x, 7.46, 19.44), Vector3(3.7, .14, .16), m.brass, false)
		L.box(hall, "pennant", Vector3(x, 4.78, 19.32), Vector3(2.72, 5.36, .06), cloth, false)
		for i in [-1, 1]:
			L.box(hall, "hem", Vector3(x + i * 1.24, 4.8, 19.37), Vector3(.06, 5.27, .04), m.brass, false)
		_ring(hall, Vector3(x, 5.3, 19.39), .73, .085, crest)
		L.box(hall, "blade", Vector3(x, 4.92, 19.4), Vector3(.12, 3.04, .05), crest, false)
		L.box(hall, "guard", Vector3(x, 4.18, 19.42), Vector3(.96, .12, .04), crest, false)
		game._light(Vector3(x, 4.25, 21.1), Color("ffb177"), 1.65, 6.0)
		for z in [20.3, 25.4, 32.6, 40.2, 48.5]:
			L.box(hall, "wall_rib", Vector3(13.94 * side, 4.9, z), Vector3(.48, 5.09, .74), m.stone, false)
			L.box(hall, "capital", Vector3(13.74 * side, 7.72, z), Vector3(.88, .55, 1.1), m.brass, false)
		for z in [20.3, 25.4]:
			L.box(hall, "knee_brace", Vector3(11.46 * side, 6.6, z), Vector3(5.55, .48, .47), m.iron, false).rotation.z = -.49 * side
		# Corbelled towers rise from beyond the wall, never from the path.
		_tower(hall, Vector3(11.6 * side, 8.75, 21), 2.55, 6.5, m, lit)
		for i in 5:
			_tower(hall, Vector3(side * (16.5 + (i % 2) * 10), -23, -30 - 12*i), 3.1 + i*.26, 28 + (i*7 + side*3)%13, m, lit)
	for z in [20.3, 25.4]:
		L.box(hall, "tie_beam", Vector3(0, 7.75, z), Vector3(27.2, .44, .58), m.iron, false)
		for x in [-9, -4, 0, 4, 9]:
			L.box(hall, "strap", Vector3(x, 7.74, z), Vector3(.32, .51, .63), m.brass, false)
	for i in range(-8, 9):
		L.box(hall, "merlon", Vector3(i*1.62, 9.27, 25.54), Vector3(.86, 1.14, .81), m.stone, false)

	# Far beacon over the broken road. The watch sigil frames the boss from afar.
	var beacon := Vector3(0, 12, -71)
	_ring(hall, beacon, 6.3, .22, crest)
	_ring(hall, beacon, 5.55, .08, lit)
	for i in 12:
		var a := TAU * i / 12
		L.box(hall, "spoke", beacon + Vector3(sin(a), cos(a), 0)*6.52, Vector3(.24, 2.05, .3), lit, false).rotation.z = -a
	for side in [-1, 1]:
		_tower(hall, Vector3(side*8.5, -24, -71), 2.8, 38.0, m, lit)
		L.hanging_chain(hall, beacon + Vector3(side*8.2, 4, 0), beacon + Vector3(side*5.4, 3.2, 0), .15, m.iron)


static func _ring(parent: Node3D, pos: Vector3, radius: float, width: float, mat: Material):
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - width * .5
	mesh.outer_radius = radius + width * .5
	mesh.ring_segments = 8
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.position = pos
	ring.rotation.x = PI * .5
	ring.material_override = mat
	parent.add_child(ring)


static func _tower(parent: Node3D, pos: Vector3, radius: float, height: float, m: Dictionary, lit: Material):
	var top := pos + Vector3.UP * height
	L.cylinder(parent, "bastion", top - Vector3.UP * height * .5, radius, height, m.dark, false, 8)
	L.cone(parent, "corbel", top, radius, radius*1.18, .8, m.stone, 8)
	L.cone(parent, "spire", top + Vector3.UP * 3.76, radius*1.25, .12, 6.8, m.iron, 8)
	L.cylinder(parent, "finial", top + Vector3.UP * 7.6, .08, 1.14, m.brass)
	for i in 8:
		var a := TAU * (i + .5) / 8
		var p := top + Vector3(sin(a), 0, cos(a)) * radius * .93
		L.box(parent, "arrow_slit", p - Vector3.UP * 1.81, Vector3(.25, 1.5, .14), lit, false).rotation.y = a
