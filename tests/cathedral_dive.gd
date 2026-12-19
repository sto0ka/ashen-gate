extends SceneTree
## Live character physics, including a player pressing against the hatch.
const C = preload("res://scripts/chapters/chapter_11_cathedral.gd")


func _initialize():
	call_deferred("_run")


func _forward(down: bool):
	var event := InputEventKey.new()
	event.keycode = KEY_W
	event.physical_keycode = KEY_W
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch11_cathedral",true,false)
	var rt: Dictionary = game.level_root.get_meta("cathedral")
	var st: Dictionary = game._state()
	var health: int = game.hp
	var escaped := false
	var slipped := false
	var initial_time: float = st.descent
	_forward(true)
	for i in 980:
		await physics_frame
		if st.descent < 1.:
			escaped = escaped or game.player.position.z < 41.
			slipped = slipped or absf(game.player.position.y - rt.bell.position.y) > .17
		elif game.player.position.z < 24.:
			break
	_forward(false)
	var ok: bool = (initial_time == 0 and not escaped and not slipped and st.descent == 1.
			and game.player.position.z < 24. and game.hp == health and game.is_inside_tree()
			and game._state().checkpoint_id == "bell_landed")
	if ok:
		print("LIVE DIVE PASS: passenger stayed on deck, hatch held, walk opened without fall damage")
	else:
		printerr("FAIL: escaped=",escaped," slipped=",slipped," position=",game.player.position,
			" descent=",st.descent," health=",game.hp," checkpoint=",st.checkpoint_id)
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
