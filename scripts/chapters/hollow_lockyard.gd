extends RefCounted

## Chapter IV finale: the Lockyard, where the Guild of Wards cut the Crown's
## locks. In the inverted Lower Ward it hangs under a black ocean. Caelen finds
## his old bench and the file he used for the Mercy Notch. He sets the yard's
## three tumblers (moon, crown, skull) while the Hollowed come for him. Then the
## King says what he wants: a key that stays in the door. Caelen refuses. To
## hold the Great Lock open without him, he must choose and cannot undo it:
## douse the lantern barge, or file his own master's mark off the lock.
const Twice = preload("res://scripts/chapters/asked_twice.gd")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Notch = preload("res://scripts/chapters/hollow_notch.gd")
const KingVoice = preload("res://scripts/depth/king_voice.gd")

const META := "hollow_lockyard"
const AMBER := Color("ffcc90")
const BLUE := Color("93edff")
const VIOLET := Color("c8a7fe")
const KING_GOLD := Color("f2dfa6")
const KING_TALK := "lockyard_king"
const WALL_H := 6.0

const ENTRANCE := Vector3(0, 0, -23.5)
const BENCH := Vector3(-13, 0, -25.4)
const DRUM := Vector3(-13.2, 0, -32.6)
const BARGE_LINE := Vector3(12.6, 0, -30)
const KEY_BED := Vector3(0, 0, -58.5)
const MARK_PLATE := Vector3(4.2, 0, -61.6)
const ORCHARD_DOOR := Vector3(-11.5, 0, -62.4)
const ORCHARD_SIGN := "THE ORCHARD OF VOICES  •  UP THROUGH THE BLACK"
const WAVE_SPOTS := [Vector3(-13, 0, -40), Vector3(13, 0, -40), Vector3(-13, 0, -49), Vector3(13, 0, -49),
	Vector3(-8, 0, -55), Vector3(8, 0, -55), Vector3(-4, 0, -39), Vector3(4, 0, -39)]
const TUMBLERS := [Vector3(-10, 0, -44), Vector3(0, 0, -51), Vector3(10, 0, -44)]
const TUMBLER_NAMES := ["MOON", "CROWN", "SKULL"]
const TUMBLER_VERSE := ["One for the moon that saw it.", "One for the crown that willed it.", "One for the skull that paid it."]
# Lock-arches: roofed shelter from the ocean's pull when the tide rises.
const SHELTERS := [Rect2(-7, -42, 4, 4), Rect2(3, -42, 4, 4), Rect2(-8, -57, 4, 4), Rect2(4, -57, 4, 4)]
const YARD := Rect2(-16, -57, 32, 21)
const REACH := 2.3


static func _sv(st: Dictionary, key: String, fallback: Variant = false) -> Variant:
	return st.get(key, fallback)


static func _room(game) -> Dictionary:
	if game == null or not is_instance_valid(game.level_root) or not game.level_root.has_meta(META):
		return {}
	return game.level_root.get_meta(META)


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


# ---------------------------------------------------------------- building --

