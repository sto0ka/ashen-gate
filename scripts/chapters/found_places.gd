extends RefCounted
## Four corners of the world that had nothing in them. Somebody was here, and
## left things. Nothing is explained and nothing is needed.
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Fittings = preload("res://scripts/fittings.gd")

## IX. The yard east of the House of Accounts: a street of doors, no houses.
const LANE := Vector3(46.2, 0.0, -41.0)
const HOME := Vector3(46.2, 1.3, -54.55)
const NAMES := ["LADLE", "COMB", "THREAD", "SPARROW", "CANDLE", "SHOE", "NEEDLE", "PLUM", "CUP", "ROPE"]
const COATS := ["478374", "873f39", "496b88", "a1783a", "554565", "386269"]


static func parish(game, root: Node3D) -> void:
	var m: Dictionary = game.mats
	var holder := _holder(root, "held_doors")
	var coats: Array[Material] = []
	for tint: String in COATS:
		var paint: StandardMaterial3D = m.timber.duplicate()
		paint.albedo_color = Color(tint).lightened(.18)
		coats.append(paint)
	var mats := {"timber": m.timber, "iron": m.iron, "brass": m.brass, "paint": Fittings.paint()}
	var f := Fittings.new()
	for i in 10:
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := LANE + Vector3(side * 2.35, 0, -2.5 * floorf(i / 2.0))
		_door(holder, f, at, -side * PI * .5, coats[(i * 5 + 1) % 6], NAMES[i], i)
	# The end of the street. Six more doors make a room behind this one.
	var front := Vector3(HOME.x, 0, HOME.z)
	_door(holder, f, front, 0.0, coats[3], "BUTTON", 10)
	for side: float in [-1.0, 1.0]:
		for i in 2:
			var leaf := L.box(holder, "shelter_door", front + Vector3(side * 1.02, 1.18, -.72 - i * 1.2), Vector3(.07, 2.36, 1.16), coats[(i + (2 if side > 0 else 4)) % 6])
			leaf.rotation.z = side * .03
			f.box("iron", front + Vector3(side * 1.08, 1.98, -.72 - i * 1.2), Vector3(.03, .07, 1.1))
		L.box(holder, "shelter_side", front + Vector3(side * .87, 1.2, -.03), Vector3(.42, 2.4, .08), m.timber)
	for i in 2:
		L.box(holder, "shelter_roof_door", front + Vector3(0, 2.62, -.72 - i * 1.2), Vector3(2.5, .07, 1.16), coats[(i * 3 + 5) % 6]).rotation.z = .04
	# Their mat, their bottle, their light.
	f.box("paint", front + Vector3(0, .02, .72), Vector3(1.0, .03, .58), Basis(Vector3.UP, .06), Color("6b4a34"))
	for k: float in [-.36, 0.0, .36]:
		f.box("paint", front + Vector3(k, .04, .72), Vector3(.07, .012, .56), Basis(Vector3.UP, .06), Color("a9834f"))
	f.rod("paint", front + Vector3(.72, 0, .34), front + Vector3(.72, .26, .34), .055, 8, Color("d8dccb"))
	f.rod("paint", front + Vector3(.72, .26, .34), front + Vector3(.72, .36, .34), .05, 8, Color("d8dccb"), .022)
	L.box(holder, "shelter_glow", front + Vector3(0, .035, .13), Vector3(1.1, .05, .02), game._material(Color("ff9a3c"), true), false)
	game._light(front + Vector3(0, .5, 1.0), Color("ffab5c"), 1.7, 4.2)
	for z: float in [-1.6, -8.0]:
		game._light(LANE + Vector3(0, 3.0, z), Color("d6ccff"), 1.9, 7.5)
	f.build(holder, mats, "held_doors", true, 60.0)
	var words := Label3D.new()
	words.text = "DOORS HELD AGAINST RENT"
	words.font_size = 48
	words.pixel_size = .0036
	words.modulate = Color("ffe5ae")
	words.position = LANE + Vector3(-3.6, 1.75, 1.6)
	holder.add_child(words)
	Signs.board(words, 0.0, m, {"hand": "plain", "mat": m.iron, "both": true, "post": 1.75})
	game._pickup(front + Vector3(-1.5, .6, 1.0), "green", "parish_doors_green")


