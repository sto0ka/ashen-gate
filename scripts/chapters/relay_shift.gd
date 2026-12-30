extends RefCounted

## CHAPTER VII — THE LONG RELAY: opening shift at Relay Dispatch.
##
## Footprint: x -16..16, z 6..38, floor y 0, ceiling 6.6. Open doorways x -4..4
## at both z 38 (south, the player arrives facing north) and z 6 (north, the
## parent's gate sits at z 4). Nothing is built outside the footprint except the
## fitter's well, a 2.4 m pit beneath the floor.
##
## THE SHIFT (ordinary, in control):
##   1. Clock in at the time clock. Abner Quill, the foreman, sets the morning.
##   2. Route three pneumatic carriers from the east hopper: Quay Post and
##      Magistrate's Steps go to the west board, the third goes down the
##      fitter's well to Nell Haskett, who is relining the north lead below.
##      Nell mentions she left her long bar on her cart by the coat pegs.
##   3. Quill takes a tube notice: the Register's warrant on the deep trunk has
##      been voided, so the seal is "ours" and the operator on shift opens it.
##   4. The player turns the deep-trunk wheel three quarter turns. Each turn is
##      visible on the big gauge; the third lets the city's brass tubes carry
##      live voices from below. Horns light in a wave from the column outward.
##
## THE DISASTER (caused by that wheel):
##   Lamps burst, the overhead header pipe falls across the north doorway, three
##   scalding jets open, the wheel shears off its spindle, and the fitter's well
##   hatch warps shut over Nell. Quill flees south; Otto is scalded at his
##   pressure station. A trained Dot (st.drill_taught) stays behind.
##
## THE DRILL (optional mentorship, before the disaster):
##   During the quiet shift, walk Dot from her switch desk to Otto's red dump.
##   Reaching the dump sets st.drill_taught. After the rupture, send a trained
##   Dot to pull the red dump herself (st.drill_helped once she has), freeing
##   Caelen to go down the well for Nell. Dot always physically walks the route,
##   never teleports. Untrained, interrupted or purely manual escape below stays
##   fully viable.
##
## THE ESCAPE (physical, no camera takeover):
##   a. Pull the red DUMP at Otto's station (east): kills the jets.
##   b. Optional: fetch Nell's long bar from her cart and pry the well hatch
##      before the well fills (st.nell_air). Success sets st.nell_saved.
##   c. Crank the hoist (north-west) to lift the dead header off the doorway.
##   d. Step through the north doorway: st.shift_done.
##
## The south doorway is never blocked, and the lifted header stays lifted, so
## the player can always retrace. All state is JSON-safe and read with .get
## defaults; the parent owns music, checkpoints and gates.

const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")

const CHAPTER := "ch7_relay"
const META_KEY := &"relay_shift"

const X_MIN := -16.0
const X_MAX := 16.0
const Z_MIN := 6.0
const Z_MAX := 38.0
const CEIL := 6.6
const DOOR_HALF := 4.0

const ENTRY := Vector3(0, 0, 36.5)
const CLOCK := Vector3(-3.4, 0, 34.4)
const CLOCK_USE := Vector3(-3.4, 0, 35.3)
const QUILL_DESK := Vector3(6, 0, 32.2)
const QUILL_POS := Vector3(6, 0, 31.0)
const DOT_POS := Vector3(-8, 0, 25.6)
const OTTO_POS := Vector3(12.6, 0, 14.6)
const HOPPER := Vector3(14.6, 0, 24)
const CART := Vector3(-13.0, 0, 33.4)
const TRUNK := Vector3(0, 0, 10.5)
const WHEEL_USE := Vector3(0, 0, 12.9)
const DUMP := Vector3(13.6, 0, 12.0)
const DUMP_USE := Vector3(12.6, 0, 12.0)
const WELL := Vector3(-10, 0, 10)
const WELL_RIM := Vector3(-10, 0, 12.3)
const CRANK := Vector3(-6.2, 0, 8.0)
const CRANK_USE := Vector3(-6.2, 0, 9.0)
const NORTH_DOOR := Vector3(0, 0, 6.4)
const HEADER_FALLEN := Vector3(0, 1.3, 7.4)
const HEADER_CEIL := Vector3(0, 5.9, 7.4)
const HEADER_LIFT := Vector3(0, 5.05, 7.4)
const NELL_SPOT := Vector3(-3.2, 0, 10.2)
const SOUTH_OUT := Vector3(-1.5, 0, 39.5)

const DOT_DRILL_GAP := 1.4
const DOT_WALK_SPEED := 3.8

const REACH := 2.3
const BOARD := {
	"quay": {"name": "QUAY POST", "pos": Vector3(-15.0, 0, 20.0)},
	"magistrate": {"name": "MAGISTRATE'S STEPS", "pos": Vector3(-15.0, 0, 24.0)},
	"lamps": {"name": "LAMPLIGHTERS' HALL", "pos": Vector3(-15.0, 0, 28.0)},
}
const CARRIERS := ["quay", "magistrate", "well"]
const CARRIER_NAMES := {"quay": "QUAY POST", "magistrate": "MAGISTRATE'S STEPS", "well": "FITTER'S WELL · N. HASKETT"}

## Cascade timeline, seconds after the third quarter turn.
const BURST_T := 2.6
const FALL_T := 4.2
const NELL_AIR := 90.0

## Scalding jets: centre, half extents (x, z), source. Live from FALL_T until the dump.
const JETS := [
	{"id": "board", "c": Vector3(-6.0, 0, 17.2), "h": Vector2(9.0, 1.2), "src": Vector3(-15.2, 1.3, 17.2), "dir": Vector3(1, 0, 0)},
	{"id": "trunk", "c": Vector3(0, 0, 10.5), "h": Vector2(2.1, 2.1), "src": Vector3(1.0, 0.4, 11.3), "dir": Vector3(0.5, 0.6, 0.5)},
	{"id": "header", "c": Vector3(-6.0, 0, 8.0), "h": Vector2(2.4, 1.4), "src": Vector3(-4.8, 1.4, 7.6), "dir": Vector3(-1, -0.15, 0.2)},
]

const AMBER := Color("ffbf6e")
const CREAM := Color("ffe7bd")
const BELOW := Color("b9c8ff")
const ALARM := Color("ff5a3a")
const C_QUILL := Color("e8c48a")
const C_DOT := Color("f2a3b4")
const C_OTTO := Color("9fd7c4")
const C_NELL := Color("ffd36b")

const VOICES_BELOW := [
	"Relay? Is this the Relay? Put me through to Hollin Street.",
	"Present. Present. I am still present.",
	"It's warm under the city. Who shut the door on us?",
	"Operator, we can hear you breathing.",
	"Tell my sister I kept her coat.",
	"There's a stair down here and it goes on. It goes on.",
	"Don't close it again. Please. Not again.",
	"Is it morning up there? Nobody signs the ledger any more.",
]
const CHATTER := [
	["TUBE · QUAY POST", "Quay to Dispatch. Two crates tallow cleared, one cask short. Blame the gulls."],
	["TUBE · LAMPLIGHTERS", "Lamplighters' Hall. West ward wicks are trimmed. Somebody owes Rook a shilling."],
	["TUBE · BAKERS' ROW", "Bakers' Row asking after Dot. Says the rye is hers if she comes before noon."],
	["TUBE · MAGISTRATE", "Magistrate's clerk. Hold all Register correspondence. Hold it. Don't read it."],
]
const TALK := {
	"quill": [
		"Thirty-eight years this room's run on time. Don't make me write you up on a Thursday.",
		"Carriers first, chatter after. The city doesn't wait while we gossip.",
		"Otto thinks every needle is a prophecy. It's brass and air, lad.",
	],
	"dot": [
		"Morning, love. Mind the Lamplighters' tube, it bites if you push it hard.",
		"I keep a pin in every route I've ever plugged. Three thousand and six. I counted.",
		"Quill hums when he's worried. He hasn't stopped since the post came.",
	],
	"otto": [
		"Pressure's sweet this morning. Ninety on the board, steady as a church.",
		"The deep trunk's never read a thing. Not since before my father. Dead line.",
		"Hear that ticking? That's the city breathing through two hundred mouths.",
	],
}


