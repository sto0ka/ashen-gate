extends RefCounted

## Chapter XVIII: the landing hoist, and who holds when Caelen lets go.
##
## A cradle hangs outside the south sea wall, twelve metres above the water. Its
## brake drops a bar across the gap in the wall, the way the first gate did in
## the Court. Once the blade is settled the brake slips with five people aboard.
##
##   MEND:  Caelen puts the one blade through the west wheel and holds it himself
##          (hold E). People cross on the bell. He can't leave the wheel to cross.
##   SHARE: Tamsin and Corm pin a wheel each. Four cross by themselves. The
##          last needs an arm, so Caelen walks under the bar and back while other
##          people hold it. The Witness takes Corm's wheel when he leaves it.
##
## The chain always takes the strain just before the bell. In the Court the third
## bell came without its chain. Here it never does.
##
## Durable state (ch18_isle): brake_crossed 0..5, brake_nod, brake_done. A person
## counts as across only once they are past the bar, so any reload is safe. The
## bar never comes down on anyone: it stays up while someone is under it or while
## Caelen is on the cradle. Skipping it all is fine. The ferry is always open.

const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const Cast := preload("res://scripts/cast.gd")
const L = preload("res://scripts/level_builder.gd")
const Story = preload("res://scripts/chapters/isle_story.gd")

const META := "isle_brake"
const GATE := Vector3(-7.5, 0, 61.7)
const HALF := 1.95                       # clear half-width of the gap
const WEST := Vector3(-10.35, 0, 60.95)  # wheel hubs, landing side
const EAST := Vector3(-4.65, 0, 60.95)
const HOLD := Vector3(-10.35, 0, 59.9)
const NOD := Vector3(-7.5, 0, 59.4)
const REACH := 1.5
const PEOPLE := 5
const LAST := PEOPLE - 1
const CRATE := 3
const SHUT := 0.0
const SAG := 0.95
const OPEN := 2.5
const BAR_H := 2.3
const DECK_SAG := -0.8
const PERIOD := 2.3
const TOLL := 0.9                        # chain first, bell after, always
const LEAF := Vector3(-7.5, 0, 64.6)     # where the last one waits
const LAST_REACH := 1.7
const WALK := 1.9

const CREW_COL := Color("d9c7a4")
const LAMP_COL := Color("ffb05a")


static func default_state() -> Dictionary:
	return {"brake_crossed": 0, "brake_nod": false, "brake_done": false}


static func _normalize(st: Dictionary) -> void:
	var d := default_state()
	for key: String in d:
		if not st.has(key):
			st[key] = d[key]
	st.brake_done = st.brake_done is bool and st.brake_done
	st.brake_nod = st.brake_nod is bool and st.brake_nod
	if not (st.brake_crossed is int or st.brake_crossed is float):
		st.brake_crossed = 0
	st.brake_crossed = PEOPLE if st.brake_done else clampi(int(st.brake_crossed), 0, PEOPLE - 1)


static func active(st: Dictionary) -> bool:
	return bool(st.get("isle_done", false)) and not bool(st.get("brake_done", false))


static func shared(st: Dictionary) -> bool:
	return str(st.get("isle_choice", "")) == "share"


static func runtime(game) -> Dictionary:
	if is_instance_valid(game.level_root) and game.level_root.has_meta(META):
		return game.level_root.get_meta(META)
	return {}


# ------------------------------------------------------------------- build --

static func build(game, root: Node3D, st: Dictionary) -> void:
	_normalize(st)
	var m: Dictionary = game.mats.duplicate()
	m.skin = game._material(Color("b2967e"))
	m.steel = game._material(Color("c9d2d8"), true)
	m.steel.emission_energy_multiplier = .35
	m.lamp = game._material(LAMP_COL, true)
	var rt := {"m": m, "clock": 0.0, "beat": 0.0, "tolled": false, "bar": SHUT, "holding": false,
		"heard": {}, "walkers": [], "jolt": 0.0, "swing": 0.0, "arm": false, "under": false}
	root.set_meta(META, rt)
	_wall(root, m)
	_frame(root, m, rt)
	_cradle(root, m, rt)
	_crowd(root, m, rt, st)
	_helpers(root, m, rt)
	rt.bar = _want(game, rt, st)
	_pose(game, rt, st, 0.0)


