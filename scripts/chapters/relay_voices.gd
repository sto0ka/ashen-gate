extends RefCounted
## The people in the three wells of the Last Line, and Dot at the other end of it.
##
## All of this is optional. After the first word at a speaking tube, a second
## press overhears two of the crew who want different things. Stand left or right
## of the horn to answer one of them. An answer never moves a cage, spends a lift
## or opens a gate: it changes what is said, and how people stand at the muster.
##
## Owned by relay_line.gd, which passes in its state and runtime. Saved keys:
##   line_voices    {crew: "" | "spoken" | "asked" | an answer id}
##   line_blankets  Dot's capsule has been opened
## Read only, from Dispatch: drill_helped (Dot pulled the red dump), drill_taught.

const Cast := preload("res://scripts/cast.gd")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")

const GROUP := "relay_voices"
const WELL_COL := Color("d8c8a8")
const DOT_COL := Color("f2a3b4")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")
const BLANKET := Color("7a3448")

const SIDE_DEAD := 0.35
const TALK_REACH := 1.8
const DISPATCH := Vector3(44.5, 0.0, 1.9)
const DISPATCH_REACH := 2.2
const CAPSULE_DELAY := 6.0

## Left answer first, then right, as the player faces the horn.
const ANSWERS := {
	"sorters": ["marrit", "osk"],
	"runners": ["promise", "truth"],
	"clerks": ["lisk", "crewe"],
}
const PLATES := {
	"marrit": "MARRIT DECIDES", "osk": "OSK IS RIGHT",
	"promise": "\"YOU'RE NEXT\"", "truth": "THE TRUTH",
	"lisk": "ANSWER LISK", "crewe": "ANSWER CREWE",
}
## What Caelen says, what Ilse says when he can't, then who replies.
const REPLIES := {
	"marrit": ["It's your leg, Marrit. What you want counts.",
		"One knock. He says it's your leg, Marrit. He's listening to you.",
		"MARRIT", "Then we go last. Thank you for asking me."],
	"osk": ["Get her ready, Osk. She can shout at me up here.",
		"Two knocks. That's for you, Osk. Get her ready.",
		"OSK", "You heard. Get that frame off her. Gently."],
	"promise": ["You're next. All three of you.",
		"One knock. He says you're next. All three.",
		"BESS", "Us! It's us! I'm putting my boots on."],
	"truth": ["There are fewer lifts than wells. I'm looking for another.",
		"Two knocks. There aren't enough lifts. He's looking for another.",
		"JORY", "Right. ...Thanks. I'll keep the lamp low, then."],
	"lisk": ["I heard you, Lisk. That's one who wants to come up.",
		"One knock. He heard you, Lisk.",
		"CREWE", "I should have asked. Hands, please. ...Four. Oh."],
	"crewe": ["I hear you, Crewe.",
		"Two knocks. He heard you, Crewe.",
		"CREWE", "Then it's minuted. Sit down, Lisk."],
}
const AFTER := {
	"marrit": ["MARRIT", "Still here. Stop hovering and turn something."],
	"osk": ["OSK", "She's ready. She's furious, but she's ready."],
	"promise": ["TAM", "She's got her boots on. She won't take them off."],
	"truth": ["JORY", "Lamp's low. We're all right. Go and look."],
	"lisk": ["LISK", "Four hands. He wrote it down."],
	"crewe": ["CREWE", "Nothing to add. ...Lisk? No. Nothing to add."],
}
const FULL := {
	"MARRIT": "MARRIT — NIGHT SORTER", "OSK": "OSK — NIGHT SORTER",
	"TAM": "TAM — RUNNER", "JORY": "JORY — RUNNER", "BESS": "BESS — RUNNER",
	"CREWE": "CREWE — WARRANT CLERK", "LISK": "LISK — WARRANT CLERK",
}
## Coat and height, in cage order. Marrit rides the mail trolley.
const PEOPLE := {
	"sorters": [["Marrit", "8a5a3c", 1.2], ["Osk", "4f5a4a", 1.85], ["", "6a5f55", 1.65], ["", "75684f", 1.75], ["", "5a5560", 1.6]],
	"runners": [["Tam", "35606a", 1.5], ["Jory", "7d6a2c", 1.35], ["Bess", "a0503c", 1.0]],
	"clerks": [["Crewe", "2c2226", 1.8], ["Lisk", "6e4a52", 1.6], ["", "3e2a2a", 1.7], ["", "3a3036", 1.65]],
}
const COLUMN := {"sorters": -4.0, "runners": 0.0, "clerks": 4.0}
## Whoever sets a lamp down where the missing crew would have stood.
const KEEPER := {"sorters": ["runners", 0], "runners": ["sorters", 1], "clerks": ["runners", 1]}


