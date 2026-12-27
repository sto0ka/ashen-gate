extends SceneTree
const Save = preload("res://scripts/save_system.gd")
const Reach = preload("res://scripts/chapters/chapter_8_reach.gd")
const Glass = preload("res://scripts/chapters/chapter_9_glass.gd")
var game
var errors := 0


func _initialize():
	create_timer(180).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch8_reach", true, false)
	assert(not game.story_director.request_transition("to_glass"))
	game._state().merge(
		{
			"station_done": true,
			"station_choice": "private",
			"coil_done": true,
			"reed_done": true,
			"reach_home": true
		},
		true
	)
	game.player.position = Reach.LIFT + Vector3(-1.6, .08, 0)
	Save.write_save(game, true)
	var old = Save.read_save(true)
	old.level_states.erase("ch9_glass")
	assert(Save._write_json(Save.CHECKPOINT_PATH, old))
	game._load_game(true)
	await physics_frame
	game.story_director.step_physics(.85)
	_use("GLASS PARISH")
	await _travel("ch9_glass")
	assert(game.level_states.ch8_reach.station_choice == "private")
	assert(Save.read_save(true).chapter_id == "ch9_glass")
	_walk(0, 18.5)
	_walk(4.7, 18.5)
	game.player.rotation.y = 0
	game.head.rotation.x = 0
	await physics_frame
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_5
	game.settings.last_word = KEY_5
	game._input(key)
	_advance(.4)
	assert(Glass.phase(game._state()) == "blackout")
	assert(game.level_root.get_meta("parish").guards[0].get_meta("stagger") > 0)
	game._save_game()
	game._load_game()
	await physics_frame
	assert(game._state().blackout > 14)
	_walk(7, 18.5)
	_walk(7, 20.7)
	_walk(11, 20.7)
	_walk(11, 9)
	_walk(1.4, 9)
	assert(game.player.position.y > 3.9)
	_use("TOLL BOX")
	assert(game._state().cache)
	_advance(17.)
	assert(Glass.phase(game._state()) == "live")
	game.player.position = Vector3(0, .08, 0)
	_walk(-19, 0)
	_walk(19, 0)
	_walk(0, 0)
	_walk(0, -29)
	# Enter the confessional from the market and cross the actual mirror,
	# panel and lathe clearances in both directions with the player capsule.
	game.player.position = Vector3(-50, .08, 4.3)
	_walk(-53, 4.3)
	for pause in [.72, .22, .72, 2.]:
		_use("KNOCK")
		_advance(pause)
	await physics_frame
	assert(game._state().clinic_mirror_open)
	_walk(-55, 4.3)
	_walk(-54.77, -4)
	_use("DRAWER")
	_walk(-55, -15.2)
	_use("PAINTED PANEL")
	_advance(.75)
	await physics_frame
	_walk(-52.4, -15.2)
	_walk(-52.4, -21.1)
	_use("COPY")
	_use("AGAIN TO CUT")
	assert(game._state().clinic_done)
	_walk(-52.4, -15.2)
	_walk(-55, -15.2)
	_walk(-55, 4.3)
	_walk(-50, 4.3)
	game.story_director.step_physics(.85)
	_at(Glass.EXIT + Vector3.FORWARD, "GREY REACH")
	await _travel("ch8_reach")
	assert(game.player.position.distance_to(Reach.LIFT) < 2)
	assert(game.level_states.ch9_glass.cache)
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	if errors == 0:
		print(
			"GLASS PASS: legacy VIII, night lift, live splice, blackout save, elevated cache, districts, secret passage round trip and return"
		)
	quit(errors)


func _travel(destination: String):
	var d = game.story_director
	assert(d.is_transitioning())
	d._process(.21)
	await process_frame
	d._process(.06)
	d._process(.21)
	await physics_frame
	assert(game.chapter_id == destination and not d.is_transitioning())


func _walk(x: float, z: float):
	var p: CharacterBody3D = game.player
	for i in 420:
		var delta := Vector3(x, p.position.y, z) - p.position
		if delta.length() < .085:
			return
		p.velocity = delta.limit_length(.10) * 60 + Vector3.DOWN * .4
		p.move_and_slide()
	if errors == 0 and p.get_slide_collision_count():
		print(p.get_slide_collision(0).get_normal(), p.get_slide_collision(0).get_collider())
	push_error("Blocked at %s on way to %s" % [p.position, Vector2(x, z)])
	errors += 1
	if errors >= 2:
		quit(1)
	p.position = Vector3(x, .075, z)


func _use(word: String):
	game._update_prompt()
	if not word in game.labels.prompt.text:
		push_error("Missing %s at %s" % [word, game.player.position])
		errors += 1
	game._use()


func _advance(secs: float):
	for i in ceili(secs * 30):
		game._update_puzzles(1. / 30)


func _at(at: Vector3, text: String):
	game.player.position = at + Vector3.UP * .06
	_use(text)
