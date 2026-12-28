extends RefCounted

## CHAPTER XIV — THE FLESHWORKS: the Core, the north finale of ch14_flesh.
##
## Below the Hollow the machinery is grown, not forged. The Fleshworks is one
## living machine: it breathes through the west bellows, thinks through the
## east nerve loom, and at its heart the Core beats once every eight seconds.
## It grows the hearts that drive the Iron Line, and it grows eyes, whose sight
## it rents up a cable of optic nerve to XV, the City That Watches, which has
## been under martial law since the Hollow rose.
##
## This module owns two things:
##   arrival(game, st) — journal and dialogue for the moment Caelen first
##       comes down the train's feed pipe into the Fleshworks. No geometry.
##       The parent calls it once; repeat calls do nothing.
##   The Core chamber — x -16..16, z -54..-16, floor at y 0, with its own
##       floor, walls and roof. The only way in is the south opening on
##       z -16, x -3.5..3.5. The parent gates that opening on st.lung_done
##       (west breathing bellows) and st.loom_done (east nerve loom) and owns
##       travel and checkpoints. Nothing here draws outside the footprint.
##
## The parent drives the Core's pulse: st.pulse, a breathing phase 0..1 that
## wraps every eight seconds (intake below 0.5, exhale above). This module
## only reads it; the heart beats at the turn (0.5) and the Mother Valve
## stands open through the outbreath (0.5..1, plus a short grace). Without
## st.pulse it keeps its own eight-second phase. When the slip on the plate's
## hidden face is held (st.mark_held, set by flesh_mark.gd) the valve stays
## open through one missed breath, one full period, then beats as before.
##
## THE STORY. The Tender meets Caelen. The Mother Valve, read on the beat,
## holds Caelen's discovery: its key-plate is the first ward Varrow ever let
## him cut alone, at fourteen. Varrow said the practice pieces went to the
## melt. They came here, his master's mark struck over the apprentice's "C.",
## and the flesh learned the ward the way a vine learns a trellis. Every heart
## the Fleshworks grows, the engine's included, is grown on a lock Caelen cut
## as a boy. The City's Assessor, collecting the doubled sight lease, explains
## the eyes. Then the choice:
##   BLIND — file a notch into the optic valve, as he once notched the bell.
##           The sight stops. Every rented eye in the City closes. The Core
##           rests and grows no more hearts for the Line. The City is blind,
##           the Watch turns to soldiers and curfew, and the Assessor saw
##           his face.
##   KEY   — recut the Mother Valve true, finish the boy's piece, and strike
##           his own mark over Varrow's. The Core answers his ward: hearts
##           grow on, the City keeps watching, but no eye it rents will see
##           a man who carries the Key-and-Fork.
## Either way he returns up the feed pipe (z 36, parent space).
##
## Sets st.core_done = true and st.core_choice = "blind" | "key". Respects
## ch13_iron.engine_choice (ride: expected, the punched ticket opens the way;
## burn: unexpected, down a cold pipe), ch12_house.house_choice, mute Caelen
## (ch5_orchard.heart_choice "caelen": Ilse speaks for him) and the Hesk record
## (named only if public). State is JSON-safe, prefixed core_, read with
## defaults; runtime refs live in the build root's metadata (game.level_root).

const Cast := preload("res://scripts/cast.gd")
const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Twice = preload("res://scripts/chapters/asked_twice.gd")

const CHAPTER := "ch14_flesh"
const META_KEY := &"flesh_core"

const X_MIN := -16.0
const X_MAX := 16.0
const Z_MIN := -54.0
const Z_MAX := -16.0
const WALL_H := 9.0
const DOOR_HALF := 3.5
const DOOR_H := 5.0

const ENTRY := Vector3(0.0, 0.0, -17.5)
const FEED_PIPE := Vector3(0.0, 0.0, 36.0)
const CORE := Vector3(0.0, 0.0, -43.0)
const CORE_R := 3.4
const TENDER := Vector3(4.0, 0.0, -31.0)
const TENDER_USE := Vector3(3.0, 0.0, -29.4)
const ASSESSOR := Vector3(-9.0, 0.0, -30.5)
const ASSESSOR_USE := Vector3(-7.6, 0.0, -29.2)
const GUARD := Vector3(-11.0, 0.0, -31.6)
const LENS_BOX := AABB(Vector3(-15.6, 0.0, -43.0), Vector3(2.6, 4.5, 8.0))
const BLIND_USE := Vector3(-11.8, 0.0, -39.0)
const VALVE_BOX := AABB(Vector3(13.0, 0.0, -43.0), Vector3(2.6, 4.5, 8.0))
const VALVE_USE := Vector3(11.8, 0.0, -39.0)
const REACH := 1.4
const CONFIRM_TIME := 4.0
const BEAT := 0.5
const BEAT_GRACE := 1.5
const PERIOD := 8.0
const PULSE_KEY := "pulse"
const CHOICES := ["blind", "key"]

const FLESH := Color("c8505a")
const SINEW := Color("e39a8c")
const BRASS := Color("e6be82")
const NERVE := Color("f2e6a0")
const IRIS := Color("7fd0ff")
const WATCH_COL := Color("9fb4d8")
const TENDER_COL := Color("f0b8a8")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"core_arrived": false,
		"core_seen": false,
		"core_tender": false,
		"core_valve": false,
		"core_assessor": false,
		"core_done": false,
		"core_choice": "",
		"core_engine": "",
		"core_house": "",
	}


