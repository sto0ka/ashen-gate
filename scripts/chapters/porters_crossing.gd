extends RefCounted

## The two crews once met halfway up the Nave to carry bronze from the foundry
## to the clock. The fixed galleries still work if the suspended span stays up.
const L = preload("res://scripts/level_builder.gd")
const EAST := Vector3(6.7, 0, 6.5)
const WEST := Vector3(-6.7, 0, 6.5)
const WEIGHT := Vector3(6.7, .54, 10.8)
const BRAKE := "tower_porters_brake"
const DECK := 3.5
const PARKED := 8.65
const AMBER := Color("ffcc90")
const BLUE := Color("93edff")


static func gallery_door(root: Node3D, x: float, north: float, south: float, m: Dictionary) -> void:
	# Cut a second-storey hatch. Keep the original wall intact at street level.
	for bounds: Vector2 in [Vector2(north, -4.4), Vector2(-1.6, south)]:
		L.box(
			root,
			"switchback_wall",
			Vector3(x, 7.85, (bounds.x + bounds.y) * .5),
			Vector3(1, 16.7, bounds.y - bounds.x),
			m.dark
		)
	L.box(root, "hatch_sill", Vector3(x, 1.35, -3), Vector3(1, 3.7, 2.8), m.dark)
	L.box(root, "hatch_lintel", Vector3(x, 11.45, -3), Vector3(1, 9.5, 2.8), m.dark)
	for z in [-4.4, -1.6]:
		L.box(root, "hatch_brass_edge", Vector3(x, 5.1, z), Vector3(1.12, 3.2, .11), m.brass, false)
	for side in [-1, 1]:
		_sign(
			root,
			Vector3(x + side * .57, 6.37, -3),
			side * PI * .5,
			"PORTERS’ WALK" if signf(x) == side else ("FOUNDRY" if x > 0 else "MOON-CLOCK"),
			AMBER,
			m
		)


static func _sign(root: Node3D, pos: Vector3, yaw: float, value: String, tint: Color, m: Dictionary) -> Label3D:
	var board := L.box(root, "enamel_plate", pos, Vector3(2.64, .55, .09), m.iron, false)
	board.rotation.y = yaw
	board.add_to_group(&"hung_plates")
	var text := Label3D.new()
	text.text = value
	text.font_size = 42
	text.pixel_size = .0049
	text.position.z = .052
	text.modulate = tint
	text.outline_size = 7
	board.add_child(text)
	return text


static func _rail(root: Node3D, a: Vector3, b: Vector3, m: Dictionary) -> void:
	var span := b - a
	var rail := L.box(root, "handrail", (a + b) * .5 + Vector3.UP, Vector3(.11, .13, span.length()), m.brass)
	rail.rotation.y = atan2(span.x, span.z)
	var posts := ceili(span.length() / 1.85)
	for i in range(posts + 1):
		L.box(root, "baluster", a.lerp(b, float(i) / posts) + Vector3.UP * .5, Vector3(.095, 1, .095), m.iron, false)


static func _walks(game, root: Node3D, m: Dictionary) -> void:
	# A continuous walk from the south of the Gallery to the Foundry altar.
	L.staircase(root, "porters_stair", Vector3(-18.4, 0, 10.4), Vector3(-18.4, DECK, 1.3), 2.8, m.timber, m.iron)
	L.slab(root, "west_turn", Rect2(-19.8, -4.4, 2.8, 5.7), DECK, m.timber, .3)
	_rail(root, Vector3(-19.75, DECK, -4.4), Vector3(-19.75, DECK, 1.3), m)
	_rail(root, Vector3(-17.05, DECK, -1.6), Vector3(-17.05, DECK, 1.3), m)
	_rail(root, Vector3(-19.8, DECK, -4.35), Vector3(-16.5, DECK, -4.35), m)
	_sign(root, Vector3(-18.4, 6.12, 1.72), 0, "PORTERS’ WALK", AMBER, m)
	# Fix the high stair sign to the masonry over the Gallery door.
	L.box(root, "bracket", Vector3(-18.4, 6.5, 1.5), Vector3(3.6, .2, .3), m.iron, false)
	for side in [-1, 1]:
		var x: float = side * 7.45
		L.slab(root, "stair_landing", Rect2(-17 if side < 0 else 6.15, -4.4, 10.85, 2.8), DECK, m.stone, .3)
		L.slab(root, "porters_walk", Rect2(x - 1.3, -1.6, 2.6, 6.4), DECK, m.timber, .3)
		_rail(root, Vector3(6.22 * side, DECK, -4.3), Vector3(6.22 * side, DECK, 2.2), m)
		_rail(root, Vector3(8.68 * side, DECK, -1.6), Vector3(8.68 * side, DECK, 4.75), m)
		_rail(root, Vector3(6.22 * side, DECK, -4.3), Vector3(8.68 * side, DECK, -4.3), m)
		_rail(root, Vector3(6.22 * side, DECK, 4.75), Vector3(8.68 * side, DECK, 4.75), m)
		for z in [-3.9, 4.36]:
			# Keep the posts outside the old flanking stairs.
			L.cylinder(root, "jack_post", Vector3(8.42 * side, 1.6, z), .21, 3.2, m.iron, true, 10)
			L.cylinder(root, "post_shoe", Vector3(8.42 * side, .23, z), .34, .46, m.brass)
		for z in [-2.95, 3.5]:
			L.box(root, "cross_timber", Vector3(x, 3.08, z), Vector3(2.8, .28, .25), m.iron, false)
		_sign(
			root,
			Vector3(x, 2.74, 4.82),
			0,
			"WEST  •  MOON" if side < 0 else "EAST  •  CROWN",
			BLUE if side < 0 else AMBER,
			m
		)
		game._light(Vector3(x, 5.65, -2.8), BLUE if side < 0 else AMBER, 1.9, 7.2)