# =============================================================================
# State
# =============================================================================

## Anything unexpected from an older or damaged save reads as "not spoken yet".
static func repair(st: Dictionary) -> void:
	if not st.get("line_voices") is Dictionary:
		st.line_voices = {}
	for id: String in ANSWERS:
		var v := str((st.line_voices as Dictionary).get(id, ""))
		if v not in ["", "spoken", "asked"] and v not in ANSWERS[id]:
			st.line_voices[id] = ""


static func answer(st: Dictionary, id: String) -> String:
	var v := _voice(st, id)
	return v if v in ANSWERS[id] else ""


static func _voice(st: Dictionary, id: String) -> String:
	var all: Variant = st.get("line_voices")
	return str((all as Dictionary).get(id, "")) if all is Dictionary else ""


static func _listened(st: Dictionary, id: String) -> bool:
	return _voice(st, id) not in ["", "spoken"]


static func spoke(st: Dictionary, id: String) -> void:
	if _voice(st, id).is_empty():
		st.line_voices[id] = "spoken"


static func _up(st: Dictionary, id: String) -> bool:
	return (st.get("line_lifted", []) as Array).has(id)


static func _enough(st: Dictionary) -> bool:
	return int(st.get("line_charges", 0)) >= ANSWERS.size() - (st.get("line_lifted", []) as Array).size()


# =============================================================================
# Build
# =============================================================================

static func build(root: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary, pockets: Dictionary, muster: Vector3) -> void:
	rt.plates = {}
	for id: String in ANSWERS:
		var pk: Dictionary = pockets[id]
		var pair := []
		var wall_back := Vector3(sin(float(pk.rot)), 0, cos(float(pk.rot))) * 0.47
		for i in 2:
			var plate := _label(root, (pk.tube as Vector3) - wall_back + _right(pk.rot) * (1.35 if i else -1.35) + Vector3.UP * 0.9,
				pk.rot, PLATES[ANSWERS[id][i]], WELL_COL, 28)
			plate.name = "voice_plate_%s_%d" % [id, i]
			Signs.board(plate, float(pk.rot), m, {"hand": "plain", "mat": m.iron})
			pair.append(plate)
		rt.plates[id] = pair
	# Dispatch's own tube, on the wall west of the Outfall.
	L.add_speaking_tube(root, "dispatch", DISPATCH + Vector3.UP * 0.9, PI, m.brass, m.iron)
	L.box(root, "dispatch_shelf", DISPATCH + Vector3(-1.0, 0.8, -0.3), Vector3(1.1, 0.1, 0.6), m.timber, false)
	for lx: float in [-1.46, -0.54]:
		L.box(root, "dispatch_shelf_leg", DISPATCH + Vector3(lx, 0.38, -0.3), Vector3(0.08, 0.76, 0.50), m.iron, false)
	_label(root, DISPATCH + Vector3(0, 3.1, -0.1), PI, "DISPATCH", DOT_COL, 48)
	var capsule := L.cylinder(root, "dispatch_capsule", DISPATCH + Vector3(-1.0, 1.05, -0.3), 0.2, 0.9, m.brass, false, 12)
	capsule.rotation.z = PI * 0.5
	rt.capsule = capsule
	# A reloaded hall has its capsule waiting already.
	rt.capsule_t = 0.0 if bool(st.line_done) else CAPSULE_DELAY
	# The missing crew's place at the muster.
	var gap := Node3D.new()
	gap.name = "gap_lamp"
	gap.visible = false
	root.add_child(gap)
	var lost := str(st.line_lost)
	if COLUMN.has(lost):
		gap.position = muster + Vector3(COLUMN[lost], 0, 0)
	L.cylinder(gap, "lamp_foot", Vector3(0, 0.05, 0), 0.16, 0.1, m.brass, false, 10)
	L.cylinder(gap, "lamp_glass", Vector3(0, 0.24, 0), 0.11, 0.28, _glow(WELL_COL, 2.6), false, 10)
	var folded := Node3D.new()
	folded.name = "folded_blankets"
	folded.position = Vector3(0, 0, -0.6)
	gap.add_child(folded)
	if pockets.has(lost):
		_fold(folded, int(pockets[lost].count))
	rt.gap = gap
	rt.folded = folded
	_refresh(rt, st)


