extends SceneTree

const Abbey = preload("res://scripts/chapters/monastery.gd")
var failures := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	if not ok:
		print("FAIL ", label)
		failures += 1

func run():
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	g._load_chapter("ch2_tower", true, false)
	await physics_frame
	g._cinder_aoe_burst(Vector3(-27.6, 1.25, .5))
	g._cinder_aoe_burst(Vector3(27.6, 4.75, -4.8))
	g._cinder_aoe_burst(Vector3(-12.2, 7.25, -19.9))
	check(g.wards.size() == 3, "all three walls shield their ward")
	g._handle_frost_world_hit(g.tower_gear, g.tower_gear.position)
	await physics_frame
	g._cinder_aoe_burst(Vector3(-27.6, 1.25, .5))
	check(g._state().wards.has("ward_1"), "exposed crystal takes splash damage")
	g._break_pendulum_wall()
	g.has_voltaic = true
	g.player.position = Vector3(-7, 6.1, -19)
	g.bell_sequence_step = 0
	for i in 3:
		var pos = Vector3(-10.2, 8.5 + .4*i, -23 + 3*i)
		check(g.get_objective_target().is_equal_approx(pos), "chime %d" % i)
		g._cinder_aoe_burst(pos)
		check(g.bell_sequence_step == i + 1, "one note per shot")
		var st = {"account_0":true, "account_1":true, "account_2":true, "answered":false, "verse":i}
		check(Abbey.guide(st).target == Abbey.BELLS[Abbey.ORDER[i]], "monastery verse %d" % i)
	check(g.wards.is_empty(), "all wards solved")
	g.audio_3d.stop_all()
	g.free()
	await process_frame
	if not failures:
		print("TOWER GUIDANCE PASS")
	quit(failures)
