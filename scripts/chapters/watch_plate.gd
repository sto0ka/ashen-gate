extends RefCounted

## The photograph from the Post Walk in IX, on the Watch House wall. Whoever let
## the King turn that bolt finds what it bought. A paper likeness works on Blind
## and on Key alike. Nothing here is saved: the plate is read from IX.
const L = preload("res://scripts/level_builder.gd")
const Memory = preload("res://scripts/depth/remembrance.gd")
const PLATE = preload("res://art/watch_plate.res")
const META := &"watch_plate"
## Beside the WANTED sheet, on the inner face of the south wall.
const SPOT := Vector3(-13.45, 2.25, -16.44)


static func build(game, root: Node3D, _st: Dictionary) -> void:
	if Memory.fact(game, "plate") != "posted":
		return
	var m: Dictionary = game.mats
	var board := L.box(root, "watch_plate", SPOT, Vector3(1.86, 1.68, .05), m.timber, false)
	board.rotation.y = PI
	root.set_meta(META, board)
	L.box(board, "mount", Vector3(0, .02, .03), Vector3(1.72, 1.54, .02), game._material(Color("b9a888")), false)
	var photo := Sprite3D.new()
	photo.name = "photograph"
	photo.texture = PLATE
	photo.pixel_size = 1.58 / PLATE.get_width()
	photo.position = Vector3(0, .17, .05)
	photo.double_sided = false
	photo.shaded = true
	board.add_child(photo)
	for x: float in [-.8, .8]:
		L.cylinder(board, "tack", Vector3(x, .73, .05), .03, .03, m.brass).rotation.x = PI / 2
	var stamp := Label3D.new()
	stamp.text = "POST WALK   •   NORTH GATE\nPAID BY THE PALACE"
	stamp.font_size = 40
	stamp.pixel_size = .0024
	stamp.outline_size = 0
	stamp.modulate = Color("5c1b16")
	stamp.position = Vector3(0, -.57, .055)
	stamp.double_sided = false
	board.add_child(stamp)
	game._light(SPOT + Vector3(0, .9, -1.5), Color("ffc88c"), 1.1, 3.2)


static func interact(_game, _use := false) -> String:
	return ""


static func step(_game, _st: Dictionary, _delta: float) -> void:
	pass
