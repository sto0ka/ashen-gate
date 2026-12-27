extends RefCounted

## Chapter XVI echo: the Relay crews' muster on the west edge of the black
## camp. A tally board and the tools of the crews that came up. Whoever got
## out has chalked one true thing about the basin onto the ground ahead.
## Runners who left with the City post in VII are not here. They sent a letter.

const L = preload("res://scripts/level_builder.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")

const META_KEY := "relay_muster"
const MUSTER := Vector3(-3.6, 0.0, 31.0)
const REACH := 2.2
const CLAIM_ID := "relay_muster"

const GROUPS := ["sorters", "runners", "clerks"]
const NAMES := {"sorters": "SORTERS", "runners": "RUNNERS", "clerks": "CLERKS"}
## In front of the board, clear of the tent wall at x -5.
const TOOL_X := {"sorters": -1.1, "runners": 1.1, "clerks": 0.0}

const CHALK := Color("e8e2d2")
const TICK := Color("ffd27a")
const CROSS := Color("c23a30")
const ASH := Color("7a2a22")


static func build(game, root: Node3D, st: Dictionary) -> void:
	var line := Remembrance.fact(game, "line")
	var left := Remembrance.left_below(game)
	var m: Dictionary = game.mats
	var came_up: Array = []
	if line != "":
		for g: String in GROUPS:
			if left != g:
				came_up.append(g)
	var rt := {"hint": null, "came_up": came_up, "burned": line == "all_archive"}
	root.set_meta(META_KEY, rt)
	var board_mat: Material = m.timber if line != "all_archive" else game._material(ASH)
	L.box(root, "muster_board", MUSTER + Vector3(0, 1.15, 0), Vector3(1.9, 1.7, 0.1), board_mat, false)
	L.box(root, "muster_post", MUSTER + Vector3(-0.95, 0.55, 0), Vector3(0.12, 1.1, 0.12), m.iron, false)
	L.box(root, "muster_post", MUSTER + Vector3(0.95, 0.55, 0), Vector3(0.12, 1.1, 0.12), m.iron, false)
	for i in 3:
		var g: String = GROUPS[i]
		_build_row(root, m, g, i, line, left)
		if g == "runners" and line != "" and left != g and _posted(game):
			_build_letter(root)
		else:
			_build_tool(root, m, g, line, left)
	rt.hint = _hint_label(root, MUSTER + Vector3(0, 0.06, 0.8), line)
	rt.hint.visible = Remembrance.claimed(game, CLAIM_ID)


static func _build_row(root: Node3D, m: Dictionary, g: String, i: int, line: String, left: String) -> void:
	var y := 1.62 - i * 0.55
	var at := MUSTER + Vector3(0, y, 0.06)
	_label(root, at + Vector3(-0.42, 0, 0.01), NAMES[g], Color("c9b58a"), 30)
	if line == "":
		return
	if left == g:
		L.box(root, "muster_cross_" + g, at + Vector3(0.42, 0, 0), Vector3(0.3, 0.05, 0.02), _solid(CROSS), false)
		L.box(root, "muster_cross_" + g, at + Vector3(0.42, 0, 0), Vector3(0.05, 0.3, 0.02), _solid(CROSS), false)
	else:
		L.box(root, "muster_tick_" + g, at + Vector3(0.44, -0.04, 0), Vector3(0.05, 0.24, 0.02), _glow(TICK), false).rotation.z = -0.6
		L.box(root, "muster_tick_" + g, at + Vector3(0.36, 0.04, 0), Vector3(0.05, 0.34, 0.02), _glow(TICK), false).rotation.z = 0.6


static func _build_tool(root: Node3D, m: Dictionary, g: String, line: String, left: String) -> void:
	if line == "" or left == g:
		return
	var at: Vector3 = MUSTER + Vector3(TOOL_X[g], 0.0, 0.4)
	match g:
		"sorters":
			L.cylinder(root, "muster_pole", at + Vector3(0, 1.1, 0), 0.04, 2.2, m.iron, false, 8)
			L.box(root, "muster_pole_hook", at + Vector3(0.08, 2.15, 0), Vector3(0.22, 0.06, 0.06), m.brass, false)
		"runners":
			L.cylinder(root, "muster_staff", at + Vector3(0, 0.9, 0), 0.04, 1.8, m.dark, false, 8)
			L.box(root, "muster_shoe", at + Vector3(0, 1.78, 0), Vector3(0.2, 0.1, 0.3), _solid(Color("3a2a24")), false)
		"clerks":
			L.cylinder(root, "muster_stamp_base", at + Vector3(0, 0.08, 0), 0.16, 0.16, m.dark, false, 10)
			L.cylinder(root, "muster_stamp", at + Vector3(0, 0.4, 0), 0.08, 0.5, m.brass, false, 10)


