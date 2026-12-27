extends SceneTree

## A blow throws sparks and the fallen leave splinters, not plain blocks, and
## none of it stays in the world.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Visuals = preload("res://scripts/visuals.gd")

var g
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func pieces() -> Array:
	return g.level_root.get_children().filter(func(n): return n is RigidBody3D and n.collision_layer == 16 and not n.is_queued_for_deletion())


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	Engine.time_scale = 4.0
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	TestAudio.install(g)
	g._load_chapter("ch10_breach", true, false)
	for i in 3:
		await physics_frame
	g.set_physics_process(false)
	var enemy = g.enemies[0]
	var nodes: int = g.level_root.get_child_count()
	for i in 30:
		g._damage_enemy(enemy, 0)
	check(g.level_root.get_children().filter(func(n): return n is GPUParticles3D and not n.is_queued_for_deletion() and n.has_meta("burst_kind")).size() <= 5, "a flurry of blows stays within the budget")
	g._damage_enemy(enemy, 9999)
	check(pieces().size() >= 9, "the fallen leave something: %d" % pieces().size())
	for kind in ["frost", "scorch"]:
		Visuals.spawn_gibs(g.level_root, Vector3(-6, 1, 20), Vector3.FORWARD, g.mats.ice, g.rng, 9, kind)
	for piece in pieces():
		var mesh: MeshInstance3D = piece.get_child(0)
		check(not mesh.mesh is BoxMesh, "no plain blocks")
		var box: Vector3 = mesh.get_aabb().size * mesh.scale
		check(box[box.max_axis_index()] < .6, "nothing bigger than a forearm: %s" % box)
		check(piece.linear_velocity.length() < 9.0, "nothing flung like a shot: %.1f" % piece.linear_velocity.length())
	check(Visuals.remains_mesh("bone", 1) == Visuals.remains_mesh("bone", 1), "shapes are made once")
	for kind in ["bone", "cloth", "flesh", "coal", "ice"]:
		for i in 3:
			check(Visuals.remains_mesh(kind, i).get_faces().size() >= 60, "%s %d has a shape" % [kind, i])
	await create_timer(10.0).timeout
	check(pieces().is_empty(), "swept away: %d left" % pieces().size())
	check(g.level_root.get_child_count() <= nodes + 6, "nothing else piles up: %d, was %d" % [g.level_root.get_child_count(), nodes])
	print("REMAINS ", "FAIL" if failures else "PASS", ": ", failures, " failures")
	Engine.time_scale = 1.0
	g.audio_3d.stop_all()
	g.free()
	quit(1 if failures else 0)
