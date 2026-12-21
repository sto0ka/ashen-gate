extends "res://tests/flesh.gd"
const B = preload("res://scripts/chapters/chapter_17_briars.gd")


func walk(x: float,z: float):
	await _walk(Vector3(x,0,z))
	game._update_puzzles(.05)


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch16_expedition",true,false)
	check(not game.story_director.request_transition("to_briars"),"road closed before the signal")
	game._state().merge({"notes":3,"rescued":true,"expedition_done":true,"signal_choice":"walk"},true)
	game.player.position = Vector3(0,.08,-55)
	var older := Save.serialize_game(game)
	older.level_states.erase("ch17_briars")
	game._restore_game(older,"")
	await physics_frame
	check(Nav.current(game).target==B.Road.MILE,"old checkpoint guide")
	await walk(0,-59)
	await _walk_through(Vector3.FORWARD)
	if not await _travel("ch17_briars"):
		quit(1)
		return
	check(Save.read_save(true).chapter_id=="ch17_briars","arrival save")
	await walk(0,40)
	await walk(11,40)
	await walk(11,36.5)
	game._use()
	check(game._state().briar_message,"paving cuts")
	await walk(11,40)
	await walk(0,40)
	await walk(0,19.1)
	await walk(-10,19.1)
	await walk(-10,22)
	game._use()
	check(game._state().briar_ember,"last coal")
	await walk(-10,19.1)
	await walk(0,19.1)
	await walk(0,15)
	await walk(3.3,15)
	game.hp = 19
	game._use()
	check(game.hp==game.max_hp and game._state().rests==1,"rest")
	game._load_game(true)
	await physics_frame
	var st: Dictionary = game._state()
	check(st.briar_message and st.briar_ember and st.rests==1,"saved tributes and rest")
	game.hp = 50
	game._use()
	check(game.hp==50,"spent rest")
	await walk(0,15)
	await walk(0,0)
	await walk(-17,0)
	check(st.keep_seen and Nav.current(game).target==B.PARTS.keep.STAIR_S1_A,"west threshold and rampart guide")
	await walk(17,0)
	check(st.barrow_seen,"east threshold")
	await walk(0,0)
	await walk(0,-15)
	check("SOCKETS" in B.interact(game),"closed gate")
	check(game.player.test_move(game.player.transform,Vector3.FORWARD*3),"hedge blocks the road")
	game.player.position = B.PARTS.keep.IRON_THORN + Vector3(0,.08,1.5)
	game._use()
	check(st.keep_done and Save.read_save(true).level_states.ch17_briars.keep_done,"iron checkpoint")
	game._update_puzzles(.1)
	check(B._rests(st)==1,"first thorn restores one rest")
	game.player.position = B.PARTS.barrow.THORN_USE
	game._use()
	check(st.barrow_done and Save.read_save(true).level_states.ch17_briars.barrow_done,"silver checkpoint")
	game.player.position = Vector3(0,.08,-15)
	game._update_puzzles(.1)
	check(B._rests(st)==2,"second thorn restores one rest")
	await walk(0,-19)
	check(game.player.position.y > -.1,"walk through the lowered hedge")
	check(is_instance_valid(game.boss) and game._should_show_boss_hud(),"knight wakes")
	await walk(0,-15)
	check(game.boss==null,"retreat clears the boss bar")
	await walk(0,-21)
	for i in 15:
		game._update_enemies(.05)
		game._update_puzzles(.05)
	check(is_instance_valid(game.boss),"return wakes the knight")
	if is_instance_valid(game.boss):
		game._damage_enemy(game.boss,9999)
		await physics_frame
	game._update_puzzles(.1)
	check(Save.read_save(true).level_states.ch17_briars.duel_done,"victory checkpoint")
	game.player.position = B.PARTS.oath.PLANT
	game._update_puzzles(.1)
	game._use()
	check(not st.briars_done,"first press only arms the choice")
	game._use()
	check(st.briars_done and st.briars_choice=="plant","plant the crown")
	game._load_game(true)
	await physics_frame
	check(game._state().briars_choice=="plant" and "briars_end" in game.story_flags,"ending saved after journal")
	check(Nav.current(game).target==B.Ferry.PIER,"ferry guide")
	game.player.position = Vector3(0,.08,-15)
	await walk(0,40)
	game._use()
	if not await _travel("ch16_expedition"):
		quit(1)
		return
	check(game.player.position.distance_to(Vector3(0,0,-56))<.4,"return beyond the trigger")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("BRIARS PASS: old save, mile road, hidden tributes, rest, gates and return")
	quit(failures)
