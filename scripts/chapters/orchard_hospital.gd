extends RefCounted

const More := preload("res://scripts/chapters/more_to_say.gd")
const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const Blossoms = preload("res://scripts/chapters/orchard_blossoms.gd")
const Dressing = preload("res://scripts/chapters/orchard_dressing.gd")
const Bedside = preload("res://scripts/chapters/orchard_bedside.gd")

## Chapter V, the Orchard of Voices: the Grafting Hospital (west wing).
## On Tithe night the Crown's surgeons took the voices of everyone in the Lower
## Ward who would not stop talking and grafted them to sound wood, so the Roll
## would go on being read aloud. The bodies lie on cots, kept alive by the roots.
## Ilse Vant, half-poured in the Kiln, waits here among them. Her other half is
## grafted to the Witness Tree behind the root knot.
##
## The knot opens three ways:
##   matched  turn each tree's graft dial to the bed its voice came from
##   echo     make a loud sound by the knot during the chorus (the quiet-bell)
##   cut      smash the root heart in the observation window (the trees scream)
## In the theatre: cut every graft (free) or seal them with wax (keep). Durable.
##
## Footprint x -62..-18, z -16..16, floor y 0. East door z -3..3 at x -18.
## Runtime refs live in game.level_root metadata "orchard_hospital".
const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const META := "orchard_hospital"
const AMBER := Color("ffc27a")
const VIOLET := Color("c9a4ff")
const ILSE_TINT := Color("e6d5ff")
const BLOSSOM := Color("f2c9ff")
const ASH := Color("cfc4b4")
const SAP := Color("9ff0c8")
const RED := Color("ff8a6a")
const H := 7.5
const AREA := Rect2(-62, -16, 44, 32)
const THEATRE_X := -48.0
const THEATRE_TALK := "hosp_theatre"
const WARD_TALK := "hosp_ward"
const BAR := "hosp_root_heart"
const CLOSET := "hosp_linen_closet"
const SEAL := Vector3(-48, 0, 0)
const BELL := Vector3(-44.6, 0, 3.0)
const WINDOW := Vector3(-46.4, 3.2, 0)
const WITNESS := Vector3(-56.5, 0, 0)
const KNIFE := Vector3(-53.6, 0, -4.2)
const WAX := Vector3(-53.6, 0, 4.2)
const BOOK := Vector3(-44.2, 3.2, -14.2)
const SAPLING := Vector3(-44.2, 3.2, 14.2)
const EXIT := Vector3(-19.5, 0, 0)
const ILSE_THEATRE := Vector3(-55.2, 0, 1.9)
const ILSE_DOOR := Vector3(-21.0, 0, 2.2)
const ROMAN := ["—", "I", "II", "III"]
## bed: [cot centre, kneeling spot, name, chart]
const BEDS := {
	1: [Vector3(-33, 0, 10.3), Vector3(-34.3, 0, 10.6), "ORRIN",
		"BED I  ·  ORRIN, widow, Cistern Quay. Sang to the Hesk children over the quay wall at night. Admitted Tithe night: WOULD NOT STOP SINGING. Voice harvested whole. Body sound."],
	2: [Vector3(-39, 0, -10.3), Vector3(-40.3, 0, -10.6), "TALLIS",
		"BED II  ·  TALLIS, baker, Lower Ward. Shouted the price of bread at the Crown's men until the queue joined in. Admitted Tithe night: WOULD NOT STOP SHOUTING. Voice harvested whole."],
	3: [Vector3(-43, 0, 10.3), Vector3(-44.3, 0, 10.6), "MARLOW",
		"BED III  ·  MARLOW, ferryman. Called the rafts in by number from the quay steps. Admitted Tithe night: WOULD NOT STOP CALLING. Voice harvested whole. Body sound."],
}
## tree: [trunk, dial stand, bed its voice belongs to, whisper, loud]
const TREES := {
	"a": [Vector3(-32, 0, -6.5), Vector3(-32, 0, -5.0), 3, "…raft four, come about… raft four…", "RAFT FOUR! COME ABOUT!"],
	"b": [Vector3(-38, 0, 6.5), Vector3(-38, 0, 5.0), 2, "…two loaves a penny… two a penny…", "TWO LOAVES A PENNY!"],
	"c": [Vector3(-43.5, 0, -6.5), Vector3(-43.5, 0, -5.0), 1, "…hush now, it's only water…", "HUSH NOW! HUSH!"],
}
const TREE_IDS := ["a", "b", "c"]


# --- Construction -----------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var room := {
		"phase": "calm", "clock": 0.0, "spawned": {}, "queue": [], "echoes": [], "heard": [],
		"trees": {}, "patients": {}, "lights": [], "armed": "", "armed_t": -9.0,
		"bell_t": -99.0, "crack_t": -1.0, "warned": 0, "witnessed": [], "mats": _mats(),
		"ilse_path": [], "ilse_spot": BEDS[1][1], "bars": [],
	}
	_shell(game, root, m, room)
	_admissions(game, root, m)
	_galleries(game, root, m, room)
	for bed: int in BEDS:
		room.patients[bed] = _patient(root, bed, m, room)
	for id: String in TREE_IDS:
		room.trees[id] = _tree(game, root, id, m, room)
	Bedside.build(game, root, st, room)
	_seal(game, root, m, room)
	_theatre(game, root, m, room)
	room.ilse = _ilse(game, root, room)
	room.ilse.visible = not st.get("heart_met", false)
	game.level_root.set_meta(META, room)
	_sync(game, st, false)
	var ilse: Node3D = room.ilse
	ilse.position = _ilse_goal(st, room)


static func _mats() -> Dictionary:
	var bark := Dressing.bark(Color("b3a79f"))
	var blossom := Dressing.Foliage.material(Color("d9b4ea"), Color("4a2f63"), .05, .16)
	var withered := Dressing.Foliage.material(Color("7b6f60"), Color("2c2722"), .03)
	var voice := StandardMaterial3D.new()
	voice.albedo_color = BLOSSOM
	voice.emission_enabled = true
	voice.emission = Color("b77ee8")
	voice.emission_energy_multiplier = 1.1
	var ilse := StandardMaterial3D.new()
	ilse.albedo_color = Color(ILSE_TINT, .55)
	ilse.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ilse.emission_enabled = true
	ilse.emission = ILSE_TINT
	ilse.emission_energy_multiplier = 1.6
	ilse.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sap := StandardMaterial3D.new()
	sap.albedo_color = SAP
	sap.emission_enabled = true
	sap.emission = SAP
	sap.emission_energy_multiplier = 2.2
	var lattice := StandardMaterial3D.new()
	lattice.albedo_color = Color(.24, .17, .16, .55)
	lattice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lattice.emission_enabled = true
	lattice.emission = Color("7a3f9a")
	lattice.emission_energy_multiplier = .5
	var linen := StandardMaterial3D.new()
	linen.albedo_color = Color("b5aa97")
	linen.roughness = .9
	return {"bark": bark, "blossom": blossom, "withered": withered, "voice": voice, "ilse": ilse, "sap": sap, "lattice": lattice, "linen": linen}


