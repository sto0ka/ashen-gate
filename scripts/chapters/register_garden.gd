extends RefCounted

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Skyline = preload("res://scripts/chapters/hollow_skyline.gd")
const Dressing = preload("res://scripts/chapters/register_dressing.gd")
const Foliage = preload("res://scripts/foliage.gd")
const Column = preload("res://scripts/chapters/register_column.gd")
const TOP := Vector3(0, 12, 35)
const BOTTOM := Vector3(0, 0, 35)


static func build(game, root: Node3D, st: Dictionary, r: Dictionary) -> void:
	var m: Dictionary = game.mats
	L.slab(root, "garden", Rect2(-10, 39, 20, 21), 12, m.stone)
	L.slab(root, "runout", Rect2(-4, 22, 8, 9), 0, m.iron)
	# The platform can be one storey away when a player returns on foot.
	r.shutter = L.box(root, "safety_gate", Vector3(0, 2.1, 30.85), Vector3(8, 4.2, .26), m.iron)
	L.slab(root, "lift_pit", Rect2(-4, 31, 8, 8), -.56, m.basalt)
	L.box(root, "pit_back", Vector3(0, 4.9, 39.16), Vector3(8, 11, .3), m.basalt)
	for side in [-1, 1]:
		L.box(root, "runner", Vector3(side * 4.18, 5, 35), Vector3(.34, 11.2, 8), m.iron)
		L.box(root, "portal_jamb", Vector3(side * 3.94, 2.2, 22.6), Vector3(.36, 4.4, 1.6), m.brass)
	L.box(root, "garden_back", Vector3(0, 15, 59.8), Vector3(20, 6, .4), m.basalt)
	L.archway(root, "root_stair", Vector3(0, 12, 57), 6, 5, 1, m.timber, m.brass)
	Signs.board(Skyline.sign(root, Vector3(0, 17.55, 56.215), "THE ORCHARD   •   RETURN"), PI, m)
	var leaves := Dressing.leaves()
	var pear := Dressing.pear()
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("f1d5a4")
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("38111c")
	for side in [-1, 1]:
		L.box(root, "garden_wall", Vector3(9.8 * side, 13.4, 49.5), Vector3(.4, 2.8, 21), m.stone)
		L.box(root, "parapet", Vector3(side * 7, 12.65, 39.2), Vector3(6, 1.3, .4), m.stone)
		L.box(root, "garden_margin", Vector3(side * 2.4, 12.01, 49.5), Vector3(.07, .03, 21), m.brass, false)
		L.box(root, "guard", Vector3(side * 3.95, .55, 26.5), Vector3(.1, 1.1, 9), m.brass)
		for i in 4:
			var base := Vector3(side * 6, 12, 42 + i * 4.4)
			L.cylinder(root, "planter", base + Vector3.UP * .35, 1.45, .7, m.basalt, true)
			L.cone(root, "pear_tree", base + Vector3.UP * 2.5, .52, .21, 4.8, m.timber, 10)
			for j in 5:
				var angle := j * TAU / 5 + i
				var offset := Vector3(cos(angle), 0, sin(angle))
				var bough := L.cylinder(
					root, "bough", base + offset * .84 + Vector3.UP * 3.3, .13, 2.7, m.timber
				)
				bough.rotation = Vector3(0, -angle, -.76)
				var spray := MeshInstance3D.new()
				spray.name = "pear_leaves"
				spray.mesh = Foliage.crown()
				spray.material_override = leaves
				spray.scale = Vector3(1.75, 1.35, 1.75)
				spray.rotation.y = angle
				spray.position = base + offset * 1.55 + Vector3.UP * (4.35 + .32 * (j % 3))
				spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(spray)
				var fruit := MeshInstance3D.new()
				fruit.name = "pear"
				fruit.mesh = pear
				fruit.material_override = game.mats.portal
				fruit.position = base + offset * 1.65 + Vector3.UP * 2.8
				root.add_child(fruit)
			if i % 2 == 0:
				game._light(base + Vector3.UP * 3, Color("72bcff"), 3, 8)
		# Guide rods and the printing plates that fold out of the rider's way.
		for z in [31, 39]:
			L.cylinder(root, "screw", Vector3(side * 4.29, 8, z), .23, 20, m.brass, true)
		for i in 5:
			var y := 1.6 + i * 2.2
			L.box(root, "type_case", Vector3(side * 4.55, y, 35), Vector3(.8, 1.8, 8), m.basalt)
			for j in 9:
				L.box(
					root,
					"type",
					Vector3(side * 4.13, y, 31.5 + j * .86),
					Vector3(.14, 1.34, .69),
					m.brass,
					false
				)
			var tally: Label3D = Skyline.sign(root, Vector3(side * 4, y, 35), "DEPARTED   •   %04d" % (3011 - i * 613))
			tally.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			tally.rotation.y = -side * PI / 2
		var fold := Node3D.new()
		root.add_child(fold)
		fold.position = Vector3(side * 4.1, 12, 31)
		L.box(fold, "folio", Vector3(-side * 2.05, .01, -3), Vector3(4.1, .13, 6), paper, false)
		for j in 15:
			L.box(
				fold, "rule", Vector3(-side * 2.05, .09, -.4 - j * .36), Vector3(3.5, .02, .055), ink, false
			)
		r.folds.append(fold)
	# The clerk's desk, an open ledger and the pen that never rests.
	L.box(root, "desk", Vector3(-2.8, 12.53, 43), Vector3(2.1, 1.06, 1.25), m.timber)
	var line: Dictionary = game.level_states.get("ch7_relay", {})
	var burned: bool = line.get("line_archive_burned", false)
	L.box(
		root, "ledger", Vector3(-2.8, 13.1, 43), Vector3(1.4, .09, .94), m.basalt if burned else paper, false
	)
	r.pen = L.cylinder(root, "pen", Vector3(-2.8, 13.45, 43), .034, .84, m.brass)
	r.pen.rotation.z = .5
	var legend := "3,011   •   ANSWERED"
	if line.get("relay_home", false):
		legend = "A NEW ROLL" if burned else "NIGHT SHIFT   •   MUSTER"
		for i in 3:
			L.box(root, "muster_sheet", Vector3(-2.8 + i * .13, 13.17 + i * .01, 43), Vector3(.48, .014, .68), paper, false).rotation.y = (
				.14 * i
			)
	var title := Skyline.sign(root, Vector3(-2.8, 12.8, 43.685), legend)
	title.pixel_size = .0035
	Signs.board(title, 0, m, {"mat": m.iron})
	game._light(Vector3(-2, 14.3, 43), Color("ffd084"), 2, 5)
	var lift := AnimatableBody3D.new()
	lift.name = "turning_page"
	lift.sync_to_physics = false
	lift.collision_layer = L.LAYER_WORLD
	lift.collision_mask = 0
	root.add_child(lift)
	r.lift = lift
	_panel(lift, Vector3(0, -.25, 0), Vector3(8, .5, 8), paper)
	for side in [-1, 1]:
		_panel(lift, Vector3(side * 3.91, .6, 0), Vector3(.16, 1.2, 8), m.brass)
		L.box(lift, "margin", Vector3(side * 3.5, .01, 0), Vector3(.05, .02, 8), ink, false)
	for i in 17:
		L.box(
			lift, "entry", Vector3(0, .01, -3.5 + i * .42), Vector3(5.6 + (i % 4) * .27, .02, .05), ink, false
		)
	r.front = L.box(root, "front", Vector3(0, 13.1, 31.13), Vector3(8, 2.2, .2), m.timber)
	r.back = L.box(root, "back", Vector3(0, .99, 38.86), Vector3(8, 2, .2), m.iron)
	r.sign = Skyline.sign(lift, Vector3(0, 1.55, -3.71), "PULL THE PAGE")
	Signs.board(r.sign, 0, m, {"room": "PULL THE PAGE"})
	r.light = game._light(Vector3(0, 4, 35), Color("ff521c"), 5, 12)
	Dressing.build(game, root)
	Column.build(game, root, st, r)
	_sync(r, st)


