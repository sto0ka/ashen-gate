extends SceneTree
const Monastery = preload("res://scripts/chapters/monastery.gd")
const Abbey = preload("res://scripts/chapters/bonaval.gd")
const Save = preload("res://scripts/save_system.gd")
var game
var failures := 0
var face_cache := {}


func _initialize():
	create_timer(85).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch2_tower", true, false)
	await physics_frame
	var room: Dictionary = game.level_root.get_meta("bonaval")
	var cliff: Node3D = game.level_root.get_node("far_landmarks/upper_city/upper_city_cliff")
	assert(cliff.global_position.x - 25 > 53, "Scenery cuts through the abbey")
	assert(room.gate.collision_layer and not room.span.collision_layer and room.timber.collision_layer)
	assert(room.ruin.visible and not room.past.visible)
	_check_entrance("after fire")
	_check_sight_lines(room, "after fire", false)
	var modules := {}
	for child in room.past.get_parent().find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		if instance.mesh and instance.mesh.resource_path.begins_with("res://assets/bonaval/"):
			modules[instance.mesh.resource_path] = true
	assert(modules.size() == 7, "Missing architectural modules")
	game.player.position = Vector3(12, .09, 23.75)
	assert(Abbey.interact(game).is_empty() and not "bonaval_map" in game.story_flags)
	await _walk(Vector3(29.3, 0, 23.6))
	assert("bonaval_map" in game.story_flags)
	await _walk(Vector3(18, 0, 23.5))
	await _walk(Vector3(18, 0, 27.5))
	_use("DIAMOND-POINT")
	assert("inscription_the_diamond-point_portal" in game.story_flags)
	await _walk(Vector3(18, 0, 23.5))
	# Optional retreat back to the Lower Nave while After the fire is active.
	await _walk(Vector3(12, 0, 23.5))
	assert(
		game.player.global_position.x < 13.0
		and Abbey.interact(game).is_empty()
		and room.ruin.visible
		and not room.past.visible
		and room.gate.collision_layer
		and not "bonaval_return" in game.story_flags
	)
	await _walk(Vector3(29.3, 0, 23.6))
	_use("FIRST HOUR")
	assert(room.past.visible and not room.ruin.visible and room.span.collision_layer and not room.timber.collision_layer)
	_check_entrance("first hour")
	_check_sight_lines(room, "first hour", false)
	await _walk(Vector3(26.2, 0, 23.6))
	await _walk(Vector3(26.2, 0, 32.3))
	await _walk(Vector3(40.5, 4, 32.3))
	await _walk(Vector3(40.5, 4, 15.5))
	assert(Save.write_save(game))
	game._load_game(false)
	await physics_frame
	room = game.level_root.get_meta("bonaval")
	assert(room.past.visible and room.span.collision_layer)
	assert("inscription_the_diamond-point_portal" in game.story_flags)
	# Optional retreat from the north choir back out to the Lower Nave while First hour is active.
	await _walk(Vector3(40.5, 4, 32.3))
	await _walk(Vector3(26.2, 0, 32.3))
	await _walk(Vector3(26.2, 0, 23.6))
	await _walk(Vector3(12, 0, 23.5))
	assert(
		game.player.global_position.x < 13.0
		and Abbey.interact(game).is_empty()
		and room.past.visible
		and not room.ruin.visible
		and room.span.collision_layer
		and not room.timber.collision_layer
		and room.gate.collision_layer
	)
	await _walk(Vector3(26.2, 0, 23.6))
	await _walk(Vector3(26.2, 0, 32.3))
	await _walk(Vector3(40.5, 4, 32.3))
	await _walk(Vector3(40.5, 4, 15.5))
	_use("FIRE")
	assert(room.ruin.visible and not room.past.visible and not room.span.collision_layer and room.timber.collision_layer)
	await _walk(Vector3(24.9, 4, 15.5))
	_use("SIGNAL")
	assert(not room.gate.collision_layer and "bonaval_return" in game.story_flags)
	assert(Save.write_save(game))
	game._load_game(false)
	await physics_frame
	room = game.level_root.get_meta("bonaval")
	assert(not room.gate.collision_layer and room.timber.collision_layer)
	assert(game.pickups.filter(func(e): return e.id == "bonaval_bell_flask").size() == 1)
	_check_sight_lines(room, "gate open", true)
	await _walk(Vector3(25, 0, 21))
	await _walk(Vector3(25, 0, 9))
	await _walk(Vector3(25, 0, 21))
	await _walk(Vector3(25, 0, 23.5))
	await _walk(Vector3(12, 0, 23.5))
	assert(game.player.global_position.x < 13.0 and Abbey.interact(game).is_empty())
	assert(game.wards.size() == 3)
	game._load_chapter("ch3_kiln", true, false)
	await physics_frame
	game.player.position = Vector3(15.8, .05, 1.45)
	assert(not game._state().steam_main_shut)
	_use("BONAVAL")
	assert(game._state().steam_main_shut and "bonaval_answer" in game.story_flags)
	_use("READ")
	assert(game.story_flags.count("bonaval_answer") == 1)
	assert(Save.write_save(game))
	game._load_game(false)
	await physics_frame
	assert(game._state().steam_main_shut)
	# Before the fourth knock, Water completed the table with verse still at two.
	game.level_states.bonaval.merge({"verse": 2, "answered": true, "tolled": true}, true)
	game.story_flags.append("fourth_bowl")
	game._load_chapter("bonaval", true, false)
	await physics_frame
	assert(Save.write_save(game))
	game._load_game(false)
	await physics_frame
	assert(game._state().answered and game._state().tolled)
	assert(game.pickups.filter(func(e): return e.id == "monastery_fourth").size() == 1)
	game.player.position = Vector3(-1.65, .05, -20.45)
	assert(Monastery.interact(game).is_empty() and Monastery.guide(game._state()).target == Monastery.EXIT)
	assert(game.story_flags.count("fourth_bowl") == 1)
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if failures == 0:
		print("BONAVAL PASS: entrance, sight lines, optional retreats, both hours, elevated crossings, saves, reward and two-way Foundry shortcut")
	quit(failures)


