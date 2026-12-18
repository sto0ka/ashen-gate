extends SceneTree
const Walk = preload("res://scripts/chapters/porters_crossing.gd")
const Save = preload("res://scripts/save_system.gd")
var game
var blocked: Array[String] = []


func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch2_tower", true, false)
	await physics_frame
	var room: Dictionary = game.level_root.get_meta("porters_crossing")
	assert(room.gates[0].collision_layer != 0)
	game.player.position = Vector3(4.55, .05, 8.8)
	game._update_prompt()
	assert(game.labels.prompt.text.contains("SHIFT BOARD"))
	game._use()
	assert(game.story_flags.has("inscription_night_porters"))
	# The original ground-level door and both Choir stairways remain passable
	# while the span is still parked and an upper walkway crosses the door.
	game.player.position = Vector3(-13.9, .05, 2.1)
	await _walk(Vector3(-21, 0, 2.1))
	for x in [-11.05, 11.05]:
		game.player.position = Vector3(x, .05, 8.25)
		await _walk(Vector3(x, 6, -11.4))
		await _walk(Vector3(x, 0, 8.25))
	game.player.position = Walk.WEST
	room.load.position = Walk.EAST + Vector3.UP * .54
	room.load.linear_velocity = Vector3.ZERO
	game.held_body = room.load
	for i in 10:
		await physics_frame
	assert(not game._state().porters_lowered)
	game.held_body = null
	for i in 170:
		await physics_frame
	assert(game._state().porters_lowered and room.gates[0].collision_layer == 0)
	assert(is_equal_approx(room.deck.position.y, 3.5))
	assert(game.pickups.any(func(e): return e.id == "porters_share"))
	assert(game.story_flags.has("porters_balance"))
	assert(Save.write_save(game))
	game._load_game(false)
	await physics_frame
	room = game.level_root.get_meta("porters_crossing")
	assert(room.gates[0].collision_layer == 0 and is_equal_approx(room.deck.position.y, 3.5))
	game.player.position = Vector3(-18.4, .05, 10.7)
	for p in [
		Vector3(-18.4, 3.5, -3),
		Vector3(-7.45, 3.5, -3),
		Vector3(-7.45, 3.5, 3.5),
		Vector3(7.45, 3.5, 3.5),
		Vector3(7.45, 3.5, -3),
		Vector3(18, 3.5, -3)
	]:
		await _walk(p)
	# Check the approach to the bridge from the Foundry side too.
	await _walk(Vector3(7.45, 3.5, -3))
	await _walk(Vector3(7.45, 3.5, 3.5))
	await _walk(Vector3(-7.45, 3.5, 3.5))
	game._state().porters_lowered = false
	game._load_chapter("ch2_tower", true, false)
	await physics_frame
	room = game.level_root.get_meta("porters_crossing")
	game._smash_pot(room.brake)
	for i in 60:
		await physics_frame
	assert(game._state().porters_lowered and room.gates[0].collision_layer == 0)
	assert(not game.pickups.any(func(e): return e.id == "porters_share"))
	assert(game.story_flags.has("porters_break"))
	assert(Save.write_save(game))
	game._load_game()
	await physics_frame
	room = game.level_root.get_meta("porters_crossing")
	assert(room.gates[1].collision_layer == 0 and game._state().broken.has(Walk.BRAKE))
	assert(not game.pickups.any(func(e): return e.id == "porters_share"))
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if not blocked.is_empty():
		printerr("PORTERS FAIL: ", blocked)
		quit(1)
		return
	print("PORTERS PASS: shift board, balanced load, both reloads, original Tower stairs and Gallery door, two-way crossing and brake release")
	quit()


func _walk(target: Vector3):
	var player: CharacterBody3D = game.player
	for tick in 330:
		await physics_frame
		var offset := target - player.global_position
		offset.y = 0
		if offset.length() < .15:
			break
		player.velocity = (
			offset.normalized() * 5 + Vector3.UP * (-.5 if player.is_on_floor() else player.velocity.y - .32)
		)
		player.move_and_slide()
	if player.position.distance_to(target) >= .45:
		blocked.append("Blocked at %s going to %s" % [player.position, target])
