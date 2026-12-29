extends SceneTree

## The second fight from the pallet, with the real drops, enemy AI and weapons.
const Court = preload("res://scripts/chapters/chapter_1_court.gd")
const Save = preload("res://scripts/save_system.gd")
const CAMP := Court.SEQ + "torin_camp"
const BREACH := Court.SEQ + "cloister_breach"
const HERE := Vector3(3.6, .1, 25.6)
const WEST := Vector3(-11, 4, 21)
var game
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL: ", label)


func _run() -> void:
	create_timer(150).timeout.connect(func(): quit(1))
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _fight(false)
	await _fight(true)
	await _saves()
	await _missed()
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	if not failed:
		print("CLOISTER WINDOWS PASS: axe, Grasp, saves, absence and return")
	quit(mini(failed, 1))


func _mount(camp_done := true, hollowed := false) -> void:
	game._init_level_states()
	var st: Dictionary = game.level_states.ch1_court
	st.gatehouse_open = true
	st.dead.assign(Court.COLDOPEN_IDS)
	st.torin_hollowed = hollowed
	if camp_done:
		st.story_world.completed_sequences = {CAMP: true}
	game.hp = 100
	game._load_chapter("ch1_court", true, false)
	game.player.position = HERE
	game.rng.seed = 3011
	for i in 4:
		await physics_frame
	_aim(WEST)


func _aim(at: Vector3) -> void:
	var v: Vector3 = at - game.camera.global_position
	game.player.rotation.y = atan2(-v.x, -v.z)
	game.head.rotation.x = atan2(v.y, Vector2(v.x, v.z).length())


func _cask(id: String) -> RigidBody3D:
	for body in game.breakables:
		if body.get_meta("id") == id:
			return body
	return null


func _fight(hurl: bool) -> void:
	await _mount()
	var ctx: Dictionary = game.level_root.get_meta("court_ctx")
	check(game.story_director.start_sequence(BREACH), "the windows open")
	game.set_physics_process(true)
	for i in 135:
		await physics_frame
		if i == 40:
			check(not ctx.window_19.visible and ctx.window_23.visible and Court._alive(game, Court.CLOISTER_IDS[0]), "the first comes through alive")
		if i == 99:
			check(ctx.camp_cask.position.x < 0 and ctx.torin_entry.rig.get_meta("gesture") == "clutch_head", "one flinch and a rolling cask")
	check(game.hp == 100 and ctx.torin_entry.rig.get_meta("gesture") == "sit", "safe beside Torin")
	check(game._state().broken.count("court_cask_camp") == 1 and not game._state().broken.has("court_cloister_urn_w"), "one blast, outside reach of the urn")
	check(game._state().dead.has(Court.CLOISTER_IDS[0]) and game._state().dead.has(Court.CLOISTER_IDS[1]), "the first two fall together")
	check(Court._alive(game, Court.CLOISTER_IDS[2]), "the last is left to the player")
	check(game.message_raw != "FOE VANQUISHED" and not "DETONATION" in game.narrative._style_label.text, "no credit for the shove")
	var spare := _cask("court_cask_cloister")
	check(spare != null, "another cask in reach")
	if hurl and spare:
		_aim(spare.position)
		game._toggle_grasp()
		check(game.held_body == spare, "G takes the other cask")
	var swings := 0
	for i in 405:
		await physics_frame
		if Court._wave_clear(game, Court.CLOISTER_IDS):
			print("Grasp" if hurl else "Axe", " %.2f s, %d HP lost, %d swings" % [(136 + i) / 60.0, 100 - game.hp, swings])
			break
		for enemy in game.enemies:
			if enemy.get_meta("id") != Court.CLOISTER_IDS[2]:
				continue
			_aim(enemy.position + Vector3.UP)
			if hurl and i == 32:
				check(is_instance_valid(spare) and game.held_body == spare, "the cask lifts clear")
				game._hurl_held()
			elif not hurl and enemy.position.distance_to(game.player.position) < 3.5 and game.cooldown <= 0:
				game._attack()
				swings += 1
	game.set_physics_process(false)
	check(Court._wave_clear(game, Court.CLOISTER_IDS) and game.hp > 0, "fight won")
	check(game._state().broken.has("court_cask_cloister") == hurl and (swings > 0) != hurl, "the chosen weapon did the work")


func _advance(seconds: float) -> void:
	for i in roundi(seconds * 30):
		game.story_director.step_physics(1.0 / 30)
		game.narrative.tick(1.0 / 30)


func _saves() -> void:
	await _mount(false)
	check(game.story_director.is_sequence_running(CAMP) or game.story_director.start_sequence(CAMP), "camp starts")
	_advance(9)
	var old := Save.serialize_game(game)
	old.level_states.ch1_court.story_world.erase("midway")
	game._restore_game(old, "")
	await physics_frame
	Court.step(game, .05)
	check(game.story_director.is_sequence_running(CAMP), "an old camp without a saved line still plays")
	_advance(13)
	check(Save.write_save(game, true), "checkpoint during the promise")
	_advance(13.5)
	check(game.story_director.is_sequence_running(BREACH), "the promise leads to the breach")
	game._hurt(9999)
	check(game.hp == 0, "fallen")
	game._get_up()
	await physics_frame
	_aim(WEST)
	check(game.hp > 0 and game.story_director.is_sequence_running(CAMP), "up again during the promise")
	_advance(13.7)
	check(game.level_root.get_meta("court_ctx").get("rolling", false), "roll in progress after recovery")
	game._save_game()
	game._load_game(false)
	await physics_frame
	_aim(WEST)
	_advance(2.3)
	check(game._state().broken.count("court_cask_camp") == 1 and game.story_director.is_sequence_completed(BREACH), "loading during the roll finishes it once")
	game._save_game()
	game._load_game(false)
	await physics_frame
	check(_cask("court_cask_camp") == null and _cask("court_cask_cloister") != null, "only the unspent cask returns")
	check(not game.story_director.start_sequence(BREACH), "no repeat")


func _missed() -> void:
	await _mount(false)
	game.story_director.start_sequence(CAMP)
	_advance(8)
	game.player.position = Vector3(0, .1, 5)
	_aim(WEST)
	_advance(22)
	check(game.story_director.is_sequence_completed(BREACH) and not _cask("court_cask_camp").freeze, "already in the court, no shove")
	check(Court.CLOISTER_IDS.all(func(id): return Court._alive(game, id)), "the original wave still exists")
	await _mount()
	_aim(Vector3(6, 1, 25))
	game.story_director.start_sequence(BREACH)
	_advance(5)
	check(_cask("court_cask_camp") != null and Court._alive(game, Court.CLOISTER_IDS[0]), "a look timeout alone never earns a kill")
	await _mount()
	var cask := _cask("court_cask_camp")
	_aim(cask.position)
	game._toggle_grasp()
	_aim(WEST)
	game.story_director.start_sequence(BREACH)
	_advance(3)
	check(game.held_body == cask and not cask.freeze, "Torin leaves a held cask alone")
	await _mount(false, true)
	check(not game.story_director.start_sequence(CAMP) and not game.story_director.start_sequence(BREACH), "hollowed Torin is silent")
	_advance(4)
	check(_cask("court_cask_camp") == null and Court._wave_clear(game, Court.CLOISTER_IDS), "no camp trick after the gearbox")
