extends SceneTree

## Chapter I opening: the bell's tell, Ware's lamp window, and Torin's quiet promise.
## The two Ware commits are replaced with recorders, so only the authored beats are under test.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Court = preload("res://scripts/chapters/chapter_1_court.gd")
const STEP := 1.0 / 60.0

var game
var seq := ""
var elapsed := 0.0
var choice := ""
var choose_at := -1.0
var lines: Array[String] = []
var beats := {}
var calls: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	create_timer(60.0).timeout.connect(func() -> void: quit(1))
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	game.story_director.beat_applied.connect(func(id: String, beat: String) -> void:
		if id == seq and not beats.has(beat):
			beats[beat] = elapsed)
	game.narrative.line_started.connect(func(id: String) -> void: lines.append(id))
	await _frames(3)
	TestAudio.install(game)

	assert(await _chain_warns_twice())
	assert(await _ware("", -1.0, ["c1.grd.02", "c1.ser.10"], ["c1.grd.02_passed", "c1.grd.02_braced", "c1.ser.10_braced"]))
	assert(await _ware("passed", 9.0, ["c1.grd.02_passed", "c1.ser.10"], ["c1.grd.02", "c1.ser.10_braced"]))
	assert(await _ware("braced", 9.0, ["c1.grd.02_braced", "c1.ser.10_braced"], ["c1.grd.02", "c1.ser.10"]))
	assert(await _ware("braced", 14.0, ["c1.grd.02", "c1.ser.10_braced"], ["c1.grd.02_braced", "c1.ser.10"]))
	assert(await _torin_remembers("", ""))
	assert(await _torin_remembers("passed", "c1.tor.08_passed"))
	assert(await _torin_remembers("braced", "c1.tor.08_braced"))
	assert(await _camp_leaves_room())

	game.audio_3d.stop_all()
	await _frames(6)
	game.free()
	game = null
	await _frames(3)
	print("COURT OPENING PASS: 9/9 bell, lamp and promise checks")
	quit()

func _chain_warns_twice() -> bool:
	await _mount("")
	_play("gatehouse_meeting", 22.1)
	assert(_near("chain_one", 14.0) and _near("chain_two", 19.0))
	assert(_near("lull_counted", 14.6), "The chain strains before the first bell")
	assert(lines.has("c1.ser.05") and lines.has("c1.ser.06"))
	_play("gatehouse_fracture", 2.5)
	assert(float(beats.chain_late) > float(beats.crack_toll), "The third bell arrives before its chain")
	return true

func _ware(outcome: String, at: float, heard: Array, unheard: Array) -> bool:
	await _mount("")
	choice = outcome
	choose_at = at
	_play("gatehouse_fracture", 23.0)
	assert(calls == ["offer", "close"], str(calls))
	assert(_near("guard_run", 6.0) and _near("ware_offer", 7.9) and _near("ware_close", 18.4), str(beats))
	assert(_near("lift_bar", 18.6) and _near("outer_arch_collapse", 20.7) and _near("breach", 21.8), str(beats))
	assert(game._state().gatehouse_open and game._state().fractured, "The bar lifts whatever the player did")
	for id: String in heard:
		assert(lines.count(id) == 1, "%s missing from %s" % [id, lines])
	for id: String in unheard:
		assert(not lines.has(id), "%s heard in %s" % [id, lines])
	return true

func _torin_remembers(outcome: String, expected: String) -> bool:
	await _mount(outcome)
	_play("gatehouse_aftermath", 22.0)
	for id: String in ["c1.tor.08_passed", "c1.tor.08_braced"]:
		assert(lines.has(id) == (id == expected), str(lines))
	assert(game._state().coldopen_done)
	return true

func _camp_leaves_room() -> bool:
	await _mount("")
	game._state().coldopen_done = true
	_play("torin_camp", 24.5)
	assert(float(beats.objective) < 6.0, "Directions arrive before the promise")
	assert(lines.has("c1.tor.13") and not game.narrative.is_busy(), "The promise ends in silence")
	assert(not game.story_director.is_sequence_running(Court.SEQ + "cloister_breach"))
	_advance(0.5)
	assert(game.story_director.is_sequence_running(Court.SEQ + "cloister_breach"))
	assert(game.story_director.is_sequence_completed(Court.SEQ + "torin_camp"))
	return true

func _mount(outcome: String) -> void:
	choice = ""
	choose_at = -1.0
	calls.clear()
	game.narrative.clear_chapter()
	game.level_states["ch1_court"] = Registry.default_state("ch1_court")
	game._load_chapter("ch1_court", true, false)
	await _frames(2)
	game._state()["ware_outcome"] = outcome if not outcome.is_empty() else "unseen"
	game.story_director.register_commit("court_ware_offer", func() -> void: calls.append("offer"))
	game.story_director.register_commit("court_ware_close", func() -> void: calls.append("close"))
	game.player.global_position = Vector3(0, 0.1, 33.6)

func _play(id: String, seconds: float) -> void:
	seq = Court.SEQ + id
	elapsed = 0.0
	beats.clear()
	lines.clear()
	assert(game.story_director.start_sequence(seq), id)
	_advance(seconds)

func _advance(seconds: float) -> void:
	for i in ceili(seconds / STEP):
		elapsed += STEP
		if choose_at >= 0.0 and elapsed >= choose_at:
			game._state()["ware_outcome"] = choice
			choose_at = -1.0
		game.story_director.step_physics(STEP)
		game.narrative.tick(STEP)

func _near(beat: String, at: float) -> bool:
	return beats.has(beat) and absf(float(beats[beat]) - at) < 0.05

func _frames(count: int) -> void:
	for i in count:
		await process_frame