static func _drum(root: Node3D, center: Vector3, radius: float, m: Dictionary) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = "winding_drum"
	wheel.position = center
	root.add_child(wheel)
	L.cylinder(wheel, "hub", Vector3.ZERO, radius * .22, .62, m.brass, false, 12).rotation.x = PI * .5
	var rim := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius * .78
	rim.mesh = mesh
	rim.rotation.x = PI * .5
	rim.material_override = m.copper
	wheel.add_child(rim)
	for i in 6:
		var a := i * PI / 6
		L.box(wheel, "spoke", Vector3.ZERO, Vector3(radius * 1.8, .105, .15), m.iron, false).rotation.z = a
		for side in [-1, 1]:
			var tooth := L.box(
				wheel, "ratchet", Vector3(cos(a), sin(a), 0) * radius * side, Vector3(.28, .132, .24), m.brass, false
			)
			tooth.rotation.z = a
	return wheel


static func _hoist(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	var deck := Node3D.new()
	deck.name = "porters_span"
	deck.position = Vector3(0, PARKED, 3.5)
	root.add_child(deck)
	room.deck = deck
	L.box(deck, "walking_boards", Vector3(0, -.15, 0), Vector3(12.3, .3, 2.6), m.timber)
	for x in range(-5, 6):
		L.box(deck, "strap", Vector3(x, -.15, 0), Vector3(.09, .31, 2.66), m.iron, false)
	for side in [-1, 1]:
		var z: float = 1.25 * side
		_rail(deck, Vector3(-6.15, 0, z), Vector3(6.15, 0, z), m)
		L.box(deck, "chord", Vector3(0, -.28, z), Vector3(12.3, .25, .19), m.brass, false)
		var x: float = 5.72 * side
		L.box(root, "hoist_tower", Vector3(7.4 * side, 12, 3.5), Vector3(.42, 7, .41), m.iron, false)
		L.box(root, "hoist_tie", Vector3(6.55 * side, 11.96, 3.5), Vector3(3.76, .44, 2.92), m.timber, false)
		room.drums.append(_drum(root, Vector3(x, 12.25, 5.08), 1.28, m))
		for off in [-1.17, 1.17]:
			# A steel cable disappears into each winding drum.
			room.cables.append(L.cylinder(root, "haul_cable", Vector3(x, 10, 3.5 + off), .06, 1, m.brass, false, 8))
		var gate := (
			L.box(root, "safety_gate", Vector3(side * 6.2, DECK + .55, 3.5), Vector3(.13, 1.1, 2.45), m.iron)
			as StaticBody3D
		)
		gate.set_meta("interact_hint", "PORTERS’ CROSSING  •  TWO SCALES BELOW")
		for face in [-1, 1]:
			_sign(gate, Vector3(.085 * face, 0, 0), face * PI * .5, "SCALES BELOW", AMBER, m)
		room.gates.append(gate)
		room.flags.append(_sign(root, Vector3(side * 7.45, 2.14, 4.82), 0, "", AMBER, m))
		for lug in [-1.0,1.0]:
			L.box(root, "sign_hanger", Vector3(side * 7.45 + lug, 2.62, 4.75), Vector3(.05,1.25,.08), m.brass, false)
		var plate := Vector3(side * 6.7, 0, 6.5)
		L.cylinder(root, "scale_ring", plate + Vector3.UP * .021, 1.13, .042, m.brass, false, 24)
		var press := L.cylinder(root, "scale", plate + Vector3.UP * .048, .94, .036, m.dark, false, 24)
		room.plates.append(press.get_child(0))
		for dx in [-.27, .27]:
			L.box(press, "boot", Vector3(dx, .024, 0), Vector3(.19, .024, .55), m.copper, false)
		var line := L.add_floor_conduit(
			root,
			PackedVector3Array(
				[plate + Vector3.FORWARD * 1.12, Vector3(side * 6.7, 0, 4.28), Vector3(side * 8.42, 0, 4.28)]
			),
			m.copper,
			m.mana,
			.14
		)
		room.lines.append(line)
		game._light(plate + Vector3.UP * 2.55, AMBER, 1.2, 4.35)
	_sign(deck, Vector3(0, -.24, 1.37), 0, "PORTERS’ CROSSING", AMBER, m)


static func _brake(game, root: Node3D, room: Dictionary, m: Dictionary) -> void:
	# Emergency release can be reached with a short axe swing or from the stairs.
	var pos := Vector3(8.48, 1.43, 7.0)
	L.cylinder(root, "brake_spindle", Vector3(pos.x, 1.14, pos.z - .27), .14, 2.28, m.iron)
	L.box(root, "brake_housing", pos + Vector3.FORWARD * .21, Vector3(.88, 1.4, .22), m.brass, false)
	_sign(root, pos + Vector3.UP * 1.02, 0, "BREAK TO DROP", Color("ff986e"), m)
	L.add_rotten_barricade(game, pos, BRAKE, Vector3(.68, 1.18, .23))
	var brake: RigidBody3D = game.breakables.back()
	room.brake = brake
	brake.get_child(0).material_override = m.blood
	brake.set_meta("loot", "none")
	brake.set_meta("interact_hint", "RED BRAKE  •  SMASH TO DROP THE CROSSING")
	for side in [-1, 1]:
		L.box(brake, "slash", Vector3(0, 0, .13), Vector3(.09, .94, .04), m.ember, false).rotation.z = (side * .56)
	var load := L.add_pushable_block(game, WEIGHT, "porters_ballast", Vector3(1.05, 1, 1.05), m.copper)
	load.set_meta("interact_hint", "PORTER’S WEIGHT  •  PUSH OR GRASP [G] ONTO A SCALE")
	L.cylinder(load, "handle", Vector3.UP * .59, .14, .27, m.brass)
	for z in [-.54, .54]:
		L.box(load, "scale_glyph", Vector3(0, 0, z), Vector3(.43, .43, .04), m.mana, false).rotation.z = (PI * .25)
	room.load = load


static func _notice(game, root: Node3D, m: Dictionary) -> void:
	# Interactions add a metre to the anchor, so use the foot of the post.
	var post := Node3D.new()
	post.name = "porters_notice"
	post.position = Vector3(4.55, 0, 7.7)
	root.add_child(post)
	L.cylinder(post, "notice_post", Vector3.UP * .7, .07, 1.4, m.brass)
	var sign := _sign(post, Vector3.UP * 1.5, 0, "NIGHT PORTERS", AMBER, m)
	sign.font_size = 34
	var writing := "A porter on each scale lowers the crossing. Since the levy I stand on one and push your weight onto the other. They say break the red brake in a fire. It cuts the bell rope. Who will call you home? — Lis"
	var entry := {
		"node": post,
		"title": "NIGHT PORTERS",
		"interact_hint": "[ E ] READ THE PORTERS’ SHIFT BOARD",
		"writing": writing
	}
	game.inscriptions.append(entry)


static func _height(room: Dictionary, height: float) -> void:
	room.deck.position.y = height
	for cable: Node3D in room.cables:
		cable.position.y = (12.0 + height) * .5
		cable.scale.y = 12.0 - height
	for wheel: Node3D in room.drums:
		wheel.rotation.z = signf(wheel.position.x) * (PARKED - height) / 1.1


static func _land(room: Dictionary) -> void:
	_height(room, DECK)
	for body in room.deck.get_children():
		if body is StaticBody3D:
			body.collision_layer = L.LAYER_WORLD
	for gate: StaticBody3D in room.gates:
		gate.collision_layer = 0
		gate.hide()
	for label: Label3D in room.flags:
		label.text = "CROSSING OPEN"
		label.modulate = BLUE


static func _pressed(game, plate: Vector3, load: RigidBody3D) -> bool:
	var feet: Vector3 = game.player.global_position - plate
	if absf(feet.y) < .16 and feet.length_squared() < 1.16:
		return true
	if game.held_body == load or load.linear_velocity.length_squared() > .64:
		return false
	var delta := load.global_position - plate
	return absf(delta.y - .5) < .12 and Vector2(delta.x, delta.z).length() < .98


static func _lamp(room: Dictionary, m: Dictionary, index: int, on: bool) -> void:
	room.plates[index].material_override = m.mana if on else m.dark
	room.flags[index].modulate = BLUE if on else AMBER
	room.flags[index].text = "WEIGHT SET" if on else "NEEDS WEIGHT"
	L.set_floor_conduit_powered(room.lines[index], on)


static func _step(game, room: Dictionary, st: Dictionary) -> void:
	if (
		st.porters_lowered
		or game.hp <= 0
		or game.pause_menu.visible
		or game.map_overlay.visible
		or game.journal_panel.visible
	):
		return
	var forced: bool = st.broken.has(BRAKE)
	var both := true
	for i in 2:
		var down := _pressed(game, WEST if i == 0 else EAST, room.load)
		if down != room.down[i]:
			room.down[i] = down
			_lamp(room, game.mats, i, down)
			game._sound_at("lever", WEST if i == 0 else EAST, 1.3 if down else .8)
		both = both and down
	room.balance = room.balance + 1 if both else 0
	if not forced and room.balance < 5:
		return
	st.porters_lowered = true
	for i in 2:
		_lamp(room, game.mats, i, true)
		room.flags[i].text = "LOWERING"
	if forced:
		game._sound_at("chain_snap", room.deck.global_position)
		var memory := "The walk dropped. The rope parted. On the tower’s list Lis had a partner. On the scales she had a lump of brass."
		game._story_event("porters_break", "THE FIRE BRAKE", memory, "BRAKE BROKEN  •  PORTERS’ CROSSING DESCENDING")
	else:
		var brake: RigidBody3D = room.brake
		game.breakables.erase(brake)
		brake.collision_layer = 0
		brake.hide()
		game._sound_at("bell", WEST, 1.2)
		game._sound_at("bell", EAST, .8)
		var memory := "I’d made both scale pans to fit a pair of boots. Someone filed down the edges of a dead weight to fit one of them. Lis had kept a second flask up there all the same."
		game._story_event("porters_balance", "TWO ON SHIFT", memory, "TWO ON SHIFT  •  PORTERS’ CROSSING DESCENDING")
	var tween: Tween = room.deck.create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var lower := func(height: float): _height(room, height)
	var motion := tween.tween_method(lower, PARKED, DECK, .65 if forced else 2.1)
	motion.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if forced else Tween.EASE_IN_OUT)
	tween.tween_callback(
		func() -> void:
			_land(room)
			if not forced:
				game._pickup(Vector3(0, 4.12, 3.5), "flask", "porters_share")
			game._sound_at("iron_release", room.deck.global_position)
	)


