extends SceneTree
## Seraphina is painted like everyone else, raises her lantern, bows over a page
## and answers to every gesture her chapters ask of her.

const Rigs = preload("res://scripts/meshes_3d.gd")


func _initialize() -> void:
	create_timer(40).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _hold(rig: Node3D, from: float, frames: int, gesture := "", speed := 0.0) -> int:
	var steps := 0
	for i in frames:
		Rigs.animate_npc_rig(rig, from + i / 30.0, false, speed, gesture)
		steps += int(rig.get_meta("step_triggered"))
	return steps


func _run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(1, 1.7, -2)
	camera.make_current()
	var holder := Node3D.new()
	root.add_child(holder)
	var rig := Rigs.build_npc_rig("seraphina", {})
	holder.add_child(rig)
	assert(rig.has_meta("sprite_mat") and rig.has_meta("lantern_light"))
	assert(absf(float(rig.get_meta("sprite_height")) - 2.15) < .01)
	assert(rig.find_children("*", "Skeleton3D", true, false).is_empty())
	await process_frame
	var glow: Node3D = rig.get_meta("eye_glow")
	var body: Node3D = rig.get_meta("body_pivot")
	_hold(rig, 0, 30)
	var idle := glow.position.y
	_hold(rig, 1, 30, "lantern_raise")
	assert(glow.position.y > idle + .2, "the light goes up with the lantern")
	_hold(rig, 2, 40, "bow")
	assert(body.scale.y < .95 and glow.position.y < idle - .08, "she bows and the light sinks")
	_hold(rig, 4, 40)
	assert(body.scale.y > .98 and absf(glow.position.y - idle) < .01, "and stands again")
	assert(_hold(rig, 6, 90, "", 1.6) >= 3)
	for side in [Vector3(-.3, 1.7, 2), Vector3(2, 1.7, 0), Vector3(0, 1.7, -2)]:
		camera.position = side
		await process_frame
		_hold(rig, 10, 30)
		var there := Vector3(side.x, 0, side.z).normalized()
		assert(absf(body.global_basis.z.normalized().dot(there)) > .8, "she faces whoever looks")
	holder.free()
	camera.free()
	await _campaign()
	print("ARCHIVIST PASS")
	quit()


func _campaign() -> void:
	var game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	await physics_frame
	for chapter in ["ch1_court", "ch3_kiln"]:
		if chapter == "ch3_kiln":
			game._load_chapter(chapter, true, false)
			await physics_frame
		var count := 0
		for entry: Dictionary in game.npc_nodes:
			if entry.kind != "seraphina":
				continue
			count += 1
			var rig: Node3D = entry.rig
			assert(is_instance_valid(rig) and rig.has_meta("sprite_mat"))
			assert((rig.get_meta("lantern_light") as Node3D).is_inside_tree())
			rig.set_meta("gesture", "winch")
			for frame in 40:
				game.elapsed += 1.0 / 30
				preload("res://scripts/enemy_ai.gd").update_npcs(game, 1.0 / 30)
			assert(str(rig.get_meta("gesture_name")) == "winch")
			assert(float(rig.get_meta("gesture_arm")) > .15)
		assert(count > 0)
	game.audio_3d.stop_all()
	game.free()
	await process_frame
