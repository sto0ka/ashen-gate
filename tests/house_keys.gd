extends "res://tests/house_finale.gd"
const W = preload("res://scripts/chapters/house_workshop.gd")


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch12_house",true,false)
	await physics_frame
	game.player.position = Vector3.ZERO
	await _shift(true)
	await _walk(Vector3(-21,0,0))
	await _walk(Vector3(-22,0,5))
	game._use()
	check(game._state().workshop_ledger_read,"found the ledger")
	await _walk(Vector3(-26,0,3))
	for i in [2,0]:
		await _walk(Vector3(W.REG_POS.x+W.PIN_OFFSETS[i].x,0,1.98))
		game._use()
		check(H.interact(game).contains("HALF"),"read pin position")
		game._use()
	check(game._state().workshop_wound,"regulator wound on foot")
	await _walk(Vector3(-36,0,1.98))
	await _walk(Vector3(-46,0,0))
	game._use()
	check(game._state().workshop_done,"took escapement")
	game._load_game(true)
	await physics_frame
	check(game._state().workshop_done and game._state().yesterday,"west autosave")
	game.player.position = W.BARRIER_POS + Vector3(0,0,2.05)
	await _shift(false)
	game.player.position = Vector3(-40,0,0)
	await _shift(true)
	var rt := W.runtime(game)
	game.held_body = rt.barrier
	rt.barrier.position.x += 2.6
	game._update_puzzles(.05)
	check(game.held_body==null and game._state().workshop_forced,"cleared beam released")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("HOUSE KEYS PASS: ledger, pins, escapement checkpoint, beam safety")
	quit(failures)
