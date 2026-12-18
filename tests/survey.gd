extends SceneTree

const Survey = preload("res://scripts/survey.gd")
const Saves = preload("res://scripts/save_system.gd")
var game


func _initialize():
	create_timer(55.0).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame
	var player: CharacterBody3D = game.player
	for i in 30:
		player.velocity = Vector3.DOWN * 4
		player.move_and_slide()
		game.survey.advance(game, 1.0 / 60)
		await physics_frame
	var st: Dictionary = game._state()
	assert(st.survey.size() > 12)
	assert(not Survey.place_pin(st, Vector2i(29, -40), 6))
	var known := Survey.cell(player.position)
	assert(st.survey.has(Survey.key(known)))
	var map = game.map_overlay
	map.show()
	await process_frame
	var bounds = map._map_bounds(map._chapter_metadata(game.chapter_id))
	var point = map._point(player.position, bounds, map._map_area(bounds))
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = map.get_global_transform_with_canvas() * point
	game._input(event)
	assert(game.labels.compass.text.begins_with("PIN"))
	var marker: Vector3 = Survey.pin(st)
	assert(marker.distance_to(player.position) < 2)
	assert(Saves.write_save(game))
	event.button_index = MOUSE_BUTTON_RIGHT
	game._input(event)
	assert(Survey.pin(st) == null and not game.labels.compass.text.begins_with("PIN"))
	game._load_game(false)
	await physics_frame
	assert(Survey.pin(game._state()) == marker)
	assert(game._state().survey.size() == st.survey.size())
	assert(Survey.nearest((1 << Survey.band(6)) | (1 << Survey.band(0)), 5) == Survey.band(6))
	# A solid wall cuts the survey off even if there is a floor behind it.
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(8, 4, .25)
	collider.shape = shape
	wall.add_child(collider)
	game.level_root.add_child(wall)
	wall.position = player.position + Vector3(0, 1, -2)
	await physics_frame
	var chart := {}
	Survey._cast(player.get_world_3d().direct_space_state, chart, player.position, Vector3.FORWARD)
	assert(chart.size() in [1, 2, 3])
	assert(not chart.has(Survey.key(known + Vector2i(0, -3))))
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	print("SURVEY PASS: real floor, wall occlusion, overlapping floors, input, compass and save restore")
	quit()
