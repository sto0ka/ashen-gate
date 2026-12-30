extends RefCounted

const Controls = preload("res://scripts/controls.gd")

const L = preload("res://scripts/level_builder.gd")
const Sign = preload("res://scripts/chapters/hollow_skyline.gd")
const Signs = preload("res://scripts/signs.gd")
const Procession = preload("res://scripts/chapters/reach_procession.gd")
const Field = preload("res://scripts/chapters/reach_field.gd")
const Terrain = preload("res://scripts/chapters/reach_terrain.gd")
const EchoCall = preload("res://scripts/chapters/reach_echo_call.gd")
const PARTS = {
	"pump": preload("res://scripts/chapters/reach_pump.gd"),
	"vista": preload("res://scripts/chapters/reach_vista.gd"),
	"station": preload("res://scripts/chapters/reach_station.gd"),
}
const EXIT := Vector3(0, 0, 52)
const LIFT := Vector3(6, 0, 45)
const FIRE := Vector3(-3, 0, 40)
# Roof centres and open sides of shelters. A roof check decides when the
# player is safe, even if they choose a different building.
const SHELTERS: Array[Vector3] = [
	Vector3(-2, 0, 41),
	Vector3(5, 0, 4),
	Vector3(-29, 0, 24),
	Vector3(31, 0, 29),
	Vector3(-32, 0, -28),
	Vector3(21.5, 0, 5.6),
	Vector3(41.6, 0, 2),
	Vector3(41.6, 0, -9),
	Vector3(0, 0, -44),
	Vector3(6, 0, -53),
	Vector3(-7, 0, -52),
]
const CYCLE := 80.0
const WARNING := 62.0
const STORM := 72.0


static func default_state() -> Dictionary:
	return {
		"weather": 0.0,
		"coil_done": false,
		"reed_done": false,
		"station_done": false,
		"reach_home": false,
		"caller_test": "",
		"quiet": []
	}


static func build(game, st: Dictionary):
	var root: Node3D = game.level_root
	var r: Dictionary = {
		"phase": phase(st),
		"cover": true,
		"tick": 0.0,
		"hit": 0.0,
		"clock": 0.0,
	}
	root.set_meta("reach", r)
	preload("res://scripts/depth/knock.gd").low_door(game, root)
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = Vector3(0, .08, 47)
	game.story_director.register_arrival("from_relay", marker)
	var door := L.add_transition_zone(
		root, Transform3D(Basis(), EXIT + Vector3.UP * 1.5), Vector3(5, 3, 1), "to_junction"
	)
	game.story_director.register_transition(
		door,
		door.get_meta("aperture"),
		{
			"id": "to_junction",
			"destination": "ch7_relay",
			"label": "THE LONG RELAY",
			"arrival_id": "from_reach",
			"safe_return_id": "from_relay",
			"direction_local": Vector3.BACK
		}
	)
	var landing := Marker3D.new()
	root.add_child(landing)
	landing.position = LIFT + Vector3(-1.7, .08, 0)
	landing.rotation.y = PI * .5
	game.story_director.register_arrival("from_glass", landing)
	var lift := L.add_transition_zone(
		root, Transform3D(Basis(), LIFT + Vector3(.6, 1.5, 0)), Vector3(.5, 3, 2.5), "to_glass"
	)
	game.story_director.register_transition(
		lift,
		lift.get_meta("aperture"),
		{
			"id": "to_glass",
			"label": "THE GLASS PARISH",
			"destination": "ch9_glass",
			"arrival_id": "from_reach",
			"safe_return_id": "from_glass",
			"direction_local": Vector3.RIGHT,
			"is_open": func() -> bool: return st.reach_home,
			"hears_out": true
		}
	)
	for side in [-1, 1]:
		L.box(root, "guide_rail", LIFT + Vector3(.865, 5, side * 1.38), Vector3(.18, 10, .23), game.mats.brass)
	L.box(root, "lift_gate", LIFT + Vector3(.94, 1.6, 0), Vector3(.24, 3.2, 2.8), game.mats.iron)
	L.box(root, "call_plate", LIFT + Vector3(.76, 1.2, 0), Vector3(.17, .5, .28), game.mats.brass)
	game._light(LIFT + Vector3(-.42, 2, 0), Color("ff59af"), 2.4, 5)
	r.lift = Sign.sign(root, LIFT + Vector3(0.75, 2.46, 0), "NIGHT LIFT   •   SIGN LOG FIRST")
	Signs.board(
		r.lift,
		-PI * 0.5,
		game.mats,
		{"mat": game.mats.iron, "room": "NIGHT LIFT   •   SIGN LOG FIRST"}
	)
	if st.reach_home:
		r.lift.text = "NIGHT LIFT   •   GLASS PARISH"
	var env: Environment = game.world_env
	env.ambient_light_color = Color("c6d4cc")
	env.fog_light_color = Color("879689")
	env.fog_density = .009
	env.volumetric_fog_density = .009
	env.volumetric_fog_albedo = Color("98acac")
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("zenith", Color("263d49"))
	sky.set_shader_parameter("horizon", Color("daa875"))
	Terrain.build(game, root, r)
	Field.build(game, root, st, r)
	for part in PARTS.values():
		part.build(game, root, st)
	EchoCall.build(game, root, st)
	if not "reach_arrival" in game.story_flags:
		(
			game
			. _story_event(
				"reach_arrival",
				"THE GREY REACH",
				"The city put its sick bells out here to die. A wire runs from the last working aerial to the night line. This morning it tapped out a list of addresses. The first was my old shop.",
				"FIND THE WATCH FIRE"
			)
		)
		(
			game
			. narrative
			. say(
				"SERAPHINA",
				"Stay near a roof when the sky starts ticking. And listen. The wires out here were cut seven years ago.",
				6,
				Color("f1cd96")
			)
		)


