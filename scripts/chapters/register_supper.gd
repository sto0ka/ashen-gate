extends RefCounted

## Night supper in the Register garden, once the Relay is running (ch7 relay_home).
##
## An arm off the press downstairs does whatever it is shown: feed a slip, ink the
## stamp, bring the stamp down. Shown all three, it marks people SERVED before
## anybody has eaten, and the cook goes by the slip. Leave the last stroke out and
## each of them stamps their own.
##
## supper: ""        nobody has tried the arm yet
##         "wrong"   it has marked an empty bowl SERVED at least once
##         "served"  the three have eaten; there is a bowl over
##         "eaten"   Caelen has had it, and his slip is still blank
##         "done"    he has stamped it
## supper_arm: the strokes on the drum, some of "f", "i", "s".
## supper_wrong: how many times the arm has served nobody.

const More := preload("res://scripts/chapters/more_to_say.gd")
const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const L = preload("res://scripts/level_builder.gd")
const Cast = preload("res://scripts/cast.gd")

const META := "register_supper"
const GROUP := "register_supper"
const FLOOR := 12.0
const TABLE := Vector3(-3.55, FLOOR, 49.4)
const TOP := FLOOR + .92
## Where each stroke is made, from the player's right to left.
const KEYS := ["f", "i", "s"]
const STATIONS := {"f": 48.25, "i": 49.3, "s": 50.35}
const LEVER_Z := 51.3
const POT := Vector3(-3.75, FLOOR, 51.95)
const BOWL_Z := 51.2
const STAND_X := -2.55
const REACH_Z := .52
const EARSHOT := 5.2
const QUEUE := [Vector3(-3.35, FLOOR, 53.2), Vector3(-2.95, FLOOR, 54.2), Vector3(-3.5, FLOOR, 55.1)]
const SEATS := [Vector3(-8.3, FLOOR, 53.3), Vector3(-7.1, FLOOR, 52.8), Vector3(-5.9, FLOOR, 53.2)]
const COOK_AT := Vector3(-4.75, FLOOR, 52.3)
const FACES := [["stoker", 1.8], ["straggler_b", 1.68], ["old_salt", 1.76]]

const STROKE := .85
const COOK := "NIGHT COOK"
const FIRST := "STOKER, OFF SHIFT"
const LAST := "THE END OF THE QUEUE"
const SERA := "SERAPHINA"
const COLOURS := {COOK: Color("e6c08f"), FIRST: Color("d2a58a"), LAST: Color("b9c4cf"), SERA: Color("ffdcac"), "ILSE": Color("e6d5ff")}
const ADD := {"f": "[ E ] SHOW THE ARM: FEED A SLIP", "i": "[ E ] SHOW THE ARM: INK THE STAMP", "s": "[ E ] SHOW THE ARM: STAMP IT SERVED"}
const DROP := {"f": "[ E ] TAKE OUT: FEED A SLIP", "i": "[ E ] TAKE OUT: INK THE STAMP", "s": "[ E ] TAKE OUT: STAMP IT SERVED"}
const SHORT := {"f": "SLIP", "i": "INK", "s": "STAMP"}


static func default_state() -> Dictionary:
	return {"supper": "", "supper_arm": "", "supper_wrong": 0}


static func open(game) -> bool:
	return bool(game.level_states.get("ch7_relay", {}).get("relay_home", false))


