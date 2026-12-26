extends RefCounted

## Chapter III's own finish: coursed walls, furnace mouths over the slag, turned cauldrons,
## a working ore cart, a crusted dam and a plated gate. Nothing here collides or is read
## by the rules.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")


static func build(game, root: Node3D) -> void:
	var holder := Node3D.new()
	holder.name = "kiln_dressing"
	root.add_child(holder)
	var m: Dictionary = game.mats
	_walls(root, m)
	_mouths(holder, m)
	for id: String in ["cauldron_0", "cauldron_1"]:
		_cauldron(root, id, m)
	_crucible(root, holder, m)
	_cart(game, m)
	_dam(game, m)
	_hammer(root, holder, m)
	_gate(game, holder, m)
	for x: float in [-12.8, 12.8]:
		for z: float in [-25.5, -33.9]:
			L.pier_trim(holder, Vector3(x * .55, 0, z), .85, 6.1, m)


## The big walls were smooth basalt and read as nothing. Burnt brickwork, cooler on the
## frozen side of the hall and redder over the slag.
static func _walls(root: Node3D, m: Dictionary) -> void:
	var tints := {"cold": "8d989f", "hall": "9c8b86", "hot": "a18378"}
	var looks := {}
	for kind: String in tints:
		var look: StandardMaterial3D = m.dark.duplicate()
		look.albedo_color = Color(tints[kind])
		looks[kind] = look
	for visual: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if visual.material_override != m.basalt or not visual.mesh is BoxMesh:
			continue
		var size := (visual.mesh as BoxMesh).size
		if size.y < 2.9 or maxf(size.x, size.z) < 2.6:
			continue
		# A hair proud of the pieces it meets, so two skins never share a plane.
		var skin := (visual.mesh as BoxMesh).duplicate() as BoxMesh
		# Each wall gets its own skin depth, so faces that met in one plane no longer fight.
		var wide := maxf(size.x, size.z)
		skin.size = size + Vector3.ONE * (.05 if size.y > 12.0 else .035 if wide < 9.0 and size.y > 7.0 and wide > 8.5 or wide < 4.0 else .016)
		visual.mesh = skin
		var x := visual.global_position.x
		visual.material_override = looks.cold if x < -12.3 else looks.hot if x > 12.3 else looks.hall