# =============================================================================
# Public API
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			old.holder.queue_free()
	var holder := Node3D.new()
	holder.name = "RelayShift"
	root.add_child(holder)
	var rt := {
		"holder": holder,
		"tubes": [],
		"lamps": [],
		"jets": [],
		"people": {},
		"tags": {},
		"talk": {"quill": 0, "dot": 0, "otto": 0, "nell": 0},
		"drill_offer": false,
		"chatter_t": 6.0,
		"chatter_i": 0,
		"voice_t": 0.0,
		"hurt_t": 0.0,
		"clock": 0.0,
		"mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	_build_room(game, holder, rt)
	_build_stations(game, holder, rt)
	_build_trunk(game, holder, rt)
	_build_people(holder, rt)
	_sync(game, st, rt, true)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	rt.clock = float(rt.clock) + delta
	rt.hurt_t = maxf(0.0, float(rt.hurt_t) - delta)
	var p := _player_pos(game)
	rt.cascade_on = st.get("cascade", false) and not st.get("shift_done", false)
	if st.get("cascade", false):
		_step_cascade(game, st, rt, delta, p)
	elif st.get("clocked", false) and not st.get("notice", false):
		rt.chatter_t = float(rt.chatter_t) - delta
		if float(rt.chatter_t) <= 0.0:
			rt.chatter_t = 13.0
			var line: Array = CHATTER[int(rt.chatter_i) % CHATTER.size()]
			rt.chatter_i = int(rt.chatter_i) + 1
			var tube: Node3D = rt.tubes[(int(rt.chatter_i) * 3) % rt.tubes.size()]
			_pulse_tube(rt, tube, 2.4)
			_say(game, line[0], line[1], 3.8, CREAM)
	_animate(game, st, rt, delta, p)
	if st.get("header_up", false) and not st.get("shift_done", false):
		if p.z < Z_MIN + 0.75 and absf(p.x) < DOOR_HALF + 0.2 and p.y > -0.5:
			_finish(game, st, rt)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or not is_instance_valid(game.player):
		return ""
	var st: Dictionary = game._state()
	var p := _player_pos(game)
	var cascade: bool = st.get("cascade", false)
	# --- time clock -----------------------------------------------------------
	if _near(p, CLOCK_USE) and not st.get("clocked", false):
		if use:
			_clock_in(game, st, rt)
		return "[ E ] PUNCH THE TIME CLOCK"
	# --- Nell's bar (any time; Nell tells you where it is) -------------------
	if _near(p, CART) and not st.get("has_bar", false):
		if use:
			st.has_bar = true
			_sync(game, st, rt)
			_sound(game, "pickup", CART)
			if cascade and not st.get("nell_lost", false):
				_say(game, _companion(game), "Her bar. The well, then. Quickly.", 3.0, _companion_color(game))
			elif not cascade:
				_say(game, "DOT FERRANCE", "Nell's bar? She'll have your ears for that. Take it down to her later.", 3.6, C_DOT)
		return "[ E ] TAKE NELL'S LONG BAR"
	if not cascade:
		var routine := _routine_prompt(game, st, rt, p, use)
		if routine != "":
			return routine
	else:
		var escape := _escape_prompt(game, st, rt, p, use)
		if escape != "":
			return escape
	# --- Dot's emergency-route drill (optional mentorship) -------------------
	var drill := _drill_prompt(game, st, rt, p, use)
	if drill != "":
		return drill
	# --- coworkers -----------------------------------------------------------
	for id: String in ["quill", "dot", "otto"]:
		var who: Node3D = rt.people.get(id)
		if is_instance_valid(who) and who.visible and _near(p, who.position, 2.0):
			if cascade:
				continue
			if use:
				var lines: Array = TALK[id]
				var i: int = int(rt.talk[id])
				rt.talk[id] = i + 1
				if id == "dot":
					rt.drill_offer = true
				_say(game, _full_name(id), lines[i % lines.size()], 3.8, _person_color(id))
			return "[ E ] TALK TO " + _full_name(id).split(" ")[0]
	return ""


static func guide(st: Dictionary) -> Dictionary:
	if st.get("shift_done", false):
		return {"text": "THE LONG RELAY  ·  FOLLOW THE TRUNK NORTH", "target": Vector3(0, 0, 4)}
	if not st.get("clocked", false):
		return {"text": "RELAY DISPATCH  ·  PUNCH THE TIME CLOCK", "target": CLOCK}
	if not st.get("cascade", false):
		if st.get("drill_active", false):
			return {"text": "THE DUMP ROUTE  ·  WALK DOT TO THE PRESSURE STATION", "target": DUMP}
		var done := int(st.get("carriers", 0))
		var carry := str(st.get("carry", ""))
		if carry == "well":
			return {"text": "FITTER'S WELL  ·  DROP NELL'S CARRIER", "target": WELL_RIM}
		if carry != "":
			return {"text": "ROUTING BOARD  ·  SEND TO " + CARRIER_NAMES[carry], "target": BOARD[carry].pos}
		if done < CARRIERS.size():
			return {"text": "CARRIER HOPPER  ·  MORNING CARRIERS %d/3" % done, "target": HOPPER}
		if not st.get("notice", false):
			return {"text": "FOREMAN'S DESK  ·  QUILL HAS A NOTICE", "target": QUILL_DESK}
		return {"text": "DEEP TRUNK  ·  OPEN THE SEALED LINE (%d/3)" % int(st.get("wheel", 0)), "target": WHEEL_USE}
	var alive := _nell_waiting(st)
	if not st.get("dumped", false):
		if st.get("drill_sent", false):
			if alive and not st.get("has_bar", false):
				return {"text": "DOT IS ON THE DUMP  ·  TAKE NELL'S BAR", "target": CART}
			if alive:
				return {"text": "DOT IS ON THE DUMP  ·  PRY THE HATCH FOR NELL", "target": WELL_RIM}
			return {"text": "DOT IS ON THE DUMP", "target": DUMP}
		if st.get("drill_taught", false):
			return {"text": "DISPATCH  ·  SEND DOT TO THE DUMP", "target": DOT_POS}
		return {"text": "PRESSURE STATION  ·  PULL THE RED DUMP", "target": DUMP}
	if alive and st.get("has_bar", false) and not st.get("header_up", false):
		return {"text": "FITTER'S WELL  ·  PRY THE HATCH FOR NELL", "target": WELL_RIM}
	if not st.get("header_up", false):
		var extra := "   ·   NELL IS STILL BELOW" if alive else ""
		return {"text": "HOIST CRANK  ·  LIFT THE HEADER" + extra, "target": CRANK}
	return {"text": "NORTH DOORWAY  ·  LEAVE DISPATCH", "target": NORTH_DOOR}


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game.level_root):
		return {}
	var root: Node3D = game.level_root
	if root.has_meta(META_KEY):
		var rt: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(rt.get("holder")):
			return rt
	for child in root.get_children():
		if child is Node3D and child.has_meta(META_KEY):
			return child.get_meta(META_KEY)
	return {}


## True where the scalding jet `id` is live for this state.
static func jets_live(st: Dictionary) -> bool:
	return st.get("cascade", false) and float(st.get("cascade_t", 0.0)) >= FALL_T and not st.get("dumped", false)


# =============================================================================
# Routine
# =============================================================================

static func _clock_in(game, st: Dictionary, rt: Dictionary) -> void:
	st.clocked = true
	_sound(game, "lever", CLOCK)
	rt.tags.card.text = "RELIEF OPERATOR\n06:58"
	var home: bool = game.story_flags.has("register_home")
	_story_event(game, "relay_shift_start", "RELAY DISPATCH",
		("The Register's pens stopped yesterday and the city still wants its post. " if home else "The Register's warrant came back voided overnight. Nobody upstairs will say why. ")
		+ "Morning shift at Relay Dispatch: two hundred brass mouths and four people to answer them.",
		"CLOCKED IN  ·  06:58")
	var mute := _caelen_mute(game)
	if mute:
		_say(game, "ABNER QUILL", "Caelen. Still not talking? Fine. Nod at the carriers, they won't mind. Hopper's on the east wall.", 4.6, C_QUILL)
	else:
		_say(game, "ABNER QUILL", "Two minutes early. Mark it, Dot. Carriers in the east hopper, routes on the west board.", 4.6, C_QUILL)
	if home:
		_say(game, "DOT FERRANCE", "My aunt walked home out of the Register queue last night. Forty years in line, and she wanted toast.", 4.6, C_DOT)
	_say(game, "DOT FERRANCE", "And when you've a minute — walk me to Otto's red dump. I want to know the route with my feet, not just my eyes.", 4.6, C_DOT)


static func _routine_prompt(game, st: Dictionary, rt: Dictionary, p: Vector3, use: bool) -> String:
	if not st.get("clocked", false):
		if _near(p, HOPPER) or _near(p, WHEEL_USE):
			return "CLOCK IN FIRST  ·  THE TIME CLOCK BY THE DOOR"
		return ""
	var carry := str(st.get("carry", ""))
	var done := int(st.get("carriers", 0))
	# Hopper.
	if _near(p, HOPPER):
		if carry != "":
			return "CARRIER IN HAND  ·  FOR " + CARRIER_NAMES[carry]
		if done < CARRIERS.size():
			var next: String = CARRIERS[done]
			if use:
				# Quay and Magistrate's hang on the same wall, so they go in one trip.
				st.carry = next
				_sound(game, "pickup", HOPPER)
				_sync(game, st, rt)
				if next == "well":
					_say(game, "ABNER QUILL", "That one's Nell's gasket rope. Down the fitter's well, north-west corner.", 3.6, C_QUILL)
			if next == "quay":
				return "[ E ] TAKE TWO CARRIERS  ·  QUAY POST, MAGISTRATE'S STEPS"
			return "[ E ] TAKE CARRIER  ·  " + CARRIER_NAMES[next]
	# West routing board.
	for key: String in BOARD:
		var pos: Vector3 = BOARD[key].pos
		if _near(p, pos + Vector3(0.8, 0, 0)):
			if carry == key:
				if use:
					_deliver(game, st, rt, key)
				return "[ E ] SEND TO " + BOARD[key].name
			if carry != "":
				return "%s TUBE  ·  CARRIER IS FOR %s" % [BOARD[key].name, CARRIER_NAMES[carry]]
			return BOARD[key].name
	# Fitter's well chute / tube.
	if _near(p, WELL_RIM):
		if carry == "well":
			if use:
				_deliver(game, st, rt, "well")
			return "[ E ] DROP CARRIER DOWN THE FITTER'S WELL"
		if done >= CARRIERS.size():
			if use:
				_nell_chat(game, st, rt)
			return "[ E ] SPEAK DOWN THE WELL TUBE"
		return "FITTER'S WELL  ·  N. HASKETT BELOW"
	# Foreman's notice.
	if done >= CARRIERS.size() and not st.get("notice", false):
		var quill: Node3D = rt.people.quill
		if _near(p, QUILL_DESK + Vector3(0, 0, 1.4), 2.6) or _near(p, quill.position, 2.2):
			if use:
				_take_notice(game, st, rt)
			return "[ E ] TAKE THE NOTICE FROM QUILL"
	# Deep trunk wheel.
	if _near(p, WHEEL_USE):
		if not st.get("notice", false):
			return "DEEP TRUNK  ·  SEALED BY WARRANT OF THE REGISTER"
		if use:
			_turn_wheel(game, st, rt)
		return "[ E ] GIVE THE WHEEL A QUARTER TURN"
	return ""


