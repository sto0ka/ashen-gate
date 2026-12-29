extends SceneTree

const Reach = preload("res://scripts/chapters/chapter_8_reach.gd")
const Field = Reach.Field
const Lamp = Field.Lamp
const Station = Reach.PARTS.station
const Smoke = preload("res://tests/smoke.gd")
const Save = preload("res://scripts/save_system.gd")
const AT_WHEEL := Vector3(-29.32, .06, -4)
const DT := 1. / 60
var game
var st: Dictionary
var r: Dictionary


func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _visit(heart: String):
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_states.ch5_orchard.heart_choice = heart
	game.level_states.ch8_reach = game.ChapterRegistry.default_state("ch8_reach")
	game._load_chapter("ch8_reach", true, false)
	await _refresh()


func _refresh():
	await physics_frame
	st = game._state()
	r = game.level_root.get_meta("reach")
	Smoke.hear_out(game)


func _use(pos: Vector3, prompt: String):
	game.player.position = pos
	game._update_prompt()
	assert(prompt in game.labels.prompt.text, "%s at %s" % [game.labels.prompt.text, pos])
	game._use()


func _advance(frames: int, hunt := false):
	for i in frames:
		game.elapsed += DT
		Field.Sound.tick_noises(game.noise_events, DT)
		Field.step(game, st, r, DT, "calm")
		if hunt:
			game._update_enemies(DT)


func _check_light(lit: bool):
	assert(r.landing.is_visible_in_tree() == lit)
	assert(r.pane.material_override.emission_enabled == lit)
	assert(r.coil.visible == not st.coil_done)