## Arched furnace mouths where the slag runs in and out.
static func _mouths(holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	var fire: Array[Transform3D] = []
	for spec: Array in [
		[Vector3(-10, -.35, -20.08), 0.0, 1.55], [Vector3(10, -.35, -20.08), 0.0, 1.55],
		[Vector3(25.0, -.2, -17.98), 0.0, 1.35], [Vector3(29.2, -.2, -17.98), 0.0, 1.35],
		[Vector3(25.0, -.2, 17.48), PI, 1.35], [Vector3(29.2, -.2, 17.48), PI, 1.35],
	]:
		var foot: Vector3 = spec[0]
		var turn := Basis(Vector3.UP, spec[1])
		var wide: float = spec[2]
		var spring := wide * .75
		for side: float in [-1.0, 1.0]:
			for i in 3:
				out.box("stone", foot + turn * Vector3(side * (wide + .2), spring * (i + .5) / 3.0, .16), Vector3(.46 + .06 * (i % 2), spring / 3.0 - .03, .36), turn)
		for i in 13:
			var a := PI * (i + .5) / 13.0
			var at := Vector3(cos(a) * (wide + .2), spring + sin(a) * (wide + .2), .16)
			out.box("stone", foot + turn * at, Vector3(.48 if i != 6 else .66, PI * (wide + .2) / 13.0 - .03, .36 if i != 6 else .5), turn * Basis(Vector3.BACK, a))
		# The throat glows, brightest at the sill.
		fire.append(Transform3D(turn.scaled(Vector3(wide * 1.95, spring + wide * .86, 1)), foot + turn * Vector3(0, (spring + wide * .86) * .5, .035)))
		# A raised damper on chains, and bars across the throat.
		out.box("iron", foot + turn * Vector3(0, spring + wide * .62, .13), Vector3(wide * 1.5, wide * .62, .08), turn)
		for i in 5:
			var x := (i - 2) * wide * .36
			out.rod("iron", foot + turn * Vector3(x, .1, .13), foot + turn * Vector3(x, spring + wide * .4, .13), .045, 6)
			out.rivet("iron", foot + turn * Vector3(x, spring + wide * .45, .17), turn.z, .05)
		out.box("iron", foot + turn * Vector3(0, .22, .15), Vector3(wide * 1.95, .1, .1), turn)
	out.build(holder, m, "furnace_mouths")
	L.instances(holder, "furnace_throats", _arch(), m.slag, fire)


# A unit arch: straight sides, round head, facing +z.
static func _arch() -> ArrayMesh:
	var line: Array[Vector2] = [Vector2(-.5, -.5), Vector2(-.5, -.04)]
	for i in 9:
		var a := PI - PI * i / 8.0
		line.append(Vector2(cos(a) * .5, -.04 + sin(a) * .54))
	line.append(Vector2(.5, -.5))
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size() - 1:
		for p: Vector2 in [Vector2(0, -.3), line[i], line[i + 1]]:
			out.set_normal(Vector3.BACK)
			out.set_uv(p + Vector2(.5, .5))
			out.add_vertex(Vector3(p.x, p.y, 0))
	for p: Vector2 in [Vector2(0, -.3), Vector2(.5, -.5), Vector2(-.5, -.5)]:
		out.set_normal(Vector3.BACK)
		out.set_uv(p + Vector2(.5, .5))
		out.add_vertex(Vector3(p.x, p.y, 0))
	return out.commit()


static func _pot(scale: float, mat: Material) -> MeshInstance3D:
	var line := []
	for p: Vector2 in [Vector2(.0, -.74), Vector2(.5, -.72), Vector2(.84, -.52), Vector2(1.02, -.18), Vector2(1.06, .2), Vector2(1.04, .5), Vector2(1.17, .58), Vector2(1.19, .68), Vector2(1.08, .72), Vector2(.98, .66), Vector2(.93, .40)]:
		line.append(p * scale)
	var mesh := ArrayMesh.new()
	L._add_turned(mesh, line, mat, 26)
	var pot := MeshInstance3D.new()
	pot.name = "turned_pot"
	pot.mesh = mesh
	return pot


static func _trunnions(out: RefCounted, scale: float) -> void:
	for side: float in [-1.0, 1.0]:
		out.rod("iron", Vector3(side * 1.0, .22, 0) * scale, Vector3(side * 1.36, .22, 0) * scale, .13 * scale, 12)
		out.box("iron", Vector3(side * 1.36, .62, 0) * scale, Vector3(.09, 1.0, .26) * scale)
		out.rod("iron", Vector3(side * 1.36, 1.1, 0) * scale, Vector3(side * .22, 1.62, 0) * scale, .07 * scale, 6)
	out.hoop("iron", Vector3(0, .02, 0) * scale, 1.05 * scale, .16 * scale, .07 * scale, 26, 13)
	# Pouring lip.
	for lean: float in [-1.0, 1.0]:
		out.box("iron", Vector3(lean * .15, .64, 1.24) * scale, Vector3(.07, .16, .34) * scale, Basis(Vector3.UP, lean * -.3))
	out.box("iron", Vector3(0, .57, 1.22) * scale, Vector3(.3, .05, .36) * scale)


static func _cauldron(root: Node3D, id: String, m: Dictionary) -> void:
	var drum := root.get_node_or_null(id) as Node3D
	if not drum:
		return
	_look(drum).visible = false
	drum.add_child(_pot(1.0, m.iron))
	var out := Fittings.new()
	_trunnions(out, 1.0)
	out.build(drum, m, "cauldron", true)
	var chain := root.get_node_or_null(id + "_chain") as Node3D
	if chain:
		_look(chain).visible = false
		L.hanging_chain(chain, Vector3(0, 1.1, 0), Vector3(0, -.1, 0), .24, m.brass)


## The hoist's own crucible, tapped at the bottom over the mold.
static func _crucible(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var belly := root.get_node_or_null("crucible_belly") as Node3D
	if not belly:
		return
	_look(belly).visible = false
	var pot := _pot(1.0, m.iron)
	pot.position = belly.position + Vector3(0, .12, 0)
	holder.add_child(pot)
	var out := Fittings.new()
	var at := belly.position
	out.hoop("brass", at + Vector3(0, .3, 0), 1.06, .12, .06, 26, 13)
	out.hoop("iron", at + Vector3(0, -.3, 0), .96, .14, .07, 26, 13)
	for side: float in [-1.0, 1.0]:
		out.box("iron", at + Vector3(side * 1.16, .1, 0), Vector3(.14, 1.1, .3))
		out.rod("iron", at + Vector3(side * 1.0, .3, 0), at + Vector3(side * 1.3, .3, 0), .14, 12)
	out.build(holder, m, "crucible")


static func _cart(game, m: Dictionary) -> void:
	var cart: Node3D = game.ore_cart
	if not is_instance_valid(cart):
		return
	var out := Fittings.new()
	for side: float in [-1.0, 1.0]:
		for z: float in [-.78, .78]:
			# Flanged wheels on the rails, outside the body.
			out.rod("iron", Vector3(side * .99, -.34, z), Vector3(side * 1.1, -.34, z), .30, 18)
			out.rod("iron", Vector3(side * .97, -.34, z), Vector3(side * 1.0, -.34, z), .35, 18)
			out.rod("brass", Vector3(side * 1.1, -.34, z), Vector3(side * 1.16, -.34, z), .09, 10)
			for i in 5:
				var a := TAU * i / 5.0
				out.box("dark", Vector3(side * 1.105, -.34 + cos(a) * .17, z + sin(a) * .17), Vector3(.02, .15, .09), Basis(Vector3.RIGHT, a))
		for z: float in [-1.14, -.4, .4, 1.14]:
			out.box("iron", Vector3(side * 1.01, .1, z), Vector3(.07, .92, .11))
			for y: float in [-.2, .12, .44]:
				out.rivet("iron", Vector3(side * 1.045, y, z), Vector3(side, 0, 0), .035)
		out.box("iron", Vector3(side * 1.0, .58, 0), Vector3(.13, .12, 2.5))
		out.box("iron", Vector3(0, .58, side * 1.19), Vector3(2.12, .12, .13))
		out.box("iron", Vector3(0, -.42, side * 1.24), Vector3(1.5, .2, .16))
		for x: float in [-.5, .5]:
			out.rod("brass", Vector3(x, -.42, side * 1.3), Vector3(x, -.42, side * 1.42), .11, 10)
	# A heap in place of a flat slab: lumps of cast name-ash.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3011
	for i in 46:
		var at := Vector3(rng.randf_range(-.78, .78), 0, rng.randf_range(-.95, .95))
		at.y = .62 + .24 * (1.0 - pow(maxf(absf(at.x) / .85, absf(at.z) / 1.05), 2))
		out.box("ash", at, Vector3(rng.randf_range(.16, .34), rng.randf_range(.12, .24), rng.randf_range(.16, .34)), Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)))
	out.build(cart, m, "ore_cart", true)


