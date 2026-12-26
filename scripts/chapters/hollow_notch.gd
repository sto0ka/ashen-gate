extends RefCounted

## Optional evidence in Caelen's old workshop: a trial lock, sent back with no fault
## found. Turn its wheel and feel each tooth. The chipped tooth looks guilty and holds.
## A sound one lets the pawl go, and the cut in it fits his own thumb. The bench
## explains why he made it, so the lock never does. Nothing here gates the Lockyard.
##
## A player who carries the Kiln's foil can press the cut beside the two thumbs. That
## names nobody on the plates: the choice belongs to the vigil (hesk_vigil.gd).
const L = preload("res://scripts/level_builder.gd")
const Impressions = preload("res://scripts/chapters/kiln_impressions.gd")

const FIRST := "lockyard_notch_first"
const LATE := "lockyard_notch_late"
const PRINTED := "lockyard_notch_printed"
const META := "hollow_notch"
const KEY := "lk_notch_tooth"

## On the west wall, in line with the workshop door and midway between bench and drum.
const POS := Vector3(-15.05, 0, -29)
const EYE := 1.3 # Below eye level, so HUD messages never cover the top tooth.
const TEETH := 8
const CHIPPED := 2
const NOTCHED := 5
const NUMERALS := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
const RIM := .36
const PAWL := Vector3(-.15, EYE + .56, .02)
const WEIGHT_Y := 1.25
const PULLEY_Y := 1.8
const PALE := Color("ffe2a4")


