extends RefCounted

const L = preload("res://scripts/level_builder.gd")
const Sign = preload("res://scripts/chapters/hollow_skyline.gd")
const Signs = preload("res://scripts/signs.gd")
const Station = preload("res://scripts/chapters/relay_station.gd")
const Tram = preload("res://scripts/chapters/relay_tram.gd")
const PARTS = {
	"vista": preload("res://scripts/chapters/relay_vista.gd"),
	"shift": preload("res://scripts/chapters/relay_shift.gd"),
	"exchange": preload("res://scripts/chapters/relay_exchange.gd"),
	"line": preload("res://scripts/chapters/relay_line.gd"),
	"game": preload("res://scripts/chapters/relay_game.gd")
}
const SURFACE := Vector3(4.65, 0, 80)
const RETURN := Vector3(0, 0, 82.5)
const FIRST := Vector3(0, 0, 4)
const SECOND := Vector3(27, 0, -22)
const THIRD := Vector3(52, 0, 4)
const GATES := [
	["shift_done", FIRST, "PNEUMATIC EXCHANGE"],
	["exchange_done", SECOND, "THE LAST LINE"],
	["line_done", THIRD, "OUTFALL STATION"]
]


static func default_state() -> Dictionary:
	var state := {
		"mail": 0.0,
		"mail_dir": 0,
		"relief": 0.0,
		"relief_dir": 0,
		"drill_taught": false,
		"drill_helped": false,
		"shift_done": false,
		"exchange_done": false,
		"line_done": false,
		"nell_saved": false,
		"relay_home": false
	}
	state.merge(PARTS.game.default_state())
	return state


