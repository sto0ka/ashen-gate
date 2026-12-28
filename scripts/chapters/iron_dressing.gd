extends RefCounted

## What a working night train carries: racks and trunks, wool blankets, riveted plate, pipes.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")
const WEAVE := preload("res://shaders/weave.gdshader")
const LEATHER := ["5b3524", "3d2a22", "6d4a2c", "2f3a38", "54302f", "7a5f3c"]


static func weave(kind: int, half: Vector2, ground: String, border: String, thread := "b98d4b") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WEAVE
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("half_size", half)
	mat.set_shader_parameter("ground", Color(ground))
	mat.set_shader_parameter("border", Color(border))
	mat.set_shader_parameter("thread", Color(thread))
	return mat


static func build(game, root: Node3D, freight_door: Node3D) -> void:
	var m: Dictionary = game.mats.duplicate()
	m.paint = Fittings.paint()
	m.linen = Fittings.paint(.95)
	_sleeper(root, m)
	_freight(root, m)
	_couplings(root, m, freight_door)


static func _sleeper(root: Node3D, m: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1303
	var f := Fittings.new()
	for side: float in [-1.0, 1.0]:
		# Berths: panelled backs with a capping rail, turned arm posts, linen and a rolled blanket.
		for z: float in [6.0, 11.0, 20.0, 24.0]:
			for face: float in [-1.0, 1.0]:
				var out := z - .5 + face * .1
				for i in 4:
					f.box("timber", Vector3(side * (2.72 + i * .85), 1.12, out), Vector3(.62, .72, .035), Basis.IDENTITY, Color(.78, .74, .72))
				f.box("timber", Vector3(side * 4, 1.56, out), Vector3(3.45, .05, .05), Basis.IDENTITY, Color(.8, .78, .76))
			f.box("timber", Vector3(side * 4, 1.74, z - .5), Vector3(3.5, .09, .27), Basis.IDENTITY, Color(.85, .8, .78))
			f.box("timber", Vector3(side * 2.29, .72, z), Vector3(.1, 1.0, .12), Basis.IDENTITY, Color(.85, .8, .78))
			f.box("timber", Vector3(side * 2.29, 1.17, z - .04), Vector3(.13, .08, .92), Basis.IDENTITY, Color(.85, .8, .78))
			f.rod("brass", Vector3(side * 2.29, 1.21, z + .4), Vector3(side * 2.29, 1.31, z + .4), .055, 8, Color.WHITE, .03)
			for x: float in [3.05, 4.65]:
				f.box("linen", Vector3(side * x, 1.42, z - .385), Vector3(.62, .3, .03), Basis.IDENTITY, Color("8f8877"))
			f.rod("linen", Vector3(side * 5.1, .88, z - .24), Vector3(side * 5.1, .88, z + .34), .13, 9, Color("a39c89"))
			f.rod("paint", Vector3(side * 2.72, .89, z - .3), Vector3(side * 2.72, .89, z + .36), .14, 9, Color("6b2d2a") if int(z) % 2 else Color("2d4256"))
			for t: float in [-.14, .2]:
				f.rod("paint", Vector3(side * 2.72, .89, z + t), Vector3(side * 2.72, .89, z + t + .05), .148, 9, Color("2a1c14"))
		# Wainscot under the windows.
		for i in 16:
			f.box("timber", Vector3(side * 5.745, .5, 2.0 + i * 2.0), Vector3(.035, .6, 1.66), Basis.IDENTITY, Color(.8, .76, .74))
		f.box("timber", Vector3(side * 5.68, .955, 17), Vector3(.28, .07, 33.6), Basis.IDENTITY, Color(.85, .8, .78))
	# Racks between the mullions, with whatever people could carry.
	for side: float in [-1.0, 1.0]:
		for bay in 7:
			var z := 3.0 + bay * 4.0
			if bay == 0 or (side < 0 and z > 24.0):
				continue
			var at := Vector3(side * 5.32, 2.95, z)
			for x: float in [-.24, 0.0, .24]:
				f.rod("brass", at + Vector3(x, 0, -1.6), at + Vector3(x, 0, 1.6), .02, 5)
			f.rod("brass", at + Vector3(-side * .27, .16, -1.6), at + Vector3(-side * .27, .16, 1.6), .015, 5)
			for end: float in [-1.5, 0.0, 1.5]:
				f.rod("brass", at + Vector3(side * .3, -.3, end), at + Vector3(-side * .27, .0, end), .02, 5)
				f.rod("brass", at + Vector3(-side * .27, .0, end), at + Vector3(-side * .27, .16, end), .015, 5)
			var along := -1.45
			while along < 1.2:
				var long := rng.randf_range(.45, .85)
				if rng.randf() < .8 and along + long < 1.5:
					_case(f, at + Vector3(rng.randf_range(-.03, .03), .02, along + long * .5), Vector3(rng.randf_range(.36, .46), rng.randf_range(.22, .38), long), Color(LEATHER[rng.randi() % LEATHER.size()]))
				along += long + rng.randf_range(.06, .3)
	# A trunk or two by the benches, on the window side of the floor.
	for spot: Array in [[Vector3(5.2, 0, 8.5), .1], [Vector3(-5.2, 0, 13.3), -.12], [Vector3(5.15, 0, 26.2), .06]]:
		var turn := Basis(Vector3.UP, spot[1])
		_case(f, spot[0], Vector3(.6, .46, .95), Color("4b2f22"), turn)
		_case(f, spot[0] + Vector3(0, .47, .05), Vector3(.42, .24, .62), Color("35403d"), turn)
	f.build(root, m, "berths", false, 60.0)


static func _case(f: Fittings, foot: Vector3, size: Vector3, hide: Color, turn := Basis.IDENTITY) -> void:
	var middle := foot + Vector3.UP * size.y * .5
	f.box("paint", middle, size, turn, hide)
	for end: float in [-.28, .28]:
		f.box("paint", middle + turn * Vector3(0, 0, end * size.z), Vector3(size.x + .02, size.y + .02, .05), turn, hide.darkened(.45))
	f.box("paint", middle + turn * Vector3(0, size.y * .22, 0), Vector3(size.x + .012, .018, size.z + .012), turn, hide.darkened(.6))
	for x: float in [-1.0, 1.0]:
		f.box("brass", middle + turn * Vector3(x * (size.x * .5 + .012), size.y * .2, 0), Vector3(.02, .06, .07), turn)


static func _freight(root: Node3D, m: Dictionary) -> void:
	const BOILER := Vector3(0, 0, -16)
	const R := 2.2
	m.plate = m.iron.duplicate()
	m.plate.albedo_color = Color("8d959b")
	m.plate.roughness = .55
	m.plate.metallic = .45
	m.plate.vertex_color_use_as_albedo = true
	var f := Fittings.new()
	# The boiler drum: lapped plates, riveted hoops, a brick footing.
	for y: float in [1.35, 2.35, 3.45]:
		f.hoop("plate", BOILER + Vector3.UP * y, R + .02, .17, .06, 24, 34)
	for i in 8:
		var turn := Basis(Vector3.UP, TAU * (i + .5) / 8.0)
		f.box("plate", BOILER + turn * Vector3(R + .005, 2.4, 0) + Vector3.UP * (.0 if i % 2 else .05), Vector3(.05, 3.9, .16), turn, Color(.86, .86, .88))
	f.hoop("clay", BOILER + Vector3.UP * .16, R + .12, .32, .3, 24)
	# Steam main to the roof, and feed pipes down both flanks.
	f.pipe("copper", [BOILER + Vector3(0, 4.7, 1.0), BOILER + Vector3(0, 4.72, 3.0), BOILER + Vector3(0, 4.72, 11.2)], .13, 10)
	for z: float in [-12.6, -9.2, -6.0]:
		f.rod("brass", Vector3(0, 4.72, z - .06), Vector3(0, 4.72, z + .06), .19, 10)
		f.rod("iron", Vector3(0, 4.72, z), Vector3(0, 5.05, z), .025, 5)
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, side * .62 - PI * .5)
		var shell := BOILER + turn * Vector3(R + .16, 0, 0)
		f.pipe("copper", [shell + Vector3.UP * 4.3, shell + Vector3.UP * .5, shell + Vector3.UP * .42 + turn * Vector3(.02, 0, .5 * side)], .075, 8)
		for y: float in [.9, 2.1, 3.3]:
			f.rod("brass", shell + Vector3.UP * (y - .045), shell + Vector3.UP * (y + .045), .11, 8)
	# Sight glass and maker's plate on the side the walk passes.
	for side: float in [-1.0, 1.0]:
		var face := BOILER + Vector3(side * (R + .09), 0, 0)
		f.box("brass", face + Vector3.UP * 1.86, Vector3(.05, .34, .62))
		f.box("plate", face + Vector3(side * .028, 1.86, 0), Vector3(.01, .24, .52), Basis.IDENTITY, Color(.45, .42, .4))
		for y: float in [2.75, 3.25]:
			f.rod("brass", face + Vector3(0, y, 0), face + Vector3(side * .16, y, 0), .05, 8)
		f.rod("ice", face + Vector3(side * .12, 2.78, 0), face + Vector3(side * .12, 3.22, 0), .028, 6)
	# Firebox front: angle iron, rivets and strap hinges.
	for side: float in [-1.0, 1.0]:
		f.box("plate", Vector3(side * 1.74, 1.3, -11.42), Vector3(.2, 2.6, .1))
		for y in 9:
			f.rivet("plate", Vector3(side * 1.74, .2 + y * .28, -11.37), Vector3.BACK, .04)
		for y: float in [.55, 1.65]:
			f.box("plate", Vector3(side * 1.22, y, -11.3), Vector3(.62, .1, .06))
			f.rivet("plate", Vector3(side * 1.05, y, -11.27), Vector3.BACK, .032)
			f.rivet("plate", Vector3(side * 1.4, y, -11.27), Vector3.BACK, .032)
	f.box("plate", Vector3(0, 2.52, -11.42), Vector3(3.6, .18, .12))
	f.box("plate", Vector3(0, .07, -11.3), Vector3(3.5, .14, .5))
	# Wagon sides: ribs and rivet lines under the glass, cross ribs over the roof.
	for side: float in [-1.0, 1.0]:
		var x := side * 5.5
		f.box("plate", Vector3(x - side * .03, 1.06, -16), Vector3(.1, .1, 23.4))
		f.box("plate", Vector3(x - side * .02, .12, -16), Vector3(.08, .24, 23.4))
		for i in 10:
			var z := -5.2 - i * 2.4
			f.box("plate", Vector3(x - side * .03, .58, z), Vector3(.07, 1.0, .16))
			for y: float in [.34, .62, .9]:
				f.rivet("plate", Vector3(x - side * .065, y, z), Vector3(-side, 0, 0), .03)
			f.rod("plate", Vector3(x, 4.35, z), Vector3(x - side * 1.1, 4.97, z), .055, 6)
	for i in 10:
		f.box("plate", Vector3(0, 4.93, -5.2 - i * 2.4), Vector3(11, .16, .14))
	# Joists and brackets under the decks.
	for side: float in [-1.0, 1.0]:
		for i in 7:
			var z := -12.6 - i * 2.0
			f.box("timber", Vector3(side * 4.7, 2.29, z), Vector3(2.5, .16, .14), Basis.IDENTITY, Color(.7, .66, .64))
			f.rod("plate", Vector3(side * 5.48, 1.75, z), Vector3(side * 4.75, 2.24, z), .035, 6)
		f.box("plate", Vector3(side * 3.42, 2.5, -18.5), Vector3(.05, .34, 13.0))
	# Spilled coal, shovels, a barrow of ash.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1361
	for heap: Vector3 in [Vector3(-3.1, 1.0, -18.0), Vector3(3.4, 1.2, -23.0), Vector3(1.85, 0, -12.4), Vector3(-1.85, 0, -12.4)]:
		for i in 26:
			var spread := absf(rng.randfn(0, .2))
			var way := Vector2.from_angle(rng.randf() * TAU) * minf(spread, .46)
			var tall := maxf(.02, .2 - spread * .42)
			f.box("coal", heap + Vector3(way.x, tall * rng.randf(), way.y), Vector3.ONE * rng.randf_range(.07, .15), Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU))
	for side: float in [-1.0, 1.0]:
		f.rod("timber", Vector3(side * 1.98, .1, -11.55), Vector3(side * 2.02, 1.35, -11.75), .02, 6)
		f.box("plate", Vector3(side * 1.98, .17, -11.53), Vector3(.24, .32, .03), Basis(Vector3.RIGHT, -.14))
	m.coal = StandardMaterial3D.new()
	m.coal.albedo_color = Color("16171b")
	m.coal.roughness = .5
	f.build(root, m, "wagon", false, 50.0)
	# Bulkhead lamps under the walkways, where it was darkest.
	for side: float in [-1.0, 1.0]:
		L.cylinder(root, "bulkhead_lamp", Vector3(side * 5.51, 1.95, -19.4), .09, .26, _glow())
		var light := OmniLight3D.new()
		light.position = Vector3(side * 5.0, 1.9, -19.4)
		light.light_color = Color("ffb26a")
		light.light_energy = 2.2
		light.omni_range = 8.0
		light.shadow_enabled = false
		root.add_child(light)


