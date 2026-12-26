extends RefCounted

## Stonework, type cases and foliage for the Register. Nothing here collides:
## it all sits against walls that already do, or above reach.
const L = preload("res://scripts/level_builder.gd")
const Foliage = preload("res://scripts/foliage.gd")
const FACE := 21.0
const HALL_WARM := Color("ff9a58")


static func build(game, root: Node3D) -> void:
	_hall(game, root)
	_garden(root, game.mats)


## Pale leaves for the pear walk.
static func leaves() -> ShaderMaterial:
	return Foliage.material(Color("a9c0da"), Color("3f4f78"), 0.05, 0.05)


## One pear, turned on a lathe. Its foot is at the origin.
static func pear() -> ArrayMesh:
	var profile := [Vector2(0, 0), Vector2(.10, .015), Vector2(.155, .08), Vector2(.165, .15), Vector2(.13, .23), Vector2(.075, .31), Vector2(.05, .37), Vector2(.015, .40), Vector2(.012, .47), Vector2(0, .47)]
	return _lathe(profile, 12)


static func _lathe(profile: Array, sides: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0)
	for i in profile.size() - 1:
		var low: Vector2 = profile[i]
		var high: Vector2 = profile[i + 1]
		for j in sides:
			var a := Vector3(sin(TAU * j / sides), 0, cos(TAU * j / sides))
			var b := Vector3(sin(TAU * (j + 1) / sides), 0, cos(TAU * (j + 1) / sides))
			var ring := [a * low.x + Vector3.UP * low.y, b * low.x + Vector3.UP * low.y, b * high.x + Vector3.UP * high.y, a * high.x + Vector3.UP * high.y]
			for k in [0, 2, 1, 0, 3, 2]:
				surface.add_vertex(ring[k])
	surface.generate_normals()
	surface.index()
	return surface.commit()


## Runs along a wall. `at` is distance along it, `up` is height, `out` is distance from its face.
static func _spot(wall: String, at: float, up: float, out: float) -> Transform3D:
	match wall:
		"south":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(at, up, FACE - out))
		"north":
			return Transform3D(Basis.IDENTITY, Vector3(at, up, -FACE + out))
	return Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(FACE - out, up, at))


static func _hall(game, root: Node3D) -> void:
	var m: Dictionary = game.mats
	var stone: Array[Transform3D] = []
	var brass: Array[Transform3D] = []
	var frame: Array[Transform3D] = []
	var sorts: Array[Transform3D] = []
	var panes: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 6106
	for wall: String in ["south", "north", "east"]:
		for side: float in [-1.0, 1.0]:
			var add := func(list: Array[Transform3D], at: float, up: float, out: float, size: Vector3) -> void:
				list.append(_spot(wall, at * side, up, out) * Transform3D(Basis.from_scale(size)))
			# A battered foot, a string course under the windows and a cornice.
			add.call(stone, 13.4, .45, .11, Vector3(16.8, .9, .22))
			add.call(stone, 13.4, 6.95, .12, Vector3(16.8, .34, .24))
			add.call(brass, 13.4, 7.18, .10, Vector3(16.8, .09, .20))
			add.call(stone, 13.4, 13.3, .22, Vector3(16.8, .62, .44))
			for at: float in [5.6, 10.7, 16.3, 21.1]:
				if wall == "north" and at < 10.0:
					add.call(stone, at, 10.0, .16, Vector3(.95, 6.1, .32))
					continue
				add.call(stone, at, 6.7, .16, Vector3(.95, 13.2, .32))
				add.call(stone, at, 1.0, .20, Vector3(1.25, 2.0, .40))
				add.call(brass, at, 12.75, .20, Vector3(1.15, .22, .42))
			# Lancets look onto the furnace yard.
			for at: float in [8.15, 13.5, 18.7]:
				for half: float in [-.62, .62]:
					add.call(panes, at + half, 9.6, .03, Vector3(.82, 3.7, .05))
					for bar: float in [8.6, 9.6, 10.6]:
						add.call(frame, at + half, bar, .07, Vector3(.86, .06, .06))
				for post: float in [-1.12, 0.0, 1.12]:
					add.call(frame, at + post, 9.7, .10, Vector3(.13, 4.2, .16))
				add.call(stone, at, 7.62, .16, Vector3(2.6, .20, .34))
				add.call(stone, at, 11.72, .14, Vector3(2.6, .34, .30))
			# Racks of loose type fill the bays that no chute or press needs.
			for at: float in [13.5, 18.7]:
				if wall == "north" and at < 15.0 or wall == "east" and side > 0:
					continue
				add.call(frame, at, 3.5, .10, Vector3(3.5, 3.9, .16))
				for row in 6:
					add.call(brass, at, 1.75 + row * .62, .24, Vector3(3.4, .05, .20))
					for j in 11:
						if rng.randf() < .16:
							continue
						var tall := rng.randf_range(.30, .48)
						add.call(sorts, at - 1.5 + j * .30, 1.79 + row * .62 + tall * .5, .24, Vector3(.21, tall, .15))
	# Dark ribs under the high crane beams pick up the furnace light.
	var block := BoxMesh.new()
	L.instances(root, "hall_stonework", block, m.stone, stone)
	L.instances(root, "hall_brasswork", block, m.brass, brass)
	L.instances(root, "hall_window_bars", block, m.iron, frame).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lead := StandardMaterial3D.new()
	lead.albedo_color = Color("8d8a86")
	lead.metallic = .75
	lead.roughness = .46
	L.instances(root, "hall_type", block, lead, sorts).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var furnace := StandardMaterial3D.new()
	furnace.albedo_color = Color("5a1c0e")
	furnace.emission_enabled = true
	furnace.emission = Color("ff6a2a")
	furnace.emission_energy_multiplier = .85
	L.instances(root, "hall_panes", block, furnace, panes).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for at: Vector3 in [Vector3(-13.5, 5, 18.2), Vector3(13.5, 5, 18.2), Vector3(18.2, 5, 14.5), Vector3(18.2, 5, -15.5), Vector3(-13.5, 6, -17.8)]:
		var wash: OmniLight3D = game._light(at, HALL_WARM, 2.3, 9.0)
		wash.light_specular = .3
		wash.light_volumetric_fog_energy = .2


