extends SceneTree
## Register / Relay continuity: flat ch6_register (column_choice, proof_stage)
## and ch7_relay (drill_taught, drill_helped) save keys through real disk saves,
## old-save defaults, travel and chapter-entry restart rollback. Also exercises
## the real Register column hold, the optional Junction drawing, and the manual
## Dispatch route without either optional Relay drill flag.
const Save = preload("res://scripts/save_system.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Register = preload("res://scripts/chapters/chapter_6_register.gd")
const Column = preload("res://scripts/chapters/register_column.gd")
const Shift = preload("res://scripts/chapters/relay_shift.gd")
const Station = preload("res://scripts/chapters/relay_station.gd")
const DT := 1.0 / 60.0
const CH6 := "ch6_register"
const CH7 := "ch7_relay"
const BASE_CH6 := {
	"word_taken": true,
	"index_done": true,
	"press_fallen": true,
	"press_done": true,
	"voided": true,
	"opened_press": true,
	"descended": true,
}
var game
var failures: Array[String] = []


func _initialize():
	create_timer(240).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		printerr("FAIL: ", what)


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame

	await _defaults_and_old_saves()
	await _disk_roundtrips()
	await _column_choices()
	await _travel_and_restart()
	await _optional_drawing_and_manual_path()

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if failures.is_empty():
		print(
			"REGISTER RELAY CONTINUITY PASS: flat keys, old defaults, disk saves, column hold, travel, VI/VII restart rollback, drawing and manual Dispatch"
		)
	quit(mini(failures.size(), 1))


# ----------------------------------------------------------------- helpers --

func _fresh() -> void:
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.narrative.clear_chapter()
	game.hp = game.max_hp
	game.unpick_held = false


func _enter_register(heart: String = "ilse", home: bool = true) -> void:
	_fresh()
	game.level_states.ch5_orchard.merge(
		{"heart_choice": heart, "heart_done": true, "heart_lead": true, "open_roots": true}, true
	)
	game.level_states.ch6_register.merge(BASE_CH6, true)
	game.story_flags.append("register_garden")
	if home:
		game.story_flags.append("register_home")
	game._load_chapter(CH6, true, false)
	await physics_frame
	game.hp = game.max_hp


func _tick(count: int = 1) -> void:
	for i in count:
		game._update_puzzles(DT)


func _advance(secs: float) -> void:
	# tests/relay.gd uses 30 Hz puzzle steps for long waits.
	for i in ceili(secs * 30):
		game._update_puzzles(1.0 / 30)


func _key(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = down
	game._input(event)


func _tap() -> void:
	_key(true)
	_key(false)
	_tick()


func _hold(count: int) -> void:
	_key(true)
	_tick(count)


func _answer_column(picked: String) -> void:
	var offset := Vector3(.62, .05, 1.0) if picked == Column.SIGN else Vector3(-.62, .05, 1.0)
	game.player.position = Column.LEAF + offset
	_tick()
	game._update_prompt()
	_check("HEAR WHAT" in game.labels.prompt.text, "column ask prompt for " + picked)
	_tap()
	_tick(2)
	_check(game._state().get("column_choice", "x") == "", "column starts unanswered before the hold: " + picked)
	game._update_prompt()
	_check("HOLD E" in game.labels.prompt.text, "column hold prompt for " + picked)
	_hold(80)
	_key(false)
	_tick(2)


func _use(word: String) -> void:
	game._update_prompt()
	var prompt: String = str(game.labels.prompt.text)
	_check(word in prompt, "expected prompt '%s' at %s, got '%s'" % [word, game.player.position, prompt])
	game._use()


func _at(at: Vector3, text: String) -> void:
	game.player.position = at + Vector3.UP * .06
	_use(text)


func _travel(destination: String) -> void:
	var d = game.story_director
	_check(d.is_transitioning(), "transition to %s did not start" % destination)
	d._process(.21)
	await process_frame
	d._process(.06)
	d._process(.21)
	await physics_frame
	_check(game.chapter_id == destination and not d.is_transitioning(), "travel to %s (at %s)" % [destination, game.chapter_id])


func _disk_ch6(expected: Dictionary, tag: String) -> void:
	var disk: Dictionary = Save.read_save(false)
	var d6: Dictionary = disk.get("level_states", {}).get(CH6, {})
	_check(d6.get("column_choice", null) == expected.column_choice, tag + ": disk column_choice")
	_check(typeof(d6.get("column_choice")) == TYPE_STRING, tag + ": disk column_choice type")
	_check(d6.get("proof_stage", null) == expected.proof_stage, tag + ": disk proof_stage")
	_check(typeof(d6.get("proof_stage")) == TYPE_INT, tag + ": disk proof_stage type")
	var d7: Dictionary = disk.get("level_states", {}).get(CH7, {})
	_check(typeof(d7.get("drill_taught")) == TYPE_BOOL and d7.get("drill_taught") == expected.drill_taught, tag + ": disk drill_taught")
	_check(typeof(d7.get("drill_helped")) == TYPE_BOOL and d7.get("drill_helped") == expected.drill_helped, tag + ": disk drill_helped")


# ------------------------------------------------------------------- tests --

func _defaults_and_old_saves():
	var ch6: Dictionary = Registry.default_state(CH6)
	_check(ch6.has("column_choice") and ch6.column_choice == "" and typeof(ch6.column_choice) == TYPE_STRING, "ch6 default column_choice is empty flat String")
	_check(ch6.has("proof_stage") and ch6.proof_stage == 0 and typeof(ch6.proof_stage) == TYPE_INT, "ch6 default proof_stage is flat int 0")
	_check(not ch6.get("story_world", {}).has("column_choice") and not ch6.get("story_world", {}).has("proof_stage"), "ch6 keys are flat, not in story_world")
	var ch7: Dictionary = Registry.default_state(CH7)
	_check(ch7.has("drill_taught") and ch7.drill_taught == false and typeof(ch7.drill_taught) == TYPE_BOOL, "ch7 default drill_taught is flat bool false")
	_check(ch7.has("drill_helped") and ch7.drill_helped == false and typeof(ch7.drill_helped) == TYPE_BOOL, "ch7 default drill_helped is flat bool false")
	_check(not ch7.get("story_world", {}).has("drill_taught") and not ch7.get("story_world", {}).has("drill_helped"), "ch7 keys are flat, not in story_world")

	# Legacy saves keyed by numeric chapter index still pick up the flat defaults.
	var norm: Dictionary = Save.normalize_level_states({"6": {"press_done": true}, "7": {"mail": .5}})
	var n6: Dictionary = norm.get(CH6, {})
	var n7: Dictionary = norm.get(CH7, {})
	_check(n6.get("press_done") == true and n6.get("column_choice", null) == "" and n6.get("proof_stage", null) == 0, "numeric legacy ch6 keeps data and gains flat defaults")
	_check(is_equal_approx(float(n7.get("mail", 0)), .5) and n7.get("drill_taught", null) == false and n7.get("drill_helped", null) == false, "numeric legacy ch7 keeps data and gains flat defaults")

	# A real pre-key save on disk: write valid data, strip the new flat keys,
	# then load it back through the normal game loader.
	await _enter_register("ilse")
	_check(Save.write_save(game, false), "write source save for old-save case")
	var raw: Dictionary = Save._read_json(Save.QUICKSAVE_PATH)
	var raw_states: Dictionary = raw.get("level_states", {})
	for key in ["column_choice", "proof_stage"]:
		(raw_states.get(CH6, {}) as Dictionary).erase(key)
	for key in ["drill_taught", "drill_helped"]:
		(raw_states.get(CH7, {}) as Dictionary).erase(key)
	var entry: Variant = raw.get("chapter_entry")
	if entry is Dictionary:
		var entry_states: Variant = (entry as Dictionary).get("level_states")
		if entry_states is Dictionary:
			for key in ["column_choice", "proof_stage"]:
				((entry_states as Dictionary).get(CH6, {}) as Dictionary).erase(key)
			for key in ["drill_taught", "drill_helped"]:
				((entry_states as Dictionary).get(CH7, {}) as Dictionary).erase(key)
	_check(Save._write_json(Save.QUICKSAVE_PATH, raw), "write old save without new keys")
	var old_disk: Dictionary = Save.read_save(false)
	var od6: Dictionary = old_disk.get("level_states", {}).get(CH6, {})
	var od7: Dictionary = old_disk.get("level_states", {}).get(CH7, {})
	_check(od6.get("column_choice", null) == "" and od6.get("proof_stage", null) == 0, "read_save heals old ch6 save defaults")
	_check(od7.get("drill_taught", null) == false and od7.get("drill_helped", null) == false, "read_save heals old ch7 save defaults")
	game._load_game(false)
	await physics_frame
	var l6: Dictionary = game.level_states.get(CH6, {})
	var l7: Dictionary = game.level_states.get(CH7, {})
	_check(l6.get("column_choice", null) == "" and l6.get("proof_stage", null) == 0 and l6.get("press_done", false), "old save load gives flat ch6 defaults")
	_check(l7.get("drill_taught", null) == false and l7.get("drill_helped", null) == false, "old save load gives flat ch7 defaults")
	_check(typeof(l6.get("column_choice")) == TYPE_STRING and typeof(l6.get("proof_stage")) == TYPE_INT, "old save load keeps ch6 default types")
	_check(typeof(l7.get("drill_taught")) == TYPE_BOOL and typeof(l7.get("drill_helped")) == TYPE_BOOL, "old save load keeps ch7 default types")


func _disk_roundtrips():
	var combos := [
		{"column_choice": "", "proof_stage": 0, "drill_taught": false, "drill_helped": false},
		{"column_choice": "sign", "proof_stage": 1, "drill_taught": true, "drill_helped": false},
		{"column_choice": "blank", "proof_stage": 2, "drill_taught": false, "drill_helped": true},
		{"column_choice": "sign", "proof_stage": 2, "drill_taught": true, "drill_helped": true},
	]
	for combo: Dictionary in combos:
		var tag := "%s/%d/%s/%s" % [combo.column_choice, combo.proof_stage, combo.drill_taught, combo.drill_helped]
		await _enter_register("ilse")
		game.level_states.ch6_register["column_choice"] = combo.column_choice
		game.level_states.ch6_register["proof_stage"] = combo.proof_stage
		game.level_states.ch7_relay["drill_taught"] = combo.drill_taught
		game.level_states.ch7_relay["drill_helped"] = combo.drill_helped
		_check(Save.write_save(game, false), tag + ": write save")
		var raw: Dictionary = Save._read_json(Save.QUICKSAVE_PATH)
		var r6: Dictionary = raw.get("level_states", {}).get(CH6, {})
		var r7: Dictionary = raw.get("level_states", {}).get(CH7, {})
		_check(r6.has("column_choice") and not r6.get("story_world", {}).has("column_choice"), tag + ": flat ch6 keys in saved schema")
		_check(r7.has("drill_taught") and r7.has("drill_helped") and not r7.get("story_world", {}).has("drill_taught"), tag + ": flat ch7 keys in saved schema")
		_disk_ch6(combo, tag)
		game._load_game(false)
		await physics_frame
		var l6: Dictionary = game.level_states.get(CH6, {})
		var l7: Dictionary = game.level_states.get(CH7, {})
		_check(game.chapter_id == CH6, tag + ": loaded chapter")
		_check(l6.get("column_choice", null) == combo.column_choice and l6.get("proof_stage", null) == combo.proof_stage, tag + ": ch6 values survive disk reload")
		_check(l7.get("drill_taught", null) == combo.drill_taught and l7.get("drill_helped", null) == combo.drill_helped, tag + ": ch7 flags survive disk reload")
		_check(typeof(l6.get("proof_stage")) == TYPE_INT and typeof(l7.get("drill_taught")) == TYPE_BOOL and typeof(l7.get("drill_helped")) == TYPE_BOOL, tag + ": loaded types survive JSON")


func _column_choices():
	for picked: String in [Column.SIGN, Column.BLANK]:
		await _enter_register("ilse")
		_check(game._state().get("column_choice", "x") == "" and game._state().get("proof_stage", -1) == 0, picked + ": fresh Register state")
		_answer_column(picked)
		var state: Dictionary = game._state()
		_check(state.get("column_choice", "") == picked, picked + ": real hold writes flat column_choice")
		_check(("column_" + picked) in game.story_flags, picked + ": column story beat recorded")
		# The proof stage is flat sibling state; commit it beside the column choice.
		state["proof_stage"] = 2 if picked == Column.SIGN else 1
		var cp: Dictionary = Save.read_save(true)
		_check(cp.get("level_states", {}).get(CH6, {}).get("column_choice", "") == picked, picked + ": column checkpoint on disk")
		_check(Save.write_save(game, false), picked + ": quicksave")
		_disk_ch6({"column_choice": picked, "proof_stage": state.proof_stage, "drill_taught": false, "drill_helped": false}, picked + " hold")
		game._load_game(false)
		await physics_frame
		var l6: Dictionary = game.level_states.get(CH6, {})
		_check(l6.get("column_choice", "") == picked and l6.get("proof_stage", -1) == state.proof_stage, picked + ": hold choice and proof stage reload")
		var c: Dictionary = game.level_root.get_meta("register").column
		_check(c.spot.visible and Column.choice(l6) == picked, picked + ": column rebuild uses saved flat choice")

		game.player.position = Register.MAIL + Vector3(-1.25, .05, 0)
		game.story_director.step_physics(.85)
		_use("MAIL STAIRS")
		await _travel(CH7)
		_at(Station.TICKET + Vector3.RIGHT, "DRAWING")
		_at(Station.SENDER + Vector3.LEFT, "SEND")
		var relay: Dictionary = game.level_root.get_meta("relay")
		_check(not relay.receipt.visible, "the post must reach the sorters first")
		Station.step(game, relay, 4.0)
		_check(relay.receipt.visible and ("CAELEN" in relay.address.text) == (picked == Column.SIGN), picked + " determines the addressee")
		_use("RETURN SLIP")
		var note: Dictionary = game.journal_entries.back()
		_check(note.id == "relay_address" and ("Caelen" in note.body) == (picked == Column.SIGN), picked + " respected in Marrit’s note")


func _travel_and_restart():
	await _enter_register("ilse")
	# Commit the real sign answer, then simulate proof_stage 2 and the travel save.
	_answer_column(Column.SIGN)
	game._state()["proof_stage"] = 2
	game.player.position = Register.MAIL + Vector3(-1.25, .05, 0)
	_check(Save.write_save(game, false), "travel source quicksave")
	_check(Save.write_save(game, true), "travel source checkpoint")
	game._load_game(false)
	await physics_frame
	_check(game.level_states.ch6_register.get("column_choice", "") == Column.SIGN and game.level_states.ch6_register.get("proof_stage", -1) == 2, "pre-travel disk load keeps VI keys")
	game.story_director.step_physics(.85)
	_use("MAIL STAIRS")
	await _travel(CH7)
	_check(game.chapter_id == CH7, "arrived in Chapter VII")
	_check(game.level_states.ch6_register.get("column_choice", "") == Column.SIGN and game.level_states.ch6_register.get("proof_stage", -1) == 2, "travel to VII carries flat VI keys")
	var cp: Dictionary = Save.read_save(true)
	_check(cp.get("level_states", {}).get(CH6, {}).get("column_choice", "") == Column.SIGN and cp.get("level_states", {}).get(CH6, {}).get("proof_stage", -1) == 2, "checkpoint on arrival in VII carries VI keys")

	# Optional drawing and later Relay state must roll back; committed VI stays.
	_check(not game.chapter_entry.is_empty() and game.chapter_entry.get("chapter_id") == CH7, "VII entry snapshot captured")
	var st7: Dictionary = game._state()
	game.player.position = Station.TICKET + Vector3.RIGHT
	_use("UNDELIVERED DRAWING")
	_check(st7.get("letter", false), "drawing taken before restart")
	game.player.position = Station.SENDER + Vector3.LEFT
	_use("SEND THE DRAWING")
	_check(st7.get("sent", false), "drawing sent before restart")
	st7["drill_taught"] = true
	st7["drill_helped"] = true
	st7["mail"] = .75
	game._restart_chapter()
	await physics_frame
	_check(game.chapter_id == CH7, "restart stayed in Chapter VII")
	var a6: Dictionary = game.level_states.ch6_register
	var a7: Dictionary = game.level_states.ch7_relay
	_check(a6.get("column_choice", "") == Column.SIGN and a6.get("proof_stage", -1) == 2, "VII restart preserves VI column_choice and proof_stage")
	_check(a7.get("drill_taught", null) == false and a7.get("drill_helped", null) == false, "VII restart rolls back drill flags")
	_check(not a7.get("letter", false) and not a7.get("sent", false) and is_zero_approx(float(a7.get("mail", 0.0))), "VII restart rolls back optional drawing and transit state")
	_check("relay_letter" not in game.story_flags and "relay_sent" not in game.story_flags, "VII restart clears later Relay story beats")
	cp = Save.read_save(true)
	var cp6: Dictionary = cp.get("level_states", {}).get(CH6, {})
	var cp7: Dictionary = cp.get("level_states", {}).get(CH7, {})
	_check(cp6.get("column_choice", "") == Column.SIGN and cp6.get("proof_stage", -1) == 2, "restart checkpoint keeps VI keys")
	_check(cp7.get("drill_taught", true) == false and cp7.get("drill_helped", true) == false and not cp7.get("letter", false), "restart checkpoint rolls back VII keys")

	# Chapter VI's own restart returns its later flat keys to the entry snapshot.
	_fresh()
	game.level_states.ch5_orchard["heart_choice"] = "caelen"
	game.level_states.ch6_register.merge(BASE_CH6, true)
	game.story_flags.assign(["register_garden", "register_home"])
	game._load_chapter(CH6, true, false)
	await physics_frame
	game.hp = game.max_hp
	_check(not game.chapter_entry.is_empty() and game.chapter_entry.get("chapter_id") == CH6, "VI entry snapshot captured")
	_answer_column(Column.BLANK)
	game._state()["proof_stage"] = 2
	_check(game.level_states.ch6_register.get("column_choice", "") == Column.BLANK, "VI later column choice recorded")
	_check(Save.write_save(game, true), "VI checkpoint before restart")
	game._restart_chapter()
	await physics_frame
	_check(game.chapter_id == CH6, "restart stayed in Chapter VI")
	var r6: Dictionary = game.level_states.ch6_register
	_check(r6.get("column_choice", "x") == "" and r6.get("proof_stage", -1) == 0, "VI restart rolls back column_choice and proof_stage")
	_check("column_blank" not in game.story_flags, "VI restart clears later column story beat")
	_check(game.level_states.ch5_orchard.get("heart_choice", "") == "caelen", "VI restart preserves Chapter V")
	cp = Save.read_save(true)
	var rc6: Dictionary = cp.get("level_states", {}).get(CH6, {})
	_check(rc6.get("column_choice", "x") == "" and rc6.get("proof_stage", -1) == 0, "VI restart checkpoint writes rolled-back flat keys")


func _optional_drawing_and_manual_path():
	# Arrive in VII without taking the drawing; both optional drawing and the
	# manual Dispatch route must work while both drill flags stay false.
	_fresh()
	game.level_states.ch6_register.merge(BASE_CH6, true)
	game.level_states.ch6_register["column_choice"] = Column.BLANK
	game.level_states.ch6_register["proof_stage"] = 2
	game.story_flags.assign(["register_garden", "register_home"])
	game._load_chapter(CH7, true, false)
	await physics_frame
	var st: Dictionary = game._state()
	var r: Dictionary = game.level_root.get_meta("relay")
	_check(not st.get("letter", false) and r.drawing.visible, "drawing is optional and waiting at Junction")
	game.player.position = Station.TICKET + Vector3.RIGHT
	_use("UNDELIVERED DRAWING")
	_check(st.get("letter", false) and not r.drawing.visible, "optional drawing can be taken")
	game.player.position = Station.SENDER + Vector3.LEFT
	_use("SEND THE DRAWING")
	_check(st.get("sent", false), "optional drawing can be posted at Outfall")
	_check(not st.get("drill_taught", false) and not st.get("drill_helped", false), "drawing path does not set drill flags")
	_check(Save.write_save(game, false), "drawing quicksave")
	var ds: Dictionary = Save.read_save(false).get("level_states", {}).get(CH7, {})
	_check(ds.get("letter", false) and ds.get("sent", false), "optional drawing state reaches disk")

	# Manual Dispatch route: clock, carriers, notice, wheel, dump, pry, hoist, door.
	_at(Shift.CLOCK_USE, "PUNCH")
	_at(Shift.CART, "LONG BAR")
	for id in Shift.CARRIERS:
		# The first two come out of the hopper together.
		if id != "magistrate":
			_at(Shift.HOPPER - Vector3.RIGHT, "TAKE")
		if id == "well":
			_at(Shift.WELL_RIM, "DROP")
		else:
			_at(Shift.BOARD[id].pos + Vector3.RIGHT, "SEND")
	_at(Shift.QUILL_DESK + Vector3.BACK * 1.4, "NOTICE")
	for i in 3:
		_at(Shift.WHEEL_USE, "WHEEL")
	_advance(5)
	_check(st.get("cascade", false), "manual Dispatch route reaches the cascade")
	_at(Shift.DUMP_USE, "DUMP")
	_at(Shift.WELL_RIM, "PRY")
	_check(st.get("nell_saved", false), "manual route can pry the well hatch")
	_at(Shift.CRANK_USE, "HOIST")
	game.player.position = Shift.NORTH_DOOR + Vector3.UP * .08
	_advance(2)
	_check(st.get("shift_done", false), "manual Dispatch route finishes the shift")
	_check(not st.get("drill_taught", false) and not st.get("drill_helped", false), "manual Dispatch works without either optional drill flag")
	_check(Save.write_save(game, false), "manual route quicksave")
	var after: Dictionary = Save.read_save(false).get("level_states", {}).get(CH7, {})
	_check(after.get("shift_done", false) and after.get("sent", false), "manual route and drawing both reach disk")
