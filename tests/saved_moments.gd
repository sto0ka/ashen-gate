extends SceneTree

## Saving at an awkward moment must not cost the player anything: each case here
## saves in the middle of something, loads, and looks for what used to go missing.

const Crown = preload("res://scripts/chapters/glass_crown.gd")
const Nave = preload("res://scripts/chapters/cathedral_nave.gd")
const Save = preload("res://scripts/save_system.gd")
const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Navigation = preload("res://scripts/navigation.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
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
	create_timer(300.0).timeout.connect(func() -> void: quit(1))
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _choices()
	await _tower_win()
	await _drops()
	await _ware()
	await _portcullis()
	await _balcony()
	await _lift()
	await _ride()
	await _left_behind()
	await _gate()
	await _pour()
	await _parting()
	await _last_breath()
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	if failed == 0:
		print("SAVED MOMENTS PASS: choices, a won fight, dropped flasks, the guard's lamp, the falling gate, the speech from the rail, the stuck lift, the great gate and three last words")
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


func _tell(seconds: float) -> void:
	for i in ceili(seconds / 0.05):
		game.elapsed += 0.05
		game.story_director.step_physics(0.05)
		game._update_puzzles(0.05)
		game.narrative.tick(0.05)
		if i % 40 == 0:
			await physics_frame


func _balcony() -> void:
	var said: Array[String] = []
	var hear := func(id: String) -> void: said.append(id)
	game.narrative.line_started.connect(hear)
	var st := await _mount("ch2_tower")
	game.player.global_position = Vector3(0, 0.1, 17)
	for i in 60:
		if st.story_world.nave_chandelier_fallen:
			break
		await _tell(0.5)
	await _tell(0.5)
	check(st.story_world.nave_chandelier_fallen and not st.malcor_balcony_done, "II the lamp is down and he is still speaking")
	check("c2.mal.03" in said and not "c2.mal.07" in said, "II first half: " + str(said))
	said.clear()
	st = await _reload()
	check(not st.malcor_balcony_done, "II a load does not end his speech")
	check("HEAR THE WARDEN OUT" in str(Navigation.current(game).text), "II the goal is still to listen")
	await _tell(26.0)
	check(not "c2.mal.01" in said and not "c2.mal.03" in said, "II he does not begin again: " + str(said))
	for id in ["c2.mal.04", "c2.mal.05", "c2.mal.06", "c2.mal.07"]:
		check(id in said, "II he still says " + id)
	await _tell(8.0)
	check(st.malcor_balcony_done and st.nave_woken, "II and the nave wakes")
	st = await _reload()
	check(st.malcor_balcony_done and st.nave_woken, "II once heard it stays heard")
	game.narrative.line_started.disconnect(hear)


func _lift() -> void:
	var st := await _mount("ch2_tower", {"malcor_balcony_done": true, "nave_woken": true, "gear_frozen": true, "lift_powered": true})
	game.moving_lift.active = true
	await _tell(4.0)
	check(game.moving_lift.jammed, "II the lift is stuck")
	await physics_frame
	var high: float = game.moving_lift.body.global_position.y
	check(high > 2.5, "II well above the floor: %.2f" % high)
	game.player.global_position = Vector3(1, high + 0.4, -6.0)
	st = await _reload()
	await physics_frame
	check(game.moving_lift.jammed and is_equal_approx(game.moving_lift.body.global_position.y, high), "II it is stuck in the same place after a load")
	await _live(40)
	check(game.player.global_position.y > high, "II and still carries the player")
	var latch: Node3D
	for t: Node3D in game.shootable_targets:
		if is_instance_valid(t) and t.get_meta("lift_latch", false):
			latch = t
	check(is_instance_valid(latch), "II the pawl is there to shoot")
	game._hit_shootable_target(latch, "arbalest")
	await _tell(1.0)
	st = await _reload()
	await _tell(5.0)
	check(st.lift_completed, "II saved on the way up it still arrives")


## Saved half way up, after walking on: the lift and its rider are found together.
func _ride() -> void:
	var st := await _mount("ch2_tower", {"malcor_balcony_done": true, "nave_woken": true, "gear_frozen": true, "lift_powered": true, "lift_unjammed": true})
	game.enemies.clear()
	game.player.position = Vector3(0, 0.12, -1.2)
	game._reset_arrival_motion()
	await _live(20)
	game.player.position = Vector3(0, 0.12, -6.57)
	game.moving_lift.active = true
	await _live(90)
	check(game.player.position.y > 1.0 and not game.moving_lift.completed, "II riding: %.2f" % game.player.position.y)
	st = await _reload()
	check(absf(game.player.position.y - game.moving_lift.body.global_position.y) < 0.6, "II the rider is on the lift after a load: %.2f and %.2f" % [game.player.position.y, game.moving_lift.body.global_position.y])
	await _live(330)
	check(st.lift_completed and game.player.position.y > 5.5, "II and arrives with it: %.2f" % game.player.position.y)


## The ore cart stays where it was pushed, and a message stays in its own chapter.
func _left_behind() -> void:
	var st := await _mount("ch3_kiln")
	game.ore_cart.position.z = 3.5
	st = await _reload()
	check(not st.dam_broken and absf(game.ore_cart.position.z - 3.5) < 0.2, "III the ore cart is where it was pushed: %.2f" % game.ore_cart.position.z)
	game._message("AN OLD WORD", 3.0)
	game._load_chapter("ch2_tower", true, true)
	check(not "OLD WORD" in game.labels.message.text, "a message does not follow into the next chapter")


func _gate() -> void:
	var said: Array[String] = []
	var hear := func(id: String) -> void: said.append(id)
	game.narrative.line_started.connect(hear)
	game.has_ashen_key = true
	var st := await _mount("ch3_kiln", {"trough_flooded": true, "dam_broken": true, "key_forged": true, "gauntlet_triggered": true, "colossus_dead": true, "gate_turns": 2})
	game.has_ashen_key = true
	game.story_flags.erase("ending")
	game.player.global_position = Vector3(0, 0.1, -35)
	await _tell(1.0)
	game._save_game()
	check(Kiln.turn_great_gate(game).is_empty(), "III the third turn")
	await _tell(6.0)
	check(st.great_gate_open and not st.act_complete, "III the gate is opening")
	game._load_game(false)
	await physics_frame
	st = game._state()
	check(not st.great_gate_open and not game.story_flags.has("ending"), "III an older save knows nothing of an open gate")
	await _tell(3.0)
	check(Kiln.turn_great_gate(game).is_empty(), "III turned once more")
	await _tell(6.0)
	said.clear()
	st = await _reload()
	check(st.great_gate_open and not st.act_complete, "III saved while it opens, it is still opening")
	await _tell(24.0)
	for id in ["c3.vae.01", "c3.vae.02", "c3.vae.03"]:
		check(id in said, "III the voice beyond the gate is heard: " + id)
	check(st.act_complete and game.story_flags.count("ending") == 1, "III and the way on is open")
	st = await _reload()
	said.clear()
	await _tell(3.0)
	check(st.act_complete and not "c3.vae.01" in said, "III once heard it stays heard")
	game.narrative.line_started.disconnect(hear)


## Runs a scene until a line, saves and loads there, and returns what is said afterwards.
func _broken_off(at_line: String, seconds: float) -> Array[String]:
	var said: Array[String] = []
	var hear := func(id: String) -> void: said.append(id)
	game.narrative.line_started.connect(hear)
	for i in 160:
		if at_line in said:
			break
		await _tell(0.25)
	check(at_line in said, "reached " + at_line)
	said.clear()
	await _reload()
	await _tell(seconds)
	game.narrative.line_started.disconnect(hear)
	return said


func _pour() -> void:
	game.has_ashen_key = false
	game.story_flags.erase("kiln_confession")
	# Whoever pours has long been to the rail and heard what she says there.
	var heard := {}
	for id: String in ["arrival", "rim_meeting", "the_vessels", "rim_brief"]:
		heard["ch3_kiln/" + id] = true
	var st := await _mount("ch3_kiln", {"trough_flooded": true, "dam_broken": true, "dead": ["kiln_ash_1", "kiln_crucible_exec"],
		"rim_met": true, "vessels_seen": true, "story_world": {"completed_sequences": heard}})
	game.player.global_position = Vector3(2.5, 0.1, -3)
	check(Kiln.turn_great_gate(game) != "" and Kiln.pull_hoist_lever(game).is_empty(), "III the pour begins")
	var said := await _broken_off("c3.ser.22", 1.0)
	st = game._state()
	check(game.level_root.has_meta("hot_key") and st.key_heat > 10.0 and st.key_heat < 17.0, "III the key is as hot as it was: %.1f" % st.key_heat)
	check(not "c3.ser.20" in said and "c3.ser.22" in said, "III she takes up the broken line: " + str(said))
	said = await _broken_off("c3.ser.25", 16.0)
	check("c3.ser.27" in said and "c3.ser.28" in said and game.story_flags.has("kiln_confession"), "III and tells it to the end: " + str(said))
	st = await _reload()
	check(not game.story_director.is_sequence_running(Kiln.SEQ_TEMPER), "III once")


func _parting() -> void:
	var st := await _mount("ch1_court", {"coldopen_done": true, "fractured": true, "gatehouse_open": true, "has_lever": true, "lever_inserted": true, "cistern_raised": true, "siege_stage": 3, "portcullis_height": 5.2})
	game.player.global_position = Vector3(0, 0.1, -12)
	await _tell(1.0)
	st.gate_open = true
	game.gate_open = true
	var said := await _broken_off("c1.tor.20", 9.0)
	check("c1.tor.21" in said and "c1.ser.25" in said, "I Torin still asks: " + str(said))
	st = game._state()
	check(st.torin_hollowed, "I and then he is gone")
	said = await _broken_off("c1.ser.26", 11.0)
	check("c1.ser.27" in said and not "c1.tor.21" in said, "I she finishes too: " + str(said))
	st = await _reload()
	check(st.torin_hollowed and not game.story_director.is_sequence_running("ch1_court/torin_hollows"), "I once")


func _last_breath() -> void:
	var st := await _mount("ch2_tower", {"malcor_balcony_done": true, "nave_woken": true, "wards": ["ward_1", "ward_2", "ward_3"], "choir_confronted": true})
	st.boss_dead = true
	game.player.global_position = Vector3(3, 9.6, -36)
	var said := await _broken_off("c2.mal.19", 12.0)
	st = game._state()
	check("c2.mal.20" in said and "c2.mal.21" in said and not "c2.mal.17" in said, "II he goes on: " + str(said))
	check(not st.story_world.belfry_shaft_open, "II the floor holds while he speaks")
	said = await _broken_off("c2.mal.22", 18.0)
	st = game._state()
	check("c2.mal.23" in said and st.story_world.belfry_shaft_open and st.bell_fallen, "II to the end, then the floor goes: " + str(said))
	st = await _reload()
	check(st.story_world.belfry_shaft_open and not game.story_director.is_sequence_running("ch2_tower/belfry_shaft"), "II once")
