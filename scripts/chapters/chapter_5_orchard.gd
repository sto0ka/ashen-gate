extends RefCounted

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Skyline = preload("res://scripts/chapters/hollow_skyline.gd")
const Canopy = preload("res://scripts/chapters/orchard_canopy.gd")
const Hospital = preload("res://scripts/chapters/orchard_hospital.gd")
const Mill = preload("res://scripts/chapters/orchard_mill.gd")
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
const Echo = preload("res://scripts/chapters/orchard_echo.gd")
const Dressing = preload("res://scripts/chapters/orchard_dressing.gd")
const PARTS = [Canopy, Hospital, Mill, Heart, Echo]
const COIL_LABELS := ["I   •   CATCH IN CHORUS", "II   •   RELEASE IN CALM"]
const PERIOD := 22.0
const NORTH := Vector3(0, 0, -16)
const RETURN := Vector3(0, 0, 36)
const GOLD := Color("ffc678")
const JADE := Color("76ffd9")


static func default_state() -> Dictionary:
	return {
		"hospital_done": false,
		"mill_done": false,
		"heart_done": false,
		"graft_choice": "",
		"mill_method": "",
		"heart_choice": "",
		"season": 0.0,
		"open_roots": false,
		"chimes": 0
	}


static func phase(st: Dictionary) -> String:
	return "chorus" if st.season >= 15 else ("warning" if st.season >= 12 else "calm")


static func status(st: Dictionary) -> String:
	if st.get("heart_lead", false):
		return "CHAPTER V COMPLETE"
	if phase(st) == "chorus":
		return "CHORUS   •   %ds" % ceili(PERIOD - st.season)
	return "CHORUS IN %ds" % ceili(15 - st.season)


static func build(game, st: Dictionary) -> void:
	var root: Node3D = game.level_root
	var o := {"lamps": [], "signal_time": 0.0, "played": []}
	root.set_meta("orchard", o)
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = Vector3(0, .08, 34)
	game.story_director.register_arrival("orchard_from_quay", marker)
	var gate := L.add_transition_zone(
		root, Transform3D(Basis(), RETURN + Vector3.UP * 1.5), Vector3(6, 3, 1.5), "orchard_to_quay"
	)
	game.story_director.register_transition(
		gate,
		gate.get_meta("aperture"),
		{
			"id": "orchard_to_quay",
			"label": "THE LOCKYARD",
			"destination": "ch4_hollow",
			"arrival_id": "quay_from_orchard",
			"safe_return_id": "orchard_from_quay",
			"direction_local": Vector3.BACK
		}
	)
	var stair := Marker3D.new()
	root.add_child(stair)
	stair.position = Heart.ROOT_STAIR + Vector3(0, .08, 1.3)
	stair.rotation.y = PI
	game.story_director.register_arrival("from_register", stair)
	var upper := L.add_transition_zone(
		root,
		Transform3D(Basis(), Heart.ROOT_STAIR + Vector3(2.6, 3, -1.8)),
		Vector3(1.8, 3, 1.5),
		"to_register"
	)
	game.story_director.register_transition(
		upper,
		upper.get_meta("aperture"),
		{
			"id": "to_register",
			"label": "THE REGISTER",
			"destination": "ch6_register",
			"arrival_id": "from_roots",
			"safe_return_id": "from_register",
			"direction_local": Vector3.FORWARD,
			"is_open": func() -> bool: return can_climb(game, st)
		}
	)
	_garden(game, root, o)
	_porter_tally(game, root, o)
	_gift(game, st)
	for module in PARTS:
		module.build(game, root, st)
	_coils(game, st, o)
	o.opening = 1.0 if st.mill_done and st.hospital_done else 0.0
	_sync(o, st)
	if "orchard_arrival" not in game.story_flags:
		var mark: bool = game.level_states.ch4_hollow.get("lk_choice", "") == "mark"
		var line := (
			"The gate didn't recognise me. My own hand on the latch and it asked for a stranger."
			if mark
			else "The harbour went dark behind me. I could still hear the oars."
		)
		var harbour: Dictionary = game.level_states.ch4_hollow
		var iron := " I set the name-iron down on the raft. It belongs to the harbour." if harbour.get("carrying", false) else ""
		harbour["carrying"] = false
		(
			game
			. _story_event(
				"orchard_arrival",
				"THE FRUIT REMEMBERS",
				(
					line + iron
					+ " Ilse answered my knock. Once, twice, once. From the branches above the two stairs. The hospital on my left and the mill on my right both feed the roots of the Mother Tree."
				)
			)
		)
		game._message(line, 5)


