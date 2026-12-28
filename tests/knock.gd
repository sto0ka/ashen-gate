extends SceneTree

## The free knock: material, pattern, who answers, who hears it, and that it
## never blocks, repeats a page or talks over anybody.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Knock = preload("res://scripts/depth/knock.gd")
const Count = preload("res://scripts/chapters/glass_count.gd")
const L = preload("res://scripts/level_builder.gd")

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


func mount(id: String, over := {}) -> Dictionary:
	g._init_level_states()
	g.story_flags.clear()
	g.journal_entries.clear()
	var st := Registry.default_state(id)
	st.merge(over, true)
	g.level_states[id] = st
	g.hp = g.max_hp
	g._load_chapter(id, true, false)
	for i in 2:
		await physics_frame
	quiet()
	return g._state()


func quiet() -> void:
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 0.0
	g.narrative.set_gameplay_hud_visible(true)


## Stands at `from`, looks at `target` and knocks with these gaps.
func knock(from: Vector3, target: Vector3, gaps := []) -> bool:
	g.player.global_position = from
	g.player.rotation = Vector3.ZERO
	g.head.rotation = Vector3.ZERO
	g.camera.look_at(target)
	Knock._rt(g).time += 2.0
	var ok := key()
	for gap: float in gaps:
		Knock.step(g, gap)
		ok = key() and ok
	g.camera.rotation = Vector3.ZERO
	return ok


func key() -> bool:
	return Knock.press(g)


