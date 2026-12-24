extends RefCounted

## Chapter IV, the Hollow: the Customs House of the inverted Lower Ward.
## On Tithe night the Customs House stamped every evacuation pass DEPARTED
## while the rafts stayed moored. Quartermaster Hollis Brand hid in the bonded
## cage and has been there since. File the truth in the Departures Cabinet
## (moon that saw it, crown that willed it, skull that paid it) and he opens
## his stair. A rotten slat in the cage is the rough way through.
##
## Footprint x -60..-22, z -16..16, floor y 0. East door z -3..3 at x -22.
## Runtime refs live in game.level_root metadata "hollow_customs".
const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Brand = preload("res://scripts/depth/brand.gd")
const META := "hollow_customs"
const AMBER := Color("ffc27a")
const TEAL := Color("7fe6dc")
const RED := Color("ff8a6a")
const ASH := Color("cfc4b4")
const BAR := "customs_cage_slats"
const H := 7.0
const QUARTERMASTER := Vector3(-49.2, 0, 0)
const ROUTE := Vector3(-56.5, 0, 0)
const CAGE_GATE := Vector3(-50, 0, 0)
const DRAWERS := {
	"moon": Vector3(-48.2, 0, -3.9),
	"crown": Vector3(-46.6, 0, -3.9),
	"skull": Vector3(-45.0, 0, -3.9),
}
const DRAWER_LABEL := {
	"moon": "MOON  ·  THAT SAW IT",
	"crown": "CROWN  ·  THAT WILLED IT",
	"skull": "SKULL  ·  THAT PAID IT",
}
## id: [stand position, drawer it belongs in, title, where it lies]
const DOCKETS := {
	"raft_tally": [Vector3(-44, 0, 8.3), "moon", "THE RAFT TALLY", "EVIDENCE ROOM"],
	"portcullis_order": [Vector3(-56.4, 0, 11.6), "crown", "THE PORTCULLIS ORDER", "EVIDENCE ROOM STRONGBOX"],
	"crown_ledger": [Vector3(-32.6, 0, -4.0), "crown", "THE DEPARTURES LEDGER", "CUSTOMS COUNTER"],
	"hesk_pass": [Vector3(-44, 0, -8.3), "skull", "THE HESK PASS", "CLERKS’ OFFICE"],
	"ilse_slip": [Vector3(-56.6, 0, -8.4), "skull", "A STRUCK ENTRY", "CLERKS’ OFFICE BIN"],
}
const ORDER := ["moon", "crown", "skull"]


# --- Construction -----------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var room := {"lamps": [], "dockets": {}, "drawers": {}, "phase": "calm", "spawned": {}}
	_shell(root, m)
	_hall(game, root, m)
	_counter(game, root, m)
	_offices(game, root, m, room)
	_cabinet(root, m, room)
	_cage(game, root, m, room)
	room.sky = _sky_sea(game, root, m)
	for lamp_pos: Vector3 in [Vector3(-28, 6.6, -8), Vector3(-28, 6.6, 8), Vector3(-42, 6.6, 0)]:
		var lamp := L.hanging_chain_lamp(game, root, lamp_pos, 2.2, AMBER, 3.2, 11)
		room.lamps.append(lamp)
	# Keep the working counter readable even when the tide gutters the lamps.
	for side in [-1, 1]:
		var post := Vector3(-33.4, 2.3, side * 2.7)
		L.cylinder(root, "counter_lens", post, .18, .48, m.ember)
		L.cylinder(root, "counter_hood", post + Vector3.UP * .3, .29, .12, m.brass)
		game._light(post + Vector3.RIGHT * .45, AMBER, 4.5, 8)
	game._light(Vector3(-36, 3, 0), TEAL, 3.5, 8)
	room.lights = [
		game._light(Vector3(-46.6, 2.6, -2.2), TEAL, 1.6, 5.0),
		game._light(Vector3(-44, 2.4, 10), AMBER, 1.4, 6.5),
		game._light(Vector3(-44, 2.4, -10), AMBER, 1.4, 6.5),
		game._light(Vector3(-55, 2.6, 0), RED, 1.2, 6.0),
	]
	game.level_root.set_meta(META, room)
	_sync(game, st, false)
	Brand.load_legacy(st)