static func _shell(game, root: Node3D, m: Dictionary) -> void:
	L.slab(root, "lockyard_floor", Rect2(-16, -64, 32, 42), 0.0, m.stone, .6)
	L.slab(root, "lockyard_slipway", Rect2(-2.2, -57, 4.4, 33), .02, m.iron, .1)
	# Perimeter. The south wall leaves x -3..3 open for the bridge at z -22.
	L.box(root, "wall_west", Vector3(-15.7, WALL_H * .5, -43), Vector3(.6, WALL_H, 42), m.basalt)
	L.box(root, "wall_east", Vector3(15.7, WALL_H * .5, -43), Vector3(.6, WALL_H, 42), m.basalt)
	L.box(root, "wall_north", Vector3(0, WALL_H * .5, -63.7), Vector3(32, WALL_H, .6), m.basalt)
	for side in [-1, 1]:
		L.box(root, "wall_south", Vector3(side * 9.5, WALL_H * .5, -22.3), Vector3(13, WALL_H, .6), m.basalt)
		L.box(root, "entrance_jamb", Vector3(side * 3.235, WALL_H * .5 + .2, -22.3), Vector3(.5, WALL_H + .4, .8), m.brass, false)
	L.box(root, "entrance_lintel", Vector3(0, WALL_H + .2, -22.3), Vector3(7, .5, .8), m.brass, false)
	_label(root, Vector3(0, WALL_H - .5, -21.85), 0, "GUILD OF WARDS  •  LOCKYARD", AMBER, 44)
	# Workshops: west is Caelen's, east is the lamp-room fed by the barge line.
	for side in [-1, 1]:
		var x: float = side * 6.0
		L.box(root, "workshop_wall", Vector3(x, 2, -26), Vector3(.5, 4, 4), m.dark)
		L.box(root, "workshop_wall", Vector3(x, 2, -33.5), Vector3(.5, 4, 5), m.dark)
		L.box(root, "workshop_lintel", Vector3(x, 3.6, -29.5), Vector3(.5, .8, 3), m.dark)
		L.box(root, "workshop_wall", Vector3(side * 11, 2, -36), Vector3(10, 4, .5), m.dark)
		L.box(root, "workshop_roof", Vector3(side * 10.875, 4.1, -29.125), Vector3(9.75, .25, 13.75), m.timber)
		game._light(Vector3(side * 11, 3.2, -29.5), AMBER if side < 0 else BLUE, 1.4, 8.0)


static func _workshop(game, root: Node3D, st: Dictionary, room: Dictionary, m: Dictionary) -> void:
	var bench := L.box(root, "caelen_bench", BENCH + Vector3(0, .5, -1.4), Vector3(3.4, 1, 1.1), m.timber)
	L.box(bench, "vise", Vector3(-1.2, .62, 0), Vector3(.4, .3, .5), m.iron, false)
	var tooth := L.box(bench, "governor_tooth", Vector3(.2, .62, 0), Vector3(.5, .22, .3), m.brass, false)
	room.tooth = tooth.get_child(0)
	room.file = L.box(bench, "masters_file", Vector3(.9, .54, .1), Vector3(.9, .05, .1), m.iron, false)
	room.plaque = _label(root, Vector3(-11, 3.1, -22.65), 0, "MASTER CAELEN  •  KEY-AND-FORK", AMBER, 34)
	room.plaque.rotation.y = PI
	var drum := L.cylinder(root, "test_ward_drum", DRUM + Vector3(0, 1.0, -1.6), .55, 1.3, m.copper, true, 14)
	L.box(root, "test_ward_drum_cradle", Vector3(DRUM.x, .22, DRUM.z - 1.6), Vector3(.9, .44, .34), m.timber, false)
	drum.rotation.z = PI * .5
	for i in 12:
		var pin := L.box(drum, "pin", Vector3(cos(i * .52) * .56, (i - 6) * .09, sin(i * .52) * .56), Vector3(.06, .05, .06), m.brass, false)
		if i == 0:
			pin.scale = Vector3(1, .2, 1)  # The first pin was filed flat: Ilse's.
	_label(root, DRUM + Vector3(0, 1.95, -1.6), 0, "TEST DRUM  •  PIN ONE FILED FLAT", BLUE, 28)
	if _sv(st, "lk_bench"):
		room.file.hide()
		room.tooth.material_override = m.mana


static func _lamp_room(game, root: Node3D, room: Dictionary, m: Dictionary) -> void:
	var post := L.box(root, "barge_line_winch", BARGE_LINE + Vector3(1.4, .7, 0), Vector3(1.2, 1.4, 1.2), m.iron)
	L.cylinder(post, "barge_line", Vector3(0, 5, 0), .07, 8.6, m.brass, false, 6)
	room.barge_flame = L.cylinder(post, "barge_flame_feed", Vector3(0, 1.0, 0), .2, .5, m.flame, false, 8)
	Signs.board(_label(root, BARGE_LINE + Vector3(1.2, 1.6, 1.75), -PI * .5, "LINE TO THE LANTERN BARGE", AMBER, 30), -PI * .5, m, {"post": 1.6})