## Cooled crust over the glowing dam, broken along the seams.
static func _dam(game, m: Dictionary) -> void:
	var dam: Node3D = game.slag_dam
	if not is_instance_valid(dam):
		return
	var out := Fittings.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for face: float in [-1.0, 1.0]:
		for row in 4:
			for i in 6:
				var at := Vector3(-1.68 + i * .67 + rng.randf_range(-.07, .07), -1.0 + row * .67 + rng.randf_range(-.05, .05), face * .6)
				out.box("crust", at, Vector3(rng.randf_range(.54, .66), rng.randf_range(.5, .62), rng.randf_range(.2, .42)), Basis.from_euler(Vector3(rng.randf_range(-.22, .22), rng.randf_range(-.2, .2), rng.randf_range(-.24, .24))))
	for i in 6:
		out.box("crust", Vector3(-1.66 + i * .66, 1.34 + rng.randf_range(-.04, .08), rng.randf_range(-.12, .12)), Vector3(.62, .3, 1.2), Basis.from_euler(Vector3(rng.randf_range(-.16, .16), rng.randf_range(-.3, .3), rng.randf_range(-.18, .18))))
	var crust: StandardMaterial3D = m.basalt.duplicate()
	crust.albedo_color = Color("5c4c4a")
	out.build(dam, {"crust": crust}, "dam_crust", true)


