extends RefCounted

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Dressing = preload("res://scripts/chapters/monastery_dressing.gd")
const AMBER = Color("ffc47b")
const BLUE = Color("8bdeff")
const EXIT = Vector3(0, 0, 29)
const TOWER = Vector3(23, 0, 34)
const TABLE := Vector3(-1, .83, -22.2)
const FOURTH := Vector3(-1.65, .96, -21.84)
const BELLS = [Vector3(1.6, 0, -16.6), Vector3(1.6, 0, -20.2), Vector3(1.6, 0, -23.8)]
const NAMES = ["WATER", "BREAD", "SALT"]
const ORDER = [1, 2, 0]
const CLUES = [
	[
		Vector3(-9, 0, 1.7),
		"THE LAY SISTER’S ACCOUNT",
		"I baked for three. Four bowls came back clean. Bread first, before they could ask who was under the table. One knock from below meant he’d had enough."
	],
	[
		Vector3(8, 0, -12),
		"THE SACRISTAN’S ACCOUNT",
		"Salt next. A pinch on the threshold. When the Watch asked why there were small wet footprints in it, I showed them my cat. I knocked back on the table with my thimble."
	],
	[
		Vector3(-14.1, 0, -16.2),
		"THE WELL KEEPER’S ACCOUNT",
		"Water last. I lowered the empty bucket twice so they would hear the chain instead of the child climbing over the wall. After water he always knocked once."
	]
]


static func default_state() -> Dictionary:
	return {"verse": 0, "answered": false, "tolled": false}


static func gateway(game, root: Node3D, from_tower: bool) -> void:
	var p := TOWER if from_tower else EXIT
	var id := "tower_to_monastery" if from_tower else "monastery_to_tower"
	var dest := "bonaval" if from_tower else "ch2_tower"
	var label := "SANTA MARÍA DE BONAVAL" if from_tower else "RETURN TO THE TOWER"
	if not from_tower:
		L.box(root, "gate_back", p + Vector3(0, 2, 1), Vector3(4, 4, .32), game.mats.dark)
	var marker := Marker3D.new()
	marker.position = p + Vector3.FORWARD * (3 if from_tower else 5)
	root.add_child(marker)
	game.story_director.register_arrival("from_monastery" if from_tower else "from_abbey", marker)
	L.archway(root, id, p, 4, 4, .86, game.mats.stone, game.mats.brass)
	L.box(
		root,
		"silvered_threshold",
		p + Vector3(0, 2, .82),
		Vector3(3, 4, .12),
		game._material(Color("26526a")),
		false
	)
	for i in 9:
		L.box(
			root,
			"threshold_threads",
			p + Vector3((i - 4) * .32, 2, .74),
			Vector3(.022, 3.9, .03),
			game._material(Color("68bac8"), true),
			false
		)
	game._light(p + Vector3(0, 2, -.7), BLUE, 3, 6)
	Signs.board(_label(root, p + Vector3(0, 4.55, -.715), label), PI, game.mats)
	var zone := L.add_transition_zone(
		root, Transform3D(Basis(), p + Vector3.UP * 1.4), Vector3(2.9, 2.8, 1.3), id
	)
	game.story_director.register_transition(
		zone,
		zone.get_meta("aperture"),
		{
			"id": id,
			"destination": dest,
			"arrival_id": "from_abbey" if from_tower else "from_monastery",
			"safe_return_id": "from_monastery" if from_tower else "from_abbey",
			"label": label,
			"direction_local": Vector3.BACK
		}
	)


static func _label(root: Node3D, pos: Vector3, words: String) -> Label3D:
	var sign := Label3D.new()
	sign.position = pos
	sign.text = words
	sign.font_size = 46
	sign.pixel_size = .005
	sign.modulate = AMBER
	sign.outline_size = 9
	root.add_child(sign)
	return sign


