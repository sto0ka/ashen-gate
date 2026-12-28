extends RefCounted

## Chapter XV (ch15_watch): the early witness and Seraphina's signed account.
##
## Two optional, connected beats on the north-west side of Toll Street Square:
##   1. Maren Holme, a neighbour from Coil Lane who slipped out before both
##      errands (the West Ward list and East Arsenal seal) are finished. She
##      tells Caelen where the Watch is looking right now, and, if Seraphina
##      confessed in the Kiln, points him to a sealed packet waiting at the
##      Watch House filing window beside the Tribunal wall.
##   2. Seraphina's signed account of the Lower Ward list (which also names
##      Caelen's work on the Great Lock, matching kiln_confession,
##      lockyard_mercy_notch, Remembrance "lock" == "mark" and ch6_register
##      column_choice). Only present when "kiln_confession" is in story_flags.
##      After reading it, Caelen can HOLD E on the left to FILE it with Rusk
##      or HOLD E on the right to WITHHOLD it. Walking away leaves it open ("").
##
## Consequences when FILED ("file"):
##   - A bright Watch broadsheet drops above the filing window naming both
##     authors (S. Vant and Caelen); the street curfew sweep shifts off the
##     Bookbinder's crossing onto the broadsheet.
##   - In the West Ward, the Watch-Globe swings east toward the square and
##     manual blind-mode lane patrols are recalled to the Watch House.
##   - In the Tribunal, the sweep no longer silences the dock and Rusk
##     acknowledges both authors on one sheet.
##   - Price: the Watch drops an iron portcullis grate across the north mouth
##     of the West Storm Drain culvert, closing Caelen's quiet back way under
##     the cordon (main checkpoint and east roof walk stay open, and the
##     culvert jewel remains reachable from the south taproom stairs).
##
## Consequences when WITHHELD ("withhold") or SKIPPED (""):
##   - Zero new hazards, zero closed passages; existing protection routes stand.
##
## Durable state on ch15_watch (flat, JSON-safe, defensively read):
##   early_witness: bool
##   account_choice: "" | "file" | "withhold"

const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")

const CHAPTER := "ch15_watch"
const META_KEY := &"watch_account"
const GROUP := "watch_account"

const FILE := "file"
const WITHHOLD := "withhold"
const CHOICES := [FILE, WITHHOLD]

# North-west corner of Toll Street Square, clear of Night Ferry (z -9.65..-5.15),
# gas junction (-4.3, -7.4), west lamp (-4.25, -11), west column (-3.9, -13),
# Brand's echo (-6, 4), Tribunal gate (0, -15.6) and Expedition road (8, -14).
const WITNESS_POS := Vector3(-10.5, 0.0, -11.3)
const WITNESS_USE := Vector3(-9.6, 0.0, -11.2)
const WITNESS_REACH := 1.75

const DESK_POS := Vector3(-6.4, 0.0, -15.1)
const DESK_REACH_X := 1.35
const DESK_MIDDLE := 0.24
const DESK_LEAVE := 5.5
const HOLD_TIME := 1.2

# North mouth of the West Storm Drain stairwell (west_paving ends at z = 5.0).
const GRATE_POS := Vector3(-10.0, 0.0, 5.15)
const GUARD_SHEET_POS := Vector3(3.22, 1.45, 17.9)
const SWEEP_HOLD_POS := Vector3(-6.4, 0.0, -13.4)

const MAREN_COL := Color("e6c89c")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")
const SERA_COL := Color("ffcd96")
const WATCH_COL := Color("9fb4d8")
const WARM_LAMP := Color("ffb866")
const RED_LAMP := Color("ff5c42")
const SHEET_PAPER := Color("efe4c8")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"account_choice": "",
		"early_witness": false,
	}


static func choice(st: Dictionary) -> String:
	var v: Variant = st.get("account_choice", "")
	return v if v is String and v in CHOICES else ""


static func filed(st: Dictionary) -> bool:
	return choice(st) == FILE