## Journal and dialogue for the first arrival down the train's feed pipe.
## Call once when the player first lands in the Fleshworks; repeats are no-ops.
static func arrival(game, st: Dictionary) -> void:
	_defaults(st)
	if bool(st.core_arrived):
		return
	st.core_arrived = true
	st.core_engine = _engine(game, st)
	st.core_house = _house(game)
	var rt := runtime(game)
	var body := ""
	if str(st.core_engine) == "burn":
		body = "The feed pipe was going cold. I went down it on my back, heels and elbows, and the walls stopped breathing round me halfway. Nobody was waiting at the bottom. The pipe opens into a hall the size of a cathedral and the walls are skin. Somewhere a heart is missing a beat it used to keep. That was the engine. That was me."
	else:
		body = "The feed pipe swallowed me. I don't know how else to say it. It was warm and it took me down in slow pulls, and my punched ticket went hot in my coat like a coal. At the bottom a valve the size of a door opened on its own and let me out. Someone down here was told an apprentice was coming in his master's seat."
	body += " The Fleshworks. Pipes grow out of the walls like roots. A bellows to the west, breathing; a loom to the east, threads lit like nerves. Every eight seconds the whole place beats once, and the ribs part above my head."
	match str(st.core_house):
		"keep":
			body += " My watch says twenty to seven. Down here it's the only clock."
		"burn":
			body += " The master's escapement stayed with the train. My pocket feels light without its tick."
	game._story_event("core_arrival", "THE FLESHWORKS", body, "THE FLESHWORKS")
	if str(st.core_engine) == "burn":
		_caelen(game, rt, "Nobody's expecting me. Good.",
			"He's wiping the pipe off his hands. Nobody down here is expecting him. He likes that.")
	else:
		_caelen(game, rt, "It let me in. Like it knew the shape of me.",
			"The valve opened for him by itself. He's staring at it like it knows him.")
	_say(game, rt, "A VOICE IN THE PIPES", "Breath first. Then thought. Then the heart will see you.", 4.2, TENDER_COL)


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_defaults(st)
	st.core_engine = _engine(game, st)
	st.core_house = _house(game)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
	var holder := Node3D.new()
	holder.name = "FleshCore"
	root.add_child(holder)
	var rt := {
		"holder": holder, "time": 0.0, "said": [], "pending": "", "pending_t": 0.0,
		"pulse": 0.0, "phase": 0.0, "beat_t": -100.0, "eyes": [], "leaflets": [], "mats": _make_mats(game),
		"mark_seen": bool(st.get("mark_held", false)), "missed": 0.0,
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_core(holder, rt)
	_build_lens(holder, rt)
	_build_valve(holder, rt)
	_build_people(holder, rt)
	_sync(st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	_read_pulse(st, rt)
	_note_mark(st, rt, dt)
	if not bool(st.core_seen) and _gates_open(st) and _inside(_player_pos(game)):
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
		return "THE CORE SLEEPS  •  BELLOWS AND LOOM FIRST"
	_read_pulse(st, rt)
	if _near(p, VALVE_USE):
		if bool(st.core_valve):
			return _choice_prompt(game, st, rt, "key", use)
		return _valve_prompt(game, st, rt, use)
	if _near(p, BLIND_USE):
		return _choice_prompt(game, st, rt, "blind", use)
	if _near(p, TENDER_USE):
		return _tender_prompt(game, st, rt, use)
	if _near(p, ASSESSOR_USE):
		return _assessor_prompt(game, st, rt, use)
	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("core_done", false)):
		return {"text": "RETURN BY THE FEED PIPE", "target": FEED_PIPE}
	if not bool(st.get("lung_done", false)):
		return {"text": "WAKE THE BREATHING BELLOWS  •  WEST", "target": ENTRY}
	if not bool(st.get("loom_done", false)):
		return {"text": "WAKE THE NERVE LOOM  •  EAST", "target": ENTRY}
	if not bool(st.get("core_seen", false)):
		return {"text": "ENTER THE CORE", "target": ENTRY}
	if not bool(st.get("core_tender", false)):
		return {"text": "SPEAK WITH THE TENDER", "target": TENDER_USE}
	if not bool(st.get("core_valve", false)):
		return {"text": "READ THE MOTHER VALVE ON THE OUTBREATH", "target": VALVE_USE}
	if not bool(st.get("core_assessor", false)):
		return {"text": "HEAR THE CITY'S ASSESSOR", "target": ASSESSOR_USE}
	return {"text": "BLIND THE CITY  WEST  •  KEY IT  EAST", "target": Vector3(0.0, 0.0, -35.0)}


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


## The Core's beat strength as this module last read it, 0..1 (1 at the turn).
static func pulse(game) -> float:
	var rt := runtime(game)
	return float(rt.get("pulse", 0.0)) if not rt.is_empty() else 0.0


# =============================================================================
# State helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k]
	for k: String in ["core_arrived", "core_seen", "core_tender", "core_valve", "core_assessor", "core_done"]:
		st[k] = bool(st[k])
	for k: String in ["core_choice", "core_engine", "core_house"]:
		st[k] = str(st[k]) if st[k] is String else ""
	if not str(st.core_engine) in ["ride", "burn"]:
		st.core_engine = ""
	if not str(st.core_house) in ["keep", "burn"]:
		st.core_house = ""
	if not CHOICES.has(str(st.core_choice)):
		st.core_choice = ""
	if bool(st.core_done) and str(st.core_choice).is_empty():
		st.core_choice = "key"
	if not str(st.core_choice).is_empty():
		st.core_done = true
	# Later steps imply the earlier ones.
	if bool(st.core_done):
		st.core_valve = true
		st.core_assessor = true
	if bool(st.core_valve) or bool(st.core_assessor):
		st.core_tender = true
	if bool(st.core_tender):
		st.core_seen = true
	if bool(st.core_seen):
		st.core_arrived = true


static func _gates_open(st: Dictionary) -> bool:
	return bool(st.get("lung_done", false)) and bool(st.get("loom_done", false))


static func _read_pulse(st: Dictionary, rt: Dictionary) -> void:
	var phase := fmod(float(rt.time), PERIOD) / PERIOD
	var v: Variant = st.get(PULSE_KEY)
	if v is float or v is int:
		phase = fposmod(float(v), 1.0)
	rt.phase = phase
	# The heart swells through the intake and beats at the turn (phase 0.5).
	rt.pulse = 0.5 - 0.5 * cos(TAU * phase)
	# The Mother Valve stands open through the outbreath.
	if phase >= BEAT:
		rt.beat_t = float(rt.time)


static func _on_beat(rt: Dictionary) -> bool:
	return float(rt.get("phase", 0.0)) >= BEAT or float(rt.time) - float(rt.beat_t) <= BEAT_GRACE


## The Mother Valve stands open on the beat, and through one missed breath
## when the slip on its hidden plate is held.
static func valve_open(st: Dictionary, rt: Dictionary) -> bool:
	return bool(st.get("core_tender", false)) and (_on_beat(rt) or float(rt.get("missed", 0.0)) > 0.0)


static func _note_mark(st: Dictionary, rt: Dictionary, dt: float) -> void:
	if bool(st.get("mark_held", false)) and not bool(rt.get("mark_seen", false)):
		rt["mark_seen"] = true
		rt["missed"] = PERIOD
	if float(rt.get("missed", 0.0)) > 0.0:
		rt["missed"] = maxf(0.0, float(rt.get("missed", 0.0)) - dt)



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
	var states: Variant = game.get("level_states") if game != null else null
	if states is Dictionary and (states as Dictionary).get(id) is Dictionary:
		return (states as Dictionary)[id]
	return {}


static func _engine(game, st: Dictionary) -> String:
	var e := str(_level(game, "ch13_iron").get("engine_choice", ""))
	if not e in ["ride", "burn"]:
		e = str(st.get("engine_choice", ""))
	if not e in ["ride", "burn"]:
		e = str(st.get("core_engine", ""))
	return e if e in ["ride", "burn"] else ""


static func _house(game) -> String:
	var h := str(_level(game, "ch12_house").get("house_choice", ""))
	return h if h in ["keep", "burn"] else ""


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
	if not bool(st.core_arrived):
		arrival(game, st)
	st.core_seen = true
	game._sound_at("choir_whisper", CORE + Vector3.UP * 5.0, 0.6)
	var body := "The Core. Breath and thought both run here: the bellows' pipes come in from the west wall, the loom's threads from the east, and they meet in a heart as tall as a house, sat on an iron plinth like an altar. Against the west wall a bank of eyes, dozens, every one open, every one looking up a cable of nerve that climbs through the roof. Against the east wall a valve of brass grown over with muscle, opening once a beat. Someone has put a desk down here. Someone has put a soldier by it."
	if str(st.core_engine) == "burn":
		body += " There's an empty cradle by the plinth, the size of the engine's heart, still warm."
	else:
		body += " By the plinth there's a cradle with a name-card on it: APPRENTICE. Mine."
	game._story_event("core_chamber", "THE CORE", body, "THE CORE")
	_caelen(game, rt, "It's watching. All of it. Every eye in here is looking somewhere else.",
		"He counted the eyes on the west wall. He stopped at forty.")
	_sync(st, rt)


static func _tender_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.core_done):
		if use:
			if str(st.core_choice) == "blind":
				_say(game, rt, "THE TENDER", "Go up. It's resting. First time in my life I've heard it rest.", 4.2, TENDER_COL)
			else:
				_say(game, rt, "THE TENDER", "Go up. It knows your hand now. It'll grow what you cut.", 4.2, TENDER_COL)
		return "[ E ] THE TENDER"
	if bool(st.core_tender):
		if use:
			_say(game, rt, "THE TENDER", "The valve opens on the outbreath. Read it when it's open. Not before.", 4.2, TENDER_COL)
		return "[ E ] ASK THE TENDER"
	if use:
		_meet_tender(game, st, rt)
	return "[ E ] SPEAK WITH THE TENDER" if not _mute(game) else "[ E ] STAND BEFORE THE TENDER"