static func _yard(game, root: Node3D, st: Dictionary, room: Dictionary, m: Dictionary) -> void:
	for r: Rect2 in SHELTERS:
		var c := r.get_center()
		L.box(root, "lock_arch_roof", Vector3(c.x, 3.7, c.y), Vector3(r.size.x, .35, r.size.y), m.basalt)
		L.cylinder(root, "shelter_lens", Vector3(c.x, 3.42, c.y), .65, .16, m.mana, false, 12)
		game._light(Vector3(c.x, 3.1, c.y), BLUE, 5, 7)
		for side in [-1, 1]:
			L.box(root, "shelter_trim", Vector3(c.x, 3.68, c.y + side * 2), Vector3(4.1, .12, .12), m.brass, false)
			L.cylinder(root, "shelter_sill", Vector3(c.x, .034, c.y + side * 2), .022, 3.85, m.mana, false, 6).rotation.z = PI * .5
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var p: Vector2 = c + corner * (r.size * .5 - Vector2(.2, .2))
			L.box(root, "lock_arch_post", Vector3(p.x, 1.8, p.y), Vector3(.3, 3.6, .3), m.iron)
		_label(root, Vector3(c.x, 3.2, c.y + r.size.y * .5 + .02), 0, "LOCK-ARCH", BLUE, 24)
	var set := int(_sv(st, "lk_tumblers", 0))
	room.pins = []
	for i in 3:
		var base: Vector3 = TUMBLERS[i]
		L.cylinder(root, "tumbler_socket", base + Vector3(0, .4, 0), .9, .8, m.dark, true, 16)
		var pin := L.cylinder(root, "tumbler_pin", base + Vector3(0, 2.6, 0), .35, 3.6, m.brass, false, 10)
		pin.set_meta("tumbler_pin", true)
		game._light(base + Vector3(.4, 2.4, 1.1), AMBER, 4.2, 6.5)
		room.pins.append(pin)
		_label(root, base + Vector3(0, 4.98, 0), 0, TUMBLER_NAMES[i], AMBER, 44)
		if i < set:
			pin.position.y = 1.2
			pin.get_child(0).material_override = m.mana
	# Witnesses hung lanterns along the slips for the ones who never came home.
	room.lanterns = []
	for i in 8:
		var x := -13.0 if i % 2 == 0 else 13.0
		var z := -38.0 - (i / 2) * 5.0
		L.hanging_chain(root, Vector3(x, 5.4, z), Vector3(x, 3.2, z), .04, m.iron)
		var glass := L.cylinder(root, "witness_lantern", Vector3(x, 2.95, z), .2, .45, m.flame, false, 8)
		room.lanterns.append({"glass": glass, "light": game._light(Vector3(x, 2.9, z), AMBER, 1.1, 6.0)})


static func _great_lock(game, root: Node3D, room: Dictionary, m: Dictionary) -> void:
	game._light(Vector3(0, 5, -60.8), VIOLET, 6, 11)
	var face := L.box(root, "great_lock_face", Vector3(0, 4, -63.2), Vector3(12, 8, .5), m.iron, false)
	L.veil(L.box(face, "keyhole_bow", Vector3(0, .9, .29), Vector3(1.18, 1.18, .08), m.portal, false)).rotation.z = PI * .25
	L.veil(L.box(face, "keyhole_bit", Vector3(0, -.55, .29), Vector3(.56, 2.0, .08), m.portal, false))
	L.box(root, "key_bed", KEY_BED + Vector3(0, .45, -1.2), Vector3(3.2, .9, 1.2), m.basalt)
	var plate := L.box(root, "makers_mark_plate", MARK_PLATE + Vector3(0, 1.6, -.9), Vector3(1.1, 1.1, .12), m.brass, false)
	room.mark = _label(plate, Vector3(0, 0, .07), 0, "KEY ✕ FORK", Color("2a1c0c"), 40)
	_label(root, Vector3(0, 7.2, -62.9), 0, "THE GREAT LOCK", KING_GOLD, 56)
	game._light(Vector3(0, 5, -60), KING_GOLD, 1.6, 10.0)
	# The Orchard door stays shut until the Lockyard holds open.
	L.box(root, "orchard_frame", ORCHARD_DOOR + Vector3(0, 2.2, -1.05), Vector3(3.4, 4.4, .3), m.brass, false)
	room.orchard_door = L.box(root, "orchard_door", ORCHARD_DOOR + Vector3(0, 1.9, -.9), Vector3(2.8, 3.8, .2), m.dark, false)
	room.orchard_sign = _label(root, ORCHARD_DOOR + Vector3(0, 4.34, -.42), 0, "SEALED", VIOLET, 34)
	Signs.board(room.orchard_sign, 0, m, {"room": ORCHARD_SIGN, "mat": m.iron, "glow": true})