static func _shell(root: Node3D, m: Dictionary) -> void:
	L.slab(root, "customs_floor", Rect2(-60, -16, 38, 32), 0, m.floor)
	L.box(root, "customs_north_wall", Vector3(-41, H * .5, -15.5), Vector3(38, H, 1), m.dark)
	L.box(root, "customs_south_wall", Vector3(-41, H * .5, 15.5), Vector3(38, H, 1), m.dark)
	L.box(root, "customs_west_wall", Vector3(-59.5, H * .5, 0), Vector3(1, H, 30), m.dark)
	# East frontage. The doorway z -3..3 stays open down to the floor.
	for z: float in [-9.5, 9.5]:
		L.box(root, "customs_east_wall", Vector3(-22.5, H * .5, z), Vector3(1, H, 13), m.dark)
	L.box(root, "customs_east_lintel", Vector3(-22.5, 5.9, 0), Vector3(1, 2.2, 6), m.dark)
	L.archway(root, "customs_east_arch", Vector3(-22.5, 0, 0), 7.2, 4.6, .9, m.stone, m.brass, PI * .5)
	_sign(root, Vector3(-21.7, 5.2, 0), PI * .5, "CUSTOMS HOUSE  ·  LOWER WARD", AMBER, m.iron)
	_sign(root, Vector3(-23.3, 5.2, 0), -PI * .5, "DEPARTURES  ·  ALL PASSES TO BE STAMPED", AMBER, m.iron)
	# Office partitions with doors at x -42..-40.
	for z: float in [-5, 5]:
		L.box(root, "office_wall", Vector3(-51, H * .5, z), Vector3(18, H, .4), m.dark)
		L.box(root, "office_wall", Vector3(-37, H * .5, z), Vector3(6, H, .4), m.dark)
		L.box(root, "office_lintel", Vector3(-41, 5.25, z), Vector3(2, 3.5, .4), m.dark)
		L.box(root, "door_trim", Vector3(-41, 3.5, z), Vector3(2.2, .12, .5), m.brass, false)
	for z: float in [-10.5, 10.5]:
		L.box(root, "office_front", Vector3(-34, H * .5, z), Vector3(.4, H, 11), m.dark)
	# Roof beams only: the sky sea hangs above where the roof was.
	for x: float in [-56, -48, -40, -32, -25]:
		L.box(root, "roof_beam", Vector3(x, H + .2, 0), Vector3(.5, .45, 31), m.timber, false)


static func _hall(game, root: Node3D, m: Dictionary) -> void:
	# Departures hall: queue posts, benches and the hollow who waited here.
	for z: float in [-12, -7, 7, 12]:
		for x: float in [-31, -28.5, -26]:
			L.cylinder(root, "queue_post", Vector3(x, .5, z), .08, 1, m.brass, false, 8)
		var rope := L.box(root, "queue_rope", Vector3(-28.5, .92, z), Vector3(5, .05, .05), m.blood, false)
		rope.rotation.z = .02
	for z: float in [-13.8, 13.8]:
		L.box(root, "bench", Vector3(-28, .45, z), Vector3(8, .14, .7), m.timber)
	var seats := [Vector3(-31, 0, -13.6), Vector3(-29.4, 0, -13.6), Vector3(-26.3, 0, 13.6),
		Vector3(-27.2, 0, -10.2), Vector3(-29.8, 0, 9.6), Vector3(-25.4, 0, -6.4)]
	for i in seats.size():
		_hollow_figure(root, seats[i], i, m)
	var bundles := [Vector3(-24.4, 0, 6.2), Vector3(-25.2, 0, 7.1), Vector3(-32.6, 0, 11.3), Vector3(-24.6, 0, -12.8)]
	for b: Vector3 in bundles:
		L.box(root, "bundle", b + Vector3.UP * .25, Vector3(.7, .5, .5), m.clay, false).rotation.y = b.x
	game._inscription(Vector3(-24, 0, -14.2), "THE DEPARTURES BOARD",
		"RAFT I  DEPARTED.  RAFT II  DEPARTED.  RAFT III  DEPARTED.  Forty-one rafts. Every line in one clerk’s hand, every line dated before the Third Bell had rung.")
	game._inscription(Vector3(-24, 0, 14.2), "CUSTOMS NOTICE",
		"BY ORDER OF THE CROWN. Present your Register entry at the counter. Passes will be stamped DEPARTED on boarding. Bundles of more than one stone will be held in bond. Below, in tar: THEY STAMPED US BEFORE WE MOVED.")
	game._torch(Vector3(-23.6, 2, -4.4))
	game._torch(Vector3(-23.6, 2, 4.4))
	L.add_trigger_volume(game, Vector3(-26, 1.5, 0), Vector3(2, 3, 6), "customs_enter", "",
		"customs_house", "THE CUSTOMS HOUSE",
		"The Lower Ward hangs upside down under a sea of black water, and the Customs House hangs with it. On Tithe night this is where the Lower Ward queued with their bundles to be stamped for rafts that never floated. Somebody is still behind the bonded cage.",
		"THE CUSTOMS HOUSE\nSomeone is alive behind the bonded cage.", "bell")