static func phase(st: Dictionary) -> String:
	if st.station_done:
		return "calm"
	if st.weather >= STORM:
		return "storm"
	if st.weather >= WARNING:
		return "warning"
	return "calm"


static func covered(game) -> bool:
	var p: Vector3 = game.player.global_position + Vector3.UP * 1.45
	var query := PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * 26, L.LAYER_WORLD)
	return not game.player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


static func step(game, st: Dictionary, delta: float):
	var r: Dictionary = game.level_root.get_meta("reach")
	r.clock += delta
	var before := [st.coil_done, st.reed_done, st.station_done]
	if not st.station_done:
		st.weather = fposmod(float(st.weather) + delta, CYCLE)
	var sky := phase(st)
	if sky != r.phase:
		r.phase = sky
		if sky == "warning":
			game._sound("bell", .69)
			game._message("WIRE STORM   •   TAKE COVER UNDER A ROOF", 4)
		elif sky == "storm":
			game._sound("bell_crack", .7)
		else:
			game._sound("iron_release", .74)
	r.tick -= delta
	if r.tick <= 0:
		r.tick = .14
		r.cover = covered(game)
	r.hit = maxf(0, r.hit - delta)
	if sky == "storm" and not r.cover and r.hit <= 0:
		r.hit = 1.25
		if game.hp > 8:
			game._hurt(mini(8, game.hp - 8), game.player.position + Vector3.UP, Color("a9cff7"))
	var env: Environment = game.world_env
	env.fog_density = move_toward(
		env.fog_density, .026 if sky == "storm" else .013 if sky == "warning" else .009, delta * .014
	)
	Field.step(game, st, r, delta, sky)
	for part in PARTS.values():
		part.step(game, st, delta, sky)
	EchoCall.step(game, st, delta, sky)
	# The same words come out of the wreck, if anybody is close enough to hear.
	if not st.coil_done and not st.station_done and not st.get("wreck_voice", false) \
			and game.player.position.distance_to(Field.COIL) < 14 and not game.narrative.is_busy():
		st["wreck_voice"] = true
		game._sound_at("iron_release", Field.COIL, 1.55)
		game.narrative.say("STRAY WIRE", EchoCall.DISTRESS_LINE, 4.6, EchoCall.STRAY_COL)
	var after := [st.coil_done, st.reed_done, st.station_done]
	if before != after:
		checkpoint(game, st)
	Procession.step(game, st, r, delta)


static func checkpoint(game, st: Dictionary):
	var id := (
		"transmit"
		if st.station_done
		else "both" if st.coil_done and st.reed_done else "coil" if st.coil_done else "reed"
	)
	game._on_checkpoint_reached("reach_" + id, "Listening Station" if st.station_done else "Signal parts")
	game._objective()


