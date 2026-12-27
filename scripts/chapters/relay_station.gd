extends RefCounted

const L = preload("res://scripts/level_builder.gd")
const Sign = preload("res://scripts/chapters/hollow_skyline.gd")
const Signs = preload("res://scripts/signs.gd")
const TICKET := Vector3(-4.4, 0, 50)
const SENDER := Vector3(54.65, 0, 39)
const JADE := Color("6de1d3")


static func build(game, root: Node3D, st: Dictionary, r: Dictionary):
	var m: Dictionary = game.mats
	var paint: StandardMaterial3D = m.stone.duplicate()
	paint.remove_meta(&"surface_kind")
	paint.albedo_color = Color("47968e")
	paint.roughness = 0.56
	paint.metallic = 0.22
	paint.uv1_triplanar = true
	paint.uv1_world_triplanar = false
	paint.uv1_scale = Vector3.ONE * 0.42
	r.lit = StandardMaterial3D.new()
	r.lit.albedo_color = Color("ffe0b2")
	r.lit.emission_enabled = true
	r.lit.emission = Color("ffaa52")
	r.lit.emission_energy_multiplier = 2.0
	r.jade = r.lit.duplicate()
	r.jade.albedo_color = Color("b5efe8")
	r.jade.emission = JADE
	r.jade.emission_energy_multiplier = 1.85
	r.paint = paint
	# Retaining courses of the shaft below the surrounding aqueducts.
	for side in [-1, 1]:
		L.box(root, "shaft_lining", Vector3(24 + side * 82, -6, 19), Vector3(3, 32, 196), m.basalt)
		L.box(root, "shaft_lining", Vector3(24, -6, 19 + side * 97), Vector3(164, 32, 3), m.basalt)
		for h in [1, 9]:
			L.box(root, "waterline", Vector3(24 + side * 80, h, 19), Vector3(2, 1, 194), m.iron, false)
			L.box(root, "waterline", Vector3(24, h, 19 + side * 95), Vector3(164, 1, 2), m.iron, false)
	L.slab(root, "register_stop", Rect2(-6, 77, 12, 7), 0, m.stone)
	L.slab(root, "junction", Rect2(-6, 46, 12, 10), 0, m.stone)
	L.slab(root, "dispatch_walk", Rect2(-4, 38, 8, 8), 0, m.iron)
	L.slab(root, "outfall_stop", Rect2(46, 46, 12, 12), 0, m.stone)
	L.slab(root, "return_walk", Rect2(48, 2, 8, 44), 0, m.iron)
	L.slab(root, "interlock", Rect2(-4, 2, 8, 4), 0, m.iron)
	L.slab(root, "coupling", Rect2(24, -26, 6, 8), 0, m.iron)
	for side in [-1, 1]:
		for z in [4, 42]:
			L.box(
				root,
				"guard",
				Vector3(side * 3.95, 1.8, z),
				Vector3(.28, 3.6, 4.25 if z == 4 else 8.25),
				paint
			)
		L.box(root, "guard", Vector3(27, 1.8, -22 + side * 3.96), Vector3(6.5, 3.6, .25), paint)
		L.box(root, "wall", Vector3(side * 5.95, 2, 80.5), Vector3(.36, 4, 7), m.basalt)
		for z in [77, 56]:
			L.box(root, "wing", Vector3(side * 4.4, 1.25, z), Vector3(3.2, 2.5, .3), paint)
		L.box(root, "wing", Vector3(side * 5, 1.3, 46), Vector3(2, 2.6, .25), paint)
		for x in [6, 46]:
			L.box(root, "wing", Vector3(x, 1.22, 52 + side * 4.4), Vector3(.28, 2.44, 3.2), paint)
		L.box(root, "handrail", Vector3(52 + side * 3.9, .68, 24), Vector3(.17, 1.36, 44), m.brass)
		L.box(root, "pipe", Vector3(52 + side * 3.93, 1.6, 24), Vector3(.28, .3, 44), paint, false)
		L.box(root, "wing", Vector3(52 + side * 5, 1.2, 46), Vector3(2, 2.4, .2), paint)
	L.box(root, "back", Vector3(0, 2.55, 83.9), Vector3(12, 5.1, .3), m.basalt)
	L.box(root, "back", Vector3(-5.92, 2.3, 51), Vector3(.25, 4.6, 10), m.basalt)
	L.box(root, "rail", Vector3(5.92, 1.3, 47.42), Vector3(.25, 2.6, 2.92), paint)
	L.box(root, "back", Vector3(52, 2.2, 57.88), Vector3(12, 4.4, .25), m.basalt)
	L.box(root, "back", Vector3(57.88, 2.2, 52), Vector3(.25, 4.4, 12), m.basalt)
	L.archway(root, "registry", Vector3(0, 0, 82.7), 5.6, 4.5, .8, m.iron, m.brass)
	Signs.board(
		Sign.sign(root, Vector3(0, 3.65, 82.3), "↑   THE REGISTER"),
		PI,
		m,
		{"hand": "plain", "mat": m.iron, "chain": 0.9}
	)
	L.box(root, "dispatch_transom", Vector3(0, 3.55, 46.0), Vector3(8.18, 0.22, 0.26), m.iron, false)
	Signs.board(
		Sign.sign(root, Vector3(0, 3.05, 46.04), "01   •   DISPATCH"),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron, "both": true, "chain": 0.5}
	)
	L.box(root, "outfall_transom", Vector3(5.6, 3.72, 51.2), Vector3(0.24, 0.24, 7.4), m.iron, false)
	Signs.board(
		Sign.sign(root, Vector3(5.6, 3.12, 52), "03   •   OUTFALL"),
		-PI * 0.5,
		m,
		{"hand": "plain", "mat": m.iron, "both": true, "chain": 0.6}
	)
	Signs.board(
		Sign.sign(root, Vector3(52, 3.12, 57.68), "03   •   OUTBOUND"),
		PI,
		m,
		{"hand": "plain", "mat": m.iron}
	)
	var st_iron: Array[Transform3D] = []
	var st_brass: Array[Transform3D] = []
	var st_cyl_brass: Array[Transform3D] = []
	var st_cyl_lit: Array[Transform3D] = []
	var st_cyl_paint: Array[Transform3D] = []
	var st_jade_box: Array[Transform3D] = []
	for z in [79.1, 47.6, 54.8]:
		L.vaulted_rib(root, Vector3(0, 4, z), 11.6, 3.1, m.iron, m.brass)
		# Framed iron chandelier bar with 3 brass bell shades & warm globes (replaces bare glowing box).
		st_iron.append(Transform3D(Basis.from_scale(Vector3(2.8, .16, .30)), Vector3(0, 4.44, z)))
		for lx: float in [-0.95, 0.0, 0.95]:
			st_cyl_brass.append(Transform3D(Basis.from_scale(Vector3(.38, .10, .38)), Vector3(lx, 4.30, z)))
			st_cyl_lit.append(Transform3D(Basis.from_scale(Vector3(.22, .24, .22)), Vector3(lx, 4.14, z)))
		game._light(Vector3(0, 4, z), Color("ffd59a"), 3.2, 9)
		for x in [-5.6, 5.6]:
			L.cylinder(root, "post", Vector3(x, 2, z), .22, 4, paint, true)
	for i in 12:
		var z := 3.5 + i * 3.7
		for side in [-1, 1]:
			st_cyl_paint.append(Transform3D(Basis.from_scale(Vector3(.34, 5.0, .34)), Vector3(52 + 3.92 * side, 1.25, z)))
			# Caged bulkhead footlight (dark iron housing + louver bar + batched jade lens).
			var fx: float = 52.0 + 3.74 * float(side)
			st_iron.append(Transform3D(Basis.from_scale(Vector3(.26, .30, .58)), Vector3(fx + side * .04, .7, z)))
			st_iron.append(Transform3D(Basis.from_scale(Vector3(.24, .05, .54)), Vector3(fx - side * .04, .7, z)))
			st_jade_box.append(Transform3D(Basis.from_scale(Vector3(.16, .18, .44)), Vector3(fx - side * .02, .7, z)))
		if i % 3 == 0:
			L.vaulted_rib(root, Vector3(52, 3.8, z), 8, 3, paint, m.brass)
			game._light(Vector3(52, 4, z), JADE, 2.4, 9)
		st_brass.append(Transform3D(Basis.from_scale(Vector3(7.8, .03, .14)), Vector3(52, .015, z)))
	# Trunk line to the incoming shift (ends at z=2.04, 4 cm clear of relay_south_lintel's z=2.0 face).
	for x in [50, 51, 53, 54]:
		L.box(root, "voice_main", Vector3(x, 5.5, 24.02), Vector3(.43, .43, 43.96), paint, false)
		for i in 8:
			st_brass.append(Transform3D(Basis.from_scale(Vector3(.53, .53, .24)), Vector3(x, 5.5, 4 + i * 5.5)))
	var st_box := BoxMesh.new()
	var st_cyl := CylinderMesh.new()
	st_cyl.top_radius = 0.5
	st_cyl.bottom_radius = 0.5
	st_cyl.height = 1.0
	st_cyl.radial_segments = 8
	L.instances(root, "station_iron_trim", st_box, m.iron, st_iron).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "station_brass_trim", st_box, m.brass, st_brass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "station_jade_lamps", st_box, r.jade, st_jade_box).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "station_lamp_shades", st_cyl, m.brass, st_cyl_brass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "station_lamp_globes", st_cyl, r.lit, st_cyl_lit).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pier_paint: StandardMaterial3D = paint.duplicate()
	pier_paint.uv1_triplanar = false
	pier_paint.normal_enabled = false
	L.instances(root, "station_walk_piers", st_cyl, pier_paint, st_cyl_paint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.packet = L.box(root, "reply", Vector3(53, 5.17, 4), Vector3(.47, .32, 2), r.lit, false)
	r.packet.visible = false
	r.reply_time = 0.0
	# A small correspondence carried by hand outside the official roll.
	_receiver(root, m, r, TICKET, 1)
	_receiver(root, m, r, SENDER, -1)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("ffe4a6")
	r.drawing = L.box(root, "drawing", TICKET + Vector3.UP * 1.12, Vector3(.68, .03, .48), paper, false)
	r.drawing.rotation.y = -PI * .52
	L.cylinder(r.drawing, "face", Vector3(0, .021, -.13), .052, .01, m.timber, false, 14)
	L.box(r.drawing, "coat", Vector3(0, .021, -.012), Vector3(.11, .01, .12), paint, false)
	for side in [-1, 1]:
		L.box(r.drawing, "boot", Vector3(side * .042, .021, .092), Vector3(.06, .01, .10), m.timber, false)
		L.box(r.drawing, "toe", Vector3(side * .07, .021, .15), Vector3(.12, .01, .055), m.timber, false)
		L.box(r.drawing, "arm", Vector3(side * .095, .021, -.04), Vector3(.12, .01, .023), paint, false).rotation.y = (
			side * .5
		)
		for j in 6:
			L.box(r.drawing, "rain", Vector3(side * (.18 + .08 * (j % 2)), .021, -.18 + j * .07), Vector3(.011, .01, .059), paint, false).rotation.y = .33
	r.drawing.visible = not st.get("letter", false)
	Signs.board(
		Sign.sign(root, Vector3(-5.71, 2.35, 50), "UNDELIVERED   •   03"),
		PI * 0.5,
		m,
		{"hand": "plain", "mat": m.iron}
	)
	Signs.board(
		Sign.sign(root, Vector3(54.90, 2.35, 39), "03   •   PRIVATE POST"),
		-PI * 0.5,
		m,
		{"hand": "plain", "mat": m.iron}
	)
	r.receipt = L.box(root, "return_slip", SENDER + Vector3.UP * 1.12, Vector3(.56, .025, .39), paper, false)
	r.receipt.visible = false
	r.address = Sign.sign(r.receipt, Vector3(0, .016, 0), "")
	r.address.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	r.address.rotation = Vector3(-PI * 0.5, -PI * 0.5, 0)
	r.address.double_sided = false
	r.address.modulate = Color("2a1d14")
	r.address.outline_size = 0
	r.address.pixel_size = .0022
	r.address.visibility_range_end = 4.5
	if st.get("sent", false) and not st.get("returned_card", false):
		_deliver_receipt(st, r)
		_reward(game)


# The address is fixed when the drawing goes into the tube. Returning to
# Seraphina later cannot change a slip that Marrit already sent.
static func _deliver_receipt(st: Dictionary, r: Dictionary) -> void:
	if st.get("post_address", "") not in ["sign", "blank"]:
		return
	r.address.text = "CAELEN" if st.post_address == "sign" else "TO THE MAN WITH THE DRAWING"
	r.receipt.visible = true


static func _receiver(root, m, r, at: Vector3, side: int):
	L.box(root, "writing_desk", at + Vector3.UP * .51, Vector3(1.5, 1.02, 1.2), r.paint)
	L.box(root, "desk_edge", at + Vector3.UP * 1.04, Vector3(1.62, .08, 1.3), m.brass, false)
	var tube := at + Vector3(-.43 * side, 2.87, 0)
	L.cylinder(root, "speaking_tube", tube, .135, 3.4, m.brass)
	L.cone(root, "bell", tube + Vector3.DOWN * 1.28, .38, .13, .49, m.brass)
	L.cylinder(root, "pulse", tube + Vector3.DOWN * 1.53, .32, .06, r.jade)


static func _reward(game):
	game._pickup(Vector3(53, .52, 37), "green", "relay_ink")
	game._pickup(Vector3(51, .52, 37), "flask", "relay_water")


static func interact(game, st: Dictionary, r: Dictionary, use: bool) -> String:
	var p: Vector3 = game.player.position
	if not st.get("letter", false) and p.distance_to(TICKET) < 2.38:
		if use:
			st.letter = true
			r.drawing.hide()
			game._sound_at("pickup", TICKET)
			(
				game
				. _story_event(
					"relay_letter",
					"FOR THE NIGHT SHIFT",
					"A drawing on the back of a time card. A little girl with two enormous boots, outside in the rain. On the other side, in block letters, FOR MUM. NIGHT SORTERS. PRIVATE POST 03.",
					"DELIVER THE DRAWING   •   OUTFALL 03"
				)
			)
		return "[ E ] TAKE THE UNDELIVERED DRAWING"
	if st.get("letter", false) and not st.get("sent", false) and p.distance_to(SENDER) < 2.38:
		if use:
			st.sent = true
			if st.get("line_lost", "") == "sorters":
				st.returned_card = true
				game._sound_at("lever", SENDER, .7)
				(
					game
					. _story_event(
						"relay_sent",
						"RETURN TO SENDER",
						"I put the girl's picture through twice. Both times the seal sent it back. The sorters are still down there. I kept the card.",
						"LINE SEALED   •   CARD RETURNED"
					)
				)
				return "RETURNED"
			st.post_address = game.level_states.get("ch6_register", {}).get("column_choice", "")
			r.reply_time = 3.5
			game._sound_at("chain_strain", SENDER, 1.35)
			(
				game
				. _story_event(
					"relay_sent",
					"BOTH BOOTS",
					"A private tube. I sent the picture down without a name. A tin of water came up in payment, and a note. SHE'S GROWN INTO BOTH BOOTS."
				)
			)
			_reward(game)
		return "[ E ] SEND THE DRAWING DOWN LINE THREE"
	if r.receipt.visible and p.distance_to(SENDER) < 2.38:
		if use:
			var note := (
				"The machine printed my name on the return slip. Even the little hook where my pen caught in the paper at Seraphina’s desk. Under it Marrit wrote, ‘Caelen, she’s put the patch on the wrong boot. I’d forgotten about the patch.’"
				if st.post_address == "sign" else
				"The machine tried twice to address the slip. Two rows of pinholes and no ink. Marrit turned it over and wrote, ‘To the man with the drawing. She does my boots better than I do.’"
			)
			game._story_event("relay_address", "BY RETURN POST", note, r.address.text)
			game._sound_at("pickup", SENDER)
			r.receipt.hide()
			st.post_address = "taken"
		return "[ E ] READ MARRIT’S RETURN SLIP"
	return ""


static func step(game, r: Dictionary, delta: float):
	if r.reply_time <= 0:
		return
	r.reply_time = maxf(0, r.reply_time - delta)
	r.packet.visible = r.reply_time > 0
	r.packet.position.z = 4 + absf(1. - r.reply_time / 1.75) * 35
	if r.reply_time == 0:
		_deliver_receipt(game._state(), r)
		game._sound_at("bell", SENDER, 1.65)
		game.narrative.say("MARRIT — NIGHT SORTER", "Look at her. She's grown into both boots.", 3.9, JADE)


# Pools of light mark the workstations even when the overhead shift lamps go red.
static func work_lights(game, root: Node3D, r: Dictionary):
	var m: Dictionary = game.mats
	var shift_iron: Array[Transform3D] = []
	var shift_brass: Array[Transform3D] = []
	var shift_lit: Array[Transform3D] = []
	var shift_jade: Array[Transform3D] = []
	var shift_drop: Array[Transform3D] = []
	var shift_shade: Array[Transform3D] = []
	for z in [15, 23, 31]:
		shift_iron.append(Transform3D(Basis.from_scale(Vector3(31, .28, .25)), Vector3(0, 5.84, z)))
		for side in [-1, 1]:
			shift_brass.append(Transform3D(Basis(Vector3.BACK, -side * .42) * Basis.from_scale(Vector3(5, .24, .23)), Vector3(side * 13, 4.95, z)))
			for x in [3, 10]:
				var base := Vector3(side * x, 4.15, z)
				shift_drop.append(Transform3D(Basis.from_scale(Vector3(.09, 1.7, .09)), base + Vector3.UP * .85))
				shift_shade.append(Transform3D(Basis.from_scale(Vector3(.96, .18, .96)), base))
				var d := Transform3D(Basis.from_scale(Vector3(.64, .18, .64)), base - Vector3.UP * .15)
				if x == 10:
					shift_jade.append(d)
				else:
					shift_lit.append(d)
				game._light(base - Vector3.UP * .42, JADE if x == 10 else Color("ffab54"), 5, 8)
	var line_iron: Array[Transform3D] = []
	var line_brass: Array[Transform3D] = []
	var line_chain: Array[Transform3D] = []
	var line_opal: Array[Transform3D] = []
	var line_jade: Array[Transform3D] = []
	for x in [36, 44, 60, 68]:
		line_iron.append(Transform3D(Basis.from_scale(Vector3(.38, .58, 48)), Vector3(x, 8.36, -22)))
		for z in [-38, -23, -9]:
			var base := Vector3(x, 4.85, z)
			for side in [-1, 1]:
				line_chain.append(Transform3D(Basis.from_scale(Vector3(.07, 3.4, .07)), base + Vector3(0, 1.7, side * .95)))
				line_brass.append(Transform3D(Basis.from_scale(Vector3(.64, .28, .12)), base + Vector3(0, -0.02, side * 1.32)))
			# Enamelled iron trough shade with cross louvers & caged cylindrical lamp tube.
			line_iron.append(Transform3D(Basis.from_scale(Vector3(.62, .22, 2.66)), base + Vector3.UP * .02))
			for rib in [-0.75, 0.0, 0.75]:
				line_iron.append(Transform3D(Basis.from_scale(Vector3(.48, .12, .06)), base + Vector3(0, -0.15, rib)))
			line_opal.append(Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(.22, 2.38, .22)), base - Vector3.UP * .13))
			game._light(base - Vector3.UP * .36, Color("ffba75"), 7, 10)
	for side in [-1, 1]:
		for z in [-37, -11]:
			var base := Vector3(52 + side * 3, 0, z)
			line_brass.append(Transform3D(Basis.from_scale(Vector3(.13, .025, 17)), base + Vector3.UP * .015))
			for i in range(-8, 9, 2):
				line_jade.append(Transform3D(Basis.from_scale(Vector3(.16, .035, .22)), base + Vector3(0, .035, i)))
	var blk := BoxMesh.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 8
	L.instances(root, "shift_lamp_rails", blk, m.iron, shift_iron).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "shift_lamp_brackets", blk, m.brass, shift_brass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "shift_lamp_drops", cyl, m.iron, shift_drop).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "shift_lamp_shades", cyl, m.brass, shift_shade).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "shift_lamp_lit", cyl, r.lit, shift_lit).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "shift_lamp_jade", cyl, r.jade, shift_jade).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "line_lamp_housings", blk, m.iron, line_iron).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "line_lamp_brass", blk, m.brass, line_brass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "line_lamp_chains", cyl, m.brass, line_chain).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "line_lamp_tubes", cyl, r.lit, line_opal).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "line_inlay_studs", blk, r.jade, line_jade).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