static func build(game, root: Node3D, st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var room := {"pull": 0.0, "warned": false, "wave": [], "phase": "calm"}
	root.set_meta(META, room)
	_shell(game, root, m)
	_workshop(game, root, st, room, m)
	Notch.build(game, root, st)
	_lamp_room(game, root, room, m)
	_yard(game, root, st, room, m)
	_great_lock(game, root, room, m)
	# Hollowed that were not put down before a reload come back.
	var set := int(_sv(st, "lk_tumblers", 0))
	for i in set:
		_spawn_wave(game, room, i)
	_apply_outcome(game, st, room)


static func _wave_ids(i: int) -> Array:
	var ids := []
	for j in i + 1:
		ids.append("lk_hollow_%d_%d" % [i, j])
	if i == 2:
		ids.append("lk_keeper")
	return ids


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _spawn_wave(game, room: Dictionary, i: int) -> void:
	var ids := _wave_ids(i)
	# They come from the edge of the yard, a few steps away at the least.
	var here: Vector3 = game.player.global_position
	var spots := WAVE_SPOTS.filter(func(s: Vector3) -> bool: return _flat(s, here) >= 7.5)
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _flat(a, here) < _flat(b, here))
	for j in ids.size():
		var id: String = ids[j]
		var pos: Vector3 = spots[j % spots.size()] + Vector3.UP * .1
		if id == "lk_keeper":
			game._enemy(Vector3(0, .1, -55), true, id, false, "executioner")
		else:
			game._enemy(pos, false, id, false, "shrieker")
		room.wave.append(id)


static func _wave_alive(game, room: Dictionary) -> bool:
	for e in game.enemies:
		if is_instance_valid(e) and room.wave.has(str(e.get_meta("id", ""))):
			return true
	return false


static func _apply_outcome(game, st: Dictionary, room: Dictionary) -> void:
	var choice := str(_sv(st, "lk_choice", ""))
	if choice.is_empty():
		return
	var m: Dictionary = game.mats
	room.orchard_door.hide()
	L.veil(L.box(game.level_root, "orchard_mirror", ORCHARD_DOOR + Vector3(0, 1.9, -.85), Vector3(2.8, 3.8, .08), m.portal, false))
	game._light(ORCHARD_DOOR + Vector3(0, 2.4, .65), BLUE, 2.2, 5.0)
	room.orchard_sign.text = ORCHARD_SIGN
	room.orchard_sign.modulate = BLUE
	if choice == "barge":
		room.barge_flame.hide()
		for lamp: Dictionary in room.lanterns:
			lamp.glass.get_child(0).material_override = m.ash
			lamp.light.light_energy = 0.0
	else:
		room.mark.text = "— filed smooth —"
		room.plaque.text = "MAKER UNKNOWN"
		room.plaque.modulate = Color("8e84b8")


# --------------------------------------------------------------- per frame --

static func _sheltered(p: Vector3) -> bool:
	for r: Rect2 in SHELTERS:
		if r.grow(.15).has_point(Vector2(p.x, p.z)):
			return true
	return false


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	var room := _room(game)
	if room.is_empty():
		return
	room.phase = phase
	Notch.step(game, st, delta)
	if game.hp <= 0:
		return
	var t := Time.get_ticks_msec() * .001
	# Unset pins ride up toward the ocean while it rises.
	var set := int(_sv(st, "lk_tumblers", 0))
	for i in room.pins.size():
		if i >= set:
			var lift := 1.6 if phase == "rise" else .5 if phase == "warning" else 0.0
			room.pins[i].position.y = lerpf(room.pins[i].position.y, 2.6 + lift + sin(t * 2 + i) * .08, minf(1.0, delta * 3))
	# Once the barge is dark the yard's tide is still.
	if str(_sv(st, "lk_choice", "")) == "barge":
		return
	var p: Vector3 = game.player.global_position
	var exposed: bool = YARD.has_point(Vector2(p.x, p.z)) and not _sheltered(p)
	if phase == "warning" and exposed and not room.warned:
		room.warned = true
		game._message("THE BLACK OCEAN STIRS OVERHEAD  •  GET UNDER A LOCK-ARCH", 3.5)
	if phase != "rise" or not exposed:
		room.pull = 0.0
		if phase == "calm":
			room.warned = false
		return
	room.pull += delta
	if room.pull >= 1.1:
		room.pull = 0.0
		game._hurt(7, p + Vector3.UP * 4.0, VIOLET)
		game._message("THE OCEAN PULLS AT YOUR NAME  •  SHELTER UNDER A LOCK-ARCH", 2.0)


