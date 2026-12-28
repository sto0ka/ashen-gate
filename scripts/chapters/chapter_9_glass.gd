extends RefCounted

const Controls = preload("res://scripts/controls.gd")

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Street = preload("res://scripts/chapters/glass_street.gd")
const Windows = preload("res://scripts/chapters/glass_windows.gd")
const Checkpoint = preload("res://scripts/chapters/glass_checkpoint.gd")
const Dressing = preload("res://scripts/chapters/glass_dressing.gd")
const PARTS = {
	"count": preload("res://scripts/chapters/glass_count.gd"),
	"clinic": preload("res://scripts/chapters/glass_clinic.gd"),
	"rail": preload("res://scripts/chapters/glass_rail.gd"),
	"vista": preload("res://scripts/chapters/glass_vista.gd"),
	"crown": preload("res://scripts/chapters/glass_crown.gd"),
	"keyhole": preload("res://scripts/chapters/glass_keyhole.gd"),
}
const EXIT := Vector3(0, 0, 46)
const CACHE := Vector3(0, 4, 9)
## The Breach gate (to Chapter X) in the north wall. The trigger plane and the
## interact point sit here; the gate opens once st.crown_done is true.
const BREACH_EXIT := Vector3(-24, 0, -56)
## Where a player returning from Chapter X lands: the south market, facing north.
const BREACH_RETURN := Vector3(0, .1, 42)
const BREACH_REACH := 2.6


static func default_state() -> Dictionary:
	return {
		"clinic_done": false, "rail_done": false, "crown_done": false,
		"blackout": 0.0, "recharge": 0.0,
		"keyhole": "",
		"papers_route": "", "papers_suspect": false, "papers_parcel": false,
	}.merged(PARTS.count.default_state())


static func build(game, st: Dictionary):
	var root: Node3D = game.level_root
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = Vector3(0, .08, 42)
	game.story_director.register_arrival("from_reach", marker)
	var lift := L.add_transition_zone(
		root, Transform3D(Basis(), EXIT + Vector3.UP * 1.5), Vector3(4, 3, 1), "to_reach_lift"
	)
	game.story_director.register_transition(
		lift,
		lift.get_meta("aperture"),
		{
			"id": "to_reach_lift",
			"destination": "ch8_reach",
			"label": "THE GREY REACH",
			"arrival_id": "from_glass",
			"safe_return_id": "from_reach",
			"direction_local": Vector3.BACK
		}
	)

	# Chapter X — The Breach. Its own gate in the north wall, north-west of the
	# House of Accounts and well clear of the Night Lift. It opens only once the
	# Crown is settled. Players coming back from X land in the south market,
	# away from both triggers.
	var breach_marker := Marker3D.new()
	root.add_child(breach_marker)
	breach_marker.position = BREACH_RETURN
	game.story_director.register_arrival("from_breach", breach_marker)
	var breach_zone := L.add_transition_zone(
		root, Transform3D(Basis(), BREACH_EXIT + Vector3.UP * 1.5), Vector3(4, 3, 1), "to_breach"
	)
	game.story_director.register_transition(
		breach_zone,
		breach_zone.get_meta("aperture"),
		{
			"id": "to_breach",
			"destination": "ch10_breach",
			"label": "THE BREACH",
			"arrival_id": "from_parish",
			"safe_return_id": "from_breach",
			"direction_local": Vector3.FORWARD,
			"is_open": func() -> bool: return bool(st.get("crown_done", false)),
			"hears_out": true
		}
	)
	_build_breach_gate(game, root, st)
	var env: Environment = game.world_env
	env.ambient_light_color = Color("858aba")
	env.fog_light_color = Color("44305f")
	env.fog_density = .007
	env.volumetric_fog_density = .008
	env.volumetric_fog_albedo = Color("8468ae")
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("zenith", Color("090820"))
	sky.set_shader_parameter("horizon", Color("703c70"))
	Street.build(game, root, st)
	Windows.build(game, root, root.get_meta("parish"))
	for part in PARTS.values():
		part.build(game, root, st)
	Checkpoint.build(game, root, st)
	preload("res://scripts/chapters/found_places.gd").parish(game, root)
	Dressing.build(game, root)
	if not "parish_arrival" in game.story_flags:
		(
			game
			. _story_event(
				"parish_arrival",
				"ONE FACE, ONE FARE",
				"A man at the turnstile took off his face and passed it to his daughter. The clerk saw. He waited until she was through before he rang the fine. My own face hangs on a board in the House of Accounts. To get inside I need a face seal from the western clinic and a fare seal from the eastern skyrail.",
				"TWO SEALS   •   EITHER ORDER"
			)
		)
		game.narrative.say(
			"SERAPHINA",
			"The bank has been renting out your face for seven years. And Caelen? Someone just renewed it.",
			6,
			Color("ffcb93")
		)