static func _deliver(game, st: Dictionary, rt: Dictionary, key: String) -> void:
	st.carry = "magistrate" if key == "quay" else ""
	st.carriers = int(st.get("carriers", 0)) + 1
	var at: Vector3 = WELL_RIM if key == "well" else BOARD[key].pos
	_sound(game, "pipe", at)
	_sync(game, st, rt)
	match key:
		"quay":
			_say(game, "DOT FERRANCE", "Quay Post, gone with a whistle. Lovely.", 2.8, C_DOT)
		"magistrate":
			_say(game, "OTTO BRISK", "Magistrate's line took it at ninety. Sweet as anything.", 3.0, C_OTTO)
		"well":
			_say(game, "NELL HASKETT", "Rope! Bless you, whoever you are. I'm three fathom down relining the north lead.", 4.0, C_NELL)
			_say(game, "NELL HASKETT", "If you pass my cart by the coat pegs, my long bar's on it. I'll want it after lunch.", 4.2, C_NELL)
			_say(game, "NELL HASKETT", "And keep Quill off the deep trunk while I'm down here. Gran said it was sealed for a reason.", 4.6, C_NELL)
	if int(st.carriers) >= CARRIERS.size():
		_pulse_tube(rt, rt.tags.quill_tube, 3.0)
		_sound(game, "bell", QUILL_DESK)
		_say(game, "ABNER QUILL", "Tube on my desk. Hm. Come here a moment, would you?", 3.4, C_QUILL)


static func _nell_chat(game, st: Dictionary, rt: Dictionary) -> void:
	var lines := [
		"Still here. It's cosy, if you like rust and the smell of old breath.",
		"There's a draught coming up through the trunk wall. Never been a draught down here.",
		"You'll bring my bar? Don't tell Quill I lent it to the gulls last month.",
	]
	if st.get("notice", false):
		lines = [
			"What notice? Quill wants the deep trunk opened? With me down here?",
			"Tell him to wait. Tell him I'm on the north lead. ...He's not listening, is he.",
		]
	var i: int = int(rt.talk.nell)
	rt.talk.nell = i + 1
	_pulse_tube(rt, rt.tags.well_tube, 2.0)
	_say(game, "NELL HASKETT", lines[i % lines.size()], 3.8, C_NELL)


static func _take_notice(game, st: Dictionary, rt: Dictionary) -> void:
	st.notice = true
	_sound(game, "pickup", QUILL_DESK)
	rt.tags.seal.text = "SEALED BY WARRANT OF THE REGISTER\n— VOIDED —"
	_sync(game, st, rt)
	_story_event(game, "relay_notice", "WARRANT VOIDED",
		"REGISTER WARRANT 7/1 OVER THE DEEP TRUNK IS VOID. LINE RELEASED TO CITY DISPATCH. OPERATOR ON SHIFT TO OPEN AND LOG PRESSURE.",
		"NOTICE  ·  OPEN THE DEEP TRUNK AND LOG THE NEEDLE")
	_say(game, "ABNER QUILL", "Warrant's void, so the line's ours. Three quarter turns, we log the needle, we go to lunch.", 4.4, C_QUILL)
	_say(game, "OTTO BRISK", "Nell's still down the well, Abner.", 2.6, C_OTTO)
	_say(game, "ABNER QUILL", "It's a dead line and a quarter turn, Otto. Go on. The wheel on the big column.", 3.8, C_QUILL)


static func _turn_wheel(game, st: Dictionary, rt: Dictionary) -> void:
	var w := int(st.get("wheel", 0)) + 1
	st.wheel = w
	_sound(game, "gear_grind", TRUNK + Vector3(0, 1.3, 1.2))
	if w == 1:
		_say(game, "OTTO BRISK", "Needle's moving. That's... a lot, for a dead line.", 3.2, C_OTTO)
		_pulse_tube(rt, rt.tubes[0], 1.4)
	elif w == 2:
		game.camera_shake = maxf(float(game.camera_shake), 0.08)
		_say(game, "DOT FERRANCE", "Did somebody just say my name? In the Lamplighters' tube?", 3.4, C_DOT)
		_say(game, "ABNER QUILL", "Echo. Log it. Last turn.", 2.4, C_QUILL)
		for i in mini(4, rt.tubes.size()):
			_pulse_tube(rt, rt.tubes[i], 1.8)
	else:
		_start_cascade(game, st, rt)


# =============================================================================
# Cascade and escape
# =============================================================================

static func _start_cascade(game, st: Dictionary, rt: Dictionary) -> void:
	st.cascade = true
	st.cascade_t = 0.0
	st.nell_air = float(st.get("nell_air", NELL_AIR))
	st.drill_active = false
	_sound(game, "underwater_bell", TRUNK)
	game.camera_shake = maxf(float(game.camera_shake), 0.2)
	rt.tags.seal.visible = false
	_story_event(game, "relay_cascade", "THE LONG RELAY",
		"I turned the wheel. Every mouth in the city opened at once, and what came up the deep trunk was not air. It was everyone the Register had been holding, all talking.",
		"THE DEEP TRUNK IS OPEN")
	_say(game, "THE TUBES", "— hello? HELLO? Is someone finally on the line —", 3.0, BELOW)
	_say(game, "OTTO BRISK", "That's not pressure! Close it! CLOSE IT!", 2.6, C_OTTO)


static func _step_cascade(game, st: Dictionary, rt: Dictionary, delta: float, p: Vector3) -> void:
	var before := float(st.get("cascade_t", 0.0))
	var t := before + delta
	st.cascade_t = t
	# Horns light in a wave out from the trunk.
	for tube: Node3D in rt.tubes:
		var lit: bool = tube.get_meta("speaking", false)
		var due := t >= tube.position.distance_to(TRUNK) / 9.0
		if due and not lit and not st.get("shift_done", false):
			L.set_speaking_tube_active(tube, true)
	if before < BURST_T and t >= BURST_T:
		_sound(game, "glass_burst", TRUNK + Vector3(0, 4, 0))
		game.camera_shake = maxf(float(game.camera_shake), 0.24)
		for lamp: OmniLight3D in rt.lamps:
			lamp.light_color = ALARM
		_say(game, "ABNER QUILL", "Everyone out! South! I'll fetch the Watch!", 2.6, C_QUILL)
	if before < FALL_T and t >= FALL_T:
		_collapse(game, st, rt, p)
	if t >= FALL_T:
		_step_jets(game, st, rt, delta, p)
		_step_nell(game, st, rt, delta)
	# Voices keep coming up every tube until the player leaves.
	if not st.get("shift_done", false) and t > 1.5:
		rt.voice_t = float(rt.voice_t) - delta
		if float(rt.voice_t) <= 0.0:
			rt.voice_t = 7.5
			var i := int(st.get("voice_i", 0))
			st.voice_i = i + 1
			_say(game, "THE TUBES", VOICES_BELOW[i % VOICES_BELOW.size()], 3.6, BELOW)


static func _collapse(game, st: Dictionary, rt: Dictionary, p: Vector3) -> void:
	_sound(game, "collapse", NORTH_DOOR)
	_sound(game, "steam_ram", TRUNK)
	game.camera_shake = maxf(float(game.camera_shake), 0.35)
	game.flash = maxf(float(game.flash), 0.25)
	# Never drop the header on the player: shove them clear of the doorway.
	if absf(p.x) < 5.0 and p.z < 8.6 and is_instance_valid(game.player):
		game.player.global_position = Vector3(p.x, p.y, 8.9)
	_sync(game, st, rt)
	_story_event(game, "relay_header", "THE HEADER",
		"The overhead header came down across the north door. It's still live: steam screams from both broken ends. Otto's dump is the only thing that can kill it.")
	_say(game, "OTTO BRISK", "My hands — I can't hold it — the red dump, by my gauges! Pull the red one!", 4.0, C_OTTO)
	_say(game, "NELL HASKETT", "Who opened the deep trunk? The hatch has warped shut — it's filling with steam down here!", 4.4, C_NELL)
	var c := _companion(game)
	if _caelen_mute(game):
		_say(game, c, "Caelen. Listen. One of them sounds like Sera. Don't stop moving.", 3.8, _companion_color(game))
	else:
		_say(game, c, "I did that. I turned it. ...Then I'm the one who gets them out.", 3.8, _companion_color(game))
		if game.level_states.get("ch5_orchard", {}).get("heart_choice", "") == "ilse":
			_say(game, "THE TUBES", "...caelen? the roots come all the way down here, love. i can hear you...", 3.6, Color("c8ffd8"))


static func _step_jets(game, st: Dictionary, rt: Dictionary, delta: float, p: Vector3) -> void:
	if not jets_live(st) or not is_instance_valid(game.player):
		return
	for jet: Dictionary in JETS:
		var c: Vector3 = jet.c
		var h: Vector2 = jet.h
		var dx := p.x - c.x
		var dz := p.z - c.z
		if absf(dx) >= h.x or absf(dz) >= h.y or p.y > 2.6:
			continue
		# Shove out along the shallow axis, scald lightly, never lethally.
		var push := Vector3.ZERO
		if h.x - absf(dx) < h.y - absf(dz):
			push.x = signf(dx) if dx != 0.0 else 1.0
		else:
			push.z = signf(dz) if dz != 0.0 else 1.0
		game.player.global_position += push * 7.0 * delta
		game.player.velocity = push * 6.5 + Vector3.UP * 0.5
		if float(rt.hurt_t) <= 0.0:
			rt.hurt_t = 0.6
			if int(game.hp) > 25:
				game._hurt(4, jet.src, Color(1, 0.85, 0.7))
			else:
				game.flash = maxf(float(game.flash), 0.4)
				game.camera_shake = maxf(float(game.camera_shake), 0.15)
		return