# A freight tally left on the hospital side of the approach. The spacing
# teaches the supper knock even with sound off. Playing it never rings a bell.
const TALLY := Vector3(-3.3, .78, 26.25)
const KNOCKS := [0.0, .72, .94, 1.66]


static func _porter_tally(game, root: Node3D, o: Dictionary) -> void:
	var quay: Dictionary = game.level_states.get("ch4_hollow", {})
	if quay.get("porter_choice", "") != "help" or quay.get("porter_ready", false) != true:
		return
	var m: Dictionary = game.mats
	var board := L.box(root, "noll_tally", TALLY, Vector3(1.42, .18, .16), m.timber, false)
	o.tally = {"pins": [], "next": KNOCKS.size(), "elapsed": 2.0}
	for t in KNOCKS:
		var x: float = (t - .83) * .74
		L.cylinder(board, "cord", Vector3(x, -.26, 0), .016, .38, m.timber, false, 6)
		var pin := L.cylinder(board, "knocker", Vector3(x, -.49, 0), .068, .21, m.brass, false, 8)
		o.tally.pins.append(pin.get_child(0))
	var freight := Skyline.sign(board, Vector3(0, 0, .14), "NOLL   •   NIGHT DELIVERY")
	freight.pixel_size = .0024
	freight.visibility_range_end = 6.0
	Signs.board(freight, 0, m)


static func _knock(game, tally: Dictionary, delta: float) -> void:
	tally.elapsed += delta
	while tally.next < KNOCKS.size() and tally.elapsed >= KNOCKS[tally.next]:
		var pin: Node3D = tally.pins[tally.next]
		game._sound_at("key_turn", pin.global_position, .82)
		tally.next += 1
	for i in tally.pins.size():
		var pin: MeshInstance3D = tally.pins[i]
		var age: float = tally.elapsed - KNOCKS[i]
		pin.material_override = game.mats.ember if age >= 0 and age < .17 else game.mats.brass


