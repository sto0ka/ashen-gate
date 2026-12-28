extends SceneTree
## Chapter V baseline continuity: Noll's optional tally gate/replay, both heart
## choices reaching the real Chapter VI Register through a disk save/load, and
## chapter-entry restart rollback.
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
const Orchard = preload("res://scripts/chapters/chapter_5_orchard.gd")
const Register = preload("res://scripts/chapters/chapter_6_register.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Save = preload("res://scripts/save_system.gd")

var game
var failures: Array[String] = []


func _initialize():
	create_timer(180).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		printerr("FAIL: ", what)


func _fresh(ch5_extra: Dictionary = {}, ch4: Dictionary = {}) -> void:
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.narrative.clear_chapter()
	if not ch4.is_empty():
		game.level_states["ch4_hollow"] = ch4.duplicate(true)
	if not ch5_extra.is_empty():
		game.level_states["ch5_orchard"].merge(ch5_extra, true)


func _ch4(porter_choice: Variant, porter_ready: Variant, extra: Dictionary = {}) -> Dictionary:
	var st: Dictionary = Registry.default_state("ch4_hollow")
	if porter_choice != null:
		st["porter_choice"] = porter_choice
	if porter_ready != null:
		st["porter_ready"] = porter_ready
	st.merge(extra, true)
	return st


func _load(chapter_id: String):
	game._load_chapter(chapter_id, true, false)
	await physics_frame


func _use(word: String) -> void:
	game._update_prompt()
	var prompt: String = str(game.labels.prompt.text)
	_check(word in prompt, "expected prompt '%s' at %s, got '%s'" % [word, game.player.position, prompt])
	game._use()


func _travel(destination: String):
	var d = game.story_director
	_check(d.is_transitioning(), "transition to %s did not start" % destination)
	d._process(.21)
	await process_frame
	d._process(.06)
	d._process(.21)
	await physics_frame
	_check(game.chapter_id == destination and not d.is_transitioning(), "travel to %s (at %s)" % [destination, game.chapter_id])


func _tally_present() -> bool:
	var o: Dictionary = game.level_root.get_meta("orchard", {})
	return o.has("tally") and game.level_root.find_child("noll_tally", true, false) != null


func _narrative_has(speaker: String, fragment: String) -> bool:
	var active: Dictionary = game.narrative.get_active_line()
	if str(active.get("speaker", "")) == speaker and fragment in str(active.get("line", "")):
		return true
	for item: Dictionary in game.narrative.queue:
		if str(item.get("speaker", "")) == speaker and fragment in str(item.get("line", "")):
			return true
	return false


func _journal_body(event_id: String) -> String:
	for entry in game.journal_entries:
		if entry is Dictionary and str(entry.get("id", "")) == event_id:
			return str(entry.get("body", ""))
	return ""


func _choice_base() -> Dictionary:
	return {
		"mill_done": true,
		"hospital_done": true,
		"open_roots": true,
		"graft_choice": "keep",
		"heart_echo": "heard",
		"heart_heard": true,
	}


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame

	# 1. Tally only exists when Chapter IV helped the porter and was ready.
	var legacy := Registry.default_state("ch4_hollow")
	legacy.erase("porter_choice")
	legacy.erase("porter_ready")
	var legacy_help: Dictionary = _ch4("help", null)
	legacy_help.erase("porter_ready")
	var cases := [
		{"name": "help+ready", "ch4": _ch4("help", true), "tally": true},
		{"name": "help not ready", "ch4": _ch4("help", false), "tally": false},
		{"name": "self", "ch4": _ch4("self", true), "tally": false},
		{"name": "help with legacy missing ready", "ch4": legacy_help, "tally": false},
		{"name": "legacy missing both", "ch4": legacy, "tally": false},
	]
	for c: Dictionary in cases:
		_fresh({}, c.ch4)
		await _load("ch5_orchard")
		_check(_tally_present() == bool(c.tally), "tally presence for %s" % str(c.name))

	# 2. Replaying the optional tally never answers the bell walk or alters chimes.
	_fresh({}, _ch4("help", true))
	await _load("ch5_orchard")
	var st: Dictionary = game._state()
	var o: Dictionary = game.level_root.get_meta("orchard")
	for note in [0, 1]:
		game.player.position = o.notes[note].global_position - Vector3.UP + Vector3(0, .06, 0)
		_use("RING ONCE" if note == 0 else "RING TWICE")
	_check(st.chimes == 2, "bells at 2 before optional replay (got %s)" % str(st.chimes))
	game.player.position = Vector3(-3.3, .08, 26.25)
	_use("NOLL")
	_check(st.chimes == 2, "tally replay leaves chimes unchanged on use")
	for tick in 40:
		game._update_puzzles(.05)
	_check(st.chimes == 2, "tally replay leaves chimes unchanged while knocking")
	_check("ilse_knock" not in game.story_flags, "tally replay does not complete the bell puzzle")
	_check(o.tally.next == Orchard.KNOCKS.size(), "replay completed its knock pattern")
	_check(game.story_flags.count("noll_tally") == 1, "optional clue recorded once")

	# 3. Both heart choices survive disk save/load and reach the real Register.
	for choice in ["caelen", "ilse"]:
		_fresh(_choice_base(), _ch4("help", true))
		await _load("ch5_orchard")
		st = game._state()
		if choice == "caelen":
			game.player.position = Heart.CAELEN_ROOT + Vector3.UP * .08
			_use("ROOT YOUR VOICE")
		else:
			game.player.position = Heart.ILSE_PLACE + Vector3.UP * .08
			_use("LET ILSE")
		_check(st.heart_done and st.heart_choice == choice, "Chapter V heart choice %s (got '%s')" % [choice, str(st.heart_choice)])
		_hear_out()
		game.player.position = Heart.ROOT_STAIR + Vector3.UP * .08
		game._update_puzzles(.02)
		_check(st.get("heart_lead", false), "root stair lead for " + choice)
		_check(Save.write_save(game, false), "disk save for " + choice)
		var disk: Dictionary = Save.read_save(false)
		var disk_states: Dictionary = disk.get("level_states", {})
		var disk_ch5: Dictionary = disk_states.get("ch5_orchard", {})
		_check(disk_ch5.get("heart_choice", "") == choice, "disk save carries heart choice " + choice)
		game._load_game(false)
		await physics_frame
		_check(
			game.chapter_id == "ch5_orchard" and game.level_states.ch5_orchard.get("heart_choice", "") == choice,
			"disk load keeps heart choice " + choice
		)
		_use("CLIMB TO THE REGISTER")
		await _travel("ch6_register")
		_check(game.chapter_id == "ch6_register", "entered actual Register after disk load for " + choice)
		_check(game.level_states.ch5_orchard.get("heart_choice", "") == choice, "Register sees heart choice " + choice)
		if choice == "caelen":
			_check(_narrative_has("ILSE", "He's here. I'll answer for him."), "mute Caelen: Ilse answers for him in the Register arrival")
		else:
			_check(_narrative_has("CAELEN", "The trees are singing in Ilse's voice."), "Ilse-rooted: Caelen speaks in the Register arrival")
		game.player.position = Vector3(0, .08, -40)
		game._update_puzzles(.05)
		var press_body := _journal_body("register_press_enter")
		var press_line := (
			"Ilse took my arm and read the first name aloud for me."
			if choice == "caelen"
			else "Ilse's voice came up through the floor, humming under the stamping."
		)
		_check("register_press_enter" in game.story_flags, "press entry beat ran for " + choice)
		_check(press_line in press_body, "Register press reflects %s (got '%s')" % [choice, press_body])
		_check(not game.chapter_entry.is_empty(), "Register entry snapshot present for " + choice)
		game.player.position = Register.WEAPON + Vector3.UP * .08
		_use("LAST WORD")
		_check(game._state().word_taken and "the_last_word" in game.story_flags, "subsequent Register choice recorded for " + choice)
		game._restart_chapter()
		await physics_frame
		_check(game.chapter_id == "ch6_register", "Register restart stayed in Chapter VI for " + choice)
		_check(not game._state().word_taken and "the_last_word" not in game.story_flags, "Register restart cleared subsequent choice for " + choice)
		_check(game.level_states.ch5_orchard.get("heart_choice", "") == choice, "Register restart kept earlier Chapter V choice " + choice)

	# 4. Chapter V restart rolls back its later choices, keeps Chapter IV data.
	_fresh(_choice_base(), _ch4("help", true, {"customs_done": true, "shipyard_done": true}))
	await _load("ch5_orchard")
	st = game._state()
	o = game.level_root.get_meta("orchard")
	_check(not game.chapter_entry.is_empty(), "Chapter V entry snapshot captured")
	_check(st.heart_choice.is_empty() and st.chimes == 0, "Chapter V entry baseline uncommitted")
	game.player.position = o.notes[0].global_position - Vector3.UP + Vector3(0, .06, 0)
	_use("RING ONCE")
	game.player.position = Heart.CAELEN_ROOT + Vector3.UP * .08
	_use("ROOT YOUR VOICE")
	_check(st.chimes == 1 and st.heart_choice == "caelen" and "heart_caelen" in game.story_flags, "Chapter V later choices recorded")
	game._restart_chapter()
	await physics_frame
	_check(game.chapter_id == "ch5_orchard", "restart stayed in Chapter V")
	var ch4: Dictionary = game.level_states.ch4_hollow
	_check(ch4.get("porter_choice", "") == "help" and ch4.get("porter_ready", false) == true, "restart kept Chapter IV porter help")
	_check(ch4.get("customs_done", false) and ch4.get("shipyard_done", false), "restart kept earlier Chapter IV progress")
	_check(_tally_present(), "restart rebuilt Noll tally from earlier Chapter IV state")
	var after: Dictionary = game.level_states.ch5_orchard
	_check(str(after.get("heart_choice", "")) == "" and not after.get("heart_done", false), "restart cleared later Chapter V heart choice")
	_check(int(after.get("chimes", -1)) == 0, "restart cleared later Chapter V chimes")
	_check("heart_caelen" not in game.story_flags and _journal_body("heart_caelen").is_empty(), "restart cleared later Chapter V journal/flag")
	var cp: Dictionary = Save.read_save(true)
	var cp_states: Dictionary = cp.get("level_states", {})
	var cp_ch4: Dictionary = cp_states.get("ch4_hollow", {})
	var cp_ch5: Dictionary = cp_states.get("ch5_orchard", {})
	_check(cp_ch4.get("porter_choice", "") == "help" and cp_ch5.get("heart_choice", "x") == "", "restart checkpoint keeps earlier data and rollback")

	if failures.is_empty():
		print("ORCHARD CONTINUITY PASS: tally gate, replay chimes, heart Register handoff, restart rollback")
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	quit(mini(failures.size(), 1))


## Everyone finishes speaking.
func _hear_out() -> void:
	game.narrative.set_gameplay_hud_visible(true)
	for i in 4000:
		if not game.narrative.is_busy():
			return
		game.narrative.tick(.1)
