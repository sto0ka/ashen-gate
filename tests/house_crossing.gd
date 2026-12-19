extends "res://tests/house_finale.gd"
const G = preload("res://scripts/chapters/house_garden.gd")


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch12_house",true,false)
	await physics_frame
	game.player.position = Vector3.ZERO
	await _shift(true)
	await _walk(Vector3(17,0,0))
	game.player.position = G.SEED_POS
	game._use()
	game.player.position = G.PLANTER_POS
	game._use()
	check(game._state().garden_planted and Nav.current(game).target == G.TREE_BASE_POS,"plant and find bough")
	await _shift(true)
	game.player.position = Vector3(32,.06,7.6)
	await _walk(Vector3(39,0,7.6))
	await _shift(false)
	await _walk(G.SE_LANDING_POS)
	check(game.player.position.y>4 and Nav.current(game).text.contains("RESTORE"),"landing guide")
	await _shift(true)
	await _walk(Vector3(48,0,5))
	await _walk(Vector3(48,0,0))
	await _shift(false)
	game._save_game()
	game._load_game(false)
	await physics_frame
	check(game._state().yesterday and game.player.position.y>4,"bridge reload")
	await _walk(Vector3(48,0,-6))
	await _walk(Vector3(48.35,0,-6.27))
	game._use()
	check(game._state().garden_done and Nav.current(game).target==G.SHORTCUT_POS,"key and return stair")
	check(Save.read_save(true).get("level_states",{}).get("ch12_house",{}).get("garden_done",false),"saved key")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("HOUSE CROSSING PASS: garden route, footing, bridge reload, key checkpoint")
	quit(failures)
