extends RefCounted
const L = preload("res://scripts/level_builder.gd")
const Road = preload("res://scripts/chapters/reach_procession.gd")
const Art = preload("res://scripts/chapters/reach_terrain.gd")
const Sign = preload("res://scripts/chapters/hollow_skyline.gd")
const Signs = preload("res://scripts/signs.gd")
const PINK := Color("ff197d")
const CYAN := Color("34edff")


static func board(root, pos, words, tint, size := .011, yaw := 0.) -> Label3D:
	var label := Sign.sign(root, pos, words)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.modulate = tint
	label.font_size = 64
	label.pixel_size = size
	label.rotation.y = yaw
	label.outline_size = 5
	return label


static func build(game, root: Node3D, st: Dictionary):
	var m: Dictionary = game.mats
	var road := ShaderMaterial.new()
	road.shader = preload("res://shaders/glass_road.gdshader")
	L.slab(root, "rainstones", Rect2(-60, -58, 120, 106), 0, road)
	var r: Dictionary = {
		"road": road, "lamps": [], "power": 1., "clock": 0., "ads": [], "arc_time": 0., "guards": []
	}
	root.set_meta("parish", r)
	r.arc = Node3D.new()
	root.add_child(r.arc)
	r.pink = Art.glow(PINK, 3.4)
	r.cyan = Art.glow(CYAN, 2.9)
	r.gold = Art.glow(Color("ffb144"), 2.6)
	var win_pink := ShaderMaterial.new()
	win_pink.shader = preload("res://shaders/lit_window.gdshader")
	win_pink.set_shader_parameter("glow", Color("ff5ca8"))
	win_pink.set_shader_parameter("strength", 1.5)
	win_pink.set_shader_parameter("leaded", true)
	var win_cyan := ShaderMaterial.new()
	win_cyan.shader = preload("res://shaders/lit_window.gdshader")
	win_cyan.set_shader_parameter("glow", Color("5ad8ff"))
	win_cyan.set_shader_parameter("strength", 1.45)
	win_cyan.set_shader_parameter("leaded", true)
	r.box = L.box(root, "toll_box", Vector3(0, 4.52, 9), Vector3(.85, 1.04, .65), m.brass, false)
	L.box(r.box, "slot", Vector3(0, .2, .34), Vector3(.66, .12, .04), r.pink, false)
	r.box.visible = not st.get("cache", false)
	Signs.board(
		Sign.sign(r.box, Vector3(0, 0.78, 0.09), "NIGHT TOLLS"),
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.iron, "both": true, "post": 0.26}
	)
	L.box(root, "glass_walk", Vector3(0, 3.8, 9), Vector3(26, .4, 3.4), m.iron)
	L.box(root, "fascia", Vector3(0, 3.82, 10.73), Vector3(26, .1, .08), r.cyan, false)
	var buttresses: Array[Transform3D] = []
	var eaves: Array[Transform3D] = []
	for side in [-1, 1]:
		exchange(game, root, r, side)
		var neon: Material = r.pink if side < 0 else r.cyan
		var tint: Color = PINK if side < 0 else CYAN
		L.box(root, "sidewall", Vector3(59.8 * side, 7, -5), Vector3(.4, 14, 106), m.basalt)
		var z := 47.8 if side > 0 else -57.8
		L.box(root, "endwall", Vector3(0, 7, z), Vector3(120, 14, .4), m.basalt)
		for i in 19:
			var p := Vector3(side * 59.5, 0, -55 + i * 5.5)
			buttresses.append(Transform3D(Basis.from_scale(Vector3(.7, 12, .7)), p + Vector3.UP * 6))
		L.staircase(
			root, "toll_stairs", Vector3(side * 11, 0, 18), Vector3(side * 11, 4, 10.7), 3.2, m.iron, m.brass
		)
		for zz in [7.6, 10.4]:
			L.cylinder(root, "walk_pier", Vector3(side * 8, 1.8, zz), .4, 3.6, m.brass, true)
		for zz in [16, -9, -25]:
			var p := Vector3(side * 4.7, 0, zz)
			var pole := L.cylinder(root, "splice_main", p + Vector3.UP * 2.35, .44, 4.7, m.iron, true)
			pole.add_to_group("parish_mains")
			for h in [.5, 1., 1.5, 2., 2.5, 4.4]:
				L.cylinder(root, "pulse", p + Vector3.UP * h, .465, .22, r.pink)
			L.cone(root, "hood", p + Vector3.UP * 4.7, .9, .18, .75, m.copper)
			r.lamps.append(game._light(p + Vector3.UP * 3, PINK, 2.8, 7))
			if zz == 16:
				Signs.board(
					Sign.sign(root, p + Vector3(0, 3.35, 0.50), "SPLICE"),
					0.0,
					m,
					{"hand": "plain", "glow": true, "mat": m.iron}
				)
		for i in 3:
			var p := Vector3(side * 8.65, 0, 25.5 + i * 7)
			var height := float(12 + ((i + side + 3) % 3) * 5)
			L.box(root, "counting_house", p + Vector3.UP * height * .5, Vector3(6, height, 6.85), m.basalt)
			for h in range(5, int(height), 3):
				eaves.append(Transform3D(Basis.from_scale(Vector3(6.8, .24, 6.95)), p + Vector3(-side * .45, h, 0)))
				for k in range(-2, 3):
					L.box(
						root,
						"lit_pane",
						p + Vector3(-side * 3.04, h + 1.23, k * 1.2),
						Vector3(.14, 1.84, .73),
						(win_pink if side < 0 else win_cyan) if (k + i + h) % 4 == 0 else m.iron,
						false
					)
			L.box(root, "shutter", p + Vector3(-side * 3.08, 1.4, 0), Vector3(.19, 2.8, 6.2), m.iron, false)
			L.box(root, "awning", p + Vector3(-side * 4, 3.45, 0), Vector3(2.5, .17, 6.4), m.copper, false).rotation.z = (
				side * .21
			)
			L.box(root, "strip", p + Vector3(-side * 5.2, 3.2, 0), Vector3(.09, .11, 6.4), neon, false)
			L.box(root, "stall", p + Vector3(-side * 4.34, .53, 0), Vector3(1.25, 1.06, 5.8), m.timber)
			for j in 8:
				var at: Vector3 = p + Vector3(-side * 4.42, 1.06, j * .64 - 2.3)
				if i == 2 and side > 0:
					L.cone(root, "bowl", at + Vector3.UP * .14, .13, .26, .28, m.brass)
					L.cylinder(root, "broth", at + Vector3.UP * .28, .21, .02, r.gold)
				elif i == 1:
					var bottle_height := .24 + .13 * (j % 3)
					L.cylinder(
						root, "ink", at + Vector3.UP * bottle_height * .5, .125, bottle_height, m.copper
					)
					L.cylinder(root, "wax", at + Vector3.UP * bottle_height, .105, .11, neon)
					L.cylinder(root, "stopper", at + Vector3.UP * (bottle_height + .14), .073, .16, m.brass)
				elif side < 0:
					L.cylinder(root, "bust", at + Vector3.UP * .2, .068, .4, m.iron)
					L.cone(root, "ivory", at + Vector3.UP * .51, .14, .225, .43, m.brass)
					for eye in [-1, 1]:
						L.box(
							root,
							"eye",
							at + Vector3(.18, .55, eye * .084),
							Vector3(.05, .032, .088),
							neon,
							false
						)
				else:
					for n in 1 + j % 4:
						L.box(root, "tickets", at + Vector3.UP * (.05 + n * .105), Vector3(.47, .1, .35), m.timber, false).rotation.y = (
							.11 * n
						)
				if j % 2 == i % 2:
					L.cylinder(root, "lantern", at + Vector3.UP * 1.73, .125, .43, r.gold if j % 3 else neon)
					L.cylinder(root, "wire", at + Vector3.UP * 2.12, .017, .38, m.iron)
					for h in [1.5, 1.96]:
						L.cylinder(root, "cap", at + Vector3.UP * h, .16, .056, m.brass)
			r.lamps.append(game._light(p + Vector3(-side * 5.4, 2, 0), tint, 4., 8))
			var words := ["FACES", "VOWS", "EYES"] if side < 0 else ["FARES", "INK", "SOUP"]
			var ad := p + Vector3(-side * 4.1, 6.9, 2.75)
			L.box(root, "enamel", ad, Vector3(1.65, 5.2, .27), m.iron, false)
			for dx in [-.78, .78]:
				L.box(root, "tube", ad + Vector3(dx, 0, .15), Vector3(.075, 5.17, .08), neon, false)
			board(root, ad + Vector3(0, 0, .16), "\n".join(words[i].split("")), tint, .012)
		for i in 4:
			var p := Vector3(side * 16, 0, 25.5 + i * 6.7)
			L.box(root, "tenement", p + Vector3.UP * 6, Vector3(6, 12, 6.5), m.stone)
			L.box(root, "lightwell", p + Vector3(0, 7, 3.3), Vector3(3, 7, .1), win_pink if side < 0 else win_cyan, false)
		for zz in [23, 32, 39]:
			Art.beam(root, Vector3(0, 7, zz), Vector3(side * 5.6, 9, zz), .055, m.iron)
	L.instances(root, "canyon_buttresses", BoxMesh.new(), m.iron, buttresses)
	L.instances(root, "counting_eaves", BoxMesh.new(), m.iron, eaves)
	var public_road: bool = game.level_states.get("ch8_reach", {}).get("station_choice", "") == "open"
	r.walkers = []
	for i in 6 if public_road else 2:
		var w := Road._walker(game, root, {"amber": r.gold}, i)
		var canopy: Node3D = w.upper
		L.cylinder(canopy, "handle", Vector3(-.34, 1.57, .19), .021, 1.32, m.brass)
		L.cone(canopy, "umbrella", Vector3(0, 2.08, 0), .79, .075, .35, m.copper if i % 2 else m.iron, 12)
		# A lit thread round the hem: from beneath, the cloth itself stays dark.
		var thread := MeshInstance3D.new()
		thread.name = "hem"
		thread.mesh = TorusMesh.new()
		thread.mesh.inner_radius = .778
		thread.mesh.outer_radius = .806
		thread.mesh.rings = 12
		thread.mesh.ring_segments = 6
		thread.material_override = r.cyan if i % 2 else r.pink
		thread.position.y = 1.91
		canopy.add_child(thread)
		for k in 6:
			var way := Vector3(sin(TAU * k / 6.0), 0, cos(TAU * k / 6.0))
			Art.beam(canopy, Vector3(0, 1.88, 0), way * .76 + Vector3.UP * 1.895, .012, m.brass)
		r.walkers.append(w)
	crowd(r)
	(
		game
		. _npc(
			Vector3(3.07, 0, 37.5),
			"bellwatch_guard",
			"night_porter",
			"HOBDAY • NIGHT PORTER",
			[
				(
					"Six more bowls tonight. The road's open. The Wardens came in behind them."
					if public_road
					else "I put six bowls out for the farms. Should have waited for the knock."
				),
				"The watch run on pink current. Cut a post and they stop. Same goes for the lock on the toll box upstairs."
			],
			-PI * .5
		)
	)
	guardians(game, r)
	L.box(root, "ticker", Vector3(0, 6, 18), Vector3(12, 1.62, .32), m.iron, false)
	r.ticker = board(root, Vector3(0, 6, 18.19), "ONE FACE   /   ONE FARE", Color("ffd584"), .012)
	for side in [-1, 1]:
		Art.beam(root, Vector3(side * 5.8, 6, 18), Vector3(side * 5.8, 10, 21), .09, m.copper)
		L.box(root, "door_frame", Vector3(side * 2, 2.6, 47), Vector3(.24, 5.2, .42), r.cyan, false)
	board(root, Vector3(0, 3.2, 47), "NIGHT LIFT", CYAN, .009, PI)
	Signs.board(
		Sign.sign(root, Vector3(0, 3.05, 10.65), "←  CLINIC      •      SKYRAIL  →"),
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.iron, "both": true, "chain": 0.65}
	)
	game._pickup(Vector3(-8, .7, -12), "flask", "glass_flask")
	game._pickup(Vector3(8, .7, -12), "mana", "glass_mana")


