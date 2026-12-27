extends RefCounted

## CHAPTER III — THE WORKS: the Kiln as a foundry people once worked in.
##
## Three pieces of live machinery, all on the ordinary route:
##  * The Charging Bridge (z −7.1, deck y 6.5). A riveted road across the whole
##    foundry: up the stokers' stair from the Aqueduct valve deck, through the
##    west slag-channel wall, over the Crucible Hall on two bascule leaves, through
##    the east wall and down the ash hopper (3.25 m, then 3.25 m) into the Deep
##    Smeltery. The leaves stand raised until quench pressure returns: turning the
##    aqueduct valve (trough_flooded) drives the rams and lowers them.
##  * The Trip-Hammer straddling the ore rail at z −1. It still strokes on the
##    old steam: it crushes whatever stands under it, throws the ore cart back if
##    the cart meets a lowered head, and scalds the floor either side on each
##    blowdown. Frost on its brass governor seizes it raised for 12 s; the steam
##    main out on the magma catwalk shuts it for good (state: steam_main_shut).
##  * The ash hopper, Orrun's pulpit, the stokers' tally and the hammermen's anvil
##    carry the people who ran these machines.
##
## Durable state: the bridge reads trough_flooded; the hammer reads
## steam_main_shut. Everything else is rebuilt from those on load.

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const SD = preload("res://scripts/story_director.gd")
const Visuals = preload("res://scripts/visuals.gd")

const BZ := -7.1
const DECK_Y := 6.5
const DECK_T := 0.35
const DECK_HALF := 1.0
const HINGE_X := 7.65
const WEST_FOOT := Vector3(-21.3, 3.02, BZ)
const WEST_TOP_X := -15.9
const EAST_END_X := 14.2
const HOPPER_TOP := 3.25
const HOPPER_RECT := Rect2(14.2, -8.7, 2.4, 3.2)
const RAISED_ANGLE := 1.2566
const LOWER_TIME := 5.0
const DOOR_TOP := 9.4
const PULPIT := Vector3(-9.7, DECK_Y, -8.85)

const HX := 18.9
const HZ := -1.0
const HEAD_SIZE := Vector3(2.5, 1.1, 1.9)
const HEAD_UP := 3.6
const HEAD_DOWN := 0.16
const CYCLE := 3.6
const RISE_END := 1.6
const SLAM_AT := 2.6
const SLAM_END := 2.75
const LANE := Rect2(11.9, HZ - 0.85, 11.1, 1.7)
const GOVERNOR := Vector3(21.55, 3.0, HZ)
const STEAM_MAIN := Vector3(29.6, 0.45, HZ)
const CART_HALF := 1.175
const CRUSH_PLAYER := 40
const CRUSH_ENEMY := 260
const SCALD_PLAYER := 12
const SCALD_ENEMY := 35

const STEAM_MAIN_TITLE := "THE STEAM MAIN"
const STEAM_MAIN_TEXT := "A wheel-valve as wide as a cartwheel, stamped SHUT ONLY ON THE KILN-MASTER'S WORD. Beneath, scratched with a nail: WE SHUT IT ON THE NIGHT OF THE BELL. HE OPENED IT AGAIN.\nYou heave the wheel round. Up the line the trip-hammer sighs, and stays raised."
const TALLY_TITLE := "THE STOKERS' TALLY"
const PULPIT_TITLE := "ORRUN'S POUR LOG"
const ANVIL_TITLE := "THE HAMMERMEN'S ANVIL"
const HOPPER_TITLE := "HOPPER NOTICE"


class Driver extends Node3D:
	var tick: Callable

	func _physics_process(delta: float) -> void:
		if tick.is_valid():
			tick.call(delta)


static func default_state() -> Dictionary:
	return {"steam_main_shut": false}


static func build(game, root: Node3D, st: Dictionary) -> void:
	for k: String in default_state().keys():
		if not st.has(k):
			st[k] = default_state()[k]
	var works := {"angle": 0.0 if bool(st.get("trough_flooded", false)) else RAISED_ANGLE,
		"lowering": false, "t": RISE_END if bool(st.steam_main_shut) else 0.0, "slammed": false, "scalded": false, "head_clear": true,
		"frozen": 0.0, "hissed": false}
	root.set_meta("kiln_works", works)
	_charging_bridge(game, root, st, works)
	_trip_hammer(game, root, st, works)
	_apply_bridge(root, works)
	_apply_hammer(game, root, st, works, 0.0)
	var driver := Driver.new()
	driver.name = "kiln_works_driver"
	driver.tick = func(delta: float) -> void: step(game, root, st, delta)
	root.add_child(driver)


## The slag-channel wall run (z −8.2 … 2.2) with the Charging Bridge door cut
## through it at z −8.1 … −6.1, y 6.15 … 9.4. Called by chapter_3_kiln.gd.
static func pierced_channel_wall(root: Node3D, wall_x: float, span: Vector2, mat: Material) -> void:
	var door_lo := BZ - DECK_HALF
	var door_hi := BZ + DECK_HALF
	var sill := DECK_Y - DECK_T
	L.box(root, "slag_channel_wall", Vector3(wall_x, (sill - 1.5) * 0.5, (span.x + span.y) * 0.5),
		Vector3(0.8, sill + 1.5, span.y - span.x), mat)
	L.box(root, "slag_channel_wall", Vector3(wall_x, (sill + 10.5) * 0.5, (door_hi + span.y) * 0.5),
		Vector3(0.8, 10.5 - sill, span.y - door_hi), mat)
	L.box(root, "slag_channel_wall", Vector3(wall_x, (DOOR_TOP + 10.5) * 0.5, (span.x + door_lo) * 0.5),
		Vector3(0.8, 10.5 - DOOR_TOP, door_lo - span.x), mat)
	L.box(root, "charging_bridge_door_lintel", Vector3(wall_x, DOOR_TOP + 0.12, BZ), Vector3(1.0, 0.24, DECK_HALF * 2.0 + 0.3), mat, false)


