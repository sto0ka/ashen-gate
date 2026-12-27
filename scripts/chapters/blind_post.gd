extends RefCounted

## A physical copy of the Watch routing table beneath the Foundry Rim.
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const DIE := Vector3(-27.5, 0.56, 24)
const LOT := Vector3(-22, 0.56, 24)
const RECALL := Vector3(-30.8, 0, 21.5)
const DESK := Vector3(-11, 0, 32.7)
const RECEIVER := Vector3(-4.55, 1.55, 31)
const DIVERTED := "post_diverted"
const SIGNED := "post_signed"
const REPAIRED := "post_low_bolts"
const CHALK := Vector3(-14.85, 0, 32.62)
const CHAIR := Vector3(-30.25, 0, 32.36)
const FIRST := -21.89
const SPACING := 1.76
const GOLD := Color("ffd486")
const BLUE := Color("76efe8")

static func build(game, root: Node3D, vista: Node3D) -> void:
	var m: Dictionary = game.mats
	# Two separate slabs keep the upper stair tower intact.
	L.slab(root, "post_floor", Rect2(-32, 17.9, 14, 16.1), 0, m.stone)
	L.slab(root, "dispatch_floor", Rect2(-18.1, 26.9, 14.1, 7.1), 0, m.stone)
	L.box(root, "post_roof", Vector3(-25, 5.6, 26), Vector3(14.5, .8, 16.5), m.basalt)
	L.box(root, "dispatch_roof", Vector3(-11, 5.6, 30.5), Vector3(14.5, .8, 7.5), m.basalt)
	_wall(root, m, -32, 26, 1, 17)
	_wall(root, m, -18, 34, 29, 1)
	_wall(root, m, -4, 30.5, 1, 7)
	_wall(root, m, -18, 23.5, 1, 11)
	_wall(root, m, -18, 33.5, 1, 1)
	_wall(root, m, -30, 18, 4, 1)
	_wall(root, m, -20.65, 18, 6.7, 1)
	# Flush lintels above the three passageways.
	for entry in [[Vector3(-26, 0, 18), 0.0], [Vector3(-18, 0, 31), PI * .5], [Vector3(-7, 0, 27), 0.0]]:
		var p: Vector3 = entry[0]
		L.box(root, "post_lintel", p + Vector3.UP * 4.65, Vector3(4, 2.7, 1), m.basalt).rotation.y = entry[1]
		L.archway(root, "post_arch", p, 4.4, 3.3, 1.1, m.stone, m.brass, entry[1])
	_label(root, Vector3(-26, 3.9, 17.1), PI, "THE BLIND POST", GOLD)
	_label(root, Vector3(-7, 3.9, 26.1), PI, "DISPATCH  /  EXIT ONLY", GOLD)
	_label(root, Vector3(-7, 3.9, 27.9), 0, "FOUNDRY RIM", BLUE)
	L.add_trigger_volume(game, Vector3(-26, 1.5, 19.1), Vector3(4, 3, 1), "post_enter", "",
		"post_map", "THE BLIND POST",
		"The brass die tells the Watch where to go. I made this table for them. Move the die off the occupied houses and onto the vacant lot. The recall lever by the arch can bring it back.",
		"THE BLIND POST  •  Move the brass die off the houses.  [G] Grasp / release", "bell")
	var block := L.add_pushable_block(game, DIE, "post_die", Vector3(1.1, 1.1, 1.1), m.copper)
	L.cylinder(block, "seal", Vector3.UP * .58, .45, .09, m.brass, false, 12)
	block.set_meta("interact_hint", "WATCH DIE  •  [G] GRASP / RELEASE")
	var lever := L.lever(root, "dispatch_recall", RECALL, m.iron, m.brass)
	lever.rotation.y = PI * .5
	var recall := _label(lever, Vector3(0, .81, .41), 0, "RECALL DIE", GOLD)
	recall.pixel_size = .0025
	Signs.board(recall, 0, m, {"mat": m.iron})
	for pad: Vector3 in [DIE, LOT]:
		var home := pad == DIE
		L.box(root, "parcel", Vector3(pad.x, .016, pad.z), Vector3(2.6, .03, 2.6), m.iron, false)
		for edge in [-1, 1]:
			for axis in [Vector3.RIGHT, Vector3.BACK]:
				var strip := Vector3(.065, .035, 2.5) if axis == Vector3.RIGHT else Vector3(2.5, .035, .065)
				L.box(root, "inlay", Vector3(pad.x, .04, pad.z) + axis * edge * 1.22, strip, m.ember if home else m.mana, false)
		_label(root, Vector3(pad.x, 2.6, pad.z + .9), PI, "12 HOMES" if home else "VACANT LOT", GOLD if home else BLUE)
		L.box(root, "hanging_board", Vector3(pad.x, 2.6, pad.z + 1), Vector3(2.5, .5, .12), m.iron, false)
		for dx in [-1, 1]:
			L.cylinder(root, "suspension", Vector3(pad.x + dx, 4, pad.z + 1), .035, 2.6, m.brass, false)
	# The twelve dark windows answer the diversion in the same room.
	var windows := Node3D.new()
	root.add_child(windows)
	for i in 12:
		var x := -30.25 + .88 * i
		var h := 2.5 + .42 * (i % 3)
		L.box(root, "terrace", Vector3(x, h * .5, 33.12), Vector3(.84, h, .68), m.dark)
		L.box(root, "cornice", Vector3(x, h, 33.12), Vector3(.88, .12, .86), m.brass, false)
		L.box(root, "door", Vector3(x, .57, 32.76), Vector3(.42, 1.14, .05), m.timber, false)
		L.box(root, "sill", Vector3(x, 1.46, 32.72), Vector3(.63, .08, .16), m.brass, false)
		L.box(windows, "window", Vector3(x, 1.8, 32.76), Vector3(.45, .6, .05), m.ember, false)
		L.box(root, "mullion", Vector3(x, 1.8, 32.7), Vector3(.055, .63, .06), m.iron, false)
		L.box(root, "transom", Vector3(x, 1.85, 32.7), Vector3(.49, .055, .06), m.iron, false)
	Signs.board(_label(root, Vector3(-25.5, 4.55, 33.44), PI, "TANNER’S ROW", GOLD), PI, m)
	var gate := L.box(root, "dispatch_gate", Vector3(-7, 1.7, 27), Vector3(.36, 3.4, 4), m.iron) as StaticBody3D
	gate.rotation.y = PI * .5
	for dz in [-1.5, -.75, 0, .75, 1.5]:
		L.box(gate, "brass_rib", Vector3(0, 0, dz), Vector3(.47, 3.4, .09), m.brass, false)
	L.box(root, "dispatch_desk", DESK + Vector3.UP * .5, Vector3(3, 1, 1), m.timber)
	L.box(root, "order", DESK + Vector3.UP * 1.02, Vector3(.75, .035, .72), m.stone, false)
	for row in 6:
		L.box(root, "ink", DESK + Vector3(.04, 1.042, -.25 + row * .085), Vector3(.48 - .08 * (row % 3), .004, .018), m.iron, false)
	for dx in [-1.22, 1.22]:
		L.cylinder(root, "inkwell", DESK + Vector3(dx, 1.11, 0), .14, .22, m.brass, false)
		L.cylinder(root, "pen", DESK + Vector3(dx, 1.28, 0), .025, .42, m.timber, false).rotation.z = dx * .32
	for x in [-14.5, -7.5]:
		L.box(root, "pigeonhole_base", Vector3(x, .23, 33.1), Vector3(2.8, .46, .7), m.timber, false)
		for y in [.5, 1.2, 1.9, 2.6]:
			L.box(root, "pigeonhole", Vector3(x, y, 33.1), Vector3(2.8, .09, .7), m.timber, false)
			for col in 5:
				var slot := Vector3(x - 1.32 + .66 * col, y + .32, 33.1)
				L.box(root, "divider", slot, Vector3(.06, .64, .7), m.timber, false)
				if col < 4 and y < 2.6:
					L.cylinder(root, "roll", slot + Vector3(.25, -.16, -.1), .11, .74, m.stone, false).rotation.x = PI * .5
	L.add_speaking_tube(root, "tanners_row", RECEIVER, -PI * .5, m.brass, m.iron)
	_label(root, RECEIVER + Vector3(-.22, 1.5, 0), -PI * .5, "TANNER’S ROW", BLUE)
	L.box(root, "seal_plate", DESK + Vector3(0, 1.88, .56), Vector3(2.6, .48, .12), m.iron, false)
	var signature := _label(root, DESK + Vector3(0, 1.88, .45), PI, "", GOLD)
	for x in [-15, -11, -7]:
		L.vaulted_rib(root, Vector3(x, 3.2, 30.5), 6.2, 1.8, m.stone, m.brass).rotation.y = PI * .5
	L.hanging_chain_lamp(game, root, Vector3(-25, 4.65, 21), 1.2, GOLD, 4, 10)
	L.hanging_chain_lamp(game, root, Vector3(-11, 4.65, 30), 1.2, GOLD, 4, 9)
	game._light(Vector3(-22, 2, 26), BLUE, 3, 8)
	game._light(Vector3(-27, 2, 30), GOLD, 2, 8)
	var signals := Node3D.new()
	signals.name = "tanners_row"
	vista.add_child(signals)
	for i in 12:
		var p := Vector3((-1 if i % 2 == 0 else 1) * 3.5, .6 - .32 * i, -46 - 3.1 * i)
		L.cylinder(signals, "guide_lamp", p, .19, .55, m.ember, false)
		for dy in [-.3, .3]:
			L.cylinder(signals, "cap", p + Vector3.UP * dy, .25, .08, m.brass, false)
	root.set_meta("blind_post", {"block": block, "gate": gate, "windows": windows, "signals": signals,
		"signature": signature, "settled": 0.0, "row": _build_row(root, m)})
	if game.story_flags.has(REPAIRED):
		_stock_chair(game)
	_sync(game, false)


