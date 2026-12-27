extends SceneTree
## Enemies find a way round what they cannot walk through, casters keep their
## balcony, and looking for a way never costs much of a frame.
const AI = preload("res://scripts/enemy_ai.gd")
const L = preload("res://scripts/level_builder.gd")
const DT := 1.0 / 60.0
var game
var fails := 0
var frames: Array[float] = []


func _initialize() -> void:
	create_timer(200.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("WAY ROUND FAILED: ", what)


func _arena(player: Vector3) -> Node3D:
	for e in game.enemies.duplicate():
		if is_instance_valid(e):
			e.free()
	for list in [game.enemies, game.bosses, game.npc_nodes, game.pickups, game.noise_events, game.torches, game.bolts, game.enemy_bolts, game.active_shockwaves]:
		list.clear()
	game.boss = null
	if is_instance_valid(game.level_root):
		game.level_root.free()
	var root := Node3D.new()
	game.add_child(root)
	game.level_root = root
	L.slab(root, "arena_floor", Rect2(-30, -30, 60, 60), 0.0, game.mats.floor)
	_stand(player)
	return root


func _stand(at: Vector3) -> void:
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	game.hp = 1000


func _enemy(kind: String, at: Vector3) -> CharacterBody3D:
	game._enemy(at, false, "way_%d" % randi(), false, kind)
	return game.enemies.back()


## Seconds until the enemy is within arm's reach, or INF.
func _comes(enemy: CharacterBody3D, seconds: float) -> float:
	for i in int(seconds / DT):
		await physics_frame
		game.elapsed += DT
		game.hp = 1000
		var t := Time.get_ticks_usec()
		AI.update_all(game, DT)
		frames.append((Time.get_ticks_usec() - t) / 1000.0)
		if not is_instance_valid(enemy):
			return INF
		if enemy.global_position.distance_to(game.player.global_position) < 3.0:
			return i * DT
	print("  stopped at ", enemy.global_position, " way ", enemy.get_meta("way", {}))
	return INF


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.set_physics_process(false)
	paused = false
	await physics_frame

	# A block too low to stop the eye and too high to step on.
	for kind: String in ["shrieker", "executioner", "ash_sentinel"]:
		var arena := _arena(Vector3(0, .1, 8))
		L.box(arena, "low_block", Vector3(0, .375, 0), Vector3(9, .75, 3), game.mats.stone)
		await physics_frame
		var took := await _comes(_enemy(kind, Vector3(0, .05, -8)), 14.0)
		print(kind, " round the block in ", took)
		_check(took < 14.0, kind + " goes round a low block")

	# It has seen him. He steps out of the doorway and stands behind the wall.
	var room := _arena(Vector3(0, .1, 6))
	L.box(room, "wall_w", Vector3(-8, 2, 0), Vector3(14, 4, .6), game.mats.stone)
	L.box(room, "wall_e", Vector3(8, 2, 0), Vector3(14, 4, .6), game.mats.stone)
	await physics_frame
	var hunter := _enemy("shrieker", Vector3(0, .05, -9))
	hunter.set_meta("attack", 99.0)
	await _comes(hunter, .4)
	_stand(Vector3(5, .1, 3))
	var took := await _comes(hunter, 9.0)
	print("through the doorway in ", took)
	_check(took < 9.0, "a shrieker follows him through the doorway")

	# Up a ramp to a gallery, and never where there is no way.
	var high := _arena(Vector3(9, 3.1, 0))
	L.slab(high, "gallery", Rect2(6, -4, 6, 8), 3.0, game.mats.stone)
	L.staircase(high, "stair", Vector3(8, 0, 11), Vector3(8, 3, 4), 2.4, game.mats.stone, game.mats.iron)
	await physics_frame
	took = await _comes(_enemy("shrieker", Vector3(-2, .05, 4)), 16.0)
	print("up the stair in ", took)
	_check(took < 16.0, "a shrieker takes the stair to a gallery")

	# A caster is posted on a balcony. It backs away and strafes but stays up there.
	for seed_side: float in [1.0, -1.0]:
		var court := _arena(Vector3(0, .1, 5))
		L.slab(court, "balcony", Rect2(-3, -4, 6, 3), 3.2, game.mats.stone)
		await physics_frame
		var caster := _enemy("acolyte", Vector3(0, 3.25, -2.5))
		caster.set_meta("home_pos", caster.global_position)
		caster.set_meta("strafe_sign", seed_side)
		await _comes(caster, 12.0)
		_check(caster.global_position.y > 3.0, "the caster keeps its balcony: %s" % caster.global_position)

	# The two in Chapter I that used to lean on a wall for ever.
	game._load_chapter("ch1_court", true, false)
	game.set_physics_process(false)
	paused = false
	for i in 4:
		await physics_frame
	for case: Array in [["court_cistern_exec", Vector3(-11, .1, -1)]]:
		var enemy: CharacterBody3D
		for e in game.enemies.duplicate():
			if e.get_meta("id") == case[0]:
				enemy = e
			else:
				game.enemies.erase(e)
				e.free()
		_stand(case[1])
		took = await _comes(enemy, 20.0)
		print(case[0], " comes in ", took)
		_check(took < 20.0, case[0] + " reaches the quay")

	# Knocked back into the gap between the altar rail and the crates it stood
	# there for the rest of the fight.
	var jammed: CharacterBody3D = game.enemies[0]
	for spot: Vector3 in [Vector3(-19.796, -.799, 4.388), Vector3(-19.89, -.799, 4.47)]:
		_stand(Vector3(-15.69, -.7, 3.29))
		jammed.global_position = spot
		jammed.velocity = Vector3.ZERO
		jammed.remove_meta("way")
		await _comes(jammed, 12.0)
		print("out of the gap, now at ", jammed.global_position)
		_check(jammed.global_position.distance_to(spot) > 1.2, "the executioner works its way out of a gap")

	frames.sort()
	print("thinking, ms a frame: half under %.2f, 99 of 100 under %.2f, slowest %.2f" % [
		frames[frames.size() / 2], frames[int(frames.size() * .99)], frames.back()])
	_check(frames[int(frames.size() * .99)] < 8.0, "a search stays inside its budget")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if fails == 0:
		print("WAY ROUND PASS")
	quit(0 if fails == 0 else 1)