static func _fold(parent: Node3D, count: int) -> void:
	for i in count:
		L.box(parent, "blanket", Vector3(0, 0.05 + i * 0.09, 0), Vector3(0.6, 0.08, 0.42), _glow(BLANKET, 0.0), false)


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	if energy > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = energy
	return mat


static func _label(root: Node3D, pos: Vector3, yaw: float, text: String, color: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = yaw
	l.font_size = size
	l.pixel_size = 0.005
	l.modulate = color
	l.outline_size = 8
	root.add_child(l)
	return l


## The player's right-hand side as they face a horn on a wall.
static func _right(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))


## Turns a bare figure node into one person. Returns the lamp and its height.
static func dress(fig: Node3D, id: String, i: int, st: Dictionary) -> Dictionary:
	var who: Array = PEOPLE[id][i]
	var tall: float = who[2]
	var skin := _glow(Color("b98d6e") if i % 2 == 0 else Color("8a6248"), 0.0)
	var lift := 0.0
	if id == "sorters" and i == 0:
		# The leg can't take weight, so she comes up on a mail trolley.
		lift = 0.35
		var wood := _glow(Color("5b4229"), 0.0)
		L.box(fig, "mail_trolley", Vector3(0, 0.32, 0.15), Vector3(0.8, 0.12, 1.3), wood, false)
		for x: float in [-0.32, 0.32]:
			for z: float in [-0.3, 0.6]:
				L.cylinder(fig, "trolley_wheel", Vector3(x, 0.13, z), 0.13, 0.06, wood, false, 10).rotation.z = PI * 0.5
		L.box(fig, "splint", Vector3(0.14, 0.48, 0.5), Vector3(0.14, 0.12, 0.7), _glow(Color("d8c8a8"), 0.0), false)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.15 + tall * 0.08
	cap.height = tall - 0.24
	body.mesh = cap
	body.position.y = lift + cap.height * 0.5
	body.material_override = _glow(Color(str(who[1])), 0.0)
	fig.add_child(body)
	var head := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.15
	ball.height = 0.3
	head.mesh = ball
	head.position.y = lift + tall - 0.15
	head.material_override = skin
	fig.add_child(head)
	match str(who[0]):
		"Osk":
			L.box(fig, "satchel", Vector3(-0.32, 0.8, 0), Vector3(0.14, 0.4, 0.4), _glow(Color("7a5a34"), 0.0), false)
		"Tam":
			L.cylinder(fig, "scarf", Vector3(0, tall - 0.32, 0), 0.2, 0.12, _glow(Color("c8b04a"), 0.0), false, 12)
		"Jory":
			L.cylinder(fig, "cap", Vector3(0, tall - 0.02, 0.04), 0.17, 0.08, _glow(Color("3a4a2c"), 0.0), false, 12)
		"Bess":
			for x: float in [-0.1, 0.1]:
				L.box(fig, "boot", Vector3(x, 0.09, 0.08), Vector3(0.16, 0.18, 0.34), _glow(Color("2a1c14"), 0.0), false)
		"Crewe":
			L.box(fig, "ledger", Vector3(-0.2, tall * 0.6, 0.27), Vector3(0.3, 0.38, 0.07), _glow(Color("8a2f2a"), 0.0), false)
	var shawl: Node3D = L.cone(fig, "blanket_shawl", Vector3(0, lift + tall - 0.52, 0), cap.radius + 0.16, 0.17, 0.5, _glow(BLANKET, 0.0), 12)
	shawl.visible = bool(st.get("line_blankets", false))
	var lamp := MeshInstance3D.new()
	var bulb := SphereMesh.new()
	bulb.radius = 0.05
	bulb.height = 0.13
	lamp.mesh = bulb
	lamp.name = "hand_lamp"
	var tin := _glow(Color("4a3a26"), 0.0)
	L.cylinder(lamp, "lamp_foot", Vector3.DOWN * .075, .062, .025, tin, false, 8)
	L.cone(lamp, "lamp_hood", Vector3.UP * .085, .068, .02, .05, tin, 8)
	L.cylinder(lamp, "lamp_bail", Vector3.UP * .15, .008, .09, tin, false, 6)
	for a in 4:
		L.cylinder(lamp, "lamp_wire", Vector3(.055, 0, 0).rotated(Vector3.UP, TAU * (a + .5) / 4.0), .006, .15, tin, false, 4)
	lamp.material_override = _glow(WELL_COL, 2.0)
	lamp.position = Vector3(tall * 0.17, lift + tall * 0.6, 0.1)
	fig.add_child(lamp)
	var painted: String = {"sorters": ["marrit", "osk", "refugee_a", "refugee_c", "refugee_b"], "runners": ["tam", "jory", "bess"],
		"clerks": ["crewe", "lisk", "refugee_c", "refugee_b"]}[id][i]
	if Cast.swap(fig, painted, tall * (.86 if painted == "marrit" else 1.0), ["trolley", "blanket_shawl", "hand_lamp"], {"lift": lift}) != null:
		# A painted coat takes no cape: the blanket is rolled across the shoulders instead.
		shawl.free()
		shawl = L.cylinder(fig, "blanket_shawl", Vector3(0, lift + tall * .79, -.1), .075, tall * .36, _glow(BLANKET.darkened(.45), 0.0), false, 12)
		shawl.rotation = Vector3(0, 0, PI * .5 - .12)
		shawl.visible = bool(st.get("line_blankets", false))
	return {"lamp": lamp, "tall": tall, "lift": lift, "shawl": shawl}


