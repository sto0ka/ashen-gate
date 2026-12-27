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
	# An axe through somebody frozen solid leaves ice, though it thaws them first.
	var cold = g.enemies.filter(func(e): return not e.get_meta("boss", false))[0]
	for other in g.enemies.duplicate():
		if other != cold:
			g.enemies.erase(other)
	cold.set_meta("hp", 1)
	cold.set_meta("armored", false)
	cold.get_meta("elemental").frozen_time = 5.0
	cold.get_meta("elemental").solid_frozen = true
	var before := pieces()
	g.camera.global_position = cold.global_position + Vector3(0, 1.4, 2.0)
	g.camera.look_at(cold.global_position + Vector3.UP * 1.1)
	g._axe_contact()
	var shards: Array = pieces().filter(func(p): return not p in before)
	check(shards.size() >= 9 and shards.all(func(p): return p.get_child(0).mesh in [0, 1, 2].map(func(i): return Visuals.remains_mesh("ice", i))), "shattered into ice: %d" % shards.size())
	# Physics time, so one long frame on a busy machine cannot use up the wait.
	await create_timer(10.0, true, true).timeout
	check(pieces().is_empty(), "swept away: %d left" % pieces().size())
	check(g.level_root.get_child_count() <= nodes + 6, "nothing else piles up: %d, was %d" % [g.level_root.get_child_count(), nodes])
	# The dead on the floor are painted, laid flat, and never the plain figure.
	g._load_chapter("ch3_kiln", true, false)
	for i in 3:
		await physics_frame
	var crew: Node = g.level_root.find_child("tableau_ladle_crew", true, false)
	var laid: Array = crew.find_children("painted", "MeshInstance3D", true, false) if crew else []
	check(laid.size() == 5, "five painted on the kiln floor: %d" % laid.size())
	for i in laid.size():
		check(laid[i].global_position.y < .1 and laid[i].get_aabb().size.y < .2, "lies on the floor")
		check(i == 0 or laid[i].mesh != laid[i - 1].mesh, "neighbours differ")
	print("REMAINS ", "FAIL" if failures else "PASS", ": ", failures, " failures")
	Engine.time_scale = 1.0
	g.audio_3d.stop_all()
	g.free()
	quit(1 if failures else 0)