# ------------------------------------------------------------- interaction --

static func _near(game, pos: Vector3) -> bool:
	return game.player.global_position.distance_to(pos) < REACH


static func interact(game, use := false) -> String:
	var room := _room(game)
	if room.is_empty():
		return ""
	var st: Dictionary = game._state()
	var choice := str(_sv(st, "lk_choice", ""))
	if _near(game, BENCH) and not _sv(st, "lk_bench"):
		if use:
			_read_bench(game, st, room)
		return "[ E ] YOUR OLD BENCH  •  TAKE THE MASTER'S FILE"
	if _near(game, DRUM) and not _sv(st, "lk_drum"):
		if use:
			_strike_drum(game, st)
		return "[ E ] TURN THE TEST DRUM"
	var notch := Notch.interact(game, st, use)
	if not notch.is_empty():
		return notch
	for i in 3:
		if _near(game, TUMBLERS[i]) and i >= int(_sv(st, "lk_tumblers", 0)):
			if use:
				var feedback := _set_tumbler(game, st, room, i)
				if not feedback.is_empty():
					game._message(feedback, 3.0)
			if _sv(st, "lk_bench"):
				var held := _tumbler_held(game, st, room, i)
				if not held.is_empty():
					return held
			return "[ E ] SET THE %s TUMBLER" % TUMBLER_NAMES[i]
	if not choice.is_empty():
		return ""
	if _near(game, KEY_BED) and int(_sv(st, "lk_tumblers", 0)) >= 3:
		if _wave_alive(game, room):
			return "THE KEEPER STILL GUARDS THE GREAT LOCK"
		if game.narrative.is_group_live(KING_TALK):
			return "THE GREAT LOCK IS SPEAKING"
		if _sv(st, "lk_king"):
			return "IT WILL NOT HOLD ON ITS OWN  •  THE EAST LAMP-ROOM, OR THE MARK ON ITS FACE"
		if use:
			_king_speaks(game, st)
		return "[ E ] LAY YOUR HAND ON THE GREAT LOCK"
	if _sv(st, "lk_king") and not game.narrative.is_group_live(KING_TALK):
		if _near(game, BARGE_LINE):
			if use and Twice.sure(game, "barge"):
				_choose(game, st, room, "barge")
			return "[ E ] DOUSE THE LANTERN BARGE  •  FEED ITS LIGHT TO THE LOCK  (CANNOT BE UNDONE)"
		if _near(game, MARK_PLATE):
			if use and Twice.sure(game, "mark"):
				_choose(game, st, room, "mark")
			return "[ E ] FILE YOUR MASTER'S MARK OFF THE LOCK  (CANNOT BE UNDONE)"
	return ""


static func _read_bench(game, st: Dictionary, room: Dictionary) -> void:
	st["lk_bench"] = true
	room.file.hide()
	room.tooth.material_override = game.mats.mana
	game._sound_at("lever", BENCH, .7)
	var memory := "My bench. My file, still in the groove I wore for my thumb. I filed the notch here the night of the final fitting, by one candle, with the shutters shut. I'd read the pins. VANT. Fishers' names, cistern names. A hairline in the governor tooth so it would slip after a few tolls. I told myself it was enough. Then I argued with the Crown in the open so they would exile me and not look at the bell. That was seven years ago. When they rang it, the bell held for forty nights. I did not stay to see what it cost."
	if Notch.found_first(game):
		memory = "My thumb already knew. " + memory
	game._story_event("lockyard_mercy_notch", "THE MERCY NOTCH", memory, "THE MASTER'S FILE  •  YOUR NOTCH WAS CUT HERE")
	game._message(memory, 9.0)