# =============================================================================
# The Charging Bridge
# =============================================================================

static func _charging_bridge(game, root: Node3D, st: Dictionary, works: Dictionary) -> void:
	var m: Dictionary = game.mats
	var iron: Material = m.iron
	var brass: Material = m.brass
	# West: the stokers' stair from the valve deck.
	L.staircase(root, "stokers_stair", WEST_FOOT, Vector3(WEST_TOP_X, DECK_Y, BZ), DECK_HALF * 2.0, iron, iron)
	# Fixed decks either side of the hall.
	L.slab(root, "charging_bridge_west", Rect2(WEST_TOP_X, BZ - DECK_HALF, -HINGE_X - WEST_TOP_X, DECK_HALF * 2.0), DECK_Y, iron, DECK_T)
	L.slab(root, "charging_bridge_east", Rect2(HINGE_X, BZ - DECK_HALF, EAST_END_X - HINGE_X, DECK_HALF * 2.0), DECK_Y, iron, DECK_T)
	# Side rails; the east landing (x 12.5 … 14.2) leaves its hopper edge open
	# and the north rail over the west river opens onto Orrun's pulpit.
	for run: Vector2 in [Vector2(WEST_TOP_X, -12.5), Vector2(-11.7, -HINGE_X), Vector2(HINGE_X, 11.7), Vector2(12.5, EAST_END_X)]:
		for side: float in [-1.0, 1.0]:
			_rail(root, run, BZ + side * (DECK_HALF + 0.05), iron, brass, side < 0.0 and is_equal_approx(run.x, -11.7))
	# Riveted trestles: a pier in the aqueduct pool, cast trusses in both slag rivers.
	L.cylinder(root, "charging_bridge_pier", Vector3(-14.2, (DECK_Y - DECK_T) * 0.5, BZ), 0.42, DECK_Y - DECK_T, iron, true, 10)
	for x: float in [-10.0, 10.0]:
		for dz: float in [-0.8, 0.8]:
			_beam(root, "slag_trestle", Vector3(x - 1.2, -0.6, BZ + dz), Vector3(x, DECK_Y - DECK_T, BZ + dz), 0.13, iron)
			_beam(root, "slag_trestle", Vector3(x + 1.2, -0.6, BZ + dz), Vector3(x, DECK_Y - DECK_T, BZ + dz), 0.13, iron)
	_beam(root, "landing_strut", Vector3(12.55, 3.2, BZ), Vector3(14.0, DECK_Y - DECK_T, BZ), 0.12, iron)
	for x: float in [-HINGE_X, HINGE_X]:
		L.box(root, "bascule_hinge_block", Vector3(x, DECK_Y - 0.6, BZ), Vector3(0.9, 0.9, DECK_HALF * 2.0 + 0.5), m.dark, false)
		for dz: float in [-1.15, 1.15]:
			L.cylinder(root, "bascule_trunnion", Vector3(x, DECK_Y - 0.25, BZ + dz), 0.32, 0.3, brass, false, 12).rotation.x = PI * 0.5
			# Hydraulic rams fed by the quench line.
			_beam(root, "bascule_ram", Vector3(x * 1.08, DECK_Y - 3.2, BZ + dz), Vector3(x * 0.93, DECK_Y - 0.4, BZ + dz), 0.11, brass)
		var light: OmniLight3D = game._light(Vector3(x, DECK_Y + 2.4, BZ), Color("ffb070"), 1.5, 8.0)
		light.name = "bascule_lamp"
	# The two leaves.
	var leaves: Array = []
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "bascule_leaf_" + ("west" if side < 0.0 else "east")
		pivot.position = Vector3(side * HINGE_X, DECK_Y, BZ)
		root.add_child(pivot)
		var inward := -side
		L.box(pivot, "bascule_deck", Vector3(inward * HINGE_X * 0.5, -DECK_T * 0.5, 0), Vector3(HINGE_X, DECK_T, DECK_HALF * 2.0), iron)
		for dz: float in [-1.0, 1.0]:
			L.box(pivot, "bascule_rail", Vector3(inward * HINGE_X * 0.5, 0.55, dz * (DECK_HALF + 0.05)), Vector3(HINGE_X, 1.1, 0.1), iron)
			L.box(pivot, "bascule_rail_cap", Vector3(inward * HINGE_X * 0.5, 1.12, dz * (DECK_HALF + 0.05)), Vector3(HINGE_X, 0.06, 0.16), brass, false)
			L.box(pivot, "bascule_girder", Vector3(inward * HINGE_X * 0.5, -0.65, dz * 0.8), Vector3(HINGE_X, 0.6, 0.14), iron, false)
		L.box(pivot, "bascule_counterweight", Vector3(-inward * 0.9, -1.4, 0), Vector3(1.2, 1.6, 1.8), m.dark, false)
		L.box(pivot, "bascule_nose_plate", Vector3(inward * (HINGE_X - 0.1), -0.05, 0), Vector3(0.2, 0.12, DECK_HALF * 2.0), brass, false)
		leaves.append(pivot)
		var barrier := L.box(root, "bascule_barrier_" + ("west" if side < 0.0 else "east"),
			Vector3(side * (HINGE_X + 0.15), DECK_Y + 0.65, BZ), Vector3(0.18, 1.3, DECK_HALF * 2.0), iron) as StaticBody3D
		L.box(barrier, "barrier_chain_sign", Vector3(-side * 0.12, 0.2, 0), Vector3(0.05, 0.36, 1.2), m.ember, false)
		_label(barrier, "barrier_text", "BRIDGE UP", Vector3(-side * 0.16, 0.2, 0), 30, 0.005, Color("ffd486"), -side * PI * 0.5)
		works["barrier_" + str(int(side))] = barrier
	works.leaves = leaves
	# Steam at the hinges while the rams work.
	var jets: Array = []
	for x: float in [-HINGE_X, HINGE_X]:
		var jet := L.add_steam_jet(root, Vector3(x, DECK_Y - 1.4, BZ), Vector3.UP, Color(0.9, 0.95, 1.0, 0.45))
		jet.emitting = false
		jets.append(jet)
	works.hinge_jets = jets
	# Brass reveals on both wall doors.
	for wx: float in [-12.1, 12.1]:
		for dz: float in [-1.0, 1.0]:
			L.box(root, "charging_door_reveal", Vector3(wx, (DECK_Y + DOOR_TOP) * 0.5, BZ + dz * (DECK_HALF + 0.02)), Vector3(0.95, DOOR_TOP - DECK_Y, 0.08), brass, false)
	_hopper(game, root, st)
	_pulpit(game, root)
	_tally(game, root)
	# Signage readable from the valve deck and from the rim.
	var west := _label(root, "charging_bridge_sign", "CHARGING BRIDGE  ·  TO THE SMELTERY", Vector3(-12.66, DOOR_TOP + .12, BZ), 40, .0045, Color("ffd486"))
	Signs.board(west, -PI * .5, m)
	_label(root, "charging_bridge_sign_e", "CHARGING BRIDGE\nTO THE AQUEDUCT", Vector3(12.0, DOOR_TOP - 0.45, BZ), 34, 0.006, Color("76efe8"), -PI * 0.5)
	L.hanging_chain_lamp(game, root, Vector3(-14.2, DECK_Y + 4.4, BZ), 1.6, Color("ffcf8a"), 2.6, 9.0)
	L.hanging_chain_lamp(game, root, Vector3(13.3, DECK_Y + 3.4, BZ), 0.9, Color("ffcf8a"), 2.2, 7.0)
	L.focus_light(root, Vector3(0, 15.0, BZ + 3.0), Vector3(0, DECK_Y, BZ), Color("ffcf9a"), 3.2, 30.0, 0.4)
	game._enemy(Vector3(13.2, DECK_Y, BZ), false, "kiln_bridge_aco", false, "acolyte")


