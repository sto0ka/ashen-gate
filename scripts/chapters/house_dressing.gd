extends RefCounted

## A clockmaker's house, once lived in and once burned. Whatever belongs to one hour hangs
## under that hour's group, so turning the hour turns the dressing with it.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")
const Foliage = preload("res://scripts/foliage.gd")
const Iron = preload("res://scripts/chapters/iron_dressing.gd")
const SCORCH := preload("res://shaders/scorch.gdshader")
const SPINES := ["5c2f28", "34504e", "6d5a35", "2f3950", "71452c", "4a2b3e"]


static func build(game, root: Node3D, past: Node3D, ash: Node3D) -> void:
	var m: Dictionary = game.mats.duplicate()
	m.paint = Fittings.paint()
	m.lit = _dial_glow()
	m.char = m.timber.duplicate()
	m.char.albedo_color = Color("453d3a")
	m.char.vertex_color_use_as_albedo = true
	m.warm = m.timber.duplicate()
	m.warm.vertex_color_use_as_albedo = true
	_workshop(root, past, ash, m)
	_wing(root, past, ash, m)
	_grounds(past, ash, m)


static func _dial_glow() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("e9cf98")
	mat.emission_enabled = true
	mat.emission = Color("ffb75a")
	mat.emission_energy_multiplier = .75
	return mat


## Ragged soot, laid flat.
static func soot(parent: Node3D, at: Vector3, size: Vector2, ember := 0.0) -> void:
	var patch := MeshInstance3D.new()
	patch.name = "soot"
	var sheet := PlaneMesh.new()
	sheet.size = size
	patch.mesh = sheet
	var mat := ShaderMaterial.new()
	mat.shader = SCORCH
	mat.set_shader_parameter("half_size", size * .5)
	mat.set_shader_parameter("ember", ember)
	patch.material_override = mat
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.position = at
	parent.add_child(patch)


static func _hoop(f: Fittings, kind: String, middle: Vector3, out: Vector3, radius: float, thick: float, sides: int, tint := Color.WHITE) -> void:
	var u := Vector3.UP.cross(out).normalized()
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		f.rod(kind, middle + (u * sin(a) + Vector3.UP * cos(a)) * radius, middle + (u * sin(b) + Vector3.UP * cos(b)) * radius, thick, 5, tint)


## A wall clock. The case and works go to one collection, the dial to each hour's own.
static func _clock(shared: Fittings, lit: Fittings, burnt: Fittings, at: Vector3, out: Vector3, radius: float, hour: float) -> void:
	var u := Vector3.UP.cross(out).normalized()
	var sides := 24 if radius > .8 else 14
	shared.rod("iron", at - out * .28, at + out * .02, radius * 1.04, sides)
	_hoop(shared, "brass", at + out * .05, out, radius, maxf(.03, radius * .06), sides)
	lit.rod("lit", at + out * .02, at + out * .04, radius * .97, sides)
	burnt.rod("paint", at + out * .02, at + out * .04, radius * .97, sides, Color("4d4741"))
	for i in 12:
		var way := u * sin(TAU * i / 12) + Vector3.UP * cos(TAU * i / 12)
		shared.rod("iron", at + way * radius * (.72 if i % 3 == 0 else .8) + out * .05, at + way * radius * .9 + out * .05, radius * .03, 4)
	for hand: Array in [[hour, .5, .035], [fposmod(hour * 12.0, 1.0), .76, .025]]:
		var way := u * sin(TAU * hand[0]) + Vector3.UP * cos(TAU * hand[0])
		shared.rod("iron", at + out * .07 - way * radius * .12, at + out * .07 + way * radius * hand[1], radius * hand[2] * 1.4, 4, Color.WHITE, radius * hand[2] * .4)
	shared.rod("brass", at + out * .04, at + out * .11, radius * .07, 8)


static func _gear(f: Fittings, kind: String, at: Vector3, out: Vector3, radius: float) -> void:
	var u := Vector3.UP.cross(out).normalized()
	_hoop(f, kind, at, out, radius, radius * .13, 14)
	var teeth := 12
	for i in teeth:
		var way := u * sin(TAU * i / teeth) + Vector3.UP * cos(TAU * i / teeth)
		f.rod(kind, at + way * radius, at + way * radius * 1.24, radius * .1, 4)
		if i % 3 == 0:
			f.rod(kind, at, at + way * radius, radius * .07, 4)
	f.rod(kind, at - out * .03, at + out * .05, radius * .22, 8)


