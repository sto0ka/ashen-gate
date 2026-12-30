extends RefCounted

const More := preload("res://scripts/chapters/more_to_say.gd")
const Blossoms = preload("res://scripts/chapters/orchard_blossoms.gd")
const Dressing = preload("res://scripts/chapters/orchard_dressing.gd")

## Chapter V finale: the Heart of the Orchard. The Mother Tree stands on the
## stage of a drowned amphitheatre. The Choir learned Caelen's voice from the
## pins he cut, and now it speaks to Ilse with his voice. Caelen has to find
## each root that sounds like him and hush it, while every chorus listens for
## anything that moves. His Echo then steps out of the heart. He can put it
## down, or stand on the prompter's stone and let it finish its sentence. The
## tree will stop calling the city once it has a living voice of its own:
## Caelen's, rooted for good, or Ilse's, who asks to give it hers.
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Rehearsal = preload("res://scripts/chapters/orchard_rehearsal.gd")

const META := "orchard_heart"
const AMBER := Color("ffcc90")
const VIOLET := Color("b9a8ff")
const WHISPER := Color("8e84b8")
const ILSE_COL := Color("e6d5ff")
const KING_GOLD := Color("f2dfa6")
const SERA_COL := Color("70d7df")
const WALL_H := 7.0

const CENTER := Vector3(0, 0, -50)
const ENTRANCE := Vector3(0, 0, -19.5)
const ILSE_ENTRY := Vector3(2.6, 0, -29)
const ILSE_STAGE := Vector3(4.6, 0, -40.5)
const ILSE_PLACE := Vector3(3.4, 0, -46.9)
const ILSE_STAIR := Vector3(9.3, 0, -57.6)
const HUSH_STONE := Vector3(0, 0, -41.5)
const HEART := Vector3(0, 0, -46.3)
## Behind the trunk, where all five roots are in sight.
## Speech that has to be heard before the next step opens.
const WAKE := "heart_wake"
const OFFER := "heart_offer"
const OUTCOME := "heart_outcome"
const ABOVE := "heart_above"
const WATCH := Vector3(-1.5, 1.0, -62.4)
## Come late to the prompter's stone and this much stillness still counts as hearing the Echo out.
const LATE_HUSH := 2.5
const CAELEN_ROOT := Vector3(-3.4, 0, -46.9)
const ROOT_STAIR := Vector3(11.4, 0, -60.6)
const ROOT_STAIR_FOOT := Vector3(-.2, 0, .15)
const ROOT_STAIR_TOP := Vector3(3.2, 3.0, -2.4)
const HESK_ROW := Vector3(-9.2, 0, -50.8)
const GALLERY := Vector3(9.2, 0, -50.8)
const POOL := Vector3(-6, 0, -33)
const STAGE_Z := -35.0
const KNOT_R := 6.6
const KNOT_ANGLES := [200.0, 235.0, 270.0, 305.0, 340.0]
const KNOT_NAMES := ["ORRIN", "MARLOW", "HESK", "TALLIS", "DUNMORE"]
const KNOT_WHISPERS := [
	"...the raft's only late, that's all...",
	"...mind the step, love, it's slick...",
	"...one for the moon... pip, hush, it's only counting...",
	"...i wrote our name on the list myself...",
	"...third bell. third bell. where's the boat...",
]
## The roots the Choir hides Caelen's voice in, one per chorus.
const FALSE_ORDER := [1, 4, 0]
const CHORUS_LINES := [
	"Ilse. Come away from him. I cut the lock. I'd know my own voice.",
	"Sera wrote you off the Roll. I filed you off the drum. Stay. We remember you.",
	"I told myself the notch was enough. Say it with me. It was enough.",
]
const PIN_LINES := [
	"That wasn't you. It said my name like it was reading it off a list.",
	"You hum when you're thinking. It didn't hum. ...One more, Caelen. I need to be sure.",
	"That's all of them. The only one left who sounds like you is you.",
]
const WAVES := [["shrieker", "shrieker"], ["shrieker", "acolyte", "shrieker"]]
const TIERS := [[10.5, .5], [12.0, 1.0], [13.5, 1.5]]
const AISLE := Vector2(304.0, 330.0)
const ARENA := Rect2(-16, -64, 32, 29)
const REACH := 2.3
const ECHO_ID := "heart_echo"


static func default_state() -> Dictionary:
	return {
		"heart_done": false,
		"heart_choice": "",
	}


static func _sv(st: Dictionary, key: String, fallback: Variant = false) -> Variant:
	return st.get(key, fallback)


static func _room(game) -> Dictionary:
	if game == null or not is_instance_valid(game.level_root) or not game.level_root.has_meta(META):
		return {}
	return game.level_root.get_meta(META)


static func is_open(st: Dictionary) -> bool:
	return bool(_sv(st, "mill_done")) and bool(_sv(st, "hospital_done"))


static func knot_pos(i: int) -> Vector3:
	var a := deg_to_rad(float(KNOT_ANGLES[i]))
	return CENTER + Vector3(cos(a) * KNOT_R, 0, sin(a) * KNOT_R)


static func _ch4(game) -> Dictionary:
	return game.level_states.get("ch4_hollow", {})


static func _barge_dark(game) -> bool:
	return bool(_ch4(game).get("barge_dark", false))


static func _graft(st: Dictionary) -> String:
	return str(_sv(st, "graft_choice", ""))


## True while a chorus is listening for movement. The parent echo-noise system
## can read this to treat any footstep as loud.
static func is_listening(game) -> bool:
	var room := _room(game)
	if room.is_empty():
		return false
	var st: Dictionary = game._state()
	return room.phase == "chorus" and _sv(st, "heart_woken") and not _sv(st, "heart_done") and not Rehearsal.quiet(room)


# --------------------------------------------------------------- materials --

