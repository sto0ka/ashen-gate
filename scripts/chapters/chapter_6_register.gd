extends RefCounted

const Controls = preload("res://scripts/controls.gd")

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Garden = preload("res://scripts/chapters/register_garden.gd")
const Skyline = preload("res://scripts/chapters/hollow_skyline.gd")
const Supper = preload("res://scripts/chapters/register_supper.gd")
const PARTS = {
	"floor": preload("res://scripts/chapters/register_floor.gd"),
	"indexes": preload("res://scripts/chapters/register_indexes.gd"),
	"press": preload("res://scripts/chapters/register_press.gd"),
	"word": preload("res://scripts/chapters/register_word.gd"),
}
const WEAPON := Vector3(0, 0, 15)
const MAIL := Vector3(3.55, 12, 49)
const EXIT := Vector3(0, 12, 57)
const LIFT := Vector3(0, 0, -80)
const GATE := Vector3(0, 0, -27)
const CHUTES := [
	Vector3(-2, 0, 6),
	Vector3(5, 0, 0),
	Vector3(24, 0, -2),
	Vector3(28, 0, 1),
	Vector3(-2, 0, -17),
	Vector3(2, 0, -30),
	Vector3(-2, 0, -37),
	Vector3(2, 0, -70)
]


static func default_state() -> Dictionary:
	return {
		"supper": "",
		"supper_arm": "",
		"supper_wrong": 0,
		"column_choice": "",
		"proof_stage": 0,
		"page": 0.0,
		"travel": 0,
		"word_taken": false,
		"charges": 0,
		"index_done": false,
		"bell_free": false,
		"press_done": false
	}