static func _step_nell(game, st: Dictionary, rt: Dictionary, delta: float) -> void:
	if st.get("nell_saved", false) or st.get("nell_lost", false):
		return
	var before := float(st.get("nell_air", NELL_AIR))
	var air := maxf(0.0, before - delta * (0.6 if st.get("dumped", false) else 1.0))
	st.nell_air = air
	for mark: float in [60.0, 30.0, 10.0]:
		if before > mark and air <= mark:
			_pulse_tube(rt, rt.tags.well_tube, 2.5)
			match int(mark):
				60:
					_say(game, "NELL HASKETT", "Hatch won't give from this side! My bar — it's on my cart, by the pegs!", 3.8, C_NELL)
				30:
					_say(game, "NELL HASKETT", "Can't see my lamp for the steam. Please. Anybody.", 3.4, C_NELL)
				10:
					_say(game, "NELL HASKETT", "...Tell Gran she was right about the trunk.", 3.4, C_NELL)
	if air <= 0.0:
		st.nell_lost = true
		L.set_speaking_tube_active(rt.tags.well_tube, false)
		_sync(game, st, rt)
		_story_event(game, "relay_nell_lost", "THE FITTER'S WELL",
			"The tube from the well went quiet. The steam stopped knocking at the hatch.")


static func _escape_prompt(game, st: Dictionary, rt: Dictionary, p: Vector3, use: bool) -> String:
	var t := float(st.get("cascade_t", 0.0))
	if t < FALL_T:
		if _near(p, WHEEL_USE):
			return "THE WHEEL WON'T TURN BACK"
		return ""
	# Red dump.
	if _near(p, DUMP_USE):
		if st.get("dumped", false):
			return "PRESSURE DUMPED  ·  THE HEADER IS DEAD"
		if use:
			_dump(game, st, rt)
		return "[ E ] PULL THE RED DUMP"
	# Fitter's well hatch.
	if _near(p, WELL_RIM, 2.6):
		if st.get("nell_saved", false):
			return ""
		if st.get("nell_lost", false):
			return "THE WELL IS SILENT"
		if not st.get("has_bar", false):
			if use:
				_say(game, "NELL HASKETT", "It's jammed! You need a bar — mine's on the cart by the coat pegs!", 3.4, C_NELL)
			return "WELL HATCH JAMMED  ·  NEEDS A LONG BAR"
		if use:
			_rescue(game, st, rt)
		return "[ E ] PRY THE HATCH WITH NELL'S BAR"
	# Hoist.
	if _near(p, CRANK_USE):
		if st.get("header_up", false):
			return "HOIST LOCKED HIGH"
		if not st.get("dumped", false):
			return "THE HEADER IS LIVE  ·  DUMP THE PRESSURE FIRST"
		if use:
			_lift(game, st, rt)
		return "[ E ] CRANK THE HOIST"
	if _near(p, WHEEL_USE):
		return "THE SPINDLE HAS SHEARED  ·  THE TRUNK STAYS OPEN"
	if _near(p, HEADER_FALLEN + Vector3(0, -1.3, 1.3), 3.0) and not st.get("header_up", false):
		return "FALLEN HEADER  ·  LIFT IT WITH THE HOIST"
	return ""


static func _dump(game, st: Dictionary, rt: Dictionary) -> void:
	st.dumped = true
	_sound(game, "iron_release", DUMP)
	_sound(game, "quench_hiss", TRUNK)
	_sync(game, st, rt)
	_story_event(game, "relay_dump", "THE DUMP",
		"I pulled Otto's red dump. The jets choked to a sigh. The voices didn't.")
	_say(game, "OTTO BRISK", "That's it, that's it. Header's dead now. Hoist crank, by the north door. I'll crawl south. Go!", 4.2, C_OTTO)


static func _rescue(game, st: Dictionary, rt: Dictionary) -> void:
	st.nell_saved = true
	_sound(game, "door_groan", WELL)
	_sound(game, "chain_snap", WELL)
	_sync(game, st, rt)
	rt.people.nell.position = WELL + Vector3(0, -1.9, 1.0)
	rt.people.nell.visible = true
	_story_event(game, "relay_nell_saved", "NELL HASKETT",
		"The hatch gave on the third heave. Nell came up the ladder grey with steam and furious, and alive. She's coming north. She knows the trunk better than anyone left.")
	_say(game, "NELL HASKETT", "You — you came back for me. With my own bar. I'll forgive you the bar.", 3.8, C_NELL)
	_say(game, "NELL HASKETT", "That trunk runs north under the whole city. Wherever those voices start, I know the way. Lift the header, I'll mind the chain.", 4.8, C_NELL)


static func _lift(game, st: Dictionary, rt: Dictionary) -> void:
	st.header_up = true
	_sound(game, "chain_strain", CRANK)
	_sound(game, "gate_grind", NORTH_DOOR)
	_sync(game, st, rt)
	if st.get("nell_saved", false):
		_say(game, "NELL HASKETT", "Up she goes. North, operator. Follow the trunk.", 3.0, C_NELL)
	else:
		_say(game, _companion(game), "The doorway's clear. North, where the trunk goes.", 3.0, _companion_color(game))


static func _finish(game, st: Dictionary, rt: Dictionary) -> void:
	st.shift_done = true
	for tube: Node3D in rt.tubes:
		L.set_speaking_tube_active(tube, false)
	var saved: bool = st.get("nell_saved", false)
	_story_event(game, "relay_shift_done", "END OF SHIFT",
		"I left Relay Dispatch by the north door with the deep trunk still open behind me. "
		+ ("Nell walks ahead with her bar over her shoulder, reading the pipes like a map." if saved else "Nobody signed me out."),
		"CHAPTER VII  ·  THE LONG RELAY")


# =============================================================================
# Drill (optional mentorship with Dot)
# =============================================================================

## Handles the quiet-shift walk (start / cancel / complete) and the cascade
## delegation (send a trained Dot to pull the red dump herself).
static func _drill_prompt(game, st: Dictionary, rt: Dictionary, p: Vector3, use: bool) -> String:
	var dot: Node3D = rt.people.get("dot")
	if not is_instance_valid(dot):
		return ""
	if not st.get("cascade", false):
		if st.get("drill_active", false):
			if _near(p, DUMP_USE, REACH + 0.6):
				if dot.position.distance_to(DUMP) < 3.5:
					if use:
						_finish_drill(game, st, rt)
					return "[ E ] SHOW DOT THE DUMP  ·  ROUTE COMPLETE"
				return "WALK DOT TO THE DUMP  ·  SHE'S NOT HERE YET"
			if _near(p, dot.position, 2.2):
				if use:
					_cancel_drill(game, st, rt)
				return "[ E ] CALL OFF THE DRILL"
			return ""
		# She has to get a word in first, so the offer never hides her own lines.
		if st.get("clocked", false) and not st.get("drill_taught", false) and rt.drill_offer:
			if _near(p, dot.position, 2.2):
				if use:
					_start_drill(game, st, rt)
				return "[ E ] SHOW DOT THE DUMP ROUTE"
		return ""
	if st.get("drill_taught", false) and not st.get("dumped", false) and not st.get("drill_sent", false):
		if dot.visible and _near(p, dot.position, 2.4):
			if use:
				_send_dot(game, st, rt)
			return "[ E ] SEND DOT TO PULL THE DUMP"
	return ""


static func _start_drill(game, st: Dictionary, rt: Dictionary) -> void:
	st.drill_active = true
	_sound(game, "pickup", DOT_POS)
	_sync(game, st, rt)
	_say(game, "DOT FERRANCE", "Show me the red dump, love. I've watched Otto pull it a hundred times and never once walked it.", 4.2, C_DOT)


static func _finish_drill(game, st: Dictionary, rt: Dictionary) -> void:
	st.drill_taught = true
	st.drill_active = false
	_sound(game, "lever", DUMP)
	_sync(game, st, rt)
	_story_event(game, "relay_drill_taught", "THE DUMP ROUTE",
		"I walked Dot the length of Dispatch to Otto's pressure station and made her point out the red dump. She'll know the way if it ever matters.")
	_say(game, "DOT FERRANCE", "Three gauges, pull the red one, and the header goes dead. My feet know the way now.", 3.8, C_DOT)


static func _cancel_drill(game, st: Dictionary, rt: Dictionary) -> void:
	st.drill_active = false
	rt.drill_offer = false
	_sync(game, st, rt)
	_say(game, "DOT FERRANCE", "Some other time, then. I'll just keep watching Otto's back.", 3.0, C_DOT)


static func _send_dot(game, st: Dictionary, rt: Dictionary) -> void:
	st.drill_sent = true
	_sync(game, st, rt)
	var line := "On it! Go get Nell — don't wait for me!" if _nell_waiting(st) else "On it! Mind the jets. I know the way."
	_say(game, "DOT FERRANCE", line, 2.8, C_DOT)


## Nell is still under the hatch and can still be reached.
static func _nell_waiting(st: Dictionary) -> bool:
	return not st.get("nell_saved", false) and not st.get("nell_lost", false)


static func _dot_dump(game, st: Dictionary, rt: Dictionary) -> void:
	if st.get("dumped", false):
		return
	st.dumped = true
	st.drill_helped = true
	st.drill_sent = false
	_sound(game, "iron_release", DUMP)
	_sound(game, "quench_hiss", TRUNK)
	_sync(game, st, rt)
	_story_event(game, "relay_drill_helped", "THE DUMP",
		"Dot walked the route I taught her and pulled the red dump herself. The jets choked to a sigh, and I never had to cross the hall to do it.")
	_say(game, "DOT FERRANCE", "Got it! Red one's down!" + (" Now go get Nell!" if _nell_waiting(st) else ""), 3.2, C_DOT)
	_say(game, "OTTO BRISK", "Dot — that's my girl. Header's dead. Hoist by the north door. I'll crawl south. Go!", 4.2, C_OTTO)


## Dot follows the player on foot during the drill, never teleporting.
static func _follow_dot(rt: Dictionary, delta: float, p: Vector3) -> void:
	var dot: Node3D = rt.people.get("dot")
	if not is_instance_valid(dot) or not dot.visible:
		return
	var d := p - dot.position
	d.y = 0.0
	var dist := d.length()
	if dist > DOT_DRILL_GAP:
		var dir := d / dist
		dot.position += dir * minf(DOT_WALK_SPEED * delta, dist - DOT_DRILL_GAP)
		_face(dot, p)


