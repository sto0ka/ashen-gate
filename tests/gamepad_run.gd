extends SceneTree
## Controller checkpoints. Jump between rooms and skip fights, but send every
## player command through the viewport, including releases and aiming.
const Pad = preload("res://scripts/controls.gd")
const Abbey = preload("res://scripts/chapters/monastery.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
const X := JOY_BUTTON_X
const RB := JOY_BUTTON_RIGHT_SHOULDER
const LB := JOY_BUTTON_LEFT_SHOULDER
const LEFT := JOY_BUTTON_DPAD_LEFT
const RIGHT := JOY_BUTTON_DPAD_RIGHT
const DOWN := JOY_BUTTON_DPAD_DOWN
var g
var st: Dictionary
var failed := 0


func _initialize():
	call_deferred("_run")


func _run():
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	await physics_frame
	await _route()
	g.audio_3d.stop_all()
	for i in 5:
		await process_frame
	g.free()
	print("GAMEPAD RUN PASS" if failed == 0 else "GAMEPAD RUN FAIL: %d" % failed)
	quit(mini(failed, 1))


func _check(ok: bool, what := ""):
	if not ok:
		failed += 1
		print("FAILED ", g.chapter_id, " ", what, " ", get_stack().slice(1, 3))


func _route():
	await _interfaces()
	_court()
	await _tower()
	await _abbey()
	await _kiln()


func _chapter(id: String, before := {}):
	print("Pad: ", id)
	var director = g.story_director
	if director.is_transitioning():
		director._process(.21)
		await process_frame
		director._process(.06)
		director._process(.21)
		_check(g.chapter_id == id and not director.is_transitioning(), id)
	else:
		g.level_states[id].merge(before, true)
		g._load_chapter(id, true, false)
	await physics_frame
	await physics_frame
	st = g._state()


func _leave(pos: Vector3):
	g.player.position = pos
	g.story_director.step_physics(.85)
	g._update_puzzles(.05)
	_listen()
	g._update_prompt()
	_tap(X)
	_check(g.story_director.is_transitioning(), g.chapter_id + " exit: " + g.labels.prompt.text)


func _hold(pos: Vector3, seconds: float):
	g.player.position = pos
	g._update_prompt()
	_check("HOLD X" in g.labels.prompt.text, g.labels.prompt.text)
	_button(X, true)
	_advance(seconds)
	_button(X, false)


func _button(button: int, down: bool):
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	root.push_input(e, true)


func _tap(button: int, back := false):
	if back:
		_button(JOY_BUTTON_BACK, true)
	_button(button, true)
	_button(button, false)
	if back:
		_button(JOY_BUTTON_BACK, false)


func _axis(axis: int, amount: float):
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = amount
	root.push_input(e, true)


func _aim(target: Vector3):
	var dir: Vector3 = g.camera.global_position.direction_to(target)
	var turn := Vector2(angle_difference(atan2(-dir.x, -dir.z), g.player.rotation.y),
		g.pitch - asin(dir.y))
	if turn.length() < .001:
		return
	_axis(JOY_AXIS_RIGHT_X, turn.normalized().x)
	_axis(JOY_AXIS_RIGHT_Y, turn.normalized().y)
	g._apply_pad_look(turn.length() / (.0022 * Pad.STICK_LOOK_RATE * g.settings.pad_sens))
	_axis(JOY_AXIS_RIGHT_X, 0)
	_axis(JOY_AXIS_RIGHT_Y, 0)
	_check(dir.dot(-g.camera.global_basis.z) > .995, "Stick missed " + str(target))


func _fire(frost := false):
	var axis := JOY_AXIS_TRIGGER_LEFT if frost else JOY_AXIS_TRIGGER_RIGHT
	_axis(axis, 1)
	_axis(axis, 0)
	for i in 25:
		g._update_bolts(.01)
	g._physics_process(.51)


func _use(pos: Vector3, clue := "", times := 1):
	g.player.position = pos
	if clue != "":
		g._update_prompt()
		_check(clue in g.labels.prompt.text, "%s at %s, got %s" % [clue, pos, g.labels.prompt.text])
	for i in times:
		_tap(X)


func _advance(seconds: float):
	for i in roundi(seconds * 20):
		g.elapsed += .05
		g.story_director.step_physics(.05)
		g._update_puzzles(.05)
		g.narrative.tick(.05)


func _pickup(id: String):
	for item in g.pickups:
		if item.id == id:
			g.player.position = item.node.global_position
			g._update_pickups(0)
			return
	_check(false, id)


func _key(code: int, down: bool):
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Letting one hand go does not let go of what the other still holds.
func _two_hands():
	_key(KEY_E, true)
	_button(X, true)
	_button(X, false)
	_check(g.unpick_held, "X let go of a held E")
	_button(X, true)
	_key(KEY_E, false)
	_check(g.unpick_held, "E let go of a held X")
	_button(X, false)
	_check(not g.unpick_held, "nobody holds it")
	g.player.velocity.y = 6
	_key(KEY_SPACE, true)
	_button(JOY_BUTTON_A, true)
	g.player.velocity.y = 6
	_button(JOY_BUTTON_A, false)
	_check(g.player.velocity.y == 6, "A cut a held Space short")
	_key(KEY_SPACE, false)
	_check(g.player.velocity.y < 6, "a let go jump")
	g.player.velocity = Vector3.ZERO


## A pulled cable sends no releases.
func _unplugged():
	_axis(JOY_AXIS_LEFT_Y, -1)
	_button(X, true)
	Pad._pad_down[Pad.RT] = true
	Input.joy_connection_changed.emit(0, false)
	_check(Pad.move_input(g.settings) == Vector2.ZERO and not g.unpick_held, "still walking or holding")
	_check(not Pad.pad_held("attack") and Pad.last_device == "key", "still striking")


func _court():
	st = g._state()
	_pickup("court_arbalest")
	_pickup("court_iron_lever")
	for lock in [g.cistern_sluice_lever, g.switch_node]:
		g.player.position = lock.global_position + Vector3.UP
		_button(X, true)
		for i in 3:
			g._step_unpick(.34)
		_check(g.unpick_tumblers == 3)
		_button(X, false)
		_tap(X)
	_check(st.cistern_raised and st.lever_inserted)
	g.player.position = Vector3(-12, 0, 14.8)
	_button(X, true)
	_advance(.65)
	_button(X, false)
	_check(st.drain_grate_open and "LEFT STICK" in g.labels.help.text)
	_check(g.mode == 1)
	g.player.position = Vector3(3.8, .1, -3)
	_aim(Vector3(3.8, 7.2, -9.5))
	_fire()
	_check(st.cage_dropped)
	var block: RigidBody3D = g.pushable_blocks[0]
	g.player.position = block.position + Vector3.BACK * 3
	_aim(block.global_position)
	_tap(LB)
	_check(g.held_body == block and "D-PAD LEFT/RIGHT" in g.labels.message.text)
	_tap(RIGHT)
	_check(g.grasp.distance > 2.8)
	_tap(LEFT)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0)
	_check(g.held_body == null and block.linear_velocity.length() > 20)
	g._physics_process(.4)


