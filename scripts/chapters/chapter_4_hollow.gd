extends RefCounted

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Skyline = preload("res://scripts/chapters/hollow_skyline.gd")
const Customs = preload("res://scripts/chapters/hollow_customs.gd")
const Shipyard = preload("res://scripts/chapters/hollow_shipyard.gd")
const Lockyard = preload("res://scripts/chapters/hollow_lockyard.gd")
const Patrols = preload("res://scripts/chapters/hollow_patrols.gd")
const Passage = preload("res://scripts/chapters/bonded_passage.gd")
const Stores = preload("res://scripts/chapters/hollow_stores.gd")
const Telltales = preload("res://scripts/chapters/hollow_telltales.gd")
const Dressing = preload("res://scripts/chapters/hollow_dressing.gd")
const World = preload("res://scripts/depth/world_state.gd")
const DISTRICTS = [Customs, Shipyard, Lockyard]
const GATE := Vector3(0, 0, -18.5)
const AMBER := Color("ffbd6a")
const MIST := Color("7be9ff")
const PERIOD := 23.0
const LIFT := 4.1
const HATCH := Vector3(-12.7, LIFT, -1.1)


static func default_state() -> Dictionary:
	return {
		"stores_from_east": false,
		"porter_choice": "", "porter_ready": false, "porter_boarded": false,
		"story_world": World.ensure({}),
		"customs_done": false,
		"shipyard_done": false,
		"lockyard_done": false,
		"barge_dark": false,
		"tide_time": 0.0,
		"tide_learned": false,
		"raft_y": 0.0,
		"ice_left": 0.0,
		"carrying": false,
		"quay_open": false
	}


static func at_lip(game) -> bool:
	var p: Vector3 = game.player.position
	return game._state().act_complete and p.z < -41.32 and absf(p.x) < 5.5


static func jump_speed(st: Dictionary) -> float:
	return 6.3 if st.carrying else 8.25


static func phase(st: Dictionary) -> String:
	return "rise" if st.tide_time >= 17 else ("warning" if st.tide_time >= 14 else "calm")