const BREACH_WARDEN_SEALED := [
	"The north gate opens on the city wall. The House of Accounts holds the key until the Crown is settled.",
	"The Wardens let the tide up to the Sable Gate. Nobody walks out to the Breach while the bank still holds the leases."
]
const BREACH_WARDEN_OPEN := [
	"The Crown is settled, so the gate is yours. Beyond it is the city wall, and the Breach.",
	"They're at the Sable Gate. If you go, use the wall. It's older than the mob and it bites."
]


static func _build_breach_gate(game, root: Node3D, st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var ember := Color("ff7a4a")
	var glow: Material = Street.Art.glow(ember, 2.6)
	var gate := {}
	for side in [-1, 1]:
		var x: float = BREACH_EXIT.x + side * 2.65
		L.box(root, "breach_pier", Vector3(x, 3.2, -57.15), Vector3(1.1, 6.4, 1.1), m.basalt)
		L.box(root, "breach_strip", Vector3(x - side * .58, 3, -56.62), Vector3(.08, 5.6, .08), glow, false)
	L.box(root, "breach_lintel", Vector3(BREACH_EXIT.x, 6.72, -57.15), Vector3(6.48, .64, 1.18), m.iron)
	L.box(root, "breach_dark", Vector3(BREACH_EXIT.x, 2.9, -57.54), Vector3(4.2, 5.8, .06), m.iron, false)
	L.box(root, "breach_threshold", Vector3(BREACH_EXIT.x, .03, -56.6), Vector3(4.2, .06, 1.6), m.brass, false)
	var grille := Node3D.new()
	grille.name = "breach_grille"
	root.add_child(grille)
	for i in 7:
		L.box(grille, "bar", Vector3(BREACH_EXIT.x - 1.8 + i * .6, 2.9, -57.3), Vector3(.12, 5.8, .12), m.iron, false)
	for h in [1.2, 3.4, 5.4]:
		L.box(grille, "rail", Vector3(BREACH_EXIT.x, h, -57.3), Vector3(4.2, .14, .14), m.iron, false)
	gate.grille = grille
	Street.board(root, Vector3(BREACH_EXIT.x, 7.6, -56.55), "THE BREACH", ember, .011, 0.)
	gate.status = Street.board(root, Vector3(BREACH_EXIT.x, 6.0, -56.56), "", Color("ffd2a8"), .006, 0.)
	game._light(BREACH_EXIT + Vector3(0, 4, 1.2), ember, 2.4, 9)
	L.cylinder(root, "breach_signpost", Vector3(-20.5, 1.4, -27.5), .09, 2.8, m.iron, true)
	Signs.board(
		Street.Sign.sign(root, Vector3(-20.5, 2.85, -27.36), "↑  THE BREACH  •  NORTH WALL"),
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.iron, "both": true}
	)
	game._npc(
		BREACH_EXIT + Vector3(-4.2, 0, 2.2), "bellwatch_guard", "breach_warden", "OSRIC • WALL WARDEN",
		BREACH_WARDEN_OPEN if st.get("crown_done", false) else BREACH_WARDEN_SEALED, PI * .25
	)
	root.set_meta("breach_gate", gate)
	_sync_breach_gate(game, st)


