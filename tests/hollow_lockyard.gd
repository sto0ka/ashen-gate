extends SceneTree
## Walk the Lockyard through the registered chapter, including its approach bridge.
const Lock = preload("res://scripts/chapters/hollow_lockyard.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
var game
var failures: Array[String] = []


func _initialize():
	create_timer(150).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		printerr("LOCKYARD CHECK FAILED: ", what)


func _mount(st: Dictionary) -> Dictionary:
	game.level_states["ch4_hollow"] = st
	game._load_chapter("ch4_hollow", false, false)
	await physics_frame
	assert(game.level_root.has_meta(Lock.META))
	return game._state()


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch1_court", true, false)
	await physics_frame
	var base := Registry.default_state("ch4_hollow")
	_check(Lock.guide(base).target == Lock.ENTRANCE, "sealed guide points at the entrance")
	base.customs_done = true
	base.shipyard_done = true
	var st: Dictionary = await _mount(base)
	var room: Dictionary = game.level_root.get_meta(Lock.META)
	_check(Lock.guide(st).target == Lock.BENCH, "guide starts at the bench")

	# Walk in through the south entrance to Caelen's workshop.
	game.hp = game.max_hp if "max_hp" in game else 100
	game.player.position = Vector3(0, .05, -20.6)
	for p in [Vector3(0, 0, -29.5), Vector3(-9, 0, -29.5), Vector3(-10.6, 0, -25.6), Vector3(-13, 0, -25.6)]:
		await _walk(p)
	_check(Lock.interact(game).contains("MASTER'S FILE"), "bench prompt")
	await _walk(Vector3(-10.6, 0, -25.6))
	await _walk(Vector3(-9, 0, -29.5))
	await _walk(Vector3(0, 0, -29.5))
	await _walk(Vector3(0, 0, -43))
	await _walk(Vector3(-8.4, 0, -43))
	_check(Lock.interact(game, true).contains("MOON"), "tumbler prompt")
	_check(int(st.get("lk_tumblers", 0)) == 0, "no file, no tumbler")
	await _walk(Vector3(0, 0, -43))
	await _walk(Vector3(0, 0, -29.5))
	await _walk(Vector3(-9, 0, -29.5))
	await _walk(Vector3(-10.6, 0, -25.6))
	await _walk(Vector3(-13, 0, -25.6))
	Lock.interact(game, true)
	_check(st.get("lk_bench", false) and game.story_flags.has("lockyard_mercy_notch"), "Mercy Notch witnessed")
	_check(Lock.guide(st).target == Lock.DRUM, "guide moves to the drum")
	await _walk(Vector3(-10.6, 0, -25.6))
	await _walk(Vector3(-9, 0, -29.5))
	await _walk(Vector3(-12.6, 0, -32.6))
	_check(Lock.interact(game).contains("DRUM"), "drum prompt")
	Lock.interact(game, true)
	_check(game.story_flags.has("lockyard_ilse_pin"), "Ilse echo heard")
	await _walk(Vector3(-9, 0, -29.5))
	await _walk(Vector3(0, 0, -29.5))

	# The yard: order, tide and Hollowed all gate the tumblers.
	await _walk(Vector3(0, 0, -43))
	await _walk(Vector3(1.2, 0, -49.3))
	Lock.interact(game, true)
	_check(int(st.get("lk_tumblers", 0)) == 0, "crown before moon refused")
	await _walk(Vector3(0, 0, -43))
	await _walk(Vector3(-8.4, 0, -43))
	Lock.step(game, st, .016, "rise")
	Lock.interact(game, true)
	_check(int(st.get("lk_tumblers", 0)) == 0, "rise blocks tumblers")
	_check(not Lock.interact(game).contains("[ E ]") and Lock.interact(game).contains("WAIT"), "at high tide the prompt says wait")
	var hp_before: int = game.hp
	game.hurt_cooldown = 0.0
	for i in 80:
		Lock.step(game, st, .016, "rise")
	_check(game.hp < hp_before, "exposed in rising tide hurts")
	Lock.step(game, st, .016, "calm")
	_check(Lock.interact(game).contains("[ E ] SET THE MOON"), "and offers the pin again when it falls")
	Lock.interact(game, true)
	_check(int(st.get("lk_tumblers", 0)) == 1, "moon tumbler set")
	Lock.interact(game, true)
	_kill_wave(room)
	await _walk(Vector3(0, 0, -43))
	await _walk(Vector3(1.2, 0, -49.3))
	Lock.interact(game, true)
	_check(int(st.get("lk_tumblers", 0)) == 2, "crown tumbler set")
	_kill_wave(room)
	await _walk(Vector3(2, 0, -43))
	await _walk(Vector3(8.4, 0, -43))
	Lock.interact(game, true)
	_check(int(st.get("lk_tumblers", 0)) == 3, "skull tumbler set")
	_check(game.enemies.any(func(e): return e.get_meta("id") == "lk_keeper"), "keeper wakes")
	# Shelter under a lock-arch keeps the tide off.
	await _walk(Vector3(5, 0, -43))
	await _walk(Vector3(5, 0, -40))
	game.hurt_cooldown = 0.0
	hp_before = game.hp
	for i in 80:
		Lock.step(game, st, .016, "rise")
	_check(game.hp == hp_before, "lock-arch shelters")
	await _walk(Vector3(5, 0, -43))
	await _walk(Vector3(2, 0, -43))
	await _walk(Vector3(2, 0, -56))
	await _walk(Vector3(0, 0, -57.6))
	_check(Lock.interact(game).contains("KEEPER"), "keeper guards the lock")
	_kill_wave(room)
	Lock.interact(game, true)
	_check(st.get("lk_king", false) and game.story_flags.has("lockyard_kings_intent"), "King's intent revealed")
	_check(not st.get("lockyard_done", false), "reveal alone does not finish")
	_hear_out()
	var before_choice := st.duplicate(true)

	# Choice A: douse the barge.
	await _walk(Vector3(2, 0, -56))
	await _walk(Vector3(2, 0, -43))
	await _walk(Vector3(3, 0, -29.5))
	await _walk(Vector3(11.4, 0, -29.5))
	_check(Lock.interact(game).contains("BARGE"), "barge prompt")
	Lock.interact(game, true)
	_check(not st.lockyard_done, "asked twice")
	Lock.interact(game, true)
	_check(st.lockyard_done and st.barge_dark and st.lk_choice == "barge", "barge outcome flags")
	_check(room.lanterns.all(func(l): return l.light.light_energy == 0.0), "witness lanterns dark")
	_check(not room.orchard_door.visible, "orchard door open")
	_check(Lock.guide(st).target == Lock.ORCHARD_DOOR and Lock.guide(st).text.contains("ORCHARD"), "guide to Orchard")
	game.player.position = Lock.MARK_PLATE + Vector3(-.6, .05, .6)
	_check(Lock.interact(game, true).is_empty() and st.lk_choice == "barge", "choice irreversible")
	await _walk(Vector3(0, 0, -45))
	game.hurt_cooldown = 0.0
	hp_before = game.hp
	for i in 80:
		Lock.step(game, st, .016, "rise")
	_check(game.hp == hp_before, "dark barge stills the yard")
	st = await _mount(st)
	room = game.level_root.get_meta(Lock.META)
	_check(not room.orchard_door.visible and room.lanterns[0].light.light_energy == 0.0, "barge outcome persists")

	# Choice B (fresh branch): file the mark off instead.
	var alt := before_choice.duplicate(true)
	st = await _mount(alt)
	room = game.level_root.get_meta(Lock.META)
	game.player.position = Vector3(3.5, .05, -61.0)
	await physics_frame
	_check(Lock.interact(game).contains("MARK"), "mark prompt")
	Lock.interact(game, true)
	_check(not st.lockyard_done, "asked twice")
	Lock.interact(game, true)
	_check(st.lockyard_done and not st.get("barge_dark", false) and st.lk_choice == "mark", "mark outcome flags")
	_check(room.plaque.text == "MAKER UNKNOWN" and room.lanterns[0].light.light_energy > 0.0, "mark consequences")
	_check(game.story_flags.has("lockyard_mark_struck"), "mark journal")
	game.player.position = Vector3(0, .05, -45)
	game.hurt_cooldown = 0.0
	hp_before = game.hp
	for i in 80:
		Lock.step(game, st, .016, "rise")
	_check(game.hp < hp_before, "ocean still rises after the mark")

	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if not failures.is_empty():
		printerr("LOCKYARD FAIL: ", failures)
		quit(1)
		return
	print("LOCKYARD PASS (registered): entrance, Mercy Notch bench, Ilse drum, ordered tumblers under tide and Hollowed, lock-arch shelter, Keeper, King's intent, barge and mark branches, irreversibility, reload")
	quit()


func _kill_wave(room: Dictionary) -> void:
	for pass_i in 40:
		var alive: Array = game.enemies.filter(func(e): return is_instance_valid(e) and room.wave.has(str(e.get_meta("id", ""))))
		if alive.is_empty():
			return
		for e in alive:
			e.set_meta("has_shield", false)
			e.set_meta("guard", 0.0)
			game._damage_enemy(e, 9999, false)
	failures.append("wave would not die")


func _walk(target: Vector3):
	var player: CharacterBody3D = game.player
	for tick in 400:
		await physics_frame
		var offset := target - player.global_position
		offset.y = 0
		if offset.length() < .15:
			break
		player.velocity = (
			offset.normalized() * 5 + Vector3.UP * (-.5 if player.is_on_floor() else player.velocity.y - .32)
		)
		player.move_and_slide()
	var flat := player.global_position - target
	flat.y = 0
	if flat.length() >= .45 or absf(player.global_position.y - target.y) > 1.0:
		failures.append("Blocked at %s going to %s" % [player.global_position, target])
		printerr("LOCKYARD BLOCKED at %s going to %s" % [player.global_position, target])


## Everyone finishes speaking.
func _hear_out() -> void:
	game.narrative.set_gameplay_hud_visible(true)
	for i in 4000:
		if not game.narrative.is_busy():
			return
		game.narrative.tick(.1)
