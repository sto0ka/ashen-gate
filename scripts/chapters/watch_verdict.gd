extends RefCounted

## CHAPTER XV — THE CITY THAT WATCHES: the Verdict Hall, north finale of ch15_watch.
##
## Caelen comes up the optic lift from the Fleshworks into a City under martial
## law: gates shut, curfew at the bell, and every twenty-four seconds the sweep
## walks. Tonight the Watch House sits in judgement on the last sweep. In its
## dock is Orla Dace, lamplighter of the west ward, and her nephew Joss, who is
## fourteen and only held the ladder. Their sentence is transportation north at
## dawn with the Black Expedition.
##
## This module owns:
##   arrival(game, st) — journal and dialogue for the moment Caelen first steps
##       out of the optic lift into the City. No geometry. The parent calls it
##       once at city spawn; repeat calls do nothing.
##   The Verdict Hall — x -16..16, z -54..-16, floor at y 0, its own floor,
##       walls and roof. The only way in is the south doorway on z -16,
##       x -3.5..3.5, open to y 5. The parent gates that doorway on
##       st.ward_done (west, the Lamplighters' Ward: the neighbours' witness
##       list) and st.arsenal_done (east, the Curfew Arsenal: the Watch's
##       command seal), and owns travel and checkpoints. Nothing here draws
##       outside the footprint.
##
## The parent drives the curfew: st.watch_phase, 0..1 over a 24 s cycle, the
## last quarter (>= 0.75) being the sweep. This module only reads it; without
## it, it keeps its own 24 s clock. While the sweep light is on the dock the
## prisoners will not speak.
##
## THE STORY. Hear the dock, hear the Magistrate (Assessor Rusk, now Magistrate
## of the Sweep), then choose. Caelen holds both the ward's list and the
## Watch's seal; the guards obey the seal, so nobody can take the choice off him.
##   WITNESS — lay the forty-two names before the bench. The old charter puts
##             an accused with forty sworn neighbours before her own ward, not
##             the sweep. Orla and Joss go home. Caelen gives the seal back:
##             the Watch and the curfew stand, but every sweep now answers to
##             the ward it walks in. Every name on the list goes into the
##             Watch's ledger. The neighbours chose to be seen.
##   SEAL    — stamp the Order of Stand-Down with the Watch's own seal and burn
##             the list in the court lamp. Martial law ends at dawn, the dock
##             opens, no neighbour is ever written down. One man with a stolen
##             seal unmade a City's law, the way Varrow signed what wasn't his,
##             and the gates open on whatever is out there.
## Either way the Black Expedition marches north at dawn (story only: XVI), and
## Caelen returns by the optic lift (z 36, parent space).
##
## Sets st.verdict_done = true and st.verdict_choice = "witness" | "seal".
## Respects ch14_flesh.core_choice (blind: the eyes are dead, Rusk has Caelen's
## face, posters say THE NOTCHER; key: the eyes see everyone but him),
## ch12_house.house_choice, mute Caelen (ch5_orchard.heart_choice "caelen":
## Ilse speaks for him) and the Hesk record (Mara named only if public). State
## is JSON-safe, prefixed verdict_, read with defaults; runtime refs live in the
## build root's metadata.

const Cast := preload("res://scripts/cast.gd")
const L = preload("res://scripts/level_builder.gd")
const Locks = preload("res://scripts/locks.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Twice = preload("res://scripts/chapters/asked_twice.gd")

const CHAPTER := "ch15_watch"
const META_KEY := &"watch_verdict"

const X_MIN := -16.0
const X_MAX := 16.0
const Z_MIN := -54.0
const Z_MAX := -16.0
const WALL_H := 10.0
const DOOR_HALF := 3.5
const DOOR_H := 5.0

const ENTRY := Vector3(0.0, 0.0, -17.5)
const AISLE := Vector3(0.0, 0.0, -30.0)
const OPTIC_LIFT := Vector3(0.0, 0.0, 36.0)
const DOCK_BOX := AABB(Vector3(-14.8, 0.0, -36.0), Vector3(5.2, 3.2, 8.0))
const DOCK_USE := Vector3(-8.5, 0.0, -32.0)
const PRESS_BOX := AABB(Vector3(10.6, 0.0, -35.0), Vector3(4.0, 2.4, 5.0))
const PRESS_USE := Vector3(9.4, 0.0, -32.5)
const DAIS_BOX := AABB(Vector3(-9.0, 0.0, -53.6), Vector3(18.0, 1.4, 8.6))
const RUSK := Vector3(0.0, 1.95, -48.4)
const RUSK_USE := Vector3(0.0, 0.0, -42.3)
const STAND_BOX := AABB(Vector3(-7.4, 0.0, -44.2), Vector3(1.8, 1.1, 1.8))
const WITNESS_USE := Vector3(-4.9, 0.0, -41.2)
const LANTERN := Vector3(0.0, 8.0, -32.0)
const REACH := 1.4
const CONFIRM_TIME := 4.0
const SWEEP := 0.75
const PERIOD := 24.0
const PHASE_KEY := "watch_phase"
const CHOICES := ["witness", "seal"]

const SOOT := Color("2a2a30")
const LAMP := Color("ffc870")
const BRASS := Color("d9b06c")
const IRIS := Color("7fd0ff")
const SWEEP_COL := Color("ff6a4a")
const WATCH_COL := Color("9fb4d8")
const ORLA_COL := Color("f2c79a")
const JOSS_COL := Color("cfe6a8")
const HESK_COL := Color("e6c0d0")
const CRIER_COL := Color("c9c2b0")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"verdict_arrived": false,
		"verdict_seen": false,
		"verdict_dock": false,
		"verdict_rusk": false,
		"verdict_done": false,
		"verdict_choice": "",
		"verdict_core": "",
		"verdict_house": "",
	}