static func build(game, root: Node3D, st: Dictionary) -> void:
	st.merge(default_state())
	if not open(game):
		return
	var m: Dictionary = game.mats
	var paper: Material = game._material(Color("e6cf9f"))
	var rt := {"run": "", "t": 0.0, "last": "", "count": 0, "greeted": false, "stroke": "", "stroke_t": 0.0, "beat": -1, "quiet": 0.0}
	root.set_meta(META, rt)
	var set_piece := Node3D.new()
	set_piece.name = "night_supper"
	root.add_child(set_piece)
	rt.root = set_piece

	L.box(set_piece, "supper_table", Vector3(TABLE.x, FLOOR + .86, 49.75), Vector3(.86, .1, 4.1), m.timber)
	L.box(set_piece, "supper_apron", Vector3(TABLE.x, FLOOR + .68, 49.75), Vector3(.7, .26, 3.9), m.dark, false)
	for x: float in [-.34, .34]:
		for z: float in [47.85, 49.75, 51.65]:
			L.box(set_piece, "supper_leg", Vector3(TABLE.x + x, FLOOR + .4, z), Vector3(.1, .8, .1), m.timber, false)

	# The arm rides a rail along the back of the table.
	for z: float in [47.8, 51.0]:
		L.cylinder(set_piece, "rail_post", Vector3(TABLE.x - .5, FLOOR + .95, z), .05, 1.9, m.iron)
	L.box(set_piece, "arm_rail", Vector3(TABLE.x - .5, FLOOR + 1.88, 49.4), Vector3(.1, .1, 3.3), m.brass, false)
	var arm := Node3D.new()
	arm.name = "press_arm"
	set_piece.add_child(arm)
	arm.position = Vector3(TABLE.x - .5, FLOOR + 1.88, _rest())
	L.box(arm, "carriage", Vector3.ZERO, Vector3(.24, .26, .34), m.iron, false)
	var drum := L.cylinder(arm, "drum", Vector3(.02, .2, 0), .12, .3, m.brass, false, 14)
	drum.rotation.x = PI * .5
	rt.drum = drum
	var upper := L.cylinder(arm, "upper", Vector3(.26, .07, 0), .05, .56, m.brass, false, 10)
	upper.rotation.z = -PI * .42
	var hand := Node3D.new()
	hand.name = "arm_hand"
	arm.add_child(hand)
	hand.position = Vector3(.52, 0, 0)
	L.cylinder(hand, "elbow", Vector3(0, .12, 0), .085, .13, m.iron, false, 12).rotation.x = PI * .5
	L.cylinder(hand, "forearm", Vector3(0, -.13, 0), .038, .46, m.brass, false, 10)
	L.box(hand, "palm", Vector3(0, -.38, 0), Vector3(.13, .07, .15), m.brass, false)
	for i in 3:
		L.box(hand, "finger", Vector3(.05, -.46, (i - 1) * .055), Vector3(.03, .12, .03), m.brass, false).rotation.z = .25
	L.box(hand, "thumb", Vector3(-.06, -.45, 0), Vector3(.03, .1, .035), m.brass, false).rotation.z = -.3
	rt.arm = arm
	rt.hand = hand

	# Slips in a tray, a roller on a pad, a stamp in a spring frame.
	L.box(set_piece, "slip_tray", Vector3(TABLE.x, TOP + .03, STATIONS.f), Vector3(.5, .05, .42), m.iron, false)
	for i in 6:
		L.box(set_piece, "slip_stack", Vector3(TABLE.x, TOP + .06 + i * .012, STATIONS.f), Vector3(.36, .01, .28), paper, false).rotation.y = (i % 3 - 1) * .07
	rt.slip = L.box(set_piece, "slip", Vector3(TABLE.x, TOP + .14, STATIONS.f), Vector3(.36, .008, .28), paper, false)
	L.box(set_piece, "ink_pad", Vector3(TABLE.x, TOP + .03, STATIONS.i), Vector3(.46, .06, .4), m.iron, false)
	L.box(set_piece, "ink", Vector3(TABLE.x, TOP + .064, STATIONS.i), Vector3(.38, .01, .32), game._material(Color("5a1620")), false)
	var roller := L.cylinder(set_piece, "roller", Vector3(TABLE.x, TOP + .12, STATIONS.i), .05, .3, m.dark, false, 12)
	roller.rotation.x = PI * .5
	rt.roller = roller
	for z: float in [-.2, .2]:
		L.box(set_piece, "stamp_frame", Vector3(TABLE.x, TOP + .22, STATIONS.s + z), Vector3(.06, .44, .04), m.iron, false)
	L.box(set_piece, "stamp_yoke", Vector3(TABLE.x, TOP + .44, STATIONS.s), Vector3(.07, .05, .44), m.iron, false)
	var stamp := Node3D.new()
	stamp.name = "served_stamp"
	set_piece.add_child(stamp)
	stamp.position = Vector3(TABLE.x, TOP + .34, STATIONS.s)
	L.box(stamp, "stamp_head", Vector3.ZERO, Vector3(.26, .08, .24), m.brass, false)
	L.cylinder(stamp, "stamp_stem", Vector3(0, .16, 0), .025, .26, m.iron, false, 8)
	L.cylinder(stamp, "stamp_knob", Vector3(0, .3, 0), .055, .07, m.timber, false, 12)
	rt.stamp = stamp

	# A brass flag stands up over every stroke the arm has been shown.
	rt.flags = {}
	for key: String in KEYS:
		var hinge := Node3D.new()
		hinge.name = "flag_" + key
		set_piece.add_child(hinge)
		hinge.position = Vector3(TABLE.x + .4, TOP - .02, STATIONS[key] + .33)
		L.box(hinge, "flag_stem", Vector3(0, .11, 0), Vector3(.018, .22, .018), m.brass, false)
		L.box(hinge, "flag_plate", Vector3(0, .23, 0), Vector3(.02, .12, .26), game._material(Color("a97838")), false)
		_print(hinge, SHORT[key], Vector3(.013, .23, 0), 44, .0021, Color("1d0e08"))
		rt.flags[key] = hinge

	# The tally hangs from the rail, where the cook can see it too.
	L.box(set_piece, "tally_board", Vector3(TABLE.x - .46, FLOOR + 1.62, STATIONS.s), Vector3(.03, .34, .78), m.dark, false)
	rt.tally = _print(set_piece, "", Vector3(TABLE.x - .44, FLOOR + 1.62, STATIONS.s), 64, .0021, Color("ffdf9d"))

	# The lever that lets the drum turn.
	L.box(set_piece, "lever_post", Vector3(TABLE.x + .47, FLOOR + .8, LEVER_Z), Vector3(.1, .3, .16), m.iron, false)
	var lever := Node3D.new()
	lever.name = "drum_lever"
	set_piece.add_child(lever)
	lever.position = Vector3(TABLE.x + .49, FLOOR + .9, LEVER_Z)
	L.cylinder(lever, "lever_rod", Vector3(0, .17, 0), .02, .34, m.brass, false, 8)
	L.cylinder(lever, "lever_grip", Vector3(0, .36, 0), .04, .09, m.timber, false, 12)
	lever.rotation.x = -.6
	rt.lever = lever

	# Soup.
	L.cylinder(set_piece, "stove", POT + Vector3.UP * .34, .4, .68, m.iron, true, 14)
	L.cylinder(set_piece, "soup_pot", POT + Vector3.UP * .92, .38, .5, m.dark, false, 18)
	L.cylinder(set_piece, "soup", POT + Vector3.UP * 1.165, .34, .02, _broth(game), false, 18)
	var ladle := Node3D.new()
	ladle.name = "ladle"
	set_piece.add_child(ladle)
	ladle.position = POT + Vector3(-.1, 1.2, -.05)
	L.cylinder(ladle, "ladle_haft", Vector3(0, .3, 0), .016, .66, m.brass, false, 8)
	ladle.rotation.z = .35
	rt.ladle = ladle
	var ember: OmniLight3D = game._light(POT + Vector3(.7, .5, .1), Color("ff8a3c"), 1.1, 3.2)
	ember.name = "stove_glow"
	var lamp: OmniLight3D = game._light(Vector3(TABLE.x + 1.3, FLOOR + 2.7, 50.6), Color("ffcf94"), 2.1, 6.5)
	lamp.name = "supper_lamp"

	rt.bowls = []
	for i in 4:
		var bowl := Node3D.new()
		bowl.name = "bowl_%d" % i
		set_piece.add_child(bowl)
		L.cone(bowl, "bowl_body", Vector3(0, .05, 0), .075, .135, .1, m.brass, 16)
		var hollow := L.cylinder(bowl, "bowl_hollow", Vector3(0, .101, 0), .115, .004, m.dark, false, 16)
		var broth := L.cylinder(bowl, "bowl_broth", Vector3(0, .106, 0), .115, .006, _broth(game), false, 16)
		rt.bowls.append({"node": bowl, "hollow": hollow, "broth": broth})
		bowl.position = Vector3(TABLE.x + .12, TOP, BOWL_Z + .28) if i < 3 else Vector3(TABLE.x + .1, TOP, BOWL_Z)
	rt.blank = L.box(set_piece, "own_slip", Vector3(TABLE.x + .12, TOP + .008, BOWL_Z - .3), Vector3(.3, .008, .2), paper, false)
	rt.pile = []
	for i in 4:
		var used := L.box(set_piece, "stamped_slip", Vector3(TABLE.x - .22, TOP + .01 + i * .012, STATIONS.s + .46), Vector3(.3, .008, .2), paper, false)
		used.rotation.y = [-.12, .1, -.04, .17][i]
		var mark := _print(used, "SERVED", Vector3(0, .006, 0), 40, .0016, Color("6a1822"))
		mark.rotation = Vector3(-PI * .5, PI * .5, 0)
		rt.pile.append(used)

	rt.people = []
	for i in 3:
		var body := Node3D.new()
		body.name = "supper_%d" % i
		set_piece.add_child(body)
		body.position = QUEUE[i]
		Cast.paint(body, FACES[i][0], FACES[i][1])
		rt.people.append(body)
	rt.cook = Node3D.new()
	rt.cook.name = "supper_cook"
	set_piece.add_child(rt.cook)
	rt.cook.position = COOK_AT
	Cast.paint(rt.cook, "fishwife", 1.72)
	_settle(st, rt)