## A door on its own two feet: sill, struts, frame, leaf and name plate.
static func _door(holder: Node3D, f: Fittings, at: Vector3, yaw: float, coat: Material, title: String, i: int) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var body := L.box(holder, "held_door", at + Vector3.UP * 1.18, Vector3(1.14, 2.36, .08), coat)
	body.rotation.y = yaw
	var put := func(kind: String, p: Vector3, size: Vector3, tint := Color.WHITE) -> void:
		f.box(kind, at + turn * p, size, turn, tint)
	for x: float in [-.65, .65]:
		put.call("timber", Vector3(x, 1.24, 0), Vector3(.15, 2.48, .17))
		if i < 10:
			put.call("timber", Vector3(x, .05, -.1), Vector3(.13, .1, 1.1))
			f.rod("timber", at + turn * Vector3(x, .1, -.58), at + turn * Vector3(x, 1.5, -.06), .035, 4)
	put.call("timber", Vector3(0, 2.445, 0), Vector3(1.45, .19, .19))
	for y: float in [.3, 1.95]:
		put.call("iron", Vector3(0, y, .05), Vector3(1.1, .07, .025))
	f.rod("brass", at + turn * Vector3(-.43, 1.02, .03), at + turn * Vector3(-.43, 1.02, .13), .05, 8)
	put.call("iron", Vector3(0, 2.2, .055), Vector3(.86, .23, .03))
	var words := Label3D.new()
	words.text = title
	words.font_size = 48
	words.pixel_size = .0029
	words.modulate = Color("ffe5ae")
	words.position = at + turn * Vector3(0, 2.2, .078)
	words.rotation.y = yaw
	words.double_sided = false
	holder.add_child(words)
	match i:
		3:  # A child measured against the jamb, six birthdays.
			for k in 6:
				put.call("paint", Vector3(.65, .82 + .085 * k - .006 * k * k, .09), Vector3(.09, .014, .012), Color("e8dcc0"))
		4:  # Still locked. The key is in it.
			put.call("brass", Vector3(-.43, .86, .06), Vector3(.02, .05, .07))
			put.call("brass", Vector3(-.43, .86, .12), Vector3(.012, .08, .06))
		5:  # A flap for the cat.
			put.call("iron", Vector3(.2, .24, .055), Vector3(.34, .36, .02))
			put.call("timber", Vector3(.2, .23, .07), Vector3(.27, .28, .015))
		8:  # Post, still arriving.
			for k in 4:
				put.call("paint", Vector3(.1 - k * .13, .015 + k * .008, .32 + .05 * (k % 2)), Vector3(.24, .008, .15), Color("e6d9b8"))


## VII. Two linesmen on the return walk went up to look at a joint and were
## called away before their tea.
static func relay(game, root: Node3D) -> void:
	var m: Dictionary = game.mats
	var holder := _holder(root, "linesmen_tea")
	var f := Fittings.new()
	var mats := {"timber": m.timber, "iron": m.iron, "brass": m.brass, "paint": Fittings.paint()}
	# The ladder stands against the first main.
	var foot := Vector3(48.75, 0, 20.4)
	var head := Vector3(49.72, 5.35, 20.4)
	for z: float in [-.24, .24]:
		f.rod("timber", foot + Vector3(0, 0, z), head + Vector3(0, 0, z), .04, 6)
	for i in 14:
		var at := foot.lerp(head, (i + .8) / 14.6)
		f.rod("timber", at + Vector3(0, 0, -.25), at + Vector3(0, 0, .25), .022, 6)
	var rung := L.box(holder, "ladder_foot", Vector3(48.95, 1.0, 20.4), Vector3(.24, 2.0, .56), m.timber)
	(rung.get_child(0) as MeshInstance3D).hide()
	# Lagging wound half way along the joint, the end still hanging.
	for i in 6:
		f.box("paint", Vector3(50, 5.5, 20.0 + i * .13), Vector3(.5, .5, .12), Basis(Vector3.BACK, .02 * (i % 3)), Color("b9a37c").darkened(.06 * (i % 2)))
	f.box("paint", Vector3(50.24, 4.95, 20.72), Vector3(.015, .75, .11), Basis(Vector3.BACK, .08), Color("b9a37c"))
	L.box(holder, "tea_crate", Vector3(49.0, .32, 22.0), Vector3(.7, .64, .7), m.timber)
	for z: float in [21.0, 23.0]:
		L.box(holder, "tea_crate", Vector3(49.0, .2, z), Vector3(.5, .4, .5), m.timber)
	var top := Vector3(49.0, .65, 22.0)
	for z: float in [-.2, .2]:
		f.rod("paint", top + Vector3(.12, 0, z), top + Vector3(.12, .1, z), .045, 10, Color("dfe4dc"))
		f.rod("paint", top + Vector3(.12, .1, z), top + Vector3(.12, .104, z), .037, 10, Color("4a2c17"))
	f.rod("iron", top + Vector3(-.16, 0, .05), top + Vector3(-.16, .2, .05), .09, 10)
	f.rod("iron", top + Vector3(-.16, .2, .05), top + Vector3(-.16, .27, .05), .09, 10, Color.WHITE, .03)
	# One tin is open and shared out in two halves. The other is still shut.
	f.box("brass", Vector3(49.0, .43, 23.0), Vector3(.3, .06, .2), Basis(Vector3.UP, .4))
	f.box("paint", top + Vector3(-.02, .02, -.08), Vector3(.11, .035, .09), Basis(Vector3.UP, .3), Color("c99a5b"))
	f.box("paint", top + Vector3(.02, .02, -.2), Vector3(.1, .035, .09), Basis(Vector3.UP, -.5), Color("c99a5b"))
	f.box("paint", Vector3(49.0, .42, 21.0), Vector3(.44, .035, .2), Basis(Vector3.UP, -.2), Color("7d2f36"))
	f.box("paint", Vector3(49.24, .27, 21.03), Vector3(.02, .32, .19), Basis(Vector3.UP, -.2), Color("7d2f36"))
	f.build(holder, mats, "linesmen_tea", true, 50.0)
	game._light(Vector3(49.5, 1.7, 22.0), Color("ffb56a"), 1.5, 4.0)
	game._pickup(Vector3(49.3, .55, 24.4), "mana", "relay_linesmen_mana")


