extends "res://tests/cathedral.gd"
## Real campaign state restores and travel, including an older end-of-line save.
const F = preload("res://scripts/chapters/chapter_14_flesh.gd")


func _walk_through(direction: Vector3):
	# Exercise the actual transition plane, including arming after the landing guard.
	for i in 60:
		await physics_frame
		game.story_director.step_physics(1./60.)
	for i in 45:
		await physics_frame
		game.player.velocity = direction*4.8 + Vector3.DOWN*.5
		game.player.move_and_slide()
		game.story_director.step_physics(1./60.)
		if game.story_director.is_transitioning():
			return
	check(false,"crossing did not fire")


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	for choice in ["ride","burn"]:
		game._load_chapter("ch13_iron",true,false)
		var train: Dictionary = game._state()
		train.merge({"freight_done":true,"engine_done":true,"engine_choice":choice,
			"engine_speed":.25,"engine_stopped":false,"pipe_primed":false},true)
		var old := Save.serialize_game(game)
		old.level_states.erase("ch14_flesh")
		old.level_states.ch13_iron.erase("pipe_primed")
		game._restore_game(old,"")
		await physics_frame
		check(not game.story_director.request_transition("to_flesh"),"no descent in motion")
		for i in 22:
			game._update_puzzles(.1)
		check(Nav.current(game).target==F.Pipe.HATCH,"legacy train sees the pipe")
		game.player.position = Vector3(2.25,.08,-59)
		await _walk(Vector3(4,0,-59))
		await _walk(Vector3(4,0,-61))
		if choice=="burn":
			check(not game.story_director.request_transition("to_flesh"),"cold pipe needs a stroke")
			game._use()
			check(game._state().pipe_primed,"restored the pressure")
			game._use()
		else:
			await _walk_through(Vector3.FORWARD)
		if not await _travel("ch14_flesh"):
			quit(1)
			return
		game._update_puzzles(.1)
		check(Save.read_save(true).chapter_id=="ch14_flesh","arrival checkpoint")
		check(game.player.position.distance_to(Vector3(0,0,32))<.3,"pipe landing")
		var st: Dictionary = game._state()
		check(st.core_arrived and st.core_engine==choice,"arrival story")
		check(game.level_root.get_meta("thorax").door.collision_layer!=0,"core initially sealed")
		if choice=="ride":
			await _walk(Vector3(0,0,21))
			await _walk(Vector3(9,0,21))
			await _walk(Vector3(9,0,24.8))
			game._use()
			game._use()
			check(st.hand_set and not st.hand_found,"inhale holds the key")
			var snapshot := Save.serialize_game(game)
			game._restore_game(snapshot,"")
			await physics_frame
			st = game._state()
			check(st.hand_set and is_equal_approx(st.pulse,.0125),"save retains the phase and grip")
			for i in 42:
				game._update_puzzles(.1)
			var secrets: int = game.map_overlay._secret_count(st)
			game._use()
			game._use()
			check(st.hand_found and game.map_overlay._secret_count(st)==secrets+1,"release once on exhale")
			await _walk(Vector3(9,0,21))
			await _walk(Vector3(0,0,21))
			await _walk(Vector3.ZERO)
			await _walk(Vector3(-19,0,0))
			await _walk(Vector3(-19,0,-13.5))
			await _walk(Vector3(-22,0,-13.5))
			game._use()
			check(st.lung_windway,"open windway")
			for i in 20:
				game._update_puzzles(.1)
			for point in [Vector3(-29,0,-14),Vector3(-41,6.2,-14),Vector3(-46,6.2,-13),Vector3(-46,6.2,0)]:
				await _walk(point)
			game._use()
			check(st.lung_done and game.player.position.y>6,"reach the breathlock on foot")
			check(game.level_root.get_meta("thorax").door.collision_layer!=0,"one wing is insufficient")
			for point in [Vector3(-46,6.2,-13),Vector3(-41,6.2,-14),Vector3(-29,0,-14),Vector3(-19,0,-13.5),Vector3(-19,0,0),Vector3(17,0,0),Vector3(17,0,1.45),Vector3(43,0,1.45),Vector3(43,3,11),Vector3(45.1,3,11.45)]:
				await _walk(point)
			game._use()
			check(st.loom_done and game.player.position.y>2.9,"reach the shunt on foot")
			for i in 20:
				game._update_puzzles(.1)
			for point in [Vector3(43,3,11),Vector3(43,0,1.45),Vector3(17,0,1.45),Vector3.ZERO]:
				await _walk(point)
			await _walk(Vector3(0,0,-18))
			check(game.player.position.z < -17,"cross the open diaphragm")
			game._update_puzzles(.05)
			await _walk(Vector3(0,0,-29))
			await _walk(F.Core.TENDER_USE)
			game._use()
			check(st.core_tender,"tender testimony")
			await _walk(Vector3(11.8,0,-29))
			await _walk(F.Core.VALVE_USE)
			game._use()
			check(st.core_valve,"mother valve on the outbreath")
			await _walk(Vector3(0,0,-32))
			await _walk(F.Core.ASSESSOR_USE)
			game._use()
			check(st.core_assessor,"assessor testimony")
			await _walk(Vector3(-11.8,0,-31))
			await _walk(F.Core.BLIND_USE)
			preload("res://tests/smoke.gd").hear_out(game)
			game._use()
			check(not st.core_done,"decision needs confirmation")
			game._use()
			check(st.core_choice=="blind","city choice")
			check(Save.read_save(true).level_states.ch14_flesh.core_choice=="blind","ending saved")
			game._load_game(true)
			await physics_frame
			check(Nav.current(game).target==F.Lift.LOWER,"city ahead after reload")
			await _walk(Vector3(-11.8,0,-33))
			await _walk(Vector3(0,0,-26))
			await _walk(Vector3.ZERO)
		await _walk(Vector3(0,0,35))
		if choice=="ride":
			await _walk_through(Vector3.BACK)
		else:
			game._use()
		if not await _travel("ch13_iron"):
			quit(1)
			return
		check(game.player.position.distance_to(Vector3(2.25,.08,-59))<.4,"train arrival clear of pipe")
		check(game._state().engine_choice==choice and game._state().engine_stopped,"retain ticket and stop")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("FLESH PASS: both arrivals, old saves, timing, discovery, gates, two-way travel")
	quit(failures)
