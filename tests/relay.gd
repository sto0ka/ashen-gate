extends SceneTree

const Save = preload("res://scripts/save_system.gd")
const Register = preload("res://scripts/chapters/chapter_6_register.gd")
const Shift = preload("res://scripts/chapters/relay_shift.gd")
const Exchange = preload("res://scripts/chapters/relay_exchange.gd")
const Line = preload("res://scripts/chapters/relay_line.gd")
var game
var errors := 0


func _initialize():
	create_timer(200).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.level_states.ch6_register.merge(
		{"press_done": true, "press_fallen": true, "index_done": true, "word_taken": true}, true
	)
	game._load_chapter("ch6_register", true, false)
	assert(not game.story_director.request_transition("to_relay"))
	game.story_flags.append("register_home")
	game.player.position = Register.MAIL + Vector3(-1.25, .05, 0)
	Save.write_save(game, true)
	var old = Save.read_save(true)
	old.level_states.erase("ch7_relay")
	assert(Save._write_json(Save.CHECKPOINT_PATH, old))
	game._load_game(true)
	await physics_frame
	game.story_director.step_physics(.85)
	_use("MAIL STAIRS")
	await _travel("ch7_relay")
	assert(Save.read_save(true).chapter_id == "ch7_relay")
	var st = game._state()
	assert(not st.shift_done and not st.line_done)
	_walk(0, 74)
	_use("RIDE TO JUNCTION")
	await _ride(0, 140)
	assert(st.mail > 0 and st.mail < 1)
	game._save_game()
	game._load_game()
	await physics_frame
	st = game._state()
	assert(st.mail_dir == 1)
	await _ride(0, 245)
	assert(st.mail == 1 and st.on_shift)
	game._objective()
	assert("DISPATCH" in game.labels.goal.text)
	_walk(0, 52)
	_walk(-3, 50)
	_use("DRAWING")
	assert(st.letter)
	_walk(0, 52)
	_walk(4, 52)
	game._update_prompt()
	assert("OUTFALL CLOSED" in game.labels.prompt.text)
	_walk(0, 52)
	_walk(0, 39)
	var r = game.level_root.get_meta("relay")
	for i in 2:
		assert(r.gates[i].leaf.collision_layer == 1)
	_walk(0, 35)
	_at(Shift.CLOCK_USE, "PUNCH")
	_at(Shift.CART, "LONG BAR")
	for id in Shift.CARRIERS:
		# The first two come out of the hopper together.
		if id != "magistrate":
			_at(Shift.HOPPER - Vector3.RIGHT, "TAKE")
		if id == "well":
			_at(Shift.WELL_RIM, "DROP")
		else:
			_at(Shift.BOARD[id].pos + Vector3.RIGHT, "SEND")
	_at(Shift.QUILL_DESK + Vector3.BACK * 1.4, "NOTICE")
	for i in 3:
		_at(Shift.WHEEL_USE, "WHEEL")
	_advance(5)
	assert(st.cascade)
	_at(Shift.DUMP_USE, "DUMP")
	_at(Shift.WELL_RIM, "PRY")
	assert(st.nell_saved)
	_at(Shift.CRANK_USE, "HOIST")
	game.player.position = Shift.NORTH_DOOR + Vector3.UP * .08
	_advance(2)
	assert(Save.read_save(true).level_states.ch7_relay.nell_saved)
	await physics_frame
	_walk(0, 1)
	game.player.position = Exchange.CONDENSER_POS + Vector3(0, -1.38, 3)
	game.head.rotation.x = 0
	game.player.rotation.y = 0
	await physics_frame
	game._frost_cast()
	for i in 14:
		game._update_bolts(1. / 60)
	_advance(.5)
	assert(st.exchange_frozen)
	_at(Exchange.DIVERTER_POS + Vector3.BACK * 1.3, "REDIRECT")
	_advance(2)
	assert(Save.read_save(true).level_states.ch7_relay.exchange_done)
	game.player.position = Vector3(22, .05, -22)
	await physics_frame
	_walk(35, -22)
	_advance(12)
	assert(st.line_revealed)
	# Repeating the centre interaction must never make a promise or spend a lift.
	var horn: Dictionary = Line.POCKETS.runners
	var yaw: float = horn.rot
	var centre: Vector3 = horn.tube + Vector3(sin(yaw), 0, cos(yaw)) * .9
	_at(centre, "TUBE")
	_at(centre, "KEEP LISTENING")
	_at(centre, "LISTEN AGAIN")
	assert(st.line_voices.runners == "asked" and st.line_lifted.is_empty())
	_at(centre + Vector3(cos(yaw), 0, -sin(yaw)), "THE TRUTH")
	assert(st.line_voices.runners == "truth" and st.line_lifted.is_empty())
	for i in 3:
		if i == 2:
			_at(Line.SIGNAL_DESK + Vector3.BACK, "FITTER")
			_at(Line.CROSS_FEED + Vector3.FORWARD, "CROSS-FEED")
		_at(Line.SELECTOR + Vector3.BACK, "ROUTE THE LUNG")
		_at(Line.LUNG_LEVER + Vector3.BACK, "LIFT")
		_advance(5)
	_hear_out()
	_at(Line.GATE_PANEL + Vector3.FORWARD, "SEAL THE RELAY")
	_advance(4)
	assert(st.line_choice == "all_nell" and st.line_lifted.size() == 3)
	assert(Save.read_save(true).level_states.ch7_relay.line_done)
	assert(Save.read_save(true).level_states.ch7_relay.line_voices.runners == "truth")
	for i in 2:
		assert(r.gates[i].leaf.collision_layer == 0)
	await physics_frame
	game.player.position = Vector3(50, .08, -.25)
	_walk(50, 5)
	_walk(52, 39)
	_walk(53.3, 39)
	_use("SEND")
	assert(st.sent)
	_walk(52, 39)
	_walk(52, 52)
	_walk(43, 52)
	_use("RIDE TO JUNCTION")
	await _ride(1, 570)
	assert(st.relay_home and Save.read_save(true).level_states.ch7_relay.relay_home)
	_walk(0, 52)
	_walk(0, 59)
	_use("RIDE TO REGISTER")
	await _ride(0, 380)
	_walk(0, 81)
	_use("RETURN TO THE REGISTER")
	await _travel("ch6_register")
	assert(game.level_states.ch7_relay.sent)
	assert(game.player.position.distance_to(Register.MAIL) < 2)
	_at(Vector3(-1.35, 12, 43), "NIGHT ROLL")
	assert("night_roll" in game.story_flags)
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	if errors == 0:
		print(
			"RELAY PASS: legacy garden, mail car, moving save, drawing, gates, outfall, both rides and return"
		)
	quit(errors)


func _ride(index: int, count: int):
	for i in count:
		await physics_frame
		game.player.velocity = Vector3.DOWN * .5
		game.player.move_and_slide()
		game._update_puzzles(1. / 60.)
		var car = game.level_root.get_meta("relay").cars[index].car
		if game.player.position.distance_to(car.position) > .5:
			push_error("Passenger drifted from %s to %s" % [car.position, game.player.position])
			errors += 1
			return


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
	for i in 2400:
		if not game.narrative.is_speaking():
			return
		game.narrative.tick(.1)


func _at(at: Vector3, text: String):
	game.player.position = at + Vector3.UP * .06
	_use(text)
