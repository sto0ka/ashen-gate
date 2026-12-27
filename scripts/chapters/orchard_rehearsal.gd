extends RefCounted
## Between the Echo and the choice, the prompter's stone offers a walk through
## either cost. Three rows of boards run south over the water, one side of each
## unsound. With Caelen silenced, Ilse listens for him, until she is wrong and he
## can only tell her by standing somewhere else. With Ilse gone, the roots hum
## where the ground holds, and the hum is not meant for him alone.
##
## Everything lives in the Heart's room dictionary. Nothing here writes chapter
## state, story flags or the journal, so a save, reload or exit forgets it.
## room.rehearsal_mode names the person silenced: "caelen", "ilse" or "" when idle.
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")

const GROUP := "orchard_rehearsal"
const AMBER := Color("ffcc90")
const ILSE_COL := Color("e6d5ff")
const STONE := Vector3(0, 0, -41.5)
const STONE_REACH := 2.0
const ROWS := [-38.0, -34.6, -31.2]
const FINISH_Z := -29.0
const SIDE_X := 1.7
## Which side holds: -1 is west, by the pool. Each row asks the player to change sides.
const SAFE := {"caelen": [1, -1, 1], "ilse": [-1, 1, -1]}
## How near he has to be before a row shows itself.
const SHOW := {"caelen": [3.2, 3.2, 3.2], "ilse": [3.2, 2.2, 3.2]}
## Walking past these ends the rehearsal. The heart and both choices lie north of it.
const LANE := Rect2(-5.5, -43.9, 11.0, 17.0)
const HUSH_TIME := 3.5

const GUIDES := {
	"caelen": ["CROSS WHERE ILSE TELLS YOU", "ILSE CAN'T TELL  •  WATCH THE BOARDS", "ILSE IS WAITING  •  WATCH THE BOARDS"],
	"ilse": ["CROSS  •  LISTEN TO THE ROOTS", "CROSS  •  LISTEN TO THE ROOTS", "CROSS  •  LISTEN TO THE ROOTS"],
}


static func setup(root: Node3D, room: Dictionary, m: Dictionary) -> void:
	room.rehearsal_mode = ""
	room.rehearsal_grace = false
	room.rehearsal = {}
	room.rehearsal_marks = []
	for side in [-1, 1]:
		var mark := Label3D.new()
		mark.name = "rehearsal_mark"
		mark.text = "REHEARSE YOUR SILENCE" if side < 0 else "REHEARSE HER ABSENCE"
		mark.font_size = 26
		mark.pixel_size = .0042
		mark.outline_size = 7
		mark.modulate = AMBER if side < 0 else ILSE_COL
		# Keep both plates outside the rim but within the interaction radius.
		mark.position = STONE + Vector3(side * 1.5, .06, 1.16)
		mark.visible = false
		root.add_child(mark)
		Signs.board(mark, 0, m, {"mat": m.iron})
		mark.rotation.x = -PI * .5
		room.rehearsal_marks.append(mark)


static func active(room: Dictionary) -> bool:
	return room.rehearsal_mode != ""


## The Choir does not punish movement during a walk, nor in whatever is left of
## a chorus the walk ran into.
static func quiet(room: Dictionary) -> bool:
	return active(room) or room.rehearsal_grace


static func available(st: Dictionary) -> bool:
	return st.get("heart_heard", false) and str(st.get("heart_choice", "")).is_empty()


# ------------------------------------------------------------- interaction --

static func interact(game, st: Dictionary, room: Dictionary, use: bool) -> String:
	var p: Vector3 = game.player.global_position
	var on_stone := Vector2(p.x - STONE.x, p.z - STONE.z).length() < STONE_REACH
	if not active(room):
		if not available(st) or not on_stone:
			return ""
		var mode := "caelen" if p.x < 0 else "ilse"
		if use:
			_start(game, room, mode)
		return "[ E ] REHEARSE %s  (NOTHING IS GIVEN)" % ("YOUR SILENCE" if mode == "caelen" else "ILSE'S ABSENCE")
	if on_stone:
		if use:
			stop(game, room)
		return "[ E ] STOP THE REHEARSAL"
	if room.rehearsal_mode == "caelen":
		if use:
			game._message("YOUR MOUTH OPENS  •  NOTHING COMES OUT", 2.0)
		return "[ E ] CALL OUT TO ILSE"
	if use:
		game._message("THE ROOTS HUM  •  IT ISN'T AN ANSWER", 2.0)
	return "[ E ] ASK ILSE WHICH SIDE"


