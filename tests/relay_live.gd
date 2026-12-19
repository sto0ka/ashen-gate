extends SceneTree

const Shift = preload("res://scripts/chapters/relay_shift.gd")
const Station = preload("res://scripts/chapters/relay_station.gd")


func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	call_deferred("run")


func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game._load_chapter("ch7_relay", true, false)
	await physics_frame
	var st: Dictionary = game._state()
	game.player.position = Vector3(0, .08, 74)
	game._use()
	for i in 395:
		await physics_frame
	assert(st.on_shift and game.player.position.distance_to(Vector3(0, 0, 59)) < .3)
	assert(game.audio_3d._combat_mix < .1)
	game.player.position = Shift.CLOCK_USE + Vector3.UP * .08
	game._use()
	assert(st.get("clocked", false))
	st.merge({"cascade": true, "cascade_t": 0., "nell_air": 90.}, true)
	for i in 310:
		await physics_frame
	assert(game.audio_3d._combat_mix > .5)
	assert(st.nell_air < 90)
	st.merge(
		{
			"shift_done": true,
			"dumped": true,
			"exchange_done": true,
			"line_done": true,
			"letter": true,
			"line_lost": "sorters",
			"line_lifted": ["clerks", "runners"],
			"line_choice": "left_sorters",
			"nell_lost": true
		},
		true
	)
	game._load_chapter("ch7_relay", false, false)
	await physics_frame
	game.player.position = Station.SENDER + Vector3(-1, .08, 0)
	game._use()
	assert(game._state().get("returned_card", false))
	for i in 120:
		await physics_frame
	assert(game.audio_3d._combat_mix < .1)
	print("RELAY LIVE PASS: passenger, time clock, alarm mix, returned drawing and quiet Outfall")
	game.audio_3d.stop_all()
	game.free()
	await create_timer(.2).timeout
	quit()