static func _garden(root: Node3D, m: Dictionary) -> void:
	var rims: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	var ribs: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		caps.append(Transform3D(Basis.from_scale(Vector3(.62, .16, 21)), Vector3(9.8 * side, 14.86, 49.5)))
		caps.append(Transform3D(Basis.from_scale(Vector3(.52, .5, 21)), Vector3(9.72 * side, 12.25, 49.5)))
		for i in 6:
			ribs.append(Transform3D(Basis.from_scale(Vector3(.62, 2.8, .72)), Vector3(9.75 * side, 13.4, 40.2 + i * 3.9)))
		for i in 4:
			rims.append(Transform3D(Basis.IDENTITY, Vector3(side * 6, 12.70, 42 + i * 4.4)))
	var block := BoxMesh.new()
	L.instances(root, "garden_copings", block, m.stone, caps)
	L.instances(root, "garden_piers", block, m.stone, ribs)
	var rim := TorusMesh.new()
	rim.inner_radius = 1.32
	rim.outer_radius = 1.56
	rim.rings = 28
	rim.ring_segments = 8
	L.instances(root, "planter_rims", rim, m.stone, rims)
	var soil := CylinderMesh.new()
	soil.top_radius = 1.34
	soil.bottom_radius = 1.34
	soil.height = .05
	soil.radial_segments = 20
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color("2a211d")
	earth.roughness = 1.0
	L.instances(root, "planter_soil", soil, earth, rims)
	# Trimmed ferns round each trunk, and a few leaves blown onto the flags.
	var tufts: Array[Transform3D] = []
	var fallen: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 6107
	for bed in rims:
		for j in 6:
			var turn := TAU * j / 6.0 + rng.randf() * .5
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(.26, .42)), bed.origin + Vector3(cos(turn), .10, sin(turn)) * Vector3(.95, 1, .95)))
		for j in 9:
			var turn := rng.randf() * TAU
			fallen.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(.12, .22)), Vector3(bed.origin.x + cos(turn) * rng.randf_range(1.7, 3.0), 12.018, bed.origin.z + sin(turn) * rng.randf_range(1.7, 2.6))))
	L.instances(root, "planter_ferns", Foliage.crown(18), Foliage.material(Color("6f94a6"), Color("26384c"), .03), tufts).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var card := PlaneMesh.new()
	card.size = Vector2.ONE
	L.instances(root, "fallen_leaves", card, Foliage.material(Color("8fa4c2"), Color("8fa4c2"), 0.0), fallen).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