static func build(game, st: Dictionary):
	var root: Node3D = game.level_root
	var r := {"folds": [], "combat": 0.0}
	root.set_meta("register", r)
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = Vector3(0, 12.08, 54)
	game.story_director.register_arrival("from_roots", marker)
	var door := L.add_transition_zone(
		root, Transform3D(Basis(), EXIT + Vector3.UP * 1.5), Vector3(6, 3, 1), "back_to_roots"
	)
	game.story_director.register_transition(
		door,
		door.get_meta("aperture"),
		{
			"id": "back_to_roots",
			"destination": "ch5_orchard",
			"arrival_id": "from_register",
			"safe_return_id": "from_roots",
			"label": "THE ORCHARD",
			"direction_local": Vector3.BACK
		}
	)
	var garden := Marker3D.new()
	root.add_child(garden)
	garden.position = MAIL + Vector3(-1.45, .08, 0)
	garden.rotation.y = PI * .5
	game.story_director.register_arrival("from_relay", garden)
	var ticket := L.add_transition_zone(
		root, Transform3D(Basis(), MAIL + Vector3(.55, 1.4, 0)), Vector3(.5, 2.8, 1.3), "to_relay"
	)
	game.story_director.register_transition(
		ticket,
		ticket.get_meta("aperture"),
		{
			"id": "to_relay",
			"label": "THE LONG RELAY",
			"destination": "ch7_relay",
			"arrival_id": "from_garden",
			"safe_return_id": "from_relay",
			"direction_local": Vector3.RIGHT,
			"is_open": func() -> bool: return st.press_done and "register_home" in game.story_flags,
			"hears_out": true
		}
	)
	L.cylinder(root, "mail_pillar", MAIL + Vector3.UP * 1.55, .24, 3.1, game.mats.brass, true)
	L.box(root, "mail_box", MAIL + Vector3.UP * 1.35, Vector3(.96, 1.18, 1.2), game.mats.iron)
	L.box(root, "slot", MAIL + Vector3(-.51, 1.5, 0), Vector3(.06, .16, .83), game.mats.portal, false)
	r.mail_sign = Skyline.sign(root, MAIL + Vector3(-.3, 2.47, 0), "MAIL   •   OFF DUTY")
	r.mail_sign.pixel_size = .0039
	Signs.board(r.mail_sign, -PI * .5, game.mats, {"room": "MAIL   •   THE LONG RELAY"})
	if "register_home" in game.story_flags:
		r.mail_sign.text = "MAIL   •   THE LONG RELAY"
	Garden.build(game, root, st, r)
	Supper.build(game, root, st)
	var m: Dictionary = game.mats
	L.slab(root, "index_crossing", Rect2(22, -4, 4, 8), 0, m.iron)
	L.slab(root, "press_crossing", Rect2(-4, -32, 8, 10), 0, m.iron)
	for side in [-1, 1]:
		L.box(root, "press_jamb", Vector3(side * 3.9, 2.3, -31.45), Vector3(.45, 4.6, 1.7), m.brass)
		L.box(root, "rail", Vector3(side * 3.9, .65, -27), Vector3(.2, 1.3, 10), m.brass)
		L.box(root, "rail", Vector3(24, .65, side * 3.9), Vector3(4, 1.3, .2), m.brass)
		game._light(Vector3(side * 3.5, 3, -26.4), Color("ff5f21"), 3.5, 8)
	r.gate = L.box(root, "warrant", GATE + Vector3.UP * 4, Vector3(8, 8, .65), m.iron)
	Signs.board(Skyline.sign(r.gate, Vector3(0, -1, .48), "WARRANT SEALED   •   REVERSE THE INDEXES"), 0, m)
	for i in range(-4, 5):
		L.box(r.gate, "rib", Vector3(i * .87, 0, .36), Vector3(.11, 8, .12), m.brass, false)
	r.gate.position.y = 13 if st.index_done else 4
	r.gate.collision_layer = 0 if st.index_done else 1
	r.word = Node3D.new()
	root.add_child(r.word)
	r.word.position = WEAPON
	r.word.visible = not st.word_taken
	L.cylinder(r.word, "seal", Vector3.UP * .74, .68, .42, m.brass, false, 12)
	L.cylinder(r.word, "ram", Vector3.UP * 1.2, .18, .6, m.iron)
	L.box(r.word, "handle", Vector3.UP * 1.5, Vector3(1.25, .12, .12), m.brass, false)
	for j in 3:
		L.cylinder(r.word, "socket", Vector3((j - 1) * .36, 1, 0), .09, .22, m.portal)
	var nameplate := Skyline.sign(r.word, Vector3(0, .74, .74), "THE LAST WORD")
	nameplate.pixel_size = .0034
	Signs.board(nameplate, 0, m, {"mat": m.iron})
	game._light(WEAPON + Vector3.UP * 2, Color("ffaf43"), 4, 6)
	r.exit = Skyline.sign(root, LIFT + Vector3(0, .11, 1.3), "GARDEN LIFT")
	Signs.board(r.exit, 0, m, {"mat": m.iron})
	r.exit.rotation.x = -PI * .5
	r.exit.visible = st.press_done
	for part in PARTS.values():
		part.build(game, root, st)
	for i in CHUTES.size():
		PARTS.word.slug(game, "type_%d" % i, CHUTES[i])
	if not "register_garden" in game.story_flags:
		(
			game
			. _story_event(
				"register_garden",
				"THE REGISTER",
				"The stair came up under Sera's desk. Each line of her ledger ends in the same answer. Present. Even the children have her handwriting."
			)
		)
		var mute: bool = game.level_states.ch5_orchard.get("heart_choice", "") == "caelen"
		game.narrative.say(
			"ILSE" if mute else "CAELEN",
			"Sera? He's here. I'll answer for him." if mute else "Sera? The trees are singing in Ilse's voice.",
			4,
			Color("e6d5ff") if mute else Color("c8dcff")
		)


