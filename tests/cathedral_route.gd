extends "res://tests/cathedral.gd"
## Exercise the chapter dispatcher, including the gallery stops near both wings.
const W = preload("res://scripts/chapters/cathedral_works.gd")
const Q = preload("res://scripts/chapters/cathedral_quarter.gd")
const N = preload("res://scripts/chapters/cathedral_nave.gd")


func _use_at(pos: Vector3):
	game.player.position = pos
	preload("res://tests/smoke.gd").hear_out(game)
	game._use()


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch11_cathedral",true,false)
	await physics_frame
	game._use()
	var drained := Save.serialize_game(game)
	game.player.position = Vector3(-23,.05,0)
	await _walk(Vector3(-49,0,0))
	var rt := W.runtime(game)
	game._activate_voltaic_conduit(rt.conduit)
	await _walk(Vector3(-29,0,0))
	rt.weight.global_position = W.PAN_POS + Vector3.UP * .72
	await physics_frame
	for i in 60:
		game._update_puzzles(.05)
	await physics_frame
	await _walk(Vector3(-42.65,0,0))
	game._use()
	check(game._state().works_done and not game._state().get("flooded",false),"dry west seal")
	game._restore_game(drained,"")
	await physics_frame
	_use_at(W.VALVE_POS + Vector3.LEFT * 1.5)
	for i in 60:
		game._update_puzzles(.05)
	await physics_frame
	await _walk(Vector3(-42.65,0,0))
	check(game.player.position.y > 2.5,"board from the floor after the water rises")
	game._use()
	check(game._state().works_done,"west seal")
	_use_at(Q.RHYME_USE)
	for i in [0,2]:
		_use_at(Q.GILLS[i] + Vector3.BACK * .6)
	_use_at(Q.BELL_USE)
	_use_at(Q.FENN_USE)
	_use_at(Q.FENN_USE)
	check(game._state().quarter_done,"east seal")
	for pos in [N.MOON_USE,N.CROWN_USE,N.SKULL_USE,N.DRUM_USE]:
		_use_at(pos)
	check(game._state().cathedral_cradle,"both gallery wings and drum")
	var start := Save.serialize_game(game)
	for offer in ["name","roll"]:
		game._restore_game(start.duplicate(true),"")
		await physics_frame
		_use_at(N.NAME_USE if offer=="name" else N.ROLL_USE)
		var pin := Save.read_save(true)
		check(pin.level_states.ch11_cathedral.cathedral_offer==offer,"empty pin autosave")
		for tide in ["keep","rise"]:
			game._restore_game(pin.duplicate(true),"")
			await physics_frame
			for i in 180:
				game._update_puzzles(.05)
			_use_at(N.KEEP_USE if tide=="keep" else N.RISE_USE)
			game._restore_game(Save.read_save(true),"")
			await physics_frame
			check(game._state().cathedral_choice==offer+"_"+tide,"ending restored "+offer+" "+tide)
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("CATHEDRAL ROUTE PASS: boarding, both seals, gallery stops and four ending saves")
	quit(failures)
