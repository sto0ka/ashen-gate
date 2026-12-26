extends SceneTree

const Orchard = preload("res://scripts/chapters/chapter_5_orchard.gd")
const Save = preload("res://scripts/save_system.gd")

func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	call_deferred("_run")

func _run():
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	for choice in ["", "self", "help"]:
		game.level_states.ch4_hollow.porter_choice = choice
		game.level_states.ch4_hollow.porter_ready = choice == "help"
		game._load_chapter("ch5_orchard", true, false)
		await physics_frame
		assert(game.level_root.get_meta("orchard").has("tally") == (choice == "help"))
	game.player.position = Vector3(-2.2, .1, 27)
	game._update_prompt()
	assert("NOLL" in game.labels.prompt.text)
	game._use()
	var tally: Dictionary = game.level_root.get_meta("orchard").tally
	assert(tally.next == 1)
	for tick in 40:
		game._update_puzzles(.05)
		if tick in [10, 15, 24, 35]:
			assert(tally.next == [10, 15, 24, 35].find(tick) + 1)
	assert(game._state().chimes == 0)
	assert(game.story_flags.count("noll_tally") == 1)
	assert(Save.write_save(game, false))
	game._load_game(false)
	assert(game.level_root.get_meta("orchard").tally.next == 4)
	game._use()
	assert(game.story_flags.count("noll_tally") == 1)
	game.free()
	await process_frame
	print("NOLL PASS • crossing, rhythm, optional clue, silent reload")
	quit()
