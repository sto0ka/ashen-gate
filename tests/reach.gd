extends SceneTree
const Save = preload("res://scripts/save_system.gd")
const Relay = preload("res://scripts/chapters/chapter_7_relay.gd")
const Reach = preload("res://scripts/chapters/chapter_8_reach.gd")
const Field = Reach.Field
const Station = Reach.PARTS.station
const Pump = Reach.PARTS.pump
var game
var errors := 0


func _initialize():
	create_timer(180).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch7_relay", true, false)
	assert(not game.story_director.request_transition("to_reach"))
	game._state().merge(
		{
			"relay_home": true,
			"line_done": true,
			"line_choice": "left_clerks",
			"line_lost": "clerks",
			"line_lifted": ["sorters", "runners"],
			"exchange_done": true,
			"shift_done": true
		},
		true
	)
	game.player.position = Relay.SURFACE + Vector3(-1.5, .08, 0)
	Save.write_save(game, true)
	var old = Save.read_save(true)
	old.level_states.erase("ch8_reach")
	assert(Save._write_json(Save.CHECKPOINT_PATH, old))
	game._load_game(true)
	await physics_frame
	game.story_director.step_physics(.85)
	_use("CLIMB")
	await _travel("ch8_reach")
	assert(game.level_states.ch7_relay.line_lost == "clerks")
	assert(Save.read_save(true).chapter_id == "ch8_reach")
	var st = game._state()
	var r = game.level_root.get_meta("reach")
	_walk(0, 40)
	_walk(-1.5, 40)
	_use("NOTE")
	assert(st.briefed and Reach.covered(game))
	st.weather = 62.
	_advance(.3)
	assert("SHELTERED" in Reach.status(game))
	var hp = game.hp
	st.weather = 76.
	_advance(2.)
	assert(game.hp == hp)
	_walk(8, 40)
	_advance(1.55)
	assert(game.hp < hp and "TAKE COVER" in Reach.status(game))
	_advance(7.)
	assert(Reach.phase(st) == "calm")
	game.player.position = Vector3(-32, .08, 9)
	game.player.rotation.y = 0
	game.head.rotation.x = 0
	await physics_frame
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_5
	game.settings.last_word = KEY_5
	game._input(key)
	_advance(.45)
	assert(st.quiet[0] > 9 and not r.bells[0].node.visible and game.noise_events.size() > 0)
	game._save_game()
	game._load_game()
	await physics_frame
	st = game._state()
	assert(st.quiet[0] > 9)
	_walk(-32, -2.5)
	_use("COIL")
	assert(st.coil_done and Save.read_save(true).level_states.ch8_reach.coil_done)
	_at(Field.BADGE + Vector3.RIGHT, "BAG")
	assert(st.badge)
	# Recreate the alternate path from the same incoming save.
	st.coil_done = false
	_at(Field.BRAKE + Vector3.RIGHT, "GROUND")
	_advance(.25)
	assert(st.grounded and not game.level_root.get_meta("reach").bells[3].node.visible)
	_at(Field.COIL + Vector3.RIGHT * 1.5, "COIL")
	game.player.position = Pump.ANOMALY_POS + Vector3(0, .05, 7)
	game.player.rotation.y = 0
	game.head.rotation.x = 0
	await physics_frame
	game._input(key)
	_advance(.35)
	assert(Pump.runtime(game).anomaly_state == "charge")
	_advance(.85)
	assert(Pump.runtime(game).anomaly_state == "cooldown")
	_at(Pump.BRAKE_USE_POS, "PRY")
	_advance(1)
	_at(Pump.REED_POS + Vector3.RIGHT * 1.4, "TAKE TUNING")
	assert(st.reed_done and Save.read_save(true).level_states.ch8_reach.reed_done)
	_at(Station.COIL_USE, "INDUCTION")
	_at(Station.REED_USE, "BRASS")
	game.player.position = Station.STAIR_FOOT + Vector3(0, .08, .85)
	_walk(12.5, -53)
	assert(absf(game.player.position.y - 5.4) < .18)
	_at(Station.RECEIVER_USE, "LISTEN")
	for i in 40:
		if not Station.call_ready(st):
			_advance(1)
			_hear_out()
	assert(Station.call_ready(st))
	game._save_game()
	_at(Station.PRIVATE_USE, "SEALED BAND")
	assert(st.station_done and st.station_choice == "private")
	_advance(1)
	assert(game.level_root.get_meta("reach").walkers.size() == 2)
	game._load_game()
	await physics_frame
	st = game._state()
	_hear_out()
	_at(Station.OPEN_USE, "OPEN BAND")
	assert(st.station_done and st.station_choice == "open")
	_advance(.25)
	assert(game.level_root.get_meta("reach").lamps[0].visible)
	assert(game.level_root.get_meta("reach").walkers.size() == 6)
	_advance(2)
	assert(game.level_root.get_meta("reach").walkers[0].person.position.z > -30)
	_hear_out()
	_at(Reach.FIRE + Vector3.RIGHT * 1.5, "SIGN")
	assert(st.reach_home and "reach_home" in game.story_flags)
	game.story_director.step_physics(.85)
	_at(Reach.EXIT + Vector3.FORWARD, "DESCEND")
	await _travel("ch7_relay")
	assert(game.player.position.distance_to(Relay.SURFACE) < 2)
	assert(game.level_states.ch8_reach.reach_home)
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	if errors == 0:
		print("REACH PASS: legacy VII, live input, shelter, both wreck paths, save, badge and home")
	quit(errors)


func _travel(destination: String):
	var d = game.story_director
	assert(d.is_transitioning())
	d._process(.21)
	await process_frame
	d._process(.06)
	d._process(.21)
	await physics_frame
	assert(game.chapter_id == destination and not d.is_transitioning())


func _walk(x: float, z: float):
	var p: CharacterBody3D = game.player
	for i in 420:
		var delta := Vector3(x, p.position.y, z) - p.position
		if delta.length() < .085:
			return
		p.velocity = delta.limit_length(.10) * 60 + Vector3.DOWN * .4
		p.move_and_slide()
	if errors == 0 and p.get_slide_collision_count():
		print(p.get_slide_collision(0).get_normal(), p.get_slide_collision(0).get_collider())
	push_error("Blocked at %s on way to %s" % [p.position, Vector2(x, z)])
	errors += 1
	if errors >= 2:
		quit(1)
	p.position = Vector3(x, .075, z)


func _use(word: String):
	game._update_prompt()
	if not word in game.labels.prompt.text:
		push_error("Missing %s at %s" % [word, game.player.position])
		errors += 1
	var twice: bool = "UNDONE" in game.labels.prompt.text
	game._use()
	if twice:
		game._use()


func _advance(secs: float):
	for i in ceili(secs * 30):
		game._update_puzzles(1. / 30)


## Doors, keys and gates wait until nobody is speaking.
func _hear_out():
	game.narrative.set_gameplay_hud_visible(true)
	for i in 1200:
		if not game.narrative.is_speaking():
			return
		game.narrative.tick(.1)


func _at(at: Vector3, text: String):
	game.player.position = at + Vector3.UP * .06
	_use(text)