static func _broth(game) -> Material:
	return game._material(Color("b9752c"))


static func _print(parent: Node3D, text: String, at: Vector3, size: int, pixel: float, colour: Color) -> Label3D:
	var words := Label3D.new()
	words.text = text
	words.font_size = size
	words.pixel_size = pixel
	words.outline_size = 0
	words.modulate = colour
	words.position = at
	words.rotation.y = PI * .5
	words.double_sided = false
	parent.add_child(words)
	return words


static func _rest() -> float:
	return 48.8


## Everything as it stands when nothing is moving.
static func _settle(st: Dictionary, rt: Dictionary) -> void:
	var over: bool = st.supper in ["served", "eaten", "done"]
	rt.run = ""
	rt.t = 0.0
	rt.beat = -1
	rt.count = 4 if st.supper == "done" else (3 if over else 0)
	for i in 3:
		rt.people[i].position = SEATS[i] if over else QUEUE[i]
		# They have gone back on shift by the time his own slip is stamped and he returns.
		rt.people[i].visible = st.supper != "done" or rt.has("stayed")
		_bowl(rt, i, i == 0 and not over, false)
	_bowl(rt, 3, over, st.supper == "served")
	rt.blank.visible = st.supper in ["served", "eaten"]
	_pose(rt, _rest(), 0.0)
	rt.slip.visible = false
	rt.stamp.position.y = TOP + .34
	_sync(st, rt)


