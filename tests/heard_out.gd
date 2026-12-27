extends SceneTree

## Chapters IV and V for somebody who presses E as soon as a prompt appears.
## Nothing that cannot be undone opens before its price has been said aloud, and
## no way out opens on top of the answer.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Hollow = preload("res://scripts/chapters/chapter_4_hollow.gd")
const Lock = preload("res://scripts/chapters/hollow_lockyard.gd")
const Orchard = preload("res://scripts/chapters/chapter_5_orchard.gd")
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
const Hospital = preload("res://scripts/chapters/orchard_hospital.gd")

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
	for i in 3:
		await physics_frame
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 0.0
	return g._state()


func listen(seconds: float) -> void:
	for i in roundi(seconds / .1):
		g.narrative.tick(.1)


func prompt() -> String:
	g._update_prompt()
	return str(g.labels.prompt.text)


func at(p: Vector3) -> String:
	g.player.global_position = p + Vector3.UP * .06
	return prompt()


func press(p: Vector3, word: String) -> void:
	var text := at(p)
	check(word in text, "%s: got '%s'" % [word, text])
	g._use()


func has_page(title: String) -> bool:
	return g.journal_entries.any(func(e: Dictionary) -> bool: return e.title == title)


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	TestAudio.install(g)
	await lockyard()
	await theatre()
	for choice in ["caelen", "ilse"]:
		await heart(choice)
	g.audio_3d.stop_all()
	g.queue_free()
	await process_frame
	print("HEARD OUT %s: %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(int(failures > 0))


func lockyard() -> void:
	var st := await mount("ch4_hollow", {"customs_done": true, "customs_route": true, "shipyard_done": true,
		"lk_bench": true, "lk_drum": true, "lk_tumblers": 3})
	for e in g.enemies.duplicate():
		g._damage_enemy(e, 9999, false)
	press(Lock.KEY_BED, "LAY YOUR HAND")
	check(not "UNDONE" in at(Lock.BARGE_LINE) and not "UNDONE" in at(Lock.MARK_PLATE), "neither price is taken while he talks")
	check("LISTEN" in Lock.active_guide(g, st).text, "the objective says listen")
	listen(19.0)
	check("CHOOSE" in Lock.active_guide(g, st).text, "then choose: " + Lock.active_guide(g, st).text)
	check("UNDONE" in at(Lock.BARGE_LINE), "the barge line opens")
	press(Lock.MARK_PLATE, "UNDONE")
	listen(30.0)
	press(Lock.ORCHARD_DOOR, "KNOCK ON THE ORCHARD DOOR")
	check(not "ENTER" in prompt(), "nobody walks through her answer: " + prompt())
	g._use()
	check(not g.story_director.is_transitioning(), "pressing on does not cut it either")
	listen(6.0)
	check("ENTER THE ORCHARD" in prompt(), "then the door")

	# The third docket opens the cage, so the objective stays in the Customs House.
	st = await mount("ch4_hollow", {"customs_done": true})
	g.player.global_position = Vector3(-44.8, .06, -3.5)
	check(not "EAST" in Hollow.guide(g, st).text, "not sixty metres the other way: " + str(Hollow.guide(g, st)))
	g.player.global_position = Vector3(0, .06, 0)
	check("EAST" in Hollow.guide(g, st).text, "east from the landing")


func theatre() -> void:
	var st := await mount("ch5_orchard", {"hosp_met": true, "hosp_open": true})
	for i in 3:
		g.narrative.say("ILSE", "An older remark %d." % i, 4.0)
	listen(.5)
	var room: Dictionary = g.level_root.get_meta(Hospital.META)
	g.player.global_position = Vector3(-49.5, .06, 0)
	Hospital._witness(g, st, room, g.player.global_position)
	check("cut the grafts" in str(g.narrative.get_active_line().get("line", "")), "the price is said as he walks in")
	listen(11.5)
	check("choose for them" in str(g.narrative.get_active_line().get("line", "")), "both halves of it")
	press(Hospital.KNIFE, "CUT EVERY GRAFT")
	press(Hospital.KNIFE, "CONFIRM")
	check(st.graft_choice == "free", "cut")
	listen(.1)
	check("hush now" in str(g.narrative.get_active_line().get("line", "")), "the answer comes at once: " + str(g.narrative.get_active_line()))
	check(not g.narrative.is_group_live(Hospital.THEATRE_TALK), "no more about a settled choice")


func heart(choice: String) -> void:
	var st := await mount("ch5_orchard", {"mill_done": true, "hospital_done": true, "open_roots": true,
		"graft_choice": "keep", "heart_met": true, "heart_woken": true, "heart_knots": 3, "heart_echo": "heard"})
	g.story_flags.append("heart_ilse")
	for e in g.enemies.duplicate():
		g._damage_enemy(e, 9999, false)
	var mark: Vector3 = Heart.CAELEN_ROOT if choice == "caelen" else Heart.ILSE_PLACE
	var tag := choice + ": "
	press(Heart.HEART, "EAR TO THE HEART")
	check(not "UNDONE" in at(mark), tag + "no choice during the offer")
	check("LISTEN" in Heart.active_guide(g, st).text, tag + "listen first")
	# The season keeps turning, but an open heart has stopped hunting.
	var hp: float = g.hp
	for i in 60:
		g.player.global_position = Vector3(.1 * (i % 2), .06, -42)
		g.hurt_cooldown = 0.0
		Heart.step(g, st, .05, "chorus")
	check(g.hp == hp, tag + "nobody is hurt while listening")
	check(not "STAND STILL" in Heart.active_guide(g, st).text, tag + "nor told to freeze")
	listen(33.0)
	check(not g.narrative.is_busy() and "CHOOSE" in Heart.active_guide(g, st).text, tag + "then choose: %s %s" % [Heart.active_guide(g, st), g.narrative.get_active_line()])
	press(mark, "UNDONE")
	check(st.heart_choice == choice, tag + "chosen")
	check(has_page("THE VOICE OF THE ORCHARD"), tag + "the outcome is in the journal")
	check("LISTEN" in Heart.active_guide(g, st).text and not "LISTEN UP" in at(Heart.ROOT_STAIR), tag + "the stair waits")
	listen(32.0)
	press(Heart.ROOT_STAIR, "LISTEN UP")
	check(not Orchard.can_climb(g, st) and not "CLIMB" in prompt(), tag + "and lets Seraphina finish")
	listen(6.0)
	check(Orchard.can_climb(g, st) and "CLIMB TO THE REGISTER" in prompt(), tag + "then up")