static func _mat(color: Color, emit := Color.BLACK, energy := 0.0, alpha := 1.0, rough := .85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.roughness = rough
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _materials(room: Dictionary) -> void:
	room.bark = Dressing.bark(Color("a79aa6"), Color("0d0713"))
	room.heartwood = _mat(Color("4a3626"), Color("ffb36b"), .35)
	room.leaf = Dressing.Foliage.material(Color("a596ee"), Color("2c2258"), .07, .16)
	room.leaf_gold = Dressing.Foliage.material(Color("ffd08c"), Color("6b3a1c"), .07, .30)
	room.leaf_bloom = Dressing.Foliage.material(Color("f1e8ff"), Color("6d5a94"), .07, .34)
	room.leaf_ash = _mat(Color("4b4552"), Color("2b2338"), .3, .5)
	room.fruit = _mat(Color("d6c8ff"), VIOLET, 2.2)
	room.fruit_amber = _mat(Color("ffd9a6"), AMBER, 2.6)
	room.water = _mat(Color("0b1420"), Color("1c2f55"), .35, .62, .05)
	room.mouth_hushed = _mat(Color("1b1a20"))
	room.ilse_glow = _mat(Color("e6d5ff"), Color("c7a8ff"), 1.6, .62)
	room.ilse_warm = _mat(Color("c9a389"), Color("2b170a"), .2)
	room.ilse_cloth = _mat(Color("5a4d73"))


# ----------------------------------------------------------------- helpers --

static func _label(parent: Node3D, pos: Vector3, yaw: float, value: String, tint: Color, size := 40) -> Label3D:
	var text := Label3D.new()
	text.text = value
	text.font_size = size
	text.pixel_size = .005
	text.position = pos
	text.rotation.y = yaw
	text.modulate = tint
	text.outline_size = 7
	parent.add_child(text)
	return text


static func _sphere(parent: Node3D, node_name: String, pos: Vector3, radius: float, mat: Material, squash := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 * squash
	mesh.radial_segments = 12
	mesh.rings = 6
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A tapered cylinder from a to b (the tree's limbs and roots).
static func _limb(parent: Node3D, node_name: String, a: Vector3, b: Vector3, r_a: float, r_b: float, mat: Material, sides := 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.height = maxf(.01, a.distance_to(b))
	mesh.bottom_radius = r_a
	mesh.top_radius = r_b
	mesh.radial_segments = sides
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = mat
	var up := (b - a).normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < .95 else Vector3.RIGHT
	var side := up.cross(ref).normalized()
	var fwd := side.cross(up).normalized()
	mi.transform = Transform3D(Basis(side, up, fwd), (a + b) * .5)
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- building --

static func _shell(game, root: Node3D, room: Dictionary, m: Dictionary) -> void:
	L.slab(root, "heart_floor", Rect2(-16, -64, 32, 46), 0.0, m.stone, .6)
	L.box(root, "wall_west", Vector3(-15.7, WALL_H * .5, -41), Vector3(.6, WALL_H, 46), m.basalt)
	L.box(root, "wall_east", Vector3(15.7, WALL_H * .5, -41), Vector3(.6, WALL_H, 46), m.basalt)
	L.box(root, "wall_north", Vector3(0, WALL_H * .5, -63.7), Vector3(32, WALL_H, .6), m.basalt)
	# Empty choir stalls continue up the walls above the flooded seating.
	for side in [-1, 1]:
		var arcade := Node3D.new()
		root.add_child(arcade)
		arcade.position = Vector3(side * 15.19, 0, -41)
		arcade.rotation.y = -side * PI * .5
		for i in range(-4, 5):
			var x := i * 5.0
			L.box(arcade, "screen", Vector3(x, 3.3, 0), Vector3(4.88, 6.6, .18), m.timber, false)
			L.vaulted_rib(arcade, Vector3(x, 5, .12), 5, 3.2, m.stone, m.brass)
			for dx in [-2.5, 2.5]:
				L.box(arcade, "choir_post", Vector3(x+dx, 2.5, .1), Vector3(.32, 5, .4), m.stone, false)
			for j in range(-2, 3):
				var drop := 1.6 + absf(j) * .8
				var foot := Vector3(x + j * .52, drop, .25)
				_limb(arcade, "organ_pipe", foot, Vector3(foot.x, 5.9, .25), .08, .12, m.brass)
				_sphere(arcade, "pipe_light", foot, .085, room.fruit)
	# The south wall leaves x -3..3 open for the hub path at z -18.
	for side in [-1, 1]:
		L.box(root, "wall_south", Vector3(side * 9.5, WALL_H * .5, -18.3), Vector3(13, WALL_H, .6), m.basalt)
		L.box(root, "entrance_jamb", Vector3(side * 3.23, WALL_H * .5 + .01, -18.3), Vector3(.5, WALL_H + .02, .9), m.timber, false)
		# Two dead orchard rows line the approach; each tree once held a voice.
		for i in 4:
			var z := -22.0 - i * 3.6
			var x: float = side * (6.5 + (i % 2) * 2.5)
			_dead_tree(root, room, Vector3(x, 0, z), i * 3 + (side + 1))
	L.box(root, "entrance_lintel", Vector3(0, WALL_H - .28, -18.3), Vector3(7, .6, .9), m.timber, false)
	# Ankle-deep black water over the bowl. Purely visual; the floor holds.
	var water := MeshInstance3D.new()
	water.name = "drowned_water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(31, 40)
	water.mesh = plane
	water.position = Vector3(0, .07, -43.5)
	water.material_override = room.water
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	# Rim braziers. With the barge dark they hold only cold ash.
	room.rim = []
	for i in 6:
		var x := -11.0 if i % 2 == 0 else 11.0
		var z := -22.5 - (i / 2) * 4.5
		L.cylinder(root, "rim_brazier", Vector3(x, .5, z), .32, 1.0, m.iron, true, 8)
		var coal := L.cylinder(root, "rim_coal", Vector3(x, 1.05, z), .26, .12, m.ember, false, 8)
		room.rim.append({"coal": coal, "light": game._light(Vector3(x, 1.6, z), AMBER, 1.3, 6.0)})


static func _dead_tree(root: Node3D, room: Dictionary, base: Vector3, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + seed_value
	var top := base + Vector3(rng.randf_range(-.4, .4), 3.2, rng.randf_range(-.4, .4))
	var snag := MeshInstance3D.new()
	snag.name = "orchard_snag"
	snag.mesh = Dressing.Foliage.snag(seed_value % 4)
	snag.material_override = room.bark
	snag.position = base - Vector3.UP * .05
	snag.rotation.y = seed_value * 1.9
	snag.scale = Vector3(7.4, 5.6, 7.4)
	root.add_child(snag)
	var trunk := StaticBody3D.new()
	trunk.name = "orchard_trunk_body"
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = .34
	shape.height = 3.0
	col.shape = shape
	col.position = base + Vector3.UP * 1.5
	trunk.add_child(col)
	root.add_child(trunk)
	for j in 3:
		var a := rng.randf_range(0, TAU)
		var tip := top + Vector3(cos(a) * 1.4, rng.randf_range(.4, 1.1), sin(a) * 1.4)
		if j == 0:
			var bough := Dressing.begin()
			Dressing.limb(bough, [base.lerp(top, .72), top.lerp(tip, .45) + Vector3.UP * .1, tip], [.13, .08, .03], 6)
			Dressing.add(root, "orchard_branch", bough, room.bark)
			L.hanging_chain(root, tip, tip + Vector3.DOWN * .7, .015, room.bark)
			_sphere(root, "withered_voice", tip + Vector3.DOWN * .85, .12, room.leaf_ash)


static func _tiers(game, root: Node3D, st: Dictionary, room: Dictionary, m: Dictionary) -> void:
	# Three stone rings face the tree, broken by the north-east aisle.
	for tier: Array in TIERS:
		var r: float = tier[0]
		var h: float = tier[1]
		var deg := 165.0
		while deg < 375.0:
			var mid := deg + 4.0
			var wrapped := fmod(mid, 360.0)
			if wrapped < AISLE.x or wrapped > AISLE.y:
				var a := deg_to_rad(mid)
				var pos := CENTER + Vector3(cos(a) * r, h * .5, sin(a) * r)
				var seat := L.box(root, "amphi_tier", pos, Vector3(1.5, h, r * deg_to_rad(8.0) + .06), m.stone)
				seat.rotation.y = -a
				L.box(root, "tier_lip", pos + Vector3(0, h * .5 + .02, 0) - Vector3(cos(a), 0, sin(a)) * .7, Vector3(.08, .04, 1.0), m.brass, false).rotation.y = -a
			deg += 8.0
	# Flat mounts for the two nameplates on the curved bottom riser.
	for side in [-1, 1]:
		L.box(root, "tier_mount", CENTER + Vector3(side * 9.72, .25, 0), Vector3(.15, .2, 1.6), m.iron, false)
	# Reserved seats: four on the Hesk row, the last one small.
	var reserved := _label(root, CENTER + Vector3(-9.6, .25, 0), PI * .5, "RESERVED  •  HESK  •  FOUR", Color("d8c7b0"), 30)
	Signs.board(reserved, PI * .5, m, {"mat": m.iron, "glow": true})
	for i in 4:
		var cushion := L.box(root, "hesk_cushion", HESK_ROW + Vector3(-1.3, .55, -1.5 + i * 1.0), Vector3(.5, .1, .5 if i < 3 else .32), m.timber, false)
		cushion.rotation.y = .1 * i
	# The patients' gallery: who sits here depends on what Caelen did at the hospital.
	room.patients = []
	var graft := _graft(st)
	for i in 6:
		var a := deg_to_rad(350.0 - i * 6.0) if i < 3 else deg_to_rad(345.0 + (i - 3) * 6.0 + 3.0)
		var r := 12.0 if i < 3 else 13.5
		var h := 1.0 if i < 3 else 1.5
		var outward := Vector3(cos(a), 0, sin(a))
		var seat := CENTER + outward * r + Vector3.UP * h
		if graft == "free":
			var body := Dressing.shade(root, ["ward_a", "ward_b", "ward_c"][i % 3], Color("d7c2ff"), 1.24 + .04 * (i % 4))
			body.name = "patient_%d" % i
			# Feet rest on the tread below, clear of the stone riser.
			body.position = seat - outward * .95 - Vector3.UP * .5
			body.rotation.y = atan2(-cos(a), -sin(a))
			room.patients.append(body)
		else:
			L.box(root, "empty_sheet", seat + Vector3.UP * .06, Vector3(.6, .06, .8), m.ash, false)
	var gallery := _label(root, CENTER + Vector3(9.6, .25, 0), -PI * .5, "THE PATIENTS' GALLERY", ILSE_COL, 30)
	Signs.board(gallery, -PI * .5, m, {"mat": m.iron, "glow": true})
	# The home light sits on the north tier when the kitchen window answered.
	room.home_lamp = L.cylinder(root, "home_lamp", CENTER + Vector3(-2.5, 1.85, -13.4), .16, .5, m.ember, false, 8)
	room.home_light = game._light(CENTER + Vector3(-2.5, 2.4, -13.2), AMBER, 1.8, 7.0)
	var lit: bool = "home_light" in game.story_flags
	room.home_lamp.visible = lit
	room.home_light.visible = lit


static func _mother_tree(game, root: Node3D, st: Dictionary, room: Dictionary) -> void:
	var tree := Node3D.new()
	tree.name = "mother_tree"
	root.add_child(tree)
	room.tree = tree
	# Trunk: a twisted, flaring column with one solid collider at its foot.
	var pts: Array[Vector3] = []
	for i in 9:
		pts.append(CENTER + Vector3(sin(i * .7) * .45, i * 1.5, cos(i * .55) * .35))
	var line := []
	var girth := []
	for i in 33:
		var t := i / 4.0
		var k := mini(int(t), 7)
		line.append(pts[k].cubic_interpolate(pts[k + 1], pts[maxi(k - 1, 0)], pts[mini(k + 2, 8)], t - k))
		girth.append(lerpf(2.6, .95, i / 32.0))
	var stem := Dressing.begin()
	Dressing.trunk(stem, line, girth, 10, .2, 1.5, 80)
	Dressing.add(tree, "trunk", stem, room.bark)
	var wood := Dressing.begin()
	room.wood = wood
	var trunk_body := StaticBody3D.new()
	trunk_body.name = "trunk_body"
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.4
	shape.height = 8.0
	col.shape = shape
	col.position = CENTER + Vector3.UP * 4.0
	trunk_body.add_child(col)
	tree.add_child(trunk_body)
	# Buttress roots run out into the water.
	for i in 10:
		var a := i * TAU / 10.0 + .2
		var dir := Vector3(cos(a), 0, sin(a))
		var start := CENTER + dir * 1.9 + Vector3.UP * 1.4
		var mid := CENTER + dir * 3.6 + Vector3.UP * .45
		var tip := CENTER + dir * (5.0 + (i % 3)) + Vector3.UP * .05
		var veer := dir.cross(Vector3.UP) * (.55 if i % 2 else -.45)
		Dressing.limb(wood, [start, mid, (mid + tip) * .5 + veer - Vector3.UP * .08, tip + veer * 1.6 - Vector3.UP * .1], [.72, .44, .26, .05], 10, 4)
		Dressing.limb(wood, [mid, mid + dir * .9 - veer * 1.3 - Vector3.UP * .22, mid + dir * 2.1 - veer * 2.6 - Vector3.UP * .42], [.3, .18, .04], 7)
	# Branches, leaf-clouds and voice-fruit, grown from a fixed seed.
	room.leaves = []
	room.fruits = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	for i in 6:
		var a := i * TAU / 6.0 + rng.randf_range(-.25, .25)
		var start: Vector3 = pts[5 + i % 3]
		var dir := Vector3(cos(a), rng.randf_range(.35, .7), sin(a)).normalized()
		_branch(tree, room, rng, start, dir, 5.2, .75, 3)
	Dressing.add(tree, "branches", wood, room.bark)
	room.erase("wood")
	if _graft(st) == "keep":
		# Rooted voices hang heavy: a second crop of fruit low on the limbs.
		for i in 10:
			var a := i * TAU / 10.0
			var at := CENTER + Vector3(cos(a) * 4.2, 6.2 + (i % 3) * .6, sin(a) * 4.2)
			L.hanging_chain(tree, at + Vector3.UP * 1.0, at, .015, room.bark)
			room.fruits.append({"node": _sphere(tree, "rooted_voice", at, .3, room.fruit), "base": at, "phase": i * .9})
	# The heart: a seam in the trunk's south face that opens when the Echo is done.
	room.heart = L.box(tree, "heart_seam", CENTER + Vector3(0, 2.2, 2.25), Vector3(.5, 3.4, .25), game.mats.portal, false)
	room.heart_glow = game._light(CENTER + Vector3(0, 2.4, 3.4), VIOLET, 2.0, 7.0)
	room.heart_label = _label(tree, CENTER + Vector3(0, 4.6, 2.7), 0, "THE MOTHER TREE", VIOLET, 48)
	room.ilse_shade = Dressing.shade(tree, "ilse_whole", Color("d7c2ff"), 1.74)
	room.ilse_shade.name = "ilse_in_the_heart"
	room.ilse_shade.position = CENTER + Vector3(0, .5, 2.42)
	room.ilse_shade.visible = false
	# Caelen's mark has grown into the bark at the west of the heart.
	var socket := L.box(tree, "caelen_socket", CAELEN_ROOT + Vector3(0, 1.3, -.95), Vector3(1.0, 1.0, .2), game.mats.brass, false)
	room.socket = socket
	room.socket_mark = _label(socket, Vector3(0, 0, .12), 0, "KEY ✕ FORK", Color("2a1c0c"), 36)
	game._light(CENTER + Vector3(0, 9, 5), VIOLET, 3.0, 18.0)
	game._light(CENTER + Vector3(-6, 7, -2), VIOLET, 1.6, 10.0)
	game._light(CENTER + Vector3(6, 7, -2), VIOLET, 1.6, 10.0)


static func _branch(parent: Node3D, room: Dictionary, rng: RandomNumberGenerator, start: Vector3, dir: Vector3, length: float, radius: float, depth: int) -> void:
	var tip := start + dir * length
	tip.x = clampf(tip.x, -13.5, 13.5)
	tip.z = clampf(tip.z, -62.0, -38.0)
	var sag := Vector3.DOWN * length * .05 + dir.cross(Vector3.UP) * length * (.06 if depth % 2 else -.06)
	Dressing.limb(room.wood, [start - dir * radius * .4, start + (tip - start) * .5 + sag, tip + dir * .05], [radius, radius * .78, radius * (.60 if depth > 1 else .2)], 9 if depth > 1 else 6)
	if depth <= 1:
		var crown_radius := rng.randf_range(1.3, 2.0)
		var cloud := Blossoms.spray(parent, crown_radius, crown_radius * .7, tip.x)
		cloud.name = "leaf_cloud"
		cloud.scale *= 1.3
		cloud.position = tip + Vector3.UP * .4
		cloud.material_override = room.leaf
		cloud.set_meta("full_scale", cloud.scale)
		room.leaves.append(cloud)
		var hang := tip + Vector3(rng.randf_range(-.5, .5), -rng.randf_range(.9, 1.6), rng.randf_range(-.5, .5))
		L.hanging_chain(parent, tip, hang + Vector3.UP * .2, .015, room.bark)
		room.fruits.append({"node": _sphere(parent, "voice_fruit", hang, .24, room.fruit), "base": hang, "phase": rng.randf_range(0, TAU)})
		return
	for k in 2 + int(depth == 3):
		var bend := Vector3(rng.randf_range(-.6, .6), rng.randf_range(-.05, .45), rng.randf_range(-.6, .6))
		_branch(parent, room, rng, tip, (dir + bend).normalized(), length * .66, radius * .6, depth - 1)


static func _knots(game, root: Node3D, st: Dictionary, room: Dictionary) -> void:
	room.knots = []
	var hushed := int(_sv(st, "heart_knots", 0))
	for i in KNOT_NAMES.size():
		var pos := knot_pos(i)
		var out := (pos - CENTER).normalized()
		var feed := Dressing.begin()
		var from := CENTER + out * 2.0 + Vector3.UP * 1.0
		var to := pos + Vector3.UP * .55
		var bow := out.cross(Vector3.UP) * .35
		Dressing.limb(feed, [from, from.lerp(to, .4) + bow - Vector3.UP * .35, from.lerp(to, .75) - bow - Vector3.UP * .1, to], [.62, .46, .40, .5], 10, 4)
		for k in 4:
			var way := out.rotated(Vector3.UP, -1.35 + k * .9)
			Dressing.limb(feed, [to + Vector3.UP * .1, to + way * .8 - Vector3.UP * .2, to + way * 1.55 - Vector3.UP * .56], [.34, .2, .04], 7)
		Dressing.add(root, "knot_root", feed, room.bark)
		var bulb := _sphere(root, "knot", pos + Vector3.UP * .7, .78, room.bark, .9)
		var mouth_mat := _mat(Color("3b2f55"), VIOLET, .6)
		var mouth := L.box(root, "knot_mouth", pos + Vector3.UP * .78 + out * .72, Vector3(.7, .16, .1), mouth_mat, false)
		mouth.look_at_from_position(mouth.position, CENTER + Vector3.UP * .78 + out * 50.0, Vector3.UP)
		var face := (HUSH_STONE - pos).normalized()
		var tag := _label(root, pos + Vector3.UP * 1.36 + face * .56, 0, KNOT_NAMES[i], WHISPER, 34)
		tag.pixel_size = .0037
		Signs.board(tag, atan2(face.x, face.z), game.mats, {"mat": game.mats.iron, "room": KNOT_NAMES[i] + "  •  HUSHED"})
		L.box(tag, "knot_bracket", Vector3(0, 0, -.24), Vector3(.18, .12, .38), game.mats.iron, false)
		var glow: OmniLight3D = game._light(pos + Vector3(0, 1.4, 0) - out * 1.2, VIOLET, .8, 4.0)
		room.knots.append({"bulb": bulb, "mouth": mouth, "mat": mouth_mat, "tag": tag, "light": glow})
	for i in hushed:
		_hush_visual(room, FALSE_ORDER[i])


static func _hush_visual(room: Dictionary, i: int) -> void:
	var k: Dictionary = room.knots[i]
	k.mouth.get_child(0).material_override = room.mouth_hushed
	k.tag.text = KNOT_NAMES[i] + "  •  HUSHED"
	k.tag.modulate = Color("6d6878")
	k.light.light_energy = 0.0


static func _set_knot_voice(room: Dictionary, i: int, mode: String) -> void:
	if i < 0 or room.knots[i].tag.text.ends_with("HUSHED"):
		return
	var k: Dictionary = room.knots[i]
	var tint := AMBER if mode == "caelen" else VIOLET
	k.mat.emission = tint
	k.mat.emission_energy_multiplier = 3.0 if mode == "caelen" else (1.4 if mode == "sing" else .6)
	k.light.light_color = tint
	k.light.light_energy = 7.0 if mode == "caelen" else (1.2 if mode == "sing" else .8)
	k.light.omni_range = 6.0 if mode == "caelen" else 4.0
	k.tag.modulate = AMBER if mode == "caelen" else WHISPER
	k.tag.font_size = 48 if mode == "caelen" else 34


static func _ilse(game, root: Node3D, st: Dictionary, room: Dictionary) -> void:
	# Half-poured: the left side of her is iron, the right still herself.
	var ilse := Node3D.new()
	ilse.name = "ilse"
	root.add_child(ilse)
	room.ilse = ilse
	room.ilse_half = Dressing.Cast.paint(ilse, "ilse", 1.74)
	room.ilse_whole = Dressing.Cast.paint(ilse, "ilse_whole", 1.74)
	if is_instance_valid(room.ilse_whole):
		room.ilse_whole.visible = false
	room.ilse_lamp = L.cylinder(ilse, "ilse_lamp", Vector3(.38, .95, -.1), .1, .26, game.mats.flame, false, 8)
	room.ilse_lamp.visible = _barge_dark(game)
	room.ilse_light = game._light(Vector3.ZERO, ILSE_COL, 1.6, 5.0)
	room.ilse_light.reparent(ilse, false)
	room.ilse_light.position = Vector3(0, 1.8, .4)
	ilse.position = _ilse_target(st)


static func _ilse_target(st: Dictionary) -> Vector3:
	var choice := str(_sv(st, "heart_choice", ""))
	if choice == "caelen":
		return ILSE_STAIR
	if choice == "ilse" or not str(_sv(st, "heart_echo", "")).is_empty():
		return ILSE_PLACE
	if _sv(st, "heart_woken"):
		return ILSE_STAGE
	return ILSE_ENTRY


static func _stage_props(game, root: Node3D, room: Dictionary, m: Dictionary) -> void:
	L.cylinder(root, "prompters_stone", HUSH_STONE + Vector3.UP * .06, 1.15, .14, m.basalt, false, 20)
	room.stone_ring = L.cylinder(root, "prompters_ring", HUSH_STONE + Vector3.UP * .14, .95, .02, m.mana, false, 20)
	_label(root, HUSH_STONE + Vector3(0, .5, 1.25), -PI * .5, "PROMPTER'S STONE", Color("93edff"), 26).rotation = Vector3(-PI * .5, 0, 0)
	# A drowned pool at the bowl's mouth: the barge shows in it, or nothing does.
	L.cylinder(root, "reflecting_pool_rim", POOL + Vector3.UP * .05, 1.5, .1, m.brass, false, 18)
	room.reflections = []
	for i in 5:
		var spark := _sphere(root, "barge_reflection", POOL + Vector3(cos(i * 1.3) * .9, .1, sin(i * 1.3) * .7), .07, game.mats.flame)
		room.reflections.append(spark)
	# The root stair to the Register, behind a curtain of roots until the end.
	# Same bearing and landing as before, with a longer run: 3 m over 4.25 m is
	# about 35 degrees, safely under the player's 45 degree floor limit.
	L.staircase(root, "root_stair", ROOT_STAIR + ROOT_STAIR_FOOT, ROOT_STAIR + ROOT_STAIR_TOP, 1.6, room.bark, m.brass)
	room.curtain = L.box(root, "root_curtain", ROOT_STAIR + Vector3(1.6, 1.8, -1.6), Vector3(3.4, 3.6, .5), room.bark, true)
	room.curtain.rotation.y = -PI * .25
	room.stair_sign = _label(root, ROOT_STAIR + Vector3(0, 3.6, 0), -PI * .25, "ROOTS", WHISPER, 34)


static func build(game, root: Node3D, st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var room := {
		"phase": "", "last_pos": Vector3.INF, "caught": 0.0, "marked": -1, "linger": 0.0, "misses": 0, "stone_still": 0.0,
		"wave": [], "hush": false, "warned": false, "bloom": 0.0, "talk": 0, "echo_spawned": false,
	}
	_materials(room)
	root.set_meta(META, room)
	_shell(game, root, room, m)
	_tiers(game, root, st, room, m)
	_mother_tree(game, root, st, room)
	_knots(game, root, st, room)
	_stage_props(game, root, room, m)
	_ilse(game, root, st, room)
	Rehearsal.setup(root, room, m)
	# Hollowed that were not put down before a reload come back.
	var hushed := int(_sv(st, "heart_knots", 0))
	for i in mini(hushed, WAVES.size()):
		_spawn_wave(game, room, i)
	for i in int(_sv(st, "heart_wrong", 0)):
		_spawn_penalty(game, room, i, CENTER + Vector3(0, .1, -9))
	if hushed >= 3 and str(_sv(st, "heart_echo", "")).is_empty():
		_spawn_echo(game, room)
	_apply_barge(game, room)
	_apply_outcome(game, st, room, true)


static func _apply_barge(game, room: Dictionary) -> void:
	var dark := _barge_dark(game)
	for spark: Node3D in room.reflections:
		spark.visible = not dark
	for b: Dictionary in room.rim:
		b.coal.get_child(0).material_override = game.mats.ash if dark else game.mats.ember
		b.light.light_energy = 0.0 if dark else 1.3


# ----------------------------------------------------------------- enemies --

static func _wave_ids(i: int) -> Array:
	var ids := []
	for j in WAVES[i].size():
		ids.append("heart_w%d_%d" % [i, j])
	return ids


static func _stage_point(near: Vector3, a: float, r: float) -> Vector3:
	var pos := near + Vector3(cos(a) * r, .1, sin(a) * r)
	var flat := Vector3(pos.x, 0, pos.z) - CENTER
	if flat.length() < 3.4:
		pos = CENTER + flat.normalized() * 3.6 + Vector3.UP * .1
	pos.x = clampf(pos.x, -8.5, 8.5)
	pos.z = clampf(pos.z, -58.0, -37.0)
	return pos


static func _spawn_wave(game, room: Dictionary, i: int) -> void:
	var ids := _wave_ids(i)
	var near := knot_pos(FALSE_ORDER[i])
	for j in ids.size():
		var id: String = ids[j]
		game._enemy(_stage_point(near, j * 2.3 + i, 3.0), false, id, false, WAVES[i][j])
		room.wave.append(id)


static func _spawn_penalty(game, room: Dictionary, n: int, near: Vector3) -> void:
	var id := "heart_wrong_%d" % n
	game._enemy(_stage_point(near, n * 1.7, 2.6), false, id, false, "shrieker")
	room.wave.append(id)


static func _spawn_echo(game, room: Dictionary) -> void:
	room.echo_spawned = true
	game._enemy(HEART + Vector3(0, .1, 1.6), true, ECHO_ID, false, "executioner")
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == ECHO_ID:
			e.set_meta("display_name", "YOUR ECHO")
			room.echo = e
			var st: Dictionary = game._state()
			st["echo_hp"] = int(st.get("echo_hp", e.get_meta("hp")))
			e.set_meta("hp", st.echo_hp)
			var shield := float(st.get("echo_shield", CombatSystems.SHIELD_HP))
			e.set_meta("shield_hp", shield)
			e.set_meta("has_shield", shield > 0)
			if shield <= 0:
				e.get_meta("rig").get_meta("shield_node").hide()
			else:
				Meshes3D.set_shield_damage(e.get_meta("rig"), 1.0 - shield / CombatSystems.SHIELD_HP)


# A blow from the prompter's stone comes back a beat later, once per chorus.
static func _answer_blow(game, st: Dictionary, room: Dictionary, delta: float, p: Vector3) -> void:
	var e: CharacterBody3D = room.echo
	var hit := int(st.echo_hp) - int(e.get_meta("hp"))
	var singing: bool = room.phase == "chorus"
	if room.phase == "warning" or singing:
		room.heart_glow.position = e.position + Vector3(0, 1.2, .8)
		room.heart_glow.light_color = AMBER if singing else ILSE_COL
		room.heart_glow.light_energy = 1.5 if game.settings.get("reduced_effects", false) else 4.0
	if singing and hit > 0 and _on_stone(p) and not st.get("echo_answered", false):
		st["echo_answered"] = true
		st["echo_blow"] = hit
		st["echo_delay"] = .23
		game._sound_at("choir_whisper", HUSH_STONE, 1.35)
	if st.get("echo_blow", 0) > 0:
		st.echo_delay -= delta
		if st.echo_delay <= 0:
			CombatSystems.shatter_or_rip_shield(game, e)
			game._sound_at("iron_release", e.position)
			game._damage_enemy(e, int(st.echo_blow), false)
			e.set_meta("hit_flash", 0.0 if game.settings.get("reduced_effects", false) else .35)
			st.echo_blow = 0
	st["echo_hp"] = e.get_meta("hp")
	st["echo_shield"] = e.get_meta("shield_hp")


static func _alive(game, ids: Array) -> bool:
	for e in game.enemies:
		if is_instance_valid(e) and ids.has(str(e.get_meta("id", ""))) and int(e.get_meta("hp", 1)) > 0:
			return true
	return false


static func _wave_alive(game, room: Dictionary) -> bool:
	return _alive(game, room.wave)


# ----------------------------------------------------------------- outcome --

static func _apply_outcome(game, st: Dictionary, room: Dictionary, instant := false) -> void:
	var echo := str(_sv(st, "heart_echo", ""))
	var open := not echo.is_empty()
	room.heart.scale = Vector3(3.2 if open else 1.0, 1.0, 1.0)
	room.heart_glow.light_energy = 4.5 if open else 2.0
	var choice := str(_sv(st, "heart_choice", ""))
	if choice.is_empty():
		return
	room.bloom = 1.0 if instant else 0.0
	room.curtain.visible = false
	room.curtain.collision_layer = 0
	room.stair_sign.text = "THE ROOT STAIR  •  UP TO THE REGISTER"
	room.stair_sign.modulate = AMBER if choice == "caelen" else ILSE_COL
	for i in KNOT_NAMES.size():
		_hush_visual(room, i)
	var leaf: Material = room.leaf_gold if choice == "caelen" else room.leaf_bloom
	for cloud: MeshInstance3D in room.leaves:
		cloud.material_override = leaf
	for f: Dictionary in room.fruits:
		f.node.material_override = room.fruit_amber if choice == "caelen" else room.fruit
	if choice == "caelen":
		room.socket.get_child(0).material_override = game.mats.ember
		room.socket_mark.text = "CAELEN  •  ROOTED"
		room.socket_mark.modulate = AMBER
		room.heart_label.text = "THE MOTHER TREE  •  IT SPEAKS AS CAELEN"
		room.heart_label.modulate = AMBER
		room.heart_glow.light_color = AMBER
		if is_instance_valid(room.ilse_whole):
			room.ilse_half.visible = false
			room.ilse_whole.visible = true
		room.ilse_light.light_color = AMBER
	else:
		room.ilse.visible = false
		room.ilse_shade.visible = true
		room.heart_label.text = "ILSE VANT  •  THE VOICE OF THE ORCHARD"
		room.heart_label.modulate = ILSE_COL
		room.heart_glow.light_color = ILSE_COL


# --------------------------------------------------------------- per frame --

static func _on_stone(p: Vector3) -> bool:
	return Vector2(p.x - HUSH_STONE.x, p.z - HUSH_STONE.z).length() < 1.15


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	var room := _room(game)
	if room.is_empty():
		return
	var prev: String = room.phase if not str(room.phase).is_empty() else phase
	room.phase = phase
	Rehearsal.step(game, st, room, delta, phase)
	_animate(game, st, room, delta, phase)
	if game.hp <= 0 or not is_open(st):
		return
	var p: Vector3 = game.player.global_position
	var flat := Vector3(p.x, 0, p.z)
	var moved: bool = room.last_pos != Vector3.INF and flat.distance_to(room.last_pos) > .03
	room.last_pos = flat
	if _sv(st, "heart_done"):
		# Seraphina hears him coming. He does not have to ask twice.
		if not _sv(st, "heart_lead") and flat.distance_to(ROOT_STAIR) < 10.0 and not _telling(game, OUTCOME):
			_lead(game, st)
		return
	if not _sv(st, "heart_woken"):
		if p.z < STAGE_Z and absf(p.x) < 16:
			_wake(game, st, room)
		return
	if phase != prev:
		if phase == "warning" and _listens(st, room):
			game._sound_at("choir_whisper", CENTER + Vector3.UP * 5, .8)
			if not room.warned:
				room.warned = true
				game.narrative.show_style_banner("THE CHOIR DRAWS BREATH  •  HOLD STILL", VIOLET)
			game._message("YOUR ECHO DRAWS BREATH  •  STAND ON THE PROMPTER'S STONE AND HOLD STILL" if _alive(game, [ECHO_ID])
				else "THE CHOIR DRAWS BREATH  •  STAND STILL WHILE IT SINGS", 3.0)
		elif phase == "chorus":
			_chorus_start(game, st, room, p)
		elif prev == "chorus":
			_chorus_end(game, st, room)
	if phase != "chorus" and room.linger > 0.0:
		room.linger = maxf(0.0, room.linger - delta)
		if room.linger == 0.0 and room.marked >= 0:
			_set_knot_voice(room, room.marked, "idle")
			room.marked = -1
			_missed(game, room)
			game._message("YOUR VOICE FADES FROM THE ROOTS  •  LISTEN AGAIN", 2.5)
	var echo := str(_sv(st, "heart_echo", ""))
	if room.echo_spawned and echo.is_empty() and is_instance_valid(room.get("echo")) and game.enemies.has(room.echo):
		_answer_blow(game, st, room, delta, p)
	if room.echo_spawned and echo.is_empty() and not _alive(game, [ECHO_ID]):
		_echo_resolved(game, st, room, "silenced")
		return
	if phase != "chorus" or not _listens(st, room):
		room.caught = 0.0
		return
	# Everything the Choir owns stands still and sings while it listens.
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")).begins_with("heart_"):
			e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), .3))
			e.set_meta("windup", 0.0)
			e.set_meta("pending", "")
	if moved or not _on_stone(p):
		room.hush = false
		room.stone_still = 0.0
	else:
		room.stone_still += delta
		if room.stone_still >= LATE_HUSH and not room.hush and _alive(game, [ECHO_ID]):
			room.hush = true
			game._message("IT HAS SEEN YOU  •  HOLD STILL AND LET IT FINISH", 2.5)
	# Nobody is caught by a rule they have not been told yet.
	if moved and ARENA.has_point(Vector2(p.x, p.z)) and not _telling(game, WAKE):
		room.caught += delta
		if room.caught >= .6:
			room.caught = 0.0
			var hurt := 4 if _graft(st) == "free" else 7
			game._hurt(hurt, p + Vector3.UP * 3.0, VIOLET)
			game._message(
				"THE CHOIR CATCHES YOUR VOICE  •  STAND STILL" if _graft(st) != "free"
				else "THE PATIENTS HUM OVER YOU  •  STILL, IT HEARS YOU MOVE", 2.0)
	else:
		room.caught = maxf(0.0, room.caught - delta)


static func _animate(game, st: Dictionary, room: Dictionary, delta: float, phase: String) -> void:
	var t := Time.get_ticks_msec() * .001
	var singing: bool = phase == "chorus" and not _sv(st, "heart_done")
	for f: Dictionary in room.fruits:
		var lift := .12 if singing else .05
		f.node.position = f.base + Vector3(0, sin(t * (2.6 if singing else 1.1) + f.phase) * lift, 0)
	if room.echo_spawned and not _sv(st, "heart_done") and (phase == "calm" or not str(_sv(st, "heart_echo", "")).is_empty()):
		room.heart_glow.position = CENTER + Vector3(0, 2.4, 3.4)
		room.heart_glow.light_color = VIOLET
	var pulse := 1.0 + (sin(t * 3.0) * .5 + .5) * (1.5 if singing else .25)
	room.heart_glow.light_energy = lerpf(room.heart_glow.light_energy, (4.5 if not str(_sv(st, "heart_echo", "")).is_empty() else 2.0) * pulse, minf(1.0, delta * 4))
	var ring := 1.0 + .12 * sin(t * 4.0) if _alive(game, [ECHO_ID]) else 1.0
	room.stone_ring.scale = Vector3(ring, 1, ring)
	for head: Node3D in room.patients:
		head.scale = Vector3.ONE * (1.0 + (sin(t * 2.0 + head.position.x) * .06 if singing else 0.0))
	if room.ilse.visible:
		var target := Rehearsal.ilse_target(room, _ilse_target(st))
		var to: Vector3 = target - room.ilse.position
		to.y = 0
		if to.length() > .05:
			room.ilse.position += to.normalized() * minf(to.length(), delta * (5.0 if Rehearsal.active(room) else 2.4))
		var look: Vector3 = game.player.global_position
		look.y = room.ilse.position.y
		if look.distance_to(room.ilse.position) > .2:
			room.ilse.look_at(look, Vector3.UP)
	if not str(_sv(st, "heart_choice", "")).is_empty() and room.bloom < 1.0:
		room.bloom = minf(1.0, room.bloom + delta * .25)
	var grow := lerpf(.55, 1.0, room.bloom) if not str(_sv(st, "heart_choice", "")).is_empty() else 1.0
	for cloud: MeshInstance3D in room.leaves:
		cloud.scale = cloud.get_meta("full_scale") * grow


## Lines the player must be able to hear out before the next step opens.
static func _tell(game, group: String, lines: Array) -> void:
	var said := []
	for l: Array in lines:
		said.append({"speaker": l[0], "line": l[1], "duration": l[2], "color": l[3]})
	game.narrative.play_sequence(said, group)


static func _telling(game, group: String) -> bool:
	return game.narrative.is_group_live(group)


## The Choir listens until the heart is open. After that it only sings.
static func _listens(st: Dictionary, room: Dictionary) -> bool:
	return str(_sv(st, "heart_echo", "")).is_empty() and not Rehearsal.quiet(room)


static func _wake(game, st: Dictionary, room: Dictionary) -> void:
	if not _sv(st, "heart_met"):
		_meet(game, st, room)
	st["heart_woken"] = true
	game._sound_at("choir_whisper", CENTER + Vector3.UP * 4, .7)
	game.narrative.show_style_banner("THE CHOIR SPEAKS WITH YOUR VOICE", AMBER)
	_tell(game, WAKE, [
		["THE CHOIR — YOUR VOICE", "Ilse. Step away from him. That's the Hollow wearing my coat.", 4.6, AMBER],
		["ILSE", "...You both sound like you. Caelen, you both sound exactly like you.", 4.6, ILSE_COL],
		["ILSE", "When it sings, it listens. Don't move while it sings. Go round the back, where you can see all the roots. The one with your voice goes warm, the colour of your lamp.", 6.0, ILSE_COL],
	])
	var body := "The tree started talking the moment I set foot on the stage. In my voice. It told Ilse to come away from me. She can't tell us apart. Every chorus it hides my voice in one of the roots around the trunk. If I hold still and listen, I can find which, and hush it with the file."
	game._story_event("heart_voice", "MY OWN VOICE", body, "WATCH WHICH ROOT SINGS IN YOUR VOICE")
	game._on_checkpoint_reached("heart_woken", "The Mother Tree")


static func _chorus_start(game, st: Dictionary, room: Dictionary, p: Vector3) -> void:
	var hushed := int(_sv(st, "heart_knots", 0))
	game._sound_at("choir_whisper", CENTER + Vector3.UP * 6, .9)
	for i in KNOT_NAMES.size():
		_set_knot_voice(room, i, "sing")
	if hushed < FALSE_ORDER.size():
		var k: int = FALSE_ORDER[hushed]
		room.marked = k
		room.linger = 0.0
		_set_knot_voice(room, k, "caelen")
		# His own voice comes from the root itself, lower than the rest.
		game._sound_at("choir_whisper", knot_pos(k) + Vector3.UP, .55)
		game.narrative.say("THE CHOIR — YOUR VOICE", CHORUS_LINES[hushed], 5.0, AMBER)
		var other := (k + 2) % KNOT_NAMES.size()
		if not room.knots[other].tag.text.ends_with("HUSHED"):
			game.narrative.say("— WHISPER —", KNOT_WHISPERS[other], 2.8, WHISPER)
		return
	if _alive(game, [ECHO_ID]):
		room.hush = _on_stone(p)
		room.stone_still = 0.0
		if room.hush:
			game._message("HOLD STILL TO HEAR IT OUT  •  THE CHOIR ECHOES YOUR BLOW", 2.5)
		game.narrative.say("YOUR ECHO", "I rang nothing. I cut a lock. I told myself— I told myself—", 5.0, AMBER)


static func _chorus_end(game, st: Dictionary, room: Dictionary) -> void:
	for i in KNOT_NAMES.size():
		# Only the rooted voices keep the right root lit. Otherwise it goes quiet with the others.
		if i != room.marked or not _named(st, room):
			_set_knot_voice(room, i, "idle")
	if room.marked >= 0:
		room.linger = 15.0 if _graft(st) == "keep" else 9.0
		if _graft(st) == "keep":
			game._message("THE ROOTED VOICES REMEMBER WHERE IT SANG  •  " + KNOT_NAMES[room.marked], 3.5)
	if _alive(game, [ECHO_ID]):
		if room.hush:
			_dissolve_echo(game, st, room)
		else:
			game._message("IT LOSES ITS PLACE  •  STAND ON THE PROMPTER'S STONE WHILE IT SINGS", 3.5)
		st["echo_answered"] = false
	room.hush = false


# Two wrong turns at the same root and Ilse says which one it was.
static func _missed(game, room: Dictionary) -> void:
	room.misses += 1
	if room.misses == 2:
		var i: int = FALSE_ORDER[int(_sv(game._state(), "heart_knots", 0))]
		game.narrative.say("ILSE", "It was in %s, Caelen. I'm sure this time. Wait for it to sing again." % KNOT_NAMES[i].capitalize(), 4.4, ILSE_COL)


# Whether the player is told the root outright: the rooted voices remember, or Ilse has said it.
static func _named(st: Dictionary, room: Dictionary) -> bool:
	return _graft(st) == "keep" or room.misses >= 2


static func _dissolve_echo(game, st: Dictionary, room: Dictionary) -> void:
	for e in game.enemies.duplicate():
		if is_instance_valid(e) and str(e.get_meta("id", "")) == ECHO_ID:
			game.enemies.erase(e)
			e.collision_layer = 0
			e.collision_mask = 0
			var tw: Tween = e.create_tween()
			tw.tween_property(e, "scale", Vector3(1, .05, 1), 1.4)
			tw.tween_callback(e.queue_free)
	var dead: Array = st.get("dead", [])
	if not dead.has(ECHO_ID):
		dead.append(ECHO_ID)
	st["dead"] = dead
	_echo_resolved(game, st, room, "heard")


static func _echo_resolved(game, st: Dictionary, room: Dictionary, how: String) -> void:
	st["heart_echo"] = how
	room.marked = -1
	game._sound_at("bell", HEART, .55)
	if how == "heard":
		game.narrative.say("YOUR ECHO", "...that's all. That's all I wanted to say.", 3.6, AMBER)
		game.narrative.say("ILSE", "It only wanted someone to stay till the end of the sentence.", 4.2, ILSE_COL)
		var body := "I stood on the prompter's stone and let it finish. It said everything I never said at the Guild hearing. That I read the pins. That I knew the names. That I ran. Then it knelt in the water and went back into the tree. The heart is open."
		game._story_event("heart_echo_heard", "THE END OF THE SENTENCE", body, "THE ECHO KNEELS  •  THE HEART IS OPEN")
	else:
		game.narrative.say("ILSE", "...It fell the way you'd fall. I didn't look away. I wanted to.", 4.4, ILSE_COL)
		var body := "I put it down with the axe. It fell the way I would fall, one knee and then the hands. Ilse watched all of it. The heart of the tree opened behind it like a door left on the latch."
		game._story_event("heart_echo_silenced", "PUT DOWN", body, "THE ECHO FALLS  •  THE HEART IS OPEN")
	_apply_outcome(game, st, room)


# ------------------------------------------------------------- interaction --

static func _near(game, pos: Vector3) -> bool:
	var p: Vector3 = game.player.global_position
	return Vector2(p.x - pos.x, p.z - pos.z).length() < REACH


static func interact(game, use := false) -> String:
	var room := _room(game)
	if room.is_empty():
		return ""
	var st: Dictionary = game._state()
	if not is_open(st):
		return ""
	# Nothing permanent can be reached while a rehearsal is running.
	if Rehearsal.active(room):
		return Rehearsal.interact(game, st, room, use)
	var choice := str(_sv(st, "heart_choice", ""))
	var echo := str(_sv(st, "heart_echo", ""))
	if not choice.is_empty():
		var extra := _optional(game, st, room, use)
		if extra.is_empty() and choice == "caelen" and room.ilse.visible and not _telling(game, OUTCOME) and _near(game, room.ilse.position):
			if use:
				More.say(game, st, "heart_ilse", "ILSE", ILSE_COL, [
					"I'll do the talking now. You nod. We'll be fine.",
					"One of the steps up there is loose. Careful. I'd have to do the swearing for both of us.",
				])
			return "[ E ] TALK TO ILSE"
		return extra
	if not echo.is_empty():
		if _sv(st, "heart_heard") and not _telling(game, OFFER):
			if _near(game, CAELEN_ROOT):
				if use:
					_choose(game, st, room, "caelen")
				return "[ E ] ROOT YOUR VOICE IN THE MOTHER TREE  (CANNOT BE UNDONE)"
			if _near(game, ILSE_PLACE):
				if use:
					_choose(game, st, room, "ilse")
				return "[ E ] LET ILSE BECOME THE ORCHARD'S VOICE  (CANNOT BE UNDONE)"
		if _near(game, HEART):
			if _telling(game, OFFER):
				return "THE HEART IS SPEAKING"
			if use:
				_heart_speaks(game, st)
			return "[ E ] PUT YOUR EAR TO THE HEART" if not _sv(st, "heart_heard") else "[ E ] LISTEN AGAIN"
		# A rehearsal clears the air, so it waits for the offer too.
		var rehearse := "" if _telling(game, OFFER) else Rehearsal.interact(game, st, room, use)
		if not rehearse.is_empty():
			return rehearse
	if _sv(st, "heart_woken") and int(_sv(st, "heart_knots", 0)) < FALSE_ORDER.size():
		for i in KNOT_NAMES.size():
			if _near(game, knot_pos(i)) and not room.knots[i].tag.text.ends_with("HUSHED"):
				if use:
					var feedback := _pin(game, st, room, i)
					if not feedback.is_empty():
						game._message(feedback, 3.2)
				return "[ E ] HUSH THE %s ROOT WITH YOUR FILE" % KNOT_NAMES[i]
	if not _sv(st, "heart_met") and _near(game, room.ilse.position):
		if use:
			_meet(game, st, room)
		return "[ E ] ILSE  •  SHE IS WAITING UNDER THE TREES"
	var optional := _optional(game, st, room, use)
	if not optional.is_empty():
		return optional
	if room.ilse.visible and _near(game, room.ilse.position):
		if use:
			_talk(game, st, room)
		return "[ E ] TALK TO ILSE"
	return ""


static func _optional(game, st: Dictionary, room: Dictionary, use: bool) -> String:
	if _near(game, HESK_ROW) and not "heart_hesk_row" in game.story_flags:
		if use:
			var hesk := Hesk.result(game)
			var line := "Four cushions, one of them small. Nobody wrote a name on the smallest. I don't know it either."
			if hesk == Hesk.PUBLIC:
				line = "Four cushions. Someone has chalked PIP on the smallest, in the narrow punch hand from the Customs pass. The Choir skips this row when it sings."
			elif hesk == Hesk.PRIVATE:
				line = "Four cushions. The smallest one is warm. I knocked on the stone once, like a fool. Something knocked back, once, twice, once."
			game._story_event("heart_hesk_row", "THE HESK ROW", line, "RESERVED  •  HESK  •  FOUR")
			game._sound_at("lever", HESK_ROW, 1.3)
		return "[ E ] READ THE RESERVED ROW"
	if _near(game, GALLERY) and not "heart_gallery" in game.story_flags:
		if use:
			var graft := _graft(st)
			var line := "Sheets folded on the seats, as if the patients were only out for air."
			if graft == "free":
				line = "The patients whose voices I gave back sit on the high tiers in their hospital whites. They hum under the Choir, off-key, on purpose. It covers my footsteps. A little."
			elif graft == "keep":
				line = "The seats are empty. Their bodies sleep in the hospital. Their voices hang in the tree, heavy as fruit. They remember where the Choir sang a long time after it stops."
			game._sound("page", 1.0, -17.0)
			game._story_event("heart_gallery", "THE PATIENTS' GALLERY", line, "")
			game._message(line, 6.0)
		return "[ E ] LOOK UP AT THE PATIENTS' GALLERY"
	if _near(game, POOL) and not "heart_pool" in game.story_flags:
		if use:
			var line := "The water in the pool is black all the way down. No barge on it any more. I did that."
			if not _barge_dark(game):
				line = "In the pool, far down and upside-down, the lantern barge still burns. Five sparks of it. Ilse says she watched it every night from the iron."
			game._sound("page", 1.0, -17.0)
			game._story_event("heart_pool", "THE REFLECTING POOL", line, "")
			game._message(line, 5.5)
		return "[ E ] LOOK INTO THE POOL"
	return ""


static func _meet(game, st: Dictionary, room: Dictionary) -> void:
	st["heart_met"] = true
	var dark := _barge_dark(game)
	var home: bool = "home_light" in game.story_flags
	var first := "You came the long way. The Mill, and the hospital. I could hear you in the roots the whole time."
	var lamp := "I kept the last lamp. There's nothing on the water now, so I carry it." if dark else "The barge is still burning. You can see it in the pool by the steps."
	if home:
		lamp += " And there's a kitchen window up there that keeps blinking at me."
	game.narrative.say("ILSE", first, 4.8, ILSE_COL)
	game.narrative.say("ILSE", lamp, 4.6, ILSE_COL)
	game.narrative.say("ILSE", "The big tree is where they go to sing. It's learned something new. I want you to hear it before you decide anything.", 5.2, ILSE_COL)
	var body := "Ilse was under the first tree, half iron and half herself, exactly where the knock said she would be. She walked me in by the hand. Hers is cold on one side."
	game._story_event("heart_ilse", "UNDER THE TREES", body, "FOLLOW ILSE TO THE MOTHER TREE")


static func _talk(game, st: Dictionary, room: Dictionary) -> void:
	room.talk = int(room.talk) + 1
	var line := "I'm here. Mind the water, it's deeper than it looks."
	if not _sv(st, "heart_woken"):
		line = "Down the steps. Onto the stage. It'll start when you're under the branches."
	elif int(_sv(st, "heart_knots", 0)) < 3:
		line = ["Hold still when it sings. Then go to whichever root went the colour of your lamp.",
			"It doesn't hum. You always hum. That's how I'll know.",
			"If you touch the wrong root it's somebody else's voice. They'll come for you."][room.talk % 3]
	elif str(_sv(st, "heart_echo", "")).is_empty():
		line = "The prompter's stone. Actors stood there when they'd lost the line, and someone fed it to them. Let it finish, Caelen. Or don't. I'll still be here."
	elif not _sv(st, "heart_heard"):
		line = "The heart's open. Put your ear to it."
	elif str(_sv(st, "heart_choice", "")).is_empty():
		line = ["Walk it first, if you want. From the stone. Either way round. It doesn't count.",
			"Don't answer for me. Stand by your mark, or stand by me. I'll know what you mean."][room.talk % 2]
	game.narrative.say("ILSE", line, 4.6, ILSE_COL)


static func _pin(game, st: Dictionary, room: Dictionary, i: int) -> String:
	if room.phase == "chorus":
		return "IT IS STILL SINGING  •  HOLD STILL UNTIL IT STOPS"
	if _wave_alive(game, room):
		return "THE CHOIR'S HOLLOWED ARE STILL ON THE STAGE"
	if room.marked < 0:
		return "NONE OF THE ROOTS SOUND LIKE YOU YET  •  WAIT FOR THE CHORUS"
	if i != room.marked:
		var n := int(_sv(st, "heart_wrong", 0))
		st["heart_wrong"] = n + 1
		game.narrative.say("— WHISPER —", KNOT_WHISPERS[i], 3.0, WHISPER)
		_spawn_penalty(game, room, n, knot_pos(i))
		_missed(game, room)
		game._sound_at("choir_whisper", knot_pos(i), 1.2)
		if KNOT_NAMES[i] == "HESK":
			game.narrative.say("ILSE", "That's the Hesks, Caelen. That's Pip. Leave them be." if Hesk.result(game) == Hesk.PUBLIC else "That's the Hesks, Caelen. All four of them. Leave them be.", 3.4, ILSE_COL)
		return "THAT IS %s'S VOICE, NOT YOURS  •  SOMETHING CLIMBS OUT OF THE WATER" % KNOT_NAMES[i]
	var hushed := int(_sv(st, "heart_knots", 0))
	st["heart_knots"] = hushed + 1
	room.marked = -1
	room.misses = 0
	room.linger = 0.0
	_hush_visual(room, i)
	game._sound_at("iron_release", knot_pos(i), .8 + hushed * .1)
	game.narrative.say("ILSE", PIN_LINES[hushed], 4.4, ILSE_COL)
	if hushed < WAVES.size():
		_spawn_wave(game, room, hushed)
		game._on_checkpoint_reached("heart_root_%d" % (hushed + 1), "The Mother Tree")
		return "%s ROOT HUSHED  •  %d / 3  •  THE WATER STIRS" % [KNOT_NAMES[i], hushed + 1]
	_spawn_echo(game, room)
	game.narrative.show_style_banner("YOUR ECHO STEPS OUT OF THE HEART", AMBER)
	game.narrative.say("ILSE", "It's wearing your coat. ...The prompter's stone. They'd stand there and let the actor finish.", 5.0, ILSE_COL)
	var body := "With the last root hushed, the Choir put all of my voice in one place. It came out of the heart wearing my coat and my face, with my file in its hand. Ilse says actors who lost their line used to stand on the prompter's stone until someone fed it to them."
	game._story_event("heart_echo", "MY ECHO", body, "")
	game._on_checkpoint_reached("heart_root_3", "The Mother Tree")
	return "ALL THREE ROOTS HUSHED  •  YOUR ECHO WAKES"


static func _heart_speaks(game, st: Dictionary) -> void:
	var first: bool = not _sv(st, "heart_heard")
	st["heart_heard"] = true
	game._sound_at("choir_whisper", HEART, .6)
	var lines := []
	lines.append(["THE CHOIR — YOUR VOICE", "You taught the bell our names. We learned yours back, one pin at a time.", 4.6, AMBER])
	lines.append(["THE CHOIR — YOUR VOICE", "A choir with no living voice only knows how to call. Give us one, and we stop calling the city.", 5.2, AMBER])
	lines.append(["A VOICE BEYOND THE GATE", "Lock-smith. A key that stays in the door.", 3.6, KING_GOLD])
	var graft := _graft(st)
	if graft == "keep":
		lines.append(["ILSE", "You rooted the patients' voices to keep their bodies breathing. You know what this costs. Don't pretend you don't.", 5.4, ILSE_COL])
	elif graft == "free":
		lines.append(["ILSE", "You gave the patients their voices back. Listen to them up there. I want to give these that.", 5.0, ILSE_COL])
	lines.append(["ILSE", "I'm already half in the iron. Let me be its voice. I could sing them small. I could sing them home.", 5.4, ILSE_COL])
	if first:
		lines.append(["ILSE", "We could walk it first. The prompter's stone, that's what it was for. Your half or mine.", 4.8, ILSE_COL])
		var body := "The tree has my voice and the Choir sings with it. Give it a living voice of its own and it stops calling the city down. My mark has grown into the bark on the west side of the heart. I could root my voice there, and never speak again. Or Ilse, half-poured and half herself, standing on the east side. She asked."
		game._story_event("heart_offer", "A LIVING VOICE", body, "")
	_tell(game, OFFER, lines)
	game._message("LISTEN, THEN CHOOSE  •  YOUR MARK (WEST OF THE HEART)  •  OR ILSE (EAST)  •  OR REHEARSE ON THE STONE", 7.0)


static func _choose(game, st: Dictionary, room: Dictionary, choice: String) -> void:
	if Rehearsal.active(room) or not str(_sv(st, "heart_choice", "")).is_empty():
		return
	Rehearsal.silence(game)
	st["heart_choice"] = choice
	st["heart_done"] = true
	for e in game.enemies.duplicate():
		if is_instance_valid(e) and str(e.get_meta("id", "")).begins_with("heart_"):
			game._damage_enemy(e, 9999, false)
	var dark := _barge_dark(game)
	var graft := _graft(st)
	var hesk := Hesk.result(game)
	var lines := []
	var body := ""
	if choice == "caelen":
		game._sound_at("bell", CAELEN_ROOT, .45)
		lines.append(["THE CHOIR — YOUR VOICE", "...go home. go home. go home...", 3.6, AMBER])
		lines.append(["ILSE", "Caelen? Your voice is in the leaves. ...I'm warm. I'm all here.", 4.6, ILSE_COL])
		lines.append(["ILSE", "The barge is dark, but the tree is lit. They'll steer by you now." if dark else "Look in the water. The barge is answering the tree.", 4.4, ILSE_COL])
		if graft == "keep":
			lines.append(["ILSE", "Like the patients. You kept their voices to keep them alive. Now yours keeps us.", 4.8, ILSE_COL])
		elif graft == "free":
			lines.append(["ILSE", "The patients are singing your last words back to you. You gave them theirs.", 4.6, ILSE_COL])
		lines.append(["A VOICE BEYOND THE GATE", "Lock-smith. Now you are in the door.", 3.6, KING_GOLD])
		lines.append(["ILSE", "There's a stair in the roots. It goes up to the Register. To Sera. I'll do the talking.", 5.0, ILSE_COL])
		body = "I put my palm on the Key-and-Fork grown into the bark and said one more sentence out loud. \"Ilse, go home.\" The tree took the rest. I can't speak now. Every root in the orchard says it for me, and the Choir has stopped calling the city. Ilse came out of the iron warm on both sides. She'll talk for me now."
	else:
		game._sound_at("bell", ILSE_PLACE, .7)
		lines.append(["ILSE", "Don't look like that. I've been half a song for forty nights. Now I get to be all of one.", 5.0, ILSE_COL])
		lines.append(["THE ORCHARD — ILSE'S VOICE", "...hush now. hush. nobody's calling you tonight...", 4.2, ILSE_COL])
		lines.append(["THE ORCHARD — ILSE'S VOICE", "...the lamp's gone from the water. i'll sing the boats in instead..." if dark else "...i can see the barge from here. it's beautiful...", 4.2, ILSE_COL])
		if graft == "keep":
			lines.append(["THE ORCHARD — ILSE'S VOICE", "...your patients are in here with me. i'll keep them company...", 4.2, ILSE_COL])
		elif graft == "free":
			lines.append(["THE ORCHARD — ILSE'S VOICE", "...your patients are singing harmony. badly. i love them...", 4.2, ILSE_COL])
		lines.append(["THE ORCHARD — ILSE'S VOICE", "...go up the root stair. tell sera. i'm in every tree in the city now. she'll have to listen...", 5.4, ILSE_COL])
		body = "Ilse walked into the heart and the tree closed over her like water. The Choir sings in her voice now. It doesn't call. It hums. Up in the city, I think, nobody dreamt of drowning tonight. I kept my voice. I have nobody left to use it on but her sister."
	if hesk == Hesk.PUBLIC:
		lines.append(["— WHISPER —", "...pip hesk. present...", 3.0, WHISPER])
		body += " On the Hesk row a small voice said its own name, and the whole bowl answered it."
	elif hesk == Hesk.PRIVATE:
		body += " Someone on the Hesk row knocked once, twice, once."
	else:
		body += " Four seats on the Hesk row. Someone was sitting in the smallest one."
	if "home_light" in game.story_flags:
		body += " High above the bowl, the kitchen window blinked. Once for every hand on the Hesk raft."
	_tell(game, OUTCOME, lines)
	game.narrative.show_style_banner("THE ORCHARD STOPS CALLING", AMBER if choice == "caelen" else ILSE_COL)
	# "heart_ilse" is the page about meeting her under the trees.
	game._story_event("heart_caelen" if choice == "caelen" else "heart_ilse_voice", "THE VOICE OF THE ORCHARD", body, "")
	_apply_outcome(game, st, room)
	game._message("THE MOTHER TREE BLOOMS  •  A STAIR OPENS IN THE NORTH-EAST ROOTS", 6.0)


static func _lead(game, st: Dictionary) -> void:
	st["heart_lead"] = true
	game._sound_at("bell", ROOT_STAIR + Vector3.UP * 3, 1.2)
	var line := "Who's down there? ...Ilse? Ilse, is that you talking? Then whose voice is in the trees?"
	if str(_sv(st, "heart_choice", "")) == "ilse":
		line = "Caelen. The trees in the Register garden started singing an hour ago. They sound like my sister. What did you do?"
	_tell(game, ABOVE, [["SERAPHINA — FROM ABOVE", line, 5.4, SERA_COL]])
	var body := "At the top of the root stair there is a grate, and above it the Register garden, and a lamp, and Seraphina's voice. She is writing names. I can hear the pen."
	game._story_event("heart_lead", "CHAPTER VI  •  THE REGISTER", body, "CHAPTER V COMPLETE  •  THE REGISTER LIES ABOVE")


# ------------------------------------------------------------------ guide --

static func active_guide(game, st: Dictionary) -> Dictionary:
	var room := _room(game)
	if room.is_empty() or not is_open(st):
		return guide(st)
	if _sv(st, "heart_done"):
		if _telling(game, OUTCOME):
			return {"text": "THE ORCHARD STOPS CALLING  •  LISTEN", "target": HEART}
		return guide(st)
	if Rehearsal.active(room):
		return Rehearsal.guide(room)
	if not _sv(st, "heart_woken"):
		return guide(st)
	if _telling(game, OFFER):
		return {"text": "THE HEART IS OPEN  •  LISTEN", "target": HEART}
	if room.phase == "chorus" and _listens(st, room):
		if _alive(game, [ECHO_ID]):
			return {"text": "IT SINGS  •  STAND STILL ON THE STONE", "target": HUSH_STONE}
		if int(_sv(st, "heart_knots", 0)) >= FALSE_ORDER.size():
			return {"text": "THE CHOIR SINGS  •  STAND STILL", "target": CENTER}
		return {"text": "STAND STILL  •  WATCH FOR THE WARM ROOT", "target": CENTER}
	for e in game.enemies:
		if is_instance_valid(e) and room.wave.has(str(e.get_meta("id", ""))) and int(e.get_meta("hp", 1)) > 0:
			return {"text": "CLEAR THE CHOIR'S HOLLOWED", "target": e.global_position}
	if room.marked >= 0:
		if _named(st, room):
			return {"text": "HUSH THE %s ROOT" % KNOT_NAMES[room.marked], "target": knot_pos(room.marked)}
		return {"text": "HUSH THE ROOT THAT SANG AS YOU", "target": CENTER}
	if room.phase == "warning" and _alive(game, [ECHO_ID]):
		return {"text": "GET ON THE STONE  •  IT IS ABOUT TO SING", "target": HUSH_STONE}
	return guide(st)


static func guide(st: Dictionary) -> Dictionary:
	if not is_open(st):
		return {"text": "SEALED  •  FINISH THE MILL AND HOSPITAL", "target": ENTRANCE}
	if _sv(st, "heart_lead"):
		return {"text": "CHAPTER V COMPLETE  •  THE ROOT STAIR", "target": ROOT_STAIR}
	if _sv(st, "heart_done"):
		return {"text": "THE ROOT STAIR  •  LISTEN UP", "target": ROOT_STAIR}
	if not _sv(st, "heart_met"):
		return {"text": "FIND ILSE UNDER THE TREES", "target": ILSE_ENTRY}
	if not _sv(st, "heart_woken"):
		return {"text": "STEP ONTO THE DROWNED STAGE", "target": HUSH_STONE}
	if int(_sv(st, "heart_knots", 0)) < FALSE_ORDER.size():
		return {"text": "LISTEN  •  WHICH ROOT HAS YOUR VOICE?", "target": WATCH}
	if str(_sv(st, "heart_echo", "")).is_empty():
		return {"text": "FIGHT YOUR ECHO OR HEAR IT FROM THE STONE", "target": HUSH_STONE}
	if not _sv(st, "heart_heard"):
		return {"text": "THE HEART IS OPEN  •  LISTEN", "target": HEART}
	return {"text": "CHOOSE  •  YOUR MARK OR ILSE'S SONG", "target": HEART}
