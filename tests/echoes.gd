extends SceneTree
## Echo host: every module builds, ticks and stays out of reach at the spawn in
## a fresh campaign, facts reject junk, claims pay once, and the journal ledger
## and landmark guidance work.
const Echoes = preload("res://scripts/echoes/echoes.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
var game
var failed := 0


func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	call_deferred("_run")


func check(ok: bool, what: String):
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame
	game.set_process(false)

	for key: String in Remembrance.FACTS:
		var spec: Array = Remembrance.FACTS[key]
		check(Remembrance.fact(game, key) == "", key + " starts unmade")
		var state: Dictionary = game.level_states[spec[0]]
		var before: Variant = state.get(spec[1])
		for value: String in spec[2]:
			state[spec[1]] = value
			check(Remembrance.fact(game, key) == value, key + " reads " + value)
			check(Remembrance.ledger(game).size() == (0 if key == "offer" else 1), key + " has a chronicle line for " + value)
		state[spec[1]] = 7
		check(Remembrance.fact(game, key) == "", key + " rejects junk")
		if before == null:
			state.erase(spec[1])
		else:
			state[spec[1]] = before
	check(Remembrance.claim(game, "test") and not Remembrance.claim(game, "test"), "claims pay once")
	game.story_flags.erase("echo/test")

	game._refresh_journal()
	game.journal_ledger = true
	game._refresh_journal()
	check(game.labels.journal_title.text == "WHAT THE CITY REMEMBERS", "ledger page")
	game.level_states["ch4_hollow"]["customs_way"] = "filed"
	game._refresh_journal()
	check(game.labels.journal_body.text.contains("Brand"), "ledger lists the Customs decision")
	game.level_states["ch4_hollow"]["customs_way"] = ""
	for key: String in Remembrance.FACTS:
		var row: Array = Remembrance.FACTS[key]
		game.level_states[row[0]][row[1]] = row[2][0]
	var total := Remembrance.ledger(game).size()
	var shown := 0
	var pages := ceili(float(total) / game.LEDGER_ROWS)
	game.journal_panel.visible = true
	for page in pages:
		game.ledger_page = page
		game._refresh_journal()
		await process_frame
		var body: Label = game.labels.journal_body
		shown += body.text.count("\n") + 1
		var bottom := body.position.y + body.get_line_count() * (body.get_line_height() + body.get_theme_constant("line_spacing"))
		check(bottom <= game.labels.journal_count.position.y, "ledger page %d ends above the count (%.0f)" % [page, bottom])
	# "offer" is private to Merrow and has no line.
	check(total == Remembrance.FACTS.size() - 1 and shown == total, "every decision is on a page")
	game.ledger_page = 99
	game._refresh_journal()
	check(game.ledger_page == pages - 1, "paging stops at the last page")
	game._restore_game(preload("res://scripts/save_system.gd").serialize_game(game), "")
	check(not game.journal_panel.visible and not game.journal_ledger, "loading closes the chronicle")

	game.settings.guidance = "Landmarks"
	game._update_compass()
	check(game.labels.compass.text == "TAB  •  MAP & PINS" and not game.labels.goal.text.is_empty(), "landmark guidance keeps the objective")
	game.settings.guidance = "Compass"
	game._update_compass()
	check(game.labels.compass.text.contains(" m"), "compass guidance shows distance")

	for id: String in Echoes.MODULES:
		game._load_chapter(id, true, false)
		await physics_frame
		for i in 3:
			Echoes.step(game, .016)
		check(Echoes.interact(game) == "", id + " echo is clear of the spawn")
	if failed == 0:
		print("ECHOES PASS: facts, claims, ledger, landmark guidance and ", Echoes.MODULES.size(), " chapters")
	game.queue_free()
	await process_frame
	await process_frame
	quit(mini(failed, 1))
