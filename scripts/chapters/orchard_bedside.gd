extends RefCounted

## Optional: Marlow's count, on the far side of bed III. Four numbered floats hang on
## a line along his cot. Three are in, the fourth is out, and the surgeons strapped his
## hand short of it. Let the hand go and bring raft four in for him, and he draws it
## back out and knocks. He wants to call it in himself. One tree keeps time with the
## knock, which is the only clue here to a graft: nothing names the tree or the dial.
##
## After the theatre the same gesture gets a different reply. Freed, nothing pulls the
## float back. Kept, his hand still does, and the tree calls it a beat behind him.
##
## Never needed for the knot, the guide or either choice. Knocks add no noise events,
## so they cannot draw orderlies or split the knot. Every key defaults to false.
const L = preload("res://scripts/level_builder.gd")

const STRAP := "bedside_strap" # The hand is loose.
const REFUSED := "bedside_refused" # He took raft four back before the choice.
const HOME := "bedside_home" # Freed: the player brought raft four in.
const KEPT := "bedside_kept" # Kept: he took it back again.

const TREE := "a"
const STAND := Vector3(-41.65, 0, 10.5)
const REACH := .95
const LINE_X := -42.28
const LINE_Y := 1.0
const FLOAT_IN := 10.82
const FLOAT_OUT := 9.82
const PULL := .9
const BEAT := .45
const PALE := Color("ffe2a4")
const HAND := Vector3(-42.34, 1.05, 10.5)
const HAND_BOUND := Vector3(-42.52, .86, 10.66)
const SHOULDER := Vector3(-42.76, .86, 11.05)
const SHOULDER_UP := Vector3(-42.8, 1.12, 10.95)


static func build(game, root: Node3D, st: Dictionary, room: Dictionary) -> void:
	var m: Dictionary = game.mats
	var rail := L.box(root, "bedside_rail", Vector3(LINE_X, .84, 10.52), Vector3(.1, .08, 1.75), m.timber, false)
	for z: float in [9.68, 11.36]:
		L.box(root, "bedside_post", Vector3(LINE_X, .74, z), Vector3(.08, .62, .06), m.timber, false)
	L.cylinder(root, "bedside_line", Vector3(LINE_X, LINE_Y, 10.52), .009, 1.68, m.brass, false, 6).rotation.x = PI * .5
	_label(rail, Vector3(.055, 0, 0), "MARLOW  ·  QUAY STEPS", .0011)
	_label(rail, Vector3(.055, 0, .72), "IN", .0013)
	_label(rail, Vector3(.055, 0, -.72), "OUT", .0013)
	var floats: Array = []
	for i in 4:
		var raft := L.box(root, "bedside_raft_%d" % (i + 1), Vector3(LINE_X, LINE_Y, 11.27 - i * .15),
			Vector3(.1, .13, .11), m.brass if i == 3 else m.timber, false)
		_label(raft, Vector3(.054, 0, 0), str(i + 1), .0024)
		floats.append(raft)
	# Warmer than the ash body: the hand is what the player has to watch.
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("c79f7f")
	skin.roughness = .85
	var arm := L.cylinder(root, "marlow_arm", SHOULDER, .05, 1.0, skin, false, 8)
	var hand := L.box(root, "marlow_hand", HAND_BOUND, Vector3(.12, .05, .13), skin, false)
	for i in 4:
		L.box(hand, "finger", Vector3(.075, -.025, -.05 + i * .033), Vector3(.05, .055, .024), skin, false)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("654737")
	leather.roughness = .9
	var strap := L.box(root, "marlow_strap", HAND_BOUND, Vector3(.17, .08, .06), leather, false)
	# The answering tree takes the colour of the sap light in his chest, so it stands
	# out behind the nearer one even when seen from the cot.
	var lit: ShaderMaterial = room.mats.blossom.duplicate()
	lit.set_shader_parameter("leaf", Color("9ff0c8"))
	lit.set_shader_parameter("shade", Color("2f6b58"))
	lit.set_shader_parameter("glow", 1.3)
	room.bedside = {"lit": lit, "raft": floats[3], "arm": arm, "hand": hand, "strap": strap,
		"act": "", "t": 0.0, "beats": 0, "answers": 0, "shake": 0.0}
	_pose(st, room.bedside)


static func _label(parent: Node3D, pos: Vector3, text: String, pixel: float) -> void:
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = PI * .5
	label.text = text
	label.font_size = 48
	label.pixel_size = pixel
	label.outline_size = 8
	label.modulate = PALE
	parent.add_child(label)


static func _is(st: Dictionary, key: String) -> bool:
	return st.get(key) == true


static func _choice(st: Dictionary) -> String:
	return str(st.get("graft_choice", ""))


# --- Pose --------------------------------------------------------------------

static func _pose(st: Dictionary, rig: Dictionary) -> void:
	var freed := _choice(st) == "free"
	var loose := _is(st, STRAP)
	var hand := HAND if loose else HAND_BOUND
	var z := FLOAT_IN if freed and _is(st, HOME) else FLOAT_OUT
	var t: float = rig.t
	match str(rig.act):
		"home":
			z = lerpf(FLOAT_OUT, FLOAT_IN, smoothstep(0.0, .6, t))
		"refuse":
			var back := smoothstep(PULL, PULL + .7, t)
			z = lerpf(FLOAT_OUT, FLOAT_IN, smoothstep(0.0, .6, t) - back)
			hand.z -= .22 * sin(back * PI)
	if loose and not freed:
		# The hand lifts just before each knock and lands on it.
		var next := _knock_at(rig, int(rig.beats)) - t
		if rig.act != "" and int(rig.beats) < 4 and next < .2:
			hand.y += .1 * sin(clampf(next / .2, 0.0, 1.0) * PI)
	(rig.raft as Node3D).position.z = z
	(rig.hand as Node3D).position = hand
	var strap: Node3D = rig.strap
	strap.position = Vector3(LINE_X + .06, .7, 10.72) if loose else HAND_BOUND
	strap.rotation.x = PI * .5 if loose else 0.0
	# Once the roots let go he is half raised, so the shoulder is higher.
	var shoulder := SHOULDER_UP if freed else SHOULDER
	var reach := hand - shoulder
	var arm: Node3D = rig.arm
	arm.transform = Transform3D(Basis(Quaternion(Vector3.UP, reach.normalized())).scaled_local(Vector3(1, reach.length(), 1)),
		shoulder + reach * .5)


