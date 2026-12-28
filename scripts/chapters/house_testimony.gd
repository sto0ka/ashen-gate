extends RefCounted

## CHAPTER XII — THE HOUSE OF YESTERDAY: the north wing finale of ch12_house.
##
## Footprint: x -14..14, z -48..-16. This module owns the floor at y 0, the
## walls, the roof and everything inside. The only way in is the south opening
## on z -16, x -3..3, from the parent's estate. The parent gates that opening
## on st.workshop_done (the brass escapement) and st.garden_done (the living
## key), and toggles the era: st.yesterday true is the intact house at sunset,
## false is the house as it burned today, under the moon. Before a shift the
## parent asks can_shift(game, st); after it, it calls set_era(game, st).
## On the first arrival at the estate the parent calls arrival(game, st),
## which carries the Cathedral's hook. arrival builds nothing.
##
## THE STORY. Master Ansel Varrow, the Guild master who copied Merrow's drum,
## lived in this house, which keeps every day that ever happened. He took in a
## boy written down as a foundling who became his apprentice: Caelen. The Cathedral (name offer)
## took Caelen's memory of the house; (roll offer) it showed him Varrow's name
## written onto the Tithe Roll. Here, in control, Caelen finds his own height
## marks behind a burned bookcase and, in a strongbox only today's fire
## uncovered, the Roll page: CAELEN, age nine, struck out, Varrow written over
## him. The master didn't put himself on a list. He put himself in Caelen's
## place. Then the choice, at the House clock, facing the master:
##   KEEP  — the clock runs; the master keeps his evening and the house keeps
##           every day, Caelen's included, to visit but not carry.
##   BURN  — Caelen takes the escapement back; the evening ends, today's fire
##           reaches yesterday, the master is finished and free, the page burns
##           and what the house kept of Caelen comes home with him.
## Either way the master's pilgrim ticket and a whistle on the cliff road seed
## the Iron Pilgrimage.
##
## PLAY (the camera and controls always stay with the player):
##   1. Enter the gallery. Optionally read the spines (yesterday) or the
##      height marks behind where the bookcase stood (today).
##   2. The study door is locked in yesterday; in today beams fill the doorway.
##      Cut a key from memory in yesterday.
##   3. In the study (yesterday), fit the escapement and wind the clock with
##      the living key. The master wakes and tells Caelen to look today.
##   4. Shift to today. The panel burned away from the strongbox. Open it.
##   5. Shift back. KEEP or BURN at the clock (press twice to commit).
##   Sets st.house_done = true and st.house_choice = "keep" | "burn".
##
## Respects ch11_cathedral.cathedral_offer / cathedral_tide,
## ch5_orchard.heart_choice (mute: Ilse speaks for him), ch4_hollow.lk_choice,
## ch9_glass.crown_choice and the Hesk record (named only if public).
## State is JSON-safe and read with defaults; runtime refs live in the build
## root's metadata (game.level_root).

const Budget = preload("res://scripts/render_budget.gd")
const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")

const CHAPTER := "ch12_house"
const META_KEY := &"house_testimony"

const X_MIN := -14.0
const X_MAX := 14.0
const Z_MIN := -48.0
const Z_MAX := -16.0
const WALL_H := 7.0
const DOOR_HALF := 3.0
const DOOR_H := 4.2
const STUDY_Z := -38.0
const STUDY_DOOR := 2.0

const ENTRY := Vector3(0.0, 0.0, -17.6)
const HUB := Vector3(0.0, 0.0, -12.0)
const DOOR_USE := Vector3(0.0, 0.0, -35.6)
const SPINES_USE := Vector3(11.6, 0.0, -30.0)
const MARKS_USE := Vector3(12.6, 0.0, -30.0)
const CLOCK := Vector3(0.0, 0.0, -46.9)
const CLOCK_USE := Vector3(0.0, 0.0, -45.0)
const KEEP_USE := Vector3(-2.8, 0.0, -45.2)
const BURN_USE := Vector3(2.8, 0.0, -45.2)
const BOX_USE := Vector3(-9.0, 0.0, -45.6)
const MASTER := Vector3(6.0, 0.0, -44.4)
const MASTER_USE := Vector3(6.0, 0.0, -40.6)
const REACH := 1.3
const CONFIRM_TIME := 4.0
const CHOICES := ["keep", "burn"]

## Solid only in one era: [name, AABB]. can_shift refuses while the player
## stands where the other era is solid.
const DOOR_BOX := AABB(Vector3(-2.0, 0.0, -38.3), Vector3(4.0, 4.0, 0.6))
const BOOKCASE_BOX := AABB(Vector3(12.4, 0.0, -32.0), Vector3(1.0, 3.2, 4.0))
const BEAMS_BOX := AABB(Vector3(-2.0, 0.0, -39.4), Vector3(4.0, 2.4, 2.8))
const RAFTER_BOX := AABB(Vector3(-10.0, 0.0, -27.4), Vector3(6.0, 1.0, 0.8))
const RUBBLE_BOX := AABB(Vector3(8.0, 0.0, -46.0), Vector3(5.0, 1.4, 3.0))
const PLAYER_R := 0.45

const SUN := Color("ffb46b")
const MOON := Color("9cc4ff")
const EMBER := Color("ff7a3a")
const BRASS := Color("e6be82")
const MASTER_COL := Color("f3d9a4")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")

const MASTER_LINES := [
	"Every evening I sit here and you come in late with your hands black. Every evening I pretend to be cross. I've lost count of the evenings.",
	"A key is a promise the lock agrees to. Don't cut one you won't keep.",
	"The fire came this morning. Today, I mean. In here it is still yesterday, and I am in no hurry.",
]


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"house_arrived": false,
		"house_seen": false,
		"house_spines": false,
		"house_marks": false,
		"house_door": false,
		"house_clock": false,
		"house_roll": false,
		"house_master": 0,
		"house_done": false,
		"house_choice": "",
	}