## Journal and dialogue for stepping out of the optic lift into the City.
## Call once at city spawn; repeats are no-ops.
static func arrival(game, st: Dictionary) -> void:
	_defaults(st)
	if bool(st.verdict_arrived):
		return
	st.verdict_arrived = true
	st.verdict_core = _core(game, st)
	st.verdict_house = _house(game, st)
	var rt := runtime(game)
	var body := ""
	if _blind(st):
		body = "The optic lift still runs, if you crank it. The cable it climbs is dead now, grey as old rope, and I went up through the root of the Hollow in the dark a hand-turn at a time, counting. At the top the cage opened into a lamp-room under the City wall. Every lamp in the street was lit and not one of them had an eye in it any more. Soldiers instead, two to a corner, lanterns on poles. There's a broadsheet pasted on the lamp-room door: WANTED BY THE WATCH, THE NOTCHER. The drawing isn't bad."
	else:
		body = "The optic lift rides the cable, and the cable is alive. I came up through the root of the Hollow inside a column of light, the nerve beside me humming with everything the City sees. At the top the cage opened into a lamp-room under the City wall. Every lamp-post in the street has an eye in it. A woman crossed to her door and every eye turned with her. None of them turned for me. I stood under a lamp in the middle of the street and the City looked straight through me."
	body += " A bell rang the curfew and every shutter came down at once. This is the City That Watches. Gates shut since the Hollow rose, curfew at the bell, and at the second ring the sweep walks every ward. The Watch House is north, between the Lamplighters' Ward to the west and the Curfew Arsenal to the east. Tonight it sits in judgement on the sweep."
	match str(st.verdict_house):
		"keep":
			body += " My watch says twenty to seven. Up here the bells argue with it every quarter."
		"burn":
			body += " I keep reaching for an escapement that isn't in my pocket."
	game._story_event("verdict_arrival", "THE CITY THAT WATCHES", body, "THE CITY THAT WATCHES")
	if _blind(st):
		_caelen(game, rt, "They drew my face. Nose is wrong.",
			"There's a poster with his face on it. He says they got the nose wrong.")
	else:
		_caelen(game, rt, "Every eye in the street. Not one of them for me.",
			"He stood under a lamp with an eye in it and waved. It didn't look.")
	_say(game, rt, "A WATCH CRIER", "Curfew by the bell! Sweep at the second ring! Lights out, doors shut, names ready!", 4.4, CRIER_COL)


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_defaults(st)
	st.verdict_core = _core(game, st)
	st.verdict_house = _house(game, st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
	var holder := Node3D.new()
	holder.name = "WatchVerdict"
	root.add_child(holder)
	var rt := {
		"holder": holder, "time": 0.0, "said": [], "pending": "", "pending_t": 0.0,
		"phase": 0.0, "sweep": false, "eyes": [], "shutters": [], "lamps": [], "mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_gallery(holder, rt)
	_build_bench(holder, rt)
	_build_dock(holder, rt)
	_build_press(holder, rt)
	_build_lantern(holder, rt)
	_build_people(holder, rt)
	_sync(st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	_read_phase(st, rt)
	if not bool(st.verdict_seen) and _gates_open(st) and _inside(_player_pos(game)):
		_enter(game, st, rt)
	if not str(rt.pending).is_empty() and float(rt.time) - float(rt.pending_t) > CONFIRM_TIME:
		rt.pending = ""
	_animate(st, rt)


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
	if not _inside(p):
		return ""
	if not _gates_open(st):
		return "THE COURT IS SHUT  •  THE WARD AND THE ARSENAL FIRST"
	_read_phase(st, rt)
	if not bool(st.verdict_seen):
		_enter(game, st, rt)
	if _near(p, DOCK_USE):
		return _dock_prompt(game, st, rt, use)
	if _near(p, RUSK_USE):
		return _rusk_prompt(game, st, rt, use)
	if _near(p, WITNESS_USE):
		return _choice_prompt(game, st, rt, "witness", use)
	if _near(p, PRESS_USE):
		return _choice_prompt(game, st, rt, "seal", use)
	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("verdict_done", false)):
		return {"text": "RETURN BY THE OPTIC LIFT", "target": OPTIC_LIFT}
	if not bool(st.get("ward_done", false)):
		return {"text": "THE LAMPLIGHTERS' WARD  •  WEST", "target": ENTRY}
	if not bool(st.get("arsenal_done", false)):
		return {"text": "THE CURFEW ARSENAL  •  EAST", "target": ENTRY}
	if not bool(st.get("verdict_seen", false)):
		return {"text": "ENTER THE VERDICT HALL", "target": ENTRY}
	if not bool(st.get("verdict_dock", false)):
		if _phase_of(st, -1.0) >= SWEEP:
			return {"text": "WAIT OUT THE SWEEP, THEN THE DOCK", "target": DOCK_USE}
		return {"text": "HEAR THE ACCUSED IN THE DOCK", "target": DOCK_USE}
	if not bool(st.get("verdict_rusk", false)):
		return {"text": "HEAR THE MAGISTRATE OF THE SWEEP", "target": RUSK_USE}
	return {"text": "WITNESS THE LIST OR STAMP THE SEAL", "target": Vector3(0.0, 0.0, -38.0)}


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


## True while the curfew sweep walks (last quarter of the 24 s cycle), as last read.
static func sweeping(game) -> bool:
	var rt := runtime(game)
	return bool(rt.get("sweep", false)) if not rt.is_empty() else false


# =============================================================================
# State helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k]
	for k: String in ["verdict_arrived", "verdict_seen", "verdict_dock", "verdict_rusk", "verdict_done"]:
		st[k] = bool(st[k]) if (st[k] is bool or st[k] is int or st[k] is float) else false
	for k: String in ["verdict_choice", "verdict_core", "verdict_house"]:
		st[k] = str(st[k]) if st[k] is String else ""
	if not str(st.verdict_core) in ["blind", "key"]:
		st.verdict_core = ""
	if not str(st.verdict_house) in ["keep", "burn"]:
		st.verdict_house = ""
	if not CHOICES.has(str(st.verdict_choice)):
		st.verdict_choice = ""
	# A done flag without a choice is repaired to the choice that harms no one's record.
	if bool(st.verdict_done) and str(st.verdict_choice).is_empty():
		st.verdict_choice = "witness"
	if not str(st.verdict_choice).is_empty():
		st.verdict_done = true
	if bool(st.verdict_done):
		st.verdict_dock = true
		st.verdict_rusk = true
	if bool(st.verdict_dock) or bool(st.verdict_rusk):
		st.verdict_seen = true
	if bool(st.verdict_seen):
		st.verdict_arrived = true


static func _gates_open(st: Dictionary) -> bool:
	return bool(st.get("ward_done", false)) and bool(st.get("arsenal_done", false))


static func _phase_of(st: Dictionary, fallback: float) -> float:
	var v: Variant = st.get(PHASE_KEY)
	if v is float or v is int:
		return fposmod(float(v), 1.0)
	return fallback


static func _read_phase(st: Dictionary, rt: Dictionary) -> void:
	rt.phase = _phase_of(st, fmod(float(rt.time), PERIOD) / PERIOD)
	rt.sweep = float(rt.phase) >= SWEEP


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
	return p.x > X_MIN and p.x < X_MAX and p.z > Z_MIN and p.z < Z_MAX - 0.6 and p.y > -2.0 and p.y < WALL_H


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.2


static func _level(game, id: String) -> Dictionary:
	var states: Variant = game.get("level_states") if game != null else null
	if states is Dictionary and (states as Dictionary).get(id) is Dictionary:
		return (states as Dictionary)[id]
	return {}


static func _core(game, st: Dictionary) -> String:
	var c := str(_level(game, "ch14_flesh").get("core_choice", ""))
	if not c in ["blind", "key"]:
		c = str(st.get("core_choice", ""))
	if not c in ["blind", "key"]:
		c = str(st.get("verdict_core", ""))
	return c if c in ["blind", "key"] else ""


static func _house(game, st: Dictionary) -> String:
	var h := str(_level(game, "ch12_house").get("house_choice", ""))
	if not h in ["keep", "burn"]:
		h = str(st.get("verdict_house", ""))
	return h if h in ["keep", "burn"] else ""


static func _blind(st: Dictionary) -> bool:
	return str(st.get("verdict_core", "")) == "blind"


static func _filed(st: Dictionary) -> bool:
	return str(st.get("account_choice", "")) == "file"


static func _mute(game) -> bool:
	return str(_level(game, "ch5_orchard").get("heart_choice", "")) == "caelen"


static func _hesk(game) -> String:
	return Hesk.result(game) if game != null and game.get("story_flags") is Array else ""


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


# =============================================================================
# Story beats
# =============================================================================

static func _enter(game, st: Dictionary, rt: Dictionary) -> void:
	if not bool(st.verdict_arrived):
		arrival(game, st)
	st.verdict_seen = true
	game._sound_at("choir_whisper", LANTERN, 0.7)
	var body := "The Watch House court. A nave of black stone with lamp-posts down both aisles, and the public benches full of neighbours in their night things, who came because the law says a verdict must be witnessed and nobody else would come. North, up the steps, the bench, and the Magistrate of the Sweep behind it under a bell. West, an iron dock with people in it. East, the sealing press where the Watch stamps its orders. A great lantern hangs from the roof on a chain and turns, and when the second bell rings it turns red and walks its light across the room."
	if _blind(st):
		body += " The lamp-posts' eyes are shuttered in tin. Soldiers stand where the eyes used to look."
	else:
		body += " Every lamp-post has an eye in it, and every eye is on the dock."
	body += " Nobody is sitting in the defender's chair."
	game._story_event("verdict_hall", "THE VERDICT HALL", body, "THE VERDICT HALL")
	_caelen(game, rt, "A court with no defender. Of course.",
		"He looked at the dock, then at the empty defender's chair. He sat in it, just for a second.")
	_sync(st, rt)


static func _dock_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.verdict_done):
		if use:
			_say(game, rt, "THE CLERK", "Dock's empty. First time since the Hollow rose.", 3.6, CRIER_COL)
		return "THE DOCK STANDS OPEN"
	if bool(rt.sweep) and not _filed(st):
		if use:
			game._message("THE SWEEP LIGHT IS ON THE DOCK  •  THEY WON'T SPEAK", 2.5)
		return "THE SWEEP LIGHT IS ON THE DOCK  •  WAIT"
	if bool(st.verdict_dock):
		if use:
			_say(game, rt, "ORLA DACE", "Ama. The girl's called Ama. Tell them that, if you tell them anything.", 4.2, ORLA_COL)
		return "[ E ] SPEAK TO ORLA AGAIN"
	if use:
		_hear_dock(game, st, rt)
	return "[ E ] HEAR THE DOCK" if not _mute(game) else "[ E ] STAND AT THE DOCK"


static func _hear_dock(game, st: Dictionary, rt: Dictionary) -> void:
	st.verdict_dock = true
	game._sound_at("chain_rattle", DOCK_USE + Vector3.UP * 1.4, 0.9)
	var hesk := _hesk(game)
	var body := "Orla Dace, lamplighter of the west ward, sixty if she's a day, soot to the elbow. Joss, her sister's boy, fourteen, in the dock for carrying her ladder. Fourteen. I cut my first ward at fourteen."
	if _blind(st):
		body += " The charge on the board is LIGHTING AFTER CURFEW. Since the eyes went dark the City lives by lantern, and the Watch says a light after the bell is a signal to the Hollow. The night every eye closed at once, a girl on Coil Lane was dying of a breech and the midwife couldn't find the door in the dark. Orla lit the lane. The girl lived. An informer counted the lamps. The night every eye closed. I did that."
		_say(game, rt, "ORLA DACE", "Every eye in the City shut at once, that night. Whoever did it. Nobody could find their own door.", 4.6, ORLA_COL)
	else:
		body += " The charge on the board is BLINDING THE WATCH. Orla tends the eyes: she climbs the posts at dusk, trims the wick, wipes the lens. The night a girl on Coil Lane was dying of a breech, she smeared three lenses with lamp-black so the midwife could cross after the bell unrecorded. The midwife has two sweep-marks already; a third and she's taken. The girl lived. The eyes saw Orla's hand come up over the glass."
		_say(game, rt, "ORLA DACE", "Funny. The eyes on Coil Lane don't see you either. Watched one look right through you.", 4.6, ORLA_COL)
	body += " The sentence is already chalked under the charge: TRANSPORTATION NORTH WITH THE BLACK EXPEDITION, AT DAWN."
	_say(game, rt, "ORLA DACE", "Don't look at me like that, lockman. I'd do it again. The girl's called Ama. Lungs on her.", 4.6, ORLA_COL)
	_say(game, rt, "JOSS", "She only did the lamps. I only held the ladder.", 3.4, JOSS_COL)
	if hesk == Hesk.PUBLIC:
		body += " At the end of the bench, Mara Hesk. She asked for her daughter out loud after the bell, in the street, and the City heard her. The board says DISTURBING THE CURFEW."
		_say(game, rt, "MARA HESK", "I asked for my daughter out loud after the bell. That's all. That's what I did.", 4.4, HESK_COL)
	elif hesk == Hesk.PRIVATE:
		body += " At the end of the bench a woman who has given her name to nobody. The clerk has chalked UNKNOWN and moved on."
		_say(game, rt, "ORLA DACE", "That one won't give her name. Good for her.", 3.4, ORLA_COL)
	if _mute(game):
		_say(game, rt, "ORLA DACE", "Doesn't talk, your lockman? Good. Talkers end up in here.", 3.8, ORLA_COL)
	game._story_event("verdict_dock", "THE DOCK", body, "THE DOCK  •  JOURNAL")
	if _blind(st):
		_caelen(game, rt, "They're in there because of what I did.",
			"He has both hands on the dock bars. He says they're in there because of him.")
	else:
		_caelen(game, rt, "The eyes saw her. They'd never have seen me.",
			"He's looking at the eye over the dock. It saw her hand. It would never have seen his.")
	_sync(st, rt)


static func _rusk_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.verdict_done):
		if use:
			if str(st.verdict_choice) == "witness":
				_say(game, rt, "MAGISTRATE RUSK", "Go home, lockman. I have forty-two neighbours to learn by name.", 4.0, WATCH_COL)
			else:
				_say(game, rt, "MAGISTRATE RUSK", "Go on. I've nothing left to sign.", 3.4, WATCH_COL)
		return "THE MAGISTRATE KEEPS THE SEAL" if str(st.verdict_choice) == "witness" else "THE MAGISTRATE SITS WITHOUT A SEAL"
	var first := not bool(st.verdict_rusk)
	if use:
		st.verdict_rusk = true
		_rusk(game, st, rt, first)
		_sync(st, rt)
	return "[ E ] HEAR THE MAGISTRATE OF THE SWEEP" if first else "[ E ] ASK THE MAGISTRATE AGAIN"