## Lets the answer come. Returns every sign and line that did.
func answer(seconds := 8.0) -> String:
	var out := ""
	for i in roundi(seconds / .05):
		g.labels.message.text = ""
		Knock.step(g, .05)
		g.narrative.tick(.05)
		if g.labels.message.text != "":
			out += g.labels.message.text + "\n"
		var line := str(g.narrative.get_active_line().get("line", ""))
		if line != "" and not out.contains(line):
			out += line + "\n"
	return out


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	TestAudio.install(g)
	patterns()
	await reach()
	await doors()
	g.audio_3d.stop_all()
	g.queue_free()
	await process_frame
	print("KNOCK %s: %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(int(failures > 0))


func patterns() -> void:
	check(Knock.read([0.0, .7, .95, 1.6]) == Knock.FAMILY, "once, twice, once")
	check(Knock.read([0.0, .5, .75, 1.2]) == Knock.FAMILY, "the same, quicker")
	check(Knock.read([0.0, .3, .6, .9]) == "4", "four even knocks are only four")
	check(Knock.read([0.0, .3]) == "2" and Knock.read([0.0]) == "1", "counts")


func reach() -> void:
	var st := await mount("ch8_reach")
	var spot: Dictionary = Knock.SPOTS.filter(func(s): return s.id == "low_door")[0]
	var stand: Vector3 = spot.at + Vector3(0, -.54, 1.3)
	# There is room to walk up to it, and round it.
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = .4
	body.height = 1.7
	q.shape = body
	q.collision_mask = L.LAYER_WORLD
	for off in [Vector3(0, .95, 1.3), Vector3(0, .95, 3), Vector3(-4.2, .95, -1), Vector3(4.2, .95, -1), Vector3(0, .95, -5.6)]:
		q.transform = Transform3D(Basis(), Vector3(spot.at.x, 0, spot.at.z) + off)
		check(space.intersect_shape(q, 1).is_empty(), "clear ground at %s" % off)
	g.noise_events.clear()
	check(knock(stand, spot.at), "the low door can be knocked on")
	check(g.noise_events.size() == 1 and g.noise_events[0].radius < 24.0, "and it can be heard")
	check(answer() == "", "one knock: nothing")
	check(knock(stand, spot.at, [.3, .3, .3]), "four even")
	check(answer() == "", "four even knocks: nothing")
	knock(stand, spot.at, [.7, .25, .7])
	var said := answer(3.5)
	check(said == "", "a long wait: " + said)
	said = answer(5.0)
	check("LOW DOWN" in said, "then the same knock back: " + said)
	check(g.journal_entries.filter(func(e): return e.id == "knock_low_door").size() == 1, "one page")
	knock(stand, spot.at, [.7, .25, .7])
	check("LOW DOWN" in answer(9.0), "it still answers")
	# A knock on top of the answer does not lose the page about it.
	st.knocks.erase("low_door")
	g.story_flags.erase("knock_low_door")
	g.journal_entries.clear()
	knock(stand, spot.at, [.7, .25, .7])
	answer(5.0)
	Knock.step(g, .05)
	knock(stand, spot.at)
	answer(4.0)
	check(g.journal_entries.any(func(e): return e.id == "knock_low_door"), "the page still comes")
	check(g.journal_entries.filter(func(e): return e.id == "knock_low_door").size() == 1, "still one page")
	check(JSON.parse_string(JSON.stringify(st)) != null and "low_door" in st.knocks, "saved")
	# Knocking again before the answer starts over.
	knock(stand, spot.at, [.7, .25, .7])
	answer(1.5)
	knock(stand, spot.at)
	check(answer() == "", "an interrupted answer does not arrive late")
	# Empty air, a dead man and a covered hand.
	g.player.global_position = stand + Vector3(0, 0, 12)
	g.camera.look_at(g.camera.global_position + Vector3(0, .6, 1))
	check(not key(), "nothing to knock on")
	g.camera.rotation = Vector3.ZERO
	g.hp = 0
	check(not knock(stand, spot.at), "the dead do not knock")
	g.hp = g.max_hp
	g.grasp.charge = Node3D.new()
	check(not knock(stand, spot.at), "nor does a hand holding a caught spell")
	g.grasp.charge.free()
	g.grasp.charge = null
	# The real key, held down, is one knock.
	g.camera.rotation = Vector3.ZERO
	g.player.global_position = stand
	g.player.rotation = Vector3.ZERO
	g.pitch = -.45
	g.head.rotation.x = -.45
	Knock._rt(g).time += 3.0
	for echo in [false, true, true]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_K
		ev.pressed = true
		ev.echo = echo
		g._input(ev)
	check((Knock._rt(g).taps as Array).size() == 1, "a held key is one knock: %s" % [Knock._rt(g).taps])


func doors() -> void:
	await mount("ch3_kiln")
	knock(Vector3(-6.4, 6.06, 21.5), Vector3(-8.2, 7.0, 21.5), [.3])
	var said := answer(2.4)
	check(said == "", "the vessel takes its time: " + said)
	check("VESSEL   •  •" in answer(4.0), "then gives back the same count")

	await mount("ch4_hollow")
	knock(Vector3(-48.5, .06, 12.6), Vector3(-48.5, .5, 14.4))
	said = answer()
	check("SCRATCHES" in said and "Mrrp" in said, "the crate in bond: " + said)
	knock(Vector3(-48.5, .06, 12.6), Vector3(-48.5, .5, 14.4))
	check(not "Mrrp" in answer(), "a cat only says it once")

	var st := await mount("ch9_glass")
	var door: Vector3 = Count.door(2)
	knock(door + Vector3(0, .06, 1.5), door + Vector3(0, 1.3, 0))
	said = answer()
	check(Knock.WINTER.any(func(l): return l in said), "somebody is in: " + said)
	# The yard of held doors: only the last one has anybody behind it.
	var last: Vector3 = Knock.SPOTS.filter(func(s): return s.id == "held")[0].at
	check(knock(last + Vector3(0, -1.24, 1.5), last), "the last held door can be knocked on")
	said = answer()
	check(Knock.HELD.any(func(l): return l in said), "somebody moved in behind it: " + said)
	check(knock(Vector3(46.2, .06, -41), Vector3(43.85, 1.3, -41)), "the others are doors too")
	check(answer(3.0) == "", "with nobody behind them")
	st.winter_sheet = "marked"
	knock(door + Vector3(0, .06, 1.5), door + Vector3(0, 1.3, 0))
	said = answer()
	check(Knock.WINTER_COUNTED.any(func(l): return l in said), "and remembers being counted: " + said)
	st.winter_sheet = "blank"
	knock(door + Vector3(0, .06, 1.5), door + Vector3(0, 1.3, 0))
	said = answer()
	check(Knock.WINTER_BLANK.any(func(l): return l in said), "a blank sheet counted nobody: " + said)
	st.winter_sheet = "marked"
	# Never over somebody who has something to say, but it does come afterwards.
	g.narrative.say("HALLOWAY", "Six doors, please.", 4.0)
	knock(door + Vector3(0, .06, 1.5), door + Vector3(0, 1.3, 0))
	said = answer(3.0)
	check(not Knock.WINTER_COUNTED.any(func(l): return l in said), "not over somebody else: " + said)
	said = answer(6.0)
	check(Knock.WINTER_COUNTED.any(func(l): return l in said), "but after them: " + said)
	quiet()
	# Nobody calls after him once he has walked off.
	g.narrative.say("HALLOWAY", "Six doors, please.", 4.0)
	knock(door + Vector3(0, .06, 1.5), door + Vector3(0, 1.3, 0))
	g.player.global_position += Vector3(0, 0, 14)
	said = answer(10.0)
	check(not Knock.WINTER_COUNTED.any(func(l): return l in said), "not to an empty street: " + said)

	await mount("ch12_house", {"yesterday": true})
	knock(Vector3(0, .06, -36.4), Vector3(0, 1.4, -38))
	said = answer()
	check("always open" in said, "the master: " + said)
	await mount("ch12_house")
	knock(Vector3(0, .06, -36.4), Vector3(0, 1.4, -38))
	check(answer() == "", "nobody after the fire")
	await mount("ch12_house", {"yesterday": true, "house_choice": "burn", "house_done": true})
	knock(Vector3(0, .06, -36.4), Vector3(0, 1.4, -38))
	check(answer() == "", "nor once the evening is given up")

	await mount("ch13_iron")
	knock(Vector3(-3.45, .06, 25.3), Vector3(-3.45, 1.25, 27))
	check("Occupied" in answer(), "the locker")

	for verdict in ["", "seal"]:
		st = await mount("ch15_watch", {"verdict_choice": verdict, "verdict_done": verdict != ""})
		for z in [4.5, -3.5]:
			var to := Vector3(-35.68, 1.13, z)
			knock(to + Vector3(0, -1.07, -1.4 * signf(z)), to)
			said = answer()
			var lines: Array = Knock.WARD_FREE if verdict == "seal" else Knock.WARD
			check(lines.any(func(l): return l in said), "ward door at z %.1f, '%s': %s" % [z, verdict, said])

	await mount("ch11_cathedral", {"descent": 1.0})
	var found := false
	for hit in g.level_root.find_children("house_n1*", "StaticBody3D", true, false) + g.level_root.find_children("house_s1*", "StaticBody3D", true, false):
		var side := 1.0 if str(hit.name).begins_with("house_n") else -1.0
		var face: Vector3 = hit.global_position + Vector3(0, -1.25, 3.2 * side)
		knock(face + Vector3(0, -1.1, 1.4 * side), face, [.3, .3])
		said = answer()
		found = true
		check("THROUGH WATER   •  •  •" in said, "%s answers: %s" % [hit.name, said])
	check(found, "Merrow's houses are there")
