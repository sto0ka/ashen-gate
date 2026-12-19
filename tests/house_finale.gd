extends "res://tests/cathedral.gd"
## Check era collision and both testimony decisions through live dispatch and autosaves.
const H = preload("res://scripts/chapters/chapter_12_house.gd")
const North = preload("res://scripts/chapters/house_testimony.gd")


func _shift(allowed: bool):
	game._update_puzzles(.45)
	var pos: Vector3 = game.player.position
	check(H.shift(game)==allowed,"shift permission at "+str(pos))
	check(pos==game.player.position,"shift preserved viewpoint at "+str(pos))
	await physics_frame


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch12_house",true,false)
	await physics_frame
	var st: Dictionary = game._state()
	var rt: Dictionary = game.level_root.get_meta("house")
	game.player.position = Vector3.ZERO
	st.garden_done = true
	game._update_puzzles(.05)
	check(rt.inner.collision_layer!=0,"both keys required")
	st.workshop_done = true
	game._update_puzzles(.05)
	check(rt.inner.collision_layer==0 and Nav.current(game).target==H.NORTH,"master's rooms opened")
	await _walk(Vector3(0,0,-20))
	game.player.position = North.MARKS_USE
	await _shift(false)
	game.player.position = Vector3(0,0,-20)
	await _shift(true)
	await _walk(North.DOOR_USE)
	game._use()
	check(st.house_door,"living key used")
	await physics_frame
	await _walk(Vector3(0,0,-38))
	await _shift(false)
	await _walk(North.CLOCK_USE)
	game._use()
	check(st.house_clock,"escapement fitted")
	game.player.position = North.BOX_USE
	await _shift(true)
	game._use()
	check(st.house_roll,"uncovered page")
	await _shift(true)
	game._save_game()
	for choice in ["keep","burn"]:
		game._load_game(false)
		await physics_frame
		game.player.position = North.KEEP_USE if choice=="keep" else North.BURN_USE
		game._use()
		check(not game._state().house_done,"choice requires confirmation")
		game._use()
		game._load_game(true)
		await physics_frame
		check(game._state().house_choice==choice and game._state().house_done,"ending persisted "+choice)
		game.player.position = Vector3(0,0,-42)
		if not game._state().yesterday:
			await _shift(true)
		await _walk(Vector3.ZERO)
		await _walk(Vector3(0,0,40))
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("HOUSE FINALE PASS: gates, alternate collision, both choices, saves and walk back")
	quit(failures)
