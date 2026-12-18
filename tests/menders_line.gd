extends SceneTree

const Line = preload("res://scripts/menders_line.gd")
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Saves = preload("res://scripts/save_system.gd")
var game


func _initialize() -> void:
	create_timer(90).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	await physics_frame
	TestAudio.install(game)
	# Skipping a stage must not create an unearned line or obstruct existing interactions.
	game._load_chapter("ch2_tower", true, false)
	assert(_line()._offers.is_empty())
	game._load_chapter("ch3_kiln", true, false)
	assert(_line().get_child_count() == 0)
	game._load_chapter("ch1_court", true, false)
	await physics_frame
	# The observation cell is behind the wall. The E prompt must stay outside it.
	game.player.global_position = Vector3(Line.COURT.x, .05, 30.5)
	game._update_prompt()
	assert(not game.labels.prompt.text.contains("BREAK THE WEIGHT SEAL"))
	_visible_from(Line.COURT, Vector3.FORWARD)
	_interact(Line.COURT + Vector3.FORWARD * 1.35, "BREAK THE WEIGHT SEAL")
	assert(game.story_flags.has(Line.RELEASED))
	assert(not game._state().gate_open)
	assert(_line()._offers.is_empty())
	assert(Saves.write_save(game, false))
	game._load_game()
	assert(_line()._basket.position.y > 4 and _line()._offers.is_empty())
	game._load_chapter("ch2_tower", true, false)
	assert(Saves.write_save(game, true))
	for side in [-1, 1]:
		if side > 0:
			game._load_game(true)
		var west: bool = side < 0
		var at: Vector3 = Line.TOWER
		at.x *= side
		await physics_frame
		_visible_from(at, Vector3.FORWARD)
		assert(_line()._offers.size() == 2)
		_interact(at + Vector3.FORWARD * 1.25, "LIFT THE SICK" if west else "LIFT THE PRISONERS")
		assert(game.story_flags.has(Line.WEST if west else Line.EAST))
		assert(not game.story_flags.has(Line.EAST if west else Line.WEST))
		assert(_line()._offers.is_empty() and game._state().wards.is_empty())
		game._load_chapter("ch3_kiln", true, false)
		await physics_frame
		var base: Vector3 = Line.RIM
		base.x *= side
		_visible_from(base, Vector3.BACK)
		var stand := base + Vector3.BACK * .9
		_interact(stand, "TAKE THE LINE")
		assert(_line().is_physics_processing())
		game.player.global_position += Vector3.RIGHT * 2.8
		await physics_frame
		await physics_frame
		assert(not _line().is_physics_processing() and not game.story_flags.has(Line.HAULED))
		_interact(stand, "TAKE THE LINE")
		game.player.global_position += Vector3.BACK * 1.05
		await physics_frame
		await physics_frame
		assert(_line()._basket.position.y > 1.8)
		assert(Saves.write_save(game, false))
		game._load_game()
		await physics_frame
		assert(not _line().is_physics_processing() and _line()._offers.size() == 1)
		_interact(stand, "TAKE THE LINE")
		for frame in 80:
			await physics_frame
			game.player.velocity = Vector3(0, -1, 3.1)
			game.player.move_and_slide()
			if game.story_flags.has(Line.HAULED):
				break
		assert(
			game.story_flags.has(Line.HAULED), "Blocked along the haul at %s" % game.player.global_position
		)
		assert(not game._state().trough_flooded and not game._state().dam_broken)
		assert(game.story_flags.has("menders_answer"))
		assert(not _line().is_physics_processing() and _line()._offers.is_empty())
		assert(_supplies() == (1 if west else 2))
		assert(Saves.write_save(game))
		game._load_game()
		assert(_supplies() == (1 if west else 2))
		assert(_line()._basket.position.y > 3 and _line()._offers.is_empty())
		game.player.global_position = stand
		game._update_pickups(.02)
		assert(_supplies() == 0)
		assert(Saves.write_save(game))
		game._load_game()
		assert(_supplies() == 0 and _line()._offers.is_empty())
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	print(
		"MENDERS PASS — skipped route, both cables, grip release, capsule hauls, reloads and single-use gifts"
	)
	quit()


func _line() -> Node:
	return game.level_root.get_node("menders_line")


func _interact(pos: Vector3, caption: String) -> void:
	game.player.global_position = pos + Vector3.UP * .04
	game._update_prompt()
	assert(
		game.labels.prompt.text.contains(caption), "Expected %s, got %s" % [caption, game.labels.prompt.text]
	)
	game._use()


func _supplies() -> int:
	return (
		game
		. pickups
		. filter(func(entry: Dictionary) -> bool: return str(entry.id).begins_with("menders_"))
		. size()
	)


func _visible_from(station: Vector3, out: Vector3) -> void:
	var start := station + out * 1.35 + Vector3.UP * 1.6
	var target := station + out * .09 + Vector3.UP * 1.26
	var world: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(start, target, game.LAYER_WORLD)
	assert(world.intersect_ray(ray).is_empty(), "Masonry hides menders’ notice at %s" % station)
