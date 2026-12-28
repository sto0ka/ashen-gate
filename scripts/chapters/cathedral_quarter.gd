extends RefCounted

## CHAPTER XI — THE DROWNED CATHEDRAL, east district: the Gillwrights' Quarter.
##
## A lived-in surviving neighbourhood under the sea. The whole district sits
## inside a sealed stone shell with a glass roof that looks straight up into
## the water. Families here never stopped mending the "gills" — the great
## valves that let the quarter breathe against the tide.
##
## Footprint x 17..61, z -17..17 on floor y 0. West opening at x 17, z -3.5..3.5
## meets the parent's crossing corridor. The parent owns checkpoints, the
## cathedral gate and the diving bell; this district only wins the Gillwrights'
## consent (st.quarter_done) and offers a choice + an optional secret.
##
## THE RESCUE (no combat, no timed death, nothing kills). The Gillwright family
## are sealed in their lockhouse by a pressure door that fell during the last
## spring tide. Open it and they grant consent to enter the cathedral.
##   * Primary  — re-tune the three Tide Gills to the chord in the family rhyme,
##                then strike the Tide Bell. [open, shut, open]
##   * Alternate — climb the north walkway to the roof gantry, open the
##                salt-garden hatch and drop in, then pull the release lever.
##   * Secret + shortcut — shift the salt crate in the south-west plaza to find
##                the Bell-Tuner's Niche (st.quarter_secret), and crawl the
##                breath duct straight through to the lockhouse.
## Consent (st.quarter_done, st.quarter_choice): Fenn's drowned father Loras
## keyed the cathedral's lock to his own name. "spoken" — Fenn speaks the name
## and the choir wakes; "written" — he writes it and Caelen strikes the bell in
## silence, so the name stays unwitnessed.
##
## Story inputs: ch5_orchard.heart_choice == "caelen" (Caelen is mute and Ilse
## speaks for him). The Hesk record (hesk_recorded / hesk_home) is respected:
## the Gillwrights only name the Hesk child when the record is public.
##
## Contract: build(game, root, st), step(game, st, delta), interact(game, use)
## -> String, guide(st) -> {text, target}. State is JSON-safe and read with
## defaults; runtime refs live in level_root meta &"cathedral_quarter".

const More := preload("res://scripts/chapters/more_to_say.gd")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Dressing = preload("res://scripts/chapters/cathedral_dressing.gd")
const Foliage = preload("res://scripts/foliage.gd")
const Iron = preload("res://scripts/chapters/iron_dressing.gd")
const Slit = preload("res://scripts/chapters/cathedral_slit.gd")

const CHAPTER := "ch11_cathedral"
const META_KEY := &"cathedral_quarter"

const X_MIN := 17.0
const X_MAX := 61.0
const Z_MIN := -17.0
const Z_MAX := 17.0
const ROOF_Y := Dressing.QUARTER_ROOF
const WALL_H := ROOF_Y
const WALK_Y := 3.0
const GANTRY_Y := 6.5

const ENTRY := Vector3(18.5, 0, 0)
const BRAZIER := Vector3(24, 0, 0)
const BOARD := Vector3(20, 0, -6.5)
const BOARD_USE := Vector3(20, 0, -8.0)
const CRATE := Vector3(23.75, 0, 13.0)
const CRATE_USE := Vector3(23.75, 0, 11.8)
const CRATE_MOVED := Vector3(25.9, 0, 12.0)
const RHYME := Vector3(44, 0, -2.4)
const RHYME_USE := Vector3(44, 0, -3.8)
const BELL := Vector3(44, 0, 0)
const BELL_USE := Vector3(44, 0, 1.7)
const GILLS := [Vector3(34, 0, -15.4), Vector3(40, 0, -15.4), Vector3(46, 0, -15.4)]
const YSABEL := Vector3(43, 0, 4.5)
const YSABEL_USE := Vector3(43, 0, 3.0)
const DOOR := Vector3(48, 0, 0)
const DOOR_USE := Vector3(47.1, 0, 0)
const LEVER := Vector3(54, 0, -2)
const LEVER_USE := Vector3(54, 0, -3.4)
const FENN := Vector3(57, 0, 2)
const FENN_USE := Vector3(56.1, 0, 2)
const SLATE := Vector3(52, 0, 3.9)
const SLATE_USE := Vector3(52, 0, 2.7)
const CHILD := Vector3(57.6, 0, 3.2)
const STAIR_FOOT := Vector3(19, 0, -12)
const STAIR_TOP := Vector3(24, WALK_Y, -14)
const STAIR2_FOOT := Vector3(30, WALK_Y, -14)
const STAIR2_TOP := Vector3(34, GANTRY_Y, -14)
const HATCH := Vector3(55, GANTRY_Y, -12.0)
const HATCH_USE := Vector3(55, GANTRY_Y, -12.7)
const SCUTTLE := Vector3(49.5, 0, 12.0)
const NICHE_GAP := Vector3(22.6, 0, 13.2)
const NICHE_RELIC := Vector3(24.5, 0, 15.3)
const NICHE_RELIC_USE := Vector3(24.5, 0, 14.4)
const DUCT_MOUTH := Vector3(49.4, 0, 15.4)
const OUT_WEST := Vector3(17.0, 0, 0)

const REACH := 1.35
const TIDE_CHORD := [1, 0, 1]

