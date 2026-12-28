extends RefCounted
## The woman who kept the list asks before she writes anybody down.
##
## Once the press is void and the garden lift has brought Caelen home, Seraphina
## stands at a writing leaf beside her desk with one ruled line and the pen
## turned round. He can sign it, lay the blotter over it, or walk on.
##
## Durable state is one flat key on ch6_register, always read with a default:
##   st.column_choice = "" | "sign" | "blank"
## "" covers never met, never asked and walked away. She does not guess which.
## Whether she has asked, and how far a hold has gone, lives only in r.column.
##
## Committing takes three deliberate things: hear her ask, stand at the pen or
## at the blotter, and hold a fresh press. Letting go or stepping back undoes it.
##
## The leaf stands outside the Night Roll's reach, so both stay usable.

const More := preload("res://scripts/chapters/more_to_say.gd")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Meshes3D = preload("res://scripts/meshes_3d.gd")
const Skyline = preload("res://scripts/chapters/hollow_skyline.gd")

const SIGN := "sign"
const BLANK := "blank"
const GROUP := "register_column"
const LEAF := Vector3(-2.8, 12, 46)
const HOLD_TIME := 1.2
const REACH_X := 1.5
const MIDDLE := .22
const LEAVE := 5.5
const LINE_Z := -.08
const PEN_HOME := Vector3(.57, .05, .1)
const BLOTTER_HOME := Vector3(-.62, .07, .1)
const BLOTTER_DOWN := Vector3(.27, .07, -.12)

const SERA_COL := Color("ffcd96")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")


static func choice(st: Dictionary) -> String:
	var value := str(st.get("column_choice", ""))
	return value if value in [SIGN, BLANK] else ""


static func available(game, st: Dictionary) -> bool:
	return st.get("press_done", false) and "register_home" in game.story_flags


# ------------------------------------------------------------------- build --

static func build(game, root: Node3D, st: Dictionary, r: Dictionary) -> void:
	var m: Dictionary = game.mats
	var paper := _mat(Color("a8895c"))
	var ink := _mat(Color("0c0710"))
	var felt := _mat(Color("7d2f38"))
	var spot := Node3D.new()
	spot.name = "last_column"
	spot.position = LEAF
	root.add_child(spot)
	var c := {"spot": spot, "asked": false, "arm": "", "hold": 0.0, "strokes": []}
	r.column = c
	c.body = L.box(spot, "writing_leaf", Vector3(0, .49, 0), Vector3(1.9, .98, .72), m.timber)
	var top := Node3D.new()
	top.name = "slope"
	top.position = Vector3(0, 1.04, 0)
	top.rotation.x = .12
	spot.add_child(top)
	L.box(top, "board", Vector3.ZERO, Vector3(2, .06, .84), m.timber, false)
	L.box(top, "sheet", Vector3(0, .035, 0), Vector3(.96, .012, .66), paper, false)
	# One line, and nothing else on the page.
	L.box(top, "ruled_line", Vector3(0, .043, LINE_Z), Vector3(.84, .004, .008), ink, false)
	var last := Vector3.ZERO
	for i in 34:
		var t := i / 33.0
		var at := Vector3(-.33 + .6 * t + .028 * sin(t * 44), .046, LINE_Z - .018 - .06 * absf(cos(t * 22)) * (1.5 if i < 5 else .8))
		if i > 0:
			var stroke := L.box(top, "signature", (at + last) * .5, Vector3(at.distance_to(last) + .006, .005, .014), ink, false)
			stroke.rotation.y = -atan2(at.z - last.z, at.x - last.x)
			c.strokes.append(stroke)
		last = at
	# Local -Z is the nib. At rest it points at her and the handle at him.
	c.pen = Node3D.new()
	c.pen.name = "turned_pen"
	top.add_child(c.pen)
	L.cylinder(c.pen, "shaft", Vector3(0, 0, .12), .013, .3, m.brass).rotation.x = PI * .5
	L.cone(c.pen, "nib", Vector3(0, 0, -.07), .013, .002, .08, ink).rotation.x = -PI * .5
	c.blotter = Node3D.new()
	c.blotter.name = "blotter"
	top.add_child(c.blotter)
	L.box(c.blotter, "felt", Vector3.ZERO, Vector3(.32, .05, .17), felt, false)
	L.box(c.blotter, "back", Vector3(0, .035, 0), Vector3(.3, .03, .15), m.timber, false)
	L.cylinder(c.blotter, "knob", Vector3(0, .08, 0), .03, .07, m.brass)
	c.sign = Skyline.sign(spot, Vector3(0, .51, .42), "")
	c.sign.pixel_size = .0025
	Signs.board(c.sign, 0, m, {"room": "SIGNED   •   IN HIS OWN HAND", "mat": m.iron})
	c.tags = []
	for side in [-1, 1]:
		var tag: Label3D = Skyline.sign(spot, Vector3(-.62 if side < 0 else .3, .82, .42), "BLOTTER" if side < 0 else "PEN")
		tag.font_size = 22
		tag.pixel_size = .004
		Signs.board(tag, 0, m, {"mat": m.iron})
		c.tags.append(tag)
	c.light = game._light(LEAF + Vector3(0, 2.2, .7), Color("ffd6a0"), .7, 3.6)
	c.actor = Node3D.new()
	c.actor.name = "seraphina_at_the_leaf"
	c.actor.position = Vector3(0, 0, -.78)
	c.actor.rotation.y = PI
	spot.add_child(c.actor)
	c.rig = Meshes3D.build_npc_rig("seraphina", m)
	c.actor.add_child(c.rig)
	c.clock = 0.0
	_sync(game, st, r)