## First arrival at the estate (parent calls once). Story only.
static func arrival(game, st: Dictionary) -> void:
	_defaults(st)
	if bool(st.house_arrived):
		return
	st.house_arrived = true
	var body := "The estate stands on the cliff above the bay, and it stands twice. Blink and it is evening, every window gold. Blink again and it is tonight, roofless, still smoking, the moon in the rafters. Both are true. The House of Yesterday keeps every day that ever happened, and today it burned."
	match _offer(game):
		"name":
			body += " I know the gate. My feet know the step by the well. I can't see the house where I learned to cut a key, but the house can see me. Whatever went out of me to make room for my name is in there."
		"roll":
			body += " The Guild master who wrote himself onto the Roll lived here. His name was under the Tithe in a hand older than the Guild. I came to ask him why."
		_:
			body += " Merrow's Cantor said the Key-and-Fork came from here. So did I, I think."
	game._story_event("house_arrival", "THE HOUSE OF YESTERDAY", body, "THE HOUSE OF YESTERDAY")
	var rt := runtime(game)
	_caelen(game, rt, "It burned. It's also fine. ...I don't know which one to walk into.",
		"He's stopped at the gate. He keeps looking from the smoke to the lit windows and back.")


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_defaults(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
	var holder := Node3D.new()
	holder.name = "HouseNorthWing"
	root.add_child(holder)
	var yest := Node3D.new()
	yest.name = "Yesterday"
	holder.add_child(yest)
	var today := Node3D.new()
	today.name = "Today"
	holder.add_child(today)
	var rt := {
		"holder": holder, "yest": yest, "today": today,
		"time": 0.0, "said": [], "walls": [], "pending": "", "pending_t": 0.0,
		"mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_yesterday(yest, rt)
	_build_today(today, rt)
	_dress_rooms(holder, rt, game.mats)
	set_era(game, st)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	if not bool(st.house_seen) and _inside(_player_pos(game)):
		_enter(game, st, rt)
	if not str(rt.pending).is_empty() and float(rt.time) - float(rt.pending_t) > CONFIRM_TIME:
		rt.pending = ""
	var pend: Variant = rt.get("pendulum")
	if pend is Node3D and is_instance_valid(pend):
		var running := bool(st.house_clock) and _yesterday(st) and str(st.house_choice) != "burn"
		(pend as Node3D).rotation.z = sin(float(rt.time) * 2.4) * 0.35 if running else 0.0


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return ""
	var pl: Variant = game.get("player")
	if not (pl is Node3D) or not is_instance_valid(pl):
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	var p := _player_pos(game)
	var y := _yesterday(st)
	if _near(p, KEEP_USE):
		return _choice_prompt(game, st, rt, "keep", use)
	if _near(p, BURN_USE):
		return _choice_prompt(game, st, rt, "burn", use)
	if _near(p, CLOCK_USE):
		return _clock_prompt(game, st, rt, use)
	if _near(p, BOX_USE):
		if y:
			return "A TAPESTRY OF THE BAY  •  IT HANGS FLAT TO THE WALL"
		if use:
			_open_box(game, st, rt)
		return "[ E ] OPEN THE STRONGBOX" if not bool(st.house_roll) else "[ E ] READ THE ROLL PAGE AGAIN"
	if _near(p, MASTER_USE):
		return _master_prompt(game, st, rt, use)
	if _near(p, DOOR_USE):
		return _door_prompt(game, st, rt, use)
	if _near(p, MARKS_USE, 0.9) or _near(p, SPINES_USE, 0.9):
		if y:
			if use:
				_read_spines(game, st, rt)
			return "[ E ] READ THE SPINES"
		if use:
			_read_marks(game, st, rt)
		return "[ E ] LOOK AT THE BURNED WALL"
	return ""


static func guide(st: Dictionary) -> Dictionary:
	var y := bool(st.get("yesterday", true))
	if bool(st.get("house_done", false)):
		return {"text": "THE HOUSE IS SETTLED  •  HEAD SOUTH", "target": HUB}
	if not bool(st.get("workshop_done", false)):
		return {"text": "MEND THE BRASS ESCAPEMENT", "target": HUB}
	if not bool(st.get("garden_done", false)):
		return {"text": "GROW THE LIVING KEY", "target": HUB}
	if not bool(st.get("house_seen", false)):
		return {"text": "ENTER THE NORTH WING", "target": ENTRY}
	if not bool(st.get("house_door", false)):
		if not y:
			return {"text": "BEAMS BLOCK THE STUDY  •  SHIFT BACK", "target": DOOR_USE}
		return {"text": "UNLOCK THE STUDY DOOR", "target": DOOR_USE}
	if not bool(st.get("house_clock", false)):
		if not y:
			return {"text": "THE CLOCK STANDS YESTERDAY  •  SHIFT", "target": CLOCK_USE}
		return {"text": "WIND THE HOUSE CLOCK", "target": CLOCK_USE}
	if not bool(st.get("house_roll", false)):
		if y:
			return {"text": "SHIFT TO TODAY  •  BEHIND THE TAPESTRY", "target": BOX_USE}
		return {"text": "OPEN THE STRONGBOX", "target": BOX_USE}
	if not y:
		return {"text": "SHIFT TO YESTERDAY  •  FACE THE MASTER", "target": CLOCK_USE}
	return {"text": "KEEP THE HOUSE OR LET IT BURN", "target": CLOCK_USE}


## True when shifting era now is safe: the player is not standing where the
## other era has something solid.
static func can_shift(game, st: Dictionary) -> bool:
	_defaults(st)
	var p := _player_pos(game)
	if not _inside(p):
		return true
	for b: AABB in _solids(st, not _yesterday(st)):
		if _overlaps(p, b):
			return false
	return true


## Applies st.yesterday to visibility, collision and wall finish.
static func set_era(game, st: Dictionary) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	_defaults(st)
	var y := _yesterday(st)
	_enable(rt.yest, y)
	_enable(rt.today, not y)
	var m: Dictionary = rt.mats
	for w: Variant in rt.walls:
		if w is MeshInstance3D and is_instance_valid(w):
			(w as MeshInstance3D).material_override = m.plaster if y else m.char
	_sync(st, rt)
	# Belt and braces: never leave the player inside something solid.
	var p := _player_pos(game)
	if _inside(p):
		for b: AABB in _solids(st, y):
			if _overlaps(p, b):
				_place_player(game, Vector3(clampf(p.x, X_MIN + 1.0, X_MAX - 1.0), 0.0, b.end.z + PLAYER_R + 0.3))
				break


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


# =============================================================================
# State helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k]
	for k: String in ["house_arrived", "house_seen", "house_spines", "house_marks", "house_door", "house_clock", "house_roll", "house_done"]:
		st[k] = bool(st[k])
	st.house_master = int(st.house_master)
	if not CHOICES.has(str(st.house_choice)):
		st.house_choice = ""
	if bool(st.house_done) and str(st.house_choice).is_empty():
		st.house_choice = "keep"
	if not str(st.house_choice).is_empty():
		st.house_done = true
	# Later steps imply the earlier ones (a save can't skip the door).
	# The strongbox can be opened before the clock is wound (the trial ward
	# points to it early), so house_roll does not imply house_clock.
	if bool(st.house_done):
		st.house_clock = true
		st.house_roll = true
	if bool(st.house_clock) or bool(st.house_roll):
		st.house_door = true
	if bool(st.house_door):
		st.house_seen = true


static func _yesterday(st: Dictionary) -> bool:
	return bool(st.get("yesterday", true))


static func _solids(st: Dictionary, yest: bool) -> Array:
	if yest:
		var solids := [BOOKCASE_BOX, AABB(MASTER+Vector3(-1.3,0,1.25), Vector3(2.6,.8,1.1))]
		if not st.get("house_door",false):
			solids.append(DOOR_BOX)
		return solids
	return [BEAMS_BOX, RAFTER_BOX, RUBBLE_BOX, AABB(MASTER+Vector3(-1.2,0,1.3),Vector3(2.4,.3,1))]


static func _overlaps(p: Vector3, b: AABB) -> bool:
	return p.x > b.position.x - PLAYER_R and p.x < b.end.x + PLAYER_R \
		and p.z > b.position.z - PLAYER_R and p.z < b.end.z + PLAYER_R and p.y < b.end.y


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _player_pos(game) -> Vector3:
	var pl: Variant = game.get("player")
	if pl is Node3D and is_instance_valid(pl):
		return (pl as Node3D).global_position
	return Vector3(0, -100, 0)


static func _inside(p: Vector3) -> bool:
	return p.x > X_MIN and p.x < X_MAX and p.z > Z_MIN and p.z < Z_MAX - 0.6 and p.y > -2.0


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.2


static func _level(game, id: String) -> Dictionary:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get(id) is Dictionary:
		return (states as Dictionary)[id]
	return {}


static func _offer(game) -> String:
	var o := str(_level(game, "ch11_cathedral").get("cathedral_offer", ""))
	return o if o in ["name", "roll"] else ""


static func _tide(game) -> String:
	var t := str(_level(game, "ch11_cathedral").get("cathedral_tide", ""))
	return t if t in ["keep", "rise"] else ""


static func _mute(game) -> bool:
	return str(_level(game, "ch5_orchard").get("heart_choice", "")) == "caelen"


static func _crown(game) -> String:
	var c := str(_level(game, "ch9_glass").get("crown_choice", ""))
	return c if c in ["remember", "forgive", "hold"] else ""


static func _lock(game) -> String:
	var c := str(_level(game, "ch4_hollow").get("lk_choice", ""))
	return c if c in ["barge", "mark"] else ""


static func _hesk(game) -> String:
	return Hesk.result(game) if game.get("story_flags") is Array else ""


static func _say(game, rt: Dictionary, speaker: String, line: String, seconds: float, color: Color) -> void:
	if rt.has("said"):
		(rt.said as Array).append([speaker, line])
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


static func _caelen(game, rt: Dictionary, line: String, for_him: String, seconds := 4.2) -> void:
	if _mute(game):
		_say(game, rt, "ILSE", for_him, seconds, ILSE_COL)
	else:
		_say(game, rt, "CAELEN", line, seconds, CAELEN_COL)


static func _banner(game, text: String, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("show_style_banner"):
		(n as Object).call("show_style_banner", text, color)


static func _shake(game, amount: float) -> void:
	var settings: Variant = game.get("settings")
	var scale := 0.4 if settings is Dictionary and bool((settings as Dictionary).get("reduced_motion", false)) else 1.0
	game.camera_shake = maxf(float(game.camera_shake), minf(amount, 0.12) * scale)


static func _place_player(game, at: Vector3) -> void:
	var pl: Variant = game.get("player")
	if pl is CharacterBody3D and is_instance_valid(pl):
		(pl as CharacterBody3D).global_position = at + Vector3.UP * 0.1
		(pl as CharacterBody3D).velocity = Vector3.ZERO


# =============================================================================
# Story beats
# =============================================================================

static func _enter(game, st: Dictionary, rt: Dictionary) -> void:
	st.house_seen = true
	game._sound_at("chime", ENTRY, 0.7)
	var body := "The north wing is the master's: a long gallery, then his study behind a door with the Key-and-Fork cut into the lock plate. At sunset the gallery smells of oil and beeswax. Tonight it smells of the fire, and the moon comes down through the roof."
	if _offer(game) == "name":
		body += " I've never been here. My hand went to the light switch before I found it."
	elif _offer(game) == "roll":
		body += " I grew up in this house. When the Cantor said a Guild master lived here, I knew whose door that was. Seven hundred years, I told myself, so it had to be somebody else."
	game._story_event("house_north", "THE MASTER'S WING", body, "THE MASTER'S WING")


static func _read_spines(game, st: Dictionary, rt: Dictionary) -> void:
	st.house_spines = true
	game._sound("page", 1.0, -17.0)
	game._story_event("house_spines", "THE MASTER'S BOOKCASE",
		"Ledgers, one for every year, each spine stamped with the Key-and-Fork. The newest are in a child's hand that gets steadier shelf by shelf. Stock lists. Wards cut. A recipe for a stew. The bookcase stands too close to the wall, as if it were put there to cover something.",
		"THE MASTER'S BOOKCASE  •  JOURNAL")


## Personal discovery #1 (optional), today only.
static func _read_marks(game, st: Dictionary, rt: Dictionary) -> void:
	st.house_marks = true
	game._sound_at("pickup", MARKS_USE + Vector3.UP, 0.8)
	var body := "The bookcase burned to nothing and left the wall behind it bare. Pencil lines climb the plaster, one a year, each with a date and a C. The lowest comes to my knee. The highest is a hand under my chin. Somebody measured me here every year until I was grown, then pushed a bookcase over it so I wouldn't see it on my way out."
	if _offer(game) == "name":
		body += " I don't remember standing here. My back fits the wall anyway."
	game._story_event("house_marks", "THE HEIGHT MARKS", body, "THE HEIGHT MARKS  •  JOURNAL")
	if not bool(rt.get("marks_said", false)):
		rt.marks_said = true
		_caelen(game, rt, "That's me. Every year. ...He kept count.",
			"He put his hand flat on the top line. It's his. They're all his.")


static func _door_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.house_door):
		return ""
	if not _yesterday(st):
		if use:
			game._message("THE DOOR BURNED TODAY  •  THE ROOF CAME DOWN IN ITS PLACE", 3.0)
		return "BEAMS FILL THE DOORWAY  •  NOT TODAY"
	if use:
		st.house_door = true
		game._sound_at("iron_release", DOOR_USE + Vector3(0, 1.2, -2.0), 1.0)
		var body := "The lock plate carries the Key-and-Fork. I had no key, so I cut one: a blank from my pocket, a file, my thumb on the wards. I didn't think about the shape. My hands knew this lock. They'd cut it before."
		match _lock(game):
			"mark":
				body += " I filed this sign off the Great Lock so it couldn't call me home. It turns out home was a lock I could open."
			"barge":
				body += " I left this sign on the Great Lock. Maybe some part of me knew where it led."
		game._story_event("house_door", "THE STUDY DOOR", body, "THE STUDY DOOR OPENS")
		_caelen(game, rt, "First try. ...Of course first try.",
			"He cut the key without looking. Like signing his name.")
		_sync(st, rt)
	return "[ E ] CUT A KEY FOR THE STUDY DOOR"


static func _clock_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if not _yesterday(st):
		if use:
			game._message("THE CASE BURNED TODAY  •  THE HANDS HAVE RUN TOGETHER", 3.0)
		return "THE CLOCK IS MELTED  •  NOT TODAY"
	if bool(st.house_done):
		return "THE CLOCK RUNS" if str(st.house_choice) == "keep" else "THE CLOCK HAS NO ESCAPEMENT"
	if bool(st.house_clock):
		return "THE CLOCK RUNS  •  KEEP OR BURN BESIDE IT"
	if not bool(st.get("workshop_done", false)):
		return "THE CLOCK HAS NO ESCAPEMENT"
	if not bool(st.get("garden_done", false)):
		return "THE CLOCK NEEDS WINDING  •  NO KEY"
	if use:
		_wind_clock(game, st, rt)
	return "[ E ] FIT THE ESCAPEMENT  •  WIND THE CLOCK"


static func _wind_clock(game, st: Dictionary, rt: Dictionary) -> void:
	st.house_clock = true
	game._sound_at("bell", CLOCK + Vector3.UP * 2.5, 0.8)
	_shake(game, 0.05)
	game._story_event("house_clock", "THE HOUSE CLOCK",
		"The brass escapement dropped into the movement like it had only stepped out. The living key turned itself the last half turn. The clock took a breath and ticked, and the whole evening moved: dust in the light, the curtain, the old man at the desk, who looked up from his ledger and saw me.",
		"THE HOUSE CLOCK RUNS")
	_say(game, rt, "MASTER VARROW", "You're late. Your hands are black. ...You're taller.", 4.4, MASTER_COL)
	if _mute(game):
		_say(game, rt, "MASTER VARROW", "Don't sign at me, I know. Let me look at you.", 3.8, MASTER_COL)
	if bool(st.house_roll):
		# The box was already opened today; do not send the player back to it.
		_say(game, rt, "MASTER VARROW", "I'd have told you about the wall behind the tapestry. Then the fire came and saved me the trouble.", 5.0, MASTER_COL)
	else:
		_say(game, rt, "MASTER VARROW", "There's a box in the wall behind the tapestry. It's there tomorrow. Today, I mean. Look in it today.", 5.0, MASTER_COL)
	_sync(st, rt)


static func _master_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if not _yesterday(st):
		return "ASH WHERE THE DESK STOOD"
	if str(st.house_choice) == "burn":
		return "AN EMPTY CHAIR"
	if not bool(st.house_clock):
		return "HE DOESN'T MOVE  •  THE EVENING IS STOPPED"
	if use:
		var i := int(st.house_master)
		st.house_master = i + 1
		_say(game, rt, "MASTER VARROW", MASTER_LINES[i % MASTER_LINES.size()], 5.4, MASTER_COL)
		if i == 0:
			match _tide(game):
				"keep":
					_say(game, rt, "MASTER VARROW", "Merrow kept the deep. I copied their drum and never once went down to thank them.", 4.6, MASTER_COL)
				"rise":
					_say(game, rt, "MASTER VARROW", "Merrow rose. I heard it from here. Seven hundred years and they came up singing.", 4.6, MASTER_COL)
			match _crown(game):
				"remember":
					_say(game, rt, "MASTER VARROW", "And you wrote a district's names in the rain. Good lad.", 3.8, MASTER_COL)
				"forgive":
					_say(game, rt, "MASTER VARROW", "And you broke a crown and let them go unwritten. Brave. Cold.", 3.8, MASTER_COL)
				"hold":
					_say(game, rt, "MASTER VARROW", "And you kept a crown of names. Careful. I kept one too.", 3.8, MASTER_COL)
	return "[ E ] SIGN TO THE MASTER" if _mute(game) else "[ E ] SPEAK WITH THE MASTER"


## Personal discovery #2 (required), today only.
static func _open_box(game, st: Dictionary, rt: Dictionary) -> void:
	var first := not bool(st.house_roll)
	st.house_roll = true
	game._sound_at("iron_release", BOX_USE + Vector3(0, 1.0, -1.4), 0.9)
	var body := "The tapestry burned away and showed an iron strongbox in the wall, warm to the touch. Inside, one page of the King's Roll, the cliff page, the year I was nine. Ninth line: CAELEN, FOUNDLING, KEPT AT THE HOUSE OF YESTERDAY. Struck through. Over it, in the hand from the drum: ANSEL VARROW, MASTER. He didn't write himself onto a list he never had to be on. He wrote himself over me. And I was never a foundling. I had a mother and a father. He must have told the Register I had neither, so nobody would go and knock on their door."
	if _offer(game) == "roll":
		body += " That's the name I saw under the Roll in Merrow. Now I know whose place it took."
	elif _offer(game) == "name":
		body += " The Cathedral took my memory of this house to make room for my name. It couldn't take the page."
	var hesk := _hesk(game)
	if hesk == Hesk.PUBLIC:
		body += " A newer slip is tucked behind the page: PIP HESK. Already struck by the Register's board. Out loud, where it belongs."
	elif hesk == Hesk.PRIVATE:
		body += " A newer slip is tucked behind the page, in a hand only Merrow reads. I left it that way."
	body += " Under the page, a pilgrim's ticket on the Iron Line, made out for one passage north, in his name."
	game._story_event("house_roll", "THE ROLL PAGE", body, "THE ROLL PAGE  •  JOURNAL")
	if first:
		_caelen(game, rt, "He took my place. He was supposed to come for me and he went instead.",
			"He's holding the page in both hands. The old man put his own name over Caelen's. He went instead.")
	_sync(st, rt)


static func _choice_prompt(game, st: Dictionary, rt: Dictionary, choice: String, use: bool) -> String:
	if bool(st.house_done):
		return ""
	if not _yesterday(st):
		return "ONLY ASH TODAY  •  FACE HIM YESTERDAY"
	if not bool(st.house_clock):
		return "THE CLOCK IS STOPPED"
	if not bool(st.house_roll):
		return "LOOK IN THE BOX FIRST  •  TODAY"
	var label := "KEEP THE HOUSE  •  LEAVE THE CLOCK RUNNING" if choice == "keep" else "LET IT BURN  •  TAKE THE ESCAPEMENT"
	if use:
		if str(rt.pending) == choice and float(rt.time) - float(rt.pending_t) <= CONFIRM_TIME:
			_complete(game, st, rt, choice)
			return ""
		rt.pending = choice
		rt.pending_t = float(rt.time)
		game._message("PRESS AGAIN TO " + label.split("  •  ")[0], CONFIRM_TIME)
	if str(rt.pending) == choice:
		return "[ E ] CONFIRM  •  " + label
	return "[ E ] " + label


static func _complete(game, st: Dictionary, rt: Dictionary, choice: String) -> void:
	st.house_choice = choice
	st.house_done = true
	rt.pending = ""
	var body := ""
	if choice == "keep":
		game._sound_at("chime", CLOCK + Vector3.UP * 2.0, 0.9)
		body = "I left the clock running. He'll sit at that desk every evening and pretend to be cross with me, and every evening I'm late. The house keeps all of it: the height marks, the stew, the boy with black hands. I can come back. I can't carry it out."
		if _offer(game) == "name":
			body += " When I step through the gate the house goes out of my head again. Inside, I remember everything. That will have to be enough."
		body += " His name stays over mine on the page. It was his to give. The Hollow still thinks it's owed him."
		_say(game, rt, "MASTER VARROW", "Then I'll put the kettle on. I always do.", 3.8, MASTER_COL)
		_caelen(game, rt, "I'll be late.", "He says he'll be late. The old man laughed.")
	else:
		game._sound_at("iron_release", CLOCK + Vector3.UP * 2.0, 0.8)
		_shake(game, 0.1)
		body = "I took the escapement out. The tick stopped. The light went red at the edges of the evening and the smell of smoke came in under the door: today, arriving. He closed his ledger, stood up, and took my hands in both of his. Then the fire that came this morning reached yesterday, and he went into it like a man going home late."
		body += " The page in my pocket burned without burning me. No line for him. No line for me."
		if _offer(game) == "name":
			body += " And the house came back. All of it, all at once, kneeling on the floor of a room that isn't there any more: the stew, the height marks, his voice saying again, again. I know where I learned to cut a key."
		body += " The escapement is in my pocket, still warm, still trying to tick."
		_say(game, rt, "MASTER VARROW", "Good. It was a long evening. ...Go on.", 3.8, MASTER_COL)
		_caelen(game, rt, "Thank you. ...For all of them.", "He's thanking him. For every evening.")
	match _crown(game):
		"hold":
			body += " I carry a crown of names. Tonight I know what it costs to be the one who holds them."
		"remember":
			body += " I'll put his name on a board somewhere it can rain on."
	game._story_event("house_" + choice, "THE HOUSE OF YESTERDAY", body, "")
	game._sound_at("iron_whistle", CLOCK + Vector3(7,3,-3))
	_pilgrimage(game, choice)
	_banner(game, "THE HOUSE KEEPS" if choice == "keep" else "THE HOUSE BURNS", SUN if choice == "keep" else EMBER)
	game._message("THE HOUSE IS SETTLED  •  A WHISTLE ON THE CLIFF ROAD", 5.0)
	_sync(st, rt)


## The thread toward the Iron Pilgrimage. Story only: no transition.
static func _pilgrimage(game, choice: String) -> void:
	var body := "His ticket was for the Iron Line: one passage north, across the frozen wastes, to wherever the Hollow rose this time. He was going to ride it the morning the fire came. A train whistle sounded on the cliff road below the estate, long and low as a cathedral organ. The pilgrim train stops here at moonrise. It's stopping tonight."
	if choice == "keep":
		body += " Every clock aboard will run his evening's time. If I need him, I'll know which one to listen to."
	else:
		body += " The conductor will want a ticket and a working regulator. I have his ticket and his escapement."
	game._story_event("house_pilgrimage", "THE IRON PILGRIMAGE", body, "THE IRON PILGRIMAGE  •  JOURNAL")


# =============================================================================
# Runtime visuals
# =============================================================================

static func _enable(n: Variant, on: bool) -> void:
	if not (n is Node3D) or not is_instance_valid(n):
		return
	(n as Node3D).visible = on
	var stack: Array = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = not on


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var y := _yesterday(st)
	var door: Variant = rt.get("door")
	if door is Node3D and is_instance_valid(door):
		_enable(door, y and not bool(st.house_door))
	var door_open: Variant = rt.get("door_open")
	if door_open is Node3D and is_instance_valid(door_open):
		(door_open as Node3D).visible = y and bool(st.house_door)
	var master: Variant = rt.get("master")
	if master is Node3D and is_instance_valid(master):
		(master as Node3D).visible = y and str(st.house_choice) != "burn"
	var glow: Variant = rt.get("clock_glow")
	if glow is OmniLight3D and is_instance_valid(glow):
		(glow as OmniLight3D).visible = y and bool(st.house_clock) and str(st.house_choice) != "burn"


# =============================================================================
# Geometry
# =============================================================================

static func _mat(color: Color, glow := 0.0, alpha := 1.0, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(color, alpha)
	mt.roughness = rough
	mt.metallic = metal
	if glow > 0.0:
		mt.emission_enabled = true
		mt.emission = color
		mt.emission_energy_multiplier = glow
	if alpha < 1.0:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mt


## What the fire brought down: a heap of ash, with charred timbers lying across
## it and a few still glowing. It blocks exactly what its plain box blocked.
static func _fallen(body: Node3D, size: Vector3, m: Dictionary, timbers: int, share: float) -> void:
	var visual: MeshInstance3D
	for part in body.get_children():
		if part is MeshInstance3D:
			visual = part
	var high := size.y * share
	visual.mesh = L.Vessels.heap(Vector3(size.x, high, size.z), timbers)
	visual.position.y = (high - size.y) * .5
	var rng := RandomNumberGenerator.new()
	rng.seed = timbers * 31
	var along := size.x >= size.z
	var thick := clampf(size.y * .13, .07, .22)
	for i in timbers:
		var t := (i + .5) / timbers - .5
		var run := (size.x if along else size.z) * rng.randf_range(.42, .66)
		var tilt := asin(clampf((size.y - thick * 2.0) * rng.randf_range(.1, .8) / run, -.8, .8)) * (1.0 if i % 2 == 0 else -1.0)
		var timber := MeshInstance3D.new()
		timber.name = "fallen_timber"
		timber.mesh = Budget.box("fallen_timber", Vector3(run, thick, thick * 1.2))
		timber.material_override = m.charred
		timber.basis = Basis(Vector3.UP, rng.randf_range(-.35, .35) + (0.0 if along else PI * .5)) * Basis(Vector3.BACK, tilt)
		var spare := Vector2(size.x, size.z) - Vector2(run if along else thick, thick if along else run) * Vector2(.95, .95)
		timber.position = Vector3(rng.randf_range(-.4, .4) * spare.x, 0, t * spare.y) if along else Vector3(t * spare.x, 0, rng.randf_range(-.4, .4) * spare.y)
		timber.position.y = high - size.y * .5 - high * .3 + absf(sin(tilt)) * run * .25
		body.add_child(timber)
		if i % 4 == 1 and size.y > .6:
			var ember := MeshInstance3D.new()
			ember.name = "ember_crack"
			ember.mesh = Budget.box("ember_crack", Vector3(run * .3, thick * .25, thick * 1.24))
			ember.material_override = m.ember
			ember.transform = timber.transform.translated_local(Vector3(run * .2, -thick * .2, 0))
			body.add_child(ember)


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats if game != null and game.get("mats") is Dictionary else {}
	var charred: StandardMaterial3D = gm.timber.duplicate()
	charred.albedo_color = Color("5a4438")
	charred.roughness = 1.0
	var cinder: StandardMaterial3D = gm.basalt.duplicate()
	cinder.albedo_color = Color("a09890")
	cinder.roughness = 1.0
	return {
		"floor": gm.floor,
		"plaster": gm.stone,
		"char": gm.basalt,
		"wood": gm.timber,
		"burnt": _mat(Color("2a1d16"), 0.0, 1.0, 0.0, 1.0),
		"charred": charred,
		"ember": _mat(EMBER, 1.6),
		"ash": _mat(Color("4a4642"), 0.0, 1.0, 0.0, 1.0),
		"cinder": cinder,
		"brass": gm.get("brass", _mat(BRASS, 0.0, 1.0, 0.8, 0.3)),
		"iron": gm.get("iron", _mat(Color("8f9aa3"), 0.0, 1.0, 0.7, 0.4)),
		"sun_pane": _mat(SUN, 2.0, 0.85),
		"moon_pane": _mat(MOON, 1.2, 0.5),
		"cloth": _mat(Color("39566e")),
		"skin": _mat(Color("d8b89a")),
		"coat": _mat(Color("3a2f45")),
		"pencil": _mat(Color("e8e0d0"), 0.4),
	}


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 48) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.rotation.y = rot_y
	lb.font_size = size
	lb.pixel_size = 0.006
	lb.modulate = color
	lb.outline_size = 8
	parent.add_child(lb)
	return lb


static func _omni(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = color
	lt.light_energy = energy
	lt.omni_range = reach
	parent.add_child(lt)
	return lt


static func _wall(parent: Node3D, rt: Dictionary, n: String, pos: Vector3, size: Vector3) -> void:
	var w := L.box(parent, n, pos, size, rt.mats.plaster)
	for c in w.get_children():
		if c is MeshInstance3D:
			(rt.walls as Array).append(c)


static func _box_of(parent: Node3D, n: String, b: AABB, mat: Material, solid := true) -> Node3D:
	return L.box(parent, n, b.get_center(), b.size, mat, solid)


static func _build_shell(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	L.slab(root, "house_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, Z_MAX - Z_MIN), 0.0, m.floor, 0.6)
	for side: float in [-1.0, 1.0]:
		_wall(root, rt, "side_wall", Vector3(side * 13.7, WALL_H * 0.5, (Z_MIN + Z_MAX) * 0.5), Vector3(0.6, WALL_H, Z_MAX - Z_MIN))
		var sw := X_MAX - DOOR_HALF
		_wall(root, rt, "south_wall", Vector3(side * (DOOR_HALF + sw * 0.5), WALL_H * 0.5, -16.3), Vector3(sw, WALL_H, 0.6))
		var pw := 13.4 - STUDY_DOOR
		_wall(root, rt, "study_wall", Vector3(side * (STUDY_DOOR + pw * 0.5), WALL_H * 0.5, STUDY_Z), Vector3(pw, WALL_H, 0.5))
	_wall(root, rt, "north_wall", Vector3(0, WALL_H * 0.5, -47.7), Vector3(28.0, WALL_H, 0.6))
	_wall(root, rt, "south_lintel", Vector3(0, (DOOR_H + WALL_H) * 0.5, -16.3), Vector3(DOOR_HALF * 2.0, WALL_H - DOOR_H, 0.6))
	_wall(root, rt, "study_lintel", Vector3(0, (4.0 + WALL_H) * 0.5, STUDY_Z), Vector3(STUDY_DOOR * 2.0, WALL_H - 4.0, 0.5))
	# The House clock stands in both eras: tall case on the north wall.
	L.box(root, "clock_case", CLOCK + Vector3(0, 1.8, 0), Vector3(1.4, 3.6, 0.7), m.wood)
	L.box(root, "clock_face", CLOCK + Vector3(0, 3.0, 0.36), Vector3(1.0, 1.0, 0.04), m.brass, false)
	var pend := Node3D.new()
	pend.name = "pendulum"
	pend.position = CLOCK + Vector3(0, 2.4, 0.38)
	root.add_child(pend)
	L.box(pend, "rod", Vector3(0, -0.6, 0), Vector3(0.04, 1.2, 0.02), m.brass, false)
	L.cylinder(pend, "bob", Vector3(0, -1.2, 0), 0.14, 0.04, m.brass, false, 12).rotation.x = PI / 2
	rt.pendulum = pend
	L.box(root, "study_head", Vector3(0, 4.12, STUDY_Z + 0.3), Vector3(4.6, 0.24, 0.22), m.wood, false)
	L.box(root, "door_jamb_w", Vector3(-STUDY_DOOR - 0.1, 2.0, STUDY_Z + 0.3), Vector3(0.2, 4.0, 0.12), m.wood, false)
	L.box(root, "door_jamb_e", Vector3(STUDY_DOOR + 0.1, 2.0, STUDY_Z + 0.3), Vector3(0.2, 4.0, 0.12), m.wood, false)


static func _build_yesterday(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	L.box(root, "roof", Vector3(0, WALL_H + 0.2, -32.0), Vector3(28.0, 0.4, 32.0), m.wood)
	for i in 4:
		L.box(root, "sunset_window", Vector3(-13.37, 3.4, -20.5 - i * 6.0), Vector3(0.04, 2.6, 1.6), m.sun_pane, false)
		_omni(root, Vector3(-11.0, 3.4, -20.5 - i * 6.0), SUN, 1.6, 9.0)
	_omni(root, Vector3(0, 4.0, -43.0), SUN, 1.4, 11.0)
	_box_of(root, "bookcase", BOOKCASE_BOX, m.wood)
	for r in 4:
		L.box(root, "ledgers", Vector3(12.38, 0.5 + r * 0.75, -30.0), Vector3(0.05, 0.4, 3.6), m.cloth, false)
	rt.door = _box_of(root, "study_door", DOOR_BOX, m.wood)
	for side: float in [-1.0, 1.0]:
		for row: float in [-1.0, 1.0]:
			var panel := Vector3(side * 0.92, row * 0.94, 0.32)
			L.box(rt.door, "rebate", panel, Vector3(1.55, 1.6, 0.06), m.burnt, false)
			L.box(rt.door, "panel", panel + Vector3.BACK * 0.05, Vector3(1.42, 1.47, 0.06), m.wood, false)
		L.box(rt.door, "hinge", Vector3(-1.58, side * 1.4, 0.43), Vector3(0.88, 0.14, 0.08), m.brass, false)
		L.cylinder(rt.door, "pin", Vector3(-1.98, side * 1.4, 0.43), 0.08, 0.35, m.brass, false, 8)
	var plate := L.box(rt.door, "lock_plate", Vector3(0, -0.32, 0.36), Vector3(0.52, 0.68, 0.14), m.brass, false)
	L.cylinder(plate, "keyhole", Vector3(0, 0.08, 0.08), 0.09, 0.03, m.burnt, false, 12).rotation.x = PI / 2
	L.box(plate, "slot", Vector3(0, -0.07, 0.08), Vector3(0.09, 0.24, 0.025), m.burnt, false)
	var open := L.box(root, "study_door_open", Vector3(-STUDY_DOOR + 0.15, 2.0, -36.2), Vector3(0.12, 4.0, 3.6), m.wood, false)
	rt.door_open = open
	L.box(root, "tapestry", BOX_USE + Vector3(0, 2.0, -1.65), Vector3(2.6, 2.8, 0.06), preload("res://scripts/chapters/iron_dressing.gd").weave(0, Vector2(1.3, 1.4), "35506a", "4a2329"), false)
	L.box(root, "desk", MASTER + Vector3(0, 0.4, 1.8), Vector3(2.6, 0.8, 1.1), m.wood)
	var master := Node3D.new()
	master.name = "master_varrow"
	master.position = MASTER
	root.add_child(master)
	L.cylinder(master, "coat", Vector3(0, 0.75, 0), 0.32, 1.5, m.coat, false, 10)
	L.cylinder(master, "head", Vector3(0, 1.72, 0), 0.17, 0.32, m.skin, false, 10)
	preload("res://scripts/cast.gd").swap(master, "master_varrow", 1.92)
	rt.master = master
	rt.clock_glow = _omni(root, CLOCK + Vector3(0, 3.0, 1.0), BRASS, 1.2, 4.0)
	var title := _label(root, CLOCK + Vector3(0, 3.78, 0.4), 0.0, "THE HOUSE CLOCK", BRASS)
	preload("res://scripts/signs.gd").board(title, 0.0, m, {"mat": m.burnt, "glow": true})


static func _build_today(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	for i in 7:
		L.box(root, "burnt_rafter", Vector3(0, WALL_H + 0.1, -18.5 - i * 4.5), Vector3(27.0, 0.3, 0.3), m.charred, false)
	for i in 4:
		L.box(root, "broken_window", Vector3(-13.37, 3.4, -20.5 - i * 6.0), Vector3(0.04, 2.6, 1.6), m.moon_pane, false)
	_omni(root, Vector3(0, 6.0, -26.0), MOON, 2.6, 17.0)
	_omni(root, Vector3(0, 6.0, -43.0), MOON, 2.0, 13.0)
	_omni(root, Vector3(-1.0, 3.1, -38.0), EMBER, 0.8, 4.0)
	# Beams in the study doorway, a fallen rafter in the gallery, rubble.
	_fallen(_box_of(root, "doorway_beams", BEAMS_BOX, m.cinder), BEAMS_BOX.size, m, 14, .68)
	_fallen(_box_of(root, "fallen_rafter", RAFTER_BOX, m.cinder), RAFTER_BOX.size, m, 4, .5)
	_fallen(_box_of(root, "study_rubble", RUBBLE_BOX, m.cinder), RUBBLE_BOX.size, m, 11, .7)
	_fallen(L.box(root, "ash_desk", MASTER + Vector3(0, 0.15, 1.8), Vector3(2.4, 0.3, 1.0), m.cinder, false), Vector3(2.4, .3, 1.0), m, 5, .8)
	# Height marks on the bare wall where the bookcase burned.
	for i in 10:
		var y := 0.55 + i * 0.12
		L.box(root, "height_mark", Vector3(13.38, y, -30.0), Vector3(0.02, 0.02, 0.5), m.pencil, false)
	_label(root, Vector3(13.37, 1.83, -30.0), -PI * 0.5, "C.", Color("e8e0d0"), 40)
	# The strongbox the fire uncovered.
	var sb := L.box(root, "strongbox", BOX_USE + Vector3(0, 1.0, -1.55), Vector3(1.0, 0.8, 0.5), m.iron, false)
	L.box(sb, "box_lock", Vector3(0, 0, 0.26), Vector3(0.2, 0.2, 0.03), m.brass, false)


static func _dress_rooms(root: Node3D, rt: Dictionary, gm: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var past: Node3D = rt.yest
	var ash: Node3D = rt.today
	var gold := _mat(BRASS, .65)
	# Retain the iron skeleton after the roof burns away.
	for z in [-18.,-23.,-28.,-33.,-38.,-42.,-46.]:
		L.box(root,"tie",Vector3(0,6.45,z),Vector3(26.8,.32,.24),gm.iron,false)
		for side: int in [-1,1]:
			L.box(root,"knee",Vector3(side*11.88,5.41,z),Vector3(3.9,.22,.23),gm.brass,false).rotation.z = -side*.69
			L.box(root,"rib",Vector3(side*13.26,3.42,z),Vector3(.25,6.84,.31),gm.iron,false)
			L.box(past,"ceiling_rail",Vector3(side*5.,6.72,z),Vector3(.23,.22,3.92),gm.brass,false)
			L.box(ash,"snapped_beam",Vector3(side*8.,6.1,z),Vector3(4.,.19,.22),m.charred,false).rotation.z = side*.26
	for side: int in [-1,1]:
		L.box(root,"skirting",Vector3(side*13.32,.19,-32),Vector3(.15,.38,30.5),gm.copper,false)
		L.box(root,"rail",Vector3(side*13.32,2,-32),Vector3(.15,.1,30.5),gm.brass,false)
		L.box(past,"carpet_braid",Vector3(side*1.36,.027,-27.2),Vector3(.061,.012,20.9),gold,false)
		for x in [1.24,4.52,7.,10.85,12.8]:
			L.box(root,"panelling",Vector3(side*x,3.25,-47.26),Vector3(.23,6.5,.24),gm.timber,false)
			L.box(root,"fillet",Vector3(side*x,3.25,-47.12),Vector3(.041,6.5,.051),gm.brass,false)
		for y in [.45,2.6,5.22]:
			L.box(root,"shelf",Vector3(side*7.,y,-47.3),Vector3(12.5,.17,.2),gm.timber,false)
		# The two decisions have physical stations, visible from the doorway.
		var plate := Vector3(2.8*side,1.45,-46.86)
		L.box(past,"tablet",plate,Vector3(1.74,2.6,.28),gm.timber,false)
		L.box(past,"enamel",plate+Vector3.BACK*.16,Vector3(1.49,2.41,.08),m.cloth if side<0 else m.burnt,false)
		_label(past,plate+Vector3(0,.43,.23),0,"KEEP" if side<0 else "BURN",BRASS if side<0 else EMBER,44)
		L.cylinder(past,"release",plate+Vector3(0,-.29,.28),.21,.18,gold if side<0 else m.ember,false,16).rotation.x=PI/2
		for z in [-21.,-31.]:
			var pos := Vector3(5*side,4.2,z)
			L.cylinder(past,"chain",pos+Vector3.UP*1.32,.028,2.64,gm.iron,false,6)
			L.cylinder(past,"lantern",pos,.26,.73,m.sun_pane,false,8)
			for y in [-.4,.4]:
				L.cylinder(past,"cap",pos+Vector3.UP*y,.36,.12,gm.copper,false,8)
			_omni(past,pos,SUN,1.35,7.5)
			# The same lantern where it fell: two caps, its chain, glass still hot at the edges.
			var fell := Vector3(pos.x,0,z)
			L.cylinder(ash,"fallen_cap",fell+Vector3(.1,.07,.05),.34,.11,gm.copper,false,8).rotation = Vector3(.1,z,.06)
			L.cylinder(ash,"fallen_cap",fell+Vector3(-.42,.2,-.2),.34,.11,gm.copper,false,8).rotation = Vector3(.3,z,1.05)
			L.cylinder(ash,"fallen_chain",fell+Vector3(.75,.03,.3),.026,1.3,gm.iron,false,6).rotation = Vector3(0,z,PI/2)
			for shard in 6:
				var way := Vector3.RIGHT.rotated(Vector3.UP,shard*1.13+z)*(.3+.09*(shard%3))
				L.box(ash,"glass",fell+way+Vector3.UP*.025,Vector3(.15,.015,.06+.02*(shard%2)),m.ember if shard%3==0 else m.burnt,false).rotation = Vector3(.12,shard*2.1,.1)
	const Iron = preload("res://scripts/chapters/iron_dressing.gd")
	L.box(past,"runner",Vector3(0,.01,-27.2),Vector3(3,.02,20.9),Iron.weave(0,Vector2(1.5,10.45),"274552","3b1d22"),false)
	# What the fire left of it, in two lengths.
	var singed := Iron.weave(0,Vector2(1.5,10.45),"1d2a30","1f1416","5c4c35")
	L.box(ash,"runner",Vector3(0,.01,-20.4),Vector3(3,.02,6.4),singed,false)
	L.box(ash,"runner",Vector3(.1,.011,-31.4),Vector3(2.9,.02,4.2),singed,false).rotation.y=.05
	# The clock carries the same hour divisions as the gate above the drive.
	var face := CLOCK + Vector3(0,3,.40)
	L.cylinder(root,"dial",face,.485,.04,m.burnt,false,32).rotation.x=PI/2
	for i in 12:
		var a := TAU*i/12.
		L.box(root,"hour_tick",face+Vector3(.4*sin(a),.4*cos(a),.03),Vector3(.033,.105,.02),gold,false).rotation.z=-a
	for side: int in [-1,1]:
		L.box(root,"hand",face+Vector3(.117*side,.11,.052),Vector3(.034,.37,.021),gold,false).rotation.z=-.81*side
		L.cylinder(root,"pillar",CLOCK+Vector3(.61*side,1.83,.36),.065,3.58,gm.brass,false,8)
	# Books, a half-written letter, and Varrow's brass reading glasses.
	for i in 22:
		for j in 4:
			var cover: Material = [gm.timber,m.cloth,gm.copper,m.burnt][(i+j*3)%4]
			L.box(past,"ledger",Vector3(12.32,.49+j*.75,-31.83+i*.172),Vector3(.09,.53-(i%4)*.04,.144),cover,false)
			L.box(past,"date",Vector3(12.26,.55+j*.75,-31.83+i*.172),Vector3(.035,.033,.134),gm.brass,false)
	L.box(past,"letter",MASTER+Vector3(0,.815,1.83),Vector3(.62,.024,.41),m.skin,false).rotation.y=.18
	# The plain figure needs these; the painting has its own.
	if not preload("res://scripts/cast.gd").has("master_varrow"):
		for side: int in [-1,1]:
			L.cylinder(rt.master,"glass",Vector3(.08*side,1.74,.157),.064,.042,gm.brass,false,12).rotation.x=PI/2
			L.cylinder(rt.master,"lens",Vector3(.08*side,1.74,.182),.048,.015,m.burnt,false,12).rotation.x=PI/2
			L.cylinder(rt.master,"arm",Vector3(.337*side,1.24,.19),.112,.66,m.coat,false,10).rotation.x=-.65
			L.cylinder(rt.master,"hand",Vector3(.337*side,.99,.409),.085,.13,m.skin,false,8)
		L.cylinder(rt.master,"collar",Vector3(0,1.51,0),.277,.134,gm.timber,false,12)
		L.cylinder(rt.master,"hair",Vector3(0,1.88,-.025),.195,.112,m.ash,false,12)