const SEA_COL := Color("2f8fa3")
const KELP_COL := Color("3f7d5a")
const CORAL_COL := Color("d96a5f")
const SALT_COL := Color("e8f4f2")
const LAMP_COL := Color("ffd27a")
const GLASS_COL := Color("a8e6f0")
const NEON_TEAL := Color("4ff0e8")
const FENN_COL := Color("ffc98a")
const YSABEL_COL := Color("bff3ff")
const IDRIS_COL := Color("ffd7e0")
const SERA_COL := Color("70d7df")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"quarter_seen": false,
		"quarter_clue": false,
		"quarter_gills": [0, 0, 0],
		"quarter_bell_rung": 0,
		"quarter_crate": false,
		"quarter_secret": false,
		"quarter_hatch_open": false,
		"quarter_lever": false,
		"quarter_door_open": false,
		"quarter_asked": false,
		"quarter_done": false,
		"quarter_choice": "",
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
	holder.name = "GillwrightsQuarter"
	root.add_child(holder)
	var rt := {
		"holder": holder,
		"time": 0.0,
		"said": [],
		"doors": {},
		"lamps": [],
		"neon": [],
		"gills": [],
		"bell_swing": 0.0,
		"mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	var m: Dictionary = rt.mats
	_build_shell(holder, m, rt)
	_build_plaza(holder, m, rt)
	_build_houses(holder, m, rt)
	_build_walkways(holder, m, rt)
	_build_lockhouse(holder, m, rt)
	_build_niche_and_duct(holder, m, rt)
	_build_people(holder, m, rt)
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
	if not bool(st.quarter_seen) and _inside(_player_pos(game)):
		_arrive(game, st, rt)
	rt.bell_swing = maxf(0.0, float(rt.bell_swing) - dt)
	_animate(st, rt, dt)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or not is_instance_valid(game.player):
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	var p := _player_pos(game)
	if _near(p, BOARD_USE):
		if use:
			_read_board(game, st, rt)
		return "[ E ] READ THE QUARTER NOTICE"
	if _near(p, CRATE_USE):
		return _crate_prompt(game, st, rt, use)
	if _near(p, NICHE_RELIC_USE):
		return _relic_prompt(game, st, rt, use)
	if _near(p, RHYME_USE):
		if use:
			_read_rhyme(game, st, rt)
		return "[ E ] READ THE TIDE RHYME"
	for i in GILLS.size():
		if _near(p, GILLS[i] + Vector3(0, 0, 0.6)):
			return _gill_prompt(game, st, rt, i, use)
	if _near(p, BELL_USE):
		return _bell_prompt(game, st, rt, use)
	if _near(p, YSABEL_USE):
		return _ysabel_prompt(game, st, rt, use)
	if _near(p, DOOR_USE):
		return _door_prompt(game, st, rt, use)
	if _near(p, LEVER_USE):
		return _lever_prompt(game, st, rt, use)
	if _near(p, FENN_USE):
		return _fenn_prompt(game, st, rt, use)
	if _near(p, SLATE_USE):
		return _slate_prompt(game, st, rt, use)
	if _near(p, HATCH_USE):
		return _hatch_prompt(game, st, rt, use)
	return ""


static func guide(st: Dictionary) -> Dictionary:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k]
	if bool(st.get("quarter_done", false)):
		return {"text": "CONSENT GIVEN  •  RETURN TO THE CROSSING", "target": OUT_WEST}
	if bool(st.get("quarter_door_open", false)):
		return {"text": "SPEAK WITH FENN GILLWRIGHT", "target": FENN_USE}
	if bool(st.get("quarter_hatch_open", false)):
		return {"text": "PULL THE RELEASE LEVER", "target": LEVER_USE}
	if bool(st.get("quarter_clue", false)):
		return {"text": "TUNE THE GILLS  •  STRIKE THE TIDE BELL", "target": BELL_USE}
	return {"text": "READ THE TIDE RHYME  •  SET THE GILLS", "target": RHYME_USE}


static func runtime(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


# =============================================================================
# State & small helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k]
	var gills: Variant = st.get("quarter_gills")
	if not (gills is Array) or (gills as Array).size() != 3:
		st.quarter_gills = [0, 0, 0]
	else:
		for i in 3:
			st.quarter_gills[i] = clampi(int(st.quarter_gills[i]), 0, 1)
	if not ["", "spoken", "written"].has(str(st.quarter_choice)):
		st.quarter_choice = ""
	st.quarter_bell_rung = maxi(0, int(st.quarter_bell_rung))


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


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.0


static func _in(r: Rect2, p: Vector3) -> bool:
	return r.has_point(Vector2(p.x, p.z))


static func _level(game, id: String) -> Dictionary:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get(id) is Dictionary:
		return (states as Dictionary)[id]
	return {}


static func _heart(game) -> String:
	return str(_level(game, "ch5_orchard").get("heart_choice", ""))


static func _hesk(game) -> String:
	var flags: Variant = game.get("story_flags")
	if flags is Array:
		if (flags as Array).has("hesk_recorded"):
			return "public"
		if (flags as Array).has("hesk_home"):
			return "private"
	return ""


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


# =============================================================================
# Arrival, board, rhyme
# =============================================================================

static func _arrive(game, st: Dictionary, rt: Dictionary) -> void:
	st.quarter_seen = true
	var body := "The east of the crossing opens onto the Gillwrights' Quarter, a street that never drowned because somebody kept mending it. Laundry sags between lampposts, coral grows in the gutters, and overhead the glass roof looks straight up into the sea, blue-green and patient."
	if _hesk(game) == "public":
		body += " A Kiln family passed through once — the Hesks — and little Pip's name is still chalked on the well by the children."
	elif _hesk(game) == "private":
		body += " A family from the Kiln passed through once. They kept the little one's name to themselves, and the quarter kept it for them."
	game._story_event("quarter_arrival", "THE GILLWRIGHTS' QUARTER", body, "THE GILLWRIGHTS' QUARTER  •  EAST")
	_caelen(game, rt, "Gills are just locks that breathe. I built worse. Let's see who's still here.",
		"He taps the brass of the first gill with a knuckle, then signs toward the lockhouse. ...Someone's trapped.")


static func _read_board(game, st: Dictionary, rt: Dictionary) -> void:
	if game.story_flags.has("quarter_board"):
		game._message("QUARTER NOTICE  •  'THE TIDE RHYME KEEPS THE LOCK'", 3.0)
		return
	game._sound("page", 1.0, -17.0)
	game._story_event("quarter_board", "QUARTER NOTICE",
		"House of Gillwright: masters of the tide-gills. 'We keep the quarter breathing. Ask at the lockhouse, but mind the pressure door — it dropped last spring tide and hasn't been the same since.' Below, a child's hand has written: come quick.",
		"THE PRESSURE DOOR DROPPED  •  THE FAMILY IS INSIDE")


static func _read_rhyme(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.quarter_clue):
		game._message("THE TIDE RHYME  •  TWO DRINK, ONE SLEEPS", 3.0)
		return
	st.quarter_clue = true
	game._sound("page", 1.0, -17.0)
	game._story_event("quarter_rhyme", "THE TIDE RHYME",
		"Painted on the lockhouse wall beside the Tide Bell: 'WHEN THE TIDE IS FULL / THE ENDS DRINK DEEP / THE MIDDLE GILL / IS BID TO SLEEP.' The three gill levers stand in a row on the north wall.",
		"TIDE RHYME  •  OPEN THE TWO OUTER GILLS, LEAVE THE MIDDLE SHUT")


# =============================================================================
# Gill valves, the Tide Bell, the pressure door
# =============================================================================

static func _gill_prompt(game, st: Dictionary, rt: Dictionary, i: int, use: bool) -> String:
	var gills: Array = st.quarter_gills
	var open := int(gills[i]) == 1
	if use:
		gills[i] = 1 if not open else 0
		st.quarter_gills = gills
		game._sound_at("lever", GILLS[i] + Vector3.UP, 0.8)
		game._message("GILL %d  •  %s" % [i + 1, "OPEN  •  THE TIDE DRINKS" if gills[i] else "SHUT  •  THE TIDE HOLDS"], 2.4)
		_sync(st, rt)
	return "[ E ] GILL %d  •  %s" % [i + 1, "OPEN" if open else "SHUT"]


static func _bell_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if not use:
		return "[ E ] STRIKE THE TIDE BELL"
	st.quarter_bell_rung = int(st.quarter_bell_rung) + 1
	rt.bell_swing = 1.2
	game._sound_at("bell", BELL + Vector3(0, 1.8, 0), 0.9)
	var gills: Array = st.quarter_gills
	if int(gills[0]) == TIDE_CHORD[0] and int(gills[1]) == TIDE_CHORD[1] and int(gills[2]) == TIDE_CHORD[2]:
		_free_family(game, st, rt)
		return "THE BELL RINGS TRUE  •  THE PRESSURE DOOR BREATHES OPEN"
	if int(gills[0]) == 0 and int(gills[1]) == 0 and int(gills[2]) == 0:
		game._message("THE BELL IS SILENT  •  NO WATER MOVES", 3.0)
	elif int(st.quarter_bell_rung) >= 2 and bool(st.quarter_clue):
		game._message("THE BELL RINGS FLAT  •  TWO GILLS MUST DRINK", 3.4)
	else:
		game._message("THE BELL RINGS FLAT  •  THE TIDE DOES NOT BREATHE", 3.4)
	return "THE BELL RINGS FLAT  •  TRY THE RHYME"


static func _free_family(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.quarter_door_open):
		return
	st.quarter_door_open = true
	_sync(st, rt)
	game._sound_at("iron_release", DOOR + Vector3(0, 2, 0), 1.1)
	game._story_event("quarter_rescued", "THE DOOR BREATHES",
		"The pressure equalised with a long sigh and the door slid up into the wall. The Gillwrights came blinking out into their own street: Fenn steadying himself on the frame, Ysabel already calling to the neighbours, the child held up to the glass light.",
		"THE FAMILY IS FREE  •  SPEAK WITH FENN")
	game._message("THE GILLWRIGHTS ARE FREE", 3.0)


static func _door_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.quarter_door_open):
		return ""
	if not bool(st.quarter_lever) and Slit.is_slit_open(st):
		return Slit.listen_at_slit(game, st, rt, use)
	if use:
		if bool(st.quarter_lever):
			_free_family(game, st, rt)
			return "THE PRESSURE DOOR BREATHES OPEN"
		if not bool(st.get("quarter_door_tried", false)):
			st.quarter_door_tried = true
			_say(game, rt, "YSABEL GILLWRIGHT", "The pressure door won't answer from this side. The gills are out of tune, or the release lever's gone stiff inside.", 4.4, YSABEL_COL)
		else:
			More.say(game, st, "fenn_door", "FENN GILLWRIGHT — MUFFLED", FENN_COL, [
				"Is someone there? The door's dropped again. Tune the gills or come through the roof — I'm not leaving my family in here.",
				"Idris says one of your boots is louder. He's been listening to you go up and down out there.",
			])
		return "THE DOOR WON'T BUDGE"
	return "[ E ] LISTEN AT THE PRESSURE DOOR"


