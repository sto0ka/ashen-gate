extends "res://tests/cathedral.gd"
## Cross both couplings with a real capsule. The individual car tests cover branches.
const Line = preload("res://scripts/chapters/chapter_13_iron.gd")
const Estate = preload("res://scripts/chapters/chapter_12_house.gd")
const Chapel = Line.Chapel


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch12_house",true,false)
	await physics_frame
	check(not game.story_director.request_transition("to_iron"),"ticket required")
	game._state().merge({"house_choice":"keep","house_done":true,"garden_done":true,"workshop_done":true},true)
	var old := Save.serialize_game(game)
	old.level_states.erase("ch13_iron")
	game._restore_game(old,"")
	await physics_frame
	check(Nav.current(game).target==Estate.TRAIN,"legacy save sees train")
	await _walk(Vector3(7,0,38))
	await _walk(Vector3(7,0,41))
	game._use()
	if not await _travel("ch13_iron"):
		quit(1)
		return
	game._update_puzzles(.05)
	check(game.player.position.distance_to(Line.ARRIVAL)<.5,"arrival")
	check(game.level_root.get_meta("iron").door.collision_layer!=0,"steam lock")
	await _walk(Vector3(0,0,25))
	await _walk(Vector3(-4.8,0,25))
	game._use()
	game._use()
	check(game._state().iron_radio and game.map_overlay._secret_count(game._state())==1,"field radio once")
	await _walk(Vector3(0,0,25))
	await _walk(Vector3(0,0,-5))
	await _walk(Vector3(4.45,0,-5.5))
	await _walk(Vector3(4.45,0,-14))
	check(game.player.position.y>2.5,"climb eastern stair")
	await _walk(Vector3(4.45,0,-23.6))
	await _walk(Vector3(-3.9,0,-23.6))
	await _walk(Vector3(-3.9,0,-13))
	await _walk(Vector3(-4.35,0,-12.4))
	await _walk(Vector3(-4.35,0,-6))
	check(game.player.position.y<.4,"west stair returns to floor")
	game._use()
	check(game._state().freight_log_read,"read log")
	await _walk(Vector3(-4.35,0,-5.9))
	await _walk(Vector3(-3.28,0,-5.9))
	await _walk(Vector3(-1.0,0,-5.55))
	await _walk(Vector3(-1.0,0,-8.4))
	await _walk(Vector3(-1.5,0,-10.5))
	game._use()
	game._use()
	await _walk(Vector3(1.5,0,-10.5))
	game._use()
	game._use()
	check(game._state().freight_done and not game.level_root.get_meta("iron").door.visible,"open coupling")
	# Parked guards hold the aisle when AI is disabled. Clear the encounter before walking it.
	for enemy in game.enemies.duplicate():
		game._damage_enemy(enemy,10000,false)
	await physics_frame
	if failures:
		quit(1)
		return
	await _walk(Vector3(3,0,-10.5))
	await _walk(Vector3(3,0,-19))
	await _walk(Vector3(0,0,-21))
	await _walk(Chapel.ENTRY)
	game._update_puzzles(.1)
	check(game._state().engine_seen,"chapel arrival")
	await _walk(Vector3(0,0,-52))
	for point in [Chapel.CONDUCTOR_USE,Chapel.WITNESSES.widow.use,Chapel.WITNESSES.cantor.use,Chapel.REG_USE]:
		game.player.position = point
		game._use()
	check(game._state().engine_regulator,"testimony and clock")
	game.player.position = Chapel.RIDE_USE
	preload("res://tests/smoke.gd").hear_out(game)
	game._use()
	check(not game._state().engine_done,"confirm ticket")
	game._use()
	check(Save.read_save(true).level_states.ch13_iron.engine_choice=="ride","autosave")
	game._load_game(true)
	await physics_frame
	for i in 90:
		game._update_puzzles(.1)
	var rt: Dictionary = game.level_root.get_meta("iron_vista")
	var distance: float = rt.travel
	game._update_puzzles(.1)
	check(game._state().engine_stopped and rt.travel==distance,"halt after reload")
	check(game._state().iron_radio and Nav.current(game).target==Line.Pipe.HATCH,"feed pipe guide and discovery")
	game.player.position = Vector3(0,0,-33)
	await _walk(Vector3(0,0,-21))
	await _walk(Vector3(3,0,-19))
	await _walk(Vector3(3,0,-10))
	await _walk(Vector3(0,0,-8))
	await _walk(Vector3(0,0,32))
	game._use()
	if await _travel("ch12_house"):
		check(game.player.position.distance_to(Vector3(7,0,38))<.5,"estate landing")
		check(game.level_states.ch13_iron.engine_done,"ending survives")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("IRON PASS: ticket, sleeper, both stairs, boiler, chapel, autosave, halt, return")
	quit(failures)
