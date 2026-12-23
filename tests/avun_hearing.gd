extends SceneTree

const AI = preload("res://scripts/enemy_ai.gd")
const Sounds = preload("res://scripts/physics_sandbox.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	# Hearing uses PhysicsSandbox noise events. Keep device playback out of this test.
	preload("res://tests/smoke.gd").TestAudio.install(game)
	for i in 5:
		await process_frame
	game.set_physics_process(false)
	var keeper: CharacterBody3D
	for enemy in game.enemies:
		if enemy.get_meta("id") == "court_stalker":
			keeper = enemy
	assert(keeper != null)
	game.noise_events.clear()
	var player: CharacterBody3D = game.player
	keeper.global_position = Vector3(21, -0.7, -7.5)
	keeper.velocity = Vector3.ZERO
	player.global_position = Vector3(21, -0.7, -4.5)
	keeper.set_meta("home_pos", Vector3(21, -0.7, -10))
	await physics_frame
	AI._update_enemy(game, keeper, player, 1.0 / 60.0, PI / 0.75)
	assert(keeper.velocity.z < 0, "Keeper tracked a silent player through the partition")

	# A decoy in the central aisle should draw Avun through the north arch.
	player.global_position = Vector3(0, 0, 20)
	keeper.global_position = Vector3(25.5, -0.7, -10)
	keeper.velocity = Vector3.ZERO
	keeper.set_meta("home_pos", keeper.global_position)
	var lure := Vector3(19, -0.7, -2)
	Sounds.emit_noise(game.noise_events, lure, 22.0, 2.2)
	var passed_arch := false
	for i in 240:
		await physics_frame
		AI._update_enemy(game, keeper, player, 1.0 / 60.0, i / 60.0)
		Sounds.tick_noises(game.noise_events, 1.0 / 60.0)
		if i == 0:
			assert(keeper.get_meta("sound_route").size() == 3)
			Sounds.emit_noise(game.noise_events, Vector3(25, 0, -11), 16.0, 1.1)
		if i == 1:
			assert(keeper.get_meta("sound_route").back() == lure, "A footfall drowned out the crash")
		if absf(keeper.global_position.z + 6.0) < 0.25 and keeper.global_position.x > 24.0:
			passed_arch = true
		if keeper.global_position.distance_to(lure) < 1.15:
			break
	assert(passed_arch and keeper.global_position.distance_to(lure) < 1.15, "Keeper never reached the decoy")
	# No repeated pings from the old event after focus expires. A new
	# impact should redirect him even before the earlier sound expires.
	assert(keeper.get_meta("sound_route").back() == lure)
	keeper.set_meta("search_time", 0.001)
	AI._update_enemy(game, keeper, player, 1.0 / 60.0, 2.9)
	assert(keeper.get_meta("return_route").size() == 3, "No way back through the arch")
	var second := Vector3(25, -0.7, 1)
	Sounds.emit_noise(game.noise_events, second, 22.0, 2.2)
	AI._update_enemy(game, keeper, player, 1.0 / 60.0, 3.0)
	assert(keeper.get_meta("sound_route").back() == second)
	# The distraction buys a way past at a distance, not melee immunity.
	player.global_position = keeper.global_position + Vector3.RIGHT * 3.5
	keeper.set_meta("attack", 0.0)
	await physics_frame
	AI._update_enemy(game, keeper, player, 1.0 / 60.0, 3.1)
	assert(keeper.get_meta("pending") == "")
	player.global_position = keeper.global_position + Vector3.RIGHT * 1.8
	await physics_frame
	AI._update_enemy(game, keeper, player, 1.0 / 60.0, 3.2)
	assert(keeper.get_meta("pending") == "melee", "Decoy prevented a close-range attack")
	print("PASS: Avun respects cover, finds the north arch, follows new impacts and defends himself")
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	for i in 3:
		await process_frame
	quit()
