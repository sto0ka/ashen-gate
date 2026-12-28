extends RefCounted

## Optional evidence in the undercroft. Two brass plates hang before a furnace mouth:
## the same small hand, struck twice. Slide the front plate until something meets.
## Thumb on thumb looks like a forgery. Finger on finger is one child who moved, and
## the engraver's split initials close. Nothing here gates the Kiln, and nothing here
## ever speaks the child's name: that choice belongs to the vigil (hesk_vigil.gd).
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Memory = preload("res://scripts/depth/remembrance.gd")
const LECTERN := Vector3(-26.6, 3.02, -11.6)

const FIRST := "kiln_thumb_first"
const LATE := "kiln_thumb_late"
const SHOWN := "kiln_thumb_shown"
const STRAPPED := "kiln_thumb_strapped"
const SEQ_CONFESSION := "ch3_kiln/key_tempering"
const SEQ_AFTERWORD := "ch3_kiln/edge_afterword"
const SEQ_SHOW_EARLY := "ch3_kiln/impressions_early"
const SEQ_SHOW_LATE := "ch3_kiln/impressions_late"
## Scenes in which Seraphina is already speaking or walking.
const BUSY: Array[String] = ["rim_meeting", "the_vessels", "rim_brief", "seraphina_descends",
	"key_tempering", "meltdown", "colossus_falls", "seraphina_to_gate", "gate_turn_crown",
	"great_gate_unseals", "edge_afterword"]

const POS := Vector3(4.5, 0, 26.0)
const EYE := 1.55
const NOTCH := .11
const LAST := 6
const THUMBS_MEET := 3
const HANDS_MEET := 4
const RACK_FRONT := Vector3(-7.3, 6, 21.5)

const AMBER := Color("ff6a1c")
const PALE := Color("ffe2a4")

const LINES := {
	"c3.ser.thumb_shown": ["seraphina", "You held it to the fire. So you know I let her keep moving.", 3.3],
	"c3.ser.thumb_seen": ["seraphina", "That foil in your hand. One child, two thumbs. Hesk. I drew her.", 3.3],
	"c3.ser.thumb_left": ["seraphina", "I could have struck a clean one. I didn't want to.", 3.2],
	"c3.ser.thumb_e1": ["seraphina", "Where did you... No. I know where.", 2.4],
	"c3.ser.thumb_e2": ["seraphina", "Any clerk would call that a spoiled plate.", 2.8],
	"c3.ser.thumb_e3": ["seraphina", "Let the iron pour first. Then ask me whose hand it is.", 3.8],
	"c3.ser.thumb_l1": ["seraphina", "You went back and looked.", 2.0],
	"c3.ser.thumb_l2": ["seraphina", "I laughed when she did it. With the King's list in my lap, I laughed.", 4.6],
	"c3.ser.thumb_l3": ["seraphina", "Keep it flat, Caelen.", 2.0],
	"c3.war.thumb": ["whisper", "—flat, Torin, I said flat—", 2.4],
	"c3.tor.thumb": ["whisper", "—can't. Look at her go—", 2.4],
}
const STRAP_TEXT := " The strap round the plates is Watch leather, in Torin’s stitching. Inside it: KEEP FLAT. THE SMALL ONE WRIGGLES. — W. WARE."


