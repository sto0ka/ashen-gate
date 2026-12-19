extends SceneTree
const Save = preload("res://scripts/save_system.gd")
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
const Press = preload("res://scripts/chapters/register_press.gd")
const Index = preload("res://scripts/chapters/register_indexes.gd")
var game
var errors := 0


func _initialize():
	create_timer(150).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.level_states.ch5_orchard.merge(
		{
			"mill_done": true,
			"hospital_done": true,
			"heart_done": true,
			"heart_choice": "caelen",
			"heart_lead": true,
			"open_roots": true
		},
		true
	)
	game._load_chapter("ch5_orchard", true, false)
	game.player.position = Heart.ROOT_STAIR + Vector3.UP * .08
	Save.write_save(game, true)
	var legacy = Save.read_save(true)
	legacy.level_states.erase("ch6_register")
	assert(Save._write_json(Save.CHECKPOINT_PATH, legacy))
	game._load_game(true)
	await physics_frame
	game.story_director.step_physics(.85)
	_use("CLIMB TO THE REGISTER")
	await _travel("ch6_register")
	assert(game.level_states.ch5_orchard.heart_choice == "caelen")
	var st = game._state()
	assert(not st.word_taken)
	_walk(0, 35)
	_use("PULL THE PAGE")
	await _ride(110)
	assert(game.player.position.y > 1 and game.player.position.y < 12)
	game._save_game()
	game._load_game()
	await physics_frame
	st = game._state()
	assert(st.travel == 1)
	await _ride(190)
	assert(st.page == 1 and game.player.position.y < .1)
	_use("RIDE BACK")
	await _ride(300)
	assert(st.page == 0 and game.player.position.y > 12)
	_use("PULL THE PAGE")
	await _ride(300)
	_walk(0, 16)
	_use("TEAR FREE")
	_ticks(2)
	assert(st.word_taken and st.charges == 2)
	var ev := InputEventKey.new()
	ev.keycode = KEY_5
	ev.pressed = true
	game.head.rotation.x = -.68
	game.settings.last_word = KEY_V
	game._input(ev)
	assert(st.charges == 2)
	ev.keycode = KEY_V
	game._input(ev)
	assert(st.charges == 1 and st.word_pending.size() == 1)
	game._save_game()
	game._load_game()
	await physics_frame
	st = game._state()
	_ticks(80)
	assert(st.charges == 1 and st.word_pending.is_empty())
	game.player.position = Vector3(20, .08, 0)
	_walk(28, 0)
	game.player.position = Index.GOVERNOR_POS + Vector3(-1.5, .05, 0)
	_use("REVERSE")
	_ticks(110)
	assert(st.index_done and game.level_root.get_meta("register").gate.collision_layer == 0)
	game.player.position = Vector3(0, .06, -20)
	_walk(0, -35)
	game.player.position = Vector3(10, .05, -45)
	_ticks(2)
	assert(st.press_awake)
	for point in Press.CHAIN_GUIDES:
		game._register_stamp(point + Vector3.UP, Vector3.LEFT)
		_ticks(3)
	_ticks(160)
	assert(st.press_fallen)
	game.player.position = Press.DOCK_POS + Vector3(0, .05, 1.2)
	_use("DOCK")
	_ticks(120)
	assert(st.press_done)
	game.player.position = Vector3(0, .05, -80)
	_use("GARDEN LIFT")
	assert("register_home" in game.story_flags)
	_walk(0, 56)
	_use("RETURN TO THE ORCHARD")
	await _travel("ch5_orchard")
	assert(game.level_states.ch6_register.press_done)
	assert(game.player.position.distance_to(Heart.ROOT_STAIR) < 2)
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	if errors == 0:
		print(
			"REGISTER PASS: legacy V, moving page reload, input, mid-shot save, bridges, governor, press, lift, return"
		)
	quit(errors)


func _ticks(count: int):
	for i in count:
		game._update_puzzles(1. / 60.)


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


func _ride(count: int):
	for i in count:
		await physics_frame
		game.player.velocity = Vector3.DOWN * .5
		game.player.move_and_slide()
		game._update_puzzles(1. / 60.)
		var page = game.level_root.get_meta("register").lift
		assert(absf(game.player.position.y - page.position.y) < .15)
