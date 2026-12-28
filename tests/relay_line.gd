extends SceneTree

## Standalone headless regression for Chapter VII — The Long Relay
## (scripts/chapters/relay_line.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/relay_line.gd
## The district is mounted alone with a stub west Exchange corridor ending flush
## at x = 30, z = -26..-18 and a stub south station beyond z = 2, x = 48..56.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Relay = preload("res://scripts/chapters/relay_line.gd")

const DT := 1.0 / 60.0
const CH := "ch7_relay"


class TestAudio extends "res://scripts/audio_3d.gd":
	var cues: Array[String] = []

	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass

	func play_2d(cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_at(_parent: Node3D, cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass


class TestGame extends "res://scripts/main.gd":
	var said: Array = []

	func _setup_audio() -> void:
		audio_3d = TestAudio.new()
		add_child(audio_3d)


var game: TestGame
var failures: Array[String] = []
var lines: Array = []


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("RELAY LINE TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _mount(state: Dictionary, orchard_choice := "", flags: Array = []) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	for e in game.enemies.duplicate():
		if is_instance_valid(e):
			e.free()
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.pickups.clear()
	game.story_flags.clear()
	for f: String in flags:
		game.story_flags.append(f)
	game.journal_entries.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.level_states[CH] = state
	if not game.level_states.has("ch5_orchard") or not game.level_states.ch5_orchard is Dictionary:
		game.level_states["ch5_orchard"] = {}
	game.level_states.ch5_orchard["heart_choice"] = orchard_choice
	game.hp = game.max_hp
	game.camera_shake = 0.0
	L.slab(game.level_root, "stub_exchange", Rect2(22.0, -26.0, 8.0, 8.0), 0.0, game.mats.stone, 0.8)
	L.slab(game.level_root, "stub_station", Rect2(48.0, 2.0, 8.0, 6.0), 0.0, game.mats.stone, 0.8)
	var st: Dictionary = game._state()
	Relay.build(game, game.level_root, st)
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _tick(st: Dictionary, seconds: float) -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game.elapsed += DT
		Relay.step(game, st, DT)


## The gate and the Register Main wait until the tubes have finished.
func _hear_out() -> void:
	game.narrative.set_gameplay_hud_visible(true)
	for _i in 1200:
		if not game.narrative.is_speaking():
			return
		game.narrative.tick(.1)


func _use(st: Dictionary, at: Vector3) -> String:
	_place(at)
	_hear_out()
	var prompt := Relay.interact(game, false)
	Relay.interact(game, true)
	if "CANNOT BE UNDONE" in prompt:
		_check(not bool(st.line_done), "one press settled what cannot be undone")
		Relay.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _json(st: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(st))


func _lift(st: Dictionary, id: String) -> void:
	for _i in 4:
		if str(st.line_route) == id:
			break
		_use(st, Relay.SELECTOR)
	_check(str(st.line_route) == id, "selector never reached %s (route %s)" % [id, str(st.line_route)])
	var before := int(st.line_charges)
	var prompt := _use(st, Relay.LUNG_LEVER)
	_check(prompt.begins_with("[ E ] OPEN THE LUNG"), "lung lever prompt wrong: %s" % prompt)
	_check(int(st.line_charges) == before - 1, "lift did not spend one charge")
	_tick(st, Relay.CAGE_SECONDS + 0.3)


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# ---------------------------------------------------------------------
	# 1. Build, geometry seams, sealed before the Exchange opens.
	# ---------------------------------------------------------------------
	var st := await _mount({})
	_check(st.has("line_done") and not bool(st.line_done), "defaults missing line_done")
	_check(int(st.line_charges) == Relay.START_CHARGES, "starting charges wrong")
	_check(st.dead is Array, "dead list missing")
	_check(not Relay.runtime(game).is_empty(), "runtime missing")
	var relay_enemies := 0
	for e: Variant in game.enemies:
		if is_instance_valid(e) and str((e as Node).get_meta("id", "")).begins_with("relay_"):
			relay_enemies += 1
	_check(relay_enemies == Relay.ENEMIES.size(), "relay hollowed missing (%d)" % relay_enemies)
	var g := Relay.guide(st)
	_check(str(g.text).contains("EXCHANGE") and (g.target as Vector3).x < 33.0, "pre-exchange guide wrong: %s" % str(g))
	_check(_ray(Vector3(26, 1.2, -22), Vector3(36, 1.2, -22)).is_empty(), "west entry x30 z-26..-18 not open")
	_check(_ray(Vector3(26, 1.2, -18.4), Vector3(34, 1.2, -18.4)).is_empty(), "west entry not open at its south edge")
	_check(not _ray(Vector3(26, 1.2, -12), Vector3(34, 1.2, -12)).is_empty(), "west wall missing outside the entry")
	_check(not _ray(Vector3(52, 1.2, -1), Vector3(52, 1.2, 5)).is_empty(), "outfall gate should be shut before the line settles")
	_check(not _ray(Vector3(46, 1.2, 1), Vector3(46, 1.2, 5)).is_empty(), "south wall missing west of the outfall")
	var down := _ray(Vector3(50, 3, -30), Vector3(50, -2, -30))
	_check(not down.is_empty() and absf((down.position as Vector3).y) < 0.05, "district floor not at y 0")
	_place(Vector3(36, 0, -22))
	_tick(st, 1.0)
	_check(not bool(st.line_entered), "entered before exchange_done")

	# ---------------------------------------------------------------------
	# 2. Witnessed intro while the player keeps control; voices are living.
	# ---------------------------------------------------------------------
	st.exchange_done = true
	_tick(st, 0.2)
	_check(bool(st.line_entered), "entry not detected after exchange_done")
	_check(int(st.line_intro) >= 1, "burst beat did not fire on entry")
	var rt: Dictionary = Relay.runtime(game)
	_check((rt.burst_jet as GPUParticles3D).emitting, "burst steam not visible")
	_check(game.camera_shake > 0.0 and game.camera_shake <= 0.35, "burst shake missing or excessive")
	var car_start := (rt.burst_car as Node3D).position
	_tick(st, 3.0)
	_check((rt.burst_car as Node3D).position.x > car_start.x + 10.0, "runaway capsule car did not move")
	_check(not bool(st.line_revealed), "revealed too early")
	_tick(st, 8.0)
	_check(bool(st.line_revealed), "voices never revealed as living")
	_check(game.story_flags.has("line_living") and game.story_flags.has("line_enter"), "intro journal entries missing")
	g = Relay.guide(st)
	_check(str(g.text).contains("ROUTE THE LUNG"), "post-reveal guide should point to the routing table: %s" % str(g))
	var snap_intro := _json(st)
	_check(int(snap_intro.line_intro) == Relay.INTRO_TIMES.size(), "intro progress not saved")

	# Default Caelen voice: speaks, not taps.
	_place(Vector3(42, 0, -44.6))
	var tp := Relay.interact(game, false)
	_check(tp.contains("SPEAK INTO THE SORTERS"), "voiced tube prompt wrong: %s" % tp)
	Relay.interact(game, true)
	_check((st.line_heard as Array).has("sorters"), "tube use not recorded")

	# ---------------------------------------------------------------------
	# 3. Route + lift: visible floor mains, cage rises, crew walks out.
	# ---------------------------------------------------------------------
	_check(Relay.route_color(game, "sorters") == Relay.BRASS_DIM, "idle main should be dim brass")
	_use(st, Relay.SELECTOR)
	_check(str(st.line_route) == "sorters", "selector first route should be sorters")
	_check(Relay.route_color(game, "sorters") == Relay.ROUTE_TEAL, "routed main did not light teal")
	_check(str(Relay.guide(st).text).contains("OPEN THE LUNG"), "guide should point at the lung lever")
	_place(Relay.GATE_PANEL)
	_check(Relay.interact(game, false).contains("STILL HOLDS PRESSURE"), "gate should refuse while lifts remain")
	var col: Node3D = rt.lung_column
	var col_h := col.scale.y
	await _lift_with_check(st, rt, "sorters")
	_check(col.scale.y < col_h, "lung column did not drop with the spent lift")
	_check(Relay.route_color(game, "sorters") == Relay.LIFT_GOLD, "lifted main not gold")
	var figs: Array = rt.figures
	_check(figs.size() == int(Relay.POCKETS.sorters.count), "sorters did not climb out (%d)" % figs.size())
	_tick(st, 6.0)
	var f0: Dictionary = figs[0]
	var mid := (f0.node as Node3D).position
	_check(mid.x < 40.0, "sorters should skirt the routing table on the west lane (x %.1f)" % mid.x)
	_tick(st, 16.0)
	_check((f0.node as Node3D).position.distance_to(f0.target) < 0.3, "rescued sorter did not walk to the muster")

	# Second lift, then the line runs dry.
	_lift(st, "runners")
	_check(int(st.line_charges) == 0 and (st.line_lifted as Array).size() == 2, "second lift state wrong")
	_check(bool(st.line_dry_heard), "dry-line beat did not play")
	g = Relay.guide(st)
	_check(str(g.text).contains("REGISTER MAIN") and str(g.text).contains("SEAL"), "dry guide wrong (no Nell): %s" % str(g))
	_place(Relay.CROSS_FEED)
	_check(Relay.interact(game, false).contains("SEIZED"), "cross-feed should be seized without Nell")
	_use(st, Relay.SIGNAL_DESK)
	_check(not bool(st.line_nell_called), "dead fitters' line should not call Nell")
	_place(Relay.LUNG_LEVER)
	_check(Relay.interact(game, false).contains("EMPTY"), "empty lung prompt missing")

	# ---------------------------------------------------------------------
	# 4. Save mid-dilemma, remount: cages up, crews at muster, mains coloured.
	# ---------------------------------------------------------------------
	var saved := _json(st)
	st = await _mount(saved)
	rt = Relay.runtime(game)
	_check(is_equal_approx((rt.cages.sorters.node as Node3D).position.y, 0.0), "lifted cage not restored up")
	_check((rt.cages.clerks.node as Node3D).position.y < -4.0, "unlifted cage not restored below")
	_check((rt.figures as Array).size() == 8, "restored rescued count wrong (%d)" % (rt.figures as Array).size())
	_check(Relay.route_color(game, "runners") == Relay.LIFT_GOLD, "restored main colour wrong")
	_check(int(st.line_intro) == Relay.INTRO_TIMES.size(), "intro replayed after reload")

	# Suspended outside its chapter.
	game.chapter_id = "ch6_register"
	var t0 := float(rt.time)
	_tick(st, 1.0)
	_check(is_equal_approx(float(rt.time), t0), "relay stepped outside its chapter")
	game.chapter_id = CH

	# ---------------------------------------------------------------------
	# 5. Commit: seal the line leaving the clerks. Gate opens, state set.
	# ---------------------------------------------------------------------
	var prompt := _use(st, Relay.GATE_PANEL)
	_check(prompt.contains("LEAVE THE WARRANT CLERKS") and prompt.contains("CANNOT BE UNDONE"), "seal prompt wrong: %s" % prompt)
	_check(bool(st.line_done) and str(st.line_choice) == "left_clerks", "left_clerks completion wrong: %s / %s" % [str(st.line_done), str(st.line_choice)])
	_check(str(st.line_lost) == "clerks" and Relay.route_color(game, "clerks") == Relay.LOST_RED, "lost well not marked")
	_check(_journal("line_left_clerks").contains("clerks"), "left_clerks journal missing")
	_check(_journal("line_left_clerks").contains("Nobody on the gantry"), "quiet echo missing")
	_tick(st, Relay.GATE_SECONDS + 0.5)
	await _frames(3)
	_check(_ray(Vector3(52, 1.2, -1), Vector3(52, 1.2, 5)).is_empty(), "outfall not open after line_done")
	_check(_ray(Vector3(49, 1.2, -1), Vector3(49, 1.2, 5)).is_empty(), "outfall not open at x49")
	_check(_ray(Vector3(55, 4.5, -1), Vector3(55, 4.5, 5)).is_empty(), "outfall headroom blocked")
	g = Relay.guide(st)
	_check(str(g.text).contains("RIDE BACK") and absf((g.target as Vector3).z - 2.0) < 0.5, "done guide wrong: %s" % str(g))
	_use(st, Relay.GATE_PANEL)
	_check(str(st.line_choice) == "left_clerks", "completion repeated or changed")
	_check(JSON.parse_string(JSON.stringify(st)) is Dictionary, "state not JSON-safe")
	var reload := await _mount(_json(st))
	_check(game.enemies.is_empty(), "hollowed respawned after the line settled")
	await _frames(2)
	_check(_ray(Vector3(52, 1.2, -1), Vector3(52, 1.2, 5)).is_empty(), "outfall shut again after reload")
	_check(bool(reload.line_done), "done lost on reload")

	# ---------------------------------------------------------------------
	# 6. Nell + mute Caelen (Orchard root): remote help, everyone saved.
	# ---------------------------------------------------------------------
	st = await _mount({"exchange_done": true, "nell_saved": true}, "caelen")
	rt = Relay.runtime(game)
	_place(Vector3(36, 0, -22))
	_tick(st, 11.0)
	_check(bool(st.line_revealed), "reveal (mute run)")
	_place(Vector3(73.0, 0, -36.0))
	tp = Relay.interact(game, false)
	_check(tp.contains("TAP ON THE RUNNERS"), "mute Caelen should tap, not speak: %s" % tp)
	_lift(st, "sorters")
	_lift(st, "clerks")
	g = Relay.guide(st)
	_check(str(g.text).contains("FITTERS"), "guide should send to Nell's line: %s" % str(g))
	_place(Relay.CROSS_FEED)
	_check(Relay.interact(game, false).contains("RING THE FITTERS"), "cross-feed should ask for the fitter first")
	_use(st, Relay.SIGNAL_DESK)
	_check(bool(st.line_nell_called) and game.story_flags.has("line_nell"), "Nell did not answer")
	_check(str(Relay.guide(st).text).contains("CROSS-FEED"), "guide should point to the cross-feed")
	_use(st, Relay.CROSS_FEED)
	_check(bool(st.line_nell_feed) and int(st.line_charges) == 1, "cross-feed did not add a lift")
	_use(st, Relay.CROSS_FEED)
	_check(int(st.line_charges) == 1, "cross-feed added twice")
	_lift(st, "runners")
	_check(Relay._remaining(st).is_empty(), "all wells should be lifted")
	_check(str(Relay.guide(st).text).contains("SEAL THE RELAY"), "final guide wrong")
	prompt = _use(st, Relay.GATE_PANEL)
	_check(prompt.contains("SEAL THE RELAY AND OPEN"), "all-saved seal prompt wrong: %s" % prompt)
	_check(str(st.line_choice) == "all_nell" and not bool(st.line_archive_burned), "all_nell outcome wrong: %s" % str(st.line_choice))
	_check(_journal("line_all_nell").contains("Nell"), "Nell echo missing")
	_check(_journal("line_enter") != "", "entry journal missing in mute run")

	# ---------------------------------------------------------------------
	# 7. No Nell, the archive, public Hesk record; fight + steam valve.
	# ---------------------------------------------------------------------
	st = await _mount({"exchange_done": true, "nell_saved": false}, "ilse", [Hesk.PUBLIC])
	rt = Relay.runtime(game)
	_place(Vector3(36, 0, -22))
	_tick(st, 11.0)
	var hollow: CharacterBody3D = null
	for e: Variant in game.enemies:
		if is_instance_valid(e) and str((e as Node).get_meta("id", "")) == "relay_hollow_1":
			hollow = e
	_check(hollow != null, "gantry hollow missing")
	if hollow:
		var hp0 := int(hollow.get_meta("hp"))
		hollow.set_meta("stagger", 0.0)
		prompt = _use(st, Relay.STEAM_VALVE)
		_check(prompt.contains("BLOW THE EAST MAINS"), "steam valve prompt wrong: %s" % prompt)
		_tick(st, 0.5)
		_check(float(hollow.get_meta("stagger")) > 0.5, "steam did not stagger the gantry hollow")
		_check(int(hollow.get_meta("hp")) == hp0, "steam should not harm the hollowed")
		_check((rt.gantry_jets[0] as GPUParticles3D).emitting, "gantry steam not visible")
		_tick(st, 8.0)
		_check(not (rt.gantry_jets[0] as GPUParticles3D).emitting, "gantry steam never stopped")
	_lift(st, "runners")
	_lift(st, "clerks")
	prompt = _use(st, Relay.REGISTER_MAIN)
	_check(prompt.contains("BURNS THE ARCHIVE") and prompt.contains("CANNOT BE UNDONE"), "archive prompt wrong: %s" % prompt)
	_check(bool(st.line_archive_burned) and int(st.line_charges) == 1, "archive did not add a lift")
	var cap_mat := (rt.archive_racks[0] as Node3D).get_meta("cap_mat") as StandardMaterial3D
	_check(cap_mat.albedo_color == Relay.LOST_RED, "archive racks did not visibly burn")
	_check(_journal("line_archive").contains("Pip Hesk"), "public Hesk record should be named in the archive echo")
	_use(st, Relay.REGISTER_MAIN)
	_check(int(st.line_charges) == 1, "archive burned twice")
	# Kill a hollow: the quiet echo should drop.
	st.dead.append("relay_hollow_2")
	_lift(st, "sorters")
	_use(st, Relay.GATE_PANEL)
	_check(str(st.line_choice) == "all_archive", "all_archive outcome wrong: %s" % str(st.line_choice))
	_check(not bool(st.line_quiet) and not _journal("line_all_archive").contains("Nobody on the gantry"), "quiet echo should drop after a kill")
	_check(_journal("line_all_archive").contains("Pip"), "public Hesk muster echo missing")

	# ---------------------------------------------------------------------
	# 8. Private Hesk: never named; children left behind.
	# ---------------------------------------------------------------------
	st = await _mount({"exchange_done": true}, "", [Hesk.PRIVATE])
	_place(Vector3(36, 0, -22))
	_tick(st, 11.0)
	_place(Vector3(73.0, 0, -6.0))
	Relay.interact(game, true)
	_lift(st, "sorters")
	_lift(st, "clerks")
	_use(st, Relay.REGISTER_MAIN)
	_check(_journal("line_archive").contains("never in it") and not _journal("line_archive").contains("Pip"), "private Hesk leaked in archive echo")
	# Archive gave a lift but we seal anyway? No: a charge remains, the gate refuses.
	_place(Relay.GATE_PANEL)
	_check(Relay.interact(game, false).contains("STILL HOLDS PRESSURE"), "gate should refuse with an unspent lift")
	_lift(st, "runners")
	_use(st, Relay.GATE_PANEL)
	_check(str(st.line_choice) == "all_archive", "private run outcome wrong")
	for j: Dictionary in game.journal_entries:
		_check(not str(j.body).contains("Pip"), "private Hesk name leaked in %s" % str(j.id))

	# Left the runners: choice string.
	st = await _mount({"exchange_done": true}, "")
	_place(Vector3(36, 0, -22))
	_tick(st, 11.0)
	_lift(st, "sorters")
	_lift(st, "clerks")
	_use(st, Relay.GATE_PANEL)
	_check(str(st.line_choice) == "left_runners", "left_runners outcome wrong: %s" % str(st.line_choice))

	if failures.is_empty():
		print("RELAY LINE TEST PASSED")
		quit(0)
	else:
		printerr("RELAY LINE TEST FAILED: %d" % failures.size())
		quit(1)


func _lift_with_check(st: Dictionary, rt: Dictionary, id: String) -> void:
	var cage: Node3D = rt.cages[id].node
	var before := int(st.line_charges)
	var prompt := _use(st, Relay.LUNG_LEVER)
	_check(prompt.begins_with("[ E ] OPEN THE LUNG"), "lever prompt: %s" % prompt)
	_check(int(st.line_charges) == before - 1, "lift charge spend wrong")
	_check(cage.position.y < -4.0, "cage should start below")
	_tick(st, Relay.CAGE_SECONDS * 0.5)
	_check(cage.position.y > -4.0 and cage.position.y < 0.0, "cage not mid-rise (%.2f)" % cage.position.y)
	_place(Relay.LUNG_LEVER)
	_check(Relay.interact(game, false).contains("RISING") or int(st.line_charges) == 0 or str(st.line_route).is_empty(), "lever should not re-lift mid-rise")
	_tick(st, Relay.CAGE_SECONDS * 0.6)
	_check(is_equal_approx(cage.position.y, 0.0), "cage did not reach the hall floor")