# =============================================================================
# The muster: where each person stands, and what their lamp is doing
# =============================================================================

static func pose(st: Dictionary, id: String, i: int, pockets: Dictionary, muster: Vector3) -> Dictionary:
	var at := muster + Vector3(COLUMN[id] + (i % 3) * 0.8 - 0.8, 0, -floorf(i / 3.0) * 0.9)
	var done := bool(st.get("line_done", false))
	var lost := str(st.get("line_lost", "")) if done else ""
	var everyone := done and lost.is_empty()
	if id == "sorters" and i == 0:
		at.x -= 0.5  # Room for the trolley.
	if id == "clerks":
		# They stand at the back until there is nobody left to stand behind.
		if not everyone:
			at.z -= 1.6
		if i == 1 and answer(st, id) == "crewe":
			at.x += 1.6
	if everyone:
		if id == "runners" and i == 2:
			return {"at": muster + Vector3(-5.3, 0, 1.1), "yaw": PI, "lamp": "up"}
		return {"at": at, "yaw": 0.0, "lamp": "up"}
	if not COLUMN.has(lost):
		return {"at": at, "yaw": 0.0, "lamp": "held"}
	if KEEPER[lost][0] == id and KEEPER[lost][1] == i:
		var side := 1.0 if COLUMN[id] > COLUMN[lost] else -1.0
		return {"at": muster + Vector3(COLUMN[lost] + side * 0.8, 0, 0), "yaw": -side * PI * 0.5, "lamp": "down"}
	var d: Vector3 = pockets[lost].riser - at
	return {"at": at, "yaw": atan2(d.x, d.z), "lamp": "low"}


## Sends everybody to their place for the state as it now stands. People still
## walking out of a cage keep their route and only its last step changes.
static func settle(rt: Dictionary, st: Dictionary, pockets: Dictionary, muster: Vector3) -> void:
	for f: Dictionary in rt.figures:
		var to := pose(st, f.id, f.i, pockets, muster)
		f.target = to.at
		f.path[f.path.size() - 1] = to.at
		f.yaw = to.yaw
		set_lamp(f, to.lamp)
	var lost := str(st.line_lost)
	if COLUMN.has(lost):
		rt.gap.position = muster + Vector3(COLUMN[lost], 0, 0)
		_fold(rt.folded, int(pockets[lost].count))
	_refresh(rt, st)


static func set_lamp(f: Dictionary, mode: String) -> void:
	f.lamp_mode = mode
	var lamp: MeshInstance3D = f.lamp
	lamp.visible = mode != "down"
	var share: float = {"up": 1.12, "low": 0.28}.get(mode, 0.6)
	lamp.position.y = float(f.lift) + float(f.tall) * share
	(lamp.material_override as StandardMaterial3D).emission_energy_multiplier = {"up": 3.4, "low": 0.7}.get(mode, 2.0)


