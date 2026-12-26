extends SceneTree

## Regression for Torin's empty camp and the reunion at the gearbox (Chapter I).
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Court = preload("res://scripts/chapters/chapter_1_court.gd")
const SaveSystem = preload("res://scripts/save_system.gd")
const Rhyme = preload("res://scripts/torin_rhyme.gd")
const Promise = preload("res://scripts/chapters/court_promise.gd")

const BESIDE := Vector3(-4.2, 0.1, -13.6)
const AT_CRANK := Vector3(-5.4, 0.1, -15.0)
const ACROSS := Vector3(0, 0.1, 0)
const ROUTES := {Promise.CHALK: Rhyme.CHALKED, Promise.HUM: Rhyme.HUMMED, Promise.SILENCE: ""}
const SHOWN := {Promise.CHALK: "promise_slate", Promise.HUM: "promise_bowl", Promise.SILENCE: "promise_boot"}

var game
var lines: Array[String] = []
var checks := 0
var court_steps := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	court_steps = FileAccess.get_file_as_string("res://scripts/chapters/chapter_1_court.gd").contains("CourtPromise.step(")
	create_timer(120.0).timeout.connect(func() -> void:
		printerr("FAIL: timed out")
		quit(1))
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	game.narrative.line_started.connect(func(id: String) -> void: lines.append(id))
	await _frames(3)
	TestAudio.install(game)

	_camp_is_lived_in_until_he_leaves()
	_he_carries_it_there()
	for picked: String in ROUTES:
		for wet: bool in [false, true]:
			_reunion(picked, wet)
	_dry_then_wet()
	_interrupted_beat_returns()
	_lock_and_crank_keep_the_key()
	_siege_takes_him_back()
	await _survives_save()
	_later_stages_and_old_saves()
	_check(game.story_director.get_diagnostics().is_empty(), str(game.story_director.get_diagnostics()))

	game.audio_3d.stop_all()
	await _frames(6)
	game.free()
	game = null
	await _frames(3)
	print("COURT PROMISE PASS: %d checks" % checks)
	quit()

func _camp_is_lived_in_until_he_leaves() -> void:
	_mount(Promise.CHALK, {"has_lever": false})
	_advance(0.5)
	for id: String in SHOWN:
		_check(not _prop(SHOWN[id]).visible, "Nothing at the gearbox before he goes")
	_check(_node("torin_rhyme_slate/slate_board").visible and _node("camp_bowl").visible, "Camp untouched")
	_at(Promise.BOWL)
	_check(Promise.interact(game).is_empty(), "No empty-camp prompt while he is home")
	_at(BESIDE)
	_check(Promise.interact(game).is_empty(), "No reunion prompt without him")

func _he_carries_it_there() -> void:
	_mount(Promise.CHALK, {"has_lever": false})
	_at(ACROSS)
	game._state().has_lever = true
	_advance(12.0)
	var torin: Node3D = game.story_director.get_actor("torin")
	_check(torin.global_position.distance_to(Promise.GEARBOX) > 4.0, "Still walking")
	var slate := _prop("promise_slate")
	_check(slate.visible and slate.global_position.distance_to(torin.global_position) < 1.6, "The slate walks with him")
	_check(not _node("torin_rhyme_slate/slate_board").visible, "and is gone from the easel")
	_at(BESIDE)
	_check(Promise.interact(game).is_empty(), "No prompt until he arrives")
	_at(Vector3(0, 0.1, 20))
	_advance(50.0)
	_check(torin.global_position.distance_to(Promise.GEARBOX) < 0.1, "The Court's relocation still completes")
	_check(slate.global_position.distance_to(Vector3(-6.25, 0.36, -15.95)) < 0.05, "The slate is set down")

