extends SceneTree

## Bells, horns, pipes, dials and wheels that are nobody's puzzle answer him: they are
## where the list says, he can get at them, and they sound, move and carry.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Ringing = preload("res://scripts/depth/ringing.gd")
const L = preload("res://scripts/level_builder.gd")

var g
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func mount(id: String) -> void:
	g._init_level_states()
	g.story_flags.clear()
	g.triggered_volumes.clear()
	g.level_states[id] = Registry.default_state(id)
	g._load_chapter(id, true, false)
	g.pause_menu.hide()
	paused = false
	for i in 3:
		await physics_frame


## Something is really there: a mesh whose box touches the sphere.
func built(at: Vector3, r: float) -> bool:
	for mesh: MeshInstance3D in g.level_root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		if box.size.length() < 12.0 and box.grow(.02).intersects(AABB(at - Vector3.ONE * r * .6, Vector3.ONE * r * 1.2)):
			return true
	return false


## Stands him on the floor somewhere around it and looks at it.
func face(i: int) -> bool:
	var place: Array = Ringing.places(g)[i]
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for away: float in [1.3, 1.8, 2.4, 3.0, 3.8]:
		for k in 16:
			var at: Vector3 = place[0] + Vector3(cos(TAU * k / 16), 0, sin(TAU * k / 16)) * away
			for from: float in [1.2, -.4]:
				var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * from, at + Vector3.DOWN * 4.5, L.LAYER_WORLD)
				var hit := space.intersect_ray(q)
				if hit.is_empty() or hit.normal.y < .7:
					continue
				var body := PhysicsShapeQueryParameters3D.new()
				body.shape = CapsuleShape3D.new()
				body.shape.radius = .36
				body.shape.height = 1.7
				body.transform.origin = hit.position + Vector3.UP * .95
				body.collision_mask = L.LAYER_WORLD
				if not space.intersect_shape(body, 1).is_empty():
					continue
				g.player.global_position = hit.position + Vector3.UP * .05
				g.camera.look_at(place[0])
				g.camera.force_update_transform()
				if Ringing.aimed(g) == i:
					return true
	return false


func _run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	TestAudio.install(g)
	g.set_physics_process(false)
	g.player.set_physics_process(false)
	for kind: String in Ringing.KINDS:
		check(Ringing.KINDS[kind][0] in g.audio_3d.WAV_NAMES or g.audio_3d._is_known(Ringing.KINDS[kind][0]), "the sound of a " + kind)
	for id: String in Ringing.PLACES.keys() + ["ch5_orchard"]:
		await mount(id)
		var all := Ringing.places(g)
		var offered := 0
		for i in all.size():
			var place: Array = all[i]
			var what := "%s %s at %s" % [id, place[2], place[0]]
			check(built(place[0], place[1]), what + " is there")
			if place[2] == "tube" and id == "ch7_relay":
				continue
			if not face(i):
				check(false, what + " can be reached")
				continue
			g.elapsed += 1.0
			g._update_prompt()
			var said := str(g.labels.prompt.text)
			if said.contains(Ringing.KINDS[place[2]][3]):
				offered += 1
				g.noise_events.clear()
				g._use()
				check(g.level_root.get_meta(Ringing.META).last == g.elapsed, what + " answers E")
				check(g.noise_events.is_empty() == (Ringing.KINDS[place[2]][2] == 0.0), what + " carries as far as it should")
			else:
				print("  ", what, " gives way to: ", said)
				check(not said.is_empty(), what + " is offered")
			if not str(place[4]).is_empty():
				var moved: bool = g.level_root.find_children("*", "Node3D", true, false).any(func(n: Node) -> bool: return n.has_meta(&"swaying"))
				check(moved or not said.contains(Ringing.KINDS[place[2]][3]), what + " moves")
			# Looking away, it is quiet.
			g.camera.rotate_y(PI)
			g.camera.force_update_transform()
			check(Ringing.aimed(g) != i, what + " only when he looks at it")
		print(id, ": ", all.size(), " places, ", offered, " offered")
	# The axe finds it too, and a knock.
	await mount("ch1_court")
	check(face(0), "at the fountain")
	g.elapsed += 1.0
	g.noise_events.clear()
	g._axe_contact()
	check(g.noise_events.size() == 1, "the axe rings the bell on the fountain")
	g.elapsed += 1.0
	g.noise_events.clear()
	check(preload("res://scripts/depth/knock.gd").press(g) and g.noise_events.size() == 1, "so does a knuckle")
	print("RINGING %s: %d checks, %d failed" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures else 0)