static func _garden(game, root: Node3D, o: Dictionary) -> void:
	L.slab(root, "courtyard", Rect2(-14, -14, 28, 28), 0, game.mats.floor)
	L.slab(root, "approach", Rect2(-8, 14, 16, 24), 0, game.mats.stone)
	L.slab(root, "north_path", Rect2(-3, -18, 6, 4), 0, game.mats.floor)
	for side in [-1, 1]:
		L.slab(root, "path", Rect2(-18 if side < 0 else 14, -3, 4, 6), 0, game.mats.floor)
	o.gate = L.box(root, "roots", NORTH + Vector3.UP * 3, Vector3(6, 6, .8), game.mats.timber)

	var m: Dictionary = game.mats
	var env: Environment = game.world_env
	env.fog_light_color = Color("30665d")
	env.fog_density = .012
	env.volumetric_fog_albedo = Color("467577")
	env.ambient_light_color = Color("b8cfc1")
	var sky := env.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("zenith", Color("081e30"))
	sky.set_shader_parameter("horizon", Color("ffae76"))
	# The causeway is a high island over the flooded nursery. Catch slips below it.
	L.slab(root, "nursery_bed", Rect2(-66, -68, 132, 110), -3.4, m.basalt)
	L.box(root, "nursery_pool", Vector3(0, -1.8, -12), Vector3(131, .12, 109), m.water, false)
	L.archway(root, "door_back", Vector3(0, 0, 36.9), 7, 6, 1, m.dark, m.brass)
	L.veil(L.box(root, "door_mirror", Vector3(0, 3, 37.4), Vector3(7, 6, .24), m.portal))
	Signs.board(Skyline.sign(root, Vector3(0, 6.55, 36.115), "THE LOCKYARD"), PI, m)
	for z in [-66, 40]:
		L.box(root, "orchard_end", Vector3(0, 0, z), Vector3(130, 14, 2), m.basalt)
	for x in [-64, 64]:
		L.box(root, "orchard_bank", Vector3(x, 0, -12), Vector3(2, 14, 110), m.basalt)
	for side in [-1, 1]:
		for z in [19, 26, 33]:
			_trunk(root, Vector3(side * 6, 0, z))
		for z in [26, 20, 14]:
			var pos := Vector3(side * 3.3, 0, z)
			L.cylinder(root, "lantern_foot", pos + Vector3.UP * .43, .29, .86, m.dark, true, 8)
			L.cylinder(root, "lantern_glass", pos + Vector3.UP * 1.08, .21, .46, m.ember)
			L.cone(root, "lantern_cap", pos + Vector3.UP * 1.48, .46, .05, .38, m.brass, 8)
			o.lamps.append(game._light(pos + Vector3.UP * 1.36, GOLD, 3.5, 7))
		for z in [-8, 8]:
			_trunk(root, Vector3(side * 8, 0, z))
			game._light(Vector3(side * 8, 3.2, z), GOLD, 4, 10)
		L.box(root, "runnel", Vector3(side * 2.6, .016, 24), Vector3(.12, .026, 19.5), m.brass, false)
		for z in [-9, 9]:
			L.box(root, "hedge", Vector3(14 * side, 1, z), Vector3(.55, 2, 12), m.dark)
		L.box(root, "root_wing", Vector3(10.5 * side, 2, -15), Vector3(15, 8, 2), m.basalt)
		L.archway(root, "garden_door", Vector3(15 * side, 0, 0), 7, 5.8, 1, m.dark, m.brass, PI * .5)
		var route := Skyline.sign(root, Vector3(15 * side, 5.1, 0), "HOSPITAL" if side < 0 else "WINDMILL")
		Signs.board(route, -side * PI * .5, m, {"chain": .7, "both": true})
		L.staircase(
			root,
			"belfry_steps",
			Vector3(11.8 * side, 0, 11.45),
			Vector3(11.8 * side, 3, 5.45),
			2.5,
			m.timber,
			m.brass
		)
		for x in [4.6, 10.2]:
			L.cylinder(root, "bell_walk_column", Vector3(side * x, 1.4, 4), .34, 2.8, m.stone, true, 8)
			L.cylinder(root, "capital", Vector3(side * x, 2.55, 4), .55, .4, m.brass)
		game._light(Vector3(side * 5, 2, 3), JADE, 3, 7)
		L.box(root, "orchard_verge", Vector3(side * 10.9, .5, 14), Vector3(6, .98, .35), m.stone)
		L.box(root, "rim", Vector3(side * 7.85, .5, 25.9), Vector3(.3, 1, 23.7), m.dark)
	_ornament(root, m, o)
	# Keep the floor clear. The brass ribs end just above the two piers.
	L.vaulted_rib(root, Vector3(0, 1.96, 4), 9.2, .88, m.dark, m.brass)
	L.add_alchemical_font(game, Vector3(-4, 0, 10.5))
	L.slab(root, "bell_walk", Rect2(-13.2, 2.6, 26.4, 2.9), 3, m.timber, .32)
	for z in [2.66, 5.44]:
		L.box(root, "gilt_edge", Vector3(0, 2.84, z), Vector3(26.6, .13, .1), m.brass, false)
	L.vaulted_rib(root, NORTH + Vector3(0, 4, 1), 7, 3.4, m.dark, m.copper)
	L.archway(root, "mother_arch", NORTH, 7, 7.2, 1.3, m.stone, m.brass)
	Signs.board(Skyline.sign(root, NORTH + Vector3(0, 7.34, 1.292), "MOTHER TREE"), 0, m)
	o.mana = m.mana
	o.brass = m.brass
	o.runes = []
	for i in 2:
		var x := float(i * 2 - 1) * 1.5
		var rune := L.box(o.gate, "root_seal", Vector3(x, .2, .46), Vector3(.75, .75, .14), m.brass, false)
		rune.rotation.z = PI / 4
		o.runes.append(rune.get_child(0))
		game._light(Vector3(x, 4, -13), JADE, 3.5, 7)
	for i in 11:
		var root_strand := L.cylinder(
			o.gate, "strand", Vector3((i - 5) * .51, .15, .23), .29, 6.5, m.timber, false, 7
		)
		root_strand.rotation.z = sin(i * 1.6) * .14
	o.notes = []
	for i in 2:
		var pos := Vector3(-3 if i == 0 else 3, 3, 3)
		L.cylinder(root, "carillon", pos + Vector3.UP * .52, .28, 1.04, m.dark, true)
		L.cone(root, "chime", pos + Vector3.UP * 1.32, .48, .18, .64, m.brass, 14)
		o.notes.append(L.cylinder(root, "voice", pos + Vector3.UP * 1.02, .49, .08, m.mana))
		var number := Skyline.sign(root, pos + Vector3(0, .66, .34), "I" if i == 0 else "II")
		Signs.board(number, 0, m, {"mat": m.iron})
	var signal_title := Skyline.sign(root, Vector3(0, 3.84, 2.68), "THE NIGHT SIGNAL")
	signal_title.pixel_size = .0044
	Signs.board(signal_title, 0, m)
	o.score = []
	for i in 3:
		var stud := L.box(
			root, "signal_stud", Vector3((i - 1) * .33, 3.55, 2.66), Vector3(.16, .16, .16), m.brass, false
		)
		stud.rotation.z = PI * .25
		o.score.append(stud.get_child(0))
	L.box(root, "signal_board", Vector3(0, 3.5, 2.55), Vector3(2.2, .98, .14), m.dark, false)
	# The eastern lamp from Chapter IV reaches the bank, even after the barge goes dark.
	var lit: bool = "home_light" in game.story_flags
	var dark: bool = game.level_states.ch4_hollow.get("barge_dark", false)
	if lit or not dark:
		var lamp := Vector3(5, 1.1, 30)
		L.cylinder(root, "landing_beacon", lamp, .35, 2.2, m.copper, true, 8)
		L.cylinder(root, "landing_glass", lamp + Vector3.UP * 1.45, .27, .75, m.ember)
		game._light(lamp + Vector3.UP * 1.55, GOLD, 4, 8)
		if lit:
			L.add_memory_echo(
				game,
				Vector3(5.5, 0, 30),
				"orchard_beacon",
				"A CHILD AT THE WINDOW",
				"THE LAST WATCH",
				"I left my lamp on, too. Now you can find your way back.",
				"ffd588"
			)
	game._light(Vector3(0, 5.8, 4), GOLD, 4, 8)


