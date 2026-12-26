extends SceneTree
## Standalone verification for the optional Dot mentorship drill in Chapter VII
## (scripts/chapters/relay_shift.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=/tmp/relay_drill_xdg .tools/Godot_v4.7.2-stable_linux.x86_64 \
##       --headless --path . --script tests/relay_drill.gd

const Relay = preload("res://scripts/chapters/relay_shift.gd")
const Smoke = preload("res://tests/smoke.gd")

const DT := 1.0 / 60.0
const CH := "ch7_relay"

var game
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		printerr("RELAY DRILL TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _reset(st: Dictionary) -> Node3D:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	var level := Node3D.new()
	level.name = "RelayDrillTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = CH
	game.level_states[CH] = st
	Relay.build(game, level, st)
	await physics_frame
	await physics_frame
	return level


func _at(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _use(pos: Vector3) -> String:
	_at(pos)
	var prompt: String = Relay.interact(game, false)
	Relay.interact(game, true)
	return prompt


func _tick(st: Dictionary, seconds: float, stride := 1) -> void:
	var frames := int(ceil(seconds / DT))
	for i in frames:
		if i % stride == 0:
			await physics_frame
		Relay.step(game, st, DT)


func _json(st: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(st))


func _carriers_and_notice(st: Dictionary) -> void:
	_use(Relay.CLOCK_USE)
	for key: String in Relay.CARRIERS:
		_use(Relay.HOPPER + Vector3(-0.8, 0, 0))
		if key == "well":
			_use(Relay.WELL_RIM)
		else:
			_use(Relay.BOARD[key].pos + Vector3(0.9, 0, 0))
	_use(Relay.QUILL_DESK + Vector3(0, 0, 1.4))


func _open_trunk(st: Dictionary) -> void:
	for _i in 3:
		_use(Relay.WHEEL_USE)
	_at(Relay.ENTRY)


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	Smoke.TestAudio.install(game)
	for _i in 4:
		await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.hp = game.max_hp
	game.story_flags.append("register_home")
	game.level_states["ch5_orchard"] = {"heart_choice": "ilse"}

	# ---------------------------------------------------------------------
	# 1. The quiet-shift drill: start at Dot's desk, she follows on foot,
	#    complete at the dump. Flags are JSON-safe and survive reload.
	# ---------------------------------------------------------------------
	var st: Dictionary = {}
	await _reset(st)
	_use(Relay.CLOCK_USE)
	_check(st.get("clocked", false), "clock in failed")
	var dot: Node3D = Relay.runtime(game).people.dot
	_check(_use(dot.position).contains("TALK TO DOT"), "the drill hides Dot's own lines")
	var start := _use(dot.position)
	_check(start.contains("DUMP ROUTE"), "no drill prompt near Dot: " + start)
	_check(st.get("drill_active", false), "drill did not start")
	_at(Relay.DUMP_USE)
	await _tick(st, 8.0, 4)
	_check(dot.position.distance_to(Relay.DUMP_USE) < 2.0, "Dot did not walk the route (%.1f m)" % dot.position.distance_to(Relay.DUMP_USE))
	var comp := _use(Relay.DUMP_USE)
	_check(comp.contains("ROUTE COMPLETE"), "no completion prompt at the dump: " + comp)
	_check(st.get("drill_taught", false), "drill did not set drill_taught")
	_check(not st.get("drill_active", false), "drill still active after completion")
	_check(game.story_flags.has("relay_drill_taught"), "drill journal missing")
	var taught := _json(st)
	_check(taught.get("drill_taught", false) == true, "drill_taught not JSON-safe")
	_check(taught.get("drill_helped", false) == false, "drill_helped should start false")
	await _reset(taught)
	_check(Relay.runtime(game).people.dot.visible, "trained Dot not visible after reload")

	# ---------------------------------------------------------------------
	# 2. Interrupt: start the drill, call it off. Nothing is taught.
	# ---------------------------------------------------------------------
	var st_i: Dictionary = {}
	await _reset(st_i)
	_use(Relay.CLOCK_USE)
	var dot_i: Node3D = Relay.runtime(game).people.dot
	_use(dot_i.position)
	_use(dot_i.position)
	_check(st_i.get("drill_active", false), "interrupt drill did not start")
	_check(_use(dot_i.position).contains("CALL OFF"), "no cancel prompt: ")
	_check(not st_i.get("drill_active", false), "interrupted drill still active")
	_check(not st_i.get("drill_taught", false), "interrupted drill set drill_taught")
	_check(_use(dot_i.position).contains("TALK TO DOT"), "Dot won't talk after the drill is called off")
	_check(_use(dot_i.position).contains("DUMP ROUTE"), "the drill can't be offered again")

	# ---------------------------------------------------------------------
	# 3. Trained Dot: she stays during the cascade, is sent, walks the full
	#    route, pulls the dump herself, and Caelen is free for Nell. Safe
	#    reload mid-delegation.
	# ---------------------------------------------------------------------
	var st_t: Dictionary = {"drill_taught": true}
	await _reset(st_t)
	_carriers_and_notice(st_t)
	_check(st_t.get("notice", false), "trained run: notice not taken")
	_open_trunk(st_t)
	await _tick(st_t, Relay.FALL_T + 0.5)
	var dot_t: Node3D = Relay.runtime(game).people.dot
	_check(dot_t.visible, "trained Dot fled the cascade")
	var send := _use(dot_t.position)
	_check(send.contains("SEND DOT"), "no delegation prompt: " + send)
	_check(st_t.get("drill_sent", false), "drill_sent not set")
	# Reload mid-delegation; Dot must still be there and still finish.
	var mid := _json(st_t)
	await _reset(mid)
	st_t = mid
	_check(Relay.runtime(game).people.dot.visible, "trained Dot missing after mid-delegation reload")
	_check(st_t.get("drill_sent", false), "drill_sent lost on reload")
	# Caelen goes for the bar while Dot walks the route herself.
	_use(Relay.CART)
	_check(st_t.get("has_bar", false), "bar not taken")
	await _tick(st_t, 8.0, 4)
	_check(st_t.get("dumped", false), "Dot did not pull the dump")
	_check(st_t.get("drill_helped", false), "drill_helped not set after Dot's dump")
	_check(not st_t.get("drill_sent", false), "drill_sent not cleared")
	_check(game.story_flags.has("relay_drill_helped"), "helped journal missing")
	# Now Caelen saves Nell and leaves.
	_use(Relay.WELL_RIM)
	_check(st_t.get("nell_saved", false), "Nell not saved after Dot freed Caelen")
	_use(Relay.CRANK_USE)
	await _tick(st_t, 3.0)
	_at(Vector3(0, 0, 6.3))
	await _tick(st_t, 0.1)
	_check(st_t.get("shift_done", false), "shift did not finish with Dot's help")

	# ---------------------------------------------------------------------
	# 3b. Nell has already run out of air: Dot must not send Caelen to her.
	# ---------------------------------------------------------------------
	var st_l: Dictionary = {"drill_taught": true}
	await _reset(st_l)
	_carriers_and_notice(st_l)
	_open_trunk(st_l)
	await _tick(st_l, Relay.FALL_T + 0.5)
	st_l.nell_air = 0.01
	await _tick(st_l, 0.1)
	_check(st_l.get("nell_lost", false), "Nell should be lost in this run")
	game.narrative.clear_dialogue()
	_use(Relay.runtime(game).people.dot.position)
	_check(st_l.get("drill_sent", false), "Dot should still go when Nell is lost")
	_at(Relay.ENTRY)
	await _tick(st_l, 8.0, 4)
	_check(st_l.get("drill_helped", false), "Dot should still pull the dump when Nell is lost")
	var said: Array = game.narrative.queue.duplicate()
	said.append(game.narrative._active)
	var dot_spoke := false
	for item: Dictionary in said:
		dot_spoke = dot_spoke or str(item.get("line", "")).contains("Red one's down")
		_check(not str(item.get("line", "")).contains("get Nell"), "Dot sends Caelen to Nell after she is lost: " + str(item.get("line", "")))
	_check(dot_spoke, "Dot should say the dump is pulled")

	# ---------------------------------------------------------------------
	# 4. Untrained Dot flees; the manual dump stays fully viable and never
	#    sets drill_helped.
	# ---------------------------------------------------------------------
	var st_u: Dictionary = {}
	await _reset(st_u)
	_carriers_and_notice(st_u)
	_open_trunk(st_u)
	await _tick(st_u, Relay.FALL_T + 0.5)
	var dot_u: Node3D = Relay.runtime(game).people.dot
	_check(not dot_u.visible or dot_u.position.z > Relay.DOT_POS.z + 3.0, "untrained Dot did not flee")
	var dump := _use(Relay.DUMP_USE)
	_check(dump.contains("RED DUMP"), "manual dump prompt missing: " + dump)
	_check(st_u.get("dumped", false), "manual dump failed")
	_check(not st_u.get("drill_helped", false), "manual dump set drill_helped")

	# ---------------------------------------------------------------------
	# 5. Trained but the player still pulls manually: viable, no drill_helped.
	# ---------------------------------------------------------------------
	var st_m: Dictionary = {"drill_taught": true}
	await _reset(st_m)
	_carriers_and_notice(st_m)
	_open_trunk(st_m)
	await _tick(st_m, Relay.FALL_T + 0.5)
	_check(Relay.runtime(game).people.dot.visible, "trained Dot should stay even if the player pulls manually")
	_use(Relay.DUMP_USE)
	_check(st_m.get("dumped", false) and not st_m.get("drill_helped", false), "manual dump while trained broke flags")

	if failures.is_empty():
		print("RELAY DRILL PASS: teach, follow, interrupt, delegation, reload, manual fallbacks")
	else:
		printerr("RELAY DRILL FAILED: %d" % failures.size())
	game.audio_3d.stop_all()
	game.free()
	await create_timer(0.2).timeout
	quit(0 if failures.is_empty() else 1)
