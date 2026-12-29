extends "res://tests/flesh.gd"
const Briars = preload("res://scripts/chapters/chapter_17_briars.gd")
const Kite = preload("res://scripts/chapters/briar_kite.gd")


func _tick(n := 1):
	for i in n:
		game._update_puzzles(.1)


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	for choice in ["caelen","ilse"]:
		game.level_states.ch5_orchard = {"heart_choice":choice,"heart_done":true}
		game.level_states.erase("ch17_briars")
		game._load_chapter("ch17_briars",true,false)
		await physics_frame
		var old := Save.serialize_game(game)
		for key in Kite.default_state():
			old.level_states.ch17_briars.erase(key)
		game._restore_game(old,"")
		await physics_frame
		var st: Dictionary = game._state()
		var rt: Dictionary = game.level_root.get_meta("briar_kite")
		var before: int = game.map_overlay._secret_count(st)
		game.player.position = Kite.BENCH+Vector3(1.15,.08,0)
		_tick(12)
		check(not st.kite_taken and rt.kite.visible and rt.scraps.visible and not rt.line.visible,"untouched on old save")
		check("KITE" in Briars.interact(game) and not st.kite_taken,"prompt only")
		game.player.position.y = 5.4
		check(Kite.interact(game,true)=="","no use from the wall walk")
		if choice=="ilse":
			game.player.position = Kite.PEG+Vector3.LEFT
			game._use()
			check(st.kite_tail and not st.kite_taken,"tail first")
		game.player.position = Kite.BENCH+Vector3(1.15,.08,0)
		game._use()
		_tick()
		check(st.kite_taken and not rt.kite.visible,"take sail")
		await _walk(Vector3(-53.85,0,15))
		await _walk(Kite.FORK+Vector3.RIGHT)
		if choice=="caelen":
			game._use()
			check(not st.kite_set,"bare sticks stay down")
			await _walk(Kite.PEG+Vector3.LEFT)
			game._use()
			await _walk(Kite.FORK+Vector3.RIGHT)
		game._use()
		_tick()
		check(st.kite_set and rt.tail.visible and not rt.scraps.visible,"knotted on fork")
		var kept := Save.serialize_game(game)
		st.merge(Kite.default_state(),true)
		game._restore_game(kept,"")
		await physics_frame
		st = game._state()
		rt = game.level_root.get_meta("briar_kite")
		check(st.kite_set and rt.line.visible and not st.kite_flown,"unfinished flight restored")
		await _walk(Vector3(-48,0,15))
		_tick(25)
		check(rt.kite.position.y>5 and rt.kite.position.y<10,"height follows distance")
		await _walk(Vector3(-48,0,9))
		_tick(36)
		check(rt.lift==0 and st.kite_set,"leave the line safely")
		await _walk(Vector3(-48,0,15))
		await _walk(Kite.PEG+Vector3.LEFT)
		game._use()
		check(not st.kite_flown,"wait until the line is taut")
		_tick(36)
		game._use()
		check(st.kite_flown and rt.kite.position.y>12 and Kite.interact(game)=="","line holds once")
		check(game.map_overlay._secret_count(st)==before+1 and not st.keep_done and st.rests==0,"only the find counts")
		game._restore_game(Save.serialize_game(game),"")
		await physics_frame
		game._load_chapter("ch16_expedition",true,false)
		game._load_chapter("ch17_briars",true,false)
		await physics_frame
		rt = game.level_root.get_meta("briar_kite")
		_tick(40)
		check(game._state().kite_flown and rt.kite.position.y>12 and rt.line.visible,"aloft on return")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("BRIAR KITE PASS")
	quit(failures)
