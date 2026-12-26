extends RefCounted
## Chapter XVIII: what Seraphina asks, and how Caelen answers without a word.
##
## A post-glass stands on the cliff west of the stone. When the blade is settled
## it fogs from her side: when he cut the notch, whose name did he have in mind?
## She can see his hands. He can lay down the file, show her what became of the
## sword, or put his tools away. She sends back a ruled page with her own name
## already on the first line. If she never told him about the list (no Kiln
## confession) what comes through is an official form with a stamp on it.
##
## Durable state (ch18_isle): answer_choice = "" | "file" | "join" | "away".
## Optional, wordless for either Orchard ending, and never asks for forgiveness.
## Seraphina speaks only of what she could know: the Register's own papers, his
## line at her desk (ch6 column_choice) and her account (ch15 account_choice).

const L = preload("res://scripts/level_builder.gd")
const Story = preload("res://scripts/chapters/isle_story.gd")

const META := "isle_answer"
const GLASS := Vector3(-7.5, 0, -66)
const GROUP := "isle_answer"
const CHOICES := ["file", "join", "away"]
const HOLD_TIME := 1.2
const MIDDLE := .42
const TOP := 1.0
const SERA_COL := Color("ffcd96")


static func default_state() -> Dictionary:
	return {"answer_choice": ""}


static func choice(st: Dictionary) -> String:
	var value: Variant = st.get("answer_choice", "")
	return value if value is String and value in CHOICES else ""


static func confessed(game) -> bool:
	return "kiln_confession" in game.story_flags


static func runtime(game) -> Dictionary:
	if is_instance_valid(game.level_root) and game.level_root.has_meta(META):
		return game.level_root.get_meta(META)
	return {}


# ------------------------------------------------------------------- build --