func _check_entrance(label: String):
	for z in [22.6, 23.5, 24.4]:
		for y in [.9, 1.9]:
			_clear_line(
				Vector3(14.5, y, z),
				Vector3(17.5, y, z),
				"South portal entry (%s) y=%.1f z=%.1f" % [label, y, z]
			)
	_clear_line(Vector3(17.5, 1.55, 23.5), Vector3(14.5, 1.55, 23.5), "South portal exit (%s)" % label)
	_clear_line(Vector3(12, 1.55, 23.5), Abbey.FONT + Vector3.UP * 1.35, "Entrance to font (%s)" % label)
	_clear_line(Vector3(29.3, 1.55, 23.6), Vector3(12, 1.55, 23.5), "Font to Lower Nave (%s)" % label)


func _check_sight_lines(room: Dictionary, label: String, gate_open: bool):
	_clear_line(Vector3(29.3, 1.55, 23.6), Abbey.FONT + Vector3.UP * 1.35, "Font basin (%s)" % label)
	_clear_line(Vector3(29.3, 1.55, 23.6), Abbey.FONT + Vector3.UP * 1.65, "Font sign (%s)" % label)
	_clear_line(Vector3(29.3, 1.55, 23.6), Vector3(47.2, 1.72, 23.5), "Central altar offering (%s)" % label)
	_clear_line(Vector3(26.2, 1.55, 32.3), Vector3(38.5, 5.55, 32.3), "South stair (%s)" % label)
	_clear_line(Vector3(40.5, 5.55, 30.5), Abbey.ROPE + Vector3.UP * 1.2, "Choir crossing to cord (%s)" % label)
	_clear_line(Vector3(40.5, 5.55, 15.5), Abbey.ROPE + Vector3.UP * 1.2, "Cord grip (%s)" % label)
	_clear_line(Vector3(40.5, 5.55, 15.5), Abbey.ROPE + Vector3.UP * 2.4, "Cord sign (%s)" % label)
	_clear_line(Vector3(40.5, 5.55, 15.5), Abbey.BELL + Vector3.UP * 1.2, "Cord to bell pull (%s)" % label)
	_clear_line(Vector3(24.9, 5.55, 15.5), Abbey.ROPE + Vector3.UP * 1.2, "Bell to cord (%s)" % label)
	_clear_line(Vector3(24.9, 5.55, 15.5), Abbey.BELL + Vector3.UP * 1.2, "Bell pull grip (%s)" % label)
	_clear_line(Vector3(24.9, 5.55, 15.5), Vector3(24, 7.3, 14.3), "Little bell (%s)" % label)
	_clear_line(Vector3(44.5, 1.55, 31.2), Vector3(46, 1.0, 31.2), "Rule of Silence (%s)" % label)
	if gate_open:
		_clear_line(Vector3(25, 1.55, 15.5), Vector3(25, 1.55, 9.0), "Open Foundry gate (%s)" % label)
		_clear_line(Vector3(24.9, 5.55, 15.5), Vector3(26.4, 4.6, 16.3), "Bell flask reward (%s)" % label)
		_clear_line(Vector3(24.9, 5.55, 15.5), Vector3(22.5, 4.6, 16.3), "Bell mana reward (%s)" % label)
	else:
		assert(str(room.gate.get_meta("interact_hint", "")).contains("BONAVAL"))
		_hits_body(Vector3(25, 1.55, 15.5), Vector3(25, 1.75, 11.5), room.gate, "Gate from abbey (%s)" % label)
		_hits_body(Vector3(25, 1.55, 9.0), Vector3(25, 1.75, 12.5), room.gate, "Gate from foundry (%s)" % label)