static func interact(game, use := false) -> String:
	var p: Vector3 = game.player.position
	var st: Dictionary = game._state()
	if st.reach_home and p.distance_to(LIFT) < 2.3:
		if game.narrative.is_speaking():
			return "THE NIGHT LIFT   •   LET THEM FINISH"
		if use:
			game.story_director.request_transition("to_glass")
		return "[ E ] RIDE TO THE GLASS PARISH"
	if p.distance_to(EXIT) < 2.35:
		if use:
			game.story_director.request_transition("to_junction")
		return "[ E ] DESCEND TO THE LONG RELAY"
	if p.distance_to(FIRE) < 2.5:
		if st.station_done:
			if st.reach_home:
				return "THE WATCH FIRE   •   LOG FILED"
			if game.narrative.is_speaking():
				return "THE WATCH FIRE   •   LET THEM FINISH"
			if use:
				finish(game, st)
			return "[ E ] SIGN THE WATCH LOG"
		if use:
			st.briefed = true
			game._sound("page", 1.0, -17.0)
			(
				game
				. _story_event(
					"reach_note",
					"THE WATCH FIRE",
					"Hild left me her iron buttons. Throw one through the shimmer to quiet a fold. It draws the blind ones, too. The west mail wreck has a copper coil. The east pumps have a reed. Take both north to the listening station. There is no right order.",
					"COIL WEST   •   REED EAST"
				)
			)
			(
				game
				. narrative
				. say(
					"HILD • FIELD NOTE",
					"I used to count the men back in. Now I count the coats. Take a handful of buttons. See what the air does to them.",
					5,
					Color("ebbd84")
				)
			)
			game._objective()
		return "[ E ] READ HILD’S FIELD NOTE"
	var result := Field.interact(game, st, use)
	if result != "":
		return result
	for key in ["pump", "station"]:
		var was := [st.reed_done, st.station_done]
		result = PARTS[key].interact(game, use)
		if use and was != [st.reed_done, st.station_done]:
			checkpoint(game, st)
		if result != "":
			return result
	return EchoCall.interact(game, use)


static func finish(game, st: Dictionary):
	st.reach_home = true
	game.level_root.get_meta("reach").lift.text = "NIGHT LIFT   •   GLASS PARISH"
	var open: bool = st.get("station_choice", "") == "open"
	var note := (
		"A procession of lights across the flats. By dawn someone had started charging for the crossing. By noon the children had made a second path around him."
		if open
		else "Only the lamps we asked for came back. At the fire a stranger offered me his wedding ring for the frequency. I made him tea. I never told him."
	)
	if st.get("dynamo", false):
		note += " The wreck lamp was still burning."
	if st.get("badge", false):
		note += " I put Hild’s badge on the peg. The coat beneath it was warm."
	note += " A boy off the Parish lift asked which one I was. He had already met me twice this week."
	game._story_event("reach_home", "THE WATCH LOG", note, "CHAPTER VIII COMPLETE   •   THE GREY REACH")
	if str(game.level_states.get("ch5_orchard", {}).get("heart_choice", "")) == "caelen":
		game.narrative.say("ILSE", "He's signed the log. The lift's lit, love. He's going down to see who's been wearing his face.", 4.6, Color("e6d5ff"))
	else:
		game.narrative.say("CAELEN", "The log's signed. The lift's lit. Let's see who's been down there wearing my face.", 4.4, Color("c8dcff"))
	game._on_checkpoint_reached("reach_home", "Grey Reach")


static func guide(game, st: Dictionary) -> Dictionary:
	var p: Vector3 = game.player.position
	if st.reach_home:
		if not game.level_states.get("ch9_glass", {}).get("crown_done", false):
			return {"text": "RIDE THE NIGHT LIFT", "target": LIFT}
		return {"text": "DESCEND TO THE RELAY", "target": EXIT}
	if st.station_done:
		return {"text": "RETURN TO THE WATCH FIRE", "target": FIRE}
	if phase(st) != "calm" and not game.level_root.get_meta("reach").cover:
		var nearest := SHELTERS[0]
		for roof in SHELTERS:
			if p.distance_squared_to(roof) < p.distance_squared_to(nearest):
				nearest = roof
		return {"text": "WIRE STORM   •   GET UNDER A ROOF", "target": nearest}
	if st.coil_done and st.reed_done:
		return PARTS.station.guide(st)
	if not st.get("briefed", false) and p.z > 33 and not st.coil_done and not st.reed_done:
		return {"text": "READ THE NOTE AT THE WATCH FIRE", "target": FIRE}
	if not st.reed_done and (st.coil_done or p.x > 6):
		return PARTS.pump.guide(st)
	return {"text": "WEST WRECK   •   FIND THE COIL", "target": Field.COIL}


static func status(game) -> String:
	var st: Dictionary = game._state()
	var r: Dictionary = game.level_root.get_meta("reach")
	if st.station_done:
		return "THE WIRE IS STILL"
	if r.phase != "calm":
		return (
			("WIRE STORM   •   %ds LEFT   •   %s" if r.phase == "storm" else "WIRE STORM IN %ds   •   %s")
			% [
				ceili((CYCLE if r.phase == "storm" else STORM) - st.weather),
				"SHELTERED" if r.cover else "TAKE COVER"
			]
		)
	return (
		"[ %s ] THROW IRON   •   %s"
		% [
			Controls.key_with_pad(game.settings, "word"),
			"FIELD NEAR" if r.get("near", false) else "CLEAR"
		]
	)


static func probe(game):
	Field.probe(game, game._state(), game.level_root.get_meta("reach"))
