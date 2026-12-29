extends RefCounted

## CHAPTER VIII — THE GREY REACH: finale at the broken listening station.
##
## Footprint: x -24..24, z -62..-34, floor y 0 (the parent lays the floor and
## keeps the ground open on every side). This module builds:
##   * The Hall: a broken stone relay house, x -9..9, z -56..-42, roof slab at
##     y 5.0..5.4 (a solid roof: storm shelter). Doorways on every side: south
##     x -2.5..2.5, north x 4..7, west breach z -54..-50.5, east z -51..-47.
##     Inside, the transmitter cabinet (north wall) with two empty sockets and
##     the last operator's log.
##   * The Deck: the Hall roof, parapeted, reached by an outside stair on the
##     east (x 11.3..13.7, z -40 up to -52) and a landing at x 9.3..14.
##   * The Observation Room on the deck, x -6..6, z -54..-44, floor 5.4, roof
##     8.8..9.2 (second shelter), glass on four sides, door south x -1.5..1.5,
##     two panes smashed on the west. The receiver and the two keys live here.
##   * The Mast: a 24 m lattice behind the Hall at x 0, z -59.5, with a gas
##     lamp, guy wires and arcing in the storm once it is live.
##   * Three great brass listening horns in the wet field, one fallen.
##
## THE STATION (no combat, never locks the player out):
##   1. Arrive (any side): journal beat. Optional: read the operator's log.
##   2. Listen at the receiver at any time. Without parts it only hears.
##   3. Seat the induction coil (st.coil_done, west wreck) and the brass reed
##      (st.reed_done, east pump) in the transmitter. Both: the mast is live.
##   4. Listen again: the Relay night shift calls through the storm. Who calls,
##      and what they have, depends on ch7_relay (nell_saved, line_lost,
##      line_archive_burned). A stranger, Wenna Croft, breaks in on the open
##      band. Orchard voice (Ilse for a mute Caelen, or Ilse in the roots) and
##      the Hesk record (only named if public) are respected.
##   5. Choose a key, both on the console and both irreversible:
##        OPEN BAND   the safe road goes to everyone in the Reach, the Wall's
##                    listening posts (and the Wardens' riders) included.
##        SEALED BAND the road goes out under the family knock, only to the
##                    missing who know it. Wenna and every stranger stay lost.
##      Sets st.station_done = true and st.station_choice = "open"|"private".
##      The mast beam shows the choice: a sweeping white beam for everyone, or
##      an amber pulse knocking once, twice, once.
##
## Contract: build(game, root, st), step(game, st, delta, phase) with phase in
## "calm" | "warning" | "storm", interact(game, use) -> String, guide(st).
## All state is JSON-safe and read with defaults. The parent owns the floor,
## storm exposure, the return trip and the epilogue.

const Twice = preload("res://scripts/chapters/asked_twice.gd")
const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Signs = preload("res://scripts/signs.gd")

const CHAPTER := "ch8_reach"
const META_KEY := &"reach_station"

const X_MIN := -24.0
const X_MAX := 24.0
const Z_MIN := -62.0
const Z_MAX := -34.0

const HALL := Rect2(-9.0, -56.0, 18.0, 14.0)
const WALL_H := 5.0
const DECK_Y := 5.4
const ROOM := Rect2(-6.0, -54.0, 12.0, 10.0)
const ROOM_ROOF := 8.8
const STAIR_FOOT := Vector3(12.5, 0.0, -40.0)
const STAIR_TOP := Vector3(12.5, DECK_Y, -52.0)
const MAST := Vector3(0.0, 0.0, -59.5)
const MAST_H := 24.0

const TRANSMITTER := Vector3(-3.0, 0.0, -55.1)
const COIL_SOCKET := Vector3(-4.5, 1.3, -54.6)
const REED_SOCKET := Vector3(-1.5, 1.3, -54.6)
const COIL_USE := Vector3(-4.5, 0.0, -53.6)
const REED_USE := Vector3(-1.5, 0.0, -53.6)
const LOG_DESK := Vector3(6.0, 0.0, -45.0)
const LOG_USE := Vector3(6.0, 0.0, -43.9)
const CONSOLE := Vector3(0.0, DECK_Y, -53.0)
const RECEIVER_USE := Vector3(0.0, DECK_Y, -51.3)
const OPEN_USE := Vector3(-3.4, DECK_Y, -51.3)
const PRIVATE_USE := Vector3(3.4, DECK_Y, -51.3)
const ROOM_DOOR := Vector3(0.0, DECK_Y, -43.6)
const ENTRY := Vector3(0.0, 0.0, -41.0)

const REACH := 1.45
const CALL_GAP := 5.2

const AMBER := Color("ffbf6e")
const LAMP := Color("ffd9a0")
const STATIC_COL := Color("a9c4c8")
const SHIFT_COL := Color("ffd36b")
const WENNA_COL := Color("c9e3a8")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")
const OPEN_COL := Color("eef6ff")
const PRIVATE_COL := Color("ffb347")
const DEAD_COL := Color("3a3f40")
const ARC_COL := Color("bfe4ff")

