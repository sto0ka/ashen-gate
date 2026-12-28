extends RefCounted

## CHAPTER XI — THE DROWNED CATHEDRAL: the finale nave of ch11_cathedral.
##
## Footprint: x -17..17, z -65..-17. This module owns the floor at y 0, the
## walls, the roof and everything under the floor inside the footprint (the
## sunken city is a diorama down to y -44). The only way in is the south
## opening on z -17, x -3.5..3.5, from the parent's hub. The parent's gate
## opens on st.works_done (pressure works) and st.quarter_done (the
## gillwrights' consent). The parent also owns checkpoints and the diving bell.
##
## THE STORY. Seven hundred years ago the Hollow rose under this bay, and a
## King on the cliff sent the city of Merrow a Roll: a list of the people it
## was to pay in names, chosen for him. Merrow refused to let anyone be chosen.
## The whole city voted with a rope crown in this nave, burned the Roll and
## wrote its own: every name, each in its owner's hand. Each pinned their own
## name into the Undertoll drum. Then they opened their own sluices and rang
## it. The Hollow came for the names, found them given, not taken, and could
## not hollow them. Merrow learned to breathe the sea and has sung each
## other's names every tide since, so the deep finds nothing loose.
## The counting rhyme the Crown rang on the Cistern Quay was Merrow's vow. The
## Guild of Wards copied this drum pin for pin. Caelen's Resonance Lock and his
## Key-and-Fork mark are both stolen from a city that consented.
##
## LAYOUT (y up, -z north):
##   * Nave z -48..-17. A central channel |x| < 8 at y 0 where the sea surges
##     run. Raised aisles x ±9.6..±16.4 sit at y 0.45 (with an edge ramp you
##     can walk up anywhere). Galleries at y 3.2 (x ±12.6..±16.4,
##     z -47..-31) are reached by ramps along the outer aisles (z -21..-31).
##   * The MOON stop is at the north end of the west gallery and the CROWN stop
##     mirrors it on the east. The SKULL stop is the crypt grate in the middle
##     of the channel (0, 0, -34).
##   * The choir dais (x ±9.6, z -56..-48, y 1.2), up a central ramp from
##     z -44, carries the UNDERTOLL drum, the NAME plate (west) and the ROLL
##     plate (east).
##   * The glass apse: a glass floor (z -60..-56) over the sunken city, and a
##     sealed water column behind a glass screen (z -60..-64.4) where the
##     CANTOR waits. The KEEP plate is west of the tide wheel, RISE east.
##   * Side chapels at y 0 (x ±10.2..±16.4, z -64.4..-49): the Founders'
##     Vow (west) and the carved Key-and-Fork (east).
##
## PLAY (the camera and controls always stay with the player):
##   1. Arrive. Optionally read the Vow, touch the sign, speak with the Cantor.
##   2. Draw the stops in the order of the rhyme: moon, crown, skull (needs
##      st.works_done). Each verse tells part of why Merrow sank. Once the
##      drum is awake the sea surges down the channel every few seconds.
##      Caught on the channel floor, the player is set gently on an aisle.
##   3. Wake the Undertoll (needs st.quarter_done) to find the one empty pin.
##   4. STEP ONE, irreversible: pin Caelen's NAME (given, so it can never be
##      taken) or the Tithe ROLL (3,011 taken names that Merrow will sing as
##      given). The surges stop. Merrow comes to the glass and sings the round.
##   5. STEP TWO, irreversible, with the city watching: KEEP (Merrow stays
##      under, holding the deep) or RISE (Merrow's vow ends and the city
##      comes up).
##   Sets st.cathedral_done = true and
##   st.cathedral_choice = "<offer>_<tide>": name_keep | name_rise |
##   roll_keep | roll_rise. Also st.cathedral_offer and st.cathedral_tide.
##   The crossing mirror leads to the House of Yesterday.
##
## Respects ch5_orchard.heart_choice (a mute Caelen: Ilse speaks for him), the
## Hesk record (named only if public), ch4_hollow.lk_choice and
## ch9_glass.crown_choice.
##
## Contract: build(game, root, st), step(game, st, delta),
## interact(game, use) -> String, guide(st) -> {text, target} (text <= 42).
## State is JSON-safe and read with defaults. Runtime refs live in
## game.level_root metadata. No dependencies on other new scripts.