static func build(game, root: Node3D) -> void:
	var m: Dictionary = game.mats
	var stand := Node3D.new()
	stand.name = "kiln_impressions"
	stand.position = POS
	stand.rotation.y = PI # Local +Z faces the hall; local +X is the viewer's right.
	root.add_child(stand)
	L.box(stand, "furnace_glow", Vector3(0, EYE, -.36), Vector3(2.7, 1.5, .08), m.slag, false)
	for y: float in [EYE - .82, EYE + .82]:
		L.box(stand, "furnace_lintel", Vector3(0, y, -.22), Vector3(3.1, .2, .4), m.iron, false)
	for x: float in [-1.45, 1.45]:
		L.box(stand, "furnace_jamb", Vector3(x, EYE, -.22), Vector3(.2, 1.7, .4), m.iron, false)
	for x: float in [-1.1, -.85, .85, 1.1]:
		L.box(stand, "furnace_bar", Vector3(x, EYE, -.24), Vector3(.05, 1.5, .05), m.iron, false)
	L.box(stand, "plate_bench", Vector3(0, .36, .02), Vector3(3.1, .72, .72), m.basalt)
	for y: float in [EYE - .53, EYE + .57]:
		L.box(stand, "slide_rail", Vector3(0, y, .06), Vector3(2.5, .05, .07), m.brass, false)
	_label(stand, Vector3(0, EYE + .82, .0), "HESK — INFANT   ·   PLATES  I  &  II", PALE, .0032)
	var fixed := L.box(stand, "plate_one", Vector3(0, EYE, -.06), Vector3(1.0, 1.02, .03), m.dark, false)
	_hand(fixed, _glow(AMBER, .7), 0.0, .02)
	_label(fixed, Vector3(-.055, -.43, .035), "S.", AMBER, .0034)
	var front := L.box(stand, "plate_two", Vector3(0, EYE, .06), Vector3(1.0, 1.02, .012), _brass_sheet(), false)
	(front.get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hand(front, _glow(PALE, .35), (HANDS_MEET - THUMBS_MEET) * NOTCH, .012)
	_label(front, Vector3(.07, -.43, .025), "V.", PALE, .0034)
	var strap := L.box(stand, "watch_strap", Vector3(.95, .745, .16), Vector3(.62, .035, .09), m.timber, false)
	strap.rotation.y = .3
	L.box(strap, "buckle", Vector3(.27, .015, 0), Vector3(.08, .04, .12), m.brass, false)
	L.focus_light(stand, Vector3(0, EYE + .4, .2), Vector3(0, .3, 3.2), Color("ff7a38"), 3.6, 48.0, .4)
	root.set_meta("kiln_impressions", {"plate": _roll_plate(game, root), "stand": stand, "front": front, "strap": strap})
	front.position.x = _offset(_notch(game))
	strap.visible = not found(game)
	if game.story_flags.has(STRAPPED):
		_buckle(game, root)


## A slip from the Roll. The ink of the last letter has run, and both readings are in it.
static func _roll_plate(game, root: Node3D) -> Label3D:
	var plate := Label3D.new()
	game.camera.add_child(plate)
	root.tree_exiting.connect(plate.queue_free)
	plate.text = "   Ida Hart"
	plate.modulate = Color("2c1c14")
	plate.font_size = 64
	plate.pixel_size = .004
	var paper: Material = game._material(Color("b9a47c"))
	Signs.board(plate, 0, {"iron": paper}, {"hand": "hand", "mat": paper})
	var smear := plate.duplicate() as Label3D
	smear.get_node("sign_board").free()
	smear.text = "   Ida Hare"
	smear.position = Vector3(.006, -.005, .002)
	plate.add_child(smear)
	# A wet thumb went over it.
	var ink := GradientTexture2D.new()
	ink.gradient = Gradient.new()
	ink.gradient.colors = PackedColorArray([Color("2c1c14", .8), Color("2c1c14", .5), Color("2c1c14", 0)])
	ink.gradient.offsets = PackedFloat32Array([0, .5, 1])
	ink.fill = GradientTexture2D.FILL_RADIAL
	ink.fill_from = Vector2(.5, .5)
	ink.fill_to = Vector2(1, .5)
	var blot := Sprite3D.new()
	blot.name = "blot"
	blot.texture = ink
	blot.pixel_size = .0034
	blot.scale = Vector3(.75, 1, 1)
	blot.shaded = true
	blot.render_priority = 2
	plate.add_child(blot)
	var line: Vector2 = plate.font.get_string_size(plate.text, HORIZONTAL_ALIGNMENT_LEFT, -1, plate.font_size) * plate.pixel_size
	blot.position = Vector3(line.x * .5 - .045, -.01, .004)
	plate.hide()
	plate.position = Vector3(-.15, -.042, -.32)
	plate.rotation = Vector3(-.23, .31, .07)
	plate.scale = Vector3.ONE * .174
	var glove := game.weapon_rig.get_node("glove").duplicate() as Node3D
	plate.add_child(glove)
	glove.transform = Transform3D(Basis.from_scale(Vector3(-2, 2, 2)), Vector3(-.556, -.06, 0))
	var sleeve := game.weapon_rig.get_node("sleeve").duplicate() as Node3D
	glove.add_child(sleeve)
	sleeve.transform = Transform3D(Basis(Vector3.RIGHT, 2.65), Vector3(.063, -.035, .053))
	return plate


static func _at_roll(game, p: Vector3) -> bool:
	return p.z > LECTERN.z and p.distance_to(LECTERN) < 1.95 and L.chapter_state(game).read_tithe_roll \
		and Memory.fact(game, "tithe_name").is_empty()


## Four fingers, a palm and a thumb. Only the thumb differs between the two plates.
static func _hand(plate: Node3D, mat: Material, thumb_shift: float, z: float) -> void:
	var hand := Node3D.new()
	hand.name = "hand"
	hand.position.z = z
	plate.add_child(hand)
	L.box(hand, "palm", Vector3(.02, -.17, 0), Vector3(.27, .25, .008), mat, false)
	for i in 4:
		var length: float = [.19, .25, .27, .2][i]
		L.box(hand, "finger", Vector3(.125 - .07 * i, -.025 + length * .5, 0), Vector3(.047, length, .008), mat, false)
	var x := -.32 + thumb_shift
	L.box(hand, "thumb", Vector3(x, -.1, 0), Vector3(.055, .24, .008), mat, false).rotation.z = .35
	var heel := absf(x) - .04
	L.box(hand, "thumb_heel", Vector3(-heel * .5, -.215, 0), Vector3(heel, .07, .008), mat, false)


static func _glow(tint: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy
	return mat


static func _brass_sheet() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(.72, .5, .22, .2)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = .5
	mat.roughness = .4
	return mat


static func _label(parent: Node3D, pos: Vector3, text: String, tint: Color, pixel: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.modulate = tint
	label.pixel_size = pixel
	label.font_size = 40
	label.outline_size = 6
	parent.add_child(label)


static func found(game) -> bool:
	return game.story_flags.has(FIRST) or game.story_flags.has(LATE)


static func found_first(game) -> bool:
	return game.story_flags.has(FIRST)


## JSON restores numbers as floats, and old saves have no notch at all.
static func _notch(game) -> int:
	if found(game):
		return HANDS_MEET
	var saved: Variant = L.chapter_state(game).get("impression_notch", 0)
	return clampi(int(saved), 0, LAST) if saved is float or saved is int else 0


static func _offset(notch: int) -> float:
	return (notch - HANDS_MEET) * NOTCH


static func _confessed(game) -> bool:
	var sd = game.story_director
	return bool(L.chapter_state(game).get("key_forged", false)) or game.level_root.has_meta("tempering") \
		or sd.is_sequence_running(SEQ_CONFESSION) or sd.is_sequence_completed(SEQ_CONFESSION)


static func step(game, delta: float) -> void:
	if not game.level_root.has_meta("kiln_impressions"):
		return
	var rig: Dictionary = game.level_root.get_meta("kiln_impressions")
	rig.plate.visible = _at_roll(game, game.player.global_position)
	var front: Node3D = rig.front
	front.position.x = move_toward(front.position.x, _offset(_notch(game)), delta * .6)
	var slag: Variant = game.get("rising_slag_node")
	if slag is Node3D and is_instance_valid(slag) and bool(L.chapter_state(game).get("gauntlet_triggered", false)):
		var node: Node3D = slag
		var raised: float = node.get_meta("raised_y", -0.14)
		if absf(node.position.y - raised) < 0.01:
			if not bool(rig.get("slag_sounded", true)):
				rig.slag_sounded = true
				game._sound_at("slag_surge", node.global_position + Vector3(0, 0.5, -3.4), 0.8)
		else:
			rig.slag_sounded = false


## One entry point for the prompt and the action.
static func interact(game, use := false) -> String:
	if not game.level_root.has_meta("kiln_impressions"):
		return ""
	var p: Vector3 = game.player.global_position
	if _at_roll(game, p):
		var left := p.x < LECTERN.x
		var family := "Hart" if left else "Hare"
		if use:
			L.chapter_state(game).tithe_name = family
			game._sound("page", 1.0, -17.0)
		return "[ E ] WRITE IDA %s  •  STEP %s" % [family.to_upper(), "RIGHT FOR HARE" if left else "LEFT FOR HART"]
	if not found(game):
		return _plates(game, p, use)
	if not game.story_flags.has(STRAPPED) and p.distance_to(RACK_FRONT) < 1.6:
		if use:
			_return_strap(game)
		return "[ E ] BUCKLE THE STRAP ROUND TORIN AND WARE"
	if _can_show(game, p):
		if use:
			game.story_flags.append(SHOWN)
			game.story_director.start_sequence(SEQ_SHOW_EARLY if found_first(game) else SEQ_SHOW_LATE)
		return "[ E ] SHOW SERAPHINA THE FOIL"
	return ""


static func _plates(game, p: Vector3, use: bool) -> String:
	var rig: Dictionary = game.level_root.get_meta("kiln_impressions")
	var local: Vector3 = (rig.stand as Node3D).to_local(p)
	if local.z < .3 or local.z > 2.7 or absf(local.x) > 1.8 or absf(local.y) > 1.2:
		return ""
	var notch := _notch(game)
	if absf(local.x) >= .55:
		var side := 1 if local.x > 0.0 else -1
		var next := notch + side
		var word := "RIGHT" if side > 0 else "LEFT"
		if next < 0 or next > LAST:
			if use:
				game._sound("refuse", 1.0, -16.0)
			return "THE FRONT PLATE IS AGAINST ITS %s STOP" % word
		if use:
			L.chapter_state(game)["impression_notch"] = next
			game._sound_at("lever", (rig.front as Node3D).global_position, 1.5)
		return "[ E ] SLIDE THE FRONT PLATE %s" % word
	if use:
		if notch == HANDS_MEET:
			_find(game, rig)
			return ""
		game._message("Thumb on thumb, and every finger astray. A forger’s work?" if notch == THUMBS_MEET \
			else "Nothing meets.", 3.0)
	return "[ E ] PRESS FOIL OVER BOTH PLATES  •  STEP ASIDE TO SLIDE"


static func _find(game, rig: Dictionary) -> void:
	(rig.strap as Node3D).hide()
	game._sound_at("key_turn", (rig.stand as Node3D).global_position + Vector3.UP, 1.3)
	var seen := "One hand. Only the thumb moved."
	if _confessed(game):
		game._story_event(LATE, "ONE SMALL HAND",
			"She had already told me whose list it was. I went and looked anyway. Two plates, and in the furnace light the fingers close over each other. All those names in a fair hand, and one of them fidgeting." + STRAP_TEXT, seen)
	else:
		game._story_event(FIRST, "SIX FINGERS",
			"Two plates of one child. I took it for a forgery until the fingers met. She moved her thumb and somebody let her. The engraver’s initials close up when the hands do. I have a letter signed that way." + STRAP_TEXT, seen)


static func _return_strap(game) -> void:
	var quiet: bool = L.chapter_state(game).get("act_complete", false)
	game._story_event(STRAPPED, "TWO FROM THE WATCH",
		"I buckled the strap round Torin’s vessel and Ware’s. " + ("The iron had nothing left to say. I did it anyway." if quiet \
		else "They had carried those plates down together, and one of them had made the other laugh."))
	_buckle(game, game.level_root)
	game._sound_at("pickup", RACK_FRONT + Vector3.UP, .8)
	if quiet:
		return
	for id: String in ["c3.war.thumb", "c3.tor.thumb"]:
		var spec: Array = LINES[id]
		game.narrative.submit_line({"id": id, "group_id": "kiln_strap", "speaker_id": spec[0], "line": spec[1],
			"duration": spec[2], "world_origin": RACK_FRONT + Vector3.UP})


## A lasting strap across the two neighbouring vessels on the fresh-pour rack.
static func _buckle(game, root: Node3D) -> void:
	var rack: Node3D = root.get_node("fresh_pour_rack")
	if rack.has_node("watch_strap"):
		return
	var labels: Dictionary = rack.get_meta("labels")
	var a: Vector3 = labels["TORIN, BELL-WATCH"].position
	var b: Vector3 = labels["WENDEL WARE, BELL-WATCH"].position
	var mid := (a + b) * .5 + Vector3(0, .13, .03)
	var strap := L.box(rack, "watch_strap", mid, Vector3(a.distance_to(b) + .3, .055, .025), game.mats.timber, false)
	L.box(strap, "buckle", Vector3(0, 0, .015), Vector3(.09, .09, .03), game.mats.brass, false)


static func _can_show(game, p: Vector3) -> bool:
	if game.story_flags.has(SHOWN) or found_first(game) and _confessed(game):
		return false
	var st: Dictionary = L.chapter_state(game)
	if not bool(st.rim_met) or bool(st.gauntlet_triggered) and not bool(st.colossus_dead):
		return false
	var sd = game.story_director
	for id: String in BUSY:
		if sd.is_sequence_running("ch3_kiln/" + id):
			return false
	# Her answer must follow at once, never wait behind an unfinished scene.
	if game.narrative.is_busy():
		return false
	if bool(st.act_complete) and not sd.is_sequence_completed(SEQ_AFTERWORD):
		return false
	var her: Variant = game.level_root.get_meta("seraphina_holder", null)
	return is_instance_valid(her) and p.distance_to((her as Node3D).global_position) < 2.8


static func register_story(sd: Object) -> void:
	for spec: Array in [[SEQ_SHOW_EARLY, ["e1", "e2", "e3"]], [SEQ_SHOW_LATE, ["l1", "l2", "l3"]]]:
		var beats: Array = [{"id": "look", "at": 0.0, "op": "look_at", "target": "seraphina", "args": {"at": "$player", "duration": 1.0}}]
		var at := .2
		for key: String in spec[1]:
			var id := "c3.ser.thumb_" + key
			beats.append(voice(at, id))
			at += float(LINES[id][2]) + .3
		sd.call("register_sequence", {"id": spec[0], "once": true, "beats": beats})


static func voice(at: float, id: String, extra := {}) -> Dictionary:
	var line: Array = LINES[id]
	var args := {"id": id, "speaker": line[0], "line": line[1], "duration": line[2]}
	args.merge(extra)
	return {"id": id, "at": at, "op": "voice", "target": "seraphina", "args": args}


## Which line fills the "you know their name" slot of the confession when the player
## found the plates first: she was shown them, or she notices the foil for herself.
static func confession_beats(game, planks_read: bool) -> Array:
	var shown := func() -> bool: return found_first(game) and game.story_flags.has(SHOWN)
	var seen := func() -> bool: return found_first(game) and not game.story_flags.has(SHOWN)
	var beats: Array = [voice(20.42, "c3.ser.thumb_shown", {"when": shown}), voice(20.43, "c3.ser.thumb_seen", {"when": seen})]
	if planks_read: # The timeline only leaves room for a second line in this case.
		beats.append(voice(23.82, "c3.ser.thumb_left", {"flag": FIRST}))
	return beats
