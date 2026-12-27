extends "res://tests/cathedral.gd"

const Isle = preload("res://scripts/chapters/chapter_18_isle.gd")
const V = preload("res://scripts/chapters/isle_village.gd")
const S = preload("res://scripts/chapters/isle_fourth.gd")
const Story = preload("res://scripts/chapters/isle_story.gd")
const Knock = preload("res://scripts/depth/knock.gd")
const Book = preload("res://scripts/ending.gd")


func pages() -> Array:
	return Book.book(game).filter(func(row): return row.who == "fishwife")


func restore(stage: String) -> Dictionary:
	check(Save.write_save(game), "save " + stage)
	var save := Save.read_save(false)
	game._restore_game(save, "")
	await physics_frame
	var st: Dictionary = game._state()
	check(st.fourth == stage, "restored " + stage)
	var rt := V.runtime(game)
	check(rt.crew[0].node.visible != st.village_crew, "crew rebuilt " + stage)
	check(rt.hand.position == (S.PIER if st.village_crew else S.where(st.fourth_pull)), "pose " + stage)
	return st


func at(pos: Vector3) -> void:
	game.player.position = pos + .08 * Vector3.UP
	game.player.velocity = Vector3.ZERO


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.level_states.ch5_orchard.heart_choice = "caelen"
	game.story_flags.append("hesk_home")
	game._load_chapter("ch18_isle", true, false)
	await physics_frame
	at(Vector3(-12, 0, 30))
	game._capture_chapter_entry()
	var old := Save.serialize_game(game)
	for k in old.level_states.ch18_isle.keys():
		if k.begins_with("fourth"):
			old.level_states.ch18_isle.erase(k)
	await _walk(V.ELDER)
	check("ELDER" in Isle.interact(game), "elder still reachable")
	await _walk(Vector3(-25, 0, 32.2))
	check("SKIFF" in Isle.interact(game), "found by looking")
	game._use()
	game._use()
	check(game._state().fourth == "met" and pages().is_empty(), "double use cannot decide")
	var st: Dictionary = await restore("met")
	at(Vector3(-23, 0, 32))
	await _walk(Vector3(-23, 0, 39.6))
	await _walk(Vector3(-24.5, 0, 39.6))
	st.gust = .1
	check("WAIT" in Isle.interact(game, true) and st.fourth == "met", "no wind")
	st.gust = .7
	game._use()
	V.step(game, st, .1)
	check(st.fourth == "haul" and V.runtime(game).sail.scale.y > 1, "blind raised")
	for g in V._guards(game):
		if g.get_meta("id") == "village_guard_d":
			check(g.get_meta("dormant"), "cage watch screened")
	st = await restore("haul")
	game.hp = 0
	for i in 22:
		V.step(game, st, .1)
	check(not st.village_crew, "no rescue after death")
	game.hp = 100
	for i in 28:
		Isle.step(game, st, .1)
	check(not st.village_crew and V.runtime(game).hand.position.distance_to(S.HOOK) < 1, "she runs there first")
	for i in 23:
		Isle.step(game, st, .1)
	check(st.village_crew and not st.village_done and st.fourth == "help", "she freed them before the blade")
	check(not game.level_root.get_meta(Story.META_KEY).knots[0].visible, "no knots")
	check(not V.runtime(game).cage_gate.visible and pages().size() == 1, "gate and book")
	at(V.ELDER)
	Isle.step(game, st, .1)
	at(Story.KEEPER)
	Isle.step(game, st, .1)
	check(st.fourth_keeper and st.fourth_elder, "both have heard")
	check("Pip" not in Story._keeper_text(game, st) and "hang on" not in Story._keeper_text(game, st), "private and home")
	st = await restore("help")
	check(st.fourth_keeper and st.fourth_elder and pages().size() == 1, "credit survives")
	game._restart_chapter()
	await physics_frame
	check(game._state().fourth == "" and pages().is_empty(), "entry rollback")
	game.level_states.ch5_orchard.heart_choice = "ilse"
	at(Vector3(-25, 0, 32.4))
	game.camera.global_position = game.player.position + Vector3.UP * 1.55
	game.camera.look_at(S.SKIFF + Vector3.UP * .74)
	check(Knock.press(game), "ray hits skiff")
	Knock.step(game, 1.1)
	st = game._state()
	check(st.fourth == "met", "free knock")
	game.narrative.clear_dialogue()
	st.gust = .1
	check("LEAVE" in Isle.interact(game, true), "solo offered")
	st = await restore("solo")
	for i in 20:
		Isle.step(game, st, .1)
	check(not st.village_crew, "waits for gale")
	for i in 110:
		Isle.step(game, st, .1)
	check(st.fourth == "alone" and st.village_crew, "solo rescue")
	st = await restore("alone")
	check(pages().size() == 1 and "alone" in pages()[0].line, "solo page")
	game._restore_game(old, "")
	await physics_frame
	st = game._state()
	at(V.CAGE + Vector3.FORWARD)
	game._use()
	check(st.village_crew and st.fourth == "" and pages().is_empty(), "old save walked past")
	st = await restore("")
	at(S.PIER + Vector3.LEFT)
	check("HOOK" in Isle.interact(game, true), "late meeting")
	check(Isle.interact(game, true) == "" and pages().size() == 1, "one opinion")
	st = await restore("first")
	check(st.fourth_pier and pages().size() == 1, "late page")
	game._restore_game(old, "")
	await physics_frame
	at(S.SKIFF + Vector3.FORWARD * 1.8)
	game._use()
	game.narrative.clear_dialogue()
	game._use()
	at(V.CAGE + Vector3.FORWARD)
	game._use()
	st = game._state()
	for i in 130:
		V.step(game, st, .1)
	check(st.fourth == "first" and game.story_flags.count("village_crew") == 1, "manual release wins race")
	print("Fourth sailor failures ", failures)
	quit(1 if failures else 0)
