extends "res://tests/hollow_quay.gd"

const Passage = preload("res://scripts/chapters/bonded_passage.gd")
const Hollow = preload("res://scripts/chapters/chapter_4_hollow.gd")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch4_hollow", true, false)
	await physics_frame
	var st: Dictionary = game._state()
	_at(Passage.EAST, "BARRED")
	assert(not Passage.inside(game.player.position))
	_at(Passage.WEST, "TIDE CELLAR")
	await _landing(-56, 29)
	_walk(-58, 29)
	_use("CUSTOMS BRIDGE")
	await _landing(-21, 1.65)
	_walk(-19, 1.65)
	_use("TIDE CELLAR")
	await physics_frame
	var customs: Dictionary = game.level_root.get_meta("hollow_customs")
	var count: int = game.enemies.size()
	Hollow.Customs.step(game, st, .1, "warning")
	Hollow.Customs.step(game, st, .1, "rise")
	assert(game.enemies.size() == count and not customs.has("brand_spoken"))
	var room: Dictionary = game.level_root.get_meta("bonded_stores")
	_at(Hollow.Stores.WINCH, "WINCH LOCKED")
	assert(st.story_world.bonded_stage == 0)
	var weight: RigidBody3D = room.weight
	weight.global_position = Hollow.Stores.PAN + Vector3.UP * .6
	weight.linear_velocity = Vector3.ZERO
	game.held_body = weight
	for tick in 20:
		await physics_frame
		game._update_puzzles(1.0 / 60)
	assert(st.story_world.bonded_stage == 0)
	game._toggle_grasp()
	for tick in 20:
		await physics_frame
		game._update_puzzles(1.0 / 60)
	assert(st.story_world.bonded_method == "weight")
	_at(Hollow.Stores.RECALL, "RECALL STAMPED")
	assert(weight.global_position.is_equal_approx(Hollow.Stores.WEIGHT))
	game.player.position = Vector3(-44.5, .08, 29)
	game.camera.look_at(room.raft.global_position, Vector3.UP)
	game._frost_cast()
	for tick in 30:
		game._update_bolts(1.0 / 60.0)
	game.camera.rotation = Vector3.ZERO
	assert(st.story_world.bonded_method == "frost")
	var patrol = game.level_root.get_meta("hollow_patrols")
	var listener: CharacterBody3D
	for unit in patrol.units:
		if unit.has_meta("blackboard"):
			listener = unit
			unit.position = Vector3(-11, .05, -4)
		else:
			unit.position = Vector3(12, .05, 8)
	await physics_frame
	game.noise_events.clear()
	_at(Hollow.Stores.FORCE, "FORCE GANGWAY")
	assert(st.story_world.bonded_method == "force")
	assert(Hollow.Customs.Brand._threat(game))
	game._update_puzzles(1.0/60)
	var board = listener.get_meta("blackboard")
	assert(board.mode == "investigate" and board.last_known == Vector3(-15,0,0))
	_at(Hollow.Stores.WINCH, "TURN BELL WINCH")
	assert(st.story_world.bonded_solved)
	assert(not st.customs_done and not st.shipyard_done and not st.quay_open)
	assert(Hollow.guide(game, st).target == Passage.EXIT)
	game._load_game(true)
	await physics_frame
	await physics_frame
	st = game._state()
	assert(st.story_world.bonded_solved)
	assert(game.depth_bus.puzzle_solved.get_connections().size() == 1)
	_at(Passage.EXIT, "BELL-SLIP BRIDGE")
	await _landing(21, 1.65)
	_walk(19, 1.65)
	_use("PASSAGE TO CUSTOMS")
	await _landing(-24, 29)
	_walk(-56, 29)
	_walk(-24, 29)
	assert(Hollow.guide(game, st).target == Passage.RETURN)
	assert(not st.customs_done and not st.shipyard_done)
	# Smashing the cage completes Customs outside _use. The checkpoint must
	# already contain Brand’s response when the notification reaches a listener.
	var memories := []
	game.depth_bus.npc_remembered.connect(func(id, key):
		if id == "brand":
			var saved: Dictionary = Save.read_save(true).level_states.ch4_hollow.story_world
			memories.append([key, saved.brand_memory, saved.brand_trust])
	)
	game.player.position = Hollow.Customs.CAGE_GATE + Vector3.RIGHT * 2
	for prop in game.breakables:
		if is_instance_valid(prop) and prop.get_meta("id", "") == Hollow.Customs.BAR:
			game._smash_pot(prop)
			break
	game._update_puzzles(.1)
	game._update_puzzles(.1)
	assert(memories == [["broke", "broke", -1]])
	game._load_game(true)
	await physics_frame
	game._update_puzzles(.1)
	assert(memories.size() == 1 and game._state().story_world.bonded_solved)
	game.queue_free()
	await process_frame
	if not errors:
		print("BONDED PASSAGE PASS: closed east, two-way hatches, landings and reload")
	quit(int(errors > 0))


func _landing(x: float, z: float) -> void:
	for i in 6:
		await physics_frame
		game.player.velocity = Vector3.DOWN * 2
		game.player.move_and_slide()
	assert(game.player.is_on_floor())
	assert(game.player.position.distance_to(Vector3(x, 0, z)) < .2)
