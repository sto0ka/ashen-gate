extends "res://tests/flesh.gd"
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const E = preload("res://scripts/chapters/chapter_16_expedition.gd")


func walk(x: float,z: float):
	await _walk(Vector3(x,0,z))
	game._update_puzzles(.05)


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	for verdict in ["seal","witness"]:
		game.level_states.ch15_watch = Registry.default_state("ch15_watch")
		game._load_chapter("ch15_watch",true,false)
		check(not game.story_director.request_transition("to_expedition"),"road locked before verdict")
		game._state().merge({"verdict_done":true,"verdict_choice":verdict,"crossed":true,"ward_done":true,"arsenal_done":true},true)
		game.player.position = Vector3(8,.08,-10)
		var older := Save.serialize_game(game)
		older.level_states.erase("ch16_expedition")
		game._restore_game(older,"")
		await physics_frame
		check(Nav.current(game).target==E.Road.CITY,"old checkpoint guide")
		await walk(8,-13)
		if verdict=="seal":
			game._use()
		else:
			await _walk_through(Vector3.FORWARD)
		if not await _travel("ch16_expedition"):
			quit(1)
			return
		var st: Dictionary = game._state()
		check(Save.read_save(true).chapter_id=="ch16_expedition","arrival save")
		await walk(0,27)
		game._use()
		check("column_log" in game.story_flags,"log")
		await walk(0,18)
		if verdict=="seal":
			await walk(-19,18)
			await walk(-21,16)
			game._use()
			check(st.decoded and game.player.position.y>3,"lens")
			await walk(-21,2)
			await walk(-17,2)
			game._use()
			check(st.alarm and st.notes==0,"wrong note wakes hunters")
			await walk(0,2)
		else:
			await walk(0,2)
			st.cycle = 8.06
			game.player.velocity = Vector3.RIGHT*4.
			var count: int = game.noise_events.size()
			game._update_puzzles(.15)
			check(game.noise_events.size()>count,"echo exposes motion")
		await walk(19,2)
		game._use()
		check(st.notes==1,"rain")
		var noise_before: int = game.noise_events.size()
		game._use()
		check(st.notes==1 and game.noise_events.size()>noise_before,"decoy preserves melody")
		var saved := Save.serialize_game(game)
		game._restore_game(saved,"")
		await physics_frame
		st = game._state()
		check(st.notes==1,"reload between notes")
		await walk(-15,2)
		game._use()
		check(st.notes==2,"root")
		await walk(0,2)
		await walk(0,-14.5)
		game._use()
		check(st.notes==3,"sun")
		for i in 20:
			game._update_puzzles(.08)
		await walk(2,-17)
		await walk(2,-33.5)
		game._use()
		check(st.rescued,"survey hand")
		var x := -6 if verdict=="witness" else 6
		await walk(x,-36)
		await walk(x,-48.5)
		game._use()
		check(not st.expedition_done,"confirm required")
		preload("res://tests/smoke.gd").hear_out(game)
		game._use()
		check(st.expedition_done and st.signal_choice==("road" if x<0 else "walk"),"branch")
		game._load_game(true)
		await physics_frame
		check(game._state().expedition_done,"ending saved")
		check(game.level_root.get_meta("expedition").orbits[0].visible==(x<0),"signal survives reload")
		await walk(x,-38)
		await walk(-2,-29)
		await walk(-2,1)
		await walk(-2,24)
		await walk(-23,24)
		await walk(-23,18)
		game._use()
		check(game._state().campfire,"hidden instrument")
		await walk(-23,24)
		await walk(0,24)
		await walk(0,38)
		game._use()
		if not await _travel("ch15_watch"):
			quit(1)
			return
		check(game.level_states.ch16_expedition.campfire,"tribute survives return")
		check(game.player.position.distance_to(Vector3(8,0,-10))<.4,"return point")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("EXPEDITION PASS: crossings, old saves, echo, horns, lens, signal choices, hidden camp")
	quit(failures)