static func _glow() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffbc65")
	mat.emission_enabled = true
	mat.emission = Color("ffbc65")
	mat.emission_energy_multiplier = 2.2
	return mat


static func _couplings(root: Node3D, m: Dictionary, door: Node3D) -> void:
	var f := Fittings.new()
	for z: float in [-2.0, -30.0]:
		for side: float in [-1.0, 1.0]:
			for i in 3:
				f.box("timber", Vector3(side * 2.33, .72, z - 1.3 + i * 1.3), Vector3(.04, 1.0, 1.0), Basis.IDENTITY, Color(.78, .74, .72))
		# Tread plates over the gap.
		for i in 9:
			f.box("iron", Vector3(0, .012, z - 1.76 + i * .44), Vector3(4.7, .024, .09))
	f.build(root, m, "coupling", false, 40.0)
	# The steam lock: straps, rivets and a wheel. They hang on the door and vanish with it.
	f = Fittings.new()
	for x: float in [-2.36, 0.0, 2.36]:
		f.box("iron", Vector3(x, 0, .16), Vector3(.24, 4.2, .06))
		for i in 11:
			f.rivet("iron", Vector3(x, -1.95 + i * .39, .19), Vector3.BACK, .04)
	for y: float in [-1.95, -.75, .75, 1.95]:
		f.box("iron", Vector3(0, y, .155), Vector3(4.9, .22, .05))
		for i in 6:
			for side: float in [-1.0, 1.0]:
				f.rivet("iron", Vector3(side * (.35 + i * .35), y, .18), Vector3.BACK, .036)
	var hub := Vector3(0, -.95, .3)
	for i in 14:
		var a := Vector3(cos(TAU * i / 14), sin(TAU * i / 14), 0) * .4
		var b := Vector3(cos(TAU * (i + 1) / 14), sin(TAU * (i + 1) / 14), 0) * .4
		f.rod("brass", hub + a, hub + b, .035, 6)
		if i % 7 in [0, 2, 5]:
			f.rod("brass", hub, hub + a, .025, 5)
	f.rod("iron", hub - Vector3(0, 0, .18), hub + Vector3(0, 0, .05), .07, 8)
	f.build(door, m, "lock")


## Hanging cloth in soft pleats, the size of the panel it replaces.
static func pleats(size: Vector2, folds := 7) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := folds * 6
	var rows := 4
	for i in steps:
		for k in rows:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var u := float(i + c.x) / steps
				var v := float(k + c.y) / rows
				var deep := lerpf(.075, .035, v)
				var turn := u * folds * TAU + sin(v * 3.0 + u * 5.0) * .5
				surface.set_normal(Vector3(-cos(turn) * deep * folds * TAU / size.x, 0, 1).normalized())
				surface.set_uv(Vector2(u, 1.0 - v))
				surface.add_vertex(Vector3((u - .5) * size.x, (v - .5) * size.y, sin(turn) * deep))
	return surface.commit()