static func _lever_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if not bool(st.quarter_door_open) and not bool(st.quarter_lever):
		if use:
			st.quarter_lever = true
			game._sound_at("lever", LEVER + Vector3.UP, 1.0)
			_free_family(game, st, rt)
			game._message("THE RELEASE LEVER THROWS  •  THE DOOR OPENS", 3.0)
		return "[ E ] PULL THE RELEASE LEVER"
	if not bool(st.quarter_door_open):
		return "[ E ] PULL THE RELEASE LEVER"
	return ""


# =============================================================================
# Consent & the choice
# =============================================================================

static func _fenn_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.quarter_done):
		if use:
			if not Slit.fenn_repeat_line(game, st, rt):
				More.say(game, st, "fenn", "FENN GILLWRIGHT", FENN_COL, [
					"Go. The cathedral's been waiting seven years for a bell-wright. It can wait out your silence.",
					"I've wedged our door open. I don't trust it, and I'm the one who mends it.",
				])
		return "[ E ] SPEAK WITH FENN"
	if not bool(st.quarter_door_open):
		if use:
			# Whoever stands here came down through the roof.
			More.say(game, st, "fenn_shut", "FENN GILLWRIGHT", FENN_COL, [
				"You came in by the salt garden. Idris heard you before I did. The release lever's on the wall there, and it's stiff.",
				"Put your shoulder to the lever. I've tried. Mine's not what it was.",
			])
		return "[ E ] SPEAK WITH FENN"
	if not bool(st.quarter_asked):
		if use:
			st.quarter_asked = true
			Slit.fenn_slit_reaction(game, st, rt)
			_say(game, rt, "FENN GILLWRIGHT", "You opened my door, so I'll open yours. The cathedral's lock is a tide-bell, and it only answers to a name — Loras, my father, who drowned tuning it.", 5.4, FENN_COL)
			_say(game, rt, "FENN GILLWRIGHT", "I can speak the name and wake the drowned choir. Or I can write it, and you can strike it yourself. "
				+ ("I saw you don't speak. Neither did my father, at the end." if _heart(game) == "caelen" else "My father had no voice left, at the end. He wrote everything."), 5.4, FENN_COL)
			_caelen(game, rt, "A name you can hold. I know what those weigh.",
				"He's already looking at the slate. He taps Fenn's hand once — write it.")
		return "[ E ] SPEAK WITH FENN"
	if use:
		_consent(game, st, rt, "spoken")
		return "THE NAME IS SPOKEN  •  THE CHOIR WAKES"
	return "[ E ] ASK FENN TO SPEAK THE NAME"


static func _slate_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.quarter_done):
		if str(st.quarter_choice) == "written":
			return "THE SLATE IS BLANK  •  THE NAME IS YOURS NOW"
		return "A CLEAN SLATE ON THE WORKBENCH"
	if not bool(st.quarter_asked):
		if use:
			_say(game, rt, "FENN GILLWRIGHT", "That slate's for names we don't say aloud. It's been clean a long while.", 4.0, FENN_COL)
		return "[ E ] LOOK AT THE NAME SLATE"
	if use:
		_consent(game, st, rt, "written")
		return "THE NAME IS WRITTEN  •  STRIKE IN SILENCE"
	return "[ E ] TAKE THE NAME ON THE SLATE"


static func _consent(game, st: Dictionary, rt: Dictionary, choice: String) -> void:
	if bool(st.quarter_done):
		return
	st.quarter_done = true
	st.quarter_choice = choice
	Slit.ensure_state(st)
	_sync(st, rt)
	game._sound_at("bell", BELL + Vector3(0, 1.8, 0), 1.3)
	game._sound_at("iron_release", DOOR + Vector3(0, 2, 0), 0.9)
	var body := ""
	if choice == "spoken":
		body = "Fenn said his father's name aloud — Loras — and the Tide Bell answered from the quarter wall until every gill rang with it. Far below, in the drowned nave, something lifted its head. The cathedral knows we're coming."
		body += " The Gillwrights' consent is given, and paid for with the one thing they had kept out of the water."
		_caelen(game, rt, "He spent his silence so I could keep mine. Let's make it worth a name.",
			"He watches Fenn's mouth shape the name, and something in the bell answers before the sound is done.")
	else:
		body = "Fenn wrote the name on a clean slate and turned it over so only I could read it. I struck the Tide Bell without a voice. It rang once, soft, and the flood-lock turned over in the dark. Nothing answered. Not even the drowned."
		body += " The name stays unwitnessed, as the family has kept it for a generation."
		_caelen(game, rt, "No one heard. That's the point of writing things down.",
			"He holds the slate up to the bell. The bell rings, and the silence afterwards is the same silence he carries.")
	if bool(st.quarter_secret):
		body += " I carried the bell-tuner's name out of the niche under the wall, so Loras isn't the only one the lock remembers."
	game._story_event("quarter_consent", "THE DROWNED NAME", body, "CONSENT GIVEN  •  THE CATHEDRAL AWAITS")
	game._message("THE GILLWRIGHTS GRANT CONSENT  •  RETURN TO THE CROSSING", 4.5)
	Slit.fenn_consent_works_hint(game, st, rt)