## XVII. Under the west wall-walk, out of the rain: nine hooks, nine cups.
static func keep(game, holder: Node3D) -> void:
	var m: Dictionary = game.mats
	var place := _holder(holder, "watch_room")
	var f := Fittings.new()
	var mats := {"timber": m.timber, "iron": m.iron, "paint": Fittings.paint(.95)}
	var x := -55.3
	L.box(place, "hook_board", Vector3(x, 1.72, -1.0), Vector3(.1, .34, 5.0), m.timber)
	for z: float in [-3.4, 1.4]:
		L.box(place, "hook_post", Vector3(x - .1, .97, z), Vector3(.14, 1.94, .14), m.timber)
	L.box(place, "watch_bench", Vector3(x + .3, .44, -1.0), Vector3(.5, .1, 4.8), m.timber)
	for z: float in [-3.1, -1.0, 1.1]:
		f.box("timber", Vector3(x + .3, .2, z), Vector3(.4, .4, .12))
	var coil := TorusMesh.new()
	coil.inner_radius = .125
	coil.outer_radius = .15
	coil.rings = 16
	coil.ring_segments = 6
	var cords: Array[Transform3D] = []
	for i in 9:
		var z := -3.1 + i * .525
		f.rod("iron", Vector3(x + .04, 1.76, z), Vector3(x + .2, 1.8, z), .016, 5)
		var last := i == 8
		if not last:
			for k in 4:
				var sag := 1.2 + .05 * ((i + k * 2) % 4)
				var hang := Basis(Vector3.RIGHT, .05 * ((i + k) % 3 - 1)) * Basis(Vector3.BACK, PI * .5)
				cords.append(Transform3D(hang * Basis.from_scale(Vector3(sag, 1, .8 + .04 * k)), Vector3(x + .09 + .026 * k, 1.78 - .15 * sag, z)))
		# Eight cups are turned down. The last was put back the right way up.
		var cup := Vector3(x + .3, .49, z)
		f.rod("paint", cup, cup + Vector3.UP * .11, .034 if last else .046, 10, Color("8d8470"), .046 if last else .034)
		if last:
			f.rod("paint", cup + Vector3.UP * .11, cup + Vector3.UP * .112, .036, 10, Color("2a2622"))
	L.instances(place, "watch_cords", coil, _cord(), cords)
	# A cold hearth, swept.
	for i in 9:
		var a := TAU * i / 9.0
		f.box("paint", Vector3(x + 2.3 + cos(a) * .52, .1, -1.0 + sin(a) * .52), Vector3(.28, .2, .2), Basis(Vector3.UP, -a + .2), Color("5a5650").lightened(.05 * (i % 3)))
	f.rod("paint", Vector3(x + 2.3, .0, -1.0), Vector3(x + 2.3, .03, -1.0), .42, 12, Color("3a3734"))
	f.build(place, mats, "watch_room", true, 50.0)
	game._light(Vector3(x + 1.4, 2.0, -1.0), Color("ffc58a"), 1.2, 5.0)
	game._pickup(Vector3(x + .5, .6, 2.3), "green", "keep_watch_green")


static func _holder(root: Node3D, title: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = title
	root.add_child(holder)
	return holder


static func _cord() -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = Color("6c6e70")
	out.roughness = .95
	return out
