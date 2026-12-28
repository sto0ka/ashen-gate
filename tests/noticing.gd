extends SceneTree

## Whoever stands in a room when the chapter opens has not seen Caelen yet.
## Walls hide him, noise and blows give him away, and those who lose him go back.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const AI = preload("res://scripts/enemy_ai.gd")
const AtWork = preload("res://scripts/depth/at_work.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const STEP := 1.0 / 60.0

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


func mount(id: String, over := {}) -> void:
	g._init_level_states()
	g.story_flags.clear()
	var st := Registry.default_state(id)
	st.merge(over, true)
	g.level_states[id] = st
	g.hp = g.max_hp
	g._load_chapter(id, true, false)
	for i in 3:
		await physics_frame
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 0.0
	g.noise_events.clear()


func one(id: String) -> CharacterBody3D:
	for e: CharacterBody3D in g.enemies:
		if str(e.get_meta("id", "")) == id:
			return e
	return null


## Only this enemy thinks, only for `seconds`.
func think(e: CharacterBody3D, seconds: float, until_awake := false) -> float:
	var t := 0.0
	while t < seconds:
		# Eight steps to a frame: the bodies move by hand, the clock need not wait.
		if int(t / STEP) % 8 == 0:
			await physics_frame
		t += STEP
		g.elapsed += STEP
		g.hp = g.max_hp
		AI._update_enemy(g, e, g.player, STEP, g.elapsed)
		if until_awake and not e.get_meta("unaware", false):
			break
	return t


## A floor spot between near and far whose line to the enemy is free or not.
func spot(e: CharacterBody3D, near: float, far: float, free: bool) -> Vector3:
	var space: PhysicsDirectSpaceState3D = e.get_world_3d().direct_space_state
	for r in range(int(near), int(far) + 1):
		for a in 24:
			var p := e.global_position + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * a / 24.0)
			var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.4, p + Vector3.DOWN * .4, 1)
			var hit := space.intersect_ray(down)
			if hit.is_empty() or absf(hit.position.y - e.global_position.y) > .3:
				continue
			g.player.global_position = hit.position + Vector3.UP * .05
			g.head.position.y = 1.55
			if AI._clear_to_player(g, e, g.player, 1.15) == free:
				return g.player.global_position
	return Vector3.INF


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	TestAudio.install(g)
	paused = false
	g.pause_menu.hide()
	await senses()
	await way_back()
	await beats()
	await neighbours()
	await lets_go()
	await circles()
	await spawned()
	await asleep()
	await tasks()
	print("NOTICING %s: %d checks, %d failed" % ["FAIL" if failures else "PASS", checks, failures])
	g.audio_3d.stop_all()
	g.queue_free()
	await process_frame
	quit(1 if failures else 0)



func senses() -> void:
	await mount("ch2_tower")
	var e := one("tower_west_exec")
	check(e.get_meta("unaware", false), "nobody has seen him yet")
	check(not one("tower_west_shr_b").get_meta("unaware", false), "stalkers keep their own ears")
	var at := e.global_position
	check(spot(e, 5, 14, false) != Vector3.INF, "there is a wall to stand behind")
	await think(e, 3.0)
	check(e.get_meta("unaware") and e.global_position.distance_to(at) < .3, "a wall hides him")
	g._emit_noise(g.player.global_position, 40.0, 1.0)
	await think(e, .1)
	check(not e.get_meta("unaware") and float(e.get_meta("sensed_time")) > 0.0, "a loud noise does not stay behind it")

	await mount("ch2_tower")
	e = one("tower_west_exec")
	check(spot(e, 9, 14, true) != Vector3.INF, "there is an open line")
	var plain := await think(e, 3.0, true)
	check(plain > .15 and plain < 1.4, "seen after %.2f s" % plain)
	await mount("ch2_tower")
	e = one("tower_west_exec")
	spot(e, 9, 14, true)
	g._careful_now = true
	var careful := await think(e, 4.0, true)
	g._careful_now = false
	check(careful > plain * 1.4, "careful steps buy time: %.2f and %.2f s" % [plain, careful])

	await mount("ch2_tower")
	e = one("tower_west_exec")
	spot(e, 5, 14, false)
	g._damage_enemy(e, 1, false)
	await think(e, .1)
	check(not e.get_meta("unaware"), "a blow is noticed")


func way_back() -> void:
	await mount("ch2_tower")
	var e := one("tower_west_exec")
	var home := e.global_position
	spot(e, 8, 12, true)
	await think(e, 3.0)
	check(e.global_position.distance_to(home) > 1.0, "he comes for him")
	g.player.global_position = home + Vector3(0, 0, 70)
	await think(e, 12.0)
	check(e.global_position.distance_to(home) < 1.6, "and goes back: %.1f m" % e.global_position.distance_to(home))
	check(e.get_meta("unaware"), "to his work")


func beats() -> void:
	await mount("ch16_expedition", {"far_pair": true})
	g.player.global_position = Vector3(0, .1, 60)
	var ways: Array[Vector3] = []
	for id: String in ["basin_hunter_-1", "basin_hunter_1"]:
		var e := one(id)
		var home := e.global_position
		var far := 0.0
		var stood := 0
		for i in 60:
			var from := e.global_position
			await think(e, .25)
			far = maxf(far, e.global_position.distance_to(home))
			stood += int(from.distance_to(e.global_position) < .06)
		check(far > .8 and far < 3.4, "%s walks %.1f m" % [id, far])
		check(stood > 2 and stood < 55, "%s stands and listens (%d of 60)" % [id, stood])
		ways.append(AI._beat(e, 10.0))
	check(ways[0].distance_to(ways[1]) > .2, "each its own way")