static func crowd(r):
	for i in r.walkers.size():
		var w: Dictionary = r.walkers[i]
		var t := fposmod(float(r.clock) + i * 5.8, 34.)
		var north := t < 17
		var walk := minf(fmod(t, 17.), 15.)
		var lane := 1.32 if i % 2 else 2.35
		w.person.position = Vector3(-lane if north else lane, 0, 39. - walk if north else 24. + walk)
		# Cross at the ends of the street before walking back.
		var turn := clampf((fmod(t, 17.) - 15.) * .5, 0., 1.)
		w.person.position.x *= 1. - 2. * turn
		w.person.rotation.y = (PI if north else 0.) - PI * turn
		w.upper.position.y = .026 * sin(10. * t)
		w.legs[0].rotation.x = .32 * sin(5. * t)
		w.legs[1].rotation.x = -w.legs[0].rotation.x


static func guardians(game, r):
	for side in [-1, 1]:
		var count: int = game.enemies.size()
		game._enemy(Vector3(side * 7, 0, -17), true, "parish_guard_" + str(side), false, "executioner")
		if game.enemies.size() > count:
			r.guards.append(game.enemies.back())


static func step(game, st, r_delta: float, mode: String):
	var r: Dictionary = game.level_root.get_meta("parish")
	r.clock += r_delta
	crowd(r)
	if mode != "live":
		for guard in r.guards:
			if is_instance_valid(guard) and guard in game.enemies:
				guard.set_meta("stagger", .45)
				guard.set_meta("pending", "")
				guard.set_meta("windup", 0.)
				guard.get_meta("warning").hide()
	var power := move_toward(float(r.power), .025 if mode == "blackout" else 1., r_delta * 4.)
	if power != r.power:
		r.power = power
		r.road.set_shader_parameter("power", power)
		r.pink.emission_energy_multiplier = power * 3.4
		r.cyan.emission_energy_multiplier = power * 2.9
		for lamp in r.lamps:
			lamp.light_energy = power * 3.
	r.ticker.text = (
		{"hold": "PAYABLE TO CAELEN", "forgive": "NO RECORD", "remember": "NAMES RESTORED"}.get(
			st.get("crown_choice", ""), "FREE PASSAGE"
		)
		if mode == "free"
		else (
			"GRID OFFLINE"
			if mode == "blackout"
			else ["ONE FACE   /   ONE FARE", "YOUR NAME   •   BY THE HOUR", "LEASE DUE   /   CAELEN"][
				int(r.clock / 4.) % 3
			]
		)
	)
	if r.get("mode", "") != mode:
		r.mode = mode
		r.ads[0].text = {
			"live": "THE PERFECT\nALIBI\n2d / HOUR",
			"free": "SERVICE\nCLOSED",
			"blackout": "CAELEN\nNIGHT SHIFT\n19 COPIES"
		}[mode]
		r.ads[1].text = {
			"live": "TRAVEL AS\nSOMEONE\nTHEY TRUST",
			"free": "GATES\nUNLOCKED",
			"blackout": "CAELEN\nRENEWED BY\nGATE STAFF"
		}[mode]
	if (
		mode == "blackout"
		and game.player.position.z < -7
		and game.player.position.z > -24
		and absf(game.player.position.x) < 16
		and not "glass_shift" in game.story_flags
	):
		(
			game
			. _story_event(
				"glass_shift",
				"NINETEEN OF ME",
				"The bright paint went out. Under it, scratched into the metal, the night tariff. Nineteen gate hands rent my face between them. A master locksmith may pass through any gate with an apprentice. There are no apprentices on the books. Who have they been walking home?",
				"THE SIGNS   •   LOOK UNDER THE PAINT"
			)
		)
	if r.arc_time > 0:
		r.arc_time -= r_delta
		if r.arc_time <= 0:
			r.arc.hide()