static func _rusk(game, st: Dictionary, rt: Dictionary, first: bool) -> void:
	var hesk := _hesk(game)
	if _blind(st):
		_say(game, rt, "MAGISTRATE RUSK", "The Notcher. In my court. Every soldier I own has your face in his pocket.", 4.4, WATCH_COL)
		_say(game, rt, "MAGISTRATE RUSK", "And you hold the command seal, so every one of them must stand and watch you hold it.", 4.6, WATCH_COL)
		_say(game, rt, "MAGISTRATE RUSK", "Nine dead tonight, since the eyes closed. Robbed, fallen, taken off the walls. I count them.", 4.8, WATCH_COL)
	else:
		_say(game, rt, "MAGISTRATE RUSK", "Odd. The eyes say this court holds the bench, the dock and forty neighbours. Not you.", 4.6, WATCH_COL)
		_say(game, rt, "MAGISTRATE RUSK", "You carry the command seal. The guards obey whoever holds it, seen or not.", 4.4, WATCH_COL)
		_say(game, rt, "MAGISTRATE RUSK", "Before the eyes, four hundred a year died in these streets. Last year, ninety. I know all ninety by name.", 4.8, WATCH_COL)
	_say(game, rt, "MAGISTRATE RUSK", "I don't hate her. I've known Orla Dace thirty years. She lit my street.", 4.2, WATCH_COL)
	_say(game, rt, "MAGISTRATE RUSK", "The Expedition goes north at dawn and it needs hands. Find me a better law and I'll sign it.", 4.6, WATCH_COL)
	if _filed(st):
		var has_notch := game != null and game.get("story_flags") is Array and (game.story_flags as Array).has("lockyard_mercy_notch")
		var sheet_line := "Seraphina Vant's hand, and your notch beside it. Both authors on one sheet. You bought Orla's street a quiet hour and put yourself at the top of my ledger." if has_notch else "Seraphina Vant's hand, and your name beside it. Both authors on one sheet. You bought Orla's street a quiet hour and put yourself at the top of my ledger."
		_say(game, rt, "MAGISTRATE RUSK", sheet_line, 5.2, WATCH_COL)
	if hesk == Hesk.PUBLIC:
		_say(game, rt, "MAGISTRATE RUSK", "Mara Hesk shouts for her daughter every night. One night it's the Hollow that hears her.", 4.6, WATCH_COL)
	if not first:
		return
	var body := "Assessor Rusk, who kept the sight lease at the foot of the eye-bank, is Magistrate of the Sweep now. He isn't cruel. That's the worst of it. He counts the dead, every night, in a ledger, and the ledger is why the City lives like this."
	if _blind(st):
		body += " Since my notch the City is blind, and he has made up the difference in soldiers, curfews and informers. He knew my face the moment I came in. He can't touch me while I hold the Watch's seal, and he knows that too."
	else:
		body += " His eyes keep no record of me. He looks at me the way you look at a word you can't remember. But he can see me, and he knows what I'm carrying."
	body += " The sentence feeds the Black Expedition: the Watch's column north beyond the last gate, where the snow stops and the ground goes black and warm and the trees grow like glass, out to cities that were there before ours. Nobody knows whose. The first column went a year ago. Its signal fire went out in the spring. The Watch is sending another, and it is short of hands."
	if hesk == Hesk.PUBLIC:
		body += " Under Orla's name on his docket: HESK, MARA. TO BE TRANSPORTED."
	elif hesk == Hesk.PRIVATE:
		body += " One line on his docket just says UNKNOWN. He hasn't asked her again."
	game._story_event("verdict_rusk", "THE MAGISTRATE OF THE SWEEP", body, "THE MAGISTRATE  •  JOURNAL")
	if _blind(st):
		_caelen(game, rt, "Nine. I made that number.",
			"He heard the number. Nine. He hasn't said anything since.")
	else:
		_caelen(game, rt, "Ninety. And every one of them was watched.",
			"He asked how many of the ninety were watched when they died. Rusk didn't answer.")


static func _choice_prompt(game, st: Dictionary, rt: Dictionary, choice: String, use: bool) -> String:
	if bool(st.verdict_done):
		if choice == "witness":
			return "THE WARD'S LIST IS ON THE RECORD" if str(st.verdict_choice) == "witness" else "THE WITNESS STAND  •  ASHES IN THE LAMP"
		return "THE PRESS IS COLD  •  THE SEAL RETURNED" if str(st.verdict_choice) == "witness" else "THE STAND-DOWN IS SEALED"
	if not bool(st.verdict_dock):
		return "THE WITNESS STAND  •  HEAR THE DOCK FIRST" if choice == "witness" else "THE SEALING PRESS  •  HEAR THE DOCK FIRST"
	if not bool(st.verdict_rusk):
		return "THE WITNESS STAND  •  HEAR THE MAGISTRATE FIRST" if choice == "witness" else "THE SEALING PRESS  •  HEAR THE MAGISTRATE FIRST"
	var talk := Twice.cut_in(game, "THE WITNESS STAND" if choice == "witness" else "THE SEALING PRESS", use)
	if not talk.is_empty():
		return talk
	var label := "WITNESS  •  LAY THE WARD'S LIST BEFORE THE BENCH" if choice == "witness" else "SEAL  •  STAMP THE STAND-DOWN, BURN THE LIST"
	if use:
		if str(rt.pending) == choice and float(rt.time) - float(rt.pending_t) <= CONFIRM_TIME:
			_complete(game, st, rt, choice)
			return ""
		rt.pending = choice
		rt.pending_t = float(rt.time)
		if choice == "witness":
			game._message("PRESS AGAIN TO PUT FORTY-TWO NAMES ON THE RECORD", CONFIRM_TIME)
		else:
			game._message("PRESS AGAIN TO END MARTIAL LAW WITH A STOLEN SEAL", CONFIRM_TIME)
	if str(rt.pending) == choice:
		return "[ E ] CONFIRM  •  " + label
	return "[ E ] " + label


static func _complete(game, st: Dictionary, rt: Dictionary, choice: String) -> void:
	st.verdict_choice = choice
	st.verdict_done = true
	rt.pending = ""
	var hesk := _hesk(game)
	var body := ""
	if choice == "witness":
		game._sound_at("bell_toll", RUSK + Vector3.UP * 3.0, 0.9)
		_shake(game, 0.04)
		body = "I unrolled the Lamplighters' list on the witness stand and read it out. Forty-two names, each in its own hand, each swearing Orla Dace was lighting the way for a midwife. There's a line in the City's charter older than the Watch: an accused with forty sworn neighbours is tried by her ward, not by the sweep. Rusk knew it. He'd hoped nobody else did. Then I put the command seal on his bench and stepped back. It was never mine."
		body += " The ward took Orla and Joss home on its own word. The curfew stands. The Watch stands. But from tonight every sweep answers to the ward it walks in."
		if _blind(st):
			body += " Every name on that list is in the Watch's ledger now, copied fair by a clerk, and the informers will have it by morning."
		else:
			body += " Every name on that list is in the Watch's ledger now, and every face that signed it is one the eyes will know."
		body += " They chose that. They signed knowing. I just read it out loud."
		if hesk == Hesk.PUBLIC:
			body += " Mara Hesk walked out with the ward. Her name was already on Rusk's page. Now it's on theirs too, and it means something different there."
		elif hesk == Hesk.PRIVATE:
			body += " The woman with no name walked out at the back of the ward, and nobody wrote her down."
		_say(game, rt, "MAGISTRATE RUSK", "You gave it back. ...I don't understand you. Clerk, write down the ward's names.", 4.6, WATCH_COL)
		_say(game, rt, "ORLA DACE", "Forty-two of them. Stubborn, the lot. I'll light their lamps till I drop.", 4.2, ORLA_COL)
		_caelen(game, rt, "It's not my seal. It's not my City. It's theirs.",
			"He put the seal down on the bench. He says it was never his to keep.")
	else:
		game._sound_at("iron_release", PRESS_USE + Vector3.UP * 1.6, 0.8)
		_shake(game, 0.1)
		body = "I put the Order of Stand-Down under the press and brought the screw down with the Watch's own seal. MARTIAL LAW ENDS AT DAWN. THE SWEEP IS STOOD DOWN. THE DOCK IS OPEN. The guards read it and unlocked the dock, because the seal said so. That's all a seal is. Then I fed the Lamplighters' list to the court lamp, name by name, so no clerk would ever copy it. Forty-two neighbours who never have to be anyone's witness."
		body += " Rusk watched me do it. You're him, he said. The old man. Signing what isn't yours. He isn't wrong. One man with a stolen seal unmade the law of a whole City tonight, and nobody voted, and at dawn the gates open on whatever is out there."
		if _blind(st):
			body += " Tonight there'll be a lamp lit on every street, and nobody to call it a signal."
		else:
			body += " The eyes will go on watching. There's nobody at the other end of them now."
		if hesk == Hesk.PUBLIC:
			body += " Mara Hesk was first out of the dock. She went straight up the north road, asking every soldier she passed about her daughter."
		elif hesk == Hesk.PRIVATE:
			body += " The woman with no name was gone before the clerk looked up."
		_say(game, rt, "MAGISTRATE RUSK", "When the Hollow walks in through your open gate, you count them. I'm done counting.", 4.6, WATCH_COL)
		_say(game, rt, "ORLA DACE", "You burned my neighbours' names. ...Thank you. I think.", 4.0, ORLA_COL)
		_caelen(game, rt, "Somebody had to sign it. I hate that it was me.",
			"He stamped the order himself. He says he hates that it had to be his hand.")
	match str(st.verdict_house):
		"keep":
			body += " My watch still says twenty to seven. The court clock says four. I didn't wind either."
		"burn":
			body += " Somewhere north the train runs on the master's escapement. Tonight I signed something of my own."
	game._story_event("verdict_" + choice, "THE VERDICT", body, "")
	_north(game, choice)
	_banner(game, "THE WARD BEARS WITNESS" if choice == "witness" else "THE WATCH STANDS DOWN", LAMP if choice == "witness" else SWEEP_COL)
	game._message("THE COURT HAS HEARD YOU  •  NORTH ROAD OPEN", 5.0)
	_sync(st, rt)