static func build(game, root: Node3D, st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var room: Dictionary = {
		"gates": [],
		"flags": [],
		"cables": [],
		"drums": [],
		"plates": [],
		"lines": [],
		"down": [false, false],
		"balance": 0
	}
	root.set_meta("porters_crossing", room)
	_walks(game, root, m)
	_hoist(game, root, m, room)
	_notice(game, root, m)
	_transmission(game, root, st, m)
	_choir_organ(game, root, st, m)
	# A quicksave between smashing the catch and the next sensor tick still counts.
	if st.broken.has(BRAKE):
		st.porters_lowered = true
	if st.porters_lowered:
		_land(room)
		for i in 2:
			_lamp(room, m, i, true)
			room.flags[i].text = "CROSSING OPEN"
		if not st.broken.has(BRAKE):
			game._pickup(Vector3(0, 4.12, 3.5), "flask", "porters_share")
		return
	_height(room, PARKED)
	for child in room.deck.get_children():
		if child is StaticBody3D:
			child.collision_layer = 0
	_brake(game, root, room, m)
	for i in 2:
		_lamp(room, m, i, false)
	L.watch_puzzle(room.deck, func() -> void: _step(game, room, st))


static func _transmission(game, root: Node3D, st: Dictionary, m: Dictionary) -> void:
	var drive := _drum(root, Vector3(-25.4, 5.35, -8.95), 2.55, m)
	var follower := _drum(root, Vector3(-21.5, 5.35, -8.95), 1.35, m)
	L.box(root, "drive_beam", Vector3(-23.8, 5.35, -9.31), Vector3(13, .39, .26), m.iron, false)
	L.watch_puzzle(
		drive,
		func() -> void:
			if st.gear_frozen or st.wards.has("ward_1") or game.pause_menu.visible:
				return
			drive.rotation.z += .021
			follower.rotation.z -= .04
	)
	for x in [24.5, 31.5]:
		L.box(root, "runner", Vector3(x, 9.35, 4.2), Vector3(.32, .44, 14.7), m.timber, false)
		for z in [1.2, 9.95]:
			L.cylinder(root, "suspension", Vector3(x, 10, z), .13, 1.43, m.iron)
	L.box(root, "bridge_crane", Vector3(28, 8.94, 6.6), Vector3(8.2, .48, .44), m.copper, false)
	var wheel := _drum(root, Vector3(27.5, 8.96, 6.99), 1.1, m)
	var sling := Node3D.new()
	sling.name = "casting_sling"
	root.add_child(sling)
	for x in [25.9, 29.1]:
		L.hanging_chain(sling, Vector3(x, 8.7, 6.6), Vector3(x, 4.4, 6.6), .1, m.iron)
	L.box(sling, "sling", Vector3(27.5, 4.4, 6.6), Vector3(3.8, .29, .38), m.brass, false)
	if st.wards.has("ward_2"):
		sling.position.y = 2.3
	else:
		L.watch_puzzle(
			sling,
			func() -> void:
				if st.wards.has("ward_2") and sling.position.y < 2.3:
					sling.position.y = minf(2.3, sling.position.y + .05)
					wheel.rotation.z += .05
		)


static func _choir_organ(game, root: Node3D, st: Dictionary, m: Dictionary) -> void:
	var stops: Array[MeshInstance3D] = []
	for side in [-1, 1]:
		var x: float = side * 9.4
		L.box(root, "wind_chest", Vector3(x, 7.4, -27.48), Vector3(10.2, 2.8, .57), m.timber, false)
		for i in 13:
			var height: float = 3.55 + absf(i - 6) * .54
			var pipe := L.cylinder(
				root,
				"organ_pipe",
				Vector3(x + (i - 6) * .715, 8.05 + height * .5, -27.08),
				.295,
				height,
				m.copper if i % 2 else m.brass,
				false,
				12
			)
			for y in [.15, height - .09]:
				L.cylinder(pipe, "lip", Vector3.UP * (y - height * .5), .33, .115, m.iron)
			L.box(pipe, "mouth", Vector3(0, .43 - height * .5, .274), Vector3(.26, .19, .07), m.dark, false)
		for i in 3:
			var gem := L.box(
				root, "organ_stop", Vector3(x + (i - 1) * 2.3, 7.35, -27.12), Vector3(.6, .6, .17), m.dark, false
			)
			gem.rotation.z = PI * .25
			stops.append(gem.get_child(0))
		game._light(Vector3(x, 10, -25.3), BLUE if side < 0 else AMBER, 2.6, 7.8)
	# Tiers of oak choir stalls leave the central aisle and candle vigil open.
	for z in [-14.6, -17.6, -20.6]:
		var pew := L.box(root, "choir_stall", Vector3(10, 6.28, z), Vector3(3.85, .56, .7), m.timber)
		L.box(pew, "choir_back", Vector3(0, .36, .3), Vector3(3.85, .88, .12), m.timber, false)
		for dx in [-1.85, 0, 1.85]:
			L.box(pew, "stall_cheek", Vector3(dx, .37, 0), Vector3(.12, .92, .83), m.dark, false)
			L.cone(pew, "finial", Vector3(dx, 1, .24), .114, .02, .39, m.brass)
	var tones := [m.mana, m.brass, m.portal]
	L.watch_puzzle(
		stops[0],
		func() -> void:
			var count: int = 3 if st.wards.has("ward_3") else game.bell_sequence_step
			for i in stops.size():
				stops[i].material_override = tones[i % 3] if i % 3 < count else m.dark
	)
