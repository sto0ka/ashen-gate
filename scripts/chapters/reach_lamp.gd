extends RefCounted

const L = preload("res://scripts/level_builder.gd")
const Station = preload("res://scripts/chapters/reach_station.gd")
const Sound = preload("res://scripts/physics_sandbox.gd")
const Bits = preload("res://scripts/small_things.gd")
const CRANK := Vector3(-30.9, 0, -3.35)
const SHOES := [Vector3(-39, 1.18, -12.75), Vector3(-39, 1.18, 5)]
const STROKE := 3.8  # Longer than the lifetime of the sound.


static func build(game, root: Node3D, st: Dictionary, r: Dictionary, coil: Vector3):
	var m: Dictionary = game.mats
	var post := coil + Vector3(-.5, 0, -.98)
	L.cylinder(root, "standard", post + Vector3.UP * 1.17, .11, 2.34, m.iron, true)
	L.cylinder(root, "foot", post + Vector3.UP * .23, .2, .46, m.copper)
	L.cylinder(root, "collar", post + Vector3.UP * 2.12, .17, .18, m.brass)
	L.cylinder(root, "sill", post + Vector3.UP * 2.3, .44, .12, m.iron)
	var centre := post + Vector3.UP * 2.75
	r.pane = L.cylinder(root, "landing_glass", centre, .36, .8, r.amber, false, 18).get_child(0)
	L.cone(root, "hood", post + Vector3.UP * 3.29, .55, .14, .3, m.copper)
	L.cylinder(root, "finial", post + Vector3.UP * 3.47, .09, .17, m.brass)
	r.landing = game._light(centre, Color("ffb85c"), 8, 8)

	var axle := CRANK + Vector3.UP * .88
	L.box(root, "dynamo", axle + Vector3(-.23, -.2, 0), Vector3(.38, 1.36, .52), m.iron)
	r.wheel = L.box(root, "shaft", axle, Vector3(.4, .14, .14), m.copper, false)
	var rim := MeshInstance3D.new()
	rim.mesh = TorusMesh.new()
	rim.mesh.inner_radius = .36
	rim.mesh.outer_radius = .45
	rim.rotation.z = PI / 2
	rim.material_override = m.brass
	r.wheel.add_child(rim)
	for i in 3:
		L.box(r.wheel, "spoke", Vector3.ZERO, Vector3(.07, .8, .06), m.copper, false).rotation.x = i * PI / 3
	L.cylinder(r.wheel, "grip", Vector3(.16, .32, 0), .061, .36, m.brass).rotation.z = PI / 2
	r.rocker = L.box(root, "rocker", axle + Vector3(-.23, .54, 0), Vector3(.18, .12, .83), m.brass, false)
	r.arrow = L.cone(r.rocker, "pointer", Vector3.BACK * .54, .14, 0, .28, r.blue)
	r.arrow.rotation.x = PI / 2
	r.rooted = Station._heart(game) == "ilse"
	r.beat = .75
	r.hammers = []
	r.pads = []
	for p: Vector3 in SHOES:
		L.cylinder(root, "socket", p - Vector3.UP * .69, .23, .98, m.iron, true)
		L.box(root, "shoe", p - Vector3.UP * .1, Vector3(.76, .2, .82), m.copper)
		L.box(root, "pivot", p + Vector3(0, -.5, -.68), Vector3(.24, 1.36, .24), m.iron, false)
		var arm := L.box(root, "pin", p + Vector3(0, .18, -.68), Vector3(.38, .16, .16), m.brass, false)
		L.box(arm, "lever", Vector3.BACK * .34, Vector3(.14, .13, .68), m.iron, false)
		L.box(arm, "hammer", Vector3.BACK * .68, Vector3(.51, .36, .34), m.brass, false)
		L.box(arm, "stripe", Vector3(0, 0, .68), Vector3(.53, .14, .32), r.blue, false)
		r.hammers.append(arm)
		var pad := Node3D.new()
		root.add_child(pad)
		pad.position = p
		if r.rooted:
			for angle in [-.66, 0., .66]:
				var leaf := Bits.ball(pad, "leaf", Vector3(0, .08, 0), .55, m.acid)
				leaf.scale = Vector3(.35, .18, 1)
				leaf.rotation.y = angle
		else:
			L.box(pad, "felt", Vector3.UP * .08, Vector3(.81, .16, .75), m.blood, false)
		r.pads.append(pad)
	sync(game, st, r)


static func _running(st: Dictionary) -> bool:
	return st.get("dynamo", false) and not st.coil_done and not st.station_done


static func sync(game, st: Dictionary, r: Dictionary):
	r.landing.visible = not st.coil_done or st.get("dynamo", false)
	r.pane.material_override = r.amber if r.landing.visible else game.mats.iron
	r.strike = 1 if st.get("strike_south", false) else 0
	r.rocker.rotation.y = 0 if r.strike == 1 else PI
	r.rocker.rotation.x = 0
	r.arrow.visible = _running(st)
	for i in 2:
		r.pads[i].visible = i != r.strike
		r.hammers[i].get_node("stripe").visible = r.arrow.visible and i == r.strike
		r.hammers[i].rotation.x = -.8 if i == r.strike else -.24


static func interact(game, st: Dictionary, r: Dictionary, use: bool) -> String:
	if st.coil_done or st.station_done:
		return ""
	var p: Vector3 = game.player.position
	if p.distance_to(CRANK) < 1.85:
		if not st.get("dynamo", false):
			if use:
				st.dynamo = true
				sync(game, st, r)
				game._sound_at("lever", CRANK)
				if r.rooted:
					game.narrative.say("ILSE", "...toss a button at the loud one, love. i'll put a leaf under it...", 4, Color("e6d5ff"))
			return "[ E ] WIND THE LAMP DYNAMO   •   LOUD"
		return "DYNAMO TURNING   •   " + ("THROW IRON AT THE SHOE" if r.rooted else "MOVE THE FELT AT EITHER SHOE")
	if st.get("dynamo", false) and not r.rooted:
		for shoe: Vector3 in SHOES:
			if p.distance_to(shoe) < 2.4:
				if use:
					st.strike_south = r.strike == 0
					sync(game, st, r)
					game._sound_at("lever", shoe, .76)
				return "[ E ] MOVE THE FELT TO THE OTHER SHOE"
	return ""


static func button(game, st: Dictionary, r: Dictionary):
	if _running(st) and r.rooted and r.end.distance_to(SHOES[r.strike]) < 2.1:
		st.strike_south = r.strike == 0
		r.pads[r.strike].scale = Vector3.ONE * .05
		sync(game, st, r)


static func step(game, st: Dictionary, r: Dictionary, delta: float):
	if not _running(st):
		return
	var pad: Node3D = r.pads[1 - r.strike]
	pad.scale = pad.scale.move_toward(Vector3.ONE, delta * 4)
	if game.player.position.distance_to(CRANK) > 15 or game.hp <= 0 or game.narrative.is_busy() \
			or game.journal_panel.visible or game.map_overlay.visible or game.pause_menu.visible:
		return
	r.wheel.rotation.x += delta * TAU / STROKE
	r.beat -= delta
	if r.beat <= 0:
		r.beat = STROKE
		var shoe: Vector3 = SHOES[r.strike]
		game._sound_at("iron_release", shoe, .82)
		Sound.emit_noise(game.noise_events, shoe, 22, 2.7)
	var lift := minf(1, minf(r.beat / .24, (STROKE - r.beat) / .85))
	r.hammers[r.strike].rotation.x = -.8 * lift
	r.rocker.rotation.x = .27 * (1 - lift)