static func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .9
	return mat


# ---------------------------------------------------------------- the desk --

static func interact(game, st: Dictionary, r: Dictionary, use: bool) -> String:
	if not available(game, st) or st.travel != 0:
		return ""
	var c: Dictionary = r.column
	var side := _side(game)
	if side == "":
		return ""
	match choice(st):
		SIGN:
			if use:
				_more(game, st, [
					"It's dry. You press hard. I can feel your name through the next three pages.",
					"I moved the lamp back a hand. Ink lasts longer out of the light.",
				])
			return "[ E ] LOOK AT YOUR LINE"
		BLANK:
			if use:
				_more(game, st, [
					"Still blank. I look every night. I don't touch it.",
					"Somebody asked who that line is for. I said it's taken.",
				])
			return "[ E ] LOOK AT THE BLANK LINE"
	if not c.asked:
		if use:
			_ask(game, c)
		return "[ E ] HEAR WHAT SERAPHINA IS ASKING"
	if side == "middle":
		if use:
			_ask(game, c)
		return "PEN ON THE RIGHT  •  BLOTTER ON THE LEFT  •  OR WALK ON"
	# This press only starts the hold. step() has to see it kept down.
	if use and c.arm == "":
		c.arm = side
		c.hold = 0.0
		game._sound_at("step", LEAF + Vector3.UP, 1.5)
	if c.arm != "":
		return "SIGNING  •  LET GO TO STOP" if c.arm == SIGN else "BLOTTING THE EMPTY LINE  •  LET GO TO STOP"
	return "[ HOLD E ] SIGN YOUR NAME" if side == SIGN else "[ HOLD E ] LEAVE THE LINE BLANK"


## Which part of the leaf he is standing at, from the side facing her.
static func _side(game) -> String:
	var p: Vector3 = game.player.position - LEAF
	if absf(p.x) > REACH_X or p.z < .3 or p.z > 2.0 or absf(p.y) > 1:
		return ""
	if absf(p.x) < MIDDLE:
		return "middle"
	return SIGN if p.x > 0 else BLANK