static func build(game, st: Dictionary) -> void:
	var root: Node3D = game.level_root
	var m: Dictionary = game.mats
	game.world_env.fog_density = .004
	game.world_env.volumetric_fog_density = .006
	game.world_env.ambient_light_energy = .91
	game.get_node("Moonlight").light_energy = 1.42
	var church := MeshInstance3D.new()
	church.name = "Santa_Maria_de_Bonaval"
	church.mesh = load("res://assets/bonaval/monastery.res")
	root.add_child(church)
	var colors := {
		"ashlar": "e1c6a3",
		"ashlarTrim": "ffe5b9",
		"ashlarRuins": "c5b195",
		"ashlarNorthMossy": "859685",
		"ashlarSouthWeathered": "d9ad85",
		"roofTile": "a24b36",
		"vaultPlaster": "d9c6a5",
		"flagstone": "bcae99",
		"glass": "bd7041"
	}
	for i in church.mesh.get_surface_count():
		var key: String = church.mesh.surface_get_name(i)
		var mat: StandardMaterial3D
		if key in ["iron", "wood"]:
			mat = m.iron if key == "iron" else m.timber
		elif key in ["glass", "ffd98a"]:
			mat = game._material(Color("efa25c"), true)
		else:
			mat = (m.floor if key == "flagstone" else m.stone).duplicate()
			mat.uv1_world_triplanar = true
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3.ONE * .43
			mat.albedo_color = Color(colors.get(key, key))
		mat = mat.duplicate()
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		church.set_surface_override_material(i, mat)
	Dressing.stone(church)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var soup := church.mesh.create_trimesh_shape()
	soup.backface_collision = true
	shape.shape = soup
	body.add_child(shape)
	church.add_child(body)
	_spiral(game, root)
	# An orchard wall follows the playable boundary. The cloister sits north of the nave.
	var soil := Dressing.turf()
	var needles := Dressing.Foliage.material(Color("41543a"), Color("121d17"), .02)
	var slope: StandardMaterial3D = m.stone.duplicate()
	slope.albedo_color = Color("5d6656")
	slope.uv1_scale = Vector3.ONE * .06
	L.slab(root, "orchard", Rect2(-39, -37, 69, 71), -.035, soil)
	for x in [-37, 28]:
		L.box(root, "precinct", Vector3(x, 2, -1.5), Vector3(1, 5, 68), m.dark)
	for z in [-35, 32]:
		L.box(root, "precinct", Vector3(-4.5, 2, z), Vector3(66, 5, 1), m.dark)
	for i in 36:
		var a := TAU * i / 36
		var h := 11 + 8 * sin(a * 5) + 6 * cos(a * 9)
		Dressing.hill(root, Vector3(-5 + 68 * cos(a), h * .5 - 4, 66 * sin(a)), h + 17, slope)
	L.box(root, "valley_floor", Vector3(0, -2, 0), Vector3(180, 1, 180), soil, false)
	L.box(root, "pilgrim_way", Vector3(0, -.05, 21.55), Vector3(3.3, .06, 14.9), m.stone, false)
	for x in [-2.3, 2.3]:
		for z in [18, 25]:
			L.cylinder(root, "waystone", Vector3(x, .62, z), .28, 1.32, m.dark, true)
			L.cylinder(root, "lantern", Vector3(x, 1.5, z), .19, .44, m.ember)
			L.cylinder(root, "cap", Vector3(x, 1.76, z), .3, .12, m.brass)
			game._light(Vector3(x, 1.6, z), AMBER, 2, 4)
	# Cut in one of the stones, for whoever arrives after dark.
	var late := _label(root, Vector3(-2.3, .82, 18.33), "A PLACE\nFOR THE ONE\nWHO COMES\nLATE")
	late.pixel_size = .0016
	Signs.board(late, 0, m, {"mat": m.stone})
	# The raised presbytery needs a walkable approach to its side chapels.
	var incline := L.box(root, "altar_ramp", Vector3(3.56, .08, 0), Vector3(1.86, .19, 4.4), Dressing.Surfaces.whole("floor", Color("b5a590"), .30))
	incline.rotation.z = .195

	var bark: StandardMaterial3D = m.dark.duplicate()
	bark.albedo_color = Color("6b5443")
	for x in [-32, 22]:
		for z in range(-28, 30, 7):
			var p := Vector3(x + sin(z) * 1.3, 0, z)
			L.cylinder(root, "cypress", p + Vector3.UP * 1.8, .19, 3.6, bark, true)
			Dressing.cypress(root, p, 7 + cos(z) * 1.5, needles)
	gateway(game, root, false)
	for p in [
		Vector3(0, 5, 16),
		Vector3(0, 5, 8),
		Vector3(0, 5, -6),
		Vector3(9, 5, 0),
		Vector3(-7, 5, 0),
		Vector3(-16, 5, 0),
		Vector3(-23, 5, 0),
		Vector3(7, 3, -12),
		Vector3(0, 4, -20),
		Vector3(-14, 4, -11)
	]:
		game._light(p, AMBER, 5, 13)
	game._light(Vector3(-14, 4, -18), BLUE, 4, 9)
	game._light(Vector3(-6, 3, -20), AMBER, 3, 7)
	for clue in CLUES:
		var p: Vector3 = clue[0]
		L.box(root, "memory_desk", p + Vector3.UP * .48, Vector3(.75, .96, .6), m.timber)
		L.box(root, "account", p + Vector3.UP, Vector3(.69, .055, .49), m.brass, false)
		game._light(p + Vector3.UP * 1.5, BLUE, 2.5, 4)
	# Four places, but only three bells. Leave room to walk around the table.
	L.box(root, "refectory_table", TABLE, Vector3(2.5, .14, 1.4), m.timber)
	for side in [-1, 1]:
		for end in [-1, 1]:
			L.box(
				root, "table_leg", Vector3(-1 + side, .4, -22.2 + end * .5), Vector3(.13, .8, .13), m.timber
			)
			var bowl := L.cylinder(root, "bowl", Vector3(-1 + side * .65, .96, -22.2 + end * .36), .20, .13, m.brass)
			if bowl.position.is_equal_approx(FOURTH):
				root.set_meta("fourth_bowl", bowl.get_child(0))
				if st.verse == 3 and not st.answered:
					bowl.get_child(0).material_override = m.mana
	Signs.board(_label(root, Vector3(-12, 3.7, -12.35), "CLOISTER   •   CHAPTER HOUSE"), 0, m)
	Signs.board(_label(root, Vector3(0, 3.7, -12.815), "SACRISTY   ›"), 0, m)
	Signs.board(_label(root, Vector3(-3.69, 3.6, -20.2), "THE FOURTH PLACE"), PI / 2, m)
	for i in 3:
		var pos: Vector3 = BELLS[i]
		L.cylinder(root, "bell_stand", pos + Vector3.UP * .42, .43, .84, m.dark, true)
		var nameplate := _label(root, pos + Vector3(-.14, 1.72, 0), NAMES[i])
		nameplate.pixel_size = .0036
		Signs.board(nameplate, -PI / 2, m, {"mat": m.iron})
		game._light(pos + Vector3.UP * 2.4, AMBER, 2, 4)
	game._pickup(Vector3(9, .9, 0), "flask", "monastery_altar")
	game._pickup(Vector3(-21, .6, -24), "mana", "monastery_garden")
	Dressing.build(game, root)
	if st.answered:
		_gift(game)
	(
		game
		. _story_event(
			"bonaval_road",
			"THE FOURTH PLACE",
			"A table laid for three, a fourth bowl washed clean. Three sisters left accounts in the nave, the sacristy and by the well. The chapter house keeps their table bells. The south road leads back to the Tower."
		)
	)


