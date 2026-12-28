extends SceneTree

## The joins between chapters: the last words are heard, the first goal is the
## one that was written, and nothing is lost on the way through.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
const Expedition = preload("res://scripts/chapters/chapter_16_expedition.gd")
const Reach = preload("res://scripts/chapters/chapter_8_reach.gd")
const Bonaval = preload("res://scripts/chapters/bonaval.gd")
const Nav = preload("res://scripts/navigation.gd")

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


func mount(id: String, over := {}, others := {}) -> Dictionary:
	g._init_level_states()
	g.story_flags.clear()
	g.journal_entries.clear()
	for other: String in others:
		g.level_states[other] = Registry.default_state(other)
		g.level_states[other].merge(others[other], true)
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


func _pages() -> String:
	var all := ""
	for entry: Dictionary in g.journal_entries:
		all += str(entry.body) + "\n"
	return all


func _run() -> void:
	create_timer(80.0).timeout.connect(func() -> void: quit(1))
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	TestAudio.install(g)
	paused = false
	g.pause_menu.hide()
	await _camp_log()
	await _threshold()
	await _abbey_guide()
	await _name_iron()
	await _card_keeps_message()
	await _lift_line()
	print("CHAPTER DOORS %s: %d checks, %d failed" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(1 if failures else 0)


func _camp_log() -> void:
	var st := await mount("ch16_expedition")
	check("second column's camp" in _pages(), "the camp belongs to the column on the post")
	for i in 40:
		await physics_frame
	check(st.get("survey") is Dictionary and not st.survey.is_empty(), "the ground is being drawn")
	check("SECOND COLUMN" in Expedition.guide(g, st).text, "the log is the first goal")
	var before: int = st.survey.size()
	g.player.position = Expedition.LOG + Vector3(0, .1, 1.2)
	g._use()
	check("column_log" in g.story_flags, "the log is read")
	check(st.survey is Dictionary and st.survey.size() >= before, "reading keeps the map")
	check("LENS" in Expedition.guide(g, st).text, "then the lens")


func _threshold() -> void:
	var st := await mount("ch3_kiln", {"act_complete": true, "great_gate_open": true, "colossus_dead": true})
	var director = g.story_director
	check(not director.must_wait("kiln_to_quay"), "a quiet gate is open")
	g.player.global_position = Vector3(0, .1, -36)
	for i in 300:
		await physics_frame
		g.narrative.clear_chapter()
		g.player.velocity = Vector3.ZERO
		if director.is_sequence_running(Kiln.SEQ_AFTERWORD):
			break
	check(director.is_sequence_running(Kiln.SEQ_AFTERWORD), "she speaks without being asked")
	g.narrative.clear_chapter()
	check(director.must_wait("kiln_to_quay"), "a breath between two lines holds the gate")
	var waited := 0.0
	while director.is_sequence_running(Kiln.SEQ_AFTERWORD) and waited < 20:
		director.step_physics(.05)
		g.narrative.tick(.05)
		waited += .05
	check(waited < 16, "she is done in %.1f s" % waited)
	for i in 80:
		g.narrative.tick(.1)
	check(not director.must_wait("kiln_to_quay"), "then the gate is free")
	check(st.act_complete, "the chapter stays complete")


func _abbey_guide() -> void:
	var st := await mount("ch2_tower")
	g.player.global_position = Vector3(23, .1, 31)
	check("NAVE" in Nav._tower(g, st).text, "from the abbey room the way is into the nave")
	g.player.global_position = Vector3(-22, 1.3, -5)
	check("FORK" in Nav._tower(g, st).text, "in the west gallery it is the fork")
	g.story_flags.append("fourth_bowl")
	g.player.global_position = Bonaval.FONT + Vector3(0, .1, 1.5)
	Bonaval.interact(g, true)
	check("fourth_told" in g.story_flags and g.narrative.is_speaking(), "the fourth place is spoken of")


func _name_iron() -> void:
	await mount("ch5_orchard", {}, {"ch4_hollow": {"carrying": true}})
	check("name-iron" in _pages(), "the iron is set down in words")
	check(not g.level_states.ch4_hollow.carrying, "and stays on the raft")
	await mount("ch5_orchard")
	check(not "name-iron" in _pages(), "nobody sets down what they did not carry")


func _card_keeps_message() -> void:
	await mount("ch9_glass")
	g.narrative.show_chapter("IX", "THE GLASS PARISH", "")
	g._message("TWO SEALS", 3.0)
	var full: float = g.message_time
	g._physics_process(.5)
	check(is_equal_approx(g.message_time, full), "the message waits under the card")
	g.narrative.chapter_timer = 0.0
	g._physics_process(.5)
	check(g.message_time < full, "and runs once it is gone")


func _lift_line() -> void:
	var st := await mount("ch8_reach", {"station_done": true, "reed_done": true, "station_choice": "open"})
	Reach.finish(g, st)
	check(g.narrative.is_speaking(), "the last page is followed by a word")
	check("NIGHT LIFT" in Reach.guide(g, st).text, "and the lift is next")