static func step(game, st: Dictionary, r: Dictionary, delta: float) -> void:
	var c: Dictionary = r.column
	if available(game, st) and choice(st) == "":
		if c.asked and (st.travel != 0 or game.hp <= 0 or game.player.position.distance_to(LEAF) > LEAVE):
			# Walking on is not an answer. She lowers her hand and says nothing.
			game.narrative.cancel_group(GROUP)
			c.asked = false
			c.arm = ""
		if c.arm != "":
			if game.unpick_held and game.hp > 0 and _side(game) == c.arm:
				c.hold = minf(1.0, float(c.hold) + delta / HOLD_TIME)
				if c.hold >= 1.0:
					_commit(game, st, c)
			else:
				c.arm = ""
				game._message("THE LINE IS STILL OPEN", 2.0)
		elif c.hold > 0.0:
			c.hold = 0.0
	_sync(game, st, r)
	if c.spot.visible:
		c.clock += delta
		_pose(game, st, c)


static func _commit(game, st: Dictionary, c: Dictionary) -> void:
	var picked: String = c.arm
	c.arm = ""
	c.hold = 0.0
	if choice(st) != "" or not picked in [SIGN, BLANK]:
		return
	st["column_choice"] = picked
	game.narrative.cancel_group(GROUP)
	var mute := _heart(game) == "caelen"
	if picked == SIGN:
		game._sound_at("key_turn", LEAF + Vector3.UP, 1.4)
		_sera(game, "That's your hand. I'd have made the C smaller.", 3.6)
		_ilse(game,
			"He did that himself, Sera. I didn't so much as hold the page.",
			"...i felt the nib go in. that was him. nobody pushed...", 4.2)
		_ilse(game,
			"Mine's still struck out. Don't you mend it yet. Ask me some other night.",
			"...mine's still struck out. don't mend it yet. ask me some other night...", 4.8)
		_sera(game, "I'll keep the lamp over it until it's dry." if _heart(game) == "" else "I'll ask, Ilse. And I'll wait to be told.", 3.8)
		var body := "Sera had turned the pen round so the nib pointed at her. She asked first. Three thousand and eleven names in her hand, and the line under them is in mine."
		if mute:
			body += " It's the first thing I've said to her since the orchard."
		game._story_event("column_sign", "MY OWN HAND", body, "YOU SIGNED YOUR LINE")
	else:
		game._sound_at("step", LEAF + Vector3.UP, .7)
		_sera(game, "Blank, then. I'll blot it the same as I would a name.", 3.6)
		_ilse(game,
			"He's allowed, Sera. Don't you pencil him in when he's gone.",
			"...he's allowed, sera. don't pencil him in when he's gone...", 4.2)
		_ilse(game,
			"You left me off once and told yourself it was kind. This isn't that. He did this one.",
			"...you left me off once and told yourself it was kind. this isn't that. he did this one...", 5.0)
		_sera(game, "It's a whole line. I'll keep it that way." if _heart(game) == "" else "No. It isn't that. I'll leave it alone, Ilse.", 3.8)
		var body := "Sera ruled one line and asked if she could put me on it. I laid the blotter over it instead. She pressed it down as carefully as if there had been ink."
		if mute:
			body += " Nobody had to say no out loud for me."
		game._story_event("column_blank", "A BLANK LINE", body, "YOU LEFT THE LINE BLANK")
	game._on_checkpoint_reached("column_choice", "Seraphina's Desk")


# ------------------------------------------------------------------- voices --

static func _ask(game, c: Dictionary) -> void:
	game.narrative.cancel_group(GROUP)
	c.asked = true
	_sera(game, "I kept the list. I wrote all those people down and I never asked one of them.", 4.6)
	_sera(game, "I've ruled a line. I'd like to put you on it, Caelen. May I?", 4.2)
	if _heart(game) != "caelen":
		_say(game, "CAELEN", "You're asking.", 1.8, CAELEN_COL)
	_ilse(game,
		"Don't look at me, Sera. I talk for him. I don't sign for him.",
		"...don't listen for me, sera. i'm not going to sign for him...", 4.2)
	_ilse(game,
		"You struck me off that list and I had to hear it from the iron. So wait for him.",
		"...you struck me off that list and i had to hear it from the iron. so wait for him...", 4.8)
	_sera(game, "Take the pen, or lay the blotter on it. Or go on up the garden. I won't guess what you meant.", 5.0)