static func build(game, root: Node3D, st: Dictionary) -> void:
	st.answer_choice = choice(st)
	var m: Dictionary = game.mats
	var steel: StandardMaterial3D = game._material(Color("c9d2d8"), true)
	steel.emission_energy_multiplier = .35
	var weld: StandardMaterial3D = game._material(Color("ff9a4a"), true)
	weld.emission_energy_multiplier = .8
	var leather := _mat(Color("5a3626"))
	var paper := _mat(Color("d8c49a"))
	var spot := Node3D.new()
	spot.name = "post_glass"
	root.add_child(spot)
	spot.position = GLASS
	var rt := {"spot": spot, "asked": false, "arm": "", "hold": 0.0, "slide": 1.0 if choice(st) != "" else 0.0, "clock": 0.0}
	root.set_meta(META, rt)
	L.box(spot, "ledge", Vector3(0, TOP * .5 - .05, 0), Vector3(2.7, TOP - .1, .62), m.stone)
	L.box(spot, "ledge_top", Vector3(0, TOP - .04, 0), Vector3(2.9, .08, .78), m.dark, false)
	# An oval glass in a brass hoop, tall enough to show a man's hands.
	rt.fog = game._material(Color("4f7f8c"), true)
	var pane := L.cylinder(spot, "glass_pane", Vector3(0, TOP + .62, -.24), .4, .03, rt.fog, false, 24)
	pane.rotation.x = PI * .5
	pane.scale = Vector3(1, 1, 1.4)
	var hoop: Node3D = Story.S._ring(spot, Vector3(0, TOP + .62, -.24), .42, m.brass, .035)
	hoop.rotation.x = PI * .5
	hoop.scale = Vector3(1, 1, 1.4)
	for side in [-1, 1]:
		L.box(spot, "glass_stand", Vector3(side * .3, TOP + .1, -.24), Vector3(.05, .24, .05), m.brass, false).rotation.z = side * .5
	rt.light = OmniLight3D.new()
	rt.light.position = Vector3(0, TOP + .8, .25)
	rt.light.light_color = Color("ffd9a8")
	rt.light.omni_range = 5.0
	spot.add_child(rt.light)
	# His tools, unrolled on the right. The file has its own slot.
	rt.roll = Node3D.new()
	rt.roll.position = Vector3(.92, TOP, .05)
	spot.add_child(rt.roll)
	rt.flap = L.box(rt.roll, "tool_roll", Vector3(0, .012, 0), Vector3(.66, .024, .4), leather, false)
	rt.tools = []
	for i in 4:
		var tool := L.box(rt.roll, "tool", Vector3(-.24 + i * .13, .04, 0), Vector3(.03, .025, .26 + .03 * (i % 2)), steel, false)
		rt.tools.append(tool)
	rt.tied = L.cylinder(rt.roll, "tool_roll_tied", Vector3(0, .09, 0), .085, .42, leather, false, 10)
	rt.tied.rotation.x = PI * .5
	L.box(rt.tied, "tie", Vector3.ZERO, Vector3(.18, .035, .18), m.brass, false)
	rt.file = Node3D.new()
	rt.file.name = "the_file"
	spot.add_child(rt.file)
	L.box(rt.file, "file_blade", Vector3(0, 0, -.1), Vector3(.045, .02, .34), steel, false)
	L.cylinder(rt.file, "file_grip", Vector3(0, 0, .16), .03, .18, m.timber, false, 8).rotation.x = PI * .5
	# The mended blade, raised to the glass. If it was shared there's no sword to show.
	rt.sword = Node3D.new()
	rt.sword.name = "shown_blade"
	spot.add_child(rt.sword)
	L.box(rt.sword, "shown_steel", Vector3(.1, 0, 0), Vector3(1.25, .1, .02), steel, false)
	L.box(rt.sword, "shown_join", Vector3(.08, 0, 0), Vector3(.05, .12, .03), weld, false)
	L.box(rt.sword, "shown_guard", Vector3(-.54, 0, 0), Vector3(.05, .26, .06), m.brass, false)
	L.box(rt.sword, "shown_grip", Vector3(-.72, 0, 0), Vector3(.32, .06, .06), leather, false)
	# What comes back through, from under the glass.
	rt.page = Node3D.new()
	rt.page.name = "her_page"
	spot.add_child(rt.page)
	L.box(rt.page, "page_sheet", Vector3.ZERO, Vector3(.62, .012, .42), paper, false)
	var ink := _mat(Color("1a1016"))
	for i in 2:
		L.box(rt.page, "page_line", Vector3(0, .008, -.02 + i * .13), Vector3(.5, .004, .008), ink, false)
	var words := Label3D.new()
	words.font_size = 40
	words.pixel_size = .0013
	words.modulate = Color("1a1016")
	words.outline_size = 0
	words.rotation.x = -PI * .5
	words.position = Vector3(0, .012, -.07)
	rt.page.add_child(words)
	rt.words = words
	rt.stamp = Node3D.new()
	rt.page.add_child(rt.stamp)
	Story.S._ring(rt.stamp, Vector3(.17, .012, .1), .07, _mat(Color("a02a2a")), .01)
	L.box(rt.stamp, "stamp_bar", Vector3(.17, .012, .1), Vector3(.12, .004, .025), _mat(Color("a02a2a")), false)
	rt.tag = Story.S.sign_at(spot, Vector3(0, TOP + 1.42, -.2), "", 0, .004)
	_pose(game, st, rt)


static func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .9
	return mat


# --------------------------------------------------------------- the ledge --