static func _meet_tender(game, st: Dictionary, rt: Dictionary) -> void:
	st.core_tender = true
	game._sound_at("valve_breath", TENDER + Vector3.UP * 1.4, 0.8)
	var body := "The Tender is an old woman whose forearms go into the pipework past the elbow. She doesn't take them out to greet anyone. She has tended the Core since before the Hollow rose. It grows the hearts the Iron Line runs on, she says, and it grows eyes, and the eyes are rented. The rent keeps the soldiers off her. Mostly."
	if str(st.core_engine) == "burn":
		body += " She knew what I'd done before I said a word. The engine's heart was one of hers. She felt it choke."
		_say(game, rt, "THE TENDER", "You came down a cold pipe. That was one of mine you burned up there.", 4.4, TENDER_COL)
		_say(game, rt, "THE TENDER", "No. Don't. It was a kind heart and it hated that fire. I'm not sorry.", 4.4, TENDER_COL)
	else:
		body += " She had been told to expect me: Varrow's apprentice, in his master's seat. She looked at my hands, not my face."
		_say(game, rt, "THE TENDER", "Varrow's apprentice. The ticket said. Mind your feet, it's all alive.", 4.4, TENDER_COL)
		_say(game, rt, "THE TENDER", "Your engine's heart sends its love. It dreams of here, you know.", 4.0, TENDER_COL)
	if _level(game, "ch13_iron").get("heart_felt", false):
		_say(game, rt, "THE TENDER", "That was your hand on the grate, then. I felt it here.", 4.0, TENDER_COL)
	if _mute(game):
		_say(game, rt, "THE TENDER", "Quiet one. Good. It hears better when nobody talks over it.", 3.8, TENDER_COL)
	_say(game, rt, "THE TENDER", "Read the Mother Valve. It's been waiting for someone with your hands.", 4.4, TENDER_COL)
	game._story_event("core_tender", "THE TENDER", body, "THE TENDER  •  JOURNAL")
	_sync(st, rt)


static func _valve_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if not bool(st.core_tender):
		return "THE MOTHER VALVE  •  THE TENDER FIRST"
	if not valve_open(st, rt):
		if use:
			game._message("THE VALVE IS SHUT  •  WAIT FOR THE OUTBREATH", 2.5)
		return "THE MOTHER VALVE IS SHUT  •  WAIT FOR THE OUTBREATH"
	if use:
		_read_valve(game, st, rt)
		return ""
	return "[ E ] READ THE MOTHER VALVE  •  IT IS OPEN"


## Caelen's discovery: the Fleshworks grows every heart on his boyhood ward.
static func _read_valve(game, st: Dictionary, rt: Dictionary) -> void:
	st.core_valve = true
	game._sound_at("key_turn", VALVE_USE + Vector3.UP * 1.6, 0.9)
	_shake(game, 0.05)
	var body := "On the outbreath the valve opened and I put my hand inside, and my fingers knew it before I did. There's a key-plate in the brass, under the muscle. Three leaves and a notch-step. It's the first ward Master Varrow ever let me cut alone. I was fourteen. He said my practice pieces went to the melt."
	body += " They came here. The flesh grows round them, and learns the shape, and beats it. Every heart the Fleshworks has grown in thirty years is grown on a lock I cut as a boy. The engine's heart. All of them. My first mark is still on the plate, a small C. Struck over it, deep, in his hand: ANSEL VARROW, MASTER."
	match str(st.core_house):
		"keep":
			body += " Pinned behind the plate there's a delivery note in his writing, dated the evening the clocks stopped. Twenty to seven. ONE APPRENTICE, TO FOLLOW."
		"burn":
			body += " There's a socket in the plate the size of a watch movement. The escapement I gave the train's regulator was cut to fit it. He was building toward this the whole time."
	game._story_event("core_valve", "THE MOTHER VALVE", body, "THE MOTHER VALVE  •  JOURNAL")
	_caelen(game, rt, "These are mine. ...He told me they went to the melt.",
		"He has his hand inside the valve and he won't take it out. He says the lock is his. He cut it at fourteen.")
	_say(game, rt, "THE TENDER", "Thirty years it's beat your shape. Did you never wonder why hearts like you?", 4.6, TENDER_COL)
	_sync(st, rt)


static func _assessor_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.core_done):
		return "THE ASSESSOR'S DESK  •  EMPTY" if str(st.core_choice) == "blind" else "THE ASSESSOR SIGNS THE LEASE"
	if not bool(st.core_tender):
		return "THE ASSESSOR IS COUNTING  •  THE TENDER FIRST"
	var first := not bool(st.core_assessor)
	if use:
		st.core_assessor = true
		_assessor(game, st, rt, first)
		_sync(st, rt)
	return "[ E ] HEAR THE ASSESSOR OF THE WATCH" if first else "[ E ] ASK THE ASSESSOR AGAIN"


static func _assessor(game, st: Dictionary, rt: Dictionary, first: bool) -> void:
	_say(game, rt, "ASSESSOR RUSK", "The City is under martial law. Has been since the second rising.", 4.2, WATCH_COL)
	_say(game, rt, "ASSESSOR RUSK", "Every lamp-post up there has an eye in it, and every eye came from this room.", 4.6, WATCH_COL)
	_say(game, rt, "ASSESSOR RUSK", "We doubled the lease. Order costs sight. Don't touch my cable.", 4.2, WATCH_COL)
	var hesk := _hesk(game)
	if hesk == Hesk.PUBLIC:
		_say(game, rt, "ASSESSOR RUSK", "A Mara Hesk has been asking for her daughter out loud. She's on my list now.", 4.6, WATCH_COL)
	if not first:
		return
	var body := "The Assessor of the Watch keeps a desk at the foot of the eye-bank, with a ledger, a lamp and a soldier. The City That Watches buys its sight from the Core by the eye and the hour. Since the Hollow rose it has shut its gates and put itself under the Watch, and the Watch sees through these eyes: lamp-posts, doorframes, the backs of shop signs. The lease paid for the Tender's peace and for the hearts of the Line. Nobody asked the Core."
	if hesk == Hesk.PUBLIC:
		body += " On the page he had open: HESK, MARA. TO BE WATCHED. She asked for Pip out loud and the City heard."
	elif hesk == Hesk.PRIVATE:
		body += " One line on his page was in a hand he couldn't read. He'd marked it UNKNOWN and moved on."
	game._story_event("core_assessor", "THE SIGHT LEASE", body, "THE SIGHT LEASE  •  JOURNAL")
	_caelen(game, rt, "And they never look down here. Not once.",
		"He looked at the eyes, then at the ledger. Nobody up there ever looks down here, he says.")


static func _choice_prompt(game, st: Dictionary, rt: Dictionary, choice: String, use: bool) -> String:
	if bool(st.core_done):
		if choice == "blind":
			return "THE EYES ARE SHUT" if str(st.core_choice) == "blind" else "THE EYES WATCH  •  NOT YOU"
		return "THE VALVE IS NOTCHED" if str(st.core_choice) == "blind" else "THE VALVE BEARS YOUR MARK"
	if not bool(st.core_tender):
		return "THE EYE-BANK  •  THE TENDER FIRST" if choice == "blind" else "THE MOTHER VALVE  •  THE TENDER FIRST"
	if not bool(st.core_valve):
		return "THE EYES ARE OPEN  •  READ THE VALVE FIRST"
	if not bool(st.core_assessor):
		return "THE OPTIC CABLE  •  HEAR THE ASSESSOR FIRST" if choice == "blind" else "YOUR WARD  •  HEAR THE ASSESSOR FIRST"
	var talk := Twice.cut_in(game, "THE OPTIC CABLE" if choice == "blind" else "YOUR WARD", use)
	if not talk.is_empty():
		return talk
	var label := "BLIND  •  NOTCH THE OPTIC VALVE" if choice == "blind" else "KEY  •  RECUT THE VALVE IN YOUR MARK"
	if use:
		if str(rt.pending) == choice and float(rt.time) - float(rt.pending_t) <= CONFIRM_TIME:
			_complete(game, st, rt, choice)
			return ""
		rt.pending = choice
		rt.pending_t = float(rt.time)
		game._message("PRESS AGAIN TO " + ("BLIND THE CITY" if choice == "blind" else "KEY THE VALVE TO YOU"), CONFIRM_TIME)
	if str(rt.pending) == choice:
		return "[ E ] CONFIRM  •  " + label
	return "[ E ] " + label


