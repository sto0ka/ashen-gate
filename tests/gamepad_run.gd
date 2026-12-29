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
	print("GAMEPAD RUN PASS")
	quit()


func _route():
	_court()
	await _tower()
	await _abbey()
	await _kiln()


func _chapter(id: String, before := {}):
	print("Pad: ", id)
	g.level_states[id].merge(before, true)
	g._load_chapter(id, true, false)
	await physics_frame
	await physics_frame
	st = g._state()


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
	assert(dir.dot(-g.camera.global_basis.z) > .995, "Stick missed " + str(target))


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
		assert(clue in g.labels.prompt.text, "%s at %s, got %s" % [clue, pos, g.labels.prompt.text])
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
	assert(false, id)


func _court():
	st = g._state()
	_pickup("court_arbalest")
	_pickup("court_iron_lever")
	for lock in [g.cistern_sluice_lever, g.switch_node]:
		g.player.position = lock.global_position + Vector3.UP
		_button(X, true)
		for i in 3:
			g._step_unpick(.34)
		assert(g.unpick_tumblers == 3)
		_button(X, false)
		_tap(X)
	assert(st.cistern_raised and st.lever_inserted)
	g.player.position = Vector3(-12, 0, 14.8)
	_button(X, true)
	_advance(.65)
	_button(X, false)
	assert(st.drain_grate_open and "LEFT STICK" in g.labels.help.text)
	assert(g.mode == 1)
	g.player.position = Vector3(3.8, .1, -3)
	_aim(Vector3(3.8, 7.2, -9.5))
	_fire()
	assert(st.cage_dropped)
	var block: RigidBody3D = g.pushable_blocks[0]
	g.player.position = block.position + Vector3.BACK * 3
	_aim(block.global_position)
	_tap(LB)
	assert(g.held_body == block and "D-PAD LEFT/RIGHT" in g.labels.message.text)
	_tap(RIGHT)
	assert(g.grasp.distance > 2.8)
	_tap(LEFT)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0)
	assert(g.held_body == null and block.linear_velocity.length() > 20)
	g._physics_process(.4)


func _tower():
	await _chapter("ch2_tower")
	_pickup("tower_voltaic")
	assert(g.mode == 3)
	g.player.position = Vector3(-20, .1, -4)
	_aim(Vector3(-20, 1.25, -7.2))
	_fire()
	assert(st.lift_powered)
	_use(g.lift_call_lever.global_position + Vector3.UP)
	_advance(4)
	assert(g.moving_lift.jammed)
	_tap(LEFT)
	g.player.position = Vector3(0, 3, -6)
	_aim(Vector3(.8, 4.65, -9.72))
	_fire()
	_advance(4)
	assert(st.lift_completed)
	g.player.position = Vector3(-23, .1, -1)
	_aim(Vector3(-24.6, 1.45, -3.25))
	_fire(true)
	g.player.position = Vector3(-28, .1, .5)
	_aim(Vector3(-31.1, 1.25, .5))
	_fire()
	assert("ward_1" in st.wards)
	g.player.position = g.tower_pendulum.global_position + Vector3.BACK * 3
	_aim(g.tower_pendulum.global_position)
	_tap(JOY_BUTTON_Y)
	g._physics_process(.5)
	_tap(JOY_BUTTON_Y)
	await create_timer(.32).timeout
	assert("ward_2" in st.wards)
	for i in 3:
		g.player.position = Vector3(-7, 6.1, -23 + 3*i)
		_aim(Vector3(-10.2, 8.5 + .4*i, -23 + 3*i))
		_fire()
		assert(g.bell_sequence_step == (i+1)%3 or "ward_3" in st.wards)
	assert(st.wards.size() == 3)
	_use(Vector3(29.3, 0, 23.6), "FIRST HOUR")
	_use(Vector3(40.5, 4, 15.5), "FIRE")
	_use(Vector3(24.9, 4, 15.5), "SIGNAL")
	assert("bonaval_return" in g.story_flags)


func _abbey():
	await _chapter("bonaval")
	_use(Vector3(-9, 0, 0), "LAY SISTER")
	_use(Vector3(7, 0, -12), "SACRISTAN")
	_use(Vector3(-14.1, 0, -15.2), "WELL KEEPER")
	for z in [-20.2, -23.8, -16.6]:
		_use(Vector3(.6, 0, z))
	assert(st.verse == 3)
	g.player.position = Vector3(-1.65, 0, -20.45)
	_aim(Abbey.FOURTH)
	_tap(RB, true)
	_advance(1.2)
	assert(st.answered)


func _kiln():
	# The Colossus is outside this input check.
	await _chapter("ch3_kiln", {"colossus_dead": true})
	_tap(RIGHT)
	g.player.position = Vector3(-19, .1, 10)
	_aim(Vector3(-19.05, 1.25, 7.25))
	_fire()
	assert(st.aqueduct_powered)
	_pickup("kiln_aq_spout_mana")
	for spout in g.water_spouts:
		g.player.position = spout.position + Vector3.RIGHT * 4
		_aim(spout.position)
		_fire(true)
		assert(spout.get_meta("frozen_timer") > 0, str(spout.position, " mana ", g.mana))
	_use(g.aqueduct_valve.global_position + Vector3.UP)
	assert(st.trough_flooded)
	_use(g.fonts[0].position + Vector3.UP)
	assert(g.mana == g.max_mana)
	_use(preload("res://scripts/chapters/kiln_works.gd").STEAM_MAIN, "STEAM MAIN")
	assert(st.steam_main_shut)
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
	assert(st.dam_broken, str(g.ore_cart.position, " mana ", g.mana))
	_advance(2)
	_clear_wave()
	_use(g.hoist_lever.global_position + Vector3.UP)
	_advance(28)
	assert(st.key_forged, g.labels.message.text)
	g.player.position = Kiln.KEY_PICKUP
	g._update_pickups(0)
	assert(g.has_ashen_key)
	for i in 3:
		_use(Kiln.GATE_APPROACH)
		_advance(2.6)
	assert(st.great_gate_open)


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