static func build(game, st: Dictionary) -> void:
	var root: Node3D = game.level_root
	var m: Dictionary = game.mats
	World.ensure(st)
	var q := {"lights": [], "cargo": []}
	root.set_meta("quay", q)
	Skyline.build(game, root, q)
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = Vector3(0, .08, 34)
	game.story_director.register_arrival("quay_from_kiln", marker)
	var gate := L.add_transition_zone(
		root, Transform3D(Basis(), Vector3(0, 1.4, 37)), Vector3(6, 2.8, 1.6), "quay_to_kiln"
	)
	game.story_director.register_transition(
		gate,
		gate.get_meta("aperture"),
		{
			"id": "quay_to_kiln",
			"label": "RETURN TO THE KILN",
			"destination": "ch3_kiln",
			"arrival_id": "kiln_from_quay",
			"safe_return_id": "quay_from_kiln",
			"direction_local": Vector3.BACK
		}
	)
	var landing := Marker3D.new()
	root.add_child(landing)
	landing.position = Lockyard.ORCHARD_DOOR + Vector3(0,.08,1.4)
	landing.rotation.y = PI
	game.story_director.register_arrival("quay_from_orchard", landing)
	var door := L.add_transition_zone(root, Transform3D(Basis(), Lockyard.ORCHARD_DOOR + Vector3(0,1.5,-1.2)), Vector3(2.5,3,.6), "enter_orchard")
	game.story_director.register_transition(door, door.get_meta("aperture"), {
		"id":"enter_orchard", "label":"ORCHARD OF VOICES", "destination":"ch5_orchard",
		"arrival_id":"orchard_from_quay", "safe_return_id":"quay_from_orchard",
		"direction_local":Vector3.FORWARD, "hears_out":true, "is_open":func() -> bool: return "orchard_knock" in game.story_flags
	})
	L.slab(root, "threshold", Rect2(-5, 31, 10, 8), 0, m.basalt)
	L.archway(root, "far_side", Vector3(0, 0, 37), 7, 8, 1.3, m.basalt, m.brass)
	L.veil(L.box(root, "gate_light", Vector3(0, 4, 38), Vector3(7, 8, .4), m.portal))
	Signs.board(Skyline.sign(root, Vector3(0, 8.55, 36.065), "THE KILN   •   RETURN"), PI, m)
	for i in 5:
		var x := sin(i * 1.8) * .67
		L.box(root, "wind_step", Vector3(x, -.58, 29.5 - 3 * i), Vector3(4.8, 1.16, 3.01), m.stone)
		for side in [-1, 1]:
			L.box(
				root,
				"wind_kerb",
				Vector3(x + side * 2.24, .03, 29.5 - 3 * i),
				Vector3(.16, .06, 2.86),
				m.iron,
				false
			)
			L.cylinder(
				root,
				"wind_edge",
				Vector3(x + side * 2.22, .062, 29.5 - 3 * i),
				.018,
				2.76,
				m.mana,
				false,
				6
			).rotation.x = PI * .5
	# The lower net catches slips from the broken approach and the raft well.
	L.slab(root, "quay_net", Rect2(-64, -67, 128, 109), -3.2, m.dark)
	for x in [-63, 63]:
		L.box(root, "outer_breakwater", Vector3(x, 1, -12), Vector3(2, 12, 110), m.basalt)
	for z in [-66, 41]:
		L.box(root, "outer_breakwater", Vector3(0, 1, z), Vector3(128, 12, 2), m.basalt)
	for side in [-1, 1]:
		L.slab(root, "landing", Rect2(-16, 3 if side == 1 else -16, 32, 13), 0, m.floor)
		L.slab(root, "side_quay", Rect2(3 if side == 1 else -16, -3, 13, 6), 0, m.floor)
		L.slab(root, "gangplank", Rect2(16 if side == 1 else -22, -3, 6, 6), 0, m.timber)
		for z in [-3, 3]:
			L.box(root, "guard", Vector3(side * 19, .53, z), Vector3(6, 1.06, .24), m.dark)
		L.archway(root, "weigh_house", Vector3(side * 15, 0, 0), 6.9, 5.2, 1.05, m.stone, m.iron, PI / 2)
		var route := Skyline.sign(root, Vector3(side * 14.2, 3.27, 0), "CUSTOMS" if side < 0 else "BELL-SLIP")
		Signs.board(route, -side * PI * .5, m, {"chain": .48, "both": true})
		L.slab(root, "high_wharf", Rect2(11 if side > 0 else -15, -2, 4, 4), LIFT, m.timber, .35)
		L.box(root, "wharf_span", Vector3(side * 7, LIFT - .17, 0), Vector3(8, .34, 2.2), m.timber)
		for x in [5, 9, 13]:
			L.box(root, "wharf_cleat", Vector3(side * x, LIFT + .045, 1), Vector3(.88, .09, .18), m.iron, false)
			L.cylinder(root, "wharf_beacon", Vector3(side * x, LIFT + .095, 1), .028, .76, m.mana, false, 6).rotation.z = PI * .5
		for end in [-1, 1]:
			var anchor := Vector3(side * 11.6, 4.15, end * 1.65)
			L.cylinder(root, "anchor", anchor + Vector3.UP * .48, .18, 1.15, m.brass)
			L.hanging_chain(root, anchor + Vector3(side * 3, 6, 0), anchor + Vector3.UP, .14, m.iron)
			L.cylinder(root, "hoist", anchor + Vector3(side * 3, .95, 0), .26, 10.2, m.iron)
		var stand := Vector3(side * 12, LIFT, 1.48)
		L.cylinder(root, "wick_stand", stand + Vector3.UP * .45, .28, .9, m.iron)
		L.cylinder(root, "wick_tray", stand + Vector3.UP * .95, .44, .13, m.brass)
		var plate := Skyline.sign(root, stand + Vector3(0, .6, -.34), "LAST WATCH" if side < 0 else "HOME LIGHT")
		plate.pixel_size = .003
		Signs.board(plate, PI, m, {"mat": m.iron})
		if side < 0:
			preload("res://scripts/chapters/told_things.gd").watch_tray(root, stand + Vector3.UP * .95)
			q.wick = L.cylinder(root, "wax", stand + Vector3.UP * 1.2, .14, .45, m.stone)
		else:
			q.pilot = L.cylinder(root, "pilot", stand + Vector3.UP * 1.28, .21, .6, m.ember)
			q.pilot_light = game._light(stand + Vector3.UP * 1.65, AMBER, 6, 11)
		game._pickup(
			Vector3(side * 13, LIFT + .6, 0), "flask" if side < 0 else "green", "quay_lookout_" + str(side)
		)
		for z in [-7, 7]:
			var crate := L.add_pushable_block(
				game,
				Vector3(side * 8, .65, z),
				"drift_%d_%d" % [side, z],
				Vector3(1.15, 1.15, 1.15),
				m.timber
			)
			crate.set_meta("interact_hint", "TIDE CARGO  •  GRASP [G]  /  FROST [RMB]")
			crate.set_meta("home", crate.position)
			q.cargo.append(crate)
	L.slab(root, "lock_bridge", Rect2(-3, -22, 6, 6), 0, m.stone)
	L.archway(root, "lock_arch", GATE, 7, 6, 1, m.basalt, m.brass)
	for x in [-3, 3]:
		L.box(root, "lock_spandrel", Vector3(x * 3.25, 3, -18.5), Vector3(13.5, 8, .8), m.basalt)
		for i in 4:
			var foot := Vector3(signf(x) * (4 + i * 3.6), 0, -18)
			L.cylinder(root, "lock_pier", foot + Vector3.UP * 2.99, .6, 8, m.stone)
			L.cylinder(root, "lock_cap", foot + Vector3.UP * 7, .85, .42, m.brass)
			L.cone(root, "lock_finial", foot + Vector3.UP * 8, .68, .01, 1.8, m.iron)
		L.box(root, "guard", Vector3(x, .62, -19), Vector3(.25, 1.24, 6), m.dark)
	q.lock = L.box(root, "lock_seal", GATE + Vector3.UP * 3, Vector3(6, 6, .65), m.iron)
	Signs.board(Skyline.sign(root, GATE + Vector3(0, 6.55, .785), "LOCKYARD"), 0, m)
	for x in [-1, 1]:
		var rune := L.box(root, "seal", GATE + Vector3(x, 2, .38), Vector3(.48, .48, .08), m.brass, false)
		rune.rotation.z = PI / 4
		q.lights.append(rune.get_child(0))
	q.hatch = L.box(root, "staff_hatch", HATCH + Vector3.UP * .035, Vector3(1.7, .07, 1.4), m.brass, false)
	L.box(q.hatch, "staff_lid", Vector3.UP * .045, Vector3(1.55, .04, 1.25), m.dark, false)
	var staff := Skyline.sign(q.hatch, Vector3.UP * .125, "CUSTOMS   •   STAFF STAIR")
	staff.pixel_size = .0025
	Signs.board(staff, PI * .5, m, {"mat": m.iron})
	staff.rotation.x = -PI * .5
	_raft(game, root, q, st)
	L.add_alchemical_font(game, Vector3(-5, 0, 12))
	for part in DISTRICTS:
		part.build(game, root, st)
	Patrols.build(game, root, st)
	Stores.build(game, root, st)
	Passage.build(game, root, st)
	Telltales.build(game, root, st)
	Dressing.build(game, root, q)
	q.memory = st.story_world.brand_memory
	var refresh := _on_solved.bind(root,st)
	game.depth_bus.puzzle_solved.connect(refresh)
	root.tree_exiting.connect(game.depth_bus.puzzle_solved.disconnect.bind(refresh), CONNECT_ONE_SHOT)
	_water(q, phase(st), game.mats)
	_sync(game, q, st)
	if "quay_arrival" in game.story_flags:
		return
	var fourth := "Four handprints. I never asked whose the smallest was."
	if "hesk_recorded" in game.story_flags:
		fourth = "Pip Hesk. Even the harbour bell calls her by name now."
	elif "hesk_home" in game.story_flags:
		fourth = "Three names. Four aboard. I leave the smallest print alone."
	(
		game
		. _story_event(
			"quay_arrival",
			"THE INVERTED QUAY",
			(
				fourth
				+ " The raft rises at the toll. Frost holds it in place. I can carry the name-iron for a harder axe blow or leave it aboard to jump higher. Two seals bar my workshop. Customs in the west, the Bell-Slip in the east."
			)
		)
	)
	# Said once the chapter's title has left the screen.
	root.get_meta("quay").greeting = {"text": fourth + "\nFollow the blue stones to the Hesk raft.", "wait": 4.8}


