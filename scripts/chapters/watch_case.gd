extends RefCounted

## The duty officer uses the public doors and the ward's fire escape. Only the theft
## survives a rebuild. Until then the seal belongs to the Arsenal.
const Arsenal = preload("res://scripts/chapters/watch_arsenal.gd")
const Ward = preload("res://scripts/chapters/watch_ward.gd")
const Cast = preload("res://scripts/cast.gd")
const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const Signs = preload("res://scripts/signs.gd")
const L = preload("res://scripts/level_builder.gd")

const META := &"watch_case"
const FLAG := Vector3(-24.15, Ward.ROOF_Y, 4.65)
const BRACKET := Vector3(-22.2, 6.23, 4.09)
const DESK := Vector3(49.9, 0, 1.4)
const FOOT := Ward.FIRE_B
const STOP := Vector3(-23.16, 5.4, 3.62)
const WALK := 14.0
const CLIMB := 3.5
const ARRIVE := WALK + CLIMB
const COUNT := ARRIVE + 1.2
const LIFT := COUNT + 9.0
const LEAVE := LIFT + 1.2
const ORDER := """COIL LANE   •   STANDING ORDER
Lower the awnings. Raise the red flag
above the fire escape. The duty officer
will bring the command seal from the Arsenal.
Hang the locked case on the brass bracket.
Count the doors yourself. Then take it back.
I want to know who is inside.     Rusk

"""
const NOTE := "Unhook the bottom plate from above while he counts."


static func build(game, root: Node3D, _st: Dictionary) -> void:
	var m: Dictionary = Ward.runtime(game).mats
	var rt := {"time": -1.0}
	root.set_meta(META, rt)
	var order := Ward._label(root, Ward.WINCH_POS + Vector3(0, 1.5, 2.42), 0, ORDER, Color("291916"), 48)
	order.name = "inspection_order"
	order.pixel_size = .00215
	var paper: Material = Ward._mat(Color("d5b477"), .24)
	var board := Signs.board(order, -PI * .5, m, {"hand": "print", "post": 1.42, "glow": true})
	board.position.y = -.08
	var size := order.font.get_multiline_string_size(ORDER, HORIZONTAL_ALIGNMENT_CENTER, -1, order.font_size) * order.pixel_size
	L.box(board, "order_sheet", Vector3(0, 0, -.006), Vector3(size.x + .22, size.y + .12, .006), paper, false)
	for x in [-1, 1]:
		L.cylinder(board, "pin", Vector3(x * (size.x * .5 + .05), size.y * .5 - .04, 0), .022, .02, m.brass, false).rotation.x = PI * .5
	var note := Ward._label(board, Vector3(0, -size.y * .42, .002), 0, NOTE, Color("69231c"), 44)
	note.pixel_size = .0024
	note.outline_size = 0
	Signs.letter(note, "hand")
	Ward._omni(root, order.position + Vector3(-1.15, .38, -.55), Ward.GAS, .57, 4)
	# A red swallowtail with a single pale stripe.
	L.cylinder(root, "flagstaff", FLAG + Vector3.UP * 1.38, .045, 2.76, m.iron, false)
	L.cylinder(root, "finial", FLAG + Vector3.UP * 2.78, .085, .14, m.brass, false)
	var flag := Node3D.new()
	root.add_child(flag)
	flag.position = FLAG + Vector3.UP * .75
	rt.flag = flag
	var red := Ward._mat(Color("b12f21"), .32)
	for i in 12:
		var width := .68 + absf(i - 5.5) * .055
		L.box(flag, "bunting", Vector3(-width * .5, (i - 5.5) * .05, 0), Vector3(width, .051, .032), red, false)
	L.box(flag, "stripe", Vector3(-.23, 0, 0), Vector3(.075, .6, .04), paper, false)
	for side in [-1, 1]:
		var at := BRACKET + Vector3(.22 * side, -.05, 0)
		L.box(root, "bracket", at + Vector3(0, 0, .08), Vector3(.08, .1, .66), m.brass, false)
		L.box(root, "brace", at + Vector3(0, -.38, .4), Vector3(.08, .81, .08), m.iron, false)
		L.box(root, "lip", at + Vector3(0, .03, -.2), Vector3(.08, .1, .06), m.brass, false)
	Ward._omni(root, BRACKET + Vector3(-.12, 1.15, .35), Ward.GAS, 1.45, 4.2)
	var clerk := Node3D.new()
	clerk.name = "InspectionOfficer"
	root.add_child(clerk)
	Cast.paint(clerk, "watch_patrol", 1.9)
	rt.clerk = clerk
	clerk.visible = false
	var box := Node3D.new()
	box.name = "DispatchCase"
	root.add_child(box)
	rt.box = box
	box.visible = false
	L.box(box, "body", Vector3.UP * .19, Vector3(.64, .32, .36), m.timber, false)
	L.box(box, "lid", Vector3.UP * .36, Vector3(.66, .05, .38), m.iron, false)
	for side in [-1, 1]:
		L.box(box, "band", Vector3(.24 * side, .21, 0), Vector3(.048, .365, .39), m.brass, false)
		L.box(box, "staple", Vector3(.095 * side, .43, 0), Vector3(.024, .1, .032), m.brass, false)
	L.box(box, "grip", Vector3.UP * .48, Vector3(.22, .036, .036), m.brass, false)
	L.box(box, "lock", Vector3(0, .27, .2), Vector3(.13, .15, .05), m.brass, false)
	L.box(box, "keyhole", Vector3(0, .27, .23), Vector3(.025, .055, .01), m.soot, false)
	rt.plate = L.box(box, "bottom_plate", Vector3(0, .025, .035), Vector3(.62, .05, .45), m.brass, false)
	L.box(rt.plate, "catch", Vector3(0, .045, .23), Vector3(.14, .085, .075), m.iron, false)
	L.box(rt.plate, "hook", Vector3(0, .073, .275), Vector3(.075, .1, .036), m.brass, false)
	L.box(rt.plate, "tab", Vector3(0, .025, .3), Vector3(.115, .026, .05), m.watch, false)