static func _rail(root: Node3D, run: Vector2, z: float, iron: Material, brass: Material, pulpit_gap: bool) -> void:
	var pieces: Array[Vector2] = [run]
	if pulpit_gap:
		pieces = [Vector2(run.x, PULPIT.x - 1.1), Vector2(PULPIT.x + 1.1, run.y)]
	for p: Vector2 in pieces:
		if p.y - p.x < 0.05:
			continue
		L.box(root, "charging_bridge_rail", Vector3((p.x + p.y) * 0.5, DECK_Y + 0.55, z), Vector3(p.y - p.x, 1.1, 0.1), iron)
		L.box(root, "charging_bridge_rail_cap", Vector3((p.x + p.y) * 0.5, DECK_Y + 1.12, z), Vector3(p.y - p.x, 0.06, 0.16), brass, false)


static func _hopper(game, root: Node3D, st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var c := HOPPER_RECT.get_center()
	L.slab(root, "ash_hopper", HOPPER_RECT, HOPPER_TOP, m.iron, HOPPER_TOP)
	L.box(root, "ash_hopper_lid_name_ash", Vector3(c.x, HOPPER_TOP + 0.02, c.y), Vector3(HOPPER_RECT.size.x - 0.3, 0.04, HOPPER_RECT.size.y - 0.3), m.ash, false)
	for i in 4:
		L.box(root, "ash_hopper_band", Vector3(c.x, 0.5 + 0.8 * float(i), c.y), Vector3(HOPPER_RECT.size.x + 0.08, 0.12, HOPPER_RECT.size.y + 0.08), m.brass, false)
	_label(root, "ash_hopper_stencil", "ASH HOPPER  ·  No 4", Vector3(HOPPER_RECT.end.x + 0.05, 1.9, c.y), 40, 0.006, Color("e8e2d4"), PI * 0.5)
	game._light(Vector3(c.x, HOPPER_TOP + 1.2, c.y), Color("ffb070"), 1.2, 5.0)
	game._pickup(Vector3(c.x + 0.4, HOPPER_TOP + 0.55, c.y + 0.6), "flask", "kiln_hopper_flask")
	_inspectable(game, root, "hopper_notice", Vector3(13.4, DECK_Y, BZ + 0.35), HOPPER_TITLE,
		"A tin plate riveted to the rail: NO RIDING THE ASH HOPPER. TWO BOYS BROKE LEGS THIS MONTH. — Yard-Reeve.\nUnder it, in chalk, a stoker's answer: THREE METRES, THEN THREE. BEND YOUR KNEES.",
		"HOPPER NOTICE — READ [E]")


static func _pulpit(game, root: Node3D) -> void:
	var m: Dictionary = game.mats
	var rect := Rect2(PULPIT.x - 1.1, BZ - DECK_HALF - 1.5, 2.2, 1.5)
	L.slab(root, "orrun_pulpit", rect, DECK_Y, m.iron, DECK_T)
	L.box(root, "orrun_pulpit_rail", Vector3(PULPIT.x, DECK_Y + 0.55, rect.position.y - 0.05), Vector3(2.3, 1.1, 0.1), m.iron)
	for x: float in [rect.position.x - 0.05, rect.end.x + 0.05]:
		L.box(root, "orrun_pulpit_rail", Vector3(x, DECK_Y + 0.55, rect.get_center().y - 0.05), Vector3(0.1, 1.1, 1.6), m.iron)
	_beam(root, "pulpit_bracket", Vector3(PULPIT.x, 2.0, rect.position.y + 0.2), Vector3(PULPIT.x, DECK_Y - DECK_T, rect.get_center().y), 0.12, m.iron)
	L.box(root, "pour_log_post", Vector3(PULPIT.x - 0.6, DECK_Y + 0.5, rect.position.y + 0.35), Vector3(0.22, 1.0, 0.22), m.timber)
	var desk := L.box(root, "pour_log_desk", Vector3(PULPIT.x - 0.6, DECK_Y + 1.05, rect.position.y + 0.35), Vector3(0.7, 0.06, 0.5), m.timber, false)
	desk.rotation.x = 0.3
	L.box(desk, "pour_log_pages", Vector3(0, 0.04, 0), Vector3(0.6, 0.02, 0.42), m.stone, false)
	# Speaking horn: one mouth, a pipe down to every crucible crew.
	var horn := L.cone(root, "orrun_speaking_horn", Vector3(PULPIT.x + 0.6, DECK_Y + 1.35, rect.position.y + 0.3), 0.07, 0.32, 0.7, m.brass, 12)
	horn.rotation.x = -PI * 0.5
	_beam(root, "speaking_pipe", Vector3(PULPIT.x + 0.6, DECK_Y + 1.35, rect.position.y + 0.65), Vector3(PULPIT.x + 0.6, -0.3, rect.position.y + 0.65), 0.05, m.brass)
	L.cylinder(root, "foreman_whistle", Vector3(PULPIT.x - 0.95, DECK_Y + 1.13, rect.position.y - 0.05), 0.03, 0.14, m.brass, false, 6).rotation.z = PI * 0.5
	game._light(Vector3(PULPIT.x, DECK_Y + 2.0, rect.get_center().y), Color("ffd9a8"), 1.4, 5.0)
	game._pickup(Vector3(PULPIT.x + 0.55, DECK_Y + 0.55, rect.get_center().y), "mana", "kiln_pulpit_mana")
	_inspectable(game, root, "orrun_pour_log", Vector3(PULPIT.x, DECK_Y, BZ - DECK_HALF - 0.4), PULPIT_TITLE,
		"The kiln-master's pulpit: from here one voice could call the pour over every crucible at once. The log is kept in a square, patient hand.\n'Third Bell. The King's men on the Rim. I called the pour. The Quench-masters froze the falls against me, so I sent the Ladle-crew down to break the ice.\nFourth night. The racks call my name. I have stopped answering. — O.'",
		"ORRUN'S POUR LOG — READ [E]")
	SD.add_echo_wisp(game, Transform3D(Basis.IDENTITY, Vector3(-3.0, DECK_Y, BZ)), "echo_bridge_runner", {
		"speaker": "BRIDGE-RUNNER — ECHO", "speaker_id": "echo", "color": "ffc98a", "radius": 2.4,
		"title": "THE BRIDGE-RUNNER",
		"line": "Don't look down at the racks, lad. Count the rivets. Everyone up here counts rivets.",
	})


static func _tally(game, root: Node3D) -> void:
	var m: Dictionary = game.mats
	var board := Vector3(-20.2, 3.02, -10.4)
	for dx: float in [-0.7, 0.7]:
		L.box(root, "tally_post", board + Vector3(dx, 1.1, 0), Vector3(0.14, 2.2, 0.14), m.timber)
	L.box(root, "tally_board", board + Vector3(0, 1.7, 0), Vector3(1.7, 1.0, 0.08), m.timber, false)
	for row in 4:
		for i in 9 - row * 2:
			var mark := L.box(root, "tally_mark", board + Vector3(-0.56 + 0.14 * float(i), 2.05 - 0.22 * float(row), 0.05), Vector3(0.02, 0.15, 0.01), m.stone, false)
			if i % 5 == 4:
				mark.rotation.z = 1.1
	L.box(root, "tally_mitten", board + Vector3(0.6, 1.35, 0.06), Vector3(0.12, 0.16, 0.03), m.ember, false)
	_inspectable(game, root, "stokers_tally", board + Vector3(0, 0, 0.9), TALLY_TITLE,
		"Chalk strokes in fives, one row for each stoking crew that climbed to the Charging Bridge. Third Bell night: FORTY-ONE HANDS UP. Beside it someone began the down-tally and stopped at nothing.\nPinned at the corner: a child's mitten, a canteen token, and a note in a big careful hand — 'MAM I WENT UP THE BRIDGE WITH DA. PERRIN.'",
		"THE STOKERS' TALLY — READ [E]")


static func _apply_bridge(root: Node3D, works: Dictionary) -> void:
	var angle := float(works.angle)
	for pivot: Variant in works.get("leaves", []):
		if is_instance_valid(pivot):
			var p := pivot as Node3D
			p.rotation.z = angle if p.position.x < 0.0 else -angle
	var lowered := angle <= 0.0001
	for key: String in ["barrier_-1", "barrier_1"]:
		var b: Variant = works.get(key)
		if is_instance_valid(b) and b is StaticBody3D:
			(b as StaticBody3D).collision_layer = 0 if lowered else L.LAYER_WORLD
			(b as Node3D).visible = not lowered


static func bridge_lowered(root: Node3D) -> bool:
	var works: Dictionary = root.get_meta("kiln_works", {})
	return float(works.get("angle", RAISED_ANGLE)) <= 0.0001


# =============================================================================
# The Trip-Hammer and the steam main
# =============================================================================

static func _trip_hammer(game, root: Node3D, st: Dictionary, works: Dictionary) -> void:
	var m: Dictionary = game.mats
	for dx: float in [-2.15, 2.15]:
		L.box(root, "trip_hammer_column", Vector3(HX + dx, 3.0, HZ), Vector3(0.5, 6.0, 0.9), m.iron)
		L.box(root, "trip_hammer_column_foot", Vector3(HX + dx, 0.15, HZ), Vector3(0.9, 0.3, 1.3), m.brass, false)
	L.box(root, "trip_hammer_crosshead", Vector3(HX, 6.25, HZ), Vector3(5.2, 0.7, 1.2), m.iron, false)
	L.cylinder(root, "trip_hammer_cylinder", Vector3(HX, 7.4, HZ), 0.75, 1.9, m.dark, false, 14)
	L.box(root, "trip_hammer_die", Vector3(HX, 0.13, HZ), Vector3(2.3, 0.04, 1.7), m.dark, false)
	var head := StaticBody3D.new()
	head.name = "trip_hammer_head"
	head.collision_layer = 0
	head.collision_mask = 0
	root.add_child(head)
	var head_vis := L.box(head, "head_block", Vector3(0, HEAD_SIZE.y * 0.5, 0), HEAD_SIZE, m.iron, false)
	head_vis.name = "head_block"
	L.box(head, "head_face", Vector3(0, 0.05, 0), Vector3(HEAD_SIZE.x - 0.1, 0.1, HEAD_SIZE.z - 0.1), m.cinder, false)
	L.box(head, "head_band", Vector3(0, HEAD_SIZE.y * 0.7, 0), Vector3(HEAD_SIZE.x + 0.06, 0.14, HEAD_SIZE.z + 0.06), m.brass, false)
	var rod := L.cylinder(head, "piston_rod", Vector3(0, HEAD_SIZE.y + 2.0, 0), 0.18, 4.0, m.iron, false, 10)
	rod.name = "piston_rod"
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = HEAD_SIZE
	cs.shape = shape
	cs.position.y = HEAD_SIZE.y * 0.5
	head.add_child(cs)
	head.set_meta("interact_hint", "TRIP-HAMMER — STILL STROKING ON THE OLD STEAM")
	works.head = head
	# Governor: frost seizes it (main.gd's frost hook treats it like a spout).
	var gov := L.box(root, "trip_hammer_governor", GOVERNOR, Vector3(0.6, 1.1, 0.7), m.brass, true, L.LAYER_TARGET) as StaticBody3D
	var feed := L.cylinder(root, "trip_hammer_steam_feed", GOVERNOR + Vector3(0, 1.4, 0), 0.16, 1.7, m.copper, false, 10)
	gov.set_meta("water_spout", true)
	gov.set_meta("stream", feed)
	gov.set_meta("frozen_timer", 0.0)
	gov.set_meta("interact_hint", "HAMMER GOVERNOR — FREEZE WITH FROST [RMB] TO SEIZE THE STROKE")
	gov.set_meta("rest_mats", [m.brass, m.copper])
	for i in 2:
		var ball := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.16
		s.height = 0.32
		ball.mesh = s
		ball.material_override = m.brass
		ball.position = Vector3(0.2, 0.75, -0.3 + 0.6 * float(i))
		gov.add_child(ball)
	works.governor = gov
	# Steam main: pipe out over the magma to the stop-cock on the outer catwalk.
	_beam(root, "steam_main_pipe", Vector3(HX + 2.4, 5.0, HZ), Vector3(STEAM_MAIN.x + 0.6, 5.0, HZ), 0.22, m.copper)
	_beam(root, "steam_main_drop", Vector3(STEAM_MAIN.x + 0.6, 5.0, HZ), Vector3(STEAM_MAIN.x + 0.6, STEAM_MAIN.y + 0.9, HZ), 0.22, m.copper)
	var wheel := L.cylinder(root, "steam_main_wheel", STEAM_MAIN + Vector3(0.6, 1.4, 0), 0.55, 0.1, m.brass, false, 14)
	wheel.rotation.z = PI * 0.5
	works.wheel = wheel
	game._light(STEAM_MAIN + Vector3(0, 2.2, 0), Color("ffb070"), 1.4, 5.0)
	_inspectable(game, root, "steam_main", STEAM_MAIN, STEAM_MAIN_TITLE, STEAM_MAIN_TEXT,
		"THE STEAM MAIN — SHUT THE HAMMER [E]", func() -> void: shut_steam_main(game))
	game._pickup(STEAM_MAIN + Vector3(0.2, 0.55, 1.6), "green", "kiln_steam_main_green")
	# Blowdown jets either side of the frame and the warning hiss at the head.
	var jets: Array = []
	for x: float in [12.6, 14.4, 16.2, 21.6, 22.6]:
		var dir := Vector3(1.0 if x < HX else -1.0, 0.5, 0.0)
		var jet := L.add_steam_jet(root, Vector3(x, 0.35, HZ), dir, Color(0.92, 0.96, 1.0, 0.6))
		jet.emitting = false
		jets.append(jet)
		L.box(root, "blowdown_nozzle", Vector3(x, 0.18, HZ), Vector3(0.3, 0.36, 0.3), m.brass, false)
	works.jets = jets
	L.box(root, "blowdown_lane_paint", Vector3(LANE.get_center().x, 0.012, HZ - 0.86), Vector3(LANE.size.x, 0.02, 0.1), m.ember, false)
	L.box(root, "blowdown_lane_paint", Vector3(LANE.get_center().x, 0.012, HZ + 0.86), Vector3(LANE.size.x, 0.02, 0.1), m.ember, false)
	var hiss := L.add_steam_jet(head, Vector3(0, HEAD_SIZE.y + 0.2, 0), Vector3.UP, Color(0.95, 0.97, 1.0, 0.5))
	hiss.emitting = false
	works.hiss = hiss
	L.focus_light(root, Vector3(HX - 3.0, 7.5, HZ + 2.5), Vector3(HX, 0.5, HZ), Color("ff9a5a"), 3.6, 30.0, 0.4)
	var anvil := _inspectable(game, root, "hammermen_anvil", Vector3(15.8, 0, HZ + 1.6), ANVIL_TITLE,
		"Chalked round the anvil-block at a child's height: COLL. PERRIN. LUCE. LITTLE WILLA. The hammermen wrote their children here 'so the hammer knows whose father stands beside it.'\nThe stroke never stopped for a name. The chalk ends in a scorch.",
		"THE HAMMERMEN'S ANVIL — READ [E]")

	if "bonaval_return" in game.story_flags and not st.get("steam_main_shut", false):
		anvil.interact_hint = "[ E ] STRIKE BONAVAL’S SIGNAL ON THE ANVIL"
		anvil.on_read = _signal_hammermen.bind(game)


static func _signal_hammermen(game) -> void:
	if L.chapter_state(game).get("steam_main_shut", false):
		return
	var source := Vector3(15.8, 1, HZ + 1.6)
	game._sound_at("maul", source, .72)
	for delay in [.78, 1.14]:
		var echo: Tween = game.level_root.create_tween()
		echo.tween_interval(delay)
		echo.tween_callback(game._sound_at.bind("maul", source, 1.32))
	# Commit the stop immediately so a save between the blows is durable.
	shut_steam_main(game, true)


static func shut_steam_main(game, signal_received := false) -> void:
	var root: Node3D = game.level_root
	var st := L.chapter_state(game)
	if bool(st.get("steam_main_shut", false)):
		return
	st.steam_main_shut = true
	var works: Dictionary = root.get_meta("kiln_works", {})
	var wheel: Variant = works.get("wheel")
	if is_instance_valid(wheel) and wheel is Node3D:
		(wheel as Node3D).create_tween().tween_property(wheel, "rotation:x", TAU, 1.2)
	game._sound_at("lever", STEAM_MAIN + Vector3.UP)
	game._sound_at("quench_hiss", Vector3(HX, 3.0, HZ), 0.7)
	_banner(game, "STEAM MAIN SHUT — THE HAMMER RESTS", Color("ffd875"))
	if signal_received:
		game._story_event("bonaval_answer", "THE FOURTH BLOW",
			"One long, two short. I lifted the mallet for a fourth and heard it fall across the slag instead. The wheel turned in the dark. Whoever stayed behind to shut the steam off, I hope you got out.",
			"AN ANSWER FROM THE CATWALK  •  THE HAMMER IS QUIET")
	elif game.has_method("_story_event"):
		game._story_event("kiln_steam_main", STEAM_MAIN_TITLE, "I shut the steam main the hammermen once shut themselves. The trip-hammer over the ore rail hangs raised and quiet now.", "")
	for entry: Dictionary in game.inscriptions:
		if entry.get("id") == "hammermen_anvil":
			entry.interact_hint = "THE HAMMERMEN'S ANVIL — READ [E]"
			entry.erase("on_read")
	_refresh_steam_hint(works, true)


static func _refresh_steam_hint(works: Dictionary, shut: bool) -> void:
	var entry: Variant = works.get("steam_entry")
	if entry is Dictionary:
		(entry as Dictionary)["interact_hint"] = "THE STEAM MAIN — SHUT" if shut else "THE STEAM MAIN — SHUT THE HAMMER [E]"


static func head_bottom(t: float) -> float:
	if t < RISE_END:
		return lerpf(HEAD_DOWN, HEAD_UP, smoothstep(0.0, 1.0, t / RISE_END))
	if t < SLAM_AT:
		return HEAD_UP
	if t < SLAM_END:
		var k := (t - SLAM_AT) / (SLAM_END - SLAM_AT)
		return lerpf(HEAD_UP, HEAD_DOWN, k * k)
	return HEAD_DOWN


static func hammer_state(root: Node3D) -> Dictionary:
	var works: Dictionary = root.get_meta("kiln_works", {})
	var head: Variant = works.get("head")
	return {"t": float(works.get("t", 0.0)), "bottom": (head as Node3D).position.y if is_instance_valid(head) else -1.0,
		"frozen": float(works.get("frozen", 0.0)), "solid": is_instance_valid(head) and (head as StaticBody3D).collision_layer != 0}


# =============================================================================
# Live step
# =============================================================================

static func step(game, root: Node3D, st: Dictionary, delta: float) -> void:
	if not is_instance_valid(root) or not root.is_inside_tree() or root != game.level_root:
		return
	var works: Dictionary = root.get_meta("kiln_works", {})
	if works.is_empty():
		return
	_step_bridge(game, root, st, works, delta)
	_apply_hammer(game, root, st, works, delta)


static func _step_bridge(game, root: Node3D, st: Dictionary, works: Dictionary, delta: float) -> void:
	if not bool(st.get("trough_flooded", false)) or float(works.angle) <= 0.0:
		return
	if not bool(works.lowering):
		works.lowering = true
		game._sound_at("gate_grind", Vector3(0, DECK_Y, BZ), 0.8)
		for jet: Variant in works.get("hinge_jets", []):
			if is_instance_valid(jet):
				(jet as GPUParticles3D).emitting = true
		_banner(game, "QUENCH PRESSURE — THE CHARGING BRIDGE LOWERS", Color("8ce8f5"))
	works.angle = maxf(0.0, float(works.angle) - RAISED_ANGLE / LOWER_TIME * delta)
	_apply_bridge(root, works)
	if float(works.angle) <= 0.0:
		game._sound_at("iron_release", Vector3(0, DECK_Y, BZ))
		for jet: Variant in works.get("hinge_jets", []):
			if is_instance_valid(jet):
				(jet as GPUParticles3D).emitting = false
		if game.has_method("_story_event"):
			game._story_event("kiln_charging_bridge", "THE CHARGING BRIDGE", "The quench water drove the old rams and the bascule came down over the Crucible Hall. The stokers' road runs straight from the valve deck to the Smeltery hopper now.", "THE CHARGING BRIDGE IS DOWN — A ROAD TO THE SMELTERY")


static func _apply_hammer(game, root: Node3D, st: Dictionary, works: Dictionary, delta: float) -> void:
	var head: Variant = works.get("head")
	if not is_instance_valid(head):
		return
	var body := head as StaticBody3D
	var shut := bool(st.get("steam_main_shut", false))
	_refresh_steam_hint(works, shut)
	var frozen := _step_governor(game, works, delta)
	var t := float(works.t)
	if shut:
		# Parked raised for good: finish any stroke, rise once, then hold.
		if t >= SLAM_AT:
			t += delta
			if t >= CYCLE:
				t = 0.0
		else:
			t = minf(t + delta, RISE_END) if t < RISE_END else RISE_END
	elif frozen and t >= RISE_END and t < SLAM_AT:
		pass
	else:
		var before := t
		t += delta
		if before < SLAM_END and t >= SLAM_END:
			works.t = t
			_slam(game, root, works)
		if t >= CYCLE:
			t -= CYCLE
			works.slammed = false
			works.scalded = false
			works.hissed = false
			works.head_clear = true
	works.t = t
	var bottom := head_bottom(t)
	body.position = Vector3(HX, bottom, HZ)
	var resting := t >= SLAM_END
	body.collision_layer = L.LAYER_WORLD if resting and bool(works.head_clear) and not shut else 0
	# Warning hiss half a second before the stroke; blowdown after it.
	var hiss: Variant = works.get("hiss")
	var warn := not shut and not frozen and t >= SLAM_AT - 0.5 and t < SLAM_AT
	if is_instance_valid(hiss):
		(hiss as GPUParticles3D).emitting = warn
	if warn and not bool(works.hissed):
		works.hissed = true
		game._sound_at("steam_ram", Vector3(HX, HEAD_UP + 1.0, HZ), 1.1)
	var blowing := not shut and t >= SLAM_END
	for jet: Variant in works.get("jets", []):
		if is_instance_valid(jet):
			(jet as GPUParticles3D).emitting = blowing
	if blowing and t >= SLAM_END + 0.05 and not bool(works.scalded):
		works.scalded = true
		_scald(game, root)
	_guard_cart(game, bottom)


static func _step_governor(game, works: Dictionary, delta: float) -> bool:
	var gov: Variant = works.get("governor")
	if not is_instance_valid(gov):
		return false
	var g := gov as StaticBody3D
	var timer := float(g.get_meta("frozen_timer", 0.0))
	var was := float(works.frozen)
	if timer > was + 0.5:
		game._message("HAMMER GOVERNOR FROZEN — THE STROKE SEIZES (12s)", 2.2)
		_banner(game, "TRIP-HAMMER SEIZED", Color("8ce8f5"))
	if timer > 0.0:
		timer = maxf(0.0, timer - delta)
		g.set_meta("frozen_timer", timer)
		if timer <= 0.0:
			var rest: Array = g.get_meta("rest_mats", [])
			g.collision_layer = L.LAYER_TARGET
			if rest.size() >= 2:
				(g.get_child(0) as MeshInstance3D).material_override = rest[0]
				var feed: Variant = g.get_meta("stream", null)
				if is_instance_valid(feed):
					((feed as Node).get_child(0) as MeshInstance3D).material_override = rest[1]
	works.frozen = timer
	return timer > 0.0


static func _in_footprint(p: Vector3, pad: float) -> bool:
	return absf(p.x - HX) < HEAD_SIZE.x * 0.5 + pad and absf(p.z - HZ) < HEAD_SIZE.z * 0.5 + pad and p.y < 1.6


static func _slam(game, root: Node3D, works: Dictionary) -> void:
	works.slammed = true
	var impact := Vector3(HX, 0.3, HZ)
	game._sound_at("maul", impact, 0.62)
	Visuals.spawn_dust_burst(root, impact, Vector3.UP, "sparks", 911)
	var occupied := false
	if is_instance_valid(game.player) and int(game.hp) > 0 and _in_footprint(game.player.global_position, 0.35):
		occupied = true
		var side := 1.0 if game.player.global_position.z >= HZ else -1.0
		game.player.global_position.z = HZ + side * (HEAD_SIZE.z * 0.5 + 0.6)
		game._hurt(CRUSH_PLAYER, impact, Color("ff7832"), null, 1)
		if game.get("camera_shake") is float:
			game.camera_shake = maxf(float(game.camera_shake), 0.3)
	var crushed := false
	for e: Variant in game.enemies.duplicate():
		if not is_instance_valid(e) or not e is CharacterBody3D or bool((e as Node).get_meta("boss", false)):
			continue
		if _in_footprint((e as Node3D).global_position, 0.4):
			occupied = true
			crushed = true
			game._damage_enemy(e, CRUSH_ENEMY)
	if crushed:
		_banner(game, "TRIP-HAMMER CRUSH!", Color("ff7832"))
	var cart: Variant = game.ore_cart
	if is_instance_valid(cart) and cart is RigidBody3D:
		var c := cart as RigidBody3D
		if absf(c.global_position.z - HZ) < CART_HALF + HEAD_SIZE.z * 0.5 and absf(c.global_position.x - HX) < 1.5:
			occupied = true
			var away := 1.0 if c.global_position.z >= HZ else -1.0
			c.global_position.z = HZ + away * (CART_HALF + HEAD_SIZE.z * 0.5 + 0.05)
			c.linear_velocity = Vector3(0, 0, away * 4.0)
			game._message("THE HAMMER CATCHES THE CART — TIME THE STROKE", 2.0)
	works.head_clear = not occupied


## A lowered head is a wall to the cart: throw it back the way it came.
static func _guard_cart(game, bottom: float) -> void:
	if bottom >= 1.35:
		return
	var cart: Variant = game.ore_cart
	if not is_instance_valid(cart) or not cart is RigidBody3D:
		return
	var c := cart as RigidBody3D
	if absf(c.global_position.x - HX) > 1.5:
		return
	var dz := c.global_position.z - HZ
	var reach := CART_HALF + HEAD_SIZE.z * 0.5
	if absf(dz) >= reach:
		return
	var away := 1.0 if dz >= 0.0 else -1.0
	var v := c.linear_velocity
	if v.z * away < 0.0 or absf(dz) < reach - 0.25:
		c.global_position.z = HZ + away * (reach + 0.02)
		c.linear_velocity = Vector3(v.x, v.y, absf(v.z) * 0.35 * away)
		game._sound_at("hit", c.global_position)


static func _scald(game, root: Node3D) -> void:
	var p: Vector3 = game.player.global_position
	if int(game.hp) > 0 and LANE.has_point(Vector2(p.x, p.z)) and p.y < 2.0 and not _in_footprint(p, 0.35):
		game._hurt(SCALD_PLAYER, Vector3(HX, 0.8, HZ), Color("e8f4ff"), null, 1)
		game._message("SCALDED — THE HAMMER BLOWS DOWN AFTER EVERY STROKE", 1.6)
	for e: Variant in game.enemies.duplicate():
		if not is_instance_valid(e) or bool((e as Node).get_meta("boss", false)):
			continue
		var ep := (e as Node3D).global_position
		if LANE.has_point(Vector2(ep.x, ep.z)) and ep.y < 2.0 and not _in_footprint(ep, 0.4):
			game._damage_enemy(e, SCALD_ENEMY)
	Visuals.spawn_impact_light(root, Vector3(HX, 1.0, HZ), Color("e8f4ff"), 1.6, 9.0, 0.5)


# =============================================================================
# Small helpers (local copies so this file stands alone)
# =============================================================================

static func _beam(parent: Node3D, node_name: String, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = maxf(a.distance_to(b), 0.01)
	cyl.radial_segments = 8
	mi.mesh = cyl
	mi.material_override = mat
	parent.add_child(mi)
	var dir := (b - a).normalized() if a.distance_to(b) > 0.001 else Vector3.UP
	var ref := Vector3.FORWARD if absf(dir.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x := ref.cross(dir).normalized()
	mi.transform = Transform3D(Basis(x, dir, x.cross(dir)), (a + b) * 0.5)
	return mi


static func _label(parent: Node3D, node_name: String, text: String, pos: Vector3, size: int, pixel: float, color: Color, yaw: float = 0.0) -> Label3D:
	var lbl := Label3D.new()
	lbl.name = node_name
	lbl.text = text
	lbl.position = pos
	lbl.rotation.y = yaw
	lbl.font_size = size
	lbl.pixel_size = pixel
	lbl.modulate = color
	lbl.outline_size = 6
	lbl.outline_modulate = Color("120c14")
	lbl.shaded = false
	parent.add_child(lbl)
	return lbl


static func _inspectable(game, root: Node3D, node_id: String, anchor_pos: Vector3, title: String, writing: String, hint: String, on_read: Callable = Callable()) -> Dictionary:
	var anchor := Marker3D.new()
	anchor.name = "inspect_" + node_id
	anchor.position = anchor_pos
	root.add_child(anchor)
	var entry := {"id": node_id, "kind": "kiln_inspect", "node": anchor, "title": title, "writing": writing, "interact_hint": hint}
	if on_read.is_valid():
		entry["on_read"] = on_read
	game.inscriptions.append(entry)
	if node_id == "steam_main":
		var works: Dictionary = root.get_meta("kiln_works", {})
		works["steam_entry"] = entry
	return entry


static func _banner(game, text: String, color: Color) -> void:
	var narrative: Variant = game.get("narrative")
	if narrative is Object and is_instance_valid(narrative) and (narrative as Object).has_method("show_style_banner"):
		(narrative as Object).call("show_style_banner", text, color)