const STATIC_LINES := [
	"...hiss... ...a bell, very far off... ...hiss...",
	"...someone counting in the wet. one. two. ...lost it...",
	"...the carrier wavers and comes back. nobody is speaking on it yet...",
	"...rain on brass, and under it a heartbeat that is probably your own...",
]
const ILSE_ROOTS := "...there are roots out here too, love. under the wet. they hear everyone who walks..."


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"coil_done": false,
		"reed_done": false,
		"station_seen": false,
		"station_log": false,
		"station_heard": false,
		"station_static": 0,
		"station_coil": false,
		"station_reed": false,
		"station_call": 0,
		"station_call_t": 0.0,
		"station_done": false,
		"station_choice": "",
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_defaults(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
	var holder := Node3D.new()
	holder.name = "ReachStation"
	root.add_child(holder)
	var rt := {
		"holder": holder,
		"time": 0.0,
		"phase": "calm",
		"said": [],
		"lamps": [],
		"arcs": [],
		"arc_t": 0.0,
		"beam_t": 0.0,
		"mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	var m: Dictionary = rt.mats
	_build_hall(holder, m, rt)
	_build_transmitter(holder, m, rt)
	_build_deck(holder, m, rt)
	_build_room(holder, m, rt)
	_build_mast(holder, m, rt)
	_build_field(holder, m, rt)
	_sync(st, rt)


static func step(game, st: Dictionary, delta: float, phase: String = "calm") -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return
	if _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	if phase != str(rt.phase):
		rt.phase = phase
	var p := _player_pos(game)
	if not bool(st.station_seen) and _inside(p):
		_arrive(game, st)
	# The voice carries down the stair, so it can be heard on the way up.
	if is_live(st) and int(st.station_call) == 0 and not bool(st.station_done) and p.distance_to(STAIR_FOOT) < 4.0:
		st.station_heard = true
		_start_call(game, st, rt)
	_step_call(game, st, rt, dt)
	_animate(st, rt, dt)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or not is_instance_valid(game.player):
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	var p := _player_pos(game)
	if _near(p, COIL_USE, REACH):
		return _coil_prompt(game, st, rt, use)
	if _near(p, REED_USE, REACH):
		return _reed_prompt(game, st, rt, use)
	if _near(p, LOG_USE, REACH):
		if use:
			_read_log(game, st)
		return "[ E ] READ THE LAST OPERATOR'S LOG"
	if _near(p, RECEIVER_USE, REACH):
		return _receiver_prompt(game, st, rt, use)
	if _near(p, OPEN_USE, REACH):
		return _key_prompt(game, st, rt, "open", use)
	if _near(p, PRIVATE_USE, REACH):
		return _key_prompt(game, st, rt, "private", use)
	return ""


static func guide(st: Dictionary) -> Dictionary:
	var coil := bool(st.get("station_coil", false))
	var reed := bool(st.get("station_reed", false))
	if bool(st.get("station_done", false)):
		return {"text": "THE ROAD IS ON THE AIR", "target": CONSOLE}
	if not coil and bool(st.get("coil_done", false)):
		return {"text": "SEAT THE INDUCTION COIL IN THE TRANSMITTER", "target": COIL_USE}
	if not reed and bool(st.get("reed_done", false)):
		return {"text": "SEAT THE BRASS REED IN THE TRANSMITTER", "target": REED_USE}
	if not coil and not reed:
		return {"text": "THE TRANSMITTER NEEDS A COIL (WEST WRECK) AND A REED (EAST PUMP)", "target": TRANSMITTER + Vector3(0, 0, 1.5)}
	if not coil:
		return {"text": "THE TRANSMITTER STILL NEEDS A COIL  •  WEST WRECK", "target": COIL_USE}
	if not reed:
		return {"text": "THE TRANSMITTER STILL NEEDS A REED  •  EAST PUMP", "target": REED_USE}
	var stage := int(st.get("station_call", 0))
	if stage == 0:
		return {"text": "CLIMB TO THE OBSERVATION ROOM  •  LISTEN", "target": RECEIVER_USE}
	if stage < _call_len():
		return {"text": "THE RELAY IS CALLING  •  LISTEN", "target": RECEIVER_USE}
	return {"text": "KEY THE ROAD  •  OPEN BAND OR SEALED BAND", "target": CONSOLE + Vector3(0, 0, 1.7)}


static func runtime(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


static func is_live(st: Dictionary) -> bool:
	return bool(st.get("station_coil", false)) and bool(st.get("station_reed", false))


static func call_ready(st: Dictionary) -> bool:
	return is_live(st) and int(st.get("station_call", 0)) >= _call_len()


# =============================================================================
# State helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k]
	st.station_call = clampi(int(st.station_call), 0, _call_len())
	if not ["", "open", "private"].has(str(st.station_choice)):
		st.station_choice = ""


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
	return p.x > X_MIN and p.x < X_MAX and p.z > Z_MIN and p.z < Z_MAX and p.y > -2.0


static func _near(p: Vector3, at: Vector3, r: float) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.4


static func _relay(game) -> Dictionary:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get("ch7_relay") is Dictionary:
		return (states as Dictionary)["ch7_relay"]
	return {}


static func _heart(game) -> String:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get("ch5_orchard") is Dictionary:
		return str(((states as Dictionary)["ch5_orchard"] as Dictionary).get("heart_choice", ""))
	return ""


static func _hesk(game) -> String:
	var flags: Variant = game.get("story_flags")
	if flags is Array:
		return Hesk.result(game)
	return ""


## The night-shift voice on the Relay end, chosen by who came home in VII.
static func caller(game) -> Dictionary:
	var relay := _relay(game)
	if bool(relay.get("nell_saved", false)):
		return {"id": "nell", "name": "NELL — RELAY NIGHT SHIFT"}
	if str(relay.get("line_lost", "")) != "sorters":
		return {"id": "marrit", "name": "MARRIT — RELAY NIGHT SHIFT"}
	# Tam may have left with the City post after the game at the Outfall.
	if str(relay.get("relay_game", "")) == "played":
		return {"id": "lisk", "name": "LISK — RELAY NIGHT SHIFT"}
	return {"id": "tam", "name": "TAM — RELAY NIGHT SHIFT"}


static func _say(game, rt: Dictionary, speaker: String, line: String, seconds: float, color: Color) -> void:
	(rt.said as Array).append([speaker, line])
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


## Caelen's line, or Ilse's for him when he gave his voice to the Orchard.
static func _caelen(game, rt: Dictionary, line: String, for_him: String, seconds := 4.2) -> void:
	if _heart(game) == "caelen":
		_say(game, rt, "ILSE", for_him, seconds, ILSE_COL)
	else:
		_say(game, rt, "CAELEN", line, seconds, CAELEN_COL)


static func _banner(game, text: String, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("show_style_banner"):
		(n as Object).call("show_style_banner", text, color)


static func _shake(game, amount: float) -> void:
	var settings: Variant = game.get("settings")
	var scale := 1.0
	if settings is Dictionary and bool((settings as Dictionary).get("reduced_motion", false)):
		scale = 0.4
	game.camera_shake = maxf(float(game.camera_shake), amount * scale)


# =============================================================================
# The call
# =============================================================================

static func _call_len() -> int:
	return 7


## Line i of the Relay call. Built from saved state so it survives reloads.
static func _call_line(game, i: int) -> Array:
	var relay := _relay(game)
	var who := caller(game)
	var burned := bool(relay.get("line_archive_burned", false))
	var lost := str(relay.get("line_lost", ""))
	match i:
		0:
			return [who.name, "Grey Reach station, this is the Relay night shift. If the mast's lit, somebody's under it. Stay put.", SHIFT_COL]
		1:
			if burned:
				return [who.name, "No gate book any more — the archive went up the main. All we have is what the tubes bring in at night: names from the Reach.", SHIFT_COL]
			return [who.name, "Sera pulled the gate book. Forty-one signed out through the Wall, none came back. Their families sit with us every night.", SHIFT_COL]
		2:
			if who.id == "nell":
				return [who.name, "You pulled me out of a flooding well once. I know what it is to wait in the dark. They're out there knocking: once, twice, once.", SHIFT_COL]
			if not lost.is_empty():
				return [who.name, "We sealed a well under the Relay. I won't seal anyone else out. They're knocking on the band: once, twice, once.", SHIFT_COL]
			return [who.name, "They knock on the band in the old family code: once, twice, once. That's how we know they're still breathing.", SHIFT_COL]
		3:
			return ["WENNA CROFT — OPEN BAND", "—anyone on this band? Wenna Croft, the drowned farms. Six of us, two small. We heard your carrier. Is there a road?", WENNA_COL]
		4:
			return [who.name, "That's the open band. Everyone hears it — Wenna, the drovers, the Wall's posts. If the Wardens get the road, they'll ride it.", SHIFT_COL]
		5:
			return [who.name, "Key it sealed, only those who know the knock hear the turns. Key it open, everyone gets home. Your hand's on the key, not mine.", SHIFT_COL]
		_:
			return ["", "", SHIFT_COL]


static func _speaking(game) -> bool:
	var n: Variant = game.get("narrative")
	return n is Object and is_instance_valid(n) and (n as Object).has_method("is_speaking") and bool((n as Object).call("is_speaking"))


static func _start_call(game, st: Dictionary, rt: Dictionary) -> void:
	st.station_call = 1
	st.station_call_t = 0.0
	var line := _call_line(game, 0)
	_say(game, rt, line[0], line[1], CALL_GAP, line[2])
	game._sound_at("bell", CONSOLE + Vector3.UP, 0.7)
	game._story_event("station_call", "THE NIGHT SHIFT",
		"The station's receiver came alive with a voice I knew from the Relay. The night shift has been listening for this mast all winter.",
		"THE RELAY IS CALLING")


static func _step_call(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var stage := int(st.station_call)
	if stage <= 0 or stage >= _call_len() or not is_live(st) or bool(st.station_done):
		return
	st.station_call_t = float(st.station_call_t) + dt
	# The next line waits for the last one, however late the call began.
	if float(st.station_call_t) < CALL_GAP or _speaking(game):
		return
	st.station_call_t = 0.0
	if stage < 6:
		var line := _call_line(game, stage)
		_say(game, rt, line[0], line[1], CALL_GAP, line[2])
		if stage == 3:
			game._sound_at("iron_release", CONSOLE + Vector3.UP * 2.0, 1.6)
	else:
		_caelen(game, rt, "It's the same road either way. The only question is who gets to walk it.",
			"He's looking at both keys. He's laid his hand flat on the table between them. ...It's the same road. It's who walks it.")
		if _heart(game) == "ilse":
			_say(game, rt, "THE RECEIVER — ILSE'S VOICE", ILSE_ROOTS, 4.6, ILSE_COL)
		game._message("OPEN BAND (WEST KEY)  •  SEALED BAND (EAST KEY)", 5.0)
	st.station_call = stage + 1


# =============================================================================
# Interactions
# =============================================================================

static func _arrive(game, st: Dictionary) -> void:
	st.station_seen = true
	game._story_event("station_arrival", "THE LISTENING STATION",
		"A relay house on the high ground, its roof turned into a glass observation room, and behind it a mast still standing in the wet. Brass ears the size of carts point out at the Reach. Something here was built to hear the whole country breathe.",
		"THE LISTENING STATION")
	var rt := runtime(game)
	if not rt.is_empty():
		_caelen(game, rt, "A listening station. If anything can talk back across the Reach, it's that mast.",
			"He's pointing at the mast. He wants to climb it. ...He wants us to use it.")


static func _read_log(game, st: Dictionary) -> void:
	st.station_log = true
	game._sound("page", 1.0, -17.0)
	game._story_event("station_log", "THE LAST OPERATOR'S LOG",
		"Night 212. Wardens took the coil for the Wall posts and the reed went to drive the east pump. 'Listening is enough,' they said. Night 219. A family on the band, asking the way. I had no way to answer. Night 220. I am going out to find them. If you read this, the receiver still hears. Put a coil and a reed in her and she will speak.",
		"THE OPERATOR'S LOG  •  JOURNAL")


static func _coil_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.station_coil):
		return "INDUCTION COIL SEATED"
	if not bool(st.coil_done):
		return "EMPTY COIL SOCKET  •  THE WEST WRECK MIGHT HAVE ONE"
	if use:
		st.station_coil = true
		game._sound_at("gear_grind", COIL_SOCKET, 1.3)
		game._message("THE COIL SEATS WITH A FAT BLUE SPARK", 3.2)
		_after_part(game, st, rt)
	return "[ E ] SEAT THE INDUCTION COIL"


static func _reed_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.station_reed):
		return "BRASS REED SEATED"
	if not bool(st.reed_done):
		return "EMPTY REED SOCKET  •  THE EAST PUMP MIGHT HAVE ONE"
	if use:
		st.station_reed = true
		game._sound_at("bell", REED_SOCKET, 1.8)
		game._message("THE REED SINGS ONE CLEAR NOTE AND HOLDS IT", 3.2)
		_after_part(game, st, rt)
	return "[ E ] SEAT THE BRASS REED"


static func _after_part(game, st: Dictionary, rt: Dictionary) -> void:
	_sync(st, rt)
	if not is_live(st):
		return
	game._sound_at("iron_release", MAST + Vector3.UP * 12.0, 0.6)
	_shake(game, 0.18)
	game._story_event("station_live", "THE MAST IS LIVE",
		"Coil and reed together. The cabinet drank the current and the mast lamp went from dead grey to gold. The receiver upstairs is talking to itself in a voice that isn't static any more.",
		"THE MAST IS LIVE  •  CLIMB TO THE RECEIVER")


static func _receiver_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	var stage := int(st.station_call)
	if bool(st.station_done):
		if use:
			_after_word(game, st, rt)
		return "[ E ] LISTEN TO THE BAND"
	if not is_live(st):
		if use:
			st.station_heard = true
			var i := int(st.station_static)
			st.station_static = i + 1
			_say(game, rt, "THE RECEIVER", STATIC_LINES[i % STATIC_LINES.size()], 4.0, STATIC_COL)
			if i == 0:
				_caelen(game, rt, "It hears. It just can't answer. The transmitter downstairs is gutted.",
					"He's tapping the dead key. Nothing. He points down, at the cabinet below us.")
			elif _heart(game) == "ilse" and i == 1:
				_say(game, rt, "THE RECEIVER — ILSE'S VOICE", ILSE_ROOTS, 4.6, ILSE_COL)
		return "[ E ] LISTEN AT THE RECEIVER"
	if stage == 0:
		if use:
			st.station_heard = true
			_start_call(game, st, rt)
		return "[ E ] LISTEN AT THE RECEIVER  •  SOMEONE IS ON THE CARRIER"
	if stage < _call_len():
		return "THE RELAY IS SPEAKING"
	if use:
		var who := caller(game)
		_say(game, rt, who.name, "Still here. Still listening. Whichever key you choose, I'll read the turns back.", 3.8, SHIFT_COL)
	return "[ E ] ANSWER THE NIGHT SHIFT"


static func _key_prompt(game, st: Dictionary, rt: Dictionary, choice: String, use: bool) -> String:
	var band := "OPEN BAND" if choice == "open" else "SEALED BAND"
	if bool(st.station_done):
		if str(st.station_choice) == choice:
			return "%s  •  KEYED" % band
		return "%s  •  COLD" % band
	if not is_live(st):
		return "%s KEY  •  DEAD  •  THE TRANSMITTER NEEDS A COIL AND A REED" % band
	if not call_ready(st):
		return "%s KEY  •  LISTEN TO THE RECEIVER FIRST" % band
	var talking := Twice.cut_in(game, band + " KEY", use)
	if talking != "":
		return talking
	if use and Twice.sure(game, choice):
		_complete(game, st, rt, choice)
	if choice == "open":
		return "[ E ] KEY THE ROAD ON THE OPEN BAND  •  EVERYONE HEARS, WARDENS TOO  •  CANNOT BE UNDONE"
	return "[ E ] KEY THE ROAD ON THE SEALED BAND  •  ONLY THE MISSING HEAR  •  CANNOT BE UNDONE"


static func _after_word(game, st: Dictionary, rt: Dictionary) -> void:
	var who := caller(game)
	if str(st.station_choice) == "open":
		_say(game, rt, "THE BAND", "...turn left at the broken pump... ...left at the pump... ...six of us, we have it... ...riders, copy, the drowned road...", 4.6, OPEN_COL)
	else:
		_say(game, rt, "THE BAND", "...knock... ...knock knock... ...knock... and then quiet, and then another, further off.", 4.4, PRIVATE_COL)
	_say(game, rt, who.name, "Go home, Lock-smith. We've got it from here.", 3.4, SHIFT_COL)


static func _complete(game, st: Dictionary, rt: Dictionary, choice: String) -> void:
	if bool(st.station_done):
		return
	st.station_done = true
	st.station_choice = choice
	rt.beam_t = 0.0
	_sync(st, rt)
	var relay := _relay(game)
	var burned := bool(relay.get("line_archive_burned", false))
	var lost := str(relay.get("line_lost", ""))
	var who := caller(game)
	var hesk := _hesk(game)
	var heart := _heart(game)
	game._sound_at("bell", MAST + Vector3.UP * MAST_H, 0.8)
	game._sound_at("iron_release", CONSOLE, 1.1)
	_shake(game, 0.22)
	var body := ""
	if choice == "open":
		body = "I keyed the safe road on the open band. It went out over the whole Reach, past the wreck and the pump and the drowned farms, to every brass ear still listening."
		body += " Wenna Croft answered inside a minute: six voices, two of them small, reading the turns back to me."
		body += " By the second hour the Wall's listening posts had it too. Whoever walks in first, walkers or riders, the night shift will be at the gate to meet them."
		if burned:
			body += " Nobody kept a list. Whoever reaches the gate will be written down by the people waiting there."
		else:
			body += " Sera will check every face at the gate against her forty-one, and against the ones who aren't on it."
		if not lost.is_empty():
			body += " The Relay once sealed a well to save the rest. Tonight I didn't choose who got saved."
		if hesk == Hesk.PUBLIC:
			body += " When the night shift read the roll back over the band, Pip Hesk's name went out with the others, loud, to anyone."
		elif hesk == Hesk.PRIVATE:
			body += " One family's knock never answered the open band. Some people only answer when it's quiet."
	else:
		body = "I keyed the safe road on the sealed band, under the knock. Only the ones who knew the code heard the turns."
		body += " Wenna Croft's carrier stayed on for a long while afterwards. Then it went off."
		body += " The Wall's posts heard a station knocking in the storm, and nothing they could follow."
		if burned:
			body += " There's no list to say who's missing. Whoever knocks back is ours."
		else:
			body += " Knocks came back one by one, and Sera started a tally against her forty-one."
		if not lost.is_empty():
			body += " The Relay sealed a well once. I've sealed a road, and Wenna is on the wrong side of it."
		if hesk == Hesk.PUBLIC:
			body += " Pip Hesk's family answered the knock first. The name is public. The road is not."
		elif hesk == Hesk.PRIVATE:
			body += " The first answer came quickly, from a family I'd kept off every list: once, twice, once."
	if heart == "ilse":
		body += " Under the hiss, Ilse's roots carried the turns somewhere the mast couldn't reach."
	elif heart == "caelen":
		body += " I keyed it myself. I don't need a voice for that."
	var ev := "station_" + choice
	game._story_event(ev, "THE GREY REACH", body, "")
	if choice == "open":
		_say(game, rt, "WENNA CROFT — OPEN BAND", "Left at the broken pump, keep the mast on your right hand. We have it. We have it. Thank you.", 4.6, WENNA_COL)
		if who.id == "nell":
			_say(game, rt, who.name, "Well. Everyone, then. I'll put the kettle on for the riders too. Let's see what they do with tea.", 4.6, SHIFT_COL)
		else:
			_say(game, rt, who.name, "Everyone, then. We'll be at the gate. All of us. Let them try to ride past that.", 4.4, SHIFT_COL)
	else:
		_say(game, rt, "THE BAND", "...knock... ...knock knock... ...knock...", 3.6, PRIVATE_COL)
		if who.id == "nell":
			_say(game, rt, who.name, "There. That's them answering. ...I'll keep the open band warm a while. In case Wenna's still listening.", 4.8, SHIFT_COL)
		else:
			_say(game, rt, who.name, "That's ours answering. ...I heard the other one go quiet. So did you.", 4.4, SHIFT_COL)
	_caelen(game, rt, "It's sent. Let's go back the way we came, before the storm decides for us.",
		"He's done. He's already looking at the way home. ...Come on. Before the storm decides for us.")
	_banner(game, "THE ROAD IS ON THE AIR", OPEN_COL if choice == "open" else PRIVATE_COL)
	game._message("THE MAST CARRIES THE ROAD  •  MAKE FOR HOME", 5.0)


# =============================================================================
# Runtime visuals
# =============================================================================

static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var coil := bool(st.get("station_coil", false))
	var reed := bool(st.get("station_reed", false))
	var live := coil and reed
	var m: Dictionary = rt.mats
	if is_instance_valid(rt.get("coil_node")):
		(rt.coil_node as Node3D).visible = coil
	if is_instance_valid(rt.get("reed_node")):
		(rt.reed_node as Node3D).visible = reed
	for key: String in ["coil_lamp", "reed_lamp"]:
		var lamp: Variant = rt.get(key)
		if lamp is MeshInstance3D and is_instance_valid(lamp):
			var on := coil if key == "coil_lamp" else reed
			(lamp as MeshInstance3D).material_override = m.live if on else m.dead
	var cond: Variant = rt.get("conduit")
	if cond is Node3D and is_instance_valid(cond):
		L.set_floor_conduit_powered(cond, live)
	var mast_lamp: Variant = rt.get("mast_lamp")
	if mast_lamp is MeshInstance3D and is_instance_valid(mast_lamp):
		(mast_lamp as MeshInstance3D).material_override = m.live if live else m.dead
	var mast_light: Variant = rt.get("mast_light")
	if mast_light is OmniLight3D and is_instance_valid(mast_light):
		(mast_light as OmniLight3D).visible = live
	var done := bool(st.get("station_done", false))
	var choice := str(st.get("station_choice", ""))
	var beam: Variant = rt.get("beam")
	if beam is Node3D and is_instance_valid(beam):
		(beam as Node3D).visible = done
		var bm: StandardMaterial3D = rt.beam_mat
		var col := OPEN_COL if choice == "open" else PRIVATE_COL
		bm.albedo_color = Color(col, 0.22)
		bm.emission = col
	var spot: Variant = rt.get("beam_light")
	if spot is SpotLight3D and is_instance_valid(spot):
		(spot as SpotLight3D).visible = done
		(spot as SpotLight3D).light_color = OPEN_COL if choice == "open" else PRIVATE_COL
	for key: String in ["open_key", "private_key"]:
		var k: Variant = rt.get(key)
		if k is Node3D and is_instance_valid(k):
			var mine := (key == "open_key" and choice == "open") or (key == "private_key" and choice == "private")
			(k as Node3D).rotation.x = -0.45 if done and mine else 0.0
	for key: String in ["open_glow", "private_glow"]:
		var g: Variant = rt.get(key)
		if g is MeshInstance3D and is_instance_valid(g):
			var lit := live and (not done or (key == "open_glow") == (choice == "open"))
			(g as MeshInstance3D).material_override = (m.open_glow if key == "open_glow" else m.private_glow) if lit else m.dead


## Knock rhythm, once twice once, for the sealed band beam.
static func _knock(t: float) -> float:
	var c := fmod(t, 4.0)
	for at: float in [0.0, 1.0, 1.35, 2.35]:
		if c >= at and c < at + 0.22:
			return 1.0
	return 0.08


static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var t := float(rt.time)
	var phase := str(rt.phase)
	var live := is_live(st)
	# Station lamps gutter as the storm comes on.
	for lamp: Variant in rt.lamps:
		if not (lamp is OmniLight3D) or not is_instance_valid(lamp):
			continue
		var l := lamp as OmniLight3D
		var base := float(l.get_meta("base", 1.0))
		var f := 1.0
		if phase == "warning":
			f = 0.65 + 0.35 * absf(sin(t * 7.3 + l.position.x))
		elif phase == "storm":
			f = 0.4 + 0.6 * float(fmod(t * 3.1 + l.position.z, 1.0) > 0.18)
		l.light_energy = base * f
	var mast_light: Variant = rt.get("mast_light")
	if mast_light is OmniLight3D and is_instance_valid(mast_light) and live:
		var rate := 1.2 if phase == "calm" else (2.6 if phase == "warning" else 4.0)
		(mast_light as OmniLight3D).light_energy = 2.4 + 1.6 * sin(t * rate * TAU * 0.5)
	# Arcs dance down the mast in the storm once it is live.
	rt.arc_t = float(rt.arc_t) - dt
	var arcs: Array = rt.arcs
	if phase == "storm" and live:
		if float(rt.arc_t) <= 0.0:
			rt.arc_t = 0.12
			for i in arcs.size():
				(arcs[i] as Node3D).visible = randf() < 0.45
	else:
		for a: Variant in arcs:
			(a as Node3D).visible = false
	# The choice beam.
	if bool(st.get("station_done", false)):
		rt.beam_t = float(rt.beam_t) + dt
		var beam: Node3D = rt.beam
		var bm: StandardMaterial3D = rt.beam_mat
		var spot: SpotLight3D = rt.beam_light
		if str(st.station_choice) == "open":
			beam.rotation.y = fmod(float(rt.beam_t) * 0.6, TAU)
			bm.emission_energy_multiplier = 2.2
			spot.light_energy = 6.0
		else:
			var k := _knock(float(rt.beam_t))
			beam.rotation.y = -0.35
			bm.emission_energy_multiplier = 0.4 + 2.4 * k
			spot.light_energy = 7.0 * k
	# Horns turn slowly, listening.
	var horns: Array = rt.get("horns", [])
	for i in horns.size():
		var h := horns[i] as Node3D
		if is_instance_valid(h):
			var base_yaw := float(h.get_meta("yaw", 0.0))
			h.rotation.y = base_yaw + 0.22 * sin(t * 0.13 + float(i) * 1.7)


# =============================================================================
# Geometry
# =============================================================================

static func _mat(color: Color, glow := 0.0, alpha := 1.0, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats
	var beam := _mat(OPEN_COL, 2.2, 0.22)
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return {
		"stone": gm.stone,
		"moss_stone": gm.dark,
		"floor": gm.get("floor", _mat(Color("6c736e"))),
		"timber": gm.timber,
		"iron": gm.iron,
		"rust": preload("res://scripts/surfaces.gd").grain(_mat(Color("6b3f2a"), 0.0, 1.0, 0.4, 0.8), "iron"),
		"brass": gm.brass,
		"copper": gm.copper,
		"glass": _mat(Color("9fc3c9"), 0.15, 0.24, 0.2, 0.08),
		"paper": _mat(Color("d8ccb0")),
		"water": gm.get("water", _mat(Color("2c3a3a"), 0.0, 0.8, 0.3, 0.05)),
		"reed": _mat(Color("5d6b3c"), 0.0, 1.0, 0.0, 0.9),
		"lamp": _mat(LAMP, 2.6),
		"live": _mat(AMBER, 3.2),
		"dead": _mat(DEAD_COL, 0.0, 1.0, 0.3, 0.6),
		"arc": _mat(ARC_COL, 5.0),
		"conduit_off": _mat(Color("2b2f30")),
		"conduit_on": _mat(Color("8fd6ff"), 2.4),
		"open_glow": _mat(OPEN_COL, 2.0),
		"private_glow": _mat(PRIVATE_COL, 2.2),
		"beam": beam,
	}


static func _strut(parent: Node3D, node_name: String, a: Vector3, b: Vector3, thick: float, mat: Material, solid := false) -> Node3D:
	var d := b - a
	var length := d.length()
	var n := L.box(parent, node_name, (a + b) * 0.5, Vector3(thick, thick, length), mat, solid)
	if length > 0.001:
		n.quaternion = Quaternion(Vector3.BACK, d / length)
	return n


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 56) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = color
	l.outline_size = 8
	parent.add_child(l)
	return l


static func _omni(parent: Node3D, rt: Dictionary, pos: Vector3, color: Color, energy: float, reach: float, flicker := true) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.set_meta("base", energy)
	parent.add_child(l)
	if flicker:
		(rt.lamps as Array).append(l)
	return l


static func _wall_x(parent: Node3D, m: Dictionary, z: float, x0: float, x1: float, h: float, base_y := 0.0) -> void:
	if x1 - x0 < 0.05:
		return
	L.box(parent, "hall_wall", Vector3((x0 + x1) * 0.5, base_y + h * 0.5, z), Vector3(x1 - x0, h, 0.6), m.stone)


static func _wall_z(parent: Node3D, m: Dictionary, x: float, z0: float, z1: float, h: float, base_y := 0.0) -> void:
	if z1 - z0 < 0.05:
		return
	L.box(parent, "hall_wall", Vector3(x, base_y + h * 0.5, (z0 + z1) * 0.5), Vector3(0.6, h, z1 - z0), m.stone)


static func _build_hall(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var x0 := HALL.position.x
	var x1 := HALL.end.x
	var z0 := HALL.position.y
	var z1 := HALL.end.y
	# Recessed shutters, hood moulds and rain leaders along the south face.
	for side in [-1,1]:
		for x in [4.1,6.1,8.1]:
			var base:=Vector3(x*side,2.7,-41.67)
			L.box(root,"blind",base,Vector3(1.44,2.1,.09),m.iron,false)
			for i in range(-3,4):
				L.box(root,"louvre",base+Vector3(0,i*.27,.09),Vector3(1.4,.16,.19),m.timber,false).rotation.x=-.28
			for j in [-1,1]:
				L.box(root,"frame",base+Vector3(j*.74,0,.07),Vector3(.09,2.22,.2),m.copper,false)
				L.box(root,"lintel",base+Vector3(0,j*1.1,.07),Vector3(1.66,.12,.28),m.brass,false)
		L.cylinder(root,"drain",Vector3(side*2.85,2.5,-41.55),.145,5,m.copper)
		for h in [1.,3.8,4.9]:
			L.cylinder(root,"collar",Vector3(side*2.85,h,-41.55),.185,.13,m.brass)
		L.box(root,"sill",Vector3(side*5.97,.47,-41.68),Vector3(6.8,.84,.26),m.moss_stone,false)
	L.box(root,"eave",Vector3(0,4.8,-41.62),Vector3(18.75,.29,.44),m.iron,false)
	_omni(root,rt,Vector3(0,3.55,-41),LAMP,5,8)
	# South (doorway x -2.5..2.5), north (x 4..7), west breach z -54..-50.5, east z -51..-47.
	_wall_x(root, m, z1, x0 - 0.3, -2.5, WALL_H)
	_wall_x(root, m, z1, 2.5, x1 + 0.3, WALL_H)
	L.box(root, "south_lintel", Vector3(0, WALL_H - 0.6, z1), Vector3(5.0, 1.2, 0.6), m.stone)
	_wall_x(root, m, z0, x0 - 0.3, 4.0, WALL_H)
	_wall_x(root, m, z0, 7.0, x1 + 0.3, WALL_H)
	L.box(root, "north_lintel", Vector3(5.5, WALL_H - 0.7, z0), Vector3(3.0, 1.4, 0.6), m.stone)
	_wall_z(root, m, x0, z0, -54.0, WALL_H)
	_wall_z(root, m, x0, -50.5, z1, WALL_H)
	# The breach: the wall above stays, propped on a timber; rubble spills out west.
	L.box(root, "breach_head", Vector3(x0, WALL_H - 0.9, -52.25), Vector3(0.6, 1.8, 3.5), m.moss_stone)
	_strut(root, "breach_prop", Vector3(x0 + 0.2, 0, -53.6), Vector3(x0 + 0.2, WALL_H - 1.8, -53.4), 0.26, m.timber)
	for i in 7:
		var rr := L.box(root, "rubble", Vector3(x0 - 1.2 - float(i % 3) * 0.9, 0.22 + float(i % 2) * 0.1, -54.6 + float(i) * 0.75),
			Vector3(0.9 - float(i % 3) * 0.15, 0.44, 0.7), m.moss_stone, false)
		rr.rotation = Vector3(0.2 * float(i % 2), float(i) * 0.7, 0.15)
	_wall_z(root, m, x1, z0, -51.0, WALL_H)
	_wall_z(root, m, x1, -47.0, z1, WALL_H)
	L.box(root, "east_lintel", Vector3(x1, WALL_H - 0.7, -49.0), Vector3(0.6, 1.4, 4.0), m.stone)
	# Roof slab: shelter below, deck above.
	L.box(root, "hall_roof", Vector3(0, DECK_Y - 0.2, (z0 + z1) * 0.5), Vector3(HALL.size.x + 0.6, 0.4, HALL.size.y + 0.6), m.stone)
	# Corner buttresses and a cornice band so the house reads from the field.
	for cx: float in [x0 - 0.5, x1 + 0.5]:
		for cz: float in [z0 - 0.5, z1 + 0.5]:
			L.box(root, "buttress", Vector3(cx, 2.4, cz), Vector3(1.0, 4.8, 1.0), m.moss_stone)
	L.box(root, "cornice_s", Vector3(0, DECK_Y - 0.5, z1 + 0.35), Vector3(HALL.size.x + 1.0, 0.25, 0.2), m.iron, false)
	L.box(root, "cornice_n", Vector3(0, DECK_Y - 0.5, z0 - 0.35), Vector3(HALL.size.x + 1.0, 0.25, 0.2), m.iron, false)
	# Keep both ends of the name clear of the rain leaders.
	var station := _label(root, Vector3(0, WALL_H - 0.78, z1 + 0.35), 0.0, "GREY REACH LISTENING STATION  •  No. 4", AMBER, 38)
	Signs.board(station, 0.0, m, {"mat": m.iron, "glow": true})
	# The operator's desk and log.
	L.box(root, "log_desk", LOG_DESK + Vector3(0, 0.45, 0), Vector3(2.0, 0.9, 1.0), m.timber)
	L.box(root, "log_book", LOG_DESK + Vector3(0, 0.93, 0.1), Vector3(0.7, 0.06, 0.5), m.paper, false)
	L.box(root, "operator_chair", LOG_DESK + Vector3(0.4, 0.25, 1.1), Vector3(0.55, 0.5, 0.55), m.timber, false).rotation.y = 0.6
	_omni(root, rt, Vector3(4.5, 3.6, -46.0), LAMP, 1.4, 9.0)
	_omni(root, rt, Vector3(-4.0, 3.6, -52.0), LAMP, 1.2, 8.0)
	# Hanging lamp housings.
	for lp: Vector3 in [Vector3(4.5, 4.0, -46.0), Vector3(-4.0, 4.0, -52.0)]:
		L.cylinder(root, "lamp_chain", lp + Vector3(0, 0.5, 0), 0.03, 0.9, m.iron)
		L.cylinder(root, "lamp_glass", lp, 0.18, 0.34, m.lamp)
	# Cable racks along the walls.
	for i in 5:
		L.box(root, "cable_tray", Vector3(-8.4, 3.8, -54.0 + float(i) * 2.8), Vector3(0.3, 0.12, 2.0), m.iron, false)
	# Water pooled where the breach lets the Reach in.
	L.box(root, "hall_puddle", Vector3(-6.8, 0.015, -52.4), Vector3(3.2, 0.02, 2.4), m.water, false)


static func _build_transmitter(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var c := TRANSMITTER
	L.box(root, "transmitter", c + Vector3(0, 1.3, 0), Vector3(5.4, 2.6, 0.9), m.iron)
	L.box(root, "transmitter_face", c + Vector3(0, 1.3, 0.46), Vector3(5.0, 2.3, 0.04), m.timber, false)
	L.box(root, "transmitter_crown", c + Vector3(0, 2.75, 0), Vector3(5.7, 0.3, 1.1), m.brass, false)
	# Spark gap between two brass balls.
	L.cylinder(root, "spark_post_a", c + Vector3(0.6, 3.25, 0), 0.05, 0.7, m.brass)
	L.cylinder(root, "spark_post_b", c + Vector3(-0.6, 3.25, 0), 0.05, 0.7, m.brass)
	for sx: float in [-0.35, 0.35]:
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		ball.mesh = sm
		ball.material_override = m.brass
		ball.position = c + Vector3(sx, 3.6, 0)
		root.add_child(ball)
	# Sockets: dark rings, each with a status lamp; the parts appear when seated.
	for spec: Array in [["coil", COIL_SOCKET], ["reed", REED_SOCKET]]:
		var sp: Vector3 = spec[1]
		var ring := L.cylinder(root, spec[0] + "_socket", sp, 0.36, 0.12, m.dead, false, 16)
		ring.rotation.x = PI * 0.5
		var lamp := L.cylinder(root, spec[0] + "_lamp_node", sp + Vector3(0, 0.75, 0.05), 0.09, 0.08, m.dead, false, 12)
		lamp.rotation.x = PI * 0.5
		rt[spec[0] + "_lamp"] = lamp.get_child(0)
		_label(root, sp + Vector3(0, -0.6, 0.12), 0.0, "COIL" if spec[0] == "coil" else "REED", STATIC_COL, 30)
	var coil := Node3D.new()
	coil.name = "seated_coil"
	root.add_child(coil)
	coil.position = COIL_SOCKET + Vector3(0, 0, 0.22)
	var core := L.cylinder(coil, "coil_core", Vector3.ZERO, 0.14, 0.62, m.iron, false, 12)
	core.rotation.x = PI * 0.5
	for i in 6:
		var wind := L.cylinder(coil, "coil_wind", Vector3(0, 0, -0.25 + float(i) * 0.1), 0.22, 0.06, m.copper, false, 14)
		wind.rotation.x = PI * 0.5
	rt.coil_node = coil
	var reed := Node3D.new()
	reed.name = "seated_reed"
	root.add_child(reed)
	reed.position = REED_SOCKET + Vector3(0, 0, 0.22)
	L.box(reed, "reed_block", Vector3.ZERO, Vector3(0.5, 0.22, 0.3), m.brass, false)
	L.box(reed, "reed_tongue", Vector3(0, 0.14, 0.05), Vector3(0.06, 0.04, 0.4), m.brass, false)
	rt.reed_node = reed
	# Conduit from the cabinet out of the north door to the mast foot.
	var pts := PackedVector3Array([c + Vector3(2.8, 0, 0.6), Vector3(5.5, 0, -54.0), Vector3(5.5, 0, -57.4), Vector3(1.6, 0, -58.0)])
	rt.conduit = L.add_floor_conduit(root, pts, m.conduit_off, m.conduit_on, 0.26)


static func _build_deck(root: Node3D, m: Dictionary, _rt: Dictionary) -> void:
	var x0 := HALL.position.x - 0.3
	var x1 := HALL.end.x + 0.3
	var z0 := HALL.position.y - 0.3
	var z1 := HALL.end.y + 0.3
	var py := DECK_Y + 0.55
	# Parapet, with the east gap at z -55..-52 onto the stair landing.
	L.box(root, "parapet_s", Vector3(0, py, z1 - 0.15), Vector3(x1 - x0, 1.1, 0.3), m.stone)
	L.box(root, "parapet_n", Vector3(0, py, z0 + 0.15), Vector3(x1 - x0, 1.1, 0.3), m.stone)
	L.box(root, "parapet_w", Vector3(x0 + 0.15, py, (z0 + z1) * 0.5), Vector3(0.3, 1.1, z1 - z0), m.stone)
	L.box(root, "parapet_e_n", Vector3(x1 - 0.15, py, (z0 + -55.0) * 0.5), Vector3(0.3, 1.1, -55.0 - z0), m.stone)
	L.box(root, "parapet_e_s", Vector3(x1 - 0.15, py, (-52.0 + z1) * 0.5), Vector3(0.3, 1.1, z1 - -52.0), m.stone)
	# Landing x 9.3..14, z -55..-52 and the stair down to the field.
	L.box(root, "landing", Vector3((x1 + 14.0) * 0.5, DECK_Y - 0.2, -53.5), Vector3(14.0 - x1, 0.4, 3.0), m.stone)
	L.box(root, "landing_rail_n", Vector3((x1 + 14.0) * 0.5, py, -54.85), Vector3(14.0 - x1, 1.1, 0.3), m.iron)
	L.box(root, "landing_rail_e", Vector3(13.85, py, -53.5), Vector3(0.3, 1.1, 3.0), m.iron)
	L.box(root, "landing_rail_s", Vector3((x1 + 11.0) * 0.5, py, -52.15), Vector3(11.0 - x1, 1.1, 0.3), m.iron)
	_strut(root, "landing_post", Vector3(13.6, 0, -54.7), Vector3(13.6, DECK_Y - 0.4, -54.7), 0.3, m.iron, true)
	_strut(root, "landing_post", Vector3(13.6, 0, -52.3), Vector3(13.6, DECK_Y - 0.4, -52.3), 0.3, m.iron, true)
	L.staircase(root, "station_stair", STAIR_FOOT, STAIR_TOP, 2.4, m.stone, m.iron)
	for i in 3:
		var z := -42.5 - float(i) * 3.5
		var top := DECK_Y * (STAIR_FOOT.z - z) / (STAIR_FOOT.z - STAIR_TOP.z) - 0.55
		if top > 0.4:
			_strut(root, "stair_pier", Vector3(12.5, 0, z), Vector3(12.5, top, z), 0.6, m.moss_stone)


static func _build_room(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var x0 := ROOM.position.x
	var x1 := ROOM.end.x
	var z0 := ROOM.position.y
	var z1 := ROOM.end.y
	var y := DECK_Y
	var h := ROOM_ROOF - y
	# Iron frame posts.
	for px: float in [x0, -3.0, -1.5, 1.5, 3.0, x1]:
		for pz: float in [z0, z1]:
			L.box(root, "room_post", Vector3(px, y + h * 0.5, pz), Vector3(0.22, h, 0.22), m.iron)
	for pz: float in [z0 + 2.5, z0 + 5.0, z0 + 7.5]:
		for px: float in [x0, x1]:
			L.box(root, "room_post", Vector3(px, y + h * 0.5, pz), Vector3(0.22, h, 0.22), m.iron)
	# Sill wall, then glass. South door x -1.5..1.5.
	var sill := 0.9
	for seg: Vector2 in [Vector2(x0, -1.5), Vector2(1.5, x1)]:
		L.box(root, "sill_s", Vector3((seg.x + seg.y) * 0.5, y + sill * 0.5, z1), Vector3(seg.y - seg.x, sill, 0.25), m.stone)
		L.box(root, "glass_s", Vector3((seg.x + seg.y) * 0.5, y + sill + (h - sill) * 0.5, z1), Vector3(seg.y - seg.x, h - sill, 0.06), m.glass)
	L.box(root, "door_head", Vector3(0, ROOM_ROOF - 0.35, z1), Vector3(3.0, 0.7, 0.25), m.iron)
	L.box(root, "sill_n", Vector3(0, y + sill * 0.5, z0), Vector3(x1 - x0, sill, 0.25), m.stone)
	L.box(root, "glass_n", Vector3(0, y + sill + (h - sill) * 0.5, z0), Vector3(x1 - x0, h - sill, 0.06), m.glass)
	L.box(root, "sill_e", Vector3(x1, y + sill * 0.5, (z0 + z1) * 0.5), Vector3(0.25, sill, z1 - z0), m.stone)
	L.box(root, "glass_e", Vector3(x1, y + sill + (h - sill) * 0.5, (z0 + z1) * 0.5), Vector3(0.06, h - sill, z1 - z0), m.glass)
	L.box(root, "sill_w", Vector3(x0, y + sill * 0.5, (z0 + z1) * 0.5), Vector3(0.25, sill, z1 - z0), m.stone)
	# West glass: two panes smashed out; the sill still holds.
	for pz: Vector2 in [Vector2(z0, z0 + 2.5), Vector2(z0 + 7.5, z1)]:
		L.box(root, "glass_w", Vector3(x0, y + sill + (h - sill) * 0.5, (pz.x + pz.y) * 0.5), Vector3(0.06, h - sill, pz.y - pz.x), m.glass)
	for i in 6:
		var shard := L.box(root, "shard", Vector3(x0 + 0.5 + float(i % 3) * 0.4, y + 0.02, z0 + 3.0 + float(i) * 0.65), Vector3(0.3, 0.02, 0.18), m.glass, false)
		shard.rotation.y = float(i) * 1.1
	# Roof (second shelter), copper cupola and spire.
	L.box(root, "room_roof", Vector3(0, ROOM_ROOF + 0.2, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.8, 0.4, z1 - z0 + 0.8), m.iron)
	L.cone(root, "cupola", Vector3(0, ROOM_ROOF + 1.1, (z0 + z1) * 0.5), 3.4, 0.6, 1.4, m.copper, 8)
	L.cylinder(root, "spire", Vector3(0, ROOM_ROOF + 2.6, (z0 + z1) * 0.5), 0.07, 1.8, m.brass)
	# Console: receiver horn in the middle, open key west, sealed key east.
	L.box(root, "console_desk", CONSOLE + Vector3(0, 0.5, 0), Vector3(9.0, 1.0, 1.2), m.timber)
	L.box(root, "console_top", CONSOLE + Vector3(0, 1.03, 0.05), Vector3(9.2, 0.06, 1.35), m.brass, false)
	var horn := L.cone(root, "receiver_horn", CONSOLE + Vector3(0, 1.75, -0.1), 0.06, 0.55, 1.2, m.brass, 16)
	_flare(horn,m)
	horn.rotation.x = PI * 0.42
	L.box(root, "receiver_grille", CONSOLE + Vector3(0, 1.2, 0.45), Vector3(0.9, 0.3, 0.06), m.iron, false)
	Signs.board(_label(root, CONSOLE + Vector3(0, 2.88, 0.1), 0.0, "RECEIVER", LAMP, 36), 0.0, m, {"mat": m.iron, "chain": 0.52})
	for spec: Array in [["open", OPEN_USE, OPEN_COL, "OPEN BAND"], ["private", PRIVATE_USE, PRIVATE_COL, "SEALED BAND"]]:
		var base: Vector3 = Vector3((spec[1] as Vector3).x, DECK_Y, CONSOLE.z)
		L.box(root, spec[0] + "_key_plate", base + Vector3(0, 1.08, 0.2), Vector3(1.2, 0.05, 0.7), m.iron, false)
		var pivot := Node3D.new()
		pivot.name = spec[0] + "_key"
		root.add_child(pivot)
		pivot.position = base + Vector3(0, 1.15, 0.05)
		L.box(pivot, "key_arm", Vector3(0, 0.03, 0.22), Vector3(0.14, 0.06, 0.5), m.brass, false)
		var knob := L.cylinder(pivot, "key_knob", Vector3(0, 0.1, 0.42), 0.09, 0.1, m.timber, false, 12)
		rt[spec[0] + "_key"] = pivot
		var glow := L.cylinder(root, spec[0] + "_glow_node", base + Vector3(0, 1.12, -0.35), 0.12, 0.05, m.dead, false, 14)
		rt[spec[0] + "_glow"] = glow.get_child(0)
		Signs.board(_label(root, base + Vector3(0, 1.48, -0.15), 0.0, spec[3], spec[2], 34), 0.0, m, {"mat": m.iron, "post": 0.42})
		knob.name = "key_knob"
	var plate := _label(root, CONSOLE + Vector3(0, 0.72, 0.60), 0.0, "THE ROAD  •  ONE KEY", STATIC_COL, 26)
	Signs.board(plate, 0.0, m, {"mat": m.iron, "glow": true})
	_omni(root, rt, Vector3(0, ROOM_ROOF - 0.6, -49.0), LAMP, 1.6, 10.0)
	L.cylinder(root, "room_lamp", Vector3(0, ROOM_ROOF - 0.5, -49.0), 0.22, 0.3, m.lamp)
	L.cylinder(root, "lamp_chain", Vector3(0, ROOM_ROOF - 0.2, -49.0), 0.03, 0.4, m.iron, false)
	# The map lies between the open key and the receiver.
	L.box(root, "reach_map", CONSOLE + Vector3(-1.8, 1.07, 0.05), Vector3(1.1, 0.02, 0.8), m.paper, false).rotation.y = 0.14
	L.box(root, "stool", Vector3(0.8, y + 0.35, -51.0), Vector3(0.5, 0.7, 0.5), m.timber, false)


static func _build_mast(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var base := MAST
	var b := 1.5
	var t := 0.3
	L.box(root, "mast_plinth", base + Vector3(0, 0.3, 0), Vector3(4.0, 0.6, 4.0), m.moss_stone)
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var levels := 8
	for c: Vector2 in corners:
		_strut(root, "mast_leg", base + Vector3(c.x * b, 0.6, c.y * b), base + Vector3(c.x * t, MAST_H, c.y * t), 0.22, m.rust, true)
	for lv in range(1, levels):
		var f := float(lv) / float(levels)
		var y := 0.6 + (MAST_H - 0.6) * f
		var r := lerpf(b, t, f)
		var fn := float(lv - 1) / float(levels)
		var yn := 0.6 + (MAST_H - 0.6) * fn
		var rn := lerpf(b, t, fn)
		for i in 4:
			var c0: Vector2 = corners[i]
			var c1: Vector2 = corners[(i + 1) % 4]
			_strut(root, "mast_ring", base + Vector3(c0.x * r, y, c0.y * r), base + Vector3(c1.x * r, y, c1.y * r), 0.1, m.rust)
			_strut(root, "mast_brace", base + Vector3(c0.x * rn, yn, c0.y * rn), base + Vector3(c1.x * r, y, c1.y * r), 0.07, m.iron)
	# Lamp cage, lamp and the choice beam at the top.
	var top := base + Vector3(0, MAST_H, 0)
	L.box(root, "mast_cap", top + Vector3(0, 0.1, 0), Vector3(1.0, 0.2, 1.0), m.iron, false)
	var lamp := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.42
	sm.height = 0.84
	lamp.mesh = sm
	lamp.material_override = m.dead
	lamp.position = top + Vector3(0, 0.7, 0)
	root.add_child(lamp)
	rt.mast_lamp = lamp
	var ml := _omni(root, rt, top + Vector3(0, 0.9, 0), AMBER, 3.0, 26.0, false)
	ml.visible = false
	rt.mast_light = ml
	var beam_pivot := Node3D.new()
	beam_pivot.name = "beam"
	root.add_child(beam_pivot)
	beam_pivot.position = top + Vector3(0, 0.7, 0)
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.4
	cm.bottom_radius = 0.2
	cm.height = 40.0
	shaft.mesh = cm
	shaft.material_override = m.beam
	shaft.rotation.x = PI * 0.5 - 0.08
	shaft.position = Vector3(0, 1.6, 20.0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam_pivot.add_child(shaft)
	var spot := SpotLight3D.new()
	spot.spot_range = 60.0
	spot.spot_angle = 9.0
	spot.light_energy = 6.0
	spot.light_volumetric_fog_energy = 2.0
	spot.rotation.y = PI
	beam_pivot.add_child(spot)
	beam_pivot.visible = false
	spot.visible = false
	rt.beam = beam_pivot
	rt.beam_mat = m.beam
	rt.beam_light = spot
	# Arcs: short bright bolts that flicker down the lattice in a storm.
	for i in 10:
		var f := float(i) / 10.0
		var y := 3.0 + (MAST_H - 4.0) * f
		var r := lerpf(b, t, (y - 0.6) / (MAST_H - 0.6)) + 0.2
		var ang := float(i) * 2.1
		var a := base + Vector3(cos(ang) * r, y, sin(ang) * r)
		var arc := _strut(root, "mast_arc", a, a + Vector3(cos(ang + 1.4) * 0.9, -1.6, sin(ang + 1.4) * 0.9), 0.05, m.arc)
		arc.visible = false
		(rt.arcs as Array).append(arc)
	# Guy wires to ground anchors.
	for g: Vector3 in [Vector3(-14.0, 0, -61.0), Vector3(14.0, 0, -61.0), Vector3(-22.0, 0, -46.0), Vector3(-19.0, 0, -52.0)]:
		_strut(root, "guy_wire", base + Vector3(0, MAST_H * 0.7, 0), g + Vector3(0, 0.4, 0), 0.035, m.iron)
		L.box(root, "guy_anchor", g + Vector3(0, 0.25, 0), Vector3(0.7, 0.5, 0.7), m.moss_stone)
	Signs.board(_label(root, base + Vector3(0, 1.4, 1.92), 0.0, "DANGER  •  LIVE MAST", Color("ff6a4a"), 32), 0.0, m, {"mat": m.iron, "post": 0.8})


static func _flare(node:Node3D,m:Dictionary):
	var visual:=node.get_child(0) as MeshInstance3D
	var mesh:=visual.mesh as CylinderMesh
	mesh.cap_top=false
	# Lining faces inward. Raised rim and flutes turn with the listening horn.
	var inside:=visual.duplicate() as MeshInstance3D
	var lining:StandardMaterial3D=m.iron.duplicate()
	lining.cull_mode=BaseMaterial3D.CULL_FRONT
	inside.material_override=lining
	inside.scale=Vector3(.97,1,.97)
	node.add_child(inside)
	var lip:=MeshInstance3D.new()
	var rim:=TorusMesh.new()
	rim.inner_radius=mesh.top_radius*.95
	rim.outer_radius=mesh.top_radius*1.045
	lip.mesh=rim
	lip.material_override=m.brass
	node.add_child(lip)
	lip.position.y=mesh.height*.5
	for i in 12:
		var v:=Vector3(sin(i*TAU/12.),0,cos(i*TAU/12.))
		_strut(node,"rib",v*mesh.bottom_radius-Vector3.UP*mesh.height*.5,v*mesh.top_radius+Vector3.UP*mesh.height*.5,mesh.top_radius*.04,m.copper)


static func _build_field(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Three great listening horns; the third has fallen into the wet.
	var horns: Array = []
	for spec: Array in [[Vector3(-17.0, 0, -44.0), 0.7], [Vector3(18.0, 0, -58.0), -2.4]]:
		var pos: Vector3 = spec[0]
		L.box(root, "horn_plinth", pos + Vector3(0, 0.4, 0), Vector3(2.0, 0.8, 2.0), m.moss_stone)
		L.cylinder(root, "horn_pillar", pos + Vector3(0, 2.2, 0), 0.3, 2.8, m.iron, true)
		var pivot := Node3D.new()
		pivot.name = "listening_horn"
		root.add_child(pivot)
		pivot.position = pos + Vector3(0, 3.8, 0)
		pivot.rotation.y = spec[1]
		pivot.set_meta("yaw", spec[1])
		var bell := L.cone(pivot, "horn_bell", Vector3(0, 0.4, 1.6), 0.25, 1.9, 3.4, m.brass, 18)
		_flare(bell,m)
		bell.rotation.x = PI * 0.5 - 0.15
		var throat := L.cylinder(pivot, "horn_throat", Vector3(0, 0.15, -0.6), 0.22, 1.4, m.brass, false, 12)
		throat.rotation.x = PI * 0.5
		horns.append(pivot)
	rt.horns = horns
	var fallen := L.cone(root, "fallen_horn", Vector3(-15.5, 1.5, -58.5), 0.25, 1.9, 3.4, m.rust, 18)
	_flare(fallen,m)
	fallen.rotation = Vector3(PI * 0.5 - 0.3, 0.9, 0.25)
	L.box(root, "fallen_plinth", Vector3(-17.5, 0.3, -60.0), Vector3(2.0, 0.6, 2.0), m.moss_stone)
	# Broken sister mast, snapped at the knee.
	_strut(root, "stub_mast", Vector3(18.5, 0, -40.0), Vector3(18.5, 6.5, -40.4), 0.4, m.rust, true)
	_strut(root, "stub_fallen", Vector3(18.6, 6.4, -40.4), Vector3(22.5, 0.4, -46.0), 0.3, m.rust)
	# Pools, reeds and a sagging fence line.
	for spec2: Array in [[Vector3(-12.0, 0.015, -37.5), Vector3(5.0, 0.02, 3.0)], [Vector3(15.5, 0.015, -48.0), Vector3(3.5, 0.02, 4.0)], [Vector3(-20.0, 0.015, -55.0), Vector3(3.0, 0.02, 5.0)], [Vector3(6.0, 0.015, -60.2), Vector3(4.0, 0.02, 2.4)]]:
		L.box(root, "pool", spec2[0], spec2[1], m.water, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8008
	for i in 46:
		var p := Vector3(rng.randf_range(X_MIN + 1.0, X_MAX - 1.0), 0, rng.randf_range(Z_MIN + 1.0, Z_MAX - 1.0))
		if HALL.grow(2.0).has_point(Vector2(p.x, p.z)) or Vector2(p.x - MAST.x, p.z - MAST.z).length() < 3.0:
			continue
		if p.x > 10.5 and p.x < 15.0 and p.z > -56.0 and p.z < -39.0:
			continue
		var hgt := rng.randf_range(0.6, 1.4)
		var reed := L.box(root, "reed", p + Vector3(0, hgt * 0.5, 0), Vector3(0.05, hgt, 0.05), m.reed, false)
		reed.rotation = Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
	for i in 9:
		var x := -22.0 + float(i) * 2.2
		var post := L.box(root, "fence_post", Vector3(x, 0.6, -35.2), Vector3(0.14, 1.2, 0.14), m.timber, false)
		post.rotation.z = 0.12 * sin(float(i) * 1.9)
		if i < 8 and i != 4:
			L.box(root, "fence_wire", Vector3(x + 1.1, 0.9 - 0.08 * float(i % 3), -35.2), Vector3(2.2, 0.02, 0.02), m.rust, false)
	# Gas lamps on posts guiding to the south door and the stair.
	for lp: Vector3 in [Vector3(-3.6, 0, -38.0), Vector3(3.6, 0, -38.0), Vector3(15.0, 0, -38.6)]:
		L.cylinder(root, "lamp_post", lp + Vector3(0, 1.4, 0), 0.08, 2.8, m.iron, true)
		L.cylinder(root, "lamp_head", lp + Vector3(0, 2.95, 0), 0.2, 0.36, m.lamp)
		_omni(root, rt, lp + Vector3(0, 3.0, 0), LAMP, 1.1, 7.5)
