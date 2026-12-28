extends "res://tests/flesh.gd"
## Exercise the shore paths and both ferry crossings with the campaign player.
const Village = preload("res://scripts/chapters/isle_village.gd")
const Forge = preload("res://scripts/chapters/isle_forge.gd")
const Story = preload("res://scripts/chapters/isle_story.gd")
const OUTBOUND := Vector3(0,0,-63)
const RETURN := Vector3(0,0,59)


func walk(x: float,z: float):
	await _walk(Vector3(x,0,z))
	check(game.player.position.y>-.1,"ground at (%s, %s)" % [x,z])
	game._update_puzzles(.05)


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch17_briars",true,false)
	game._state().merge({"keep_done":true,"barrow_done":true,"duel_done":true},true)
	check(not game.story_director.request_transition("to_isle"),"ferry closed before the oath")
	game._state().merge({"briars_done":true,"briars_choice":"plant"},true)
	game.player.position = Vector3(0,.08,-59)
	var older := Save.serialize_game(game)
	older.level_states.erase("ch18_isle")
	game._restore_game(older,"")
	await physics_frame
	check(Nav.current(game).target==OUTBOUND,"legacy oath points to the ferry")
	await walk(0,-62)
	await _walk_through(Vector3.FORWARD)
	if not await _travel("ch18_isle"):
		quit(1)
		return
	check(Save.read_save(true).chapter_id=="ch18_isle","isle arrival checkpoint")
	check(game.player.position.distance_to(Vector3(0,.08,55))<.3,"isle landing")
	var st: Dictionary = game._state()
	check(Nav.current(game).target==Vector3(-14,0,30),"arrival guide to village")
	st.gust = 11.95/12.
	game._update_puzzles(.1)
	check(is_equal_approx(st.gust,.05/12.),"twelve-second gust wraps with remainder")
	await walk(0,46)
	await walk(11,46)
	await walk(11,43)
	game._use()
	check(st.isle_fox,"fox tribute")
	await walk(11,46)
	await walk(0,46)
	await walk(0,30)
	await walk(-14,30)
	await walk(0,30)
	await walk(0,-8)
	await walk(14,-8)
	await walk(0,-8)
	await walk(0,-19)
	await walk(-11,-19)
	game._use()
	check(st.isle_strings,"strings tribute")
	await walk(0,-19)
	await walk(0,-28.5)
	check(game.player.test_move(game.player.transform,Vector3.FORWARD*4),"gate closed")
	var pass_pos: Vector3 = game.player.position
	game.player.position = Village.CAGE + Vector3(.9,.08,0)
	game._update_puzzles(.05)
	game._use()
	check(st.village_crew and not st.village_done,"free the ferry crew")
	game.player.position = Vector3(Village.BLADE.x,.08,Village.BLADE.z-1)
	game._update_puzzles(.05)
	game._use()
	check(st.village_done and Save.read_save(true).level_states.ch18_isle.village_done,"village checkpoint")
	game._load_game(true)
	await physics_frame
	st = game._state()
	check(st.isle_fox and st.isle_strings,"both tributes survived reload")
	check(st.village_done and not st.forge_done,"first district survived reload")
	check(Nav.current(game).target==Vector3(14,0,-8),"second district guide")
	game.player.position = pass_pos
	check(game.player.test_move(game.player.transform,Vector3.FORWARD*4),"one district cannot open gate")
	# Exercise real interaction dispatch and the shared wind clock.
	st.gust = .6
	for use_pos in [Forge.LOUVER_S_USE, Forge.LOUVER_N_USE]:
		game.player.position = use_pos
		game._update_puzzles(.05)
		game._use()
	check(st.forge_louver_s and st.forge_louver_n and not st.forge_gale_fired,"both louvers waiting for wind")
	for i in 12:
		game._update_puzzles(.05)
	check(st.forge_gale_fired,"chapter gale fires both bellows")
	game.player.position = Forge.BLADE_USE
	game._use()
	check(st.forge_done and Save.read_save(true).level_states.ch18_isle.forge_done,"forge checkpoint")
	game.player.position = pass_pos
	check(Nav.current(game).target==Vector3(0,0,-31),"north pass guide")
	await walk(0,-32)
	await walk(0,-48)
	game._update_prompt()
	check("OFFER THE TWO HALVES" in game.labels.prompt.text,"witness offer prompt")
	game._use()
	check(st.witness_done and st.witness_yielded,"witness yields to the offer")
	check(Save.read_save(true).level_states.ch18_isle.witness_done,"witness checkpoint")
	check(Nav.current(game).target==Story.SITE,"witness points to the cliff stone")
	await walk(Story.SHARE.x,Story.SHARE.z)
	game._update_prompt()
	check("SHARE THE BLADE" in game.labels.prompt.text and "CONFIRM" not in game.labels.prompt.text,"share prompt")
	game._use()
	game._update_prompt()
	check(not st.isle_done and st.isle_choice=="" and "CONFIRM" in game.labels.prompt.text,"first press requests confirmation")
	game._use()
	check(st.isle_done and st.isle_choice=="share","second press shares the blade")
	var ending: Dictionary = Save.read_save(true).level_states.ch18_isle
	check(ending.isle_done and ending.isle_choice=="share","ending checkpoint")
	game._load_game(true)
	await physics_frame
	st = game._state()
	check(st.isle_done and st.isle_choice=="share" and "isle_end" in game.story_flags,"ending and journal survived reload")
	game._update_prompt()
	check("SHARED" in game.labels.prompt.text,"settled blade after reload")
	check(Nav.current(game).target==RETURN,"ending points to the return ferry")
	await walk(0,-32)
	await walk(0,0)
	await walk(0,30)
	await walk(0,58)
	# The crew on the hoist gets to finish first; heard_out_north.gd checks that.
	game.narrative.clear_chapter()
	# Walking aboard opens the passage book. The ferry sails when it has been read.
	for i in 60:
		if paused:
			break
		await physics_frame
		game.player.velocity = Vector3.BACK*4.8 + Vector3.DOWN*.5
		game.player.move_and_slide()
		game.story_director.step_physics(1./60.)
		preload("res://scripts/chapters/chapter_18_isle.gd").step(game,game._state(),1./60.)
		game.narrative.clear_chapter()
	check(paused and not game.story_director.is_transitioning(),"nobody walks past the passage book")
	for layer in game.get_children():
		if layer.has_method("finished"):
			layer._finish()
	if not await _travel("ch17_briars"):
		quit(1)
		return
	check(game.player.position.distance_to(Vector3(0,.08,-59))<.3,"briars landing")
	check(game._state().briars_choice=="plant","oath survives the crossing")
	var saved := Save.read_save(true)
	check(saved.chapter_id=="ch17_briars" and saved.level_states.ch18_isle.isle_done,"return checkpoint")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("ISLE PASS: legacy oath, ferry, gust, tributes, districts, gate, shared blade and return")
	quit(failures)
