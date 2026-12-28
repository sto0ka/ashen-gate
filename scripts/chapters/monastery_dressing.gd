extends RefCounted

## Bonaval's own finish: real courses on the church, barrel tiles, leaded glass, a furnished
## nave, a planted cloister and an orchard with grass and cypresses. Nothing here collides.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")
const Foliage = preload("res://scripts/foliage.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const Skins = preload("res://scripts/chapters/flesh_dressing.gd")
const Peaks = preload("res://scripts/chapters/expedition_dressing.gd")

const PIERS := [-19.8, -14.6, -9.4]


static func stone(church: MeshInstance3D) -> void:
	var looks := {
		"ashlar": Surfaces.whole("stone", Color("d8bf9f")), "ashlarRuins": Surfaces.whole("dark", Color("c0ab90")),
		"ashlarNorthMossy": Surfaces.whole("dark", Color("8b9784")), "ashlarSouthWeathered": Surfaces.whole("stone", Color("d3ab86")),
		"flagstone": Surfaces.whole("floor", Color("b5a590"), .30),
	}
	looks.roofTile = ShaderMaterial.new()
	looks.roofTile.shader = preload("res://shaders/bonaval_tiles.gdshader")
	looks.glass = ShaderMaterial.new()
	looks.glass.shader = preload("res://shaders/bonaval_glass.gdshader")
	# The old cones over the cloister's trees make way for real crowns.
	var gone := Shader.new()
	gone.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nvoid fragment() { discard; }"
	looks["2b4024"] = ShaderMaterial.new()
	looks["2b4024"].shader = gone
	for i in church.mesh.get_surface_count():
		var key: String = church.mesh.surface_get_name(i)
		if looks.has(key):
			church.set_surface_override_material(i, looks[key])


static func turf() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("8c8a5e")
	mat.albedo_texture = Skins._noise(0, .03, 6, [[0.0, "4a4a31"], [.4, "555a36"], [.65, "616840"], [1.0, "737748"]])
	mat.normal_enabled = true
	mat.normal_texture = Skins._noise(0, .09, 4, [], 2.2)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * .16
	mat.roughness = .96
	return mat


static func cypress(root: Node3D, foot: Vector3, tall: float, leaf: ShaderMaterial) -> void:
	for i in 2:
		var crown := MeshInstance3D.new()
		crown.name = "cypress_crown"
		crown.mesh = Foliage.crown(130, .62)
		crown.material_override = leaf
		crown.position = foot + Vector3.UP * (tall * (.42 if i == 0 else .72) + 1.0)
		crown.scale = Vector3(1.15, tall * .46, 1.15) if i == 0 else Vector3(.72, tall * .40, .72)
		crown.rotation.y = foot.z * 1.3 + i
		root.add_child(crown)


static func hill(root: Node3D, middle: Vector3, tall: float, mat: Material) -> void:
	Peaks.peak(root, middle, 17.0, tall, mat)


static func build(game, root: Node3D) -> void:
	var gm: Dictionary = game.mats
	var kit := gm.duplicate()
	kit.paint = Fittings.paint()
	for spec: Array in [["warm", gm.timber], ["ashlar", gm.stone]]:
		kit[spec[0]] = spec[1].duplicate()
		kit[spec[0]].vertex_color_use_as_albedo = true
	kit.lit = StandardMaterial3D.new()
	kit.lit.albedo_color = Color("ffd9a0")
	kit.lit.emission_enabled = true
	kit.lit.emission = Color("ffb25a")
	kit.lit.emission_energy_multiplier = 2.2
	# The refectory's end wall stopped at the eaves and let the sky in.
	var gable := MeshInstance3D.new()
	gable.name = "refectory_gable"
	gable.mesh = PrismMesh.new()
	gable.mesh.size = Vector3(8.9, 2.16, .42)
	gable.material_override = Surfaces.whole("stone", Color("d8bf9f"))
	gable.position = Vector3(0, 8.66, -26.68)
	root.add_child(gable)
	_nave(root, kit)
	_grounds(root, kit)
	_bells(root, kit)


## An iron crown of candles on a chain.
static func _corona(f: Fittings, at: Vector3, wide: float, top: float) -> void:
	f.rod("iron", at + Vector3.UP * wide * .8, Vector3(at.x, top, at.z), .022, 5)
	f.hoop("iron", at, wide, .13, .035, 20)
	f.hoop("brass", at + Vector3.UP * .08, wide + .02, .03, .03, 20)
	for i in 8:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
		if i % 2 == 0:
			f.rod("iron", at + way * wide, at + Vector3.UP * wide * .8, .014, 4)
		f.rod("iron", at + way * wide + Vector3.UP * .07, at + way * wide + Vector3.UP * .11, .075, 7)
		f.rod("paint", at + way * wide + Vector3.UP * .1, at + way * wide + Vector3.UP * (.27 + .05 * (i % 3)), .03, 6, Color("e6d8b8"))
		f.rod("lit", at + way * wide + Vector3.UP * (.28 + .05 * (i % 3)), at + way * wide + Vector3.UP * (.39 + .05 * (i % 3)), .022, 5, Color.WHITE, .003)


static func _nave(root: Node3D, kit: Dictionary) -> void:
	var f := Fittings.new()
	# Every warm light in the nave now has something burning under it.
	for at: Vector3 in [Vector3(-23, 5, 0), Vector3(-16, 5, 0), Vector3(-7, 5, 0), Vector3(0, 5, 8), Vector3(0, 5, -6)]:
		_corona(f, at, .95, 11.6)
	for side: float in [-1.0, 1.0]:
		for x: float in PIERS:
			# A pricket stand on the aisle side of each pier.
			var foot := Vector3(x + .55, 0, side * 5.35)
			for k in 3:
				var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 3.0)
				f.rod("iron", foot + way * .24, foot + Vector3.UP * .2, .022, 4)
			f.rod("iron", foot + Vector3.UP * .16, foot + Vector3.UP * 1.05, .025, 5)
			f.rod("iron", foot + Vector3.UP * 1.05, foot + Vector3.UP * 1.08, .24, 10)
			for k in 7:
				var spot := foot + Vector3.UP * 1.08 + (Vector3.RIGHT * .17).rotated(Vector3.UP, TAU * k / 6.0) * (0.0 if k == 6 else 1.0)
				var tall := .07 + .035 * ((k * 5 + int(x)) % 5)
				f.rod("paint", spot, spot + Vector3.UP * tall, .022, 5, Color("e2d3b2"))
				if (k * 3 + int(x)) % 4:
					f.rod("lit", spot + Vector3.UP * (tall + .01), spot + Vector3.UP * (tall + .075), .014, 4, Color.WHITE, .002)
			# Cloth on the nave face, above head height.
			var cloth := root.get_child_count()
			L.vestment(root, Vector3(x, 4.7, side * 3.22), Vector2(.86, 2.3), Color("27395c") if side < 0 else Color("6b2a24"))
			(root.get_child(cloth) as Node3D).rotation.y = PI if side > 0 else 0.0
			f.rod("iron", Vector3(x - .5, 5.88, side * 3.22), Vector3(x + .5, 5.88, side * 3.22), .022, 5)
		# Choir stalls. The seats, high backs and reading desks are part of the church mesh.
		var oak := Color(.57, .44, .34)
		f.box("warm", Vector3(-10, 1.96, side * 3.44), Vector3(8.3, .1, .4), Basis.IDENTITY, oak)
		f.box("warm", Vector3(-10, 1.24, side * 3.36), Vector3(8.2, 1.38, .13), Basis.IDENTITY, Color(.76, .63, .5))
		f.box("warm", Vector3(-10, .93, side * 2.33), Vector3(7.92, .07, .46), Basis.IDENTITY, oak)
		for y: float in [.12, .8]:
			f.box("warm", Vector3(-10, y, side * 2.13), Vector3(7.84, .09, .08), Basis.IDENTITY, oak)
		for i in 10:
			var x := -13.86 + i * .86
			f.box("warm", Vector3(x, .47, side * 2.11), Vector3(.08, .89, .1), Basis.IDENTITY, oak)
			f.box("warm", Vector3(x, 1.24, side * 3.3), Vector3(.09, 1.38, .12), Basis.IDENTITY, oak)
			f.box("warm", Vector3(x, .75, side * 3.11), Vector3(.08, .4, .58), Basis.IDENTITY, oak)
			f.rod("warm", Vector3(x, .96, side * 3.4), Vector3(x, .96, side * 2.79), .06, 8, oak)
	# Tombs of the people the town was proud of, shallow against the south aisle.
	for x: float in [-19.8, -14.6, -9.4]:
		var at := Vector3(x, 0, 8.95)
		f.box("ashlar", at + Vector3(0, .42, -.12), Vector3(2.1, .84, .46), Basis.IDENTITY, Color(.86, .78, .68))
		f.box("ashlar", at + Vector3(0, .88, -.14), Vector3(2.26, .1, .56), Basis.IDENTITY, Color(.95, .87, .77))
		for k in 5:
			f.box("ashlar", at + Vector3(-.8 + k * .4, .42, -.365), Vector3(.26, .52, .03), Basis.IDENTITY, Color(.62, .55, .48))
		f.rod("ashlar", at + Vector3(-.78, 1.02, -.16), at + Vector3(.5, 1.02, -.16), .17, 9, Color(.92, .84, .75), .13)
		f.rod("ashlar", at + Vector3(.56, 1.06, -.16), at + Vector3(.82, 1.06, -.16), .12, 9, Color(.92, .84, .75), .1)
	# Worn grave slabs let into the floor.
	for i in 14:
		var x := -22.0 + (i % 7) * 2.6
		var z := -6.8 if i < 7 else 6.6
		if i % 5 == 4:
			continue
		f.box("ashlar", Vector3(x, .004, z), Vector3(.86, .012, 1.9), Basis(Vector3.UP, .02 * (i % 3 - 1)), Color(.52, .48, .44))
		f.box("paint", Vector3(x, .0105, z - .2), Vector3(.05, .004, 1.1), Basis.IDENTITY, Color("2c2622"))
		f.box("paint", Vector3(x, .0105, z - .42), Vector3(.42, .004, .05), Basis.IDENTITY, Color("2c2622"))
	# Trestle benches along the refectory wall, bread and a jug on the table.
	for z: float in [-23.25, -21.15]:
		f.box("warm", Vector3(-1, .44, z), Vector3(2.2, .06, .3), Basis.IDENTITY, Color(.72, .6, .5))
		for x: float in [-1.8, -.2]:
			f.box("warm", Vector3(x, .21, z), Vector3(.08, .42, .26), Basis.IDENTITY, Color(.6, .5, .42))
	f.rod("paint", Vector3(-1.05, .9, -22.25), Vector3(-1.05, 1.0, -22.25), .15, 9, Color("8a5a30"), .09)
	f.rod("paint", Vector3(-.55, .9, -22.0), Vector3(-.55, 1.08, -22.0), .085, 9, Color("5b4334"), .1)
	f.rod("paint", Vector3(-.55, 1.08, -22.0), Vector3(-.55, 1.2, -22.0), .1, 9, Color("5b4334"), .045)
	f.build(root, kit, "bonaval_nave", false, 48.0)
	# The runner up the nave to the crossing.
	var runner := MeshInstance3D.new()
	runner.name = "nave_runner"
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(1.7, 25.0)
	runner.mesh = sheet
	var weave := ShaderMaterial.new()
	weave.shader = preload("res://shaders/weave.gdshader")
	weave.set_shader_parameter("half_size", Vector2(.85, 12.5))
	weave.set_shader_parameter("ground", Color("3c1a19"))
	weave.set_shader_parameter("border", Color("161d2c"))
	weave.set_shader_parameter("thread", Color("80613c"))
	runner.material_override = weave
	runner.rotation.y = PI * .5
	runner.position = Vector3(-10.6, .014, 0)
	runner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(runner)
	var cloth := runner.duplicate() as MeshInstance3D
	cloth.name = "altar_carpet"
	cloth.mesh = PlaneMesh.new()
	cloth.mesh.size = Vector2(3.4, 4.6)
	cloth.material_override = weave.duplicate()
	cloth.material_override.set_shader_parameter("half_size", Vector2(1.7, 2.3))
	cloth.material_override.set_shader_parameter("ground", Color("1c2740"))
	cloth.material_override.set_shader_parameter("border", Color("34171a"))
	cloth.position = Vector3(7.5, .352, 0)
	root.add_child(cloth)


