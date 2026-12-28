extends SceneTree

## One thing at a time: nobody speaks over a chapter's title, a person finishes a
## sentence before beginning the next scene, and nobody dies where Caelen is not.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const STEP := 1.0 / 60.0

var g
var clock := 0.0
var said: Array[Dictionary] = []
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func mount(id: String, over := {}) -> void:
	g._init_level_states()
	g.story_flags.clear()
	var st := Registry.default_state(id)
	st.merge(over, true)
	g.level_states[id] = st
	g.hp = g.max_hp
	g.narrative.clear_chapter()
	said.clear()
	g._load_chapter(id, true, true)
	g.pause_menu.hide()
	paused = false
	clock = 0.0
	for i in 2:
		await physics_frame


func pass_time(seconds: float, until := Callable()) -> bool:
	var end := clock + seconds
	while clock < end:
		if roundi(clock / STEP) % 6 == 0:
			await physics_frame
		clock += STEP
		g.elapsed += STEP
		g.hp = g.max_hp
		g.story_director.step_physics(STEP)
		g.narrative.set_gameplay_hud_visible(true)
		g.narrative.tick(STEP)
		g._update_puzzles(STEP)
		if until.is_valid() and until.call():
			return true
	return false


func at(line: String) -> float:
	for entry: Dictionary in said:
		if line in entry.line:
			return entry.at
	return -1.0


func _run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	TestAudio.install(g)
	g.set_physics_process(false)
	for i in 3:
		await physics_frame
	g.narrative.line_started.connect(func(_id: String) -> void:
		var line: Dictionary = g.narrative.get_active_line()
		said.append({"at": clock, "line": str(line.get("line", "")), "title": g.narrative.chapter_timer > 0.0}))
	await titles()
	await rim()
	await third_ward()
	await shield()
	await no_idle_waits()
	await furnace()
	print("PACE %s: %d checks, %d failed" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures else 0)


func titles() -> void:
	for id: String in ["ch7_relay", "ch10_breach", "ch12_house", "ch14_flesh", "ch15_watch"]:
		await mount(id)
		check(g.narrative.chapter_timer > 3.0, id + ": the title is up")
		await pass_time(6.0)
		check(not said.is_empty(), id + ": then somebody speaks")
		check(said.all(func(entry: Dictionary) -> bool: return not entry.title), id + ": nobody speaks over the title")


func rim() -> void:
	await mount("ch3_kiln")
	var seen := func() -> bool: return "FLOOD THE QUENCH" in str(g.labels.message.text)
	await pass_time(8.0)
	g.player.global_position = Vector3(0, 6.05, 15.5)
	check(await pass_time(60.0, seen), "III: she says where to go (%s)" % str(said.map(func(e: Dictionary) -> String: return "%.0f %s" % [e.at, e.line.left(24)])))
	print("  III: first words %.1f s, the task %.1f s" % [said[0].at if not said.is_empty() else -1.0, clock])
	check(not said.is_empty() and said[0].at < 6.0, "III: she does not wait twelve seconds to speak")
	check(clock < 47.0, "III: the task comes with the words about it")


func third_ward() -> void:
	await mount("ch2_tower", {"malcor_balcony_done": true, "nave_woken": true, "vestibule_shut": true, "wards": ["ward_1", "ward_2"]})
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 0.0
	g.player.global_position = Vector3(0, 6.1, -19)
	g._state().wards.append("ward_3")
	await pass_time(26.0)
	var last := at("Bring your hands")
	var next := at("Closer. My eyes")
	print("  II: his last word %.1f s, the next scene %.1f s" % [last, next])
	check(last > 0.0 and next > last, "II: Malcor finishes before he begins again")
	var testers := func() -> bool: return g.enemies.any(func(e: Node3D) -> bool: return str(e.get_meta("id")) == "tower_choir_exec")
	check(await pass_time(40.0, testers), "II: his testers come")
	check(at("Let them test you") > 0.0 and clock - at("We’ll finish what we started") < 9.0, "II: the fight starts as he turns to go (%.1f s)" % clock)
	check(is_instance_valid(g.story_director.get_actor("malcor_live")), "II: he is still on the stair when they rise")


func shield() -> void:
	await mount("ch2_tower", {"malcor_balcony_done": true, "nave_woken": true, "vestibule_shut": true})
	g.player.global_position = Vector3(0, .1, 14)
	g._enemy(Vector3(0, 0, 11.8), true, "shield_probe", false, "executioner")
	var e: CharacterBody3D = g.enemies[-1]
	await physics_frame
	g.head.look_at(e.global_position + Vector3.UP * 1.2)
	g.parry_window = 0.0
	var left: Array[int] = [int(e.get_meta("hp"))]
	for step in 3:
		g.axe_combo_step = step
		g._axe_contact()
		left.append(int(e.get_meta("hp")))
	check(left[0] - left[1] == 23 and left[1] - left[2] == 23, "a light blow glances off a shield (%s)" % str(left))
	check(left[2] - left[3] == 66 and left[3] > 0, "the heavy blow does not (%s)" % str(left))
	check(not e.get_meta("has_shield"), "three blows break the shield")


func no_idle_waits() -> void:
	for spec: Dictionary in preload("res://scripts/chapters/orchard_echo.gd").HUNTER_SPECS:
		for point: Vector3 in spec.route:
			check(point.distance_to(Vector3(0, 0, 10)) > 7.0, "V: %s keeps clear of the way in" % spec.id)
	const Station := preload("res://scripts/chapters/reach_station.gd")
	await mount("ch8_reach", {"coil_done": true, "reed_done": true, "station_coil": true, "station_reed": true, "station_seen": true})
	g.player.global_position = Station.STAIR_FOOT + Vector3(0, .1, 2)
	await pass_time(1.0)
	check(int(g._state().station_call) >= 1, "VIII: the call can be heard on the way up")
	const Yard := preload("res://scripts/chapters/hollow_lockyard.gd")
	await mount("ch4_hollow", {"customs_done": true, "shipyard_done": true, "lk_bench": true, "lk_drum": true, "lk_tumblers": 3, "lk_king": true, "dead": ["lockyard_keeper"]})
	g.player.global_position = Yard.KEY_BED + Vector3(0, .1, .9)
	for e in g.enemies.duplicate():
		g._damage_enemy(e, 9999, false)
	var words: String = Yard.interact(g)
	check(words.contains("EAST LAMP-ROOM") and words.contains("MARK"), "IV: the lock says where to choose (%s)" % words)


func furnace() -> void:
	await mount("ch6_register")
	await pass_time(8.0)
	check(not "index_furnace_1" in g._state().get("dead", []), "VI: the furnace does not kill while Caelen is in the garden")
	var alive: bool = g.enemies.any(func(e: CharacterBody3D) -> bool: return str(e.get_meta("id", "")) == "index_furnace_1")
	check(alive, "VI: the one at the furnace is still at work")
