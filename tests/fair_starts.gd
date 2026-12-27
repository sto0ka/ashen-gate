extends SceneTree
## Nobody appears within reach of the player, and nobody appears inside a wall.
const Lockyard = preload("res://scripts/chapters/hollow_lockyard.gd")
const Keep = preload("res://scripts/chapters/briar_keep.gd")
var game
var fails := 0


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("FAIR STARTS FAILED: ", what)


func _load(chapter: String) -> void:
	game._load_chapter(chapter, true, false)
	game.set_physics_process(false)
	paused = false
	for i in 3:
		await physics_frame


func _room(enemy: CharacterBody3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = .45
	shape.height = 1.4
	query.shape = shape
	query.collision_mask = 1 | 4
	query.transform = Transform3D(Basis(), enemy.global_position + Vector3.UP * 1.1)
	return enemy.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)

	await _load("ch4_hollow")
	for i in 3:
		game.player.global_position = Lockyard.TUMBLERS[i] + Vector3(0, .1, 1.2)
		var room := {"wave": []}
		Lockyard._spawn_wave(game, room, i)
		await physics_frame
		var places := {}
		for e in game.enemies.duplicate():
			if not room.wave.has(str(e.get_meta("id"))):
				continue
			var gap: float = e.global_position.distance_to(game.player.global_position)
			_check(gap >= 7.0, "tumbler %d: %s appears %.1f m away" % [i, e.get_meta("id"), gap])
			_check(_room(e), "tumbler %d: %s stands in something at %s" % [i, e.get_meta("id"), e.global_position])
			_check(not places.has(e.global_position.snapped(Vector3.ONE)), "two on one spot")
			places[e.global_position.snapped(Vector3.ONE)] = true
			game.enemies.erase(e)
			e.free()
		_check(places.size() == i + 1 + int(i == 2), "wave %d is whole: %d" % [i, places.size()])

	await _load("ch17_briars")
	var seen := 0
	for e in game.enemies:
		if str(e.get_meta("id")).begins_with("keep_rampart"):
			seen += 1
			_check(e.global_position.distance_to(Keep.STAIR_S2_B) > 6.0, "%s waits at the top of the stair" % e.get_meta("id"))
			_check(_room(e) and e.global_position.y > Keep.RAM_Y - .2, "%s has a wall to stand on: %s" % [e.get_meta("id"), e.global_position])
	_check(seen == 2, "both casters are on the wall")

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if fails == 0:
		print("FAIR STARTS PASS")
	quit(0 if fails == 0 else 1)