func _tower():
	await _chapter("ch2_tower")
	_pickup("tower_voltaic")
	_check(g.mode == 3)
	g.player.position = Vector3(-20, .1, -4)
	_aim(Vector3(-20, 1.25, -7.2))
	_fire()
	_check(st.lift_powered)
	_use(g.lift_call_lever.global_position + Vector3.UP)
	_advance(4)
	_check(g.moving_lift.jammed)
	_tap(LEFT)
	g.player.position = Vector3(0, 3, -6)
	_aim(Vector3(.8, 4.65, -9.72))
	_fire()
	_advance(4)
	_check(st.lift_completed)
	g.player.position = Vector3(-23, .1, -1)
	_aim(Vector3(-24.6, 1.45, -3.25))
	_fire(true)
	g.player.position = Vector3(-28, .1, .5)
	_aim(Vector3(-31.1, 1.25, .5))
	_fire()
	_check("ward_1" in st.wards)
	g.player.position = g.tower_pendulum.global_position + Vector3.BACK * 3
	_aim(g.tower_pendulum.global_position)
	_tap(JOY_BUTTON_Y)
	g._physics_process(.5)
	_tap(JOY_BUTTON_Y)
	await create_timer(.32).timeout
	_check("ward_2" in st.wards)
	for i in 3:
		g.player.position = Vector3(-7, 6.1, -23 + 3*i)
		_aim(Vector3(-10.2, 8.5 + .4*i, -23 + 3*i))
		_fire()
		_check(g.bell_sequence_step == (i+1)%3 or "ward_3" in st.wards)
	_check(st.wards.size() == 3)
	_use(Vector3(29.3, 0, 23.6), "FIRST HOUR")
	_use(Vector3(40.5, 4, 15.5), "FIRE")
	_use(Vector3(24.9, 4, 15.5), "SIGNAL")
	_check("bonaval_return" in g.story_flags)


