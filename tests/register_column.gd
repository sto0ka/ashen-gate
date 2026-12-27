extends SceneTree
## Seraphina's question at the desk, in the real chapter with real key events:
## nothing happens by accident, both answers last, and nobody has to stop.
const Column = preload("res://scripts/chapters/register_column.gd")
const Register = preload("res://scripts/chapters/chapter_6_register.gd")
const Orchard = preload("res://scripts/chapters/chapter_5_orchard.gd")
const Save = preload("res://scripts/save_system.gd")
const DT := 1.0 / 60.0
const PEN := Vector3(-2.2, 12.05, 47)
const BLOTTER := Vector3(-3.4, 12.05, 47)
const MIDDLE := Vector3(-2.8, 12.05, 47)
var game
var failures: Array[String] = []
var ilse_time := {}


func _initialize():
	create_timer(150).timeout.connect(func(): printerr("COLUMN TIMEOUT"); quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		printerr("COLUMN CHECK FAILED: ", what)


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _not_yet()
	await _accidents()
	await _answers()
	await _elsewhere()
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if not failures.is_empty():
		printerr("COLUMN FAIL: ", failures)
		quit(1)
		return
	print("COLUMN PASS: timing, accidents, sign, blank, voices, save, reload, restart, Night Roll, page, travel")
	quit()


# ----------------------------------------------------------------- helpers --

func _enter(heart := "", home := true, relay := false) -> void:
	game.level_states["ch5_orchard"] = Orchard.default_state()
	game.level_states.ch5_orchard.merge({"heart_choice": heart, "heart_done": true, "heart_lead": true, "open_roots": true}, true)
	game.level_states["ch6_register"] = Register.default_state()
	game.level_states.ch6_register.merge({"word_taken": true, "index_done": true, "press_done": true, "press_fallen": true, "voided": true, "opened_press": true, "descended": true}, true)
	game.level_states["ch7_relay"].relay_home = relay
	game.story_flags.assign(["register_garden", "register_home"] if home else ["register_garden"])
	game.journal_entries.clear()
	game._load_chapter("ch6_register", true, false)
	await physics_frame
	game.hp = game.max_hp


func _c() -> Dictionary:
	return game.level_root.get_meta("register").column


func _choice() -> String:
	return str(game._state().get("column_choice", ""))


func _ticks(count := 1) -> void:
	for i in count:
		game._update_puzzles(DT)


func _key(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.pressed = down
	game._input(ev)


func _tap() -> void:
	_key(true)
	_key(false)
	_ticks()


func _hold(count: int) -> void:
	_key(true)
	_ticks(count)


func _prompt(at: Vector3) -> String:
	game.player.position = at
	_ticks()
	game._update_prompt()
	return game.labels.prompt.text


func _shown() -> int:
	return _c().strokes.filter(func(s): return s.visible).size()


func _lines() -> Array:
	var n = game.narrative
	var all: Array = [n._active] if not n._active.is_empty() else []
	return (all + n.queue).filter(func(l): return str(l.group_id) == Column.GROUP)


func _walk(to: Vector3) -> void:
	for i in 500:
		var way: Vector3 = to - game.player.position
		way.y = 0
		if way.length() < .1:
			return
		await physics_frame
		game.player.velocity = way.limit_length(.1) * 60 + Vector3.DOWN * .5
		game.player.move_and_slide()
		_ticks()
	_check(false, "blocked at %s going to %s" % [game.player.position, to])


# ------------------------------------------------------------------- cases --

func _not_yet() -> void:
	await _enter("ilse", false)
	_ticks()
	_check(not _c().spot.visible and _c().body.collision_layer == 0, "no leaf before the lift")
	_check(_prompt(PEN) == "", "no prompt before register_home")
	_check(game.level_root.get_meta("register").pen.visible, "the desk keeps its pen")
	game.player.position = Register.LIFT + Vector3.UP * .05
	_tap()
	_ticks()
	_check("register_home" in game.story_flags and _c().spot.visible, "she is there when the lift arrives")
	_check(_c().body.collision_layer != 0, "the leaf is solid")
	await _walk(Vector3(-1, 12, 47))
	await _walk(PEN)
	_check(_prompt(PEN).contains("HEAR WHAT"), "the desk is reachable on foot from the lift")
	_check(Register.guide(game, game._state()).text.contains("MAIL"), "the objective is still the mail")


func _accidents() -> void:
	await _enter()
	_check(_prompt(MIDDLE).contains("HEAR WHAT") and not _c().asked, "she waits to be asked over")
	_check(_c().sign.text.contains("UNANSWERED"), "the line reads as open")
	# The press that hears her out can't also answer her.
	game.player.position = PEN
	_hold(200)
	_check(_c().asked and _choice() == "" and _c().hold == 0, "holding through the question signs nothing")
	_key(false)
	for i in 30:
		_tap()
	_check(_choice() == "" and _shown() == 0, "mashing signs nothing")
	_hold(50)
	_check(_shown() > 5 and _shown() < _c().strokes.size(), "the signature follows the hold")
	_key(false)
	_ticks(2)
	_check(_choice() == "" and _shown() == 0, "letting go takes it back")
	_hold(50)
	game.player.position = BLOTTER
	_ticks(200)
	_check(_choice() == "" and _c().arm == "", "changing sides needs a new press")
	_key(false)
	_hold(50)
	game.unpick_held = false # What pausing, dying or opening the journal does.
	_ticks(200)
	_check(_choice() == "", "an interruption answers nothing")
	_key(false)
	_check(_prompt(MIDDLE).contains("OR WALK ON"), "the middle is neutral")
	_hold(200)
	_key(false)
	_check(_choice() == "", "holding in the middle answers nothing")
	# Holding from outside and walking in is not a decision either.
	game.player.position = Vector3(0, 12.05, 48.5)
	_key(true)
	game.player.position = PEN
	_ticks(200)
	_check(_choice() == "", "a hold carried in from elsewhere answers nothing")
	_key(false)
	game.player.position = Vector3(2, 12.05, 52)
	_ticks()
	_check(not _c().asked and _lines().is_empty(), "walking on ends it without a word")
	_check(_choice() == "" and game.journal_entries.is_empty(), "and leaves no record")
	# Half a signature does not survive a load.
	game.player.position = PEN
	_tap()
	_hold(50)
	game._save_game()
	game._load_game()
	await physics_frame
	_ticks(200)
	_check(_choice() == "" and _shown() == 0 and not _c().asked, "a save in mid-stroke loads unanswered")
	_key(false)
	# A save from before this scene has no key at all.
	game._state().erase("column_choice")
	_ticks()
	_check(_prompt(PEN).contains("HEAR WHAT"), "older saves can still be asked")


func _answers() -> void:
	for heart: String in ["", "caelen", "ilse"]:
		for picked: String in [Column.SIGN, Column.BLANK]:
			await _answer(heart, picked)
	for beat: String in ["ask", Column.SIGN, Column.BLANK]:
		_check(ilse_time["caelen" + beat] == ilse_time["ilse" + beat] and ilse_time["ilse" + beat][0] == 2, "Ilse weighs the same in " + beat)


func _voices(heart: String, beat: String) -> void:
	var count := 0
	var time := 0.0
	for l: Dictionary in _lines():
		var who := str(l.speaker)
		if who.contains("ILSE"):
			count += 1
			time += float(l.duration)
			_check(heart != "" and who.contains("GARDEN") == (heart == "ilse"), "Ilse speaks from where she is: " + who)
		_check(not (heart == "caelen" and who == "CAELEN"), "a mute Caelen says nothing")
		_check(not str(l.line).to_lower().contains("hesk"), "no private name is spoken")
	ilse_time[heart + beat] = [count, time]


func _answer(heart: String, picked: String) -> void:
	var tag := "%s/%s: " % [heart, picked]
	await _enter(heart)
	var spot := PEN if picked == Column.SIGN else BLOTTER
	game.player.position = spot
	_tap()
	_voices(heart, "ask")
	_ticks(60)
	var before: float = _c().rig.get_meta("eye_glow").position.y
	_check(_prompt(spot).contains("HOLD E"), tag + "the hold is spelled out")
	_hold(80)
	_key(false)
	_check(_choice() == picked, tag + "answered")
	_voices(heart, picked)
	_check(("column_" + picked) in game.story_flags and game.journal_entries.size() == 1, tag + "one journal entry")
	for entry in game.journal_entries:
		_check(not str(entry).to_lower().contains("hesk"), tag + "journal keeps the family private")
	_check(Save.read_save(true).level_states.ch6_register.column_choice == picked, tag + "checkpointed")
	_aftermath(picked, before, tag)
	# It cannot be overwritten from either side.
	for at in [PEN, BLOTTER]:
		_check(_prompt(at).contains("LOOK AT"), tag + "settled")
		_hold(200)
		_key(false)
	_check(_choice() == picked and game.journal_entries.size() == 1, tag + "stays settled")
	game._save_game()
	game._load_game()
	await physics_frame
	_ticks(60)
	_check(_choice() == picked, tag + "survives a save")
	_aftermath(picked, before, tag + "reloaded, ")


func _aftermath(picked: String, before: float, tag: String) -> void:
	_ticks(60)
	var c := _c()
	var signed := picked == Column.SIGN
	_check(_shown() == (c.strokes.size() if signed else 0), tag + "ink")
	_check((c.blotter.position.distance_to(Column.BLOTTER_DOWN) < .01) != signed, tag + "blotter")
	var light: float = c.rig.get_meta("eye_glow").position.y - before
	_check((light > .2) == signed, tag + "lantern")
	var bowed: bool = c.rig.get_meta("body_pivot").scale.y < .95 and light < -.08
	_check(bowed != signed, tag + "she bows over a blank line")


func _elsewhere() -> void:
	# The Night Roll keeps its place, its words and its reach.
	await _enter("ilse", true, true)
	_check(_prompt(Vector3(-1.35, 12, 43)) == "[ E ] READ THE NIGHT ROLL", "Night Roll prompt")
	_tap()
	_check("night_roll" in game.story_flags and _choice() == "", "Night Roll reads as before")
	_check(_prompt(Vector3(-1.35, 12, 43)).contains("JOURNAL"), "Night Roll stays read")
	_check(_prompt(PEN).contains("HEAR WHAT"), "she still asks on a later visit")
	# Unanswered, everything else still works around her.
	_check(_prompt(Vector3(0, 12.05, 35)).contains("PULL THE PAGE"), "the page")
	_check(_prompt(Register.EXIT + Vector3(0, .05, 0)).contains("ORCHARD"), "the root stair")
	game.player.position = PEN
	_tap()
	game.player.position = Register.MAIL + Vector3(-1.4, .05, 0)
	_check(_prompt(game.player.position).contains("LET THEM FINISH"), "the mail stairs wait for her")
	game.narrative.set_gameplay_hud_visible(true)
	for i in 900:
		if not game.narrative.is_speaking():
			break
		game.narrative.tick(.1)
	_tap()
	await _travel("ch7_relay")
	_check(game.level_states.ch6_register.get("column_choice", "") == "", "leaving is not an answer")
	_check(_lines().is_empty(), "her lines stay in the garden")
	game._load_chapter("ch6_register", true, false)
	await physics_frame
	game._capture_chapter_entry()
	game.player.position = BLOTTER
	_tap()
	_hold(80)
	_key(false)
	_check(_choice() == Column.BLANK, "answered on a return")
	game._restart_chapter()
	await physics_frame
	_check(_choice() == "" and not "column_blank" in game.story_flags, "a restart gives the line back")


func _travel(destination: String) -> void:
	var d = game.story_director
	_check(d.is_transitioning(), "travelling to " + destination)
	d._process(.21)
	await process_frame
	d._process(.06)
	d._process(.21)
	await physics_frame
	_check(game.chapter_id == destination, "arrived in " + destination)