static func build(game, st: Dictionary):
	var root: Node3D = game.level_root
	var r := {"gates": [], "alarm": 0.0}
	root.set_meta("relay", r)
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = Vector3(0, .08, 80)
	game.story_director.register_arrival("from_garden", marker)
	var door := L.add_transition_zone(
		root, Transform3D(Basis(), RETURN + Vector3.UP * 1.5), Vector3(5.2, 3, 1.1), "to_garden"
	)
	game.story_director.register_transition(
		door,
		door.get_meta("aperture"),
		{
			"id": "to_garden",
			"destination": "ch6_register",
			"label": "THE REGISTER",
			"arrival_id": "from_relay",
			"safe_return_id": "from_garden",
			"direction_local": Vector3.BACK
		}
	)
	var landing := Marker3D.new()
	root.add_child(landing)
	landing.position = SURFACE + Vector3(-1.5, .08, 0)
	landing.rotation.y = PI * .5
	game.story_director.register_arrival("from_reach", landing)
	var hatch := L.add_transition_zone(
		root, Transform3D(Basis(), SURFACE + Vector3(.65, 1.5, 0)), Vector3(.5, 3, 2.5), "to_reach"
	)
	game.story_director.register_transition(
		hatch,
		hatch.get_meta("aperture"),
		{
			"id": "to_reach",
			"label": "THE GREY REACH",
			"destination": "ch8_reach",
			"arrival_id": "from_relay",
			"safe_return_id": "from_reach",
			"direction_local": Vector3.RIGHT,
			"is_open": func() -> bool: return st.relay_home,
			"hears_out": true
		}
	)
	for side in [-1, 1]:
		L.cylinder(root, "ladder", SURFACE + Vector3(.64, 3, side * .73), .074, 6, game.mats.brass)
	var rung_frames: Array[Transform3D] = []
	for i in 15:
		rung_frames.append(Transform3D(Basis.from_scale(Vector3(.13, .11, 1.46)), SURFACE + Vector3(.64, i * .4 + .15, 0)))
	L.instances(root, "surface_ladder_rungs", BoxMesh.new(), game.mats.iron, rung_frames).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.surface = Sign.sign(
		root, SURFACE + Vector3(0.51, 2.82, 0), "↑  GREY REACH" if st.relay_home else "↑  SURFACE CLOSED"
	)
	Signs.board(
		r.surface,
		-PI * 0.5,
		game.mats,
		{"hand": "plain", "mat": game.mats.iron, "room": "↑  SURFACE CLOSED"}
	)
	var env: Environment = game.world_env
	env.ambient_light_color = Color("a8cbd4")
	env.fog_density = .009
	env.fog_light_color = Color("315961")
	env.volumetric_fog_albedo = Color("487880")
	env.volumetric_fog_density = .011
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("zenith", Color("071627"))
	sky.set_shader_parameter("horizon", Color("d48751"))
	Station.build(game, root, st, r)
	preload("res://scripts/chapters/found_places.gd").relay(game, root)
	Station.work_lights(game, root, r)
	preload("res://scripts/chapters/told_things.gd").line_plan(root, Vector3(-2.75, 1.85, 70.5), game.mats)
	Tram.build(game, root, st, r)
	for part in PARTS.values():
		part.build(game, root, st)
	preload("res://scripts/chapters/relay_dressing.gd").build(game, root, st, r)
	for i in GATES.size():
		var spec: Array = GATES[i]
		var frame := Node3D.new()
		root.add_child(frame)
		frame.position = spec[1]
		if i == 1:
			frame.rotation.y = -PI * .5
		# The last line has its own animated gate and control panel.
		var leaf: StaticBody3D
		if i != 2:
			leaf = L.box(frame, "bulkhead", Vector3(0, 3, 0), Vector3(8, 6, .44), r.paint)
			for x in range(-3, 4):
				L.box(leaf, "brace", Vector3(x, 0, 0), Vector3(.12, 6, .58), game.mats.brass, false)
		for side in [-1, 1]:
			L.box(frame, "runner", Vector3(side * 3.78, 3, 0), Vector3(.43, 6.8, .85), game.mats.iron)
		L.box(frame, "signal_housing", Vector3(0, 4.14, 0), Vector3(4.2, .24, .72), game.mats.iron, false)
		var light := L.cylinder(frame, "signal", Vector3(0, 3.94, 0), .13, 3.85, r.lit, false, 10)
		light.rotation.z = PI * .5
		var gate_sign := Sign.sign(frame, Vector3(0, 3.53, .39), spec[2])
		Signs.board(
			gate_sign,
			PI if i == 2 else 0.0,
			game.mats,
			{"hand": "plain", "mat": game.mats.iron, "both": true, "chain": 0.55}
		)
		var open: bool = st[spec[0]]
		r.gates.append({"leaf": leaf, "light": light, "open": open})
		if open:
			if leaf:
				leaf.position.y = 9
				leaf.collision_layer = 0
			light.get_child(0).material_override = r.jade
	if "relay_arrival" not in game.story_flags:
		(
			game
			. _story_event(
				"relay_arrival",
				"THE LONG RELAY",
				"The city's mail still runs. There are three stations on the brass plan. Register, Junction, Outfall. Someone has scratched the word BELOW into the space where the line ends.",
				"BOARD THE MAIL CAR"
			)
		)
		(
			game
			. narrative
			. say(
				"SERAPHINA",
				"The warrant's gone. But someone is still answering the call. Take the mail car. Follow the tubes.",
				6,
				Color("ffdaaa")
			)
		)


static func step(game, st: Dictionary, delta: float):
	var r: Dictionary = game.level_root.get_meta("relay")
	var p: Vector3 = game.player.position
	if p.y < -3.1 and p.z > 38:
		var index := 1 if p.x > 5 else 0
		if index == 1 and not st.line_done:
			game.player.position = Vector3(3, .08, 52)
		else:
			game.player.position = r.cars[index].car.position + Vector3.UP * .08
		game._reset_arrival_motion()
		game._message("CAUGHT IN THE MAIL NET", 1.6)
	Tram.step(game, st, r, delta)
	if st.relay_home:
		r.surface.text = "↑  GREY REACH"
	Station.step(game, r, delta)
	for key in PARTS:
		if key == "line" and not st.exchange_done:
			continue
		if key == "exchange" and not st.shift_done:
			continue
		PARTS[key].step(game, st, delta)
	r.alarm = maxf(0, r.alarm - delta)
	for i in GATES.size():
		var gate: Dictionary = r.gates[i]
		var spec: Array = GATES[i]
		if not st[spec[0]]:
			continue
		if not gate.open:
			gate.open = true
			if spec[0] == "line_done":
				Tram._sync(r.cars[1], st)
			gate.light.get_child(0).material_override = r.jade
			game._sound_at("iron_release", spec[1])
			r.alarm = 11.0 if i == 0 else 0.0
			game._on_checkpoint_reached("relay_" + str(spec[0]), spec[2])
		if gate.leaf and gate.leaf.position.y < 9:
			gate.leaf.position.y = move_toward(gate.leaf.position.y, 9, delta * 3.5)
			if gate.leaf.position.y > 5.2:
				gate.leaf.collision_layer = 0
			if gate.leaf.position.y >= 9 and not bool(gate.get("settled", false)):
				gate["settled"] = true
				game._sound_at("iron_release", gate.leaf.global_position, 0.75)


