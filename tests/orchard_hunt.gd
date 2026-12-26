extends SceneTree

func _initialize():
	create_timer(180).timeout.connect(func(): quit(1))
	call_deferred("_run")

func _run():
	var game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.level_states.ch5_orchard.merge({"mill_halted": true, "mill_method": "ballast", "mill_ambush": true}, true)
	game._load_chapter("ch5_orchard", true, false)
	await physics_frame
	var hunter: CharacterBody3D
	for enemy in game.enemies:
		if enemy.get_meta("id") == "orchard_mill_stk_1":
			hunter = enemy
	assert(is_instance_valid(hunter))
	game.player.position = Vector3(54, .1, 5.6)
	game._update_prompt()
	assert("DRAW TRAPPED VOICE" in game.labels.prompt.text, game.labels.prompt.text)
	game._use()
	assert(game._state().mill_lure == "s")
	# Step away so close-range combat does not override hearing.
	game.player.position = Vector3(46, .1, 0)
	var start := hunter.position
	var heard := false
	for tick in 155:
		await physics_frame
		game._update_enemies(1.0 / 60)
		if hunter.get_meta("search_time", 0.0) > 0 and hunter.get_meta("sound_route").back().z > 4:
			heard = true
	print("Silo hunter ", start, " -> ", hunter.position)
	var passed := heard and hunter.position.z > 1.0
	game.free()
	await process_frame
	quit(0 if passed else 1)