static func _trunk(root: Node3D, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = .8
	shape.height = 5
	collision.shape = shape
	body.position = pos + Vector3.UP * 2.5
	body.add_child(collision)
	root.add_child(body)


static func _answer(game, st: Dictionary, o: Dictionary, index: int) -> void:
	if index == 1:
		o.double = .55
	var correct: bool = index == int(st.chimes) % 2
	st.chimes = st.chimes + 1 if correct else (1 if index == 0 else 0)
	game._sound_at("bell", o.notes[index].global_position, .86 if index == 0 else 1.21)
	_sync(o, st)
	if st.chimes == 3:
		game.narrative.say(
			"ILSE",
			"He taught us that knock in case the house was dark. He never told us what to do if it answered.",
			5.5
		)
		(
			game
			. _story_event(
				"ilse_knock",
				"THE BELL-WRIGHT’S SUPPER",
				"Once, twice, once. Seraphina and Ilse used to bring the bell-wright his supper. I taught them to knock like that so I wouldn’t lift the latch for a Crown man. All these years that knock has been telling me it’s safe to come out. Then she spoke for the mill. “Catch the chorus on the first coil with your fork. Answer on the second when it goes quiet.”",
				"ILSE ANSWERS   •   A FLASK ON THE WALK"
			)
		)
		_gift(game, st)
	else:
		game._message(
			(
				("THE WALK ANSWERS   •   %d / 3" % st.chimes)
				if correct
				else "THE NOTES FADE   •   CHECK THE NIGHT SIGNAL IN [J]"
			),
			1.5
		)


static func _gift(game, st: Dictionary) -> void:
	if st.chimes == 3:
		game._pickup(Vector3(0, 3.65, 4), "flask", "orchard_knock_flask")


static func _sync(o: Dictionary, st: Dictionary) -> void:
	for i in 2:
		o.runes[i].material_override = o.mana if (st.hospital_done if i == 0 else st.mill_done) else o.brass
	for i in 6:
		o.fruit[i].visible = st.hospital_done if i < 3 else st.mill_done
	for i in 3:
		o.score[i].material_override = o.mana if st.chimes > i else o.brass
	o.gate.visible = o.opening < 1.0
	o.gate.collision_layer = L.LAYER_WORLD if o.gate.visible else 0


static func step(game, st: Dictionary, delta: float) -> void:
	var o: Dictionary = game.level_root.get_meta("orchard")
	if o.has("tally") and o.tally.elapsed < 2.0:
		_knock(game, o.tally, delta)
	if game.player.position.y < -2.6 and game.player.position.y > -10:
		game.player.position = Vector3(0, .1, 12)
		game._reset_arrival_motion()
		game._message("THE NURSERY CURRENT   •   BACK ON THE BANK", 2)
	_signal(game, o, st, delta)
	var before := phase(st)
	st.season = fposmod(st.season + delta, PERIOD)
	var now := phase(st)
	if before != now:
		if now == "warning":
			game._sound_at("chain_strain", game.player.position + Vector3.UP * 3, .68)
		if now == "chorus":
			game._sound_at("bell", game.player.position + Vector3.UP * 4, .72)
	for module in PARTS:
		module.step(game, st, delta, now)
	if st.get("mill_halted", false) and o.coils[0].node.collision_layer:
		_refresh_coils(st, o)
	var completed := int(st.hospital_done) + int(st.mill_done)
	if o.get("completed", -1) != completed:
		o.completed = completed
		_sync(o, st)
	# The winch takes up the weight before the roots retract. A load restores
	# the fully open path even if the player saved during the motion.
	if completed == 2 and o.opening < 1.0:
		o.opening = minf(1, o.opening + delta * .5)
		o.gate.position.y = 3.0 + 6.3 * smoothstep(0, 1, o.opening)
		if o.opening >= 1:
			_sync(o, st)
			game._sound_at("iron_release", NORTH)
	if st.mill_done and st.hospital_done and not st.open_roots:
		game._sound_at("chain_strain", NORTH)

		st.open_roots = true
		game._story_event(
			"open_roots",
			"THE BARK PARTS",
			"The mill fell quiet. The voice I'd heard beneath the hospital floor answered from the north.",
			"THE MOTHER TREE   •   NORTH"
		)
		game._on_checkpoint_reached("open_roots", "Mother Tree")
	if st.heart_done and not st.get("heart_lead", false) and st.get("checkpoint_id", "") != "tree_bloom":
		game._on_checkpoint_reached("tree_bloom", "The Mother Tree")
	if st.get("heart_lead", false) and not "orchard_complete" in game.story_flags:
		game.story_flags.append("orchard_complete")
		game._on_checkpoint_reached("orchard_complete", "The Register")


## The way up opens once Seraphina has finished calling down it.
static func can_climb(game, st: Dictionary) -> bool:
	return st.get("heart_lead", false) and not game.narrative.is_group_live(Heart.ABOVE)


static func interact(game, use := false) -> String:
	var o: Dictionary = game.level_root.get_meta("orchard")
	var st: Dictionary = game._state()
	if o.has("tally") and game.player.global_position.distance_to(TALLY - Vector3.UP) < 2.1:
		if use and o.tally.next == KNOCKS.size():
			o.tally.next = 0
			o.tally.elapsed = 0.0
			_knock(game, o.tally, 0.0)
			game._story_event("noll_tally", "NIGHT DELIVERY",
				"Noll left four brass weights on the hospital lantern. A scrap of waybill on the back reads, ‘Got the linen here dry. Girl in the branches kept knocking till I got it right. Try it up on the bell walk. I owe you a tide.’")
		return "[ E ] TAP NOLL’S FREIGHT TALLY"
	if can_climb(game, st) and game.player.position.distance_to(Heart.ROOT_STAIR) < 2.5:
		if use:
			game.story_director.request_transition("to_register")
		return "[ E ] CLIMB TO THE REGISTER"
	if st.chimes < 3:
		for i in 2:
			if game.player.position.distance_to(o.notes[i].global_position - Vector3.UP) < 1.95:
				if use:
					_answer(game, st, o, i)
				return "[ E ] RING " + ("ONCE" if i == 0 else "TWICE")
	for module in [Hospital, Mill, Heart, Echo]:
		var prompt: String = module.interact(game, use)
		if prompt != "":
			return prompt
	return ""


static func guide(game, st: Dictionary) -> Dictionary:
	var p: Vector3 = game.player.position
	var o: Dictionary = game.level_root.get_meta("orchard", {})
	if st.get("heart_lead", false):
		if not game.level_states.get("ch6_register", {}).get("press_done", false):
			return {"text": "CLIMB TO THE REGISTER", "target": Heart.ROOT_STAIR}
		return {"text": "RETURN TO THE LOCKYARD", "target": RETURN}
	if p.z > 15:
		return {"text": "FOLLOW ILSE INTO THE ORCHARD", "target": Vector3(0, 0, 9)}
	if st.mill_done and st.hospital_done:
		if p.z <= -18:
			return Heart.active_guide(game, st)
		return {"text": "GO NORTH TO THE MOTHER TREE", "target": NORTH}
	if p.x <= -18 and not st.hospital_done:
		return Hospital.guide(st)
	if p.x >= 18 and not st.mill_done:
		if o.has("coils") and st.get("mill_caught", false) and not st.get("mill_halted", false):
			return {"text": "FORK   •   STRIKE II IN THE CALM", "target": o.coils[1].node.position}
		if o.has("coils") and st.chimes == 3 and not st.get("mill_halted", false):
			return {"text": "FORK   •   CATCH THE CHORUS ON I", "target": o.coils[0].node.position}
		return Mill.guide(st)
	if not st.hospital_done and (st.mill_done or p.x <= 0):
		return {"text": "WEST   •   GRAFTING HOSPITAL", "target": Vector3(-19, 0, 0)}
	return {"text": "EAST   •   WINDMILL", "target": Vector3(19, 0, 0)}


# Six lamps relay the knock from the distant arch. The two sides of the
# crossing share a rhythm, so the hint also works without audio.
static func _signal(game, o: Dictionary, st: Dictionary, delta: float) -> void:
	if o.get("double", 0.0) > 0:
		o.double = maxf(0, o.double - delta)
		if o.double == 0:
			game._sound_at("bell", o.notes[1].global_position, 1.21)
	if "orchard_signal" in game.story_flags or game.player.position.z > 29 or st.chimes == 3:
		return
	o.signal_time += delta
	var t: float = o.signal_time
	for i in 3:
		var local := t - i * 1.55
		var bright: bool = (local > 0 and local < .44) or (i == 1 and local > .65 and local < 1.09)
		for side in 2:
			o.lamps[side * 3 + i].light_energy = 10 if bright else 3.5
		if local > 0 and not o.played.has(i):
			o.played.append(i)
			game._sound_at("bell", Vector3(0, 2, 26 - 6 * i), 1.21 if i == 1 else .86)
	if t > 2.2 and not o.played.has(3):
		o.played.append(3)
		game._sound_at("bell", Vector3(0, 2, 20), 1.21)
	if t > 4.1:
		(
			game
			. _story_event(
				"orchard_signal",
				"THE NIGHT SIGNAL",
				"One flash, two, one. The signal came from the bells on the high walk. Someone was waiting for an answer."
			)
		)
		game.narrative.say("ILSE", "You remember how to answer, don’t you?", 3.4)


static func _ornament(root: Node3D, m: Dictionary, o: Dictionary) -> void:
	# The fruit and branches on the window form the teeth of a key.
	var centre := Vector3(0, 10.65, -15.9)
	L.cylinder(root, "rose", centre, 3.15, .32, m.copper, false, 32).rotation.x = PI * .5
	L.cylinder(root, "glass", centre + Vector3.BACK * .19, 2.85, .12, m.dark, false, 32).rotation.x = PI * .5
	var rays: Array[Transform3D] = []
	for i in 24:
		var a := TAU * i / 24
		var p := centre + Vector3(cos(a) * 2.54, sin(a) * 2.54, .3)
		rays.append(Transform3D(Basis(Vector3.BACK, a).scaled_local(Vector3(.51, .095, .09)), p))
	L.instances(root, "bezel", BoxMesh.new(), m.brass, rays)
	L.box(root, "trunk", centre + Vector3(0, -.78, .28), Vector3(.23, 3.15, .16), m.brass, false)
	o.fruit = []
	for side in [-1, 1]:
		for i in 3:
			var twig := centre + Vector3(side * .59, i * .89 - .81, .32)
			L.box(root, "bough", twig, Vector3(1.65, .13, .12), m.brass, false).rotation.z = side * .68
			var bud := L.box(
				root, "bud", twig + Vector3(side * .68, .54, .05), Vector3(.35, .35, .12), m.ember, false
			)
			bud.rotation.z = PI * .25
			o.fruit.append(bud)
		for j in 5:
			var pos := Vector3(side * (4.2 + 2.15 * j), 0, -13.9)
			var h := 9.8 - .9 * j
			L.cylinder(root, "organ_pipe", pos + Vector3.UP * h * .5, .44, h, m.copper, false, 8)
			L.cylinder(root, "lip", pos + Vector3.UP * h, .53, .22, m.brass)
			L.box(root, "mouth", pos + Vector3(0, h - 1.1, .41), Vector3(.32, .84, .12), m.dark, false)
	# A carpet of windblown leaves collects by the orchard verge.
	var rng := RandomNumberGenerator.new()
	rng.seed = 414
	for mat in [Dressing.leaf_paint("8c3d22"), Dressing.leaf_paint("a87434"), Dressing.leaf_paint("5d5a2c")]:
		var leaves: Array[Transform3D] = []
		for i in 440:
			var x := rng.randf_range(-7.6, 7.6)
			var z := rng.randf_range(14.2, 36)
			if absf(x) < 2.7 and rng.randf() < .87:
				continue
			var rot := (
				Basis(Vector3.UP, rng.randf_range(-PI, PI)) * Basis(Vector3.RIGHT, rng.randf_range(-.21, .21))
			)
			leaves.append(
				Transform3D(
					rot.scaled_local(Vector3(.22, .12, .27) * rng.randf_range(.5, 1.2)),
					Vector3(x, rng.randf_range(.014, .04), z)
				)
			)
		L.instances(root, "fallen_leaves", Dressing.leaf(), mat, leaves)


# Both coils sit on the windbreaks. The first stores the sound until
# released, so hiding through the dangerous part of the cycle is viable.
static func _coils(game, st: Dictionary, o: Dictionary) -> void:
	o.coils = []
	for i in 2:
		var pos := Vector3(27.6, 3.81, -4.15 if i == 0 else 4.15)
		var coil := L.add_voltaic_conduit(game, pos, "voice_coil_" + str(i), "VOICE-MILL")
		var words: String = COIL_LABELS[i]
		var label := Skyline.sign(coil, Vector3(-.37, -1.45, 0), words)
		label.pixel_size = .0035
		Signs.board(label, -PI * .5, game.mats, {"mat": game.mats.iron, "room": words})
		o.coils.append({"node": coil, "label": label})
	_refresh_coils(st, o)


static func _refresh_coils(st: Dictionary, o: Dictionary) -> void:
	var caught: bool = st.get("mill_caught", false)
	var done: bool = st.get("mill_halted", false) or st.mill_done
	for i in 2:
		var coil: Dictionary = o.coils[i]
		var words: String = "I   •   STORED" if i == 0 and caught else COIL_LABELS[i]
		coil.label.visible = not done
		coil.label.text = "" if done else words
		coil.node.collision_layer = 0 if done else L.LAYER_TARGET
		coil.node.set_meta("interact_hint", "[4] FORK   •   " + words)
		coil.node.get_child(0).material_override = o.mana if done or (i == 0 and caught) else o.brass


static func strike(game, target: Node3D) -> void:
	var st: Dictionary = game._state()
	var o: Dictionary = game.level_root.get_meta("orchard")
	if st.get("mill_halted", false) or st.mill_done:
		return
	if target == o.coils[0].node:
		if phase(st) != "chorus":
			game._message("THE COIL IS EMPTY   •   WAIT FOR THE CHORUS", 2)
			return
		st.mill_caught = true
		game._sound_at("choir_whisper", target.global_position, .8)
		game._message("VOICE CAUGHT   •   STRIKE II IN THE CALM", 3)
	elif not st.get("mill_caught", false):
		game._message("CATCH THE CHORUS ON COIL I FIRST", 2)
		return
	elif phase(st) != "calm":
		game._message("WAIT FOR SILENCE   •   THE FIRST COIL HOLDS", 2)
		return
	else:
		var mill: Dictionary = game.level_root.get_meta("orchard_mill")
		Mill._start_halt(game, st, mill, "answer")
		(
			game
			. _story_event(
				"mill_answer",
				"THE ANSWER",
				"I gave the mill its own voice in the quiet between songs. The vanes stopped. A woman in the silo finished the sentence I had interrupted."
			)
		)
	_refresh_coils(st, o)
	game._objective()