static func _bowl(rt: Dictionary, i: int, shown: bool, full: bool) -> void:
	rt.bowls[i].node.visible = shown
	rt.bowls[i].broth.visible = full


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	for key: String in KEYS:
		rt.flags[key].rotation.z = 0.0 if key in str(st.supper_arm) else -1.5
	rt.tally.text = "SERVED   %d" % rt.count
	for i in 4:
		rt.pile[i].visible = i < rt.count


static func _pose(rt: Dictionary, z: float, dip: float) -> void:
	rt.arm.position.z = z
	rt.hand.position.y = -dip * .3


static func _lines(game, lines: Array) -> void:
	var said := []
	for line: Array in lines:
		said.append({"speaker": line[0], "line": line[1], "duration": line[2], "color": COLOURS[line[0]]})
	game.narrative.play_sequence(said, GROUP)


## One stroke of the arm, k from 0 to 1: across the rail, down, and up again.
static func _stroke(rt: Dictionary, key: String, k: float) -> void:
	var dip := sin(clampf((k - .35) / .65, 0.0, 1.0) * PI)
	var across := smoothstep(0.0, .35, k)
	_pose(rt, lerpf(float(rt.get("from_z", _rest())), STATIONS[key], across), dip)
	match key:
		"f":
			rt.slip.visible = true
			rt.slip.position.z = lerpf(STATIONS.f, STATIONS.s, smoothstep(.5, 1.0, k))
			rt.slip.position.y = TOP + .14 + sin(smoothstep(.5, 1.0, k) * PI) * .08
		"i":
			rt.roller.position.x = TABLE.x + sin(clampf((k - .35) / .65, 0.0, 1.0) * TAU) * .13
		"s":
			rt.stamp.position.y = TOP + .34 - dip * .27