static func _complete(game, st: Dictionary, rt: Dictionary, choice: String) -> void:
	st.core_choice = choice
	st.core_done = true
	rt.pending = ""
	var engine := str(st.core_engine)
	var hesk := _hesk(game)
	var body := ""
	if choice == "blind":
		game._sound_at("quench_hiss", BLIND_USE + Vector3.UP * 2.0, 0.7)
		_shake(game, 0.1)
		body = "I filed a notch into the optic valve, a hairline, the same cut I put in the bell's governor once. Last time it slipped too late and people died of it. This time it slipped at once. The sight stopped going up. One by one the eyes on the wall closed, like a ward going to sleep, and the Core's beat went long and slow. The Tender laughed. She says it hasn't rested since it was planted."
		body += " It won't grow hearts for the Line now. It doesn't owe anybody anything."
		if engine == "burn":
			body += " The Iron Line stays dead in the snow. I killed its last heart and now its mother."
		else:
			body += " Up on the line the engine's heart will beat on alone until it stops. There won't be another."
		body += " The Assessor stood at his desk with his lamp held up to the eye-bank as if he could light them open. Then he looked at me, properly, for a long time, and went up the cable stair shouting for soldiers."
		_say(game, rt, "ASSESSOR RUSK", "Every lamp in the City just went dark. You have no idea what you've let loose.", 4.6, WATCH_COL)
		_say(game, rt, "THE TENDER", "Listen to it. That's sleeping. That's what that sounds like.", 4.2, TENDER_COL)
		_caelen(game, rt, "I notched one lock to save people once. Let's see if I can do it right.",
			"He filed it. He says last time he notched a lock it was too late. Not this time.")
	else:
		game._sound_at("key_turn", VALVE_USE + Vector3.UP * 1.6, 1.0)
		_shake(game, 0.06)
		body = "I finished it. The boy's piece: the leaves were rough and the notch-step was cut too fast, and I trued them on the beat, one stroke each, the way he never let me. Then I struck my mark over his. KEY-AND-FORK, CAELEN. The valve closed on my hand like a handshake and the Core's beat changed, just slightly, to the tick I keep."
		body += " It will grow hearts on my ward still. I know that now and I'm choosing it. It will rent its eyes to the City still. But nothing grown on my ward will look at a man carrying my mark. The City will watch everyone. It won't see me."
		if engine == "burn":
			body += " In the empty cradle by the plinth a new heart started, the size of a fist. The Tender says the Line will have an engine again by spring."
		else:
			body += " Up on the line the engine's heart turned over in its sleep. It keeps my time now."
		if hesk == Hesk.PUBLIC:
			body += " The Assessor's page still says HESK, MARA. TO BE WATCHED. I can walk unseen. She can't."
		body += " The Assessor signed his renewal without looking up. He never saw me at all."
		_say(game, rt, "ASSESSOR RUSK", "Lease renewed. Strange. I could've sworn there were two of you.", 4.2, WATCH_COL)
		_say(game, rt, "THE TENDER", "It knows your hand now. Mind what you cut with it.", 4.0, TENDER_COL)
		_caelen(game, rt, "He signed my work for thirty years. Not any more.",
			"He struck his mark over the old man's. He won't let anyone sign his work again.")
	match str(st.core_house):
		"keep":
			body += " My watch still says twenty to seven. The note said ONE APPRENTICE, TO FOLLOW. I did, Master. Not the way you meant."
		"burn":
			body += " The socket in the plate stays empty. His escapement rides north on the train without it."
	game._story_event("core_" + choice, "THE FLESHWORKS", body, "")
	_city(game, choice, hesk)
	_banner(game, "THE CITY GOES BLIND" if choice == "blind" else "THE VALVE BEARS YOUR MARK", IRIS if choice == "blind" else BRASS)
	game._message("NORTH OPTIC LIFT  •  THE CITY THAT WATCHES", 5.0)
	_sync(st, rt)


## The thread toward Chapter XV. Story only: no transition.
static func _city(game, choice: String, hesk: String) -> void:
	var body := "The optic cable goes up through the roof, through the root of the Hollow, and on north to the City That Watches. Gates shut, curfew bells, the Watch on every corner."
	if choice == "blind":
		body += " Tonight the City is blind for the first time in thirty years. The Watch will make up for it with soldiers, lanterns and informers, and the Assessor has my face. Every door up there will be locked against me. Most of them will be locks I recognise."
	else:
		body += " Tonight it watches as hard as ever, and every eye it owns will slide off me like water. I can walk into the City past every post. Everyone I talk to, though, they'll see. They'll see who I talk to."
	if hesk == Hesk.PUBLIC:
		body += " Mara Hesk is going there to ask for Pip. Somebody should be there when she does."
	game._story_event("core_city", "THE CITY THAT WATCHES", body, "THE CITY THAT WATCHES  •  JOURNAL")


# =============================================================================
# Runtime visuals
# =============================================================================

