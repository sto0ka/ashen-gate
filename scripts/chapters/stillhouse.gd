extends RefCounted

## A continuous side level between the Clockwork Gallery and the Lower Nave.
const L = preload("res://scripts/level_builder.gd")
const AMBER := Color("ffbd65")
const COLD := Color("77eee2")
const VALVE := Vector3(-32.2, 2.5, 16.4)
const PIPE := Vector3(-20, 1.3, 19.25)
const TAPS := [Vector3(-26, 0, 29), Vector3(-32.5, 0, 24.8), Vector3(-19.7, 0, 29)]
const ROUTE := ["BENCH  →  WATCH", "WATCH  →  QUAY", "QUAY  →  HOMES"]
const WORDS := ["Master, I found your little bypass.", "You said to cut it if the Watch ever came for us.", "I used it to send them down the wrong street."]

static func build(game, root: Node3D, st: Dictionary) -> void:
	st.stillhouse_step = clampi(int(st.stillhouse_step), 0, TAPS.size())
	if st.stillhouse_step > 0 or st.stillhouse_frozen:
		st.stillhouse_vented = true
	var m: Dictionary = game.mats
	L.slab(root, "stillhouse_floor", Rect2(-34, 11.9, 18.08, 19.1), 0, m.floor)
	L.box(root, "stillhouse_roof", Vector3(-25, 8.8, 21.5), Vector3(18.2, .8, 19.5), m.dark)
	L.box(root, "stillhouse_west", Vector3(-34, 4, 21.5), Vector3(1, 9, 19.8), m.dark)
	L.box(root, "stillhouse_south", Vector3(-25, 4, 31), Vector3(18, 9, 1), m.dark)
	L.box(root, "stillhouse_east", Vector3(-16, 4, 28.5), Vector3(1, 9, 6), m.dark)
	# Clockwork Gallery threshold and pressure chamber, aligned across the aisle.
	for z: float in [12, 20]:
		L.box(root, "pump_west", Vector3(-29.5, 4, z), Vector3(9, 9, 1), m.dark)
		L.box(root, "pump_east", Vector3(-17.5, 4, z), Vector3(3, 9, 1), m.dark)
		L.box(root, "pump_header", Vector3(-22, 6.4, z), Vector3(6, 4.4, 1), m.dark)
		L.archway(root, "pump_arch", Vector3(-22, 0, z), 5.7, 3.7, 1.15, m.stone, m.brass)
	_sign(root, Vector3(-22, 4.34, 11.12), PI, "THE STILLHOUSE", AMBER, m.iron)
	_sign(root, Vector3(-22, 4.34, 19.12), PI, "PRESSURE LOCK", COLD, m.iron)
	_sign(root, Vector3(-22, 4.34, 20.88), 0, "CLOCKWORK GALLERY", AMBER, m.iron)
	L.add_trigger_volume(game, Vector3(-22, 1.5, 13.1), Vector3(5, 3, 1), "stillhouse_enter", "",
		"stillhouse_map", "THE STILLHOUSE", "Pell wired the Watch tubes backwards. A voice from the workshop could reach every house below. Bleed the pressure upstairs or freeze the leaking pipe. Then follow the signal from the bench to the homes.",
		"THE STILLHOUSE  •  OPTIONAL\nVent the line upstairs or freeze the leaking pipe.", "bell")
	for z: float in [14.2, 18.6, 23.5, 28.7]:
		L.vaulted_rib(root, Vector3(-25, 4.85, z), 17, 3.7, m.stone, m.brass)
	L.staircase(root, "stillhouse_stair", Vector3(-25.6, 0, 16.4), Vector3(-30.3, 2.5, 16.4), 2.5, m.stone, m.iron)
	L.slab(root, "bleed_platform", Rect2(-34, 12.5, 3.49, 7), 2.5, m.iron)
	var handle := L.lever(root, "bleed_valve", VALVE, m.copper, m.brass, "[E] BLEED THE LINE")
	_sign(root, VALVE+Vector3(0, 2.1, 0), PI*.5, "BLEED", AMBER, m.iron)
	L.hanging_chain_lamp(game, root, Vector3(-30, 5.9, 16.4), 2.4, AMBER, 4, 10)
	var pipe := L.cylinder(root, "stillhouse_inlet", PIPE, .38, 2.6, m.copper, true, 16)
	pipe.set_meta("interact_hint", "LEAKING INLET  •  FREEZE [RMB]")
	for y: float in [-1.1, -.22, .22, 1.1]:
		L.cylinder(pipe, "seal", Vector3.UP*y, .45, .1, m.brass, false, 16)
	var jet := L.add_steam_jet(root, PIPE+Vector3(0, 0, -.4), Vector3(0, .38, -1))
	var glow: OmniLight3D = game._light(PIPE+Vector3(0, 1, -1), COLD, 3.2, 7)
	var lock := _shutter(root, Vector3(-22, 0, 20), 0, m)
	# The return door is flush with the Nave's western wall.
	var door := _shutter(root, Vector3(-16, 0, 23.5), PI*.5, m)
	_sign(root, Vector3(-15.36, 4.5, 23.5), PI*.5, "STILLHOUSE  ·  SERVICE EXIT", AMBER, m.iron)
	_sign(root, Vector3(-16.64, 4.5, 23.5), -PI*.5, "LOWER NAVE", AMBER, m.iron)
	var lamps: Array[MeshInstance3D] = []
	for i in TAPS.size():
		var tap := L.lever(root, "tube_%d" % i, TAPS[i], m.iron, m.brass, ROUTE[i])
		tap.rotation.y = PI*.5 if i == 1 else PI
		var mouth := L.cone(tap, "speaking_tube", Vector3(0, 2.5, 0), .16, .64, 1.3, m.brass, 16)
		mouth.rotation.x = PI*.5
		var lens := L.cylinder(mouth, "lens", Vector3.UP*.66, .29, .05, m.ember, false, 18)
		lamps.append(lens.get_child(0))
		L.box(tap, "route_plate", Vector3(0, 1.65, .45), Vector3(2.1, .43, .12), m.iron, false)
		for side in [-1, 1]:
			L.cylinder(tap, "return_pipe", Vector3(side*.38, 3.6, -.61), .075, 7.2, m.brass, false, 10)
		_sign(tap, Vector3(0, 1.65, .53), 0, ROUTE[i], AMBER)
		L.cylinder(tap, "riser", Vector3(0, 4.9, -.59), .16, 5, m.copper, false, 10)
		for y: float in [3, 4.7, 6.9]:
			L.cylinder(tap, "joint", Vector3(0, y, -.59), .24, .14, m.brass, false, 12)
	L.hanging_chain_lamp(game, root, Vector3(-26, 4.85, 25), 3.45, COLD, 5.5, 13)
	game._torch(Vector3(-30.8, 2, 29.7))
	game._torch(Vector3(-17.2, 2, 26.6))
	L.add_alchemical_font(game, Vector3(-30, 0, 21.8))
	game._pickup(Vector3(-32.1, 3.1, 18.2), "mana", "stillhouse_mana")
	root.set_meta("stillhouse", {"lock":lock, "door":door, "pipe":pipe, "jet":jet, "glow":glow,
		"arm":handle.get_meta("lever_arm"), "lamps":lamps})
	_sync(game, st, false)