static func _hollow_figure(root: Node3D, pos: Vector3, i: int, m: Dictionary) -> void:
	var body := Node3D.new()
	body.name = "hollow_queuer"
	body.position = pos
	body.rotation.y = float(i) * 1.7
	root.add_child(body)
	var seated := i < 3
	var torso_y := .78 if seated else 1.05
	L.cylinder(body, "ash_torso", Vector3.UP * torso_y, .24, .8, m.ash, false, 8)
	L.cylinder(body, "ash_head", Vector3.UP * (torso_y + .58), .16, .3, m.ash, false, 8)
	if not seated:
		L.cylinder(body, "ash_legs", Vector3.UP * .33, .17, .66, m.ash, false, 8)
	var words := ["…we were written down…", "…third bell…", "…room for four…", "…stamped…", "…the rafts are coming…", "…hold my place…"]
	var whisper := Label3D.new()
	whisper.text = words[i % words.size()]
	whisper.position = Vector3.UP * (torso_y + 1.0)
	whisper.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	whisper.font_size = 30
	whisper.pixel_size = .004
	whisper.modulate = Color(ASH, .7)
	whisper.outline_size = 6
	body.add_child(whisper)


static func _counter(game, root: Node3D, m: Dictionary) -> void:
	# The customs counter, with screens, and a raised boom over the barrier gap.
	for z: float in [-3.5, 3.5]:
		L.box(root, "customs_counter", Vector3(-34, .55, z), Vector3(1.2, 1.1, 3), m.timber)
		L.box(root, "counter_screen", Vector3(-34, 2.6, z), Vector3(.12, 3, 3), m.iron)
		L.box(root, "counter_header", Vector3(-34, 5.5, z), Vector3(.4, 3, 3), m.dark)
		for dz: float in [-1, 0, 1]:
			L.box(root, "screen_bar", Vector3(-33.9, 2.6, z + dz), Vector3(.16, 3, .06), m.brass, false)
	L.box(root, "barrier_header", Vector3(-34, 5.5, 0), Vector3(.4, 3, 4), m.dark)
	var boom := L.box(root, "customs_boom", Vector3(-34, 3.3, -1.6), Vector3(.14, 2.6, .14), m.blood, false)
	boom.rotation.x = -.35
	L.cylinder(root, "stamp_rack", Vector3(-33.2, 1.2, 4.6), .18, .2, m.brass, false, 10)
	for i in 3:
		L.cylinder(root, "stamp", Vector3(-33.2 + (i - 1) * .2, 1.25, 3.2), .05, .2, m.iron, false, 8)
	_sign(root, Vector3(-33.3, 4.15, 0), PI * .5, "PRESENT YOUR ENTRY", AMBER, m.iron)
	_sign(root, Vector3(-34.7, 4.15, 0), -PI * .5, "INSPECTION HALL", AMBER, m.iron)
	game._inscription(Vector3(-38, 0, 4.4), "CHALK ON THE FLOOR",
		"A child’s chalk, low on the flagstones: WE WERE WRITTEN DOWN SO WE WOULD NOT BE LEFT. Four handprints beside it. The smallest is barely a smudge.")