static func _knock_at(rig: Dictionary, beat: int) -> float:
	return (2.0 if rig.act == "refuse" else .9) + beat * BEAT


# --- Runtime -----------------------------------------------------------------

## Runs after the ward's own animation, so a knock shows on top of the idle glow.
static func step(game, st: Dictionary, room: Dictionary, delta: float) -> void:
	var rig: Dictionary = room.get("bedside", {})
	if rig.is_empty():
		return
	if rig.act != "":
		_advance(game, st, room, rig, delta)
	if rig.shake > 0.0:
		rig.shake = maxf(0.0, rig.shake - delta * 2.5)
		var plain: Material = room.mats.withered if _choice(st) == "free" else room.mats.blossom
		for puff: MeshInstance3D in room.trees[TREE].canopy:
			puff.material_override = rig.lit if rig.shake > .4 else plain
			puff.rotation.x = sin(rig.shake * 22.0) * .09 * rig.shake
	_pose(st, rig)


static func _advance(game, st: Dictionary, room: Dictionary, rig: Dictionary, delta: float) -> void:
	rig.t += delta
	if rig.act == "home":
		if rig.t >= 1.6:
			rig.act = ""
			st[HOME] = true
			game._sound_at("lever", HAND, .7)
			game._story_event("bedside_free", "RAFT FOUR, IN",
				"I went back to Marlow's cot and brought the fourth float in. I left my hand on it a while, in case. Nothing pulled it back. He'd already called that one home himself.",
				"Nothing pulls it back.")
		return
	# A true graft keeps his time. One sealed in wax is a full beat behind.
	var kept := _choice(st) == "keep"
	var lag := BEAT * 1.6 if kept else .08
	while rig.beats < 4 and rig.t >= _knock_at(rig, rig.beats):
		rig.beats += 1
		game._sound_at("lever", HAND, 1.35)
	while rig.answers < 4 and rig.t >= _knock_at(rig, rig.answers) + lag:
		rig.answers += 1
		_answer(game, room, rig)
	if kept and rig.answers > 0:
		(room.trees[TREE].whisper as Label3D).text = "RAFT FOUR! COME ABOUT!"
	if rig.answers < 4 or rig.t < _knock_at(rig, 3) + lag + .5:
		return
	var act: String = rig.act
	rig.act = ""
	if act != "refuse":
		return
	if kept:
		st[KEPT] = true
		game._story_event("bedside_keep", "RAFT FOUR, STILL OUT",
			"Marlow's hand is warm and it still knows the line. I brought raft four in and he took it out again and knocked. The tree called it home in his voice, a beat behind him. He didn't wait for it. He's still keeping the count.",
			"The voice comes a beat late. His hand doesn't wait for it.")
	else:
		st[REFUSED] = true
		game._story_event("bedside_refused", "RAFT FOUR",
			"They'd strapped Marlow's hand just short of his count. I let it go and brought the fourth float in for him. He drew it straight back out and knocked four times on the rail. He won't have it called in by anybody else. Somewhere in the ward, something kept time with him.",
			"He wants it left out. Something in the ward kept time with him.")


static func _answer(game, room: Dictionary, rig: Dictionary) -> void:
	var tree: Dictionary = room.trees[TREE]
	(tree.glow as OmniLight3D).light_energy = 7.0
	rig.shake = 1.0
	game._sound_at("lever", (tree.node as Node3D).position + Vector3.UP * 3.0, .6)


# --- Interaction -------------------------------------------------------------

static func interact(game, st: Dictionary, room: Dictionary, use := false) -> String:
	var rig: Dictionary = room.get("bedside", {})
	var p: Vector3 = game.player.global_position
	if rig.is_empty() or Vector2(p.x - STAND.x, p.z - STAND.z).length() > REACH or absf(p.y) > 1.2:
		return ""
	if rig.act != "":
		return "MARLOW’S COUNT"
	var choice := _choice(st)
	if not _is(st, STRAP):
		if use:
			st[STRAP] = true
			game._sound_at("pickup", HAND, .7)
			game._message("The strap falls. The hand stays where it was." if choice == "free"
				else "The strap falls. His hand goes straight to the line.", 3.5)
		return "[ E ] LOOSEN THE WRIST STRAP"
	if choice == "free":
		if _is(st, HOME):
			return ""
		if use:
			_start(game, rig, "home")
		return "[ E ] BRING RAFT 4 IN"
	if not _is(st, KEPT if choice == "keep" else REFUSED):
		if use:
			_start(game, rig, "refuse")
		return "[ E ] BRING RAFT 4 IN"
	if use:
		_start(game, rig, "knock")
	return "[ E ] KNOCK ON THE RAIL"


static func _start(game, rig: Dictionary, act: String) -> void:
	rig.act = act
	rig.t = 0.0
	rig.beats = 0
	rig.answers = 0
	game._sound_at("lever", HAND, 1.0 if act == "knock" else 1.6)
