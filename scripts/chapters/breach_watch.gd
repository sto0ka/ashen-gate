extends RefCounted
## The Wardens' signal towers and the last lit windows beyond the fighting.
## Dressing only. Keep the firing lanes, broken rails and both return paths clear.
const L = preload("res://scripts/level_builder.gd")


static func build(game, root: Node3D, m: Dictionary) -> void:
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color("e08b3a")
	lit.emission_enabled = true
	lit.emission = Color("ffa64a")
	lit.emission_energy_multiplier = 1.25
	var cloth: Material = game._material(Color("8b1833"))
	var crest := StandardMaterial3D.new()
	crest.albedo_color = Color("e2a944")
	crest.metallic = 0.86
	crest.roughness = 0.30
	var tower_stone := _plain(m.stone)
	var tower_dark := _plain(m.dark)
	var tower_iron := _plain(m.iron)
	var tower_brass := _plain(m.brass)

	var hall := Node3D.new()
	hall.name = "watch_gallery"
	root.add_child(hall)
	# Batch lantern standards on the wall walk into MultiMeshes.
	var std_iron: Array[Transform3D] = []
	var std_shoe: Array[Transform3D] = []
	var std_collar: Array[Transform3D] = []
	for torch in game.torches:
		var pos: Vector3 = torch.position - Vector3.UP * .92
		std_iron.append(Transform3D(Basis.from_scale(Vector3(.19, pos.y, .19)), Vector3(pos.x, pos.y * .5, pos.z)))
		std_shoe.append(Transform3D(Basis.IDENTITY, Vector3(pos.x, .28, pos.z)))
		std_collar.append(Transform3D(Basis.from_scale(Vector3(.36, .09, .36)), pos - Vector3.UP * .38))
	var rod := CylinderMesh.new()
	rod.top_radius = .5
	rod.bottom_radius = .5
	rod.height = 1.0
	rod.radial_segments = 8
	var shoe_mesh := CylinderMesh.new()
	shoe_mesh.bottom_radius = .31
	shoe_mesh.top_radius = .14
	shoe_mesh.height = .55
	shoe_mesh.radial_segments = 8
	_batch(hall, "torch_standards", rod, tower_iron, std_iron)
	_batch(hall, "torch_shoes", shoe_mesh, tower_brass, std_shoe)
	_batch(hall, "torch_collars", rod, tower_brass, std_collar)

	var near_parts := {"stone": [], "iron": [], "brass": [], "lit": []}
	var far_parts := {"stone": [], "iron": [], "brass": [], "lit": []}
	var bodies := {"bastion": [], "corbel": [], "spire": [], "finial": []}

	for side in [-1, 1]:
		var x: float = 7.2 * side
		# Twin watch banners. A forged-gold sword through a ring repeats the seal.
		_no_shadow(L.box(hall, "staff", Vector3(x, 7.46, 19.44), Vector3(3.7, .14, .16), m.brass, false))
		for fin: float in [-1.92, 1.92]:
			near_parts.brass.append(Transform3D(Basis.from_scale(Vector3(.22, .24, .24)), Vector3(x + fin, 7.46, 19.44)))
			near_parts.iron.append(Transform3D(Basis.from_scale(Vector3(.14, .26, .42)), Vector3(x + fin * 0.72, 7.46, 19.22)))
		_no_shadow(L.box(hall, "pennant", Vector3(x, 4.78, 19.32), Vector3(2.72, 5.36, .06), cloth, false))
		near_parts.iron.append(Transform3D(Basis.from_scale(Vector3(2.84, .14, .10)), Vector3(x, 2.08, 19.36)))
		for i in [-1, 1]:
			near_parts.brass.append(Transform3D(Basis.from_scale(Vector3(.06, 5.27, .04)), Vector3(x + i * 1.24, 4.8, 19.37)))
		_ring(hall, Vector3(x, 5.3, 19.39), .73, .085, crest)
		near_parts.brass.append(Transform3D(Basis.from_scale(Vector3(.12, 3.04, .05)), Vector3(x, 4.92, 19.4)))
		near_parts.brass.append(Transform3D(Basis.from_scale(Vector3(.96, .12, .04)), Vector3(x, 4.18, 19.42)))
		game._light(Vector3(x, 4.25, 21.1), Color("ffb177"), 1.85, 6.5)
		for z in [20.3, 25.4]:
			var kb := L.box(hall, "knee_brace", Vector3(11.46 * side, 6.6, z), Vector3(5.55, .48, .47), tower_iron, false)
			kb.rotation.z = -.49 * side
			_no_shadow(kb)
		# Corbelled towers rise from beyond the wall, never from the path.
		_tower(Vector3(11.6 * side, 8.75, 21), 2.55, 6.5, true, near_parts, bodies)
		for i in 5:
			_tower(Vector3(side * (16.5 + (i % 2) * 10), -23, -30 - 12*i), 3.1 + i*.26, 28 + (i*7 + side*3)%13, false, far_parts, bodies)
	for z in [20.3, 25.4]:
		_no_shadow(L.box(hall, "tie_beam", Vector3(0, 7.75, z), Vector3(27.2, .44, .58), tower_iron, false))
		for x in [-9, -4, 0, 4, 9]:
			near_parts.brass.append(Transform3D(Basis.from_scale(Vector3(.32, .51, .63)), Vector3(x, 7.74, z)))
	for i in range(-8, 9):
		near_parts.stone.append(Transform3D(Basis.from_scale(Vector3(.86, 1.14, .81)), Vector3(i*1.62, 9.27, 25.54)))

	# Far beacon over the broken road. The watch sigil frames the boss from afar.
	var beacon := Vector3(0, 12, -71)
	_ring(hall, beacon, 6.3, .28, crest)
	_ring(hall, beacon, 5.55, .20, lit)
	for i in 12:
		var a := TAU * i / 12
		var dir := Vector3(sin(a), cos(a), 0)
		var rot := Basis(Vector3.BACK, a)
		far_parts.iron.append(Transform3D(rot * Basis.from_scale(Vector3(.20, 2.05, .24)), beacon + dir * 6.52))
		far_parts.brass.append(Transform3D(rot * Basis.from_scale(Vector3(.42, .18, .28)), beacon + dir * 6.18))
		far_parts.brass.append(Transform3D(rot * Basis.from_scale(Vector3(.14, .52, .20)), beacon + dir * 7.62))
	for side in [-1, 1]:
		_tower(Vector3(side*8.5, -24, -71), 2.8, 38.0, false, far_parts, bodies)
		L.hanging_chain(hall, beacon + Vector3(side*8.2, 4, 0), beacon + Vector3(side*5.4, 3.2, 0), .15, tower_iron)

	# Batch all 14 towers' bodies, corbels, spires and finials into 4 MultiMeshes.
	var corbel_mesh := CylinderMesh.new()
	corbel_mesh.bottom_radius = 1.0
	corbel_mesh.top_radius = 1.18
	corbel_mesh.height = 1.0
	corbel_mesh.radial_segments = 8
	var spire_mesh := CylinderMesh.new()
	spire_mesh.bottom_radius = 1.25
	spire_mesh.top_radius = 0.04
	spire_mesh.height = 1.0
	spire_mesh.radial_segments = 8
	var bastion_mesh := CylinderMesh.new()
	bastion_mesh.bottom_radius = 1.0
	bastion_mesh.top_radius = 1.0
	bastion_mesh.height = 1.0
	bastion_mesh.radial_segments = 8
	_batch(hall, "watch_bastions", bastion_mesh, tower_dark, bodies.bastion)
	_batch(hall, "watch_corbels", corbel_mesh, tower_stone, bodies.corbel)
	_batch(hall, "watch_spires", spire_mesh, tower_iron, bodies.spire)
	_batch(hall, "watch_finials", rod, tower_brass, bodies.finial)

	var block := BoxMesh.new()
	for pair: Array in [["near", near_parts], ["far", far_parts]]:
		var tag: String = pair[0]
		var p: Dictionary = pair[1]
		_batch(hall, "watch_%s_stone" % tag, block, tower_stone, p.stone)
		_batch(hall, "watch_%s_iron" % tag, block, tower_iron, p.iron)
		_batch(hall, "watch_%s_brass" % tag, block, crest, p.brass)
		_batch(hall, "watch_%s_slits" % tag, block, lit, p.lit)