## The landing's south sea wall, with the gap the hoist loads through.
static func _wall(root: Node3D, m: Dictionary) -> void:
	var west := GATE.x - HALF - .25
	var east := GATE.x + HALF + .25
	L.box(root, "south_wall", Vector3((west - 14) * .5, 1.6, 61.7), Vector3(west + 14, 3.2, .6), m.basalt)
	L.box(root, "south_wall", Vector3((east + 14) * .5, 1.6, 61.7), Vector3(14 - east, 3.2, .6), m.basalt)


static func _frame(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	for side in [-1, 1]:
		var x: float = GATE.x + side * (HALF + .25)
		L.box(root, "hoist_post", Vector3(x, 2.6, 61.7), Vector3(.5, 5.2, .7), m.timber)
		L.box(root, "hoist_shoe", Vector3(x, .3, 61.7), Vector3(.62, .6, .82), m.iron, false)
		L.box(root, "hoist_knee", Vector3(x - side * .5, 4.7, 61.7), Vector3(1.2, .22, .3), m.timber, false).rotation.z = side * .7
	L.box(root, "hoist_housing", GATE + Vector3.UP * 5.5, Vector3(5.4, .9, .9), m.dark, false)
	L.box(root, "hoist_cap", GATE + Vector3.UP * 6.05, Vector3(6.2, .2, 1.4), m.timber, false)
	Story.S.sign_at(root, GATE + Vector3(0, 5.5, -.48), "LANDING HOIST", PI, .006)
	# The bar: a see-through grille with one plain collider.
	var bar := L.box(root, "hoist_bar", GATE + Vector3.UP * BAR_H * .5, Vector3(HALF * 2, BAR_H, .2), m.iron)
	bar.get_child(0).visible = false
	for y in [-BAR_H * .5 + .12, 0.0, BAR_H * .5 - .1]:
		L.box(bar, "bar_rail", Vector3(0, y, 0), Vector3(HALF * 2, .2, .2), m.timber, false)
	for i in 7:
		L.box(bar, "bar_tine", Vector3(lerpf(-1.75, 1.75, i / 6.0), 0, 0), Vector3(.09, BAR_H, .09), m.iron, false)
	rt.bar_node = bar
	rt.chains = []
	for side in [-1, 1]:
		var chain := Node3D.new()
		chain.name = "hoist_chain"
		root.add_child(chain)
		chain.position = GATE + Vector3(side * 1.5, 5.1, 0)
		L.hanging_chain(chain, Vector3.ZERO, Vector3.DOWN * 2.8, .09, m.iron)
		rt.chains.append(chain)
	# A wheel on each post, on one shaft. Whoever stops a wheel stops the bar.
	rt.wheels = []
	for hub: Vector3 in [WEST, EAST]:
		L.box(root, "wheel_block", hub + Vector3(0, .45, 0), Vector3(.5, .9, .44), m.basalt)
		var wheel := Node3D.new()
		wheel.name = "ratchet_wheel"
		root.add_child(wheel)
		wheel.position = hub + Vector3(0, 1.25, -.1)
		Story.S._ring(wheel, Vector3.ZERO, .46, m.iron, .06).rotation.x = PI * .5
		for i in 12:
			var a := TAU * i / 12
			L.box(wheel, "tooth", Vector3(cos(a), sin(a), 0) * .54, Vector3(.13, .1, .12), m.brass, false).rotation.z = a + .5
		for i in 3:
			L.box(wheel, "spoke", Vector3.ZERO, Vector3(.9, .07, .07), m.iron, false).rotation.z = TAU * i / 6
		rt.wheels.append(wheel)
	# What stops them: the one blade, two knives, and at the end two oak pins.
	rt.blade = Node3D.new()
	root.add_child(rt.blade)
	rt.blade.position = WEST + Vector3(0, 1.25, -.2)
	rt.blade.rotation.z = .5
	L.box(rt.blade, "held_blade", Vector3(.2, 0, 0), Vector3(1.5, .09, .03), m.steel, false)
	L.box(rt.blade, "held_guard", Vector3(-.58, 0, 0), Vector3(.06, .3, .07), m.brass, false)
	L.box(rt.blade, "held_grip", Vector3(-.78, 0, 0), Vector3(.36, .07, .07), m.dark, false)
	rt.knives = []
	rt.pins = []
	for i in 2:
		var hub: Vector3 = [WEST, EAST][i]
		var knife := L.box(root, "house_knife", hub + Vector3(0, 1.62, -.24), Vector3(.7, .08, .03), m.steel, false)
		knife.rotation.z = .5 if i == 0 else -.5
		rt.knives.append(knife)
		rt.pins.append(L.box(root, "oak_pin", hub + Vector3(0, 1.62, -.22), Vector3(.9, .12, .12), m.timber, false))
	rt.bell = Node3D.new()
	rt.bell.name = "hoist_bell"
	root.add_child(rt.bell)
	rt.bell.position = GATE + Vector3(0, 5.05, -.75)
	L.box(rt.bell, "yoke", Vector3.ZERO, Vector3(.5, .08, .08), m.iron, false)
	L.cone(rt.bell, "bell_body", Vector3(0, -.32, 0), .3, .13, .5, m.brass, 10)
	L.cylinder(rt.bell, "clapper", Vector3(0, -.6, 0), .06, .16, m.iron, false, 6)


static func _cradle(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var c := Node3D.new()
	c.name = "hoist_cradle"
	root.add_child(c)
	c.position = Vector3(GATE.x, 0, 0)
	rt.cradle = c
	rt.solids = [L.box(c, "cradle_deck", Vector3(0, -.15, 64.1), Vector3(4.2, .3, 4.2), m.timber)]
	for i in 6:
		L.box(c, "deck_seam", Vector3(0, .005, 62.35 + i * .7), Vector3(4.1, .012, .05), m.dark, false)
	for spec: Array in [[Vector3(-2, 0, 64.1), Vector3(.14, 1.1, 4.2)], [Vector3(2, 0, 64.1), Vector3(.14, 1.1, 4.2)], [Vector3(0, 0, 66.1), Vector3(4.2, 1.1, .14)]]:
		rt.solids.append(L.box(c, "cradle_rail", spec[0] + Vector3.UP * .55, spec[1], m.timber))
		# Nobody climbs out over the sea.
		var stop := L.box(c, "cradle_stop", spec[0] + Vector3.UP * 2.6, Vector3(spec[1].x, 3, spec[1].z), m.dark)
		stop.visible = false
		rt.solids.append(stop)
	for x in [-1.9, 1.9]:
		for z in [62.4, 66.0]:
			L.cylinder(c, "cradle_stay", Vector3(x, 3.4, z), .05, 6.8, m.iron, false, 6)
	# The derrick stands on the wall and leans out over the cradle.
	var arm := Node3D.new()
	root.add_child(arm)
	arm.name = "hoist_derrick"
	for x in [-1.9, 1.9]:
		L.box(arm, "jib", GATE + Vector3(x, 6.7, 2.2), Vector3(.24, .28, 5.2), m.timber, false)
		L.box(arm, "jib_post", GATE + Vector3(x, 6.36, -.2), Vector3(.24, .44, .3), m.timber, false)
	L.box(arm, "jib_head", GATE + Vector3(0, 6.7, 4.4), Vector3(4.2, .3, .3), m.timber, false)


static func _figure(root: Node3D, m: Dictionary, coat: Material, hood: Material, title: String, tall := 1.0, reach := 0.0) -> Node3D:
	var fig := Story._figure(root, m, coat, hood)
	fig.name = title
	fig.scale = Vector3.ONE * tall
	# Sleeves, a belt and boots: these people stand close enough to need them.
	for side in [-1, 1]:
		var sleeve := L.box(fig, "sleeve", Vector3(side * .23, 1.02, .13), Vector3(.12, .13, .44), coat, false)
		sleeve.rotation = Vector3(.5 if reach == 0.0 else -reach, side * -.12, 0)
		L.box(sleeve, "hand", Vector3(0, 0, .25), Vector3(.09, .09, .1), m.skin, false)
		L.box(fig, "boot", Vector3(side * .13, .05, .12), Vector3(.14, .1, .3), m.dark, false)
	L.cylinder(fig, "belt", Vector3(0, .84, 0), .235, .07, m.dark, false, 8)
	Cast.swap(fig, {"tamsin_of_reed": "tamsin", "corm_of_ash": "smith_brannoc", "witness_at_the_hoist": "hoist_witness"}.get(title, title), 1.68)
	return fig


static func _crowd(root: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	var coats := [Color("2c3640"), Color("55281b"), Color("3a4026"), Color("1f3040"), Color("4a3530")]
	for i in PEOPLE:
		var fig := _figure(root, m, _coat(coats[i]), _coat(coats[i].darkened(.35)), "hoist_traveller", [1.12, .72, 1.08, 1.15, .98][i], .1 if i == CRATE else 0.0)
		Cast.swap(fig, ["traveller_a", "traveller_child", "traveller_c", "traveller_d", "traveller_b"][i], 1.68)
		var across: bool = i < int(st.brake_crossed)
		rt.walkers.append({"node": fig, "i": i, "stage": "across" if across else "aboard", "leg": 0})
		fig.position = _rest(i) if across else _berth(i)
		fig.rotation.y = 0.0 if across else PI
		if i == CRATE:
			rt.crate = L.box(fig, "traveller_crate", Vector3(0, .95, .38), Vector3(.62, .46, .42), m.timber, false)
	# The lamp, already pushed under the bar by whoever will come last.
	rt.lamp = Node3D.new()
	rt.lamp.name = "lamp_under_the_bar"
	root.add_child(rt.lamp)
	rt.lamp.position = GATE + Vector3(.9, 0, -.75)
	L.cylinder(rt.lamp, "lamp_foot", Vector3(0, .05, 0), .15, .1, m.brass)
	L.cylinder(rt.lamp, "lamp_glow", Vector3(0, .23, 0), .11, .26, m.lamp, false, 8)
	L.cone(rt.lamp, "lamp_hood", Vector3(0, .43, 0), .16, .05, .14, m.brass, 8)
	var light := OmniLight3D.new()
	light.position = Vector3(0, .5, 0)
	light.light_color = LAMP_COL
	light.light_energy = 2.4
	light.omni_range = 6.5
	rt.lamp.add_child(light)


static func _coat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .9
	return mat


static func _helpers(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	rt.tamsin = _figure(root, m, _coat(Color("3f5a30")), _coat(Color("2c4022")), "tamsin_of_reed", 1.08, .3)
	rt.smith = _figure(root, m, _coat(Color("4d4843")), _coat(Color("2b2826")), "corm_of_ash", 1.2, .3)
	rt.witness = _figure(root, m, _coat(Color("5e1c16")), _coat(Color("22262a")), "witness_at_the_hoist", 1.12, .3)
	rt.tamsin.position = WEST + Vector3(0, 0, -.85)
	rt.smith.position = EAST + Vector3(0, 0, -.85)
	rt.witness.position = EAST + Vector3(1.9, 0, -2.4)


## Places aboard, nearest the gap first, and places on the landing.
static func _berth(i: int) -> Vector3:
	return [Vector3(-8.1, 0, 62.9), Vector3(-6.9, 0, 63.2), Vector3(-6.4, 0, 63.7), Vector3(-8.7, 0, 64.0), LEAF][i]


static func _rest(i: int) -> Vector3:
	return [Vector3(-11.6, 0, 57.4), Vector3(-10.7, 0, 57.1), Vector3(-10.1, 0, 57.6), Vector3(-4.0, 0, 57.4), Vector3(-6.0, 0, 57.0)][i]


# -------------------------------------------------------------------- step --

static func _aboard(game) -> bool:
	var p: Vector3 = game.player.position
	return p.z > 60.95 and absf(p.x - GATE.x) < HALF + .4


static func _someone_under(rt: Dictionary) -> bool:
	for w: Dictionary in rt.walkers:
		if w.stage == "walking" and absf(w.node.position.z - GATE.z) < 1.0:
			return true
	return false


static func _want(game, rt: Dictionary, st: Dictionary) -> float:
	if not bool(st.get("isle_done", false)):
		return SHUT
	if st.brake_done or st.brake_nod or rt.holding or _aboard(game) or _someone_under(rt):
		return OPEN
	return SAG


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	rt.clock += delta
	var p: Vector3 = game.player.position
	if rt.holding and not (game.unpick_held and game.hp > 0 and active(st) and _flat(p, HOLD) < REACH + .2):
		rt.holding = false
		if active(st):
			game._message("THE BAR SAGS  •  NOBODY IS UNDER IT", 2.4)
	var want := _want(game, rt, st)
	rt.bar = move_toward(float(rt.bar), want, delta * (2.1 if want > rt.bar else .9))
	if active(st):
		_beat(game, st, rt, delta)
		_people(game, st, rt, delta)
		if _flat(p, GATE) < 10.0 and (st.brake_nod or int(st.brake_crossed) > 0) and _once(rt, "hail"):
			_say(game, "A VOICE ON THE HOIST", "Still here. Still on the bell.", 2.6)
		elif _flat(p, GATE) < 10.0 and _once(rt, "hail"):
			_say(game, "A VOICE ON THE HOIST", "Brake's slipping! There's five of us on this. Is anybody up there?", 4.6)
			_say(game, "A VOICE ON THE HOIST", "I've put the lamp under. Can you see the lamp?", 3.8)
			if shared(st):
				_say(game, "TAMSIN", "Reed side's mine. Corm, take the other wheel. Caelen, say when.", 4.4, Story.REED_COL)
		# Leaving without touching the hoist still gets the mail.
		if _flat(p, Story.FERRY) < 3.0:
			Story.letter(game, st, false)
	rt.jolt = move_toward(float(rt.jolt), 0.0, delta * .5)
	rt.swing = move_toward(float(rt.swing), 0.0, delta * .5)
	_pose(game, rt, st, delta)


## Chain, then bell, at one unhurried interval, whether or not anybody crosses.
static func _beat(game, st: Dictionary, rt: Dictionary, delta: float) -> void:
	var before: float = rt.beat
	rt.beat = before + delta
	if before <= 0.0:
		rt.jolt = .13
		game._sound_at("chain_strain", GATE + Vector3.UP * 4, .85)
	if before < TOLL and rt.beat >= TOLL:
		rt.swing = 1.0
		game._sound_at("bell", GATE + Vector3.UP * 4, 1.05)
		_send(game, st, rt)
	if rt.beat >= PERIOD:
		rt.beat = 0.0


## The first one not yet past the bar.
static func _next(rt: Dictionary) -> Dictionary:
	for w: Dictionary in rt.walkers:
		if w.stage == "aboard" or (w.stage == "walking" and w.leg < 2):
			return w
	return {}


## On the bell, the next person goes. Never while the one before is in the way.
static func _send(game, st: Dictionary, rt: Dictionary) -> void:
	var w := _next(rt)
	if w.is_empty() or w.stage != "aboard" or rt.bar < OPEN - .05:
		return
	if not (rt.holding or st.brake_nod):
		return
	if w.i == LAST and shared(st) and not rt.arm:
		if _once(rt, "knees"):
			_say(game, "THE LAST ONE ABOARD", "Go on without me. My knees don't trust it.", 3.8)
		return
	w.stage = "walking"
	w.leg = 0
	if w.i == 0 and _once(rt, "bell"):
		_say(game, "A VOICE ON THE HOIST", "It's up. Go on the bell. Not before.", 3.2)
	if w.i == LAST and not shared(st) and _once(rt, "after_you"):
		_say(game, "THE LAST ONE ABOARD", "After you, I'd say. But you can't, can you?", 3.8)
	if w.i == CRATE and shared(st) and _once(rt, "crate"):
		_say(game, "CORM OF ASH HOUSE", "She'll drop that. Somebody take my—", 2.2, Story.ASH_COL)
		_say(game, "THE LAST WITNESS", "I have it.", 2.0, Story.WITNESS_COL)


static func _people(game, st: Dictionary, rt: Dictionary, delta: float) -> void:
	for w: Dictionary in rt.walkers:
		var fig: Node3D = w.node
		if w.stage != "walking":
			Footfalls.walk(game, rt, "ferry_%d" % int(w.i), fig.global_position, 0.0)
			continue
		var path := [Vector3(GATE.x, 0, 62.7), Vector3(GATE.x, 0, 60.2), _rest(w.i)]
		# Wait at the lip if the bar has come down in the meantime.
		if w.leg == 0 and rt.bar < OPEN - .3 and fig.position.z < 63.0:
			w.stage = "aboard"
			fig.rotation.y = PI
			continue
		var goal: Vector3 = path[w.leg]
		var flat := Vector3(fig.position.x, 0, fig.position.z)
		var pace := WALK * (.62 if w.i == LAST else 1.0) * (1.35 if absf(flat.z - GATE.z) < 1.2 else 1.0)
		var to := flat.move_toward(goal, pace * delta)
		fig.position = to + Vector3.UP * absf(sin(rt.clock * 7 + w.i)) * .035
		Footfalls.walk(game, rt, "ferry_%d" % int(w.i), fig.global_position, delta)
		if goal.distance_to(flat) > .05:
			fig.rotation.y = lerp_angle(fig.rotation.y, atan2(goal.x - flat.x, goal.z - flat.z), minf(1.0, delta * 9))
		if to.distance_to(goal) < .05:
			w.leg += 1
			if w.leg == 2:
				_landed(game, st, rt, w)
			if w.leg >= path.size():
				w.stage = "across"
				fig.position = goal
	# He goes under the bar and has to come back the same way, on their word.
	var under: bool = absf(game.player.position.z - GATE.z) < .7 and _aboard(game)
	if under and not rt.under and shared(st):
		rt.jolt = .13
		game._sound_at("chain_strain", GATE + Vector3.UP * 4, .85)
		if _once(rt, "under"):
			_say(game, "TAMSIN", "It's only the chain. We've got it.", 2.6, Story.REED_COL)
	rt.under = under
	if int(st.brake_crossed) >= PEOPLE and not _aboard(game):
		_finish(game, st, rt)


## Past the bar. This is the moment that counts, and the only thing saved.
static func _landed(game, st: Dictionary, rt: Dictionary, w: Dictionary) -> void:
	st.brake_crossed = maxi(int(st.brake_crossed), int(w.i) + 1)
	if w.i == 2:
		match str(Story._level(game, "ch10_breach").get("wicket_choice", "")):
			"admit":
				_say(game, "A WOMAN FROM THE HOIST", "Somebody held a wicket for my brother at the Breach. He never got the man's name.", 4.6)
			"guide":
				_say(game, "A WOMAN FROM THE HOIST", "At the Breach somebody knocked on a pipe until we found the way round. I never saw a face.", 4.8)


static func _finish(game, st: Dictionary, rt: Dictionary) -> void:
	if st.brake_done:
		return
	st.brake_done = true
	st.brake_crossed = PEOPLE
	rt.holding = false
	game._sound_at("iron_release", GATE + Vector3.UP * 2, .8)
	var body := ""
	if shared(st):
		body = "The hoist at the landing slipped its brake with five people on it. Tamsin stopped one wheel and Corm the other. When Corm went to help with a crate, the Witness had his wheel before the chain could move. I walked under the bar and came back with an old woman on my arm. I didn't look round to see if they were still holding."
		_say(game, "TAMSIN", "Nobody let go. Write that down somewhere.", 3.4, Story.REED_COL)
	else:
		body = "The hoist at the landing slipped its brake with five people on it. I put the blade through the wheel and leaned. Every time, the chain took the strain and then the bell rang, and somebody walked under the bar. It held as long as I did. I never got to see the far side of it."
		_say(game, "THE LAST ONE ABOARD", "That's all of us. You can let go now.", 3.6)
	if str(Story._level(game, "ch1_court").get("ware_outcome", "")) in ["passed", "braced"]:
		body += " Someone had pushed a lamp under the bar first. I knew a man who did that. This time the hand came through after it."
	game._story_event("isle_brake", "FIVE ACROSS", body)
	Story.letter(game, st, true)
	game._on_checkpoint_reached("isle_brake", "The Landing Hoist")


# ---------------------------------------------------------------- the wheel --

static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.position
	if not active(st):
		if _flat(p, HOLD) < REACH or _flat(p, NOD) < REACH:
			return "THE LANDING HOIST  •  PINNED OPEN" if st.brake_done else "THE LANDING HOIST  •  BAR DOWN, CRADLE BELOW"
		return ""
	if shared(st):
		if not st.brake_nod:
			if _flat(p, NOD) < REACH + .5 or _flat(p, HOLD) < REACH:
				if use:
					st.brake_nod = true
					rt.beat = 0.0
					game._sound_at("gear_grind", GATE + Vector3.UP * 3, .9)
					_say(game, "TAMSIN", "He nodded. Up!" if Story._mute(game) else "That's when. Up!", 2.2, Story.REED_COL)
				return "[ E ] GIVE THEM THE NOD"
			return ""
		var w := _next(rt)
		if not w.is_empty() and w.i == LAST and w.stage == "aboard" and _flat(p, w.node.position) < LAST_REACH:
			if use and not rt.arm:
				rt.arm = true
				_say(game, "THE LAST ONE ABOARD", "They're holding it? All right. On the bell, then.", 3.4)
			return "WAIT FOR THE BELL" if rt.arm else "[ E ] GIVE HER YOUR ARM"
		return ""
	if _flat(p, HOLD) < REACH:
		if use and not rt.holding:
			rt.holding = true
			game._sound_at("gear_grind", WEST + Vector3.UP, .9)
		return "HOLDING THE WHEEL  •  %d OF %d ACROSS" % [int(st.brake_crossed), PEOPLE] if rt.holding else "[ HOLD E ] PUT THE BLADE THROUGH THE WHEEL"
	return ""


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _once(rt: Dictionary, key: String) -> bool:
	if rt.heard.has(key):
		return false
	rt.heard[key] = true
	return true


static func _say(game, voice: String, line: String, seconds: float, color := CREW_COL) -> void:
	Story._say(game, voice, line, color, seconds)


# -------------------------------------------------------------------- pose --

static func _pose(game, rt: Dictionary, st: Dictionary, delta: float) -> void:
	var here: bool = st.get("isle_done", false)
	var live := active(st)
	var sway: float = rt.jolt if live else 0.0
	var y: float = rt.bar
	rt.bar_node.position.y = y + BAR_H * .5 - (sway if y > SHUT + .01 else 0.0)
	for chain: Node3D in rt.chains:
		chain.scale.y = maxf(.05, (5.1 - (rt.bar_node.position.y + BAR_H * .5)) / 2.8)
	for i in 2:
		rt.wheels[i].rotation.z = (y * 2.2 - sway) * (1 if i == 0 else -1)
	rt.bell.rotation.x = sin(rt.clock * 9) * .55 * float(rt.swing)
	# The cradle hangs off the same shaft: bar down, cradle down.
	var lift := clampf(inverse_lerp(SAG, OPEN, y), 0.0, 1.0)
	rt.cradle.visible = here
	rt.cradle.position.y = lerpf(DECK_SAG, 0.0, lift) - (sway * .4 if lift < 1 else 0.0)
	for body: Node3D in rt.solids:
		body.collision_layer = L.LAYER_WORLD if here else 0
	for w: Dictionary in rt.walkers:
		w.node.visible = here
		if w.stage == "aboard":
			w.node.position.y = rt.cradle.position.y
	var last: Dictionary = rt.walkers[LAST]
	rt.lamp.visible = here
	# She picks her lamp up on the way through and keeps it by her.
	if last.stage == "across" or (last.stage == "walking" and last.node.position.z < GATE.z - .6):
		rt.lamp.position = last.node.position + Vector3(.42, .45 if last.stage == "walking" else 0.0, .1)
	var share := shared(st) and here
	rt.blade.visible = live and rt.holding
	for i in 2:
		rt.pins[i].visible = bool(st.brake_done)
		rt.knives[i].visible = share and live and (i == 0 or st.brake_crossed < CRATE)
	rt.tamsin.visible = share
	rt.smith.visible = share
	rt.witness.visible = share
	if not share:
		return
	rt.tamsin.rotation.y = 0.0
	# Corm leaves for the crate. The Witness is on the wheel before it turns.
	var gone: bool = rt.walkers[CRATE].stage != "aboard"
	var smith := Vector3(-5.1, 0, 57.8) if gone else EAST + Vector3(0, 0, -.85)
	var witness := EAST + Vector3(0, 0, -.85) if gone else EAST + Vector3(1.9, 0, -2.4)
	_stroll(rt.smith, smith, delta, 0.0 if not gone else PI)
	_stroll(rt.witness, witness, delta * 1.5, 0.0)
	Footfalls.walk(game, rt, "ferry_smith", rt.smith.global_position, delta)
	Footfalls.walk(game, rt, "ferry_witness", rt.witness.global_position, delta * 1.5)


static func _stroll(fig: Node3D, goal: Vector3, delta: float, facing: float) -> void:
	if delta <= 0.0:
		fig.position = goal
	fig.position = fig.position.move_toward(goal, WALK * delta)
	var turn := facing
	if fig.position.distance_to(goal) > .05:
		turn = atan2(goal.x - fig.position.x, goal.z - fig.position.z)
	fig.rotation.y = lerp_angle(fig.rotation.y, turn, minf(1.0, delta * 8) if delta > 0.0 else 1.0)
