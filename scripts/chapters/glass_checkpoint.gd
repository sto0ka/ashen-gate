extends RefCounted

## CHAPTER IX — THE GLASS PARISH, Lamp Square: the parish papers posts.
##
## After the Mending House (st.clinic_done with st.clinic_choice "copy" or
## "lend") a small parish papers kiosk on the open ground of Lamp Square
## checks papers two ways. It stands at x -26.0..-20.4, z -10.6..-4.2,
## facing west into the square; nothing around it is moved.
##
##   * STAFFED desk (north lane): a clerk who looks at faces, knows Brannoc
##     Tull and keeps the ledger. The desk lamp swings onto your face, the
##     window shutter half closes and her hand goes to the bell.
##       lend: she sees a stranger wearing Brannoc's own worn seal. While
##             you hold still in the lamp she reads the wear, decides he
##             lent it, clamps the seal into the ledger and hands it back
##             scuffed. The gate rolls up. Suspicion was raised and settled.
##       copy: she sees a stranger and a fresh-cut seal beside Brannoc's
##             entry on her page. Suspicion fills. Step back out of the
##             lamp before it fills and she turns to her ledger again;
##             stay and the bell rings and the desk shuts for the night.
##   * UNATTENDED reader (south lane): a brass reader that only reads the
##     seal, prints the name on the ledger and opens its gate.
##       copy: reads BRANNOC TULL and passes at once.
##       lend: reads the genuine seal of record, prints the name and lights
##             the annunciator on the desk. The clerk looks up, sees the
##             stranger's face at the reader and reaches for the bell. Step
##             back and take the staffed desk instead.
##
## Nothing here blocks the chapter, the route to the Crown or the Breach,
## and neither post harms the player: the clerk only rings a bell and shuts
## a post. Passing either lane opens it into the back store and gives
## Brannoc Tull's waiting courier parcel once (health, flasks and mana
## restored) with one journal entry. The posts are simply shut while the
## clinic is unfinished. Sprites, shutters and lamps are physical: every
## sound also has a moving shape and a caption or spoken line.
##
## Later, Brannoc in the ward reacts only to what reached him: his name read
## aloud by the reader (heard through the shop window, and the clerk's word)
## or the clamp scuff on his seal, seen when the player stands at his bed.
##
## State, flat in ch9_glass, read with defaults:
##   st.papers_route   = "" | "staffed" | "reader"
##   st.papers_suspect = bool. True once any post raised suspicion (the
##                       lamp and half shutter at the desk or the reader's
##                       annunciator). Once true it is not cleared.
## Runtime nodes and animation live in root metadata under META_KEY.
##
## Contract: build(game, root, st), step(game, st, delta, phase),
## interact(game, use) -> String, brannoc_line(st) -> String.

const L = preload("res://scripts/level_builder.gd")

const CHAPTER := "ch9_glass"
const META_KEY := &"glass_checkpoint"

# Kiosk footprint on the existing Lamp Square ground (y 0).
const X_FRONT := -26.0
const X_BACK := -20.4
const X_INNER_BACK := -20.6
const Z_NORTH := -10.6
const Z_SOUTH := -4.2
const WALL_H := 2.6
const INNER_Z0 := -10.4
const INNER_Z1 := -4.4
const PART_Z0 := -7.55
const PART_Z1 := -7.25
const PART_Z := -7.4
const PART_X1 := -23.0
const COUNTER_Z0 := -10.4
const COUNTER_Z1 := -9.1
const COUNTER_TOP := 1.1
const WINDOW_Z := -9.75
const WINDOW_W := 1.3
const WINDOW_BOT := 1.1
const WINDOW_TOP := 2.34
const SHUTTER_TOP := 2.34
const SHUTTER_H := 1.24
const GATE_N_Z := -8.325
const GATE_N_W := 1.55
const GATE_S_Z := -5.825
const GATE_S_W := 2.85
const GATE_H := 2.42

const STAND_STAFFED := Vector3(-26.9, 0.0, -9.75)
const STAND_READER := Vector3(-27.15, 0.0, -6.55)
const REACH := 1.35
const LEAVE_Y := 1.6

const LAMP_PIVOT := Vector3(-25.5, 1.52, -9.46)
const LAMP_ARM := 0.32
const LEDGER_POS := Vector3(-25.5, 1.16, -9.85)
const BELL_POS := Vector3(-25.32, 1.16, -9.24)
const SEAL_DESK_POS := Vector3(-25.5, 1.23, -9.85)
const ATTENDANT_POS := Vector3(-24.75, 0.0, -9.75)
const ATT_SHOULDER := Vector3(-24.75, 1.34, -9.47)
const READER_POS := Vector3(-26.35, 0.0, -6.55)
const READER_SEAL_POS := Vector3(-26.4, 1.11, -6.55)
const PARCEL_POS := Vector3(-20.9, 1.06, -7.4)
const STORE_LAMP := Vector3(-21.9, 2.24, -7.4)

const LOOK_TIME := 0.85
const CHALLENGE_TIME := 2.5
const SUSPICION_TIME := 3.0
const BELL_TIME := 0.7
const CLAMP_TIME := 0.8
const HALF_SHUTTER := 0.3   # stops above the clerk's eyes: the player has to be able to read her face
const PARCEL_REACH := 1.7