func _reunion(picked: String, wet: bool) -> void:
	var tag := "%s wet=%s" % [picked, wet]
	_mount(picked, {"has_lever": true, "cistern_raised": wet, "gearbox_unpicked": true})
	var st: Dictionary = game._state()
	_at(Promise.BOWL)
	_advance(0.1)
	_check(Promise.interact(game).contains("TORIN’S PLACE"), tag)
	Promise.interact(game, true)
	_check(st.get(Promise.KEY_CAMP, false) and Promise.interact(game).is_empty(), tag)
	_check(_node("camp_bowl").visible == (picked != Promise.HUM), tag)
	_check(_node("torin_rhyme_slate/slate_board").visible == (picked != Promise.CHALK), tag)
	for id: String in SHOWN:
		_check(_prop(SHOWN[id]).visible == (id == picked), tag + " shows only " + picked)
	_at(ACROSS)
	_advance(8.0)
	_check(lines.has("c1.tor.promise_attempt_" + picked) and st.get(Promise.KEY_ATTEMPT, false), tag + str(lines))
	_at(BESIDE)
	_advance(12.0)
	_check(lines.has("c1.tor.promise_met_" + ("wet" if wet else "dry")), tag + str(lines))
	_check(st.get(Promise.KEY_MET, false) and st.get(Promise.KEY_WET_FIRST, not wet) == wet, tag)
	_check(not lines.has("c1.tor.promise_pressure"), tag + " no reference to another order")
	# The aid: one look for the slate and the boot, three taps for the bowl.
	for i in (Promise.TAPS if picked == Promise.HUM else 1):
		_check(not Promise.interact(game).is_empty() and not st.get(Promise.KEY_AID, false), tag)
		Promise.interact(game, true)
	_check(st.get(Promise.KEY_AID, false) and Promise.interact(game).is_empty(), tag + " last step waits for the crank")
	_advance(8.0)
	_check(lines.any(func(id: String) -> bool: return id.begins_with("c1.tor.promise_aid_" + picked)), tag + str(lines))
	st.lever_inserted = true
	_advance(1.0)
	_check(not Promise.interact(game).is_empty(), tag)
	Promise.interact(game, true)
	_check(st.get(Promise.KEY_HAND, false) and Promise.interact(game).is_empty(), tag + " then Torin's own dialogue has the key")
	_advance(6.0)
	_check(lines.has("c1.tor.promise_hand_" + picked), tag + str(lines))
	_check(int(st.siege_stage) == 0 and not st.gate_open and game.npc_nodes.has(_ctx().torin_entry), tag)

func _dry_then_wet() -> void:
	_mount(Promise.HUM, {"has_lever": true})
	_at(BESIDE)
	_advance(9.0)
	_check(lines.has("c1.tor.promise_met_dry"), str(lines))
	game._state().cistern_raised = true
	_mark("cistern_sluice")
	_mark("cistern_high_water")
	_advance(9.0)
	_check(lines.count("c1.tor.promise_pressure") == 1 and game._state().get(Promise.KEY_PRESSURE, false), str(lines))
	_advance(9.0)
	_check(lines.count("c1.tor.promise_pressure") == 1, "Said once")
	var rod := _prop("ram_rod")
	var low := INF
	var high := -INF
	for i in 90:
		_advance(0.05)
		low = minf(low, rod.position.y)
		high = maxf(high, rod.position.y)
	_check(high - low > 0.3, "A charged ram strokes")

func _interrupted_beat_returns() -> void:
	_mount(Promise.SILENCE, {"has_lever": true})
	_at(BESIDE)
	_advance(2.0)
	_check(lines.count("c1.tor.promise_met_dry") == 1, str(lines))
	game.narrative.cancel_group(Promise.GROUP)
	_check(not game._state().get(Promise.KEY_MET, false), "A cut-off line is not a reunion")
	_advance(10.0)
	_check(lines.count("c1.tor.promise_met_dry") == 2 and game._state().get(Promise.KEY_MET, false), str(lines))

func _lock_and_crank_keep_the_key() -> void:
	_mount(Promise.CHALK, {"has_lever": true})
	_advance(0.2)
	_at(AT_CRANK)
	_check(game._find_unpick_lock() == game.switch_node and Promise.interact(game).is_empty(), "The lock comes first")
	game._state().gearbox_unpicked = true
	_advance(0.2)
	_check(Promise.interact(game, true).is_empty(), "Then the crank seat")
	game._use()
	_check(game._state().lever_inserted, "The crank still seats")

func _siege_takes_him_back() -> void:
	_mount(Promise.CHALK, {"has_lever": true, "cistern_raised": true, "gearbox_unpicked": true})
	_at(BESIDE)
	_advance(2.0)
	var st: Dictionary = game._state()
	st.lever_inserted = true
	_check(game.story_director.start_sequence(Court.SEQ + "north_portcullis"), "Siege starts mid-reunion")
	_advance(1.0)
	_check(not game.narrative.is_group_live(Promise.GROUP) and Promise.interact(game).is_empty(), "Optional talk yields")
	var torin: Dictionary = _ctx().torin_entry
	_check(str(torin.rig.get_meta("gesture")) == "crank", "Torin cranks")
	_advance(4.0)
	_check(int(st.siege_stage) == 1 and lines.has("c1.tor.16"), str(lines))
	_check(not st.get(Promise.KEY_MET, false) and _prop("promise_slate").visible, "Evidence stays without inventing a meeting")