# =============================================================================
# Sync / animation
# =============================================================================

## Applies persistent state to the scene. `snap` moves animated parts at once.
static func _sync(game, st: Dictionary, rt: Dictionary, snap := false) -> void:
	var cascade: bool = st.get("cascade", false)
	var t := float(st.get("cascade_t", 0.0))
	var fallen := cascade and t >= FALL_T
	var up: bool = st.get("header_up", false)
	var header: StaticBody3D = rt.header
	header.collision_layer = 1 if fallen and not up else 0
	if snap:
		header.position = HEADER_LIFT if up else (HEADER_FALLEN if fallen else HEADER_CEIL)
		header.rotation.z = 0.07 if fallen and not up else 0.0
	rt.tags.seal.visible = not cascade
	if st.get("notice", false) and not cascade:
		rt.tags.seal.text = "SEALED BY WARRANT OF THE REGISTER\n— VOIDED —"
	if st.get("clocked", false):
		rt.tags.card.text = "RELIEF OPERATOR\n06:58"
	# Wheel shears off once the cascade starts.
	var wheel: Node3D = rt.wheel
	if cascade and t >= FALL_T:
		wheel.position = TRUNK + Vector3(0.9, 0.12, 2.2)
		wheel.rotation = Vector3(PI * 0.5, 0, 0.4)
	elif snap:
		wheel.position = TRUNK + Vector3(0, 1.35, 1.25)
		wheel.rotation = Vector3(0, 0, int(st.get("wheel", 0)) * PI * 0.5)
	# Hopper carrier and Nell's bar.
	var waiting: bool = (
		st.get("clocked", false) and str(st.get("carry", "")) == "" and int(st.get("carriers", 0)) < CARRIERS.size() and not cascade
	)
	rt.hopper_carrier.visible = waiting
	rt.bar.visible = not st.get("has_bar", false)
	# Jets.
	var live := jets_live(st)
	for jet: GPUParticles3D in rt.jets:
		jet.emitting = live
		jet.visible = live
	# Fitter's well.
	var saved: bool = st.get("nell_saved", false)
	rt.hatch_lid.rotation.x = -1.9 if saved else 0.0
	rt.well_steam.emitting = fallen and not saved and not st.get("nell_lost", false)
	# Red dump lever.
	var arm: Node3D = rt.dump.get_meta("lever_arm")
	arm.rotation.x = -0.7 if st.get("dumped", false) else 0.4
	# Lamps colour.
	for lamp: OmniLight3D in rt.lamps:
		lamp.light_color = ALARM if cascade and t >= BURST_T else AMBER
	if snap:
		_place_people(st, rt)


static func _place_people(st: Dictionary, rt: Dictionary) -> void:
	var cascade: bool = st.get("cascade", false)
	var fallen := cascade and float(st.get("cascade_t", 0.0)) >= FALL_T
	var people: Dictionary = rt.people
	people.quill.position = QUILL_POS
	people.dot.position = DOT_POS
	people.otto.position = OTTO_POS
	people.quill.visible = not fallen
	people.dot.visible = (not fallen) or (st.get("drill_taught", false) and not st.get("dumped", false))
	people.otto.visible = not (fallen and st.get("dumped", false))
	people.otto.rotation.x = -1.2 if fallen else 0.0
	if fallen and not st.get("dumped", false):
		people.otto.position = OTTO_POS + Vector3(0, 0.25, -1.0)
	var nell: Node3D = people.nell
	if st.get("nell_saved", false):
		nell.visible = not st.get("shift_done", false)
		nell.position = NELL_SPOT
		if st.get("header_up", false):
			nell.position = Vector3(1.8, 0, 7.0)
	else:
		nell.visible = not cascade
		nell.position = WELL + Vector3(0, -2.35, 0)


static func _animate(game, st: Dictionary, rt: Dictionary, delta: float, p: Vector3) -> void:
	var cascade: bool = st.get("cascade", false)
	var t := float(st.get("cascade_t", 0.0))
	# Wheel and needle follow the turns.
	if not (cascade and t >= FALL_T):
		var wheel: Node3D = rt.wheel
		var want := int(st.get("wheel", 0)) * PI * 0.5
		wheel.rotation.z = move_toward(wheel.rotation.z, want, delta * 2.6)
	var needle: Node3D = rt.needle
	var aim := -2.1 + float(st.get("wheel", 0)) * 0.9
	if cascade:
		aim = 2.35 + sin(float(rt.clock) * 31.0) * 0.12 if not st.get("dumped", false) else -1.6
	needle.rotation.z = move_toward(needle.rotation.z, -aim, delta * 3.5)
	# Header: hold at ceiling, drop at FALL_T, lift after the hoist.
	var header: StaticBody3D = rt.header
	var target := HEADER_CEIL
	if st.get("header_up", false):
		target = HEADER_LIFT
	elif cascade and t >= FALL_T:
		target = HEADER_FALLEN
	var speed := 14.0 if target == HEADER_FALLEN else 2.2
	header.position = header.position.move_toward(target, delta * speed)
	header.rotation.z = move_toward(header.rotation.z, 0.07 if target == HEADER_FALLEN else 0.0, delta)
	header.collision_layer = 1 if target == HEADER_FALLEN or (st.get("header_up", false) and header.position.y < 2.7) else 0
	if target == HEADER_FALLEN and not rt.get("header_synced", false):
		rt.header_synced = true
		_sync(game, st, rt)
	# Hoist crank spins while the header rises.
	if st.get("header_up", false) and header.position.y < HEADER_LIFT.y - 0.01:
		rt.crank_wheel.rotation.z += delta * 6.0
	# Lamps flicker after the burst.
	if cascade and t >= BURST_T:
		var k := 0
		for lamp: OmniLight3D in rt.lamps:
			lamp.light_energy = 1.2 + 1.1 * absf(sin(float(rt.clock) * (7.0 + k * 1.7) + k))
			k += 1
	# People: fleeing, collapsing, following.
	var people: Dictionary = rt.people
	if cascade and t >= BURST_T:
		for id: String in ["quill", "dot"]:
			if id == "dot" and st.get("drill_taught", false):
				continue
			var who: Node3D = people[id]
			if who.visible:
				who.position = who.position.move_toward(SOUTH_OUT + Vector3(2.5 if id == "quill" else 0.0, 0, 0), delta * 4.5)
				_face(who, SOUTH_OUT)
				if who.position.z > Z_MAX + 0.6:
					who.visible = false
	# A trained Dot stays behind: wait at her desk, walk to the dump when sent,
	# pull it herself, then follow Otto south.
	var dot: Node3D = people.dot
	if cascade and t >= FALL_T and st.get("drill_taught", false) and dot.visible:
		if not st.get("dumped", false) and st.get("drill_sent", false):
			var dot_goal: Vector3 = DUMP_USE + Vector3(0, 0, 0.7)
			dot.position = dot.position.move_toward(dot_goal, delta * DOT_WALK_SPEED)
			_face(dot, DUMP)
			if dot.position.distance_to(dot_goal) < 1.05:
				_dot_dump(game, st, rt)
		elif st.get("dumped", false):
			dot.position = dot.position.move_toward(SOUTH_OUT + Vector3(0.5, 0, 0), delta * 1.7)
			_face(dot, SOUTH_OUT)
			if dot.position.z > Z_MAX + 0.6:
				dot.visible = false
	var otto: Node3D = people.otto
	if cascade and t >= FALL_T and otto.visible:
		if st.get("dumped", false):
			otto.rotation.x = move_toward(otto.rotation.x, 0.0, delta * 2.0)
			otto.position = otto.position.move_toward(SOUTH_OUT + Vector3(3.5, 0, 0), delta * 1.6)
			otto.position.y = 0.0
			_face(otto, SOUTH_OUT)
			if otto.position.z > Z_MAX + 0.6:
				otto.visible = false
		else:
			otto.rotation.x = move_toward(otto.rotation.x, -1.2, delta * 3.0)
			otto.position = otto.position.move_toward(OTTO_POS + Vector3(0, 0.25, -1.0), delta * 3.0)
	var nell: Node3D = people.nell
	if st.get("nell_saved", false) and nell.visible:
		var goal := NELL_SPOT
		if st.get("header_up", false) and header.position.y > 2.7:
			goal = Vector3(1.8, 0, 5.2)
		if nell.position.y < -0.01:
			nell.position.y = move_toward(nell.position.y, 0.0, delta * 1.4)
		else:
			nell.position = nell.position.move_toward(goal, delta * 2.6)
			_face(nell, goal if nell.position.distance_to(goal) > 0.2 else p)
		if nell.position.z < Z_MIN - 0.4:
			nell.visible = false
	elif not cascade:
		_face(people.quill, p)
		if st.get("drill_active", false) and dot.visible:
			_follow_dot(rt, delta, p)
		elif dot.visible and dot.position.distance_to(DOT_POS) > 0.05:
			dot.position = dot.position.move_toward(DOT_POS, delta * 2.5)
			_face(dot, DOT_POS)
		else:
			dot.rotation.y = PI
	for id: String in people:
		var who: Node3D = people[id]
		if is_instance_valid(who):
			Footfalls.walk(game, rt, "relay_" + id, who.global_position, delta if who.visible else 0.0)


static func _face(who: Node3D, at: Vector3) -> void:
	var d := at - who.position
	d.y = 0
	if d.length() > 0.05:
		who.rotation.y = atan2(d.x, d.z)


# =============================================================================
# Geometry
# =============================================================================

static func _make_mats(game) -> Dictionary:
	var m: Dictionary = game.mats
	return {
		"floor": m.get("floor"),
		"stone": m.get("stone"),
		"dark": m.get("dark"),
		"iron": m.get("iron"),
		"brass": m.get("brass"),
		"copper": m.get("copper"),
		"timber": m.get("timber"),
		"tile": _mat(Color("4a3f37")),
		"paper": _mat(Color("efe4c8")),
		"red": _mat(Color("c4281e"), false),
		"glass": _mat(Color("fff1d0"), true, 0.9),
		"pit": _mat(Color("1b1714")),
		"skin": _mat(Color("d7a98a")),
		"skin2": _mat(Color("a8775a")),
		"boot": _mat(Color("2a2421")),
	}