static func _grounds(root: Node3D, kit: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1221
	var f := Fittings.new()
	# Tufts everywhere the mower never went.
	var plots := {}
	for i in 2600:
		var p := Vector3(rng.randf_range(-35.5, 27), 0, rng.randf_range(-34, 31))
		var inside := p.x > -26.8 and p.x < 15.4 and p.z > -27.8 and p.z < 14.6 and not (p.x < -9.2 and p.z > 11.0)
		var garth := p.x > -19.6 and p.x < -8.8 and p.z > -23.0 and p.z < -13.2
		if (inside and not garth) or absf(p.x) < 2.0 and p.z > 13.0 or Vector2(p.x - 23, p.z - 31).length() < 6.0:
			continue
		var plot := Vector2i(floori(p.x / 16.0), floori(p.z / 16.0))
		if not plots.has(plot):
			var none: Array[Transform3D] = []
			plots[plot] = none
		var size := rng.randf_range(.22, .6)
		plots[plot].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size * 1.3, size, size * 1.3)), p - Vector3.UP * .03))
	var blades := Foliage.reed_material()
	blades.set_shader_parameter("stalk", Color("3d4524"))
	blades.set_shader_parameter("blade", Color("77804a"))
	for plot: Vector2i in plots:
		var batch := L.instances(root, "tufts", Foliage.reed_clump(0, 9, 2), blades, plots[plot])
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visibility_range_end = 38.0
	# Ivy on the weather side: flattened crowns against the stone.
	var ivy: Array[Transform3D] = []
	for spec: Array in [[-3.35, 1.3, 14.32, 1.2, 1.7], [3.5, 2.4, 14.32, 1.0, 2.9], [-23.6, 2.0, 9.85, 1.2, 2.4], [-17.5, 1.1, 9.85, 1.6, 1.3], [-12.2, 1.9, 9.85, 1.3, 2.3], [7.0, 1.8, 9.95, 1.5, 2.2], [8.6, 1.0, 9.95, 1.2, 1.3], [12.6, 1.6, 8.2, 1.0, 2.0]]:
		# It climbs: broad at the foot, thinning to a few runners.
		for k in 22:
			var high := pow(k / 21.0, 1.5)
			var half: float = spec[3] * (1.0 - high * .75)
			var size := lerpf(.52, .26, high) * rng.randf_range(.8, 1.15)
			var spot := Vector3(spec[0] + rng.randf_range(-half, half), .2 + high * spec[4] * 1.9 + rng.randf_range(-.15, .25), spec[2])
			ivy.append(Transform3D(Basis(Vector3.BACK, rng.randf() * TAU) * Basis.from_scale(Vector3(size, size * 1.2, .13)), spot))
	var leaves := L.instances(root, "ivy", Foliage.crown(26, .8), Foliage.material(Color("5f7440"), Color("1d2a18"), .015), ivy)
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Camellias in the cloister, with what has already dropped under them.
	var crown: Array[Transform3D] = []
	for spot: Vector3 in [Vector3(-17.8, 0, -21.2), Vector3(-10.4, 0, -21.2), Vector3(-17.8, 0, -14.8), Vector3(-10.4, 0, -14.8)]:
		f.rod("warm", spot, spot + Vector3(.1, 1.7, .05), .11, 7, Color(.7, .64, .58), .08)
		for k in 4:
			var way := Vector3.RIGHT.rotated(Vector3.UP, k * 1.7 + spot.x)
			f.rod("warm", spot + Vector3(.1, 1.4 + k * .1, .05), spot + way * .9 + Vector3.UP * (2.5 + k * .2), .05, 5, Color(.7, .64, .58), .025)
		for k in 3:
			crown.append(Transform3D(Basis(Vector3.UP, k * 2.0).scaled(Vector3(1.15, 1.0, 1.15) * (1.0 - k * .13)), spot + Vector3(sin(k * 2.1) * .45, 2.5 + k * .62, cos(k * 2.1) * .45)))
		for k in 34:
			var turn := rng.randf() * TAU
			if k < 20:
				# On one of the three crowns just built, seated in its leaves.
				var on: Transform3D = crown[crown.size() - 1 - k % 3]
				var high := rng.randf_range(-.35, .8)
				var out := Vector3(cos(turn) * sqrt(1.0 - high * high), high, sin(turn) * sqrt(1.0 - high * high))
				_bloom(f, on * (out * .84), out, rng.randf_range(.07, .11), rng)
			else:
				_bloom(f, spot + Vector3(cos(turn), .02, sin(turn)) * Vector3(rng.randf_range(.3, 1.9), 1, rng.randf_range(.3, 1.9)), Vector3.UP, rng.randf_range(.06, .1), rng)
	L.instances(root, "camellias", Foliage.crown(64), Foliage.material(Color("4f6b3c"), Color("16241a"), .03), crown)
	# Kerbs and worn edging to the pilgrims' way.
	for side: float in [-1.0, 1.0]:
		for i in 13:
			f.box("ashlar", Vector3(side * 1.78, .02, 15.0 + i * 1.12), Vector3(.24, .16, 1.04), Basis(Vector3.UP, .03 * ((i * 7) % 3 - 1)), Color(.8, .74, .66).darkened(.12 * (i % 3)))
	f.build(root, kit, "bonaval_grounds", false, 60.0)


