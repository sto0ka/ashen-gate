extends RefCounted
## A box named after a piece of furniture is built like one: battens on a crate,
## a top and panels on a desk, legs under a bench, posts and a cornice on a
## cabinet. Everything stays inside the box it replaces, and nothing solid moves.

const Budget = preload("res://scripts/render_budget.gd")
const CRATES := ["crate", "chest_body", "chest_base"]
const DESKS := ["desk", "counter", "workbench", "bench", "table", "desk_base"]
const CASES := ["cabinet", "shelf", "locker"]
const NOT_WOOD := ["stone", "basalt", "floor"]
const LEAVE := ["marble", "reliquary", "plate_bench", "core_desk"]


static func dress(visual: MeshInstance3D, node_name: String, size: Vector3, mat: Material) -> void:
	var plain := mat as StandardMaterial3D
	if plain == null or plain.emission_enabled or plain.transparency or plain.get_meta(&"surface_kind", "") in NOT_WOOD:
		return
	for word: String in LEAVE:
		if word in node_name:
			return
	var noun := _noun(node_name)
	var wide := maxf(size.x, size.z)
	var deep := minf(size.x, size.z)
	if _ends(noun, CRATES) and size.y >= .4 and deep >= .4 and wide <= 2.0:
		_crate(visual, size, mat)
	elif _ends(noun, DESKS) and size.y >= .7 and size.y <= 1.3 and wide >= .7 and deep >= .4:
		_desk(visual, size, mat)
	elif _ends(noun, ["bench"]) and size.y >= .35 and size.y < .7 and wide >= 1.4:
		_bench(visual, size, mat)
	elif _ends(noun, CASES) and size.y >= 1.1 and wide >= .9 and deep >= .3:
		_case(visual, size, mat)


## "watch_crate_b" and "crate_0" are both a crate.
static func _noun(node_name: String) -> String:
	var parts := node_name.split("_")
	while parts.size() > 1 and (parts[-1].length() == 1 or parts[-1].is_valid_int() or parts[-1] in ["west", "east", "past", "today"]):
		parts.remove_at(parts.size() - 1)
	return "_".join(parts)


static func _ends(noun: String, words: Array) -> bool:
	return words.any(func(word: String) -> bool: return noun == word or noun.ends_with("_" + word))


static func _piece(parent: MeshInstance3D, at: Vector3, size: Vector3, mat: Material, tilt := 0.0, axis := Vector3.BACK) -> void:
	var piece := MeshInstance3D.new()
	piece.name = "joint"
	piece.mesh = Budget.box("joint", size)
	piece.material_override = mat
	piece.position = at
	# The body behind it already throws the shadow, and from across a hall
	# nobody sees a batten.
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.visibility_range_end = 26.0
	piece.visibility_range_end_margin = 4.0
	if tilt != 0.0:
		piece.basis = Basis(axis, tilt)
	parent.add_child(piece)


static func _corners(parent: MeshInstance3D, size: Vector3, post: float, high: float, up: float, mat: Material) -> void:
	for x: float in [-.5, .5]:
		for z: float in [-.5, .5]:
			_piece(parent, Vector3(x * (size.x - post), up, z * (size.z - post)), Vector3(post, high, post), mat)


static func _crate(visual: MeshInstance3D, size: Vector3, mat: Material) -> void:
	var post := clampf(minf(size.x, size.z) * .11, .05, .11)
	visual.mesh = Budget.box("crate", Vector3(size.x - .06, size.y, size.z - .06))
	_corners(visual, size, post, size.y - .012, 0.0, mat)
	for up: float in [-.5, .5]:
		var y := up * (size.y - post - .02)
		for side: float in [-.5, .5]:
			_piece(visual, Vector3(0, y, side * (size.z - .03)), Vector3(size.x - post * 2.0, post, .022), mat)
			_piece(visual, Vector3(side * (size.x - .03), y, 0), Vector3(.022, post, size.z - post * 2.0), mat)
	# One brace across each side.
	var high := size.y - post * 2.0 - .02
	for side: float in [-.5, .5]:
		var run := size.x - post * 2.0
		_piece(visual, Vector3(0, 0, side * (size.z - .036)), Vector3(Vector2(run, high).length() - post, post * .8, .016), mat, atan2(high, run) * signf(side))
		run = size.z - post * 2.0
		_piece(visual, Vector3(side * (size.x - .036), 0, 0), Vector3(.016, post * .8, Vector2(run, high).length() - post), mat, atan2(high, run) * signf(side), Vector3.RIGHT)


static func _desk(visual: MeshInstance3D, size: Vector3, mat: Material) -> void:
	var top := .07
	visual.mesh = Budget.box("desk", Vector3(size.x - .12, size.y - .01, size.z - .12))
	_piece(visual, Vector3(0, (size.y - top) * .5, 0), Vector3(size.x, top, size.z), mat)
	_piece(visual, Vector3(0, .06 - size.y * .5, 0), Vector3(size.x - .03, .12, size.z - .03), mat)
	var high := size.y - top - .12
	var up := (.12 - top) * .5
	for side: float in [-.5, .5]:
		var bays := maxi(1, roundi((size.x - .1) / .8))
		for i in bays + 1:
			_piece(visual, Vector3((float(i) / bays - .5) * (size.x - .14), up, side * (size.z - .09)), Vector3(.09, high, .05), mat)
		_piece(visual, Vector3(0, up + high * .5 - .045, side * (size.z - .1)), Vector3(size.x - .15, .09, .04), mat)
		bays = maxi(1, roundi((size.z - .1) / .8))
		for i in bays + 1:
			_piece(visual, Vector3(side * (size.x - .094), up, (float(i) / bays - .5) * (size.z - .144)), Vector3(.05, high, .086), mat)
		_piece(visual, Vector3(side * (size.x - .104), up + high * .5 - .045, 0), Vector3(.04, .086, size.z - .15), mat)


static func _bench(visual: MeshInstance3D, size: Vector3, mat: Material) -> void:
	var seat := .08
	visual.mesh = Budget.box("bench", Vector3(size.x, seat, size.z))
	visual.position.y += (size.y - seat) * .5
	var along := Vector3.RIGHT if size.x > size.z else Vector3.BACK
	var across := Vector3.BACK if size.x > size.z else Vector3.RIGHT
	var length := maxf(size.x, size.z)
	var deep := minf(size.x, size.z)
	var legs := maxi(2, roundi(length / 1.6) + 1)
	var high := size.y - seat
	for i in legs:
		var at := along * (float(i) / (legs - 1) - .5) * (length - .3)
		_piece(visual, at + Vector3.DOWN * (seat + high) * .5, along * .07 + Vector3.UP * high + across * (deep - .1), mat)
	_piece(visual, Vector3.DOWN * (seat * .5 + high * .55), along * (length - .3) + Vector3.UP * .08 + across * .04, mat)


static func _case(visual: MeshInstance3D, size: Vector3, mat: Material) -> void:
	visual.mesh = Budget.box("case", Vector3(size.x - .05, size.y - .012, size.z - .05))
	_corners(visual, size, .09, size.y - .2, .01, mat)
	_piece(visual, Vector3(0, size.y * .5 - .045, 0), Vector3(size.x, .09, size.z), mat)
	_piece(visual, Vector3(0, .06 - size.y * .5, 0), Vector3(size.x - .004, .12, size.z - .004), mat)
