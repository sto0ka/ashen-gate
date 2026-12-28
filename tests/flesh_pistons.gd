extends "res://tests/cathedral.gd"
## Ride the actual moving bodies with the standard jump and gravity.
func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.pause_menu.close_menu()
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch14_flesh",true,false)
	await physics_frame
	game._state().pulse = .26
	var body: CharacterBody3D = game.player
	body.position = Vector3(-28,.08,0)
	var riding := {}
	# Board at rest, jump twice before the upstroke, ride, then jump ashore.
	for i in 394:
		await physics_frame
		game._update_puzzles(1./60.)
		var jump := i in [40,87,297]
		if jump:
			check(body.is_on_floor(),"footing for jump at frame %d" % i)
		var target := -31.5 if i<40 else (-34.5 if i<87 else (-37.5 if i<297 else -41.5))
		var fall := -.1 if body.is_on_floor() else body.velocity.y-.3
		body.velocity = Vector3(clampf((target-body.position.x)*12,-5.5,5.5),6.3 if jump else fall,0)
		body.move_and_slide()
		game.loose_things.watch_footing(body)
		if i == 290:
			riding = Save.serialize_game(game)
			check(body.position.y>5.2 and body.is_on_floor(),"piston carried player to full height")
	check(body.position.y>6 and body.position.x< -41 and body.is_on_floor(),"balcony landing")
	await _walk(Vector3(-46,6.2,0))
	game._use()
	check(game._state().lung_done and not game._state().lung_windway,"breathlock without stair")
	game._restore_game(riding,"")
	await physics_frame
	check(body.position.x > -30 and body.position.x < -27 and body.position.y < .3,"reload at the foot of the pistons")
	check(game._state().lung_guard == "awake","the guard stays awake after reloading the ride")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("FLESH PISTONS PASS")
	quit(failures)