static func has_account(game) -> bool:
	if game == null or not (game.get("story_flags") is Array):
		return false
	return (game.story_flags as Array).has("kiln_confession")


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	var rt: Dictionary = game.level_root.get_meta(META_KEY)
	return rt if is_instance_valid(rt.get("holder")) else {}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	_defaults(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).queue_free()
	var holder := Node3D.new()
	holder.name = "WatchAccount"
	root.add_child(holder)
	var rt := {
		"holder": holder,
		"clock": 0.0,
		"read": false,
		"arm": "",
		"hold": 0.0,
		"said": [],
		"mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	_build_witness(holder, rt)
	_build_desk(holder, rt)
	_build_broadsheet(holder, rt)
	_build_culvert_grate(holder, rt)
	_build_guard_sheet(holder, rt)
	_sync(game, st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.clock = float(rt.clock) + dt
	if _account_open(game, st):
		var p := _player_pos(game)
		if bool(rt.read) and (game.hp <= 0 or _flat(p, DESK_POS) > DESK_LEAVE):
			_cancel_group(game)
			rt.read = false
			rt.arm = ""
			rt.hold = 0.0
		if str(rt.arm) != "":
			if bool(game.get("unpick_held")) and game.hp > 0 and _desk_side(game) == str(rt.arm):
				rt.hold = minf(1.0, float(rt.hold) + dt / HOLD_TIME)
				if float(rt.hold) >= 1.0:
					_commit(game, st, rt)
			else:
				rt.arm = ""
				rt.hold = 0.0
				game._message("THE ACCOUNT IS STILL IN YOUR HAND", 2.2)
		elif float(rt.hold) > 0.0:
			rt.hold = 0.0
	else:
		rt.arm = ""
		rt.hold = 0.0
	_sync(game, st, rt)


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

	# 1. Early witness (Maren Holme).
	if _witness_present(st) and _near(p, WITNESS_USE, WITNESS_REACH):
		return _witness_interact(game, st, rt, use)

	# 2. Watch House filing window (Seraphina's signed account).
	var side := _desk_side(game)
	if side != "":
		return _desk_interact(game, st, rt, side, use)

	# 3. Sealed culvert notice (only after filing).
	if filed(st) and _near(p, GRATE_POS + Vector3(0.0, 0.0, -0.7), 1.8):
		if use:
			game._message("CULVERT SEALED BY ORDER OF RUSK  •  USE THE GATE OR ROOFS", 3.6)
		return "CULVERT SEALED  •  S. VANT AND CAELEN"

	return ""


# =============================================================================
# State & knowledge helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	st["account_choice"] = choice(st)
	var ew: Variant = st.get("early_witness", false)
	st["early_witness"] = bool(ew) if (ew is bool or ew is int or ew is float) else false


static func _witness_present(st: Dictionary) -> bool:
	if bool(st.get("verdict_done", false)):
		return false
	var both_done := bool(st.get("ward_done", false)) and bool(st.get("arsenal_done", false))
	return not both_done or bool(st.get("early_witness", false))


static func _account_open(game, st: Dictionary) -> bool:
	return has_account(game) and choice(st) == "" and not bool(st.get("verdict_done", false))


static func _both_errands(st: Dictionary) -> bool:
	return bool(st.get("ward_done", false)) and bool(st.get("arsenal_done", false))


static func _blind(game) -> bool:
	var states: Variant = game.get("level_states")
	if states is Dictionary:
		var flesh: Variant = (states as Dictionary).get("ch14_flesh", {})
		if flesh is Dictionary:
			return str((flesh as Dictionary).get("core_choice", "")) == "blind"
	return false


static func _heart(game) -> String:
	var states: Variant = game.get("level_states")
	if states is Dictionary:
		var orch: Variant = (states as Dictionary).get("ch5_orchard", {})
		if orch is Dictionary:
			var h := str((orch as Dictionary).get("heart_choice", ""))
			if h in ["caelen", "ilse"]:
				return h
	return ""


static func _column(game) -> String:
	var states: Variant = game.get("level_states")
	if states is Dictionary:
		var reg: Variant = (states as Dictionary).get("ch6_register", {})
		if reg is Dictionary:
			var c := str((reg as Dictionary).get("column_choice", ""))
			if c in ["sign", "blank"]:
				return c
	return ""


static func _has_notch(game) -> bool:
	return game != null and game.get("story_flags") is Array and (game.story_flags as Array).has("lockyard_mercy_notch")


static func _mark_filed(game) -> bool:
	return Remembrance.fact(game, "lock") == "mark"


static func _reduced_motion(game) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get("reduced_motion", false))


static func _reduced_effects(game) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get("reduced_effects", false))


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
	return Vector3(0.0, -100.0, 0.0)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _near(p: Vector3, at: Vector3, r: float) -> bool:
	return _flat(p, at) <= r and absf(p.y - at.y) < 1.8


static func _desk_side(game) -> String:
	var p := _player_pos(game) - DESK_POS
	if absf(p.x) > DESK_REACH_X or p.z < 0.45 or p.z > 2.1 or absf(p.y) > 1.0:
		return ""
	if absf(p.x) <= DESK_MIDDLE:
		return "middle"
	return FILE if p.x < 0.0 else WITHHOLD


# =============================================================================
# Interactions: early witness (Maren Holme)
# =============================================================================

