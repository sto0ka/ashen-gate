extends RefCounted

const Lamp = preload("res://scripts/chapters/reach_lamp.gd")
const Pump = preload("res://scripts/chapters/reach_pump.gd")
const L = preload("res://scripts/level_builder.gd")
const Sound = preload("res://scripts/physics_sandbox.gd")
const Sign = preload("res://scripts/chapters/hollow_skyline.gd")
const Signs = preload("res://scripts/signs.gd")
const COIL := Vector3(-32, 0, -4)
const BRAKE := Vector3(-43, 0, -15)
const BADGE := Vector3(-44, 0, 12)
const WELLS := 8
const RADIUS := 2.42


static func build(game, root: Node3D, st: Dictionary, r: Dictionary):
	var m: Dictionary = game.mats
	r.bells = []
	r.click = 0.
	r.cool = 0.
	r.flight = 0.
	r.button = L.cylinder(root, "button", Vector3.ZERO, .108, .043, m.brass, false, 12)
	L.cylinder(r.button, "tracer", Vector3.ZERO, .065, .05, r.amber)
	r.button.hide()
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/reach_fold.gdshader")
	for i in WELLS + 4:
		var a := i * TAU / WELLS
		var p := COIL + Vector3(sin(a), 0, cos(a)) * 5.6
		if i >= WELLS:
			p = [Vector3(-44, 0, 7), Vector3(-15, 0, 12), Vector3(2, 0, -16), Vector3(9, 0, 23)][i - WELLS]
		var f := Node3D.new()
		root.add_child(f)
		f.position = p
		for j in 13:
			var t := j * TAU / 13.
			var edge := Vector3(cos(t), 0, sin(t)) * RADIUS
			L.box(root, "scorch", p + edge + Vector3.UP * .025, Vector3(.11, .05, .34), m.iron, false).rotation.y = -t
			var grit := L.box(
				f,
				"drifting_stone",
				edge * .79 + Vector3.UP * (.62 + .43 * sin(t * 3)),
				Vector3(.065, .055, .145),
				r.blue if j % 4 == 0 else m.stone,
				false
			)
			grit.rotation = Vector3(t, .3, t)
		var arc := MeshInstance3D.new()
		var shell := SphereMesh.new()
		shell.radius = 1.48
		shell.height = 3.3
		arc.mesh = shell
		arc.material_override = glass
		f.add_child(arc)
		arc.position.y = 1.25
		arc.rotation.z = .24 * i
		r.bells.append({"node": f, "p": p, "pulse": 0.})
		if i == 10 and str(st.get("caller_test", "")) == "cut":
			f.visible = false
		if st.quiet.size() <= i:
			st.quiet.append(0.)
	# The post road ends in two mail wagons, one still braced against the incline.
	for x in [-39, -36]:
		L.box(root, "track", Vector3(x, .042, -1), Vector3(.16, .09, 51), m.iron, false)
	for i in 35:
		L.box(root, "tie", Vector3(-37.5, .024, 24 - i * 1.5), Vector3(4.5, .045, .29), m.timber, false)
	for i in 3:
		var car := Node3D.new()
		root.add_child(car)
		car.position = [Vector3(-37.5, 0, -19), Vector3(-37.5, 0, 15), Vector3(-24, 0, -14)][i]
		if i == 2:
			car.rotation.y = .66
		L.box(car, "axle", Vector3(0, .86, 0), Vector3(4, .58, 10), m.iron)
		L.box(car, "canopy", Vector3(0, 4.4, 0), Vector3(4.6, .28, 10.6), m.copper)
		for side in [-1, 1]:
			for z in [-4.8, -2.4, 0, 2.4, 4.8]:
				L.box(car, "rib", Vector3(side * 1.9, 2.7, z), Vector3(.16, 3.4, .16), m.iron)
			for z in [-3.4, 3.4]:
				L.cylinder(car, "wheel", Vector3(side * 1.6, .54, z), .59, .48, m.iron, false, 12).rotation.z = (
					PI * .5
				)
			L.box(car, "planks", Vector3(side * 1.9, 1.65, 0), Vector3(.19, 1.0, 9.8), m.timber)
			L.box(car, "headlamp", Vector3(side * 1.53, 3.94, 4.88), Vector3(.33, .29, .27), r.amber, false)
		game._light(car.position + Vector3(0, 3.4, 2), Color("ffd190"), 5, 7)
	L.box(root, "line_brake", BRAKE + Vector3.UP * .7, Vector3(.46, 1.4, .48), m.iron)
	r.arm = L.box(root, "handle", BRAKE + Vector3.UP * 1.49, Vector3(1.3, .13, .18), m.brass, false)
	Signs.board(
		Sign.sign(root, BRAKE + Vector3(0.09, 2.15, 0), "GROUND THE RAIL"),
		PI * 0.5,
		m,
		{"both": true, "post": 0.75, "mat": m.iron}
	)
	L.cylinder(root, "coil_base", COIL + Vector3.UP * .43, .75, .86, m.iron, true, 12)
	r.coil = Node3D.new()
	root.add_child(r.coil)
	r.coil.position = COIL
	for i in 8:
		L.cylinder(r.coil, "winding", Vector3.UP * (.9 + i * .082), .46, .069, m.brass if i % 2 else r.amber)
	r.coil.visible = not st.coil_done
	Lamp.build(game, root, st, r, COIL)
	r.badge = _brooch(root, r.amber, m.brass)
	r.badge.visible = not st.get("badge", false)
	L.box(root, "satchel", BADGE + Vector3.UP * .2, Vector3(.72, .4, .53), m.timber)
	game._enemy(Vector3(-23, .08, 6), false, "reach_rust", false, "stalker")
	game._enemy(Vector3(-46, .08, -9), false, "reach_nail", false, "stalker")
	game._enemy(Vector3(7, .08, -24), false, "reach_pitch", false, "stalker")


