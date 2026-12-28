extends SceneTree
## The line at the top says what really has to be done next, also on a second visit and
## after loading. A finished chapter always points at the road onward.
const Chapters = preload("res://scripts/chapters/chapter_registry.gd")
const Navigation = preload("res://scripts/navigation.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
const DONE := {
	"ch11_cathedral": {"descent": 1.0, "works_done": true, "quarter_done": true, "cathedral_done": true},
	"ch12_house": {"house_done": true, "yesterday": true},
	"ch13_iron": {"freight_done": true, "engine_done": true, "engine_stopped": true, "engine_choice": "ride", "pipe_primed": true},
	"ch14_flesh": {"lung_done": true, "loom_done": true, "core_done": true, "core_choice": "blind"},
	"ch15_watch": {"crossed": true, "ward_done": true, "arsenal_done": true, "verdict_done": true},
	"ch16_expedition": {"notes": 3, "rescued": true, "expedition_done": true, "signal_choice": "walk"},
	"ch17_briars": {"keep_done": true, "barrow_done": true, "duel_done": true, "briars_done": true, "briars_choice": "plant"},
	"ch18_isle": {},
}
const ONWARD := {
	"ch11_cathedral": "EAST MIRROR", "ch12_house": "IRON LINE", "ch13_iron": "FEED PIPE", "ch14_flesh": "THE CITY",
	"ch15_watch": "BLACK EXPEDITION", "ch16_expedition": "LAST MILE", "ch17_briars": "NORTH FERRY",
}
var game
var failures := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	create_timer(150).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame
	await _onward()
	await _siege()
	await _kiln()
	await _garden()
	if failures == 0:
		print("TRUE GOALS PASS")
	quit(mini(failures, 1))


func _load(chapter: String, over: Dictionary) -> Dictionary:
	var st := Chapters.default_state(chapter)
	st.merge(over, true)
	game.level_states[chapter] = st
	game._load_chapter(chapter, true, false)
	for i in 2:
		await physics_frame
	return game._state()


func _goal() -> String:
	return str(Navigation.current(game).text)


func _onward() -> void:
	for chapter: String in DONE:
		var st := Chapters.default_state(chapter)
		st.merge(DONE[chapter], true)
		game.level_states[chapter] = st
	for ended: bool in [false, true]:
		game.level_states.ch18_isle.isle_done = ended
		for chapter: String in ONWARD:
			if ended and chapter != "ch11_cathedral":
				continue
			await _load(chapter, DONE[chapter])
			game.player.position = Vector3(0, .1, 30) if chapter == "ch12_house" else Vector3(0, .1, 0)
			_check(_goal().contains(ONWARD[chapter]), "%s points onward: %s" % [chapter, _goal()])
	await _load("ch1_court", {})
	_check(not _goal().contains("ISLE"), "nobody stands on the Isle in chapter I: " + _goal())
	game.level_states.ch18_isle.isle_done = false


func _siege() -> void:
	var st := await _load("ch1_court", {"coldopen_done": true, "siege_stage": 2, "gate_open": false, "cistern_raised": true, "has_lever": true, "lever_inserted": true, "cage_dropped": true, "act1_camp": true})
	var east: Dictionary = game.pressure_plates.filter(func(plate: Dictionary) -> bool: return plate.wet)[0]
	for plate: Dictionary in game.pressure_plates:
		plate.pressed = true
	_check(_goal().begins_with("HOLD THE COURT"), "both plates down: " + _goal())
	east.pressed = false
	for channel: Dictionary in game.water_channels:
		channel.frozen_timer = 0.0
	_check(_goal().contains("FREEZE") and Navigation.current(game).target == east.pos, "the slipped weight is named: " + _goal())
	for channel: Dictionary in game.water_channels:
		channel.frozen_timer = 5.0
	_check(_goal().contains("PUSH"), "ice holds, the weight goes back: " + _goal())


func _kiln() -> void:
	var st := await _load("ch3_kiln", {"trough_flooded": true, "dam_broken": true, "key_forged": true})
	game.has_ashen_key = true
	game.player.global_position = Kiln.KEY_PICKUP + Vector3(1, -1, 0)
	st.meltdown_waits = true
	await create_timer(.6).timeout
	_check(st.meltdown_waits and not st.gauntlet_triggered and _goal().contains("HEAD FOR"), "a loaded game does not start the fight on top of the player: " + _goal())
	game.player.global_position = Vector3(0, .1, -18)
	await create_timer(.6).timeout
	_check(not st.meltdown_waits and st.gauntlet_triggered, "walking to the gate starts it")
	st.great_gate_open = true
	_check(_goal().contains("OPENING"), "nobody is sent through a shut gate")
	st.act_complete = true
	_check(_goal().contains("CROSS THE GREAT GATE"), "and then it is open")


func _garden() -> void:
	game.has_ashen_key = false
	game.story_flags.append("register_home")
	game.level_states["ch7_relay"] = {"relay_home": false}
	await _load("ch6_register", {"press_done": true, "word_taken": true})
	game.player.position = Vector3(0, 12.1, 40)
	_check(_goal().contains("SERAPHINA"), "Seraphina's question is announced: " + _goal())
	game.level_states.ch7_relay.relay_home = true
	_check(_goal().contains("MAIL BOX"), "later the mail leads on: " + _goal())