func _abbey():
	await _chapter("bonaval")
	_use(Vector3(-9, 0, 0), "LAY SISTER")
	_use(Vector3(7, 0, -12), "SACRISTAN")
	_use(Vector3(-14.1, 0, -15.2), "WELL KEEPER")
	for z in [-20.2, -23.8, -16.6]:
		_use(Vector3(.6, 0, z))
	_check(st.verse == 3)
	g.player.position = Vector3(-1.65, 0, -20.45)
	_aim(Abbey.FOURTH)
	_tap(RB, true)
	_advance(1.2)
	_check(st.answered)


func _kiln():
	# The Colossus is outside this input check.
	await _chapter("ch3_kiln", {"colossus_dead": true})
	_tap(RIGHT)
	g.player.position = Vector3(-19, .1, 10)
	_aim(Vector3(-19.05, 1.25, 7.25))
	_fire()
	_check(st.aqueduct_powered)
	_pickup("kiln_aq_spout_mana")
	for spout in g.water_spouts:
		g.player.position = spout.position + Vector3.RIGHT * 4
		_aim(spout.position)
		_fire(true)
		_check(spout.get_meta("frozen_timer") > 0, str(spout.position, " mana ", g.mana))
	_use(g.aqueduct_valve.global_position + Vector3.UP)
	_check(st.trough_flooded)
	_use(g.fonts[0].position + Vector3.UP)
	_check(g.mana == g.max_mana)
	_use(preload("res://scripts/chapters/kiln_works.gd").STEAM_MAIN, "STEAM MAIN")
	_check(st.steam_main_shut)
	for i in 100:
		await physics_frame
	g.player.position = Vector3(18.9, .1, 9.5)
	_aim(g.ore_cart.position)
	_tap(JOY_BUTTON_Y)
	for i in 150:
		await physics_frame
		g._update_puzzles(1./60)
		if st.dam_broken:
			break
	_check(st.dam_broken, str(g.ore_cart.position, " mana ", g.mana))
	_advance(2)
	_clear_wave()
	_use(g.hoist_lever.global_position + Vector3.UP)
	_advance(28)
	_check(st.key_forged, g.labels.message.text)
	g.player.position = Kiln.KEY_PICKUP
	g._update_pickups(0)
	_check(g.has_ashen_key)
	for i in 3:
		_use(Kiln.GATE_APPROACH)
		_advance(2.6)
	_check(st.great_gate_open)
	_advance(25)
	_check(st.act_complete)
	_leave(Vector3(0,.08,-41.6))


# Leave the timing and input puzzles running between encounters.
func _clear_wave(except_id := ""):
	for enemy in g.enemies.duplicate():
		if is_instance_valid(enemy) and enemy.get_meta("id", "") != except_id:
			g._damage_enemy(enemy, 9999)


func _listen():
	g.narrative.set_gameplay_hud_visible(true)
	for i in 4000:
		if not g.narrative.is_busy():
			return
		g.narrative.tick(.1)


func _at(pos: Vector3, clue := ""):
	_use(pos + Vector3.UP * .06, clue)


func _menu_tap(button: int):
	_button(button, true)
	await process_frame
	_button(button, false)
	await process_frame