static func _offices(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	# North: the clerks’ office, with a loft of bonded files.
	for x: float in [-52, -46.5, -38]:
		for z: float in [-14.6]:
			L.box(root, "file_shelf", Vector3(x, 1.6, z), Vector3(3.6, 3.2, .7), m.timber, true)
	L.box(root, "clerk_desk", Vector3(-44, .45, -9.6), Vector3(2.2, .9, 1.1), m.timber)
	L.box(root, "clerk_desk", Vector3(-50, .45, -9.6), Vector3(2.2, .9, 1.1), m.timber)
	L.cylinder(root, "waste_bin", Vector3(-57.2, .35, -9.2), .32, .7, m.iron, true, 10)
	L.staircase(root, "file_loft_stair", Vector3(-38.5, 0, -12.3), Vector3(-46, 3, -12.3), 2.0, m.timber, m.iron)
	L.slab(root, "file_loft", Rect2(-58.8, -15, 12.8, 3.9), 3, m.timber, .3)
	for x: float in [-56, -51]:
		L.box(root, "loft_shelf", Vector3(x, 4.2, -14.6), Vector3(3.4, 2.4, .6), m.timber, false)
	game._pickup(Vector3(-57.4, 3.6, -13), "mana", "customs_loft_mana")
	game._inscription(Vector3(-53.5, 3, -12.2), "THE CLERKS’ ROTA",
		"Tithe night: four clerks on the counter, one on the stamps. Overtime paid by the Register. Below, scratched with a nib: I stamped Widow Orrin DEPARTED while she was still holding my hand across the counter.")
	game._light(Vector3(-53, 5.4, -13.2), AMBER, 1.1, 6)
	# South: the evidence room, where bonded bundles and the quay records went.
	L.box(root, "evidence_table", Vector3(-44, .45, 9.6), Vector3(2.6, .9, 1.2), m.timber)
	L.box(root, "raft_plank", Vector3(-44, .95, 9.6), Vector3(2.2, .08, .4), m.timber, false)
	L.box(root, "strongbox", Vector3(-57.4, .45, 12.2), Vector3(1.1, .9, .8), m.iron)
	var mark := Label3D.new()
	mark.text = "⚷ C"
	mark.position = Vector3(-56.82, .6, 12.2)
	mark.rotation.y = PI * .5
	mark.font_size = 40
	mark.pixel_size = .004
	mark.modulate = AMBER
	root.add_child(mark)
	for p: Vector3 in [Vector3(-52, 0, 14.2), Vector3(-48.5, 0, 14.4), Vector3(-37, 0, 13.8), Vector3(-55.6, 0, 7)]:
		L.box(root, "bonded_crate", p + Vector3.UP * .5, Vector3(1.1, 1, 1.1), m.timber, true).rotation.y = p.z * .3
	game._pot(Vector3(-38.8, 0, 7.2), "customs_pot_0", "flask")
	game._pot(Vector3(-50.4, 0, 7.3), "customs_pot_1", "mana")
	game._inscription(Vector3(-36, 0, 6), "HELD IN BOND",
		"Tags on the bundles: HESK. ORRIN. MARLOW. TALLIS. Each tag reads CLAIM ON ARRIVAL. A child’s doll is tied to the Hesk bundle by its arm, the way you tie something you mean to come back for.")
	# Docket props.
	for id: String in DOCKETS:
		var spec: Array = DOCKETS[id]
		var top: Vector3 = {
			"hesk_pass": Vector3(-44, .93, -9.5),
			"raft_tally": Vector3(-44, 1.0, 9.6),
			"ilse_slip": Vector3(-57.2, .74, -9.2),
			"portcullis_order": Vector3(-57.4, .93, 12.2),
			"crown_ledger": Vector3(-33.5, 1.13, -3.6),
		}[id]
		var folder := L.box(root, "docket_" + id, top, Vector3(.42, .05, .3), m.clay if id != "crown_ledger" else m.blood, false)
		L.box(folder, "docket_tie", Vector3(0, .03, 0), Vector3(.44, .01, .04), m.ember, false)
		room.dockets[id] = folder


static func _cabinet(root: Node3D, m: Dictionary, room: Dictionary) -> void:
	# The Departures Cabinet, against the clerks’ wall of the inspection hall.
	L.box(root, "departures_cabinet", Vector3(-46.6, 1.3, -4.45), Vector3(5, 2.6, .7), m.timber)
	_sign(root, Vector3(-46.6, 2.9, -4.06), 0, "DEPARTURES  ·  FILE BY THE BELL", AMBER, m.iron)
	for key: String in ORDER:
		var p: Vector3 = DRAWERS[key]
		var drawer := Node3D.new()
		drawer.name = "drawer_" + key
		drawer.position = Vector3(p.x, 1.05, -4.05)
		root.add_child(drawer)
		L.box(drawer, "drawer_front", Vector3.ZERO, Vector3(1.3, .7, .1), m.dark, false)
		L.box(drawer, "drawer_pull", Vector3(0, 0, .08), Vector3(.4, .06, .06), m.brass, false)
		var folder := L.box(drawer, "filed_docket", Vector3(0, .32, -.25), Vector3(.42, .05, .3), m.clay, false)
		folder.visible = false
		var tag := Label3D.new()
		tag.text = DRAWER_LABEL[key].replace("  ·  ", "\n")
		tag.position = Vector3(0, .1, .06)
		tag.font_size = 30
		tag.pixel_size = .0036
		tag.modulate = ASH
		tag.outline_size = 5
		drawer.add_child(tag)
		room.drawers[key] = {"node": drawer, "folder": folder, "tag": tag}


static func _cage(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	# Bonded cage across the west end. Gate z -1.5..1.5, rotten slats at z 3.6.
	L.box(root, "cage_grille", Vector3(-50, H * .5, -3.25), Vector3(.3, H, 3.5), m.iron)
	L.box(root, "cage_grille", Vector3(-50, H * .5, 2.15), Vector3(.3, H, 1.3), m.iron)
	L.box(root, "cage_grille", Vector3(-50, H * .5, 4.7), Vector3(.3, H, .6), m.iron)
	L.box(root, "cage_grille", Vector3(-50, 4.7, 3.6), Vector3(.3, 4.6, 1.6), m.iron)
	L.box(root, "cage_header", Vector3(-50, 5.25, 0), Vector3(.3, 3.5, 3), m.iron)
	L.add_rotten_barricade(game, Vector3(-50, 1.2, 3.6), BAR, Vector3(.45, 2.4, 1.6))
	if not game.breakables.is_empty() and game.breakables.back().get_meta("id", "") == BAR:
		game.breakables.back().set_meta("interact_hint", "ROTTEN CAGE SLATS  •  SMASH [1/2/3]")
	var gate := L.box(root, "cage_gate", CAGE_GATE + Vector3.UP * 1.75, Vector3(.24, 3.5, 3), m.iron) as StaticBody3D
	for dz: float in [-1.1, -.55, 0, .55, 1.1]:
		L.box(gate, "gate_bar", Vector3(0, 0, dz), Vector3(.34, 3.5, .07), m.brass, false)
	gate.set_meta("interact_hint", "BONDED CAGE  •  THE QUARTERMASTER HOLDS THE KEY")
	room.gate = gate
	_sign(root, Vector3(-49.8, 4.0, 0), PI * .5, "BONDED STORES  ·  QUARTERMASTER", RED, m.iron)
	# The quartermaster and his stair.
	var qm := Node3D.new()
	qm.name = "quartermaster_brand"
	qm.position = Vector3(-52.6, 0, -.8)
	qm.rotation.y = -PI * .5
	root.add_child(qm)
	qm.add_child(Meshes3D.build_npc_rig("wounded_guard", m))
	room.quartermaster = qm
	L.box(root, "stair_hatch_frame", ROUTE + Vector3.UP * .03, Vector3(2.4, .06, 2.4), m.brass, false)
	var hatch := L.box(root, "stair_hatch", ROUTE + Vector3.UP * .07, Vector3(2.1, .06, 2.1), m.dark, false)
	room.hatch = hatch
	_sign(root, Vector3(-59, 3.6, 0), PI * .5, "QUARTERMASTER’S STAIR  ·  STAFF ONLY", AMBER, m.iron)
	for p: Vector3 in [Vector3(-58, 0, -3.6), Vector3(-58.2, 0, 3.4), Vector3(-53, 0, 3.8)]:
		L.box(root, "bonded_cask", p + Vector3.UP * .55, Vector3(.9, 1.1, .9), m.clay, true)
	L.box(root, "qm_cot", Vector3(-53.4, .25, -3.6), Vector3(2, .5, .9), m.timber, true)


static func _sky_sea(game, root: Node3D, m: Dictionary) -> Node3D:
	# The inverted ward: rooftops hang down from a ceiling of black water.
	var sky := Node3D.new()
	sky.name = "sky_sea"
	root.add_child(sky)
	var sea := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(44, .2, 38)
	sea.mesh = plane
	sea.position = Vector3(-41, 19, 0)
	sea.material_override = m.water
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.add_child(sea)
	var roofs := [Vector3(-54, 0, -10), Vector3(-45, 0, 9), Vector3(-36, 0, -6), Vector3(-28, 0, 11), Vector3(-50, 0, 2), Vector3(-30, 0, -12)]
	for i in roofs.size():
		var base: Vector3 = roofs[i] + Vector3.UP * 18.9
		var depth := 2.4 + float(i % 3) * .7
		L.box(sky, "hanging_house", base - Vector3.UP * depth * .5, Vector3(3, depth, 3.4), m.basalt, false)
		var ridge := L.cone(sky, "hanging_roof", base - Vector3.UP * (depth + .9), 2.3, .05, 1.8, m.clay, 4)
		ridge.rotation.x = PI
		var lantern := L.cylinder(sky, "upside_lantern", base - Vector3(1.6, depth * .6, 0), .14, .3, m.ember, false, 6)
		lantern.rotation.x = PI
	game._light(Vector3(-41, 14, 0), TEAL, .8, 14).reparent(sky)
	return sky


static func _sign(parent: Node3D, pos: Vector3, yaw: float, text: String, tint: Color, metal: Material = null) -> void:
	if metal != null:
		var plate := L.box(parent, "sign_plate", pos - Vector3.BACK.rotated(Vector3.UP, yaw) * .055, Vector3(3.6, .46, .09), metal, false)
		plate.rotation.y = yaw
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = yaw
	label.text = text
	label.font_size = 36
	label.pixel_size = .0048
	label.outline_size = 8
	label.modulate = tint
	parent.add_child(label)


# --- State ------------------------------------------------------------------

static func _filed(st: Dictionary, drawer: String) -> String:
	return str(st.get("customs_" + drawer, ""))


static func _count(st: Dictionary) -> int:
	var n := 0
	for key: String in ORDER:
		if not _filed(st, key).is_empty():
			n += 1
	return n


static func _loose(st: Dictionary, id: String) -> bool:
	if str(st.get("customs_carry", "")) == id:
		return false
	for key: String in ORDER:
		if _filed(st, key) == id:
			return false
	return true


static func _sync(game, st: Dictionary, animate: bool) -> void:
	var room: Dictionary = game.level_root.get_meta(META, {})
	if room.is_empty():
		return
	for id: String in room.dockets:
		room.dockets[id].visible = _loose(st, id)
	for key: String in ORDER:
		var d: Dictionary = room.drawers[key]
		var full := not _filed(st, key).is_empty()
		d.folder.visible = full
		d.tag.modulate = TEAL if full else ASH
		d.node.position.z = -3.7 if full else -4.05
	var done: bool = st.get("customs_done", false)
	var way := str(st.get("customs_way", ""))
	room.quartermaster.visible = way != "broke"
	room.hatch.visible = not done
	var gate: StaticBody3D = room.gate
	if done and way == "filed" and gate.collision_layer != 0:
		gate.collision_layer = 0
		if animate:
			game._sound_at("iron_release", gate.global_position)
			gate.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(gate, "position:y", 5.6, .9)
		else:
			gate.position.y = 5.6
		game._pickup(Vector3(-52, .7, 1.2), "flask", "customs_quartermaster_flask")


# --- Runtime ----------------------------------------------------------------

static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	var root: Node3D = game.level_root
	if not is_instance_valid(root) or not root.has_meta(META):
		return
	var room: Dictionary = root.get_meta(META)
	if not st.get("customs_done", false) and st.get("broken", []).has(BAR):
		st.customs_done = true
		st.customs_way = "broke"
		st.customs_carry = ""
		Brand.resolve(st, "broke")
		_sync(game, st, true)
		game._story_event("customs_broke", "THE ROUGH WAY",
			"I put my axe through the quartermaster’s slats. He was down his stair before the splinters landed. The bundles, the stamps and the cabinet are still there for anyone who wants to know what happened. I didn’t stop to read them.",
			"THE SLATS GIVE  •  THE QUARTERMASTER FLEES DOWN HIS STAIR")
	# Let the player witness the queue waking. Never announce it in another district.
	if game.player.position.x > -22 or absf(game.player.position.z) > 16:
		room.phase = "calm"
	elif room.phase != phase:
		room.phase = phase
		_on_phase(game, st, room, phase)
	# The sea comes down during the rise. The lamps gutter in the warning.
	var sky: Node3D = room.sky
	var target := -3.5 if phase == "rise" else 0.0
	sky.position.y = move_toward(sky.position.y, target, delta * .8)
	var t: float = Time.get_ticks_msec() * .001
	for i in room.lights.size():
		var light: OmniLight3D = room.lights[i]
		var base := 1.4
		if phase == "warning":
			base *= .55 + .45 * absf(sin(t * 7.3 + i * 1.9))
		elif phase == "rise":
			base *= .7
		light.light_energy = base
	Brand.routine(game, st, delta, phase)


static func _on_phase(game, st: Dictionary, room: Dictionary, phase: String) -> void:
	var waves := {
		"warning": [["customs_q_0", Vector3(-27, 0, 9.4), "shrieker"], ["customs_q_1", Vector3(-27.5, 0, -9.4), "shrieker"]],
		"rise": [["customs_q_2", Vector3(-41, 0, 1.2), "acolyte"], ["customs_q_3", Vector3(-29, 0, 12.5), "stalker"], ["customs_q_4", Vector3(-44, 0, -9.5), "shrieker"]],
	}
	if not waves.has(phase) or room.spawned.has(phase):
		return
	room.spawned[phase] = true
	for spec: Array in waves[phase]:
		if not st.get("dead", []).has(spec[0]):
			game._enemy(spec[1], false, spec[0], false, spec[2])
	if phase == "warning":
		game._message("THE QUEUE STIRS  •  …third bell… third bell…", 3.5)
	else:
		game._message("THE SKY SEA IS COMING DOWN", 3.5)


static func interact(game, use := false) -> String:
	var root: Node3D = game.level_root
	if not is_instance_valid(root) or not root.has_meta(META):
		return ""
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.global_position
	var carry := str(st.get("customs_carry", ""))
	var done: bool = st.get("customs_done", false)
	var way := str(st.get("customs_way", ""))
	# Quartermaster, through the bars.
	if way != "broke" and _near(p, QUARTERMASTER, 2.3) and p.x > -50.2:
		return _quartermaster(game, st, use)
	if done and _near(p, ROUTE, 1.8):
		if use:
			st.customs_route = true
			game._story_event("customs_route", "THE QUARTERMASTER’S STAIR",
				"Brand’s stair runs down through the bonded stores, under the quay, the way the Customs men moved seized goods without passing the Watch. In the inverted ward, down is toward the sky sea.",
				"QUARTERMASTER’S ROUTE  •  OPEN")
		return "[ E ] TAKE THE STAIR TO THE WEST HIGH WHARF"
	if done:
		return ""
	# Drawers.
	var best := ""
	var best_d := 1.0
	for key: String in ORDER:
		var d := _flat(p, DRAWERS[key])
		if d < best_d and absf(p.z - DRAWERS[key].z) < 1.6:
			best_d = d
			best = key
	if not best.is_empty():
		return _drawer(game, st, best, carry, use)
	# Dockets.
	for id: String in DOCKETS:
		var spec: Array = DOCKETS[id]
		if not _loose(st, id) or not _near(p, spec[0], 1.7):
			continue
		if id == "portcullis_order" and not st.get("customs_box_open", false):
			if use:
				st.customs_box_open = true
				game._sound_at("lever", spec[0], 1.3)
				game._message("A Guild strongbox. Key-and-Fork on the hasp. My mark. It opens for me in three turns.", 4.5)
			return "[ E ] PICK THE STRONGBOX  •  YOUR MARK IS ON THE HASP"
		var drawer: String = spec[1]
		if not _filed(st, drawer).is_empty():
			if use:
				game._message(_docket_text(game, id), 6)
			return "[ E ] READ %s  •  %s DRAWER FULL" % [spec[2], drawer.to_upper()]
		if not carry.is_empty():
			return "HANDS FULL  •  FILE %s FIRST" % DOCKETS[carry][2]
		if use:
			st.customs_carry = id
			game._sound("pickup")
			game._message(_docket_text(game, id), 7)
			game._story_event("customs_" + id, spec[2], _docket_text(game, id))
			_sync(game, st, true)
			_objective(game)
		return "[ E ] TAKE %s" % spec[2]
	return ""


static func _drawer(game, st: Dictionary, key: String, carry: String, use: bool) -> String:
	var held := _filed(st, key)
	if not held.is_empty():
		return "%s  ·  %s" % [DRAWER_LABEL[key], DOCKETS[held][2]]
	if carry.is_empty():
		return "%s  ·  EMPTY" % DRAWER_LABEL[key]
	if use:
		if DOCKETS[carry][1] != key:
			game._sound("lever", .6)
			var hint := {
				"moon": "The moon drawer takes what was witnessed.",
				"crown": "The crown drawer takes what was ordered.",
				"skull": "The skull drawer takes who paid.",
			}
			game._message("The drawer sticks. %s" % hint[key], 3.5)
		else:
			st["customs_" + key] = carry
			st.customs_carry = ""
			game._sound_at("bell", DRAWERS[key], .8 + .15 * ORDER.find(key))
			game._message("%s FILED  •  %d / 3" % [DOCKETS[carry][2], _count(st)], 3)
			if _count(st) == 3:
				_complete(game, st)
			_sync(game, st, true)
			_objective(game)
	return "[ E ] FILE %s UNDER %s" % [DOCKETS[carry][2], DRAWER_LABEL[key]]


static func _complete(game, st: Dictionary) -> void:
	st.customs_done = true
	st.customs_way = "filed"
	Brand.resolve(st, "filed")
	var hesk := Hesk.result(game)
	var coda := "He didn’t ask about the youngest Hesk. I didn’t tell him."
	if hesk == Hesk.PUBLIC:
		coda = "“The Hesk pass says Pip now. Narrow punch. Somebody wrote her in for the whole city.” He looked at my hands when he said it."
	elif hesk == Hesk.PRIVATE:
		coda = "“The Hesk pass has a blank line that’s warm to the touch. I knocked on it once, like a fool. Something knocked back.”"
	game._story_event("customs_filed", "THE TRUE DEPARTURES",
		"Moon, crown, skull, filed in their drawers. Quartermaster Brand read each one through the bars, then unlocked his cage. “Forty nights I’ve been stamping these in my sleep. Now somebody’s filed them right.” %s His stair is mine to use." % coda,
		"THE CABINET IS TRUE  •  THE QUARTERMASTER OPENS HIS CAGE")


static func _quartermaster(game, st: Dictionary, use: bool) -> String:
	if not st.get("customs_met", false):
		if use:
			st.customs_met = true
			var lead := "“Locksmith. I know that coat.”"
			if game.story_flags.has(Hesk.PUBLIC):
				lead = "“You’re the one who answered the Hesk girl. The knock carried all the way down here.”"
			game._story_event("customs_brand", "QUARTERMASTER BRAND",
				lead + " Hollis Brand, Quartermaster of Customs, wasn’t on the Roll, so the bell left him alone. He hid in the bonded cage on Tithe night and has been here ever since. “The Crown ordered us to stamp them DEPARTED while they stood at the counter. That cabinet’s been lying for forty nights. File it true and I’ll give you my stair. Moon that saw it, crown that willed it, skull that paid it.”",
				"BRAND  ·  “File it true and I’ll give you my stair.”")
			_objective(game)
		return "[ E ] SPEAK THROUGH THE CAGE"
	if st.get("customs_done", false):
		if use:
			Brand.reply(game, st)
		return "[ E ] QUARTERMASTER BRAND"
	if use:
		var missing: Array[String] = []
		for key: String in ORDER:
			if _filed(st, key).is_empty():
				missing.append(key.to_upper())
		game._message("BRAND  ·  “Still lying: %s. The clerks kept their papers north, the quay’s evidence went south.”" % " · ".join(missing), 5)
	return "[ E ] ASK BRAND  •  %d / 3 FILED" % _count(st)


static func _docket_text(game, id: String) -> String:
	match id:
		"raft_tally":
			return "THE RAFT TALLY  ·  Quay lamp-keeper’s count, Tithe night. Rafts moored: 41. Rafts floated: 0. Souls on the quay at the Third Bell: I stopped counting at the portcullis."
		"portcullis_order":
			return "THE PORTCULLIS ORDER  ·  “By the King’s hand. Lower the North Portcullis at the Third Bell. Customs will stamp every pass DEPARTED. Let the Register be its receipt. VAELOR.”"
		"crown_ledger":
			return "THE DEPARTURES LEDGER  ·  “3,011 departed by raft, Tithe night. Customs satisfied.” Under the Crown seal. The ink was dry before the bell rang."
		"ilse_slip":
			var lead := "A struck entry in a neat archivist’s hand: VANT, ILSE. Struck through. Beside it: REPLACE. HESK, FOUR, CISTERN QUAY. S.V."
			if game.level_states.get("ch3_kiln", {}).get("read_tithe_roll", false):
				lead += " I know this hand from the Roll in the Kiln. Seraphina."
			return lead
		"hesk_pass":
			var names := "HESK, MARA. HESK, TOMAS. HESK, ANNA. HESK, INFANT, UNNAMED."
			var hesk := Hesk.result(game)
			if hesk == Hesk.PUBLIC:
				names = "HESK, MARA. HESK, TOMAS. HESK, ANNA. HESK, PIP. The last name is cut with a narrow punch. Mine."
			elif hesk == Hesk.PRIVATE:
				names = "HESK, MARA. HESK, TOMAS. HESK, ANNA. The fourth line is blank, and the paper there is warm."
			var extra := ""
			if game.story_flags.has(Hesk.DOLL) or game.level_states.get("ch1_court", {}).get("read_hesk_planks", false):
				extra = " Four chalk handprints on the back, the same as the planks on the quay raft."
			return "THE HESK PASS  ·  Evacuation by raft, family of four. %s Stamped DEPARTED before the boarding line.%s" % [names, extra]
	return ""


static func _objective(game) -> void:
	if game.has_method("_objective") and ChapterRegistry.CHAPTERS.has(game.chapter_id):
		game._objective()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _near(p: Vector3, target: Vector3, reach: float) -> bool:
	return _flat(p, target) < reach and absf(p.y - target.y) < 1.6


# --- Guidance ---------------------------------------------------------------

static func guide(st: Dictionary) -> Dictionary:
	if st.get("customs_done", false):
		return {"text": "QUARTERMASTER’S STAIR  ·  TAKE THE ROUTE", "target": ROUTE}
	if not st.get("customs_met", false):
		return {"text": "BONDED CAGE  ·  SPEAK TO THE QUARTERMASTER", "target": QUARTERMASTER}
	var carry := str(st.get("customs_carry", ""))
	if not carry.is_empty():
		var key: String = DOCKETS[carry][1]
		return {"text": "DEPARTURES CABINET  ·  FILE UNDER " + key.to_upper(), "target": DRAWERS[key]}
	var first := {"moon": "raft_tally", "crown": "portcullis_order", "skull": "hesk_pass"}
	for key: String in ORDER:
		if _filed(st, key).is_empty():
			var id: String = first[key]
			if not _loose(st, id):
				continue
			return {"text": "%s  ·  FIND %s" % [DOCKETS[id][3], DOCKETS[id][2]], "target": DOCKETS[id][0]}
	return {"text": "DEPARTURES CABINET  ·  FILE THE TRUTH", "target": DRAWERS.crown}
