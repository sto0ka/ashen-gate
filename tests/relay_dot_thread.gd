extends SceneTree
## Dot's thread from the quiet shift to the muster, in the assembled chapter.
## No drill flag is ever set by hand: each room has to earn it from the last.

const Chapter = preload("res://scripts/chapters/chapter_7_relay.gd")
const Shift = preload("res://scripts/chapters/relay_shift.gd")
const Pressure = preload("res://scripts/chapters/relay_pressure.gd")
const Line = preload("res://scripts/chapters/relay_line.gd")
const Voices = preload("res://scripts/chapters/relay_voices.gd")
const Smoke = preload("res://tests/smoke.gd")

const DT := 1.0 / 60.0
const CH := "ch7_relay"

var game
var failures := 0


func _initialize() -> void:
	create_timer(110.0).timeout.connect(func() -> void:
		printerr("FAIL: relay dot thread timed out")
		quit(1))
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)


func _load(state: Dictionary) -> Dictionary:
	# Through JSON, as a save file would carry it.
	game.level_states[CH] = JSON.parse_string(JSON.stringify(state))
	game._load_chapter(CH, true, false)
	await physics_frame
	await physics_frame
	return game._state()


func _use(at: Vector3) -> String:
	game.player.global_position = Vector3(at.x, 0.1, at.z)
	game.player.velocity = Vector3.ZERO
	game.narrative.clear_dialogue()
	var prompt: String = Chapter.interact(game, false)
	Chapter.interact(game, true)
	if "CANNOT BE UNDONE" in prompt:
		Chapter.interact(game, true)
	return prompt


func _tick(st: Dictionary, seconds: float) -> void:
	for i in ceili(seconds / DT):
		if i % 4 == 0:
			await physics_frame
		game.hp = game.max_hp
		Chapter.step(game, st, DT)


func _heard() -> String:
	var said := str(game.narrative._active.get("line", ""))
	for item: Dictionary in game.narrative.queue:
		said += " / " + str(item.line)
	return said


func _lift(st: Dictionary, id: String) -> void:
	for i in 4:
		if st.line_route != id:
			_use(Line.SELECTOR)
	_use(Line.LUNG_LEVER)
	await _tick(st, Line.CAGE_SECONDS + .3)
	_check(id in st.line_lifted, id + " did not come up")


## Plays the chapter. `teach` runs the drill and sends Dot in the disaster.
func _play(teach: bool) -> void:
	var who := "taught" if teach else "untaught"
	game.story_flags.assign(["register_home"])
	game.level_states["ch5_orchard"] = {"heart_choice": "ilse"}
	var st := await _load(Chapter.default_state())
	_use(Shift.CLOCK_USE)
	if teach:
		var dot: Vector3 = Shift.runtime(game).people.dot.position
		_check(_use(dot).contains("TALK TO DOT"), "Dot should talk first")
		_check(_use(dot).contains("DUMP ROUTE"), "Dot should offer the route")
		game.player.global_position = Shift.DUMP_USE + Vector3.UP * .1
		await _tick(st, 8.0)
		_check(_use(Shift.DUMP_USE).contains("ROUTE COMPLETE"), "the drill did not finish at the dump")
	_check(st.drill_taught == teach and not st.drill_helped, who + ": wrong flags after the quiet shift")
	st = await _load(st)

	for key: String in Shift.CARRIERS:
		_use(Shift.HOPPER + Vector3(-.8, 0, 0))
		_use(Shift.WELL_RIM if key == "well" else Shift.BOARD[key].pos + Vector3(.9, 0, 0))
	_use(Shift.QUILL_DESK + Vector3(0, 0, 1.4))
	for i in 3:
		_use(Shift.WHEEL_USE)
	game.player.global_position = Shift.ENTRY + Vector3.UP * .1
	await _tick(st, Shift.FALL_T + .5)
	_check(st.get("cascade", false), who + ": the trunk never burst")
	if teach:
		_check(_use(Shift.runtime(game).people.dot.position).contains("SEND DOT"), "Dot cannot be sent")
		_use(Shift.CART)
		await _tick(st, 8.0)
	else:
		_check(_use(Shift.DUMP_USE).contains("RED DUMP"), "the dump cannot be pulled by hand")
		_use(Shift.CART)
	_check(st.get("dumped", false) and st.drill_helped == teach, who + ": wrong flags after the disaster")
	_use(Shift.WELL_RIM)
	_check(st.nell_saved, who + ": Nell was not saved")
	_use(Shift.CRANK_USE)
	await _tick(st, 3.0)
	game.player.global_position = Vector3(0, .1, 6.3)
	await _tick(st, .1)
	_check(st.shift_done, who + ": the shift did not end")
	st = await _load(st)

	# The Exchange, through its live cycle: only Dot's work buys the early warning.
	game.player.global_position = Vector3(0, .1, 0)
	var rig: Dictionary = game.level_root.get_meta(Pressure.META_KEY)
	var eruption := -1.0
	var upstream := false
	for i in ceili(Pressure.CYCLE_PERIOD / DT) - 2:
		if i % 8 == 0:
			await physics_frame
		game.hp = game.max_hp
		Chapter.step(game, st, DT)
		upstream = upstream or rig.phase == "upstream"
		if eruption < 0 and rig.phase == "blowback":
			eruption = rig.cycle_t
	_check(upstream == teach, who + ": wrong upstream warning")
	var due: float = Pressure.BLOWBACK_START_DOT if teach else Pressure.BLOWBACK_START_BASE
	_check(absf(eruption - due) < .05, "%s: steam came at %.2f, expected %.2f" % [who, eruption, due])

	# Crossing it is covered by relay_exchange.gd.
	st.exchange_done = true
	st = await _load(st)
	game.player.global_position = Line.ENTRY + Vector3(5, .1, 0)
	await _tick(st, 12.0)
	for id: String in ["sorters", "runners"]:
		await _lift(st, id)
	var seal := _use(Line.GATE_PANEL)
	_check(st.line_done and st.line_choice == "left_clerks", "%s: the line did not settle (%s, revealed %s, charges %s)" % [who, seal, st.line_revealed, st.line_charges])
	await _tick(st, 8.0)
	st = await _load(st)
	var prompt := _use(Voices.DISPATCH)
	if teach:
		_check(prompt.contains("OPEN THE CAPSULE") and _heard().contains("You did that"), "no blankets from Dot: %s / %s" % [prompt, _heard()])
	else:
		_check(prompt.contains("RING DISPATCH") and _heard() == "", "nobody should answer: %s / %s" % [prompt, _heard()])
	_check(st.line_blankets == teach, who + ": wrong blankets")
	for flag: String in ["relay_drill_taught", "relay_drill_helped"]:
		_check((flag in game.story_flags) == teach, who + ": wrong journal entry " + flag)


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	Smoke.TestAudio.install(game)
	await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	await _play(true)
	await _play(false)
	print("RELAY DOT THREAD %s" % ("PASS: taught, sent, warned, warm; and nobody at Dispatch otherwise" if failures == 0 else "FAILED"))
	game.audio_3d.stop_all()
	game.free()
	await create_timer(.2).timeout
	quit(1 if failures else 0)
