extends SceneTree

const Station = preload("res://scripts/chapters/relay_station.gd")
const Save = preload("res://scripts/save_system.gd")

func _initialize():
	create_timer(180).timeout.connect(func(): quit(1))
	call_deferred("_run")

func _run():
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	for route in ["", "lost", "sign", "blank"]:
		var register: Dictionary = game.level_states.ch6_register
		register.column_choice = "sign" if route == "lost" else route
		game.level_states.ch7_relay = preload("res://scripts/chapters/chapter_registry.gd").default_state("ch7_relay")
		game._load_chapter("ch7_relay", true, false)
		await physics_frame
		var st: Dictionary = game._state()
		var room: Dictionary = game.level_root.get_meta("relay")
		game.player.position = Station.TICKET + Vector3.RIGHT
		game._use()
		assert(st.letter)
		st.line_lost = "sorters" if route == "lost" else ""
		game.player.position = Station.SENDER + Vector3.LEFT
		game._use()
		assert(st.sent and not room.receipt.visible)
		if route == "sign":
			assert(Save.write_save(game, false))
			game._load_game(false)
			room = game.level_root.get_meta("relay")
		else:
			Station.step(game, room, 4.0)
		assert(room.receipt.visible == (route in ["sign", "blank"]))
		if room.receipt.visible:
			assert(("CAELEN" in room.address.text) == (route == "sign"))
			game._update_prompt()
			assert("RETURN SLIP" in game.labels.prompt.text)
			game._use()
			assert(not room.receipt.visible and game._state().post_address == "taken")
			var note: Dictionary = game.journal_entries.back()
			assert(note.id == "relay_address" and ("Caelen" in note.body) == (route == "sign"))
			assert(Save.write_save(game, false))
			game._load_game(false)
			assert(not game.level_root.get_meta("relay").receipt.visible)
			game.story_flags.erase("relay_address")
	game.free()
	await process_frame
	print("RETURN POST PASS • skipped, sealed, signed, blank and reload")
	quit()
