extends SceneTree


func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	call_deferred("run")


func run():
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g._load_chapter("ch6_register", true, false)
	await physics_frame
	g.player.position = Vector3(0, 12.05, 35)
	g._use()
	for i in 325:
		await physics_frame
	assert(g._state().page == 1 and abs(g.player.position.y) < .1)
	g.player.position = Vector3(0, .08, 16)
	g._use()
	for i in 90:
		await physics_frame
	assert(g._state().word_taken and g.audio_3d._combat_mix > .5)
	g.player.position = Vector3(72.95, .05, 0)
	g._use()
	for i in 65:
		await physics_frame
	assert(g._state().index_done)
	g.player.position = Vector3(10, .05, -45)
	for i in 120:
		await physics_frame
	assert(g._state().press_awake)
	print("LIVE PASS: drop, combat audio, governor, AI and press")
	g.audio_3d.stop_all()
	g.free()
	await create_timer(.2).timeout
	quit()