## The thread toward Chapter XVI. Story only: no transition.
static func _north(game, choice: String) -> void:
	var body := ""
	if choice == "witness":
		body = "The Black Expedition still marches at dawn, with its soldiers and its volunteers and the convicts of every ward that didn't have forty names."
	else:
		body = "The Black Expedition was meant to march with the dock. It marches anyway. Its captain read my order, tore it in half, and takes north at dawn every soldier who won't stand down."
	body += " Past the last gate the snow stops and the ground goes black and warm, and the trees grow like glass, and there are streets out there under the ash that nobody living laid. The first column's fire went out in the spring. Whatever the Watch wants from those dead cities, it wanted it badly enough to empty its docks. I mean to see it."
	game._story_event("verdict_north", "THE BLACK EXPEDITION", body, "THE BLACK EXPEDITION  •  JOURNAL")


# =============================================================================
# Runtime visuals
# =============================================================================

static func _animate(st: Dictionary, rt: Dictionary) -> void:
	var t := float(rt.time)
	var sweep := bool(rt.sweep) and not _filed(st) and not (bool(st.verdict_done) and str(st.verdict_choice) == "seal")
	var lantern: Variant = rt.get("lantern")
	if lantern is Node3D and is_instance_valid(lantern):
		(lantern as Node3D).rotation.y = TAU * float(rt.phase) * (3.0 if sweep else 1.0)
		(lantern as Node3D).rotation.z = sin(t * 0.7) * 0.03
	var beam: Variant = rt.get("beam")
	if beam is SpotLight3D and is_instance_valid(beam):
		(beam as SpotLight3D).light_energy = 6.0 if sweep else 1.2
		(beam as SpotLight3D).light_color = SWEEP_COL if sweep else LAMP
	var cone: Variant = rt.get("cone")
	if cone is Node3D and is_instance_valid(cone):
		(cone as Node3D).visible = sweep
	var glow: Variant = rt.get("lantern_glow")
	if glow is MeshInstance3D and is_instance_valid(glow):
		(glow as MeshInstance3D).material_override = rt.mats.sweep if sweep else rt.mats.lamp
	# The sweep patrol walks the aisles with its pole lantern while the bell holds.
	var patrol: Variant = rt.get("patrol")
	if patrol is Node3D and is_instance_valid(patrol):
		var pn := patrol as Node3D
		pn.visible = sweep
		var u := clampf((float(rt.phase) - SWEEP) / (1.0 - SWEEP), 0.0, 1.0)
		var z := lerpf(-19.5, -40.0, u)
		pn.position = Vector3(-9.6, 0.0, z) if u < 0.5 else Vector3(9.6, 0.0, lerpf(-40.0, -19.5, u))
		pn.rotation.y = 0.0 if u >= 0.5 else PI
	for e: Variant in rt.eyes:
		if e is Node3D and is_instance_valid(e):
			var en := e as Node3D
			var target := DOCK_USE if not bool(st.verdict_done) else Vector3(0, 1, -30)
			if sweep:
				target = Vector3(sin(t * 1.3) * 8.0, 0.0, -30.0)
			var d := target - en.global_position
			en.rotation.y = atan2(d.x, d.z) - en.get_parent().global_rotation.y


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var blind := _blind(st)
	var done := bool(st.verdict_done)
	var choice := str(st.verdict_choice)
	for e: Variant in rt.eyes:
		if e is Node3D and is_instance_valid(e):
			(e as Node3D).visible = not blind
	for s: Variant in rt.shutters:
		if s is Node3D and is_instance_valid(s):
			(s as Node3D).visible = blind
	var wanted: Variant = rt.get("wanted")
	if wanted is Label3D and is_instance_valid(wanted):
		var wl := wanted as Label3D
		wl.visible = blind or _filed(st)
		wl.text = "WANTED\nBY THE WATCH\nS. VANT  •  CAELEN" if _filed(st) else "WANTED\nBY THE WATCH\nTHE NOTCHER"
	for k: String in ["orla", "joss"]:
		var f: Variant = rt.get(k)
		if f is Node3D and is_instance_valid(f):
			(f as Node3D).visible = not done
		var free: Variant = rt.get(k + "_free")
		if free is Node3D and is_instance_valid(free):
			(free as Node3D).visible = done
	var gate: Variant = rt.get("dock_gate")
	if gate is Node3D and is_instance_valid(gate):
		(gate as Node3D).rotation.y = -1.9 if done else 0.0
	var board: Variant = rt.get("board")
	if board is Label3D and is_instance_valid(board):
		if done:
			board.text = "RELEASED TO THE WARD" if choice == "witness" else "DOCK OPEN  •  BY ORDER"
		else:
			board.text = ("LIGHTING AFTER CURFEW" if blind else "BLINDING THE WATCH") + "\nNORTH WITH THE EXPEDITION"
	var scroll: Variant = rt.get("scroll")
	if scroll is Node3D and is_instance_valid(scroll):
		(scroll as Node3D).visible = done and choice == "witness"
	var seal_on_bench: Variant = rt.get("bench_seal")
	if seal_on_bench is Node3D and is_instance_valid(seal_on_bench):
		(seal_on_bench as Node3D).visible = done and choice == "witness"
	var order: Variant = rt.get("order")
	if order is Node3D and is_instance_valid(order):
		(order as Node3D).visible = done and choice == "seal"
	var plate: Variant = rt.get("press_label")
	if plate is Label3D and is_instance_valid(plate):
		plate.text = "STAND-DOWN\nSEALED" if done and choice == "seal" else "ORDERS OF THE WATCH"
	var ash: Variant = rt.get("ash_light")
	if ash is OmniLight3D and is_instance_valid(ash):
		(ash as OmniLight3D).visible = done and choice == "seal"
	var marks := {"mark_dock": not bool(st.verdict_dock), "mark_rusk": not bool(st.verdict_rusk)}
	for k: String in marks:
		var m: Variant = rt.get(k)
		if m is Node3D and is_instance_valid(m):
			(m as Node3D).visible = bool(st.verdict_seen) and bool(marks[k]) and not done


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
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mt


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats if game != null and game.get("mats") is Dictionary else {}
	return {
		"floor": _mat(Color("3a3836"), 0.0, 1.0, 0.05, 0.62),
		"flag": _mat(Color("4a4642"), 0.0, 1.0, 0.04, 0.7),
		"wall": gm.get("basalt", _mat(Color("2c2b2f"), 0.0, 1.0, 0.05, 0.86)),
		"stone": gm.get("stone", _mat(Color("6b665e"), 0.0, 1.0, 0.05, 0.84)),
		"grime": gm.get("dark", _mat(Color("1f1e22"), 0.0, 1.0, 0.08, 0.9)),
		"iron": gm.get("iron", _mat(Color("2a2d33"), 0.0, 1.0, 0.8, 0.45)),
		"brass": gm.get("brass", _mat(BRASS, 0.0, 1.0, 0.82, 0.32)),
		"wood": gm.get("timber", _mat(Color("4a3426"), 0.0, 1.0, 0.0, 0.72)),
		"dark_wood": _mat(Color("2b1d16"), 0.0, 1.0, 0.0, 0.66),
		"felt": _mat(Color("3d1a1e"), 0.0, 1.0, 0.0, 0.9),
		"paper": _mat(Color("d8cdb2"), 0.08, 1.0, 0.0, 0.9),
		"chalk": _mat(Color("1c2420"), 0.0, 1.0, 0.0, 0.95),
		"tin": _mat(Color("7c7f84"), 0.0, 1.0, 0.7, 0.5),
		"lamp": _mat(LAMP, 1.8, 1.0, 0.0, 0.3),
		"sweep": _mat(SWEEP_COL, 2.6, 1.0, 0.0, 0.3),
		"cone": _mat(SWEEP_COL, 0.9, 0.12),
		"glass": _mat(Color("5e7fa8"), 0.7, 1.0, 0.1, 0.2),
		"iris": _mat(IRIS, 1.8),
		"sclera": _mat(Color("e8dfd0"), 0.15, 1.0, 0.0, 0.42),
		"skin": _mat(Color("d8b89a")),
		"watch": _mat(Color("39465e")),
		"coat": _mat(Color("4d4038")),
		"nightshirt": _mat(Color("8c8476")),
		"lampcoat": _mat(Color("6a5233")),
		"boy": _mat(Color("5c6a4a")),
		"hesk": _mat(Color("6a4a5a")),
		"banner": _mat(Color("2e3a52"), 0.0, 1.0, 0.0, 0.92),
		"marker": _mat(LAMP, 2.0, 0.8),
	}


