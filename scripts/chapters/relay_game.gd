extends RefCounted

## A game at the Outfall. The line owns the children until all three are here.
## Only a completed second round gives the rooftops a shared vocabulary.
const L = preload("res://scripts/level_builder.gd")
const Cast = preload("res://scripts/cast.gd")
const Line = preload("res://scripts/chapters/relay_line.gd")
const Voices = preload("res://scripts/chapters/relay_voices.gd")
const Patrols = preload("res://scripts/chapters/hollow_patrols.gd")
const Sounds = preload("res://scripts/physics_sandbox.gd")
const Memory = preload("res://scripts/depth/remembrance.gd")

const META := &"relay_game"
const CIRCLE := Vector3(47.9, 0, -1.25)
const BINS := [Vector3(43, 0, -3), Vector3(43, 0, -9)]
const POLE := Vector3(45.3, 0, -6.8)
const POST := Vector3(50.4, 0, .8)
const CHALK := Color("ffe4af")
const ACTIVE := ["hide", "statue", "turn", "seek"]


static func default_state() -> Dictionary:
	return {"relay_game": "", "relay_seconds": 0.0, "relay_heard": false, "relay_moved": false,
		"relay_bin": 0, "relay_call": ""}


static func build(game, root: Node3D, st: Dictionary) -> void:
	st.merge(default_state())
	# A sealed hall with no game in its save predates the chalk circle.
	if st.line_done and st.relay_game == "":
		return
	var rt := {"root": root, "children": [], "circle": null, "bins": null, "carrier": null,
		"scene_lights": [], "last": Vector3.INF}
	root.set_meta(META, rt)
	if st.line_done:
		_prepare(game, st, rt)


static func _prepare(game, st: Dictionary, rt: Dictionary) -> void:
	if Memory.fact(game, "line").is_empty():
		return
	if Memory.left_below(game) == "runners":
		st.relay_game = "chalk"
		_circle(game, rt, true)
		return
	if not st.line_lifted.has("runners") or st.relay_game == "chalk":
		return
	var line := Line.runtime(game)
	var children := []
	for f: Dictionary in line.figures:
		if f.id == "runners" and Voices.arrived(f):
			children.append(f)
	if children.size() != 3:
		return
	rt.children = children
	_circle(game, rt, false)
	if st.relay_game in ACTIVE:
		_playground(game, rt)
	if st.relay_game in ["seek", "played"]:
		_hiding_places(game, st, rt)
	if st.relay_game == "played":
		_mail(game, rt)
		_depart(rt, float(st.relay_seconds))
	rt.sign.visible = st.relay_game == "ready"


static func _circle(game, rt: Dictionary, empty: bool) -> void:
	var circle := Node3D.new()
	circle.position = CIRCLE
	rt.root.add_child(circle)
	rt.circle = circle
	var chalk: StandardMaterial3D = game._material(CHALK, true)
	chalk.emission_energy_multiplier = .65
	var marks: Array[Transform3D] = []
	for i in 52:
		var a := i * TAU / 52.0
		var at := Vector3(0, .027, .96 + .024 * sin(a * 5)).rotated(Vector3.UP, a)
		marks.append(Transform3D(Basis(Vector3.UP, a).scaled_local(Vector3(.13, .006, .035 + .01 * sin(i))), at))
	L.instances(circle, "chalk_circle", BoxMesh.new(), chalk, marks)
	var rhyme := Label3D.new()
	rhyme.text = "One, two, tie my shoe\nThree, four, mind the door\nFive, six, turn the bricks\nSeven" if empty else "1   2   3   4\n5   6   7"
	rhyme.font_size = 42
	rhyme.pixel_size = .0031 if empty else .005
	rhyme.modulate = CHALK
	rhyme.position.y = .035
	rhyme.rotation = Vector3(-PI / 2, PI / 2, 0)
	circle.add_child(rhyme)
	if empty:
		return
	rt.sign = _label(circle, Vector3(0, .65, 0), "BESS   •   One game before we go!")
	rt.sign.visible = false


static func _label(parent: Node3D, at: Vector3, words: String) -> Label3D:
	var sign := Label3D.new()
	sign.position = at
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 36
	sign.pixel_size = .004
	sign.outline_size = 8
	sign.modulate = CHALK
	sign.text = words
	parent.add_child(sign)
	return sign