static func _workshop(root: Node3D, past: Node3D, ash: Node3D, m: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1201
	var f := Fittings.new()
	var lit := Fittings.new()
	var burnt := Fittings.new()
	# Clocks crowd every bay between the furnaces. After the fire they all stopped together.
	for side: float in [-1.0, 1.0]:
		var out := Vector3(0, 0, -side)
		for x: float in [-37.25, -26.75]:
			_clock(f, lit, burnt, Vector3(x, 4.7, side * 15.08), out, 1.2, .31)
			for spot: Vector3 in [Vector3(-1.75, 5.7, .42), Vector3(1.8, 5.45, .5), Vector3(-1.72, 3.9, .55), Vector3(1.66, 3.75, .4), Vector3(-.6, 2.85, .34), Vector3(.72, 2.75, .42), Vector3(-1.9, 2.5, .3)]:
				_clock(f, lit, burnt, Vector3(x + spot.x, spot.y, side * 15.12), out, spot.z, .31)
			# A tall case below, its pendulum behind a slit of glass.
			if side < 0:
				var foot := Vector3(x + 1.9, 0, side * 15.16)
				f.box("warm", foot + Vector3.UP * 1.15, Vector3(.62, 2.3, .42), Basis.IDENTITY, Color(.62, .52, .48))
				f.box("warm", foot + Vector3.UP * .16, Vector3(.76, .32, .5), Basis.IDENTITY, Color(.55, .46, .42))
				f.box("iron", foot + Vector3(0, .98, -side * .22), Vector3(.3, 1.1, .02))
				f.rod("brass", foot + Vector3(0, 1.5, -side * .24), foot + Vector3(0, .72, -side * .24), .012, 4)
				f.rod("brass", foot + Vector3(0, .7, -side * .23), foot + Vector3(0, .7, -side * .26), .1, 10)
	# The master clock over the escapement.
	_clock(f, lit, burnt, Vector3(-53.0, 5.1, 0), Vector3.RIGHT, 2.1, .31)
	for spot: Vector3 in [Vector3(3.1, 3.6, .55), Vector3(-3.1, 3.7, .6), Vector3(3.3, 5.6, .5), Vector3(-3.4, 5.7, .42)]:
		_gear(f, "copper", Vector3(-53.2, spot.y, spot.x), Vector3.RIGHT, spot.z)
	# Joists under the roof, with chain hoists.
	for i in 9:
		f.box("char", Vector3(-34, 7.42, -13.6 + i * 3.4), Vector3(39, .34, .2))
	for spot: Vector3 in [Vector3(-27, 0, -4), Vector3(-37, 0, 4), Vector3(-47, 0, -8), Vector3(-19, 0, 5)]:
		var low := rng.randf_range(4.2, 5.4)
		f.rod("iron", Vector3(spot.x, 7.3, spot.z), Vector3(spot.x, low, spot.z), .022, 4)
		f.rod("iron", Vector3(spot.x - .2, low, spot.z), Vector3(spot.x + .2, low, spot.z), .05, 5)
		f.rod("iron", Vector3(spot.x, low, spot.z), Vector3(spot.x, low - .22, spot.z), .04, 5)
	# Benches: half-built movements, gears on the wall above, drawers below.
	for i in 3:
		var bx := -30.0 + i * 6.0
		for k in 4:
			var at := Vector3(bx - 1.3 + k * .74, 1.03, 12.2 + rng.randf_range(-.2, .25))
			if k % 2:
				_gear(f, "brass", at + Vector3.UP * .05, Vector3(.05, 1, .02).normalized(), rng.randf_range(.1, .2))
			else:
				f.box("warm", at + Vector3.UP * .17, Vector3(.26, .34, .2), Basis(Vector3.UP, rng.randf_range(-.4, .4)), Color(.7, .56, .5))
				f.rod("brass", at + Vector3(0, .2, -.1), at + Vector3(0, .2, -.125), .09, 10)
		for k in 3:
			f.box("warm", Vector3(bx - 1.0 + k, .55, 11.885), Vector3(.86, .6, .03), Basis.IDENTITY, Color(.72, .64, .6))
			f.rod("brass", Vector3(bx - 1.0 + k, .6, 11.87), Vector3(bx - 1.0 + k, .6, 11.83), .035, 6)
	f.build(root, m, "workshop")
	lit.build(past, m, "dials")
	burnt.build(ash, m, "dials")
	for x: float in [-42.5, -32.0, -21.5]:
		for side: float in [-1.0, 1.0]:
			soot(ash, Vector3(x, .026, side * 8.4), Vector2(6.4, 6.6), 1.0)


static func _wing(root: Node3D, past: Node3D, ash: Node3D, m: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1213
	var f := Fittings.new()
	var then := Fittings.new()
	var now := Fittings.new()
	for side: float in [-1.0, 1.0]:
		for i in 18:
			var z := -17.6 - i * 1.68
			if side > 0 and absf(z + 30.0) < 2.4:
				continue
			f.box("warm", Vector3(side * 13.36, 1.12, z), Vector3(.05, 1.24, 1.24), Basis.IDENTITY, Color(.42, .37, .36))
			f.box("warm", Vector3(side * 13.33, 1.12, z), Vector3(.05, .92, .9), Basis.IDENTITY, Color(.52, .46, .44))
		# Portraits of the Guild.
		for z: float in [-23.5, -35.0, -41.5] if side < 0 else [-20.6, -25.4, -35.0, -41.0]:
			_portrait(then, now, Vector3(side * 13.28, 3.5, z), Vector3(-side, 0, 0), rng)
	for i in 4:
		var at := Vector3(-13.3, 0, -20.5 - i * 6.0)
		for k in 3:
			f.box("iron", at + Vector3(0, 2.75 + k * .65, 0), Vector3(.07, .05, 1.6))
		f.box("iron", at + Vector3(0, 3.4, 0), Vector3(.08, 2.6, .06))
		for z: float in [-.86, .86]:
			f.box("warm", at + Vector3(0, 3.4, z), Vector3(.14, 2.8, .13), Basis.IDENTITY, Color(.6, .5, .46))
		f.box("warm", at + Vector3(.03, 4.8, 0), Vector3(.24, .16, 2.0), Basis.IDENTITY, Color(.6, .5, .46))
		f.box("warm", at + Vector3(.05, 2.05, 0), Vector3(.3, .1, 2.0), Basis.IDENTITY, Color(.6, .5, .46))
		f.rod("brass", at + Vector3(.16, 4.95, -1.6), at + Vector3(.16, 4.95, 1.6), .035, 6)
		for z: float in [-1.25, 1.25]:
			_curtain(past, at + Vector3(.18, 3.45, z), Vector2(.72, 2.95), "7a2f2b")
		var drop := rng.randf_range(1.1, 2.3)
		_curtain(ash, at + Vector3(.18, 4.93 - drop * .5, -1.28 if i % 2 else 1.28), Vector2(.6, drop), "221c1d")
	# Books to the ceiling in the study. Most of them burned where they stood.
	for side: float in [-1.0, 1.0]:
		for y: float in [2.7, 5.32]:
			var x := 4.0
			while x < 12.6:
				var wide := rng.randf_range(.05, .12)
				var tall := rng.randf_range(.36, .56)
				var blocked := (y < 3 and side < 0 and x < 10.6) or (y < 3 and absf(x - 6.0) < .8)
				if not blocked and rng.randf() < .93:
					then.box("paint", Vector3(side * x, y + tall * .5, -47.24), Vector3(wide * .92, tall, .24), Basis(Vector3.BACK, rng.randf_range(-.03, .03)), Color(SPINES[rng.randi() % SPINES.size()]))
					if rng.randf() < .34:
						now.box("paint", Vector3(side * x, y + tall * .4, -47.24), Vector3(wide * .92, tall * .8, .22), Basis(Vector3.BACK, rng.randf_range(-.3, .3)), Color(.09, .08, .08).lightened(rng.randf() * .08))
				x += wide
	# What came down with the roof, swept by nobody against the walls.
	for spot: Vector3 in [Vector3(-12.2, 0, -26.4), Vector3(12.3, 0, -23.0), Vector3(11.9, 0, -39.8), Vector3(-12.3, 0, -40.0), Vector3(12.4, 0, -17.9), Vector3(-6.6, 0, -34.9)]:
		soot(ash, spot + Vector3.UP * .021, Vector2(5.5, 5.0), .55)
		for k in 16:
			var way := Vector2.from_angle(rng.randf() * TAU) * absf(rng.randfn(0, .55))
			var turn := Basis.from_euler(Vector3(rng.randf_range(-.4, .4), rng.randf() * TAU, rng.randf_range(-.4, .4)))
			if k % 3:
				now.box("stone", spot + Vector3(way.x, rng.randf_range(.03, .2), way.y), Vector3(rng.randf_range(.12, .42), rng.randf_range(.08, .2), rng.randf_range(.12, .32)), turn)
			else:
				now.box("char", spot + Vector3(way.x, rng.randf_range(.08, .34), way.y), Vector3(rng.randf_range(.8, 1.7), .1, .13), turn)
	f.build(root, m, "wing")
	then.build(past, m, "wing")
	now.build(ash, m, "wing")


static func _portrait(then: Fittings, now: Fittings, at: Vector3, out: Vector3, rng: RandomNumberGenerator) -> void:
	var u := Vector3.UP.cross(out).normalized()
	var face := Basis(u, Vector3.UP, out)
	var size := Vector2(rng.randf_range(1.0, 1.3), rng.randf_range(1.35, 1.7))
	var ground: Color = [Color("2c2a22"), Color("23302e"), Color("33231f")][rng.randi() % 3]
	for era in 2:
		var f: Fittings = now if era else then
		# In the ruin some hang by one nail.
		var turn := face * Basis(Vector3.BACK, rng.randf_range(-.32, .32) if era else 0.0)
		f.box("paint", at, Vector3(size.x, size.y, .04), turn, Color(.055, .05, .05) if era else ground)
		for s: float in [-1.0, 1.0]:
			f.box("char" if era else "brass", at + turn * Vector3(s * size.x * .5, 0, .02), Vector3(.11, size.y + .11, .1), turn)
			f.box("char" if era else "brass", at + turn * Vector3(0, s * size.y * .5, .02), Vector3(size.x + .11, .11, .1), turn)
		if era:
			continue
		var coat: Color = [Color("4b2a2a"), Color("27394a"), Color("3d3a2a")][rng.randi() % 3]
		var chest := at + Vector3.UP * (-size.y * .22) + out * .022
		f.rod("paint", chest - Vector3.UP * size.y * .24, chest + Vector3.UP * size.y * .12, size.x * .34, 8, coat, size.x * .17)
		var head := at + Vector3.UP * size.y * .13 + out * .03
		f.rod("paint", head - Vector3.UP * .16, head + Vector3.UP * .16, .12, 9, Color("a9805f"), .1)
		f.rod("paint", head + Vector3.UP * .1, head + Vector3.UP * .23, .135, 9, Color("3a2d26").lerp(Color("a8a49a"), rng.randf()), .07)


static func _curtain(parent: Node3D, at: Vector3, size: Vector2, dye: String) -> void:
	var cloth := MeshInstance3D.new()
	cloth.name = "curtain"
	cloth.mesh = Iron.pleats(size, 4)
	cloth.material_override = Iron.weave(2, Vector2.ONE, dye, dye)
	cloth.position = at
	cloth.rotation.y = PI * .5
	parent.add_child(cloth)


static func _grounds(past: Node3D, ash: Node3D, m: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1231
	var hedge: Array[Transform3D] = []
	var dead := [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]
	var trees: Array[Transform3D] = []
	# The beds along the drive.
	for side: float in [-1.0, 1.0]:
		for i in 3:
			for z: float in [28.0, 34.0]:
				var bed := Vector3(side * (5.2 + i * 2), .34, z)
				for k in 5:
					hedge.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(.82, rng.randf_range(.46, .6), .66)), bed + Vector3(0, .28, -1.8 + k * .9)))
				for k in 3:
					var tall := rng.randf_range(.8, 1.5)
					dead[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(tall * 1.3, tall, tall * 1.3)), bed + Vector3(rng.randf_range(-.4, .4), 0, -1.5 + k * 1.5)))
	for spot: Vector3 in [Vector3(-8, .021, 12), Vector3(6, .021, 4), Vector3(9.5, .021, -9), Vector3(-9, .021, -8), Vector3(3.5, .021, 19)]:
		soot(ash, spot, Vector2(rng.randf_range(4, 7), rng.randf_range(4, 7)), .35)
	# Orange trees in tubs under the glass, and what the fire left of them.
	var f := Fittings.new()
	for spot: Vector3 in [Vector3(31.2, 0, -13.9), Vector3(36.8, 0, -13.9), Vector3(42.2, 0, -13.9), Vector3(41.6, 0, 13.9), Vector3(16.6, 0, 7.4), Vector3(16.6, 0, -7.4)]:
		f.rod("clay", spot, spot + Vector3.UP * .72, .36, 10, Color.WHITE, .5)
		f.rod("clay", spot + Vector3.UP * .66, spot + Vector3.UP * .76, .55, 10)
		f.rod("char", spot + Vector3.UP * .76, spot + Vector3.UP * .78, .46, 10)
		trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.05, 1.15, 1.05)), spot + Vector3.UP * 2.75))
		var tall := rng.randf_range(2.0, 2.8)
		dead[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * tall), spot + Vector3.UP * .72))
	f.build(past.get_parent(), m, "tubs")
	for spot: Vector3 in trees.map(func(t: Transform3D) -> Vector3: return t.origin):
		f.rod("warm", spot - Vector3.UP * 2.0, spot - Vector3.UP * .5, .07, 7, Color(.7, .6, .5))
		for k in 9:
			var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(-.7, .5), rng.randf_range(-1, 1)).normalized()
			f.rod("paint", spot + way * .92 - Vector3.UP * .06, spot + way * .92 + Vector3.UP * .06, .085, 7, Color("d9822b"), .06)
	f.build(past, m, "oranges")
	var green := Foliage.material(Color("6d8a42"), Color("1f3320"))
	L.instances(past, "hedge", Foliage.crown(24), green, hedge)
	L.instances(past, "orange_trees", Foliage.crown(48), green, trees)
	for i in 3:
		if dead[i].size():
			L.instances(ash, "dead_shrubs", Foliage.snag(i, true), m.char, dead[i])