## Which part of the ledge he is standing at, from the south side.
static func _side(game) -> String:
	var p: Vector3 = game.player.position - GLASS
	if absf(p.x) > 1.6 or p.z < .3 or p.z > 2.1 or absf(p.y) > 1:
		return ""
	if absf(p.x) < MIDDLE:
		return "join"
	return "file" if p.x < 0 else "away"


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var side := _side(game)
	if side == "":
		return ""
	var st: Dictionary = game._state()
	if not st.get("isle_done", false):
		return "A POST-GLASS  •  CLEAR, FOR NOW"
	if choice(st) != "":
		if use and not game.narrative.is_group_live(GROUP):
			_sera(game, "Your line's still open. So is mine, if you look." if confessed(game) else "Received. That's what the stamp says.", 3.8)
		return "[ E ] LOOK AT THE PAGE"
	if not rt.asked:
		if use:
			_ask(game, rt)
		return "[ E ] READ THE GLASS"
	if use and rt.arm == "":
		rt.arm = side
		rt.hold = 0.0
	if rt.arm != "":
		return "SHE'S WATCHING YOUR HANDS  •  LET GO TO STOP"
	match side:
		"file":
			return "[ HOLD E ] LAY DOWN THE FILE"
		"away":
			return "[ HOLD E ] PUT YOUR TOOLS AWAY"
	return "[ HOLD E ] TURN THE BLADE TO SHOW THE JOIN" if st.get("isle_choice", "") == "mend" else "[ HOLD E ] SHOW HER YOUR EMPTY HANDS"


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	rt.clock += delta
	if st.get("isle_done", false) and choice(st) == "":
		if rt.asked and (game.hp <= 0 or game.player.position.distance_to(GLASS) > 6.0):
			# Walking off isn't an answer. The glass keeps the question.
			game.narrative.cancel_group(GROUP)
			rt.asked = false
			rt.arm = ""
		if rt.arm != "":
			if game.unpick_held and game.hp > 0 and _side(game) == rt.arm:
				rt.hold = minf(1.0, float(rt.hold) + delta / HOLD_TIME)
				if rt.hold >= 1.0:
					_commit(game, st, rt)
			else:
				rt.arm = ""
				rt.hold = 0.0
	elif choice(st) != "":
		rt.slide = minf(1.0, float(rt.slide) + delta * .5)
	_pose(game, st, rt)


static func _ask(game, rt: Dictionary) -> void:
	game.narrative.cancel_group(GROUP)
	rt.asked = true
	game._sound_at("vo_chime_echo", GLASS + Vector3.UP * 1.6, .8)
	var notch: bool = "lockyard_mercy_notch" in game.story_flags
	if not confessed(game):
		_sera(game, "This is the Register. There's a query on the Great Lock.", 3.4)
	elif notch:
		_sera(game, "There's a notch in the Great Lock. I found the filings in the waste book, a thumb's weight.", 4.6)
	else:
		_sera(game, "I've had your drawings of the Great Lock out all night.", 3.4)
	_sera(game, "When you cut it, whose name did you have in mind?" if notch else "When you made it, whose name did you have in mind?", 3.8)
	_sera(game, "Show me, if you'd rather. I can see your hands.", 3.2)