func _interfaces():
	var menu = g.pause_menu
	# Headless startup normally omits the first-launch screen.
	menu.open_first(g.settings)
	await process_frame
	await _menu_tap(JOY_BUTTON_A)
	_check(not paused and not menu.visible)
	_tap(JOY_BUTTON_START)
	await process_frame
	_check(paused and menu.visible and "LEFT STICK" in menu._reference_lines[0].text)
	for i in 12:
		if menu._controls_button.has_focus():
			break
		await _menu_tap(DOWN)
	_check(menu._controls_button.has_focus(), str(root.gui_get_focus_owner()))
	await _menu_tap(JOY_BUTTON_A)
	_check(menu.is_controls_page())
	await _menu_tap(JOY_BUTTON_B)
	await _menu_tap(DOWN)
	await _menu_tap(JOY_BUTTON_A)
	_check(menu.is_comfort_page())
	await _menu_tap(JOY_BUTTON_B)
	await _menu_tap(JOY_BUTTON_START)
	_check(not paused)
	for i in 20:
		await physics_frame
		g._physics_process(1./60)
	_tap(DOWN)
	_check(g.map_overlay.visible)
	_tap(JOY_BUTTON_A)
	_check(g._state().has("survey_pin"))
	_axis(JOY_AXIS_LEFT_Y, -.5)
	g._physics_process(.15)
	_axis(JOY_AXIS_LEFT_Y, 0)
	_check(g.map_overlay._cursor.y < g.player.position.z - 1)
	_tap(JOY_BUTTON_Y)
	_check(not g._state().has("survey_pin"))
	_tap(JOY_BUTTON_B)
	_check(not g.map_overlay.visible and g.dash_time <= 0)
	_tap(X, true)
	_check(g.journal_panel.visible and "BACK+LB" in g.labels.journal_keys.text)
	_tap(DOWN)
	_check(g.journal_index == g.journal_entries.size())
	_tap(LEFT)
	_check(g.journal_index == g.journal_entries.size() - 1)
	_tap(RIGHT)
	_check(g.journal_index == g.journal_entries.size())
	_tap(LB, true)
	_check(g.journal_ledger)
	_tap(JOY_BUTTON_B)
	_check(not g.journal_panel.visible)
	# Normal 60 Hz physics on the approach. Drift, quiet walking, sprint and jump.
	var start: Vector3 = g.player.position
	_axis(JOY_AXIS_LEFT_Y, -.12)
	for i in 8:
		g._physics_process(1./60)
	_check(g.player.position.distance_to(start) < .02)
	_axis(JOY_AXIS_LEFT_Y, -.5)
	for i in 18:
		g._physics_process(1./60)
	_check(g._careful_now and absf(g.player.velocity.z + 3.4) < .1)
	_button(JOY_BUTTON_LEFT_STICK, true)
	_axis(JOY_AXIS_LEFT_Y, -1)
	for i in 18:
		g._physics_process(1./60)
	_check(not g._careful_now and g.player.velocity.z < -9)
	_button(JOY_BUTTON_LEFT_STICK, false)
	_axis(JOY_AXIS_LEFT_Y, 0)
	_button(JOY_BUTTON_A, true)
	g._physics_process(1./60)
	_check(g.player.velocity.y > 5)
	_button(JOY_BUTTON_A, false)
	var rise: float = g.player.velocity.y
	_tap(JOY_BUTTON_RIGHT_STICK)
	_check(g.parry_active_timer > 0 and g.player.velocity.y == rise)
	_tap(JOY_BUTTON_B)
	_check(g.dash_time > 0)
	_tap(JOY_BUTTON_Y, true)
	g.player.position = Vector3(0,-22,0)
	g._physics_process(.05)
	_check(g.hp == 0 and "PRESS A" in g.labels.message.text)
	_tap(JOY_BUTTON_A)
	await physics_frame
	_check(g.hp > 0)
	_tap(JOY_BUTTON_Y, true)
	var kept: Vector3 = g.player.position
	g.player.position += Vector3(2,0,0)
	g.hp = 40
	_tap(DOWN)
	_check(g.map_overlay.visible)
	_tap(JOY_BUTTON_B)
	_tap(JOY_BUTTON_B, true)
	await physics_frame
	_check(g.hp > 40 and g.player.position.distance_to(kept) < .5, "quickload")
	_check(g.map_overlay._cursor.distance_to(Vector2(kept.x, kept.z)) < .5, "map cursor after a load")
	_two_hands()
	_unplugged()
	menu.open_start(g.settings, "Court")
	await process_frame
	await _menu_tap(JOY_BUTTON_DPAD_UP)
	await _menu_tap(JOY_BUTTON_A)
	_check(menu._confirm_new.visible)
	await _menu_tap(JOY_BUTTON_B)
	_check(not menu._confirm_new.visible)
	await _menu_tap(DOWN)
	await _menu_tap(JOY_BUTTON_A)
	await physics_frame
	_check(not paused)
	_tap(JOY_BUTTON_START)
	for i in 3:
		if menu._restart.has_focus():
			break
		await _menu_tap(DOWN)
	_check(menu._restart.has_focus())
	await _menu_tap(JOY_BUTTON_A)
	_check(menu._cancel_restart.has_focus())
	await _menu_tap(DOWN)
	await _menu_tap(JOY_BUTTON_A)
	await physics_frame
	_check(not paused and g.player.position.distance_to(start) < .5)
