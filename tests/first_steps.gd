extends SceneTree

## The first minute: the launch screen, each control shown when it is needed,
## and Torin finishing his sentence before Seraphina starts hers.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Steps = preload("res://scripts/depth/first_steps.gd")
const Save = preload("res://scripts/save_system.gd")
const DT := 1.0 / 60.0

var g
var checks := 0
var failures := 0
var spoken: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func hint() -> String:
	var rt: Dictionary = g.level_root.get_meta(Steps.META)
	return rt.label.text if rt.label.visible else ""


func step(seconds := DT) -> String:
	for i in maxi(1, roundi(seconds / DT)):
		Steps.step(g, g.level_root, g._state(), DT)
	return hint()


func mount(over := {}) -> void:
	var st := Registry.default_state("ch1_court")
	st.merge(over, true)
	g.level_states.ch1_court = st
	g.hp = g.max_hp
	g.flasks = 2
	g.mana = 75
	g._load_chapter("ch1_court", true, false)
	for i in 3:
		await physics_frame


func foe(at: Vector3) -> CharacterBody3D:
	for enemy in g.enemies:
		if is_instance_valid(enemy):
			enemy.global_position = Vector3(0, -80, 0)
	var enemy: CharacterBody3D = g.enemies[0] if not g.enemies.is_empty() else null
	check(enemy != null, "Chapter I has somebody to fight")
	enemy.global_position = at
	enemy.visible = true
	await physics_frame
	return enemy


func _run() -> void:
	create_timer(90.0).timeout.connect(func() -> void: quit(1))
	g = preload("res://main.tscn").instantiate()
	g.ready.connect(func() -> void: g.set_physics_process(false))
	root.add_child(g)
	await process_frame
	TestAudio.install(g)
	menu()
	await hints()
	await saves()
	await opening()
	print("first steps: ", checks, " checks, ", failures, " failures")
	g.audio_3d.stop_all()
	g.queue_free()
	await process_frame
	quit(int(failures > 0))


func menu() -> void:
	var m = g.pause_menu
	check(not m.visible, "tests and tools never meet the launch screen")
	m.open_first(g.settings)
	check(m.visible and paused and m._premise.visible and not m._reference.visible and m._resume.text == "Begin", "launch screen")
	check(not m._load_checkpoint.visible and not m._restart.visible, "nothing to load yet")
	m._resume.pressed.emit()
	check(not m.visible and not paused and not m._premise.visible, "Begin begins at once")
	m.open_menu(g.settings)
	check(m._resume.text == "Resume Game" and m._heading.text == "Paused" and m._load_checkpoint.visible and m._restart.visible and m._reference.visible, "then it is the pause menu")
	m.close_menu()
	m.open_start(g.settings, "The Kiln")
	check(not m._premise.visible and m._load_checkpoint.visible and m._resume.text == "New Game", "a kept save still offers Continue")
	m.close_menu()


func hints() -> void:
	await mount()
	var st: Dictionary = g._state()
	var p: Vector3 = g.player.global_position
	check(step() == Steps.TEXT[Steps.WALK], "walking first")
	g.swing_time = .3
	step()
	check(not int(st.taught) & Steps.STRIKE, "the click on Begin teaches nothing")
	g.swing_time = 0.
	g.pause_menu.open_menu(g.settings)
	check(step() == "", "hidden by the menu")
	g.pause_menu.close_menu()
	g.player.global_position = p + Vector3(0, 0, -5)
	check(step() == Steps.TEXT[Steps.JUMP] and int(st.taught) & Steps.WALK, "walking is learned, jumping is next")
	g.jump_buffer = .1
	step()
	g.jump_buffer = 0.
	check(step() == "" and int(st.taught) & Steps.JUMP, "gone after one jump")

	st.fractured = true
	var at := Vector3(0, .1, 24)
	g.player.global_position = at
	for id in ["court_cloister_shr_1"]:
		if g.enemies.is_empty():
			preload("res://scripts/chapters/chapter_1_court.gd")._spawn(g, st, id)
	var enemy := await foe(at + Vector3(0, 0, -5))
	check(step() == Steps.TEXT[Steps.STRIKE], "strike when one is close")
	enemy.global_position = at + Vector3(0, 0, -30)
	check(step() == "", "not when it is far off")
	# The gatehouse bar at z 30 is still down.
	enemy.global_position = Vector3(0, .1, 32.5)
	g.player.global_position = Vector3(0, .1, 27.5)
	await physics_frame
	check(step() == "", "nor behind the barred gate")
	g.player.global_position = at
	enemy.global_position = at + Vector3(0, 0, -5)
	await physics_frame
	g.swing_time = .3
	step()
	g.swing_time = 0.
	check(int(st.taught) & Steps.STRIKE and step() == Steps.TEXT[Steps.FROST], "frost next")
	step(Steps.PATIENCE + .2)
	check(step() == "" and not int(st.taught) & Steps.FROST, "the frost hint rests, but is not taken as learned")
	step(Steps.FROST_REST)
	check(step() == Steps.TEXT[Steps.FROST], "and comes back until it is used")
	g.hp -= 10
	check(step() == Steps.TEXT[Steps.GUARD], "how to get out of the way, once hurt")
	step(Steps.PATIENCE + .2)
	check(int(st.taught) & Steps.GUARD, "the dash hint gives up")
	g.offhand_cooldown = .4
	step()
	g.offhand_cooldown = 0.
	check(int(st.taught) & Steps.FROST and step() == "", "frost used")
	g.hp = 40
	check(step() == Steps.TEXT[Steps.DRINK], "the flask when it matters")
	g.flasks = 0
	check(step() == "", "never without a flask")
	g.flasks = 1
	check(step(20.) == Steps.TEXT[Steps.DRINK], "the flask hint waits as long as it takes")
	g._heal()
	check(step() == "" and int(st.taught) == Steps.ALL, "all learned")


func saves() -> void:
	await mount()
	g._state().taught = Steps.WALK | Steps.STRIKE
	g._restore_game(JSON.parse_string(JSON.stringify(Save.serialize_game(g))), "")
	await physics_frame
	check(int(g._state().taught) == (Steps.WALK | Steps.STRIKE) and step() == Steps.TEXT[Steps.JUMP], "kept in a save")
	step(Steps.PATIENCE + .2)
	check(step() == "" and int(g._state().taught) & Steps.JUMP, "nobody has to jump")
	await mount({"coldopen_done": true, "fractured": true})
	check(int(g._state().taught) == Steps.ALL and not g.level_root.has_meta(Steps.META), "an old save past the gatehouse is left alone")


func opening() -> void:
	await mount()
	var d = g.story_director
	g.narrative.line_started.connect(func(id: String) -> void: spoken.append(id))
	# Straight to the gatehouse, as anybody does who follows the lantern without stopping.
	g.player.global_position = Vector3(0, .1, 33.4)
	d.start_sequence("ch1_court/torin_hail")
	check(not d.start_sequence("ch1_court/gatehouse_meeting"), "Seraphina waits")
	for i in 40 * 60:
		d.step_physics(DT)
		g.narrative.tick(DT)
		preload("res://scripts/chapters/chapter_1_court.gd").step(g, DT)
		if i % 30 == 0:
			await physics_frame
		if spoken.has("c1.ser.04"):
			break
	print(spoken)
	check(spoken.has("c1.ser.01") and spoken.find("c1.ser.01") > spoken.find("c1.tor.05") and spoken.has("c1.tor.05"), "he finishes, then she speaks")