# =============================================================================
# Ysabel, the crate, the secret niche, the hatch
# =============================================================================

static func _ysabel_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.quarter_door_open) and not bool(st.quarter_done):
		if use:
			_say(game, rt, "YSABEL GILLWRIGHT", "He's by the workbench. Don't let him talk you out of resting first.", 3.8, YSABEL_COL)
		return "[ E ] SPEAK WITH YSABEL"
	if bool(st.quarter_done):
		if use:
			More.say(game, st, "ysabel_after", "YSABEL GILLWRIGHT", YSABEL_COL, [
				"You gave us back our street. Whatever's down there, you won't face it as a stranger.",
				"Idris wants to know if you do other doors. I said you do nothing else.",
			])
		return "[ E ] SPEAK WITH YSABEL"
	# Every second time she only waits. The way in is told again after that.
	if use and int(st.get("more_ysabel", 0)) % 2 == 1:
		More.say(game, st, "ysabel", "YSABEL GILLWRIGHT", YSABEL_COL, ["", "I passed the bread in before it dropped. Half a loaf. Fenn will say he isn't hungry."])
	elif use:
		st.more_ysabel = int(st.get("more_ysabel", 0)) + 1
		_say(game, rt, "YSABEL GILLWRIGHT", "The pressure door dropped last spring tide. Fenn and Idris are inside. Tune the three gills to the tide rhyme and strike the bell — or find another way in. I'd crawl the breath duct, if I could still fit.", 5.6, YSABEL_COL)
		if bool(st.quarter_clue):
			_say(game, rt, "YSABEL GILLWRIGHT", "The rhyme's on the lockhouse wall. Two of the gills drink, the middle one sleeps.", 4.0, YSABEL_COL)
		_caelen(game, rt, "A family behind a lock. I know how this ends if we don't open it.",
			"He's already counting the gills on the north wall, signing two open, one shut.")
		Slit.ysabel_slit_note(game, st, rt)
	return "[ E ] SPEAK WITH YSABEL GILLWRIGHT"


static func _crate_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.quarter_crate):
		return ""
	if use:
		st.quarter_crate = true
		game._sound_at("push", CRATE + Vector3.UP, 0.9)
		game._message("THE SALT CRATE SLIDES  •  A LOW GAP BEHIND IT", 3.0)
		var crate: Variant = rt.get("crate")
		if crate is Node3D and is_instance_valid(crate):
			var tw := (crate as Node3D).create_tween()
			tw.tween_property(crate, "position", CRATE_MOVED, 0.7)
		_sync(st, rt)
	return "[ E ] SHIFT THE SALT CRATE"


static func _relic_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.quarter_secret):
		if use:
			game._sound("pickup", 1.1)
			game._message("THE BELL-TUNER'S NICHE  •  THE NAME'S SAFE", 3.0)
		return "[ E ] SET THE NICHE TO RIGHTS"
	if use:
		st.quarter_secret = true
		game._sound_at("pickup", NICHE_RELIC_USE + Vector3.UP, 1.2)
		_sync(st, rt)
		game._story_event("quarter_secret", "THE BELL-TUNER'S NICHE",
			"A crawlspace behind the salt store, dry as a shell. A drowned bell-tuner's kit hangs on a peg: tuning forks, waxed thread, and a name carved under a little brass bell — the one they never cut into the public roll. Someone in this quarter has been keeping names out of the water for a long time.",
			"SECRET  •  THE BELL-TUNER'S NICHE")
		_caelen(game, rt, "A name kept out of the roll. That's a kind of lock too, and it's held all this time.",
			"He turns the little bell over in his hands and sets it down without ringing it.")
	return "[ E ] SEARCH THE BELL-TUNER'S NICHE"


static func _hatch_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.quarter_hatch_open):
		return "THE SALT-GARDEN HATCH IS OPEN  •  DROP INTO THE LOCKHOUSE"
	if use:
		st.quarter_hatch_open = true
		_sync(st, rt)
		game._sound_at("door_groan", HATCH + Vector3.UP, 1.0)
		game._message("THE HATCH OPENS  •  SALT AND KELP BELOW", 2.6)
	return "[ E ] OPEN THE SALT-GARDEN HATCH"


# =============================================================================
# Sync & animation
# =============================================================================

static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var doors: Dictionary = rt.doors
	for id: String in doors:
		var d: Dictionary = doors[id]
		var open := bool(st.get("quarter_%s_open" % id, false))
		var leaf: Variant = d.get("leaf")
		if leaf is CollisionObject3D and is_instance_valid(leaf):
			(leaf as CollisionObject3D).collision_layer = 0 if open else L.LAYER_WORLD
		d.target = 1.0 if open else 0.0
	var gills: Array = rt.gills
	var state_gills: Array = st.quarter_gills
	for i in gills.size():
		var g: Dictionary = gills[i]
		var arm: Variant = g.get("arm")
		if arm is Node3D and is_instance_valid(arm):
			(arm as Node3D).rotation.x = -0.55 if int(state_gills[i]) else 0.35
		var lamp: Variant = g.get("lamp")
		if lamp is Node3D and is_instance_valid(lamp):
			(lamp as Node3D).visible = int(state_gills[i]) == 1
	var seal: Variant = rt.get("niche_seal")
	if seal is CollisionObject3D and is_instance_valid(seal):
		(seal as CollisionObject3D).collision_layer = 0 if bool(st.quarter_crate) else L.LAYER_WORLD
		(seal as CollisionObject3D).visible = not bool(st.quarter_crate)
	var hatch_plate: Variant = rt.get("hatch_plate")
	if hatch_plate is CollisionObject3D and is_instance_valid(hatch_plate):
		(hatch_plate as CollisionObject3D).collision_layer = 0 if bool(st.quarter_hatch_open) else L.LAYER_WORLD
		(hatch_plate as CollisionObject3D).visible = not bool(st.quarter_hatch_open)
	var crate: Variant = rt.get("crate")
	if crate is Node3D and is_instance_valid(crate):
		(crate as Node3D).position = CRATE_MOVED if bool(st.quarter_crate) else CRATE