static func interact(game, use := false) -> String:
	var p: Vector3 = game.player.position
	var r: Dictionary = game.level_root.get_meta("register")
	var st: Dictionary = game._state()
	var line: Dictionary = game.level_states.get("ch7_relay", {})
	if line.get("relay_home", false) and p.distance_to(Vector3(-2.8, 12, 43)) < 2.3:
		if use and not "night_roll" in game.story_flags:
			game._sound("page", 1.0, -17.0)
			var note := "Nell has ruled a fourth column in Sera's book. Beside each name she writes who will be waiting when they come off shift."
			if not line.get("nell_saved", false):
				note = "Somebody has ruled a fourth column in Sera's book, the way Nell ruled hers. Beside each name it says who will be waiting when they come off shift."
			if line.get("line_archive_burned", false):
				note = "The archive is fine grey ash. Sera is taking names again, this time from the people standing in front of her. The first hand on the page is not hers."
			elif not str(line.get("line_lost", "")).is_empty():
				note = "Sera has left a space in the muster. No line through it. No word like DEPARTED to make a closed valve sound like a journey."
			if line.get("returned_card", false):
				note += " I slid the picture of the boots between the pages."
			elif line.get("sent", false):
				note += " Marrit's little girl has drawn two more boots beside her own."
			game._story_event("night_roll", "THE NIGHT ROLL", note, "THE NIGHT ROLL   •   JOURNAL")
			game.narrative.say(
				"SERAPHINA", "Read the last column. I used to think a name was enough.", 4.2, Color("ffdcac")
			)
		return "NIGHT ROLL   •   JOURNAL" if "night_roll" in game.story_flags else "[ E ] READ THE NIGHT ROLL"
	if st.press_done and "register_home" in game.story_flags and p.distance_to(MAIL) < 2.35:
		if game.narrative.is_speaking():
			return "THE MAIL STAIRS   •   LET THEM FINISH"
		if use:
			game.story_director.request_transition("to_relay")
		return "[ E ] TAKE THE MAIL STAIRS TO THE LONG RELAY"
	if p.distance_to(EXIT) < 2.25:
		if use:
			game.story_director.request_transition("back_to_roots")
		return "[ E ] RETURN TO THE ORCHARD"
	var page := Garden.interact(game, st, r, use)
	if page != "":
		return page
	var supper := Supper.interact(game, use)
	if supper != "":
		return supper
	if not st.word_taken and p.distance_to(WEAPON) < 2.65:
		if use:
			st.word_taken = true
			st.charges = 2
			r.word.hide()
			game._sound_at("iron_release", WEAPON)
			r.combat = 9.0
			(
				game
				. _story_event(
					"the_last_word",
					"THE LAST WORD",
					"The head came off in my hands. Aim at stone to stamp a crowd flat, or at the ground to throw them up. The raised brass type is ammunition.",
					"[ %s ] THE LAST WORD   •   AIM AT A WALL OR FLOOR" % key_name(game)
				)
			)
			game._on_checkpoint_reached("last_word", "The Last Word")
		return "[ E ] TEAR FREE THE LAST WORD"
	if st.press_done and p.distance_to(LIFT) < 2.75:
		if use:
			st.page = 0.0
			st.travel = 0
			Garden._sync(r, st)
			game.player.position = Vector3(0, 12.08, 43)
			game.player.rotation.y = PI
			game._reset_arrival_motion()
			game._sound_at("portal", game.player.position)
			(
				game
				. _story_event(
					"register_home",
					"PRESENT",
					"The pen has stopped. For the first time I can hear the people on the other side of the desk. Under the gravel by the mailbox a tube is ringing, and somebody down there has picked up.",
					"CHAPTER VI COMPLETE   •   THE MAIL BOX IS RINGING"
				)
			)
			game.narrative.say(
				"A VOICE IN THE QUEUE",
				"Present. You can put your pen down, love. I can answer for myself.",
				5,
				Color("ffe2ac")
			)
			r.mail_sign.text = "MAIL   •   THE LONG RELAY"
			game._sound_at("bell", MAIL, 1.5)
			game._on_checkpoint_reached("register_home", "The Garden")
		return "[ E ] RIDE THE GARDEN LIFT"
	# A player can explore the Indexes without picking up the head.
	if not st.word_taken and st.get("press_fallen", false) and p.distance_to(PARTS.press.DOCK_POS) < 3.25:
		return "BRING THE LAST WORD FROM THE RECEIVING FLOOR"
	for key in ["indexes", "press"]:
		if key != "press" or st.index_done:
			var prompt: String = PARTS[key].interact(game, use)
			if prompt != "":
				return prompt
	return ""


