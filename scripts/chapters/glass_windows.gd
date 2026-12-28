extends RefCounted
## The lost shift. A private line across the two boarding courts behind the stalls.
const L = preload("res://scripts/level_builder.gd")
const Sign = preload("res://scripts/chapters/hollow_skyline.gd")
const Signs = preload("res://scripts/signs.gd")
const Art = preload("res://scripts/chapters/reach_terrain.gd")
const WEST := Vector3(-35, 0, 32)
const EAST := Vector3(35, 0, 32)
const ANSWER := Vector3(-35, 0, 22)


static func build(game, root, r):
	var m: Dictionary = game.mats
	r.windows = []
	r.boards = []
	var win_gold := ShaderMaterial.new()
	win_gold.shader = preload("res://shaders/lit_window.gdshader")
	win_gold.set_shader_parameter("glow", Color("ffaa4c"))
	win_gold.set_shader_parameter("strength", 1.45)
	win_gold.set_shader_parameter("leaded", true)
	var win_pink := ShaderMaterial.new()
	win_pink.shader = preload("res://shaders/lit_window.gdshader")
	win_pink.set_shader_parameter("glow", Color("ff5ca8"))
	win_pink.set_shader_parameter("strength", 1.4)
	win_pink.set_shader_parameter("leaded", true)
	var win_cyan := ShaderMaterial.new()
	win_cyan.shader = preload("res://shaders/lit_window.gdshader")
	win_cyan.set_shader_parameter("glow", Color("5ad8ff"))
	win_cyan.set_shader_parameter("strength", 1.4)
	win_cyan.set_shader_parameter("leaded", true)
	var lintels: Array[Transform3D] = []
	var sashes: Array[Transform3D] = []
	var mullions: Array[Transform3D] = []
	for side in [-1, 1]:
		var neon: Material = r.pink if side < 0 else r.cyan
		var win_side: Material = win_pink if side < 0 else win_cyan
		var base := Vector3(35 * side, 0, 32)
		for i in 6:
			var p := Vector3((22.5 + i * 6.6) * side, 0, 41)
			var h: float = 12. + (i * 7) % 11
			L.box(root, "brick_flats", p + Vector3.UP * h * .5, Vector3(6.6, h, 13), m.basalt)
			L.box(root, "drain", p + Vector3(3.1, h * .5, -6.64), Vector3(.2, h, .22), m.copper, false)
			for j in int(h / 3):
				var floor_pos := p + Vector3(0, 1.68 + 3 * j, -6.57)
				lintels.append(Transform3D(Basis.from_scale(Vector3(6.56, .12, .68)), floor_pos + Vector3.UP))
				for k in [-1, 0, 1]:
					var lit: bool = (i * 7 + j * 3 + k) % 5 == 0
					var unit := floor_pos + Vector3(k * 1.76, 0, 0)
					sashes.append(Transform3D(Basis.from_scale(Vector3(1.4, 1.6, .19)), unit))
					if lit:
						var pane := L.box(
							root,
							"night_shift",
							unit + Vector3.FORWARD * .12,
							Vector3(1.23, 1.42, .04),
							win_gold if j % 2 else win_side,
							false
						)
						r.windows.append(pane)
						mullions.append(Transform3D(Basis.from_scale(Vector3(.06, 1.42, .05)), unit + Vector3.FORWARD * .16))
		for i in [24, 48]:
			var p := Vector3(side * i, 0, 26)
			L.box(root, "cable_house", p + Vector3.UP * 3.5, Vector3(7, 7, 6), m.stone)
			for k in 5:
				L.cylinder(root, "condenser", p + Vector3(k - 2, 8, 0), .44, 2.7, m.brass)
				L.cylinder(root, "corona", p + Vector3(k - 2, 9.36, 0), .43, .08, neon)
			Art.beam(root, p + Vector3.UP * 9, base + Vector3.UP * 5, .068, m.copper)
		var post := base + Vector3.BACK
		L.cylinder(root, "exchange", post + Vector3.UP * 2.5, .34, 5, m.iron, true)
		L.cone(root, "receiver", post + Vector3(0, 1.5, -.42), .14, .35, .56, m.brass).rotation.x = -PI * .5
		L.cylinder(root, "booth", post + Vector3.UP * 3.1, 1.7, .18, m.copper)
		L.cylinder(root, "ring", post + Vector3.UP * 3., 1.67, .055, neon)
		game._light(post + Vector3(0, 2, -.6), Color("ffaf58"), 2.6, 7)
		var booth_sign := Sign.sign(root, post + Vector3(0, 2.45, -0.40), "")
		Signs.board(
			booth_sign,
			PI,
			m,
			{"hand": "plain", "glow": true, "mat": m.iron, "room": "ROOM 19   •   WEST"}
		)
		r.boards.append(booth_sign)
		L.cylinder(root, "mains", base + Vector3(4, 2.25, -7), .4, 4.5, m.iron, true).add_to_group(
			"parish_mains"
		)
		for j in 6:
			L.cylinder(root, "splice_band", base + Vector3(4, .7 + j * .52, -7), .42, .15, r.pink)
	L.instances(root, "flat_lintels", BoxMesh.new(), m.iron, lintels)
	L.instances(root, "flat_sashes", BoxMesh.new(), m.iron, sashes)
	L.instances(root, "flat_mullions", BoxMesh.new(), m.iron, mullions)
	Signs.board(
		Sign.sign(root, ANSWER + Vector3(0, 1.56, 0.09), "ROOM 19   •   NIGHT PORTER"),
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.iron, "both": true, "post": 0.52}
	)
	L.box(root, "parcel", ANSWER + Vector3.UP * .52, Vector3(.9, 1.04, .7), m.timber)
	L.box(root, "slot", ANSWER + Vector3(0, .8, .36), Vector3(.68, .1, .05), r.gold, false)
	refresh(game._state(), r)