static func _animate(st: Dictionary, rt: Dictionary) -> void:
	var p := float(rt.pulse)
	var resting := str(st.core_choice) == "blind"
	var heart: Variant = rt.get("heart")
	if heart is Node3D and is_instance_valid(heart):
		rt.tissue.set_shader_parameter("beat",p)
		(heart as Node3D).scale = Vector3.ONE * (1.0 + (0.04 if resting else 0.09) * p)
	var light: Variant = rt.get("core_light")
	if light is OmniLight3D and is_instance_valid(light):
		(light as OmniLight3D).light_energy = (1.2 if resting else 1.6) + 2.4 * p
	var open := valve_open(st, rt)
	var i := 0
	for leaf: Variant in rt.leaflets:
		if leaf is Node3D and is_instance_valid(leaf):
			var nd := leaf as Node3D
			nd.rotation.z = (0.9 if open else 0.0) * (1.0 if i % 2 == 0 else -1.0)
		i += 1


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var blind := str(st.core_choice) == "blind"
	var keyed := str(st.core_choice) == "key"
	for e: Variant in rt.eyes:
		if e is MeshInstance3D and is_instance_valid(e):
			(e as MeshInstance3D).material_override = rt.mats.lid if blind else rt.mats.iris
	var cable: Variant = rt.get("cable")
	if cable is Node3D and is_instance_valid(cable) and cable.get_child_count() > 0:
		(cable.get_child(0) as MeshInstance3D).material_override = rt.mats.dead_nerve if blind else rt.mats.nerve
	var plate: Variant = rt.get("plate_label")
	if plate is Label3D and is_instance_valid(plate):
		plate.text = "KEY-AND-FORK\nCAELEN" if keyed else ("C.\nANSEL VARROW, MASTER" if bool(st.core_valve) else "MOTHER VALVE")
	var cradle: Variant = rt.get("cradle_heart")
	if cradle is Node3D and is_instance_valid(cradle):
		(cradle as Node3D).visible = keyed and str(st.core_engine) == "burn"
	var card: Variant = rt.get("cradle_card")
	if card is Label3D and is_instance_valid(card):
		card.text = "" if str(st.core_engine) == "burn" else "APPRENTICE"
	var guard: Variant = rt.get("guard")
	if guard is Node3D and is_instance_valid(guard):
		(guard as Node3D).visible = not blind
	var vey: Variant = rt.get("assessor")
	if vey is Node3D and is_instance_valid(vey):
		(vey as Node3D).visible = not blind
	var marks := {"mark_tender": not bool(st.core_tender),
		"mark_valve": bool(st.core_tender) and not bool(st.core_valve),
		"mark_assessor": bool(st.core_tender) and not bool(st.core_assessor)}
	for k: String in marks:
		var m: Variant = rt.get(k)
		if m is Node3D and is_instance_valid(m):
			(m as Node3D).visible = bool(st.core_seen) and bool(marks[k]) and not bool(st.core_done)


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
		"floor": gm.get("floor", _mat(Color("5e4244"), 0.0, 1.0, 0.05, 0.78)),
		"wall": gm.get("basalt", _mat(Color("4c3438"), 0.0, 1.0, 0.05, 0.85)),
		"stone": gm.get("stone", _mat(Color("6b625c"), 0.0, 1.0, 0.05, 0.84)),
		"grime": gm.get("dark", _mat(Color("2e2629"), 0.0, 1.0, 0.08, 0.88)),
		"ivory": _mat(Color("c7b89c"), 0.0, 1.0, 0.04, 0.62),
		"rib": _mat(Color("bca992"), 0.0, 1.0, 0.05, 0.58),
		"flesh": _mat(Color("9e2c38"), 0.34, 1.0, 0.08, 0.36),
		"artery": _mat(Color("541824"), 0.12, 1.0, 0.10, 0.40),
		"dark_flesh": _mat(Color("3f1b24"), 0.0, 1.0, 0.05, 0.64),
		"brass": gm.get("brass", _mat(BRASS, 0.0, 1.0, 0.82, 0.30)),
		"copper": gm.get("copper", _mat(Color("4f8a78"), 0.0, 1.0, 0.55, 0.44)),
		"iron": gm.get("iron", _mat(Color("2c2f36"), 0.0, 1.0, 0.80, 0.45)),
		"nerve": _mat(Color("e8ce7c"), 0.82, 1.0, 0.05, 0.35),
		"dead_nerve": _mat(Color("5c574a"), 0.0, 1.0, 0.0, 0.90),
		"iris": _mat(IRIS, 1.8),
		"lid": _mat(Color("6e4044"), 0.0, 1.0, 0.0, 0.72),
		"sclera": _mat(Color("e8dfd0"), 0.12, 1.0, 0.0, 0.42),
		"lamp": _mat(Color("ffcf80"), 1.65, 1.0, 0.0, 0.30),
		"wood": gm.get("timber", _mat(Color("7a5c44"))),
		"skin": _mat(Color("d8b89a")),
		"watch": _mat(Color("39465e")),
		"apron": _mat(Color("7a6a60")),
		"marker": _mat(TENDER_COL, 2.0, 0.8),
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