static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var t := float(rt.time)
	var m: Dictionary = rt.mats
	for person: Node3D in [rt.ysabel, rt.fenn]:
		var head: Node3D = person.get_meta("head")
		head.rotation.y = .24 * sin(t * .67 + person.position.x)
		head.rotation.x = .06 * sin(t * 1.64)
	var doors: Dictionary = rt.doors
	for id: String in doors:
		var d: Dictionary = doors[id]
		var k := move_toward(float(d.k), float(d.target), dt * 1.6) if dt > 0.0 else float(d.target)
		d.k = k
		var node: Node3D = d.node
		if not is_instance_valid(node):
			continue
		node.position = (d.rest as Vector3) + (d.slide as Vector3) * k
	var bell: Variant = rt.get("bell")
	if bell is Node3D and is_instance_valid(bell):
		(bell as Node3D).rotation.z = sin(t * 3.0) * 0.02 + sin(float(rt.bell_swing) * TAU) * 0.14 * float(rt.bell_swing)
	for lamp: Variant in rt.lamps:
		if not (lamp is OmniLight3D) or not is_instance_valid(lamp):
			continue
		var l := lamp as OmniLight3D
		var base := float(l.get_meta("base", 1.0))
		l.light_energy = base * (0.9 + 0.1 * sin(t * 7.0 + l.position.x * 2.0))


# =============================================================================
# Geometry: shell, plaza, houses, walkways, lockhouse, niche + duct, people
# =============================================================================

