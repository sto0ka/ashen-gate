extends SceneTree
## Run the siege from the actual arrival with the game's physics and AI on.
## Steer the camera toward waypoints. All movement and actions use key events.
const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
var game


func _initialize():
	call_deferred("_run")


func _key(code: Key, down: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _press(code: Key):
	_key(code, true)
	_key(code, false)


func _walk(target: Vector3, reach: float) -> bool:
	_key(KEY_W, true)
	var last := Vector3.INF
	var held := 0
	for tick in 340:
		await physics_frame
		var pos: Vector3 = game.player.position
		# Somebody is standing in the way: step round them, as anybody would.
		held = held + 1 if pos.distance_to(last) < .02 else maxi(held - 1, 0)
		last = pos
		if held == 12:
			_key(KEY_D, true)
			held = 40
		elif held == 13:
			_key(KEY_D, false)
			held = 0
		if game.hp <= 0 or pos.distance_to(target) < reach:
			break
		game.player.look_at(Vector3(target.x, pos.y, target.z))
		if tick % 38 == 12 and target.z > -24:
			_press(KEY_Q)
	_key(KEY_W, false)
	_key(KEY_D, false)
	if game.hp <= 0 or game.player.position.distance_to(target) >= reach:
		printerr("FAIL: stopped at ", game.player.position, " approaching ", target, " HP ", game.hp)
		return false
	return true


func _siege() -> bool:
	var state: Dictionary = game._state()
	_key(KEY_SHIFT, true)
	if not await _walk(Breach.GATE_LEVER, 2.2):
		return false
	_press(KEY_E)
	if not state.gate_flooded or not await _walk(Vector3(0, 0, 20), .9):
		return false
	if not await _walk(Breach.FOUNDRY_LEVER, 2.1):
		return false
	_press(KEY_E)
	if not state.foundry_done or not await _walk(Breach.CAPSTONE_LEVER, 1.95):
		return false
	_key(KEY_SHIFT, false)
	var pulled := false
	for tick in 180:
		await physics_frame
		if state.lord_dead or game.hp <= 0:
			break
		if not pulled and game.boss.position.distance_to(Vector3(0, 0, -36)) < 3.0:
			_press(KEY_E)
			pulled = true
	return pulled and state.lord_dead and game.hp > 0 and game.story_flags.has("breach_held")


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch10_breach", true, false)
	var success := await _siege()
	_key(KEY_SHIFT, false)
	if success:
		print("BREACH LIVE PASS: gate, purge, capstone, victory with ", game.hp, " HP")
	else:
		printerr("FAIL: siege at ", game.player.position, " HP ", game.hp)
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	quit(0 if success else 1)