static func _build_shell(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var zc := (Z_MIN + Z_MAX) * 0.5
	var zl := Z_MAX - Z_MIN
	var xl := X_MAX - X_MIN
	L.slab(root, "core_floor", Rect2(X_MIN, Z_MIN, xl, zl), 0.0, m.floor, 0.6)
	for side: float in [-1.0, 1.0]:
		L.box(root, "core_side_wall", Vector3(side * (X_MAX - 0.2), WALL_H * 0.5, zc), Vector3(0.4, WALL_H, zl), m.wall)
		var sw := X_MAX - DOOR_HALF
		L.box(root, "core_south_wall", Vector3(side * (DOOR_HALF + sw * 0.5), WALL_H * 0.5, Z_MAX - 0.2), Vector3(sw, WALL_H, 0.4), m.wall)
		# Sinew jambs either side of the opening.
		L.cylinder(root, "core_jamb", Vector3(side * (DOOR_HALF + 0.35), DOOR_H * 0.5, Z_MAX - 0.5), 0.3, DOOR_H, m.rib)
		# Decorative brass jamb collars & carved wall wainscoting (strictly non-colliding).
		for jy: float in [0.45, 2.5, 4.75]:
			L.cylinder(root, "core_jamb_band", Vector3(side * (DOOR_HALF + 0.35), jy, Z_MAX - 0.5), 0.36, 0.16, m.brass, false, 10)
		L.box(root, "core_dado", Vector3(side * (X_MAX - 0.48), 0.72, zc), Vector3(0.14, 1.44, zl - 1.2), m.grime, false)
		L.box(root, "core_dado_rail", Vector3(side * (X_MAX - 0.52), 1.48, zc), Vector3(0.22, 0.12, zl - 1.2), m.brass, false)
		L.box(root, "core_cornice", Vector3(side * (X_MAX - 0.56), WALL_H - 0.36, zc), Vector3(0.32, 0.26, zl - 1.0), m.stone, false)
		L.box(root, "core_upper_pipe", Vector3(side * (X_MAX - 0.78), 7.65, zc), Vector3(0.18, 0.18, zl - 1.6), m.copper, false)
	L.box(root, "core_north_wall", Vector3(0, WALL_H * 0.5, Z_MIN + 0.2), Vector3(xl, WALL_H, 0.4), m.wall)
	L.box(root, "core_lintel", Vector3(0, (DOOR_H + WALL_H) * 0.5, Z_MAX - 0.2), Vector3(DOOR_HALF * 2.0, WALL_H - DOOR_H, 0.4), m.wall)
	L.box(root, "core_roof", Vector3(0, WALL_H + 0.2, zc), Vector3(xl, 0.4, zl), m.dark_flesh)
	# Entry arch brass lintel molding (non-colliding).
	L.box(root, "core_lintel_trim", Vector3(0, DOOR_H + 0.12, Z_MAX - 0.48), Vector3(DOOR_HALF * 2.0 + 1.2, 0.22, 0.22), m.brass, false)
	_label(root, Vector3(0, DOOR_H + 0.9, Z_MAX - 0.45), PI, "THE CORE", SINEW, 56)

	# Longitudinal ceiling spine beam & flanking iron purlins for overhead vault depth (non-colliding).
	L.box(root, "core_spine_beam", Vector3(0.0, WALL_H - 0.24, zc), Vector3(0.65, 0.42, zl - 1.2), m.grime, false)
	for side: float in [-1.0, 1.0]:
		L.box(root, "core_purlin", Vector3(side * 6.8, WALL_H - 0.22, zc), Vector3(0.32, 0.34, zl - 1.2), m.iron, false)
		L.box(root, "core_aisle_strip", Vector3(side * 2.6, 0.015, -27.2), Vector3(0.10, 0.02, 21.0), m.brass, false)

	# Vaulted ivory-and-brass cathedral ribs with stepped plinths, collars & wall sconces (non-colliding arch work).
	var z := Z_MAX - 3.0
	var rib_idx := 0
	while z > Z_MIN + 1.5:
		for side: float in [-1.0, 1.0]:
			var px := side * (X_MAX - 0.7)
			L.cylinder(root, "core_rib_post", Vector3(px, WALL_H * 0.5, z), 0.3, WALL_H, m.rib)
			# Grounded iron/stone pier plinth & brass collar rings (non-colliding).
			L.box(root, "core_rib_plinth", Vector3(side * (X_MAX - 0.72), 0.55, z), Vector3(0.86, 1.10, 0.92), m.grime, false)
			L.box(root, "core_rib_plinth_cap", Vector3(side * (X_MAX - 0.72), 1.14, z), Vector3(0.94, 0.12, 0.98), m.brass, false)
			for cy: float in [2.6, 4.6, 7.6]:
				L.cylinder(root, "core_rib_collar", Vector3(px, cy, z), 0.37, 0.16, m.brass, false, 10)
			# Curved segmented ivory vault rib springing from y = 4.6 up to the ceiling spine at y = 8.65!
			var prev := Vector3(px - side * 0.1, 4.6, z)
			for seg in range(1, 7):
				var u := float(seg) / 6.0
				var cur := Vector3(
					lerpf(px - side * 0.1, 0.0, u),
					4.6 + 4.05 * sin(u * PI * 0.5),
					z
				)
				_strut(root, "core_vault_seg", prev, cur, lerpf(0.24, 0.17, u), m.ivory, 8)
				if seg == 3:
					L.cylinder(root, "core_vault_band", cur, 0.26, 0.16, m.brass, false, 8)
				prev = cur
			# Flanking wall-mounted brass pressure sconces on alternating bays.
			if rib_idx % 2 == 0 and z > -46.0:
				var sx := px - side * 0.55
				var sy := 3.4 if rib_idx % 4 == 0 else 4.2
				L.box(root, "core_sconce_arm", Vector3(px - side * 0.32, sy, z), Vector3(0.55, 0.12, 0.14), m.iron, false)
				L.cylinder(root, "core_sconce_cup", Vector3(sx, sy - 0.12, z), 0.16, 0.12, m.brass, false, 8)
				L.cylinder(root, "core_sconce_glow", Vector3(sx, sy + 0.16, z), 0.11, 0.42, m.lamp, false, 8)
		# Brass keystone boss at the vault apex.
		L.box(root, "core_keystone", Vector3(0.0, 8.62, z), Vector3(0.88, 0.42, 0.72), m.brass, false)
		z -= 5.0
		rib_idx += 1

	# Monumental North Apse Organ-Pipe & Ivory Altar Screen behind the Heart (z = -53.3..-52.3, non-colliding).
	L.box(root, "core_apse_plinth", Vector3(0.0, 0.85, Z_MIN + 0.95), Vector3(23.0, 1.70, 1.10), m.grime, false)
	L.box(root, "core_apse_ledge", Vector3(0.0, 1.76, Z_MIN + 1.00), Vector3(23.4, 0.14, 1.24), m.brass, false)
	L.box(root, "core_apse_screen", Vector3(0.0, 5.10, Z_MIN + 0.62), Vector3(21.6, 6.80, 0.36), m.grime, false)
	_torus(root, "core_apse_halo_out", Vector3(0.0, 5.2, Z_MIN + 1.05), 4.15, 0.16, m.brass, Vector3(PI * 0.5, 0.0, 0.0), 28)
	_torus(root, "core_apse_halo_in", Vector3(0.0, 5.2, Z_MIN + 1.02), 3.35, 0.10, m.ivory, Vector3(PI * 0.5, 0.0, 0.0), 24)
	for side: float in [-1.0, 1.0]:
		# Tall carved ivory apse pilasters framing the organ screen.
		for ax: float in [4.8, 10.6]:
			L.cylinder(root, "core_apse_pilaster", Vector3(side * ax, 4.6, Z_MIN + 1.15), 0.38, 8.4, m.ivory, false, 10)
			for cy: float in [1.8, 5.0, 8.2]:
				L.cylinder(root, "core_apse_ring", Vector3(side * ax, cy, Z_MIN + 1.15), 0.45, 0.18, m.brass, false, 10)
		# Tiered brass & iron organ pipes flanking the Heart backdrop!
		for k in 6:
			var px := side * (5.6 + float(k) * 0.82)
			var ph := 6.6 - absf(float(k) - 2.0) * 0.72
			var pmat: Material = m.brass if k % 2 == 0 else m.copper
			L.cylinder(root, "core_apse_pipe", Vector3(px, 1.85 + ph * 0.5, Z_MIN + 1.12), 0.22, ph, pmat, false, 10)
			L.cylinder(root, "core_apse_pipe_cap", Vector3(px, 1.85 + ph + 0.08, Z_MIN + 1.12), 0.25, 0.16, m.iron, false, 10)
	# Vertical central organ pipes rising behind the halo.
	for k in 5:
		var px := (float(k) - 2.0) * 0.92
		var ph := 6.4 - absf(float(k) - 2.0) * 0.55
		L.cylinder(root, "core_center_pipe", Vector3(px, 1.85 + ph * 0.5, Z_MIN + 0.92), 0.20, ph, m.iron, false, 8)
		L.cylinder(root, "core_center_pipe_tip", Vector3(px, 1.85 + ph + 0.12, Z_MIN + 0.92), 0.23, 0.14, m.brass, false, 8)

	# Grounded arterial floor conduits radiating from the plinth with brass floor clamps (walk-over, non-colliding).
	for i in 6:
		var a := float(i) / 6.0 * TAU + 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		var vein := L.cylinder(root, "core_vein", CORE + dir * 6.5 + Vector3.UP * 0.06, 0.12, 6.0, m.artery)
		vein.rotation = Vector3(PI * 0.5, -a + PI * 0.5, 0)
		for dist: float in [4.2, 6.2, 8.2]:
			var clamp_n := L.box(root, "core_vein_clamp", CORE + dir * dist + Vector3.UP * 0.08, Vector3(0.36, 0.15, 0.16), m.brass, false)
			clamp_n.rotation.y = -a + PI * 0.5

	# Varied atmospheric + rim lighting (cool cyan west / warm brass east / amber north rim behind Heart).
	_omni(root, Vector3(-8.2, 5.2, -23.5), Color("7cb8d0"), 1.15, 14.0)
	_omni(root, Vector3(8.2, 5.2, -23.5), Color("ffc288"), 1.25, 14.0)
	_omni(root, Vector3(-10.8, 3.2, -39.0), Color("70cbff"), 1.65, 12.5)
	_omni(root, Vector3(0.0, 8.0, -31.0), Color("b86a78"), 1.05, 16.0)
	_omni(root, CORE + Vector3(0.0, 5.6, -5.8), Color("ffad5c"), 2.45, 16.0)


static func _build_core(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	L.cylinder(root, "core_plinth", CORE + Vector3.UP * 1.2, CORE_R, 2.4, m.iron, true, 16)
	L.cylinder(root, "core_plinth_rim", CORE + Vector3.UP * 2.45, CORE_R + 0.1, 0.12, m.brass, false, 16)
	var heart := Node3D.new()
	heart.name = "CoreHeart"
	heart.position = CORE + Vector3.UP * 5.2
	root.add_child(heart)
	# The brass cage is fixed. The lobes swell between its uprights.
	var trim = preload("res://scripts/chapters/cathedral_crossing.gd")
	for h in [.38,1.85,2.32,7.9]:
		trim._ring(root, CORE + Vector3.UP*h, 3.42, m.brass, .08)
	for i in 24:
		var a := TAU*i/24.
		var radial := Vector3(sin(a),0,cos(a))
		L.cylinder(root,"key_pin",CORE+radial*3.38+Vector3.UP*1.15,.09,1.52,m.brass,false,8)
		if i%4==2:
			L.cylinder(root,"heart_strut",CORE+radial*3.36+Vector3.UP*5.21,.095,5.44,m.brass,false,10)
			for h in [2.77,7.65]:
				L.cylinder(root,"ferrule",CORE+radial*3.36+Vector3.UP*h,.19,.24,m.rib,false,10)
	trim._ring(root,CORE+Vector3.UP*5.2,3.05,m.brass,.095).rotation.z=.33
	trim._ring(root,CORE+Vector3.UP*5.2,3.11,m.brass,.065).rotation.z=-.33
	rt.tissue = ShaderMaterial.new()
	rt.tissue.shader = preload("res://shaders/mother_valve.gdshader")
	rt.heart = heart
	_sphere(heart, "core_heart", Vector3.ZERO, 2.4, rt.tissue)
	_sphere(heart, "core_lobe", Vector3(1.3, 0.6, 0.4), 1.4, rt.tissue)
	_sphere(heart, "core_lobe", Vector3(-1.2, 0.9, -0.3), 1.3, rt.tissue)
	_sphere(heart, "core_lobe", Vector3(0.2, -1.4, 0.6), 1.2, m.dark_flesh)
	# Non-colliding concentric brass-and-iron plinth floor apron rings.
	_torus(root, "core_apron_in", CORE + Vector3.UP * 0.04, 3.68, 0.09, m.brass, Vector3.ZERO, 28)
	_torus(root, "core_apron_out", CORE + Vector3.UP * 0.03, 4.45, 0.07, m.iron, Vector3.ZERO, 32)
	# Arteries into the roof with brass ceiling collars, plus curved radial suspension tendons (non-colliding).
	for x: float in [-1.0, 0.8]:
		L.cylinder(root, "core_artery", CORE + Vector3(x, 8.0, 0.0), 0.42, 2.0, m.artery)
		L.cylinder(root, "core_artery_collar", CORE + Vector3(x, 8.78, 0.0), 0.56, 0.24, m.brass, false, 12)
		L.cylinder(root, "core_artery_band", CORE + Vector3(x, 7.65, 0.0), 0.48, 0.14, m.iron, false, 10)
	for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var anchor := CORE + Vector3(corner.x * 2.4, 7.85, corner.z * 2.4)
		var ceil_pt := CORE + Vector3(corner.x * 7.2, 8.75, corner.z * 5.6)
		_strut(root, "core_tendon", anchor, ceil_pt, 0.11, m.iron, 8)
		L.cylinder(root, "core_tendon_flange", ceil_pt, 0.26, 0.18, m.brass, false, 8)
	# Bellows (west) & nerve loom (east) feeds with brass wall-flanges and insulator rings.
	for side: float in [-1.0, 1.0]:
		var feed_r := 0.24 if side > 0.0 else 0.34
		var feed := L.cylinder(root, "core_feed", Vector3(side * 9.5, 7.2, CORE.z), feed_r, 12.0, m.nerve if side > 0.0 else m.artery)
		feed.rotation.z = PI * 0.5
		var wall_flange := L.cylinder(root, "core_feed_flange", Vector3(side * 15.38, 7.2, CORE.z), 0.62, 0.28, m.brass, false, 12)
		wall_flange.rotation.z = PI * 0.5
		for fx: float in [4.8, 7.4, 10.0, 12.6]:
			var ring := L.cylinder(root, "core_feed_ring", Vector3(side * fx, 7.2, CORE.z), feed_r + 0.10, 0.16, m.brass, false, 10)
			ring.rotation.z = PI * 0.5
	rt.core_light = _omni(root, CORE + Vector3(0, 5.0, 4.2), Color("e64a56"), 2.0, 18.0)
	# The cradle: an apprentice's name-card, or an empty, warm hollow, framed with brass brackets.
	var cradle := CORE + Vector3(0.0, 0.0, 4.6)
	L.box(root, "core_cradle", cradle + Vector3.UP * 0.4, Vector3(1.4, 0.8, 0.9), m.dark_flesh)
	L.box(root, "core_cradle_rim", cradle + Vector3.UP * 0.82, Vector3(1.48, 0.08, 0.98), m.brass, false)
	L.box(root, "core_cradle_base", cradle + Vector3.UP * 0.06, Vector3(1.56, 0.12, 1.06), m.iron, false)
	for sx: float in [-0.68, 0.68]:
		for sz: float in [-0.43, 0.43]:
			L.cylinder(root, "core_cradle_post", cradle + Vector3(sx, 0.44, sz), 0.055, 0.88, m.brass, false, 6)
	rt.cradle_heart = _sphere(root, "core_new_heart", cradle + Vector3.UP * 1.0, 0.28, m.flesh)
	rt.cradle_card = _label(root, cradle + Vector3(0, 0.56, 0.47), 0.0, "APPRENTICE", BRASS, 28)
	_omni(root, cradle + Vector3(0.0, 1.25, 0.85), Color("ffcf90"), 0.55, 3.6)


static func _build_lens(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	L.box(root, "core_eye_bank", LENS_BOX.get_center(), LENS_BOX.size, m.dark_flesh)
	var face := LENS_BOX.end.x
	var c := LENS_BOX.get_center()
	# Architectural brass & iron framing around the Eye-Bank cabinet (strictly non-colliding).
	L.box(root, "core_eye_cornice", Vector3(c.x + 0.06, LENS_BOX.end.y + 0.14, c.z), Vector3(LENS_BOX.size.x + 0.22, 0.28, LENS_BOX.size.z + 0.26), m.iron, false)
	L.box(root, "core_eye_trim_top", Vector3(face + 0.04, LENS_BOX.end.y - 0.04, c.z), Vector3(0.14, 0.14, LENS_BOX.size.z + 0.18), m.brass, false)
	L.box(root, "core_eye_base", Vector3(c.x + 0.05, 0.16, c.z), Vector3(LENS_BOX.size.x + 0.16, 0.32, LENS_BOX.size.z + 0.18), m.iron, false)
	for ez: float in [LENS_BOX.position.z - 0.02, LENS_BOX.end.z + 0.02]:
		L.cylinder(root, "core_eye_pilaster", Vector3(face + 0.02, LENS_BOX.size.y * 0.5, ez), 0.16, LENS_BOX.size.y + 0.2, m.brass, false, 10)
		L.cylinder(root, "core_eye_riser", Vector3(face - 0.22, 6.75, ez), 0.11, 4.4, m.copper, false, 8)
	var eyes: Array = rt.eyes
	for row in 3:
		for col in 6:
			var at := Vector3(face + 0.05, 1.0 + row * 1.2, LENS_BOX.position.z + 0.8 + col * 1.28)
			# Brass specimen bezel & iron brow ring around each eye.
			_torus(root, "core_eye_bezel", Vector3(face + 0.08, at.y, at.z), 0.41, 0.06, m.brass, Vector3(0.0, 0.0, PI * 0.5), 16)
			_sphere(root, "core_eye_white", at, 0.36, m.sclera)
			eyes.append(_sphere(root, "core_iris", at + Vector3(0.28, 0, 0), 0.16, m.iris))
	var cx := LENS_BOX.get_center().x
	rt.cable = L.cylinder(root, "core_optic_cable", Vector3(cx, (LENS_BOX.end.y + WALL_H) * 0.5, c.z), 0.58, WALL_H - LENS_BOX.end.y, m.nerve)
	# Brass clamping collars & dark braided tension strands around the optic cable (attached to root so rt.cable child 0 stays untouched).
	for cy: float in [5.0, 6.1, 7.2, 8.3]:
		L.cylinder(root, "core_optic_collar", Vector3(cx, cy, c.z), 0.72, 0.18, m.brass, false, 12)
	for k in 4:
		var ang := float(k) * PI * 0.5 + 0.4
		L.cylinder(root, "core_optic_strand", Vector3(cx + cos(ang) * 0.64, (LENS_BOX.end.y + WALL_H) * 0.5, c.z + sin(ang) * 0.64), 0.065, WALL_H - LENS_BOX.end.y, m.iron, false, 6)
	_label(root, Vector3(face + 0.12, 4.18, c.z), PI * 0.5, "SIGHT LEASE  •  THE CITY", WATCH_COL, 30)
	# The Assessor's desk with banker's lamp & open ledger (non-colliding desk props).
	var desk_c := ASSESSOR + Vector3(-1.4, 0.45, -0.2)
	L.box(root, "core_desk", desk_c, Vector3(1.6, 0.9, 0.8), m.wood)
	L.box(root, "core_desk_trim", desk_c + Vector3(0.0, 0.44, 0.0), Vector3(1.66, 0.05, 0.86), m.brass, false)
	L.box(root, "core_desk_ledger", desk_c + Vector3(0.25, 0.49, 0.05), Vector3(0.46, 0.05, 0.34), m.ivory, false)
	L.cylinder(root, "core_lamp_base", desk_c + Vector3(-0.46, 0.50, -0.10), 0.11, 0.08, m.brass, false, 8)
	L.cylinder(root, "core_lamp_stem", desk_c + Vector3(-0.46, 0.68, -0.10), 0.03, 0.34, m.brass, false, 8)
	L.cylinder(root, "core_lamp_shade", desk_c + Vector3(-0.46, 0.88, -0.10), 0.15, 0.14, m.copper, false, 10)
	_sphere(root, "core_lamp_bulb", desk_c + Vector3(-0.46, 0.81, -0.10), 0.07, m.lamp)
	_omni(root, desk_c + Vector3(-0.35, 1.0, 0.0), Color("ffd88a"), 1.35, 5.5)


static func _build_valve(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	L.box(root, "core_valve_body", VALVE_BOX.get_center(), VALVE_BOX.size, m.brass)
	var face := VALVE_BOX.position.x
	var c := VALVE_BOX.get_center()
	L.box(root, "core_valve_muscle", Vector3(c.x + 0.3, VALVE_BOX.end.y - 0.4, c.z), Vector3(2.2, 0.8, 7.6), m.artery, false)
	# Architectural iron pilasters, stepped cornice, pressure handwheels & dark key-plate frame (non-colliding).
	L.box(root, "core_valve_cornice", Vector3(c.x - 0.04, VALVE_BOX.end.y + 0.14, c.z), Vector3(VALVE_BOX.size.x + 0.20, 0.28, VALVE_BOX.size.z + 0.24), m.iron, false)
	L.box(root, "core_valve_base", Vector3(c.x - 0.05, 0.18, c.z), Vector3(VALVE_BOX.size.x + 0.18, 0.36, VALVE_BOX.size.z + 0.20), m.iron, false)
	for vz: float in [VALVE_BOX.position.z - 0.02, VALVE_BOX.end.z + 0.02]:
		L.cylinder(root, "core_valve_pilaster", Vector3(face - 0.02, VALVE_BOX.size.y * 0.5, vz), 0.18, VALVE_BOX.size.y + 0.2, m.iron, false, 10)
		L.cylinder(root, "core_valve_riser", Vector3(face + 0.24, 6.75, vz), 0.13, 4.4, m.artery, false, 8)
		L.cylinder(root, "core_valve_riser_band", Vector3(face + 0.24, 5.8, vz), 0.19, 0.16, m.brass, false, 8)
	# Flanking brass valve handwheels on either side of the central key-plate.
	for oz: float in [-2.6, 2.6]:
		_torus(root, "core_valve_wheel", Vector3(face - 0.14, 2.1, c.z + oz), 0.62, 0.07, m.brass, Vector3(0.0, 0.0, PI * 0.5), 18)
		L.cylinder(root, "core_valve_hub", Vector3(face - 0.08, 2.1, c.z + oz), 0.14, 0.22, m.iron, false, 8).rotation.z = PI * 0.5
		L.box(root, "core_valve_spoke_v", Vector3(face - 0.14, 2.1, c.z + oz), Vector3(0.06, 1.18, 0.08), m.iron, false)
		L.box(root, "core_valve_spoke_h", Vector3(face - 0.14, 2.1, c.z + oz), Vector3(0.06, 0.08, 1.18), m.iron, false)
	# Recessed dark-iron escutcheon framing the Mother Valve leaflets & key-plate.
	L.box(root, "core_valve_frame", Vector3(face - 0.015, 2.0, c.z), Vector3(0.05, 2.6, 3.4), m.grime, false)
	var leaflets: Array = rt.leaflets
	for i in 3:
		var pivot := Node3D.new()
		pivot.name = "core_leaflet"
		pivot.position = Vector3(face - 0.08, 2.65, c.z - 1.0 + i * 1.0)
		root.add_child(pivot)
		L.box(pivot, "core_leaflet_skin", Vector3(0, -0.6, 0), Vector3(0.06, 1.16, 0.86), m.rib, false)
		L.box(pivot, "core_leaflet_hinge", Vector3(-0.02, -0.05, 0), Vector3(0.09, 0.10, 0.88), m.iron, false)
		L.box(pivot, "core_leaflet_lip", Vector3(-0.02, -1.14, 0), Vector3(0.08, 0.08, 0.88), m.brass, false)
		leaflets.append(pivot)
	L.box(root, "core_key_plate", Vector3(face - 0.04, 1.4, c.z), Vector3(0.05, 0.8, 1.2), m.iron, false)
	rt.plate_label = _label(root, Vector3(face - 0.12, 1.05, c.z), -PI * 0.5, "MOTHER VALVE", BRASS, 24)
	# Just above the valve frame, clear of the vault-rib springing overhead.
	_label(root, Vector3(face - 0.12, 3.55, c.z), -PI * 0.5, "MOTHER VALVE", SINEW, 34)
	_omni(root, Vector3(face - 1.6, 2.8, c.z), Color("ffba62"), 1.9, 11.0)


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
	var tender := _figure(root, "Tender", TENDER, 1.6, m.apron, m, TENDER_USE)
	# Her forearms run into the pipework, which rises cleanly into the vaulted ceiling manifold (non-colliding).
	for side: float in [-1.0, 1.0]:
		var cuff_p := TENDER + Vector3(side * 0.42, 1.08, 0.10)
		var elbow_p := TENDER + Vector3(side * 0.54, 4.65, -0.45)
		var roof_p := TENDER + Vector3(side * 0.62, 8.85, -0.45)
		_strut(root, "tender_pipe", cuff_p, elbow_p, 0.11, m.artery, 8)
		_strut(root, "tender_riser", elbow_p, roof_p, 0.10, m.copper, 8)
		L.cylinder(root, "tender_cuff", cuff_p, 0.15, 0.14, m.brass, false, 8)
		L.cylinder(root, "tender_joint", elbow_p, 0.16, 0.22, m.brass, false, 8)
		L.cylinder(root, "tender_flange", roof_p, 0.22, 0.16, m.iron, false, 8)
	Cast.swap(tender, "tender", 1.66)
	rt.tender = tender
	rt.assessor = _figure(root, "Assessor", ASSESSOR, 1.85, m.watch, m, ASSESSOR_USE)
	Cast.swap(rt.assessor, "assessor", 1.88)
	var guard := _figure(root, "Guard", GUARD, 1.9, m.watch, m, ENTRY)
	L.cylinder(guard, "pike", Vector3(0.35, 1.3, 0.1), 0.03, 2.6, m.iron)
	Cast.swap(guard, "watch_guard", 2.3)
	rt.guard = guard
	rt.mark_tender = L.box(root, "mark_tender", TENDER + Vector3(0, 2.3, 0), Vector3(0.14, 0.14, 0.14), m.marker, false)
	rt.mark_assessor = L.box(root, "mark_assessor", ASSESSOR + Vector3(0, 2.5, 0), Vector3(0.14, 0.14, 0.14), m.marker, false)
	rt.mark_valve = L.box(root, "mark_valve", VALVE_USE + Vector3(0.6, 3.0, 0), Vector3(0.14, 0.14, 0.14), m.marker, false)
