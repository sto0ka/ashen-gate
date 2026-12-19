extends SceneTree
const Reach = preload("res://scripts/chapters/chapter_8_reach.gd")


func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	call_deferred("run")


func run():
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g._load_chapter("ch8_reach", true, false)
	await physics_frame
	var st = g._state()
	for point in Reach.SHELTERS:
		g.player.position = point + Vector3.UP * .08
		assert(Reach.covered(g), "No shelter at %s" % point)
	g.player.position = Vector3(-32, .05, 10)
	g.player.rotation.y = 0
	g.head.rotation.x = 0
	var hunter
	for e in g.enemies:
		if e.get_meta("id") == "reach_rust":
			hunter = e
	assert(hunter)
	var start: Vector3 = hunter.position
	Reach.probe(g)
	for i in 54:
		await physics_frame
	assert(st.quiet[0] > 8 and hunter.get_meta("search_time", 0) > 0)
	assert(hunter.position.distance_to(Vector3(-32, 0, 1.6)) < start.distance_to(Vector3(-32, 0, 1.6)))
	g.player.position = Vector3(9, .08, 39)
	st.weather = 62.
	for i in 90:
		await physics_frame
	assert(g.audio_3d._combat_mix > .7)
	assert("ROOF" in Reach.guide(g, st).text)
	g.player.position = Vector3(-2, .08, 41)
	var health = g.hp
	st.weather = 76.
	for i in 120:
		await physics_frame
	assert(g.hp == health and "SHELTERED" in Reach.status(g))
	st.weather = 85.9
	for i in 145:
		await physics_frame
	assert(g.audio_3d._combat_mix < .1 and Reach.phase(st) == "calm")
	g.audio_3d.stop_all()
	g.free()
	await create_timer(.3).timeout
	print("REACH LIVE PASS: hearing, shelter targets, storm cover, music and recovery")
	quit()