static func _on_solved(_id: String, root: Node3D, st: Dictionary) -> void:
	Passage.refresh(root,st)


static func _brand_change(game, st: Dictionary, q: Dictionary) -> void:
	var memory: String = st.story_world.brand_memory
	if memory == q.memory:
		return
	if Time.get_ticks_msec() < q.get("retry_at", 0):
		return
	# The cage can break during physics, outside the normal use milestone handler.
	game._on_checkpoint_reached("customs_done", "Customs")
	if st.get("checkpoint_id", "") != "customs_done":
		q.retry_at = Time.get_ticks_msec() + 5000
		return
	q.memory = memory
	game.depth_bus.world_changed.emit("brand_trust",st.story_world.brand_trust)
	game.depth_bus.npc_remembered.emit("brand",memory)


static func inspect_depth(game) -> void:
	var st: Dictionary = game._state()
	var mode := "absent"
	for enemy in game.enemies:
		if is_instance_valid(enemy) and enemy.has_meta("blackboard"):
			mode = str(enemy.get_meta("blackboard").mode)
			break
	var w: Dictionary = st.story_world
	var info := "Watch %s | Brand %s (%s) | Stores %s %s | %s" % [
		mode,w.brand_memory,w.brand_trust,w.bonded_stage,w.bonded_method,phase(st)]
	print(info)
	game._message(info,5.)