static func _strike_drum(game, st: Dictionary) -> void:
	st["lk_drum"] = true
	game._sound_at("bell", DRUM, 1.6)
	game.narrative.say("ILSE", "Sera...? The song has a gap at the start of it. Right where I should come in.", 4.6)
	game.narrative.say("ILSE", "Someone filed me off the drum. It's all right. I went down to the quay anyway.", 4.6)
	var body := "The first pin on the test drum is filed flat. Seraphina struck her sister from the Roll and the drum kept the scar. Ilse’s voice comes up out of the black water where her pin should be."
	game._story_event("lockyard_ilse_pin", "PIN ONE", body, "ILSE  •  THE FIRST PIN")


# Why this tumbler can't be set right now. Empty when it can.
static func _tumbler_held(game, st: Dictionary, room: Dictionary, i: int) -> String:
	if str(room.get("phase", "calm")) == "rise":
		return "THE OCEAN IS DRAWING THE PINS UP  •  WAIT FOR THE TIDE TO FALL"
	if _wave_alive(game, room):
		return "THE HOLLOWED ARE STILL IN THE YARD"
	var set := int(_sv(st, "lk_tumblers", 0))
	if i != set:
		return "THE PIN RIDES BACK UP  •  %s FIRST" % TUMBLER_NAMES[set]
	return ""


static func _set_tumbler(game, st: Dictionary, room: Dictionary, i: int) -> String:
	if not _sv(st, "lk_bench"):
		return "THE PINS WANT A MASTER'S FILE  •  YOUR OLD BENCH IS IN THE WEST WORKSHOP"
	var held := _tumbler_held(game, st, room, i)
	if not held.is_empty():
		return held
	var set := int(_sv(st, "lk_tumblers", 0))
	st["lk_tumblers"] = set + 1
	var pin: Node3D = room.pins[i]
	pin.position.y = 1.2
	pin.get_child(0).material_override = game.mats.mana
	game._sound_at("iron_release", TUMBLERS[i], 1.0 - i * .15)
	game.narrative.say("THE HOLLOW CHOIR", TUMBLER_VERSE[i], 3.0)
	_spawn_wave(game, room, i)
	game._on_checkpoint_reached("lockyard_pin_%d" % (set + 1), "The Lockyard")
	if i == 2:
		game.narrative.show_style_banner("THE KEEPER OF THE LOCKYARD WAKES", VIOLET)
	return "%s TUMBLER SET  •  %d / 3" % [TUMBLER_NAMES[i], i + 1]


static func _king_speaks(game, st: Dictionary) -> void:
	var first: bool = not _sv(st, "lk_king")
	st["lk_king"] = true
	game._sound_at("bell", KEY_BED, .5)
	game.narrative.play_sequence([
		{"speaker": "A VOICE BEYOND THE GATE", "line": "Lock-smith. You cut every lock in this yard. You know what a key is for.", "duration": 4.4, "color": KING_GOLD},
		{"speaker": "A VOICE BEYOND THE GATE", "line": "It turns, and then it stays in the door, and everyone forgets it is there.", "duration": 4.4, "color": KING_GOLD},
		{"speaker": "A VOICE BEYOND THE GATE", "line": "Your Key is iron. It forgets which way to turn. I want the hand that cut it. Take its place, Caelen. Come home.", "duration": 5.6, "color": KING_GOLD},
		{"speaker": "A VOICE BEYOND THE GATE", "line": "Your master promised me.", "duration": 3.0, "color": KING_GOLD},
	], KING_TALK)
	if first:
		var body := "The King does not want the Ashen Key. He wants its maker. He wants a living key that stays in the lock and conducts the Choir after he is gone. I did not put my hand in the keyhole. The Great Lock will not stay open on its own. It will take the barge’s light from the east lamp-room, or it will take my mark off its face."
		if Notch.found(game):
			body += " He asked for the hand that cut it. I have felt what that hand leaves in a lock."
		game._story_event("lockyard_kings_intent", "THE KEY’S PLACE", body, "")
	game._message("THE LOCK WILL NOT HOLD ON ITS OWN  •  DOUSE THE LANTERN BARGE (EAST LAMP-ROOM)  •  OR FILE YOUR MARK FROM ITS FACE", 7.0)