static func _hammer(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var cross := root.get_node_or_null("trip_hammer_crosshead") as Node3D
	var drum := root.get_node_or_null("trip_hammer_cylinder") as Node3D
	if not cross or not drum:
		return
	var out := Fittings.new()
	var at := drum.position
	for y: float in [-.8, 0.0, .8]:
		out.hoop("brass" if y == 0.0 else "iron", at + Vector3(0, y, 0), .78, .16, .08, 20, 10)
	out.rod("iron", at + Vector3(0, .95, 0), at + Vector3(0, 1.2, 0), .5, 16, Color.WHITE, .2)
	for face: float in [-1.0, 1.0]:
		for i in 11:
			out.rivet("brass", cross.position + Vector3(-2.35 + i * .47, .2, face * .6), Vector3(0, 0, face), .05)
			out.rivet("brass", cross.position + Vector3(-2.35 + i * .47, -.2, face * .6), Vector3(0, 0, face), .05)
		for x: float in [-2.15, 2.15]:
			# Slide ways, and gussets up into the crosshead.
			out.box("brass", cross.position + Vector3(x, -3.1, face * .47), Vector3(.18, 5.2, .06))
			for lean: float in [-1.0, 1.0]:
				out.box("iron", cross.position + Vector3(x + lean * .34, -.62, face * .3), Vector3(.12, .95, .12), Basis(Vector3.BACK, lean * -.7))
	out.build(holder, m, "hammer_frame")


## Plates, studs, strap hinges and ring pulls. They ride on the leaves.
static func _gate(game, holder: Node3D, m: Dictionary) -> void:
	for leaf: Node3D in [game.great_gate_left, game.great_gate_right]:
		if not is_instance_valid(leaf):
			continue
		var outer := signf(leaf.position.x) if absf(leaf.position.x) > .1 else 1.0
		var out := Fittings.new()
		for row in 4:
			for i in 4:
				var at := Vector3(-2.52 + i * 1.72, -3.4 + row * 2.27 - .02, .53)
				if row in [1, 2]:
					at.y = -1.4 if row == 1 else 1.4
				if row == 3:
					at.y = 3.42
				var tall := 2.1 if row in [1, 2] else .78
				var wide := 1.32
				out.box("steel", at, Vector3(wide, tall, .07))
				out.box("iron", at + Vector3(0, 0, .05), Vector3(wide - .3, tall - .3, .06))
				for sx: float in [-1.0, 1.0]:
					for sy: float in [-1.0, 1.0]:
						out.rivet("brass", at + Vector3(sx * (wide * .5 - .08), sy * (tall * .5 - .08), .035), Vector3.BACK, .055)
				if tall > 1.0:
					# A pyramid boss in the middle of each tall plate.
					out.rod("steel", at + Vector3(0, 0, .08), at + Vector3(0, 0, .3), .34, 4, Color.WHITE, .02)
		for y: float in [-2.8, 0.0, 2.8]:
			for i in 9:
				out.rivet("iron", Vector3(-2.9 + i * .725, y, .635), Vector3.BACK, .075)
			# Straps end in a spear toward the seam.
			out.rod("brass", Vector3(-outer * 3.1, y, .6), Vector3(-outer * 3.28, y, .6), .2, 4, Color.WHITE, .02)
		var steel: StandardMaterial3D = m.iron.duplicate()
		steel.albedo_color = Color("c0b8b4")
		out.build(leaf, {"steel": steel, "iron": m.iron, "brass": m.brass}, "gate_plates")


static func _look(part: Node) -> MeshInstance3D:
	if part is MeshInstance3D:
		return part
	for child in part.get_children():
		if child is MeshInstance3D:
			return child
	return null
