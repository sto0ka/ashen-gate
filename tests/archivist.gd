extends SceneTree

const Rigs = preload("res://scripts/meshes_3d.gd")
const Archivist = preload("res://scripts/seraphina.gd")


func _initialize() -> void:
	create_timer(40).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(1, 1.7, -2)
	camera.make_current()
	var rig := Rigs.build_npc_rig("seraphina", {}) as Archivist
	var holder := Node3D.new()
	root.add_child(holder)
	holder.add_child(rig)
	var skin: MeshInstance3D = rig.get_node("Skeleton3D/Archivist")
	assert(skin.mesh.get_surface_count() == 4)
	assert(skin.skin.get_bind_count() == rig.skeleton.get_bone_count())
	assert(skin.get_node(skin.skeleton) == rig.skeleton)
	var second := Rigs.build_npc_rig("seraphina", {}) as Archivist
	assert(second.skeleton != rig.skeleton and second.shared_mesh == skin.mesh)
	second.free()
	for i in 30:
		Rigs.animate_npc_rig(rig, i / 30.0, true)
	await process_frame
	var idle := rig.lamp.global_position
	assert(idle.y > .9 and idle.z < -.25)
	assert(rig.gaze.y < -.3)
	for i in 30:
		Rigs.animate_npc_rig(rig, 1 + i / 30.0, false, 0, "lantern_raise")
	await process_frame
	assert(rig.lamp.global_position.y > idle.y + .24)
	assert(rig.lamp.global_basis.y.dot(Vector3.UP) > .99)
	var steps := 0
	for i in 90:
		Rigs.animate_npc_rig(rig, 2 + i / 30.0, false, 1.6)
		if rig.get_meta("step_triggered"):
			steps += 1
	assert(steps == 5)
	for i in 40:
		Rigs.animate_npc_rig(rig, 5 + i / 30.0, false, 0, "kneel")
	assert(rig.skeleton.get_bone_pose_position(Archivist.ROOT).y < .61)
	camera.position = Vector3(-.3, 1.7, 2)
	for i in 50:
		Rigs.animate_npc_rig(rig, 7 + i / 30.0, true)
	assert((-rig.basis.z).dot(Vector3.BACK) > .84)
	holder.rotation.y = PI
	for i in 40:
		Rigs.animate_npc_rig(rig, 9 + i / 30.0, true)
	assert(absf(rig.rotation.y) < .01, "Scripted look-at and idle turn must not stack")
	holder.rotation.y = 0
	for i in 40:
		Rigs.animate_npc_rig(rig, 11 + i / 30.0, true)
	for i in 40:
		Rigs.animate_npc_rig(rig, 13 + i / 30.0, false, 1.5)
	assert(absf(rig.rotation.y) < .01)
	for kind in ["seraphina", "torin"]:
		var sprite := Rigs.build_npc_rig(kind, {}, kind == "torin")
		assert(sprite.has_meta("sprite_mat"))
		sprite.free()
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
			var rig := entry.rig as Archivist
			assert(is_instance_valid(rig))
			assert(rig.lamp.is_inside_tree())
			rig.set_meta("gesture", "winch")
			for frame in 40:
				game.elapsed += 1.0 / 30
				preload("res://scripts/enemy_ai.gd").update_npcs(game, 1.0 / 30)
			assert(rig.reach.x > .5)
			assert(rig.gesture_name == "winch")
		assert(count > 0)
	game.audio_3d.stop_all()
	game.free()
	await process_frame