const SPEAKER_CLERK := "HALLOWAY, PARISH CLERK"
const SPEAKER_READER := "SEAL READER, LAMP SQUARE"
const CLERK_COL := Color("ffd9a8")
const READER_COL := Color("9fe8ff")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {"papers_route": "", "papers_suspect": false, "papers_parcel": false}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_defaults(st)
	_sanitize(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
	var holder := Node3D.new()
	holder.name = "GlassCheckpoint"
	root.add_child(holder)
	var rt := {
		"holder": holder,
		"time": 0.0,
		"suspect_f": 0.0,
		"active": "",
		"stage": "",
		"t": 0.0,
		"lent_check": false,
		"blown_staffed": false,
		"blown_reader": false,
		"bell_shake": 0.0,
		"clamp_anim": 0.0,
		"arm_t": 0.0,
		"lamp_yaw": 0.0,
		"lamp_energy": 0.0,
		"shutter_k": 1.0,
		"gate_n_k": 1.0,
		"gate_s_k": 1.0,
		"store_t": 0.0,
		"lid_t": 0.0,
		"reader_energy": 0.0,
		"said": [],
		"mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	var m: Dictionary = rt.mats
	_build_compound(holder, m, rt)
	_build_staffed(holder, m, rt)
	_build_reader(holder, m, rt)
	_build_store(holder, m, rt)
	_apply_state(st, rt, true)
	_animate(game, st, rt, 0.0, true)


static func step(game, st: Dictionary, delta: float, _phase: String = "live") -> void:
	var rt := runtime(game)
	if rt.is_empty() or not is_instance_valid(game.player) or str(game.chapter_id) != CHAPTER:
		return
	if _ui_paused(game):
		return
	_defaults(st)
	_sanitize(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	var p := _player_pos(game)
	if int(game.hp) <= 0:
		if str(rt.active) != "":
			_reset_active(rt)
	elif str(rt.active) != "":
		_step_active(game, st, rt, p, dt)
	_animate(game, st, rt, dt)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or not is_instance_valid(game.player) or str(game.chapter_id) != CHAPTER:
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	_sanitize(st)
	if not _posts_open(st):
		return ""
	var p := _player_pos(game)
	if str(rt.active) != "":
		if _in_zone(p, STAND_STAFFED) or _in_zone(p, STAND_READER):
			return _busy_prompt(rt)
		return ""
	if str(st.papers_route) != "":
		if bool(st.papers_parcel) or _flat(p, PARCEL_POS) > PARCEL_REACH or absf(p.y) > LEAVE_Y:
			return ""
		if use:
			_take_parcel(game, st, rt)
			return ""
		return "[ E ] OPEN BRANNOC'S PARCEL"
	var d_n := _flat(p, STAND_STAFFED)
	var d_s := _flat(p, STAND_READER)
	if d_s <= REACH and d_s < d_n:
		if bool(rt.blown_reader):
			return "THE READER IS LOCKED FOR THE NIGHT"
		if use:
			_use_reader(game, st, rt)
			_animate(game, st, rt, 0.0)
		return "[ E ] RUN PAPERS THROUGH THE READER"
	if d_n <= REACH:
		if bool(rt.blown_staffed):
			return "THE DESK IS SHUT FOR THE NIGHT"
		if use:
			_use_staffed(game, st, rt)
			_animate(game, st, rt, 0.0)
		return "[ E ] SHOW PAPERS TO THE CLERK"
	return ""


static func runtime(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


## What Brannoc Tull can honestly say at his bed later in the chapter.
## Empty when nothing reached him; old saves have neither key.
static func brannoc_line(st: Dictionary) -> String:
	var choice := str(st.get("clinic_choice", ""))
	if not ["copy", "lend"].has(choice):
		return ""
	var route := str(st.get("papers_route", ""))
	var suspect := _truth(st.get("papers_suspect", false))
	if route == "staffed" and choice != "lend":
		route = ""
	if route == "reader" and choice != "copy":
		route = ""
	if route == "staffed":
		var s := "My seal. Let me see it. That scuff is the Lamp Square clamp. You put my name through Halloway's ledger."
		if suspect:
			s += " She came in on her break. Said she put the lamp on a face she didn't know, with my seal in its hand."
		s += " Bring it back warm."
		return s
	if route == "reader":
		var s := "I heard my name read out in the square tonight. Through the shop window, plain as a bell. The reader called it."
		if suspect:
			s += " Halloway came in off her desk. Said someone tried her window first, with my name and no face to match."
		return s
	if suspect:
		return "Halloway came in off her desk. Said someone stood at the Lamp Square posts tonight with my name in their hand and a face she didn't know."
	return ""


# =============================================================================
# State
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	if not st.has("papers_route"):
		st["papers_route"] = ""
	if not st.has("papers_suspect"):
		st["papers_suspect"] = false
	if not st.has("papers_parcel"):
		st["papers_parcel"] = false


static func _truth(v: Variant) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return float(v) != 0.0
	return false


static func _sanitize(st: Dictionary) -> void:
	st["papers_suspect"] = _truth(st.get("papers_suspect", false))
	var route := str(st.get("papers_route", ""))
	if not ["", "staffed", "reader"].has(route):
		route = ""
	var choice := str(st.get("clinic_choice", ""))
	if not _truth(st.get("clinic_done", false)) or not ["copy", "lend"].has(choice):
		route = ""
		st["papers_suspect"] = false
	elif route == "staffed" and choice != "lend":
		route = ""
	elif route == "reader" and choice != "copy":
		route = ""
	st["papers_route"] = route
	st["papers_parcel"] = route != "" and _truth(st.get("papers_parcel", false))


static func _posts_open(st: Dictionary) -> bool:
	if not bool(st.get("clinic_done", false)):
		return false
	return ["copy", "lend"].has(str(st.get("clinic_choice", "")))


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


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _in_zone(p: Vector3, stand: Vector3) -> bool:
	return _flat(p, stand) <= REACH and absf(p.y - stand.y) < LEAVE_Y


static func _say(game, rt: Dictionary, speaker: String, line: String, seconds: float, color: Color) -> void:
	(rt.said as Array).append([speaker, line])
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


# =============================================================================
# Using the posts
# =============================================================================

static func _use_staffed(game, st: Dictionary, rt: Dictionary) -> void:
	if str(rt.active) != "" or str(st.papers_route) != "" or bool(rt.blown_staffed):
		return
	var lent := str(st.clinic_choice) == "lend"
	rt.active = "staffed"
	rt.stage = "look"
	rt.t = 0.0
	rt.lent_check = lent
	game._sound_at("step", STAND_STAFFED + Vector3.UP, 0.8)
	if lent:
		_say(game, rt, SPEAKER_CLERK, "Brannoc Tull's seal. You're not Brannoc Tull. Hold still and let me see it in the light.", 4.2, CLERK_COL)
		game._message("THE CLERK TURNS THE LAMP ON YOUR FACE  •  HOLD STILL", 3.0)
	else:
		_say(game, rt, SPEAKER_CLERK, "Brannoc Tull. You're not Brannoc Tull. And that seal's fresh cut.", 4.0, CLERK_COL)
		game._message("THE CLERK TURNS THE LAMP ON YOUR FACE", 2.6)


static func _use_reader(game, st: Dictionary, rt: Dictionary) -> void:
	if str(rt.active) != "" or str(st.papers_route) != "" or bool(rt.blown_reader):
		return
	game._sound_at("key_turn", READER_POS + Vector3.UP * 1.2, 1.3)
	if str(st.clinic_choice) != "lend":
		# A copy is only a name and a face. The reader reads it and opens.
		_commit(game, st, rt, "reader")
		return
	rt.active = "reader"
	rt.stage = "hold"
	rt.t = 0.0
	rt.lent_check = true
	st.papers_suspect = true
	game._sound_at("bell", LEDGER_POS + Vector3.UP * 0.9, 1.7)
	_say(game, rt, SPEAKER_CLERK, "Brannoc Tull? That's Brannoc's own seal, and Brannoc's in a bed up at the Mending House. Who's walking with it?", 4.4, CLERK_COL)
	game._message("THE READER READS ALOUD: BRANNOC TULL  •  STEP BACK", 3.0)


static func _step_active(game, st: Dictionary, rt: Dictionary, p: Vector3, dt: float) -> void:
	var active := str(rt.active)
	var stand := STAND_STAFFED if active == "staffed" else STAND_READER
	if not _posts_open(st) or str(st.papers_route) != "" or int(game.hp) <= 0 \
			or (active == "staffed" and bool(rt.blown_staffed)) \
			or (active == "reader" and bool(rt.blown_reader)):
		_reset_active(rt)
		return
	if not _in_zone(p, stand):
		if _flat(p, stand) > 4.0:
			_reset_active(rt)
		else:
			_leave_post(game, rt, active)
		return
	rt.t = float(rt.t) + dt
	match str(rt.stage):
		"look":
			if float(rt.t) >= LOOK_TIME:
				_begin_hold(game, st, rt)
		"hold":
			if float(rt.t) >= SUSPICION_TIME:
				_ring_bell(game, st, rt)
		"challenge":
			if float(rt.t) >= CHALLENGE_TIME:
				_commit(game, st, rt, "staffed")


static func _begin_hold(game, st: Dictionary, rt: Dictionary) -> void:
	st.papers_suspect = true
	rt.t = 0.0
	if str(rt.active) == "staffed" and bool(rt.lent_check):
		rt.stage = "challenge"
		game._sound_at("lever", LAMP_PIVOT + Vector3.UP, 0.8)
		game._message("THE SHUTTER HALF CLOSES  •  HOLD STILL IN THE LAMP", 2.8)
		_say(game, rt, SPEAKER_CLERK, "Hold it up. Let me see the rim.", 2.6, CLERK_COL)
	else:
		rt.stage = "hold"
		game._sound_at("lever", LAMP_PIVOT + Vector3.UP, 0.8)
		game._message("THE CLERK REACHES FOR THE BELL  •  STEP BACK", 3.0)
		if str(rt.active) == "staffed":
			_say(game, rt, SPEAKER_CLERK, "Brand new, and Brannoc Tull twice on my page. I'll have the book on this.", 3.8, CLERK_COL)


static func _ring_bell(game, st: Dictionary, rt: Dictionary) -> void:
	var was := str(rt.active)
	rt.active = ""
	rt.stage = ""
	rt.t = 0.0
	rt.lent_check = false
	rt.bell_shake = BELL_TIME
	st.papers_suspect = true
	game._sound_at("bell", BELL_POS, 0.95)
	game._sound_at("bell", BELL_POS, 1.08)
	if was == "staffed":
		rt.blown_staffed = true
		_say(game, rt, SPEAKER_CLERK, "That's enough. The desk is shut. Go on with you.", 3.2, CLERK_COL)
		game._message("THE BELL RINGS  •  THE DESK SHUTTER COMES DOWN", 3.2)
	else:
		rt.blown_reader = true
		_say(game, rt, SPEAKER_CLERK, "The reader is locked. If you want through this square tonight, come and be looked at properly.", 4.2, CLERK_COL)
		game._message("THE BELL RINGS  •  THE READER LOCKS", 3.2)


static func _reset_active(rt: Dictionary) -> void:
	rt.active = ""
	rt.stage = ""
	rt.t = 0.0
	rt.lent_check = false


static func _leave_post(game, rt: Dictionary, was: String) -> void:
	if str(rt.active) == "":
		return
	_reset_active(rt)
	if was == "staffed":
		game._sound_at("step", STAND_STAFFED + Vector3.UP, 0.7)
		game._message("YOU STEP BACK  •  THE LAMP TURNS BACK TO THE LEDGER", 2.6)
	elif was == "reader":
		game._sound_at("step", STAND_READER + Vector3.UP, 0.7)
		game._message("YOU STEP BACK  •  THE READER SPITS THE SEAL BACK OUT", 2.6)


static func _commit(game, st: Dictionary, rt: Dictionary, route: String) -> void:
	if str(st.get("papers_route", "")) != "" or not _posts_open(st):
		return
	if route == "staffed" and str(st.get("clinic_choice", "")) != "lend":
		return
	if route == "reader" and str(st.get("clinic_choice", "")) != "copy":
		return
	# 1. Commit the result once, before any collision moves or effect plays.
	st["papers_route"] = route
	if route == "staffed":
		st["papers_suspect"] = true
	else:
		st["papers_suspect"] = _truth(st.get("papers_suspect", false))
	rt.active = ""
	rt.stage = ""
	rt.t = 0.0
	rt.lent_check = false
	game._story_event("glass_papers", "SIGNED FOR", _journal_body(route, bool(st.papers_suspect)),
		"THE SHUTTER ROLLS UP  •  THERE'S A PARCEL ON THE SHELF")
	# 2. Collision moves, then effects. The parcel waits until somebody opens it.
	_apply_state(st, rt, false)
	game._on_checkpoint_reached("parish_papers", "Lamp Square Papers")
	if route == "reader":
		rt.clamp_anim = 1.0
		game._sound_at("key_turn", READER_POS + Vector3.UP * 1.2, 1.5)
		game._sound_at("gate_grind", Vector3(-26.0, 1.2, GATE_S_Z), 1.35)
		_say(game, rt, SPEAKER_READER, "BRANNOC TULL. PAPERS PASSED.", 3.0, READER_COL)
	else:
		rt.clamp_anim = 0.001
		game._sound_at("key_turn", LEDGER_POS + Vector3.UP, 1.1)
		game._sound_at("gate_grind", Vector3(-26.0, 1.2, GATE_N_Z), 1.35)
		_say(game, rt, SPEAKER_CLERK, "Worn right through to the rim. It's his own. He must have sent you. The parcel on the shelf is his. Go through.", 5.0, CLERK_COL)


## Brannoc's parcel, opened by hand and only once.
static func _take_parcel(game, st: Dictionary, _rt: Dictionary) -> void:
	if bool(st.papers_parcel) or str(st.papers_route) == "" or int(game.hp) <= 0:
		return
	st["papers_parcel"] = true
	game.hp = game.max_hp
	game.flasks = maxi(int(game.flasks), 3)
	game.mana = game.max_mana
	game.green_mana = game.max_mana
	if game.has_method("_refresh_hud_numbers"):
		game.call("_refresh_hud_numbers")
	game._sound_at("key_turn", PARCEL_POS, 0.8)
	game._story_event("glass_parcel", "BRANNOC'S PARCEL",
		"Clean bandages, a tin of lamp oil and a letter for a house on the Wall road. Everything he'd need to start the next round. I took the bandages and left the letter.",
		"BRANNOC'S PARCEL  •  HEALTH, FLASKS AND MANA RESTORED")
	game._on_checkpoint_reached("parish_parcel", "Brannoc's Parcel")


static func _busy_prompt(rt: Dictionary) -> String:
	match str(rt.stage):
		"look":
			return "THE CLERK IS TURNING THE LAMP ON YOUR FACE"
		"challenge":
			return "THE CLERK IS READING THE SEAL  •  HOLD STILL"
		"hold":
			if str(rt.active) == "staffed":
				return "THE CLERK'S HAND IS ON THE BELL  •  STEP BACK"
			return "THE READER HAS YOUR SEAL  •  STEP BACK"
	return "PAPERS BEING CHECKED"


static func _journal_body(route: String, suspect: bool) -> String:
	if route == "reader":
		var s := "The reader in Lamp Square read Brannoc Tull's name out loud and printed it on the ledger. I walked through on a copy of his face."
		if suspect:
			s += " I tried the clerk's desk first. She turned the lamp on me, so I stepped back and used the reader."
		return s
	return "The clerk at the Lamp Square papers desk looked at my face under the lamp a long time, then at Brannoc's worn seal, and let me through."


# =============================================================================
# State sync and animation
# =============================================================================

static func _apply_state(st: Dictionary, rt: Dictionary, _snap: bool) -> void:
	var route := str(st.get("papers_route", ""))
	var gs: Node = (rt.gate_staffed as Dictionary).node
	var gr: Node = (rt.gate_reader as Dictionary).node
	if gs is CollisionObject3D:
		(gs as CollisionObject3D).collision_layer = 0 if route == "staffed" else L.LAYER_WORLD
	if gr is CollisionObject3D:
		(gr as CollisionObject3D).collision_layer = 0 if route == "reader" else L.LAYER_WORLD


static func _reduced_motion(game) -> bool:
	var s: Variant = game.get("settings")
	if s is Dictionary:
		return bool((s as Dictionary).get("reduced_motion", false))
	return false


static func _reduced_effects(game) -> bool:
	var s: Variant = game.get("settings")
	if s is Dictionary:
		return bool((s as Dictionary).get("reduced_effects", false))
	return false


static func _move(cur: float, target: float, rate: float, dt: float, snap: bool) -> float:
	if snap:
		return target
	return move_toward(cur, target, rate * dt)


static func _animate(game, st: Dictionary, rt: Dictionary, dt: float, snap := false) -> void:
	var m: Dictionary = rt.mats
	var rm := _reduced_motion(game)
	var speed := 6.0 if rm else 1.0
	var step_dt := 0.0 if snap else dt
	var open := _posts_open(st)
	var route := str(st.get("papers_route", ""))
	var active := str(rt.active) if (open and route == "") else ""
	var stage := str(rt.stage) if active != "" else ""
	var p := _player_pos(game)

	# --- suspicion level (visual) ---
	var want_sus := 0.0
	if stage == "hold":
		want_sus = clampf(float(rt.t) / SUSPICION_TIME, 0.0, 1.0)
	elif stage == "challenge":
		want_sus = clampf(float(rt.t) / (CHALLENGE_TIME * 0.45), 0.0, 1.0)
	rt.suspect_f = _move(float(rt.get("suspect_f", 0.0)), want_sus, 3.5 * speed, step_dt, snap)

	# --- window shutter (top stays under the header) ---
	var sh_target := 0.0
	if not open or bool(rt.blown_staffed):
		sh_target = 1.0
	elif stage == "hold" or stage == "challenge":
		sh_target = HALF_SHUTTER
	rt.shutter_k = _move(float(rt.shutter_k), sh_target, 4.5 * speed, step_dt, snap)
	_apply_shutter(rt.win_shutter, float(rt.shutter_k))

	# --- entry shutters ---
	rt.gate_n_k = _move(float(rt.gate_n_k), 0.0 if route == "staffed" else 1.0, 2.6 * speed, step_dt, snap)
	rt.gate_s_k = _move(float(rt.gate_s_k), 0.0 if route == "reader" else 1.0, 2.6 * speed, step_dt, snap)
	_apply_shutter(rt.gate_staffed, float(rt.gate_n_k))
	_apply_shutter(rt.gate_reader, float(rt.gate_s_k))

	# --- desk lamp: swing and light ---
	var rest_yaw := atan2(-(LEDGER_POS.z - LAMP_PIVOT.z), LEDGER_POS.x - LAMP_PIVOT.x)
	var lamp_target := rest_yaw
	if open and active != "":
		var dx := p.x - LAMP_PIVOT.x
		var dz := p.z - LAMP_PIVOT.z
		if absf(dx) + absf(dz) > 0.05:
			lamp_target = atan2(-dz, dx)
	if snap:
		rt.lamp_yaw = lamp_target
	else:
		rt.lamp_yaw = lerp_angle(float(rt.lamp_yaw), lamp_target, clampf(7.0 * speed * dt, 0.0, 1.0))
	(rt.lamp_pivot as Node3D).rotation.y = float(rt.lamp_yaw)
	var head := LAMP_PIVOT + Vector3(cos(float(rt.lamp_yaw)), 0.0, -sin(float(rt.lamp_yaw))) * LAMP_ARM
	var spot: SpotLight3D = rt.lamp_spot
	var omni: OmniLight3D = rt.lamp_omni
	omni.position = head
	spot.position = head + Vector3(0.0, -0.05, 0.0)
	var aim := LEDGER_POS + Vector3(0.0, 0.06, 0.0)
	if active != "":
		aim = Vector3(p.x, p.y + 1.25, p.z)
	elif bool(rt.blown_staffed):
		aim = Vector3(STAND_STAFFED.x, 0.8, STAND_STAFFED.z)
	if spot.position.distance_to(aim) > 0.05:
		spot.look_at(aim, Vector3.UP)
	var e_target := 0.0
	if open:
		e_target = 0.5 if bool(rt.blown_staffed) else 1.5
		if stage == "look":
			e_target = 2.6
		elif stage == "hold" or stage == "challenge":
			e_target = 3.2
		if _reduced_effects(game):
			e_target = minf(e_target, 1.9)
	rt.lamp_energy = _move(float(rt.lamp_energy), e_target, 9.0 * speed, step_dt, snap)
	spot.light_energy = float(rt.lamp_energy)
	spot.visible = open and float(rt.lamp_energy) > 0.01
	omni.light_energy = (0.5 + 0.12 * float(rt.lamp_energy)) if open else 0.0
	omni.visible = open
	var bulb: MeshInstance3D = rt.lamp_bulb
	bulb.material_override = m.lamp_glow if open else m.dead
	var filter: Node3D = rt.lamp_filter
	filter.visible = active != "" and float(rt.suspect_f) > 0.35

	# --- attendant: present while open, arm reaching for the bell ---
	var rig: Node3D = rt.attendant
	rig.visible = open
	var reach_target := 0.0
	if stage == "hold" or stage == "challenge" or bool(rt.blown_staffed) or float(rt.bell_shake) > 0.0:
		reach_target = 1.0
	rt.arm_t = _move(float(rt.arm_t), reach_target, 5.0 * speed, step_dt, snap)
	var arm: Node3D = rt.att_arm
	var reach_dir := (BELL_POS + Vector3(0.0, 0.06, 0.0) - ATT_SHOULDER).normalized()
	var dir := Vector3.DOWN.slerp(reach_dir, float(rt.arm_t)).normalized()
	arm.quaternion = Quaternion.IDENTITY if float(rt.arm_t) <= 0.001 else Quaternion(Vector3.DOWN, dir)

	# --- bell ---
	if float(rt.bell_shake) > 0.0:
		rt.bell_shake = maxf(0.0, float(rt.bell_shake) - step_dt)
	var bell: Node3D = rt.bell
	if snap:
		bell.rotation.z = 0.0
	elif float(rt.bell_shake) > 0.0:
		var bk := clampf(float(rt.bell_shake) / BELL_TIME, 0.0, 1.0)
		bell.rotation.z = 0.3 * bk if rm else sin(float(rt.bell_shake) * 38.0) * 0.45 * bk
	else:
		bell.rotation.z = 0.0

	# --- ledger clamp ---
	if snap:
		rt.clamp_anim = 1.0 if route == "staffed" else 0.0
	elif float(rt.clamp_anim) > 0.0 and float(rt.clamp_anim) < 1.0:
		rt.clamp_anim = minf(1.0, float(rt.clamp_anim) + step_dt / CLAMP_TIME)
	var ck := 1.0 if route == "staffed" and snap else sin(PI * clampf(float(rt.clamp_anim), 0.0, 1.0))
	(rt.clamp_lever as Node3D).rotation.x = -0.45 + 1.0 * ck

	# --- reader pedestal ---
	var record_on := active == "reader" and stage == "hold"
	var slip := ""
	if open and (route == "reader" or (active == "reader" and stage == "hold")):
		slip = "BRANNOC\nTULL"
	var slip_label: Label3D = rt.reader_slip
	slip_label.text = slip
	slip_label.visible = slip != ""
	(rt.reader_slip_paper as Node3D).visible = open
	var eye_mat: Material = m.eye_dead
	if open:
		if bool(rt.blown_reader):
			eye_mat = m.eye_dead
		elif active == "reader":
			eye_mat = m.eye_hot
		elif route == "reader":
			eye_mat = m.seal
		else:
			eye_mat = m.eye_idle
	(rt.reader_eye as MeshInstance3D).material_override = eye_mat
	(rt.reader_lock as Node3D).visible = bool(rt.blown_reader)
	(rt.record_bulb as MeshInstance3D).material_override = m.amber if record_on else m.dead
	(rt.record_light as OmniLight3D).light_energy = 1.2 if record_on else 0.0
	(rt.annunc_bulb as MeshInstance3D).material_override = m.amber if record_on else m.dead
	var re_target := 0.0
	if open:
		if bool(rt.blown_reader):
			re_target = 0.2
		elif active == "reader" or route == "reader":
			re_target = 1.7
		else:
			re_target = 0.7
	rt.reader_energy = _move(float(rt.reader_energy), re_target, 5.0 * speed, step_dt, snap)
	(rt.reader_light as OmniLight3D).light_energy = float(rt.reader_energy)

	# --- the presented seal ---
	(rt.seal_prop as Node3D).visible = active == "staffed" and stage in ["look", "hold", "challenge"]
	(rt.seal_prop_reader as Node3D).visible = active == "reader" and stage == "hold"

	# --- store room ---
	rt.store_t = _move(float(rt.store_t), 1.0 if route != "" else 0.0, 2.2 * speed, step_dt, snap)
	rt.lid_t = _move(float(rt.lid_t), 1.0 if bool(st.get("papers_parcel", false)) else 0.0, 2.2 * speed, step_dt, snap)
	(rt.parcel_lid as Node3D).rotation.z = -1.15 * float(rt.lid_t)
	(rt.parcel_contents as Node3D).visible = float(rt.lid_t) > 0.5
	var sl: OmniLight3D = rt.store_light
	sl.light_energy = 1.9 * float(rt.store_t)
	(rt.store_bulb as MeshInstance3D).material_override = m.lamp_glow if float(rt.store_t) > 0.05 else m.dead


static func _apply_shutter(sh: Dictionary, k: float) -> void:
	var mesh: MeshInstance3D = sh.mesh
	var h := float(sh.h)
	var kk := clampf(k, 0.0, 1.0)
	if kk <= 0.02:
		mesh.visible = false
		return
	mesh.visible = true
	mesh.scale = Vector3(1.0, kk, 1.0)
	mesh.position = Vector3(0.0, h * (1.0 - kk) * 0.5, 0.0)


# =============================================================================
# Geometry helpers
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
	var plaster: Material = _mat(Color("8f887c"), 0.0, 1.0, 0.0, 0.65)
	if gm.get("stone") is StandardMaterial3D:
		var ps: StandardMaterial3D = gm.stone.duplicate()
		ps.albedo_color = Color("8c877e")
		ps.roughness = 0.72
		ps.remove_meta(&"surface_kind")
		plaster = ps
	var slate: Material = _mat(Color("3b3e45"), 0.0, 1.0, 0.15, 0.45)
	if gm.get("dark") is StandardMaterial3D:
		var sl: StandardMaterial3D = gm.dark.duplicate()
		sl.albedo_color = Color("545966")
		sl.roughness = 0.48
		sl.remove_meta(&"surface_kind")
		slate = sl
	return {
		"timber": gm.get("timber", _mat(Color("7a5a40"))),
		"iron": gm.get("iron", _mat(Color("5d6670"), 0.0, 1.0, 0.6, 0.5)),
		"brass": gm.get("brass", _mat(Color("c9a35d"), 0.0, 1.0, 0.7, 0.35)),
		"plaster": plaster,
		"slate": slate,
		"dark": _mat(Color("2a2d33"), 0.0, 1.0, 0.3, 0.6),
		"dead": _mat(Color("2a2d33"), 0.0, 1.0, 0.3, 0.6),
		"paper": _mat(Color("e4dcc4")),
		"glass": _mat(Color("c8f1ff"), 0.0, 0.06, 0.2, 0.05),
		"skin": _mat(Color("c49a7c")),
		"coat_clerk": _mat(Color("4a3a40")),
		"collar": _mat(Color("b9ad98")),
		"hair": _mat(Color("2b2022")),
		"lamp_glow": _mat(Color("fff1d2"), 3.2),
		"seal": _mat(Color("9fe8ff"), 3.0, 0.9, 0.4, 0.05),
		"eye_idle": _mat(Color("4ff0ff"), 1.3),
		"eye_hot": _mat(Color("e2fbff"), 3.6),
		"eye_dead": _mat(Color("2a2d33"), 0.0, 1.0, 0.3, 0.6),
		"amber": _mat(Color("ffb04a"), 3.4),
		"red": _mat(Color("ff3a2a"), 2.4, 0.75),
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


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 32, px := 0.0035) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 8
	l.outline_modulate = Color(color.darkened(0.7), 0.8)
	parent.add_child(l)
	return l


static func _omni(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	parent.add_child(l)
	return l


## A roll shutter whose top edge stays put while its mesh shrinks upward.
## Closed k=1 fills the full height; open k=0 hides the mesh. Solid bodies
## keep a full-height collider; collision is toggled in _apply_state.
static func _roll_shutter(parent: Node3D, node_name: String, pos: Vector3, size: Vector3,
		mat: Material, solid: bool) -> Dictionary:
	var n := L.box(parent, node_name, pos, size, mat, solid)
	var mi := n.get_child(0) as MeshInstance3D
	return {"node": n, "mesh": mi, "h": size.y}


# =============================================================================
# Build: the kiosk and its two posts
# =============================================================================

static func _build_compound(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var cx := (X_FRONT + X_BACK) * 0.5
	# Outer walls, roof and the partition between the two lanes.
	L.box(holder, "papers_wall_n", Vector3(cx, WALL_H * 0.5, (Z_NORTH + INNER_Z0) * 0.5),
		Vector3(X_BACK - X_FRONT, WALL_H, 0.2), m.plaster)
	L.box(holder, "papers_wall_s", Vector3(cx, WALL_H * 0.5, (INNER_Z1 + Z_SOUTH) * 0.5),
		Vector3(X_BACK - X_FRONT, WALL_H, 0.2), m.plaster)
	L.box(holder, "papers_wall_e", Vector3((X_INNER_BACK + X_BACK) * 0.5, WALL_H * 0.5, PART_Z),
		Vector3(0.2, WALL_H, INNER_Z1 - INNER_Z0), m.plaster)
	L.box(holder, "papers_roof", Vector3(cx, WALL_H + 0.1, PART_Z), Vector3(5.8, 0.2, 6.6), m.slate)
	L.box(holder, "papers_partition", Vector3((X_FRONT + PART_X1) * 0.5, 1.2, PART_Z),
		Vector3(PART_X1 - X_FRONT, 2.4, PART_Z1 - PART_Z0), m.plaster)
	# Header board on the eave, readable from the square.
	L.box(holder, "papers_eave_board", Vector3(-26.06, 3.0, PART_Z), Vector3(0.08, 0.42, 4.8), m.iron, false)
	_label(holder, Vector3(-26.12, 3.0, PART_Z), -PI * 0.5, "PARISH PAPERS  •  PARCELS", Color("ffe2b0"), 40, 0.0042)
	# Crop the eave board with a small cornice under it.
	L.box(holder, "papers_cornice", Vector3(-26.04, 2.77, PART_Z), Vector3(0.14, 0.08, 5.2), m.slate, false)
	# Brass queue marks on the ground where each post is used (thin trim).
	L.box(holder, "papers_mark_staffed", Vector3(STAND_STAFFED.x, 0.014, STAND_STAFFED.z),
		Vector3(0.8, 0.02, 0.9), m.brass, false)
	L.box(holder, "papers_mark_reader", Vector3(STAND_READER.x, 0.014, STAND_READER.z),
		Vector3(0.7, 0.02, 0.9), m.brass, false)


static func _build_staffed(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Counter and window glass (solid: nobody climbs through the hatch).
	L.box(holder, "papers_counter", Vector3(-25.6, COUNTER_TOP * 0.5, WINDOW_Z),
		Vector3(0.8, COUNTER_TOP, WINDOW_W), m.timber)
	L.box(holder, "papers_counter_top", Vector3(-25.58, COUNTER_TOP + 0.03, WINDOW_Z),
		Vector3(0.86, 0.06, WINDOW_W + 0.06), m.brass, false)
	L.box(holder, "papers_window_glass", Vector3(-25.965, (WINDOW_BOT + WINDOW_TOP) * 0.5, WINDOW_Z),
		Vector3(0.06, WINDOW_TOP - WINDOW_BOT, WINDOW_W), m.glass)
	L.box(holder, "papers_window_header", Vector3(-25.95, (WINDOW_TOP + WALL_H) * 0.5, WINDOW_Z),
		Vector3(0.14, WALL_H - WINDOW_TOP, WINDOW_W + 0.04), m.slate)
	L.box(holder, "papers_gate_n_lintel", Vector3(-25.95, (GATE_H + WALL_H) * 0.5, GATE_N_Z),
		Vector3(0.1, WALL_H - GATE_H, GATE_N_W + 0.04), m.slate)
	L.box(holder, "papers_gate_s_lintel", Vector3(-25.95, (GATE_H + WALL_H) * 0.5, GATE_S_Z),
		Vector3(0.1, WALL_H - GATE_H, GATE_S_W + 0.04), m.slate)
	_label(holder, Vector3(-26.05, 2.47, WINDOW_Z), -PI * 0.5, "STAFFED", Color("fff0d0"), 24, 0.0036)
	# The window shutter (non-solid visual in front of the glass).
	rt.win_shutter = _roll_shutter(holder, "papers_window_shutter",
		Vector3(-26.035, SHUTTER_TOP - SHUTTER_H * 0.5, WINDOW_Z),
		Vector3(0.05, SHUTTER_H, WINDOW_W), m.dark, false)
	# Ledger, clamp, bell and the annunciator on the header.
	L.box(holder, "papers_ledger", LEDGER_POS + Vector3(0, 0.03, 0), Vector3(0.44, 0.05, 0.62), m.paper, false)
	L.box(holder, "papers_ledger_spine", LEDGER_POS + Vector3(0, 0.025, 0.33), Vector3(0.46, 0.03, 0.06), m.iron, false)
	L.box(holder, "papers_clamp_base", Vector3(-25.5, 1.22, -10.1), Vector3(0.22, 0.08, 0.16), m.brass, false)
	var clamp_lever := Node3D.new()
	clamp_lever.name = "papers_clamp_lever"
	clamp_lever.position = Vector3(-25.5, 1.26, -10.02)
	holder.add_child(clamp_lever)
	L.box(clamp_lever, "clamp_arm", Vector3(0.0, 0.03, 0.13), Vector3(0.09, 0.05, 0.28), m.brass, false)
	rt.clamp_lever = clamp_lever
	var bell := Node3D.new()
	bell.name = "papers_bell"
	bell.position = BELL_POS
	holder.add_child(bell)
	L.cone(bell, "bell_body", Vector3(0.0, 0.07, 0.0), 0.085, 0.032, 0.13, m.brass, 10)
	L.cylinder(bell, "bell_handle", Vector3(0.0, 0.17, 0.0), 0.015, 0.07, m.iron, false, 6)
	rt.bell = bell
	L.box(holder, "papers_annunciator", Vector3(-26.07, 2.48, -9.25), Vector3(0.08, 0.16, 0.16), m.brass, false)
	var annunc := _sphere(holder, "papers_annunciator_bulb", Vector3(-26.115, 2.48, -9.25), 0.045, m.dead)
	rt.annunc_bulb = annunc
	# Swivelling desk lamp on the counter: at rest over the ledger, swung
	# out to put its light on the face of whoever is at the window.
	L.cylinder(holder, "papers_lamp_post", Vector3(LAMP_PIVOT.x, 1.34, LAMP_PIVOT.z), 0.03, 0.36, m.brass, false, 6)
	var pivot := Node3D.new()
	pivot.name = "papers_lamp_pivot"
	pivot.position = LAMP_PIVOT
	holder.add_child(pivot)
	var arm_mesh := L.cylinder(pivot, "lamp_arm", Vector3(LAMP_ARM * 0.5, 0.0, 0.0), 0.022, LAMP_ARM, m.brass, false, 6)
	arm_mesh.rotation.z = PI * 0.5
	L.cone(pivot, "lamp_shade", Vector3(LAMP_ARM, 0.0, 0.0), 0.11, 0.045, 0.13, m.brass, 10)
	var bulb := _sphere(pivot, "lamp_bulb", Vector3(LAMP_ARM, -0.055, 0.0), 0.07, m.lamp_glow)
	rt.lamp_bulb = bulb
	var filter := L.box(pivot, "lamp_filter", Vector3(LAMP_ARM + 0.075, -0.05, 0.0), Vector3(0.02, 0.11, 0.13), m.red, false)
	filter.visible = false
	rt.lamp_pivot = pivot
	rt.lamp_filter = filter
	var spot := SpotLight3D.new()
	spot.name = "papers_lamp_spot"
	spot.light_color = Color("ffe7c4")
	spot.light_energy = 0.0
	spot.spot_range = 7.5
	spot.spot_angle = 34.0
	spot.spot_attenuation = 0.9
	spot.shadow_enabled = false
	holder.add_child(spot)
	rt.lamp_spot = spot
	rt.lamp_omni = _omni(holder, LAMP_PIVOT, Color("ffe7c4"), 0.0, 4.0)
	# The seal shown on the ledger while it is being read.
	var seal := L.cylinder(holder, "papers_seal_desk", SEAL_DESK_POS, 0.085, 0.03, m.seal, false, 16)
	seal.visible = false
	rt.seal_prop = seal
	# The clerk behind the counter, with a reaching arm.
	var rig := Node3D.new()
	rig.name = "papers_clerk"
	rig.position = ATTENDANT_POS
	holder.add_child(rig)
	L.cone(rig, "coat", Vector3(0.0, 0.62, 0.0), 0.32, 0.2, 1.24, m.coat_clerk, 10)
	L.cylinder(rig, "torso", Vector3(0.0, 1.38, 0.0), 0.19, 0.42, m.coat_clerk, false, 10)
	L.cone(rig, "shoulders", Vector3(0.0, 1.52, 0.0), 0.27, 0.1, 0.16, m.coat_clerk, 10)
	L.cylinder(rig, "collar", Vector3(0.0, 1.6, 0.0), 0.09, 0.07, m.collar, false, 10)
	# She looks out of the window (-X): hair, brow, eyes, nose and mouth.
	var face := _sphere(rig, "head", Vector3(0.0, 1.75, 0.0), 0.135, m.skin)
	face.scale = Vector3(0.95, 1.18, 0.88)
	var hair := _sphere(rig, "hair", Vector3(0.035, 1.79, 0.0), 0.145, m.hair)
	hair.scale = Vector3(0.95, 1.05, 1.0)
	_sphere(rig, "bun", Vector3(0.15, 1.87, 0.0), 0.065, m.hair)
	for side: float in [-1.0, 1.0]:
		_sphere(rig, "eye", Vector3(-0.118, 1.765, side * 0.045), 0.016, m.hair)
		L.box(rig, "brow", Vector3(-0.122, 1.798, side * 0.045), Vector3(0.014, 0.01, 0.05), m.hair, false)
	L.box(rig, "nose", Vector3(-0.135, 1.735, 0.0), Vector3(0.03, 0.05, 0.022), m.skin, false)
	L.box(rig, "mouth", Vector3(-0.121, 1.682, 0.0), Vector3(0.012, 0.01, 0.052), m.hair, false)
	L.cylinder(rig, "arm_off", Vector3(-0.1, 1.33, -0.26), 0.055, 0.42, m.coat_clerk, false, 6).rotation.z = -0.5
	_sphere(rig, "hand_off", Vector3(-0.22, 1.14, -0.26), 0.055, m.skin)
	var arm := Node3D.new()
	arm.name = "papers_clerk_arm"
	arm.position = ATT_SHOULDER - ATTENDANT_POS
	rig.add_child(arm)
	L.cylinder(arm, "reach_arm", Vector3(0.0, -0.3, 0.0), 0.055, 0.6, m.coat_clerk, false, 6)
	_sphere(arm, "reach_hand", Vector3(0.0, -0.62, 0.0), 0.07, m.skin)
	preload("res://scripts/cast.gd").swap(rig, "papers_clerk", 1.84)
	rt.attendant = rig
	rt.att_arm = arm


static func _build_reader(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Reader pedestal standing on the square just outside the south lane.
	L.box(holder, "papers_reader_base", Vector3(READER_POS.x, 0.5, READER_POS.z), Vector3(0.4, 1.0, 1.0), m.iron)
	L.box(holder, "papers_reader_lectern", Vector3(-26.37, 1.04, READER_POS.z), Vector3(0.44, 0.08, 1.06), m.brass, false)
	L.box(holder, "papers_reader_board", Vector3(-26.22, 1.36, READER_POS.z), Vector3(0.08, 0.56, 0.9), m.iron, false)
	L.box(holder, "papers_reader_slot", Vector3(-26.4, 1.085, READER_POS.z), Vector3(0.2, 0.02, 0.2), m.dark, false)
	var paper := L.box(holder, "papers_reader_paper", Vector3(-26.27, 1.36, READER_POS.z), Vector3(0.012, 0.42, 0.66), m.paper, false)
	rt.reader_slip_paper = paper
	rt.reader_slip = _label(holder, Vector3(-26.285, 1.36, READER_POS.z), -PI * 0.5, "", Color("2a1e1a"), 30, 0.0028)
	(rt.reader_slip as Label3D).outline_size = 0
	(rt.reader_slip as Label3D).visible = false
	# The glass eye and the record lamp on top of the back board.
	L.cylinder(holder, "papers_reader_neck", Vector3(-26.2, 1.69, READER_POS.z), 0.03, 0.1, m.brass, false, 6)
	var eye := _sphere(holder, "papers_reader_eye", Vector3(-26.2, 1.78, READER_POS.z), 0.085, m.eye_idle)
	rt.reader_eye = eye
	L.cylinder(holder, "papers_reader_lamp_post", Vector3(-26.22, 1.72, READER_POS.z - 0.34), 0.02, 0.16, m.brass, false, 6)
	rt.record_bulb = _sphere(holder, "papers_reader_record_bulb", Vector3(-26.22, 1.84, READER_POS.z - 0.34), 0.06, m.dead)
	rt.record_light = _omni(holder, Vector3(-26.56, 1.95, READER_POS.z - 0.34), Color("ffb04a"), 0.0, 3.4)
	rt.reader_light = _omni(holder, Vector3(-26.1, 1.9, READER_POS.z), Color("cfefff"), 0.0, 4.2)
	var disc := L.cylinder(holder, "papers_seal_reader", READER_SEAL_POS, 0.085, 0.03, m.seal, false, 16)
	disc.visible = false
	rt.seal_prop_reader = disc
	var lock := L.box(holder, "papers_reader_lock", Vector3(-26.36, 1.115, READER_POS.z), Vector3(0.22, 0.04, 0.08), m.brass, false)
	lock.visible = false
	rt.reader_lock = lock
	_label(holder, Vector3(-26.01, 2.51, GATE_S_Z), -PI * 0.5, "SEAL READER  •  UNATTENDED", Color("bfefff"), 24, 0.0028)
	# Entry shutters in the west face for both lanes.
	rt.gate_staffed = _roll_shutter(holder, "papers_gate_staffed",
		Vector3(-25.94, GATE_H * 0.5, GATE_N_Z), Vector3(0.12, GATE_H, GATE_N_W), m.iron, true)
	rt.gate_reader = _roll_shutter(holder, "papers_gate_reader",
		Vector3(-25.94, GATE_H * 0.5, GATE_S_Z), Vector3(0.12, GATE_H, GATE_S_W), m.iron, true)


static func _build_store(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Shelf and Brannoc's waiting courier parcel in the back room.
	L.box(holder, "papers_shelf", Vector3(-20.85, 0.45, PART_Z), Vector3(0.5, 0.9, 2.6), m.timber)
	L.box(holder, "papers_parcel", PARCEL_POS, Vector3(0.5, 0.32, 0.84), m.timber, false)
	L.box(holder, "papers_parcel_band", PARCEL_POS + Vector3(0.0, 0.0, 0.0), Vector3(0.52, 0.06, 0.12), m.brass, false)
	var lid := Node3D.new()
	lid.name = "papers_parcel_lid"
	lid.position = Vector3(-20.66, 1.22, PART_Z)
	holder.add_child(lid)
	L.box(lid, "parcel_lid", Vector3(-0.24, 0.0, 0.0), Vector3(0.48, 0.05, 0.88), m.timber, false)
	rt.parcel_lid = lid
	var contents := Node3D.new()
	contents.name = "papers_parcel_contents"
	contents.position = Vector3(-20.9, 1.22, PART_Z)
	holder.add_child(contents)
	L.cylinder(contents, "parcel_flask", Vector3(0.0, 0.1, 0.22), 0.07, 0.18, m.brass, false, 10)
	L.cone(contents, "parcel_flask_neck", Vector3(0.0, 0.24, 0.22), 0.045, 0.02, 0.1, m.brass, 8)
	L.cylinder(contents, "parcel_tin", Vector3(0.0, 0.07, -0.18), 0.09, 0.14, m.iron, false, 10)
	contents.visible = false
	rt.parcel_contents = contents
	# Address tag on the shelf edge.
	L.box(holder, "papers_tag", Vector3(-21.16, 0.98, PART_Z), Vector3(0.02, 0.16, 0.42), m.paper, false)
	var tag := _label(holder, Vector3(-21.175, 0.98, PART_Z), -PI * 0.5, "TULL, B.", Color("2a1e1a"), 20, 0.0026)
	tag.outline_size = 0
	# Store lamp, off until the lane opens.
	L.cylinder(holder, "papers_store_cord", Vector3(STORE_LAMP.x, 2.44, STORE_LAMP.z), 0.015, 0.32, m.iron, false, 6)
	var sbulb := _sphere(holder, "papers_store_bulb", STORE_LAMP, 0.08, m.dead)
	rt.store_bulb = sbulb
	rt.store_light = _omni(holder, STORE_LAMP + Vector3(0, -0.15, 0), Color("ffe1b0"), 0.0, 6.0)
	_label(holder, Vector3(-20.63, 1.95, PART_Z), -PI * 0.5, "COURIER PARCELS", Color("ffe2b0"), 28, 0.0034)