func neighbours() -> void:
	await mount("ch2_tower")
	var shr := one("tower_west_shr_a")
	var exec := one("tower_west_exec")
	g.player.global_position = Vector3(0, .1, 40)
	exec.global_position = shr.global_position + Vector3(0, 0, -3)
	for i in 2:
		await physics_frame
	check(exec.get_meta("unaware", false), "busy beside him")
	g._damage_enemy(shr, 9999, false)
	check(float(exec.get_meta("sensed_time", 0.0)) > 0.0, "and sees him go down")
	await mount("ch2_tower")
	shr = one("tower_west_shr_a")
	exec = one("tower_west_exec")
	g._damage_enemy(shr, 1, false)
	check(float(exec.get_meta("sensed_time", 0.0)) > 0.0, "one cry wakes the room")
	check(float(one("tower_east_exec").get_meta("sensed_time", 0.0)) <= 0.0, "not the room across the nave")


func lets_go() -> void:
	await mount("ch2_tower")
	var e := one("tower_west_exec")
	g._damage_enemy(e, 1, false)
	e.set_meta("sensed_time", 0.0)
	# Close by, but behind stone he cannot walk round: the crypt side of the wall.
	e.set_physics_process(false)
	var given := 0.0
	while given < 9.0 and not e.get_meta("unaware", false):
		spot(e, 5, 14, false)
		await think(e, .25)
		given += .25
	check(given > 5.0 and given < 9.0, "he lets it go after %.1f s" % given)


func circles() -> void:
	for pair: Array in [["ch6_register", "index_furnace_1"], ["ch3_kiln", "kiln_aq_aco_1"], ["ch2_tower", "tower_west_aco"]]:
		await mount(pair[0])
		var e := one(pair[1])
		spot(e, 3, 6, true)
		await think(e, 1.6)
		g.player.global_position = e.global_position + Vector3(0, 0, 90)
		await think(e, 16.0)
		var at := e.global_position
		await think(e, 2.0)
		check(e.global_position.distance_to(at) < .3, pair[1] + " has settled")


func spawned() -> void:
	var late: CharacterBody3D = g._enemy(g.player.global_position + Vector3(6, 0, 0), false, "sent_after_him", false, "shrieker")
	check(late == null or not late.get_meta("unaware", false), "whoever is sent knows where he is")


func asleep() -> void:
	await mount("ch12_house")
	var e := one("house_exe_0")
	g.player.global_position = Vector3(-13, .1, 0)
	for i in 3:
		await physics_frame
		g._update_puzzles(STEP)
	check(e.get_meta("dormant", false), "asleep while he is outside")
	g._damage_enemy(e, 5, false)
	g._update_puzzles(STEP)
	check(not e.get_meta("dormant", false), "not after the first bolt")


func tasks() -> void:
	await mount("ch2_tower")
	var e := one("tower_west_exec")
	spot(e, 5, 14, false)
	await think(e, 1.5)
	check(int(e.get_meta("work_said", 0)) == 1, "he says a word about his work")
	await think(e, 14.0)
	check(int(e.get_meta("work_said", 0)) == 2, "and one more")
	await think(e, 9.0)
	check(int(e.get_meta("work_said", 0)) == AtWork.WORDS, "then only the work is heard")
	# In the rooms themselves: whoever has news says it where Caelen can hear.
	for told: Array in [["ch8_reach", "reach_pump_exe_0", "left_clerks"], ["ch14_flesh", "flesh_lung_aco_0", "burn"], ["ch18_isle", "village_guard_d", "plant"]]:
		await mount(told[0])
		var spec: Array = Remembrance.FACTS[AtWork.NEWS[told[1]][0]]
		var st: Dictionary = g.level_states.get(spec[0], {})
		st[spec[1]] = told[2]
		g.level_states[spec[0]] = st
		e = one(told[1])
		check(e != null, told[1] + ": is there")
		spot(e, 5, 14, false)
		await think(e, 1.5)
		check(g.narrative.sub_text_lbl.text == preload("res://scripts/controls.gd").neat(AtWork.NEWS[told[1]][1][told[2]]), told[1] + ": says it aloud")
	check(AtWork.word(g, "tower_west_exec", 0) == AtWork.TASKS["tower_west_exec"][1][0], "no news, only work")
	for id: String in AtWork.NEWS:
		var news: Array = AtWork.NEWS[id]
		check(AtWork.TASKS.has(id), id + ": somebody to say it")
		if news[0] == "hesk":
			continue
		var spec: Array = Remembrance.FACTS[news[0]]
		check(news[1].keys() == spec[2], id + ": a word for every answer")
		g.level_states.erase(spec[0])
		check(AtWork.word(g, id, 0) == AtWork.TASKS[id][1][0], id + ": nothing to tell yet")
		for answer: String in spec[2]:
			g.level_states[spec[0]] = {spec[1]: answer}
			check(AtWork.word(g, id, 0) == news[1][answer], "%s hears of %s" % [id, answer])
		check(AtWork.word(g, id, 1) == AtWork.TASKS[id][1][1], id + ": then back to work")
	for id: String in AtWork.TASKS:
		var task: Array = AtWork.TASKS[id]
		check(task[1].size() == AtWork.WORDS and task[3] >= 2.0, id + ": complete")