static func _mat(color: Color, glow := false, energy := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
	return m


static func _build_room(game, h: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Floor with the fitter's well cut out (x -11.2..-8.8, z 8.8..11.2).
	L.slab(h, "dispatch_floor_n", Rect2(X_MIN, Z_MIN, 32, 2.8), 0, m.floor)
	L.slab(h, "dispatch_floor_s", Rect2(X_MIN, 11.2, 32, Z_MAX - 11.2), 0, m.floor)
	L.slab(h, "dispatch_floor_w", Rect2(X_MIN, 8.8, 4.8, 2.4), 0, m.floor)
	L.slab(h, "dispatch_floor_e", Rect2(-8.8, 8.8, 24.8, 2.4), 0, m.floor)
	for i in 7:
		L.box(h, "floor_runner", Vector3(0, 0.01, 13 + i * 3.6), Vector3(7.6, 0.02, 0.12), m.brass, false)
	L.box(h, "ceiling", Vector3(0, CEIL + 0.2, 22), Vector3(32, 0.4, 32), m.dark)
	# Walls stay inside the footprint.
	L.box(h, "wall_w", Vector3(X_MIN + 0.3, CEIL * 0.5, 22), Vector3(0.6, CEIL, 32), m.stone)
	L.box(h, "wall_e", Vector3(X_MAX - 0.3, CEIL * 0.5, 22), Vector3(0.6, CEIL, 32), m.stone)
	for side: float in [-1.0, 1.0]:
		var cx := side * (DOOR_HALF + 6.0)
		L.box(h, "wall_n", Vector3(cx, CEIL * 0.5, Z_MIN + 0.3), Vector3(12, CEIL, 0.6), m.stone)
		L.box(h, "wall_s", Vector3(cx, CEIL * 0.5, Z_MAX - 0.3), Vector3(12, CEIL, 0.6), m.stone)
		for z: float in [Z_MIN + 0.3, Z_MAX - 0.3]:
			L.box(h, "door_jamb", Vector3(side * (DOOR_HALF + 0.185), 2.1, z), Vector3(0.4, 4.2, 0.9), m.brass, false)
	for z: float in [Z_MIN + 0.3, Z_MAX - 0.3]:
		L.box(h, "door_lintel", Vector3(0, 5.4, z), Vector3(8, 2.4, 0.6), m.stone)
	# Wainscot, pilasters and lamps.
	for x: float in [X_MIN + 0.62, X_MAX - 0.62]:
		L.box(h, "wainscot", Vector3(x, 0.6, 22), Vector3(0.05, 1.2, 31), m.timber, false)
	for z: float in [10.0, 16.0, 22.0, 28.0, 34.0]:
		for x: float in [X_MIN + 0.75, X_MAX - 0.75]:
			L.box(h, "pilaster", Vector3(x, CEIL * 0.5, z), Vector3(0.3, CEIL, 0.5), m.brass, false)
	for z: float in [12.0, 20.0, 28.0, 35.0]:
		for x: float in [-8.0, 8.0]:
			var lamp: OmniLight3D = _lamp(h, Vector3(x, CEIL - 0.9, z), AMBER, 1.8, 11)
			rt.lamps.append(lamp)
			L.cylinder(h, "lamp_shade", Vector3(x, CEIL - 0.6, z), 0.36, 0.25, m.brass, false, 12)
			L.cylinder(h, "lamp_stem", Vector3(x, CEIL - 0.25, z), 0.03, 0.5, m.brass, false, 6)
			L.cylinder(h, "lamp_globe", Vector3(x, CEIL - 0.85, z), 0.2, 0.3, m.glass, false, 10)
	# Overhead pipe runs: the city's tubes crossing the ceiling to the trunk.
	for x: float in [-11.0, -5.5, 5.5, 11.0]:
		var run := L.cylinder(h, "ceiling_tube", Vector3(x, CEIL - 0.35, 22), 0.11, 30, m.brass, false, 8)
		run.rotation.x = PI * 0.5
	# Speaking tubes around the room.
	var spots := [
		[Vector3(X_MIN + 0.62, 1.5, 13.0), PI * 0.5],
		[Vector3(X_MIN + 0.62, 1.5, 31.5), PI * 0.5],
		[Vector3(X_MAX - 0.62, 1.5, 19.0), -PI * 0.5],
		[Vector3(X_MAX - 0.62, 1.5, 29.0), -PI * 0.5],
		[Vector3(X_MAX - 0.62, 1.5, 34.5), -PI * 0.5],
		[Vector3(-9.5, 1.5, Z_MIN + 0.62), 0.0],
		[Vector3(9.5, 1.5, Z_MIN + 0.62), 0.0],
		[Vector3(-10.0, 1.5, Z_MAX - 0.62), PI],
		[Vector3(10.5, 1.5, Z_MAX - 0.62), PI],
	]
	for key: String in BOARD:
		var pos: Vector3 = BOARD[key].pos
		spots.append([Vector3(X_MIN + 0.62, 1.5, pos.z), PI * 0.5])
	spots.append([Vector3(X_MIN + 0.62, 1.5, 17.2), PI * 0.5])  # TRUNK RETURN, bursts
	for i in spots.size():
		var tube := L.add_speaking_tube(h, "relay_%d" % i, spots[i][0], spots[i][1], m.brass, m.iron)
		rt.tubes.append(tube)
	_sign(h, Vector3(0, 4.6, Z_MAX - 0.62), PI, "RELAY DISPATCH  ·  CITY SPEAKING-TUBE BOARD", AMBER, 44)
	_sign(h, Vector3(0, 4.6, Z_MIN + 0.62), 0.0, "NORTH LEADS  ·  TRUNK GALLERY", AMBER, 40)
	_sign(h, Vector3(X_MAX - 0.64, 3.4, 26.0), -PI * 0.5, "A VOICE ANSWERED IS A CITY KEPT", CREAM, 28)


static func _build_stations(game, h: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Time clock on a pillar facing the south door.
	L.box(h, "clock_pillar", CLOCK + Vector3(0, 1.6, -0.3), Vector3(0.7, 3.2, 0.5), m.timber)
	L.box(h, "clock_body", CLOCK + Vector3(0, 1.45, 0.02), Vector3(0.6, 0.8, 0.22), m.brass, false)
	var bezel := MeshInstance3D.new()
	bezel.name = "clock_bezel"
	var btorus := TorusMesh.new()
	btorus.inner_radius = 0.21
	btorus.outer_radius = 0.26
	btorus.rings = 16
	btorus.ring_segments = 6
	bezel.mesh = btorus
	bezel.position = CLOCK + Vector3(0, 1.62, 0.145)
	bezel.rotation.x = PI * 0.5
	bezel.material_override = m.iron
	h.add_child(bezel)
	var face := L.cylinder(h, "clock_face", CLOCK + Vector3(0, 1.62, 0.14), 0.22, 0.03, m.paper, false, 16)
	face.rotation.x = PI * 0.5
	L.box(h, "clock_hand_h", CLOCK + Vector3(0.05, 1.66, 0.165), Vector3(0.11, 0.022, 0.014), m.dark, false).rotation.z = 0.45
	L.box(h, "clock_hand_m", CLOCK + Vector3(-0.02, 1.70, 0.168), Vector3(0.018, 0.16, 0.014), m.dark, false).rotation.z = 0.22
	L.box(h, "clock_slot", CLOCK + Vector3(0, 1.18, 0.135), Vector3(0.28, 0.05, 0.04), m.iron, false)
	L.box(h, "card_rack", CLOCK + Vector3(0.62, 1.3, 0.02), Vector3(0.4, 0.9, 0.1), m.iron, false)
	# Twin iron brackets anchoring the card rack solidly to clock_pillar (fixes floating prop).
	for by: float in [1.02, 1.58]:
		L.box(h, "card_rack_bracket", CLOCK + Vector3(0.44, by, -0.06), Vector3(0.32, 0.07, 0.24), m.iron, false)
	rt.tags.card = _sign(h, CLOCK + Vector3(0, 2.35, 0.005), 0.0, "TIME CLOCK\nPUNCH IN", CREAM, 26)
	Signs.board(rt.tags.card, 0.0, m, {"hand": "plain", "mat": m.iron, "room": "RELIEF OPERATOR\n06:58", "glow": true})
	# Foreman's desk and his own tube.
	L.box(h, "quill_desk", QUILL_DESK + Vector3(0, 0.45, 0), Vector3(2.6, 0.9, 1.1), m.timber)
	L.box(h, "quill_ledger", QUILL_DESK + Vector3(-0.5, 0.93, 0), Vector3(0.7, 0.05, 0.5), m.paper, false)
	L.box(h, "quill_lamp", QUILL_DESK + Vector3(0.9, 1.1, -0.2), Vector3(0.14, 0.4, 0.14), m.brass, false)
	_lamp(h, QUILL_DESK + Vector3(0.9, 1.5, -0.2), CREAM, 0.8, 3.5)
	rt.tags.quill_tube = L.add_speaking_tube(h, "quill_desk", QUILL_DESK + Vector3(1.0, 0.95, -0.5), PI, m.brass, m.iron)
	rt.tubes.append(rt.tags.quill_tube)
	Signs.board(
		_sign(h, QUILL_DESK + Vector3(0, 0.68, 0.58), 0.0, "A. QUILL  ·  FOREMAN", CREAM, 22),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron}
	)
	# Coat pegs and Nell's cart.
	for i in 5:
		var peg := L.cylinder(h, "coat_peg", Vector3(X_MIN + 0.75, 1.8, 30.5 + i * 0.8), 0.04, 0.3, m.brass, false, 6)
		peg.rotation.z = PI * 0.5
	preload("res://scripts/cloth.gd").coat(h, "coat", Vector3(X_MIN + 0.86, 1.82, 32.9), 1.05, Color("5a4a3a")).rotation.y = PI * 0.5
	L.box(h, "nell_cart", CART + Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 1.5), m.iron)
	L.box(h, "cart_tray", CART + Vector3(0, 0.92, 0), Vector3(0.95, 0.04, 1.55), m.copper, false)
	var bar := Node3D.new()
	bar.name = "NellsBar"
	h.add_child(bar)
	bar.position = CART + Vector3(0, 1.0, 0)
	var shaft := L.cylinder(bar, "bar_shaft", Vector3.ZERO, 0.04, 1.6, m.iron, false, 6)
	shaft.rotation.x = PI * 0.5
	L.box(bar, "bar_claw", Vector3(0, 0.04, 0.8), Vector3(0.12, 0.1, 0.12), m.red, false)
	rt.bar = bar
	Signs.board(
		_sign(h, CART + Vector3(0.49, 0.68, 0), PI * 0.5, "N. HASKETT  ·  SIGNAL FITTER", C_NELL, 20),
		PI * 0.5,
		m,
		{"hand": "plain", "mat": m.iron}
	)
	# Hopper.
	L.box(h, "hopper", HOPPER + Vector3(0.6, 0.6, 0), Vector3(1.0, 1.2, 1.6), m.brass)
	var drop := L.cylinder(h, "hopper_drop", HOPPER + Vector3(0.6, 3.6, 0), 0.18, 4.8, m.brass, false, 10)
	drop.name = "hopper_drop"
	var carrier := Node3D.new()
	h.add_child(carrier)
	carrier.position = HOPPER + Vector3(0.5, 1.32, 0)
	var shell := L.cylinder(carrier, "carrier_shell", Vector3.ZERO, 0.12, 0.5, m.copper, false, 10)
	shell.rotation.x = PI * 0.5
	L.box(carrier, "carrier_slip", Vector3(0, 0.13, 0), Vector3(0.18, 0.02, 0.3), m.paper, false)
	rt.hopper_carrier = carrier
	var enamel := {"hand": "plain", "mat": m.iron, "glow": true}
	Signs.board(
		_sign(h, HOPPER + Vector3(0.37, 2.2, 0), -PI * 0.5, "INCOMING CARRIERS", AMBER, 28),
		-PI * 0.5, m, enamel
	)
	# West routing board (set 2 cm behind speaking-tube wall plates at x=-15.30 to avoid z-fighting).
	L.box(h, "board_back", Vector3(X_MIN + 0.64, 2.2, 23.5), Vector3(0.08, 2.8, 13.5), m.timber, false)
	for key: String in BOARD:
		var pos: Vector3 = BOARD[key].pos
		var label := _sign(h, Vector3(X_MIN + 0.91, 2.7, pos.z), PI * 0.5, BOARD[key].name, CREAM, 26)
		Signs.board(label, PI * 0.5, m, enamel)
	Signs.board(
		_sign(h, Vector3(X_MIN + 0.91, 2.7, 17.2), PI * 0.5, "TRUNK RETURN", ALARM, 26),
		PI * 0.5, m, enamel
	)
	# Dot's switch desk.
	L.box(h, "switch_desk", DOT_POS + Vector3(-0.2, 0.45, -1.1), Vector3(3.0, 0.9, 0.9), m.timber)
	L.box(h, "plug_board", DOT_POS + Vector3(-0.2, 1.35, -1.5), Vector3(2.8, 0.9, 0.1), m.iron, false)
	for i in 14:
		var jack := L.cylinder(h, "jack", DOT_POS + Vector3(-1.4 + (i % 7) * 0.4, 1.15 + floorf(i / 7.0) * 0.35, -1.44), 0.04, 0.05, m.brass, false, 6)
		jack.rotation.x = PI * 0.5
	Signs.board(
		_sign(h, DOT_POS + Vector3(-0.2, 2.02, -1.41), 0.0, "D. FERRANCE  ·  SWITCH", CREAM, 20),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron, "post": 0.22}
	)
	# Pressure station.
	L.box(h, "gauge_panel", Vector3(X_MAX - 0.7, 1.9, 13.5), Vector3(0.12, 2.4, 3.6), m.iron, false)
	for i in 3:
		var dial := L.cylinder(h, "gauge", Vector3(X_MAX - 0.78, 2.3, 12.4 + i * 1.1), 0.32, 0.06, m.paper, false, 14)
		dial.rotation.z = PI * 0.5
	Signs.board(
		_sign(h, Vector3(X_MAX - 0.81, 2.88, 13.5), -PI * 0.5, "PRESSURE  ·  O. BRISK", CREAM, 24),
		-PI * 0.5, m, enamel
	)
	var dump := L.lever(h, "red_dump", DUMP, m.iron, m.red, "RED DUMP")
	dump.rotation.y = -PI * 0.5
	rt.dump = dump
	Signs.board(
		_sign(h, DUMP + Vector3(0.35, 1.8, 0), -PI * 0.5, "DUMP  ·  EMERGENCY ONLY", ALARM, 24),
		-PI * 0.5,
		m,
		{"hand": "plain", "mat": m.iron, "post": 1.8}
	)
	# Hoist crank, north-west of the doorway.
	L.box(h, "crank_post", CRANK + Vector3(0, 0.6, 0), Vector3(0.6, 1.2, 0.6), m.iron)
	var crank_wheel := Node3D.new()
	h.add_child(crank_wheel)
	crank_wheel.position = CRANK + Vector3(0, 1.35, 0.36)
	for a in 4:
		var spoke := L.box(crank_wheel, "crank_spoke", Vector3.ZERO, Vector3(0.7, 0.06, 0.06), m.brass, false)
		spoke.rotation.z = a * PI * 0.25
	rt.crank_wheel = crank_wheel
	Signs.board(
		_sign(h, CRANK + Vector3(0, 1.92, 0.09), 0.0, "HEADER HOIST", AMBER, 24),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron, "post": 0.72}
	)
	L.box(h, "hoist_beam", Vector3(0, CEIL - 0.25, 7.4), Vector3(10, 0.3, 0.3), m.iron, false)


