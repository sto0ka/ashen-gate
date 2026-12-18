extends SceneTree

const Level = preload("res://scripts/level_builder.gd")
var game


func _initialize():
	create_timer(50).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	Level.slab(game.level_root, "grasp_floor", Rect2(90, -12, 20, 24), 0, game.mats.stone)
	game.player.position = Vector3(100, 0, 0)
	game.player.rotation = Vector3.ZERO
	game.head.rotation = Vector3.ZERO
	game.camera.transform = Transform3D.IDENTITY
	var eye: Vector3 = game.camera.global_position
	var wall := Level.box(
		game.level_root, "cover", eye + Vector3.FORWARD * 2, Vector3(3, 4, .2), game.mats.stone, true
	)
	var caster := CharacterBody3D.new()
	game.level_root.add_child(caster)
	caster.position = eye + Vector3.FORWARD * 5 - Vector3.UP * 1.65
	game._enemy_cast(caster, false)
	game._enemy_cast(caster, false)
	await physics_frame
	await physics_frame
	assert(game.grasp.incoming(game).is_empty(), "Can't steal a bolt through a wall")
	wall.queue_free()
	await physics_frame
	await physics_frame
	game._update_reticle_hint()
	assert(game.labels.reticle_hint.text.contains("CATCH"))
	game._toggle_grasp()
	assert(game.enemy_bolts.size() == 1 and is_instance_valid(game.grasp.charge))
	game.player.rotation.y = PI / 2
	game.grasp.step(game, .25)
	assert(game.grasp.incoming(game).is_empty(), "Out of sight")
	game._pot(eye + Vector3.LEFT * 4 - Vector3.UP * .43, "redirect_test", "")
	var urn: RigidBody3D = game.breakables.back()
	urn.freeze = true
	await physics_frame
	game._hurl_held()
	assert(game.bolts.back().kind == "reflected")
	for i in 15:
		game._update_bolts(1.0 / 60)
	assert("redirect_test" in game._state().broken, "Aim the captured spell independently of its caster")
	game.player.rotation.y = 0
	game._toggle_grasp()
	game.grasp.step(game, 4.1)
	assert(not is_instance_valid(game.grasp.charge) and game.enemy_bolts.is_empty())
	game._pot(eye + Vector3.FORWARD * 3 - Vector3.UP * .43, "grasp_test", "")
	var carried: RigidBody3D = game.breakables.back()
	await physics_frame
	game._toggle_grasp()
	assert(game.held_body == carried)
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	for i in 15:
		game._input(wheel)
	game.grasp.step(game, .016)
	assert(is_equal_approx(game.grasp.distance, 5.75) and carried.linear_velocity.z < 0)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for i in 20:
		game._input(wheel)
	game.grasp.step(game, .016)
	assert(is_equal_approx(game.grasp.distance, 1.55) and carried.linear_velocity.z > 0)
	game._toggle_grasp()
	assert(carried.gravity_scale == 1 and game.held_body == null)
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	print("GRASP PASS: cover, single catch, redirected impact, expiry, reach and release")
	quit()