static func _choose(game, st: Dictionary, room: Dictionary, choice: String) -> void:
	if not str(_sv(st, "lk_choice", "")).is_empty():
		return
	st["lk_choice"] = choice
	KingVoice.forget()
	st["lockyard_done"] = true
	if choice == "barge":
		st["barge_dark"] = true
		game._sound_at("chain_snap", BARGE_LINE, .7)
		game.narrative.say("ILSE", "Oh... the lights on the water. That was how we found the quay at night.", 4.2)
		var body := "I ran the barge’s fire down the line and fed it to the lock. The Great Lock holds. The ocean over the yard has gone still. The lanterns the witnesses hung on the slips went out one after another. The Lower Ward steered home by that barge. Now there is nothing on the water."
		game._story_event("lockyard_barge_dark", "THE BARGE GOES DARK", body, "THE LANTERN BARGE IS DARK  •  THE GREAT LOCK HOLDS")
	else:
		game._sound_at("lever", MARK_PLATE, .6)
		game.narrative.say("A VOICE BEYOND THE GATE", "...Lock-smith? Whose hand cut this?", 3.4, KING_GOLD)
		var body := "I filed the Key-and-Fork off the Great Lock until the brass was smooth. A lock that doesn’t know its maker can’t call him home. Every lock in this yard has forgotten whose it is. My name stays mine. My work doesn’t answer to it any more. The barge is still lit, and the ocean still comes down over the yard."
		game._story_event("lockyard_mark_struck", "MAKER UNKNOWN", body, "YOUR MARK IS FILED AWAY  •  THE GREAT LOCK HOLDS")
	_apply_outcome(game, st, room)
	game._message("THE GREAT LOCK HOLDS OPEN  •  THE ORCHARD OF VOICES LIES ABOVE, THROUGH THE NORTH-WEST DOOR", 6.0)


# ------------------------------------------------------------------ guide --

static func active_guide(game, st: Dictionary) -> Dictionary:
	var room := _room(game)
	if room.is_empty():
		return guide(st)
	if room.phase == "rise" and not st.get("barge_dark", false):
		var pos := Vector2(game.player.position.x, game.player.position.z)
		if YARD.has_point(pos) and not _sheltered(game.player.position):
			var nearest: Vector2 = SHELTERS[0].get_center()
			for shelter: Rect2 in SHELTERS:
				if pos.distance_squared_to(shelter.get_center()) < pos.distance_squared_to(nearest):
					nearest = shelter.get_center()
			return {"text":"HIGH TIDE   •   SHELTER UNDER BLUE LIGHT", "target":Vector3(nearest.x, 0, nearest.y)}
	for enemy in game.enemies:
		if is_instance_valid(enemy) and room.wave.has(str(enemy.get_meta("id", ""))):
			return {"text":"CLEAR THE LOCKYARD", "target":enemy.global_position}
	if game.narrative.is_group_live(KING_TALK):
		return {"text": "THE GREAT LOCK   •   LISTEN", "target": KEY_BED}
	return guide(st)


static func guide(st: Dictionary) -> Dictionary:
	if not st.get("customs_done", false) or not st.get("shipyard_done", false):
		return {"text": "SEALED   •   FINISH CUSTOMS AND THE SHIPYARD", "target": ENTRANCE}
	if st.get("lockyard_done", false):
		return {"text": "NORTH-WEST DOOR   •   THE ORCHARD OF VOICES", "target": ORCHARD_DOOR}
	if not st.get("lk_bench", false):
		return {"text": "WEST WORKSHOP   •   FIND YOUR BENCH", "target": BENCH}
	if not st.get("lk_drum", false):
		return {"text": "WORKSHOP   •   TURN THE TEST DRUM", "target": DRUM}
	var set := int(st.get("lk_tumblers", 0))
	if set < 3:
		return {"text": "SET THE %s TUMBLER" % TUMBLER_NAMES[set], "target": TUMBLERS[set]}
	if not st.get("lk_king", false):
		return {"text": "TOUCH THE GREAT LOCK", "target": KEY_BED}
	return {"text": "CHOOSE   •   EAST LAMP OR MAKER’S MARK", "target": KEY_BED}