static func _shutter(root: Node3D, pos: Vector3, yaw: float, m: Dictionary) -> StaticBody3D:
	var gate := L.box(root, "stillhouse_gate", pos+Vector3.UP*2, Vector3(4.7, 4, .36), m.iron) as StaticBody3D
	gate.rotation.y = yaw
	for x: float in [-1.7, -.85, 0, .85, 1.7]:
		L.box(gate, "brace", Vector3(x, 0, 0), Vector3(.095, 4, .49), m.brass, false)
	for side in [-1, 1]:
		L.box(gate, "seal", Vector3(0, 0, side*.26), Vector3(.62, .62, .06), m.copper, false).rotation.z = PI*.25
	return gate


static func _sign(parent: Node3D, pos: Vector3, yaw: float, text: String, tint: Color, metal: Material = null) -> void:
	if metal != null:
		var plate := L.box(parent, "sign_plate", pos-Vector3.BACK.rotated(Vector3.UP, yaw)*.055, Vector3(3.4, .46, .09), metal, false)
		plate.rotation.y = yaw
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = yaw
	label.text = text
	label.font_size = 38
	label.pixel_size = .005
	label.outline_size = 9
	label.modulate = tint
	parent.add_child(label)


static func _sync(game, st: Dictionary, animate: bool) -> void:
	var room: Dictionary = game.level_root.get_meta("stillhouse")
	var released: bool = st.stillhouse_vented
	room.jet.emitting = not released
	room.glow.light_energy = .65 if released else 3.2
	if released:
		room.arm.rotation.x = -.75
		room.pipe.set_meta("interact_hint", "PRESSURE RELEASED")
		if st.stillhouse_frozen:
			room.pipe.get_child(0).material_override = game.mats.ice
	for i in room.lamps.size():
		room.lamps[i].material_override = game.mats.mana if i < st.stillhouse_step else game.mats.ember
	for gate: StaticBody3D in [room.lock, room.door]:
		var open: bool = released if gate == room.lock else st.stillhouse_step == 3
		if not open or gate.collision_layer == 0:
			continue
		gate.collision_layer = 0
		if animate:
			game._sound_at("iron_release", gate.global_position)
			gate.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(gate, "position:y", 6.0, .85)
		else:
			gate.position.y = 6.0


