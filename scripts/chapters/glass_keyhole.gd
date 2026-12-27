extends RefCounted

## The Post Walk runs out from the east end of the Glass Walk. Both spans
## stop short of the bank. Neither touches its feeds, seals or sentries.
## Only the long span buys a portrait, collected at the north gate.
const L = preload("res://scripts/level_builder.gd")
const Street = preload("res://scripts/chapters/glass_street.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const Squad = preload("res://scripts/depth/squad.gd")
const META := &"glass_keyhole"
const DOOR := Vector3(8, 4, 7.15)
const SHORT_END := -11.5
const LONG_END := -28.5
const SCREEN := Vector3(-24, 0, -51)
const CAMERA := Vector3(-24, 3.5, -56.5)
const GOLD := Color("ffdb98")
const OFFER := "Gently, lock-smith. That's your thumb under the bolt. Shall I turn it from my side?"
const REFUSAL := "Very well. I'll take my hand away first."
const BLIND := "Mr Finch? Would you try the lower bolt, please? ...No. His keys would have rung."
const ORDER := "Post Walk. Photograph every wearer of Caelen's face at the north gate. Do include the hands. Charge each plate and its carriage to the Palace. Signed, Vaelor."


static func build(game, root: Node3D, st: Dictionary) -> void:
	var rt := {"route": Remembrance.fact(game, "lock"), "rattle": 0.0}
	root.set_meta(META, rt)
	_build_door(game, root, rt)
	var stage := str(st.get("keyhole", ""))
	_sync(rt, stage)
	if stage in ["open", "posted", "short"]:
		_build_walk(game, root, rt, stage)


static func step(game, st: Dictionary, delta: float, _phase: String) -> void:
	var rt: Dictionary = game.level_root.get_meta(META)
	if rt.rattle > 0.0:
		rt.rattle = maxf(0.0, rt.rattle - delta)
		rt.bolt.position.x = .16 + .07 * sin(rt.rattle * 30.0) * rt.rattle
	var p: Vector3 = game.player.position
	if p.distance_squared_to(DOOR) > 64. and game.narrative.is_group_live(META):
		game.narrative.cancel_group(META)
	# The lens is on the gate itself. Reach it from either end of the
	# screen, including the alley behind the plinth. The screen then lifts
	# for good. The gate's own interaction and trigger are always untouched.
	if st.get("keyhole", "") == "open" and p.z < SCREEN.z - .5 and absf(p.x - CAMERA.x) < 4.4:
		st.keyhole = "posted"
		_sync_post(rt, true)
		game._sound_at("key_turn", CAMERA, 1.35)
		game._message("SHUTTER CLICKS   •   POST WALK   •   ONE PORTRAIT SENT TO THE PALACE", 4.5)


static func _voice(game, id: String, words: String) -> void:
	game.narrative.submit_line({
		"id": "keyhole_" + id, "speaker_id": "king", "line": words,
		"group_id": META, "world_origin": DOOR + Vector3.UP * 1.55,
	})


static func interact(game, use := false) -> String:
	var d: Vector3 = game.player.position - DOOR
	if absf(d.y) > .65 or d.z < .1 or d.z > 2.45 or absf(d.x) > 1.8:
		return ""
	var rt: Dictionary = game.level_root.get_meta(META)
	if rt.route.is_empty():
		return "POST WALK   •   LOCKED"
	var st: Dictionary = game._state()
	var stage := str(st.get("keyhole", ""))
	var middle := absf(d.x) <= .58
	# Start in the middle. Pressing again in place can only read the slip.
	if stage == "":
		if not middle:
			return "POST WALK   •   KEYHOLE IN THE CENTRE"
		var kept: bool = rt.route == "barge"
		if use:
			st.keyhole = "offered" if kept else "loose"
			_sync(rt, st.keyhole)
			if kept:
				_voice(game, "offer", OFFER)
			else:
				_voice(game, "blind", BLIND)
				if not game.settings.get("reduced_motion", false):
					rt.rattle = .85
				game._sound_at("gear_grind", rt.bolt.global_position, 1.35)
				game._message("LOWER BOLT RATTLES   •   THE SHORT SPAN COMES LOOSE", 3.5)
		return "[ E ] LISTEN AT THE WARM KEYHOLE" if kept else "[ E ] FEEL THE LOOSE BOLT"
	if stage == "offered" and not middle:
		var accept := d.x < 0
		if use:
			st.keyhole = "open" if accept else "shut"
			_sync(rt, st.keyhole)
			if accept:
				_release(game, rt, st)
			else:
				_voice(game, "no", REFUSAL)
		return "[ E ] LET HIM TURN IT   •   ONE PORTRAIT AT THE NORTH GATE" if accept else "[ E ] LEAVE IT SHUT"
	if stage == "loose" and d.x < -.58:
		if use:
			st.keyhole = "short"
			_sync(rt, st.keyhole)
			_release(game, rt, st)
		return "[ E ] DROP THE SHORT SPAN   •   THE GUARDS CAN HEAR IT"
	if use:
		game._sound("page", 1.0, -17.0)
		game.narrative.submit_line({
			"id": "keyhole_order", "group_id": META, "speaker": "PALACE ORDER   •   INSIDE THE LATCH",
			"line": ORDER, "duration": 9.0, "color": GOLD,
		})
	if stage == "offered":
		return "‹ TURN   •   [ E ] READ THE ORDER   •   SHUT ›"
	if stage == "loose":
		return "‹ SHORT SPAN   •   [ E ] READ THE ORDER"
	return "[ E ] READ THE PALACE ORDER"


static func _release(game, rt: Dictionary, st: Dictionary) -> void:
	_build_walk(game, game.level_root, rt, st.keyhole)
	if st.keyhole == "open":
		game._sound_at("iron_release", DOOR + Vector3.UP, .9)
		game._message("BOLT DRAWS BACK   •   POST WALK TO THE BANK PLAZA", 3.5)
		return
	# The far shoe hits the stop over the mana bottle. The guards can
	# investigate that point using their normal sight and pursuit rules.
	var stop := Vector3(DOOR.x, DOOR.y, SHORT_END)
	game._sound_at("iron_release", stop, 1.25)
	game._emit_noise(stop, 24., 2.)
	var heard := false
	if not st.crown_done and st.blackout <= 0:
		for guard in game.level_root.get_meta("parish").guards:
			if not is_instance_valid(guard) or guard not in game.enemies or not Squad.eligible(guard):
				continue
			if guard.global_position.distance_to(stop) < 24.:
				guard.set_meta("sensed_target", stop)
				guard.set_meta("sensed_time", 4.5)
				heard = true
	game._message("IRON CLATTERS AT THE DROP   •   THE WATCH HEARS IT" if heard else "IRON CLATTERS   •   SHORT SPAN OVER THE STREET", 3.5)


static func _sync(rt: Dictionary, stage: String) -> void:
	var opened := stage in ["open", "posted", "short"]
	rt.door.visible = not opened
	rt.door.collision_layer = 0 if opened else L.LAYER_WORLD
	rt.light.visible = rt.route == "barge" and stage in ["", "offered"]
	rt.paper.visible = not stage.is_empty()
	rt.bolt.position.x = .16 if stage == "loose" else 0.
	rt.bolt.rotation.z = -.34 if stage == "loose" else 0.
	rt.left.text = {"offered": "TURN", "loose": "SHORT\nSPAN"}.get(stage, "")
	rt.right.text = "SHUT" if stage == "offered" else ""
	rt.sign.text = {
		"open": "BANK PLAZA", "posted": "BANK PLAZA", "short": "STREET DROP",
		"shut": "POST WALK   •   SHUT"
	}.get(stage, "POST WALK")


static func _build_door(game, root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = game.mats
	var frame := Node3D.new()
	frame.position = DOOR
	root.add_child(frame)
	var gold := Street.Art.glow(GOLD, 1.35)
	for side in [-1, 1]:
		var post := L.box(frame, "post_jamb", Vector3(1.38 * side, 1.52, 0), Vector3(.76, 3.04, .44), m.iron)
		for h in [-1.35, .78, 1.36]:
			L.box(post, "band", Vector3(0, h, 0), Vector3(.8, .08, .5), m.brass, false)
		for x in [-.33, .33]:
			L.box(post, "edge", Vector3(x, 0, .23), Vector3(.036, 2.96, .04), m.brass, false)
		var label := Street.board(post, Vector3(0, .5, .25), "", GOLD, .00235)
		if side == -1:
			rt.left = label
		else:
			rt.right = label
	var head := L.box(frame, "post_lintel", Vector3(0, 3.01, 0), Vector3(3.7, .61, .57), m.iron)
	rt.sign = Street.board(head, Vector3(0, 0, .3), "", GOLD, .0045)
	for h in [-.28, .28]:
		L.box(head, "line", Vector3(0, h, .3), Vector3(3.7, .025, .025), gold, false)
	var door := L.box(frame, "post_shutter", Vector3(0, 1.35, 0), Vector3(2, 2.7, .22), m.timber)
	rt.door = door
	for i in 9:
		L.box(door, "rib", Vector3(-.92 + .23 * i, 0, .12), Vector3(.024, 2.7, .03), m.iron, false)
	for h in [-1.14, -.48, .82, 1.14]:
		L.box(door, "brace", Vector3(0, h, .15), Vector3(2, .12, .07), m.iron, false)
	var lock := L.box(door, "escutcheon", Vector3(0, .1, .2), Vector3(.58, .83, .12), m.brass, false)
	_disc(lock, Vector3(0, .14, .07), .2, m.iron)
	_disc(lock, Vector3(0, .14, .1), .092, m.dark)
	L.box(lock, "keyway", Vector3(0, .025, .1), Vector3(.078, .19, .03), m.dark, false)
	rt.light = Node3D.new()
	lock.add_child(rt.light)
	_disc(rt.light, Vector3(0, .14, .13), .08, gold)
	L.box(rt.light, "keyway_light", Vector3(0, .025, .135), Vector3(.066, .17, .02), gold, false)
	rt.bolt = L.box(door, "lower_bolt", Vector3(0, -.19, .31), Vector3(1.74, .1, .12), m.brass, false)
	for x in [-.64, .64]:
		L.box(door, "keeper", Vector3(x, -.19, .32), Vector3(.13, .22, .17), m.iron, false)
	L.box(rt.bolt, "bolt_grip", Vector3(.23, 0, .08), Vector3(.16, .19, .11), m.copper, false)
	var case := L.box(frame, "latch_case", Vector3(-1.38, 1.4, .26), Vector3(.63, .77, .1), m.brass, false)
	L.box(case, "slot", Vector3(0, 0, .06), Vector3(.57, .7, .03), m.iron, false)
	var paper := L.box(case, "order", Vector3(0, 0, .09), Vector3(.54, .66, .04), m.ash, false)
	rt.paper = paper
	Street.board(paper, Vector3(0, .16, .03), "PALACE\nORDER", GOLD, .00155)
	_disc(paper, Vector3(0, -.14, .03), .1, m.copper)
	Street.board(paper, Vector3(0, -.14, .06), "V", GOLD, .002)
	game._light(DOOR + Vector3(0, 2.35, 1.45), GOLD, 1.4, 4.)


static func _disc(parent: Node3D, at: Vector3, radius: float, mat: Material) -> Node3D:
	var disc := L.cylinder(parent, "roundel", at, radius, .04, mat, false, 20)
	disc.rotation.x = PI * .5
	return disc


static func _build_walk(game, root: Node3D, rt: Dictionary, stage: String) -> void:
	var m: Dictionary = game.mats
	var end := SHORT_END if stage == "short" else LONG_END
	var length := 7.3 - end
	var deck := L.box(root, "post_walk", Vector3(DOOR.x, 3.84, end + length * .5), Vector3(2.4, .32, length), m.iron)
	var line := Street.Art.glow(GOLD, .9)
	for side in [-1, 1]:
		var rail := L.box(deck, "post_rail", Vector3(side * 1.14, .72, 0), Vector3(.12, 1.12, length), m.iron)
		L.box(rail, "runner", Vector3(0, .57, 0), Vector3(.1, .033, length), line, false)
	for i in range(1, int(length), 2):
		L.box(deck, "joint", Vector3(0, .164, length * .5 - i), Vector3(2.18, .012, .1), m.brass, false)
	Street.board(deck, Vector3(0, .66, -length * .5), "↓  STREET" if stage == "short" else "↓  BANK PLAZA", GOLD, .003)
	if stage != "short":
		_build_post(game, root, rt)
		_sync_post(rt, stage == "posted")


static func _build_post(game, root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = game.mats
	var lens := L.box(root, "post_camera", CAMERA, Vector3(1.2, 1.1, .6), m.iron, false)
	_disc(lens, Vector3(0, 0, .33), .48, m.brass)
	_disc(lens, Vector3(0, 0, .37), .38, m.dark)
	rt.iris = _disc(lens, Vector3(0, 0, .41), .23, Street.Art.glow(GOLD, 1.35))
	L.box(lens, "receipt_board", Vector3(0, .94, 0), Vector3(4.1, .74, .48), m.iron, false)
	rt.receipt = Street.board(lens, Vector3(0, .94, .26), "", GOLD, .004)
	var screen := L.box(root, "portrait_screen", SCREEN + Vector3.UP * 1.15, Vector3(10, 2.3, .28), m.iron)
	rt.screen = screen
	for side in [-1, 1]:
		L.box(screen, "rim", Vector3(0, side * 1.09, .16), Vector3(10, .065, .06), m.brass, false)
		L.box(screen, "trim", Vector3(side * 4.9, 0, .16), Vector3(.1, 2.3, .06), m.brass, false)
	Street.board(screen, Vector3(0, .28, .17), "POST WALK   •   PALACE PORTRAITS", GOLD, .0055)
	Street.board(screen, Vector3(0, -.36, .17), "←   PASS ROUND FOR YOUR PLATE   →", GOLD, .0055)


static func _sync_post(rt: Dictionary, posted: bool) -> void:
	rt.screen.visible = not posted
	rt.screen.collision_layer = 0 if posted else L.LAYER_WORLD
	rt.iris.visible = not posted
	rt.receipt.text = "POST WALK   •   ONE PLATE\nPAID BY THE PALACE" if posted else "POST WALK   •   STAND BY"
