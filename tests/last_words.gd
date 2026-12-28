extends SceneTree
## Somebody says something when it matters, and is allowed to finish: the ways out of I
## and IV wait, the great endings are spoken, and advice knows what has been done.
const Smoke = preload("res://tests/smoke.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Oath = preload("res://scripts/chapters/briar_oath.gd")
const Isle = preload("res://scripts/chapters/isle_story.gd")
const Village = preload("res://scripts/chapters/isle_village.gd")
const Count = preload("res://scripts/chapters/glass_count.gd")
const Lockyard = preload("res://scripts/chapters/hollow_lockyard.gd")
var game
var failures := 0
var heard: Array[String] = []


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	create_timer(100).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _mount(id: String, over := {}, flags: Array = [], voiceless := false) -> Dictionary:
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.story_flags.append_array(flags)
	game.level_states[id].merge(over, true)
	if voiceless:
		game.level_states.ch5_orchard.heart_choice = "caelen"
	game._load_chapter(id, true, false)
	for i in 3:
		await physics_frame
	game.narrative.clear_chapter()
	game.narrative.chapter_timer = 0.0
	return game._state()


## Everything waiting to be said, in order.
func _said(seconds := 12.0) -> String:
	var all := PackedStringArray()
	for i in roundi(seconds / .1):
		game.narrative.tick(.1)
		var now := str(game.narrative.sub_text_lbl.text) if game.narrative.is_speaking() else ""
		if now and (all.is_empty() or all[-1] != now):
			all.append(now)
	return " | ".join(all).replace("’", "'")


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	Smoke.TestAudio.install(game)
	game.set_physics_process(false)
	await process_frame
	for way: Array in [["ch1_court", {"gate_open": true}, [], "court_to_tower"], ["ch4_hollow", {}, ["orchard_knock"], "enter_orchard"]]:
		await _mount(way[0], way[1], way[2])
		check(not game.story_director.must_wait(way[3]), way[0] + ": the way is free in silence")
		game.narrative.say("SERAPHINA", "He'll have heard you coming for a mile.", 4.0)
		game.narrative.tick(.1)
		check(game.story_director.must_wait(way[3]) and not game.story_director.request_transition(way[3]), way[0] + ": nobody walks out on a sentence")
	game.player.position = Lockyard.ORCHARD_DOOR + Vector3(0, .1, 1)
	game._update_prompt()
	check(game.labels.prompt.text.contains("SOMEONE IS ANSWERING"), "the orchard door says why: " + game.labels.prompt.text)

	await _mount("ch2_tower")
	var beats: Array = game.story_director._specs["ch2_tower/belfry_shaft"].beats
	var page := -1.0
	var opens := -1.0
	for beat: Dictionary in beats:
		if beat.id == "tower_confession":
			page = beat.at
		elif beat.id == "release_bell":
			opens = beat.at
	check(page > 25.8 and page < opens, "his confession is written down before the floor goes (%.1f, %.1f)" % [page, opens])

	await _mount("ch9_glass", {"winter_knocks": 1})
	game.narrative.play_sequence([{"speaker": "HALLOWAY", "line": "Three of us. Put down three.", "duration": 5.0}], "winter_door")
	game.narrative.tick(.1)
	game.level_root.get_meta(Count.META).last = 0
	game.player.position = Vector3(0, .1, 30)
	Count.step(game, game._state(), .1, "")
	check(game.narrative.is_group_live("winter_door"), "a neighbour finishes when he has moved on")

	var st := await _mount("ch10_breach")
	Breach._complete(game, st, "THE BREACH IS HELD!")
	check(_said().contains("isn't one of mine"), "somebody speaks when the Breach is held")
	for voiceless: bool in [false, true]:
		for choice: String in ["wear", "plant"]:
			st = await _mount("ch17_briars", {"duel_done": true}, [], voiceless)
			Oath._choose(game, st, Oath._rt(game), choice)
			var line := _said()
			check(not line.is_empty() and line.contains("He's") == voiceless, "the crown, %s: %s" % [choice, line])
	for choice: String in ["mend", "share"]:
		st = await _mount("ch18_isle", {"witness_done": true, "village_done": true, "forge_done": true})
		Isle._choose(game, st, Isle._rt(game), choice)
		check(_said().contains("One hand" if choice == "mend" else "meant to fight alone"), "the Last Witness answers: " + choice)
	for told: Array in [[{}, "cut the bell rope"], [{"village_rope": true}, "heard the bell rope drop"], [{"village_rope": true, "village_crew": true}, "The crew's out"]]:
		st = await _mount("ch18_isle", told[0])
		Village._read_elder(game, st, {})
		var line := _said(14.0)
		check(line.contains(told[1]), "the elder knows: " + line)
	print("LAST WORDS PASS" if failures == 0 else "LAST WORDS FAILED: %d" % failures)
	game.queue_free()
	await process_frame
	quit(mini(failures, 1))