static func _mat(color: Color, glow := 0.0, alpha := 1.0, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(color, alpha)
	mm.roughness = rough
	mm.metallic = metal
	if glow > 0.0:
		mm.emission_enabled = true
		mm.emission = color
		mm.emission_energy_multiplier = glow
	if alpha < 1.0:
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mm


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats
	return {
		"stone": gm.get("stone", _mat(Color("c8cecb"))),
		"dark": gm.get("dark", _mat(Color("485457"))),
		"timber": gm.get("timber", _mat(Color("7a5a40"))),
		"iron": gm.get("iron", _mat(Color("3b454e"))),
		"brass": gm.get("brass", _mat(Color("c99858"))),
		"copper": gm.get("copper", _mat(Color("529e8a"))),
		"basalt": gm.get("basalt", _mat(Color("66595d"))),
		"wet": Dressing.seabed(gm.floor, "7f9296", 0.3),
		"weed": Dressing.weed_material("2f7d52"),
		"reef": Dressing.weed_material("c4584c"),
		"linen": Iron.weave(1, Vector2.ONE, "93a19a", "6f8580", "b7b89f"),
		"glass": _mat(GLASS_COL, 0.2, 0.24, 0.2, 0.05),
		"sea": _mat(SEA_COL, 0.1, 0.42, 0.0, 0.1),
		"kelp": _mat(KELP_COL),
		"coral": _mat(CORAL_COL),
		"salt": _mat(SALT_COL),
		"lamp": _mat(LAMP_COL, 3.0),
		"teal": _mat(NEON_TEAL, 3.2),
		"plaster": _mat(Color("cfe0dc"), 0.0, 1.0, 0.0, 0.6),
		"skin": _mat(Color("c49a7c")),
		"coat_blue": _mat(Color("3a5a6e")),
		"coat_green": _mat(Color("4a6b4f")),
		"coat_grey": _mat(Color("5a5f66")),
		"coat_brown": _mat(Color("6e4a33")),
		"coat_rust": _mat(Color("7a4a33")),
	}


static func _sphere(parent: Node3D, node_name: String, pos: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 56) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = 0.005
	l.modulate = color
	l.outline_size = 8
	l.outline_modulate = Color(color.darkened(0.7), 0.8)
	parent.add_child(l)
	return l


static func _omni(parent: Node3D, rt: Dictionary, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.set_meta("base", energy)
	parent.add_child(l)
	(rt.lamps as Array).append(l)
	return l


static func _figure(parent: Node3D, node_name: String, pos: Vector3, yaw: float, coat: Material, skin: Material, child_scale := 1.0) -> Node3D:
	var f := Node3D.new()
	f.name = node_name
	f.position = pos
	f.rotation.y = yaw
	f.scale = Vector3.ONE * child_scale
	parent.add_child(f)
	var leather := _mat(Color("372622"))
	var bronze := _mat(Color("cb9249"), 0., 1., .6)
	var scarf := _mat(Color("c39659") if node_name in ["ysabel","old_salt","idris"] else Color("285257"))
	var hair := _mat(Color("857c69") if node_name == "old_salt" else Color("322729"))
	# Split oilskin coat, sea boots and a brass throat clasp.
	for side: float in [-1.,1.]:
		var x := side * .115
		L.cylinder(f,"trouser",Vector3(x,.50,0),.095,.55,coat,false,8)
		L.cylinder(f,"boot",Vector3(x,.25,0),.10,.39,leather,false,8)
		_sphere(f,"toe",Vector3(x,.09,.04),.1,leather).scale = Vector3(1,.88,1.55)
	_sphere(f,"coat",Vector3(0,.88,0),.27,coat).scale = Vector3(1,1.36,.73)
	_sphere(f,"chest",Vector3(0,1.28,0),.28,coat).scale = Vector3(1,1.26,.68)
	L.cylinder(f,"belt",Vector3(0,1.08,0),.26,.09,leather,false,12).scale.z = .74
	L.box(f,"buckle",Vector3(0,1.08,.196),Vector3(.112,.071,.035),bronze,false)
	for side: float in [-1.,1.]:
		var x := side * .27
		_sphere(f,"sleeve",Vector3(x,1.32,0),.112,coat).scale.y = 1.93
		var sleeve := L.cylinder(f,"forearm",Vector3(x,1.11,.119),.085,.32,coat,false,8)
		sleeve.rotation.x = -.85
		_sphere(f,"glove",Vector3(x,1,.246),.084,leather)
	_sphere(f,"collar",Vector3(0,1.54,0),.2,scarf).scale.y = .53
	_sphere(f,"clasp",Vector3(0,1.51,.191),.038,bronze)
	var head := Node3D.new()
	f.add_child(head)
	head.position.y = 1.734
	f.set_meta("head",head)
	_sphere(head,"face",Vector3.ZERO,.149,skin).scale = Vector3(.88,1.2,1.)
	_sphere(head,"hair",Vector3(0,.04,-.05),.152,hair).scale.y = 1.19
	_sphere(head,"nose",Vector3(0,-.035,.144),.026,skin).scale.y = 1.56
	for x: float in [-.057,.057]:
		_sphere(head,"eye",Vector3(x,.003,.135),.014,leather)
	L.cylinder(head,"cap_band",Vector3(0,.088,0),.167,.08,scarf,false,12)
	_sphere(head,"cap",Vector3(0,.147,-.039),.17,coat).scale.y = .68
	if node_name in ["fenn","old_salt"]:
		_sphere(head,"beard",Vector3(0,-.121,.046),.122,hair).scale.y = 1.16
	preload("res://scripts/cast.gd").swap(f, node_name, 1.9)
	return f


static func _wall_x(parent: Node3D, mat: Material, z: float, x0: float, x1: float, gaps: Array = [], h := WALL_H, head := 2.6) -> void:
	var cuts: Array = [x0]
	for g: Array in gaps:
		cuts.append(float(g[0]))
		cuts.append(float(g[1]))
	cuts.append(x1)
	for i in range(0, cuts.size(), 2):
		var a := float(cuts[i])
		var b := float(cuts[i + 1])
		if b - a > 0.01:
			L.box(parent, "wall", Vector3((a + b) * 0.5, h * 0.5, z), Vector3(b - a, h, 0.4), mat)
	for g: Array in gaps:
		var a := float(g[0])
		var b := float(g[1])
		if h > head:
			L.box(parent, "lintel", Vector3((a + b) * 0.5, (head + h) * 0.5, z), Vector3(b - a, h - head, 0.4), mat)


static func _wall_z(parent: Node3D, mat: Material, x: float, z0: float, z1: float, gaps: Array = [], h := WALL_H, head := 2.6) -> void:
	var cuts: Array = [z0]
	for g: Array in gaps:
		cuts.append(float(g[0]))
		cuts.append(float(g[1]))
	cuts.append(z1)
	for i in range(0, cuts.size(), 2):
		var a := float(cuts[i])
		var b := float(cuts[i + 1])
		if b - a > 0.01:
			L.box(parent, "wall", Vector3(x, h * 0.5, (a + b) * 0.5), Vector3(0.4, h, b - a), mat)
	for g: Array in gaps:
		var a := float(g[0])
		var b := float(g[1])
		if h > head:
			L.box(parent, "lintel", Vector3(x, (head + h) * 0.5, (a + b) * 0.5), Vector3(0.4, h - head, b - a), mat)


static func _slider(parent: Node3D, rt: Dictionary, id: String, pos: Vector3, size: Vector3, slide: Vector3, mat: Material) -> Node3D:
	var holder := Node3D.new()
	holder.name = "slider_" + id
	holder.position = pos
	parent.add_child(holder)
	var leaf := L.box(holder, "leaf_" + id, Vector3.ZERO, size, mat)
	(rt.doors as Dictionary)[id] = {"node": holder, "leaf": leaf, "kind": "slide", "rest": pos, "slide": slide, "k": 0.0, "target": 0.0}
	return holder


static func _build_shell(parent: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Floor (this district owns its own ground).
	L.slab(parent, "quarter_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, Z_MAX - Z_MIN), 0.0, m.wet, 0.7)
	# Perimeter walls. West keeps the opening to the parent's crossing (z -3.5..3.5).
	_wall_z(parent, m.stone, X_MIN, Z_MIN, -3.5, [])
	_wall_z(parent, m.stone, X_MIN, 3.5, Z_MAX, [])
	_wall_z(parent, m.stone, X_MAX, Z_MIN, Z_MAX, [])
	_wall_x(parent, m.stone, Z_MIN, X_MIN, X_MAX, [])
	_wall_x(parent, m.stone, Z_MAX, X_MIN, X_MAX, [])
	# Glass roof, looking up into the sea.
	L.box(parent, "glass_roof", Vector3((X_MIN + X_MAX) * 0.5, ROOF_Y, 0), Vector3(X_MAX - X_MIN, 0.2, Z_MAX - Z_MIN), m.glass, true)
	# The sea above (visual only).
	L.box(parent, "sea_over", Vector3((X_MIN + X_MAX) * 0.5, ROOF_Y + 4.0, 0), Vector3(X_MAX - X_MIN, 8.0, Z_MAX - Z_MIN), m.sea, false)
	# East sea-glass: a tall window in the east wall so the cathedral reads far off.
	L.box(parent, "sea_window", Vector3(X_MAX, 3.2, 0), Vector3(0.3, 6.4, 12), m.glass, false)
	for side in [-1, 1]:
		L.box(parent, "sea_mullion", Vector3(X_MAX, 3.2, side * 4.0), Vector3(0.4, 6.4, 0.3), m.brass, false)


static func _build_plaza(parent: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Brazier.
	L.cylinder(parent, "brazier_bowl", BRAZIER + Vector3(0, 0.7, 0), 0.7, 0.5, m.iron, true, 10)
	L.cylinder(parent, "brazier_coal", BRAZIER + Vector3(0, 0.87, 0), 0.5, 0.2, m.coral, false, 10)
	_omni(parent, rt, BRAZIER + Vector3(0, 1.6, 0), LAMP_COL, 2.4, 8.0)
	# Notice board.
	L.box(parent, "board_post", BOARD + Vector3(0, 0.5, 0), Vector3(0.1, 1.0, 0.1), m.timber, false)
	L.box(parent, "board_face", BOARD + Vector3(0, 1.15, 0), Vector3(1.6, 1.1, 0.08), m.timber, false)
	_label(parent, BOARD + Vector3(0, 1.15, -0.06), PI, "QUARTER NOTICE", LAMP_COL, 30)
	# The salt crate hiding the niche.
	var crate := L.box(parent, "salt_crate", CRATE, Vector3(1.3, 1.2, 1.3), m.timber, true)
	preload("res://scripts/cloth.gd").soft(crate, "salt_mark", Vector3(0, 0.09, 0.72), Vector3(1.05, 0.2, 0.42), m.salt.albedo_color, {"square": 0.35, "lumps": 0.2})
	rt.crate = crate
	# A few coral garden pots.
	for i in 3:
		var cpos := Vector3(27 + i * 1.4, 0, -8.5)
		L.cylinder(parent, "coral_pot", cpos, 0.4, 0.5, m.dark, true, 8)
		var frond := L.cone(parent, "coral_frond", cpos + Vector3(0, 0.6, 0), 0.05, 0.32, 0.7, m.coral, 6)
		Dressing.reshape(frond, Foliage.snag(i), Vector3(1.7, 1.0, 1.7), m.reef)
		(frond.get_child(0) as Node3D).position.y = -0.36
	# Laundry line.
	for x in [26.0, 29.0, 32.0]:
		L.cylinder(parent, "line_post", Vector3(x, 1.3, 6.0), 0.05, 2.6, m.timber, false, 6)
	L.box(parent, "line_rope", Vector3(29, 2.6, 6.0), Vector3(6.4, 0.03, 0.03), m.salt, false)
	for k in 4:
		var cloth := L.box(parent, "line_cloth", Vector3(26.6 + k * 1.6, 2.2, 6.0), Vector3(0.9, 0.9, 0.05), m.plaster, false)
		Dressing.reshape(cloth, Iron.pleats(Vector2(0.95, 0.9 + 0.25 * (k % 2)), 2), Vector3.ONE, m.linen)


static func _build_houses(parent: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Two terraced rows north (z -11..-3) and south (z 3..11), alley z -3..3.
	for row in [-1, 1]:
		var z0 := -11.0 if row < 0 else 3.0
		for i in 3:
			var hx := 31.0 + i * 5.5
			var hz := z0 + 4.0
			var h := Vector3(hx, 2.4, hz)
			L.box(parent, "house_%s%d" % ["n" if row < 0 else "s", i], h, Vector3(4.6, 4.8, 6.4), m.stone if i != 1 else m.basalt, true)
			L.box(parent, "house_roof", h + Vector3(0, 2.9, 0), Vector3(4.9, 0.9, 6.7), m.timber, false)
			# Local +Z faces the alley on both banks.
			var face := Node3D.new()
			parent.add_child(face)
			face.position = Vector3(hx, 0, hz - row * 3.2)
			face.rotation.y = PI if row > 0 else 0.
			for y in [.28, 2.65, 4.55]:
				L.box(face, "course", Vector3(0,y,0), Vector3(4.72,.16,.28),m.timber,false)
				L.box(parent,"end_course",Vector3(hx-2.31,y,hz),Vector3(.15,.16,6.4),m.timber,false)
			for x in [-2.17,-.66,.66,2.17]:
				L.box(face,"upright",Vector3(x,2.4,.05),Vector3(.16,4.8,.24),m.timber,false)
			L.box(face,"house_door",Vector3(0,1.15,.06),Vector3(1.15,2.3,.14),m.timber,false)
			L.box(face,"lintel",Vector3(0,2.35,.15),Vector3(1.58,.14,.48),m.copper,false)
			for y in [.48,1.9]:
				L.box(face,"strap",Vector3(0,y,.14),Vector3(1.12,.08,.04),m.brass,false)
			for x in [-1.4,1.4]:
				for y in [1.54,3.58]:
					L.box(face,"window_frame",Vector3(x,y,.05),Vector3(.94,1.22,.16),m.timber,false)
					L.box(face,"window_glass",Vector3(x,y,.14),Vector3(.76,1.04,.04),m.lamp if y < 2 or i==1 else m.copper,false)
					L.box(face,"mullion",Vector3(x,y,.18),Vector3(.065,1.1,.06),m.iron,false)
					L.box(face,"transom",Vector3(x,y+.16,.18),Vector3(.8,.06,.06),m.iron,false)
			var doorz: float = hz - row * 3.57
			_omni(parent, rt, Vector3(hx, 2.2, doorz), LAMP_COL, 0.8, 4.0)
			# Kelp garden beside each door.
			for plant: Array in [[Vector3(hx + 2.0, 0.5, doorz), 0.95], [Vector3(hx + 2.3, 0.6, doorz + 0.2), 1.2]]:
				var kelp := L.cone(parent, "kelp", plant[0], 0.04, 0.3, 0.9, m.kelp, 5)
				# Rooted weed grows up, so the hanging bunch is stood on its head.
				Dressing.reshape(kelp, Dressing.weed(), Vector3(0.5, -plant[1], 0.5), m.weed)


static func _build_walkways(parent: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# North walkway (y WALK_Y), reached by a stair from the plaza.
	L.slab(parent, "north_walk", Rect2(24, -16, 32, 3.2), WALK_Y, m.timber, 0.25)
	for x in [24.0, 33.0, 42.0, 51.0]:
		L.box(parent, "walk_pier", Vector3(x, WALK_Y * 0.5 - 0.01, -14.4), Vector3(0.4, WALK_Y - 0.02, 0.4), m.iron, true)
	for z in [-16.0, -12.9]:
		L.box(parent, "walk_rail", Vector3(40, WALK_Y + 0.9, z), Vector3(33, 0.1, 0.1), m.iron, false)
	L.staircase(parent, "stair_up", STAIR_FOOT, STAIR_TOP, 2.0, m.stone, m.iron)
	# Roof gantry (y GANTRY_Y), reached from the north walkway, running east to the hatch.
	L.slab(parent, "roof_gantry", Rect2(34, -14.5, 22, 2.4), GANTRY_Y, m.timber, 0.22)
	for x in [34.0, 42.0, 50.0]:
		L.box(parent, "gantry_pier", Vector3(x, (WALK_Y + GANTRY_Y) * 0.5, -13.4), Vector3(0.3, GANTRY_Y - WALK_Y, 0.3), m.iron, true)
	L.box(parent, "gantry_rail", Vector3(45, GANTRY_Y + 0.85, -14.4), Vector3(23, 0.1, 0.1), m.iron, false)
	L.staircase(parent, "stair_up2", STAIR2_FOOT, STAIR2_TOP, 1.8, m.stone, m.iron)


static func _build_lockhouse(parent: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# The Gillwright house + workshop, x 48..61, z -12..12. The west wall holds
	# the pressure door; the north and south walls leave the two side aisles clear.
	_wall_z(parent, m.stone, 48.0, -12.0, -3.0, [])
	_wall_z(parent, m.stone, 48.0, 3.0, 12.0, [])
	_wall_z(parent, m.stone, 61.0, -12.0, 12.0, [])
	_wall_x(parent, m.stone, 12.0, 48.0, 61.0, [[49.0, 50.0]], WALL_H, 2.0)
	# North wall: solid below the gantry, with the salt-garden hatch gap up high.
	L.box(parent, "lh_nwall_low", Vector3(54.5, GANTRY_Y * 0.5, -12.0), Vector3(13.0, GANTRY_Y, 0.4), m.stone, true)
	var rise := WALL_H - GANTRY_Y
	var mid := GANTRY_Y + rise * 0.5
	L.box(parent, "lh_nwall_up_l", Vector3(51.0, mid, -12.0), Vector3(6.0, rise, 0.4), m.stone, true)
	L.box(parent, "lh_nwall_up_r", Vector3(58.5, mid, -12.0), Vector3(5.0, rise, 0.4), m.stone, true)
	var hatch_plate := L.box(parent, "hatch_plate", Vector3(55.0, mid, -12.0), Vector3(2.0, rise, 0.4), m.timber, true)
	rt.hatch_plate = hatch_plate
	# The pressure door (slide-up) across the west gap z -3..3.
	_slider(parent, rt, "door", Vector3(48.0, 2.5, 0), Vector3(0.4, 5.0, 6.0), Vector3(0, -6.0, 0), m.iron)
	L.box(parent, "door_lintel", Vector3(48.0, 5.2, 0), Vector3(0.6, 0.4, 6.4), m.brass, false)
	# Workbench with the name slate.
	L.box(parent, "workbench", Vector3(52, 0.7, 3.6), Vector3(2.6, 0.8, 1.2), m.timber, true)
	L.box(parent, "name_slate", Vector3(52, 1.16, 3.9), Vector3(1.4, 0.05, 1.0), m.dark, false)
	# Interior release lever.
	var lever := L.lever(parent, "release_lever", LEVER, m.iron, m.brass, "RELEASE LEVER — PULL [E]")
	rt.lever = lever
	# Tide Bell on a timber frame, just outside the lockhouse (alley).
	var bell_holder := Node3D.new()
	bell_holder.name = "tide_bell"
	bell_holder.position = BELL
	parent.add_child(bell_holder)
	L.box(bell_holder, "bell_frame_l", Vector3(-0.9, 1.6, 0), Vector3(0.16, 3.2, 0.16), m.timber, false)
	L.box(bell_holder, "bell_frame_r", Vector3(0.9, 1.6, 0), Vector3(0.16, 3.2, 0.16), m.timber, false)
	L.box(bell_holder, "bell_beam", Vector3(0, 3.2, 0), Vector3(2.0, 0.18, 0.18), m.timber, false)
	var bell_body := L.cone(bell_holder, "bell_body", Vector3(0, 1.7, 0), 0.7, 0.3, 1.4, m.brass, 12)
	bell_body.rotation.x = PI
	bell_body.position = Vector3(0, 2.4, 0)
	L.cylinder(bell_holder, "bell_clapper", Vector3(0, 1.7, 0), 0.1, 0.8, m.iron, false, 6)
	rt.bell = bell_holder
	# The tide rhyme plaque beside the bell.
	L.box(parent, "rhyme_plaque", RHYME + Vector3(0, 1.1, 0), Vector3(1.8, 1.3, 0.06), m.brass, false)
	for x: float in [-0.75, 0.75]:
		L.box(parent, "rhyme_leg", RHYME + Vector3(x, 0.23, 0), Vector3(0.08, 0.48, 0.05), m.brass, false)
	_label(parent, RHYME + Vector3(0, 1.1, -0.05), PI, "TIDE RHYME", LAMP_COL, 30)
	_omni(parent, rt, BELL + Vector3(0, 3.4, 0), Color("ffd9a0"), 1.6, 7.0)
	# Three gill levers on the north wall.
	for i in GILLS.size():
		var gpos: Vector3 = GILLS[i]
		var ass := L.lever(parent, "gill_%d" % i, gpos + Vector3(0, 0, 0.6), m.iron, m.brass, "GILL LEVER — PULL [E]")
		var arm: Node3D = ass.get_meta("lever_arm")
		# Keep the brass handle lit even when the telltale is dark.
		L.box(ass, "gill_post", Vector3(0, 1.72, -0.25), Vector3(0.1, 1.24, 0.1), m.brass, false)
		L.box(ass, "gill_socket", Vector3(0, 1.92, -0.16), Vector3(0.31, 0.31, 0.16), m.iron, false)
		var lamp := L.box(ass, "gill_lamp_%d" % i, Vector3(0, 1.92, -0.06), Vector3(0.22, 0.22, 0.06), m.teal, false)
		_omni(parent, rt, ass.position + Vector3(0, 2.0, 0.65), LAMP_COL, 1.25, 3.4)
		rt.gills.append({"ass": ass, "arm": arm, "lamp": lamp})
		var plate := _label(ass, Vector3(0, 2.3, -0.15), 0.0, "GILL %d" % (i + 1), NEON_TEAL, 30)
		Signs.board(plate, 0.0, m, {"mat": m.iron, "glow": true})


static func _build_niche_and_duct(parent: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Secret niche (x 22..26, z 13.5..17, ceiling 2.5), behind the salt crate.
	# Its north wall has a low gap (the entrance) that the crate keeps shut.
	_wall_x(parent, m.stone, 13.5, 22.0, 26.0, [[23.0, 24.5]], 2.5, 2.0)
	_wall_z(parent, m.stone, 22.0, 13.5, 17.0, [], 2.5, 2.5)
	_wall_z(parent, m.stone, 26.0, 13.5, 14.5, [], 2.5, 2.5)
	L.slab(parent, "niche_ceiling", Rect2(22.0, 13.5, 4.0, 3.5), 2.49, m.dark, 0.2)
	# The low gap into the niche, sealed by a thin panel the crate keeps shut.
	var seal := L.box(parent, "niche_seal", Vector3(23.75, 1.0, 13.5), Vector3(1.5, 2.0, 0.3), m.timber, true)
	rt.niche_seal = seal
	# The drowned bell-tuner's kit inside the niche.
	var shelf := Vector3(24.5, 0.78, 16.5)
	L.box(parent, "tuner_shelf", shelf, Vector3(1.75, 0.1, 0.62), m.timber, false)
	for side: float in [-1.0, 1.0]:
		L.box(parent, "shelf_leg", shelf + Vector3(side * 0.76, -0.39, -0.21), Vector3(0.09, 0.78, 0.09), m.timber, false)
		L.cylinder(parent, "tine", shelf + Vector3(-0.3 + side * 0.06, 0.5, 0), 0.022, 0.34, m.brass, false, 8)
	L.box(parent, "fork_base", shelf + Vector3(-0.3, 0.33, 0), Vector3(0.16, 0.05, 0.05), m.brass, false)
	L.cylinder(parent, "tuner_fork", shelf + Vector3(-0.3, 0.19, 0), 0.04, 0.28, m.brass, false, 8)
	L.cone(parent, "tuner_bell", shelf + Vector3(0.3, 0.27, 0), 0.24, 0.1, 0.44, m.brass, 12)
	_omni(parent, rt, NICHE_RELIC + Vector3(0, 1.6, 0), Color("9be8e0"), 1.0, 3.5)
	# Breath duct along the south wall: floor y0, ceiling y2, z 14.5..16.5,
	# from the niche east to the open south aisle, where the scuttle into the
	# lockhouse (low gap in its south wall) waits a few steps north.
	L.slab(parent, "duct_ceiling", Rect2(26.0, 14.5, 21.0, 2.3), 2.2, m.wet, 0.2)
	L.box(parent, "duct_wall", Vector3(36.5, 1.0, 14.5), Vector3(21.0, 2.0, 0.3), m.stone, true)
	var duct := _label(parent, Vector3(24.5, 1.78, 16.75), PI, "BREATH DUCT  •  EAST", Color("9be8e0"), 26)
	Signs.board(duct, PI, m, {"mat": m.iron, "glow": true})


static func _build_people(parent: Node3D, m: Dictionary, rt: Dictionary) -> void:
	rt.ysabel = _figure(parent, "ysabel", YSABEL, PI * 0.35, m.coat_blue, m.skin)
	rt.fenn = _figure(parent, "fenn", FENN, PI, m.coat_brown, m.skin)
	_figure(parent, "idris", CHILD, PI * 0.5, m.coat_rust, m.skin, 0.62)
	# Atmospheric neighbours.
	_figure(parent, "chandler", Vector3(27, 0, -2.0), -PI * 0.5, m.coat_grey, m.skin)
	_figure(parent, "fishwife", Vector3(37, 0, 0.6), PI * 0.5, m.coat_green, m.skin)
	_figure(parent, "old_salt", Vector3(40, WALK_Y, -13.4), -PI * 0.5, m.coat_grey, m.skin)
	_omni(parent, rt, Vector3(27, 2.2, -2.0), LAMP_COL, 0.8, 3.5)
	_omni(parent, rt, Vector3(37, 2.2, 0.6), LAMP_COL, 0.8, 3.5)
