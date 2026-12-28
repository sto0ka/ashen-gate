extends RefCounted

const L = preload("res://scripts/level_builder.gd")
const Sign = preload("res://scripts/chapters/hollow_skyline.gd")
const Signs = preload("res://scripts/signs.gd")
# Each car has a local -Z track. The second line turns west, back to Junction.
const LINES := [
	{
		"key": "mail",
		"start": Vector3(0, 0, 74),
		"end": Vector3(0, 0, 59),
		"seconds": 6.25,
		"from": "REGISTER",
		"to": "JUNCTION"
	},
	{
		"key": "relief",
		"start": Vector3(43, 0, 52),
		"end": Vector3(9, 0, 52),
		"seconds": 9.375,
		"from": "OUTFALL",
		"to": "JUNCTION"
	}
]


static func build(game, root: Node3D, st: Dictionary, r: Dictionary):
	r.cars = []
	var m: Dictionary = game.mats
	for config in LINES:
		var car := Node3D.new()
		car.name = config.key + "_tram"
		root.add_child(car)
		var track := Node3D.new()
		root.add_child(track)
		track.position = config.start
		if config.key == "relief":
			track.rotation.y = PI * .5
		car.rotation.y = track.rotation.y
		var length: float = config.start.distance_to(config.end)
		var rt := {"car": car, "track": track, "config": config, "ends": [], "barriers": [], "beat": -1}
		r.cars.append(rt)
		# Extend a recovery grate under both stops and the whole span.
		L.slab(track, "service_net", Rect2(-3.4, -length - 3, 6.8, length + 6), -3.4, m.iron)
		L.slab(car, "carriage", Rect2(-2.75, -3, 5.5, 6), 0, m.timber, .32)
		var planks: Array[Transform3D] = []
		for i in 13:
			planks.append(Transform3D(Basis.from_scale(Vector3(5.3, .024, .029)), Vector3(0, .012, -2.82 + i * .47)))
		L.instances(car, "car_planks", BoxMesh.new(), m.brass, planks).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for side in [-1, 1]:
			L.box(
				track,
				"cable",
				Vector3(side * 1.85, -.48, -length * .5),
				Vector3(.16, .17, length + 6),
				m.brass,
				false
			)
			L.box(
				track,
				"wire",
				Vector3(side * 1.1, 4.7, -length * .5),
				Vector3(.065, .065, length + 6),
				m.iron,
				false
			)
			L.box(car, "skirt", Vector3(side * 2.68, .36, 0), Vector3(.16, .72, 6), m.timber)
			L.box(car, "handrail", Vector3(side * 2.68, 1.12, 0), Vector3(.1, .12, 6), m.brass)
			L.box(car, "bench", Vector3(side * 2.32, .32, 0), Vector3(.62, .55, 3.8), m.timber)
			L.box(car, "eaves", Vector3(side * 2.68, 3.45, 0), Vector3(.16, .32, 6.1), m.brass, false)
			for z in [-2.88, 0, 2.88]:
				L.cylinder(car, "stanchion", Vector3(side * 2.66, 1.73, z), .095, 3.46, m.brass, true, 8)
				L.box(car, "diagonal", Vector3(side * 2.66, .9, z + .42 * signf(-z)), Vector3(.08, .08, 1.06), m.brass, false).rotation.x = (
					signf(z) * .51
				)
			for z in [-2.8, 2.8]:
				L.box(car, "bracket", Vector3(side * 2.32, 3.02, z), Vector3(.91, .14, .12), m.brass, false).rotation.z = (
					side * .81
				)
				L.cylinder(car, "wheels", Vector3(side * 1.85, -.29, z), .33, .24, m.iron).rotation.z = (
					PI * .5
				)
		for i in range(-3, 4):
			L.box(car, "roof", Vector3(i * .8, 3.92 - i * i * .045, 0), Vector3(.83, .1, 6.18), m.timber, false).rotation.z = (
				-i * .105
			)
		for z in [-2.74, 2.74]:
			L.box(car, "headstock", Vector3(0, 3.43, z), Vector3(5.4, .32, .23), m.iron, false)
			L.cylinder(car, "dome", Vector3(0, 3.15, z), .22, .34, r.lit)
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(0, 2.9, z)
			lamp.light_color = Color("ffbe77")
			lamp.light_energy = 1.7
			lamp.omni_range = 5
			car.add_child(lamp)
		for i in 2:
			var end_z := 2.91 if i == 0 else -2.91
			var door := L.box(car, "travel_rail", Vector3(0, .61, end_z), Vector3(5.4, 1.22, .12), m.iron)
			L.box(door, "stripe", Vector3(0, .61, 0), Vector3(5.45, .065, .15), m.brass, false)
			rt.ends.append(door)
			var limit := 3.14 if i == 0 else -length - 3.14
			var barrier := L.box(
				track, "stop_rail", Vector3(0, .75, limit), Vector3(7.96, 1.5, .19), m.timber
			)
			L.box(barrier, "stop_stripe", Vector3(0, .76, 0), Vector3(7.96, .05, .2), m.brass, false)
			rt.barriers.append(barrier)
		var tr_iron: Array[Transform3D] = []
		var tr_brass: Array[Transform3D] = []
		var tr_gantry: Array[Transform3D] = []
		var tr_pilot: Array[Transform3D] = []
		for i in range(0, int(length) + 5, 5):
			var z := 2.0 - i
			tr_iron.append(Transform3D(Basis.from_scale(Vector3(7, .24, .42)), Vector3(0, -.7, z)))
			for side in [-1, 1]:
				var gx: float = float(side) * 3.5
				tr_gantry.append(Transform3D(Basis.from_scale(Vector3(.36, 8.8, .36)), Vector3(gx, .8, z)))
				# Framed brass & iron gantry lantern (replaces bare glowing pilot box).
				tr_brass.append(Transform3D(Basis.from_scale(Vector3(.46, .08, .46)), Vector3(gx, 1.72, z)))
				tr_brass.append(Transform3D(Basis.from_scale(Vector3(.46, .08, .46)), Vector3(gx, 1.28, z)))
				for cx: float in [-.19, .19]:
					for cz: float in [-.19, .19]:
						tr_iron.append(Transform3D(Basis.from_scale(Vector3(.045, .42, .045)), Vector3(gx + cx, 1.5, z + cz)))
				tr_pilot.append(Transform3D(Basis.from_scale(Vector3(.30, .36, .30)), Vector3(gx, 1.5, z)))
			tr_iron.append(Transform3D(Basis.from_scale(Vector3(7.6, .26, .32)), Vector3(0, 5.2, z)))
		var tbox := BoxMesh.new()
		var tcyl := CylinderMesh.new()
		tcyl.top_radius = 0.5
		tcyl.bottom_radius = 0.5
		tcyl.height = 1.0
		tcyl.radial_segments = 8
		L.instances(track, "track_iron", tbox, m.iron, tr_iron).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		L.instances(track, "track_brass", tbox, m.brass, tr_brass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		L.instances(track, "track_gantries", tcyl, m.iron, tr_gantry).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		L.instances(track, "track_pilots", tcyl, r.lit, tr_pilot).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rt.board = Sign.sign(car, Vector3(0, 2.68, -2.74), "")
		Signs.board(
			rt.board,
			0.0,
			m,
			{"hand": "plain", "mat": m.iron, "chain": 0.65, "room": "IN TRANSIT"}
		)
		_sync(rt, st)


static func _sync(rt: Dictionary, st: Dictionary):
	var cfg: Dictionary = rt.config
	var position: float = st[cfg.key]
	var moving: bool = st[cfg.key + "_dir"] != 0
	rt.car.position = cfg.start.lerp(cfg.end, smoothstep(0, 1, position))
	for i in 2:
		var locked: bool = moving or position != i or (cfg.key == "relief" and not st.line_done)
		for panel in [rt.ends[i], rt.barriers[i]]:
			panel.visible = locked
			panel.collision_layer = 1 if locked else 0
	rt.board.text = "IN TRANSIT" if moving else cfg.to if position == 0 else cfg.from


static func interact(game, st: Dictionary, r: Dictionary, use: bool) -> String:
	var p: Vector3 = game.player.position
	for rt in r.cars:
		var cfg: Dictionary = rt.config
		var key: String = cfg.key
		var pos: Vector3 = rt.car.to_local(p)
		if absf(pos.y) > 1.9 or absf(pos.x) > 2.55:
			continue
		var side := int(st[key])
		var aboard: bool = absf(pos.z) < 2.33
		var wait_side: float = rt.track.to_local(p).z
		var call_side := 0 if wait_side > 3 else 1
		var at_stop: bool = (
			absf(wait_side - (4.0 if call_side == 0 else -cfg.start.distance_to(cfg.end) - 4.0)) < 1.45
		)
		if not aboard and not at_stop:
			continue
		if key == "relief" and not st.line_done:
			return "OUTFALL CLOSED   •   NO RETURN SIGNAL"
		if st[key + "_dir"] != 0:
			return "IN TRANSIT"
		if not aboard and side == call_side:
			return ""
		if use:
			st[key + "_dir"] = 1 if side == 0 else -1
			game._sound_at("bell", rt.car.position, 1.38)
			_sync(rt, st)
		if not aboard:
			return "[ E ] CALL THE MAIL CAR"
		return "[ E ] RIDE TO " + (cfg.to if side == 0 else cfg.from)
	return ""


static func step(game, st: Dictionary, r: Dictionary, delta: float):
	for rt in r.cars:
		var cfg: Dictionary = rt.config
		var key: String = cfg.key
		var direction := int(st[key + "_dir"])
		if direction == 0:
			continue
		var old: Vector3 = rt.car.position
		var local: Vector3 = rt.car.to_local(game.player.position)
		var aboard: bool = absf(local.x) < 2.8 and absf(local.z) < 3 and local.y >= -.2 and local.y < 3.45
		st[key] = clampf(float(st[key]) + direction * delta / cfg.seconds, 0, 1)
		var arrived: bool = st[key] == 0 or st[key] == 1
		if arrived:
			st[key + "_dir"] = 0
		_sync(rt, st)
		# Translate only the carriage displacement. Looking, walking, and jumping stay live.
		if aboard:
			game.player.position += rt.car.position - old
		var beat := int(float(st[key]) * cfg.seconds / .625)
		if beat != rt.beat:
			rt.beat = beat
			game._sound_at("step", rt.car.position, .71 if beat % 2 == 0 else .88)
		if arrived:
			game._sound_at("iron_release", rt.car.position, .93)
			if aboard and direction > 0:
				if key == "mail" and not st.get("on_shift", false):
					st.on_shift = true
					game._on_checkpoint_reached("relay_junction", "Junction")
				if key == "relief":
					finish(game, st)


static func finish(game, st: Dictionary):
	if st.get("relay_home", false):
		return
	st.relay_home = true
	(
		game
		. _story_event(
			"relay_home",
			"THE LONG RELAY",
			"On the way back, a woman asked if we could send her a window. She'd forgotten what rain looked like. Someone in Dispatch began to draw one.",
			"CHAPTER VII COMPLETE   •   TAKE THE SURFACE LADDER"
		)
	)
	game._on_checkpoint_reached("relay_home", "The Long Relay")