## Hild's badge: a brass shield with a drop of amber set in it, lying on the flap.
static func _brooch(root: Node3D, amber: Material, brass: Material) -> Node3D:
	var badge := Node3D.new()
	badge.name = "brooch"
	root.add_child(badge)
	badge.position = BADGE + Vector3.UP * .43
	badge.rotation = Vector3(-.12, .5, .08)
	L.cylinder(badge, "plate", Vector3.ZERO, .15, .03, brass, false, 8)
	var rim := MeshInstance3D.new()
	rim.mesh = TorusMesh.new()
	rim.mesh.inner_radius = .125
	rim.mesh.outer_radius = .16
	rim.material_override = brass
	badge.add_child(rim)
	rim.position.y = .02
	for i in 8:
		L.cylinder(badge, "rivet", Vector3(cos(TAU * i / 8), 0, sin(TAU * i / 8)) * .143 + Vector3.UP * .035, .012, .02, brass, false, 6)
	var stone: MeshInstance3D = preload("res://scripts/small_things.gd").ball(badge, "stone", Vector3(0, .02, 0), .075, amber)
	stone.scale.y = .7
	return badge


static func probe(game, st: Dictionary, r: Dictionary):
	if r.cool > 0:
		return
	r.cool = .55
	var start: Vector3 = game.camera.global_position
	var aim: Vector3 = -game.camera.global_basis.z
	var ray := PhysicsRayQueryParameters3D.create(start, start + aim * 23, L.LAYER_WORLD)
	var wall: Dictionary = game.player.get_world_3d().direct_space_state.intersect_ray(ray)
	var end: Vector3 = wall.get("position", start + aim * 23)
	r.index = -1
	for i in r.bells.size():
		var b: Dictionary = r.bells[i]
		if not b.node.visible:
			continue
		var closest := Geometry3D.get_closest_point_to_segment(b.p + Vector3.UP, start, end)
		if (
			closest.distance_to(b.p + Vector3.UP) < RADIUS
			and start.distance_to(closest) < start.distance_to(end)
		):
			end = closest
			r.index = i
	r.start = start - Vector3.UP * .26
	r.end = end
	r.flight = .36
	r.button.show()
	game._sound("lever", 1.55)


