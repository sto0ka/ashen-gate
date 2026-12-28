extends RefCounted

## CHAPTER XIII — THE IRON PILGRIMAGE: the engine chapel finale of ch13_iron.
##
## The pilgrim train is a cathedral on rails crossing the frozen wastes. This
## module owns the engine chapel at the head of it: x -6..6, z -64..-32, floor
## at y 0, walls, glazed roof and everything inside. The only way in is the
## south opening on z -32, x -2.5..2.5, onto the parent's gangway from the
## steam freight car. The parent gates that gangway on st.freight_done and
## handles travel and checkpoints. Everything this module draws stays inside
## the footprint except the "Vista" node: scenery ahead of the engine
## (z < -64), seen through the glass, with no collision.
##
## THE STORY. Master Ansel Varrow wrote himself over Caelen on the King's Roll
## and was due to ride the Iron Line north the morning his house burned
## (ch12_house). Caelen boards with his ticket. In the engine chapel the
## Conductor takes it, and three witnesses tell what the train really is: the
## firebox burns no coal, it burns tickets, and every ticket is a line of the
## Roll being delivered north. Set the regulator (KEEP: to the master's
## evening, which every clock aboard still runs; BURN: with his escapement,
## still ticking in Caelen's pocket) and the timetable shows the true last
## stop: THE FLESHWORKS, below the Hollow, where they grow the parts. The
## engine's heart came from there. Then the choice, between the Conductor's
## punch and the firebox:
##   RIDE — punch the master's ticket for Caelen. One master's seat is worth a
##          carriage: the Conductor voids the families' tickets and they step
##          off free at Hoarfrost Halt. The heart lives and dreams of home, and
##          below the Hollow they now expect an apprentice in his master's seat.
##   BURN — feed the ticket to the firebox. The heart chokes on the master's
##          name and dies; the manifest burns with it, every ticket aboard goes
##          blank and nobody below is expecting anyone. The line is dead in the
##          snow; the Conductor walks back to carry the families' lamps.
## Either way the train slows to a stop (st.engine_speed 1 -> 0, then
## st.engine_stopped) and Caelen returns through the mirror at the rear.
##
## Sets st.engine_done = true and st.engine_choice = "ride" | "burn".
## Respects ch12_house.house_choice, ch5_orchard.heart_choice (mute: Ilse
## speaks for him) and the Hesk record (named only if public). State is
## JSON-safe, prefixed engine_, read with defaults; runtime refs live in the
## build root's metadata (game.level_root).