static func _more(game, st: Dictionary, lines: Array) -> void:
	var line := More.next(game, st, "column", lines)
	if line != "":
		_sera(game, line, 4.0)


static func _sera(game, line: String, seconds: float) -> void:
	_say(game, "SERAPHINA", line, seconds, SERA_COL)


## The sisters get the same two beats whichever of them kept a voice to use.
static func _ilse(game, beside: String, rooted: String, seconds: float) -> void:
	match _heart(game):
		"caelen":
			_say(game, "ILSE", beside, seconds, ILSE_COL)
		"ilse":
			_say(game, "THE GARDEN — ILSE'S VOICE", rooted, seconds, ILSE_COL)


static func _say(game, speaker: String, line: String, seconds: float, color: Color) -> void:
	game.narrative.play_sequence([{"speaker": speaker, "line": line, "duration": seconds, "color": color}], GROUP)


static func _heart(game) -> String:
	return str(game.level_states.get("ch5_orchard", {}).get("heart_choice", ""))


# ------------------------------------------------------------------ staging --

static func _sync(game, st: Dictionary, r: Dictionary) -> void:
	var c: Dictionary = r.column
	var here := available(game, st)
	c.spot.visible = here
	c.light.visible = here
	c.body.collision_layer = L.LAYER_WORLD if here else 0
	# She has carried the pen over from the desk.
	r.pen.visible = not here
	if not here:
		return
	var done := choice(st)
	var signing: float = 1.0 if done == SIGN else (c.hold if c.arm == SIGN else 0.0)
	var blotting: float = 1.0 if done == BLANK else (c.hold if c.arm == BLANK else 0.0)
	var drawn := roundi(signing * c.strokes.size())
	for i in c.strokes.size():
		c.strokes[i].visible = i < drawn
	c.pen.position = PEN_HOME
	c.pen.rotation = Vector3.ZERO
	if done == SIGN:
		# Laid down on his side, where he left it.
		c.pen.position = Vector3(.1, .05, .27)
		c.pen.rotation.y = PI * .5 + .16
	elif done == BLANK:
		# Put away along her edge.
		c.pen.position = Vector3(.1, .05, -.37)
		c.pen.rotation.y = PI * .5
	elif drawn > 0:
		var tip: Vector3 = c.strokes[drawn - 1].position
		c.pen.rotation = Vector3(-.85, .5, 0)
		c.pen.position = tip + Basis.from_euler(c.pen.rotation) * Vector3(0, 0, .11)
	c.blotter.position = BLOTTER_HOME.lerp(BLOTTER_DOWN, smoothstep(0, .45, blotting))
	c.blotter.rotation.z = 0.0 if done != "" else .16 * sin(blotting * TAU * 1.5)
	for tag: Label3D in c.tags:
		tag.visible = c.asked and done == ""
	c.sign.text = {SIGN: "SIGNED   •   IN HIS OWN HAND", BLANK: "LEFT BLANK"}.get(done, "ONE LINE   •   UNANSWERED")


static func _pose(game, st: Dictionary, c: Dictionary) -> void:
	var speaking: bool = str(game.narrative.get_active_line().get("speaker_id", "")) == "seraphina"
	var done := choice(st)
	var gesture := ""
	if done == SIGN:
		gesture = "lantern_raise"
	elif done == BLANK:
		gesture = "bow"
	elif c.asked and c.arm == "":
		gesture = "beckon"
	Meshes3D.animate_npc_rig(c.rig, c.clock, speaking, 0.0, gesture)