static func _stroke_sound(game, key: String) -> void:
	var at := Vector3(TABLE.x, TOP, STATIONS[key])
	match key:
		"f":
			game._sound_at("step", at, 1.9)
		"i":
			game._sound_at("lever", at, 1.7)
		"s":
			game._sound_at("iron_release", at, 1.5)


static func _order(st: Dictionary) -> Array:
	var order := []
	for i in str(st.supper_arm).length():
		order.append(str(st.supper_arm)[i])
	return order


static func step(game, st: Dictionary, delta: float) -> void:
	if not game.level_root.has_meta(META):
		return
	var rt: Dictionary = game.level_root.get_meta(META)
	rt.quiet = maxf(0.0, rt.quiet - delta)
	rt.lever.rotation.x = move_toward(rt.lever.rotation.x, .6 if rt.run != "" else -.6, delta * 4.0)
	if rt.stroke != "":
		rt.stroke_t += delta / STROKE
		_stroke(rt, rt.stroke, minf(rt.stroke_t, 1.0))
		if rt.stroke_t >= 1.0:
			rt.from_z = STATIONS[rt.stroke]
			rt.stroke = ""
			rt.slip.visible = false
	match rt.run:
		"false":
			_run_false(game, st, rt, delta)
		"dry":
			_run_dry(game, st, rt, delta)
		"true":
			_run_true(game, st, rt, delta)
	if rt.has("people"):
		for i in rt.people.size():
			var person: Node3D = rt.people[i]
			if is_instance_valid(person):
				Footfalls.walk(game, rt, "supper_%d" % i, person.global_position, delta if person.visible else 0.0)
	if rt.run == "" and st.supper == "" and not rt.greeted and game.hp > 0 \
			and game.player.position.y > 11 and game.player.position.distance_to(TABLE) < EARSHOT \
			and not game.narrative.is_busy() and game.narrative.chapter_timer <= 0.0 and not game.story_director.is_transitioning():
		rt.greeted = true
		_lines(game, [
			[COOK, "Soup's hot. Slips aren't done. One slip, one bowl, she says.", 3.8],
			[COOK, "That arm's off the press downstairs. It'll do what you show it. Show it something.", 4.4],
		])


static func _use_arm(game, rt: Dictionary, order: Array, at: float) -> bool:
	var i := int(at / STROKE)
	if at < 0.0 or i >= order.size():
		return false
	if rt.beat != i:
		rt.beat = i
		rt.from_z = STATIONS[order[i - 1]] if i > 0 else float(rt.arm.position.z)
		_stroke_sound(game, order[i])
	_stroke(rt, order[i], fmod(at, STROKE) / STROKE)
	return true


## It stamps three slips as fast as it can. Nobody has been given anything.
static func _run_false(game, st: Dictionary, rt: Dictionary, delta: float) -> void:
	rt.t += delta
	var order := _order(st)
	var lap := order.size() * STROKE
	var done := mini(3, int(rt.t / lap))
	if done > rt.count:
		rt.count = done
		rt.beat = -1
		rt.slip.visible = false
		_sync(st, rt)
	if rt.count < 3:
		_use_arm(game, rt, order, fmod(rt.t, lap))
		return
	if not rt.get("told", false):
		rt.told = true
		_pose(rt, _rest(), 0.0)
		_lines(game, _complaint(int(st.supper_wrong)))
	elif not game.narrative.is_group_live(GROUP):
		# Struck off, and the drum still holds what it was shown.
		rt.told = false
		game._sound_at("key_turn", Vector3(TABLE.x, TOP, STATIONS.s))
		game._message("SERVED: STRUCK BACK TO 0", 2.6)
		_settle(st, rt)