## The children played in VII and went to the City with the lamplighter.
static func _posted(game) -> bool:
	return Remembrance.fact(game, "relay_game") == "played"


## Pinned under the tally: one sheet, one word.
static func _build_letter(root: Node3D) -> void:
	var at := MUSTER + Vector3(0.62, 0.72, 0.07)
	var sheet: Node3D = L.box(root, "muster_letter", at, Vector3(0.52, 0.4, 0.015), _solid(CHALK), false)
	sheet.rotation.z = 0.07
	var word := _label(sheet, Vector3(0, 0, 0.012), "STATUE", Color("5a2a22"), 24)
	word.outline_size = 0
	word.pixel_size = 0.0042


static func _hint_label(root: Node3D, pos: Vector3, line: String) -> Label3D:
	var text := _hint_text(line)
	var l := Label3D.new()
	l.text = text
	l.position = pos
	# Chalked flat on the marl, read by someone facing the board.
	l.rotation.x = -PI * 0.5
	l.font_size = 46
	l.pixel_size = 0.004
	l.modulate = CHALK
	l.outline_size = 6
	root.add_child(l)
	return l


static func _hint_text(line: String) -> String:
	match line:
		"left_sorters":
			return "RAIN, THEN ROOT, THEN SUN"
		"left_runners":
			return "RAIN FEEDS THE ROOT BEFORE SUNRISE"
		"left_clerks":
			return "STAND STILL WHEN THE RING REACHES YOU"
		"all_nell":
			return "RAIN, ROOT, SUN  •  STAND STILL IN THE RING"
		"all_archive":
			return "RAIN, THEN ROOT, THEN SUN  •  THE NOTES BURNED"
	return ""


static func _label(root: Node3D, pos: Vector3, text: String, color: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = color
	l.outline_size = 6
	root.add_child(l)
	return l


static func _glow(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 1.8
	return m


static func _solid(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.86
	return m


static func step(_game, _st: Dictionary, _delta: float) -> void:
	pass


static func interact(game, use: bool) -> String:
	var p: Vector3 = game.player.global_position
	if Vector2(p.x - MUSTER.x, p.z - MUSTER.z).length() > REACH or absf(p.y - MUSTER.y) > 2.6:
		return ""
	var line := Remembrance.fact(game, "line")
	if line == "":
		return "A BARE TALLY BOARD  •  NOBODY CHALKED THE GROUND"
	if Remembrance.claimed(game, CLAIM_ID):
		return "THE MUSTER  •  READ"
	if use:
		_read(game, line)
	return "[ E ] READ THE MUSTER TALLY"


static func _read(game, line: String) -> void:
	if not Remembrance.claim(game, CLAIM_ID):
		return
	var hint := _hint_text(line)
	game._sound("page", 1.0, -17.0)
	game._message(hint, 4.0)
	game._story_event("echo_muster_" + line.trim_prefix("left_"), "THE RELAY MUSTER", _journal(line, _posted(game)), hint)
	var rt := _rt(game)
	if not rt.is_empty() and is_instance_valid(rt.hint):
		rt.hint.visible = true


static func _journal(line: String, posted := false) -> String:
	match line:
		"left_sorters":
			return "The relay crews came up and chalked the way ahead. The clerks wrote the queue, the way they always wrote it. The horns answer in this order: rain, then root, then sun."
		"left_runners":
			return "The crews chalked the basin for whoever came after. The sorters set the note in order. What falls from the sky feeds what sleeps underfoot. Rain feeds the root before sunrise."
		"left_clerks":
			if posted:
				return "The sorters chalked the way ahead. The runners sent theirs up with the City post, one word in three hands: Statue. When the ring of glass reaches you, stand still. The basin repeats your footsteps."
			return "The crews chalked the way ahead. The runners learned it the hard way. When the ring of glass reaches you, stand still. The basin repeats your footsteps."
		"all_nell":
			if posted:
				return "All twelve came up. The ones who came this far chalked the ground ahead. The horns answer rain, then root, then sun. The runners sent theirs with the City post, one word in three hands: Statue. When the ring of glass reaches you, stand still."
			return "All twelve came up and chalked the ground ahead. The horns answer rain, then root, then sun. And when the ring of glass reaches you, stand still."
		"all_archive":
			return "Everyone came up, but the archive is ash. What they chalked is what they still remember: the horns answer rain, then root, then sun. The rest they lost with the paper."
	return ""


static func _rt(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root) or not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)
