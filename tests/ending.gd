extends SceneTree

## The crossing home: who is in the passage book, that it plays once, can be
## read or skipped, holds the game still, and lets it go again afterwards.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const Ending = preload("res://scripts/ending.gd")
const Isle = preload("res://scripts/chapters/chapter_18_isle.gd")
const Ferry = preload("res://scripts/chapters/isle_ferry.gd")

var g
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func choose(key: String, value: String) -> void:
	var spec: Array = Remembrance.FACTS[key]
	if not g.level_states.has(spec[0]):
		g.level_states[spec[0]] = Registry.default_state(spec[0])
	g.level_states[spec[0]][spec[1]] = value


func key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


func _run() -> void:
	create_timer(100.0, true).timeout.connect(func() -> void: quit(1))
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	TestAudio.install(g)

	# Nothing decided: only the keeper's two pages.
	g.level_states.clear()
	g.story_flags.clear()
	check(Ending.book(g).size() == 2, "an empty road has an empty book")
	# Every single value on its own adds one page with a face that exists.
	var told := ["graft", "line", "crown", "hand", "tide", "house", "verdict", "signal", "briars", "isle", "heart"]
	for fact: String in told:
		for value: String in Remembrance.FACTS[fact][2]:
			g.level_states.clear()
			choose(fact, value)
			var pages := Ending.book(g)
			check(pages.size() == 3, "%s=%s has a page" % [fact, value])
			for p in pages:
				check(p.line.length() < 175, "fits: " + p.line)
				check(p.who.is_empty() or Ending._portrait(p.who) != null, "face of " + p.who)
	# How far the map got up Eda's arm shows, whichever way they went home.
	for value: String in ["road", "walk"]:
		var arms := {}
		for north: Dictionary in [{}, {"palm_line": 1.0, "palm_route": "palm"}, {"palm_line": 0.0, "palm_route": "long"}]:
			g.level_states.clear()
			choose("signal", value)
			g.level_states["ch16_expedition"].merge(north, true)
			var line: String = Ending.book(g)[1].line
			arms[line] = true
			check(line.length() < 175, "fits: " + line)
		check(arms.size() == (2 if value == "road" else 3), "Eda's arm, " + value)
	# Two ways of deciding never read the same.
	var seen := {}
	for fact: String in told:
		for value: String in Remembrance.FACTS[fact][2]:
			g.level_states.clear()
			choose(fact, value)
			var line: String = Ending.book(g)[1].line
			check(not seen.has(line) or value == "all_archive", "%s=%s reads like another" % [fact, value])
			seen[line] = true
	# A name kept at home is never printed.
	g.level_states.clear()
	g.story_flags.append("hesk_home")
	for p in Ending.book(g):
		check(not (str(p.title) + str(p.line)).to_upper().contains("PIP") and not str(p.line).contains("Mara"), "a private name stays private")

	# On the pier.
	g._init_level_states()
	g.story_flags.clear()
	var st := Registry.default_state("ch18_isle")
	st.merge({"village_done": true, "forge_done": true, "witness_done": true, "isle_done": true, "isle_choice": "share"}, true)
	g.level_states["ch18_isle"] = st
	g._load_chapter("ch18_isle", true, false)
	for i in 3:
		await physics_frame
	st = g._state()
	check(Ending.due(g), "it is due")
	g.player.position = Ferry.SHORE + Vector3(0, .1, -1)
	check(Isle.interact(g, false).contains("FERRY HOME") and not paused, "looking at the ferry opens nothing")
	# Nobody is cut off by the book, whoever is on the hoist.
	g.narrative.say("A VOICE", "Is anybody up there?", 3.0)
	check(Isle.interact(g, true).contains("LET THEM FINISH") and not paused, "the ferry waits for whoever is speaking")
	g.narrative.clear_chapter()
	Isle.interact(g, true)
	await process_frame
	var end: CanvasLayer = g.get_children().filter(func(n): return n.get_script() == Ending)[0]
	end.set_process(false)
	check(paused, "the game holds still")
	check(not g.story_director.is_transitioning(), "and has not sailed yet")
	# The press that opened it does not turn a page. One press, one page.
	end._input(key(KEY_E))
	check(end.page == 0, "the first press is not counted twice")
	end.advance(1.0)
	end._input(key(KEY_E))
	end._input(key(KEY_E))
	check(end.page == 1, "one press, one page")
	# Left alone it reads itself to the last page and waits there.
	for i in 4000:
		end.advance(.05)
	check(end.finished() and is_instance_valid(end) and paused, "it waits on the last page")
	check(not st.get("passage_book", false), "not marked before he steps ashore")
	end._input(key(KEY_E))
	for i in 20:
		if is_instance_valid(end) and not end.is_queued_for_deletion():
			end.advance(.1)
	check(not paused, "the game goes on")
	check(st.get("passage_book", false), "marked as read")
	check(g.story_director.is_transitioning(), "and the ferry sails")
	await process_frame
	check(not is_instance_valid(end), "the book is put away")

	# Once only, and Escape goes straight to the end.
	check(not Ending.due(g), "only once")
	var landed := [false]
	end = Ending.open(g, func() -> void: landed[0] = true)
	end.set_process(false)
	end.advance(1.0)
	end._input(key(KEY_ESCAPE))
	check(end.finished(), "escape shows the last page")
	end.advance(1.0)
	end._input(key(KEY_ESCAPE))
	for i in 12:
		if not end.is_queued_for_deletion():
			end.advance(.1)
	check(landed[0] and not paused, "and a second one steps ashore")
	# Afterwards nothing sends him anywhere, and the keeper keeps the book.
	const Nav = preload("res://scripts/navigation.gd")
	const Story = preload("res://scripts/chapters/isle_story.gd")
	check(Nav.current(g).text.begins_with("THE STORY IS TOLD"), "the isle says it is over")
	g.player.position = Story.KEEPER + Vector3(1, .1, 0)
	check(Isle.interact(g, false).contains("PASSAGE BOOK AGAIN"), "the book can be read again")
	for i in 60:
		if not g.story_director.is_transitioning():
			break
		g.story_director._process(.1)
		await process_frame
	g._load_chapter("ch17_briars", true, false)
	check(Nav.current(g).text.begins_with("THE STORY IS TOLD"), "so do the briars")
	print("ENDING ", "FAIL" if failures else "PASS", ": ", failures, " failures")
	g.audio_3d.stop_all()
	g.queue_free()
	await process_frame
	quit(1 if failures else 0)