static func arc(game, to: Vector3):
	var r: Dictionary = game.level_root.get_meta("parish")
	for child in r.arc.get_children():
		child.queue_free()
	r.arc.show()
	r.arc_time = .16
	var start: Vector3 = game.camera.to_global(Vector3(-.24, -.19, -.52))
	var p := start
	for i in range(1, 10):
		var q := start.lerp(to, i / 9.)
		if i < 9:
			q.y += .12 if i % 2 else -.12
		Art.beam(r.arc, p, q, .024, r.cyan)
		p = q


# The street keeps two sets of books. A power cut exposes the names underneath.
static func exchange(game, root, r, side: int):
	var m: Dictionary = game.mats
	var neon: Material = r.cyan if side > 0 else r.pink
	var pillar := Node3D.new()
	root.add_child(pillar)
	pillar.position = Vector3(side * 12.8, 0, -15)
	pillar.rotation.y = -side * .53
	L.cylinder(pillar, "drum", Vector3.UP * .49, 2.05, .98, m.iron, true, 12)
	L.cylinder(pillar, "skirt", Vector3.UP * 1.01, 2.09, .065, neon)
	L.cylinder(pillar, "press", Vector3.UP * 2.65, 1.13, 3.28, m.copper, true)
	L.cone(pillar, "cowl", Vector3.UP * 4.51, 1.95, .89, .94, m.iron)
	L.cylinder(pillar, "collar", Vector3.UP * 4.09, 1.98, .084, neon)
	L.box(pillar, "tariff", Vector3(0, 6.93, 0), Vector3(5.6, 4.4, .46), m.iron)
	for h in [4.97, 8.91]:
		L.box(pillar, "tube", Vector3(0, h, .3), Vector3(5.44, .067, .066), neon, false)
	for k in [-1, 1]:
		L.cylinder(pillar, "gilt", Vector3(2.68 * k, 4.7, 0), .115, 9.4, m.brass, true)
		L.cone(pillar, "needle", Vector3(2.68 * k, 10, 0), .185, .03, 1.2, neon)
		L.box(pillar, "seat", Vector3(0, .5, k * 2.65), Vector3(4, .28, .8), m.timber)
		for x in [-1.52, 1.52]:
			L.box(pillar, "foot", Vector3(x, .2, k * 2.65), Vector3(.24, .4, .67), m.iron, false)
	var ad := board(pillar, Vector3(0, 6.98, .26), "", Color("ffecb3"), .009)
	r.ads.append(ad)
	for j in 12:
		var a := float(j) * TAU / 12
		var p := Vector3(sin(a), 0, cos(a)) * 1.21
		L.cylinder(pillar, "valve", p + Vector3.UP * 2.59, .11, 2.63, m.brass)
		L.cylinder(pillar, "seal", p + Vector3.UP * 3.56, .123, .35, neon)
	game._light(pillar.position + Vector3(0, 3, 2.5), Color("ffb444"), 2., 6.)