static func _gift(game) -> void:
	game._pickup(Vector3(-1, 1.32, -22.2), "flask", "monastery_fourth")
	game._light(Vector3(-1, 1.5, -20.2), BLUE, 4, 6)


## Once the table is answered, its three bells ring themselves, softly, behind
## whoever is leaving. Once only.
static func step(game, st: Dictionary, delta: float) -> void:
	var root: Node3D = game.level_root
	if not st.get("answered", false) or st.get("tolled", false):
		return
	var here: Vector3 = game.player.position
	var wait := float(root.get_meta("toll_wait", 0.0)) - delta
	var next := int(root.get_meta("toll_next", 0))
	if next == 0 and here.distance_to(BELLS[1]) < 11.0:
		return
	if wait <= 0.0:
		var i: int = ORDER[next]
		# They follow a little way, so they carry through the cloister wall.
		game._sound_at("bell", here + (BELLS[i] - here).limit_length(12.0) + Vector3.UP, [1.3, .74, 1.0][i], -17.0)
		next += 1
		wait = 1.7
		if next == ORDER.size():
			st.tolled = true
	root.set_meta("toll_wait", wait)
	root.set_meta("toll_next", next)


static func guide(st: Dictionary) -> Dictionary:
	if st.answered:
		return {"text": "SOUTH ROAD  ·  RETURN TO THE TOWER", "target": EXIT}
	if st.get("verse", 0) == 3:
		return {"text": "FOURTH PLACE  ·  KNOCK ON THE TABLE [K]", "target": FOURTH}
	for i in 3:
		if not st.get("account_" + str(i), false):
			return {
				"text":
				[
					"NAVE  ·  READ THE ACCOUNT",
					"SACRISTY  ·  FIND THE SECOND ACCOUNT",
					"CLOISTER  ·  SEARCH THE WELL"
				][i],
				"target": CLUES[i][0]
			}
	return {"text": "CHAPTER HOUSE  ·  RING THE TABLE BELLS", "target": BELLS[ORDER[clampi(int(st.get("verse", 0)), 0, 2)]]}