static func _strut(parent: Node3D, n: String, a: Vector3, b: Vector3, r: float, mat: Material, sides := 8) -> Node3D:
	var d := b - a
	var length := d.length()
	if length < 0.01:
		return Node3D.new()
	var c := L.cylinder(parent, n, (a + b) * 0.5, r, length + 0.04, mat, false, sides)
	c.quaternion = Quaternion(Vector3.UP, d.normalized())
	return c


static func _torus(parent: Node3D, n: String, pos: Vector3, radius: float, tube: float, mat: Material, rot := Vector3.ZERO, segs := 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var tm := TorusMesh.new()
	tm.inner_radius = maxf(0.02, radius - tube)
	tm.outer_radius = radius + tube
	tm.rings = segs
	tm.ring_segments = 8
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node3D, n: String, pos: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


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


## Invisible collision only, for bar cages and machinery built from thin parts.
static func _collider(parent: Node3D, n: String, box: AABB) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.collision_layer = L.LAYER_WORLD
	body.collision_mask = 0
	body.position = box.get_center()
	parent.add_child(body)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	cs.shape = shape
	body.add_child(cs)
	return body


static func _build_shell(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var zc := (Z_MIN + Z_MAX) * 0.5
	var zl := Z_MAX - Z_MIN
	var xl := X_MAX - X_MIN
	L.slab(root, "verdict_floor", Rect2(X_MIN, Z_MIN, xl, zl), 0.0, m.floor, 0.6)
	# Flagstone courses and the red runner of the central aisle (walk-over).
	var fz := Z_MAX - 1.0
	while fz > Z_MIN + 1.0:
		L.box(root, "verdict_flag_joint", Vector3(0, 0.006, fz), Vector3(xl - 1.0, 0.012, 0.05), m.grime, false)
		fz -= 2.0
	L.box(root, "verdict_runner", Vector3(0, 0.012, -30.0), Vector3(2.2, 0.024, 26.0), m.felt, false)
	for side: float in [-1.0, 1.0]:
		L.box(root, "verdict_runner_edge", Vector3(side * 1.16, 0.02, -30.0), Vector3(0.08, 0.03, 26.0), m.brass, false)
	# The Watch's sigil inlaid in the floor: an eye inside a lantern ring.
	_torus(root, "verdict_sigil_ring", Vector3(0, 0.03, -36.5), 2.2, 0.07, m.brass, Vector3.ZERO, 32)
	_torus(root, "verdict_sigil_inner", Vector3(0, 0.03, -36.5), 1.2, 0.05, m.brass, Vector3.ZERO, 24)
	L.cylinder(root, "verdict_sigil_pupil", Vector3(0, 0.02, -36.5), 0.45, 0.03, m.grime, false, 16)
	for i in 8:
		var a := TAU * float(i) / 8.0
		var ray := L.box(root, "verdict_sigil_ray", Vector3(sin(a) * 1.7, 0.025, -36.5 + cos(a) * 1.7), Vector3(0.06, 0.02, 0.8), m.brass, false)
		ray.rotation.y = a

	# Walls, doorway and roof.
	for side: float in [-1.0, 1.0]:
		L.box(root, "verdict_side_wall", Vector3(side * (X_MAX - 0.2), WALL_H * 0.5, zc), Vector3(0.4, WALL_H, zl), m.wall)
		var sw := X_MAX - DOOR_HALF
		L.box(root, "verdict_south_wall", Vector3(side * (DOOR_HALF + sw * 0.5), WALL_H * 0.5, Z_MAX - 0.2), Vector3(sw, WALL_H, 0.4), m.wall)
		# Rusticated jambs and iron curfew-gate hinges (open, folded back).
		L.box(root, "verdict_jamb", Vector3(side * (DOOR_HALF + 0.285), DOOR_H * 0.5, Z_MAX - 0.55), Vector3(0.6, DOOR_H, 0.7), m.stone, false)
		for jy: float in [0.6, 1.8, 3.0, 4.2]:
			L.box(root, "verdict_jamb_block", Vector3(side * (DOOR_HALF + 0.32), jy, Z_MAX - 0.92), Vector3(0.66, 0.5, 0.06), m.grime, false)
		L.box(root, "verdict_door_leaf", Vector3(side * (DOOR_HALF + 1.15), 2.3, Z_MAX - 1.35), Vector3(0.12, 4.4, 1.6), m.dark_wood, false)
		for gy: float in [0.8, 2.3, 3.8]:
			L.box(root, "verdict_door_strap", Vector3(side * (DOOR_HALF + 1.08), gy, Z_MAX - 1.35), Vector3(0.04, 0.12, 1.62), m.iron, false)
		# Wainscot, dado rail and cornice.
		L.box(root, "verdict_wainscot", Vector3(side * (X_MAX - 0.46), 0.8, zc), Vector3(0.12, 1.6, zl - 1.2), m.dark_wood, false)
		L.box(root, "verdict_dado", Vector3(side * (X_MAX - 0.5), 1.64, zc), Vector3(0.2, 0.1, zl - 1.2), m.brass, false)
		L.box(root, "verdict_cornice", Vector3(side * (X_MAX - 0.55), WALL_H - 0.35, zc), Vector3(0.3, 0.3, zl - 1.0), m.stone, false)
	L.box(root, "verdict_north_wall", Vector3(0, WALL_H * 0.5, Z_MIN + 0.2), Vector3(xl, WALL_H, 0.4), m.wall)
	L.box(root, "verdict_lintel", Vector3(0, (DOOR_H + WALL_H) * 0.5, Z_MAX - 0.2), Vector3(DOOR_HALF * 2.0, WALL_H - DOOR_H, 0.4), m.wall)
	L.box(root, "verdict_roof", Vector3(0, WALL_H + 0.2, zc), Vector3(xl, 0.4, zl), m.grime)
	L.box(root, "verdict_lintel_trim", Vector3(0, DOOR_H + 0.135, Z_MAX - 0.5), Vector3(DOOR_HALF * 2.0 + 1.4, 0.3, 0.3), m.stone, false)
	_label(root, Vector3(0, DOOR_H + 0.95, Z_MAX - 0.45), PI, "THE WATCH HOUSE", WATCH_COL, 56)
	_label(root, Vector3(0, DOOR_H + 0.15, Z_MAX - 0.67), PI, "ORDER IS SIGHT", BRASS, 30)
	# Curfew notices on the inner face of the south wall.
	for side: float in [-1.0, 1.0]:
		var nx := side * 6.5
		L.box(root, "verdict_notice", Vector3(nx, 2.2, Z_MAX - 0.43), Vector3(1.4, 1.8, 0.04), m.paper, false)
		L.box(root, "verdict_notice_frame", Vector3(nx, 2.2, Z_MAX - 0.42), Vector3(1.56, 1.96, 0.02), m.dark_wood, false)
		_label(root, Vector3(nx, 2.4, Z_MAX - 0.46), PI, "CURFEW\nAT THE BELL", SOOT, 30)
		_label(root, Vector3(nx, 1.75, Z_MAX - 0.46), PI, "SWEEP AT THE\nSECOND RING", Color("7a2020"), 22)
	rt.wanted = _label(root, Vector3(-11.4, 2.3, Z_MAX - 0.46), PI, "WANTED\nBY THE WATCH\nTHE NOTCHER", Color("e6d0b0"), 30)

	# Pilasters and the vault: black stone piers with lamp brackets, iron trusses overhead.
	var z := Z_MAX - 3.5
	var bay := 0
	while z > Z_MIN + 2.5:
		for side: float in [-1.0, 1.0]:
			var px := side * (X_MAX - 0.65)
			L.box(root, "verdict_pier", Vector3(px, WALL_H * 0.5, z), Vector3(0.9, WALL_H, 1.1), m.stone, false)
			L.box(root, "verdict_pier_base", Vector3(px, 0.4, z), Vector3(1.1, 0.8, 1.3), m.grime, false)
			L.box(root, "verdict_pier_cap", Vector3(px, WALL_H - 0.9, z), Vector3(1.1, 0.3, 1.3), m.grime, false)
			# Iron truss springing from the pier to the ridge.
			var prev := Vector3(px - side * 0.4, WALL_H - 1.0, z)
			for seg in range(1, 6):
				var u := float(seg) / 5.0
				var cur := Vector3(lerpf(px - side * 0.4, 0.0, u), WALL_H - 1.0 + 0.75 * sin(u * PI * 0.5), z)
				_strut(root, "verdict_truss", prev, cur, 0.09, m.iron, 6)
				if seg < 5:
					_strut(root, "verdict_truss_tie", cur, Vector3(cur.x, WALL_H - 0.05, z), 0.05, m.iron, 6)
				prev = cur
		z -= 6.0
		bay += 1
	L.box(root, "verdict_ridge", Vector3(0, WALL_H - 0.18, zc), Vector3(0.5, 0.3, zl - 1.0), m.iron, false)

	# Clerestory: tall barred windows of moonlit glass high in both side walls.
	for wz: float in [-22.0, -28.0, -34.0, -40.0, -46.0]:
		for side: float in [-1.0, 1.0]:
			var wx := side * (X_MAX - 0.44)
			L.box(root, "verdict_window", Vector3(wx, 7.4, wz), Vector3(0.04, 2.4, 1.3), m.glass, false)
			L.box(root, "verdict_window_sill", Vector3(side * (X_MAX - 0.5), 6.12, wz), Vector3(0.22, 0.12, 1.6), m.stone, false)
			for bz: float in [-0.42, -0.14, 0.14, 0.42]:
				L.box(root, "verdict_window_bar", Vector3(side * (X_MAX - 0.45), 7.4, wz + bz), Vector3(0.05, 2.4, 0.05), m.iron, false)
			L.box(root, "verdict_window_arch", Vector3(side * (X_MAX - 0.47), 8.72, wz), Vector3(0.12, 0.24, 1.5), m.stone, false)
	# Cold moonlight through the clerestory, warm lamplight below.
	_omni(root, Vector3(-11.0, 7.0, -28.0), Color("8aa4d8"), 1.7, 14.0)
	_omni(root, Vector3(11.0, 7.0, -40.0), Color("8aa4d8"), 1.7, 14.0)
	_omni(root, Vector3(0.0, 4.8, -23.4), Color("ffcf90"), 2.4, 13.0)


static func _lamp_post(root: Node3D, rt: Dictionary, at: Vector3, face_x: float) -> void:
	var m: Dictionary = rt.mats
	L.cylinder(root, "verdict_post", at + Vector3.UP * 1.7, 0.1, 3.4, m.iron, true, 8)
	L.cylinder(root, "verdict_post_foot", at + Vector3.UP * 0.18, 0.22, 0.36, m.iron, false, 8)
	L.cylinder(root, "verdict_post_collar", at + Vector3.UP * 2.2, 0.15, 0.12, m.brass, false, 8)
	L.box(root, "verdict_post_cage", at + Vector3.UP * 3.65, Vector3(0.42, 0.5, 0.42), m.iron, false)
	var glow := L.cylinder(root, "verdict_post_flame", at + Vector3.UP * 3.65, 0.14, 0.36, m.lamp, false, 8)
	(rt.lamps as Array).append(glow)
	L.box(root, "verdict_post_hood", at + Vector3.UP * 4.0, Vector3(0.56, 0.08, 0.56), m.iron, false)
	# The eye in the post, set below the lamp, and the tin shutter that covers a dead one.
	var holder := Node3D.new()
	holder.name = "verdict_post_eye"
	holder.position = at + Vector3(0.0, 2.75, 0.0)
	root.add_child(holder)
	var eye := Node3D.new()
	eye.name = "eye"
	holder.add_child(eye)
	_sphere(eye, "verdict_eye_white", Vector3.ZERO, 0.16, m.sclera)
	_sphere(eye, "verdict_eye_iris", Vector3(0, 0, 0.12), 0.07, m.iris)
	(rt.eyes as Array).append(eye)
	var shutter := L.box(holder, "verdict_eye_shutter", Vector3(face_x * 0.02, 0.0, 0.0), Vector3(0.36, 0.36, 0.36), m.tin, false)
	(rt.shutters as Array).append(shutter)
	_omni(root, at + Vector3(0, 3.6, 0), Color("ffc070"), 0.55, 6.0)


static func _build_gallery(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Public benches either side of the aisle, full of neighbours in their night things.
	var row := 0
	for bz: float in [-20.0, -22.4, -24.8, -27.0]:
		for side: float in [-1.0, 1.0]:
			var cx := side * 5.4
			L.box(root, "verdict_pew_seat", Vector3(cx, 0.45, bz), Vector3(5.2, 0.12, 0.6), m.wood)
			L.box(root, "verdict_pew_back", Vector3(cx, 0.95, bz + 0.32), Vector3(5.2, 0.9, 0.1), m.dark_wood, false)
			L.box(root, "verdict_pew_rail", Vector3(cx, 1.42, bz + 0.32), Vector3(5.3, 0.06, 0.14), m.brass, false)
			for ex: float in [-2.6, 2.6]:
				L.box(root, "verdict_pew_end", Vector3(cx + ex, 0.6, bz - 0.05), Vector3(0.1, 1.2, 0.75), m.dark_wood, false)
			for k in 3:
				if (k + row) % 2 == 0:
					var nx := cx + (float(k) - 1.0) * 1.6
					var neighbour := _figure(root, "neighbour", Vector3(nx, 0.0, bz - 0.05), 1.25, m.nightshirt if (k + row) % 4 == 0 else m.coat, m, Vector3(nx, 0, bz - 10.0))
					Cast.swap(neighbour, "neighbour_a" if (k + row) % 4 == 0 else "neighbour_b", 1.3)
		row += 1
	# Lamp-posts down both aisles, each with its eye.
	for lz: float in [-19.0, -25.5, -39.5]:
		for side: float in [-1.0, 1.0]:
			_lamp_post(root, rt, Vector3(side * 9.0, 0.0, lz), -side)
	# Railing that separates the public from the well of the court.
	for side: float in [-1.0, 1.0]:
		L.box(root, "verdict_bar_rail", Vector3(side * 5.4, 0.95, -28.2), Vector3(5.4, 0.08, 0.1), m.brass, false)
		for k in 9:
			L.cylinder(root, "verdict_bar_baluster", Vector3(side * (3.0 + float(k) * 0.6), 0.48, -28.2), 0.035, 0.9, m.dark_wood, false, 6)
	# A balcony of the Watch along both side walls: soldiers' walk with a railing.
	for side: float in [-1.0, 1.0]:
		var bx := side * (X_MAX - 1.6)
		L.box(root, "verdict_balcony", Vector3(bx, 4.6, -33.0), Vector3(2.0, 0.22, 30.0), m.dark_wood, false)
		L.box(root, "verdict_balcony_rail", Vector3(side * (X_MAX - 2.55), 5.55, -33.0), Vector3(0.08, 0.08, 30.0), m.iron, false)
		var kz := -18.6
		while kz > -48.0:
			L.box(root, "verdict_balcony_post", Vector3(side * (X_MAX - 2.55), 5.1, kz), Vector3(0.06, 0.9, 0.06), m.iron, false)
			L.box(root, "verdict_balcony_bracket", Vector3(side * (X_MAX - 0.9), 4.25, kz), Vector3(0.9, 0.5, 0.1), m.iron, false)
			kz -= 1.4
		# Faded banners of the Watch hanging from the balcony.
		for hz: float in [-24.0, -36.0, -44.0]:
			L.box(root, "verdict_banner", Vector3(side * (X_MAX - 2.65), 3.4, hz), Vector3(0.04, 2.2, 1.1), m.banner, false)
			_torus(root, "verdict_banner_eye", Vector3(side * (X_MAX - 2.7), 3.6, hz), 0.28, 0.04, m.brass, Vector3(0, 0, PI * 0.5), 16)


static func _build_bench(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The dais and its steps.
	L.box(root, "verdict_dais", DAIS_BOX.get_center(), DAIS_BOX.size, m.stone)
	L.box(root, "verdict_dais_lip", Vector3(0, DAIS_BOX.end.y + 0.04, DAIS_BOX.end.z - 0.1), Vector3(DAIS_BOX.size.x + 0.1, 0.08, 0.3), m.brass, false)
	L.box(root, "verdict_step_hi", Vector3(0, 0.47, DAIS_BOX.end.z + 0.4), Vector3(6.0, 0.94, 0.8), m.stone)
	L.box(root, "verdict_step_lo", Vector3(0, 0.23, DAIS_BOX.end.z + 1.1), Vector3(6.0, 0.46, 0.6), m.stone)
	# The high bench, panelled, with the Magistrate's chair behind it.
	var bench_z := -47.4
	L.box(root, "verdict_bench", Vector3(0, DAIS_BOX.end.y + 0.7, bench_z), Vector3(7.0, 1.4, 1.0), m.dark_wood)
	L.box(root, "verdict_bench_top", Vector3(0, DAIS_BOX.end.y + 1.44, bench_z), Vector3(7.3, 0.08, 1.2), m.wood, false)
	for k in 5:
		L.box(root, "verdict_bench_panel", Vector3(-2.8 + float(k) * 1.4, DAIS_BOX.end.y + 0.7, bench_z + 0.52), Vector3(1.1, 1.0, 0.04), m.wood, false)
	# Lift the chair above the sightline from the foot of the dais.
	L.box(root, "verdict_rostrum", Vector3(0, DAIS_BOX.end.y + 0.275, -48.85), Vector3(1.8, 0.55, 1.9), m.dark_wood, false)
	L.box(root, "verdict_chair_back", Vector3(0, DAIS_BOX.end.y + 1.8, -49.6), Vector3(1.4, 3.6, 0.2), m.felt, false)
	L.box(root, "verdict_chair_crest", Vector3(0, DAIS_BOX.end.y + 3.7, -49.6), Vector3(1.6, 0.25, 0.26), m.brass, false)
	# Ledgers and a lamp on the bench; the seal Caelen gives back sits here after WITNESS.
	L.box(root, "verdict_ledger", Vector3(-1.2, DAIS_BOX.end.y + 1.52, bench_z), Vector3(0.7, 0.1, 0.5), m.paper, false)
	L.box(root, "verdict_ledger_b", Vector3(-1.9, DAIS_BOX.end.y + 1.56, bench_z), Vector3(0.55, 0.18, 0.42), m.felt, false)
	L.cylinder(root, "verdict_bench_lamp", Vector3(2.2, DAIS_BOX.end.y + 1.7, bench_z), 0.12, 0.4, m.lamp, false, 8)
	_omni(root, Vector3(2.2, DAIS_BOX.end.y + 2.2, bench_z + 0.6), Color("ffd08a"), 1.4, 7.0)
	rt.bench_seal = L.cylinder(root, "verdict_bench_seal", Vector3(0.9, DAIS_BOX.end.y + 1.58, bench_z), 0.18, 0.16, m.brass, false, 12)
	# Behind the bench: the Watch's record, a wall of pigeonholes and drawers.
	for row in 6:
		for col in 14:
			var x := -9.1 + float(col) * 1.4
			var y := 2.0 + float(row) * 1.05
			L.box(root, "verdict_drawer", Vector3(x, y, Z_MIN + 0.5), Vector3(1.26, 0.92, 0.2), m.dark_wood if (row + col) % 3 else m.wood, false)
			L.box(root, "verdict_drawer_pull", Vector3(x, y, Z_MIN + 0.62), Vector3(0.24, 0.05, 0.04), m.brass, false)
	L.box(root, "verdict_record_cornice", Vector3(0, 8.4, Z_MIN + 0.55), Vector3(20.4, 0.3, 0.4), m.stone, false)
	# The curfew bell in its frame above the record.
	for side: float in [-1.0, 1.0]:
		L.box(root, "verdict_bell_post", Vector3(side * 1.6, 9.1, Z_MIN + 1.2), Vector3(0.22, 1.4, 0.22), m.iron, false)
	L.box(root, "verdict_bell_beam", Vector3(0, 9.75, Z_MIN + 1.2), Vector3(3.6, 0.22, 0.26), m.iron, false)
	L.cylinder(root, "verdict_bell", Vector3(0, 9.05, Z_MIN + 1.2), 0.62, 1.1, m.brass, false, 14)
	_torus(root, "verdict_bell_lip", Vector3(0, 8.52, Z_MIN + 1.2), 0.66, 0.06, m.brass, Vector3.ZERO, 20)
	# The great sigil over the bench.
	_torus(root, "verdict_great_eye", Vector3(0, 6.2, Z_MIN + 0.72), 1.5, 0.12, m.brass, Vector3(PI * 0.5, 0, 0), 28)
	var great_pupil := _sphere(root, "verdict_great_pupil", Vector3(0, 6.2, Z_MIN + 0.7), 0.55, m.iris)
	great_pupil.scale = Vector3(1, 1, 0.3)
	# Clerk's desk and the empty defender's chair.
	L.box(root, "verdict_clerk_desk", Vector3(3.6, 0.45, -42.6), Vector3(2.0, 0.9, 0.8), m.dark_wood)
	L.box(root, "verdict_clerk_paper", Vector3(3.4, 0.92, -42.6), Vector3(0.6, 0.03, 0.4), m.paper, false)
	L.box(root, "verdict_defender_desk", Vector3(-3.0, 0.45, -36.0) + Vector3(-2.6, 0, 0), Vector3(1.6, 0.9, 0.7), m.dark_wood)
	# A plain chair, pushed in as nobody used it.
	var chair := Node3D.new()
	chair.name = "verdict_defender_chair"
	root.add_child(chair)
	chair.position = Vector3(-5.6, 0.0, -35.3)
	for side in [-1, 1]:
		L.box(chair, "chair_back_post", Vector3(side * 0.25, 0.55, 0.24), Vector3(0.05, 1.1, 0.05), m.dark_wood, false)
		L.box(chair, "chair_front_leg", Vector3(side * 0.25, 0.23, -0.22), Vector3(0.05, 0.46, 0.05), m.dark_wood, false)
		L.box(chair, "chair_stretcher", Vector3(side * 0.25, 0.18, 0.0), Vector3(0.03, 0.04, 0.44), m.dark_wood, false)
	for y in [0.62, 0.82, 1.02]:
		L.box(chair, "chair_slat", Vector3(0.0, y, 0.24), Vector3(0.46, 0.09, 0.025), m.dark_wood, false)
	L.box(chair, "chair_seat", Vector3(0.0, 0.47, 0.0), Vector3(0.56, 0.04, 0.52), m.dark_wood, false)
	preload("res://scripts/cloth.gd").soft(chair, "chair_cushion", Vector3(0.0, 0.525, -0.01), Vector3(0.48, 0.08, 0.44), Color("4a2028"), {"square": 0.8, "lumps": 0.04})
	_label(root, Vector3(-5.6, 1.15, -35.62), PI, "DEFENDER", Color("8a7a66"), 20)
	# The witness stand: a railed box where the list will be laid.
	L.box(root, "verdict_stand", STAND_BOX.get_center(), STAND_BOX.size, m.dark_wood)
	L.box(root, "verdict_stand_rail", STAND_BOX.get_center() + Vector3(0, 0.6, 0), STAND_BOX.size * Vector3(1.06, 0.06, 1.06), m.brass, false)
	L.box(root, "verdict_stand_lectern", Vector3(STAND_BOX.end.x - 0.25, 1.25, STAND_BOX.end.z - 0.3), Vector3(0.5, 0.06, 0.4), m.wood, false)
	_label(root, Vector3(STAND_BOX.get_center().x, 1.5, STAND_BOX.end.z + 0.05), 0.0, "WITNESS", Color("c8b89a"), 22)
	rt.scroll = L.cylinder(root, "verdict_list", Vector3(STAND_BOX.end.x - 0.25, 1.32, STAND_BOX.end.z - 0.3), 0.05, 0.5, m.paper, false, 8)
	(rt.scroll as Node3D).rotation.z = PI * 0.5
	_omni(root, Vector3(-4.0, 3.0, -41.5), Color("ffd8a0"), 0.8, 6.0)


static func _build_dock(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var b := DOCK_BOX
	_collider(root, "verdict_dock_cage", b)
	L.box(root, "verdict_dock_floor", Vector3(b.get_center().x, 0.08, b.get_center().z), Vector3(b.size.x, 0.16, b.size.z), m.iron, false)
	L.box(root, "verdict_dock_roof", Vector3(b.get_center().x, b.end.y, b.get_center().z), Vector3(b.size.x + 0.1, 0.1, b.size.z + 0.1), m.iron, false)
	# Bars on the open faces (east, north, south).
	var bz := b.position.z
	while bz <= b.end.z + 0.01:
		L.cylinder(root, "verdict_dock_bar", Vector3(b.end.x, b.size.y * 0.5, bz), 0.035, b.size.y, m.iron, false, 6)
		bz += 0.4
	var bx := b.position.x + 0.4
	while bx < b.end.x:
		for ez: float in [b.position.z, b.end.z]:
			L.cylinder(root, "verdict_dock_bar", Vector3(bx, b.size.y * 0.5, ez), 0.035, b.size.y, m.iron, false, 6)
		bx += 0.4
	for y: float in [1.1, 2.2]:
		L.box(root, "verdict_dock_band", Vector3(b.end.x, y, b.get_center().z), Vector3(0.06, 0.06, b.size.z), m.iron, false)
	# The gate in the east face swings open when the dock is emptied.
	var hinge := Node3D.new()
	hinge.name = "verdict_dock_gate"
	hinge.position = Vector3(b.end.x + 0.06, 0.0, b.get_center().z - 1.0)
	root.add_child(hinge)
	for k in 5:
		L.cylinder(hinge, "verdict_gate_bar", Vector3(0, 1.45, 0.2 + float(k) * 0.4), 0.04, 2.7, m.iron, false, 6)
	Locks.rim(hinge, "verdict_gate_lock", Vector3(0.08, 1.3, 1.7), PI * 0.5, m)
	rt.dock_gate = hinge
	# Prisoners' bench, chained to the back wall.
	L.box(root, "verdict_dock_bench", Vector3(b.position.x + 0.6, 0.5, b.get_center().z), Vector3(0.6, 0.1, b.size.z - 0.6), m.wood, false)
	for k: float in [-0.42, 0.0, 0.42]:
		L.box(root, "verdict_dock_bench_leg", Vector3(b.position.x + 0.6, 0.3, b.get_center().z + k * (b.size.z - 0.6)), Vector3(0.5, 0.32, 0.1), m.wood, false)
	# The charge board on its easel outside the bars.
	L.box(root, "verdict_board", Vector3(b.end.x + 0.6, 2.0, b.end.z + 0.5), Vector3(0.06, 1.0, 2.2), m.chalk, false)
	L.box(root, "verdict_board_leg", Vector3(b.end.x + 0.66, 0.75, b.end.z + 0.5), Vector3(0.06, 1.5, 0.06), m.dark_wood, false)
	rt.board = _label(root, Vector3(b.end.x + 0.65, 2.0, b.end.z + 0.5), PI * 0.5, "", Color("e8e4d8"), 20)
	_label(root, Vector3(b.end.x + 0.1, b.end.y + 0.35, b.get_center().z), PI * 0.5, "THE DOCK", Color("c8b89a"), 34)
	_omni(root, Vector3(b.get_center().x, 2.8, b.get_center().z), Color("ffb070"), 0.9, 6.5)


static func _build_press(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var b := PRESS_BOX
	var c := b.get_center()
	_collider(root, "verdict_press_body", b)
	L.box(root, "verdict_press_plinth", Vector3(c.x, 0.4, c.z), Vector3(b.size.x, 0.8, b.size.z), m.stone, false)
	L.box(root, "verdict_press_bed", Vector3(c.x, 1.0, c.z), Vector3(2.4, 0.4, 2.4), m.iron, false)
	for oz: float in [-1.1, 1.1]:
		L.box(root, "verdict_press_cheek", Vector3(c.x, 2.4, c.z + oz), Vector3(0.6, 3.2, 0.3), m.iron, false)
	L.box(root, "verdict_press_crown", Vector3(c.x, 4.1, c.z), Vector3(0.8, 0.5, 2.6), m.iron, false)
	L.cylinder(root, "verdict_press_screw", Vector3(c.x, 3.05, c.z), 0.14, 1.95, m.brass, false, 10)
	L.box(root, "verdict_press_platen", Vector3(c.x, 2.0, c.z), Vector3(1.6, 0.22, 1.9), m.brass, false)
	var bar := L.cylinder(root, "verdict_press_bar", Vector3(c.x, 3.7, c.z), 0.06, 3.6, m.iron, false, 8)
	bar.rotation.x = PI * 0.5
	for oz: float in [-1.8, 1.8]:
		_sphere(root, "verdict_press_ball", Vector3(c.x, 3.7, c.z + oz), 0.16, m.brass)
	# The Order of Stand-Down, lying sealed on the bed once it has been pressed.
	rt.order = L.box(root, "verdict_order", Vector3(c.x - 0.2, 1.23, c.z), Vector3(0.9, 0.02, 1.2), m.paper, false)
	# Racks of blank orders and wax.
	L.box(root, "verdict_order_rack", Vector3(b.end.x - 0.3, 1.6, b.end.z + 0.6), Vector3(0.5, 3.2, 1.0), m.dark_wood, false)
	for k in 5:
		L.box(root, "verdict_order_stack", Vector3(b.end.x - 0.3, 0.5 + float(k) * 0.6, b.end.z + 0.6), Vector3(0.46, 0.06, 0.8), m.paper, false)
	rt.press_label = _label(root, Vector3(b.position.x - 0.05, 2.9, c.z), -PI * 0.5, "", BRASS, 26)
	_label(root, Vector3(b.position.x - 0.05, 4.7, c.z), -PI * 0.5, "THE SEALING PRESS", Color("c8b89a"), 32)
	# The court lamp beside it, where a list could be burned.
	L.cylinder(root, "verdict_court_lamp_stand", Vector3(b.position.x - 0.3, 0.7, b.position.z - 0.6), 0.12, 1.4, m.iron, false, 8)
	L.cylinder(root, "verdict_court_lamp", Vector3(b.position.x - 0.3, 1.55, b.position.z - 0.6), 0.22, 0.4, m.lamp, false, 10)
	rt.ash_light = _omni(root, Vector3(b.position.x - 0.3, 1.9, b.position.z - 0.6), Color("ff8a40"), 2.2, 6.0)
	_omni(root, Vector3(b.position.x - 1.2, 3.0, c.z), Color("ffbe78"), 1.1, 8.0)


static func _build_lantern(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	_strut(root, "verdict_lantern_chain", LANTERN + Vector3.UP * 0.9, Vector3(LANTERN.x, WALL_H - 0.1, LANTERN.z), 0.05, m.iron, 6)
	var pivot := Node3D.new()
	pivot.name = "verdict_lantern"
	pivot.position = LANTERN
	root.add_child(pivot)
	L.cylinder(pivot, "verdict_lantern_cap", Vector3.UP * 0.75, 0.9, 0.2, m.iron, false, 8)
	L.cylinder(pivot, "verdict_lantern_base", Vector3.DOWN * 0.75, 0.75, 0.2, m.iron, false, 8)
	for i in 8:
		var a := TAU * float(i) / 8.0
		L.box(pivot, "verdict_lantern_rib", Vector3(sin(a) * 0.78, 0.0, cos(a) * 0.78), Vector3(0.08, 1.4, 0.08), m.iron, false)
	var glow := L.cylinder(pivot, "verdict_lantern_core", Vector3.ZERO, 0.55, 1.2, m.lamp, false, 8)
	rt.lantern_glow = glow.get_child(0)
	# The shuttered lens on one face throws the sweep.
	L.box(pivot, "verdict_lantern_lens", Vector3(0, 0, 0.86), Vector3(0.7, 0.7, 0.1), m.glass, false)
	var beam := SpotLight3D.new()
	beam.name = "verdict_sweep_beam"
	beam.position = Vector3(0, 0, 0.9)
	beam.rotation = Vector3(-0.85, 0.0, 0.0)
	beam.rotation.y = PI
	beam.spot_range = 16.0
	beam.spot_angle = 18.0
	beam.light_energy = 1.2
	pivot.add_child(beam)
	rt.beam = beam
	# A faint visible cone during the sweep (kept short to stay inside the hall).
	var cone_holder := Node3D.new()
	cone_holder.name = "verdict_sweep_cone"
	cone_holder.position = Vector3(0, 0, 0.9)
	pivot.add_child(cone_holder)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 2.0
	cm.height = 7.0
	cone.mesh = cm
	cone.material_override = m.cone
	cone.rotation.x = -0.72
	cone.position = Vector3(0, -2.6, 2.2)
	cone_holder.add_child(cone)
	rt.cone = cone_holder
	rt.lantern = pivot
	_omni(root, LANTERN + Vector3.DOWN * 1.4, Color("ffcf80"), 1.3, 14.0)


static func _figure(root: Node3D, n: String, at: Vector3, height: float, body: Material, m: Dictionary, face_to: Vector3) -> Node3D:
	var f := Node3D.new()
	f.name = n
	f.position = at
	root.add_child(f)
	var d := face_to - at
	f.rotation.y = atan2(d.x, d.z)
	var coat := _sphere(f, "coat", Vector3.UP * height * 0.55, height * 0.19, body)
	coat.scale = Vector3(0.91, 1.62, 0.73)
	L.cylinder(f, "hem", Vector3.UP * height * 0.36, height * 0.159, height * 0.23, body)
	var head := Vector3.UP * height * 0.88
	_sphere(f, "hood", head + Vector3(0, 0.03, -0.046), height * 0.131, body)
	_sphere(f, "face", head + Vector3(0, 0, height * 0.06), height * 0.09, m.skin)
	for side: float in [-1.0, 1.0]:
		var arm := L.cylinder(f, "sleeve", Vector3(side * 0.168, 0.608, 0.045) * height, height * 0.061, height * 0.32, body)
		arm.rotation.x = -0.34
		L.cylinder(f, "boot", Vector3(side * 0.076, 0.15, 0.0) * height, height * 0.071, height * 0.3, m.iron)
	return f


static func _build_people(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var dc := DOCK_BOX.get_center()
	rt.orla = _figure(root, "Orla", Vector3(dc.x + 0.6, 0.16, dc.z - 0.6), 1.55, m.lampcoat, m, DOCK_USE)
	rt.joss = _figure(root, "Joss", Vector3(dc.x - 0.4, 0.16, dc.z + 1.2), 1.35, m.boy, m, DOCK_USE)
	Cast.swap(_figure(root, "DockGuard", Vector3(DOCK_BOX.end.x + 0.8, 0.0, DOCK_BOX.position.z - 0.9), 1.9, m.watch, m, ENTRY), "watch_guard", 2.35)
	# Freed, they stand in the aisle with their ward.
	rt.orla_free = _figure(root, "OrlaFree", Vector3(-1.6, 0.0, -29.2), 1.55, m.lampcoat, m, ENTRY)
	rt.joss_free = _figure(root, "JossFree", Vector3(-2.3, 0.0, -29.0), 1.35, m.boy, m, ENTRY)
	rt.rusk = _figure(root, "Rusk", RUSK, 1.85, m.watch, m, RUSK_USE)
	Cast.swap(_figure(root, "Clerk", Vector3(3.6, 0.0, -43.6), 1.6, m.coat, m, Vector3(0, 0, -36)), "court_clerk", 1.66)
	for side: float in [-1.0, 1.0]:
		var g := _figure(root, "BenchGuard", Vector3(side * 6.5, DAIS_BOX.end.y, -46.0), 1.9, m.watch, m, ENTRY)
		L.cylinder(g, "pike", Vector3(0.35, 1.3, 0.1), 0.03, 2.6, m.iron)
		Cast.swap(g, "watch_guard", 2.35)
	var patrol := _figure(root, "SweepPatrol", Vector3(-9.6, 0, -20), 1.9, m.watch, m, Vector3(-9.6, 0, -40))
	L.cylinder(patrol, "lantern_pole", Vector3(0.35, 1.5, 0.2), 0.03, 3.0, m.iron)
	_sphere(patrol, "lantern", Vector3(0.35, 3.0, 0.4), 0.16, m.sweep)
	Cast.swap(patrol, "watch_patrol", 1.96, ["lantern"])
	rt.patrol = patrol
	for name_and_look: Array in [[rt.orla, "orla", 1.62], [rt.orla_free, "orla", 1.62], [rt.joss, "joss", 1.38], [rt.joss_free, "joss", 1.38], [rt.rusk, "rusk", 1.9]]:
		Cast.swap(name_and_look[0], name_and_look[1], name_and_look[2])
	rt.mark_dock = L.box(root, "mark_dock", DOCK_USE + Vector3(-0.4, 2.6, 0), Vector3(0.14, 0.14, 0.14), m.marker, false)
	rt.mark_rusk = L.box(root, "mark_rusk", RUSK + Vector3(0, 2.5, 0), Vector3(0.14, 0.14, 0.14), m.marker, false)