static func step(game, st: Dictionary, r: Dictionary, delta: float, sky: String):
	r.cool = maxf(0, r.cool - delta)
	if r.flight > 0:
		r.flight = maxf(0, r.flight - delta)
		var f := 1. - float(r.flight) / .36
		r.button.position = r.start.lerp(r.end, f) + Vector3.UP * sin(f * PI) * .36
		r.button.rotation.x = f * TAU * 3
		if r.flight == 0:
			r.button.hide()
			Sound.emit_noise(game.noise_events, r.end, 24, 2.7)
			game._sound_at("iron_release", r.end, 1.48)
			Lamp.button(game, st, r)
			if r.index >= 0:
				st.quiet[r.index] = 10.
				game._message("FOLD QUIET   •   TEN SECONDS", 1.65)
	var p: Vector3 = game.player.position
	Lamp.step(game, st, r, delta)
	var targets: Array = game.enemies.duplicate()
	var near := (
		p.distance_to(Pump.ANOMALY_POS) if Pump.runtime(game).get("anomaly_state", "") != "cooldown" else 100.
	)
	var grounded: bool = st.get("grounded", false)
	r.arm.rotation.z = -.8 if grounded else .3
	for i in r.bells.size():
		var b: Dictionary = r.bells[i]
		st.quiet[i] = maxf(0, float(st.quiet[i]) - delta)
		var off: bool = (
			st.quiet[i] > 0
			or (i < WELLS and (grounded or st.coil_done))
			or (i == 10 and str(st.get("caller_test", "")) == "cut")
		)
		b.node.visible = not off
		if off:
			continue
		var dist := p.distance_to(b.p)
		near = minf(near, dist)
		b.node.rotation.y = r.clock * (1.14 if sky == "storm" else .68) + i
		b.node.position.y = .19 * sin(r.clock * 2.6 + i)
		b.pulse = maxf(0, b.pulse - delta)
		if b.pulse > 0:
			continue
		if dist < RADIUS:
			b.pulse = 1.35
			var out: Vector3 = (p - b.p).normalized()
			game.player.velocity = out * 8 + Vector3.UP * 3
			if game.hp > 8:
				game._hurt(mini(12, game.hp - 8), b.p, Color("75e6ec"))
		for enemy in targets:
			if (
				is_instance_valid(enemy)
				and not enemy.is_queued_for_deletion()
				and enemy.position.distance_to(b.p) < RADIUS
			):
				b.pulse = 1.35
				enemy.set_meta("stagger", 1.2)
				game._damage_enemy(enemy, 55, false)
	r.near = near < 8
	r.click -= delta
	if r.near and r.click <= 0:
		r.click = clampf((near - 1.8) * .15, .16, .92)
		game._sound("lever", 1.65)


static func interact(game, st: Dictionary, use: bool) -> String:
	var p: Vector3 = game.player.position
	var r: Dictionary = game.level_root.get_meta("reach")
	if p.distance_to(BRAKE) < 2.4 and not st.get("grounded", false) and not st.coil_done:
		if use:
			st.grounded = true
			game._sound_at("bell_crack", COIL)
			Sound.emit_noise(game.noise_events, BRAKE, 36, 3.)
			game._message("THE RAIL TAKES THE CHARGE", 3.)
		return "[ E ] GROUND THE RAIL   •   LOUD"
	if p.distance_to(COIL) < 2.3 and not st.coil_done:
		if use:
			st.coil_done = true
			r.coil.hide()
			Lamp.sync(game, st, r)
			game._sound_at("pickup", COIL, 1.0)
			(
				game
				. _story_event(
					"reach_coil",
					"THE RETURN WINDING",
					"Every turn bound by hand. Under the last loop I found the order to leave the line powered. The postmen had been keeping a landing light on for people officially listed as gone.",
					"COPPER COIL RECOVERED"
				)
			)
			game._on_checkpoint_reached("reach_coil" if not st.reed_done else "reach_both", "Mail wreck")
			game._objective()
		return "[ E ] TAKE THE COPPER COIL"
	if p.distance_to(BADGE) < 2.15 and not st.get("badge", false):
		if use:
			st.badge = true
			r.badge.hide()
			game._sound_at("pickup", BADGE, 1.15)
			game.hp = mini(game.max_hp, game.hp + 35)
			game._refresh_hud_numbers()
			(
				game
				. _story_event(
					"reach_badge",
					"THE NINTH COAT",
					"A tin badge sewn to a little bag of dried pears. Hild, ninth relief. She had put eight portions aside and eaten the bruised one.",
					"HILD’S BADGE   •   +35 HEALTH"
				)
			)
		return "[ E ] OPEN THE POSTWOMAN’S BAG"
	return Lamp.interact(game, st, r, use)