static func arrived(f: Dictionary) -> bool:
	return is_instance_valid(f.node) and (f.node as Node3D).position.distance_to(f.target) < 0.3


static func step(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	if bool(st.line_done) and float(rt.capsule_t) > 0.0:
		rt.capsule_t = float(rt.capsule_t) - dt
		if float(rt.capsule_t) <= 0.0 and _capsule_waiting(rt, st):
			game._sound_at("iron_release", DISPATCH + Vector3.UP, 1.5)
			game._sound_at("bell", DISPATCH + Vector3.UP, 1.5)
			game._message("A CAPSULE FROM DISPATCH  •  WEST OF THE GATE", 4.0)
	_refresh(rt, st)


static func _capsule_waiting(rt: Dictionary, st: Dictionary) -> bool:
	return bool(st.line_done) and bool(st.get("drill_helped", false)) and not bool(st.line_blankets) and float(rt.capsule_t) <= 0.0


static func _refresh(rt: Dictionary, st: Dictionary) -> void:
	for id: String in rt.plates:
		var show := _voice(st, id) == "asked" and not _up(st, id) and not bool(st.line_done)
		for plate: Label3D in rt.plates[id]:
			plate.visible = show
	rt.capsule.visible = _capsule_waiting(rt, st)
	rt.folded.visible = bool(st.line_blankets)
	rt.gap.visible = false
	var lost := str(st.line_lost)
	if bool(st.line_done) and KEEPER.has(lost):
		for f: Dictionary in rt.figures:
			if f.id == KEEPER[lost][0] and f.i == KEEPER[lost][1]:
				rt.gap.visible = arrived(f)


# =============================================================================
# At the tubes
# =============================================================================

## Prompt and action once the crew has been spoken to. Empty before that, so the
## first word at each tube stays with relay_line.
static func tube(game, st: Dictionary, id: String, pk: Dictionary, p: Vector3, use: bool, heart: String) -> String:
	var state := _voice(st, id)
	if state.is_empty():
		return ""
	var mute := heart == "caelen"
	if state == "spoken":
		if use:
			st.line_voices[id] = "asked"
			_overhear(game, st, id)
		return "[ E ] KEEP LISTENING  •  THEY'RE ARGUING DOWN THERE"
	if state == "asked":
		var side := (p - (pk.tube as Vector3)).dot(_right(pk.rot))
		if absf(side) < SIDE_DEAD:
			if use:
				_overhear(game, st, id)
			return "[ E ] LISTEN AGAIN  •  STEP LEFT OR RIGHT TO ANSWER"
		var pick: String = ANSWERS[id][1 if side > 0.0 else 0]
		if use:
			_reply(game, st, id, pick, mute)
		return "[ E ] %s  •  %s" % ["KNOCK" if mute else "ANSWER", PLATES[pick]]
	if use:
		hush(game)
		_say(game, _tube_name(AFTER[state][0]), AFTER[state][1])
	return ("[ E ] TAP ON THE %s' TUBE" if mute else "[ E ] SPEAK INTO THE %s' TUBE") % pk.short


static func _overhear(game, st: Dictionary, id: String) -> void:
	hush(game)
	match id:
		"sorters":
			_say(game, _tube_name("OSK"), "Take us next. Marrit's leg won't keep, and she's got a girl at home.")
			if _up(st, "runners"):
				_say(game, _tube_name("MARRIT"), "Leave my girl out of it, Osk. If the clerks are still down, they go before me.")
			else:
				_say(game, _tube_name("MARRIT"), "Leave my girl out of it, Osk. There are children in the east well. They go first.")
		"runners":
			_say(game, _tube_name("TAM"), "Say it's us next. Say it loud, so she hears.")
			_say(game, _tube_name("JORY"), "Don't you lie to her. I can count lifts.")
		"clerks":
			_say(game, _tube_name("CREWE"), "Leave us till last. We wrote the queue. We're all agreed.")
			_say(game, _tube_name("LISK"), "We're not agreed. He never asked. I want to come up.")


static func _reply(game, st: Dictionary, id: String, pick: String, mute: bool) -> void:
	st.line_voices[id] = pick
	hush(game)
	var r: Array = REPLIES[pick]
	var said: String = r[1] if mute else r[0]
	var back: String = r[3]
	if pick == "truth" and _enough(st):
		said = "Two knocks. There's a lift for every well now. He counted twice." if mute else "There's a lift for every well now. I counted twice."
		back = "Then I'll count too. ...All right. All right."
	if mute:
		game._sound_at("lever", game.player.global_position + Vector3.UP, 1.6)
	_say(game, "ILSE" if mute else "CAELEN", said, ILSE_COL if mute else CAELEN_COL)
	_say(game, _tube_name(r[2]), back)
	if pick == "crewe":
		game._message("SOMEONE STEPS BACK FROM THE TUBE", 3.0)


static func _tube_name(who: String) -> String:
	return "%s — DOWN THE TUBE" % who


# =============================================================================
# Beats relay_line already plays, in the words of whoever was listened to
# =============================================================================

## [speaker, line] for the crew left when the Lung runs dry, or [] for the usual.
static func dry_line(st: Dictionary, id: String) -> Array:
	match answer(st, id):
		"marrit": return ["MARRIT", "That's the lung gone quiet. ...I did say last. I meant it."]
		"osk": return ["OSK", "I told her she was going home. I'd already told her."]
		"promise": return ["TAM", "You said us next. She's stood by the cage. ...Hello?"]
		"truth": return ["JORY", "That was the last one. I counted. ...Are you still looking?"]
		"lisk": return ["LISK", "Crewe says it's the right order. I still want to come up. I'm just telling you."]
	return []


static func cage_line(st: Dictionary, id: String) -> Array:
	if id == "sorters" and _listened(st, id) and not _up(st, "runners"):
		return ["MARRIT", "That's us up before the children. You'd better not be finished."]
	match answer(st, id):
		"promise": return ["BESS", "You said! Tam, he said, and here we are!"]
		"truth": return ["JORY", "You could have fobbed us off. ...Thank you."]
		"lisk": return ["LISK", "Crewe put his hand up last. But he put it up."]
	return []


## What the journal adds about a crew left below.
static func journal(st: Dictionary, left: String) -> String:
	match left:
		"sorters":
			if answer(st, left) == "marrit":
				return " I had asked Marrit, and Marrit had said last."
			if answer(st, left) == "osk":
				return " I had told Osk to get her ready."
		"runners":
			if answer(st, left) == "promise":
				return " I had told them they were next."
			if answer(st, left) == "truth":
				return " I had told them there weren't enough lifts. Jory thanked me for it."
		"clerks":
			if _listened(st, left):
				return " Crewe had asked for it. Lisk had asked to come up."
			return " The clerks had asked for it. That doesn't make it lighter."
	return ""


# =============================================================================
# In the hall: the muster and Dispatch
# =============================================================================

static func hall(game, st: Dictionary, rt: Dictionary, p: Vector3, use: bool) -> String:
	if Vector2(p.x - DISPATCH.x, p.z - DISPATCH.z).length() < DISPATCH_REACH:
		return _dispatch(game, st, rt, use)
	var best := {}
	var near := TALK_REACH
	for f: Dictionary in rt.figures:
		if arrived(f):
			var d := Vector2(p.x - f.target.x, p.z - f.target.z).length()
			if d < near:
				near = d
				best = f
	if best.is_empty():
		return ""
	var line := muster_line(st, best.id)
	if use:
		hush(game)
		_say(game, FULL[line[0]], line[1])
	return "[ E ] TALK TO %s" % line[0]


static func muster_line(st: Dictionary, id: String) -> Array:
	var ans := answer(st, id)
	if not bool(st.line_done):
		match id:
			"sorters": return ["MARRIT", "I'm counting heads. Don't talk to me, I'll lose my place."]
			"runners": return ["TAM", "She won't sit down. She wants to see who comes up."]
		return ["CREWE", "We'll keep to the back. People would rather not look at us."]
	var lost := str(st.line_lost)
	match id:
		"sorters":
			match lost:
				"runners":
					if ans == "marrit":
						return ["MARRIT", "You asked me what I wanted. I wanted the children up."]
					if _listened(st, id):
						return ["MARRIT", "I said they go before me. You were at the tube. You heard me."]
					return ["MARRIT", "They were singing back at us, those three. All night."]
				"clerks":
					return ["MARRIT", "They stamped my mother's name once. I'd still have waited for them."]
			if ans == "marrit":
				return ["MARRIT", "I said last, and there isn't a last. Twelve. I've counted it three times."]
			if ans == "osk":
				return ["MARRIT", "Osk was right about the leg. Don't you dare tell him."]
			return ["MARRIT", "Twelve. I've counted it three times. I like how it comes out."]
		"runners":
			match lost:
				"sorters":
					if ans == "truth":
						return ["JORY", "I counted the lifts with you. I keep on counting them."]
					return ["TAM", "The sorters knocked along when she sang. So she'd have a drum."]
				"clerks":
					if _listened(st, "clerks"):
						return ["BESS", "Lisk taught me a knock. I just did it. Nobody did it back."]
					return ["TAM", "The clerks called the time for us, every quarter hour. It's gone quarter past."]
			if ans == "promise":
				return ["BESS", "You said, and then you did. I'm Bess. I'm not the little one."]
			if ans == "truth":
				return ["JORY", "You could have lied. I'd have known. ...You found one, though."]
			return ["TAM", "She's called Bess. She'd like it known that she wasn't scared. Jory was."]
	match lost:
		"runners":
			if answer(st, "runners") == "promise":
				return ["LISK", "You told them they were next. The wells can hear each other. We all heard."]
			return ["CREWE", "Three children down there, and four of us up here. I won't put my name to that."]
		"sorters":
			if ans == "lisk":
				return ["LISK", "I said I wanted to come up. I never said instead of them."]
			return ["CREWE", "Five sorters, for four clerks. I'd have sent that back."]
	if ans == "lisk":
		return ["LISK", "Nobody's behind us. I keep looking round. There's nobody behind us."]
	if ans == "crewe":
		return ["CREWE", "I told you we were agreed. Lisk has corrected me. At length."]
	if bool(st.line_archive_burned):
		return ["CREWE", "Every name I ever stamped, and it came to one breath. It's the best use they've had."]
	return ["CREWE", "I had something ready to say, for being left. I don't know what to do with it."]


static func _dispatch(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if _capsule_waiting(rt, st):
		if use:
			_open_capsule(game, st, rt)
		return "[ E ] OPEN THE CAPSULE FROM DISPATCH"
	if use:
		hush(game)
		game._sound_at("bell", DISPATCH + Vector3.UP, 1.3)
		if bool(st.get("drill_helped", false)):
			if bool(st.line_blankets):
				_dot(game, "Still here, love. Every pin's back in its hole.")
			else:
				_dot(game, "I'm at my switch. The red one's down and it's staying down. Get them up, I'll find something warm.")
		elif bool(st.get("drill_taught", false)):
			_dot(game, "You showed me the red one, and I still left it to you. ...Show me again sometime. I'd stay.")
		else:
			game._message("IT RINGS AND RINGS  •  NOBODY AT DISPATCH", 3.2)
	return "[ E ] RING DISPATCH"


static func _open_capsule(game, st: Dictionary, rt: Dictionary) -> void:
	st.line_blankets = true
	hush(game)
	for f: Dictionary in rt.figures:
		f.shawl.visible = true
	_refresh(rt, st)
	game._sound_at("pickup", DISPATCH + Vector3.UP, 0.8)
	_dot(game, "My hand was on the red one before I'd thought about it. You did that.")
	if str(st.line_lost).is_empty():
		_dot(game, "Twelve blankets. I counted them onto the belt.")
	else:
		_dot(game, "I sent twelve. ...No, don't send any back.")
	game._message("DOT'S BLANKETS  •  THEY PASS THEM DOWN THE LINE", 4.0)


# =============================================================================
# Speech
# =============================================================================

static func hush(game) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("cancel_group"):
		(n as Object).call("cancel_group", GROUP)


static func _dot(game, line: String) -> void:
	_say(game, "DOT FERRANCE — DISPATCH", line, DOT_COL)


static func _say(game, speaker: String, line: String, color := WELL_COL) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("submit_line"):
		(n as Object).call("submit_line", {
			"group_id": GROUP,
			"speaker": speaker,
			"speaker_id": "ilse" if speaker == "ILSE" else "",
			"line": line,
			"color": color,
		})
