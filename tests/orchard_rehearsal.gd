extends SceneTree
## The optional walk between the Echo and the final choice. Runs in the real
## chapter so it covers save, reload, travel and the permanent choice as well.
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
const Rehearsal = preload("res://scripts/chapters/orchard_rehearsal.gd")
const Orchard = preload("res://scripts/chapters/chapter_5_orchard.gd")
const Save = preload("res://scripts/save_system.gd")
const DT := 1.0 / 60.0
var game
var failures: Array[String] = []


func _initialize():
	create_timer(120).timeout.connect(func(): printerr("REHEARSAL TIMEOUT"); quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		printerr("REHEARSAL CHECK FAILED: ", what)


func _room() -> Dictionary:
	return game.level_root.get_meta("orchard_heart")


# Everything a save would keep, apart from where he is standing and the season clock.
func _durable() -> String:
	var st: Dictionary = game._state().duplicate(true)
	st.erase("season")
	# Through JSON once, because a loaded save holds 3.0 where the game had 3.
	return JSON.stringify(JSON.parse_string(JSON.stringify([st, game.story_flags, game.journal_entries, game.hp, game.flasks, game.mana])))


func _put(x: float, z: float) -> void:
	game.player.position = Vector3(x, .05, z)
	_tick()


func _tick(n := 1, phase := "calm") -> void:
	for i in n:
		Heart.step(game, game._state(), DT, phase)
		var g: Dictionary = Heart.active_guide(game, game._state())
		if str(g.text).length() > 42:
			_check(false, "guide too long: " + g.text)


func _walk(x: float, z: float) -> void:
	for i in 400:
		var to: Vector3 = Vector3(x, 0, z) - game.player.position
		to.y = 0
		if to.length() < .1:
			return
		await physics_frame
		game.player.velocity = to.normalized() * minf(5.0, to.length() * 60.0) + Vector3.DOWN * .5
		game.player.move_and_slide()
		_tick()
	_check(false, "blocked at %s going to %s,%s" % [game.player.position, x, z])


func _start(mode: String) -> void:
	_put(-1.0 if mode == "caelen" else 1.0, -41.5)
	_check(Heart.interact(game).contains("REHEARSE"), mode + " offered on the stone")
	Heart.interact(game, true)
	_check(_room().rehearsal_mode == mode, mode + " silenced")


func _idle(what: String) -> void:
	var room := _room()
	_check(room.rehearsal_mode == "" and room.rehearsal.is_empty(), what + ": idle")
	_check(room.ilse.visible and not room.ilse_shade.visible, what + ": Ilse is there")
	_check(game._state().heart_choice == "" and not game._state().heart_done, what + ": nothing chosen")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.level_states["ch5_orchard"] = Orchard.default_state()
	game._load_chapter("ch5_orchard", true, false)
	await physics_frame
	game.player.position = Vector3(22, .05, 0)
	var st: Dictionary = game._state()
	var coils: Array = game.level_root.get_meta("orchard").coils
	game.has_voltaic = false
	_check(Orchard.guide(game, st).target == Orchard.Mill.PAN_N, "without a fork, use the pans")
	game.has_voltaic = true
	_check(st.chimes == 0 and Orchard.guide(game, st).target == coils[0].node.position, "no bell walk needed")
	st.season = 16
	Orchard.strike(game, coils[0].node)
	Orchard.strike(game, coils[1].node)
	_check(st.mill_caught and not st.get("mill_halted", false), "the song holds through an early answer")
	_check(Orchard.guide(game, st).target == coils[1].node.position, "follow the song to II")
	st.season = 1
	Orchard.strike(game, coils[1].node)
	_check(st.mill_method == "answer" and "mill_answer" in game.story_flags, "the song goes back in the calm")
	game.level_states.ch5_orchard.merge({
		"mill_done": true, "hospital_done": true, "open_roots": true, "graft_choice": "keep",
		"heart_met": true, "heart_woken": true, "heart_knots": 3, "heart_echo": "heard",
		"dead": ["heart_w0_0", "heart_w0_1", "heart_w1_0", "heart_w1_1", "heart_w1_2"],
	}, true)
	game._load_chapter("ch5_orchard", true, false)
	await physics_frame
	game.hp = game.max_hp

	# Not on offer until the heart has named both costs, and never in the way.
	_put(-1, -41.5)
	_check(Heart.interact(game) == "" and not _room().rehearsal_marks[0].visible, "not before the offer")
	_put(0, -45)
	Heart.interact(game, true)
	_put(-1, -41.5)
	_check(not Heart.interact(game).contains("REHEARSE"), "nor on top of the offer")
	_hear_out()
	_tick()
	_check(_room().rehearsal_marks[0].visible and _room().rehearsal_marks[1].visible, "both marks show")
	_check(Heart.guide(game._state()).text.contains("CHOOSE"), "the objective is still the choice")
	_put(-3.4, -46.5)
	_check(Heart.interact(game).contains("CANNOT BE UNDONE"), "the real choice is ready without rehearsing")
	var before := _durable()

	await _caelen()
	_check(_durable() == before, "Caelen's walk leaves nothing behind")
	await _ilse()
	_check(_durable() == before, "Ilse's walk leaves nothing behind")
	_exits()
	_check(_durable() == before, "stopping leaves nothing behind")
	_chorus()
	_check(_durable() == before, "the Choir does no harm during a walk")
	await _reloads()
	_check(game._state().mill_method == "answer" and "mill_answer" in game.story_flags, "the answer survives both walks and reloads")
	await _choices()

	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if not failures.is_empty():
		printerr("REHEARSAL FAIL: ", failures)
		quit(1)
		return
	print("REHEARSAL PASS: both walks, wrong turns, waiting, exits, chorus, death, save, reload, travel, permanent choices")
	quit()


func _caelen() -> void:
	_start("caelen")
	var r: Dictionary = _room().rehearsal
	# She calls the first row. Ignoring her costs a pace and nothing else.
	await _walk(-1.7, -38.2)
	_put(-1.7, -37.8)
	_check(r.next == 0 and game.player.position.z < -39, "the pool side goes under")
	_check(Heart.interact(game).contains("CALL OUT"), "he can try to call")
	Heart.interact(game, true)
	_check(game.labels.message.text.contains("NOTHING COMES OUT"), "and cannot")
	await _walk(1.7, -38.6)
	await _walk(1.7, -37.0)
	_check(r.next == 1, "her side holds")
	# She cannot tell. The sunk board is for his eyes.
	_check(r.boards[1][1].position.y < .07 and r.boards[1][0].position.y > .07, "the unsound board shows")
	await _walk(-1.7, -36.0)
	await _walk(-1.7, -34.0)
	_check(r.next == 2, "second row")
	_tick(120)
	_check(_room().ilse.position.x < -1 and r.boards[2][0].position.y < .07, "she waits on the board that is going")
	_put(-1.7, -31.0)
	_check(r.next == 2 and game.player.position.z < -32, "following her is wrong")
	await _walk(1.7, -32.6)
	await _walk(1.7, -30.4)
	_check(r.next == 3, "he stands somewhere else")
	_tick(90)
	_check(_room().ilse.position.x > 1, "and she comes to him")
	await _walk(1.0, -28.8)
	_idle("after Caelen's walk")
	_check(game.narrative.is_group_live(Rehearsal.GROUP), "the last lines are allowed to finish")
	_tick(700)
	_check(_room().ilse.position.distance_to(Heart.ILSE_PLACE) < .3, "Ilse walks back")


func _ilse() -> void:
	_start("ilse")
	var room := _room()
	var r: Dictionary = room.rehearsal
	_tick()
	_check(not room.ilse.visible, "Ilse is absent")
	_check(r.roots[1][0].get_meta("humming") and r.roots[1][1].get_meta("humming"), "far roots all hum")
	await _walk(1.7, -40.0)
	_check(Heart.interact(game).contains("ASK ILSE"), "he can ask")
	_check(r.roots[0][0].get_meta("humming") and not r.roots[0][1].get_meta("humming"), "the bad side falls silent")
	_check(r.roots[0][1].scale.x < .6, "silence can be seen")
	_put(1.7, -37.8)
	_check(r.next == 0 and game.player.position.z < -39, "silence was the warning")
	await _walk(-1.7, -38.8)
	await _walk(-1.7, -37.4)
	_check(r.next == 1, "first row")
	await _walk(1.7, -36.4)
	await _walk(1.7, -34.3)
	_check(r.next == 2, "second row")
	await _walk(-1.7, -33.0)
	_check(not r.roots[2][0].get_meta("humming") and not r.roots[2][1].get_meta("humming"), "she is busy elsewhere")
	_put(-1.7, -31.0)
	_check(r.next == 2 and game.player.position.z < -32, "the right side is no good unheard")
	_tick(230)
	_check(r.back and r.roots[2][0].get_meta("humming") and not r.roots[2][1].get_meta("humming"), "waiting brings it back")
	await _walk(-1.7, -30.4)
	_check(r.next == 3, "third row")
	await _walk(-1.0, -28.8)
	_idle("after Ilse's walk")


func _exits() -> void:
	for mode: String in ["caelen", "ilse"]:
		_start(mode)
		_check(Heart.interact(game).contains("STOP"), "stop on the stone")
		Heart.interact(game, true)
		_idle(mode + " stopped by hand")
		_check(not game.narrative.is_group_live(Rehearsal.GROUP), "its lines stop too")
		for way in [Vector2(-7, -38), Vector2(7, -38), Vector2(0, -44.5)]:
			_start(mode)
			_put(way.x, way.y)
			_idle("%s left at %s" % [mode, way])
		# Dropped straight onto a choice: the walk ends before anything can be given.
		_start(mode)
		game.player.position = Heart.CAELEN_ROOT + Vector3(0, .05, .4)
		_check(not Heart.interact(game, true).contains("ROOT YOUR VOICE"), "no choice mid-walk")
		Heart._choose(game, game._state(), _room(), "caelen")
		_check(game._state().heart_choice == "", "the choice itself refuses too")
		_tick()
		_idle("walked onto the mark")
		_check(Heart.interact(game).contains("ROOT YOUR VOICE"), "the choice comes back")
		_start(mode)
		var hp: int = game.hp
		game.hp = 0
		_tick()
		game.hp = hp
		_idle("died mid-walk")


func _chorus() -> void:
	_start("ilse")
	_tick(2, "warning")
	for i in 90:
		game.hurt_cooldown = 0.0
		game.player.position = Vector3(1 + .05 * (i % 2), .05, -40)
		_tick(1, "chorus")
	_put(0, -44.5)
	for i in 60:
		game.hurt_cooldown = 0.0
		game.player.position.x += .05 * (1 if i % 2 == 0 else -1)
		_tick(1, "chorus")
	_check(game.hp == game.max_hp, "no harm mid-walk or in the rest of that chorus")
	_tick()
	var hp: int = game.hp
	for i in 60:
		game.hurt_cooldown = 0.0
		game.player.position.x += .05 * (1 if i % 2 == 0 else -1)
		_tick(1, "chorus")
	_check(game.hp == hp, "nor in the next: an open heart has stopped hunting")
	game.hp = hp
	_tick()


func _quay_and_back() -> void:
	game._load_chapter("ch4_hollow", true, false)
	await physics_frame
	game._load_chapter("ch5_orchard", true, false)
	await physics_frame
	_tick()


func _reloads() -> void:
	# The trip writes the quay's own arrival entries. Make it once without a
	# rehearsal, so the comparison only sees what a rehearsal adds.
	var flags: Array = game.story_flags.duplicate()
	await _quay_and_back()
	var added: Array = game.story_flags.filter(func(f): return not flags.has(f))
	print("quay trip alone adds ", added)
	var before := _durable()
	for mode: String in ["caelen", "ilse"]:
		_start(mode)
		_put(1.0 if mode == "caelen" else -1.0, -37.0)
		_check(_room().rehearsal.next == 1, "part way through")
		_check(Save.write_save(game, false), "saved mid-walk")
		_check(not JSON.stringify(Save.read_save(false)).contains("rehears"), "the save knows nothing of it")
		game._load_game(false)
		await physics_frame
		_tick()
		_idle(mode + " reloaded")
		_check(_durable() == before, mode + " reload keeps exactly what he had")
		_check(not game.narrative.is_group_live(Rehearsal.GROUP), "no lines carried over")
		_start(mode)
		await _quay_and_back()
		_idle(mode + " left the chapter")
		_check(_durable() == before, mode + " leaving keeps exactly what he had")


func _choices() -> void:
	var kept: Dictionary = game._state().duplicate(true)
	for choice: String in ["caelen", "ilse"]:
		game.level_states["ch5_orchard"] = kept.duplicate(true)
		game._load_chapter("ch5_orchard", true, false)
		await physics_frame
		# Trying one cost must not decide the other way.
		_start("ilse" if choice == "caelen" else "caelen")
		_put(0, -44.5)
		var at: Vector3 = Heart.CAELEN_ROOT if choice == "caelen" else Heart.ILSE_PLACE
		_put(at.x, at.z + .4)
		_check(Heart.interact(game).contains("CANNOT BE UNDONE"), choice + " still warns")
		Heart.interact(game, true)
		_check(game._state().heart_choice == choice and game._state().heart_done, choice + " is permanent")
		_put(1, -41.5)
		_check(not Heart.interact(game, true).contains("REHEARSE") and _room().rehearsal_mode == "", "no rehearsal afterwards")
		_check(not _room().rehearsal_marks[0].visible, "marks are gone")


## Everyone finishes speaking.
func _hear_out() -> void:
	game.narrative.set_gameplay_hud_visible(true)
	for i in 4000:
		if not game.narrative.is_busy():
			return
		game.narrative.tick(.1)
