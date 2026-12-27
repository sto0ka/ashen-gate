extends SceneTree

## The Post Walk photograph: taken in IX through the real door, found in XV.
const Glass = preload("res://scripts/chapters/chapter_9_glass.gd")
const City = preload("res://scripts/chapters/chapter_15_watch.gd")
const Plate = preload("res://scripts/chapters/watch_plate.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Save = preload("res://scripts/save_system.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
var g
var checks := 0
var failures := 0


func _initialize():
	create_timer(100.).timeout.connect(func(): quit(1))
	call_deferred("_run")


func check(ok: bool, why: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", why)


func city(core: String, account := "") -> void:
	g.level_states.ch14_flesh = {"core_choice": core}
	var st := Registry.default_state("ch15_watch")
	st.merge({"crossed": true, "verdict_arrived": true, "account_choice": account}, true)
	g.level_states.ch15_watch = st
	g._load_chapter("ch15_watch", true, false)
	await physics_frame
	await physics_frame


func shown() -> bool:
	return g.level_root.has_meta(Plate.META)


func place(at: Vector3):
	g.player.position = at
	g.player.velocity = Vector3.ZERO


func _run():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	await physics_frame
	for stage in ["", "offered", "shut", "loose", "short", "open", "nonsense", 3]:
		g.level_states.ch9_glass = {"keyhole": stage}
		await city("blind")
		check(not shown(), "no photograph after %s" % str(stage))
	g.level_states.erase("ch9_glass")
	await city("key")
	check(not shown(), "old save without IX")

	# Earn it: listen, let him turn the bolt, walk round the screen.
	g.level_states.ch4_hollow = Registry.default_state("ch4_hollow")
	g.level_states.ch4_hollow.lk_choice = "barge"
	g.level_states.ch9_glass = Registry.default_state("ch9_glass")
	g._load_chapter("ch9_glass", true, false)
	await physics_frame
	g.narrative.clear_chapter()
	var key = Glass.PARTS.keyhole
	place(key.DOOR + Vector3(0, .05, 1.85))
	check("LISTEN" in Glass.interact(g, true), "the keyhole answers")
	place(key.DOOR + Vector3(-1, .05, 1.85))
	check("LET HIM" in Glass.interact(g, true), "the player lets him")
	place(Vector3(key.CAMERA.x, .05, key.SCREEN.z - 1.2))
	key.step(g, g._state(), .05, "")
	check(Remembrance.fact(g, "plate") == "posted", "the shutter clicks")

	for route in [["blind", ""], ["blind", "file"], ["key", ""], ["key", "withhold"]]:
		await city(route[0], route[1])
		check(shown(), "photograph on %s" % str(route))
		var board: Node3D = g.level_root.get_meta(Plate.META)
		var photo: Sprite3D = board.get_node("photograph")
		check(photo.is_visible_in_tree() and photo.texture != null, "a picture to look at")
		# It faces the room, clear of the WANTED text and of anything solid.
		check(photo.global_basis.z.z < -.9, "faces the room")
		var eye := Vector3(-13.45, 1.7, -20.0)
		var ray := PhysicsRayQueryParameters3D.create(eye, photo.global_position + Vector3(0, 0, -.1), 1)
		check(g.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "nothing in front of it")
		for n: Label3D in g.level_root.find_children("*", "Label3D", true, false):
			if n.text.begins_with("WANTED"):
				check(n.global_position.x - Plate.SPOT.x > 1.9, "clear of the wanted notice")
		place(Vector3(-13.4, .05, -19.0))
		var here: String = City.interact(g, false)
		check("PLATE" not in here and "PHOTO" not in here, "takes no prompt")
	var data: Dictionary = JSON.parse_string(JSON.stringify(Save.serialize_game(g)))
	g._restore_game(data, "")
	await physics_frame
	await physics_frame
	check(shown(), "still there after a reload")
	print("WATCH PLATE: ", checks, " checks, ", failures, " failures")
	g.queue_free()
	await process_frame
	quit(int(failures > 0))