static func _raft(game, root: Node3D, q: Dictionary, st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var boat := AnimatableBody3D.new()
	boat.name = "Hesk"
	boat.position = Vector3.UP * st.raft_y
	boat.sync_to_physics = true
	boat.collision_mask = 0
	root.add_child(boat)
	q.boat = boat
	var col := CollisionShape3D.new()
	var deck := BoxShape3D.new()
	deck.size = Vector3(5.9, .34, 5.9)
	col.shape = deck
	col.position.y = -.17
	boat.add_child(col)
	for i in 10:
		L.box(boat, "plank", Vector3((i - 4.5) * .585, -.17, 0), Vector3(.56, .34, 5.85), m.timber, false)
	for z in [-2, 2]:
		L.box(boat, "strap", Vector3(0, .01, z), Vector3(5.86, .035, .22), m.brass, false)
	for i in 4:
		var pos := Vector3((i - 1.5) * .52, .04, 1.12)
		L.cylinder(boat, "print", pos, .12 if i < 3 else .073, .03, m.stone, false)
		for j in 4:
			L.box(
				boat,
				"finger",
				pos + Vector3((j - 1.5) * .05, 0, -.14),
				Vector3(.026, .02, .14),
				m.stone,
				false
			)
	L.cylinder(boat, "mast", Vector3(0, 1.1, -1.75), .1, 2.25, m.brass)
	q.lantern = L.box(boat, "lantern", Vector3(0, 2.3, -1.75), Vector3(.44, .65, .44), m.ember, false)
	q.flame = game._light(Vector3(0, 2, -1.6), AMBER, 5, 10)
	q.flame.reparent(boat, false)
	q.tag = Skyline.sign(boat, Vector3(0, 1.5, -1.59), "HESK")
	q.tag.pixel_size = .004
	Signs.board(q.tag, 0, m, {"room": "HESK   •   WARNING"})
	q.iron = L.box(boat, "name_iron", Vector3(0, .5, -1.25), Vector3(.75, 1, .38), m.iron, false)
	boat.set_meta("interact_hint", "HESK RAFT   •   FROST HOLDS THE DECK")
	_status(q, st)


static func _status(q: Dictionary, st: Dictionary) -> void:
	q.iron.visible = not st.carrying
	q.tag.text = "HESK   •   " + ("FROZEN" if st.ice_left > 0 else phase(st).to_upper())
	q.tag.modulate = AMBER if phase(st) == "warning" else MIST


static func _sync(game, q: Dictionary, st: Dictionary) -> void:
	for i in 2:
		var lit: bool = st.customs_done if i == 0 else st.shipyard_done
		q.lights[i].material_override = game.mats.mana if lit else game.mats.brass
	q.lock.visible = not (st.customs_done and st.shipyard_done)
	q.lock.collision_layer = 1 if q.lock.visible else 0
	for light in q.lights:
		light.visible = q.lock.visible
	q.lantern.visible = not st.barge_dark
	q.flame.visible = not st.barge_dark
	q.hatch.visible = st.get("customs_route", false)
	q.glow.visible = not st.barge_dark
	q.wick.visible = not "watch_wick" in game.story_flags
	q.pilot.visible = "home_light" in game.story_flags
	q.pilot_light.visible = q.pilot.visible


static func step(game, st: Dictionary, delta: float) -> void:
	var q: Dictionary = game.level_root.get_meta("quay")
	if q.has("greeting"):
		q.greeting.wait -= delta
		if q.greeting.wait <= 0.0:
			game._message(q.greeting.text, 6)
			q.erase("greeting")
	if q.get("reply_time", 0.0) > 0:
		q.reply_time = maxf(0, q.reply_time - delta)
		q.window.visible = fmod(q.reply_time, 1.0) < .55
		if q.reply_time == 0:
			game.narrative.say("A CHILD ABOVE", "I can see you. Can you see me?", 3.5)
	var before := phase(st)
	st.tide_time = fposmod(st.tide_time + delta, PERIOD)
	var now := phase(st)
	if now != before:
		if now == "warning":
			game._sound_at("bell", game.player.position + Vector3.UP * 3, .52)
			if not st.tide_learned:
				game.narrative.show_style_banner("THE BELL WARNS OF HIGH TIDE", AMBER)
		elif now == "rise":
			game._sound_at("wind_gust", game.player.position, .7)
			if not st.tide_learned:
				game.narrative.show_style_banner("THE TIDE LIFTS   •   FROST HOLDS", MIST)
				st.tide_learned = true
		_water(q, now, game.mats)
	if st.ice_left > 0:
		st.ice_left = maxf(0, st.ice_left - delta)
	else:
		st.raft_y = move_toward(st.raft_y, LIFT if now == "rise" else 0.0, delta * 2.6)
		q.boat.position = Vector3.UP * st.raft_y
	_status(q, st)
	for crate in q.cargo:
		if not is_instance_valid(crate) or crate == game.held_body:
			continue
		var ice: float = maxf(0, float(crate.get_meta("ice", 0)) - delta)
		crate.set_meta("ice", ice)
		if ice > 0:
			continue
		if crate.freeze:
			crate.freeze = false
			crate.get_child(0).material_override = game.mats.timber
		if now == "rise":
			crate.sleeping = false
			crate.linear_velocity.y = clampf((LIFT - .58 - crate.position.y) * 3, -2, 4)
		elif crate.position.y < -2:
			crate.position = crate.get_meta("home")
			crate.linear_velocity = Vector3.ZERO
	var p: Vector3 = game.player.position
	if p.y < -2.45 and p.y > -10:
		game.player.position = Vector3(0, .1, 13)
		game._reset_arrival_motion()
		game._message("THE CATCH NET   •   Back on the quay", 2)
	Stores.step(game, st, delta, now)
	Telltales.step(game, st, delta, now)
	Patrols.step(game, st, delta, now)
	for part in DISTRICTS:
		part.step(game, st, delta, now)
	_brand_change(game,st,q)
	_sync(game, q, st)
	if st.customs_done and st.shipyard_done and not st.quay_open:
		st.quay_open = true
		game._story_event(
			"lockyard_unsealed",
			"BOTH SEALS",
			"The north lock is open. My old workshop stands behind it.",
			"LOCKYARD OPEN   •   NORTH"
		)
		game._on_checkpoint_reached("quay_open", "The Lockyard")


static func freeze(game, col: Object) -> bool:
	var q: Dictionary = game.level_root.get_meta("quay")
	if Stores.freeze(game,col):
		return true
	if col == q.boat:
		game._state().ice_left = 9.0
	elif col in q.cargo:
		col.freeze = true
		col.set_meta("ice", 9.0)
		col.get_child(0).material_override = game.mats.ice
	else:
		return false
	game._message("FROST   •   Held for nine seconds", 2)
	return true


static func interact(game, use := false) -> String:
	var q: Dictionary = game.level_root.get_meta("quay")
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.position
	var hatch := Passage.interact(game,st,use)
	if hatch!="":
		return hatch
	if Passage.inside(p):
		return Stores.interact(game,use)
	if st.get("customs_route", false) and p.distance_to(HATCH) < 1.3:
		if use:
			_take_stair(game, Customs.ROUTE, "CUSTOMS   •   STAFF STAIR")
		return "[ E ] RETURN TO CUSTOMS"
	if absf(p.x) < 2.85 and absf(p.z) < 2.85 and absf(p.y - st.raft_y) < 1.0:
		var prompt := (
			"[ E ] LEAVE NAME-IRON   •   HIGH JUMP"
			if st.carrying
			else "[ E ] CARRY NAME-IRON   •   HEAVY AXE"
		)
		if use:
			st.carrying = not st.carrying
			_status(q, st)
			game._message(
				"NAME-IRON   •   Axe damage +35%" if st.carrying else "LIGHT FOOTING   •   Jump higher", 2
			)
		return prompt
	if p.distance_to(Vector3(-12, LIFT, 1.48)) < 2.1 and not "watch_wick" in game.story_flags:
		if use:
			(
				game
				. _story_event(
					"watch_wick",
					"LAST WATCH",
					"A twist of cloth soaked in tallow. Someone tore the hem off a child’s coat to make this. In a small hand on the tray, ‘We can see the east lamp from our kitchen.’",
					"A SPARE WICK   •   THE EAST WHARF NEEDS A LIGHT"
				)
			)
			_sync(game, q, st)
		return "[ E ] TAKE THE LAST WATCH WICK"
	if p.distance_to(Vector3(12, LIFT, 1.48)) < 2.1 and not "home_light" in game.story_flags:
		if not "watch_wick" in game.story_flags:
			return "MISSING WICK   •   CHECK THE WEST WHARF"
		if use:
			(
				game
				. _story_event(
					"home_light",
					"THE KITCHEN WINDOW",
					"I lit the east lamp. High above the quay, a kitchen window blinked in answer. Once for every hand on the Hesk raft.",
					"THE EAST LIGHT BURNS"
				)
			)
			game._sound_at("bell", q.pilot.position, .45)
			q.reply_time = 4.0
			_sync(game, q, st)
		return "[ E ] LIGHT THE WAY HOME"
	if (
		st.lockyard_done
		and p.distance_to(Lockyard.ORCHARD_DOOR) < 2.3
		and not "orchard_knock" in game.story_flags
	):
		if use:
			game._sound_at("bell", Lockyard.ORCHARD_DOOR, .65)
			var answer := (
				"Caelen? I can see your mark. Bring a light."
				if st.barge_dark
				else "I can see the light. Who’s there?"
			)
			if "home_light" in game.story_flags:
				answer = (
					"Caelen? There’s one lamp left. The little one’s showing us the way."
					if st.barge_dark
					else "Who’s there? The little one says you lit a lamp for her."
				)
			game.narrative.play_sequence([{"speaker": "ILSE", "line": answer, "duration": 5.0}], "orchard_answer")
			(
				game
				. _story_event(
					"orchard_knock",
					"THE FAR SIDE",
					(
						"I knocked on the door with the handle of my file. Once, twice, then once again. A hundred trees knocked back. Ilse was waiting under one of them. “"
						+ answer
						+ "”"
					),
					"CHAPTER IV COMPLETE   •   THE ORCHARD OF VOICES"
				)
			)
			game._on_checkpoint_reached("orchard_knock", "The far side")
			game._objective()
		return "[ E ] KNOCK ON THE ORCHARD DOOR"
	if "orchard_knock" in game.story_flags and p.distance_to(Lockyard.ORCHARD_DOOR) < 2.3:
		if game.story_director.must_wait("enter_orchard"):
			return "SOMEONE IS ANSWERING"
		if use:
			game.story_director.request_transition("enter_orchard")
		return "[ E ] ENTER THE ORCHARD OF VOICES"
	for part in DISTRICTS:
		var prompt: String = part.interact(game, use)
		if use and part == Customs:
			_brand_change(game,st,q)
		if not prompt.is_empty():
			if (
				use
				and part == Customs
				and st.get("customs_route", false)
				and p.distance_to(Customs.ROUTE) < 2.5
			):
				q.hatch.visible = true
				_take_stair(game, HATCH, "WEST HIGH WHARF")
			return prompt
	return ""


static func _take_stair(game, landing: Vector3, label: String) -> void:
	if is_instance_valid(game.held_body):
		game._toggle_grasp()
	game._reset_arrival_motion()
	game.player.position = landing + Vector3.UP * .08
	game.player.rotation.y = -PI / 2
	game._sound_at("iron_release", landing)
	game._message("QUARTERMASTER’S STAIR   •   " + label, 2.5)
	game._objective()


static func guide(game, st: Dictionary) -> Dictionary:
	var p: Vector3 = game.player.position
	if Passage.inside(p):
		if st.story_world.bonded_solved:
			if st.get("stores_from_east", false):
				return {"text":"TAKE THE CUSTOMS HATCH","target":Passage.RETURN}
			return {"text":"TAKE THE BELL-SLIP HATCH","target":Passage.EXIT}
		return Stores.guide(st)
	if "orchard_knock" in game.story_flags:
		if game.level_states.get("ch5_orchard", {}).get("heart_lead", false):
			return {"text":"RETURN TO THE KILN","target":Vector3(0,0,37)}
		return {"text":"ENTER THE ORCHARD OF VOICES","target":Lockyard.ORCHARD_DOOR}
	if st.lockyard_done:
		return {"text": "KNOCK ON THE ORCHARD DOOR", "target": Lockyard.ORCHARD_DOOR}
	if p.z > 17:
		return {"text": "CROSS THE WIND STAIR", "target": Vector3(0, 0, 12)}
	if p.x <= -22 and (not st.customs_done or not (st.shipyard_done or st.get("customs_route", false))):
		return Customs.guide(st)
	if p.x >= 22 and not st.shipyard_done:
		return Shipyard.guide(st)
	if st.customs_done and st.shipyard_done:
		if p.z <= -22:
			return Lockyard.active_guide(game, st)
		return {"text": "ENTER THE LOCKYARD", "target": GATE}
	var west: bool = not st.customs_done and (st.shipyard_done or p.x <= 0)
	return {
		"text": "WEST   •   CUSTOMS" if west else "EAST   •   BELL-SLIP",
		"target": Vector3(-22 if west else 22, 0, 0)
	}


static func tide_status(st: Dictionary) -> String:
	var remaining := ceili(PERIOD - st.tide_time)
	var text := "BELL TIDE   •   RISE IN %ds" % ceili(17 - st.tide_time)
	if phase(st) == "rise":
		text = "HIGH TIDE   •   %ds" % remaining
	if st.ice_left > 0:
		text += "     /     RAFT FROZEN %ds" % ceili(st.ice_left)
	if st.carrying:
		text += "     /     NAME-IRON"
	return text


static func _water(q: Dictionary, now: String, m: Dictionary) -> void:
	q.sea.set_shader_parameter("surge", 1.0 if now == "rise" else (.45 if now == "warning" else 0.0))
	q.beacon.material_override = m.ember if now == "warning" else m.mana