static func _playground(game, rt: Dictionary) -> void:
	# Only the players get cover. Both mail bins stand well off the exit route.
	var bins := Node3D.new()
	rt.root.add_child(bins)
	rt.bins = bins
	var m: Dictionary = game.mats
	for at: Vector3 in BINS:
		var bin := L.box(bins, "mail_bin", at + Vector3.UP * .93, Vector3(1.25, 1.86, 2.15), m.timber)
		for y in [-.81, .0, .81]:
			L.box(bin, "binding", Vector3.UP * y, Vector3(1.29, .08, 2.2), m.brass, false)
		for z in [-.92, .92]:
			L.box(bin, "stile", Vector3.BACK * z, Vector3(1.34, 1.87, .1), m.iron, false)
		L.box(bin, "slot", Vector3(.64, .45, 0), Vector3(.05, .17, .88), m.dark, false)
		L.box(bin, "letter", Vector3(.695, .4, 0), Vector3(.14, .04, .46), m.ash, false)
	L.cylinder(bins, "lamp_standard", POLE + Vector3.UP, .054, 2, m.brass)
	L.cylinder(bins, "foot", POLE + Vector3.UP * .1, .24, .2, m.iron)
	L.cylinder(bins, "wick", POLE + Vector3.UP * 2, .13, .33, game._material(CHALK, true))
	L.cone(bins, "hood", POLE + Vector3.UP * 2.24, .28, .05, .18, m.iron, 8)
	var wick := OmniLight3D.new()
	wick.position = POLE + Vector3.UP * 2
	wick.light_color = CHALK
	wick.light_energy = 3
	wick.omni_range = 5
	bins.add_child(wick)
	rt.scene_lights = Patrols._collect_scene_lights(game, rt.root)


static func _hiding_places(game, st: Dictionary, rt: Dictionary) -> void:
	# Borrow the painted figures. They mustn't give muster replies from empty air.
	var line := Line.runtime(game)
	for f: Dictionary in rt.children:
		line.figures.erase(f)
		f.lamp.visible = false
	rt.children[0].node.position = POLE + Vector3(-.36, 0, 0)
	rt.children[1].node.position = BINS[int(st.relay_bin)] + Vector3.LEFT * 1.25
	rt.children[2].node.position = CIRCLE + Vector3.FORWARD * .7


static func _mail(game, rt: Dictionary) -> void:
	var post := Node3D.new()
	rt.root.add_child(post)
	rt.carrier = post
	Cast.paint(post, "chandler", 1.78)
	var m: Dictionary = game.mats
	L.box(post, "mail_bag", Vector3(.36, .76, .02), Vector3(.38, .5, .37), m.timber, false)
	for i in 3:
		L.box(post, "mail", Vector3(.36, 1.04, i * .085 - .06), Vector3(.29, .16 + i * .05, .034), m.ash, false)
	L.cylinder(post, "lighting_pole", Vector3(-.42, 1.25, 0), .035, 2.5, m.brass)
	L.cylinder(post, "taper", Vector3(-.42, 2.5, 0), .085, .24, game._material(CHALK, true))
	_label(post, Vector3(0, 2.05, 0), "LAMPLIGHTER   •   CITY POST")
	for f: Dictionary in rt.children:
		Voices.set_lamp(f, "held")


static func _depart(rt: Dictionary, seconds: float) -> void:
	# A brief still at the gate, then all four head down the return walk together.
	var t := clampf((seconds - 3.0) / 5.0, 0, 1)
	rt.carrier.position = POST.lerp(Vector3(50.4, 0, 12), t)
	for f: Dictionary in rt.children:
		f.node.position = rt.carrier.position + Vector3(.85 + .85 * f.i, 0, -.3 - .3 * f.i)


static func _say(game, rt: Dictionary, who: int, words: String, seconds: float) -> void:
	var origin: Vector3 = rt.carrier.position if who == 3 else rt.children[who].node.position
	game.narrative.submit_line({"group_id": "relay_game", "speaker": ["TAM", "JORY", "BESS", "LAMPLIGHTER"][who],
		"line": words, "duration": seconds, "color": CHALK, "world_origin": origin + Vector3.UP,
		"cue": "cue_guard" if who == 3 else "cue_ilse"})


static func _stop(game, st: Dictionary, rt: Dictionary) -> void:
	game.narrative.cancel_group("relay_game")
	var line := Line.runtime(game)
	for f: Dictionary in rt.children:
		if not line.figures.has(f):
			line.figures.append(f)
			f.node.position = f.target
			Voices.set_lamp(f, f.lamp_mode)
	rt.bins.queue_free()
	st.relay_game = "stopped"