static func _no_shadow(node: Node3D) -> void:
	if node.get_child_count() > 0 and node.get_child(0) is GeometryInstance3D:
		(node.get_child(0) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _plain(source: StandardMaterial3D) -> StandardMaterial3D:
	var mat: StandardMaterial3D = source.duplicate()
	mat.remove_meta(&"surface_kind")
	mat.uv1_triplanar = false
	mat.uv1_world_triplanar = false
	mat.normal_enabled = false
	return mat


static func _batch(parent: Node3D, label: String, mesh: Mesh, mat: Material, list: Array) -> void:
	if list.is_empty():
		return
	var frames: Array[Transform3D] = []
	frames.assign(list)
	var batch := L.instances(parent, label, mesh, mat, frames)
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)


static func _tower(pos: Vector3, radius: float, height: float, detailed: bool, parts: Dictionary, bodies: Dictionary):
	var top := pos + Vector3.UP * height
	bodies.bastion.append(Transform3D(Basis.from_scale(Vector3(radius, height, radius)), top - Vector3.UP * height * .5))
	bodies.corbel.append(Transform3D(Basis.from_scale(Vector3(radius, .8, radius)), top))
	bodies.spire.append(Transform3D(Basis.from_scale(Vector3(radius, 6.8, radius)), top + Vector3.UP * 3.76))
	bodies.finial.append(Transform3D(Basis.from_scale(Vector3(.16, 1.14, .16)), top + Vector3.UP * 7.6))
	for i in 8:
		var a := TAU * (i + .5) / 8
		var rot := Basis(Vector3.UP, a)
		var p := top + Vector3(sin(a), 0, cos(a)) * radius * .93
		var win := p - Vector3.UP * 1.81
		# Single dark iron embrasure surround behind warm amber slit (replaces 5 sub-pixel bars).
		parts.lit.append(Transform3D(rot * Basis.from_scale(Vector3(.23, 1.44, .11)), win))
		parts.iron.append(Transform3D(rot * Basis.from_scale(Vector3(.38, 1.66, .07)), win - rot * Vector3(0, 0, .02)))
		if detailed:
			parts.iron.append(Transform3D(rot * Basis.from_scale(Vector3(.26, .08, .15)), win + rot * Vector3(0, .14, .03)))
		if detailed or i % 2 == 0:
			var corbel_p := top + Vector3(sin(a), 0, cos(a)) * radius * 1.03 - Vector3.UP * .55
			parts.stone.append(Transform3D(rot * Basis.from_scale(Vector3(.42, .56, .34)), corbel_p))
			var corner_a := TAU * i / 8
			var corner_rot := Basis(Vector3.UP, corner_a)
			var rib_h := minf(height, 14.0)
			var rib_p := top + Vector3(sin(corner_a), 0, cos(corner_a)) * radius * .97 - Vector3.UP * (rib_h * .5 + .4)
			parts.stone.append(Transform3D(corner_rot * Basis.from_scale(Vector3(.28, rib_h, .26)), rib_p))