static func _bloom(f: Fittings, at: Vector3, way: Vector3, wide: float, rng: RandomNumberGenerator) -> void:
	var tint := Color("a52a33").lerp(Color("d98a86"), rng.randf() * .7)
	f.rod("paint", at - way * wide * .15, at + way * wide * .3, wide * .55, 6, tint, wide)
	f.rod("paint", at + way * wide * .28, at + way * wide * .42, wide * .3, 5, Color("e0b45a"), wide * .16)


## The three table bells were stacked drums. They are cast now, and hang from yokes.
static func _bells(root: Node3D, kit: Dictionary) -> void:
	var f := Fittings.new()
	for pos: Vector3 in [Vector3(1.6, 0, -16.6), Vector3(1.6, 0, -20.2), Vector3(1.6, 0, -23.8)]:
		var bell := MeshInstance3D.new()
		bell.name = "table_bell"
		bell.mesh = L.Bells.mesh(.4, .74)
		bell.material_override = kit.brass
		bell.position = pos + Vector3.UP * 1.27
		root.add_child(bell)
		# Face the table and the entrance on the west side of the room.
		for z: float in [-.52, .52]:
			f.box("warm", pos + Vector3(0, 1.28, z), Vector3(.14, .96, .09), Basis.IDENTITY, Color(.72, .6, .5))
		f.box("warm", pos + Vector3(0, 1.72, 0), Vector3(.16, .11, 1.2), Basis.IDENTITY, Color(.76, .64, .54))
		f.rod("ashlar", pos + Vector3.UP * .8, pos + Vector3.UP * .88, .56, 10, Color(.7, .66, .6))
	f.build(root, kit, "bonaval_bells", false, 40.0)
