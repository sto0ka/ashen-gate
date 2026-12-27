extends RefCounted
const L = preload("res://scripts/level_builder.gd")
const Sign = preload("res://scripts/chapters/hollow_skyline.gd")
const Signs = preload("res://scripts/signs.gd")


static func glow(tint: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy
	return mat


static func beam(root: Node3D, a: Vector3, b: Vector3, width: float, m: Material):
	var node := L.cylinder(root, "span", (a + b) * .5, width, a.distance_to(b), m, false, 6)
	node.quaternion = Quaternion(Vector3.UP, a.direction_to(b))


static func build(game, root: Node3D, r: Dictionary):
	var m: Dictionary = game.mats
	var soil := ShaderMaterial.new()
	soil.shader = preload("res://shaders/reach_soil.gdshader")
	L.slab(root, "marsh", Rect2(-53, -66, 106, 122), 0, soil)
	r.lamps = []
	r.amber = glow(Color("ff9e44"), 3.6)
	r.blue = glow(Color("89f8ff"), 2.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4873
	for side in [-1, 1]:
		for i in 20:
			var h := rng.randf_range(3.7, 5.1)
			var p := Vector3(side * 52.6, h * .5, -62 + i * 6)
			var q := Vector3(-50 + i * 5.25, h * .5, 55 if side > 0 else -65)
			L.box(root, "dyke", p, Vector3(1.25, h, 6.05), m.stone)
			L.box(root, "dyke", q, Vector3(5.3, h, 1.3), m.stone)
			for pt in [p, q]:
				L.cylinder(root, "stake", pt + Vector3.UP * h * .5, .15, 3, m.timber, true, 7)
				L.cylinder(root, "band", pt + Vector3.UP * (h * .5 + 1), .18, .23, m.brass)
	for i in 9:
		var a := Vector3(-6.5 + sin(i) * 1.3, 0, 45 - i * 9)
		L.cylinder(root, "post", a + Vector3.UP * 4, .18, 8, m.timber, true, 8)
		L.box(root, "crossarm", a + Vector3.UP * 7.55, Vector3(3, .22, .23), m.timber, false)
		for side in [-1, 1]:
			var start := a + Vector3(side * 1.24, 7.85, 0)
			L.cylinder(root, "insulator", start, .14, .52, m.brass)
			if i == 8:
				continue
			var last := start
			for k in range(1, 7):
				var f := k / 6.
				var next := start + Vector3((sin(i + 1) - sin(i)) * 1.3 * f, -1.1 * sin(PI * f), -9 * f)
				beam(root, last, next, .035, m.iron)
				last = next
		var lamp := L.cylinder(root, "trail", a + Vector3.UP * 1.7, .19, .24, r.blue)
		r.lamps.append(lamp)
		lamp.visible = false
	for p in [
		Vector3(-4, 0, 41), Vector3(5, 0, 4), Vector3(-29, 0, 24), Vector3(31, 0, 29), Vector3(-32, 0, -28)
	]:
		var h := Node3D.new()
		root.add_child(h)
		h.position = p
		for x in [-3.1, 3.1]:
			for z in [-2.65, 2.65]:
				L.box(h, "prop", Vector3(x, 1.7, z), Vector3(.22, 3.4, .22), m.timber)
				beam(h, Vector3(x, 2.1, z), Vector3(x * .6, 3.4, z), .105, m.timber)
		L.box(h, "shelter", Vector3(0, 3.52, 0), Vector3(7.6, .26, 6.4), m.iron)
		for i in range(-7, 8):
			L.box(h, "seam", Vector3(i * .5, 3.66, 0), Vector3(.07, .09, 6.4), m.copper, false)
		L.box(h, "windbreak", Vector3(-3.1, 1.2, 0), Vector3(.14, 2.4, 5.4), m.timber)
		L.cylinder(h, "watch_light", Vector3(0, 2.9, 0), .17, .49, r.amber)
		game._light(p + Vector3.UP * 2.6, Color("ffab55"), 6, 9)
	L.archway(root, "tow_path", Vector3(0, 0, 52.6), 5, 4, 1.5, m.basalt, m.brass)
	L.box(root, "grille", Vector3(0, 2, 53.3), Vector3(5, 4, .3), m.iron)
	Signs.board(Sign.sign(root, Vector3(0, 4.45, 51.54), "↓   THE LONG RELAY"), PI, m)
	L.cylinder(root, "brazier", Vector3(-3, .28, 40), .67, .56, m.iron, true, 12)
	for i in 13:
		var a := i * 2.4
		var coal := L.box(
			root,
			"coal",
			Vector3(-3 + .43 * sin(a), .6, 40 + .43 * cos(a)),
			Vector3(.25, rng.randf_range(.14, .42), .28),
			r.amber,
			false
		)
		coal.rotation = Vector3(a * .4, a, .28)
	game._light(Vector3(-3, 1, 40), Color("fc772e"), 5, 7)
	L.box(root, "log", Vector3(-3, .86, 41.8), Vector3(2.3, .13, .64), m.timber)
	for x: float in [-3.85, -2.15]:
		L.cylinder(root, "log_foot", Vector3(x, .4, 41.8), .17, .8, m.timber, false, 8)
	L.box(root, "book", Vector3(-3, .96, 41.8), Vector3(.62, .08, .43), m.brass, false)
	Signs.board(Sign.sign(root, Vector3(-3, 1.65, 42.22), "THE WATCH FIRE"), PI, m, {"both": true, "post": 1.65})
	game._pickup(Vector3(2, .65, 42), "flask", "reach_first")
	game._pickup(Vector3(4, .65, 4), "mana", "reach_crossing")
	_growth(root, rng, m)


static func _growth(root: Node3D, rng: RandomNumberGenerator, m: Dictionary):
	const Foliage = preload("res://scripts/foliage.gd")
	var snags := {}
	for i in 126:
		var base := Vector3(rng.randf_range(-47, 47), -.3, rng.randf_range(-60, 50))
		if absf(base.x) < 10 or (base.z < 23 and base.z > -32) or (base.z < -32 and absf(base.x) < 28):
			continue
		if absf(base.x + 32) < 3 and absf(base.z - 24) < 5:
			continue
		var top := base + Vector3(rng.randf_range(-1, 1), rng.randf_range(5, 11), .4)
		var tall := base.distance_to(top) * 1.15
		var shape := i % 4
		if not snags.has(shape):
			snags[shape] = [] as Array[Transform3D]
		var lean := Basis(Quaternion(Vector3.UP, base.direction_to(top))) * Basis(Vector3.UP, i * 2.4)
		snags[shape].append(Transform3D(lean.scaled(Vector3.ONE * tall), base + Vector3.UP * .3))
		var trunk := L.cylinder(root, "stump", base + Vector3.UP * 1.5, .22, 3, m.timber, true)
		trunk.get_child(0).visible = false
	for shape: int in snags:
		L.instances(root, "snags", Foliage.snag(shape), m.timber, snags[shape])
	# Rough marsh grass in squares, so only the near ones are drawn.
	var squares := {}
	for i in 9000:
		var x := rng.randf_range(-51, 51)
		var z := rng.randf_range(-64, 54)
		var height := rng.randf_range(.3, .92)
		var path := (
			absf(x + 2 * sin(z * .124)) < 3
			or absf(z - 10 + 3 * sin(x * .15)) < 3
			or (x > 16 and z < 20 and z > -26)
			or (z < -33 and absf(x) < 25)
		)
		if path:
			# A few low blades between the ruts.
			if i % 3:
				continue
			height *= .22
		# It grows in drifts, with open mud between them.
		elif sin(x * .31 + 2.0) * cos(z * .27) + sin(x * .11 - z * .14) * .6 < rng.randf_range(-1.1, .15):
			continue
		var square := Vector2i(floori(x / 17.0), floori(z / 17.0))
		if not squares.has(square):
			squares[square] = [] as Array[Transform3D]
		var spread := .9 if path else rng.randf_range(1.0, 1.5)
		squares[square].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(spread, height, spread)), Vector3(x, 0, z)))
	var straw := Foliage.reed_material()
	straw.set_shader_parameter("stalk", Color("30351d"))
	straw.set_shader_parameter("blade", Color("8b8048"))
	straw.set_shader_parameter("plume", Color("a08f68"))
	for square: Vector2i in squares:
		var batch := L.instances(root, "marsh_grass", Foliage.reed_clump(1, 9, 2), straw, squares[square])
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visibility_range_end = 48.0