static func _complaint(times: int) -> Array:
	match times:
		1:
			return [
				[SERA, "Three served already?", 2.2],
				[COOK, "That's what it says. You've had yours, love.", 2.8],
				[FIRST, "It's empty. Look.", 2.0],
				[COOK, "It says, though.", 1.8],
				[SERA, "Stop the arm. Strike those three.", 2.8],
			]
		2:
			return [
				[COOK, "Says he's had seconds.", 2.2],
				[FIRST, "Can I not do the last bit myself? I've got hands.", 3.4],
				[SERA, "...Strike them.", 1.8],
			]
	return [
		[FIRST, "I could stamp it. After.", 2.4],
		[COOK, "After what?", 1.6],
		[FIRST, "After the soup.", 2.0],
	]


## Half taught: nothing is written that isn't so, and nothing gets done either.
static func _run_dry(game, st: Dictionary, rt: Dictionary, delta: float) -> void:
	rt.t += delta
	if _use_arm(game, rt, _order(st), rt.t):
		return
	if not rt.get("told", false):
		rt.told = true
		_lines(game, [[COOK, "Lovely. Clean ink all over nothing.", 2.8]] if "i" in str(st.supper_arm) else [[FIRST, "There's nothing on the stamp. It's dry.", 2.8]])
	elif not game.narrative.is_group_live(GROUP):
		rt.told = false
		_settle(st, rt)


const PLATE := 5.4
## Slip, ink, and then the arm waits. Soup, then the stamp, and the stamp is theirs.
static func _run_true(game, st: Dictionary, rt: Dictionary, delta: float) -> void:
	rt.t += delta
	var who := int(rt.t / PLATE)
	if who >= 3:
		rt.stayed = true
		_settle(st, rt)
		_lines(game, [[COOK, "There's one over. That's yours. Eat it before you sign anything.", 4.0]])
		return
	var k := fmod(rt.t, PLATE)
	var body: Node3D = rt.people[who]
	if rt.get("who", -1) != who:
		rt.who = who
		rt.beat = -1
		rt.poured = false
		rt.stamped = false
		_bowl(rt, who, true, false)
	for i in range(who + 1, 3):
		rt.people[i].position = rt.people[i].position.move_toward(QUEUE[i - who], delta * 1.3)
	body.position = body.position.move_toward(QUEUE[0], delta * 1.6) if k < 4.6 else body.position.move_toward(SEATS[who], delta * 2.6)
	for i in who:
		rt.people[i].position = rt.people[i].position.move_toward(SEATS[i], delta * 2.0)
	if _use_arm(game, rt, _order(st), k):
		return
	rt.slip.visible = k < 4.6
	_pose(rt, move_toward(rt.arm.position.z, _rest(), delta), 0.0)
	if k > 2.0 and not rt.poured:
		rt.poured = true
		_bowl(rt, who, true, true)
		game._sound_at("splash", POT + Vector3.UP, 1.9)
	rt.ladle.rotation.z = .35 - .8 * sin(clampf((k - 1.7) / .8, 0.0, 1.0) * PI)
	if k > 3.3:
		rt.bowls[who].broth.visible = false
	var press := clampf((k - 4.0) / .5, 0.0, 1.0)
	rt.stamp.position.y = TOP + .34 - sin(press * PI) * .27
	if k > 4.25 and not rt.stamped:
		rt.stamped = true
		rt.count = who + 1
		_stroke_sound(game, "s")
		_bowl(rt, who, false, false)
		_sync(st, rt)


static func _near(p: Vector3, z: float) -> bool:
	return absf(p.z - z) < REACH_Z and p.x > -3.2 and p.x < STAND_X + .95 and absf(p.y - FLOOR) < .8


