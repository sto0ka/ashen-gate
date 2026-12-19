extends SceneTree
const Glass = preload("res://scripts/chapters/chapter_9_glass.gd")


func _initialize():
	create_timer(160).timeout.connect(func(): quit(1))
	call_deferred("run")


func run():
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.level_states.ch8_reach.station_choice = "open"
	g._load_chapter("ch9_glass", true, false)
	await physics_frame
	var st = g._state()
	var r = g.level_root.get_meta("parish")
	assert(r.walkers.size() == 6)
	var guard = r.guards[0]
	g.player.position = guard.position + Vector3(0, .08, 5)
	g.player.rotation.y = 0
	g.head.rotation.x = 0
	await physics_frame
	var button := InputEventJoypadButton.new()
	button.pressed = true
	button.button_index = JOY_BUTTON_RIGHT_SHOULDER
	g._input(button)
	assert(guard.get_meta("stagger") > 2.8)
	var pos: Vector3 = guard.position
	for i in 42:
		await physics_frame
	assert(guard.position.distance_to(pos) < .3)
	g.player.position = Vector3(-35, .08, 31)
	await physics_frame
	g._use()
	assert(st.shift_west)
	g.player.position = Vector3(35, .08, 31)
	await physics_frame
	g._use()
	assert(st.shift_east)
	g.player.position = Vector3(-35, .08, 23)
	await physics_frame
	g._use()
	assert(not st.get("shift_paid", false))
	g.player.position = Vector3(-31, .08, 30)
	for i in 220:
		await physics_frame
	g._input(button)
	assert(Glass.phase(st) == "blackout")
	var street: Vector3 = r.walkers[0].person.position
	for i in 90:
		await physics_frame
	assert(g.audio_3d._combat_mix > .7 and r.power < .05)
	assert(street.distance_to(r.walkers[0].person.position) > .7)
	g.player.position = Vector3(-35, .08, 23)
	await physics_frame
	g._use()
	assert(st.shift_paid and not r.windows[0].visible)
	st.blackout = .15
	for i in 60:
		await physics_frame
	assert(r.power == 1. and Glass.phase(st) == "live")
	g.audio_3d.stop_all()
	g.free()
	await create_timer(.3).timeout
	print(
		"GLASS LIVE PASS: public travellers, controller targeting, stun, phone exchange, blackout, score and restoration"
	)
	quit()