static func _build_trunk(game, h: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The deep trunk: a brass column from below the floor to the ceiling.
	L.cylinder(h, "deep_trunk", TRUNK + Vector3(0, CEIL * 0.5, 0), 1.0, CEIL, m.brass, true, 18)
	for y: float in [0.3, 2.4, 4.6, 6.2]:
		L.cylinder(h, "trunk_band", TRUNK + Vector3(0, y, 0), 1.08, 0.16, m.iron, false, 18)
	Signs.board(
		_sign(h, TRUNK + Vector3(0, 5.3, 1.08), 0.0, "DEEP TRUNK", AMBER, 36),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron}
	)
	rt.tags.seal = _sign(h, TRUNK + Vector3(0, 0.65, 1.08), 0.0, "SEALED BY WARRANT OF THE REGISTER", ALARM, 22)
	Signs.board(
		rt.tags.seal,
		0.0,
		m,
		{"hand": "plain", "mat": m.iron, "room": "SEALED BY WARRANT OF THE REGISTER\n— VOIDED —"}
	)
	L.box(h, "seal_band", TRUNK + Vector3(0, 1.35, 1.03), Vector3(1.3, 0.12, 0.05), m.red, false)
	# Gauge with a needle.
	var dial := L.cylinder(h, "trunk_gauge", TRUNK + Vector3(0, 3.5, 1.05), 0.55, 0.06, m.paper, false, 18)
	dial.rotation.x = PI * 0.5
	L.box(h, "gauge_red", TRUNK + Vector3(0.36, 3.75, 1.09), Vector3(0.26, 0.12, 0.02), m.red, false)
	var needle := Node3D.new()
	h.add_child(needle)
	needle.position = TRUNK + Vector3(0, 3.5, 1.11)
	L.box(needle, "needle", Vector3(0, 0.22, 0), Vector3(0.04, 0.44, 0.02), m.dark, false)
	needle.rotation.z = 2.1
	rt.needle = needle
	# Wheel on a spindle.
	var wheel := Node3D.new()
	wheel.name = "TrunkWheel"
	h.add_child(wheel)
	wheel.position = TRUNK + Vector3(0, 1.35, 1.25)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.5
	torus.outer_radius = 0.6
	rim.mesh = torus
	rim.material_override = m.brass
	rim.rotation.x = PI * 0.5
	wheel.add_child(rim)
	for a in 3:
		var spoke := L.box(wheel, "wheel_spoke", Vector3.ZERO, Vector3(1.05, 0.07, 0.07), m.iron, false)
		spoke.rotation.z = a * PI / 3.0
	L.cylinder(wheel, "wheel_grip", Vector3(0.55, 0, 0.1), 0.038, 0.2, m.red, false, 10).rotation.x = PI * 0.5
	rt.wheel = wheel
	var spindle := L.cylinder(h, "spindle", TRUNK + Vector3(0, 1.35, 1.12), 0.07, 0.3, m.iron, false, 8)
	spindle.rotation.x = PI * 0.5
	# Header main: rides at the ceiling until the cascade drops it.
	var header := L.box(h, "fallen_header", HEADER_CEIL, Vector3(9.4, 2.6, 1.4), m.iron) as StaticBody3D
	(header.get_child(0) as MeshInstance3D).visible = false
	var pipe := L.cylinder(header, "header_pipe", Vector3(0, -0.6, 0), 0.62, 9.4, m.brass, false, 14)
	pipe.rotation.z = PI * 0.5
	for x: float in [-4.2, -1.4, 1.4, 4.2]:
		var flange := L.cylinder(header, "header_flange", Vector3(x, -0.6, 0), 0.74, 0.18, m.iron, false, 14)
		flange.rotation.z = PI * 0.5
	L.box(header, "header_rubble", Vector3(-2.6, -1.0, 0.5), Vector3(1.6, 0.6, 0.6), m.stone, false)
	L.box(header, "header_valve", Vector3(2.4, 0.3, 0), Vector3(0.6, 0.7, 0.6), m.copper, false)
	for x: float in [-3.0, 3.0]:
		L.box(header, "hoist_chain", Vector3(x, 2.6, 0), Vector3(0.08, 5.0, 0.08), m.iron, false)
	header.collision_layer = 0
	rt.header = header
	# Scalding jets (idle until the cascade).
	for jet: Dictionary in JETS:
		var p := L.add_steam_jet(h, jet.src, jet.dir, Color(1.0, 0.92, 0.85, 0.65))
		p.emitting = false
		p.visible = false
		rt.jets.append(p)
	# Fitter's well: pit, ladder, lid, steam and its own tube.
	L.slab(h, "well_bottom", Rect2(WELL.x - 1.2, WELL.z - 1.2, 2.4, 2.4), -2.4, m.pit)
	for s: float in [-1.0, 1.0]:
		L.box(h, "well_wall", WELL + Vector3(s * 1.25, -1.215, 0), Vector3(0.1, 2.4, 2.5), m.pit)
		L.box(h, "well_wall", WELL + Vector3(0, -1.215, s * 1.25), Vector3(2.5, 2.4, 0.1), m.pit)
	for i in 6:
		L.box(h, "ladder_rung", WELL + Vector3(0, -2.1 + i * 0.38, 1.12), Vector3(0.6, 0.05, 0.05), m.iron, false)
	for lx: float in [-0.30, 0.30]:
		L.box(h, "ladder_stile", WELL + Vector3(lx, -1.20, 1.12), Vector3(0.06, 2.40, 0.07), m.iron, false)
	_lamp(h, WELL + Vector3(0, -1.6, 0), C_NELL, 0.9, 3.5)
	# The lid is solid; it is also the grate the player walks over once open.
	var grate := L.box(h, "well_grate", WELL + Vector3(0, -0.03, 0), Vector3(2.4, 0.06, 2.4), m.iron) as StaticBody3D
	(grate.get_child(0) as MeshInstance3D).visible = false
	for i in 5:
		L.box(grate, "grate_bar", Vector3(-0.96 + i * 0.48, 0, 0), Vector3(0.06, 0.06, 2.4), m.iron, false)
	var hinge := Node3D.new()
	h.add_child(hinge)
	hinge.position = WELL + Vector3(0, 0.05, -1.2)
	L.box(hinge, "hatch_lid", Vector3(0, 0, 1.2), Vector3(2.4, 0.1, 2.4), m.copper, false)
	L.box(hinge, "hatch_handle", Vector3(0, 0.08, 2.1), Vector3(0.5, 0.06, 0.08), m.brass, false)
	rt.hatch_lid = hinge
	var steam := L.add_steam_jet(h, WELL + Vector3(0.9, 0.05, 1.0), Vector3.UP, Color(1, 1, 1, 0.5))
	steam.emitting = false
	rt.well_steam = steam
	L.cone(h, "well_chute", WELL_RIM + Vector3(1.4, 0.8, -0.2), 0.1, 0.3, 0.5, m.brass, 12)
	L.box(h, "chute_post", WELL_RIM + Vector3(1.4, 0.3, -0.2), Vector3(0.2, 0.6, 0.2), m.iron, false)
	L.box(h, "well_tube_post", WELL + Vector3(-2.1, 0.75, 0), Vector3(0.3, 1.5, 0.3), m.iron)
	rt.tags.well_tube = L.add_speaking_tube(h, "fitters_well", WELL + Vector3(-1.9, 1.2, 0), PI * 0.5, m.brass, m.iron)
	Signs.board(
		_sign(h, WELL + Vector3(-3.0, 1.85, 0.09), 0.0, "FITTER'S WELL", C_NELL, 26),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron, "post": 1.85}
	)