static func _sync_breach_gate(game, st: Dictionary) -> void:
	if not game.level_root.has_meta("breach_gate"):
		return
	var gate: Dictionary = game.level_root.get_meta("breach_gate")
	var open := bool(st.get("crown_done", false))
	if gate.get("open", null) == open:
		return
	gate.open = open
	(gate.grille as Node3D).visible = not open
	(gate.status as Label3D).text = "CITY WALL   •   OPEN" if open else "SEALED BY THE HOUSE OF ACCOUNTS"
	for npc: Dictionary in game.npc_nodes:
		if str(npc.get("id", "")) == "breach_warden":
			npc.lines = BREACH_WARDEN_OPEN if open else BREACH_WARDEN_SEALED


static func phase(st: Dictionary) -> String:
	return "free" if st.crown_done else "blackout" if st.blackout > 0 else "live"


static func step(game, st: Dictionary, delta: float):
	st.blackout = maxf(0, st.blackout - delta)
	st.recharge = maxf(0, st.recharge - delta)
	var mode := phase(st)
	Street.step(game, st, delta, mode)
	for part in PARTS.values():
		part.step(game, st, delta, mode)
	Checkpoint.step(game, st, delta, mode)
	record(game, st)
	_sync_breach_gate(game, st)


static func record(game, st: Dictionary):
	for key in ["clinic", "rail", "crown"]:
		if st[key + "_done"] and not st.get(key + "_filed", false):
			st[key + "_filed"] = true
			if key == "crown":
				st.blackout = 0.
				var note: String = (
					{
						"remember":
						"The girl has come back for her father. The turnstile says their names aloud. Neither one turns to look. The clerk does, though. He has a name again too.",
						"forgive":
						"The clerk can't find the girl in the book. He can't find the fare either. He lifts the bar for her and her father, then props it up with the empty book.",
						"hold":
						"The girl has come back for her father. The clerk waves them through. A little disc of paper slips from my sleeve. Two fares, it says. Payable to me."
					}
					. get(st.get("crown_choice", ""), "The turnstile stands open.")
				)
				game._story_event(
					"parish_home", "NIGHT SERVICE", note, "CHAPTER IX COMPLETE   •   THE BREACH GATE IS OPEN"
				)
			game._on_checkpoint_reached(
				"parish_" + key, "House of Accounts" if key == "crown" else "Parish seals"
			)
			game._objective()


static func interact(game, use := false) -> String:
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.position
	var phone := Windows.interact(game, st, p, use)
	if not phone.is_empty():
		return phone
	if p.distance_to(EXIT) < 2.4:
		if use:
			game.story_director.request_transition("to_reach_lift")
		return "[ E ] NIGHT LIFT TO THE GREY REACH"
	if p.distance_to(BREACH_EXIT) < BREACH_REACH:
		if not st.crown_done:
			return "THE BREACH   •   SEALED UNTIL THE CROWN IS SETTLED"
		if game.narrative.is_speaking():
			return "THE BREACH   •   LET THEM FINISH"
		if use:
			game.story_director.request_transition("to_breach")
		return "[ E ] THE BREACH   •   OUT ONTO THE CITY WALL"
	if p.distance_to(CACHE) < 2.1 and not st.get("cache", false):
		if phase(st) == "live":
			return "TOLL BOX   •   CUT THE PINK STREET GRID"
		if use:
			st.cache = true
			(
				game
				. _story_event(
					"parish_cache",
					"THE FREE LIST",
					"The children keep a book of guards who look the other way. My father’s name is on every page. I used to think he worked nights for the money.",
					"SECRET   •   HEALTH RESTORED"
				)
			)
			preload("res://scripts/supplies.gd").restore(game, true, false)
			game.level_root.get_meta("parish").box.hide()
		return "[ E ] OPEN THE UNPOWERED TOLL BOX"
	for key in ["clinic", "rail", "crown", "keyhole"]:
		var answer: String = PARTS[key].interact(game, use)
		if not answer.is_empty():
			if use:
				record(game, st)
			return answer
	var papers: String = Checkpoint.interact(game, use)
	if not papers.is_empty():
		return papers
	return PARTS.count.interact(game, use)