static func _panel(lift: Node3D, pos: Vector3, size: Vector3, mat: Material):
	L.box(lift, "panel", pos, size, mat, false)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	lift.add_child(col)


static func _sync(r: Dictionary, st: Dictionary):
	var progress := smoothstep(0., 1., float(st.page))
	r.lift.position = TOP.lerp(BOTTOM, progress)
	r.shutter.visible = st.page < 1
	r.shutter.collision_layer = 1 if r.shutter.visible else 0
	for i in 2:
		r.folds[i].rotation.z = (1 if i else -1) * smoothstep(0., .32, float(st.page)) * 1.54
	r.front.position.y = r.lift.position.y + 1.1
	r.back.position.y = r.lift.position.y + 1.0
	for wall in [r.front, r.back]:
		var closed: bool = st.page < 1 if wall == r.front else st.page > 0
		wall.visible = closed
		wall.collision_layer = 1 if closed else 0
	# The closed end changes on arrival. Keep the board on its inside face.
	r.sign.visible = st.travel == 0
	r.sign.position.z = 3.7 if st.page == 1 else -3.71
	r.sign.rotation.y = PI if st.page == 1 else 0.0
	r.sign.text = "" if st.travel != 0 else ("GARDEN   ↑" if st.page == 1 else "PULL THE PAGE")


static func step(game, st: Dictionary, r: Dictionary, delta: float):
	if not st.press_done:
		r.pen.position.x = -2.8 + sin(Time.get_ticks_msec() * .005) * .44
	Column.step(game, st, r, delta)
	if st.travel == 0:
		return
	var old_y: float = r.lift.position.y
	st.page = clampf(float(st.page) + delta * float(st.travel) / 4.8, 0, 1)
	var arrived: bool = st.page == 0 or st.page == 1
	if arrived:
		st.travel = 0
	_sync(r, st)
	var p: Vector3 = game.player.position
	if absf(p.x) < 4 and absf(p.z - 35) < 4 and absf(p.y - old_y) < .25:
		game.player.position.y = r.lift.position.y + .025
		game.player.velocity.y = 0
	if arrived:
		game._sound_at("iron_release", r.lift.position)
		if st.page == 1 and not st.get("descended", false):
			st.descended = true
			game._on_checkpoint_reached("receiving", "Receiving Floor")


static func interact(game, st: Dictionary, r: Dictionary, use: bool) -> String:
	if st.travel != 0:
		return ""
	var column := Column.interact(game, st, r, use)
	if column != "":
		return column
	var p: Vector3 = game.player.position
	if absf(p.x) > 3.55 or absf(p.z - 35) > 3.4 or absf(p.y - r.lift.position.y) > 1:
		return ""
	var down: bool = st.page == 0
	if use:
		st.travel = 1 if down else -1
		game._sound_at("chain_strain", p, .7)
		if down and not st.get("descended", false):
			(
				game
				. _story_event(
					"page_turn",
					"THE REGISTER",
					"The paths were ruled lines. The pear trees were pins holding the page down. Under it I saw the press, and on every sheet the same lie. DEPARTED."
				)
			)
			game.narrative.say(
				"SERAPHINA",
				"I've answered for them every night. Tonight it recognised my hand.",
				5,
				Color("ffcd96")
			)
	return "[ E ] PULL THE PAGE" if down else "[ E ] RIDE BACK TO THE GARDEN"
