extends SceneTree

const Lock = preload("res://scripts/chapters/hollow_lockyard.gd")
const Yard = preload("res://scripts/chapters/hollow_shipyard.gd")
const Save = preload("res://scripts/save_system.gd")
var game
var errors := 0


func _initialize():
	create_timer(100).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.has_ashen_key = true
	game.has_voltaic = true
	game.level_states.ch3_kiln.merge(
		{
			"great_gate_open": true,
			"gate_turns": 3,
			"act_complete": true,
			"colossus_dead": true,
			"key_forged": true,
			"trough_flooded": true,
			"aqueduct_powered": true,
			"dam_broken": true
		},
		true
	)
	game._load_chapter("ch3_kiln", true, false)
	await physics_frame
	assert(Save.write_save(game, true))
	var legacy = Save.read_save(true)
	legacy.level_states.erase("ch4_hollow")
	assert(Save._write_json(Save.CHECKPOINT_PATH, legacy))
	game._load_game(true)
	await physics_frame
	await _cross(Vector3(0, .08, -40), "ch4_hollow", Vector3.FORWARD)
	assert(game.has_ashen_key and game.has_voltaic)
	assert(Save.read_save(true).chapter_id == "ch4_hollow")
	_walk(0, 12)
	_walk(0, 0)
	_use("CARRY NAME")
	var st = game._state()
	var q = game.level_root.get_meta("quay")
	assert(st.carrying and q.lock.collision_layer == 1)
	st.tide_time = 13.99
	for i in 321:
		game._physics_process(1.0 / 60)
		await physics_frame
	print("Raft ", st.raft_y, " rider ", game.player.position)
	assert(game.player.position.y > 4 and game.player.is_on_floor())
	game._handle_frost_world_hit(q.boat, game.player.position)
	assert(st.ice_left > 8)
	assert(Save.write_save(game))
	game._load_game(false)
	await physics_frame
	st = game._state()
	q = game.level_root.get_meta("quay")
	assert(st.tide_learned and st.carrying and st.ice_left > 8 and st.raft_y > 4)
	st.tide_time = 0
	for i in 30:
		game._physics_process(1.0 / 60)
		await physics_frame
	_use("LEAVE NAME")
	assert(not st.carrying and game.player.position.y > 4)
	_walk(-12, 0)
	assert(game.player.position.y > 4)
	_use("TAKE THE LAST WATCH")
	_walk(12, 0)
	_use("LIGHT THE WAY HOME")
	assert(q.pilot.visible and "home_light" in game.story_flags)
	assert(game.player.position.y > 4)
	game.player.position = Vector3(0, .08, -14)
	assert("BELL TIDE" in game.labels.ward_status.text)
	# Use the actual HUD and E dispatch, including both sides of the shortcut.
	_at(Vector3(-49, 0, 0), "SPEAK")
	_at(Vector3(-44, 0, 8.3), "TAKE")
	_at(Vector3(-48.2, 0, -3.4), "FILE")
	_at(Vector3(-32.6, 0, -4), "TAKE")
	_at(Vector3(-46.6, 0, -3.4), "FILE")
	_at(Vector3(-44, 0, -8.3), "TAKE")
	_at(Vector3(-45, 0, -3.4), "FILE")
	assert(st.customs_done and st.customs_way == "filed")
	assert(st.story_world.brand_trust == 1 and st.story_world.brand_memory == "filed")
	var filed: Dictionary = Save.read_save(true).level_states.ch4_hollow.story_world
	assert(filed.brand_trust == 1 and filed.brand_memory == "filed")
	_at(Vector3(-49, 0, 0), "QUARTERMASTER BRAND")
	assert("pan" in game.labels.message.text)
	_use("QUARTERMASTER BRAND")
	assert("Frost" in game.labels.message.text)
	_use("QUARTERMASTER BRAND")
	assert("lever" in game.labels.message.text)
	game._update_puzzles(.01)
	assert(q.lock.collision_layer == 1)
	game.player.position = Vector3(-56.5, .08, 0)
	_use("WEST HIGH WHARF")
	assert(game.player.position.y > 4 and q.hatch.visible)
	_use("RETURN TO CUSTOMS")
	assert(game.player.position.x < -55)
	_use("WEST HIGH WHARF")
	game.player.position = Vector3(0, .08, -14)
	var yard = game.level_root.get_meta(Yard.META_KEY)
	game._smash_pot(yard.shackles[0])
	game._update_puzzles(.01)
	game._smash_pot(yard.shackles[1])
	for i in 110:
		game._update_puzzles(1.0 / 60)
	assert(st.shipyard_launched and yard.barricade.collision_layer == 0)
	_at(Yard.SLIP_BELL_POS, "RING THE SLIP-BELL")
	assert(st.shipyard_done)
	game.player.position = Vector3(0, .08, -14)
	game._update_puzzles(.01)
	assert(st.quay_open and q.lock.collision_layer == 0)
	_walk(0, -23)
	_walk(0, -12)
	_at(Lock.BENCH, "MASTER'S FILE")
	_at(Lock.DRUM, "DRUM")
	var room = game.level_root.get_meta(Lock.META)
	for i in 3:
		_at(Lock.TUMBLERS[i] + Vector3.BACK * 1.6, Lock.TUMBLER_NAMES[i])
		assert(st.lk_tumblers == i + 1)
		game._objective()
		assert(game.labels.goal.text == "CLEAR THE LOCKYARD")
		# Focus on progression. The patrol suite exercises real-time combat.
		for e in game.enemies.duplicate():
			if is_instance_valid(e) and room.wave.has(e.get_meta("id", "")):
				e.set_meta("has_shield", false)
				e.set_meta("guard", 0.0)
				game._damage_enemy(e, 9999, false)
	_at(Lock.KEY_BED, "GREAT LOCK")
	game.narrative.set_gameplay_hud_visible(true)
	for i in 900:
		game.narrative.tick(.1)
	_at(Lock.BARGE_LINE, "DOUSE")
	assert(st.lockyard_done and st.barge_dark)
	game.player.position = Vector3(-11.5, .08, -62.4)
	game._update_puzzles(.01)
	assert(not q.flame.visible and q.pilot.visible)
	_use("KNOCK")
	assert("orchard_knock" in Save.read_save(true).story_flags)
	game.player.position = Vector3(4, -2.6, 25)
	game._update_puzzles(.01)
	assert(game.player.position.z == 13)
	_walk(0, 34)
	await _cross(Vector3(0, .08, 35.5), "ch3_kiln", Vector3.BACK)
	assert(game._state().act_complete and game.level_states.ch4_hollow.quay_open)
	assert(Save.read_save(true).level_states.ch4_hollow.lk_choice == "barge")
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if not errors:
		print(
			"HOLLOW QUAY PASS: legacy checkpoint, both transitions, tide ride, frost, high wharves, filings, hatch, ship launch, lock waves, Orchard checkpoint, catch net"
		)
	quit(errors)


