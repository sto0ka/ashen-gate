extends RefCounted

## Bonaval, the Abbey of Two Hours. This is a fictional abbey. The same
## masonry anchors two different routes through the upper church.
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const FONT := Vector3(31, 0, 23.5)
const ROPE := Vector3(41, 4, 15.5)
const BELL := Vector3(24, 4, 15.5)
const AMBER := Color("ffd28a")
const BLUE := Color("8eeaff")


# Meshes generated from javierb507/Bonaval by tools/bonaval.mjs.
static func _piece(parent: Node3D, key: String, pos: Vector3, size: Vector3, yaw := 0.0) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = "Bonaval_" + key
	piece.mesh = load("res://assets/bonaval/%s.res" % key)
	var palette: Dictionary = parent.get_meta("masonry")
	for i in piece.mesh.get_surface_count():
		piece.set_surface_override_material(i, palette[piece.mesh.surface_get_name(i)])
	piece.position = pos
	piece.rotation.y = yaw
	piece.scale = size
	parent.add_child(piece)
	return piece


static func build(game, root: Node3D, st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var abbey := Node3D.new()
	abbey.name = "Bonaval"
	root.add_child(abbey)
	var past := Node3D.new()
	past.name = "Before_the_fire"
	abbey.add_child(past)
	var ruin := Node3D.new()
	ruin.name = "After_the_fire"
	abbey.add_child(ruin)
	var palette := {}
	for key in ["stone", "trim", "web"]:
		var mat: StandardMaterial3D = m.stone.duplicate()
		mat.albedo_color = {"stone": Color("bdab93"), "trim": Color("fff0cc"), "web": Color("94775e")}[key]
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * .38
		if key == "web":
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		palette[key] = mat
	abbey.set_meta("masonry", palette)
	past.set_meta("masonry", palette)
	var room := {"past": past, "ruin": ruin}
	root.set_meta("bonaval", room)
	L.slab(abbey, "abbey_floor", Rect2(15.92, 11.92, 37.08, 24.08), 0, m.floor)
	L.box(abbey, "abbey_south", Vector3(34.5, 6, 36), Vector3(38, 13, 1), m.dark)
	L.box(abbey, "abbey_east", Vector3(53, 6, 24), Vector3(1, 13, 24), m.dark)
	L.box(abbey, "abbey_north", Vector3(43.5, 6, 12), Vector3(19.5, 13, 1), m.dark)
	L.box(abbey, "abbey_roof", Vector3(34.5, 13, 24), Vector3(38, 1.2, 24.2), m.dark)
	# Open the nave's east wall at the south portal and the Foundry at its foot.
	for pair in [Vector2(11.6, 21.5), Vector2(25.5, 36)]:
		L.box(
			abbey,
			"west_wall",
			Vector3(16, 7.85, (pair.x + pair.y) / 2),
			Vector3(1.1, 16.7, pair.y - pair.x),
			m.dark
		)
	L.box(abbey, "west_lintel", Vector3(16, 10.6, 23.5), Vector3(1.1, 11.2, 4), m.dark)
	for pair in [Vector2(16, 23), Vector2(27, 34)]:
		L.box(
			abbey,
			"foundry_return_wall",
			Vector3((pair.x + pair.y) / 2, 6, 12),
			Vector3(pair.y - pair.x, 13, 1),
			m.dark
		)
	L.box(abbey, "return_lintel", Vector3(25, 8, 12), Vector3(4, 9, 1), m.dark)
	room.gate = L.box(abbey, "bonaval_gate", Vector3(25, 1.75, 12), Vector3(4, 3.5, .32), m.iron)
	room.gate.set_meta("interact_hint", "BONAVAL  •  BELL RELEASE ON THE ABBEY SIDE")
	# Keep the entire four-metre entrance clear between the innermost jambs.
	_piece(abbey, "portal", Vector3(15.37, 0, 23.5), Vector3(1.48, 1.05, 1), PI / 2)
	Signs.board(_sign(abbey, Vector3(14.3, 5.1, 23.5), -PI / 2, "BONAVAL   •   ABBEY OF TWO HOURS", AMBER), -PI / 2, m)
	Signs.board(_sign(abbey, Vector3(16.61, 5.32, 23.5), PI / 2, "LOWER NAVE", BLUE), PI / 2, m)
	game._light(Vector3(14, 4, 23.5), AMBER, 2.7, 6)
	(
		L
		. add_trigger_volume(
			game,
			Vector3(18, 1.5, 23.5),
			Vector3(2, 3, 4),
			"enter_bonaval",
			"",
			"bonaval_map",
			"BONAVAL",
			"The sisters kept two hours here. The font turns the hour, before the fire or after it. So does the cord above the north aisle. If I can reach the little bell, its weight will raise the Foundry gate.",
			"BONAVAL  •  THE ABBEY OF TWO HOURS\nListen at the font beneath the rose.",
			"bell"
		)
	)
	_church(game, abbey, room, m)
	preload("res://scripts/chapters/bonaval_inscription.gd").build(game, abbey)
	_crossing(game, abbey, room, m)
	preload("res://scripts/chapters/monastery.gd").gateway(game, abbey, true)
	_sync(room, st)
	if st.get("bonaval_open", false):
		_reward(game)


static func _sign(parent: Node3D, pos: Vector3, yaw: float, words: String, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = yaw
	label.text = words
	label.font_size = 42
	label.pixel_size = .0055
	label.modulate = tint
	label.outline_size = 9
	label.double_sided = false
	parent.add_child(label)
	return label


static func _church(game, abbey: Node3D, room: Dictionary, m: Dictionary) -> void:
	var stone: StandardMaterial3D = m.stone.duplicate()
	stone.albedo_color = Color("e3cba6")
	var jade := game._material(Color("435538")) as Material
	var leaves: Array[Transform3D] = []
	var glass := []
	for tint in ["2a86b4", "c2502c", "e0a23c"]:
		var light := ShaderMaterial.new()
		light.shader = preload("res://shaders/bonaval_glass.gdshader")
		light.set_shader_parameter("cast", Color(tint))
		light.set_shader_parameter("cast_mix", .85)
		light.set_shader_parameter("strength", 1.7)
		glass.append(light)
	# Three chapels around the eastern end, with a wheel of coloured glass.
	for z in [15.8, 23.5, 31.2]:
		for i in 9:
			var angle: float = (i - 4) * PI / 10
			var a := Vector3(49 + 3 * cos(angle), 3.5, z + 3.54 * sin(angle))
			L.box(abbey, "apse", a, Vector3(.62, 7, 1.31), stone).rotation.y = -angle
			if i % 2 == 0:
				L.box(abbey, "lancet", a - Vector3(cos(angle), 0, sin(angle)) * .34, Vector3(.09, 4, .49), glass[i % 3], false).rotation.y = -angle
		_piece(abbey, "chapel", Vector3(48.7, 5.9, z), Vector3(1.4, 1.24, 1), PI / 2)
		L.box(abbey, "altar", Vector3(48, .55, z), Vector3(1.32, 1.1, 3), stone)
		game._light(Vector3(46.8, 3.6, z), AMBER if z == 23.5 else BLUE, 2.8, 8)
	var rose := Vector3(48.25, 9, 23.5)
	game._light(rose + Vector3.LEFT * 2.5, AMBER, 3.4, 7)
	_piece(abbey, "rose", rose + Vector3.LEFT * .25, Vector3(1.48, 1.48, 1), -PI / 2)
	for i in 16:
		var angle := TAU * i / 16
		var radial := Vector3(0, cos(angle), sin(angle))
		L.box(abbey, "rose_lead", rose + radial * 1.7, Vector3(.24, 2.8, .11), m.brass, false).rotation.x = angle
		for j in 3:
			var pane := L.box(
				abbey,
				"petal",
				rose + radial * (.77 + .89 * j),
				Vector3(.18, .76, .29 + .19 * j),
				glass[(i % 2 + j) % 3],
				false
			)
			pane.rotation.x = angle
	L.cylinder(abbey, "oculus", rose, .51, .41, glass[2], false, 16).rotation.z = PI / 2
	for x in [21, 28, 35, 45]:
		for z in [18.9, 28.1]:
			var pier := _piece(abbey, "pier", Vector3(x, 0, z), Vector3(.86, 6.8 / 6.6, .86))
			# A smooth capsule-friendly collider around the clustered shafts.
			var body := StaticBody3D.new()
			body.position = pier.position + Vector3.UP * 3.4
			body.collision_mask = 0
			L.box(room.past, "vault_springer", Vector3(x, 7.55, z), Vector3(.85, 1.65, .85), stone, false)
			var shape := CylinderShape3D.new()
			shape.radius = .57
			shape.height = 6.8
			var collider := CollisionShape3D.new()
			collider.shape = shape
			body.add_child(collider)
			abbey.add_child(body)
		_piece(abbey, "arch", Vector3(x, 6.8, 23.5), Vector3(1.16, 1.25, 1), PI / 2)
	for z in [18.9, 28.1]:
		for bay in [Vector2(21, 28), Vector2(28, 35), Vector2(35, 45)]:
			var mid := Vector3((bay.x + bay.y) / 2, 6.8, z)
			_piece(abbey, "arch", mid, Vector3((bay.y - bay.x) / 8.0, .85, 1))
			L.vestment(
				room.past,
				mid + Vector3(-2.65 if mid.x > 36 else 0, 1.13, 0),
				Vector2(1.58, 4.75),
				Color("9e3529")
			)
			for j in 7:
				var stem := mid + Vector3((j - 3) * .35, 3.16, .14)
				var length := 4 + int(absf(sin(j * 13.4 + z)) * 9)
				for k in length:
					var point := stem + Vector3(.10 * sin(k * 1.3 + j), -.148 * k, .16 * cos(j * k))
					var leaf := Basis.from_euler(Vector3(.4 * sin(k), j * .57, .65 if k % 2 else -.65))
					leaves.append(Transform3D(leaf.scaled_local(Vector3(.17, .27, .054)), point))
	L.instances(room.ruin, "ivy", BoxMesh.new(), jade, leaves)
	# A broken vault and fallen masonry occupy the same places as the warm roof.
	for x in [24.5, 31.5, 40]:
		if x == 40:
			_piece(room.past, "crossing", Vector3(x, 8.35, 23.5), Vector3(10 / 8.4, .90, 9.2 / 8.4))
		else:
			_piece(room.past, "presbytery", Vector3(x, 8.35, 23.5), Vector3(7 / 6.0, 1.24, 9.2 / 8.4))
		var light: OmniLight3D = game._light(Vector3(x, 7.3, 23.5), AMBER, 5, 13)
		light.reparent(room.past)
		var cold: OmniLight3D = game._light(Vector3(x, 6.6, 23.5), BLUE, 3.1, 12)
		cold.reparent(room.ruin)
		for j in 6:
			L.box(room.ruin, "rubble", Vector3(x + sin(j * 4.1), .14, 27 + cos(j * 3.76)), Vector3(.73, .36, .42), stone, false).rotation = Vector3(
				j * .21, j * 1.7, 0
			)
	L.vestment(room.past, Vector3(32, .02, 23.5), Vector2(29, 3.2), Color("872f27"), 6)
	for i in 3:
		L.cylinder(
			abbey, "font", FONT + Vector3.UP * (.18 + i * .34), [1.1, .56, .94][i], .35, stone, true, 12
		)
	var water := L.cylinder(abbey, "remembered_water", FONT + Vector3.UP * 1.04, 1.0, .01, L.Vessels._shader("res://shaders/font_water.gdshader"), false, 24)
	water.scale = Vector3(.83, 1, .83)
	game._light(FONT + Vector3.UP * 1.75, BLUE, 2.15, 5)
	var hour := _sign(abbey, FONT + Vector3(-1.1, .61, 0), -PI / 2, "FIRST HOUR   •   SOUTH STAIR", BLUE)
	hour.pixel_size = .0033
	Signs.board(hour, -PI / 2, m, {"mat": m.iron, "post": .61})


static func _crossing(game, abbey: Node3D, room: Dictionary, m: Dictionary) -> void:
	# Neither switch is on moving ground. Falling returns to the font.
	L.staircase(abbey, "bonaval_stair", Vector3(28, 0, 32.3), Vector3(38, 4, 32.3), 3.4, m.stone, m.brass)
	L.slab(abbey, "south_choir", Rect2(38, 29, 5.8, 6.6), 4, m.stone, .44)
	L.slab(abbey, "north_choir", Rect2(38, 12.4, 5.8, 5.6), 4, m.stone, .44)
	L.slab(abbey, "little_belfry", Rect2(21, 12.4, 7, 5.6), 4, m.stone, .44)
	room.span = L.slab(room.past, "singers_walk", Rect2(39, 18, 3, 11), 4, m.stone, .35)
	room.timber = L.slab(room.ruin, "burnt_beam", Rect2(28, 14.3, 10, 2.4), 4, m.timber, .31)
	for x in [39, 42]:
		L.box(room.past, "gilt_edge", Vector3(x, 4, 23.5), Vector3(.11, .06, 11), m.brass, false)
		for z in [18.7, 28.3]:
			L.cylinder(room.past, "bridge_lamp", Vector3(x, 4.45, z), .12, .9, m.brass)
			L.cylinder(room.past, "wick", Vector3(x, 5, z), .094, .28, m.ember)
	for x in [28.4, 31, 33, 36, 37.6]:
		L.box(room.ruin, "nail_band", Vector3(x, 4, 15.5), Vector3(.14, .034, 2.46), m.iron, false)
	for x in [22, 27.6, 38.4, 43.3]:
		L.cylinder(abbey, "gallery_prop", Vector3(x, 1.88, 17.5), .24, 3.76, m.dark, true)
	for x in [22.2, 25.8]:
		L.box(abbey, "bell_post", Vector3(x, 6.5, 14.3), Vector3(.35, 5, .36), m.timber)
	L.box(abbey, "bell_beam", Vector3(24, 9, 14.3), Vector3(4.4, .32, .42), m.timber)
	for i in 6:
		L.cylinder(
			abbey,
			"little_bell",
			Vector3(24, 7.12 + .29 * i, 14.3),
			1.14 - .64 * sqrt(i / 5.0),
			.31,
			m.brass,
			false,
			24
		)
	for point: Vector3 in [ROPE, BELL]:
		L.cylinder(abbey, "bell_pull", point + Vector3.UP * 3, .044, 4, m.timber)
		L.cylinder(abbey, "grip", point + Vector3.UP * 1.2, .14, .44, m.brass)
		game._light(point + Vector3.UP * 2.2, AMBER, 2.3, 6)
	game._light(Vector3(28, 2.6, 32), AMBER, 3.2, 8)
	Signs.board(_sign(abbey, Vector3(28, 2.36, 35.44), PI, "SINGERS’ STAIR", AMBER), PI, m)
	_sign(abbey, ROPE + Vector3(0, 2.4, 0.06), 0, "SECOND HOUR   •   THE FIRE", BLUE)
	_sign(abbey, Vector3(25, 2.98, 12.6), 0, "FOUNDRY   •   BELL ABOVE", AMBER)
	(
		game
		. _inscription(
			Vector3(46, 0, 31.2),
			"THE RULE OF SILENCE",
			"At the first hour, the singers crossed above the nave. After the fire only the roof beam led to the bell. The sisters carried it there themselves."
		)
	)
	game._pickup(Vector3(48, 1.72, 23.5), "green", "bonaval_altar")
	game._enemy(Vector3(48, 0, 19.6), false, "bonaval_cantor", false, "acolyte")


static func _sync(room: Dictionary, st: Dictionary) -> void:
	var whole: bool = st.get("bonaval_past", false)
	room.past.visible = whole
	room.ruin.visible = not whole
	room.span.collision_layer = L.LAYER_WORLD if whole else 0
	room.timber.collision_layer = 0 if whole else L.LAYER_WORLD
	if st.get("bonaval_open", false):
		room.gate.collision_layer = 0
		room.gate.hide()


static func _reward(game) -> void:
	game._pickup(Vector3(26.4, 4.6, 16.3), "flask", "bonaval_bell_flask")
	game._pickup(Vector3(22.5, 4.6, 16.3), "mana", "bonaval_bell_mana")


static func interact(game, use := false) -> String:
	var p: Vector3 = game.player.global_position
	if p.x < 17 or p.z < 12:
		return ""
	var st: Dictionary = game._state()
	var room: Dictionary = game.level_root.get_meta("bonaval")
	var at_font := p.distance_to(FONT) < 2.42
	var at_rope := p.distance_to(ROPE) < 1.94
	if at_font or at_rope:
		var whole: bool = st.get("bonaval_past", false)
		var hint := "[ E ] RETURN TO THE FIRE" if whole else "[ E ] RECALL THE FIRST HOUR"
		if use:
			st.bonaval_past = not whole
			_sync(room, st)
			if "fourth_bowl" in game.story_flags and not "fourth_told" in game.story_flags:
				game.story_flags.append("fourth_told")
				if str(game.level_states.get("ch5_orchard", {}).get("heart_choice", "")) == "caelen":
					game.narrative.say("ILSE", "He knows who hid under that table. He has three names to ask his mother for.", 4.6, Color("e6d5ff"))
				else:
					game.narrative.say("CAELEN", "I was the fourth at that table. I have three names to ask my mother for.", 4.4, Color("c8dcff"))
			game._sound_at("bell", ROPE if at_rope else FONT, .64 if whole else 1.28)
			if whole:
				game._message("THE FIRE  •  A beam still reaches the little bell.", 3.5)
			else:
				game._message("FIRST HOUR  •  The singers cross from the south stair.", 3.5)
				(
					game
					. _story_event(
						"bonaval_singers",
						"THE MISSING VERSE",
						"I had the Watch cut their bell rope. The sisters sang the evacuation signal instead. I remember complaining that the sound carried through the stone."
					)
				)
		return hint
	if p.distance_to(BELL) < 2 and not st.get("bonaval_open", false):
		if use:
			st.bonaval_open = true
			_sync(room, st)
			_reward(game)
			game._sound_at("bell", BELL, .91)
			(
				game
				. _story_event(
					"bonaval_return",
					"ONE LONG, TWO SHORT",
					"I rang the sisters’ signal. A hammer answered from the Foundry. Then another, further off. Someone still knows the way out.",
					"FOUNDRY GATE OPEN  •  Drop down beneath the bell."
				)
			)
			for delay in [.88, 1.36]:
				var echo: Tween = room.gate.create_tween()
				echo.tween_interval(delay)
				echo.tween_callback(game._sound_at.bind("maul", Vector3(25, 1, 8), 1.25))
		return "[ E ] RING THE EVACUATION SIGNAL"
	return ""