static func build(game, root: Node3D, st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var stand := Node3D.new()
	stand.name = META
	stand.position = POS
	stand.rotation.y = PI * .5 # Local +Z faces the room; local +X is the viewer's right.
	root.add_child(stand)
	L.box(stand, "trial_plinth", Vector3(0, .29, 0), Vector3(1.9, .58, .6), m.basalt)
	L.box(stand, "trial_board", Vector3(0, EYE + .03, -.22), Vector3(1.9, 1.5, .1), m.dark, false)
	var wheel := Node3D.new()
	wheel.name = "trial_wheel"
	wheel.position = Vector3(-.15, EYE, 0)
	stand.add_child(wheel)
	L.cylinder(wheel, "wheel_face", Vector3.ZERO, RIM, .1, m.iron, false, 24).rotation.x = PI * .5
	L.cylinder(wheel, "wheel_hub", Vector3(0, 0, .06), .07, .08, m.brass, false, 12).rotation.x = PI * .5
	for i in TEETH:
		var arm := Node3D.new()
		arm.name = "tooth_%d" % i
		arm.rotation.z = -TAU * i / TEETH # Clockwise, so tooth i stands upright at _angle(i).
		wheel.add_child(arm)
		var height := .08 if i == CHIPPED else .13
		L.box(arm, "tooth", Vector3(0, RIM + height * .5 - .01, 0), Vector3(.12, height, .1), m.brass, false)
		_label(arm, Vector3(0, RIM - .09, .056), NUMERALS[i], PALE, .0024)
	var scar := L.box(wheel.get_node("tooth_%d" % NOTCHED), "cut", Vector3(.02, RIM + .075, .052), Vector3(.008, .1, .004), m.dark, false)
	scar.rotation.z = -.3
	var foil := L.box(scar.get_parent(), "foil_scrap", Vector3(-.02, RIM + .1, .055), Vector3(.05, .04, .004), game._material(PALE), false)
	var pawl := L.box(stand, "trial_pawl", PAWL, Vector3(.07, .16, .09), m.copper, false)
	var weight := L.cylinder(stand, "trial_weight", Vector3(.62, WEIGHT_Y, .02), .1, .24, m.iron, false, 12)
	L.cylinder(stand, "pulley", Vector3(.62, PULLEY_Y, .02), .05, .08, m.brass, false, 10).rotation.x = PI * .5
	var line := L.cylinder(stand, "weight_line", Vector3(.62, PULLEY_Y, .02), .012, 1.0, m.brass, false, 6)
	_label(stand, Vector3(0, EYE + .7, -.16), "TRIAL PIECE   ·   RETURNED TO BENCH", PALE, .0024)
	_label(stand, Vector3(0, .4, .31), "RUNS SHORT.  NO FAULT FOUND.", PALE, .0028)
	L.focus_light(stand, Vector3(0, EYE + 1.1, 1.5), Vector3(0, EYE, 0), PALE, 2.6, 34.0, .1)
	var rig := {"stand": stand, "wheel": wheel, "pawl": pawl, "weight": weight, "line": line, "cut": scar, "foil": foil}
	root.set_meta(META, rig)
	var at := _tooth(game, st)
	wheel.rotation.z = _angle(at)
	pawl.position = _pawl(at)
	_hang(rig, _weight_y(at))
	_mark(game, rig)


static func _label(parent: Node3D, pos: Vector3, text: String, tint: Color, pixel: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.modulate = tint
	label.pixel_size = pixel
	label.font_size = 40
	label.outline_size = 6
	parent.add_child(label)


static func _mark(game, rig: Dictionary) -> void:
	if found(game):
		(rig.cut.get_child(0) as MeshInstance3D).material_override = game.mats.mana
	rig.foil.visible = game.story_flags.has(PRINTED)


static func found(game) -> bool:
	return game.story_flags.has(FIRST) or game.story_flags.has(LATE)


static func found_first(game) -> bool:
	return game.story_flags.has(FIRST)


## JSON restores numbers as floats, and older saves have no tooth at all.
static func _tooth(game, st: Dictionary) -> int:
	if found(game):
		return NOTCHED
	var saved: Variant = st.get(KEY, 0)
	return posmod(int(saved), TEETH) if saved is float or saved is int else 0


static func _angle(tooth: int) -> float:
	return TAU * tooth / TEETH


## On the cut tooth the pawl slides off sideways and hangs beside it.
static func _pawl(tooth: int) -> Vector3:
	if tooth == NOTCHED:
		return PAWL + Vector3(.105, -.1, 0)
	return PAWL + Vector3.DOWN * (.05 if tooth == CHIPPED else 0.0)


static func _weight_y(tooth: int) -> float:
	return WEIGHT_Y - (.45 if tooth == NOTCHED else 0.0)


static func _hang(rig: Dictionary, y: float) -> void:
	rig.weight.position.y = y
	rig.line.position.y = (PULLEY_Y + y) * .5
	rig.line.scale.y = PULLEY_Y - y


static func step(game, st: Dictionary, delta: float) -> void:
	if not game.level_root.has_meta(META):
		return
	var rig: Dictionary = game.level_root.get_meta(META)
	var at := _tooth(game, st)
	rig.wheel.rotation.z = rotate_toward(rig.wheel.rotation.z, _angle(at), delta * 3.0)
	# The pawl and weight only answer once the tooth is under them.
	var seated := absf(angle_difference(rig.wheel.rotation.z, _angle(at))) < .02
	rig.pawl.position = rig.pawl.position.move_toward(_pawl(at) if seated else PAWL + Vector3.UP * .04, delta)
	_hang(rig, move_toward(rig.weight.position.y, _weight_y(at) if seated else WEIGHT_Y, delta * 2.5))


## One entry point for the prompt and the action.
static func interact(game, st: Dictionary, use := false) -> String:
	if not game.level_root.has_meta(META):
		return ""
	var rig: Dictionary = game.level_root.get_meta(META)
	var local: Vector3 = (rig.stand as Node3D).to_local(game.player.global_position)
	if local.z < .3 or local.z > 2.3 or absf(local.x) > 1.3 or absf(local.y) > 1.2:
		return ""
	if found(game):
		if not Impressions.found(game) or game.story_flags.has(PRINTED):
			return ""
		if use:
			_print(game, rig)
		return "[ E ] PRESS THE FOIL OVER THE CUT"
	if absf(local.x) >= .5:
		var side := 1 if local.x > 0.0 else -1
		if use:
			_turn(game, st, side)
		return "[ E ] TURN THE WHEEL %s" % ("RIGHT" if side > 0 else "LEFT")
	if use:
		_feel(game, st, rig)
	return "[ E ] FEEL THE TOP TOOTH  •  STEP ASIDE TO TURN"


## Right turns the wheel clockwise, which brings the lower numeral up.
static func _turn(game, st: Dictionary, side: int) -> void:
	var at := posmod(_tooth(game, st) - side, TEETH)
	st[KEY] = at
	game._sound_at("iron_release" if at == NOTCHED else "lever", POS + Vector3.UP * EYE, 1.5)
	game._message("TOOTH %s   •   %s" % [NUMERALS[at],
		"THE PAWL SLIPS. THE WEIGHT DROPS." if at == NOTCHED else "THE PAWL HOLDS"], 2.4)


static func _feel(game, st: Dictionary, rig: Dictionary) -> void:
	var at := _tooth(game, st)
	if at != NOTCHED:
		game._message("Chipped. Somebody dropped it. It still holds." if at == CHIPPED else "Square and clean. It holds.", 3.0)
		return
	game._sound_at("key_turn", POS + Vector3.UP * EYE, .8)
	var felt := "Not wear. A file. My thumb fits where the other thumb was."
	if st.get("lk_bench", false):
		game._story_event(LATE, "TOOTH SIX, AGAIN",
			"I had the file in my belt when I found the trial piece. Same cut, same lean. I had practised. They sent it back marked no fault found, and I left it on the wall where anyone could have turned it.", felt)
	else:
		game._story_event(FIRST, "TOOTH SIX",
			"Runs short, the ticket says. No fault found. The chipped tooth holds. The sixth looks perfect and lets go. There is a cut in it finer than a hair, leaning the way my wrist leans. I knew it before I could see it.", felt)
	_mark(game, rig)


static func _print(game, rig: Dictionary) -> void:
	var last := "Seraphina has looked at hers. Sooner or later she will have to look at mine." if game.story_flags.has(Impressions.SHOWN) \
		else "Sooner or later somebody will ask whose this one is."
	game._story_event(PRINTED, "THE SAME SHEET",
		"I pressed a clean corner of the foil over the tooth. Now it carries two small thumbs and one thin line. Keep flat, Ware wrote on the strap. Whoever struck those plates left the truth where a clerk would call it a mistake. So did I. " + last,
		"Two thumbs. One cut. The same sheet.")
	game._sound_at("pickup", POS + Vector3.UP * EYE, .8)
	_mark(game, rig)
