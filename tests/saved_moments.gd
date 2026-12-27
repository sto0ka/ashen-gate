extends SceneTree

## Saving at an awkward moment must not cost the player anything: each case here
## saves in the middle of something, loads, and looks for what used to go missing.

const Crown = preload("res://scripts/chapters/glass_crown.gd")
const Nave = preload("res://scripts/chapters/cathedral_nave.gd")
const Save = preload("res://scripts/save_system.gd")
const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Ware = preload("res://scripts/chapters/court_ware.gd")

var game
var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(240.0).timeout.connect(func() -> void: quit(1))
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _choices()
	await _tower_win()
	await _drops()
	await _ware()
	await _portcullis()
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	if failed == 0:
		print("SAVED MOMENTS PASS: choices, a won fight, dropped flasks, the guard's lamp and the falling gate")
	quit(mini(failed, 1))


func _mount(cid: String, patch: Dictionary = {}) -> Dictionary:
	game._init_level_states()
	game.level_states[cid].merge(patch, true)
	game.hp = 100
	game._load_chapter(cid, true, false)
	await physics_frame
	return game._state()


func _reload(checkpoint: bool = false) -> Dictionary:
	if not checkpoint:
		game._save_game()
	game._load_game(checkpoint)
	await physics_frame
	return game._state()


## Real frames of the whole game, so floors and lifts behave as in play.
func _live(frames: int) -> void:
	game.set_physics_process(true)
	for i in frames:
		game.hp = game.max_hp
		await physics_frame
	game.set_physics_process(false)


func _choices() -> void:
	var st := await _mount("ch9_glass", {"crown_splices": ["west", "east", "north"], "clinic_done": true, "rail_done": true, "crown_blackout": 30.0})
	game.player.position = Crown.RELIQ_USE
	Crown.interact(game, true)
	check(st.crown_open, "IX the reliquary opens")
	st = await _reload()
	var said: String = Crown.interact(game, true)
	check("STEP TO A LECTERN" in said and not st.crown_done, "IX a load does not arm the choice: " + said)
	st = await _reload()
	game.player.position = Crown.HOLD_USE
	check("HOLD" in Crown.interact(game, false), "IX stepping away arms it")

	st = await _mount("ch11_cathedral", {"descent": 1.0})
	st.cathedral_cradle = false
	game.player.position = Nave.DRUM_USE
	Nave._wake_drum(game, st, Nave.runtime(game))
	st = await _reload()
	check(not Nave._choice_armed(game, st, Nave.runtime(game)), "XI a load does not arm the pin")
	game.player.position = Nave.NAME_USE
	check(Nave._choice_armed(game, st, Nave.runtime(game)), "XI walking to a plate does")


func _tower_win() -> void:
	var st := await _mount("ch2_tower", {"boss_dead": true})
	check(st.story_world.belfry_shaft_open, "II the shaft is open once he is dead")
	st.boss_dead = false
	game._load_chapter("ch2_tower", true, false)
	Save.write_save(game, true)
	st = game._state()
	st.boss_dead = true
	st.story_world.belfry_shaft_open = true
	await _live(30)
	st = await _reload(true)
	check(st.boss_dead and not is_instance_valid(game.boss), "II the win is in the checkpoint")


func _flasks() -> Array:
	return game.pickups.filter(func(p: Dictionary) -> bool: return str(p.id).begins_with("drop_"))


func _drops() -> void:
	var st := await _mount("ch6_register")
	var man: Variant = null
	for e: Node3D in game.enemies:
		if str(e.get_meta("kind")) == "executioner":
			man = e
			break
	check(man != null, "VI has an executioner")
	if man == null:
		return
	game._damage_enemy(man, 9999)
	check(_flasks().size() == 1, "VI he drops one flask")
	if _flasks().is_empty():
		return
	var at: Vector3 = _flasks()[0].node.position
	st = await _reload()
	check(_flasks().size() == 1 and _flasks()[0].node.position.distance_to(at) < 0.05, "VI it is still there after a load")
	st = await _reload()
	check(_flasks().size() == 1, "VI and there is only ever one")
	game.flasks = 0
	game.player.position = at
	game._update_pickups(0.02)
	check(game.flasks == 1 and _flasks().is_empty(), "VI it can be picked up")
	st = await _reload()
	check(_flasks().is_empty() and game.flasks == 1, "VI and does not come back")


func _ware() -> void:
	var st := await _mount("ch1_court")
	st.fractured = true
	st.torin_stage = 1
	st.story_world.completed_sequences["ch1_court/coldopen_arrival"] = true
	st.story_world.completed_sequences["ch1_court/torin_hail"] = true
	st.story_world.completed_sequences["ch1_court/gatehouse_meeting"] = true
	game.player.position = Vector3(1.5, 0.08, 32.0)
	st = await _reload()
	check(not st.fractured and not st.coldopen_done and not st.gatehouse_open, "I the bar is still down after a load")
	game.set_physics_process(true)
	game.narrative.chapter_timer = 0.0
	var offered := false
	for i in 2400:
		await physics_frame
		game.hp = game.max_hp
		if Ware._ware(game).get("offered", false):
			offered = true
			break
	game.set_physics_process(false)
	check(offered, "I and the guard asks again")
	st.ware_outcome = "passed"
	st = await _reload()
	check(st.coldopen_done and st.ware_outcome == "passed", "I an answer already given is kept")


func _portcullis() -> void:
	var st := await _mount("ch10_breach")
	st.gate_flooded = true
	st = await _reload()
	var port: Node3D = game.level_root.get_meta("breach_portcullis")
	check(not st.portcullis_settled and port.position.y > Breach.PORTCULLIS_LOWERED_Y + 1.0, "X the gate still hangs")
	for i in 100:
		Breach._update_portcullis(game, st, 0.05)
	check(st.portcullis_settled and st.crush_kills > 0, "X and still comes down on them")
	var kills: int = st.crush_kills
	st = await _reload()
	port = game.level_root.get_meta("breach_portcullis")
	check(st.portcullis_settled and is_equal_approx(port.position.y, Breach.PORTCULLIS_LOWERED_Y) and st.crush_kills == kills, "X once only")