func _survives_save() -> void:
	_mount(Promise.HUM, {"has_lever": true, "gearbox_unpicked": true})
	_at(BESIDE)
	_advance(0.2)
	Promise.interact(game, true)
	Promise.interact(game, true)
	_check(SaveSystem.write_save(game, false), "Save written")
	game._load_game(false)
	await _frames(2)
	_wire()
	_advance(0.2)
	_at(BESIDE)
	var st: Dictionary = game._state()
	_check(int(st.get(Promise.KEY_TAPS, 0)) == 2 and Promise.interact(game).contains("2 OF 3"), Promise.interact(game))
	_check(_prop("promise_bowl").position.distance_to(Vector3(-4.35, 0.05, -15.5)) < 0.05, "Restored in place")
	Promise.interact(game, true)
	_check(st.get(Promise.KEY_AID, false), "Finishes after a reload")

func _later_stages_and_old_saves() -> void:
	for extra: Dictionary in [{"siege_stage": 2}, {"gate_open": true}, {"torin_hollowed": true}]:
		var flags := {"has_lever": true, "lever_inserted": true, "cistern_raised": true}
		flags.merge(extra)
		_mount(Promise.CHALK, flags)
		_at(BESIDE)
		var gesture := str(_ctx().torin_entry.rig.get_meta("gesture"))
		_check(Promise.interact(game).is_empty(), str(extra))
		var c: Dictionary = game.level_root.get_meta("court_ctx")
		for i in 60:
			Promise.step(game, game._state(), c, 0.05)
			game.narrative.tick(0.05)
		_check(_prop("promise_slate").visible, str(extra) + " keeps what he carried")
		_check(str(_ctx().torin_entry.rig.get_meta("gesture")) == gesture, str(extra) + " leaves his pose alone")
		_check(not lines.any(func(id: String) -> bool: return id.begins_with("c1.tor.promise")), str(lines))
		_check(not game._state().has(Promise.KEY_MET), "Unknown stays unknown")

# --- Helpers ------------------------------------------------------------------

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL: ", message)
		quit(1)
		assert(false, message)

func _ctx() -> Dictionary:
	return game.level_root.get_meta("court_ctx")

func _node(path: String) -> Node3D:
	return game.level_root.get_node(path)

func _prop(prop_name: String) -> Node3D:
	return _node("court_promise/" + prop_name)

func _wire() -> void:
	# A no-op once the Court builds the module itself.
	Promise.build(game, game.level_root, game._state(), _ctx())

func _mark(seq: String) -> void:
	game.story_director._completed[Court.SEQ + seq] = true

func _mount(picked: String, flags: Dictionary) -> void:
	game.narrative.clear_dialogue()
	for flag: String in [Rhyme.CHALKED, Rhyme.HUMMED, Rhyme.SIEGE_ECHO, "court_promise_kept"]:
		game.story_flags.erase(flag)
	if not str(ROUTES[picked]).is_empty():
		game.story_flags.append(ROUTES[picked])
	var st := Registry.default_state("ch1_court")
	st.coldopen_done = true
	st.basin_checkpoint_done = true
	st.merge(flags, true)
	st.dead = Court.SPAWNS.keys()
	var done: Array[String] = ["torin_camp", "cloister_breach", "torin_rhyme"]
	if bool(st.has_lever):
		done.append("ossuary_blackout")
	for seq: String in done:
		st.story_world.completed_sequences[Court.SEQ + seq] = true
	game.level_states["ch1_court"] = st
	game._load_chapter("ch1_court", true, false)
	for enemy: CharacterBody3D in game.enemies.duplicate():
		game._damage_enemy(enemy, 999)
	game.enemies.clear()
	_wire()
	game.narrative.clear_dialogue()
	lines.clear()

func _at(p: Vector3) -> void:
	game.player.global_position = p
	game.player.velocity = Vector3.ZERO

func _advance(seconds: float) -> void:
	var remaining := seconds
	while remaining > 0.000001:
		var delta := minf(0.05, remaining)
		remaining -= delta
		game.elapsed += delta
		game.story_director.step_physics(delta)
		Court.step(game, delta)
		# Drives the module by hand until the Court does.
		Promise.step(game, game._state(), _ctx(), 0.0 if court_steps else delta)
		game.narrative.tick(delta)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