static func _wall(root: Node3D, m: Dictionary, x: float, z: float, w: float, d: float) -> void:
	L.box(root, "post_wall", Vector3(x, 2.35, z), Vector3(w, 6, d), m.basalt)


static func _label(root: Node3D, p: Vector3, yaw: float, title: String, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.position = p
	label.rotation.y = yaw
	label.text = title
	label.modulate = tint
	label.pixel_size = .005
	label.font_size = 38
	label.outline_size = 8
	root.add_child(label)
	return label


static func _sync(game, animate: bool) -> void:
	var room: Dictionary = game.level_root.get_meta("blind_post")
	var done: bool = game.story_flags.has(DIVERTED)
	var signed_order: bool = game.story_flags.has(SIGNED)
	room.windows.visible = done
	_sync_row(game, room.row, false)
	if animate and done and room.gate.collision_layer != 0:
		var sequence: Tween = room.windows.create_tween()
		for pane: Node3D in room.windows.get_children():
			pane.hide()
			sequence.tween_callback(pane.show).set_delay(.12)
	room.signals.visible = signed_order
	room.signature.text = "SIGNED  •  CAELEN" if signed_order else "SIGNED  •  PELL"
	if done and room.gate.collision_layer != 0:
		room.block.freeze = true
		room.block.global_position = LOT
		room.block.set_meta("interact_hint", "SEALED  •  VACANT LOT")
		room.gate.collision_layer = 0
		if animate:
			game._sound_at("iron_release", room.gate.global_position)
			room.gate.create_tween().tween_property(room.gate, "position:y", 5.1, .85)
		else:
			room.gate.position.y = 5.1


static func step(game, delta: float) -> void:
	if game.story_flags.has(DIVERTED):
		return
	var room: Dictionary = game.level_root.get_meta("blind_post")
	var block: RigidBody3D = room.block
	var offset := block.global_position - LOT
	if block == game.held_body or absf(offset.x) > .9 or absf(offset.z) > .9 or absf(offset.y) > .12 or block.linear_velocity.length() > .5:
		room.settled = 0.0
		return
	room.settled += delta
	if room.settled < .35:
		return
	var knew: bool = game.story_flags.has("stillhouse_relay")
	var memory := "Pell sent the Watch to a vacant lot. A dozen houses kept their lights." if not knew else "I know that sound. The bolts sliding home at the other end of Pell’s line."
	game._story_event(DIVERTED, "TWELVE WINDOWS", memory + " When the Watch asked who taught him to change a route, I said I’d never seen him do it. My signature would have cost me my bench. They took him instead.")
	_sync(game, true)
	game._sound_at("bell", LOT, .8)
	game._message("CAELEN  ·  “I taught him how. I let him take the blame.”", 5.0)
	game.narrative.show_style_banner("DISPATCH OPEN  •  THE ORDER IS STILL ON THE DESK", BLUE)


static func interact(game, use := false) -> String:
	var p: Vector3 = game.player.global_position
	if p.z < 18 or p.x > -4:
		return ""
	var room: Dictionary = game.level_root.get_meta("blind_post")
	if game.story_flags.has(DIVERTED):
		var hint := _row_interaction(game, room.row, p, use)
		if not hint.is_empty():
			return hint
	if (p + Vector3.UP * 1.5).distance_to(RECEIVER) < 2.2:
		if not game.story_flags.has("stillhouse_relay"):
			return "LINE SILENT  •  SOURCE AT THE TOWER STILLHOUSE"
		if not game.story_flags.has(DIVERTED):
			return "LINE HELD BY THE WATCH  •  MOVE THE DIE"
		if use:
			var answer := "I was nine. He said, ‘Bolt the door.’ I had to get a chair."
			game._sound_at("bell", RECEIVER, 1.35)
			game.narrative.say("TANNER’S ROW  ·  RETURN LINE", answer, 4.8, BLUE)
			game._story_event("post_witness", "A CHAIR AT THE DOOR",
				"Someone kept the line open all these years. “%s” I remember how proud I was that I’d set every bolt a hand above a child’s reach." % answer)
		return "[ E ] LISTEN TO THE RETURN LINE"
	if not game.story_flags.has(DIVERTED):
		if p.distance_to(RECALL) < 2.1:
			if use:
				if game.held_body == room.block:
					game._toggle_grasp()
				room.block.linear_velocity = Vector3.ZERO
				room.block.angular_velocity = Vector3.ZERO
				room.block.global_position = DIE
				room.block.sleeping = false
				room.settled = 0.0
				game._sound("lever")
			return "[ E ] RECALL THE WATCH DIE"
		if p.distance_to(Vector3(-7, 0, 27)) < 2.5 and p.z < 27:
			return "BLIND POST  •  ENTER FROM THE SOUTH AQUEDUCT"
		if p.distance_to(DESK) < 2.5 or p.distance_to(Vector3(-7, 0, 28)) < 2.2:
			return "MOVE THE BRASS DIE TO THE VACANT LOT  •  [G] GRASP / RELEASE"
	elif p.distance_to(DESK) < 2.5 and not game.story_flags.has(SIGNED):
		if use:
			var reply := "Seraphina answered him. It was my turn." if game.story_flags.has("pell_reply") else "For years I let his name stand alone."
			game._story_event(SIGNED, "IN MY OWN HAND", reply + " I wrote: I, Caelen, gave the order. Twelve lamps to be kept burning for anyone still finding their way across.")
			_sync(game, false)
			game._sound("key_turn")
			game._message("CAELEN  ·  “There. In my own hand.”", 4.0)
		return "[ E ] SIGN IN PELL’S PLACE  •  OR LEAVE THE ORDER"
	return ""


# Seen from the aisle, the paired front doors run left to right (decreasing X).
# A chair and a reset wheel occupy the two end houses. No new collision in the aisle.
static func _build_row(root: Node3D, m: Dictionary) -> Dictionary:
	var board := Node3D.new()
	board.name = "low_bolts"
	root.add_child(board)
	var bolts: Array[Node3D] = []
	var tags: Array[Label3D] = []
	var studs: Array[MeshInstance3D] = []
	for i in 5:
		var x := FIRST - SPACING * i
		L.box(board, "runner", Vector3(x, .82, 32.69), Vector3(.09, .95, .09), m.iron, false)
		L.box(board, "chalk_line", Vector3(x, .51, 32.63), Vector3(SPACING, .035, .04), m.ash, false)
		var bar := L.box(board, "bolt", Vector3(x, 0, 32.58), Vector3(1.38, .095, .08), m.brass, false)
		L.cylinder(bar, "knob", Vector3(0, 0, -.09), .115, .16, m.copper).rotation.x = PI * .5
		for side in [-1, 1]:
			L.box(bar, "catch", Vector3(side * .58, 0, -.03), Vector3(.12, .18, .09), m.iron, false)
		bolts.append(bar)
		var stud := L.cylinder(bar, "stud", Vector3(0, 0, -.18), .042, .04, m.ember)
		stud.rotation.x = PI * .5
		studs.append(stud.get_child(0))
		L.box(board, "plate", Vector3(x, 1.35, 32.63), Vector3(.88, .22, .07), m.iron, false)
		var tag := _label(board, Vector3(x, 1.35, 32.58), PI, "", GOLD)
		tag.pixel_size = .0038
		tags.append(tag)
	var sign := _label(board, Vector3(-25.41, 3.6, 32.55), PI, "", BLUE)
	Signs.board(sign, PI, m, {"chain": 1.6, "room": "LOWER EVERY BOLT TO THE CHALK    •    5 / 5"})
	var controls := Node3D.new()
	board.add_child(controls)
	L.cylinder(controls, "reset_wheel", Vector3(-20.57, .94, 32.62), .22, .15, m.copper).rotation.x = PI * .5
	_label(controls, Vector3(-20.57, 1.34, 32.56), PI, "RESET", GOLD).pixel_size = .003
	L.box(root, "seat", CHAIR + Vector3.UP * .43, Vector3(.54, .07, .49), m.timber, false)
	for dx in [-.21, .21]:
		for dz in [-.18, .18]:
			var h := .42 if dz < 0 else .92
			L.box(root, "leg", CHAIR + Vector3(dx, h * .5, dz), Vector3(.06, h, .06), m.timber, false)
	L.box(root, "back", CHAIR + Vector3(0, .81, .18), Vector3(.42, .13, .05), m.timber, false)
	# A child's drawing slipped into a pigeonhole, away from the order.
	var slip := L.box(board, "folded_drawing", CHALK + Vector3.UP * 1.54, Vector3(.52, .45, .035), m.ash, false)
	for i in 5:
		L.box(slip, "chalk_mark", Vector3((i - 2) * .09, 0, -.025), Vector3(.04, .14 if i % 2 == 0 else .04, .02), m.iron, false)
	_label(board, CHALK + Vector3(0, 2.11, -.06), PI, "IN CHALK", BLUE).pixel_size = .003
	return {"board": board, "bolts": bolts, "tags": tags, "sign": sign, "studs": studs, "controls": controls}


# Store pulls, not bolt heights. Even old saves without a mask start solvable.
# Each pull flips its own pair and the adjoining pairs. Two distinct solutions.
static func _pulls(game) -> int:
	var saved: Variant = game._state().get("post_pulls", 0)
	return int(saved) & 31 if saved is float or saved is int else 0


static func _high_bolts(pulls: int) -> int:
	return (0b10101 ^ pulls ^ (pulls << 1) ^ (pulls >> 1)) & 31


static func _sync_row(game, row: Dictionary, animate: bool) -> void:
	row.board.visible = game.story_flags.has(DIVERTED)
	var repaired: bool = game.story_flags.has(REPAIRED)
	row.controls.visible = not repaired
	var mask := 0 if repaired else _high_bolts(_pulls(game))
	var low := 0
	for i in 5:
		var high := (mask & (1 << i)) != 0
		var bar: Node3D = row.bolts[i]
		var tag: Label3D = row.tags[i]
		tag.text = "%d  %s" % [i + 1, "HIGH" if high else "LOW"]
		tag.modulate = GOLD if high else BLUE
		row.studs[i].material_override = game.mats.ember if high else game.mats.mana
		var y := 1.12 if high else .51
		if animate:
			if bar.has_meta("slide"):
				(bar.get_meta("slide") as Tween).kill()
			var slide := bar.create_tween()
			slide.tween_property(bar, "position:y", y, .22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			bar.set_meta("slide", slide)
		else:
			bar.position.y = y
		if not high:
			low += 1
	row.sign.text = "WITHIN REACH" if repaired else "LOWER EVERY BOLT TO THE CHALK    •    %d / 5" % low


static func _stock_chair(game) -> void:
	game._pickup(CHAIR + Vector3.UP * .75, "flask", "post_chair_flask")


static func _row_interaction(game, row: Dictionary, p: Vector3, use: bool) -> String:
	if p.distance_to(CHALK) < 1.65 and p.z < CHALK.z and p.distance_to(DESK) >= 2.5:
		if use:
			game._sound("page", 1.0, -17.0)
			game._story_event("post_drawing", "FIVE CHALK MARKS",
				"On the back of a Watch order a child drew five pulls. One, three and five smudged with a thumb. Beneath them, in Pell’s hand, “That works too.”")
			if game.story_flags.has(REPAIRED):
				game._message("CAELEN  ·  “You worked it out before I did.”", 4.0)
			else:
				game._message("FROM RESET  •  Thumbprints on pulls 1, 3 and 5.", 4.0)
		return "[ E ] UNFOLD THE CHILD’S DRAWING"
	if game.story_flags.has(REPAIRED) or p.z < 30.6 or p.z > 32.78 or absf(p.y) > .85:
		return ""
	var index := roundi((FIRST - p.x) / SPACING)
	if index == -1 and absf(p.x + 20.57) < .88:
		if use:
			game._state()["post_pulls"] = 0
			_sync_row(game, row, true)
			game._sound("lever")
		return "[ E ] RESET BOLTS  •  A DRAWING IN DISPATCH"
	if index < 0 or index >= 5:
		return ""
	if use:
		var pulls := _pulls(game) ^ (1 << index)
		game._state()["post_pulls"] = pulls
		game._sound_at("lever", row.bolts[index].global_position, .85 + .08 * index)
		if _high_bolts(pulls) == 0:
			game._story_event(REPAIRED, "WITHIN REACH",
				"Five pairs of doors. I set the bolts at the height of my elbow and called them safe. Someone wore a hollow in the seat of that chair, climbing up every night. I lowered the pattern to the chalk mark. The next set will fit the people who live there.")
			_stock_chair(game)
			game._sound_at("bell", CHAIR, 1.25)
			game._message("CAELEN  ·  “You can sit on it now.”", 4.0)
			game.narrative.show_style_banner("WITHIN REACH  •  A FLASK ON THE CHAIR", BLUE)
		_sync_row(game, row, true)
	return "[ E ] PULL %d  •  FLIPS THIS PAIR AND ITS NEIGHBOURS" % (index + 1)