static func release(game, frozen: bool) -> void:
	var st: Dictionary = game._state()
	if st.stillhouse_vented:
		return
	st.stillhouse_vented = true
	st.stillhouse_frozen = frozen
	_sync(game, st, true)
	game._sound("frost" if frozen else "lever")
	game._message("PRESSURE RELEASED  •  ROUTE PELL’S VOICE FROM BENCH TO HOMES", 4.0)


static func interact(game, use := false) -> String:
	var pos: Vector3 = game.player.global_position
	var st: Dictionary = game._state()
	if pos.x > -16 and pos.distance_to(Vector3(-16, 0, 23.5)) < 2.6 and st.stillhouse_step < 3:
		return "BARRED INSIDE  •  ENTER FROM THE CLOCKWORK GALLERY"
	if not st.stillhouse_vented:
		if pos.distance_to(VALVE) < 2.1:
			if use:
				release(game, false)
			return "[ E ] BLEED THE PRESSURE LINE"
		if pos.distance_to(Vector3(-22, 0, 18)) < 3.3:
			return "FREEZE THE LEAK [RMB] OR CLIMB TO THE BLEED VALVE"
	elif st.stillhouse_step < 3:
		for i in TAPS.size():
			if pos.distance_to(TAPS[i]) < 2.1:
				if use:
					_route(game, st, i)
				return "[ E ] %s  •  RELAY %d / 3" % [ROUTE[i], st.stillhouse_step + 1]
	elif pos.distance_to(TAPS[0]) < 2.1 and not game.story_flags.has("pell_reply"):
		if use and game.story_director.start_sequence("ch2_tower/pell_reply"):
			game._story_event("pell_reply", "THE REPLY",
				"Pell asked if she could hear him from the archive stair. Seraphina was afraid the Watch would be listening. Tonight I held the line open for her. “Yes, Pell. Clear as a bell.”")
		return "[ E ] HOLD THE LINE OPEN FOR SERAPHINA"
	return ""


static func _route(game, st: Dictionary, i: int) -> void:
	if i != st.stillhouse_step:
		game._sound("lever", .65)
		game._message("LINE DISCONNECTED  •  NEXT  %s" % ROUTE[st.stillhouse_step], 2.8)
		return
	st.stillhouse_step += 1
	_sync(game, st, true)
	game._sound_at("bell", TAPS[i], .75 + .18*i)
	game._message("PELL  ·  “%s”" % WORDS[i], 4.0)
	if st.stillhouse_step == 3:
		game._story_event("stillhouse_relay", "THE WRONG STREET",
			"I taught Pell to leave a bypass in every listening plate. The winter before my exile he sent the Watch to an empty street. From the homes beyond the quay came the sound of a hundred bolts sliding shut. All this time I’ve been telling people he died trying to mend a clock.")
		game.narrative.show_style_banner("NAVE SHORTCUT OPEN  •  SERAPHINA IS CALLING THE BENCH", COLD)
