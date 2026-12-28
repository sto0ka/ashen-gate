extends SceneTree
## Coming back after a month: every chapter leaves a page on arrival, the last page says
## where you are, old pages can be reached, no page is lost to a save in mid-scene, and
## no two captions on any map cover each other.
const Controls = preload("res://scripts/controls.gd")
const Chapters = preload("res://scripts/chapters/chapter_registry.gd")
const Saves = preload("res://scripts/save_system.gd")
const Smoke = preload("res://tests/smoke.gd")
const Where = preload("res://scripts/where_i_am.gd")
const Court = preload("res://scripts/chapters/chapter_1_court.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
var game
var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	create_timer(170).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _page(id: String) -> int:
	return game.journal_entries.find_custom(func(e: Dictionary) -> bool: return e.get("id") == id)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		game._input(e)


func _fresh(chapter: String, over: Dictionary = {}) -> void:
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_states[chapter].merge(over, true)
	game._load_chapter(chapter, true, false)


func _captions_apart(what: String) -> void:
	game.map_overlay.visible = true
	game.map_overlay.queue_redraw()
	await process_frame
	await process_frame
	var written: Array = game.map_overlay.written
	check(not written.is_empty(), what + ": the map names something")
	for i in written.size():
		check(written[i].end.y < game.map_overlay.size.y - 44.0, what + ": a caption runs into the key at the foot of the map")
		for j in i:
			check(not written[i].intersects(written[j]), "%s: caption %d covers caption %d (%s, %s)" % [what, i, j, written[i], written[j]])
	game.map_overlay.visible = false


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	Smoke.TestAudio.install(game)
	await physics_frame
	# One kind of quotation mark on the page, however it was typed.
	for pair: Array in [
		["He'd cut 'E.' under it.", "He’d cut ‘E.’ under it."],
		["\"Knock twice. I'll knock once.\"", "“Knock twice. I’ll knock once.”"],
		["said: \"...he couldn't.\"\nThe Hesks' door", "said: “...he couldn’t.”\nThe Hesks’ door"],
		["'Don't,' she said. 'Go.'", "‘Don’t,’ she said. ‘Go.’"],
		["“Already neat’s fine”", "“Already neat’s fine”"],
	]:
		check(Controls.neat(pair[0]) == pair[1], "neat marks: " + Controls.neat(pair[0]))
	var first := {"ch2_tower": "tower_arrival", "ch3_kiln": "kiln_arrival", "ch16_expedition": "expedition_arrival"}
	for chapter: String in Chapters.get_chapter_ids():
		_fresh(chapter)
		await create_timer(.8).timeout
		check(not game.journal_entries.is_empty(), chapter + " leaves a page on arrival")
		if first.has(chapter):
			check(_page(first[chapter]) >= 0, chapter + " says where he has come to")
		for entry: Dictionary in game.journal_entries:
			check(entry.chapter == chapter, "a page knows its chapter")
		check(Where.WHY.has(chapter), chapter + " has a reason to be there")
		var said := Where.body(game)
		check(said.contains("I have the axe") and (said.contains("NEXT:") or chapter == "bonaval"), chapter + ": what is next and what he carries: " + said)
		# The page fits its frame at the largest text size, as every other page does.
		for size: int in [100, 150]:
			game.settings.text_size = size
			game._apply_text_size()
			game.journal_panel.visible = true
			game.journal_index = game.journal_entries.size()
			game._refresh_journal()
			await process_frame
			var page: Label = game.labels.journal_body
			check(page.position.y + page.get_line_count() * page.get_line_height() <= game.labels.journal_count.position.y, "%s: the last page fits at %d" % [chapter, size])
			var keys: Label = game.labels.journal_keys
			var wide := keys.get_theme_font("font").get_string_size(keys.text, HORIZONTAL_ALIGNMENT_LEFT, -1, keys.get_theme_font_size("font_size")).x
			check(keys.position.x + wide <= 1280.0, "the keys fit the screen at %d (%.0f)" % [size, wide])
			game.journal_panel.visible = false
		game.settings.text_size = 100
		game._apply_text_size()
		await _captions_apart(chapter)
	# With every side way drawn too.
	_fresh("ch1_court", {"culvert_gate_open": true, "broken": ["court_secret_bar_ward_vault"]})
	await _captions_apart("I, all ways")
	_fresh("ch2_tower", {"porters_lowered": true})
	game.story_flags.append_array(["bonaval_map", "stillhouse_map"])
	await _captions_apart("II, all ways")
	_fresh("ch3_kiln", {"aqueduct_powered": true})
	game.story_flags.append("post_map")
	await _captions_apart("III, all ways")
	_fresh("ch17_briars", {"keep_postern": true, "barrow_shortcut": true})
	await _captions_apart("XVII, all ways")

	_turning()
	_owed()
	print("JOURNAL PAGES PASS" if failures == 0 else "JOURNAL PAGES FAILED: %d" % failures)
	game.queue_free()
	await process_frame
	quit(mini(failures, 1))


func _turning() -> void:
	_fresh("ch4_hollow")
	game.set_physics_process(false)
	game.journal_entries.clear()
	for spec: Array in [["a", ""], ["b", "ch1_court"], ["c", "ch1_court"], ["d", "ch2_tower"], ["e", "ch4_hollow"], ["f", "ch4_hollow"]]:
		var entry := {"id": spec[0], "title": spec[0].to_upper(), "body": "."}
		if spec[1]:
			entry.chapter = spec[1]
		game.journal_entries.append(entry)
	_key(KEY_J)
	check(game.labels.journal_title.text == "F", "the journal opens on the newest page")
	check(game.labels.journal_count.text.ends_with("THE HOLLOW BEYOND"), "a page says which chapter it is from")
	_key(KEY_RIGHT)
	check(game.labels.journal_count.text == "WHERE I AM" and game.labels.journal_title.text == "THE HOLLOW BEYOND", "one page further says where he is")
	_key(KEY_RIGHT)
	check(game.labels.journal_count.text == "WHERE I AM", "and there it ends")
	var seen := ""
	for i in 5:
		_key(KEY_UP)
		seen += game.labels.journal_title.text
	check(seen == "EDBAA", "up goes to the start of each chapter: " + seen)
	seen = ""
	for i in 4:
		_key(KEY_DOWN)
		seen += game.labels.journal_title.text.left(1) if game.journal_index < 6 else "!"
	check(seen == "BDE!", "down goes to the next chapter: " + seen)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	game._input(wheel)
	check(game.labels.journal_title.text == "F", "the wheel turns pages")
	_key(KEY_J)
	# After a load the first look is at the page that says where he is, once.
	var data: Dictionary = Saves.serialize_game(game)
	game._restore_game(data, "")
	game.set_physics_process(false)
	_key(KEY_J)
	check(game.labels.journal_count.text == "WHERE I AM", "after a load the journal opens on where he is")
	_key(KEY_J)
	_key(KEY_J)
	check(game.labels.journal_count.text.begins_with("ENTRY"), "and on the newest page after that")
	_key(KEY_J)


func _owed() -> void:
	_fresh("ch1_court", {"fractured": true, "coldopen_done": false, "ware_outcome": "passed"})
	check(_page("story_ch1_fracture") >= 0, "a save in the middle of the third bell keeps its page")
	_fresh("ch1_court", {"torin_hollowed": true})
	check(_page("story_ch1_torin") >= 0, "Torin's page is not lost either")
	_fresh("ch1_court")
	check(_page("story_ch1_fracture") < 0 and _page("story_ch1_torin") < 0, "nothing is written before it happens")
	_fresh("ch3_kiln", {"vessels_seen": true})
	check(_page("kiln_the_vessels") >= 0, "nor is the page of the vessels")