static func _start(game, room: Dictionary, mode: String) -> void:
	# The offer may still be playing. It can be heard again at the heart.
	game.narrative.clear_dialogue()
	room.rehearsal_mode = mode
	var set_root := Node3D.new()
	set_root.name = "rehearsal"
	game.level_root.add_child(set_root)
	var r := {"root": set_root, "next": 0, "hush": 0.0, "hum": 0.0, "boards": [], "roots": [], "shown": [false, false, false], "back": false}
	room.rehearsal = r
	for row in ROWS.size():
		var pair := []
		var bulbs := []
		for side in [-1, 1]:
			var at := Vector3(side * SIDE_X, .1, ROWS[row])
			pair.append(L.box(set_root, "board", at, Vector3(3.0, .08, 1.5), game.mats.timber, false))
			if mode == "ilse":
				bulbs.append(_bulb(set_root, at + Vector3(side * 1.9, .55, 0)))
		r.boards.append(pair)
		r.roots.append(bulbs)
	game._sound_at("bell", STONE, .7)
	if mode == "caelen":
		_say(game, "ILSE", "Don't talk, then. I'll listen for both of us. It's sour under the pool side. Keep away from the pool.", 5.0)
		game._message("CAELEN IS SILENT  •  WALK SOUTH  •  LEAVE THE PATH TO STOP", 5.0)
	else:
		room.ilse.visible = false
		_say(game, "CAELEN", "Ilse? ...Right. You're not here. Which side, then?", 4.0)
		game._message("ILSE IS GONE  •  WALK SOUTH  •  LEAVE THE PATH TO STOP", 5.0)


