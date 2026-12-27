extends SceneTree

## Chapters II and III as somebody meets them who does what the objective says:
## people finish speaking, and nobody describes a thing after it has happened.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
const DT := 1.0 / 30.0

var g
var checks := 0
var failures := 0
var clock := 0.0
var heard := {}


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func mount(id: String, over := {}) -> Dictionary:
	var st := Registry.default_state(id)
	st.merge(over, true)
	g.level_states[id] = st
	g.triggered_volumes.clear()
	g.hp = g.max_hp
	g._load_chapter(id, true, false)
	for i in 3:
		await physics_frame
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 0.0
	heard.clear()
	clock = 0.0
	return g._state()


## The game's own clock, the story and the chapter timers, without the fighting.
func tick(seconds: float) -> void:
	for i in roundi(seconds / DT):
		clock += DT
		g.elapsed += DT
		g.story_director.step_physics(DT)
		g.narrative.tick(DT)
		for timer: Timer in g.level_root.find_children("*", "Timer", true, false):
			if not timer.one_shot and not timer.is_stopped():
				timer.timeout.emit()
		if i % 6 == 0:
			await physics_frame


func goal() -> String:
	g._update_compass()
	return g.labels.goal.text


func place(p: Vector3) -> void:
	g.player.global_position = p
	for i in 3:
		await physics_frame


func _run() -> void:
	create_timer(150.0).timeout.connect(func() -> void: quit(1))
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	TestAudio.install(g)
	g.narrative.line_started.connect(func(id: String) -> void: heard[id] = clock)
	await tower()
	await kiln()
	g.audio_3d.stop_all()
	g.queue_free()
	await process_frame
	print("FIRST HOUR %s: %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(int(failures > 0))


func tower() -> void:
	var st := await mount("ch2_tower")
	check(goal() == "INTO THE NAVE", "inside first: " + goal())
	await place(Vector3(0, .1, 18))
	await tick(1.)
	check(goal() == "HEAR THE WARDEN OUT", "he is talking: " + goal())
	await tick(39.)
	check(heard.has("c2.mal.07") and heard["c2.mal.07"] < 34., "he says all of it: %s" % str(heard))
	check(goal().begins_with("WEST GALLERY"), "then the gallery: " + goal())
	await tick(26.)
	check(heard.has("c2.ser.03") and st.wards.is_empty(), "where things are, before he needs to know")

	# Somebody who runs ahead anyway is not told that a broken ward is being bound.
	st = await mount("ch2_tower")
	await place(Vector3(0, .1, 18))
	await tick(6.)
	await place(Vector3(-22, .1, 0))
	check(goal().begins_with("WEST GALLERY"), "out of the nave the objective moves on: " + goal())
	st.wards.append("ward_1")
	await tick(40.)
	check(not heard.has("c2.mal.04") and heard.has("c2.mal.05"), "no moon ward: %s" % str(heard))


func kiln() -> void:
	# Straight to the rail, before Seraphina has asked.
	var st := await mount("ch3_kiln")
	g.has_voltaic = true
	check(goal() == "SERAPHINA  ·  COME TO THE RAIL", "the rail: " + goal())
	await place(Vector3(0, 6.1, 19))
	await tick(1.)
	await place(Vector3(0, 6.1, 15.5))
	await tick(29.)
	check(heard.has("c3.ser.04") and heard.has("c3.cho.01") and heard["c3.cho.01"] - heard["c3.ser.04"] < 5.5, "no silence at the rail: %s" % str(heard))
	check(st.vessels_seen and goal().begins_with("WEST AQUEDUCT"), "then the aqueduct: " + goal())

	# Over the edge without listening: the objective does not call him back up.
	await mount("ch3_kiln")
	await place(Vector3(-19, .1, 9))
	check(goal().begins_with("WEST AQUEDUCT"), "down below: " + goal())

	# He takes the key as soon as it can be taken. The Ladle lets her finish.
	st = await mount("ch3_kiln", {"trough_flooded": true, "dam_broken": true, "aqueduct_powered": true, "vessels_seen": true, "rim_met": true})
	for past: String in [Kiln.SEQ_ARRIVAL, Kiln.SEQ_RIM, Kiln.SEQ_VESSELS]:
		g.story_director.cancel_sequence(past)
		g.story_director._completed[past] = true
	g.story_director.start_sequence(Kiln.SEQ_TEMPER)
	await place(Kiln.KEY_PICKUP + Vector3(1, -1.1, 1.6))
	await tick(5.)
	check(Kiln.hold_meltdown(g) and st.meltdown_waits, "a key that cooled by itself waits as well")
	g.has_ashen_key = true
	check(goal().contains("HEAR HER OUT"), "and the objective says so: " + goal())
	await tick(44.)
	check(heard.has("c3.ser.28") and not st.meltdown_waits, "then it wakes: %s" % str(heard))
	check(heard.has("c3.ser.30") and heard["c3.ser.30"] > heard["c3.ser.28"], "in that order")