func _clear_line(from: Vector3, to: Vector3, label: String):
	var world: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	var hit := world.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, game.LAYER_WORLD))
	if not hit.is_empty():
		push_error("%s blocked at %s by %s" % [label, hit.position, hit.collider.name])
		failures += 1
		return
	var visual_block := _mesh_block(from, to)
	if not visual_block.is_empty():
		push_error("%s visually blocked at %s by %s" % [label, visual_block.point, visual_block.name])
		failures += 1


func _hits_body(from: Vector3, to: Vector3, target: Object, label: String):
	var world: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	var hit := world.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, game.LAYER_WORLD))
	if hit.is_empty() or hit.collider != target:
		push_error("%s expected %s, got %s" % [label, target, hit.get("collider", "none")])
		failures += 1
		return
	var visual_block := _mesh_block(from, hit.position)
	if not visual_block.is_empty():
		push_error("%s visually blocked at %s by %s" % [label, visual_block.point, visual_block.name])
		failures += 1


func _mesh_block(from: Vector3, to: Vector3) -> Dictionary:
	var abbey: Node = game.level_root.get_node_or_null("Bonaval")
	if abbey == null:
		return {}
	for node in abbey.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node == null or not mesh_node.is_visible_in_tree() or mesh_node.mesh == null:
			continue
		if not mesh_node.mesh.resource_path.begins_with("res://assets/bonaval/"):
			continue
		var inv := mesh_node.global_transform.affine_inverse()
		var local_from := inv * from
		var local_to := inv * to
		if not mesh_node.get_aabb().intersects_segment(local_from, local_to):
			continue
		var faces: PackedVector3Array = face_cache.get(mesh_node.mesh, PackedVector3Array())
		if faces.is_empty():
			faces = mesh_node.mesh.get_faces()
			face_cache[mesh_node.mesh] = faces
		for i in range(0, faces.size(), 3):
			var point: Variant = Geometry3D.segment_intersects_triangle(
				local_from, local_to, faces[i], faces[i + 1], faces[i + 2]
			)
			if point != null:
				return {"name": mesh_node.name, "point": mesh_node.global_transform * point}
	return {}


func _use(word: String):
	game._update_prompt()
	assert(game.labels.prompt.text.contains(word), game.labels.prompt.text)
	game._use()


func _walk(goal: Vector3):
	var p: CharacterBody3D = game.player
	for tick in 250:
		await physics_frame
		var offset := goal - p.global_position
		offset.y = 0
		if p.global_position.distance_to(goal) < .22:
			return
		p.velocity = (
			offset.limit_length(.1) * 60 + Vector3.UP * (-.5 if p.is_on_floor() else p.velocity.y - .32)
		)
		p.move_and_slide()
	push_error("Stopped at %s en route to %s" % [p.position, goal])
	failures += 1
	p.position = goal