static func _bulb(parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = .34
	mesh.height = .68
	mesh.radial_segments = 12
	mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("4a4059")
	mat.emission_enabled = true
	mat.emission = ILSE_COL
	var bulb := MeshInstance3D.new()
	bulb.name = "humming_root"
	bulb.mesh = mesh
	bulb.material_override = mat
	bulb.position = pos
	bulb.set_meta("humming", true)
	parent.add_child(bulb)
	return bulb


## Puts everything back. Safe to call at any time, including when idle.
static func stop(game, room: Dictionary, finished := false) -> void:
	if not active(room):
		return
	room.rehearsal_mode = ""
	room.rehearsal_grace = true
	if is_instance_valid(room.rehearsal.root):
		room.rehearsal.root.queue_free()
	room.rehearsal = {}
	room.ilse.visible = true
	if not finished:
		silence(game)
		game._message("REHEARSAL OVER  •  NOTHING WAS GIVEN", 3.0)


static func silence(game) -> void:
	game.narrative.cancel_group(GROUP)


# --------------------------------------------------------------- per frame --

static func step(game, st: Dictionary, room: Dictionary, delta: float, phase: String) -> void:
	for mark: Label3D in room.rehearsal_marks:
		mark.visible = available(st) and not active(room)
	if not active(room):
		if phase == "calm":
			room.rehearsal_grace = false
		return
	var p: Vector3 = game.player.global_position
	if game.hp <= 0 or not LANE.has_point(Vector2(p.x, p.z)):
		stop(game, room)
		return
	var r: Dictionary = room.rehearsal
	var mode: String = room.rehearsal_mode
	if r.next < ROWS.size():
		var row: int = r.next
		if not r.shown[row] and p.z > ROWS[row] - SHOW[mode][row]:
			r.shown[row] = true
			_show(game, r, mode, row)
		if mode == "ilse" and row == 2 and r.shown[row] and not r.back:
			r.hush += delta
			if r.hush >= HUSH_TIME:
				r.back = true
				_hum(r, row, SAFE.ilse[row], true)
				game._sound_at("chime", _spot(row, SAFE.ilse[row]), .6)
				game._message("ONE ROOT TAKES UP THE HUM AGAIN", 3.0)
		if p.z > ROWS[row]:
			_cross(game, r, mode, row, p)
	elif p.z > FINISH_Z:
		_finish(game, room, mode)
		return
	_animate(game, r, mode, delta)


static func _spot(row: int, side: int) -> Vector3:
	return Vector3(side * SIDE_X, .1, ROWS[row])


static func _hum(r: Dictionary, row: int, side: int, on: bool) -> void:
	r.roots[row][0 if side < 0 else 1].set_meta("humming", on)


# What a row gives away as he comes up to it.
static func _show(game, r: Dictionary, mode: String, row: int) -> void:
	var bad: int = -SAFE[mode][row]
	if mode == "ilse":
		_hum(r, row, bad, false)
		if row == 2:
			silence(game)
			# She has the whole city to mind, and somebody else is on a bad stair.
			_hum(r, row, -bad, false)
			_say(game, "THE ORCHARD — ILSE'S VOICE", "...not that stair, love. the other one. there...", 3.2)
			_say(game, "CAELEN", "That's not for me. Somebody else is out in the dark.", 3.2)
			game._message("BOTH ROOTS HAVE GONE QUIET", 3.0)
	elif row > 0:
		var board: Node3D = r.boards[row][0 if bad < 0 else 1]
		board.position.y = .03
		board.rotation.z = bad * -.22
		board.get_child(0).material_override = game.mats.dark
		game._sound_at("timber_groan", board.global_position, .8)


static func _cross(game, r: Dictionary, mode: String, row: int, p: Vector3) -> void:
	var side := -1 if p.x < 0 else 1
	silence(game)
	var held: bool = side == SAFE[mode][row] and (mode != "ilse" or row != 2 or r.back)
	if not held:
		game.player.position = Vector3(p.x, .05, ROWS[row] - 1.7)
		game._reset_arrival_motion()
		game._sound_at("splash", _spot(row, side), .8)
		if mode == "caelen":
			_say(game, "ILSE", [
				"The other side, Caelen. Away from the pool. I can hear it under you.",
				"That's you in to the knee. So that one's a no. You don't have to drown to tell me.",
				"I said it was safe and you came. Don't. Not when you can see I'm wrong.",
			][row], 4.6)
			game._message("THE BOARD GOES UNDER  •  BACK A PACE", 3.0)
		else:
			game._message("NOTHING HUMS HERE YET  •  BACK A PACE" if row == 2 and not r.back
				else "THE HUM STOPPED BEFORE THE GROUND DID  •  BACK A PACE", 3.5)
		return
	r.next = row + 1
	game._sound_at("step", _spot(row, side), .8)
	if mode == "caelen":
		_say(game, "ILSE", [
			"Good. Now it's under both of them. Which is it? ...No. Sorry. You go. I'll watch your feet.",
			"You went wide of that one. That's a no, then. I can read that. Come on, it's quiet here by the pool.",
			"You've stopped following me. Why have you... oh. It's right under me.",
		][row], 5.0)
	elif row == 0:
		_say(game, "CAELEN", "It went quiet a step before the bad board. So that's how you'd say it.", 4.0)
	elif row == 2:
		_say(game, "CAELEN", "I had to wait my turn.", 2.6)


static func _finish(game, room: Dictionary, mode: String) -> void:
	silence(game)
	if mode == "caelen":
		_say(game, "ILSE", "I was sure, and I was wrong, and all you could do was stand somewhere else.", 4.8)
		_say(game, "ILSE", "I'd have to look round for you. Every time. I'd forget, some days.", 4.4)
		game._message("REHEARSAL OVER  •  YOUR VOICE IS STILL YOURS", 4.0)
	else:
		_say(game, "CAELEN", "She kept me dry. She'd do it for anyone. She never said my name.", 4.6)
		_say(game, "ILSE", "I'm here. I didn't go anywhere. ...You were asking me things.", 4.4)
		game._message("REHEARSAL OVER  •  ILSE IS WHERE YOU LEFT HER", 4.0)
	stop(game, room, true)


static func _animate(game, r: Dictionary, mode: String, delta: float) -> void:
	if mode != "ilse":
		return
	var t := Time.get_ticks_msec() * .001
	for pair: Array in r.roots:
		for bulb: MeshInstance3D in pair:
			var on: bool = bulb.get_meta("humming")
			# Size as well as light, so the warning reads without colour or sound.
			bulb.scale = Vector3.ONE * (1.0 + sin(t * 5.0) * .14 if on else .5)
			bulb.material_override.emission_energy_multiplier = 2.6 if on else 0.0
	r.hum -= delta
	if r.hum <= 0.0 and r.next < ROWS.size():
		r.hum = 1.6
		for bulb: MeshInstance3D in r.roots[r.next]:
			if bulb.get_meta("humming"):
				game._sound_at("chime", bulb.global_position, .5)
				break


## Where Ilse stands during the walk: just past the board she trusts, and on the
## third row, on the wrong one.
static func ilse_target(room: Dictionary, fallback: Vector3) -> Vector3:
	if room.rehearsal_mode != "caelen":
		return fallback
	match int(room.rehearsal.next):
		0: return Vector3(SIDE_X, 0, ROWS[0] + 1.3)
		1: return Vector3(0, 0, ROWS[1] + 1.6)
		2: return Vector3(-SIDE_X, 0, ROWS[2])
	return Vector3(SIDE_X, 0, FINISH_Z + .6)


static func guide(room: Dictionary) -> Dictionary:
	var row: int = room.rehearsal.next
	if row >= ROWS.size():
		return {"text": "THE LAST FEW STEPS", "target": Vector3(0, 0, FINISH_Z)}
	if room.rehearsal_mode == "ilse" and row == 2 and room.rehearsal.shown[2] and not room.rehearsal.back:
		return {"text": "BOTH ROOTS ARE QUIET", "target": Vector3(0, 0, ROWS[2])}
	return {"text": GUIDES[room.rehearsal_mode][row], "target": Vector3(0, 0, ROWS[row])}


# Urgent, so nothing else can hold up a warning. Each beat calls silence() first.
static func _say(game, speaker: String, line: String, seconds: float) -> void:
	var n: Node = game.narrative
	n.submit_line({
		"group_id": GROUP,
		"speaker": speaker,
		"speaker_id": "ilse" if speaker.contains("ILSE") else "",
		"line": line,
		"duration": seconds,
		"color": AMBER if speaker == "CAELEN" else ILSE_COL,
		"priority": n.Priority.URGENT,
		"interrupt": n.Interrupt.DROP_LOWER,
	})
