extends SceneTree
## No torch hangs in the air: it touches a wall, or it has an arm or a post.
const Mounts = preload("res://scripts/torch_mounts.gd")
var fails := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	preload("res://scripts/static_batch.gd").enabled = false
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	var seen := 0
	for chapter: String in ["ch1_court", "ch2_tower", "ch3_kiln", "ch4_hollow", "ch5_orchard", "ch10_breach",
			"ch11_cathedral", "ch12_house", "ch13_iron", "ch14_flesh", "ch15_watch", "ch17_briars", "ch18_isle"]:
		game._load_chapter(chapter, true, false)
		await process_frame
		var carried := []
		var torches := 0
		for n: Node in game.level_root.get_children():
			if n.get_meta(&"torch", "") in ["arm", "post"]:
				carried.append(n.global_position)
		var solids := Mounts._boxes(game.level_root)
		for n: Node in game.level_root.get_children():
			if n.get_meta(&"torch", "") != "bracket":
				continue
			torches += 1
			var at: Vector3 = n.global_position
			var held := Mounts._inside(solids, at, .2)
			for c: Vector3 in carried:
				held = held or Vector2(c.x - at.x, c.z - at.z).length() < .6
			if not held:
				fails += 1
				printerr("TORCH FAILED: in the air in ", chapter, " at ", at)
		seen += torches
		print(chapter, " ", torches, " torches, ", carried.size(), " carried")
	if seen < 60:
		fails += 1
		printerr("TORCH FAILED: only found ", seen)
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if fails == 0:
		print("TORCH MOUNTS PASS")
	quit(1 if fails else 0)