static func interact(game, use := false) -> String:
	var p: Vector3 = game.player.position
	var r: Dictionary = game.level_root.get_meta("relay")
	var st: Dictionary = game._state()
	if st.relay_home and p.distance_to(SURFACE) < 2.3:
		if game.narrative.is_speaking():
			return "THE SURFACE STAIR   •   LET THEM FINISH"
		if use:
			game.story_director.request_transition("to_reach")
		return "[ E ] CLIMB TO THE GREY REACH"
	if p.distance_to(RETURN) < 2.15:
		if use:
			game.story_director.request_transition("to_garden")
		return "[ E ] RETURN TO THE REGISTER"
	var prompt := Tram.interact(game, st, r, use)
	if prompt != "":
		return prompt
	prompt = Station.interact(game, st, r, use)
	if prompt != "":
		return prompt
	for key in ["shift", "exchange", "line", "game"]:
		if key == "exchange" and not st.shift_done:
			continue
		if key == "line" and not st.exchange_done:
			continue
		prompt = PARTS[key].interact(game, use)
		if prompt != "":
			return prompt
	return ""


static func status(st: Dictionary) -> String:
	if st.relay_home:
		return "CHAPTER VII COMPLETE"
	if st.mail_dir or st.relief_dir:
		return "MAIL IN TRANSIT"
	if st.line_done:
		return "03   •   OUTFALL OPEN"
	if st.exchange_done:
		return "02   •   EAST LINE LIVE"
	if st.get("cascade", false) and not st.get("nell_lost", false) and not st.nell_saved:
		return "NELL   •   %ds OF AIR" % ceili(float(st.get("nell_air", 90)))
	if st.shift_done:
		return "01   •   PRESSURE FAULT"
	return "01   •   DAY SHIFT"


static func _ride(r: Dictionary, st: Dictionary, i: int, side: int) -> Dictionary:
	var cfg: Dictionary = Tram.LINES[i]
	var car: Node3D = r.cars[i].car
	if st[cfg.key + "_dir"] != 0:
		return {"text": "RIDE THE MAIL CAR", "target": car.position}
	if st[cfg.key] != side:
		var offset := (cfg.start as Vector3).direction_to(cfg.end) * 4
		return {
			"text": "CALL THE CAR TO THE PLATFORM",
			"target": cfg.start - offset if side == 0 else cfg.end + offset
		}
	return {"text": "BOARD FOR " + (cfg.to if side == 0 else cfg.from), "target": car.position}


static func guide(game, st: Dictionary) -> Dictionary:
	var p: Vector3 = game.player.position
	var r: Dictionary = game.level_root.get_meta("relay")
	if st.mail_dir or (p.z > 62 and p.x < 5 and not st.relay_home):
		return _ride(r, st, 0, 0)
	if st.relief_dir:
		return _ride(r, st, 1, 0)
	if st.relay_home:
		if p.z > 62:
			if not game.level_states.get("ch8_reach", {}).get("reach_home", false):
				return {"text": "CLIMB TO THE GREY REACH", "target": SURFACE}
			return {"text": "RETURN TO THE REGISTER", "target": RETURN}
		if p.x > 40 and p.z > 2:
			return _ride(r, st, 1, 0)
		return _ride(r, st, 0, 1)
	if not st.shift_done:
		if p.z > 38:
			return {"text": "CHECK IN AT DISPATCH", "target": Vector3(0, 0, 36)}
		return PARTS.shift.guide(st)
	if not st.exchange_done:
		if p.z > 2:
			return {"text": "NORTH   •   ENTER THE EXCHANGE", "target": FIRST}
		return PARTS.exchange.guide(st)
	if not st.line_done:
		if p.x < 30:
			return {"text": "TAKE THE EAST LINE", "target": SECOND}
		return PARTS.line.guide(st)
	if p.z < 4:
		return {"text": "SOUTH   •   OUTFALL STATION", "target": THIRD}
	return _ride(r, st, 1, 0)