const Cast := preload("res://scripts/cast.gd")
const L = preload("res://scripts/level_builder.gd")
const Trim = preload("res://scripts/chapters/cathedral_crossing.gd")
const Clocks = preload("res://scripts/chapters/iron_clocks.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Twice = preload("res://scripts/chapters/asked_twice.gd")

const CHAPTER := "ch13_iron"
const META_KEY := &"iron_engine"

const X_MIN := -6.0
const X_MAX := 6.0
const Z_MIN := -64.0
const Z_MAX := -32.0
const WALL_H := 7.0
const DOOR_HALF := 2.5
const DOOR_H := 4.2
const SILL := 1.2
const HEAD := 5.4

const ENTRY := Vector3(0.0, 0.0, -33.5)
const EXIT := Vector3(0.0, 0.0, -33.0)
const CONDUCTOR := Vector3(3.4, 0.0, -54.4)
const CONDUCTOR_USE := Vector3(2.6, 0.0, -52.6)
const PUNCH := Vector3(4.2, 0.0, -57.8)
const RIDE_USE := Vector3(3.0, 0.0, -56.6)
const FIREBOX := Vector3(0.0, 0.0, -61.5)
const BURN_USE := Vector3(-0.6, 0.0, -59.0)
const GRATE := Vector3(.6, 1.44, -60.17)
const PALM_TIME := 1.2
const REGULATOR := Vector3(-5.5, 0.0, -50.0)
const REG_USE := Vector3(-4.2, 0.0, -50.0)
const WITNESSES := {
	"stoker": {"at": Vector3(-3.8, 0.0, -58.6), "use": Vector3(-3.4, 0.0, -56.6)},
	"widow": {"at": Vector3(4.4, 0.0, -44.6), "use": Vector3(3.0, 0.0, -44.0)},
	"cantor": {"at": Vector3(-4.4, 0.0, -41.0), "use": Vector3(-3.0, 0.0, -41.0)},
}
const WITNESS_ORDER := ["stoker", "widow", "cantor"]
const WITNESSES_NEEDED := 2
const REACH := 1.3
const CONFIRM_TIME := 4.0
const STOP_TIME := 7.0
const CHOICES := ["ride", "burn"]
const FIREBOX_BOX := AABB(Vector3(-1.8, 0.0, -62.7), Vector3(3.6, 3.0, 2.4))
const REG_BOX := AABB(Vector3(-6.0, 0.0, -51.0), Vector3(1.0, 3.6, 2.0))

const EMBER := Color("ff7a3a")
const BRASS := Color("e6be82")
const FROST := Color("a8d8ff")
const AURORA := Color("6dffc4")
const FLESH := Color("c8505a")
const CONDUCTOR_COL := Color("ffd27a")
const WITNESS_COL := Color("d9d2c0")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"engine_seen": false,
		"heart_felt": false,
		"engine_ticket": false,
		"engine_heard": [],
		"engine_regulator": false,
		"engine_done": false,
		"engine_choice": "",
		"engine_speed": 1.0,
		"engine_stopped": false,
		"engine_house": "",
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_defaults(st)
	st.engine_house = _house(game)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
	var holder := Node3D.new()
	holder.name = "IronEngineChapel"
	root.add_child(holder)
	var vista := Node3D.new()
	vista.name = "Vista"
	holder.add_child(vista)
	var rt := {
		"holder": holder, "vista": vista, "time": 0.0, "said": [],
		"pending": "", "pending_t": 0.0, "scroll": [], "mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_engine(holder, rt)
	_build_people(holder, rt)
	if not root.has_meta("iron_vista"):
		_build_vista(vista, rt)
	_sync(st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	if not bool(st.engine_seen) and bool(st.get("freight_done", false)) and _inside(_player_pos(game)):
		_enter(game, st, rt)
	if not str(rt.pending).is_empty() and float(rt.time) - float(rt.pending_t) > CONFIRM_TIME:
		rt.pending = ""
	if bool(st.engine_done) and not bool(st.engine_stopped):
		st.engine_speed = maxf(0.0, float(st.engine_speed) - dt / STOP_TIME)
		if float(st.engine_speed) <= 0.0:
			_stopped(game, st, rt)
	if rt.palm.visible:
		_touch_grate(game, st, rt, dt)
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
	if not _inside(p):
		return ""
	if _near(p, RIDE_USE):
		return _choice_prompt(game, st, rt, "ride", use)
	if _near(p, BURN_USE):
		return _choice_prompt(game, st, rt, "burn", use)
	if _near(p, CONDUCTOR_USE):
		return _conductor_prompt(game, st, rt, use)
	if _near(p, REG_USE):
		return _regulator_prompt(game, st, rt, use)
	for w: String in WITNESS_ORDER:
		if _near(p, WITNESSES[w].use):
			return _witness_prompt(game, st, rt, w, use)
	if not st.heart_felt and st.engine_choice != "burn" and _at_grate(p):
		if use:
			rt.pending = ""
			rt.palm_time = 0.0
			rt.palm.show()
		return "[ HOLD E ] LAY YOUR HAND ON THE GRATE"
	return ""


# Reach the right-hand bar from the aisle. The ticket always has the left.
static func _at_grate(p: Vector3) -> bool:
	return p.z > FIREBOX_BOX.end.z and _near(p, Vector3(GRATE.x, 0, GRATE.z), 1.1) and not _near(p, BURN_USE)


static func _touch_grate(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var p := _player_pos(game)
	var t := float(rt.palm_time) + dt
	rt.palm_time = t
	var cancelled: bool = not game.unpick_held and not st.heart_felt
	if cancelled or not _at_grate(p) or game.hp <= 0 or st.engine_choice == "burn" or t > PALM_TIME + .7:
		rt.palm.hide()
		_sync(st, rt)
		return
	var beat := sin(PI * clampf((t - PALM_TIME) / .5, 0, 1))
	var elbow := p + Vector3(-.29, 1.02, .05)
	var away := 1.0 - smoothstep(0, .28, t) + smoothstep(PALM_TIME + .4, PALM_TIME + .7, t)
	rt.palm.position = GRATE.lerp(elbow, .55 * away) + Vector3.BACK * beat * .02
	var reach: Vector3 = elbow - (rt.palm.position + Vector3.DOWN * .1)
	rt.sleeve.position = Vector3.DOWN * .1 + reach * .5
	rt.sleeve.basis = Basis(Quaternion(Vector3.UP, reach.normalized())).scaled_local(Vector3(1, reach.length(), 1))
	rt.fire_light.light_energy = 2.6 - beat * 1.9
	if t >= PALM_TIME and not st.heart_felt:
		st.heart_felt = true
		game._sound_at("heartbeat", GRATE, .92)
		_caelen(game, rt, "There. Right through the brass.", "He felt that through the brass, love.", 3.2)


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("engine_stopped", false)):
		return {"text": "THE TRAIN HAS STOPPED  •  TO THE MIRROR", "target": EXIT}
	if bool(st.get("engine_done", false)):
		return {"text": "HOLD ON  •  THE TRAIN IS SLOWING", "target": EXIT}
	if not bool(st.get("freight_done", false)):
		return {"text": "CLEAR THE STEAM FREIGHT CAR", "target": ENTRY}
	if not bool(st.get("engine_seen", false)):
		return {"text": "ENTER THE ENGINE CHAPEL", "target": ENTRY}
	if not bool(st.get("engine_ticket", false)):
		return {"text": "SHOW VARROW'S TICKET TO THE CONDUCTOR", "target": CONDUCTOR_USE}
	var heard: Array = st.get("engine_heard", []) if st.get("engine_heard") is Array else []
	if heard.size() < WITNESSES_NEEDED:
		for w: String in WITNESS_ORDER:
			if not heard.has(w):
				return {"text": "HEAR THE WITNESSES  •  %d OF %d" % [heard.size(), WITNESSES_NEEDED], "target": WITNESSES[w].use}
	if not bool(st.get("engine_regulator", false)):
		if str(st.get("engine_house", "")) == "burn":
			return {"text": "FIT HIS ESCAPEMENT TO THE REGULATOR", "target": REG_USE}
		return {"text": "SET THE REGULATOR TO HIS EVENING", "target": REG_USE}
	return {"text": "PUNCH IT AT THE STAND  •  OR BURN IT", "target": (RIDE_USE + BURN_USE) * 0.5}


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
	for k: String in ["engine_seen", "engine_ticket", "engine_regulator", "engine_done", "engine_stopped"]:
		st[k] = bool(st[k])
	var heard: Array = []
	if st.engine_heard is Array:
		for w: Variant in st.engine_heard:
			if WITNESS_ORDER.has(str(w)) and not heard.has(str(w)):
				heard.append(str(w))
	st.engine_heard = heard
	st.engine_speed = clampf(float(st.engine_speed), 0.0, 1.0)
	if not str(st.engine_house) in ["keep", "burn"]:
		st.engine_house = ""
	if not CHOICES.has(str(st.engine_choice)):
		st.engine_choice = ""
	if bool(st.engine_done) and str(st.engine_choice).is_empty():
		st.engine_choice = "ride"
	if not str(st.engine_choice).is_empty():
		st.engine_done = true
	if bool(st.engine_stopped):
		st.engine_speed = 0.0
	if not bool(st.engine_done):
		st.engine_stopped = false
		st.engine_speed = 1.0
	# Later steps imply the earlier ones.
	if bool(st.engine_done):
		st.engine_regulator = true
	if bool(st.engine_regulator):
		st.engine_ticket = true
	if bool(st.engine_ticket):
		st.engine_seen = true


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


static func _house(game) -> String:
	var h := str(_level(game, "ch12_house").get("house_choice", ""))
	return h if h in ["keep", "burn"] else ""


static func _mute(game) -> bool:
	return str(_level(game, "ch5_orchard").get("heart_choice", "")) == "caelen"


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


# =============================================================================
# Story beats
# =============================================================================

static func _enter(game, st: Dictionary, rt: Dictionary) -> void:
	st.engine_seen = true
	game._sound_at("iron_whistle", FIREBOX + Vector3.UP * 5.0, 0.8)
	var body := "The engine is a chapel. Iron ribs for a vault, pews bolted to the deck, and where the altar should be, a firebox breathing through a brass grate. The whole front of it is glass. Beyond it the frozen waste runs white to the end of the world, the rails drawn on it in black ink, and the aurora hangs over the line like a curtain left open."
	match _house(game):
		"keep":
			body += " The clock over the grate says twenty to seven. So does every clock aboard. His evening, still running."
		"burn":
			body += " The clock over the grate has no hands left that agree. Something in my pocket ticks at it, impatient."
	game._story_event("engine_chapel", "THE ENGINE CHAPEL", body, "THE ENGINE CHAPEL")
	_caelen(game, rt, "He was going to ride up here. In the front. Watching it come.",
		"He's at the glass with both hands on it. The old man meant to sit right here.")


static func _conductor_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.engine_done):
		if str(st.engine_choice) == "burn":
			return "THE CONDUCTOR'S STAND  •  EMPTY"
		return "THE CONDUCTOR NODS  •  YOUR SEAT IS PUNCHED"
	if bool(st.engine_ticket):
		if use:
			_say(game, rt, "THE CONDUCTOR", "The punch is by my stand. The fire is behind you. I don't mind which, but I mind waiting.", 4.6, CONDUCTOR_COL)
		return "[ E ] ASK THE CONDUCTOR"
	if use:
		_present_ticket(game, st, rt)
	return "[ E ] SHOW THE MASTER'S TICKET" if not _mute(game) else "[ E ] HOLD OUT THE MASTER'S TICKET"


static func _present_ticket(game, st: Dictionary, rt: Dictionary) -> void:
	st.engine_ticket = true
	game._sound_at("pickup", CONDUCTOR + Vector3.UP * 1.4, 0.9)
	var body := "The Conductor wears a cassock buttoned like a uniform and a cap with the Key-and-Fork in brass. He took the ticket by its edges, read the name twice, and looked at me the way the master used to look at a key I'd cut too fast. ANSEL VARROW, MASTER. ONE PASSAGE NORTH. UNPUNCHED."
	match _house(game):
		"keep":
			body += " He said the clocks aboard stopped at twenty to seven the evening the house didn't burn, and haven't moved since, and he took it as a courtesy."
		"burn":
			body += " He said the regulator died the night the house burned and the train has run blind since, and he could hear the escapement in my pocket from the gangway."
	game._story_event("engine_ticket", "THE CONDUCTOR", body, "THE CONDUCTOR TAKES THE TICKET")
	_say(game, rt, "THE CONDUCTOR", "Varrow. We held his seat. The Line holds every seat it's owed.", 4.4, CONDUCTOR_COL)
	if _mute(game):
		_say(game, rt, "THE CONDUCTOR", "No need to sign. Tickets do the talking up here.", 3.6, CONDUCTOR_COL)
	_say(game, rt, "THE CONDUCTOR", "Ask the passengers what they're riding to. Then decide what this is worth.", 4.4, CONDUCTOR_COL)
	_sync(st, rt)


static func _witness_prompt(game, st: Dictionary, rt: Dictionary, w: String, use: bool) -> String:
	var heard: Array = st.engine_heard
	if not bool(st.engine_ticket):
		return "THEY WAIT FOR THE CONDUCTOR"
	var label := {"stoker": "THE STOKER", "widow": _widow_name(game), "cantor": "THE CANTOR OF THE LINE"}[w] as String
	if use:
		game._sound_at("iron_whistle", (WITNESSES[w].use as Vector3) + Vector3.UP, 0.7)
		var first := not heard.has(w)
		if first:
			heard.append(w)
		_testimony(game, st, rt, w, first)
		_sync(st, rt)
	return ("[ E ] HEAR " if not heard.has(w) else "[ E ] ASK AGAIN  •  ") + label


static func _widow_name(game) -> String:
	return "MARA HESK" if _hesk(game) == Hesk.PUBLIC else "THE MOTHER"


static func _testimony(game, st: Dictionary, rt: Dictionary, w: String, first: bool) -> void:
	match w:
		"stoker":
			_say(game, rt, "THE STOKER", "I haven't shovelled coal since the second rising. The fire doesn't want it.", 4.4, WITNESS_COL)
			_say(game, rt, "THE STOKER", "It wants tickets. One at every stop. It reads the name and it goes like a horse that's smelled home.", 4.8, WITNESS_COL)
			if first:
				game._story_event("engine_stoker", "THE STOKER'S TESTIMONY",
					"The stoker's hands are clean. Seven years on the plate and not a speck of coal on them. The firebox burns tickets, he says, and each ticket is a line of the Roll. The train isn't carrying pilgrims north. It's carrying the Roll, and the pilgrims are what's written on it. He calls it the second rising, the one we're living in. Merrow's was the first.",
					"THE STOKER  •  JOURNAL")
		"widow":
			var hesk := _hesk(game)
			if hesk == Hesk.PUBLIC:
				_say(game, rt, "MARA HESK", "The Register struck my Pip out loud. Out loud. So I bought a ticket north to ask for her back.", 4.8, WITNESS_COL)
			elif hesk == Hesk.PRIVATE:
				_say(game, rt, "THE MOTHER", "Our name's in a hand only Merrow reads. The Conductor couldn't read it. He let us on anyway.", 4.8, WITNESS_COL)
			else:
				_say(game, rt, "THE MOTHER", "They told us the Line pays the tithe for us if we ride it. Three tickets. One's hers.", 4.6, WITNESS_COL)
			_say(game, rt, "THE CHILD", "Is it true the engine's alive? It purrs when I put my ear on the floor.", 4.0, WITNESS_COL)
			if first:
				var body := "A mother and her daughter in the front pew, tickets pinned to their coats the way you'd pin a name on a parcel. The families in the passenger car all came for the same reason: ride north and the debt is paid. Nobody told them how."
				if hesk == Hesk.PUBLIC:
					body += " She's a Hesk. I knew the little crescent on her palm. The rim of her vessel in the Kiln had the same dent. She caught me looking and closed her hand."
				else:
					body += " There is a little crescent in her palm. A vessel in the Kiln had the same dent in its rim. She caught me looking and closed her hand."
				game._story_event("engine_widow", "THE MOTHER'S TESTIMONY", body, "THE FAMILIES  •  JOURNAL")
				_caelen(game, rt, "It's alive. ...I'll find out what that means before you get there.",
					"He crouched and put his ear to the deck with her. Then he looked at the firebox.")
		"cantor":
			_say(game, rt, "THE CANTOR", "The whistle's an organ pipe. Every stop is a hymn. I play them all.", 4.2, WITNESS_COL)
			_say(game, rt, "THE CANTOR", "Except the last. It isn't on the map. It's below the Hollow, where they grow the parts.", 4.8, WITNESS_COL)
			if first:
				game._story_event("engine_cantor", "THE CANTOR'S TESTIMONY",
					"The Cantor of the Line keeps the whistle cords like bell ropes. The last stop, he says, is under the Hollow: the Fleshworks, where the machinery is grown, not forged. The engine's heart came from there. He's seen it through the grate, beating.",
					"THE CANTOR  •  JOURNAL")


static func _regulator_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.engine_regulator):
		return "THE REGULATOR RUNS TRUE  •  THE TIMETABLE IS OPEN"
	if not bool(st.engine_ticket):
		return "THE REGULATOR  •  THE CONDUCTOR FIRST"
	if (st.engine_heard as Array).size() < WITNESSES_NEEDED:
		return "THE REGULATOR  •  HEAR THE PASSENGERS FIRST"
	if use:
		_set_regulator(game, st, rt)
	if _house(game) == "burn":
		return "[ E ] FIT THE MASTER'S ESCAPEMENT"
	return "[ E ] SET THE REGULATOR TO HIS EVENING"


static func _set_regulator(game, st: Dictionary, rt: Dictionary) -> void:
	st.engine_regulator = true
	game._sound_at("bell", REGULATOR + Vector3.UP * 2.4, 0.9)
	_shake(game, 0.05)
	var body := ""
	if _house(game) == "burn":
		body = "The regulator's movement had a hole in it the exact shape of what I carried out of the house. The escapement went in warm and caught at once. Every clock aboard ticked together for the first time since the fire."
	else:
		body = "Every clock aboard says twenty to seven, but the engine's own regulator had drifted, chasing a time nobody keeps. I listened for the house clock under the noise of the rails, his evening, his tick, and set the regulator to it. It settled like a dog lying down."
	body += " With the time true, the timetable over the grate turned its brass leaves. Hoarfrost Halt. The Pilgrim Stair. And a last leaf nobody had ever seen turn: THE FLESHWORKS, BELOW THE HOLLOW. CARGO: AS WRITTEN."
	game._story_event("engine_regulator", "THE TIMETABLE", body, "THE TIMETABLE TURNS  •  JOURNAL")
	_say(game, rt, "THE CONDUCTOR", "There. Now you know the line as well as I do. Punch it, or feed it.", 4.4, CONDUCTOR_COL)
	_caelen(game, rt, "As written. ...He was writing himself onto this train. In my place.",
		"He read the last leaf twice. The master's name was going to be the cargo.")
	_sync(st, rt)


static func _choice_prompt(game, st: Dictionary, rt: Dictionary, choice: String, use: bool) -> String:
	if bool(st.engine_done):
		return ""
	if not bool(st.engine_ticket):
		return "THE CONDUCTOR HAS THE TICKET" if choice == "ride" else "THE FIREBOX  •  IT IS NOT HUNGRY FOR COAL"
	if not bool(st.engine_regulator):
		return "THE TIMETABLE IS STILL SHUT  •  SET THE REGULATOR"
	var talk := Twice.cut_in(game, "THE PUNCH STAND" if choice == "ride" else "THE FIREBOX", use)
	if not talk.is_empty():
		return talk
	var label := "RIDE  •  PUNCH HIS TICKET FOR YOU" if choice == "ride" else "BURN  •  FEED HIS TICKET TO THE FIRE"
	if use:
		if str(rt.pending) == choice and float(rt.time) - float(rt.pending_t) <= CONFIRM_TIME:
			_complete(game, st, rt, choice)
			return ""
		rt.pending = choice
		rt.pending_t = float(rt.time)
		game._message("PRESS AGAIN TO " + ("RIDE IN HIS SEAT" if choice == "ride" else "BURN THE TICKET"), CONFIRM_TIME)
	if str(rt.pending) == choice:
		return "[ E ] CONFIRM  •  " + label
	return "[ E ] " + label


static func _complete(game, st: Dictionary, rt: Dictionary, choice: String) -> void:
	st.engine_choice = choice
	st.engine_done = true
	rt.pending = ""
	var body := ""
	var hesk := _hesk(game)
	if choice == "ride":
		game._sound_at("iron_release", PUNCH + Vector3.UP * 1.2, 1.0)
		body = "I gave the ticket back to the Conductor and he punched it: a clean hole through ANSEL VARROW, and under it, in his own hand, APPRENTICE. A master's seat is worth a carriage, he said, and he walked down the train with a pencil, striking the families' tickets one by one. They step off free at Hoarfrost Halt."
		if hesk == Hesk.PUBLIC:
			body += " Mara Hesk's ticket was the last he struck. She'll ask for Pip at the Halt instead, out loud."
		body += " The heart behind the grate beat on, slower than before. It's dreaming of where it was grown. Below the Hollow they're expecting an apprentice in his master's seat now. They'll open the door for me. I don't know yet if that's better."
		_say(game, rt, "THE CONDUCTOR", "Punched. Your seat's at the front. Mind the heart, it likes company.", 4.4, CONDUCTOR_COL)
		_caelen(game, rt, "He took my place once. I'm only giving it back.",
			"He let the Conductor punch it. He says he's only giving the seat back.")
	else:
		game._sound_at("iron_release", FIREBOX + Vector3.UP * 1.4, 0.7)
		_shake(game, 0.1)
		body = "I opened the grate and fed the ticket to the fire. It went up blue. The heart behind the brass gave one great beat, tasted his name, and choked on it. I heard it stop. The fire went out from the middle, and the manifest in the Conductor's pocket blanked page by page: every ticket aboard, names gone, the families' with the rest. Nobody below the Hollow is expecting anyone now. Nobody is expecting me."
		if hesk == Hesk.PUBLIC:
			body += " Mara Hesk's ticket is a blank card. She held it up to the glass and laughed."
		body += " The line is dead in the snow. The Conductor took off his cap, lit the stoker's lamps and went back to walk the families to the Halt."
		_say(game, rt, "THE CONDUCTOR", "Well. Seven hundred years and nobody thought to just burn one.", 4.4, CONDUCTOR_COL)
		_caelen(game, rt, "Nobody rides in his place. Not me. Not them.",
			"He shut the grate. Nobody rides in the old man's place, he says. Nobody.")
	match _house(game):
		"keep":
			body += " Every clock aboard still says twenty to seven. Somewhere he's putting the kettle on."
		"burn":
			body += " The escapement ticks in the regulator now. It was his, then mine, now the Line's."
	game._story_event("engine_" + choice, "THE IRON PILGRIMAGE", body, "")
	game._sound_at("iron_whistle", FIREBOX + Vector3.UP * 5.0, 0.6)
	_fleshworks(game, choice)
	_banner(game, "A SEAT PUNCHED" if choice == "ride" else "THE TICKET BURNS", BRASS if choice == "ride" else FROST)
	game._message("THE BRAKES TAKE HOLD  •  THE TRAIN IS SLOWING", 5.0)
	_sync(st, rt)


## The thread toward Chapter XIV. The train chapter handles the descent.
static func _fleshworks(game, choice: String) -> void:
	var body := "Under the deck, where the stoker says nobody goes, the engine's feed pipe runs down through the floor of the cab and keeps going. It isn't iron. It's warm, and it has a pulse, and it goes down into the ice toward the root of the Hollow. That's where the heart was grown. That's where the parts come from: the Fleshworks, the living machinery under the Hollow."
	if choice == "ride":
		body += " My punched ticket is warm too. It will open the door down there."
	else:
		body += " With the heart dead the pipe is going cold. I'll have to follow it down before it closes."
	game._story_event("engine_fleshworks", "THE FLESHWORKS", body, "THE FLESHWORKS  •  JOURNAL")


static func _stopped(game, st: Dictionary, rt: Dictionary) -> void:
	st.engine_speed = 0.0
	st.engine_stopped = true
	_shake(game, 0.08)
	game._sound_at("chime", FIREBOX + Vector3.UP * 2.0, 0.6)
	game._message("HOARFROST HALT  •  FEED PIPE BESIDE THE FIREBOX", 5.0)
	_sync(st, rt)


# =============================================================================
# Runtime visuals
# =============================================================================

static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var speed := float(st.engine_speed)
	var shift := speed * 38.0 * dt
	for n: Variant in rt.scroll:
		if n is Node3D and is_instance_valid(n):
			var nd := n as Node3D
			nd.position.z += shift
			if nd.position.z > -68.0:
				nd.position.z -= 540.0
	var heart: Variant = rt.get("heart")
	if heart is Node3D and is_instance_valid(heart):
		var dead := str(st.engine_choice) == "burn"
		var rate := 1.2 if str(st.engine_choice) == "ride" else 2.4
		var s := 1.0 if dead else 1.0 + 0.08 * maxf(0.0, sin(float(rt.time) * TAU * rate))
		(heart as Node3D).scale = Vector3.ONE * s
	var hand: Variant = rt.get("reg_hand")
	if hand is Node3D and is_instance_valid(hand):
		if bool(st.engine_regulator):
			(hand as Node3D).rotation.x = fmod(float(rt.time) * 0.8, TAU)
		else:
			(hand as Node3D).rotation.x = sin(float(rt.time) * 7.0) * 0.6


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	Clocks.show((rt.holder as Node).get_parent(), str(st.get("engine_house", "")) == "burn" and not bool(st.engine_regulator))
	var dead := str(st.engine_choice) == "burn"
	var fire: Variant = rt.get("fire_light")
	if fire is OmniLight3D and is_instance_valid(fire):
		(fire as OmniLight3D).light_energy = 0.6 if dead else 2.6
		(fire as OmniLight3D).light_color = FROST if dead else EMBER
	var grate: Variant = rt.get("grate_glow")
	if grate is MeshInstance3D and is_instance_valid(grate):
		(grate as MeshInstance3D).material_override = rt.mats.ash if dead else rt.mats.ember
	var heart: Variant = rt.get("heart_mesh")
	if heart is MeshInstance3D and is_instance_valid(heart):
		(heart as MeshInstance3D).material_override = rt.mats.dead_flesh if dead else rt.mats.flesh
	var leaf: Variant = rt.get("leaf")
	if leaf is Label3D and is_instance_valid(leaf):
		(leaf as Label3D).text = "THE FLESHWORKS\nBELOW THE HOLLOW" if bool(st.engine_regulator) else "HOARFROST HALT"
	var ticket: Variant = rt.get("ticket")
	if ticket is Node3D and is_instance_valid(ticket):
		(ticket as Node3D).visible = bool(st.engine_ticket) and str(st.engine_choice) != "burn"
	var cond: Variant = rt.get("conductor")
	if cond is Node3D and is_instance_valid(cond):
		(cond as Node3D).visible = not dead
	for w: String in WITNESS_ORDER:
		var mark: Variant = rt.get("mark_" + w)
		if mark is Node3D and is_instance_valid(mark):
			(mark as Node3D).visible = bool(st.engine_ticket) and not (st.engine_heard as Array).has(w)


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
		"floor": gm.get("floor", _mat(Color("8a938d"))),
		"wall": gm.get("basalt", _mat(Color("66595d"))),
		"wood": gm.get("timber", _mat(Color("cdb7a0"))),
		"brass": gm.get("brass", _mat(BRASS, 0.0, 1.0, 0.8, 0.3)),
		"iron": gm.get("iron", _mat(Color("8f9aa3"), 0.0, 1.0, 0.7, 0.4)),
		"dark_iron": _mat(Color("2c2f36"), 0.0, 1.0, 0.8, 0.45),
		"glass": _mat(Color("bfe6ff"), 0.15, 0.16, 0.2, 0.05),
		"ember": _mat(EMBER, 2.2),
		"ash": _mat(Color("4a4642"), 0.0, 1.0, 0.0, 1.0),
		"flesh": _mat(FLESH, 0.9, 1.0, 0.1, 0.35),
		"dead_flesh": _mat(Color("5a4448"), 0.0, 1.0, 0.0, 0.8),
		"snow": _mat(Color("eef6ff"), 0.25),
		"ice": _mat(Color("9fd6f2"), 0.35, 1.0, 0.1, 0.15),
		"rock": _mat(Color("5b6676")),
		"aurora": _mat(AURORA, 2.2, 0.35),
		"aurora2": _mat(Color("9c7bff"), 2.0, 0.3),
		"moon": _mat(Color("f2f6ff"), 3.0),
		"cloth": _mat(Color("2d2a3a")),
		"cassock": _mat(Color("1d2030")),
		"skin": _mat(Color("d8b89a")),
		"coat": _mat(Color("5a4a3c")),
		"rail": _mat(Color("1b1c20"), 0.0, 1.0, 0.8, 0.3),
		"marker": _mat(CONDUCTOR_COL, 2.0, 0.8),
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
	L.slab(root, "engine_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, zl), 0.0, m.floor, 0.6)
	L.box(root, "aisle_runner", Vector3(0, 0.01, zc + 1.0), Vector3(1.6, 0.02, zl - 6.0), preload("res://scripts/chapters/iron_dressing.gd").weave(0, Vector2(.8, 13.0), "2f2438", "121524"), false)
	for side: float in [-1.0, 1.0]:
		var x := side * 5.8
		# Side walls: solid below the sill and above the head, glass between.
		L.box(root, "side_sill", Vector3(x, SILL * 0.5, zc), Vector3(0.4, SILL, zl), m.wall)
		L.box(root, "side_head", Vector3(x, (HEAD + WALL_H) * 0.5, zc), Vector3(0.4, WALL_H - HEAD, zl), m.wall)
		L.box(root, "side_glass", Vector3(x, (SILL + HEAD) * 0.5, zc), Vector3(0.12, HEAD - SILL, zl), m.glass)
		var z := Z_MAX - 0.2
		while z > Z_MIN:
			L.box(root, "mullion", Vector3(x, (SILL + HEAD) * 0.5, z), Vector3(0.36, HEAD - SILL, 0.3), m.dark_iron, false)
			z -= 4.0
		# South wall either side of the gangway opening.
		var sw := X_MAX - DOOR_HALF
		L.box(root, "south_wall", Vector3(side * (DOOR_HALF + sw * 0.5), WALL_H * 0.5, Z_MAX - 0.2), Vector3(sw, WALL_H, 0.4), m.wall)
	L.box(root, "south_lintel", Vector3(0, (DOOR_H + WALL_H) * 0.5, Z_MAX - 0.2), Vector3(DOOR_HALF * 2.0, WALL_H - DOOR_H, 0.4), m.wall)
	L.box(root, "south_arch_trim", Vector3(0, DOOR_H + 0.1, Z_MAX - 0.45), Vector3(DOOR_HALF * 2.0 + 0.4, 0.2, 0.1), m.brass, false)
	_label(root, Vector3(0, DOOR_H + 0.8, Z_MAX - 0.45), PI, "THE IRON LINE  •  ENGINE CHAPEL", BRASS, 40)
	# North end: the great forward window.
	L.box(root, "north_sill", Vector3(0, 0.5, Z_MIN + 0.2), Vector3(12.0, 1.0, 0.4), m.wall)
	L.box(root, "north_glass", Vector3(0, 3.5, Z_MIN + 0.2), Vector3(12.0, 5.0, 0.12), m.glass)
	L.box(root, "north_head", Vector3(0, 6.5, Z_MIN + 0.2), Vector3(12.0, 1.0, 0.4), m.wall)
	for i in 5:
		var x := -4.8 + i * 2.4
		L.box(root, "front_mullion", Vector3(x, 3.5, Z_MIN + 0.2), Vector3(0.22, 5.0, 0.34), m.dark_iron, false)
	L.box(root, "front_transom", Vector3(0, 4.6, Z_MIN + 0.2), Vector3(12.0, 0.18, 0.34), m.brass, false)
	# Roof: iron at the eaves, a glass spine down the middle for the aurora.
	for side: float in [-1.0, 1.0]:
		L.box(root, "roof_eave", Vector3(side * 4.0, WALL_H + 0.2, zc), Vector3(4.0, 0.4, zl), m.wall)
	L.box(root, "roof_spine", Vector3(0, WALL_H + 0.2, zc), Vector3(4.0, 0.12, zl), m.glass)
	var rz := Z_MAX - 2.0
	while rz > Z_MIN + 1.0:
		L.box(root, "rib", Vector3(0, WALL_H - 0.15, rz), Vector3(11.2, 0.3, 0.3), m.iron, false)
		for side: float in [-1.0, 1.0]:
			L.box(root, "rib_post", Vector3(side * 5.45, WALL_H * 0.5, rz), Vector3(0.3, WALL_H, 0.3), m.iron, false)
			# Paired brass ribs rise from the window springers.
			for i in 5:
				var a := float(i)/5.
				var b := float(i+1)/5.
				var start := Vector3(side*5.42*(1-a*a),3.55+3.2*a,rz)
				var end := Vector3(side*5.42*(1-b*b),3.55+3.2*b,rz)
				var rib := L.box(root,"arch",(start+end)*.5,Vector3(.17,start.distance_to(end)+.06,.21),m.brass,false)
				rib.rotation.z = -atan2(end.x-start.x,end.y-start.y)
			L.cylinder(root,"capital",Vector3(side*5.44,3.44,rz),.3,.24,m.brass)
			var lamp := Vector3(side*3.65,3.92,rz)
			L.cylinder(root,"pendant",lamp+Vector3.UP*.86,.026,1.48,m.brass)
			L.cylinder(root,"lamp",lamp,.13,.52,m.ember)
			for y in [-.28,.28]:
				L.cylinder(root,"cap",lamp+Vector3.UP*y,.19,.08,m.brass)
		rz -= 4.0
	# Pews, two rows a side, clear of the aisle and the witnesses.
	for side: float in [-1.0, 1.0]:
		for pz: float in [-35.6, -37.8]:
			L.box(root, "pew", Vector3(side * 3.5, 0.25, pz), Vector3(3.2, 0.5, 0.6), m.wood)
			L.box(root, "pew_back", Vector3(side * 3.5, 0.75, pz + 0.3), Vector3(3.2, 0.5, 0.1), m.wood, false)
	for lz: float in [-38.0, -46.0, -54.0]:
		_omni(root, Vector3(0, 3.6, lz), Color("ffd9a8"), 2.4, 10.0)


static func _build_engine(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The firebox altar.
	L.box(root, "firebox", FIREBOX_BOX.get_center(), FIREBOX_BOX.size, m.dark_iron)
	var grate := L.box(root, "grate", Vector3(0, 1.2, FIREBOX_BOX.end.z + 0.03), Vector3(2.4, 1.4, 0.04), m.ember, false)
	rt.grate_glow = grate.get_child(0)
	for i in 6:
		L.box(root, "grate_bar", Vector3(-1.0 + i * 0.4, 1.2, FIREBOX_BOX.end.z + 0.07), Vector3(0.08, 1.4, 0.06), m.brass, false)
	rt.fire_light = _omni(root, Vector3(0, 1.4, -59.6), EMBER, 2.6, 10.0)
	var palm := Node3D.new()
	palm.position = GRATE
	root.add_child(palm)
	palm.hide()
	rt.palm = palm
	var glove := _mat(Color("613c2b"))
	preload("res://scripts/small_things.gd").hand(palm, "glove", Vector3.ZERO, .26, glove).rotation.y = PI
	L.cylinder(palm, "cuff", Vector3.DOWN * .095, .054, .056, glove)
	rt.sleeve = L.cone(palm, "sleeve", Vector3.ZERO, .046, .082, 1, m.coat, 12)
	for y in [-.46, -.41]:
		L.cylinder(rt.sleeve, "binding", Vector3.UP * y, .052, .033, glove, false, 12)
	# The heart, in a brass cage above the firebox.
	var heart := Node3D.new()
	heart.name = "Heart"
	heart.position = Vector3(0, 4.1, -62.0)
	root.add_child(heart)
	rt.heart = heart
	rt.heart_mesh = _sphere(heart, "heart_core", Vector3.ZERO, 0.9, m.flesh)
	for a in 6:
		var cage := L.box(heart, "cage_bar", Vector3(cos(a * TAU / 6.0) * 1.05, 0, sin(a * TAU / 6.0) * 1.05), Vector3(0.06, 2.0, 0.06), m.brass, false)
		cage.rotation.y = -a * TAU / 6.0
	L.cylinder(root, "heart_pipe", Vector3(0, 5.95, -62.0), 0.25, 1.7, m.flesh)
	# Timetable leaf and clock over the grate.
	L.box(root, "timetable", Vector3(0, 6.2, -60.2), Vector3(3.6, 1.0, 0.1), m.brass, false)
	for x: float in [-1.4, 1.4]:
		L.cylinder(root, "timetable_rod", Vector3(x, 6.93, -60.2), 0.035, 0.5, m.brass, false, 6)
	rt.leaf = _label(root, Vector3(0, 6.2, -60.13), 0.0, "HOARFROST HALT", Color("f2dcae"), 44)
	for i in 2:
		Trim._ring(root,Vector3(0,4.08,-62.95),2.22+i*.19,m.brass,.066).rotation.x=PI/2
	for side in [-1,1]:
		for i in 7:
			var x: float = side*(2.36+i*.42)
			var h := 3.5+sin(i*.47)*2.4
			L.cylinder(root,"organ",Vector3(x,h*.5,-62.52),.177,h,m.brass,false,16)
			for y in [h-.2,1.3]:
				L.cylinder(root,"collar",Vector3(x,y,-62.52),.2,.105,m.dark_iron)
		_omni(root,Vector3(side*3.4,2.3,-60),BRASS,2.,6.)
	Clocks.hang(root.get_parent(), root, 1, m)
	# The regulator on the west wall.
	L.box(root, "regulator", REG_BOX.get_center(), REG_BOX.size, m.wood)
	L.cylinder(root, "reg_face", Vector3(REG_BOX.end.x + 0.02, 2.6, REGULATOR.z), 0.6, 0.05, m.brass).rotation.z = PI * 0.5
	var hand := L.box(root, "reg_hand", Vector3(REG_BOX.end.x + 0.07, 2.6, REGULATOR.z), Vector3(0.03, 0.9, 0.06), m.dark_iron, false)
	rt.reg_hand = hand
	_label(root, Vector3(REG_BOX.end.x + 0.06, 3.4, REGULATOR.z), PI * 0.5, "REGULATOR", BRASS, 32)
	# The Conductor's punch stand.
	L.box(root, "punch_stand", PUNCH + Vector3(0, 0.55, 0), Vector3(0.7, 1.1, 0.7), m.brass)
	var ticket := L.box(root, "ticket", PUNCH + Vector3(0, 1.13, 0), Vector3(0.36, 0.02, 0.18), m.marker, false)
	rt.ticket = ticket


static func _figure(root: Node3D, n: String, at: Vector3, height: float, body: Material, m: Dictionary, sit := false) -> Node3D:
	var f := Node3D.new()
	f.name = n
	f.position = at
	root.add_child(f)
	var h := height * (0.7 if sit else 1.0)
	f.rotation.y = -signf(at.x)*1.04
	var coat := _sphere(f,"coat",Vector3.UP*h*.55,height*.19,body)
	coat.scale = Vector3(.91,1.62,.73)
	L.cylinder(f,"hem",Vector3.UP*h*.36,height*.159,h*.23,body)
	L.cylinder(f,"belt",Vector3.UP*h*.52,height*.15,h*.05,m.dark_iron)
	var face := Vector3.UP*h*.881
	_sphere(f,"hood",face+Vector3(0,.03,-.046),height*.131,body)
	_sphere(f,"face",face+Vector3.FORWARD*(-height*.06),height*.09,m.skin)
	L.cylinder(f,"scarf",face-Vector3.UP*height*.067,height*.135,height*.07,m.dark_iron)
	for side in [-1,1]:
		_sphere(f,"eye",face+Vector3(side*.036,.012,.144)*height,height*.011,m.dark_iron)
		var arm := L.cylinder(f,"sleeve",Vector3(side*.168,.608,.045)*h,height*.061,h*.32,body)
		arm.rotation.x = -.34
		_sphere(f,"glove",Vector3(side*.168,.45,.105)*h,height*.055,m.dark_iron)
		L.cylinder(f,"boot",Vector3(side*.076,.15,.06 if sit else 0.)*h,height*.071,h*.3,m.dark_iron)
	for i in 3:
		_sphere(f,"button",Vector3(0,h*(.59+.06*i),height*.138),height*.012,m.brass)
	return f


static func _build_people(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var cond := _figure(root, "Conductor", CONDUCTOR, 1.9, m.cassock, m)
	L.cylinder(cond,"cap",Vector3(0,1.89,0),.261,.16,m.dark_iron)
	L.cylinder(cond,"braid",Vector3(0,1.84,.04),.28,.03,m.brass)
	Cast.swap(cond, "conductor", 1.98)
	rt.conductor = cond
	Cast.swap(_figure(root, "Stoker", WITNESSES.stoker.at, 1.8, m.coat, m), "stoker", 1.82)
	Cast.swap(_figure(root, "Mother", WITNESSES.widow.at, 1.7, m.cloth, m, true), "mother", 1.32)
	Cast.swap(_figure(root, "Child", WITNESSES.widow.at + Vector3(0.7, 0, 0.1), 1.1, m.coat, m, true), "train_child", .98)
	Cast.swap(_figure(root, "Cantor", WITNESSES.cantor.at, 1.8, m.cassock, m, true), "cantor_train", 1.38)
	L.cylinder(root, "whistle_cord", WITNESSES.cantor.at + Vector3(-0.6, 4.14, 0), 0.03, 5.88, m.wood)
	for w: String in WITNESS_ORDER:
		rt["mark_" + w] = L.box(root, "mark_" + w, WITNESSES[w].at + Vector3(0, 2.4, 0), Vector3(0.14, 0.14, 0.14), m.marker, false)


static func _build_vista(root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Snowfield, rails and ice spires that stream toward the engine.
	L.box(root, "snowfield", Vector3(0, -1.2, -464.0), Vector3(900.0, 0.2, 800.0), m.snow, false)
	for side: float in [-1.0, 1.0]:
		L.box(root, "rail", Vector3(side * 0.75, -1.0, -334.0), Vector3(0.12, 0.12, 540.0), m.rail, false)
	var scroll: Array = rt.scroll
	var z := -70.0
	while z > -604.0:
		scroll.append(L.box(root, "sleeper", Vector3(0, -1.08, z), Vector3(2.6, 0.08, 0.3), m.rail, false))
		z -= 6.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1313
	for i in 44:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * rng.randf_range(14.0, 160.0)
		var h := rng.randf_range(6.0, 34.0)
		var spire := L.cone(root, "ice_spire", Vector3(x, h * 0.5 - 1.2, rng.randf_range(-600.0, -72.0)), rng.randf_range(1.5, 5.0), 0.2, h, m.ice, 5)
		scroll.append(spire)
	for i in 12:
		scroll.append(L.box(root, "pylon", Vector3(4.5, 3.0, -80.0 - i * 45.0), Vector3(0.3, 8.0, 0.3), m.rail, false))
	# Fixed horizon: mountains, moon, aurora.
	for i in 9:
		var mx := -720.0 + i * 180.0
		var mh := 120.0 + float((i * 37) % 90)
		L.cone(root, "mountain", Vector3(mx, mh * 0.5 - 1.2, -880.0 - float((i * 53) % 120)), 150.0, 6.0, mh, m.rock, 6)
		L.cone(root, "snowcap", Vector3(mx, mh * 0.82 - 1.2, -880.0 - float((i * 53) % 120)), 52.0, 4.0, mh * 0.36, m.snow, 6)
	_sphere(root, "moon", Vector3(-160.0, 220.0, -760.0), 26.0, m.moon)
	for i in 7:
		var band := L.box(root, "aurora", Vector3(-300.0 + i * 100.0, 150.0 + sin(i * 1.3) * 25.0, -620.0 + i * 12.0), Vector3(110.0, 70.0, 0.5), m.aurora if i % 2 == 0 else m.aurora2, false)
		band.rotation.y = sin(i * 0.9) * 0.4
		band.rotation.z = sin(i * 2.1) * 0.12