static func _shell(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	L.slab(root, "hosp_floor", AREA, 0, m.floor)
	L.box(root, "hosp_north_wall", Vector3(-40, H * .5, -15.7), Vector3(44, H, .6), m.dark)
	L.box(root, "hosp_south_wall", Vector3(-40, H * .5, 15.7), Vector3(44, H, .6), m.dark)
	L.box(root, "hosp_west_wall", Vector3(-61.7, H * .5, 0), Vector3(.6, H, 32), m.dark)
	# East frontage. The doorway z -3..3 stays clear from the floor to y 5.2.
	for z: float in [-9.5, 9.5]:
		L.box(root, "hosp_east_wall", Vector3(-18.3, H * .5, z), Vector3(.6, H, 13), m.dark)
	L.box(root, "hosp_east_lintel", Vector3(-18.3, 6.35, 0), Vector3(.6, 2.3, 6), m.dark)
	L.box(root, "hosp_east_trim", Vector3(-18.3, 5.25, 0), Vector3(.8, .14, 6.2), m.brass, false)
	_sign(root, Vector3(-17.9, 5.75, 0), PI * .5, "HOSPITAL OF THE GRAFT  ·  BY WARRANT", AMBER, m.iron)
	_sign(root, Vector3(-18.7, 5.75, 0), -PI * .5, "QUIET IN THE WARD", AMBER, m.iron)
	# An open roof of beams: the orchard canopy shows through.
	for x: float in [-58, -51, -44, -37, -30, -23]:
		L.box(root, "hosp_roof_beam", Vector3(x, H + .2, 0), Vector3(.45, .4, 31.4), m.timber, false)
	# Ward arcade between admissions and the orchard ward.
	for z: float in [-10.5, -5.5, 5.5, 10.5]:
		L.cylinder(root, "ward_column", Vector3(-28, H * .5, z), .38, H, m.stone, true, 12)
	# Lighting: warm lamps over the cots, cold moon through the roof.
	for p: Vector3 in [Vector3(-23, 6.4, 0), Vector3(-35, 6.4, 9), Vector3(-41, 6.4, -9), Vector3(-36, 6.4, 0)]:
		L.hanging_chain_lamp(game, root, p, 1.6, AMBER, 2.4, 10)
	var moon := L.focus_light(root, Vector3(-38, 14, 4), Vector3(-38, 0, 0), Color("b9c8ff"), 1.2, 38.0, .25)
	room.lights.append(moon)
	room.lights.append(game._light(Vector3(-24, 3, 0), AMBER, 1.6, 9))
	room.lights.append(game._light(Vector3(-54, 4.5, 0), Color("d8e6ff"), 1.8, 10))
	Dressing.ward(root, m)
	_petals(root)


static func _petals(root: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.name = "hosp_petals"
	p.position = Vector3(-38, 7.2, 0)
	p.amount = 60
	p.lifetime = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(10, .2, 12)
	p.direction = Vector3(.2, -1, .1)
	p.spread = 25.0
	p.gravity = Vector3(0, -.25, 0)
	p.initial_velocity_min = .2
	p.initial_velocity_max = .5
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	var quad := QuadMesh.new()
	quad.size = Vector2(.08, .06)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BLOSSOM
	mat.emission_enabled = true
	mat.emission = BLOSSOM
	mat.emission_energy_multiplier = .8
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	p.mesh = quad
	root.add_child(p)


static func _admissions(game, root: Node3D, m: Dictionary) -> void:
	L.box(root, "intake_desk", Vector3(-24, .55, -6.5), Vector3(1.2, 1.1, 4), m.timber)
	L.box(root, "intake_ledger", Vector3(-24, 1.13, -6.2), Vector3(.5, .06, .7), m.blood, false)
	_sign(root, Vector3(-23.3, 2.6, -6.5), PI * .5, "INTAKE  ·  STATE THE COMPLAINT", AMBER, m.iron)
	for z: float in [5.5, 8.0]:
		L.box(root, "waiting_bench", Vector3(-23.8, .45, z), Vector3(4.5, .14, .6), m.timber)
		for x: float in [-1.9, 1.9]:
			L.box(root, "waiting_bench_leg", Vector3(-23.8 + x, .2, z), Vector3(.12, .4, .5), m.timber, false)
	for i in 4:
		var jar := L.cylinder(root, "voice_jar", Vector3(-25.3 + i * .55, 1.25, -8.1), .16, .42, m.ice, false, 10)
		jar.rotation.y = float(i)
	game._inscription(Vector3(-20, 0, -12.8), "INTAKE NOTICE",
		"BY WARRANT OF THE CROWN. Patients who will not keep quiet will be relieved of the burden. The voice will be kept in sound wood. The body will be kept in good order. Families are not to ask after either.")
	game._inscription(Vector3(-26.5, 0, 12.6), "SCRATCHED UNDER A BENCH",
		"Low down, with a hairpin: I came in for my cough. They asked me to say my name for the book. I said it. I said it. I said it.")
	game._torch(Vector3(-19.2, 2, -4.2))
	game._torch(Vector3(-19.2, 2, 4.2))
	game._pot(Vector3(-20, 0, -9.5), "hosp_pot_0", "flask")
	game._pot(Vector3(-20.4, 0, -13.6), "hosp_pot_1", "mana")
	# Linen closet in the south-east corner. A rotten panel is the only way in.
	L.box(root, "closet_wall", Vector3(-23.05, 1.8, 10), Vector3(.9, 3.6, .3), m.dark)
	L.box(root, "closet_wall", Vector3(-19.35, 1.8, 10), Vector3(1.5, 3.6, .3), m.dark)
	L.box(root, "closet_lintel", Vector3(-21.35, 3.0, 10), Vector3(2.5, 1.2, .3), m.dark)
	L.box(root, "closet_wall", Vector3(-23.5, 1.8, 12.7), Vector3(.3, 3.6, 5.4), m.dark)
	L.box(root, "closet_roof", Vector3(-21.05, 3.7, 12.7), Vector3(5.2, .2, 5.6), m.dark, true)
	L.add_rotten_barricade(game, Vector3(-21.35, 1.2, 10), CLOSET, Vector3(2.5, 2.4, .35), true)
	for z: float in [12, 13.6]:
		L.box(root, "linen_shelf", Vector3(-19.2, 1.2, z), Vector3(.7, 2.4, 1.2), m.timber, false)
	game._pickup(Vector3(-21, .5, 13.4), "mana", "hosp_closet_mana")
	game._inscription(Vector3(-22.6, 0, 14.6), "A LETTER, NEVER SENT",
		"Folded small in a pillowslip, in a fair archivist's hand: Ilse. If they bring you here, say nothing. Not your name, not mine. I have arranged it so you will not be on any list, and lists are the only thing this city still reads. Forgive me the Hesks. Forgive me the rest. S.")
	game._light(Vector3(-21, 2.8, 12.7), Color("ffd8a8"), .9, 4)
	L.add_trigger_volume(game, Vector3(-20.5, 1.5, 0), Vector3(2, 3, 6), "hosp_enter", "",
		"orchard_hospital", "THE GRAFTING HOSPITAL",
		"Past the wind and the bridge, the west wing of the Orchard is a hospital. Cots under the trees, roots in the cots. Every tree is murmuring in somebody else's voice.",
		"THE GRAFTING HOSPITAL\nThe trees are talking in borrowed voices.", "bell")


static func _galleries(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	# A loop over the ward: north stair, north gallery, the bridge along the
	# theatre wall, south gallery, south stair.
	for side: float in [-1.0, 1.0]:
		var z := 13.6 * side
		L.staircase(root, "hosp_stair", Vector3(-28.4, 0, z), Vector3(-36.0, 3.2, z), 2.2, m.timber, m.iron)
		L.slab(root, "hosp_gallery", Rect2(-46.5, 12.2 if side > 0 else -15.4, 10.5, 3.2), 3.2, m.timber, .3)
		L.box(root, "gallery_rail", Vector3(-40.6, 3.7, 12.1 * side), Vector3(9.2, 1.0, .14), m.iron)
		for x: float in [-38, -42, -45.8]:
			L.cylinder(root, "gallery_post", Vector3(x, 1.45, 12.3 * side), .14, 2.9, m.timber, true, 8)
	L.slab(root, "hosp_bridge", Rect2(-47.7, -15.4, 2.5, 30.8), 3.2, m.timber, .3)
	for z: float in [-7.2, 7.2]:
		L.box(root, "bridge_rail", Vector3(-45.1, 3.7, z), Vector3(.14, 1.0, 10.0), m.iron)
	# Secrets on the loop.
	L.box(root, "case_lectern", BOOK + Vector3(0, .55, -.55), Vector3(.7, 1.1, .5), m.timber)
	L.box(root, "case_book", BOOK + Vector3(0, 1.13, -.55), Vector3(.5, .08, .36), m.blood, false)
	L.box(root, "hesk_cot", SAPLING + Vector3(1.6, .3, .2), Vector3(1.9, .4, .9), m.timber, false)
	L.cylinder(root, "sapling_pot", SAPLING + Vector3(0, .25, .45), .3, .5, m.clay, true, 10)
	L.cylinder(root, "sapling_stem", SAPLING + Vector3(0, .9, .45), .04, .9, room.mats.bark, false, 6)
	var bud := MeshInstance3D.new()
	bud.mesh = Dressing.Foliage.crown(24)
	bud.scale = Vector3(.3, .26, .3)
	bud.material_override = room.mats.blossom
	bud.position = SAPLING + Vector3(0, 1.42, .45)
	root.add_child(bud)
	room.sapling_tag = _label(root, SAPLING + Vector3(.5, .7, .1), 0, "", ASH, 24)
	game._pickup(Vector3(-37.5, 3.7, 13.6), "flask", "hosp_gallery_flask")
	game._light(BOOK + Vector3(0, 2, 0), AMBER, .8, 4)


static func _patient(root: Node3D, bed: int, m: Dictionary, room: Dictionary) -> Dictionary:
	var spec: Array = BEDS[bed]
	var cot_pos: Vector3 = spec[0]
	var side := signf(cot_pos.z)
	L.box(root, "ward_cot", cot_pos + Vector3.UP * .3, Vector3(1.1, .6, 2.1), m.timber)
	L.box(root, "cot_sheet", cot_pos + Vector3.UP * .63, Vector3(1.0, .06, 2.0), room.mats.linen, false)
	var body := Node3D.new()
	body.name = "patient_" + str(spec[2]).to_lower()
	body.position = cot_pos + Vector3(0, .72, side * .35)
	root.add_child(body)
	var torso := L.cylinder(body, "torso", Vector3.ZERO, .22, 1.05, m.ash, false, 8)
	torso.rotation.x = PI * .5
	L.cylinder(body, "head", Vector3(0, 0, side * .72), .15, .26, m.ash, false, 8).rotation.x = PI * .5
	var chest := MeshInstance3D.new()
	var bulb := SphereMesh.new()
	bulb.radius = .09
	bulb.height = .18
	chest.mesh = bulb
	chest.material_override = room.mats.sap
	chest.position = Vector3(0, .22, side * .2)
	body.add_child(chest)
	var glow := OmniLight3D.new()
	glow.light_color = SAP
	glow.light_energy = 0.0
	glow.omni_range = 2.5
	glow.position = Vector3(0, .5, 0)
	body.add_child(glow)
	Dressing.hide(torso)
	for part in body.get_children():
		if str(part.name) == "head":
			Dressing.hide(part)
	for part in root.get_children():
		if part is Node3D and (part as Node3D).position.is_equal_approx(cot_pos + Vector3.UP * .3) or part is Node3D and (part as Node3D).position.is_equal_approx(cot_pos + Vector3.UP * .63):
			Dressing.hide(part)
	Dressing.bed(root, body, cot_pos, side, m, room.mats.linen)
	# Root into the cot: the graft line comes in at the head.
	var root_vis := L.cylinder(root, "cot_root", cot_pos + Vector3(0, .35, side * 1.15), .1, .7, room.mats.bark, false, 6)
	root_vis.rotation.x = .4 * side
	var chart := L.box(root, "bed_chart", cot_pos + Vector3(0, .9, -side * 1.1), Vector3(.5, .6, .05), room.mats.linen, false)
	_label(chart, Vector3(0, .05, -side * .04), PI if side > 0 else 0.0, ROMAN[bed], Color("3b2e28"), 48)
	var murmur := _label(body, Vector3(0, .7, 0), 0, "", Color(SAP, .8), 26)
	murmur.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return {"body": body, "torso": torso, "chest": chest, "glow": glow, "murmur": murmur}


static func _tree(game, root: Node3D, id: String, m: Dictionary, room: Dictionary) -> Dictionary:
	var spec: Array = TREES[id]
	var pos: Vector3 = spec[0]
	var holder := Node3D.new()
	holder.name = "graft_tree_" + id
	holder.position = pos
	root.add_child(holder)
	Dressing.hide(L.cylinder(holder, "trunk", Vector3.UP * 2.0, .5, 4.0, room.mats.bark, true, 10))
	var tips := []
	for i in 5:
		var a := float(i) * TAU / 5.0 + float(id.unicode_at(0))
		tips.append(Vector3(cos(a) * 1.6, 5.2 + float(i % 3) * .4, sin(a) * 1.6))
	Dressing.grafted(holder, room.mats.bark, 4.2, .5, tips, id.unicode_at(0))
	for i in 3:
		L.cylinder(holder, "graft_band", Vector3.UP * (1.1 + i * .55), .53, .1, m.brass, false, 12)
	var canopy: Array = []
	for i in 5:
		var radius := 1.5 - float(i % 2) * .3
		var puff := Blossoms.spray(holder, radius, radius * .75, i * 1.7)
		puff.material_override = room.mats.blossom
		var a := float(i) * TAU / 5.0 + float(id.unicode_at(0))
		puff.position = Vector3(cos(a) * 1.5, 5.0 + float(i % 3) * .4, sin(a) * 1.5)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		canopy.append(puff)
	var glow := OmniLight3D.new()
	glow.light_color = VIOLET
	glow.light_energy = .9
	glow.omni_range = 7.0
	glow.position = Vector3.UP * 4.6
	holder.add_child(glow)
	var stand: Vector3 = spec[1]
	var face := signf(stand.z - pos.z)
	# Keep the whisper in front of the trunk, on the dial side.
	var whisper := _label(holder, Vector3(0, 3.2, face * 1.64), 0, spec[3], Color(BLOSSOM, .75), 30)
	whisper.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# The graft dial on the aisle side, and the sap line it steers.
	L.box(root, "dial_post", stand + Vector3(0, .5, -face * .35), Vector3(.3, 1.0, .3), m.iron)
	var wheel := L.cylinder(root, "graft_dial", stand + Vector3(0, 1.1, -face * .35), .32, .08, m.brass, false, 16)
	wheel.rotation.x = PI * .5
	var spoke := L.box(wheel, "dial_spoke", Vector3(0, .06, .16), Vector3(.05, .04, .3), m.dark, false)
	var tag := _label(root, stand + Vector3(0, 1.55, -face * .3), PI if face < 0 else 0.0, "", AMBER, 30)
	var sap := MeshInstance3D.new()
	var line := BoxMesh.new()
	line.size = Vector3(.1, .08, 1)
	sap.mesh = line
	sap.material_override = room.mats.sap
	root.add_child(sap)
	return {"node": holder, "canopy": canopy, "glow": glow, "whisper": whisper, "wheel": wheel,
		"spoke": spoke, "tag": tag, "sap": sap}


static func _seal(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	# The theatre wall at x -48: a door z -2..2 under the bridge, and an
	# observation window above it at bridge level.
	L.box(root, "theatre_wall", Vector3(-48, H * .5, -8.7), Vector3(.6, H, 13.4), m.dark)
	L.box(root, "theatre_wall", Vector3(-48, H * .5, 8.7), Vector3(.6, H, 13.4), m.dark)
	L.box(root, "theatre_lintel", Vector3(-48, 3.05, 0), Vector3(.6, .4, 4), m.dark)
	for z: float in [-1.8, 1.8]:
		L.box(root, "window_jamb", Vector3(-48, 4.275, z), Vector3(.6, 2.05, .4), m.dark)
	L.box(root, "theatre_wall_top", Vector3(-48, 6.4, 0), Vector3(.6, 2.2, 4), m.dark)
	_sign(root, Vector3(-47.6, 5.7, 0), PI * .5, "THEATRE  ·  OBSERVERS KEEP SILENT", AMBER, m.iron)
	var knot := L.box(root, "root_knot", SEAL + Vector3(0, 1.42, 0), Vector3(.9, 2.84, 4.0), room.mats.bark) as StaticBody3D
	for i in 7:
		var r := L.cylinder(knot, "knot_root", Vector3(.45, -1.0 + i * .32, -1.6 + i * .5), .12, 3.0, room.mats.bark, false, 6)
		r.rotation = Vector3(.9 + i * .3, 0, .4)
	Dressing.knot(knot, room.mats.bark)
	var heartbeat := MeshInstance3D.new()
	var core := SphereMesh.new()
	core.radius = .28
	core.height = .5
	heartbeat.mesh = core
	heartbeat.material_override = room.mats.voice
	heartbeat.position = Vector3(.5, .4, 0)
	knot.add_child(heartbeat)
	var glow := OmniLight3D.new()
	glow.light_color = VIOLET
	glow.light_energy = 1.8
	glow.omni_range = 3.5
	glow.position = Vector3(1.3, .4, 0)
	knot.add_child(glow)
	knot.set_meta("interact_hint", "ROOT KNOT  •  IT IS LISTENING")
	room.knot = knot
	room.knot_label = _label(root, SEAL + Vector3(1.17, 2.55, 0), PI * .5, "", ASH, 26)
	# The quiet-bell the surgeons rang to hush the ward.
	L.cylinder(root, "bell_post", BELL + Vector3.UP * 1.1, .07, 2.2, m.iron, true, 8)
	L.box(root, "bell_arm", BELL + Vector3(0, 2.2, -.3), Vector3(.08, .08, .7), m.iron, false)
	var bell := L.cone(root, "quiet_bell", BELL + Vector3(0, 1.85, -.6), .28, .1, .42, m.brass, 12)
	room.bell = bell
	_sign(root, BELL + Vector3(.2, 2.6, 0), PI * .5, "QUIET-BELL  ·  RING ONCE", AMBER, null)
	# The root heart behind the window lattice: the rough way in.
	L.add_rotten_barricade(game, Vector3(-48, 4.275, 0), BAR, Vector3(.5, 2.05, 3.2))
	if not game.breakables.is_empty() and game.breakables.back().get_meta("id", "") == BAR:
		var heart: RigidBody3D = game.breakables.back()
		heart.set_meta("interact_hint", "ROOT HEART  •  SMASH [1/2/3]  •  THE TREES WILL FEEL IT")
		heart.set_meta("loot", "none")
		for child in heart.get_children():
			if child is MeshInstance3D:
				child.material_override = room.mats.lattice
	for dz: float in [-1.2, -.6, 0, .6, 1.2]:
		var bar := L.box(root, "window_bar", Vector3(-47.72, 4.275, dz), Vector3(.05, 2.05, .05), m.iron, false)
		room.bars.append(bar)


static func _theatre(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	# The Witness Tree: the oldest graft, the surgeons' teaching tree.
	var tree := Node3D.new()
	tree.name = "witness_tree"
	tree.position = WITNESS
	root.add_child(tree)
	Dressing.hide(L.cylinder(tree, "witness_trunk", Vector3.UP * 2.6, .85, 5.2, room.mats.bark, true, 12))
	var tips := []
	for i in 7:
		var a := float(i) * TAU / 7.0
		tips.append(Vector3(cos(a) * 2.2, 6.3 + float(i % 2) * .6, sin(a) * 2.2))
	Dressing.grafted(tree, room.mats.bark, 5.2, .84, tips, 212)
	var crown: Array = []
	for i in 7:
		var radius := 1.9
		var puff := Blossoms.spray(tree, radius, 1.3, i * 1.7)
		puff.material_override = room.mats.blossom
		var a := float(i) * TAU / 7.0
		puff.position = Vector3(cos(a) * 2.0, 6.0 + float(i % 2) * .6, sin(a) * 2.0)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crown.append(puff)
	for i in 5:
		L.cylinder(tree, "witness_band", Vector3.UP * (.9 + i * .5), .88, .09, m.brass, false, 14)
	room.ilse_tag = _label(tree, Vector3(.9, 1.6, 0), PI * .5, "VANT, ILSE  ·  WITNESS\nGRAFTED HALF", ILSE_TINT, 30)
	var graft := MeshInstance3D.new()
	var bulb := SphereMesh.new()
	bulb.radius = .22
	bulb.height = .4
	graft.mesh = bulb
	graft.material_override = room.mats.ilse
	graft.position = Vector3(.9, 2.2, 0)
	tree.add_child(graft)
	room.ilse_graft = graft
	room.witness = {"node": tree, "canopy": crown}
	# A surgeon in ash, frozen mid-graft. Seen first from the observation window.
	var surgeon := Node3D.new()
	surgeon.name = "ash_surgeon"
	surgeon.position = WITNESS + Vector3(1.7, 0, -1.2)
	surgeon.rotation.y = -PI * .5
	root.add_child(surgeon)
	L.cylinder(surgeon, "ash_torso", Vector3.UP * 1.05, .25, .9, m.ash, false, 8)
	L.cylinder(surgeon, "ash_legs", Vector3.UP * .33, .18, .66, m.ash, false, 8)
	L.cylinder(surgeon, "ash_head", Vector3.UP * 1.65, .16, .3, m.ash, false, 8)
	L.box(surgeon, "ash_apron", Vector3(0, .95, .2), Vector3(.5, .9, .04), room.mats.linen, false)
	var arm := L.cylinder(surgeon, "ash_arm", Vector3(0, 1.3, .35), .06, .6, m.ash, false, 6)
	arm.rotation.x = PI * .4
	Dressing.surgeon(surgeon)
	room.surgeon = surgeon
	# Tiered observation benches against the west wall.
	for i in 3:
		L.box(root, "observer_tier", Vector3(-60.4 + i * .7, .3 + i * .6, 0), Vector3(.7, .6 + i * 1.2, 12), m.timber)
	# The two instruments of the choice.
	for spec: Array in [[KNIFE, "PRUNING KNIFE  ·  CUT THE GRAFTS", m.iron], [WAX, "SURGEONS' WAX  ·  SEAL THE GRAFTS", m.ember]]:
		var at: Vector3 = spec[0]
		L.box(root, "instrument_stand", at + Vector3(-.6, .5, 0), Vector3(.6, 1.0, .9), m.timber)
		L.box(root, "instrument", at + Vector3(-.6, 1.06, 0), Vector3(.35, .1, .5), spec[2], false)
		_label(root, at + Vector3(-.25, 1.5, 0), PI * .5, spec[1], AMBER, 26)
	var lamp := L.hanging_chain_lamp(game, root, Vector3(-55, 6.6, 0), 1.8, Color("e8f0ff"), 2.6, 9)
	room.theatre_lamp = lamp
	game._inscription(Vector3(-50, 0, -12.5), "THE THEATRE BOARD",
		"Chalk, in a surgeon's careful columns: VOICES TAKEN 212. VOICES TAKEN WHOLE 211. HALF 1 (WITNESS, KILN REFERRAL). Under it, smaller: the half-girl keeps talking with what she has left.")
	game._pot(Vector3(-59, 0, 12.5), "hosp_pot_2", "flask")


static func _ilse(game, root: Node3D, room: Dictionary) -> Node3D:
	var ilse := Node3D.new()
	ilse.name = "ilse_vant"
	root.add_child(ilse)
	var body := Dressing.shade(ilse, "ilse_whole", ILSE_TINT, 1.7)
	var light := OmniLight3D.new()
	light.light_color = ILSE_TINT
	light.light_energy = 1.1
	light.omni_range = 4.0
	light.position = Vector3.UP * 1.3
	ilse.add_child(light)
	ilse.set_meta("interact_hint", "ILSE VANT")
	room.ilse_body = body
	return ilse


static func _sign(parent: Node3D, pos: Vector3, yaw: float, text: String, tint: Color, metal: Material = null) -> void:
	if metal != null:
		var plate := L.box(parent, "sign_plate", pos - Vector3.BACK.rotated(Vector3.UP, yaw) * .055, Vector3(3.6, .46, .09), metal, false)
		plate.rotation.y = yaw
	var label := _label(parent, pos, yaw, text, tint, 36)
	label.pixel_size = .0048


static func _label(parent: Node3D, pos: Vector3, yaw: float, text: String, tint: Color, size: int) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = yaw
	label.text = text
	label.font_size = size
	label.pixel_size = .004
	label.outline_size = 7
	label.modulate = tint
	parent.add_child(label)
	return label


# --- State ------------------------------------------------------------------

static func _dial(st: Dictionary, id: String) -> int:
	return int(st.get("hosp_dial_" + id, 0))


static func _matched(st: Dictionary, id: String) -> bool:
	return _dial(st, id) == int(TREES[id][2])


static func _match_count(st: Dictionary) -> int:
	var n := 0
	for id: String in TREE_IDS:
		if _matched(st, id):
			n += 1
	return n


static func _choice(st: Dictionary) -> String:
	return str(st.get("graft_choice", ""))


static func _sync(game, st: Dictionary, animate: bool) -> void:
	var room: Dictionary = game.level_root.get_meta(META, {})
	if room.is_empty():
		return
	var choice := _choice(st)
	var open: bool = st.get("hosp_open", false)
	for id: String in TREE_IDS:
		var t: Dictionary = room.trees[id]
		var spec: Array = TREES[id]
		var dial := _dial(st, id)
		var tag: Label3D = t.tag
		tag.text = "GRAFT LINE  ·  BED %s" % ROMAN[dial]
		tag.modulate = SAP if _matched(st, id) and not open else AMBER
		var wheel: Node3D = t.wheel
		wheel.rotation.y = float(dial) * TAU / 4.0
		var sap: MeshInstance3D = t.sap
		sap.visible = dial > 0 and choice != "free"
		if dial > 0:
			var a: Vector3 = spec[0] + Vector3.UP * .06
			var b: Vector3 = BEDS[dial][0] + Vector3(0, .06, signf(BEDS[dial][0].z) * 1.2)
			var flat := Vector3(b.x - a.x, 0, b.z - a.z)
			sap.position = (a + b) * .5
			sap.scale = Vector3(1, 1, flat.length())
			sap.rotation = Vector3(0, atan2(flat.x, flat.z), 0)
		var whisper: Label3D = t.whisper
		whisper.visible = choice != "free"
		for puff: MeshInstance3D in t.canopy:
			puff.material_override = room.mats.withered if choice == "free" else room.mats.blossom
	for bed: int in BEDS:
		var p: Dictionary = room.patients[bed]
		var lit := false
		for id: String in TREE_IDS:
			if int(TREES[id][2]) == bed and _matched(st, id):
				lit = true
		var chest: MeshInstance3D = p.chest
		var glow: OmniLight3D = p.glow
		chest.visible = choice != "free" and (lit or choice == "keep")
		glow.light_energy = .9 if chest.visible else 0.0
		var body: Node3D = p.body
		var murmur: Label3D = p.murmur
		if choice == "free":
			body.rotation.x = -.9 * signf(BEDS[bed][0].z)
			murmur.text = ""
		elif lit and not open:
			murmur.text = "…that's mine…"
		elif not lit and choice.is_empty():
			murmur.text = ""
	for puff: MeshInstance3D in room.witness.canopy:
		puff.material_override = room.mats.withered if choice == "free" else room.mats.blossom
	var knot: StaticBody3D = room.knot
	if open and knot.collision_layer != 0:
		knot.collision_layer = 0
		if animate:
			game._sound_at("timber_groan", SEAL, .8)
			var tw := knot.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(knot, "scale", Vector3(.15, 1, .05), 1.4)
			tw.tween_callback(knot.hide)
		else:
			knot.hide()
	var knot_label: Label3D = room.knot_label
	knot_label.text = "" if open else "THE KNOT LISTENS"
	var bars: Array = room.get("bars", [])
	for bar: Node3D in bars:
		bar.visible = not st.get("broken", []).has(BAR)
	var ilse_tag: Label3D = room.ilse_tag
	var graft: MeshInstance3D = room.ilse_graft
	graft.visible = choice.is_empty()
	if choice == "free":
		ilse_tag.text = "VANT, ILSE\nRETURNED"
	elif choice == "keep":
		ilse_tag.text = "VANT, ILSE\nCUT BY HER OWN HAND"
	var surgeon: Node3D = room.surgeon
	surgeon.visible = choice.is_empty()
	var sapling: Label3D = room.sapling_tag
	sapling.text = "HESK, PIP" if Hesk.result(game) == Hesk.PUBLIC else ("" if Hesk.result(game) == Hesk.PRIVATE else "HESK, INFANT")


# --- Runtime ----------------------------------------------------------------

static func _room(game) -> Dictionary:
	var root: Node3D = game.level_root
	if not is_instance_valid(root) or not root.has_meta(META):
		return {}
	return root.get_meta(META)


static func _inside(p: Vector3) -> bool:
	return AREA.has_point(Vector2(p.x, p.z))


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	var room := _room(game)
	if room.is_empty():
		return
	room.clock += delta
	var now: float = room.clock
	var p: Vector3 = game.player.global_position
	if phase == "rise":
		phase = "chorus"
	# The rough way can happen at any time: someone smashes the root heart.
	if not st.get("hosp_open", false) and st.get("broken", []).has(BAR):
		_open(game, st, "cut")
	# Only the hospital reacts to its own chorus, and only with the player in it.
	var local := phase if _inside(p) else "calm"
	if room.phase != local:
		var was: String = room.phase
		room.phase = local
		_on_phase(game, st, room, local, was)
	_listen(game, st, room, local)
	_resolve_echoes(game, st, room)
	# Once Ilse has joined Caelen on the stage, a return visit must not
	# resurrect her earlier hospital self or replay the bedside conversation.
	if st.get("heart_met", false):
		room.ilse.visible = false
		room.queue.clear()
	else:
		_witness(game, st, room, p)
		_play_queue(game, room)
		_move_ilse(game, st, room, delta)
	_animate(game, st, room, local, now)
	Bedside.step(game, st, room, delta)


static func _on_phase(game, st: Dictionary, room: Dictionary, phase: String, _was: String) -> void:
	var silent := _choice(st) == "free"
	if phase == "warning":
		if silent:
			game._message("THE ORCHARD DRAWS BREATH  •  THE HOSPITAL TREES STAY STILL", 3.0)
		else:
			game._message("THE ORCHARD DRAWS BREATH  •  THE CHORUS IS COMING", 3.0)
			if st.get("hosp_met", false) and room.warned < 2 and not st.get("hospital_done", false):
				room.warned += 1
				var line := "They're going to sing. Anything loud, they'll throw back at you."
				if room.warned == 2:
					line = "Here they come. If you want the knot to hear something, now's the time."
				game.narrative.say("ILSE", line, 3.0)
		_spawn_wave(game, st, room, "warning")
	elif phase == "chorus":
		if silent:
			game._message("THE CHORUS  •  NOT ONE TREE IN THE HOSPITAL ANSWERS", 3.0)
		else:
			game._message("THE CHORUS  •  THE TREES REPEAT EVERY LOUD SOUND", 3.0)
			game._sound_at("choir_whisper", Vector3(-38, 4, 0), .9)
			# Fairness: a bell rung in the last breath of the warning still counts.
			if room.clock - float(room.bell_t) < 1.5:
				_hear(game, st, room, BELL + Vector3.UP * 1.8, 2.6, true)
		_spawn_wave(game, st, room, "chorus")


static func _spawn_wave(game, st: Dictionary, room: Dictionary, phase: String) -> void:
	if room.spawned.has(phase) or (phase != "cut" and not st.get("hosp_met", false)):
		return
	var waves := {
		"warning": [["hosp_orderly_0", "shrieker"], ["hosp_orderly_1", "shrieker"]],
		"chorus": [["hosp_orderly_2", "stalker"]],
		"cut": [["hosp_scream_0", "acolyte"], ["hosp_scream_1", "shrieker"], ["hosp_scream_2", "shrieker"]],
	}
	if not waves.has(phase):
		return
	room.spawned[phase] = true
	var spots := [Vector3(-30, 0, -2.5), Vector3(-41, 0, 2.5), Vector3(-25, 0, 9.5), Vector3(-44, 0, -2.5),
		Vector3(-35, 0, -9), Vector3(-26, 0, -11)]
	var p: Vector3 = game.player.global_position
	var placed := 0
	for spec: Array in waves[phase]:
		if st.get("dead", []).has(spec[0]):
			continue
		# Never drop an enemy on top of the player.
		var pick: Vector3 = spots[0]
		var best := -1.0
		for i in spots.size():
			var s: Vector3 = spots[(i + placed * 2) % spots.size()]
			var d := _flat(s, p)
			if d >= 8.0:
				pick = s
				break
			if d > best:
				best = d
				pick = s
		placed += 1
		game._enemy(pick, false, spec[0], false, spec[1])


static func _listen(game, st: Dictionary, room: Dictionary, phase: String) -> void:
	var events: Array = game.noise_events
	for noise: Dictionary in events:
		if noise.get("hosp_echo", false) or noise.get("hosp_seen", false):
			continue
		noise.hosp_seen = true
		var pos: Vector3 = noise.pos
		if float(noise.strength) < 1.4 or not _inside(pos):
			continue
		if phase == "chorus":
			_hear(game, st, room, pos, float(noise.strength), false)


static func _hear(game, st: Dictionary, room: Dictionary, pos: Vector3, strength: float, bell: bool) -> void:
	if _choice(st) == "free":
		return
	var now: float = room.clock
	var i := 0
	for id: String in TREE_IDS:
		var t: Vector3 = TREES[id][0]
		if _flat(t, pos) < 18.0:
			room.echoes.append({"t": now + .55 + i * .2, "pos": t + Vector3.UP * 3.5, "tree": id, "bell": bell})
			i += 1
	if _flat(WITNESS, pos) < 14.0 or _flat(SEAL, pos) < 7.0:
		room.echoes.append({"t": now + .55 + i * .2, "pos": WITNESS + Vector3.UP * 4, "tree": "witness", "bell": bell})
	if not st.get("hosp_open", false) and _flat(SEAL, pos) < 7.0 and strength >= 2.0:
		room.crack_t = now + .55 + i * .2 + .35


static func _resolve_echoes(game, st: Dictionary, room: Dictionary) -> void:
	var now: float = room.clock
	var keep: Array = []
	var sounded := {}
	for e: Dictionary in room.echoes:
		if float(e.t) > now:
			keep.append(e)
			continue
		var pos: Vector3 = e.pos
		var cue := "bell" if e.bell else "choir_whisper"
		var pitch := .75 + randf() * .3
		if not sounded.has(cue):
			sounded[cue] = true
			game._sound_at(cue, pos, pitch)
		game.noise_events.append({"pos": pos, "radius": 16.0, "strength": 1.8, "ttl": 3.5, "hosp_echo": true})
		if room.trees.has(e.tree):
			var t: Dictionary = room.trees[e.tree]
			var glow: OmniLight3D = t.glow
			glow.light_energy = 4.5
			var whisper: Label3D = t.whisper
			whisper.text = TREES[e.tree][4]
		room.heard.append(e.tree)
	room.echoes = keep
	# The echo comes back off a hundred branches and splits the knot on its grain.
	if float(room.crack_t) > 0 and now >= float(room.crack_t):
		room.crack_t = -1.0
		if not st.get("hosp_open", false):
			_open(game, st, "echo")


static func _open(game, st: Dictionary, way: String) -> void:
	var room := _room(game)
	st.hosp_open = true
	st.hosp_way = way
	_sync(game, st, true)
	match way:
		"matched":
			game._story_event("hosp_open_matched", "EACH TO ITS BED",
				"I ran every graft line back to the bed its voice came from. Orrin's lullaby, Tallis's bread, Marlow's rafts. The knot heard the trees settle and let go of the theatre door like a hand opening in sleep.",
				"THE KNOT LETS GO  •  THE THEATRE IS OPEN")
			_say(room, [["ILSE", "Listen. They're quieter. They know where they are now.", 3.6]])
		"echo":
			game._story_event("hosp_open_echo", "THROWN BACK",
				"I gave the chorus something loud to repeat beside the knot. Every tree in the ward threw it back at once, and the knot split along its grain like green wood in frost.",
				"THE KNOT SPLITS  •  THE THEATRE IS OPEN")
			_say(room, [["ILSE", "Ha! They never could keep quiet. Not one of them.", 3.4]])
		"cut":
			game._story_event("hosp_open_cut", "THE ROOT HEART",
				"I put my axe through the root heart in the observation window. The knot withered at once. So did something in every tree: they screamed in every voice they had taken, and the orderlies came up out of the roots.",
				"THE ROOT HEART BREAKS  •  THE TREES SCREAM")
			game._sound_at("collapse", SEAL + Vector3.UP * 4, .8)
			_say(room, [["ILSE", "Caelen! They felt that. All of them felt that.", 3.2]])
			_spawn_wave(game, st, room, "cut")
	_objective(game)


static func _witness(game, st: Dictionary, room: Dictionary, p: Vector3) -> void:
	# Story the player walks through. Nothing here takes control away.
	var seen: Array = room.witnessed
	if not seen.has("ward") and not st.get("hosp_met", false) and p.x < -28.5 and _inside(p):
		seen.append("ward")
		_say(room, [
			["ILSE", "♪ Hush now, hush now, it's only water… ♪", 3.4, "tree_c"],
			["ILSE", "There. That's hers. Orrin knows the tune is hers. She just can't reach it.", 4.2],
			["ILSE", "Caelen? Come here. Mind the roots. They listen.", 3.4],
		])
	if not seen.has("window") and p.y > 2.6 and p.x < -45.2 and absf(p.z) < 2.4:
		seen.append("window")
		if st.get("hosp_open", false) and not _choice(st).is_empty():
			return
		game._story_event("hosp_window", "THE OBSERVATION WINDOW",
			"Through the lattice: the operating theatre, and the oldest tree in the Orchard growing up through the table. A surgeon in ash stands frozen with his hand in the bark. The graft he was tending is labelled VANT, ILSE, WITNESS. Half of her is in that tree.",
			"THE OBSERVATION WINDOW  •  ILSE'S GRAFT")
		if st.get("hosp_met", false):
			_say(room, [["ILSE", "That's the other half of me. It keeps saying Sera. I can hear it from here.", 4.2]])
	if not seen.has("theatre") and st.get("hosp_open", false) and _choice(st).is_empty() and p.x < THEATRE_X - .5 and _inside(p):
		seen.append("theatre")
		st.hosp_heard = true
		var lines := [
			["ILSE", "If you cut the grafts, their voices go home. They'll say what they were saying. Then the roots stop holding them.", 5.4],
			["ILSE", "If you seal them, they breathe. They'll live. They'll never say another word. The trees will talk for them.", 5.4],
			["ILSE", "I won't choose for them. I'm not on any list. You are.", 3.6],
		]
		if str(st.get("hosp_way", "")) == "cut":
			lines.insert(0, ["ILSE", "The trees are hurting. Whatever you do in here, they'll remember the axe.", 4.0])
		_cut_in(game, lines, THEATRE_TALK)


## Said now, over whatever is waiting. An interrupted line is picked up again.
static func _cut_in(game, lines: Array, group: String) -> void:
	var said := []
	for line: Array in lines:
		said.append({"speaker": line[0], "line": line[1], "duration": line[2],
			"priority": game.narrative.Priority.URGENT, "interrupt": game.narrative.Interrupt.RESUME_LOWER})
	game.narrative.play_sequence(said, group)


static func _say(room: Dictionary, lines: Array) -> void:
	var queue: Array = room.queue
	var t: float = room.clock
	if not queue.is_empty():
		t = maxf(t, float(queue.back().t) + float(queue.back().dur) + .25)
	for line: Array in lines:
		queue.append({"t": t, "who": line[0], "text": line[1], "dur": line[2], "act": line[3] if line.size() > 3 else ""})
		t += float(line[2]) + .25


static func _play_queue(game, room: Dictionary) -> void:
	var queue: Array = room.queue
	while not queue.is_empty() and float(queue[0].t) <= float(room.clock):
		var line: Dictionary = queue.pop_front()
		game.narrative.play_sequence([{"speaker": line.who, "line": line.text, "duration": line.dur}],
			"" if line.act == "keep" else WARD_TALK)
		match str(line.act):
			"tree_c":
				var t: Dictionary = room.trees.c
				var glow: OmniLight3D = t.glow
				glow.light_energy = 3.0
				var p: Dictionary = room.patients[1]
				var murmur: Label3D = p.murmur
				murmur.text = "…hush…"
				game._sound_at("choir_whisper", TREES.c[0] + Vector3.UP * 3, 1.1)


static func _ilse_goal(st: Dictionary, room: Dictionary) -> Vector3:
	match _choice(st):
		"free":
			return ILSE_DOOR
		"keep":
			return BEDS[1][1]
	if st.get("hosp_open", false):
		return ILSE_THEATRE
	return room.ilse_spot


static func _move_ilse(game, st: Dictionary, room: Dictionary, delta: float) -> void:
	var ilse: Node3D = room.ilse
	var goal := _ilse_goal(st, room)
	var path: Array = room.ilse_path
	if path.is_empty() or (path.back() as Vector3).distance_to(goal) > .1:
		path.clear()
		if ilse.position.distance_to(goal) > .2:
			# Walk out to the aisle, along it, then across: she never walks through a wall.
			path.append_array([Vector3(ilse.position.x, 0, 1.0), Vector3(goal.x, 0, 1.0), goal])
	if path.is_empty():
		Footfalls.walk(game, room, "ilse", ilse.global_position, 0.0)
		return
	var next: Vector3 = path[0]
	var dir := next - ilse.position
	if dir.length() > .05:
		ilse.rotation.y = lerp_angle(ilse.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 6.0))
	ilse.position = ilse.position.move_toward(next, delta * 2.2)
	Footfalls.walk(game, room, "ilse", ilse.global_position, delta)
	if ilse.position.distance_to(next) < .05 and path.size() > 1:
		path.pop_front()


static func _animate(game, st: Dictionary, room: Dictionary, phase: String, now: float) -> void:
	var silent := _choice(st) == "free"
	for id: String in TREE_IDS:
		var t: Dictionary = room.trees[id]
		var glow: OmniLight3D = t.glow
		var base := .9
		if silent:
			base = .15
		elif phase == "warning":
			base = .6 + 1.4 * absf(sin(now * 6.0 + id.unicode_at(0)))
		elif phase == "chorus":
			base = 2.2
		glow.light_energy = move_toward(glow.light_energy, base, .1 + absf(glow.light_energy - base) * .08)
		var whisper: Label3D = t.whisper
		if phase != "chorus" and whisper.text != TREES[id][3]:
			whisper.text = TREES[id][3]
		whisper.modulate.a = .95 if phase == "chorus" else (.55 + .4 * absf(sin(now * 1.3 + id.unicode_at(0))))
	var bell: Node3D = room.bell
	bell.rotation.z = sin(now * 9.0) * .3 * maxf(0.0, 1.0 - (now - float(room.bell_t)) * .6)
	for i in room.lights.size():
		var light: Light3D = room.lights[i]
		var e := 1.6
		if phase == "warning":
			e *= .55 + .45 * absf(sin(now * 7.3 + i * 1.9))
		elif phase == "chorus":
			e *= .75
		light.light_energy = e
	var body: Node3D = room.ilse_body
	body.position.y = .03 + sin(now * 1.4) * .02


# --- Interaction ------------------------------------------------------------

static func interact(game, use := false) -> String:
	var room := _room(game)
	if room.is_empty():
		return ""
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.global_position
	var choice := _choice(st)
	var open: bool = st.get("hosp_open", false)
	# The two instruments of the choice, in the theatre.
	if open and choice.is_empty() and p.x < THEATRE_X - .3:
		for spec: Array in [["free", KNIFE], ["keep", WAX]]:
			if _near(p, spec[1], 1.7):
				return _instrument(game, st, room, spec[0], use)
	room.armed = ""
	# Until they have met, Ilse comes before the chart she is kneeling beside.
	if room.ilse.visible and not st.get("hosp_met", false) and not st.get("heart_met", false) and _near(p, room.ilse.position, 1.9):
		return _talk(game, st, room, use)
	for bed: int in BEDS:
		var cot: Vector3 = BEDS[bed][0]
		var foot := cot + Vector3(0, 0, -signf(cot.z) * 1.6)
		if _near(p, foot, 1.3):
			return _chart(game, st, room, bed, use)
	var bedside: String = Bedside.interact(game, st, room, use)
	if not bedside.is_empty():
		return bedside
	for id: String in TREE_IDS:
		if _near(p, TREES[id][1], 1.3):
			return _turn(game, st, room, id, use)
	var ilse: Node3D = room.ilse
	if ilse.visible and not st.get("heart_met", false) and _near(p, ilse.position, 1.9):
		return _talk(game, st, room, use)
	if _near(p, BOOK, 1.6):
		if use:
			game._sound("page", 1.0, -17.0)
			game._story_event("hosp_case_book", "THE SURGEONS' CASE BOOK",
				"Requisition, from the Register to the Hospital of the Graft: the voices of those who will not keep quiet, for the Orchard, so the Roll is read aloud at every chorus and the count holds. Graft to sound wood. Keep the bodies: a voice with no body to go home to does not wander. Signed for the Crown. Countersigned, small and neat: S.V.",
				"THE CASE BOOK  •  COUNTERSIGNED S.V.")
			if st.get("hosp_met", false):
				game.narrative.say("ILSE", "Sera's initials. She always wrote them small when she was ashamed of something.", 4.0)
			st.hosp_book = true
		return "[ E ] READ THE SURGEONS' CASE BOOK"
	if _near(p, SAPLING, 1.6):
		if use:
			st.hosp_sapling = true
			game._sound_at("choir_whisper", SAPLING + Vector3.UP, 1.5)
			game._story_event("hosp_hesk_sapling", "THE SAPLING BY THE EMPTY COT", _sapling_text(game, st))
			game._message(_sapling_text(game, st), 6)
		return "[ E ] LISTEN TO THE SAPLING"
	if not open and _near(p, BELL, 1.5):
		return _ring(game, st, room, use)
	if not open and _near(p, SEAL, 1.9) and p.x > THEATRE_X:
		if use:
			var hint := "Roots as thick as my wrist, grown through the door. It is warm, and it is listening."
			if st.get("hosp_met", false):
				hint += " Ilse: \"It's the same wood as the trees. Give every voice its own bed and it'll let go. Or shout at it while they're singing.\""
			game._message(hint, 6)
		return "[ E ] THE ROOT KNOT  •  %d / 3 GRAFTS TRUE" % _match_count(st)
	if choice.is_empty() and open and _near(p, WITNESS, 2.4):
		return "THE WITNESS TREE  ·  KNIFE NORTH, WAX SOUTH"
	return ""


static func _talk(game, st: Dictionary, room: Dictionary, use: bool) -> String:
	if not st.get("hosp_met", false):
		if use:
			st.hosp_met = true
			var lead := "I went down to warn the Hesks. I was too slow, and then I was here."
			match Hesk.result(game):
				Hesk.PUBLIC:
					lead = "Somebody wrote Pip into the Register. I heard it come through the roots. Was that you?"
				Hesk.PRIVATE:
					lead = "Somebody knocked on the Hesk raft and kept the answer to themselves. Thank you."
			game._story_event("hosp_ilse", "ILSE VANT",
				"Ilse Vant, Seraphina's sister, struck from the Roll and half-poured in the Kiln, was kneeling by a cot singing a lullaby that wasn't hers. She's more voice than girl now, and the voice is only half there. \"They cut out what people said and planted it. The trees say it back wrong. The theatre's behind the knot. The other half of me is in there.\"",
				"ILSE  ·  \"The other half of me is in there.\"")
			_say(room, [["ILSE", lead, 4.0, "keep"], ["ILSE", "Read their charts. Every tree is somebody in a bed.", 3.6]])
			_objective(game)
		return "[ E ] SPEAK TO ILSE"
	var choice := _choice(st)
	if use and choice in ["free", "keep"]:
		More.say(game, st, "hosp_ilse", "ILSE", Color("e6d5ff"), [
			"I'll walk out with you. I want to hear myself say Sera's name properly.",
			"I said Sera's name to the door, for practice. It came out in one piece.",
		] if choice == "free" else [
			"I'll sit with Orrin a while. Somebody should talk to her in a voice she knows.",
			"Orrin's hand is warm. I'm telling her about the weather. It's mostly rain.",
		])
	elif use:
		var line := "Read the charts. Listen to the trees. Somebody's voice is in each one."
		if st.get("hosp_open", false):
			line = "It's open. I'll be at the Witness Tree. I'm not choosing for them, Caelen."
		elif _match_count(st) > 0:
			line = "%d of them know where they're going now. Keep going." % _match_count(st)
		game.narrative.say("ILSE", line, 3.8)
	return "[ E ] ILSE"


static func _chart(game, st: Dictionary, room: Dictionary, bed: int, use: bool) -> String:
	if use:
		var first: bool = not st.get("hosp_chart_%d" % bed, false)
		st["hosp_chart_%d" % bed] = true
		game._message(BEDS[bed][3], 7)
		game._sound("pickup")
		if first:
			game._story_event("hosp_chart_%d" % bed, "BED %s  ·  %s" % [ROMAN[bed], BEDS[bed][2]], BEDS[bed][3])
			if st.get("hosp_met", false) and _choice(st).is_empty():
				# Ilse goes to sit with whoever you just read about.
				room.ilse_spot = BEDS[bed][1]
				var said := {
					1: "Orrin used to sing the Hesk baby down over the quay wall. Every night. The whole quay heard it.",
					2: "Tallis gave us the burnt loaves for nothing. He shouted the price so the Crown's men would hear it.",
					3: "Marlow knew every raft by its number. He'd call them in when the fog came.",
				}
				game.narrative.say("ILSE", said[bed], 4.2)
		_objective(game)
	return "[ E ] READ THE CHART  ·  BED %s" % ROMAN[bed]


static func _turn(game, st: Dictionary, room: Dictionary, id: String, use: bool) -> String:
	if st.get("hosp_open", false) or not _choice(st).is_empty():
		return "GRAFT LINE  ·  BED %s" % ROMAN[_dial(st, id)]
	if use:
		var was := _matched(st, id)
		st["hosp_dial_" + id] = _dial(st, id) % 3 + 1
		game._sound_at("key_turn", TREES[id][1], .9 + .1 * _dial(st, id))
		_sync(game, st, true)
		if _matched(st, id) and not was:
			var bed: int = TREES[id][2]
			game._sound_at("bell", BEDS[bed][0], .6 + .1 * bed)
			game._message("BED %s STIRS  •  %d / 3 GRAFTS TRUE" % [ROMAN[bed], _match_count(st)], 3)
			if _match_count(st) == 3:
				_open(game, st, "matched")
		_objective(game)
	return "[ E ] TURN THE GRAFT DIAL  ·  BED %s" % ROMAN[_dial(st, id)]


static func _ring(game, st: Dictionary, room: Dictionary, use: bool) -> String:
	if use and room.clock - float(room.bell_t) > .8:
		room.bell_t = room.clock
		game._sound_at("bell", BELL + Vector3.UP * 1.8, 1.25)
		# Loud enough to draw orderlies. The trees only answer during the chorus.
		game.noise_events.append({"pos": BELL + Vector3.UP * 1.8, "radius": 22.0, "strength": 2.6, "ttl": 3.5})
		match room.phase:
			"calm":
				game._message("The bell rings out. The branches shift, listening. They only answer in the chorus.", 4)
			"warning":
				game._message("The trees are drawing breath…", 2)
	return "[ E ] RING THE QUIET-BELL"


static func _instrument(game, st: Dictionary, room: Dictionary, choice: String, use: bool) -> String:
	var what := "CUT EVERY GRAFT  ·  THEIR VOICES GO HOME" if choice == "free" else "SEAL EVERY GRAFT  ·  THEIR BODIES LIVE"
	if room.armed != choice or room.clock - float(room.armed_t) > 8.0:
		if use:
			room.armed = choice
			room.armed_t = room.clock
			game._message(("Their voices go home. Their bodies let go. " if choice == "free" else "They live. They never speak again. ") + "This cannot be undone.", 5)
		return "[ E ] " + what
	if use:
		room.armed = ""
		_complete(game, st, choice)
		return what
	return "[ E ] AGAIN TO CONFIRM  ·  NO UNDOING"


static func _complete(game, st: Dictionary, choice: String) -> void:
	var room := _room(game)
	if not _choice(st).is_empty():
		return
	st.graft_choice = choice
	st.hospital_done = true
	# Hints about the ward are stale now. What she told him about herself is not.
	room.queue.clear()
	game.narrative.cancel_group(THEATRE_TALK)
	game.narrative.cancel_group(WARD_TALK)
	_sync(game, st, true)
	if choice == "free":
		game._sound_at("chain_snap", WITNESS + Vector3.UP * 2, .7)
		game._story_event("hosp_choice_free", "THEIR OWN VOICES",
			"I cut every graft in the hospital. The trees let go all at once, like a held breath. Orrin finished her lullaby. Tallis called the price of bread. Marlow called raft four home. Then the roots stopped holding them, and they went quiet the ordinary way. Ilse put her hand into the Witness Tree and took the rest of herself back.",
			"THE GRAFTS ARE CUT  •  THE VOICES GO HOME")
		_cut_in(game, [
			["ORRIN", "…hush now, it's only water. There. All done.", 3.4],
			["ILSE", "Mine too.", 1.8],
			["ILSE", "Caelen. That's what I sound like. I'd forgotten.", 3.6],
			["ILSE", "Come on. I want to find Sera and say her name properly.", 4.2],
		], "hosp_outcome")
	else:
		game._sound_at("quench_hiss", WITNESS + Vector3.UP * 2, .8)
		game._story_event("hosp_choice_keep", "SEALED IN WAX",
			"I sealed the grafts with the surgeons' wax. The patients breathe. Orrin's hand is warm. None of them will ever say another word. The trees will say it for them, every chorus, for as long as the Orchard stands. Then Ilse reached into the Witness Tree and tore her own graft out with her bare hand.",
			"THE GRAFTS ARE SEALED  •  THE PATIENTS LIVE")
		_cut_in(game, [
			["ILSE", "You kept them alive. I think I'd have done the same.", 3.4],
			["ILSE", "Not mine, though. I've got a sister to shout at.", 3.4],
			["ILSE", "Go on ahead. I'll sit with Orrin a while first.", 3.4],
		], "hosp_outcome")
	if game.has_method("_on_checkpoint_reached") and ChapterRegistry.CHAPTERS.has(game.chapter_id):
		game._on_checkpoint_reached("hospital_done", "The grafting hospital")
	_objective(game)


static func _sapling_text(game, st: Dictionary) -> String:
	var text := "A sapling in a pot by an empty cot. The tag says HESK, INFANT. It doesn't hum. It's waiting for somebody to give it something to say."
	match Hesk.result(game):
		Hesk.PUBLIC:
			text = "A sapling in a pot by an empty cot. The tag says HESK, PIP, punched narrow. It hums four notes, over and over, and the last one is new."
		Hesk.PRIVATE:
			text = "A sapling in a pot by an empty cot. The tag is blank and warm. When I touch it, something knocks back, small as a fingertip."
	if _choice(st) == "free":
		text += " Every other tree here has gone quiet. This one never had a voice to give back."
	return text


static func _objective(game) -> void:
	if game.has_method("_objective") and ChapterRegistry.CHAPTERS.has(game.chapter_id):
		game._objective()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _near(p: Vector3, target: Vector3, reach: float) -> bool:
	return _flat(p, target) < reach and absf(p.y - target.y) < 1.6


# --- Guidance ---------------------------------------------------------------

static func guide(st: Dictionary) -> Dictionary:
	if st.get("hospital_done", false):
		return {"text": "EAST  ·  ON TO THE WINDMILL", "target": EXIT}
	if st.get("hosp_open", false):
		return {"text": "THEATRE  ·  THE WITNESS TREE", "target": WITNESS + Vector3(2.5, 0, 0)}
	if not st.get("hosp_met", false):
		return {"text": "THE WARD  ·  FIND ILSE BY BED I", "target": BEDS[1][1]}
	for bed: int in BEDS:
		if not st.get("hosp_chart_%d" % bed, false):
			var cot: Vector3 = BEDS[bed][0]
			return {"text": "READ THE CHART AT BED %s" % ROMAN[bed], "target": cot + Vector3(0, 0, -signf(cot.z) * 1.6)}
	for id: String in TREE_IDS:
		if not _matched(st, id):
			return {"text": "SET THE GRAFT DIAL  ·  MATCH THE VOICE", "target": TREES[id][1]}
	return {"text": "THE ROOT KNOT  ·  OPEN THE THEATRE", "target": SEAL + Vector3(1.5, 0, 0)}