static func _witness_interact(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	var first := not bool(st.get("early_witness", false))
	if use:
		if first:
			st["early_witness"] = true
			_witness_first(game, st, rt)
			_sync(game, st, rt)
		else:
			_witness_again(game, st, rt)
	return "[ E ] SPEAK TO MAREN HOLME" if first else "[ E ] SPEAK TO MAREN AGAIN"


static func _witness_first(game, st: Dictionary, rt: Dictionary) -> void:
	_cancel_group(game)
	game._sound_at("step", WITNESS_POS + Vector3.UP * 0.5, 1.2)
	var ward_done := bool(st.get("ward_done", false))
	var arsenal_done := bool(st.get("arsenal_done", false))
	var blind := _blind(game)
	var account := has_account(game)
	var done := choice(st)

	_say(game, rt, "MAREN HOLME", "Keep down by the stone. I came out of Coil Lane ahead of the rest.", 4.0, MAREN_COL)
	if ward_done and arsenal_done:
		_say(game, rt, "MAREN HOLME", "The lane's empty and you have the seal. The court doors are open. Go on in. We're right behind you.", 4.6, MAREN_COL)
		return
	if not ward_done and not arsenal_done:
		if blind:
			_say(game, rt, "MAREN HOLME", "Orla is already in the dock. Two Watch patrols hold the west lane, and the street sweep walks right across the court steps.", 5.0, MAREN_COL)
		else:
			_say(game, rt, "MAREN HOLME", "Orla is already in the dock. Every lamp in the west lane has an eye on our cellar door, and the sweep walks the street at the bell.", 5.0, MAREN_COL)
	elif ward_done and not arsenal_done:
		_say(game, rt, "MAREN HOLME", "The lane emptied and my neighbours are waiting by the wall. We still need the seal from the east yard, and the sweep keeps walking the street.", 5.0, MAREN_COL)
	elif arsenal_done and not ward_done:
		_say(game, rt, "MAREN HOLME", "You've got the seal. My neighbours are still behind the west cellar door.", 5.0, MAREN_COL)

	if not arsenal_done:
		_say(game, rt, "MAREN HOLME", "West ward. Look down past the gutter by the flag. See where he's worn the paint off? That's where he puts the box.", 6.0, MAREN_COL)

	if account and done == "":
		_say(game, rt, "MAREN HOLME", "A runner from the Register left a sealed packet for you at Rusk's filing window beside the court wall. Seraphina Vant's wax is on it.", 5.2, MAREN_COL)
		_say(game, rt, "MAREN HOLME", "If Rusk gets a real name to chase, he pulls his lanterns off our lane and posts them after the authors instead. If you keep it back, we cross in the dark.", 5.4, MAREN_COL)
		game._message("MAREN HOLME  •  A PACKET WAITS AT THE FILING WINDOW", 4.5)
	elif account and done == FILE:
		_say(game, rt, "MAREN HOLME", "You already filed the packet. The sweep pulled off our street and the west globe turned east. They put your name up on the wall instead.", 5.0, MAREN_COL)
	elif account and done == WITHHOLD:
		_say(game, rt, "MAREN HOLME", "You kept Seraphina's sheet back. Fair enough. We crossed in the dark all the same." if ward_done else "You kept Seraphina's sheet back. Fair enough. We'll slip past the sweep the old way.", 4.4, MAREN_COL)
	else:
		if not ward_done:
			_say(game, rt, "MAREN HOLME", "Nothing turns Rusk's eyes off our lane unless you snuff the four gaslamps and turn the globe, or lower the old roof awnings.", 5.0, MAREN_COL)
		else:
			_say(game, rt, "MAREN HOLME", "Wait for the bell if you cut the gas by the bookbinder, and fetch the seal from the east yard.", 4.6, MAREN_COL)
		game._message("MAREN HOLME  •  WATCH THE SWEEP ON THE LANE", 4.0)

	_caelen_or_ilse(game, rt,
		"Stay under the porch until the door opens.",
		"He points to the wall behind her and holds up two fingers. Stay here until the court opens.")


static func _witness_again(game, st: Dictionary, rt: Dictionary) -> void:
	if _group_live(game):
		return
	var done := choice(st)
	if _both_errands(st):
		_say(game, rt, "MAREN HOLME", "The court doors are open. Go on in. The ward is right behind you.", 3.8, MAREN_COL)
		return
	if done == FILE:
		_say(game, rt, "MAREN HOLME", "The sweep pulled north onto your broadsheet. The west lane is quieter now, though they barred the storm drain against you.", 4.8, MAREN_COL)
	elif done == WITHHOLD and not bool(st.get("ward_done", false)):
		_say(game, rt, "MAREN HOLME", "No names given to Rusk. Snuff the lane lamps or pull the awnings down, and we will reach court unseen.", 4.6, MAREN_COL)
	elif done == "" and has_account(game):
		_say(game, rt, "MAREN HOLME", "Seraphina's packet is still on the sill by the Tribunal wall. File it to draw the Watch off us, or keep it back.", 4.8, MAREN_COL)
	elif bool(st.get("ward_done", false)):
		_say(game, rt, "MAREN HOLME", "The west lane is safe now. Only the command seal in the east yard left.", 4.0, MAREN_COL)
	else:
		_say(game, rt, "MAREN HOLME", "The globe and the four lamps watch the west cellar. Darken the lane, or drop the roof awnings.", 4.4, MAREN_COL)


# =============================================================================
# Interactions: Watch House filing window (Seraphina's signed account)
# =============================================================================

static func _desk_interact(game, st: Dictionary, rt: Dictionary, side: String, use: bool) -> String:
	var done := choice(st)
	if done == FILE:
		if use and not _group_live(game):
			_caelen_or_ilse(game, rt,
				"Both names are on the wall now. The culvert behind us is barred.",
				"He reads the fresh broadsheet once and does not touch it. Both names are up there.")
		return "[ E ] READ THE WATCH BROADSHEET"
	if done == WITHHOLD:
		if use and not _group_live(game):
			_caelen_or_ilse(game, rt,
				"Still folded in my coat. Rusk does not have her name or mine.",
				"He taps his coat pocket. The sheet stays with him.")
		return "[ E ] CHECK THE CLOSED SHUTTER"
	if not has_account(game):
		return ""
	if bool(st.get("verdict_done", false)):
		return "THE FILING WINDOW IS SHUT"

	if not bool(rt.read):
		if use:
			_read_account(game, rt)
		return "[ E ] READ SERAPHINA'S ACCOUNT"
	if side == "middle":
		if use:
			_read_account(game, rt)
		return "FILE TO RUSK ON THE LEFT  •  WITHHOLD ON THE RIGHT"
	if use and str(rt.arm) == "":
		rt.arm = side
		rt.hold = 0.0
		game._sound_at("step", DESK_POS + Vector3.UP, 1.4)
	if str(rt.arm) != "":
		return "FILING WITH RUSK  •  LET GO TO STOP" if str(rt.arm) == FILE else "WITHHOLDING THE ACCOUNT  •  LET GO TO STOP"
	return "[ HOLD E ] FILE ACCOUNT WITH RUSK" if side == FILE else "[ HOLD E ] WITHHOLD THE ACCOUNT"


static func _read_account(game, rt: Dictionary) -> void:
	_cancel_group(game)
	rt.read = true
	game._sound_at("pickup", DESK_POS + Vector3.UP, 1.0)
	var notch := _has_notch(game)
	var mark := _mark_filed(game)
	var col := _column(game)

	var line1 := "A sworn account in Seraphina Vant's clerk hand, sealed to Caelen: she wrote the Lower Ward list, struck her sister from the first page, and substituted a family to keep the count."
	var line2 := ""
	if notch and mark:
		line2 = "Under her signature she names you too: the hairline notch cut into the Great Lock's governor tooth, and your maker's mark filed clean off the brass."
	elif notch:
		line2 = "Under her signature she names you too: the hairline notch you filed into the Great Lock's governor tooth so it would slip after a few tolls."
	elif mark:
		line2 = "Under her signature she names you as the locksmith who built the Great Lock and filed his own mark off its plate."
	else:
		line2 = "Under her signature she names you as the locksmith who built the Great Lock and cut its wards."

	var line3 := ""
	match col:
		"sign":
			line3 = "At the foot she adds: you already put your hand beside mine at the Register. Hand this through Rusk's slot if you want the Watch on us instead of the lane."
		"blank":
			line3 = "At the foot she adds: you left your line blank at my desk, so I will not file this for you. Drop it to Rusk or keep it in your coat."
		_:
			line3 = "At the foot she adds: I would not put your name before a magistrate without asking. Drop it to Rusk to pull the Watch onto us, or keep it back."

	_say(game, rt, "SERAPHINA'S ACCOUNT", line1, 5.2, SERA_COL)
	_say(game, rt, "SERAPHINA'S ACCOUNT", line2, 5.0, SERA_COL)
	_say(game, rt, "SERAPHINA'S ACCOUNT", line3, 5.2, SERA_COL)
	game._message("LEFT TO FILE WITH RUSK  •  RIGHT TO WITHHOLD  •  OR WALK ON", 5.0)


static func _commit(game, st: Dictionary, rt: Dictionary) -> void:
	var picked := str(rt.arm)
	rt.arm = ""
	rt.hold = 0.0
	if choice(st) != "" or not (picked in CHOICES):
		return
	# Commit durable state first, before moving collision or playing effects.
	st["account_choice"] = picked
	_cancel_group(game)

	if picked == FILE:
		_recall_ward_patrols(game)
		_sync(game, st, rt)
		game._sound_at("bell", DESK_POS + Vector3.UP * 2.4, 0.88)
		game._sound_at("iron_release", GRATE_POS + Vector3.UP * 1.4, 0.78)
		if not _reduced_motion(game):
			game.camera_shake = maxf(float(game.camera_shake), 0.05)
		var notch_clause := " and the notch I cut in the Great Lock" if _has_notch(game) else " and my work on the Great Lock"
		var body := "I pushed Seraphina's signed account through the brass slot under the Tribunal wall. Her confession" + notch_clause + ", both of us on one sheet. The clerk's bell rang twice, a fresh broadsheet dropped onto the stone with both our names, and the street sweep swung north onto the wall."
		body += " In the west ward the Watch-Globe turned east toward the square, giving the neighbours breathing room. Down at the west stairs, an iron grate slammed across the storm drain. No quiet way back under the cordon for me now."
		game._story_event("watch_account_file", "BOTH NAMES ON ONE SHEET", body, "FILED WITH RUSK  •  THE WATCH TURNS NORTH")
		_banner(game, "FILED WITH RUSK  •  THE WATCH TURNS TO THE AUTHORS", RED_LAMP)
		_caelen_or_ilse(game, rt,
			"Both names in Rusk's drawer. At least the lane has room to breathe.",
			"He slid the sheet through the slot and did not pull his hand back. Both names are in Rusk's drawer now.")
	else:
		_sync(game, st, rt)
		game._sound_at("step", DESK_POS + Vector3.UP, 0.75)
		var body := "I folded Seraphina's signed account back into my coat and drew the iron shutter across the filing slot. Rusk will not get her name or mine from this window. The curfew sweep still walks the lane, so we will get the neighbours across the hard way, in the dark."
		game._story_event("watch_account_withhold", "KEPT OUT OF THE LEDGER", body, "ACCOUNT WITHHELD  •  THE DARK ROUTE STANDS")
		_banner(game, "ACCOUNT WITHHELD  •  THE DARK ROUTE STANDS", WATCH_COL)
		_caelen_or_ilse(game, rt,
			"Rusk doesn't get her page. We do this the dark way.",
			"He folded the sheet into his coat and shut the brass slide. Rusk won't see it.")

	game._on_checkpoint_reached("watch_account", "The Watch Filing Window")


## When the Watch pulls onto the two authors, recall blind-mode lane patrols.
static func _recall_ward_patrols(game) -> void:
	if game == null or not (game.get("enemies") is Array):
		return
	for e: Variant in game.enemies:
		if is_instance_valid(e) and e is CharacterBody3D:
			var id := str((e as Node).get_meta("id", ""))
			if id.begins_with("ward_watch_patrol_"):
				(e as Node).set_meta("dormant", true)
				(e as Node3D).visible = false
				(e as CharacterBody3D).collision_layer = 0


# =============================================================================
# Voices & feedback
# =============================================================================

static func _say(game, rt: Dictionary, speaker: String, line: String, seconds: float, color: Color) -> void:
	if rt.has("said"):
		(rt.said as Array).append([speaker, line])
	var n: Variant = game.get("narrative")
	if is_instance_valid(n):
		if n.has_method("play_sequence"):
			n.play_sequence([{"speaker": speaker, "line": line, "duration": seconds, "color": color}], GROUP)
		elif n.has_method("say"):
			n.say(speaker, line, seconds, color)


static func _caelen_or_ilse(game, rt: Dictionary, caelen_line: String, ilse_line: String) -> void:
	var h := _heart(game)
	if h == "caelen":
		_say(game, rt, "ILSE", ilse_line, 4.2, ILSE_COL)
	else:
		_say(game, rt, "CAELEN", caelen_line, 4.0, CAELEN_COL)


static func _cancel_group(game) -> void:
	var n: Variant = game.get("narrative")
	if is_instance_valid(n) and n.has_method("cancel_group"):
		n.cancel_group(GROUP)


static func _group_live(game) -> bool:
	var n: Variant = game.get("narrative")
	return is_instance_valid(n) and n.has_method("is_group_live") and bool(n.is_group_live(GROUP))


static func _banner(game, text: String, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if is_instance_valid(n) and n.has_method("show_style_banner"):
		n.show_style_banner(text, color)


# =============================================================================
# Visual sync
# =============================================================================

static func _sync(game, st: Dictionary, rt: Dictionary) -> void:
	var done := choice(st)
	var is_filed := done == FILE
	var is_withheld := done == WITHHOLD
	var open := _account_open(game, st)
	var sweeping := float(st.get("watch_phase", 0.0)) >= 0.75 and str(st.get("verdict_choice", "")) != "seal"

	# 1. Early witness (Maren Holme).
	var maren_here := _witness_present(st)
	var w_root: Node3D = rt.get("witness_root")
	if is_instance_valid(w_root):
		w_root.visible = maren_here
	var w_crate: StaticBody3D = rt.get("witness_crate")
	if is_instance_valid(w_crate):
		w_crate.collision_layer = L.LAYER_WORLD if maren_here else 0
	var w_lamp: OmniLight3D = rt.get("witness_lamp")
	var w_glow: Node3D = rt.get("witness_glow")
	var duck := sweeping and not is_filed
	if is_instance_valid(w_lamp):
		w_lamp.visible = maren_here
		w_lamp.light_energy = 0.0 if duck else (1.55 if not bool(st.get("early_witness", false)) else 1.0)
	if is_instance_valid(w_glow):
		w_glow.visible = maren_here and not duck
	var w_figure: Node3D = rt.get("witness_figure")
	if is_instance_valid(w_figure):
		w_figure.position.y = -0.14 if duck else 0.0

	# 2. Watch House filing window & packet animation.
	var shutter: Node3D = rt.get("shutter")
	if is_instance_valid(shutter):
		shutter.position.y = 1.56 if open else 1.24
	var packet: Node3D = rt.get("packet")
	if is_instance_valid(packet):
		packet.visible = open
		if open:
			var t := smoothstep(0.0, 1.0, float(rt.hold))
			var base := Vector3(0.0, 1.02, 0.04)
			if str(rt.arm) == FILE:
				packet.position = base.lerp(Vector3(-0.56, 1.06, -0.22), t)
			elif str(rt.arm) == WITHHOLD:
				packet.position = base.lerp(Vector3(0.58, 1.08, 0.34), t)
			else:
				packet.position = base
	var d_lamp: OmniLight3D = rt.get("desk_lamp")
	if is_instance_valid(d_lamp):
		if open:
			var pulse := 0.0 if _reduced_effects(game) else 0.25 * sin(float(rt.clock) * 2.4)
			d_lamp.light_energy = 1.9 + pulse
			d_lamp.light_color = WARM_LAMP
		elif is_filed:
			d_lamp.light_energy = 2.6
			d_lamp.light_color = RED_LAMP
		elif is_withheld:
			d_lamp.light_energy = 0.35
			d_lamp.light_color = WATCH_COL
		else:
			d_lamp.light_energy = 0.0
	for tag: Label3D in rt.get("desk_tags", []):
		if is_instance_valid(tag):
			tag.visible = open and bool(rt.read)
	var d_header: Label3D = rt.get("desk_header")
	if is_instance_valid(d_header):
		if is_filed:
			d_header.text = "FILED  •  BOTH AUTHORS"
		elif is_withheld:
			d_header.text = "WINDOW SHUT"
		elif open:
			d_header.text = "SERAPHINA'S PACKET"
		else:
			d_header.text = "MAGISTRATE'S DROP"

	# 3. Illuminated Wanted Broadsheet (visible ONLY when filed).
	var board: Node3D = rt.get("broadsheet")
	if is_instance_valid(board):
		board.visible = is_filed
	var b_lamp: OmniLight3D = rt.get("broadsheet_lamp")
	if is_instance_valid(b_lamp):
		b_lamp.visible = is_filed
		var flicker := 0.0 if _reduced_effects(game) else 0.2 * sin(float(rt.clock) * 5.0)
		b_lamp.light_energy = 2.5 + flicker

	# 4. West Storm Drain iron portcullis grate (solid & visible ONLY when filed).
	var grate: Node3D = rt.get("grate_root")
	if is_instance_valid(grate):
		grate.visible = is_filed
	var grate_col: StaticBody3D = rt.get("grate_col")
	if is_instance_valid(grate_col):
		grate_col.collision_layer = L.LAYER_WORLD if is_filed else 0
	var grate_lamp: OmniLight3D = rt.get("grate_lamp")
	if is_instance_valid(grate_lamp):
		grate_lamp.visible = is_filed

	# 5. Guard booth warrant sheet (visible ONLY when filed).
	var g_sheet: Node3D = rt.get("guard_sheet")
	if is_instance_valid(g_sheet):
		g_sheet.visible = is_filed


# =============================================================================
# Materials & builders
# =============================================================================

static func _mat(color: Color, glow := 0.0, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = color
	mt.roughness = rough
	mt.metallic = metal
	if glow > 0.0:
		mt.emission_enabled = true
		mt.emission = color
		mt.emission_energy_multiplier = glow
	return mt


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats if game != null and game.get("mats") is Dictionary else {}
	return {
		"timber": gm.get("timber", _mat(Color("5b4231"))),
		"dark": gm.get("dark", _mat(Color("242228"))),
		"iron": gm.get("iron", _mat(Color("2c3037"), 0.0, 0.48, 0.8)),
		"brass": gm.get("brass", _mat(Color("d8ae68"), 0.0, 0.34, 0.82)),
		"stone": gm.get("stone", _mat(Color("605c56"))),
		"paper": _mat(SHEET_PAPER, 0.18, 0.9),
		"wax": _mat(Color("a82c2c"), 0.2, 0.55),
		"coat": _mat(Color("4c5666"), 0.0, 0.88),
		"shawl": _mat(Color("8a6a4a"), 0.0, 0.9),
		"skin": _mat(Color("9c735a"), 0.0, 0.78),
		"hair": _mat(Color("6d6764"), 0.0, 0.9),
		"warm_glow": _mat(WARM_LAMP, 2.0, 0.3),
		"red_glow": _mat(RED_LAMP, 2.4, 0.3),
		"ink": _mat(Color("161218"), 0.0, 0.95),
	}


static func _omni(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = color
	lt.light_energy = energy
	lt.omni_range = reach
	lt.shadow_enabled = false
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


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 28, px := 0.0045) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.rotation.y = rot_y
	lb.font_size = size
	lb.pixel_size = px
	lb.modulate = color
	lb.outline_size = 6
	parent.add_child(lb)
	return lb


static func _build_witness(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var root := Node3D.new()
	root.name = "EarlyWitness"
	root.position = WITNESS_POS
	holder.add_child(root)
	rt["witness_root"] = root

	# Low shelter crate against the west terrace wall (x = -11.7).
	rt["witness_crate"] = L.box(root, "witness_crate", Vector3(-0.65, 0.3, 0.0), Vector3(0.6, 0.6, 0.6), m.timber)
	# Hooded tin lantern on the crate.
	L.box(root, "witness_lantern_base", Vector3(-0.55, 0.66, 0.14), Vector3(0.2, 0.12, 0.2), m.iron, false)
	L.box(root, "witness_lantern_hood", Vector3(-0.55, 0.92, 0.14), Vector3(0.24, 0.1, 0.24), m.iron, false)
	rt["witness_glow"] = L.cylinder(root, "witness_lantern_glow", Vector3(-0.55, 0.78, 0.14), 0.08, 0.2, m.warm_glow, false, 8)
	rt["witness_lamp"] = _omni(root, Vector3(-0.2, 1.05, 0.25), WARM_LAMP, 1.55, 6.0)

	# Maren Holme figure, facing south-east into the square.
	var fig := Node3D.new()
	fig.name = "MarenHolme"
	fig.rotation.y = 0.65
	root.add_child(fig)
	rt["witness_figure"] = fig
	L.cone(fig, "coat", Vector3(0.0, 0.62, 0.0), 0.29, 0.19, 0.82, m.coat, 10)
	L.cylinder(fig, "chest", Vector3(0.0, 1.1, 0.0), 0.19, 0.2, m.coat, false, 10)
	L.cone(fig, "shawl", Vector3(0.0, 1.17, 0.0), 0.3, 0.12, 0.24, m.shawl, 10)
	# A face under a pushed-back hood: grey hair, brows, eyes, nose, mouth.
	var face := _sphere(fig, "face", Vector3(0.0, 1.39, 0.04), 0.12, m.skin)
	face.scale = Vector3(0.88, 1.18, 0.95)
	var hair := _sphere(fig, "hair", Vector3(0.0, 1.42, 0.015), 0.125, m.hair)
	hair.scale = Vector3(1.0, 1.1, 0.95)
	var hood := _sphere(fig, "hood", Vector3(0.0, 1.4, -0.045), 0.165, m.coat)
	hood.scale = Vector3(1.0, 1.15, 0.8)
	for side: float in [-1.0, 1.0]:
		_sphere(fig, "eye", Vector3(side * 0.041, 1.405, 0.147), 0.014, m.ink)
		var brow := L.box(fig, "brow", Vector3(side * 0.041, 1.435, 0.15), Vector3(0.046, 0.009, 0.014), m.ink, false)
		brow.rotation.z = side * -0.16
		var arm := L.cylinder(fig, "sleeve", Vector3(side * 0.24, 0.97, 0.08), 0.062, 0.44, m.coat, false, 8)
		arm.rotation = Vector3(-0.5, 0.0, side * 0.12)
		_sphere(fig, "hand", Vector3(side * 0.22, 0.76, 0.2), 0.05, m.skin)
		L.box(fig, "boot", Vector3(side * 0.11, 0.08, 0.05), Vector3(0.13, 0.16, 0.28), m.iron, false)
	L.box(fig, "nose", Vector3(0.0, 1.38, 0.158), Vector3(0.022, 0.045, 0.028), m.skin, false)
	L.box(fig, "mouth", Vector3(0.0, 1.327, 0.146), Vector3(0.048, 0.009, 0.012), m.ink, false)
	preload("res://scripts/cast.gd").swap(fig, "maren", 1.6)

	# Subtle chalk tally on the west wall behind her (the neighbours' count).
	for i in 4:
		L.box(root, "chalk_mark", Vector3(-1.14, 1.4, -0.18 + float(i) * 0.09), Vector3(0.02, 0.24, 0.025), m.paper, false)
	var slash := L.box(root, "chalk_slash", Vector3(-1.14, 1.4, -0.05), Vector3(0.02, 0.36, 0.025), m.paper, false)
	slash.rotation.x = 0.85


static func _build_desk(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var spot := Node3D.new()
	spot.name = "WatchFilingWindow"
	spot.position = DESK_POS
	holder.add_child(spot)
	rt["desk_root"] = spot

	# Solid clerk's counter flush against the south Tribunal wall.
	L.box(spot, "filing_counter", Vector3(0.0, 0.48, 0.0), Vector3(2.0, 0.96, 0.7), m.timber)
	L.box(spot, "filing_sill", Vector3(0.0, 0.98, 0.04), Vector3(2.12, 0.06, 0.78), m.brass, false)

	# Recessed iron grille window & sliding shutter on the wall face (z = -0.35).
	L.box(spot, "window_frame", Vector3(0.0, 1.42, -0.36), Vector3(1.5, 0.9, 0.14), m.iron, false)
	for i in 5:
		L.cylinder(spot, "window_bar", Vector3(-0.56 + float(i) * 0.28, 1.42, -0.26), 0.024, 0.82, m.iron, false, 6)
	rt["shutter"] = L.box(spot, "window_shutter", Vector3(0.0, 1.24, -0.3), Vector3(1.38, 0.44, 0.05), m.dark, false)

	# Left side: brass Magistrate's drop slot (FILE).
	L.box(spot, "drop_plate", Vector3(-0.6, 1.03, -0.14), Vector3(0.56, 0.04, 0.26), m.brass, false)
	L.box(spot, "drop_slot", Vector3(-0.6, 1.055, -0.14), Vector3(0.42, 0.02, 0.06), m.ink, false)
	# Right side: iron coat-clasp rest (WITHHOLD).
	L.box(spot, "clasp_tray", Vector3(0.6, 1.03, 0.08), Vector3(0.5, 0.04, 0.34), m.dark, false)
	L.cylinder(spot, "clasp_pin", Vector3(0.6, 1.08, 0.08), 0.03, 0.1, m.brass, false, 8)

	# Seraphina's folded signed packet (pale cream with crimson wax seal).
	var pkt := Node3D.new()
	pkt.name = "SeraphinaPacket"
	pkt.position = Vector3(0.0, 1.02, 0.04)
	spot.add_child(pkt)
	rt["packet"] = pkt
	L.box(pkt, "packet_sheet", Vector3.ZERO, Vector3(0.46, 0.03, 0.34), m.paper, false)
	L.box(pkt, "packet_ribbon", Vector3(0.0, 0.018, 0.0), Vector3(0.48, 0.008, 0.045), m.wax, false)
	L.cylinder(pkt, "packet_seal", Vector3(0.0, 0.024, 0.0), 0.055, 0.016, m.wax, false, 12)

	# Labels above the left/right halves (shown once read) and window header.
	var tags: Array[Label3D] = []
	tags.append(_label(spot, Vector3(-0.6, 1.28, -0.06), 0.0, "FILE TO RUSK", RED_LAMP, 24, 0.0038))
	tags.append(_label(spot, Vector3(0.6, 1.28, -0.06), 0.0, "WITHHOLD", WATCH_COL, 24, 0.0038))
	rt["desk_tags"] = tags
	rt["desk_header"] = _label(spot, Vector3(0.0, 1.98, -0.26), 0.0, "MAGISTRATE'S DROP", MAREN_COL, 26, 0.0042)

	# Overhead bracket lamp.
	L.box(spot, "desk_lamp_arm", Vector3(0.0, 2.25, -0.17), Vector3(0.08, 0.08, 0.74), m.iron, false)
	L.cylinder(spot, "desk_lamp_hood", Vector3(0.0, 2.18, 0.14), 0.18, 0.12, m.brass, false, 10)
	rt["desk_lamp"] = _omni(spot, Vector3(0.0, 2.02, 0.28), WARM_LAMP, 1.9, 6.5)


static func _build_broadsheet(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# High-contrast Watch broadsheet mounted on the Tribunal south wall above the desk.
	var board := Node3D.new()
	board.name = "AuthorsBroadsheet"
	board.position = Vector3(DESK_POS.x, 3.35, -15.5)
	holder.add_child(board)
	rt["broadsheet"] = board
	L.box(board, "board_frame", Vector3(0.0, 0.0, 0.0), Vector3(2.2, 1.5, 0.06), m.dark, false)
	L.box(board, "board_paper", Vector3(0.0, 0.0, 0.04), Vector3(1.98, 1.3, 0.02), m.paper, false)
	L.box(board, "board_rule", Vector3(0.0, 0.28, 0.06), Vector3(1.7, 0.035, 0.01), m.wax, false)
	_label(board, Vector3(0.0, 0.44, 0.07), 0.0, "WANTED BY THE WATCH", Color("7a1818"), 30, 0.0046)
	_label(board, Vector3(0.0, 0.02, 0.07), 0.0, "S. VANT  •  REGISTER\nCAELEN  •  LOCKSMITH", Color("18141c"), 26, 0.0044)
	_label(board, Vector3(0.0, -0.44, 0.07), 0.0, "CULVERT BARRED  •  BY ORDER", Color("5e1d1d"), 20, 0.004)
	rt["broadsheet_lamp"] = _omni(holder, Vector3(DESK_POS.x, 4.05, -14.7), RED_LAMP, 2.5, 9.5)


static func _build_culvert_grate(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var root := Node3D.new()
	root.name = "CulvertGrate"
	root.position = GRATE_POS
	holder.add_child(root)
	rt["grate_root"] = root

	# Solid iron portcullis spanning the north mouth of the West Storm Drain (x -11.78..-8.22).
	var col := StaticBody3D.new()
	col.name = "culvert_grate_collider"
	col.collision_layer = 0
	col.collision_mask = 0
	col.position = Vector3(0.0, 1.3, 0.0)
	root.add_child(col)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(3.55, 2.6, 0.24)
	cs.shape = sh
	col.add_child(cs)
	rt["grate_col"] = col

	L.box(root, "grate_top", Vector3(0.0, 2.52, 0.0), Vector3(3.58, 0.16, 0.22), m.iron, false)
	L.box(root, "grate_mid", Vector3(0.0, 1.25, 0.0), Vector3(3.55, 0.12, 0.18), m.iron, false)
	for i in 9:
		var bx := -1.6 + float(i) * 0.4
		L.cylinder(root, "grate_bar", Vector3(bx, 1.3, 0.0), 0.045, 2.55, m.iron, false, 8)
	# Notice plaque readable from both sides (north square & south stairs).
	L.box(root, "grate_plaque", Vector3(0.0, 1.55, 0.0), Vector3(1.5, 0.7, 0.24), m.paper, false)
	_label(root, Vector3(0.0, 1.55, -0.14), PI, "CULVERT SEALED\nS. VANT  •  CAELEN", Color("261414"), 24, 0.0042)
	_label(root, Vector3(0.0, 1.55, 0.14), 0.0, "CULVERT SEALED\nS. VANT  •  CAELEN", Color("261414"), 24, 0.0042)
	# Crimson Watch lantern atop the grate so the closure reads from across the square.
	L.cylinder(root, "grate_lantern_glow", Vector3(0.0, 2.78, 0.0), 0.16, 0.34, m.red_glow, false, 10)
	L.box(root, "grate_lantern_cap", Vector3(0.0, 2.98, 0.0), Vector3(0.42, 0.08, 0.42), m.iron, false)
	rt["grate_lamp"] = _omni(root, Vector3(0.0, 2.75, -0.5), RED_LAMP, 2.6, 9.0)


static func _build_guard_sheet(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var sheet := Node3D.new()
	sheet.name = "GuardBoothWarrant"
	sheet.position = GUARD_SHEET_POS
	holder.add_child(sheet)
	rt["guard_sheet"] = sheet
	L.box(sheet, "guard_paper", Vector3(0.0, 0.0, 0.0), Vector3(0.03, 0.72, 0.56), m.paper, false)
	_label(sheet, Vector3(-0.03, 0.02, 0.0), -PI * 0.5, "WANTED\nS. VANT\nCAELEN", Color("401414"), 22, 0.0036)
