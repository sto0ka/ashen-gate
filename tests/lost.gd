extends SceneTree
## Places where somebody new to the game was sent the wrong way or told too little.
const Nav = preload("res://scripts/navigation.gd")
const Horns = preload("res://scripts/chapters/chapter_16_expedition.gd")
const Ferry = preload("res://scripts/chapters/isle_ferry.gd")
var game
var fails := 0


func _initialize():
	create_timer(200).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("LOST CHECK FAILED: ", what)


func _load(chapter: String, state: Dictionary, at: Vector3) -> Dictionary:
	game.level_states[chapter].merge(state, true)
	game._load_chapter(chapter, true, false)
	await physics_frame
	game.player.position = at
	game.player.global_position = at
	return game._state()


func _guide(_st: Dictionary) -> Dictionary:
	return Nav.current(game)


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.set_physics_process(false)

	# A line stays until it has been read. A line renewed every frame does not linger.
	game._message("NOT ENOUGH BLUE MANA FOR REPULSE (NEEDS 15)", 1.2)
	_check(game.message_time > 2.5, "a refusal can be read")
	game._message("SHORT", 1.2)
	_check(is_equal_approx(game.message_time, 1.2), "a short line keeps its time")
	game._message("HOLD STILL WHILE THE GAUGE COMES ROUND", .2)
	_check(is_equal_approx(game.message_time, .2), "a renewed line is left alone")
	game._message("A".repeat(400), 3.0)
	_check(game.message_time <= 7.5, "no line stays for ever")

	# I: the step in hand comes before the crossbow, until the crossbow is needed.
	game.has_arbalest = false
	var st := await _load("ch1_court", {"coldopen_done": true, "camp_briefed": true, "cistern_raised": true, "has_lever": true}, Vector3(0, .1, 0))
	_check(_guide(st).text.contains("CRANK"), "the crank goes in: " + _guide(st).text)
	st.lever_inserted = true
	_check(_guide(st).text.contains("ARBALEST"), "the weight needs the crossbow: " + _guide(st).text)
	game.has_arbalest = true
	_check(_guide(st).text.contains("WEIGHT"), "then the weight: " + _guide(st).text)

	# IV: once Customs is settled the stair is a short cut, never the only thing left.
	st = await _load("ch4_hollow", {"customs_done": true}, Vector3(-50, .1, 0))
	_check(_guide(st).text.contains("SHORT WAY OUT"), "the stair is offered for what it is: " + _guide(st).text)
	st.customs_route = true
	_check(_guide(st).text.contains("BELL-SLIP"), "on to the Bell-Slip: " + _guide(st).text)
	st.customs_route = false
	st.shipyard_done = true
	_check(_guide(st).text.contains("LOCKYARD"), "on to the Lockyard: " + _guide(st).text)

	# XIV: the two valves are far apart, so the line says which side each is on.
	var core: Dictionary = preload("res://scripts/chapters/flesh_core.gd").guide({"lung_done": true, "loom_done": true, "core_seen": true,
		"core_tender": true, "core_valve": true, "core_valve_open": true, "core_assessor": true, "core_heard": true})
	_check(core.text.contains("WEST") and core.text.contains("EAST"), "both sides named: " + core.text)

	# XVI: a wrong horn after the lens is read names the next one, not the lens.
	st = await _load("ch16_expedition", {"survey": true, "decoded": true}, Horns.HORNS[2] + Vector3(0, .1, 0))
	Horns.interact(game, true)
	_check(game.labels.message.text.contains("RAIN"), "the first horn: " + game.labels.message.text)
	_check(_guide(st).text.contains("RAIN"), "and the compass agrees: " + _guide(st).text)
	st.decoded = false
	Horns.interact(game, true)
	_check(game.labels.message.text.contains("LENS"), "before that, the lens: " + game.labels.message.text)

	# XVIII: the first crossing home is home.
	st = await _load("ch18_isle", {"village_done": true, "forge_done": true, "witness_done": true}, Ferry.SHORE + Vector3(0, .1, 0))
	st.isle_done = true
	_check(Ferry.interact(game, false, true).contains("HOME") and _guide(st).text.contains("HOME"), "home: " + Ferry.interact(game, false, true))
	st.passage_book = true
	_check(Ferry.interact(game, false, true).contains("BRIARS") and _guide(st).text.contains("STORY IS TOLD"), "after that the ferry still runs and nothing is asked of him")

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if fails == 0:
		print("LOST PASS")
	quit(0 if fails == 0 else 1)