static func guide(game, st: Dictionary) -> Dictionary:
	if st.crown_done:
		var at: Vector3 = game.player.position
		var way := BREACH_EXIT
		if at.y > .6 and at.z < -30:
			way = Vector3(0, 0, -30) if absf(at.x) < 9 else Vector3(signf(at.x) * 18.5, 0, -29.5)
		elif at.x > -17 and at.z < -26:
			way = Vector3(-21, 0, -28.5)
		return {"text": "THE BREACH   •   NORTH WALL GATE", "target": way}
	var p: Vector3 = game.player.position
	if not st.clinic_done and not st.rail_done and absf(p.x) < 5 and p.z > 11:
		return {"text": "CLINIC WEST   •   SKYRAIL EAST", "target": Vector3(0, 0, 1)}
	var key: String = (
		"crown"
		if st.clinic_done and st.rail_done
		else "rail" if st.clinic_done or (p.x > 0 and not st.rail_done) else "clinic"
	)
	# Once the ward is down, an optional teller conversation must not
	# take priority over the timed route through the sanctum.
	if key == "crown" and float(st.get("crown_blackout", 0)) > 0:
		var crown = PARTS.crown
		if st.get("crown_open", false):
			return {"text": "DECIDE THE LEASES", "target": crown.HOLD_USE}
		return {"text": "SET BOTH SEALS IN THE RELIQUARY", "target": crown.RELIQ_USE}
	if key == "rail" and phase(st) == "blackout" and game.player.position.x > 19:
		return {"text": "CLAMPS DOWN   •   TAKE TRANSIT SEAL", "target": PARTS.rail.SEAL_POS}
	return PARTS[key].guide(st)


static func status(game) -> String:
	var st: Dictionary = game._state()
	var key := Controls.key_with_pad(game.settings, "word")
	var info: String = "PINK MAINS / FOES" if st.recharge <= 0 else "RESET %ds" % ceili(st.recharge)
	if float(st.get("clinic_alarm", 0)) > .04:
		info = "SUSPICION %d%%" % ceili(st.clinic_alarm * 100)
	elif float(st.get("crown_blackout", 0)) > 0:
		info = "BANK DARK %ds" % ceili(st.crown_blackout)
	elif phase(st) == "blackout":
		info = "STREET DARK %ds" % ceili(st.blackout)
	elif st.crown_done:
		info = "FREE PASSAGE"
	return "[ %s ] SPLICE   •   %s" % [key, info]


static func jam(enemy, secs: float):
	enemy.set_meta("pending", "")
	enemy.set_meta("windup", 0.)
	enemy.set_meta("stagger", maxf(secs, enemy.get_meta("stagger", 0.)))
	enemy.get_meta("warning").hide()


static func splice(game):
	var st: Dictionary = game._state()
	if st.recharge > 0:
		return
	var eye: Vector3 = game.camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(
		eye, eye - game.camera.global_basis.z * 30, L.LAYER_WORLD | L.LAYER_ENEMY
	)
	var hit: Dictionary = game.camera.get_world_3d().direct_space_state.intersect_ray(ray)
	var success := false
	if not hit.is_empty():
		var obj: Node3D = hit.collider
		if obj.is_in_group("parish_mains") and phase(st) == "live":
			st.blackout = 16.
			game._message(
				"GRID DOWN" if st.get("cache", false) else "GRID DOWN   •   GLASS WALK BOX UNLOCKED", 3
			)
			success = true
		elif obj is CharacterBody3D and obj in game.enemies and not obj.get_meta("boss", false):
			jam(obj, 3.)
			game._message("SIGNAL CUT", 1)
			success = true
		else:
			for part in PARTS.values():
				if part.has_method("splice") and part.splice(game, hit.position):
					success = true
					break
	if success:
		game._sound("iron_release", .8)
		st.recharge = 4.
		Street.arc(game, hit.position)
	else:
		game._message("AIM AT A PINK MAIN, MACHINE OR FOE", 1.6)
