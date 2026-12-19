extends SceneTree
const Combat = preload("res://scripts/combat_systems.gd")
var failures := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	if not ok:
		failures += 1
		print("FAIL ", label)

func run():
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	g._load_chapter("ch3_kiln", true, false)
	g._enemy(Vector3(0, 6.1, 19), true, "qa_colossus", true, "colossus")
	var boss = g.boss
	await physics_frame
	Combat._shock_enemy(g, boss, [])
	check(boss.get_meta("stagger") >= 1.39, "first overload staggers")
	for i in 91:
		await physics_frame
		g._update_enemies(1.0 / 60)
		if i == 29 or i == 58:
			Combat._shock_enemy(g, boss, [])
	check(boss.get_meta("stagger") == 0.0, "further overloads cannot extend the stun indefinitely")
	check(boss.get_meta("hp") == 640 - 3 * 94, "damage still applies")
	boss.set_meta("pending", "melee")
	boss.set_meta("windup", .5)
	g._damage_enemy(boss, 1)
	check(boss.get_meta("pending") == "melee", "ordinary hit leaves protected windup intact")
	for i in 130:
		await physics_frame
		g._update_enemies(1.0 / 60)
	Combat._shock_enemy(g, boss, [])
	check(boss.get_meta("stagger") >= 1.39, "next overload interrupts after recovery")
	g.audio_3d.stop_all()
	g.free()
	await process_frame
	if not failures:
		print("BOSS RECOVERY PASS")
	quit(failures)
