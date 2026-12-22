extends SceneTree

## Headless regression for the Living Quay depth layer: data contracts, the
## depth bus signals, optional bonded stores in Chapter IV, Brand's audible
## context data, silent hydration, old v2 saves, checkpoints and restarts.

const SaveSystem = preload("res://scripts/save_system.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const WATCH_PATH := "res://data/depth/watch.json"
const BONDED_PATH := "res://data/depth/bonded.json"
const BRAND_PATH := "res://data/depth/brand.json"
const ROUTES := ["weight", "frost", "force"]
const PREDICATES := ["trust", "threat", "carrying", "public_hesk", "solved"]

var game
var fails: Array[String] = []
var world_events: Array = []
var solved_events: Array = []
var bus_noise: Array = []


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		printerr("LIVING QUAY TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
		printerr("LIVING QUAY CHECK FAILED: ", what)


func _read_json(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	_check(not text.is_empty(), "%s is readable" % path)
	return JSON.parse_string(text)


# --- Signal log ---------------------------------------------------------------

func _on_world_changed(key: Variant, value: Variant) -> void:
	world_events.append({"key": key, "value": value})


func _on_puzzle_solved(id: Variant) -> void:
	solved_events.append(id)


func _on_noise_emitted(pos: Variant, radius: Variant, strength: Variant) -> void:
	bus_noise.append({"pos": pos, "radius": radius, "strength": strength})


func _clear_events() -> void:
	world_events.clear()
	solved_events.clear()
	bus_noise.clear()


func _bonded_world_events() -> Array:
	var hits: Array = []
	for event: Dictionary in world_events:
		var key := str(event.get("key", "")).to_lower()
		if key.contains("bonded") or key.contains("brand"):
			hits.append(event)
	return hits


func _bind_bus(g) -> bool:
	var bus: Variant = g.get("depth_bus")
	if not is_instance_valid(bus):
		_check(false, "game.depth_bus is present")
		return false
	var ok := true
	for sig_name: String in ["world_changed", "puzzle_solved", "noise_emitted"]:
		if not bus.has_signal(sig_name):
			_check(false, "depth_bus declares signal %s" % sig_name)
			ok = false
	if bus.has_signal("world_changed"):
		bus.connect("world_changed", _on_world_changed)
	if bus.has_signal("puzzle_solved"):
		bus.connect("puzzle_solved", _on_puzzle_solved)
	if bus.has_signal("noise_emitted"):
		bus.connect("noise_emitted", _on_noise_emitted)
	return ok


# --- Game helpers -------------------------------------------------------------

func _spawn_game():
	var g = preload("res://main.tscn").instantiate()
	g.ready.connect(func() -> void: g.set_physics_process(false))
	root.add_child(g)
	await process_frame
	preload("res://tests/smoke.gd").TestAudio.install(g)
	g.set_physics_process(false)
	_bind_bus(g)
	await physics_frame
	return g


func _dispose_game() -> void:
	if not is_instance_valid(game):
		return
	if game.get("audio_3d") != null and game.audio_3d.has_method("stop_all"):
		game.audio_3d.stop_all()
	game.queue_free()
	game = null
	for i in 2:
		await process_frame


func _world(st: Dictionary) -> Dictionary:
	var w: Variant = st.get("story_world")
	if w is Dictionary:
		return w
	return {}


func _set_world(st: Dictionary, values: Dictionary) -> void:
	if not st.get("story_world") is Dictionary:
		st["story_world"] = {}
	(st.story_world as Dictionary).merge(values, true)


func _mount(state_override: Dictionary = {}) -> Dictionary:
	var st := Registry.default_state("ch4_hollow")
	st.merge(state_override, true)
	game.level_states["ch4_hollow"] = st
	_clear_events()
	game._load_chapter("ch4_hollow", false, false)
	await physics_frame
	await physics_frame
	return game._state()


func _act(action: String) -> bool:
	if not game.has_method("_bonded_action"):
		_check(false, "game._bonded_action exists")
		return false
	var result: Variant = game._bonded_action(action)
	_check(result is bool, "_bonded_action(%s) returns bool" % action)
	return bool(result)


func _check_world_defaults(st: Dictionary, label: String) -> void:
	var w := _world(st)
	_check(w.get("brand_trust") is int and w.get("brand_trust") == 0, "%s brand_trust starts int 0" % label)
	_check(w.get("brand_memory") is String and w.get("brand_memory") == "", "%s brand_memory starts empty string" % label)
	_check(w.get("bonded_stage") is int and w.get("bonded_stage") == 0, "%s bonded_stage starts int 0" % label)
	_check(w.get("bonded_method") is String and w.get("bonded_method") == "", "%s bonded_method starts empty string" % label)
	_check(w.get("bonded_solved") is bool and w.get("bonded_solved") == false, "%s bonded_solved starts false" % label)


func _check_no_seal(st: Dictionary, label: String) -> void:
	for source: Array in [["state", st], ["story_world", _world(st)]]:
		var bag: Dictionary = source[1]
		for key: Variant in bag:
			if str(key).to_lower().contains("seal"):
				var value: Variant = bag[key]
				var granted := false
				if value is bool:
					granted = bool(value)
				elif value is int or value is float:
					granted = float(value) != 0.0
				elif value is String:
					granted = not (value as String).is_empty()
				_check(not granted, "%s grants no seal field (%s.%s)" % [label, source[0], key])


# --- Data contracts -----------------------------------------------------------

func _test_data() -> void:
	# watch.json
	var watch: Variant = _read_json(WATCH_PATH)
	_check(watch is Dictionary, "watch.json is a JSON object")
	if watch is Dictionary:
		var expected := {"hearing": 24.0, "search_seconds": 4.0, "flank_distance": 3.5, "flank_cooldown": 6.0}
		for key: String in expected:
			_check(watch.has(key) and float(watch[key]) == expected[key], "watch.json %s == %s" % [key, expected[key]])
		_check(watch.size() == expected.size(), "watch.json has exactly the four watch tuning keys")

	# bonded.json
	var bonded: Variant = _read_json(BONDED_PATH)
	_check(bonded is Dictionary, "bonded.json is a JSON object")
	if bonded is Dictionary:
		var expected := {"weight": [0, 1], "frost": [0, 1], "force": [0, 1], "winch": [1]}
		for key: String in expected:
			var got: Variant = bonded.get(key)
			var ok := got is Array and (got as Array).size() == (expected[key] as Array).size()
			if ok:
				for i in (expected[key] as Array).size():
					ok = ok and int(got[i]) == int(expected[key][i])
			_check(ok, "bonded.json %s == %s" % [key, str(expected[key])])
		_check(bonded.size() == expected.size(), "bonded.json has exactly four store routes")

	# brand.json
	var brand: Variant = _read_json(BRAND_PATH)
	_check(brand is Array and not (brand as Array).is_empty(), "brand.json is a non-empty array")
	if brand is Array:
		var ids := {}
		var hint_lines := 0
		var plain_lines := 0
		for entry: Variant in brand:
			if not entry is Dictionary:
				_check(false, "brand.json entry is an object")
				continue
			var e: Dictionary = entry
			var eid := str(e.get("id", ""))
			_check(not eid.is_empty() and not ids.has(eid), "brand.json unique non-empty id (%s)" % eid)
			ids[eid] = true
			_check(e.get("speaker") is String and not str(e.get("speaker", "")).is_empty(), "brand.json %s speaker" % eid)
			_check(e.get("speaker") is String and str(e.get("speaker", "")).contains("Brand"), "brand.json %s speaker is Brand" % eid)
			_check(e.get("line") is String and not str(e.get("line", "")).is_empty(), "brand.json %s line" % eid)
			_check(not str(e.get("line", "")).to_lower().contains("hesk"), "brand.json %s line omits the Hesk name" % eid)
			_check(not str(e.get("speaker", "")).to_lower().contains("hesk"), "brand.json %s speaker omits the Hesk name" % eid)
			var when: Variant = e.get("when")
			_check(when is Dictionary, "brand.json %s when is a Dictionary" % eid)
			if when is Dictionary:
				for key: Variant in when:
					_check(str(key) in PREDICATES, "brand.json %s predicate %s allowed" % [eid, str(key)])
				if when.has("trust"):
					var trust: Variant = when["trust"]
					var whole := (trust is int) or (trust is float and float(trust) == floorf(float(trust)))
					_check(whole and float(trust) >= -1.0 and float(trust) <= 1.0, "brand.json %s trust in -1..1 int" % eid)
				for flag: String in ["threat", "carrying", "public_hesk", "solved"]:
					if when.has(flag):
						_check(when[flag] is bool, "brand.json %s %s is bool" % [eid, flag])
			var effects: Variant = e.get("effects")
			_check(effects is Array, "brand.json %s effects is an Array" % eid)
			if effects is Array:
				var ok := (effects as Array).is_empty()
				if (effects as Array).size() == 1 and effects[0] == "hint":
					ok = true
					hint_lines += 1
				elif (effects as Array).is_empty():
					plain_lines += 1
				_check(ok, "brand.json %s effects are [] or ['hint'] only" % eid)
		_check(hint_lines > 0, "brand.json includes a nonreward hint line")
		_check(plain_lines > 0, "brand.json includes a plain line with empty effects")
		_check(brand.size() >= 4, "brand.json covers contextual Brand beats")


# --- Contracts and routes -----------------------------------------------------

func _test_initial_contracts() -> void:
	var defaults := Registry.default_state("ch4_hollow")
	_check_world_defaults(defaults, "registry default")
	_check(game.has_method("_bonded_action"), "game._bonded_action exists")
	var st: Dictionary = game._state()
	_check(st.get("story_world") is Dictionary, "ch4_hollow st.story_world is a Dictionary")
	_check_world_defaults(st, "initial state")
	var bus: Variant = game.get("depth_bus")
	if is_instance_valid(bus):
		for sig in [
			["world_changed", 2], ["puzzle_solved", 1], ["noise_emitted", 3]
		]:
			_check(bus.has_signal(sig[0]), "depth_bus signal %s" % sig[0])
			if bus.has_signal(sig[0]):
				var args: Array = (bus as Object).get_signal_list().filter(func(s: Dictionary) -> bool: return s.name == sig[0])
				if not args.is_empty():
					_check((args[0].args as Array).size() == sig[1], "depth_bus %s arity %d" % [sig[0], sig[1]])


func _test_invalid_actions() -> void:
	await _mount()
	_clear_events()
	var st: Dictionary = game._state()
	for action: String in ["", "bogus", "seal", "winch"]:
		_check(not _act(action), "invalid or out-of-order action '%s' is rejected" % action)
	_check_world_defaults(st, "after invalid actions")
	_check(_bonded_world_events().is_empty(), "invalid actions emit no world_changed")
	_check(solved_events.is_empty(), "invalid actions emit no puzzle_solved")
	_check(bus_noise.is_empty(), "invalid actions emit no noise_emitted")


func _test_routes() -> void:
	for method: String in ROUTES:
		await _mount()
		_clear_events()
		var st: Dictionary = game._state()

		# Method action: stage 0 -> 1, method selectable and mutable.
		_check(_act(method), "%s route accepted at stage 0" % method)
		var w := _world(st)
		_check(w.get("bonded_stage") == 1, "%s sets bonded_stage 1" % method)
		_check(w.get("bonded_method") == method, "%s sets bonded_method %s" % [method, method])
		_check(w.get("bonded_solved") == false, "%s alone does not solve" % method)
		_check(w.get("brand_trust") == 0 and w.get("brand_memory") == "", "%s leaves Brand fields untouched" % method)
		_check(not _bonded_world_events().is_empty(), "%s route emits world_changed" % method)
		_check(solved_events.is_empty(), "%s route waits for winch before puzzle_solved" % method)
		if method == "force":
			_check(bus_noise.size() == 1, "force gangway emits noise_emitted once")
			if bus_noise.size() == 1:
				var n: Dictionary = bus_noise[0]
				_check(n.pos is Vector3, "noise_emitted pos is a Vector3")
				_check(float(n.radius) > 0.0 and float(n.strength) > 0.0, "noise_emitted radius and strength positive")
				_check(not is_nan(float(n.radius)) and not is_inf(float(n.radius)), "noise_emitted radius finite")
		else:
			_check(bus_noise.is_empty(), "%s route is silent" % method)

		# Another stage-1 route can change the chosen method without advancing.
		var other: String = "frost" if method != "frost" else "weight"
		_clear_events()
		_check(_act(other), "%s can switch to %s at stage 1" % [method, other])
		_check(w.get("bonded_stage") == 1, "method switch keeps bonded_stage 1")
		_check(w.get("bonded_method") == other, "method switch updates bonded_method to %s" % other)
		_check(not _bonded_world_events().is_empty(), "method switch emits world_changed")

		# Winch at the far end: only stage 1 -> 2, solving once.
		_clear_events()
		_check(_act("winch"), "winch accepted at stage 1 (%s)" % method)
		_check(w.get("bonded_stage") == 2, "winch sets bonded_stage 2 (%s)" % method)
		_check(w.get("bonded_solved") == true, "winch sets bonded_solved true (%s)" % method)
		_check(w.get("bonded_method") == other, "winch keeps chosen bonded_method %s" % other)
		_check(bus_noise.is_empty(), "winch is quiet (%s)" % method)
		_check(solved_events.size() == 1, "winch emits puzzle_solved exactly once (%s)" % method)
		if solved_events.size() == 1:
			var pid := str(solved_events[0]).to_lower()
			_check(not pid.is_empty() and (pid.contains("bonded") or pid.contains("store")), "puzzle_solved id names the bonded stores (%s)" % str(solved_events[0]))
		_check(not _bonded_world_events().is_empty(), "winch emits world_changed for the solved state")

		# Solved is immutable: no method swap, no second winch, no duplicate events.
		_clear_events()
		for attempt: String in ["weight", "frost", "force", "winch"]:
			_check(not _act(attempt), "solved state rejects %s (%s)" % [attempt, method])
		_check(w.get("bonded_stage") == 2 and w.get("bonded_solved") == true, "solved state stays at stage 2 (%s)" % method)
		_check(w.get("bonded_method") == other, "solved method cannot change (%s)" % method)
		_check(_bonded_world_events().is_empty(), "solved state emits no repeated world_changed (%s)" % method)
		_check(solved_events.is_empty(), "solved state emits no duplicate puzzle_solved (%s)" % method)
		_check(bus_noise.is_empty(), "solved state emits no noise (%s)" % method)
		_check_no_seal(st, "%s route" % method)


# --- Hydration, legacy saves, checkpoint, restart ----------------------------

func _check_silent(label: String) -> void:
	_check(solved_events.is_empty(), "%s emits no puzzle_solved" % label)
	_check(_bonded_world_events().is_empty(), "%s emits no bonded world_changed" % label)
	_check(bus_noise.is_empty(), "%s emits no noise_emitted" % label)


func _test_silent_hydration() -> void:
	await _mount()
	_clear_events()
	var hydrated := Registry.default_state("ch4_hollow")
	_set_world(hydrated, {
		"brand_trust": 1,
		"brand_memory": "filed",
		"bonded_stage": 2,
		"bonded_method": "force",
		"bonded_solved": true,
	})
	game.level_states["ch4_hollow"] = hydrated
	game._load_chapter("ch4_hollow", false, false)
	await physics_frame
	await physics_frame
	if game.has_method("_update_puzzles"):
		game._update_puzzles(0.1)
		var st: Dictionary = game._state()
		var w := _world(st)
		_check(w.get("brand_trust") == 1 and w.get("brand_memory") == "filed", "hydration keeps Brand fields")
		_check(w.get("bonded_stage") == 2 and w.get("bonded_method") == "force" and w.get("bonded_solved") == true, "hydration keeps solved bonded stores")
	_check_silent("silent hydration")


func _legacy_state(with_old_world: bool) -> Dictionary:
	var old := {
		"customs_done": true,
		"shipyard_done": false,
		"lockyard_done": false,
		"barge_dark": false,
		"tide_time": 3.25,
		"tide_learned": true,
		"raft_y": 0.0,
		"ice_left": 0.0,
		"carrying": false,
		"quay_open": true,
	}
	if with_old_world:
		old["story_world"] = {"seraphina_mark": "", "completed_sequences": {}}
	return old


func _write_legacy_checkpoint(with_old_world: bool) -> bool:
	var data := SaveSystem.serialize_game(game)
	data["schema_version"] = 2
	data["chapter_id"] = "ch4_hollow"
	data["pos"] = [0.0, 0.08, 34.0]
	data["level_states"]["ch4_hollow"] = _legacy_state(with_old_world)
	return SaveSystem._write_json(SaveSystem.CHECKPOINT_PATH, data)


func _test_old_v2_saves() -> void:
	# Pre-depth saves without any story_world, read purely through normalization.
	_check(_write_legacy_checkpoint(false), "old v2 save written without story_world")
	var bare := SaveSystem.read_save(true)
	_check(not bare.is_empty(), "old v2 save without story_world still loads")
	if not bare.is_empty():
		var st_bare: Dictionary = bare.level_states.ch4_hollow
		_check_world_defaults(st_bare, "old v2 bare save")
		_check(st_bare.get("customs_done") == true and float(st_bare.get("tide_time")) == 3.25, "old v2 bare save keeps existing fields")

	# Pre-depth save that already had the older story_world keys.
	_check(_write_legacy_checkpoint(true), "old v2 save written with pre-depth story_world")
	var legacy := SaveSystem.read_save(true)
	_check(not legacy.is_empty(), "old v2 save with pre-depth story_world still loads")
	if not legacy.is_empty():
		_check_world_defaults(legacy.level_states.ch4_hollow, "old v2 story_world save")

	# Loading the old v2 checkpoint must hydrate silently.
	_clear_events()
	game._load_game(true)
	await physics_frame
	await physics_frame
	var st: Dictionary = game._state()
	_check_world_defaults(st, "loaded old v2 save")
	_check(game.chapter_id == "ch4_hollow", "old v2 save lands in ch4_hollow")
	_check(st.get("customs_done") == true and float(st.get("tide_time")) == 3.25, "old v2 load keeps existing fields")
	_check_no_seal(st, "old v2 save")
	_check_silent("old v2 checkpoint load")


func _test_checkpoint_and_restart() -> void:
	await _mount()
	_clear_events()
	var st: Dictionary = game._state()
	var w := _world(st)
	_set_world(st, {"brand_trust": 1, "brand_memory": "filed"})
	_check(_act("weight"), "checkpoint route weight")
	_check(_act("winch"), "checkpoint route winch")
	_check(w.get("bonded_solved") == true and w.get("bonded_stage") == 2, "checkpoint state solved")
	_check(SaveSystem.write_save(game, true), "checkpoint written")
	var saved := SaveSystem.read_save(true)
	_check(not saved.is_empty(), "checkpoint readable")
	if not saved.is_empty():
		var sw: Dictionary = saved.level_states.ch4_hollow.story_world
		_check(sw.get("brand_trust") == 1 and sw.get("brand_memory") == "filed", "checkpoint stores Brand fields")
		_check(sw.get("bonded_stage") == 2 and sw.get("bonded_method") == "weight" and sw.get("bonded_solved") == true, "checkpoint stores bonded fields")

	_clear_events()
	game._load_game(true)
	await physics_frame
	await physics_frame
	game._update_puzzles(0.1)
	st = game._state()
	w = _world(st)
	_check(w.get("brand_trust") == 1 and w.get("brand_memory") == "filed", "checkpoint load restores Brand fields")
	_check(w.get("bonded_stage") == 2 and w.get("bonded_method") == "weight" and w.get("bonded_solved") == true, "checkpoint load restores bonded fields")
	_check_silent("checkpoint load")

	# Three cold restarts over the same checkpoint: no duplicate events, solved stays sealed.
	for run in 3:
		await _dispose_game()
		game = await _spawn_game()
		_clear_events()
		game._load_game(true)
		await physics_frame
		await physics_frame
		game._update_puzzles(0.1)
		st = game._state()
		w = _world(st)
		_check(game.chapter_id == "ch4_hollow", "restart %d loads ch4_hollow" % (run + 1))
		_check(w.get("bonded_solved") == true and w.get("bonded_stage") == 2 and w.get("bonded_method") == "weight", "restart %d restores solved bonded stores" % (run + 1))
		_check(w.get("brand_trust") == 1 and w.get("brand_memory") == "filed", "restart %d restores Brand fields" % (run + 1))
		_check_silent("restart %d" % (run + 1))
		_clear_events()
		for attempt: String in ["weight", "frost", "force", "winch"]:
			_check(not _act(attempt), "restart %d solved state rejects %s" % [run + 1, attempt])
		_check_silent("restart %d repeat actions" % (run + 1))
		_check_no_seal(st, "restart %d" % (run + 1))


func _run() -> void:
	_test_data()
	game = await _spawn_game()
	if not is_instance_valid(game):
		_check(false, "game instance created")
		quit(1)
		return
	game._load_chapter("ch1_court", true, false)
	await physics_frame
	await _mount()
	_test_initial_contracts()
	await _test_invalid_actions()
	await _test_routes()
	await _test_silent_hydration()
	await _test_old_v2_saves()
	await _test_checkpoint_and_restart()
	await _dispose_game()
	if fails.is_empty():
		print("LIVING QUAY PASS: data contracts, bus signals, three bonded routes, invalid actions, noise, silent hydration, old v2 saves, checkpoint, 3 restarts")
		quit(0)
	else:
		printerr("LIVING QUAY FAILED: %d checks" % fails.size())
		quit(1)
