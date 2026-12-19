extends "res://tests/cathedral.gd"
## Shared campaign crossings, the hour key, arrival, and the hidden keepsake.
const H = preload("res://scripts/chapters/chapter_12_house.gd")


func _turn():
	var key := InputEventKey.new()
	key.keycode = KEY_T
	key.pressed = true
	game._input(key)
	game._update_puzzles(.4)
	await physics_frame


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch11_cathedral",true,false)
	await physics_frame
	game._use()
	check(not game.story_director.request_transition("to_house"),"mirror locked before finale")
	var st: Dictionary = game._state()
	st.cathedral_done = true
	st.cathedral_choice = "name_keep"
	st.works_done = true
	st.quarter_done = true
	var legacy := Save.serialize_game(game)
	legacy.level_states.erase("ch12_house")
	game._restore_game(legacy,"")
	await physics_frame
	check(Nav.current(game).target==H.Court.MIRROR,"older completion finds mirror")
	game.player.position = H.Court.MIRROR+Vector3.BACK*1.4
	game._use()
	if not await _travel("ch12_house"):
		quit(1)
		return
	game._update_puzzles(.05)
	check(game.player.position.distance_to(H.ARRIVAL)<.5 and not game._state().yesterday,"moonlit arrival")
	check(Save.read_save(true).chapter_id=="ch12_house","arrival saved")
	var rt: Dictionary = game.level_root.get_meta("house")
	check(rt.entrance.collision_layer!=0 and rt.inner.collision_layer!=0,"both gates initially shut")
	await _walk(Vector3(0,0,26))
	var before: Vector3 = game.player.position
	game.map_overlay.visible = true
	await _turn()
	check(not game._state().yesterday,"hour frozen under map")
	game.map_overlay.visible = false
	await _turn()
	check(game._state().yesterday and rt.entrance.collision_layer==0,"hour opens the drive")
	check(game.player.position==before,"no teleport on shift")
	await _walk(H.Court.GATE)
	await _turn()
	check(game._state().yesterday,"door will not shut on player")
	await _walk(Vector3.ZERO)
	await _turn()
	check(not game._state().yesterday and rt.inner.collision_layer!=0,"north still sealed")
	await _walk(Vector3(0,0,20))
	await _turn()
	await _walk(Vector3(0,0,25))
	await _walk(Vector3(-12,0,25))
	await _walk(H.Keepsake.SPOT + Vector3.RIGHT * .55)
	var count: int = game.map_overlay._secret_count(game._state())
	game._use()
	check(game._state().house_keepsake,"watch opens")
	await _turn()
	game._save_game()
	game._load_game(false)
	await physics_frame
	check(not game._state().yesterday and game._state().house_keepsake,"era and watch persist")
	check(game.map_overlay._secret_count(game._state())==count+1,"secret counted exactly once")
	await _walk(Vector3(-12,0,41))
	await _walk(H.Court.RETURN)
	game._use()
	if await _travel("ch11_cathedral"):
		check(game.player.position.distance_to(H.Court.MIRROR)>3,"no immediate return loop")
		check(game._state().cathedral_done,"cathedral still settled")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("HOUSE PASS: legacy mirror, time shift, safe gates, optional keepsake, return")
	quit(failures)