static func _build_people(h: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	rt.people.quill = _person(h, "ABNER QUILL · FOREMAN", Color("3c3f52"), m.skin, {"who": "quill", "tall": 1.94, "hat": Color("27272e"), "vest": Color("6b4b2a")})
	rt.people.dot = _person(h, "DOT FERRANCE · SWITCH", Color("7a3448"), m.skin2, {"who": "dot", "tall": 1.72, "hair": Color("2a1712"), "headset": true})
	rt.people.otto = _person(h, "OTTO BRISK · PRESSURE", Color("2f5a4e"), m.skin, {"who": "otto", "tall": 1.86, "apron": Color("6d5a44"), "hair": Color("b9b2a6")})
	rt.people.nell = _person(h, "NELL HASKETT · SIGNAL FITTER", Color("6a4f2c"), m.skin2, {"who": "nell", "tall": 1.74, "cap": Color("c58a2c"), "lamp": true})
	rt.people.dot.rotation.y = PI
	rt.people.otto.rotation.y = PI * 0.5


static func _person(h: Node3D, tag_text: String, coat: Color, skin: Material, extra: Dictionary) -> Node3D:
	var who := Node3D.new()
	who.name = tag_text.split(" ·")[0].replace(" ", "")
	h.add_child(who)
	var boot := _mat(Color("2a2421"))
	var coat_m := _mat(coat)
	for s: float in [-0.12, 0.12]:
		L.box(who, "leg", Vector3(s, 0.43, 0), Vector3(0.16, 0.86, 0.18), boot, false)
		L.box(who, "arm", Vector3(s * 2.55, 1.18, 0.02), Vector3(0.12, 0.62, 0.14), coat_m, false)
	L.box(who, "torso", Vector3(0, 1.2, 0), Vector3(0.48, 0.7, 0.28), coat_m, false)
	L.box(who, "head", Vector3(0, 1.72, 0), Vector3(0.26, 0.3, 0.26), skin, false)
	if extra.has("vest"):
		L.box(who, "vest", Vector3(0, 1.22, 0.145), Vector3(0.34, 0.5, 0.02), _mat(extra.vest), false)
	if extra.has("apron"):
		L.box(who, "apron", Vector3(0, 0.95, 0.15), Vector3(0.4, 0.8, 0.02), _mat(extra.apron), false)
	if extra.has("hat"):
		L.cylinder(who, "hat", Vector3(0, 1.95, 0), 0.17, 0.2, _mat(extra.hat), false, 10)
		L.cylinder(who, "brim", Vector3(0, 1.86, 0), 0.24, 0.03, _mat(extra.hat), false, 10)
	if extra.has("hair"):
		L.box(who, "hair", Vector3(0, 1.86, -0.03), Vector3(0.28, 0.08, 0.28), _mat(extra.hair), false)
	if extra.has("cap"):
		L.box(who, "cap", Vector3(0, 1.9, 0.02), Vector3(0.3, 0.08, 0.32), _mat(extra.cap), false)
	if extra.get("headset", false):
		var ear := L.cylinder(who, "earpiece", Vector3(0.15, 1.74, 0), 0.06, 0.05, _mat(Color("e6be82")), false, 8)
		ear.rotation.z = PI * 0.5
	if extra.get("lamp", false):
		L.box(who, "headlamp", Vector3(0, 1.88, 0.17), Vector3(0.08, 0.08, 0.04), _mat(C_NELL, true, 2.0), false)
		var light := OmniLight3D.new()
		light.position = Vector3(0, 1.88, 0.3)
		light.light_color = C_NELL
		light.light_energy = 0.7
		light.omni_range = 3.0
		who.add_child(light)
	preload("res://scripts/cast.gd").swap(who, str(extra.who), float(extra.tall))
	return who


static func _lamp(h: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	h.add_child(light)
	return light


static func _sign(h: Node3D, pos: Vector3, rot_y: float, words: String, color: Color, size := 32) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = rot_y
	label.text = words
	label.modulate = color
	label.font_size = size
	label.outline_size = 7
	label.pixel_size = 0.006
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(label)
	return label


# =============================================================================
# Helpers
# =============================================================================

static func _player_pos(game) -> Vector3:
	if is_instance_valid(game.player):
		return game.player.global_position
	return ENTRY


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() < r and absf(p.y - at.y) < 2.2


static func _pulse_tube(rt: Dictionary, tube: Node3D, seconds: float) -> void:
	if not is_instance_valid(tube):
		return
	L.set_speaking_tube_active(tube, true)
	if tube.is_inside_tree():
		# The tween ends with its tube, so leaving the Relay early is safe.
		tube.create_tween().tween_callback(func() -> void:
			# Once the trunk is open every mouth stays open.
			if not rt.get("cascade_on", false):
				L.set_speaking_tube_active(tube, false)
		).set_delay(seconds)


static func _caelen_mute(game) -> bool:
	var orchard: Variant = game.level_states.get("ch5_orchard", {})
	return orchard is Dictionary and str((orchard as Dictionary).get("heart_choice", "")) == "caelen"


static func _companion(game) -> String:
	return "ILSE" if _caelen_mute(game) else "CAELEN"


static func _companion_color(game) -> Color:
	return Color("c8ffd8") if _caelen_mute(game) else Color("c8dcff")


static func _full_name(id: String) -> String:
	return {"quill": "ABNER QUILL", "dot": "DOT FERRANCE", "otto": "OTTO BRISK", "nell": "NELL HASKETT"}.get(id, id.to_upper())


static func _person_color(id: String) -> Color:
	return {"quill": C_QUILL, "dot": C_DOT, "otto": C_OTTO, "nell": C_NELL}.get(id, CREAM)


static func _say(game, speaker: String, line: String, seconds: float, color: Color) -> void:
	if game.narrative != null:
		game.narrative.say(speaker, line, seconds, color)


static func _sound(game, sname: String, at: Vector3) -> void:
	if game.has_method("_sound_at"):
		game._sound_at(sname, at)


static func _story_event(game, id: String, title: String, body: String, short := "") -> void:
	if game.has_method("_story_event"):
		game._story_event(id, title, body, short)