static func _commit(game, st: Dictionary, rt: Dictionary) -> void:
	var picked: String = rt.arm
	rt.arm = ""
	rt.hold = 0.0
	if choice(st) != "" or not picked in CHOICES:
		return
	st.answer_choice = picked
	rt.slide = 0.0
	game.narrative.cancel_group(GROUP)
	game._sound_at("key_turn", GLASS + Vector3.UP, .8)
	var told := confessed(game)
	var body := ""
	match picked:
		"file":
			body = "I laid the file on the ledge where she could see it. The groove for my thumb was toward her."
			_sera(game, "That's the file. So you still carry it.", 3.0)
			if told:
				_sera(game, "I've still got the pen.", 2.2)
		"join":
			if st.get("isle_choice", "") == "mend":
				body = "I held the blade up to the glass and turned it until the join caught the light."
				_sera(game, "There's the join. You didn't polish it out.", 3.2)
				if told:
					_sera(game, "I left my crossing-out in, too. First page.", 3.2)
			else:
				body = "I had nothing to hold up. I turned my hands over so she could see both sides."
				_sera(game, "Nothing in them. I thought you'd be holding something.", 3.4)
		"away":
			body = "I rolled the tools up and tied them. I didn't have a name to give her."
			_sera(game, "All right. You needn't know.", 2.4)
			if told:
				_sera(game, "I did know. I had one name in mind, and I wrote four others to hide it.", 4.6)
	match str(Story._level(game, "ch15_watch").get("account_choice", "")):
		"file":
			_sera(game, "Rusk has us both on one sheet now. I've read it twice.", 3.4)
		"withhold":
			_sera(game, "Rusk never got my account from you. I'd have let you hand it over.", 3.8)
	if told:
		match str(Story._level(game, "ch6_register").get("column_choice", "")):
			"sign":
				_sera(game, "I've got your line from before. This page has mine on it first.", 3.8)
			"blank":
				_sera(game, "You left the last one blank. This one's got my name on it. Yours can wait.", 4.2)
			_:
				_sera(game, "I've ruled you a page. My name's first this time. There's room under it.", 4.2)
		body += " A page came out from under the glass, still warm. Two lines, and her name on the first. She'd never put her own name on one of those before."
	else:
		_sera(game, "There's a form for this. I've stamped it. I don't know how else to send it.", 4.2)
		body += " A form came out from under the glass, stamped RECEIVED. She'd pressed the stamp so hard it went through."
	game._story_event("isle_answer", "WHOSE NAME", body)
	game._on_checkpoint_reached("isle_answer", "The Post-Glass")


static func _sera(game, line: String, seconds: float) -> void:
	game.narrative.play_sequence([{"speaker": "SERAPHINA — BY GLASS", "line": line, "duration": seconds, "color": SERA_COL}], GROUP)


# -------------------------------------------------------------------- pose --

static func _pose(game, st: Dictionary, rt: Dictionary) -> void:
	var open: bool = st.get("isle_done", false)
	var done := choice(st)
	var t: float = smoothstep(0.0, 1.0, rt.hold)
	var file := 1.0 if done == "file" else (t if rt.arm == "file" else 0.0)
	var join := 1.0 if done == "join" else (t if rt.arm == "join" else 0.0)
	var away: bool = done == "away" or (rt.arm == "away" and t > .55)
	# Lit and slowly breathing while there's a question waiting on it.
	var waiting := open and done == ""
	rt.fog.emission_energy_multiplier = (.55 + .2 * sin(rt.clock * 2.0)) if waiting else (.18 if open else .05)
	rt.light.light_energy = 2.0 if waiting else (.8 if open else 0.0)
	rt.tag.text = "" if not open else ("WHOSE NAME DID YOU HAVE IN MIND?" if waiting else "")
	rt.roll.visible = open
	rt.flap.visible = not away
	rt.tied.visible = away
	for tool: Node3D in rt.tools:
		tool.visible = not away
	rt.file.visible = open and not away
	rt.file.position = Vector3(1.2, TOP + .04, .05).lerp(Vector3(-.75, TOP + .04, .05), file) + Vector3.UP * sin(file * PI) * .3
	rt.file.rotation.y = file * -.4
	rt.sword.visible = open and st.get("isle_choice", "") == "mend" and join > 0.0
	rt.sword.position = Vector3(-.1, TOP + .1 + .45 * (join if done == "" else .0), .12)
	rt.sword.rotation = Vector3((1.0 - join) * 1.3 if done == "" else -PI * .5 + .02, 0, 0)
	var slide: float = smoothstep(0.0, 1.0, rt.slide)
	rt.page.visible = done != ""
	rt.page.position = Vector3(.32 if done == "file" else 0.0, TOP + .012, lerpf(-.42, .1, slide))
	if done == "join":
		rt.page.position += Vector3(.0, .0, .06)
		rt.sword.position.z = -.12
	var told := confessed(game)
	rt.words.text = "SERAPHINA VANT" if told else "REGISTER OF THE LOWER WARD"
	rt.stamp.visible = not told
