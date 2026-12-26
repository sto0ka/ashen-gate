extends SceneTree

## Headless verification for Chapter XV (ch15_watch) watch_account:
## early witness (Maren Holme) and Seraphina's signed account (file / withhold).
##
## Run via:
##   TEST_TIMEOUT=170s nice -n 10 ./run-tests.sh tests/watch_account.gd

const L = preload("res://scripts/level_builder.gd")
const City = preload("res://scripts/chapters/chapter_15_watch.gd")
const Account = preload("res://scripts/chapters/watch_account.gd")
const Ward = preload("res://scripts/chapters/watch_ward.gd")
const Verdict = preload("res://scripts/chapters/watch_verdict.gd")
const Windows = preload("res://scripts/chapters/watch_windows.gd")
const Square = preload("res://scripts/chapters/watch_square.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Save = preload("res://scripts/save_system.gd")
const Chapters = preload("res://scripts/chapters/chapter_registry.gd")
const Echoes = preload("res://scripts/echoes/echoes.gd")

const DT := 1.0 / 60.0
const CH := "ch15_watch"

var game
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("WATCH ACCOUNT TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.08, pos.z)
	game.player.velocity = Vector3.ZERO


func _step(seconds: float) -> void:
	var n := maxi(1, int(ceil(seconds / DT)))
	for _i in n:
		game._update_puzzles(DT)


func _can_walk(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.38
	s.height = 1.65
	q.shape = s
	q.transform = Transform3D(Basis(), from)
	q.motion = to - from
	q.collision_mask = L.LAYER_WORLD
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= 0.99


func _load_city(state_overrides := {}, flags: Array = [], extra_levels := {}) -> Dictionary:
	game.story_flags.clear()
	game.journal_entries.clear()
	for f: String in flags:
		game.story_flags.append(f)
	game.level_states["ch4_hollow"] = {"customs_way": "filed", "lk_choice": ""}
	game.level_states["ch5_orchard"] = {"heart_choice": ""}
	game.level_states["ch6_register"] = {"column_choice": ""}
	game.level_states["ch12_house"] = {"house_choice": "keep"}
	game.level_states["ch14_flesh"] = {"core_choice": "blind", "core_done": true}
	for k: String in extra_levels:
		game.level_states[k] = (extra_levels[k] as Dictionary).duplicate(true)
	var st := Chapters.default_state(CH)
	st.merge(state_overrides, true)
	game.level_states[CH] = st
	game.hp = game.max_hp
	game.unpick_held = false
	game._load_chapter(CH, true, false)
	await _frames(3)
	return game._state()


func _said_text(rt: Dictionary) -> String:
	var out := ""
	for row: Array in rt.get("said", []):
		out += str(row[0]) + ": " + str(row[1]) + "\n"
	return out


func _speakers(rt: Dictionary) -> Array:
	var out: Array = []
	for row: Array in rt.get("said", []):
		out.append(str(row[0]))
	return out


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _plain(v: Variant) -> bool:
	if v is Object:
		return false
	if v is Array:
		for x: Variant in v:
			if not _plain(x):
				return false
	if v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			if not _plain(x):
				return false
	return true


func _ward_patrols_active() -> int:
	var count := 0
	for e: Variant in game.enemies:
		if is_instance_valid(e) and str((e as Node).get_meta("id", "")).begins_with("ward_watch_patrol_"):
			if not bool((e as Node).get_meta("dormant", false)) and (e as Node3D).visible:
				count += 1
	return count


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _frames(3)

	# =========================================================================
	# 1. No Kiln confession (old save): no account, only the early witness.
	#    Walkability, nearby prompt isolation, and zero default-route changes.
	# =========================================================================
	var st := await _load_city({"crossed": true}, [], {"ch14_flesh": {"core_choice": "blind", "core_done": true}})
	var rt := Account.runtime(game)
	_check(not rt.is_empty(), "watch_account runtime mounted")
	_check(str(st.get("account_choice", "")) == "" and not bool(st.get("early_witness", false)), "default state keys clean")
	_check(not Account.has_account(game), "no account without kiln_confession")
	_check(not (rt.packet as Node3D).visible and not (rt.broadsheet as Node3D).visible, "packet and broadsheet hidden without confession")
	_check(not (rt.grate_root as Node3D).visible and (rt.grate_col as StaticBody3D).collision_layer == 0, "culvert grate inactive in default run")
	_check((rt.witness_root as Node3D).visible, "early witness present before errands complete")

	# Real capsule walk checks from the central aisle to both stations and through the open drain mouth.
	_check(_can_walk(Vector3(0.0, 1.0, -9.0), Vector3(-6.4, 1.0, -10.5)), "walk clear from aisle to north-west bay")
	_check(_can_walk(Vector3(-6.4, 1.0, -10.5), Account.WITNESS_USE + Vector3(0.0, 1.0, 0.0)), "walk clear to Maren Holme")
	_check(_can_walk(Vector3(-6.4, 1.0, -10.5), Account.DESK_POS + Vector3(0.0, 1.0, 1.2)), "walk clear to Watch filing window")
	_check(_can_walk(Vector3(-6.4, 1.0, -13.6), Vector3(-7.0, 1.0, -13.6)), "walk clear across left half of desk")
	_check(_can_walk(Vector3(-6.4, 1.0, -13.6), Vector3(-5.8, 1.0, -13.6)), "walk clear across right half of desk")
	_check(_can_walk(Vector3(-10.0, 1.0, 3.6), Vector3(-10.0, 1.0, 5.4)), "culvert stair mouth open in default run")

	# Filing window offers nothing without confession.
	_place(Account.DESK_POS + Vector3(0.0, 0.0, 1.2))
	_check(City.interact(game, false) == "", "no desk prompt without kiln_confession")

	# Speak to Maren Holme without confession.
	_place(Account.WITNESS_USE)
	var m_prompt := City.interact(game, false)
	_check(m_prompt.contains("MAREN HOLME"), "early witness prompt offered: " + m_prompt)
	City.interact(game, true)
	_check(bool(st.early_witness), "speaking to Maren sets early_witness")
	_check(not _said_text(rt).contains("Seraphina"), "Maren must not mention Seraphina without kiln_confession")
	_check(_said_text(rt).contains("gaslamps") or _said_text(rt).contains("awnings"), "Maren gives lane advice without confession")

	# Existing nearby prompts are never shadowed.
	_place(Windows.BOX + Vector3(0.0, 0.0, 1.0))
	_check(City.interact(game, false).contains("BOOKBINDER"), "gas box prompt unshadowed")
	_place(Vector3(-6.0, 0.0, 4.0))
	_check(Echoes.interact(game, false).contains("DOCKET"), "Brand echo prompt unshadowed")
	_place(City.Road.CITY + Vector3(0.0, 0.0, 1.0))
	_check(City.interact(game, false).contains("NORTH ROAD"), "Expedition road prompt unshadowed")

	# =========================================================================
	# 2. Full assembled FILE path: kiln_confession + lockyard_mercy_notch +
	#    lock==mark + column==sign + mute Caelen + private Hesk + blind mode.
	# =========================================================================
	st = await _load_city(
		{"crossed": true, "watch_phase": 0.2},
		["kiln_confession", "lockyard_mercy_notch", Hesk.PRIVATE],
		{
			"ch4_hollow": {"customs_way": "filed", "lk_choice": "mark"},
			"ch5_orchard": {"heart_choice": "caelen"},
			"ch6_register": {"column_choice": "sign"},
			"ch14_flesh": {"core_choice": "blind", "core_done": true},
		}
	)
	rt = Account.runtime(game)
	_check(Account.has_account(game) and (rt.packet as Node3D).visible, "packet visible with kiln_confession")
	_check(_ward_patrols_active() == 2, "blind mode starts with 2 active ward patrols (got %d)" % _ward_patrols_active())

	# Maren points to the filing window; mute Caelen does not speak.
	_place(Account.WITNESS_USE)
	City.interact(game, true)
	_check(bool(st.early_witness), "early_witness earned in FILE run")
	_check(_said_text(rt).contains("Seraphina Vant"), "Maren mentions Seraphina's packet when confessed")
	_check(not _speakers(rt).has("CAELEN") and _speakers(rt).has("ILSE"), "mute Caelen stays silent; Ilse speaks")

	# Inspect account at the desk.
	_place(Account.DESK_POS + Vector3(0.0, 0.0, 1.2))
	_check(City.interact(game, false).contains("SERAPHINA'S ACCOUNT"), "desk offers to read account")
	City.interact(game, true)
	_check(bool(rt.read), "reading sets runtime read flag")
	var acc_text := _said_text(rt)
	_check(acc_text.contains("notch") and acc_text.contains("maker's mark") and acc_text.contains("hand beside mine"), "account reflects notch, mark and signed column")

	# Walking away does NOT set withhold!
	_place(Vector3(0.0, 0.0, -5.0))
	_step(0.1)
	_check(not bool(rt.read) and str(st.account_choice) == "", "walking away resets read without setting withhold")

	# Return, read, start hold on FILE side, let go early -> does not commit.
	_place(Account.DESK_POS + Vector3(-0.6, 0.0, 1.1))
	City.interact(game, true)
	_check(City.interact(game, false).contains("HOLD E") and City.interact(game, false).contains("FILE"), "left side offers HOLD E to file")
	game.unpick_held = true
	City.interact(game, true)
	_step(0.45)
	_check(str(st.account_choice) == "" and float(rt.hold) > 0.2, "partial hold advances without committing")
	game.unpick_held = false
	_step(0.1)
	_check(str(st.account_choice) == "" and float(rt.hold) == 0.0, "releasing early cancels hold cleanly")

	# Dying mid-hold cancels safely.
	game.unpick_held = true
	City.interact(game, true)
	_step(0.3)
	game.hp = 0
	_step(0.1)
	_check(str(st.account_choice) == "" and str(rt.arm) == "", "dying mid-hold cancels without committing")
	game.hp = game.max_hp
	game.unpick_held = false

	# Full deliberate hold on FILE side commits.
	_place(Account.DESK_POS + Vector3(-0.6, 0.0, 1.1))
	City.interact(game, true) # re-read after death reset
	game.unpick_held = true
	City.interact(game, true)
	_step(Account.HOLD_TIME + 0.15)
	game.unpick_held = false
	_check(str(st.account_choice) == "file", "full hold commits account_choice='file'")
	_check((rt.broadsheet as Node3D).visible and not (rt.packet as Node3D).visible, "broadsheet appears and packet leaves sill")
	_check((rt.grate_root as Node3D).visible and (rt.grate_col as StaticBody3D).collision_layer == L.LAYER_WORLD, "culvert grate drops and becomes solid")
	_check(not _can_walk(Vector3(-10.0, 1.0, 3.6), Vector3(-10.0, 1.0, 5.4)), "sealed culvert physically blocks walking")
	_check((rt.guard_sheet as Node3D).visible, "guard booth warrant posted")
	_check(_ward_patrols_active() == 0, "blind-mode west lane patrols recalled on FILE")
	_check(_journal("watch_account_file").contains("Seraphina's signed account"), "FILE journal entry recorded")
	_check(not _speakers(rt).has("CAELEN"), "mute Caelen never spoke during FILE commit")
	_check(not _said_text(rt).contains("Hesk") and not _said_text(rt).contains("Mara") and not _said_text(rt).contains("Pip"), "private Hesk never leaked in account dialogue")
	_check(not _journal("watch_account_file").contains("Hesk") and not _journal("watch_account_file").contains("Mara") and not _journal("watch_account_file").contains("Pip"), "private Hesk never leaked in account journal")

	# Street sweep shifts north off Bookbinder crossing; Bookbinder crosses immediately when gas is cut.
	st.watch_phase = 0.82
	_step(0.1)
	var sq_rt: Dictionary = game.level_root.get_meta("watch_square")
	_check((sq_rt.sweep as Node3D).position.z < -12.0, "street sweep pulled north onto broadsheet (z=%s)" % str((sq_rt.sweep as Node3D).position.z))
	_place(Windows.BOX + Vector3(0.0, 0.0, 1.0))
	st.watch_phase = 0.2
	City.interact(game, true)
	_step(0.2)
	_check(bool(st.get("windows_crossing", false)), "Bookbinder crosses immediately without waiting for bell when filed")

	# Guard acknowledges the warrant after crossing.
	_place(Square.GUARD + Vector3(-1.0, 0.0, 0.0))
	_check(City.interact(game, false).contains("GUARD"), "guard reacts after FILE")

	# West Ward: Watch-Globe drawn east, so snuffing the 4 lamps alone completes the lane without manually turning the globe!
	var w_rt: Dictionary = Ward.runtime(game)
	_check(str((w_rt.globe_label as Label3D).text).contains("DRAWN EAST"), "ward globe label shows drawn east")
	_place(Ward.GLOBE_USE)
	_check(City.interact(game, false).contains("DRAWN EAST"), "ward globe interact explains it is drawn east")
	for i in Ward.LAMP_X.size():
		_place(Ward._lamp_pos(i))
		City.interact(game, true)
	_place(Ward.CELLAR_USE)
	City.interact(game, true)
	City.interact(game, true)
	_check(bool(st.ward_done) and not bool(st.ward_globe), "ward completes with lamps alone because globe was drawn east")

	# Tribunal: sweep no longer silences dock; Rusk acknowledges both authors; Witness/Seal intact.
	st.arsenal_done = true
	_step(0.1)
	st.watch_phase = 0.85
	_step(0.1)
	_place(Verdict.DOCK_USE)
	_check(City.interact(game, false).contains("DOCK"), "dock speaks even during sweep when account is filed")
	City.interact(game, true)
	_check(bool(st.verdict_dock), "verdict_dock completed during sweep")
	_place(Verdict.RUSK_USE)
	City.interact(game, true)
	var v_rt: Dictionary = Verdict.runtime(game)
	var v_said := ""
	for row: Array in v_rt.said:
		v_said += str(row[1]) + "\n"
	_check(v_said.contains("Both authors on one sheet"), "Rusk acknowledges filed account")
	_check((v_rt.wanted as Label3D).visible and str((v_rt.wanted as Label3D).text).contains("S. VANT"), "Tribunal wanted sheet names both authors")

	# Save & reload with FILE: state is JSON-plain and visuals/collision/patrols rebuild cleanly.
	_check(_plain(st), "ch15_watch state is JSON-plain after FILE")
	var saved_file := Save.serialize_game(game)
	game._restore_game(saved_file, "")
	await _frames(3)
	st = game._state()
	rt = Account.runtime(game)
	_check(str(st.account_choice) == "file" and bool(st.early_witness), "FILE + early_witness survive save/reload")
	_check((rt.broadsheet as Node3D).visible and (rt.grate_col as StaticBody3D).collision_layer == L.LAYER_WORLD, "broadsheet and solid culvert grate survive reload")
	_check(_ward_patrols_active() == 0, "blind lane patrols stay recalled after reload")

	# =========================================================================
	# 3. Full assembled WITHHOLD path: key mode + kiln_confession +
	#    heart==ilse (Ilse rooted/absent) + column==blank.
	# =========================================================================
	st = await _load_city(
		{"crossed": true, "watch_phase": 0.2},
		["kiln_confession"],
		{
			"ch5_orchard": {"heart_choice": "ilse"},
			"ch6_register": {"column_choice": "blank"},
			"ch14_flesh": {"core_choice": "key", "core_done": true},
		}
	)
	rt = Account.runtime(game)
	_place(Account.DESK_POS + Vector3(0.6, 0.0, 1.1))
	City.interact(game, true) # read account
	_check(_said_text(rt).contains("blank at my desk"), "account reflects blank column")
	_check(City.interact(game, false).contains("HOLD E") and City.interact(game, false).contains("WITHHOLD"), "right side offers HOLD E to withhold")
	game.unpick_held = true
	City.interact(game, true)
	_step(Account.HOLD_TIME + 0.15)
	game.unpick_held = false
	_check(str(st.account_choice) == "withhold", "full hold on right commits account_choice='withhold'")
	_check(not (rt.packet as Node3D).visible and not (rt.broadsheet as Node3D).visible, "packet tucked away and no broadsheet on WITHHOLD")
	_check(not (rt.grate_root as Node3D).visible and (rt.grate_col as StaticBody3D).collision_layer == 0, "culvert stays open on WITHHOLD")
	_check(not _speakers(rt).has("ILSE") and _speakers(rt).has("CAELEN"), "rooted Ilse never speaks; Caelen speaks")
	_check(_journal("watch_account_withhold").contains("Rusk will not get"), "WITHHOLD journal entry recorded")

	# Repeated interaction cannot flip withhold to file.
	_place(Account.DESK_POS + Vector3(-0.6, 0.0, 1.1))
	game.unpick_held = true
	City.interact(game, true)
	_step(Account.HOLD_TIME + 0.1)
	game.unpick_held = false
	_check(str(st.account_choice) == "withhold", "committed WITHHOLD cannot be overwritten")

	# Tribunal in key mode with WITHHOLD: wanted poster stays hidden, Rusk does not mention account, sweep still silences dock.
	st.ward_done = true
	st.arsenal_done = true
	st.watch_phase = 0.85
	_step(0.1)
	_place(Verdict.DOCK_USE)
	City.interact(game, true)
	_check(not bool(st.verdict_dock), "sweep still silences dock on WITHHOLD")
	st.watch_phase = 0.2
	_step(0.1)
	City.interact(game, true)
	_place(Verdict.RUSK_USE)
	City.interact(game, true)
	v_rt = Verdict.runtime(game)
	var v_said_w := ""
	for row: Array in v_rt.said:
		v_said_w += str(row[1]) + "\n"
	_check(not v_said_w.contains("Seraphina"), "Rusk never mentions Seraphina on WITHHOLD")
	_check(not (v_rt.wanted as Label3D).visible, "Tribunal wanted poster stays hidden in key+WITHHOLD")

	# Save & reload after WITHHOLD.
	var saved_w := Save.serialize_game(game)
	game._restore_game(saved_w, "")
	await _frames(3)
	st = game._state()
	rt = Account.runtime(game)
	_check(str(st.account_choice) == "withhold" and not (rt.packet as Node3D).visible and (rt.grate_col as StaticBody3D).collision_layer == 0, "WITHHOLD state survives reload")

	# =========================================================================
	# 4. World moved on & defensive state sanitization.
	# =========================================================================
	# Both errands done without meeting Maren -> Maren gone.
	st = await _load_city({"crossed": true, "ward_done": true, "arsenal_done": true}, ["kiln_confession"])
	rt = Account.runtime(game)
	_check(not (rt.witness_root as Node3D).visible, "Maren absent when both errands already done unseen")
	_place(Account.WITNESS_USE)
	_check(City.interact(game, false) == "", "no Maren prompt after both errands done unseen")

	# Verdict done -> filing window closed, cannot retroactively file or withhold.
	st = await _load_city({"crossed": true, "ward_done": true, "arsenal_done": true, "verdict_done": true, "verdict_choice": "witness"}, ["kiln_confession"])
	rt = Account.runtime(game)
	_check(not (rt.packet as Node3D).visible, "packet gone after verdict_done")
	_place(Account.DESK_POS + Vector3(-0.6, 0.0, 1.1))
	_check(City.interact(game, false).contains("SHUT"), "filing window shut after verdict_done")

	# Junk / missing keys sanitized cleanly.
	st = await _load_city({"account_choice": "invalid", "early_witness": 1.0}, [])
	_check(str(st.account_choice) == "" and bool(st.early_witness), "junk account_choice cleared and numeric bool restored")

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("WATCH ACCOUNT PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("WATCH ACCOUNT FAILED %d/%d" % [failures.size(), checks])
		quit(1)