func _finish(lit: bool):
	st.reed_done = true
	_use(Station.COIL_USE, "INDUCTION")
	_use(Station.REED_USE, "BRASS")
	Smoke.hear_out(game)
	st.station_call = Station._call_len()
	_use(Station.OPEN_USE, "OPEN BAND")
	game._use()
	assert(st.station_done)
	_check_light(lit)
	Smoke.hear_out(game)
	_use(Reach.FIRE + Vector3.RIGHT * 1.5, "SIGN")
	assert(game.journal_entries.back().id == "reach_home")
	assert(("wreck lamp" in game.journal_entries.back().body) == lit)
	game._load_chapter("ch8_reach", true, false)
	await _refresh()
	_check_light(lit)
	assert(st.station_done and not r.arrow.visible)


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	Smoke.TestAudio.install(game)

	await _visit("")
	_check_light(true)
	_use(Field.COIL + Vector3.RIGHT * 2.27, "TAKE THE COPPER COIL")
	_check_light(false)
	var old := Save.read_save(true).level_states.ch8_reach as Dictionary
	assert(not old.has("dynamo") and not old.has("strike_south"))
	game._load_game(true)
	await _refresh()
	_check_light(false)
	await _finish(false)

	await _visit("caelen")
	_use(AT_WHEEL, "DYNAMO")
	assert(not game.narrative.is_busy() and st.dynamo and not r.rooted)
	var start: float = r.wheel.rotation.x
	game.player.position = Reach.FIRE
	_advance(300)
	game.player.position = AT_WHEEL
	game.journal_panel.show()
	_advance(300)
	game.journal_panel.hide()
	game.narrative.say("ILSE", "Wait.", 2)
	_advance(300)
	assert(r.wheel.rotation.x == start and r.beat == .75 and game.noise_events.is_empty())
	Smoke.hear_out(game)
	assert(game.hp == game.max_hp)
	_hunt()
	assert(Save.write_save(game))
	game._load_game()
	await _refresh()
	assert(st.dynamo and r.strike == 1 and r.pads[0].visible and r.arrow.visible)
	_advance(60)
	assert(game.noise_events.back().pos == Lamp.SHOES[1])
	_use(Field.COIL + Vector3.BACK * 1.6, "TAKE THE COPPER COIL")
	_check_light(true)
	_advance(480)
	assert(game.noise_events.is_empty() and not r.arrow.visible)
	game._load_game(true)
	await _refresh()
	_check_light(true)
	await _finish(true)

	await _visit("")
	_use(AT_WHEEL, "DYNAMO")
	assert(not game.narrative.is_busy())
	# The outer path skirts the folds. A hunter on the inner rail can still be drawn into one.
	var rust: CharacterBody3D
	for enemy in game.enemies:
		if enemy.get_meta("id") == "reach_rust":
			rust = enemy
	rust.position = Vector3(-36, .08, 4.5)
	_advance(100, true)
	assert(rust.position.z < 2.4 and rust.get_meta("hp") == rust.get_meta("max_hp") - 55)
	assert(game.hp == game.max_hp)
	for i in 2:
		_use(Lamp.SHOES[i] + Vector3(1.3, -1.12, 0), "FELT")
		assert(r.strike == 1 - i and r.pads[i].visible)

	await _visit("ilse")
	_use(AT_WHEEL, "DYNAMO")
	var line: Dictionary = game.narrative.get_active_line()
	assert(r.rooted and line.speaker == "ILSE" and line.line == line.line.to_lower())
	Smoke.hear_out(game)
	for i in 2:
		game.player.position = Lamp.SHOES[i] + Vector3(1.3, -1.12, 0)
		assert(Field.interact(game, st, true).is_empty())
		game.player.position = AT_WHEEL
		var aim: Vector3 = game.camera.global_position.direction_to(Lamp.SHOES[i] - Vector3.UP * .1)
		game.player.rotation.y = atan2(-aim.x, -aim.z)
		game.head.rotation.x = asin(aim.y)
		# A live fold still intercepts a throw. Its ten quiet seconds let the next through.
		for attempt in 3:
			Reach.probe(game)
			assert(r.flight > 0)
			_advance(36)
			if r.index < 0:
				break
			assert(st.quiet[r.index] > 9 and r.strike == i)
		assert(r.end.distance_to(Lamp.SHOES[i]) < 1 and r.strike == 1 - i)
		assert(r.pads[i].visible and not r.pads[1 - i].visible)
		assert(r.pads[i].scale.x < 1 and r.pads[i].get_child(0).name == "leaf")
		_advance(240)
		assert(r.pads[i].scale == Vector3.ONE)
		assert(game.noise_events.size() == 1 and game.noise_events.back().pos == Lamp.SHOES[1 - i])
	_use(Field.COIL + Vector3.BACK * 1.6, "COPPER COIL")
	_check_light(true)
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	print("REACH LAMP PASS: light, saves, log, two shoes, three hearts, real throws and hunter routes")
	quit()


func _hunt():
	var nail: CharacterBody3D
	var pitch: CharacterBody3D
	for enemy in game.enemies:
		match enemy.get_meta("id"):
			"reach_nail": nail = enemy
			"reach_pitch": pitch = enemy
	assert(nail and pitch and game.enemies.filter(func(e): return e.get_meta("kind") == "stalker").size() == 3)
	var home := nail.position
	_advance(46, true)
	assert(game.noise_events.size() == 1 and game.noise_events[0].pos == Lamp.SHOES[0])
	assert(absf(r.hammers[0].rotation.x) < .04 and r.rocker.rotation.x > .2)
	_advance(105, true)
	assert(nail.position.distance_to(Lamp.SHOES[0]) < 2.2 and home.distance_to(nail.position) > 4)
	_use(Lamp.SHOES[1] + Vector3(1.3, -1.12, 0), "FELT")
	game.player.position = AT_WHEEL
	_advance(130, true)
	assert(game.noise_events.size() == 1 and game.noise_events[0].pos == Lamp.SHOES[1])
	_advance(86, true)
	assert(nail.position.z > -8 and r.wheel.rotation.x != 0)
	_advance(118, true)
	assert(nail.position.distance_to(Lamp.SHOES[1]) < 2.4)
	assert(pitch.get_meta("search_time", 0.) == 0.)
