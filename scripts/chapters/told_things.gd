extends RefCounted

## Small things the pages speak of, put where the pages say they are. They are all
## for looking at: nothing here can be used, walked into or saved.
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const Signs = preload("res://scripts/signs.gd")
const PLATE = preload("res://art/watch_plate.res")
const LODGERS := ["neighbour_b", "courier", "court_clerk", "crewe", "eye_seller"]


static func _mat(colour: Color, rough := .9) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = rough
	return mat


static func _flat(parent: Node3D, name: String, at: Vector3, radius: float, mat: Material, squash := 1.0, sides := 12) -> Node3D:
	var spot := L.cylinder(parent, name, at, radius, .012, mat, false, sides)
	spot.scale.z = squash
	return spot


## A line drawn from one point to another in the plane of a parent's face.
static func _stroke(parent: Node3D, name: String, a: Vector2, b: Vector2, z: float, wide: float, mat: Material) -> void:
	var line := L.box(parent, name, Vector3((a.x + b.x) * .5, (a.y + b.y) * .5, z), Vector3(a.distance_to(b), wide, .006), mat, false)
	line.rotation.z = (b - a).angle()


## II: the hollow Malcor wore beside the fourth candle.
static func vigil(altar: Node3D) -> void:
	_flat(altar, "worn_hollow", Vector3(.71, .574, .2), .1, _mat(Color("a8814f"), .35), .8)
	_flat(altar, "worn_hollow_deep", Vector3(.712, .577, .205), .068, _mat(Color("2b2018")), .8)


