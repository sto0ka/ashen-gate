extends SceneTree

## Night supper in the Register garden: an arm that does what it is shown.
const Supper = preload("res://scripts/chapters/register_supper.gd")
const Register = preload("res://scripts/chapters/chapter_6_register.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Save = preload("res://scripts/save_system.gd")

var g
var checks := 0
var failures := 0
var said: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func mount(over := {}, home := true, heart := "ilse") -> Dictionary:
	g.level_states.ch5_orchard.merge({"heart_choice": heart, "heart_done": true}, true)
	g.level_states.ch7_relay.relay_home = home
	var st := Registry.default_state("ch6_register")
	st.merge({"word_taken": true, "index_done": true, "press_fallen": true, "press_done": true, "voided": true, "opened_press": true, "descended": true}, true)
	st.merge(over, true)
	g.level_states.ch6_register = st
	g.journal_entries.clear()
	g.story_flags.assign(["register_garden", "register_home", "night_roll"])
	g.hp = g.max_hp
	return await load_it()


func load_it() -> Dictionary:
	g._load_chapter("ch6_register", true, false)
	await physics_frame
	await physics_frame
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 0.0
	said.clear()
	return g._state()


func rt() -> Dictionary:
	return g.level_root.get_meta(Supper.META)


func at(z: float, x := Supper.STAND_X) -> void:
	g.player.global_position = Vector3(x, 12.07, z)
	g.player.velocity = Vector3.ZERO


func tick(seconds: float) -> void:
	for i in roundi(seconds / .05):
		g.narrative.tick(.05)
		Register.step(g, g._state(), .05)


func press(z: float) -> void:
	Register.interact(g)
	at(z)
	Register.interact(g)
	Register.interact(g, true)
	tick(1.1)


func teach(keys: String) -> void:
	for key in keys:
		press(Supper.STATIONS[key])


func pull() -> void:
	at(Supper.LEVER_Z)
	check(Register.interact(g) == "[ E ] LET THE ARM RUN", "the lever, got '%s'" % Register.interact(g))
	Register.interact(g, true)


func walk(to: Vector3) -> void:
	var p: CharacterBody3D = g.player
	for i in 600:
		var d := Vector3(to.x - p.position.x, 0, to.z - p.position.z)
		if d.length() < .1:
			return
		p.velocity = d.limit_length(.1) * 60 + Vector3.DOWN * .4
		p.move_and_slide()
	check(false, "blocked at %s going to %s" % [p.position, to])


func entries() -> int:
	return g.journal_entries.filter(func(e: Dictionary) -> bool: return e.id == "register_supper").size()


func _run() -> void:
	create_timer(150.).timeout.connect(func() -> void: quit(1))
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await physics_frame
	preload("res://tests/smoke.gd").TestAudio.install(g)
	g.narrative.line_started.connect(func(_id: String) -> void: said.append(str(g.narrative.get_active_line().line)))

	# Before the Relay runs there is no table, and an old save has none of the keys.
	var st := await mount({}, false)
	check(not g.level_root.has_meta(Supper.META), "no supper before the Relay runs")
	at(49.3)
	check(Register.interact(g) == "", "nothing to press where the table will be")
	st = await mount()
	for key in ["supper", "supper_arm", "supper_wrong"]:
		g._state().erase(key)
	st = await load_it()
	check(st.supper == "" and st.supper_arm == "" and int(st.supper_wrong) == 0, "an old save sits down like anybody else")

	# Every way through the garden is still a way through it.
	at(49.0, 2.1)
	for to: Vector3 in [Vector3(-2.5, 0, 49.3), Vector3(-2.5, 0, 51.3), Vector3(-1.4, 0, 53.5), Vector3(0, 0, 55.6),
			Vector3(0, 0, 47), Vector3(-1.2, 0, 44.6), Vector3(0, 0, 41), Vector3(2.1, 0, 49)]:
		walk(to)

	# Prompts that were here first still answer.
	g.player.global_position = Vector3(-2.8, 12.07, 44.2)
	check(Register.interact(g).contains("NIGHT ROLL"), "the Night Roll")
	g.player.global_position = Vector3(-2.18, 12.07, 47.05)
	check(Register.interact(g).contains("HEAR WHAT SERAPHINA"), "Seraphina's own question")
	g.player.global_position = Vector3(2.1, 12.07, 49)
	check(Register.interact(g).contains("MAIL STAIRS"), "the mail stairs")
	g.player.global_position = Vector3(0, 12.07, 56)
	check(Register.interact(g).contains("ORCHARD"), "the Orchard door")

	# They say what the arm is for. The lever does nothing for an empty drum.
	at(49.3, -.6)
	tick(12.)
	check(said.size() == 2 and said[1].contains("It'll do what you show it"), "the cook explains: %s" % str(said))
	at(Supper.LEVER_Z)
	check(Register.interact(g) == "", "no lever yet")

	# Shown all three, it serves nobody.
	at(Supper.STATIONS.f)
	for i in 40:
		Register.interact(g, true)
		tick(.1)
	check(st.supper_arm == "f", "hammering E shows it once: '%s'" % st.supper_arm)
	teach("is")
	check(st.supper_arm == "fis" and rt().flags.s.rotation.z == 0.0, "three flags up")
	said.clear()
	pull()
	check(st.supper == "wrong" and int(st.supper_wrong) == 1 and Register.interact(g) == "", "running")
	tick(8.6)
	check(rt().count == 3 and rt().tally.text.contains("3") and not rt().bowls[0].broth.visible, "three served, one empty bowl")
	tick(20.)
	check(said.has("It's empty. Look.") and rt().count == 0 and st.supper_arm == "fis", "struck off, the drum still knows all three: %s" % str(said))
	check(entries() == 0, "nothing for the journal yet")

	# Again, and somebody asks for the last stroke. A reload keeps the drum.
	said.clear()
	pull()
	tick(26.)
	check(said.has("Can I not do the last bit myself? I've got hands."), "a hint from the queue")
	check(Save.write_save(g, false), "saved")
	var disk: Dictionary = Save.read_save(false).level_states.ch6_register
	check(disk.supper == "wrong" and disk.supper_arm == "fis" and int(disk.supper_wrong) == 2, "on disk")
	st = await load_it()
	check(rt().flags.f.rotation.z == 0.0 and rt().count == 0 and rt().run == "", "the flags are still up")

	# Leave a stroke out.
	at(Supper.STATIONS.s)
	check(Register.interact(g) == Supper.DROP.s, "the stamp can come out")
	press(Supper.STATIONS.s)
	check(st.supper_arm == "fi" and rt().flags.s.rotation.z < -1.0, "and does")
	pull()
	check(st.supper == "served", "supper is safe from the moment the lever moves")
	tick(3.0)
	check(rt().bowls[0].broth.visible and rt().count == 0, "soup first")
	tick(1.7)
	check(rt().count == 1, "then the stamp")
	tick(14.)
	check(rt().count == 3 and rt().run == "" and rt().bowls[3].broth.visible, "three fed, one over")
	tick(6.)
	g.hp = 12
	at(Supper.BOWL_Z)
	check(Register.interact(g) == "[ E ] EAT YOUR SUPPER", "his")
	for i in 5:
		Register.interact(g, true)
	check(st.supper == "eaten" and g.hp == g.max_hp and not rt().bowls[3].broth.visible, "eaten once, and it does him good")
	tick(1.)
	check(Register.interact(g) == "[ E ] STAMP YOUR OWN SLIP", "his to stamp")
	for i in 5:
		Register.interact(g, true)
		tick(.3)
	check(st.supper == "done" and rt().count == 4 and entries() == 1, "four served")
	tick(3.)
	at(Supper.STATIONS.s)
	check(Register.interact(g) == "", "the table is finished with")

	# Later: four slips, nobody in the queue, nothing said twice.
	st = await load_it()
	at(49.3, -.6)
	tick(12.)
	check(said.is_empty() and not rt().people[0].visible and rt().pile[3].visible and rt().tally.text.contains("4"), "gone back on shift")

	# Leave the stamp out first time, in the other order, and walk off halfway.
	st = await mount({}, true, "caelen")
	teach("if")
	said.clear()
	pull()
	tick(3.)
	check(said.has("No. That's my bit."), "it can be right first time: %s" % str(said))
	st = await load_it()
	check(st.supper == "served" and rt().count == 3 and rt().bowls[3].broth.visible, "a reload halfway: they have eaten")
	at(Supper.BOWL_Z)
	Register.interact(g, true)
	tick(9.)
	check(said.has("You might have left me the crust."), "Ilse is there on this route")
	st = await load_it()
	at(Supper.STATIONS.s)
	check(Register.interact(g) == "[ E ] STAMP YOUR OWN SLIP" and not rt().bowls[3].broth.visible, "eaten, not signed")

	# Half a lesson does no harm and tells you what is missing.
	for half: Array in [["f", "There's nothing on the stamp. It's dry."], ["i", "Lovely. Clean ink all over nothing."]]:
		st = await mount()
		teach(half[0])
		said.clear()
		pull()
		tick(6.)
		check(said.has(half[1]) and st.supper == "" and rt().count == 0 and rt().run == "", "only %s: %s" % [half[0], str(said)])
	# A stamp and nothing else still counts people who have had nothing.
	st = await mount()
	teach("s")
	pull()
	tick(4.)
	check(rt().count == 3 and st.supper == "wrong", "the stamp alone is enough to be wrong")

	g.audio_3d.stop_all()
	for i in 4:
		await process_frame
	g.free()
	await process_frame
	print("REGISTER SUPPER %s: %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(mini(failures, 1))