static func interact(game, use: bool) -> String:
	var p: Vector3 = game.player.position
	if p.y < Ward.ROOF_Y - .1 or p.z < 4.43 or minf(p.distance_to(FLAG), p.distance_to(BRACKET)) > 2.1:
		return ""
	var st: Dictionary = game._state()
	var rt: Dictionary = game.level_root.get_meta(META)
	if st.arsenal_done:
		return "NO INSPECTION  •  SEAL TAKEN AT THE DESK" if st.arsenal_method != "case" else "THE COMMAND SEAL IS YOURS"
	if rt.time >= COUNT and rt.time < LIFT:
		if p.distance_to(BRACKET) > 2.05:
			return "STEP EAST ALONG THE GUTTER  •  LOOK DOWN"
		if use:
			st.arsenal_done = true
			st.arsenal_method = "case"
			rt.plate.visible = false
			Arsenal._sync(game, st, Arsenal.runtime(game))
			game._sound_at("pickup", BRACKET)
			game._story_event("arsenal_taken", "THE COMMAND SEAL",
				"He locked the lid and put the key in his pocket. I took the bottom out of his box. He was still counting.",
				"THE COMMAND SEAL IS YOURS")
		return "[ E ] UNHOOK THE BOTTOM PLATE  •  TAKE THE SEAL"
	if rt.time >= LIFT:
		return "THE OFFICER IS TAKING THE SEAL BACK"
	if rt.time >= 0:
		return "WATCH THE BRACKET  •  WAIT FOR THE COUNT"
	if p.distance_to(FLAG) > 1.75:
		return ""
	if not st.ward_roof:
		return "INSPECTION FLAG  •  LOWER THE AWNINGS FIRST"
	if use:
		rt.time = 0.0
		var desk := Arsenal.runtime(game)
		desk.case_out = true
		Arsenal._sync(game, st, desk)
		rt.box.visible = true
		rt.clerk.visible = true
		game._sound_at("iron_release", FLAG)
		step(game, st, 0.0)
	return "[ E ] RAISE THE INSPECTION FLAG"


static func recall(game) -> void:
	if not game.level_root.has_meta(META):
		return
	var rt: Dictionary = game.level_root.get_meta(META)
	if rt.time < 0:
		return
	rt.time = -1.0
	rt.clerk.visible = false
	rt.box.visible = false
	rt.flag.position.y = FLAG.y + .75
	var desk := Arsenal.runtime(game)
	desk.case_out = false
	Arsenal._sync(game, game._state(), desk)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt: Dictionary = game.level_root.get_meta(META)
	if rt.time < 0 or Ward._ui_paused(game):
		return
	var old: float = rt.time
	var t := old + delta
	rt.time = t
	if t >= LEAVE + ARRIVE:
		recall(game)
		return
	rt.flag.position.y = FLAG.y + .75 + 1.55 * smoothstep(0, .8, t) * (1 - smoothstep(LIFT, LEAVE, t))
	var travel := minf(t, LEAVE + ARRIVE - t)
	var feet := DESK.lerp(FOOT, minf(1, travel / WALK))
	if travel > WALK:
		feet = FOOT.lerp(Ward.FIRE_A, minf(1, (travel - WALK) / (CLIMB - .45)))
		feet = feet.lerp(STOP, smoothstep(ARRIVE - .45, ARRIVE, travel))
	rt.clerk.position = feet
	Footfalls.walk(game, rt, "clerk", feet, delta)
	rt.clerk.rotation.z = .33 * smoothstep(ARRIVE + .7, COUNT, travel)
	var hand := feet + Vector3(.32, .48, .14)
	var reach := smoothstep(ARRIVE, ARRIVE + .8, travel)
	rt.box.position = hand.lerp(BRACKET, reach) + Vector3.UP * sin(reach * PI) * .42
	if old < COUNT and t >= COUNT:
		game._sound_at("iron_release", BRACKET, 1.22)
		if game.player.position.distance_to(BRACKET) < 6:
			game.narrative.say("DUTY OFFICER", "Eight shut. One open. Is there anybody in the open one?", 4.6, Ward.BRASS)
	if old < LIFT and t >= LIFT and not st.arsenal_done and game.player.position.distance_to(FLAG) < 6:
		game._message("INSPECTION OVER  •  RAISE THE FLAG AGAIN WHEN HE GETS BACK", 4.0)
