extends SceneTree

## Two Watchmen and a penny, outside the Curfew Arsenal in Chapter XV.
const Bet = preload("res://scripts/chapters/watch_bet.gd")
const City = preload("res://scripts/chapters/chapter_15_watch.gd")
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


func mount(core := "blind", over := {}) -> Dictionary:
	g.level_states.ch14_flesh.merge({"core_choice": core, "core_done": core != ""}, true)
	var st := Registry.default_state("ch15_watch")
	st.merge({"crossed": true, "verdict_arrived": true}, true)
	st.merge(over, true)
	g.level_states.ch15_watch = st
	g.journal_entries.clear()
	g.story_flags.clear()
	g.hp = g.max_hp
	g._load_chapter("ch15_watch", true, false)
	await settle()
	return g._state()


func settle() -> void:
	await physics_frame
	await physics_frame
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 0.
	said.clear()


func rt() -> Dictionary:
	return g.level_root.get_meta(Bet.META)


func at(p: Vector3) -> void:
	g.player.global_position = Vector3(p.x, .07, p.z)
	g.player.velocity = Vector3.ZERO


func tick(seconds: float) -> void:
	for i in roundi(seconds / .1):
		g.narrative.tick(.1)
		City.step(g, g._state(), .1)


func walk(to: Vector3) -> void:
	var p: CharacterBody3D = g.player
	for i in 600:
		var d := Vector3(to.x - p.position.x, 0, to.z - p.position.z)
		if d.length() < .1:
			return
		p.velocity = d.limit_length(.1) * 60 + Vector3.DOWN * .4
		p.move_and_slide()
	check(false, "blocked at %s going to %s" % [p.position, to])


func entries() -> Array:
	return g.journal_entries.filter(func(e: Dictionary) -> bool: return e.id == "watch_bet")


func _run() -> void:
	create_timer(120.).timeout.connect(func() -> void: quit(1))
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await physics_frame
	preload("res://tests/smoke.gd").TestAudio.install(g)
	g.narrative.line_started.connect(func(_id: String) -> void: said.append(str(g.narrative.get_active_line().line)))

	# Walk past, both ways round the board, then to the arsenal: nothing is in the way.
	var st := await mount()
	at(Vector3(0, 0, 4))
	for to: Vector3 in [Vector3(0, 0, -6), Vector3(3.2, 0, -9), Vector3(9.4, 0, -9.6), Vector3(9.4, 0, -4.6), Vector3(9.4, 0, -2), Vector3(13, 0, 0),
			Vector3(9.4, 0, 0), Vector3(7, 0, -2.6), Vector3(4.4, 0, -4.4), Vector3(0, 0, -13)]:
		walk(to)

	# Listen from the street, wander off, come back, hear it from the top.
	at(Vector3(2.6, 0, -4))
	check(City.interact(g) == "", "no prompt from the street")
	tick(6.)
	check(said.has("Shorter.") and st.bet == "", "they start without being asked")
	at(Vector3(0, 0, 9))
	tick(.3)
	check(not g.narrative.is_group_live(Bet.GROUP) and st.bet == "", "out of earshot, they are out of earshot")
	said.clear()
	at(Vector3(2.6, 0, -4))
	tick(30.)
	check(said.size() == 7 and said[-1].contains("Stand under the mark") and st.bet == "heard", "the whole argument: %s" % str(said))
	tick(10.)
	check(said.size() == 7, "once")
	at(Bet.STAND)
	check(City.interact(g) == "[ E ] STAND UNDER THE MARK" and not rt().his.visible, "the favour")
	said.clear()
	for i in 60:
		City.interact(g, true)
		tick(.1)
	check(st.bet == "settled" and rt().his.visible and entries().size() == 1 and City.interact(g) == "", "one mark, one entry, however hard E is hit")
	tick(30.)
	check(said.has("Penny.") and said.has("It's the nose. Nobody's got a nose like that.") and said.has("Cook bled it once for his bath. Sat down like my dad after supper."), "paid, and a tip")

	# The tip is true: the boiler is by the north wall and it does stop the armour.
	check(City.PARTS.arsenal.BOILER.z < City.PARTS.arsenal.Z_MIN + 6, "north wall")
	at(City.PARTS.arsenal.BOILER_USE)
	g.player.global_position.y = City.PARTS.arsenal.BOILER_USE.y
	City.interact(g, true)
	check(st.arsenal_boiler, "and the valve is there")

	g._restore_game(JSON.parse_string(JSON.stringify(Save.serialize_game(g))), "")
	await settle()
	at(Bet.STAND)
	tick(5.)
	check(g._state().bet == "settled" and rt().his.visible and said.is_empty() and entries().size() == 1, "kept in a save, nothing said twice")

	# What they say about the arsenal is never out of date.
	for over: Dictionary in [{"arsenal_boiler": true}, {"arsenal_done": true}]:
		over.bet = "heard"
		await mount("blind", over)
		at(Bet.STAND)
		City.interact(g, true)
		tick(30.)
		check(said.any(func(l: String) -> bool: return l.contains("Bath night" if over.has("arsenal_boiler") else "lost the command seal")) \
			and not said.any(func(l: String) -> bool: return l.begins_with("Mind the big")), "up to date: %s" % str(over))

	# Nobody has seen his face on the other route.
	await mount("key", {"bet": "heard"})
	at(Bet.STAND)
	City.interact(g, true)
	tick(30.)
	check(said.has("It's the face. There isn't one.") and not said.any(func(l: String) -> bool: return l.contains("nose")), "no face to know")
	check(not entries()[0].body.contains("face"), "nor in the journal")

	# After the Tribunal, and in a save from before this existed.
	await mount("blind", {"bet": "settled", "verdict_done": true, "verdict_choice": "witness"})
	at(Bet.STAND)
	tick(3.)
	check(rt().people.all(func(b: Node3D) -> bool: return not b.visible) and rt().his.visible and said.is_empty(), "gone, the marks stay")
	st = await mount()
	var old: Dictionary = JSON.parse_string(JSON.stringify(Save.serialize_game(g)))
	old.level_states.ch15_watch.erase("bet")
	g._restore_game(old, "")
	await settle()
	check(g._state().bet == "" and rt().people.all(func(b: Node3D) -> bool: return b.visible), "old save")

	# They don't talk over anybody else or through a fight.
	at(Vector3(2.6, 0, -4))
	g.narrative.say("A WATCH CRIER", "Curfew by the bell!", 2.)
	tick(1.)
	check(not g.narrative.is_group_live(Bet.GROUP), "they wait their turn")
	print("watch bet: ", checks, " checks, ", failures, " failures")
	g.audio_3d.stop_all()
	g.queue_free()
	await process_frame
	quit(int(failures > 0))