static func interact(game, use := false) -> String:
	var p: Vector3 = game.player.position
	var st: Dictionary = game._state()
	for i in 3:
		var clue: Array = CLUES[i]
		if p.distance_to(clue[0]) < 2.2:
			if use:
				st["account_" + str(i)] = true
				game._sound("page", 1.0, -17.0)
				game._story_event("monastery_account_" + str(i), clue[1], clue[2])
				game._message(clue[2], 6)
				game._objective()
			return "[ E ] READ " + clue[1]
	if st.answered:
		return ""
	if st.verse == 3:
		return "[ K ] KNOCK ON THE TABLE  •  THE FOURTH PLACE" if p.distance_to(TABLE) < 3.2 else ""
	for i in 3:
		if p.distance_to(BELLS[i]) < 1.75:
			if use:
				game._sound_at("bell", BELLS[i], [1.3, .74, 1.0][i])
				var step := clampi(int(st.verse), 0, 2)
				if i != ORDER[step]:
					game._message("The bowls rattle. Try %s." % NAMES[ORDER[step]].to_lower(), 3)
				else:
					st.verse = step + 1
					if st.verse == 3:
						game.level_root.get_meta("fourth_bowl").material_override = game.mats.mana
						game._sound_at("knock_wood", FOURTH + Vector3.DOWN * .3, .86)
						game._message("A knock under the table.   •   Answer on the wood [K]", 5)
					else:
						game._message("%s   •   %d / 3" % [NAMES[i], step + 1], 2)
				game._objective()
			return "[ E ] RING  •  " + NAMES[i]
	return ""


static func answer(game) -> void:
	var st: Dictionary = game._state()
	if st.answered or st.verse != 3:
		return
	st.answered = true
	game.level_root.get_meta("fourth_bowl").material_override = game.mats.brass
	_gift(game)
	game._story_event(
		"fourth_bowl",
		"THE FOURTH BOWL",
		"I know who hid under that table. My mother told me she carried me past the Watch in her arms. She let me believe she’d done it alone. I have three more names to ask her for.",
		"I WAS THE FOURTH.   •   A GIFT AT THE TABLE"
	)
	game._objective()


# The risers of the original staircase are 24 cm high. A continuous helicoid
# beneath them lets the player round the newel without jumping each step.
const DRUM = Vector3(-6.18, 0, 11.36)


static func _spiral(game, root: Node3D) -> void:
	var steps := MeshInstance3D.new()
	steps.mesh = load("res://assets/bonaval/stairs.res")
	steps.material_override = game.mats.stone
	root.add_child(steps)
	var faces := PackedVector3Array()
	for i in range(-2, 98):
		var a := float(i) * .17
		var b := a + .17
		var low := Vector3(-sin(a), 0, cos(a))
		var high := Vector3(-sin(b), 0, cos(b))
		var y0 := Vector3.UP * maxf(0, .12 * i - .05)
		var y1 := Vector3.UP * maxf(0, .12 * (i + 1) - .05)
		for j in 7:
			var radial := .23 + .18 * j
			var p := low * radial + y0
			var q := low * (radial + .18) + y0
			var r := high * (radial + .18) + y1
			var s := high * radial + y1
			faces.append_array(PackedVector3Array([p, q, r, p, r, s]))
	var ramp := ConcavePolygonShape3D.new()
	ramp.set_faces(faces)
	ramp.backface_collision = true
	var collider := CollisionShape3D.new()
	collider.shape = ramp
	var body := StaticBody3D.new()
	body.position = DRUM
	body.add_child(collider)
	root.add_child(body)
	for h in [2, 6, 10, 13]:
		game._light(DRUM + Vector3(.42, h, .35), AMBER, 1.5, 4)
	game._pickup(DRUM + Vector3(.58, 12.18, -.75), "green", "monastery_newel")