## IV: a child's few lines, scratched in the tray of the last watch.
static func watch_tray(root: Node3D, tray: Vector3) -> void:
	var bright := _mat(Color("f0cd92"), .4)
	var note := Node3D.new()
	note.name = "tray_scratches"
	root.add_child(note)
	note.position = tray + Vector3(0, .068, -.27)
	note.rotation = Vector3(-PI * .5, PI, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	for row in 3:
		var x := -.19 + row * .03
		while x < .17 - row * .03:
			var step := rng.randf_range(.018, .034)
			_stroke(note, "scratch", Vector2(x, .055 - row * .055 + rng.randf_range(-.012, .012)),
				Vector2(x + step, .055 - row * .055 + rng.randf_range(-.014, .014)), 0.0, .007, bright)
			x += step + rng.randf_range(.004, .014)


## VII: the brass plan of the line, and the word somebody added where it ends.
static func line_plan(root: Node3D, at: Vector3, m: Dictionary) -> void:
	var plan := Node3D.new()
	plan.name = "line_plan"
	root.add_child(plan)
	plan.position = at
	plan.rotation.y = 1.0
	L.box(plan, "back", Vector3.ZERO, Vector3(1.5, .8, .05), m.iron, false)
	L.box(plan, "face", Vector3(0, 0, .03), Vector3(1.4, .7, .02), m.brass, false)
	var ink := _mat(Color("1d1712"))
	_stroke(plan, "line", Vector2(-.52, .12), Vector2(.3, .12), .045, .026, ink)
	for x: float in [-.52, -.11, .3]:
		var stop := L.cylinder(plan, "station", Vector3(x, .12, .045), .058, .02, ink, false, 16)
		stop.rotation.x = PI * .5
		var heart := L.cylinder(plan, "station_heart", Vector3(x, .12, .056), .03, .01, m.brass, false, 12)
		heart.rotation.x = PI * .5
	var word := Label3D.new()
	word.name = "scratched_word"
	word.text = "BELOW"
	word.font_size = 64
	word.pixel_size = .0026
	word.outline_size = 0
	word.modulate = Color("fff0c9")
	word.position = Vector3(.47, -.16, .046)
	word.rotation.z = -.16
	word.double_sided = false
	plan.add_child(word)
	Signs.letter(word, "hand")
	_stroke(plan, "scratch", Vector2(.35, .08), Vector2(.47, -.06), .046, .008, _mat(Color("fff0c9"), .4))


## IX: faces the House lets by the week, each on its glass plate. One is his.
static func faces(root: Node3D, at: Vector3, m: Dictionary) -> void:
	var board := L.box(root, "faces_to_let", at, Vector3(2.5, 2.1, .06), m.wet, false)
	board.rotation.y = PI * .5
	for side: float in [-1.0, 1.0]:
		L.box(board, "bracket", Vector3(side * .95, .3, -.4), Vector3(.08, .08, .8), m.iron, false)
	var paper := _mat(Color("24303c"), .3)
	for i in 6:
		var spot := Vector3((i % 3 - 1) * .78, .5 - (i / 3) * 1.0, .04)
		var his := i == 4
		L.box(board, "plate_rim", spot, Vector3(.66, .88, .02), m.pink if his else m.brass, false)
		L.box(board, "plate_glass", spot + Vector3.BACK * .012, Vector3(.62, .84, .02), paper, false)
		var photo := Sprite3D.new()
		photo.region_enabled = true
		if his:
			photo.name = "his_face"
			photo.texture = PLATE
			photo.region_rect = Rect2(182, 4, 118, 160)
			photo.modulate = Color(1.25, 1.2, 1.2)
		else:
			var baked: Resource = load("res://art/cast/%s.res" % LODGERS[i if i < 4 else 4])
			photo.name = "a_face"
			photo.texture = baked.get_meta("albedo")
			photo.region_rect = _head(photo.texture.get_image())
			photo.modulate = Color("a9c4d8")
		photo.pixel_size = .8 / photo.region_rect.size.y
		photo.shaded = false
		photo.modulate *= Color(1.35, 1.35, 1.35)
		photo.double_sided = false
		photo.position = spot + Vector3.BACK * .03
		board.add_child(photo)


## The part of a standing figure a clerk would photograph.
static func _head(image: Image) -> Rect2:
	if image.is_compressed():
		image.decompress()
	var body := image.get_used_rect()
	var tall := body.size.y * .2
	var left := image.get_width()
	var right := 0
	for y in range(body.position.y, body.position.y + int(tall * .6), 3):
		for x in range(body.position.x, body.end.x):
			if image.get_pixel(x, y).a > .5:
				left = mini(left, x)
				right = maxi(right, x)
	var wide := tall * .74
	return Rect2((left + right) * .5 - wide * .5, body.position.y - 2, wide, tall)


## XI: tide gauges in the crypt, seen between the bars of the grate.
static func tide_gauges(grate: Node3D, m: Dictionary) -> void:
	var face := _mat(Color("8f9a86"))
	var hand := _mat(Color("14181c"))
	var n := 0
	for x: float in [-.6, -.2, .2, .6]:
		for z: float in [-.68, .0, .68]:
			if absf(x) < .3 and z == 0.0:
				continue
			var gauge := L.cylinder(grate, "tide_gauge", Vector3(x, .034, z), .15, .008, m.brass, false, 18)
			L.cylinder(gauge, "gauge_face", Vector3(0, .005, 0), .125, .004, face, false, 18)
			var needle := L.box(gauge, "gauge_needle", Vector3(0, .009, 0), Vector3(.016, .004, .2), hand, false)
			needle.rotation.y = -1.1 + n * .37
			n += 1


## XVI: a fire long out, the dial he watched, and the skies he carved.
static func last_camp(root: Node3D, camp: Vector3, m: Dictionary) -> void:
	var fire := Node3D.new()
	fire.name = "cold_fire"
	root.add_child(fire)
	fire.position = camp + Vector3(0, 0, 1)
	var ash := _mat(Color("8d8a88"))
	var char_wood := _mat(Color("15110f"))
	_flat(fire, "ash_bed", Vector3(0, .03, 0), .36, ash, 1.0, 11)
	for i in 5:
		var stick := L.cylinder(fire, "charred_stick", Vector3(.1 * cos(i * 1.3), .09, .1 * sin(i * 1.3)), .028, .46, char_wood, false, 6)
		stick.rotation = Vector3(PI * .44, i * 1.27, 0)
	for i in 9:
		var a := TAU * i / 9
		L.cylinder(fire, "hearth_stone", Vector3(cos(a) * .44, .07, sin(a) * .44), .1 + .02 * (i % 3), .14, m.stone, false, 6).rotation.y = i
	# The dial stands on the ground, tipped up to whoever sat here.
	var dial := Node3D.new()
	dial.name = "camp_dial"
	root.add_child(dial)
	dial.position = camp + Vector3(-.75, .16, .55)
	dial.rotation = Vector3(-.75, -.1, 0)
	L.cylinder(dial, "case", Vector3.ZERO, .17, .08, m.brass, false, 20).rotation.x = PI * .5
	L.cylinder(dial, "face", Vector3(0, 0, .042), .145, .008, _mat(Color("d9cfae")), false, 20).rotation.x = PI * .5
	for i in 11:
		var a := TAU * i / 11
		L.box(dial, "minute", Vector3(sin(a) * .118, cos(a) * .118, .05), Vector3(.01, .034, .004), char_wood, false).rotation.z = -a
	_stroke(dial, "hand", Vector2.ZERO, Vector2(0, .1), .054, .015, char_wood)
	# Four boards. No two skies are alike.
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	var star := _mat(Color("e9dcc0"))
	for i in 4:
		var sky := L.box(root, "carved_sky", camp + Vector3(.62 + .4 * (i % 2), .05 + .035 * (i / 2), .62 + .5 * (i / 2)), Vector3(.36, .03, .44), m.timber, false)
		sky.rotation.y = rng.randf_range(-.3, .3)
		for j in 9 + i:
			_flat(sky, "carved_star", Vector3(rng.randf_range(-.15, .15), .016, rng.randf_range(-.19, .19)), rng.randf_range(.007, .016), star, 1.0, 6)


## XVII: cut into the paving, and the wall that people believed it about.
static func helpful_stranger(root: Node3D, at: Vector3, wall: Vector3) -> void:
	var words := Label3D.new()
	words.name = "ember_script"
	words.text = "A door,\nif struck"
	words.font_size = 96
	words.pixel_size = .0044
	words.line_spacing = -18
	words.outline_size = 0
	words.modulate = Color("ff983e")
	words.shaded = false
	root.add_child(words)
	words.position = at + Vector3(0, .022, 0)
	words.rotation = Vector3(-PI * .5, 0, 0)
	Signs.letter(words, "hand")
	var bruise := _mat(Color("3b3636"))
	var chipped := _mat(Color("7d756f"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for i in 9:
		var dent := Node3D.new()
		dent.name = "dent"
		root.add_child(dent)
		dent.position = wall + Vector3(rng.randf_range(-.85, .85), rng.randf_range(-.4, .5), 0)
		dent.rotation = Vector3(PI * .5, 0, rng.randf_range(0, .3))
		var r := rng.randf_range(.08, .19)
		_flat(dent, "chipped_edge", Vector3.ZERO, r, chipped, rng.randf_range(.5, .8), 9)
		_flat(dent, "struck_stone", Vector3(.01, .004, 0), r * .8, bruise, .62, 9)
	for i in 14:
		var crumb := L.box(root, "chip", Vector3(wall.x + rng.randf_range(-.9, .9), .025, wall.z + rng.randf_range(.08, .5)), Vector3.ONE * rng.randf_range(.03, .075), chipped, false)
		crumb.rotation = Vector3(rng.randf(), rng.randf() * 3, rng.randf())


## XVII: the stone somebody sat on long enough to wear.
static func ember_seat(root: Node3D, at: Vector3, m: Dictionary) -> void:
	var seat := L.box(root, "ember_seat", at + Vector3.UP * .11, Vector3(1.05, .22, .6), m.stone, false)
	for side: float in [-.21, .21]:
		_flat(seat, "worn_hollow", Vector3(side, .112, .02), .17, _mat(Color("5b534d")), 1.25, 18)
		_flat(seat, "worn_hollow_deep", Vector3(side, .115, .03), .12, _mat(Color("3a3431")), 1.25, 18)


## XVIII: what was on the shrine when he turned back.
static func fox_gift(root: Node3D, stone: Vector3, m: Dictionary, given: bool) -> Node3D:
	var gift := Node3D.new()
	gift.name = "fox_gift"
	gift.visible = given
	root.add_child(gift)
	gift.position = stone
	L.cylinder(gift, "copper", Vector3(-.58, .012, .22), .07, .02, m.copper, false, 14)
	var mud := _mat(Color("3a2a1e"))
	for i in 4:
		var foot := Vector3(-.3 + .19 * i, .004, .24 + (.09 if i % 2 else 0.0))
		_flat(gift, "muddy_print", foot, .04, mud, 1.1, 9)
		for toe: float in [-.034, 0.0, .034]:
			_flat(gift, "muddy_toe", foot + Vector3(toe, 0, -.055 + absf(toe) * .4), .014, mud, 1.2, 7)
	var silver := _mat(Color("c9d6dc"), .25)
	silver.metallic = .5
	var fish := Node3D.new()
	fish.name = "clean_fish"
	fish.position = Vector3(.58, .03, .2)
	fish.rotation.y = .5
	gift.add_child(fish)
	var body := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = .06
	shape.height = .12
	body.mesh = shape
	body.scale = Vector3(2.5, .45, .85)
	body.material_override = silver
	fish.add_child(body)
	var tail := L.cone(fish, "tail", Vector3(.19, 0, 0), .06, .005, .1, silver, 4)
	tail.rotation.z = PI * .5
	tail.scale.z = .35
	_flat(fish, "eye", Vector3(-.105, .02, .01), .009, mud)
	return gift


## XVIII: the mountain she scratched into the skin of her lute.
static func lute_mountain(lute: Node3D) -> void:
	var line := _mat(Color("3a2415"))
	var ridge := [Vector2(-.29, .22), Vector2(-.16, .4), Vector2(-.1, .34), Vector2(.03, .6), Vector2(.12, .43), Vector2(.17, .48), Vector2(.29, .23)]
	for i in ridge.size() - 1:
		_stroke(lute, "scratched_mountain", ridge[i], ridge[i + 1], .138, .012, line)
	for edge: Array in [[Vector2(-.035, .48), Vector2(.0, .45)], [Vector2(.0, .45), Vector2(.03, .49)], [Vector2(.03, .49), Vector2(.075, .46)]]:
		_stroke(lute, "scratched_snow", edge[0], edge[1], .138, .008, line)