static func refresh(st, r):
	var done: bool = st.get("shift_paid", false)
	r.boards[0].text = "LINE CLOSED" if done else "ROOM 19   •   WEST"
	r.boards[1].text = "LINE CLOSED" if done else "ROOM 19   •   EAST"
	for pane in r.windows:
		pane.visible = not done


static func interact(game, st, p: Vector3, use: bool) -> String:
	if st.get("shift_paid", false):
		return ""
	var west := p.distance_to(WEST) < 2.1
	if west or p.distance_to(EAST) < 2.1:
		var key: String = "shift_west" if west else "shift_east"
		if use:
			st[key] = true
			game._sound("key_turn", 0.9)
			var line := (
				"They rent my eyes to the night watch. I close them and I’m still on duty. Ask the exchange behind the skyrail how to sign me out."
				if west
				else "Room nineteen? Two tenants on the same pair of eyes. Cut the pink current and punch out at the parcel slot north of the west booth."
			)
			game.narrative.say("HILD’S NEIGHBOUR" if west else "EXCHANGE", line, 6., Color("ffe29a"))
			game._story_event(key, "ROOM 19   •   WEST" if west else "ROOM 19   •   EAST", line)
		return "[ E ] ANSWER THE NIGHT LINE"
	if p.distance_to(ANSWER) < 2.1:
		if not st.get("shift_west", false) or not st.get("shift_east", false):
			return "ROOM 19   •   CHECK BOTH COURTYARD PHONES"
		if st.blackout <= 0 and not st.crown_done:
			return "ROOM 19   •   CUT STREET POWER FIRST"
		if use:
			st.shift_paid = true
			refresh(st, game.level_root.get_meta("parish"))
			game._sound("lever", .7)
			(
				game
				. _story_event(
					"parish_sleep",
					"TWO WEEKS’ SLEEP",
					"Nineteen put the receiver down. A floor above her, someone else did too. Then the whole block went dark, one window at a time. I left my coat on the step. She can give it back when she wakes.",
					"SECRET   •   THE LOST SHIFT"
				)
			)
			preload("res://scripts/supplies.gd").restore(game, true, false)
		return "[ E ] CLOCK OUT ROOM 19"
	return ""