const L = preload("res://scripts/level_builder.gd")
const Dressing = preload("res://scripts/chapters/cathedral_dressing.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Swimmers = preload("res://scripts/chapters/cathedral_swimmers.gd")
const Whale = preload("res://scripts/chapters/cathedral_whale.gd")

const CHAPTER := "ch11_cathedral"
const META_KEY := &"cathedral_nave"

const X_MIN := -17.0
const X_MAX := 17.0
const Z_MIN := -65.0
const Z_MAX := -17.0
const WALL_H := 14.0
const DOOR_HALF := 3.5
const DOOR_H := 6.0

const CHANNEL_X := 8.0
const AISLE_X := 9.6
const AISLE_Y := 0.45
const AISLE_Z0 := -47.0
const GALLERY_X := 12.6
const GALLERY_Y := 3.2
const GALLERY_Z0 := -47.0
const GALLERY_Z1 := -31.0
const STAIR_Z0 := -21.0
const DAIS := Rect2(-9.6, -56.0, 19.2, 8.0)
const DAIS_Y := 1.2
const APSE_Z := -60.0
const COLUMN_Z := -64.4
const CHAPEL_X := 10.2
const CAVERN_FLOOR := -44.0

const ENTRY := Vector3(0.0, 0.0, -18.6)
const HUB := Vector3(0.0, 0.0, -14.0)
const MOON_STOP := Vector3(-15.9, GALLERY_Y, -45.0)
const MOON_USE := Vector3(-14.6, GALLERY_Y, -45.0)
const CROWN_STOP := Vector3(15.9, GALLERY_Y, -45.0)
const CROWN_USE := Vector3(14.6, GALLERY_Y, -45.0)
const SKULL_STOP := Vector3(0.0, 0.0, -34.0)
const SKULL_USE := Vector3(0.0, 0.0, -34.0)
const DRUM := Vector3(0.0, DAIS_Y + 1.7, -52.8)
const DRUM_USE := Vector3(0.0, DAIS_Y, -50.4)
const NAME_USE := Vector3(-3.6, DAIS_Y, -50.4)
const ROLL_USE := Vector3(3.6, DAIS_Y, -50.4)
const CANTOR := Vector3(0.0, 3.4, -61.8)
const CANTOR_USE := Vector3(0.0, DAIS_Y, -59.2)
const KEEP_USE := Vector3(-3.8, DAIS_Y, -58.0)
const RISE_USE := Vector3(3.8, DAIS_Y, -58.0)
const VOW_USE := Vector3(-13.6, 0.0, -56.0)
const MARK_USE := Vector3(15.0, 0.0, -56.0)

const REACH := 1.3
const STOP_ORDER := ["moon", "crown", "skull"]
const OFFERS := ["name", "roll"]
const TIDES := ["keep", "rise"]
const CHOICES := ["name_keep", "name_rise", "roll_keep", "roll_rise"]

## Sea surges: calm, warning, then a sheet of water runs south down the
## channel. Runtime only: a reload simply starts a fresh calm.
const SURGE_IDLE := 5.0
const SURGE_WARN := 2.5
const SURGE_RUN := 2.5
const SURGE_PERIOD := SURGE_IDLE + SURGE_WARN + SURGE_RUN
const SURGE_Z0 := -44.0
const SURGE_Z1 := -18.4
const SURGE_HIT := 1.0
const SURGE_FLOOR := 0.3

const ROUND_TIME := 8.0
const CHOICE_STEP := 0.45
const CHOICE_DELAY := 0.35

const SEA := Color("3fd6c4")
const DEEP := Color("0e3b45")
const MOON_COL := Color("7ff0ff")
const CROWN_COL := Color("ffd36b")
const SKULL_COL := Color("bba1ff")
const LANTERN_COL := Color("ffd9a0")
const CANTOR_COL := Color("8ff5dd")
const MERROW_COL := Color("a9e9ff")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")
const DAWN := Color("ffc98f")

const STOPS := {
	"moon": {"stop": MOON_STOP, "use": MOON_USE, "label": "MOON", "verse": "ONE FOR THE MOON THAT SAW IT", "color": MOON_COL},
	"crown": {"stop": CROWN_STOP, "use": CROWN_USE, "label": "CROWN", "verse": "ONE FOR THE CROWN THAT WILLED IT", "color": CROWN_COL},
	"skull": {"stop": SKULL_STOP, "use": SKULL_USE, "label": "SKULL", "verse": "ONE FOR THE SKULL THAT PAID IT", "color": SKULL_COL},
}

const CANTOR_LINES := [
	"Bell-wright. Nobody has walked into Merrow dry in seven hundred years. Mind the floor. The sea is curious.",
	"The stops are the old rhyme. Moon, crown, skull. You know it. Your King's people sang it on a quay.",
	"We are not drowned. Drowning is done to you. We did this, all of us, on purpose.",
	"Every tide we sing each other's names, all of them, so the deep finds nothing loose to take.",
]

const ROLL_ECHO := ["...Orrin...", "...Marlow...", "...Tallis...", "...Dunmore..."]


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"cathedral_seen": false,
		"cathedral_vow": false,
		"cathedral_mark": false,
		"cathedral_cantor": 0,
		"cathedral_stops": [],
		"cathedral_swept": 0,
		"cathedral_cradle": false,
		"cathedral_offer": "",
		"cathedral_round": 0.0,
		"cathedral_tide": "",
		"cathedral_done": false,
		"cathedral_choice": "",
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
	holder.name = "DrownedCathedral"
	root.add_child(holder)
	var rt := {
		"holder": holder,
		"time": 0.0,
		"said": [],
		"lights": [],
		"city_lights": [],
		"caustics": [],
		"stop_lights": {},
		"stop_handles": {},
		"lanterns": [],
		"surge_t": 0.0,
		"surge_warned": false,
		"surge_hit": false,
		"round_said": 0,
		"mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	var m: Dictionary = rt.mats
	_build_shell(holder, m, rt)
	_build_nave(holder, m, rt)
	_build_dais(holder, m, rt)
	_build_apse(holder, m, rt)
	_build_chapels(holder, m, rt)
	_build_city(holder, m, rt)
	_build_lanterns(holder, m, rt)
	_sync(st, rt)
	_animate(st, rt, 0.0)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return
	if _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	var p := _player_pos(game)
	if not bool(st.cathedral_seen) and _inside(p):
		_arrive(game, st, rt)
	if not str(st.cathedral_offer).is_empty() and not bool(st.cathedral_done) and float(st.cathedral_round) > 0.0:
		st.cathedral_round = maxf(0.0, float(st.cathedral_round) - dt)
		_step_round(game, st, rt)
	_step_surge(game, st, rt, dt)
	_animate(st, rt, dt)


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
	for id: String in STOP_ORDER:
		if _near(p, STOPS[id].use, REACH):
			return _stop_prompt(game, st, rt, id, use)
	if _near(p, VOW_USE, REACH):
		if use:
			_read_vow(game, st, rt)
		return "[ E ] READ THE FOUNDERS' VOW"
	if _near(p, MARK_USE, REACH):
		if use:
			_touch_mark(game, st, rt)
		return "[ E ] TOUCH THE CARVED SIGN"
	if _near(p, CANTOR_USE, REACH):
		if use:
			_talk_cantor(game, st, rt)
		if _mute(game):
			return "[ E ] RING THE BELL-TUBE  •  SIGN TO THE CANTOR"
		return "[ E ] RING THE BELL-TUBE  •  SPEAK WITH THE CANTOR"
	if _near(p, NAME_USE, REACH):
		return _offer_prompt(game, st, rt, "name", use)
	if _near(p, ROLL_USE, REACH):
		return _offer_prompt(game, st, rt, "roll", use)
	if _near(p, DRUM_USE, REACH):
		return _drum_prompt(game, st, rt, use)
	if _near(p, KEEP_USE, REACH):
		return _tide_prompt(game, st, rt, "keep", use)
	if _near(p, RISE_USE, REACH):
		return _tide_prompt(game, st, rt, "rise", use)
	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("cathedral_done", false)):
		return {"text": "THE DIVING BELL WAITS  •  HEAD SOUTH", "target": HUB}
	if not bool(st.get("works_done", false)):
		return {"text": "RESTORE THE PRESSURE WORKS", "target": HUB}
	if not bool(st.get("cathedral_seen", false)):
		return {"text": "ENTER THE DROWNED CATHEDRAL", "target": ENTRY}
	var stops := _stops(st)
	if stops.size() < STOP_ORDER.size():
		var nxt: String = STOP_ORDER[stops.size()]
		match nxt:
			"moon":
				return {"text": "DRAW THE MOON STOP  •  WEST GALLERY", "target": MOON_USE}
			"crown":
				return {"text": "DRAW THE CROWN STOP  •  EAST GALLERY", "target": CROWN_USE}
			_:
				return {"text": "DRAW THE SKULL STOP  •  NAVE FLOOR", "target": SKULL_USE}
	if not bool(st.get("quarter_done", false)):
		return {"text": "WIN THE GILLWRIGHTS' CONSENT", "target": HUB}
	var offer := str(st.get("cathedral_offer", ""))
	if offer.is_empty():
		if not bool(st.get("cathedral_cradle", false)):
			return {"text": "WAKE THE UNDERTOLL", "target": DRUM_USE}
		return {"text": "SET THE EMPTY PIN  •  NAME OR ROLL", "target": DRUM_USE}
	if float(st.get("cathedral_round", 0.0)) > 0.0:
		return {"text": "MERROW IS SINGING  •  GO TO THE APSE", "target": CANTOR_USE}
	return {"text": "TURN THE TIDE  •  KEEP OR RISE", "target": CANTOR_USE}


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


## True while the sea surges run down the channel (the drum is awake and the
## empty pin is still empty).
static func surges_active(st: Dictionary) -> bool:
	return _stops(st).size() >= 1 and str(st.get("cathedral_offer", "")).is_empty() \
		and not bool(st.get("cathedral_done", false))


## The surge front's z, or NAN when no surge is running (for tests).
static func surge_front(rt: Dictionary) -> float:
	var c := fmod(float(rt.get("surge_t", 0.0)), SURGE_PERIOD)
	if c < SURGE_IDLE + SURGE_WARN:
		return NAN
	return lerpf(SURGE_Z0, SURGE_Z1, (c - SURGE_IDLE - SURGE_WARN) / SURGE_RUN)


# =============================================================================
# State helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k] if not (d[k] is Array) else []
	var raw: Variant = st.cathedral_stops
	var clean: Array = []
	if raw is Array:
		for s in raw:
			if STOP_ORDER.has(str(s)) and not clean.has(str(s)):
				clean.append(str(s))
	# Stops are drawn in order: keep only an unbroken prefix of the rhyme.
	var ordered: Array = []
	for id: String in STOP_ORDER:
		if clean.has(id):
			ordered.append(id)
		else:
			break
	st.cathedral_stops = ordered
	if not OFFERS.has(str(st.cathedral_offer)):
		st.cathedral_offer = ""
	if not TIDES.has(str(st.cathedral_tide)):
		st.cathedral_tide = ""
	if not CHOICES.has(str(st.cathedral_choice)):
		st.cathedral_choice = ""
	st.cathedral_cantor = int(st.cathedral_cantor)
	st.cathedral_swept = int(st.cathedral_swept)
	st.cathedral_round = clampf(float(st.cathedral_round), 0.0, ROUND_TIME)
	st.cathedral_seen = bool(st.cathedral_seen)
	st.cathedral_vow = bool(st.cathedral_vow)
	st.cathedral_mark = bool(st.cathedral_mark)
	st.cathedral_cradle = bool(st.cathedral_cradle)
	st.cathedral_done = bool(st.cathedral_done)
	# A finished cathedral always carries a full, consistent record.
	if bool(st.cathedral_done):
		if str(st.cathedral_choice).is_empty() and not str(st.cathedral_offer).is_empty() and not str(st.cathedral_tide).is_empty():
			st.cathedral_choice = "%s_%s" % [st.cathedral_offer, st.cathedral_tide]
		if not str(st.cathedral_choice).is_empty():
			var parts := str(st.cathedral_choice).split("_")
			st.cathedral_offer = parts[0]
			st.cathedral_tide = parts[1]
		st.cathedral_round = 0.0
	if not str(st.cathedral_offer).is_empty():
		st.cathedral_cradle = true
		st.cathedral_stops = STOP_ORDER.duplicate()


static func _stops(st: Dictionary) -> Array:
	var s: Variant = st.get("cathedral_stops", [])
	return s if s is Array else []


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
	return p.x > X_MIN and p.x < X_MAX and p.z > Z_MIN and p.z < Z_MAX - 0.8 and p.y > -2.0


static func _in_channel(p: Vector3) -> bool:
	return absf(p.x) < CHANNEL_X and p.z > SURGE_Z0 - 0.5 and p.z < Z_MAX and p.y < SURGE_FLOOR and p.y > -2.0


static func _near(p: Vector3, at: Vector3, r: float) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.2


static func _level(game, id: String) -> Dictionary:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get(id) is Dictionary:
		return (states as Dictionary)[id]
	return {}


static func _heart(game) -> String:
	return str(_level(game, "ch5_orchard").get("heart_choice", ""))


static func _mute(game) -> bool:
	return _heart(game) == "caelen"


static func _crown(game) -> String:
	var c := str(_level(game, "ch9_glass").get("crown_choice", ""))
	return c if c in ["remember", "forgive", "hold"] else ""


static func _lock(game) -> String:
	var c := str(_level(game, "ch4_hollow").get("lk_choice", ""))
	return c if c in ["barge", "mark"] else ""


static func _hesk(game) -> String:
	var flags: Variant = game.get("story_flags")
	if flags is Array:
		return Hesk.result(game)
	return ""


static func _say(game, rt: Dictionary, speaker: String, line: String, seconds: float, color: Color) -> void:
	(rt.said as Array).append([speaker, line])
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


## Caelen's line, or Ilse's for him when he gave his voice to the Orchard.
static func _caelen(game, rt: Dictionary, line: String, for_him: String, seconds := 4.2) -> void:
	if _mute(game):
		_say(game, rt, "ILSE", for_him, seconds, ILSE_COL)
	else:
		_say(game, rt, "CAELEN", line, seconds, CAELEN_COL)


static func _banner(game, text: String, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("show_style_banner"):
		(n as Object).call("show_style_banner", text, color)


## Additive story shake, never above the 0.12 m story cap.
static func _shake(game, amount: float) -> void:
	var settings: Variant = game.get("settings")
	var scale := 1.0
	if settings is Dictionary and bool((settings as Dictionary).get("reduced_motion", false)):
		scale = 0.4
	game.camera_shake = maxf(float(game.camera_shake), minf(amount, 0.12) * scale)


static func _place_player(game, at: Vector3) -> void:
	var pl: Variant = game.get("player")
	if pl is CharacterBody3D and is_instance_valid(pl):
		(pl as CharacterBody3D).global_position = at + Vector3.UP * 0.1
		(pl as CharacterBody3D).velocity = Vector3.ZERO
		var held: Variant = game.get("held_body")
		if is_instance_valid(held) and held is RigidBody3D:
			(held as RigidBody3D).gravity_scale = 1.0
		game.set("held_body", null)
		if game.has_method("_reset_arrival_motion"):
			game.call("_reset_arrival_motion")


# =============================================================================
# Story beats
# =============================================================================

static func _arrive(game, st: Dictionary, rt: Dictionary) -> void:
	st.cathedral_seen = true
	game._sound_at("underwater_bell", CANTOR, 0.8)
	game._story_event("cathedral_arrival", "THE DROWNED CATHEDRAL",
		"The pressure works held, and the sea stood back from the door like a congregation making room. Inside, the Cathedral of Merrow is dry and dripping, lit green from below. Its whole north end is glass. Under the apse floor, forty fathoms down, a city keeps its lamps lit: streets, roofs, a second cathedral the image of this one. Between the city and the glass, hundreds of gillwrights hang in the water with lanterns, watching me come in. Nobody drowned Merrow. Merrow is still here.",
		"THE DROWNED CATHEDRAL")
	_caelen(game, rt, "They're all watching. ...A whole city that never left.",
		"He's stopped in the doorway. There are people under the floor, Caelen. Hundreds. Watching us.")


static func _read_vow(game, st: Dictionary, rt: Dictionary) -> void:
	st.cathedral_vow = true
	game._sound_at("chime", VOW_USE + Vector3.UP, 0.8)
	var body := "The Founders' Vow is cut into a lectern of black stone, worn smooth where seven centuries of hands rested on it: \"We will not be chosen. If the deep must have names, it shall have all of ours, and every one given by its own hand. Let no Roll be written over Merrow but the one we write ourselves. Let every tide sing every name, so that none of us is ever loose.\" Under it, thousands of signatures, scratched in with knives, needles, fish-hooks. Some are only a mark. They all count."
	game._story_event("cathedral_vow", "THE FOUNDERS' VOW", body, "THE FOUNDERS' VOW  •  JOURNAL")
	if not bool(rt.get("vow_said", false)):
		rt.vow_said = true
		_caelen(game, rt, "Everyone signed. Even the ones who could only make a mark.",
			"He's running his thumb down the names. Even the ones that are only a mark.")


static func _touch_mark(game, st: Dictionary, rt: Dictionary) -> void:
	st.cathedral_mark = true
	game._sound_at("iron_release", MARK_USE + Vector3.UP * 1.5, 0.9)
	var body := "The east chapel wall carries one carving, a metre high: a key crossed with a tuning fork inside a ring. The Key-and-Fork. My master's mark. Here it is older than the Guild of Wards, and the chapel plaque says what it meant to the people who cut it: the key is the lock you agree to, the fork is the song you keep. It was never a maker's mark. It was a vote."
	match _lock(game):
		"mark":
			body += " I filed this sign off the Great Lock so it couldn't call me home. Down here nobody ever needed to file it off. They meant it."
		"barge":
			body += " I left this sign on the Great Lock and put out the barge's light instead. I didn't know what I was keeping."
	game._story_event("cathedral_mark", "THE KEY-AND-FORK", body, "THE CARVED SIGN  •  JOURNAL")
	if not bool(rt.get("mark_said", false)):
		rt.mark_said = true
		_caelen(game, rt, "That's my mark. ...No. That was never mine.",
			"He touched it and pulled his hand back like it was hot. Caelen... that's your mark.")


static func _talk_cantor(game, st: Dictionary, rt: Dictionary) -> void:
	var i := int(st.cathedral_cantor)
	st.cathedral_cantor = i + 1
	game._sound_at("vo_chime_echo", CANTOR, 0.85)
	_say(game, rt, "THE CANTOR", CANTOR_LINES[i % CANTOR_LINES.size()], 4.8, CANTOR_COL)
	if i == 0:
		var c := _crown(game)
		match c:
			"remember":
				_say(game, rt, "THE CANTOR", "They say you wrote a whole district's names on a board in the rain. Good. A name kept in the open is hard to steal.", 4.8, CANTOR_COL)
			"forgive":
				_say(game, rt, "THE CANTOR", "They say you broke a crown and let a district go unwritten. We know that freedom. It is cold at first.", 4.8, CANTOR_COL)
			"hold":
				_say(game, rt, "THE CANTOR", "They say you carry a crown of names now. Then you know the weight of names that did not choose you.", 4.8, CANTOR_COL)
		var body := "A gillwright hangs on the far side of the apse glass, older than anyone I have ever seen, a lantern tied at her throat and the slits of gills opening and closing along her neck. She speaks through a brass bell-tube set in the glass. She is the Cantor. She leads the round, the song in which Merrow sings every one of its names every tide."
		if _mute(game):
			body += " I couldn't answer her. I didn't need to. She reads hands. Everyone down here does. They haven't spoken aloud in seven hundred years either."
		game._story_event("cathedral_cantor", "THE CANTOR OF MERROW", body, "")


static func _stop_prompt(game, st: Dictionary, rt: Dictionary, id: String, use: bool) -> String:
	var label: String = STOPS[id].label
	var stops := _stops(st)
	if stops.has(id):
		return "THE %s STOP  •  DRAWN" % label
	if not bool(st.get("works_done", false)):
		return "THE %s STOP  •  NO PRESSURE IN THE PIPES" % label
	var nxt: String = STOP_ORDER[stops.size()]
	if nxt != id:
		if use:
			game._sound_at("vo_chime_echo", STOPS[id].stop, 0.6)
		return "THE %s STOP  •  THE ROUND BEGINS WITH THE %s" % [label, STOPS[nxt].label]
	if use:
		_draw_stop(game, st, rt, id)
		return "THE %s STOP  •  DRAWN" % label
	return "[ E ] DRAW THE %s STOP  •  %s" % [label, STOPS[id].verse]


static func _draw_stop(game, st: Dictionary, rt: Dictionary, id: String) -> void:
	var stops := _stops(st).duplicate()
	if stops.has(id) or STOP_ORDER[stops.size()] != id:
		return
	stops.append(id)
	st.cathedral_stops = stops
	var at: Vector3 = STOPS[id].stop
	game._sound_at("lever", at, 0.8)
	game._sound_at("underwater_bell", DRUM, 0.7 + 0.1 * stops.size())
	game._sound_at("choir_whisper", CANTOR, 0.9)
	_shake(game, 0.06)
	_banner(game, STOPS[id].verse, STOPS[id].color)
	match id:
		"moon":
			rt.surge_t = 0.0
			rt.surge_warned = false
			rt.surge_hit = false
			_say(game, rt, "MERROW", "One for the moon that saw it.", 3.6, MERROW_COL)
			game._story_event("cathedral_moon", "ONE FOR THE MOON THAT SAW IT",
				"The stop came out with a sigh of air and a row of pins woke on the drum. Beyond the glass the gillwrights sang the first line of a rhyme I know too well. Then the Cantor, through the bell-tube: seven hundred years ago the Hollow rose under this bay. A King on the cliff sent Merrow a Roll, a list of who would pay in names for his Gate. The fishers. The poor. Anyone who couldn't argue. They saw it. They read every name. The drum is awake now, and so is the sea: it runs down the nave floor every few breaths.",
				"THE SEA STIRS  •  KEEP OFF THE NAVE FLOOR WHEN IT RUNS")
			_caelen(game, rt, "A Roll. Of course there was a Roll. ...Watch the floor. The sea's coming in.",
				"He flinched at the word Roll. ...The floor, Caelen. The sea's coming in.")
		"crown":
			_say(game, rt, "MERROW", "One for the crown that willed it.", 3.6, MERROW_COL)
			game._story_event("cathedral_crown", "ONE FOR THE CROWN THAT WILLED IT",
				"In Merrow, the Cantor says, the crown was a hoop of wet rope passed hand to hand down this nave. Everyone who held it voted. Not on who should pay. On whether anyone could be chosen. Nobody could. So they burned the King's Roll on the altar and wrote their own: every name in Merrow, each in its owner's hand. If the deep needed names to hold it shut, it would have all of theirs, given, not taken.",
				"")
			_caelen(game, rt, "They didn't pick anyone. They just... wouldn't.",
				"He's smiling at the rope hoop on the stop. They wouldn't let anyone be picked.")
		_:
			_say(game, rt, "MERROW", "One for the skull that paid it.", 3.6, MERROW_COL)
			game._story_event("cathedral_skull", "ONE FOR THE SKULL THAT PAID IT",
				"Under the grate, the crypt is full of tide-gauges, not bones. On the third bell Merrow pinned every name into the Undertoll, each person setting their own pin, and rang it, and opened its own sluices. The sea came in over the roofs gently, because they had built it to. The Hollow came for the names and found them given. You cannot hollow a name that was handed to you. It stayed shut, and Merrow learned to breathe the sea. The rhyme the Crown rang on the Cistern Quay was Merrow's vow. Vaelor's line stole it and rang it as a tithe. And the drum: pin for pin, it is my Resonance Lock. The Guild taught me to cut a copy of a list where everyone wrote themselves, and the King used it to write the Lower Ward down without asking.",
				"THE UNDERTOLL IS AWAKE  •  THE CHOIR DAIS")
			_caelen(game, rt, "That's my lock. ...No. My lock is that. They built it first, and they built it to be asked.",
				"He's shaking. It's his lock, isn't it? Only older. And they built it to be asked.")
	_sync(st, rt)


static func _drum_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	var offer := str(st.cathedral_offer)
	if offer == "name":
		return "THE UNDERTOLL  •  SINGING YOUR NAME"
	if offer == "roll":
		return "THE UNDERTOLL  •  SINGING THE ROLL"
	var n := _stops(st).size()
	if n < STOP_ORDER.size():
		return "THE UNDERTOLL  •  %d/3 STOPS DRAWN" % n
	if not bool(st.get("quarter_done", false)):
		return "THE UNDERTOLL  •  MERROW HAS NOT CONSENTED"
	if bool(st.cathedral_cradle):
		return "THE EMPTY PIN  •  STEP TO A PLATE: NAME OR ROLL"
	if use:
		_wake_drum(game, st, rt)
		return "THE EMPTY PIN  •  STEP TO A PLATE: NAME OR ROLL"
	return "[ E ] WAKE THE UNDERTOLL  •  FIND THE EMPTY PIN"


static func _wake_drum(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.cathedral_cradle):
		return
	st.cathedral_cradle = true
	var at := _player_pos(game)
	st.pin_from = [at.x, at.z]
	rt.choice_at = float(rt.time)
	game._sound_at("gear_grind", DRUM, 0.7)
	game._sound_at("key_turn", DRUM, 0.9)
	_shake(game, 0.08)
	var body := "The Undertoll turned once, slowly, all of Merrow riding on its pins, and stopped with one hole facing me: a single empty place in seven centuries of names. Old script around it: LEFT FOR WHOEVER COMES DOWN TO ASK. The Cantor says it is mine to fill, once, and Merrow will sing whatever I set in it. Two pin-plates wait on either side of the drum. West, a plate for a name: my own, given, never to be taken by a King or a Choir. East, a plate for a list: the Tithe Roll, three thousand and eleven names that were taken without asking, for Merrow to sing as if they had been given."
	game._story_event("cathedral_pin", "THE EMPTY PIN", body, "THE EMPTY PIN  •  YOUR NAME (WEST) OR THE ROLL (EAST)")
	_say(game, rt, "THE CANTOR", "One place was left empty, for whoever came down and asked why. It is yours. Choose what we sing.", 4.6, CANTOR_COL)
	_say(game, rt, "THE CANTOR", "West, your own name. Given, so nobody can ever take it. East, the Tithe Roll. Three thousand and eleven, sung as if they had been asked.", 6.4, CANTOR_COL)
	_sync(st, rt)


static func _choice_armed(game, st: Dictionary, rt: Dictionary) -> bool:
	# Kept in the save, so a load cannot put the player one press from a choice.
	var kept: Variant = st.get("pin_from")
	if not kept is Array or (kept as Array).size() != 2:
		return true
	var from := Vector3(float(kept[0]), 0.0, float(kept[1]))
	var p := _player_pos(game)
	if Vector2(p.x - from.x, p.z - from.z).length() >= CHOICE_STEP \
			and float(rt.time) - float(rt.get("choice_at", -1.0)) >= CHOICE_DELAY:
		st.erase("pin_from")
		return true
	return false


static func _offer_prompt(game, st: Dictionary, rt: Dictionary, offer: String, use: bool) -> String:
	var chosen := str(st.cathedral_offer)
	if not chosen.is_empty():
		if chosen == offer:
			return "YOUR NAME IS IN THE DRUM" if offer == "name" else "THE ROLL IS IN THE DRUM"
		return "THE EMPTY PIN IS FILLED"
	var label := "THE NAME PLATE" if offer == "name" else "THE ROLL PLATE"
	if not bool(st.cathedral_cradle):
		return "%s  •  WAKE THE UNDERTOLL FIRST" % label
	if not _choice_armed(game, st, rt):
		return "%s  •  STEP OFF, THEN CHOOSE" % label
	if game.narrative.is_speaking():
		return "%s  •  HEAR THE CANTOR OUT" % label
	if use:
		_set_offer(game, st, rt, offer)
		return "YOUR NAME IS IN THE DRUM" if offer == "name" else "THE ROLL IS IN THE DRUM"
	if offer == "name":
		return "[ E ] PIN YOUR NAME  •  GIVE IT TO MERROW  •  CANNOT BE UNDONE"
	return "[ E ] PIN THE TITHE ROLL  •  3,011 NAMES, SUNG AS GIVEN  •  CANNOT BE UNDONE"


static func _set_offer(game, st: Dictionary, rt: Dictionary, offer: String) -> void:
	if not str(st.cathedral_offer).is_empty() or not OFFERS.has(offer):
		return
	st.cathedral_offer = offer
	st.cathedral_round = ROUND_TIME
	rt.round_said = 0
	rt.surge_hit = false
	game._sound_at("key_turn", DRUM, 1.0)
	game._sound_at("bell", DRUM + Vector3.UP * 6.0, 0.6)
	game._sound_at("resonance_wave", CANTOR, 0.8)
	_shake(game, 0.1)
	var body := ""
	var hesk := _hesk(game)
	if offer == "name":
		if _mute(game):
			body = "I couldn't say it, so I pressed it into the pin with my thumb, letter by letter, the way the gillwrights speak. The pin seated with one click, like a key in a lock I cut. Outside the glass Merrow took my name from my hands and sang it back."
		else:
			body = "I said my name into the pin and it seated with one click, like a key in a lock I cut. Outside the glass Merrow sang it back to me: CAELEN, in a hundred voices that haven't used a surface name in seven centuries."
		body += " A name that is given can't be taken. The King can call his lock-smith home as long as he likes. That name belongs to Merrow now, and Merrow doesn't answer to kings."
		match _lock(game):
			"mark":
				body += " I filed my mark off the Great Lock so it couldn't call me home. Tonight I gave the name behind it away, to people who asked. It's the same act, finished."
			"barge":
				body += " On the Great Lock I kept my mark and let the barge go dark. Down here every lantern came to the glass for me anyway."
	else:
		body = "I set the Tithe Roll in the empty place: three thousand and eleven names that were never asked. The drum had to grow to hold them. Pins rose out of the brass in rows like frost. Then Merrow sang the Lower Ward one name at a time, as if each of them had walked in here and set their own pin. Somewhere up in the iron of the Ashen Gate the Choir went quiet to listen. You can't give a name back to someone who's gone. You can make sure it was given, once, by somebody."
		if hesk == Hesk.PUBLIC:
			body += " PIP HESK came round in the song like every other name, out loud, as the Register's board already has it."
		elif hesk == Hesk.PRIVATE:
			body += " One family I set in a hand only Merrow can read. When the round reached them it went quiet for a breath, and sang on."
	game._story_event("cathedral_offer_" + offer, "THE EMPTY PIN", body, "THE PIN IS SET  •  MERROW COMES TO THE GLASS")
	_banner(game, "THE PIN IS SET", CROWN_COL if offer == "name" else MOON_COL)
	_sync(st, rt)


static func _step_round(game, st: Dictionary, rt: Dictionary) -> void:
	var left := float(st.cathedral_round)
	var i := int(rt.round_said)
	var offer := str(st.cathedral_offer)
	if i == 0:
		rt.round_said = 1
		if offer == "name":
			_say(game, rt, "MERROW", "...Caelen, who came down dry... Caelen, who asked...", 3.6, MERROW_COL)
		else:
			var echo := " ".join(ROLL_ECHO)
			if _hesk(game) == Hesk.PUBLIC:
				echo += " ...Hesk, Pip..."
			_say(game, rt, "MERROW", echo, 3.6, MERROW_COL)
	elif i == 1 and left <= ROUND_TIME * 0.5:
		rt.round_said = 2
		_caelen(game, rt, "They're all at the glass. Every one of them is looking at me.",
			"They're all at the glass now, Caelen. Every one of them. They're waiting for you.")
	elif i == 2 and left <= 0.0:
		rt.round_said = 3
		_say(game, rt, "THE CANTOR", "It is sung. Now the tide, bell-wright. Keep us under, or let us go.", 4.6, CANTOR_COL)
		game._message("THE TIDE WHEEL  •  KEEP (WEST) OR RISE (EAST)", 4.5)


static func _tide_prompt(game, st: Dictionary, rt: Dictionary, tide: String, use: bool) -> String:
	if bool(st.cathedral_done):
		if str(st.cathedral_tide) == tide:
			return "MERROW KEEPS ITS VOW" if tide == "keep" else "MERROW HAS RISEN"
		return "THE TIDE IS SET"
	if str(st.cathedral_offer).is_empty():
		return "THE TIDE WHEEL  •  THE EMPTY PIN COMES FIRST"
	if float(st.cathedral_round) > 0.0:
		return "THE TIDE WHEEL  •  MERROW IS STILL SINGING"
	if game.narrative.is_speaking():
		return "THE TIDE WHEEL  •  HEAR THE CANTOR OUT"
	if use:
		_complete(game, st, rt, tide)
		return "MERROW KEEPS ITS VOW" if tide == "keep" else "MERROW HAS RISEN"
	if tide == "keep":
		return "[ E ] KEEP  •  MERROW STAYS UNDER AND HOLDS THE DEEP  •  CANNOT BE UNDONE"
	return "[ E ] RISE  •  END MERROW'S VOW: THE CITY COMES UP  •  CANNOT BE UNDONE"


static func _complete(game, st: Dictionary, rt: Dictionary, tide: String) -> void:
	var offer := str(st.cathedral_offer)
	if bool(st.cathedral_done) or not TIDES.has(tide) or not OFFERS.has(offer):
		return
	st.cathedral_done = true
	st.cathedral_tide = tide
	st.cathedral_choice = "%s_%s" % [offer, tide]
	st.cathedral_round = 0.0
	var choice := str(st.cathedral_choice)
	game._sound_at("bell", CANTOR + Vector3.UP * 8.0, 0.55)
	game._sound_at("flood_rush" if tide == "rise" else "underwater_bell", CANTOR, 0.8)
	_shake(game, 0.12)
	var body := ""
	if tide == "keep":
		body = "I turned the tide wheel to KEEP. Merrow stays under. The lanterns sank back down to the streets, the round settled into its old tide, and the deep under the bay stays shut as it has for seven hundred years, held by a city that agreed to hold it."
		if offer == "name":
			body += " My name holds with theirs now. When the King calls his lock-smith, the deep answers first."
		else:
			body += " It holds with three thousand and eleven more voices than it had this morning. The Ashen Gate is iron again, and the Choir inside it has stopped pulling."
	else:
		body = "I turned the tide wheel to RISE. The Cantor put her palm flat on the glass, and every lantern in Merrow started up. They went past the apse like snow falling the wrong way, up toward a sky none of them has seen. The city below went dark street by street: emptied, not lost. Merrow's vow is over. The deep under the bay is open, and the living city on the cliff will have to decide, all together, how to hold it, or who to make hold it."
		if offer == "name":
			body += " Except the vow didn't end. It passed. Mine is the one name left in the drum that's still breathing. When the deep pulls now, it pulls on me."
		else:
			body += " They carried the Roll up with them. Three thousand and eleven names went home to the surface tonight in other people's mouths, and the Ashen Gate has nothing left to sing."
	match _heart(game):
		"ilse":
			body += " Ilse's roots don't reach this deep. I'll tell her how it sounded."
		"caelen":
			body += " I did all of it with my hands. For once nobody in the room had to speak for me."
	var swept := int(st.cathedral_swept)
	if swept == 1:
		body += " The sea put me back on the aisle once on the way. It was gentle about it."
	elif swept > 1:
		body += " The sea put me back on the aisle %d times on the way. It was gentle every time." % swept
	game._story_event("cathedral_" + choice, "THE DROWNED CATHEDRAL", body, "")
	# The cathedral answers to the Crown decision.
	match _crown(game):
		"remember":
			_say(game, rt, "THE CANTOR", "You put the Parish's names on a board in the rain. Put ours there too. All of them.", 4.6, CANTOR_COL)
		"forgive":
			_say(game, rt, "THE CANTOR", "You let a district go unwritten. We were unwritten for seven hundred years. It can be borne.", 4.6, CANTOR_COL)
		"hold":
			_say(game, rt, "THE CANTOR", "You hold a crown of debts. Remember tonight when you are tempted to collect.", 4.6, CANTOR_COL)
	if tide == "keep":
		_say(game, rt, "THE CANTOR", "Then we keep. Go up, bell-wright. We will be singing.", 4.0, CANTOR_COL)
		_caelen(game, rt, "They're going home. Down, I mean. ...It's still home.",
			"He's waving. They're waving back, all of them, all the way down.")
	else:
		_say(game, rt, "THE CANTOR", "Then we rise. Seven hundred years. ...Is the sky still blue, bell-wright?", 4.4, CANTOR_COL)
		_caelen(game, rt, "It's grey, mostly. ...You'll like it anyway.",
			"He's nodding, and crying, and nodding. Yes. It's still blue. Sometimes.")
	_yesterday(game, st, offer)
	_banner(game, "MERROW KEEPS" if tide == "keep" else "MERROW RISES", SEA if tide == "keep" else DAWN)
	game._message("THE EAST MIRROR HAS OPENED AT THE CROSSING", 5.0)
	_sync(st, rt)


## The mirror opens in the crossing when this choice settles.
static func _yesterday(game, st: Dictionary, offer: String) -> void:
	var body := ""
	if offer == "name":
		body = "When my name seated, something came loose to make room. I can still cut a key. I can't see the house where I learned to. The work is there. The door isn't. The Cantor says the Key-and-Fork came to the Guild from an estate on the cliff above the bay, the House of Yesterday, where every day that ever happened is kept in its own room. Whatever went out of me to make room for my name will be kept there too."
	else:
		body = "One pin would not seat. Under the Roll, in a hand that wasn't Seraphina's, someone had added a name the Tithe never took: the Guild master who first copied this drum, seven hundred years ago. The Cantor knew it. He lived in the House of Yesterday, the estate on the cliff above the bay where every day that ever happened is kept in its own room. He wrote himself onto a list he never had to be on. Somebody should ask him why."
	game._story_event("cathedral_yesterday", "THE HOUSE OF YESTERDAY", body, "THE HOUSE OF YESTERDAY  •  JOURNAL")


# =============================================================================
# Sea surges
# =============================================================================

static func _step_surge(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var sheet: Variant = rt.get("sheet")
	if not surges_active(st):
		rt.surge_t = 0.0
		rt.surge_warned = false
		rt.surge_hit = false
		if sheet is Node3D and is_instance_valid(sheet):
			(sheet as Node3D).visible = false
		return
	var prev := fmod(float(rt.surge_t), SURGE_PERIOD)
	# The sea waits while its largest neighbour goes by.
	if prev < SURGE_IDLE - dt * 2.0 and Whale.overhead(game):
		return
	rt.surge_t = float(rt.surge_t) + dt
	var c := fmod(float(rt.surge_t), SURGE_PERIOD)
	if c < prev:
		# A new cycle: calm again.
		rt.surge_warned = false
		rt.surge_hit = false
	if c >= SURGE_IDLE and not bool(rt.surge_warned):
		rt.surge_warned = true
		game._sound_at("underwater_bell", Vector3(0, 2.0, SURGE_Z0 - 4.0), 0.6)
		game._message("THE SEA DRAWS BREATH  •  GET OFF THE NAVE FLOOR", 2.5)
	var front := surge_front(rt)
	var running := not is_nan(front)
	if sheet is Node3D and is_instance_valid(sheet):
		var sh: Node3D = sheet
		sh.visible = running
		if running:
			sh.position.z = front
	if running and prev < SURGE_IDLE + SURGE_WARN:
		game._sound_at("flood_rush", Vector3(0, 0.5, SURGE_Z0), 1.0)
	if not running or bool(rt.surge_hit):
		return
	var p := _player_pos(game)
	if _in_channel(p) and absf(p.z - front) < SURGE_HIT:
		rt.surge_hit = true
		_sweep(game, st, rt, p)


static func _sweep(game, st: Dictionary, rt: Dictionary, p: Vector3) -> void:
	st.cathedral_swept = int(st.cathedral_swept) + 1
	var side := -1.0 if p.x <= 0.0 else 1.0
	var to := Vector3(side * 12.0, AISLE_Y, clampf(p.z, -44.0, -19.5))
	_place_player(game, to)
	game._sound_at("splash", to, 0.9)
	_shake(game, 0.08)
	game._message("THE SEA LIFTS YOU ONTO THE AISLE  •  WAIT FOR IT TO PASS", 3.5)
	if int(st.cathedral_swept) == 1:
		game._story_event("cathedral_swept", "THE CURIOUS SEA",
			"The sea came down the nave in one smooth sheet, picked me up like a hand and set me on the aisle, dripping but whole. It didn't hurt me. It wasn't trying to. The Cantor says the water in here has been part of Merrow for so long it behaves like a neighbour: it moves you out of the way.",
			"")


# =============================================================================
# Runtime visuals
# =============================================================================

static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var stops := _stops(st)
	var offer := str(st.get("cathedral_offer", ""))
	var tide := str(st.get("cathedral_tide", ""))
	var done := bool(st.get("cathedral_done", false))
	for id: String in STOP_ORDER:
		var on := stops.has(id)
		var h: Variant = (rt.stop_handles as Dictionary).get(id)
		if h is Node3D and is_instance_valid(h):
			var hn: Node3D = h
			if id == "skull":
				hn.position.y = 0.32 if on else 0.06
			else:
				hn.position.z = 0.55 if on else 0.15
		var lamp: Variant = (rt.stop_lights as Dictionary).get(id)
		if lamp is OmniLight3D and is_instance_valid(lamp):
			(lamp as OmniLight3D).set_meta("base", 2.4 if on else 0.35)
	var name_pin: Variant = rt.get("name_pin")
	if name_pin is Node3D and is_instance_valid(name_pin):
		(name_pin as Node3D).visible = offer == "name"
	var roll_pins: Variant = rt.get("roll_pins")
	if roll_pins is Node3D and is_instance_valid(roll_pins):
		(roll_pins as Node3D).visible = offer == "roll"
	var hole: Variant = rt.get("empty_pin")
	if hole is Node3D and is_instance_valid(hole):
		(hole as Node3D).visible = offer.is_empty()
	var cradle: Variant = rt.get("cradle_glow")
	if cradle is Node3D and is_instance_valid(cradle):
		(cradle as Node3D).visible = bool(st.get("cathedral_cradle", false)) and offer.is_empty()
	var sign: Variant = rt.get("sign")
	if sign is Label3D and is_instance_valid(sign):
		var lbl: Label3D = sign
		if done:
			lbl.text = "MERROW KEEPS" if tide == "keep" else "MERROW RISES"
			lbl.modulate = SEA if tide == "keep" else DAWN
		elif not offer.is_empty():
			lbl.text = "CAELEN" if offer == "name" else "3,011"
			lbl.modulate = CROWN_COL if offer == "name" else MOON_COL
		else:
			lbl.text = "MERROW"
			lbl.modulate = MERROW_COL
	var dawn: Variant = rt.get("dawn")
	if dawn is SpotLight3D and is_instance_valid(dawn):
		(dawn as SpotLight3D).visible = done and tide == "rise"
	var water: Variant = rt.get("column_water")
	if water is Node3D and is_instance_valid(water):
		var mi := _mesh_of(water as Node3D)
		if mi:
			mi.material_override = m.water_dawn if done and tide == "rise" else m.water


static func _mesh_of(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n as MeshInstance3D
	for c in n.get_children():
		if c is MeshInstance3D:
			return c as MeshInstance3D
	return null


static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var t := float(rt.time)
	var stops := _stops(st).size()
	var offer := str(st.get("cathedral_offer", ""))
	var tide := str(st.get("cathedral_tide", ""))
	var done := bool(st.get("cathedral_done", false))
	# The drum turns once it has a stop, faster once it holds the pin.
	var drum: Variant = rt.get("drum")
	if drum is Node3D and is_instance_valid(drum):
		var speed := 0.0
		if not offer.is_empty():
			speed = 0.35
		elif stops > 0:
			speed = 0.08 * stops
		(drum as Node3D).rotation.x = fmod((drum as Node3D).rotation.x + speed * dt, TAU)
	for l: OmniLight3D in rt.lights:
		var base := float(l.get_meta("base", 1.0))
		l.light_energy = base * (0.9 + 0.1 * sin(t * 2.3 + l.position.z))
	var city_scale := 1.0
	if done and tide == "rise":
		city_scale = 0.12
	elif done and tide == "keep":
		city_scale = 1.35
	for l: OmniLight3D in rt.city_lights:
		var base := float(l.get_meta("base", 1.0))
		var target := base * city_scale * (0.85 + 0.15 * sin(t * 0.7 + l.position.x))
		l.light_energy = target if dt <= 0.0 else lerpf(l.light_energy, target, clampf(dt * 0.8, 0.0, 1.0))
	for i in (rt.caustics as Array).size():
		var c: OmniLight3D = rt.caustics[i]
		c.position.x = sin(t * 0.37 + i * 2.0) * 6.0
		c.position.z = -32.0 + cos(t * 0.29 + i * 1.3) * 10.0
		c.light_energy = 0.9 + 0.5 * sin(t * 3.1 + i)
	var sheet: Variant = rt.get("sheet")
	if sheet is Node3D and is_instance_valid(sheet) and (sheet as Node3D).visible:
		(sheet as Node3D).position.y = 0.22 + 0.05 * sin(t * 9.0)
	# Merrow's lanterns: idle drift, gather at the glass for the round, then
	# sink home (keep) or rise and go (rise).
	var mode := "idle"
	if done:
		mode = tide
	elif not offer.is_empty():
		mode = "witness"
	var k := 1.0 if dt <= 0.0 else clampf(dt * 0.9, 0.0, 1.0)
	for lan: Node3D in rt.lanterns:
		var home: Vector3 = lan.get_meta("home")
		var ph := float(lan.get_meta("phase"))
		var in_column := bool(lan.get_meta("column"))
		var target := home + Vector3(sin(t * 0.4 + ph) * 0.4, sin(t * 0.7 + ph) * 0.3, cos(t * 0.3 + ph) * 0.3)
		match mode:
			"witness":
				target = lan.get_meta("witness")
				target += Vector3(0, sin(t * 0.9 + ph) * 0.12, 0)
			"keep":
				target = lan.get_meta("city")
			"rise":
				var top := 13.0 if in_column else -1.0
				target = Vector3(home.x, top + 2.0, home.z)
		if mode == "rise" and dt <= 0.0:
			lan.position = target
		else:
			lan.position = lan.position.lerp(target, k)
		var ceiling := 13.0 if in_column else -1.2
		lan.position.y = minf(lan.position.y, ceiling)
		lan.visible = not (mode == "rise" and lan.position.y >= ceiling - 0.2)


# =============================================================================
# Geometry helpers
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
	var water := _mat(Color("0f4a55"), 0.25, 0.22, 0.0, 0.05)
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var water_dawn := _mat(Color("3b6e70"), 0.6, 0.2, 0.0, 0.05)
	water_dawn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var foam := _mat(Color("d8fff8"), 1.2, 0.55, 0.0, 0.1)
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return {
		"stone": Dressing.tinted(gm.stone, "8ea3a3", 0.55),
		"paving": Dressing.seabed(gm.floor, "90a6aa", 0.34),
		"wet": Dressing.tinted(gm.floor, "6d8084", 0.24),
		"trim": Dressing.tinted(gm.stone, "a9c0bb", 0.6),
		"rock": _mat(Color("101a1d"), 0.0, 1.0, 0.0, 0.9),
		"barnacle": _mat(Color("8a9a8c"), 0.0, 1.0, 0.0, 0.95),
		"kelp": _mat(Color("2c5a3c"), 0.15, 0.85, 0.0, 0.6),
		"weed": Dressing.weed_material("2f6a45"),
		"iron": gm.get("iron", _mat(Color("8f9aa3"), 0.0, 1.0, 0.7, 0.4)),
		"brass": gm.get("brass", _mat(Color("e6be82"), 0.0, 1.0, 0.8, 0.3)),
		"glass": _mat(Color("9ff3ea"), 0.15, 0.16, 0.3, 0.03),
		"glass_floor": _mat(Color("aef7ee"), 0.1, 0.24, 0.3, 0.03),
		"sea_glow": _mat(SEA, 1.6, 0.6),
		"pane": _mat(Color("1e8c86"), 1.1, 0.75),
		"water": water,
		"water_dawn": water_dawn,
		"foam": foam,
		"moon": _mat(MOON_COL, 2.2),
		"crown": _mat(CROWN_COL, 2.2),
		"skull": _mat(SKULL_COL, 2.2),
		"lantern": _mat(LANTERN_COL, 3.0),
		"window": _mat(Color("ffcf7a"), 2.0),
		"window_cool": _mat(Color("7fe9ff"), 1.6),
		"body": _mat(Color("0b1416"), 0.0, 1.0, 0.0, 0.8),
		"city": _mat(Color("1c2c30"), 0.0, 1.0, 0.1, 0.7),
		"rope": _mat(Color("8a7a52"), 0.0, 1.0, 0.0, 0.9),
		"paper": _mat(Color("b9c7b8"), 0.25, 1.0, 0.0, 0.9),
	}


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 64) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.rotation.y = rot_y
	lb.font_size = size
	lb.pixel_size = 0.008
	lb.modulate = color
	lb.outline_size = 10
	lb.outline_modulate = Color(0, 0, 0, 0.8)
	parent.add_child(lb)
	return lb


static func _omni(parent: Node3D, list: Array, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = color
	lt.light_energy = energy
	lt.omni_range = reach
	lt.shadow_enabled = false
	lt.set_meta("base", energy)
	parent.add_child(lt)
	list.append(lt)
	return lt


## A solid ramp along z whose top runs from (z_low, y_low) to (z_high, y_high).
static func _ramp_z(parent: Node3D, node_name: String, x: float, width: float, z_low: float, z_high: float, y_low: float, y_high: float, mat: Material) -> Node3D:
	var run := absf(z_high - z_low)
	var rise := y_high - y_low
	var length := sqrt(run * run + rise * rise)
	var theta := atan2(rise, run)
	var thick := 0.5
	var dir := signf(z_low - z_high)
	var top_mid := Vector3(x, (y_low + y_high) * 0.5, (z_low + z_high) * 0.5)
	var normal := Vector3(0.0, cos(theta), dir * sin(theta))
	var n := L.box(parent, node_name, top_mid - normal * thick * 0.5, Vector3(width, thick, length), mat)
	n.rotation.x = theta * dir
	return n


## A solid ramp across x whose top runs from (x_low, y_low) to (x_high, y_high).
static func _ramp_x(parent: Node3D, node_name: String, z: float, depth: float, x_low: float, x_high: float, y_low: float, y_high: float, mat: Material) -> Node3D:
	var run := absf(x_high - x_low)
	var rise := y_high - y_low
	var length := sqrt(run * run + rise * rise)
	var theta := atan2(rise, run)
	var thick := 0.3
	var dir := signf(x_high - x_low)
	var top_mid := Vector3((x_low + x_high) * 0.5, (y_low + y_high) * 0.5, z)
	var normal := Vector3(-dir * sin(theta), cos(theta), 0.0)
	var n := L.box(parent, node_name, top_mid - normal * thick * 0.5, Vector3(length, thick, depth), mat)
	n.rotation.z = theta * dir
	return n


# =============================================================================
# Geometry
# =============================================================================

static func _build_shell(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var sh := Node3D.new()
	sh.name = "Shell"
	root.add_child(sh)
	# Nave floor (solid ground), chapel floors over the cavern.
	L.slab(sh, "nave_floor", Rect2(X_MIN, -48.0, X_MAX - X_MIN, 31.0), 0.0, m.wet, 0.6)
	for side: float in [-1.0, 1.0]:
		var x0 := CHAPEL_X if side > 0 else -16.4
		L.slab(sh, "chapel_floor", Rect2(x0, COLUMN_Z, 16.4 - CHAPEL_X, -48.0 - COLUMN_Z), 0.0, m.stone, 0.6)
		# Dais side wall between dais and chapel (x 9.6..10.2), with a glass
		# window into the water column at the north end.
		L.box(sh, "chapel_inner_wall", Vector3(side * 9.9, WALL_H * 0.5 - 0.3, (-48.0 + APSE_Z - 0.2) * 0.5), Vector3(0.6, WALL_H + 0.6, 12.2), m.stone)
		L.box(sh, "column_side_glass", Vector3(side * 9.9, (DAIS_Y + 13.6) * 0.5 - 0.6, (APSE_Z - 0.2 + COLUMN_Z) * 0.5), Vector3(0.2, 13.6, 4.2), m.glass)
		L.box(sh, "column_side_frame", Vector3(side * 9.9, 13.9, (APSE_Z - 0.2 + COLUMN_Z) * 0.5), Vector3(0.6, 0.6, 4.2), m.trim, false)
		L.box(sh, "column_side_sill", Vector3(side * 9.9, 0.25, (APSE_Z - 0.2 + COLUMN_Z) * 0.5), Vector3(0.6, 0.5, 4.2), m.trim)
		# Outer side walls.
		L.box(sh, "side_wall", Vector3(side * 16.7, WALL_H * 0.5, (Z_MIN + Z_MAX) * 0.5), Vector3(0.6, WALL_H, Z_MAX - Z_MIN), m.stone)
		# Clerestory sea-glass panes, glowing as if the sea were behind them.
		for i in 5:
			var z := -22.0 - i * 6.0
			L.box(sh, "clerestory_pane", Vector3(side * 16.35, 9.0, z), Vector3(0.06, 4.4, 2.2), m.pane, false)
			L.box(sh, "clerestory_mullion", Vector3(side * 16.3, 9.0, z), Vector3(0.08, 4.4, 0.12), m.trim, false)
			L.box(sh, "clerestory_arch", Vector3(side * 16.3, 11.35, z), Vector3(0.1, 0.3, 2.6), m.trim, false)
	# North wall behind the column and chapels.
	L.box(sh, "north_wall", Vector3(0, WALL_H * 0.5, -64.7), Vector3(34.0, WALL_H, 0.6), m.stone)
	for side: float in [-1.0, 1.0]:
		L.box(sh, "chapel_north_pane", Vector3(side * 13.3, 6.0, -64.36), Vector3(3.6, 6.0, 0.06), m.pane, false)
	# South wall with the opening to the hub.
	var sw_len := X_MAX - DOOR_HALF
	for side: float in [-1.0, 1.0]:
		L.box(sh, "south_wall", Vector3(side * (DOOR_HALF + sw_len * 0.5), WALL_H * 0.5, -17.3), Vector3(sw_len, WALL_H, 0.6), m.stone)
		L.box(sh, "door_jamb", Vector3(side * (DOOR_HALF + 0.2), DOOR_H * 0.5, -17.75), Vector3(0.4, DOOR_H, 0.3), m.trim, false)
	L.box(sh, "south_lintel", Vector3(0, (DOOR_H + WALL_H) * 0.5, -17.3), Vector3(DOOR_HALF * 2.0, WALL_H - DOOR_H, 0.6), m.stone)
	L.box(sh, "door_arch_trim", Vector3(0, DOOR_H + 0.2, -17.75), Vector3(DOOR_HALF * 2.0 + 0.8, 0.4, 0.3), m.trim, false)
	# Roof.
	L.box(sh, "roof", Vector3(0, WALL_H + 0.3, (Z_MIN + Z_MAX) * 0.5), Vector3(34.0, 0.6, 48.0), m.stone)
	for i in 8:
		L.vaulted_rib(sh, Vector3(0, 9.0, -20.5 - i * 6.0), 32.0, 4.6, m.trim, m.barnacle)
	# Lamps on chains down the nave (warm) and a sea-light glow from the apse.
	for i in 3:
		var z := -24.0 - i * 9.0
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * 6.0, 6.8, z)
			L.box(sh, "lamp_chain", at + Vector3(0, 3.4, 0), Vector3(0.05, 6.8, 0.05), m.iron, false)
			L.cylinder(sh, "lamp_cage", at, 0.32, 0.6, m.lantern, false, 8)
			L.cone(sh, "lamp_hood", at + Vector3(0, 0.45, 0), 0.45, 0.08, 0.3, m.brass, 8)
			_omni(sh, rt.lights, at, LANTERN_COL, 1.4, 10.0)
	for i in 2:
		var c := _omni(sh, [], Vector3(0, 4.5, -32.0), SEA, 1.0, 12.0)
		(rt.caustics as Array).append(c)


static func _build_nave(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var nv := Node3D.new()
	nv.name = "Nave"
	root.add_child(nv)
	var aisle_len := Z_MAX - 0.6 - AISLE_Z0
	var aisle_mid := (AISLE_Z0 + Z_MAX - 0.6) * 0.5
	for side: float in [-1.0, 1.0]:
		# Raised aisle and its walkable edge ramp up from the channel.
		L.box(nv, "aisle", Vector3(side * (AISLE_X + 16.4) * 0.5, AISLE_Y * 0.5, aisle_mid), Vector3(16.4 - AISLE_X, AISLE_Y, aisle_len), m.stone)
		_ramp_x(nv, "aisle_edge", aisle_mid, aisle_len, side * 8.1, side * AISLE_X, 0.0, AISLE_Y, m.wet)
		# Step down from the aisle into the chapel.
		_ramp_z(nv, "chapel_step", side * (CHAPEL_X + 16.4) * 0.5, 16.4 - CHAPEL_X, -49.6, AISLE_Z0, 0.0, AISLE_Y, m.wet)
		# Gallery and its ramp up the outer aisle.
		var gx := side * (GALLERY_X + 16.4) * 0.5
		L.box(nv, "gallery", Vector3(gx, GALLERY_Y - 0.2, (GALLERY_Z0 + GALLERY_Z1) * 0.5), Vector3(16.4 - GALLERY_X, 0.4, GALLERY_Z1 - GALLERY_Z0), m.stone)
		L.box(nv, "gallery_rail", Vector3(side * (GALLERY_X + 0.12), GALLERY_Y + 0.5, (GALLERY_Z0 + GALLERY_Z1) * 0.5), Vector3(0.24, 1.0, GALLERY_Z1 - GALLERY_Z0), m.trim)
		L.box(nv, "gallery_rail_n", Vector3(gx, GALLERY_Y + 0.5, GALLERY_Z0 + 0.12), Vector3(16.4 - GALLERY_X, 1.0, 0.24), m.trim)
		_ramp_z(nv, "gallery_stair", side * 14.5, 3.6, STAIR_Z0, GALLERY_Z1, AISLE_Y, GALLERY_Y, m.stone)
		# Solid masonry under the stair so nobody walks beneath it.
		for k in 4:
			var za := STAIR_Z0 - 2.5 * k
			var top := AISLE_Y + (GALLERY_Y - AISLE_Y) * (2.5 * k) / (STAIR_Z0 - GALLERY_Z1) - 0.35
			if top - AISLE_Y > 0.1:
				L.box(nv, "stair_masonry", Vector3(side * 14.5, (AISLE_Y + top) * 0.5, za - 1.25), Vector3(3.5, top - AISLE_Y, 2.5), m.trim)
		L.box(nv, "stair_masonry_n", Vector3(side * 14.5, (AISLE_Y + GALLERY_Y - 0.4) * 0.5, GALLERY_Z1 + 0.5), Vector3(3.5, GALLERY_Y - 0.4 - AISLE_Y, 1.0), m.trim)
		L.box(nv, "stair_rail", Vector3(side * 12.6, (AISLE_Y + GALLERY_Y) * 0.5 + 0.6, (STAIR_Z0 + GALLERY_Z1) * 0.5), Vector3(0.2, 1.0, 10.0), m.trim, false)
		# Arcade pillars with barnacles and kelp banners.
		for i in 5:
			var z := -21.5 - i * 6.0
			L.cylinder(nv, "pillar", Vector3(side * 10.2, 7.0 + AISLE_Y * 0.5, z), 0.55, 14.0 - AISLE_Y, m.stone, true, 12)
			L.cylinder(nv, "pillar_base", Vector3(side * 10.2, AISLE_Y + 0.3, z), 0.75, 0.6, m.trim, false, 12)
			var kelp := L.box(nv, "kelp_banner", Vector3(side * 10.85, 6.5, z), Vector3(0.04, 4.0 + 0.6 * (i % 3), 0.7), m.kelp, false)
			Dressing.reshape(kelp, Dressing.weed(), Vector3(0.7, 4.0 + 0.6 * (i % 3), 1.1), m.weed)
	# Channel details: wet gutter lines and the drain at the door.
	L.box(nv, "channel_wet", Vector3(0, 0.012, (SURGE_Z0 + Z_MAX) * 0.5), Vector3(CHANNEL_X * 2.0 - 0.4, 0.02, Z_MAX - SURGE_Z0 - 0.8), m.paving, false)
	for side: float in [-1.0, 1.0]:
		L.box(nv, "channel_line", Vector3(side * 7.6, 0.025, (SURGE_Z0 + Z_MAX) * 0.5), Vector3(0.08, 0.02, Z_MAX - SURGE_Z0 - 0.8), m.sea_glow, false)
	L.box(nv, "door_drain", Vector3(0, 0.02, -18.2), Vector3(7.0, 0.03, 0.5), m.iron, false)
	# The MOON and CROWN stops on the galleries.
	for id: String in ["moon", "crown"]:
		var at: Vector3 = STOPS[id].stop
		var side := -1.0 if id == "moon" else 1.0
		var col_mat: Material = m.moon if id == "moon" else m.crown
		var housing := L.box(nv, "%s_stop_housing" % id, at + Vector3(side * 0.15, 1.1, 0), Vector3(0.6, 2.2, 1.4), m.brass)
		L.box(housing, "stop_face", Vector3(-side * 0.31, 0.2, 0), Vector3(0.02, 1.2, 1.0), m.iron, false)
		L.Vessels.sign_plate(housing, id, 0.94, col_mat.duplicate(), Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(-side * 0.325, 0.2, 0)))
		var handle := Node3D.new()
		handle.name = "stop_handle"
		handle.rotation.y = PI * 0.5 * side
		handle.position = Vector3(-side * 0.3, 0.0, 0.0)
		housing.add_child(handle)
		var knob_holder := Node3D.new()
		knob_holder.name = "%s_knob" % id
		handle.add_child(knob_holder)
		var rod := L.cylinder(knob_holder, "stop_rod", Vector3(0, 0, 0), 0.06, 0.6, m.iron, false, 8)
		rod.rotation.x = PI * 0.5
		var knob := L.cylinder(knob_holder, "stop_knob", Vector3(0, 0, 0.3), 0.18, 0.12, col_mat, false, 12)
		knob.rotation.x = PI * 0.5
		(rt.stop_handles as Dictionary)[id] = knob_holder
		_label(nv, at + Vector3(-side * 0.5, 2.6, 0), -side * PI * 0.5, STOPS[id].label, STOPS[id].color, 48)
		var lamp := _omni(nv, rt.lights, at + Vector3(-side * 1.0, 2.4, 0), STOPS[id].color, 0.35, 6.0)
		(rt.stop_lights as Dictionary)[id] = lamp
		if id == "crown":
			L.cylinder(nv, "rope_crown", at + Vector3(-0.35, 2.25, 0), 0.32, 0.08, m.rope, false, 14)
		else:
			var disc := L.cylinder(nv, "moon_disc", at + Vector3(0.35, 2.25, 0), 0.32, 0.04, m.moon, false, 16)
			disc.rotation.z = PI * 0.5
	# The SKULL stop: the crypt grate in the channel floor.
	var grate := L.box(nv, "skull_grate", SKULL_STOP + Vector3(0, 0.03, 0), Vector3(2.0, 0.06, 2.0), m.iron, false)
	for i in 5:
		L.box(grate, "grate_bar", Vector3(-0.8 + i * 0.4, 0.04, 0), Vector3(0.06, 0.04, 1.9), m.brass, false)
	preload("res://scripts/chapters/told_things.gd").tide_gauges(grate, m)
	var skull_knob := Node3D.new()
	skull_knob.name = "skull_knob"
	skull_knob.position = Vector3(0, 0.06, 0)
	grate.add_child(skull_knob)
	L.cylinder(skull_knob, "skull_ring", Vector3.ZERO, 0.32, 0.1, m.skull, false, 14)
	(rt.stop_handles as Dictionary)["skull"] = skull_knob
	var skull_lbl := _label(nv, SKULL_STOP + Vector3(0, 0.08, 1.4), 0.0, "SKULL", SKULL_COL, 40)
	skull_lbl.rotation.x = -PI * 0.5
	(rt.stop_lights as Dictionary)["skull"] = _omni(nv, rt.lights, SKULL_STOP + Vector3(0, 0.6, 0), SKULL_COL, 0.35, 5.0)
	# The surge sheet (visual only).
	var sheet := L.box(nv, "surge_sheet", Vector3(0, 0.22, SURGE_Z0), Vector3(CHANNEL_X * 2.0 - 0.3, 0.44, 1.6), m.foam, false)
	L.box(sheet, "surge_crest", Vector3(0, 0.3, 0.6), Vector3(CHANNEL_X * 2.0 - 0.3, 0.18, 0.35), m.sea_glow, false)
	sheet.visible = false
	rt.sheet = sheet


static func _build_dais(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var ds := Node3D.new()
	ds.name = "Dais"
	root.add_child(ds)
	L.slab(ds, "dais", DAIS, DAIS_Y, m.stone, 1.8)
	_ramp_z(ds, "dais_ramp", 0.0, 5.0, -44.0, DAIS.position.y + DAIS.size.y, 0.0, DAIS_Y, m.stone)
	for side: float in [-1.0, 1.0]:
		L.box(ds, "dais_balustrade", Vector3(side * 6.05, DAIS_Y + 0.5, -48.15), Vector3(7.1, 1.0, 0.3), m.trim)
		L.box(ds, "ramp_cheek", Vector3(side * 2.65, 0.6, -46.0), Vector3(0.3, 1.2, 4.0), m.trim, false)
	# The Undertoll: a great pinned drum lying along x.
	var cradle_w := 6.4
	for side: float in [-1.0, 1.0]:
		L.box(ds, "drum_cradle", Vector3(side * cradle_w * 0.5, DAIS_Y + 1.0, DRUM.z), Vector3(0.6, 2.0, 1.6), m.brass)
	var drum := Node3D.new()
	drum.name = "Undertoll"
	drum.position = DRUM
	ds.add_child(drum)
	var body := L.cylinder(drum, "drum_body", Vector3.ZERO, 1.2, 5.4, m.brass, false, 28)
	body.rotation.z = PI * 0.5
	for i in 7:
		var x := -2.4 + i * 0.8
		var band := L.cylinder(drum, "drum_band", Vector3(x, 0, 0), 1.24, 0.08, m.iron, false, 28)
		band.rotation.z = PI * 0.5
	# Seven centuries of pins, in rings.
	for ring in 11:
		var x := -2.5 + ring * 0.5
		for j in 16:
			var a := TAU * float(j) / 16.0 + ring * 0.37
			var pin := L.box(drum, "pin", Vector3(x, cos(a) * 1.27, sin(a) * 1.27), Vector3(0.05, 0.12, 0.05), m.iron, false)
			pin.rotation.x = a
	# The one empty place, facing south when the drum is at rest.
	var hole := L.cylinder(drum, "empty_pin", Vector3(0, 0, 1.22), 0.12, 0.06, m.body, false, 10)
	hole.rotation.x = PI * 0.5
	rt.empty_pin = hole
	var cradle_glow := L.cylinder(drum, "empty_pin_glow", Vector3(0, 0, 1.26), 0.2, 0.02, m.sea_glow, false, 14)
	cradle_glow.rotation.x = PI * 0.5
	rt.cradle_glow = cradle_glow
	var name_pin := L.box(drum, "name_pin", Vector3(0, 0, 1.34), Vector3(0.12, 0.12, 0.3), m.crown, false)
	rt.name_pin = name_pin
	var roll_pins := Node3D.new()
	roll_pins.name = "roll_pins"
	drum.add_child(roll_pins)
	for ring in 10:
		var x := -2.25 + ring * 0.5
		for j in 12:
			var a := TAU * float(j) / 12.0 + ring * 0.21
			var rp := L.box(roll_pins, "roll_pin", Vector3(x, cos(a) * 1.3, sin(a) * 1.3), Vector3(0.04, 0.16, 0.04), m.moon, false)
			rp.rotation.x = a
	rt.roll_pins = roll_pins
	rt.drum = drum
	_label(ds, DRUM + Vector3(0, 1.8, 0), 0.0, "THE UNDERTOLL", CROWN_COL, 56)
	_omni(ds, rt.lights, DRUM + Vector3(0, 2.6, 1.6), CROWN_COL, 1.6, 9.0)
	# NAME and ROLL pin-plates.
	for pair: Array in [[NAME_USE, "NAME", m.crown, CROWN_COL], [ROLL_USE, "ROLL", m.moon, MOON_COL]]:
		var at: Vector3 = pair[0]
		var ped := L.box(ds, "pin_plate_%s" % str(pair[1]).to_lower(), at + Vector3(0, 0.5, -0.8), Vector3(0.8, 1.0, 0.5), m.trim)
		L.box(ped, "plate_top", Vector3(0, 0.53, 0.05), Vector3(0.9, 0.06, 0.6), pair[2], false)
		_label(ds, at + Vector3(0, 1.5, -0.8), 0.0, str(pair[1]), pair[3], 40)


static func _build_apse(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var ap := Node3D.new()
	ap.name = "Apse"
	root.add_child(ap)
	# Glass floor over the sunken city.
	L.box(ap, "apse_glass_floor", Vector3(0, DAIS_Y - 0.1, (APSE_Z + DAIS.position.y) * 0.5), Vector3(19.2, 0.2, DAIS.position.y - APSE_Z), m.glass_floor)
	for i in 5:
		var x := -7.2 + i * 3.6
		L.box(ap, "floor_rib", Vector3(x, DAIS_Y - 0.12, (APSE_Z + DAIS.position.y) * 0.5), Vector3(0.14, 0.22, DAIS.position.y - APSE_Z), m.brass, false)
	L.box(ap, "floor_rib_s", Vector3(0, DAIS_Y - 0.12, DAIS.position.y), Vector3(19.2, 0.22, 0.14), m.brass, false)
	# The glass screen and its tracery, floor to vault.
	L.box(ap, "apse_screen", Vector3(0, (DAIS_Y + 13.6) * 0.5, APSE_Z - 0.1), Vector3(19.2, 13.6 - DAIS_Y, 0.2), m.glass)
	for i in 7:
		var x := -8.1 + i * 2.7
		L.box(ap, "screen_mullion", Vector3(x, (DAIS_Y + 13.6) * 0.5, APSE_Z + 0.02), Vector3(0.12, 13.6 - DAIS_Y, 0.12), m.brass, false)
	for y: float in [4.6, 8.4, 12.0]:
		L.box(ap, "screen_transom", Vector3(0, y, APSE_Z + 0.02), Vector3(19.2, 0.12, 0.12), m.brass, false)
	L.box(ap, "screen_head", Vector3(0, 13.85, APSE_Z - 0.1), Vector3(19.8, 0.5, 0.6), m.trim, false)
	var sign := _label(ap, Vector3(0, 10.4, APSE_Z + 0.15), 0.0, "MERROW", MERROW_COL, 160)
	rt.sign = sign
	# The water column beyond the screen, open down into the deep.
	var water := L.box(ap, "column_water", Vector3(0, (CAVERN_FLOOR + 13.6) * 0.5, (APSE_Z - 0.2 + COLUMN_Z) * 0.5), Vector3(19.0, 13.6 - CAVERN_FLOOR, 4.1), m.water, false)
	rt.column_water = water
	# A drowned spire of the city below reaches up beside the glass.
	L.cone(ap, "drowned_spire", Vector3(-5.6, -6.0, -62.6), 1.2, 0.05, 22.0, m.city, 8)
	L.box(ap, "spire_window", Vector3(-5.6, -1.0, -61.75), Vector3(0.3, 0.8, 0.05), m.window, false)
	for i in 6:
		L.box(ap, "kelp", Vector3(-8.4 + i * 3.3, 2.0 + 0.6 * (i % 3), -64.1), Vector3(0.18, 5.0 + (i % 3) * 1.5, 0.04), m.kelp, false)
	# The Cantor and her bell-tube.
	var cantor := Node3D.new()
	cantor.name = "Cantor"
	cantor.position = CANTOR
	ap.add_child(cantor)
	L.cylinder(cantor, "cantor_robe", Vector3(0, -0.6, 0), 0.32, 1.9, m.body, false, 10)
	L.cylinder(cantor, "cantor_head", Vector3(0, 0.55, 0), 0.2, 0.36, m.body, false, 10)
	L.cylinder(cantor, "cantor_lantern", Vector3(0, 0.15, 0.32), 0.1, 0.18, m.lantern, false, 8)
	for side: float in [-1.0, 1.0]:
		L.box(cantor, "cantor_gill", Vector3(side * 0.16, 0.45, 0.08), Vector3(0.02, 0.18, 0.06), m.sea_glow, false)
	preload("res://scripts/cast.gd").swap(cantor, "cantor_drowned", 2.3, [], {"lift": -1.55})
	rt.cantor = cantor
	_omni(ap, rt.lights, CANTOR + Vector3(0, 0.2, 0.6), LANTERN_COL, 1.0, 4.5)
	var tube := L.cylinder(ap, "bell_tube", Vector3(0, DAIS_Y + 1.2, APSE_Z + 0.25), 0.16, 0.4, m.brass, false, 10)
	tube.rotation.x = PI * 0.5
	L.cylinder(ap, "bell_tube_post", Vector3(0, DAIS_Y + 0.55, APSE_Z + 0.45), 0.07, 1.1, m.brass, false, 8)
	# The tide wheel and its two plates.
	var wheel := Node3D.new()
	wheel.name = "tide_wheel"
	wheel.position = Vector3(0, DAIS_Y + 1.3, -57.6)
	ap.add_child(wheel)
	L.cylinder(ap, "wheel_post", Vector3(0, DAIS_Y + 0.6, -57.6), 0.12, 1.2, m.brass, true, 8)
	var rim := L.cylinder(wheel, "wheel_rim", Vector3.ZERO, 0.75, 0.08, m.brass, false, 20)
	rim.rotation.x = PI * 0.5
	for i in 8:
		var a := TAU * float(i) / 8.0
		var spoke := L.box(wheel, "wheel_spoke", Vector3(cos(a), sin(a), 0) * 0.42, Vector3(0.06, 0.8, 0.06), m.brass, false)
		spoke.rotation.z = a + PI * 0.5
	rt.wheel = wheel
	for pair: Array in [[KEEP_USE, "KEEP", m.sea_glow, SEA], [RISE_USE, "RISE", m.window, DAWN]]:
		var at: Vector3 = pair[0]
		var ped := L.box(ap, "tide_plate_%s" % str(pair[1]).to_lower(), at + Vector3(0, 0.45, -0.8), Vector3(0.8, 0.9, 0.5), m.trim)
		L.box(ped, "plate_top", Vector3(0, 0.48, 0.05), Vector3(0.9, 0.06, 0.6), pair[2], false)
		_label(ap, at + Vector3(0, 1.4, -0.8), 0.0, str(pair[1]), pair[3], 40)
	# Up-light from the city through the glass, and the dawn shaft for RISE.
	_omni(ap, rt.lights, Vector3(0, -0.5, -58.0), SEA, 2.4, 12.0)
	var dawn := SpotLight3D.new()
	dawn.name = "dawn_shaft"
	dawn.position = Vector3(0, 13.4, -62.2)
	dawn.rotation.x = -PI * 0.5
	dawn.light_color = DAWN
	dawn.light_energy = 5.0
	dawn.spot_range = 40.0
	dawn.spot_angle = 30.0
	dawn.visible = false
	ap.add_child(dawn)
	rt.dawn = dawn


static func _build_chapels(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var ch := Node3D.new()
	ch.name = "Chapels"
	root.add_child(ch)
	# West: the Founders' Vow lectern, signed by everyone.
	var lec := L.box(ch, "vow_lectern", VOW_USE + Vector3(-0.9, 0.6, 0), Vector3(0.7, 1.2, 1.2), m.rock)
	(lec.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).visible = false
	# A stepped foot, a waisted shaft and a sloping desk with the book of the Vow on it.
	L.box(lec, "vow_foot", Vector3(0, -0.53, 0), Vector3(0.82, 0.14, 1.32), m.trim, false)
	L.box(lec, "vow_step", Vector3(0, -0.42, 0), Vector3(0.62, 0.1, 1.05), m.stone, false)
	L.box(lec, "vow_shaft", Vector3(0, 0.02, 0), Vector3(0.42, 0.8, 0.72), m.stone, false)
	for side in [-1, 1]:
		L.cylinder(lec, "vow_column", Vector3(0.14, 0.02, side * 0.42), 0.07, 0.8, m.trim, false, 10)
	L.box(lec, "vow_neck", Vector3(0, 0.46, 0), Vector3(0.6, 0.1, 1.1), m.trim, false)
	var desk := Node3D.new()
	desk.name = "vow_desk"
	lec.add_child(desk)
	desk.position = Vector3(0.05, 0.6, 0)
	desk.rotation.z = -0.3
	L.box(desk, "vow_slab", Vector3.ZERO, Vector3(0.66, 0.06, 1.3), m.trim, false)
	L.box(desk, "vow_lip", Vector3(0.33, 0.05, 0), Vector3(0.05, 0.1, 1.3), m.trim, false)
	L.box(desk, "vow_cover", Vector3(-0.01, 0.05, 0), Vector3(0.48, 0.03, 0.78), m.rock, false)
	for side in [-1, 1]:
		L.box(desk, "vow_page", Vector3(-0.01, 0.075, side * 0.185), Vector3(0.44, 0.03, 0.35), m.paper, false).rotation.x = side * 0.06
	_label(ch, VOW_USE + Vector3(-1.4, 2.4, 0), PI * 0.5, "WE WILL NOT BE CHOSEN", MERROW_COL, 36)
	for i in 9:
		var y := 1.2 + (i % 3) * 1.1
		var z := -51.5 - floorf(i / 3.0) * 3.6
		L.box(ch, "signature_panel", Vector3(-16.36, y + 1.0, z), Vector3(0.04, 0.9, 2.8), m.paper, false)
	_omni(ch, rt.lights, VOW_USE + Vector3(0.4, 2.2, 0), LANTERN_COL, 1.0, 6.0)
	# East: the Key-and-Fork, a metre high.
	var mark := Node3D.new()
	mark.name = "key_and_fork"
	mark.position = Vector3(16.3, 2.6, MARK_USE.z)
	mark.rotation.y = -PI * 0.5
	ch.add_child(mark)
	var ring := L.cylinder(mark, "mark_ring", Vector3.ZERO, 0.95, 0.08, m.brass, false, 28)
	ring.rotation.x = PI * 0.5
	var ring_hole := L.cylinder(mark, "mark_ring_hole", Vector3(0, 0, 0.02), 0.82, 0.1, m.stone, false, 28)
	ring_hole.rotation.x = PI * 0.5
	var key := L.box(mark, "mark_key", Vector3(0, 0, 0.08), Vector3(0.1, 1.5, 0.06), m.brass, false)
	key.rotation.z = PI * 0.25
	var fork := L.box(mark, "mark_fork", Vector3(0, 0, 0.1), Vector3(0.1, 1.5, 0.06), m.brass, false)
	fork.rotation.z = -PI * 0.25
	var bit := L.box(mark, "mark_bit", Vector3(-0.42, -0.42, 0.1), Vector3(0.28, 0.12, 0.06), m.brass, false)
	bit.rotation.z = PI * 0.25
	for side: float in [-1.0, 1.0]:
		var tine := L.box(mark, "mark_tine", Vector3(0.42 + side * 0.08, 0.42 - side * 0.08, 0.12), Vector3(0.06, 0.4, 0.06), m.brass, false)
		tine.rotation.z = -PI * 0.25
	_label(ch, Vector3(16.25, 4.2, MARK_USE.z), -PI * 0.5, "THE LOCK WE AGREE TO  •  THE SONG WE KEEP", CROWN_COL, 28)
	_omni(ch, rt.lights, MARK_USE + Vector3(0.2, 2.6, 0), CROWN_COL, 1.0, 6.0)


static func _build_city(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var cv := Node3D.new()
	cv.name = "SunkenCity"
	root.add_child(cv)
	# The cavern: dark rock walls and floor beneath the north end, full of sea.
	var y_mid := (CAVERN_FLOOR + -0.6) * 0.5
	var h := -0.6 - CAVERN_FLOOR
	L.box(cv, "cavern_floor", Vector3(0, CAVERN_FLOOR - 0.3, -55.6), Vector3(33.8, 0.6, 18.6), m.rock, false)
	L.box(cv, "cavern_wall_n", Vector3(0, y_mid, -64.85), Vector3(33.8, h, 0.2), m.rock, false)
	L.box(cv, "cavern_wall_s", Vector3(0, y_mid, -46.4), Vector3(33.8, h, 0.2), m.rock, false)
	for side: float in [-1.0, 1.0]:
		L.box(cv, "cavern_wall_side", Vector3(side * 16.85, y_mid, -55.6), Vector3(0.2, h, 18.6), m.rock, false)
	L.box(cv, "cavern_sea", Vector3(0, y_mid, -55.6), Vector3(33.4, h - 0.2, 18.2), m.water, false)
	# Merrow: streets, roofs and lit windows, and its own cathedral.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1107
	for i in 46:
		var x := rng.randf_range(-14.0, 14.0)
		var z := rng.randf_range(-62.4, -48.6)
		if absf(x) < 3.2 and z < -52.0:
			continue
		var bh := rng.randf_range(2.5, 9.0)
		var bw := rng.randf_range(1.4, 3.0)
		var bd := rng.randf_range(1.4, 2.6)
		var b := L.box(cv, "merrow_house", Vector3(x, CAVERN_FLOOR + bh * 0.5, z), Vector3(bw, bh, bd), m.city, false)
		L.cone(cv, "merrow_roof", Vector3(x, CAVERN_FLOOR + bh + 0.6, z), maxf(bw, bd) * 0.62, 0.05, 1.2, m.city, 4)
		for w in 2 + (i % 3):
			var wy := 1.0 + w * 1.6
			if wy > bh - 0.6:
				break
			L.box(b, "merrow_window", Vector3(rng.randf_range(-bw * 0.3, bw * 0.3), -bh * 0.5 + wy, bd * 0.5 + 0.02), Vector3(0.3, 0.45, 0.03), m.window if (i + w) % 4 != 0 else m.window_cool, false)
	# Streets glowing with sea-lamps.
	for zs: float in [-50.0, -56.0, -62.0]:
		L.box(cv, "merrow_street", Vector3(0, CAVERN_FLOOR + 0.04, zs), Vector3(31.0, 0.05, 0.6), m.sea_glow, false)
	L.box(cv, "merrow_avenue", Vector3(0, CAVERN_FLOOR + 0.04, -55.6), Vector3(0.6, 0.05, 16.0), m.sea_glow, false)
	# The city's own cathedral, the image of this one, under the apse.
	var cath := Vector3(0, CAVERN_FLOOR, -58.0)
	L.box(cv, "merrow_cathedral", cath + Vector3(0, 4.0, 0), Vector3(4.6, 8.0, 7.0), m.city, false)
	L.cone(cv, "merrow_cathedral_spire", cath + Vector3(0, 13.0, -2.4), 1.4, 0.05, 10.0, m.city, 8)
	var rose := L.cylinder(cv, "merrow_rose", cath + Vector3(0, 6.0, 3.52), 1.0, 0.05, m.window, false, 16)
	rose.rotation.x = PI * 0.5
	for i in 3:
		# The warm middle light sits in front of the drowned cathedral's rose, not inside its body.
		var lz := -54.0 if i == 1 else -55.6
		_omni(cv, rt.city_lights, Vector3(-9.0 + i * 9.0, CAVERN_FLOOR + 6.0, lz), SEA if i != 1 else LANTERN_COL, 2.4, 22.0)


static func _build_lanterns(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var lh := Node3D.new()
	lh.name = "Congregation"
	root.add_child(lh)
	var rng := RandomNumberGenerator.new()
	rng.seed = 711
	for i in 64:
		var column := i < 16
		var home := Vector3.ZERO
		var witness := Vector3.ZERO
		if column:
			home = Vector3(rng.randf_range(-8.6, 8.6), rng.randf_range(2.0, 12.0), rng.randf_range(-63.8, -60.8))
			witness = Vector3(-8.0 + float(i) * (16.0 / 15.0), 1.9 + float(i % 4) * 1.6, -60.6)
		else:
			home = Vector3(rng.randf_range(-15.6, 15.6), rng.randf_range(-38.0, -6.0), rng.randf_range(-63.6, -47.4))
			var j := i - 16
			witness = Vector3(-8.6 + float(j % 12) * (17.2 / 11.0), -2.2 - floorf(j / 12.0) * 1.3, -59.4 + float(j % 3) * 1.4)
		var city := Vector3(home.x, rng.randf_range(-40.0, -33.0), home.z)
		if column:
			city = Vector3(home.x * 0.8, rng.randf_range(-40.0, -30.0), home.z)
		var lan := Node3D.new()
		lan.name = "gillwright_%d" % i
		lan.position = home
		lan.set_meta("home", home)
		lan.set_meta("witness", witness)
		lan.set_meta("city", city)
		lan.set_meta("phase", rng.randf_range(0.0, TAU))
		lan.set_meta("column", column)
		lh.add_child(lan)
		Swimmers.add(lan, i)
		preload("res://scripts/small_things.gd").ball(lan, "gillwright_lantern", Vector3(0, 0.03, 0.09), 0.045, m.lantern)
		(rt.lanterns as Array).append(lan)