func _cross(start: Vector3, destination: String, direction: Vector3):
	var d = game.story_director
	game.player.position = start
	d.step_physics(.85)
	assert(game.player.move_and_collide(direction * 1.85) == null)
	d.step_physics(.05)
	if not d.is_transitioning():
		push_error("Did not trigger gate")
		quit(1)
		await process_frame
	d._process(.21)
	await process_frame
	d._process(.06)
	d._process(.21)
	await physics_frame
	assert(game.chapter_id == destination and not d.is_transitioning())


func _walk(x: float, z: float):
	var p: CharacterBody3D = game.player
	for i in 420:
		var delta := Vector3(x, p.position.y, z) - p.position
		if delta.length() < .085:
			return
		p.velocity = delta.limit_length(.10) * 60 + Vector3.DOWN * .4
		p.move_and_slide()
	if errors == 0 and p.get_slide_collision_count():
		print(p.get_slide_collision(0).get_normal(), p.get_slide_collision(0).get_collider())
	push_error("Blocked at %s on way to %s" % [p.position, Vector2(x, z)])
	errors += 1
	if errors >= 2:
		quit(1)
	p.position = Vector3(x, .075, z)


func _at(pos: Vector3, word: String):
	game.player.position = pos + Vector3.UP * .08
	_use(word)


func _use(word: String):
	game._update_prompt()
	if not word in game.labels.prompt.text:
		push_error("Missing %s at %s" % [word, game.player.position])
		errors += 1
	var twice: bool = "UNDONE" in game.labels.prompt.text
	game._use()
	if twice:
		game._use()