static func interact(game, use := false) -> String:
	if not game.level_root.has_meta(META):
		return ""
	var st: Dictionary = game._state()
	var rt: Dictionary = game.level_root.get_meta(META)
	var p: Vector3 = game.player.position
	if rt.run != "" or rt.stroke != "" or rt.quiet > 0.0:
		return ""
	match str(st.supper):
		"served":
			if not _near(p, BOWL_Z):
				return ""
			if use:
				_eat(game, st, rt)
			return "[ E ] EAT YOUR SUPPER"
		"eaten":
			if not _near(p, BOWL_Z) and not _near(p, STATIONS.s):
				return ""
			if use:
				_sign(game, st, rt)
			return "[ E ] STAMP YOUR OWN SLIP"
		"done":
			if not _near(p, BOWL_Z):
				return ""
			if use:
				More.say(game, st, "cook", COOK, COLOURS[COOK], [
					"Stay as long as you like. The bowls don't mind, and I don't either.",
					"Somebody asked for seconds tonight. I nearly dropped the ladle.",
				])
			return "[ E ] TALK TO THE COOK"
	if _near(p, LEVER_Z) and str(st.supper_arm) != "" and absf(p.z - LEVER_Z) < absf(p.z - STATIONS.s):
		rt.last = "lever"
		if use:
			_pull(game, st, rt)
		return "[ E ] LET THE ARM RUN"
	var here := ""
	for key: String in KEYS:
		if _near(p, STATIONS[key]) and (here == "" or absf(p.z - STATIONS[key]) < absf(p.z - STATIONS[here])):
			here = key
	if here == "":
		rt.last = ""
		return ""
	# Hammering E shows it once. Step away, or to another stroke, to change your mind.
	if rt.last == here:
		return ""
	var held: bool = here in str(st.supper_arm)
	if use:
		rt.greeted = true
		rt.last = here
		if held:
			st.supper_arm = str(st.supper_arm).replace(here, "")
			rt.quiet = .3
			game._sound_at("key_turn", Vector3(TABLE.x, TOP, STATIONS[here]), 1.2)
		else:
			st.supper_arm = str(st.supper_arm) + here
			rt.stroke = here
			rt.stroke_t = 0.0
			rt.from_z = rt.arm.position.z
			_stroke_sound(game, here)
		_sync(st, rt)
	return DROP[here] if held else ADD[here]


static func _pull(game, st: Dictionary, rt: Dictionary) -> void:
	var shown := str(st.supper_arm)
	game.narrative.cancel_group(GROUP)
	game._sound_at("gear_grind", rt.arm.position, 1.4)
	rt.t = 0.0
	rt.beat = -1
	rt.who = -1
	rt.told = false
	if "s" in shown:
		rt.run = "false"
		st.supper = "wrong"
		st.supper_wrong = int(st.supper_wrong) + 1
	elif shown.length() < 2:
		rt.run = "dry"
	else:
		# Written down now, so leaving halfway through costs nobody their soup.
		rt.run = "true"
		var first: bool = st.supper == ""
		st.supper = "served"
		_lines(game, [
			[SERA, "It's stopped. It hasn't stamped it.", 2.6],
			[FIRST, "No. That's my bit.", 2.4],
			[COOK, "Bowl.", 1.2],
		] if first else [
			[COOK, "It's stopped short.", 2.0],
			[FIRST, "Good. Leave it. That's my bit.", 2.6],
			[COOK, "Bowl.", 1.2],
		])


static func _eat(game, st: Dictionary, rt: Dictionary) -> void:
	st.supper = "eaten"
	rt.quiet = .8
	_bowl(rt, 3, true, false)
	game.hp = maxi(int(game.hp), int(game.max_hp))
	game._sound_at("pickup", game.player.position, .8)
	game._message("BARLEY AND SOMETHING   •   HEALTH RESTORED", 3.4)
	game.narrative.cancel_group(GROUP)
	var lines := [[COOK, "Well?", 1.4], [LAST, "Don't answer that. She'll give you more.", 2.8]]
	if game.level_states.get("ch5_orchard", {}).get("heart_choice", "") == "caelen":
		lines.append(["ILSE", "You might have left me the crust.", 2.6])
	_lines(game, lines)


static func _sign(game, st: Dictionary, rt: Dictionary) -> void:
	st.supper = "done"
	rt.stayed = true
	game.narrative.cancel_group(GROUP)
	_settle(st, rt)
	rt.stroke = "s"
	rt.stroke_t = .35
	rt.from_z = STATIONS.s
	_stroke_sound(game, "s")
	_lines(game, [[SERA, "Four served.", 1.8], [SERA, "Four. I counted the bowls.", 2.8]])
	game._story_event("register_supper", "SERVED",
		"The stamp used to say DEPARTED. Somebody has cut the face off it and filed SERVED into what was left. The arm feeds the slips and inks the pad. The last stroke belongs to whoever has eaten. Mine was barley, mostly.",
		"SERVED   •   JOURNAL")