static func step(game, st: Dictionary, delta: float):
	var r: Dictionary = game.level_root.get_meta("register")
	var p: Vector3 = game.player.position
	if p.y < -2.6:
		game.player.position = r.lift.position + Vector3.UP * .08 if p.z > 27 else Vector3(0, .08, 18)
		game._reset_arrival_motion()
	Garden.step(game, st, r, delta)
	Supper.step(game, st, delta)
	r.combat = maxf(0, r.combat - delta)
	for part in PARTS.values():
		part.step(game, st, delta)
	if st.index_done:
		if not st.get("opened_press", false):
			st.opened_press = true
			game._sound_at("chain_strain", GATE)
			game._on_checkpoint_reached("opened_press", "Walking Press")
		r.gate.position.y = move_toward(r.gate.position.y, 13, delta * 5)
		if r.gate.position.y >= 7:
			r.gate.collision_layer = 0
		if r.gate.position.y >= 13 and not bool(r.get("gate_settled", false)):
			r.gate_settled = true
			game._sound_at("iron_release", GATE, 0.85)
	if st.press_done and not st.get("voided", false):
		r.exit.show()
		st.voided = true
		game._on_checkpoint_reached("voided", "Warrant Void")


static func stamp(game, point: Vector3, normal: Vector3):
	for key in ["press", "indexes"]:
		if key != "press" or game._state().index_done:
			PARTS[key].stamp(game, point, normal)


static func fire(game):
	if game._state().word_taken and not game._state().press_done:
		PARTS.word.fire(game)


static func key_name(game) -> String:
	return Controls.key_label(game.settings, "word")


static func status(game, st: Dictionary) -> String:
	if st.press_done:
		return "WARRANT VOID"
	if not st.word_taken:
		return "THE REGISTER"
	return "[ %s ] LAST WORD   •   %d / 3" % [key_name(game), int(st.charges)]


static func guide(game, st: Dictionary) -> Dictionary:
	var p: Vector3 = game.player.position
	var r: Dictionary = game.level_root.get_meta("register")
	if st.travel != 0:
		return {"text": "RIDE THE PAGE", "target": r.lift.position}
	if p.y > 10 and p.z > 30:
		if st.press_done:
			if not "register_home" in game.story_flags:
				return {"text": "RIDE THE PAGE DOWN TO THE LIFT", "target": Garden.TOP}
			if not game.level_states.get("ch7_relay", {}).get("relay_home", false):
				if Garden.Column.choice(st) == "" and not r.column.asked:
					return {"text": "SERAPHINA IS WAITING   •   OR TAKE THE MAIL", "target": Garden.Column.LEAF}
				return {"text": "ANSWER THE GARDEN MAIL BOX", "target": MAIL}
			return {"text": "RETURN TO THE ORCHARD", "target": EXIT}
		return {"text": "TURN THE PAGE", "target": Garden.TOP}
	if st.press_done:
		return {"text": "TAKE THE GARDEN LIFT", "target": LIFT}
	if not st.word_taken:
		if p.x > 26:
			return {"text": "RETURN TO THE RECEIVING FLOOR", "target": Vector3(24, 0, 0)}
		return {"text": "TAKE THE LAST WORD", "target": WEAPON}
	if not st.index_done:
		if p.x < 26:
			return {"text": "EAST   •   THE RED INDEXES", "target": Vector3(26, 0, 0)}
		return PARTS.indexes.guide(st)
	if p.x > 26:
		return {"text": "RETURN TO THE RECEIVING FLOOR", "target": Vector3(24, 0, 0)}
	if p.z < -31:
		return PARTS.press.guide(st)
	return {"text": "NORTH   •   THE WALKING PRESS", "target": GATE}