static func step(game, st: Dictionary, delta: float) -> void:
	if not st.line_done or not game.level_root.has_meta(META) or Line._ui_paused(game):
		return
	var rt: Dictionary = game.level_root.get_meta(META)
	# Record that this was a live rescue even if the checkpoint lands while
	# the runners are still making their way across the hall.
	if st.relay_game == "":
		st.relay_game = "ready"
	if rt.circle == null:
		_prepare(game, st, rt)
	if rt.children.is_empty():
		return
	if st.relay_game in ["seek", "played"] and st.line_lost in ["sorters", "clerks"]:
		Line.runtime(game).gap.visible = true
	if st.relay_game == "played":
		if float(st.relay_seconds) < 8:
			st.relay_seconds = minf(8, float(st.relay_seconds) + delta)
			_depart(rt, st.relay_seconds)
		return
	if st.relay_game not in ACTIVE:
		return
	var p: Vector3 = game.player.global_position
	if p.z > 2 or p.distance_to(CIRCLE) > 15 or game.hp <= 0:
		_stop(game, st, rt)
		return
	var dt := clampf(delta, 0, .1)
	var t := float(st.relay_seconds) + dt
	st.relay_seconds = t
	match st.relay_game:
		"hide":
			if not Sounds.get_nearest_noise(game.noise_events, rt.children[1].node.position).is_empty():
				st.relay_heard = true
			if t >= 7:
				st.relay_game = "statue"
				st.relay_seconds = 0.0
				rt.last = p
				game.narrative.cancel_group("relay_game")
				_say(game, rt, 2, "Statue!", 2)
		"statue":
			if t <= .4 or rt.last == Vector3.INF:
				rt.last = p
			elif p.distance_to(rt.last) > .14:
				st.relay_moved = true
			if t >= 2:
				_judge(game, st, rt, p)
		"turn":
			if t >= 4.5:
				st.relay_game = "seek"
				st.relay_seconds = 0.0
				st.relay_bin = 1 if p.distance_to(BINS[0]) < p.distance_to(BINS[1]) else 0
				_hiding_places(game, st, rt)
				_say(game, rt, 2, "Found you, Tam! Both sides of you!", 2.3)
				_say(game, rt, 0, "That post was wider yesterday.", 2.2)
		"seek":
			if t < 4.5:
				return
			var d := p.distance_to(rt.children[1].node.position)
			var call := "Warm!" if d < 5 else "Cold!"
			if call != st.relay_call:
				st.relay_call = call
				game.narrative.cancel_group("relay_game")
				_say(game, rt, 0, call, 1.2)


static func _judge(game, st: Dictionary, rt: Dictionary, p: Vector3) -> void:
	var sight := Patrols._light_unoccluded(game.get_world_3d().direct_space_state,
		rt.children[2].node.position + Vector3.UP * .9, p + Vector3.UP)
	var lit := float(Patrols._sample_light(game, rt, p).intensity) >= Patrols.LIGHT_AVOID_THRESHOLD
	if st.relay_heard:
		_say(game, rt, 1, "There! I heard him.", 1.9)
		_say(game, rt, 2, "Jory! Shut your ears as well!", 2.5)
	elif st.relay_moved:
		_say(game, rt, 2, "That statue's got somewhere to be.", 2.2)
		_say(game, rt, 0, "Must be the first one.", 2.1)
	elif sight and (lit or p.distance_to(rt.children[2].node.position) < 3):
		_say(game, rt, 2, "Found you! You hide like a wardrobe.", 2.4)
		_say(game, rt, 1, "He's got the handles.", 2)
	else:
		_say(game, rt, 2, "He's gone. We've lost a whole man.", 2.3)
		_say(game, rt, 1, "Check your pockets.", 2)
	st.relay_game = "turn"
	st.relay_seconds = 0.0


static func interact(game, use := false) -> String:
	if not game.level_root.has_meta(META):
		return ""
	var rt: Dictionary = game.level_root.get_meta(META)
	if rt.children.is_empty():
		return ""
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.global_position
	match st.relay_game:
		"ready":
			if p.distance_to(CIRCLE) > 1.55:
				return ""
			if use:
				st.relay_game = "hide"
				rt.sign.visible = false
				_playground(game, rt)
				_say(game, rt, 2, "One game before we go. You hide first!", 3)
				_say(game, rt, 2, "One, two, three, four, five, six... six and a half... seven!", 3.9)
			return "[ E ] PLAY HIDE-AND-SEEK WITH BESS"
		"hide":
			return "HIDE   •   %d   •   LEAVE THE MUSTER TO STOP" % ceili(7 - float(st.relay_seconds))
		"statue":
			return "STATUE!   •   HOLD STILL"
		"turn":
			return "YOUR TURN   •   FIND JORY BY THE MAIL BINS"
		"seek":
			var jory: Vector3 = rt.children[1].node.position + Vector3.UP
			if p.distance_to(jory) < 2.45 and Patrols._light_unoccluded(game.get_world_3d().direct_space_state, game.camera.global_position, jory):
				if use:
					st.relay_game = "played"
					st.relay_seconds = 0.0
					rt.bins.queue_free()
					_mail(game, rt)
					_depart(rt, 0)
					_say(game, rt, 1, "You listened. That's cheating.", 2.3)
					_say(game, rt, 3, "City post! Three runners and a bag of letters. Dispatch first.", 4)
					_say(game, rt, 2, "I get to light the tall ones!", 2.3)
				return "[ E ] FOUND YOU, JORY!"
			return "FIND JORY   •   MAIL BINS   •   " + str(st.relay_call).to_upper()
	return ""
