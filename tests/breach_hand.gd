extends SceneTree

## Full Chapter X. The player never has to inspect the sheet or learn a name.
const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Hand = preload("res://scripts/chapters/breach_hand.gd")
const Wicket = preload("res://scripts/chapters/breach_wicket.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Memory = preload("res://scripts/depth/remembrance.gd")
const Save = preload("res://scripts/save_system.gd")
const CH := "ch10_breach"
const DT := 1.0 / 60.0
const EAST := Vector3(8, .08, 26)
var game
var checks := 0
var failures := 0


func _initialize():
	create_timer(145).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _fresh(heart := "ilse", family := ""):
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.hp = game.max_hp
	game.level_states.ch5_orchard.heart_choice = heart
	if not family.is_empty():
		game.story_flags.append(family)
	game._load_chapter(CH, true, false)
	await physics_frame
	await physics_frame


func _place(p: Vector3, yaw := 0.0, pitch := 0.0):
	game.player.global_position = p
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = yaw
	game.pitch = pitch
	game.head.rotation.x = pitch


func _step(ticks: int):
	for i in ticks:
		game._update_puzzles(DT)


func _walk(a: Vector3, b: Vector3):
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = game.player.get_child(0).shape
	q.collision_mask = game.LAYER_WORLD | game.LAYER_PUSHABLE
	q.transform = Transform3D(Basis(), Vector3(a.x, .98, a.z))
	q.motion = Vector3(b.x - a.x, 0, b.z - a.z)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	_check(space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= .999, "walk %s to %s" % [a, b])


func _reload(checkpoint := false):
	if not checkpoint:
		_check(Save.write_save(game), "save written")
	game._load_game(checkpoint)
	await physics_frame
	await physics_frame


func _man() -> CharacterBody3D:
	for e in game.enemies:
		if e.get_meta("id") == Hand.ID:
			return e
	return null


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _fresh()
	_check(game.enemies.size() == 10 and _man() != null, "one of six, no extra foe")
	var sheet: Sprite3D = game.level_root.get_node("lift_notices/family_drawing")
	_check(sheet.is_visible_in_tree() and sheet.texture == Hand.DRAWING, "visible at the lift")
	_check(game.camera.is_position_in_frustum(sheet.global_position), "sheet in arrival view")
	_walk(Breach.ARRIVAL, Vector3(-1, 0, 44.6))
	_walk(Breach.ARRIVAL, Vector3(0, 0, 34))
	_walk(Vector3(0, 0, 34), EAST)
	_place(Breach.RETURN_EXIT)
	_check(Breach.interact(game).contains("LIFT BACK"), "lift still available")
	_place(EAST)
	game._update_reticle_hint()
	_check(game.labels.reticle_hint.text == Hand.HINT, "reticle cue on the man")
	game._update_prompt()
	_check(game.labels.prompt.text.contains("DROP THE PORTCULLIS"), "lever prompt visible alongside cue")
	_step(90)
	_place(EAST, PI, -1.0)
	_step(85)
	_place(Vector3(8, .05, 15), PI, -1.0)
	_step(85)
	_place(Vector3(8, .05, 31), 0, -1.0)
	_step(85)
	_check(Memory.fact(game,"hand") == "", "eyes up, behind, through wall and too far all fail")
	_place(EAST, 0, -.9)
	_step(50)
	game.swing_time = .2
	_step(1)
	game.swing_time = 0
	_step(40)
	_check(_man() != null, "swing breaks the gesture")
	await _reload()
	_step(40)
	_check(_man() != null and Memory.fact(game,"hand") == "", "mid-gesture save did not decide for us")
	_place(EAST)
	game._use()
	_check(game._state().gate_flooded, "dropped gate")
	await _reload(true)
	# The checkpoint is written as the gate starts to drop: it finishes after the load.
	for i in 100:
		Breach._update_portcullis(game, game._state(), DT)
	_check(game._state().portcullis_settled and _man() != null, "gate checkpoint keeps him fighting")
	var crowd: int = game.enemies.size()
	# Earn it against the live AI, even while others are attacking.
	_place(EAST, 0, -.9)
	for i in 110:
		await physics_frame
		game.elapsed += DT
		game._update_enemies(DT)
		game._update_puzzles(DT)
		if _man() == null:
			break
	_check(game.hp > 0 and Memory.fact(game, "hand") == "spared", "gesture works in combat")
	if _man() != null:
		quit(1)
		return
	var st: Dictionary = game._state()
	_check(not st.dead.has(Hand.ID) and game.enemies.size() == crowd - 1, "no kill or combat actor")
	var at: Vector3 = game.level_root.get_meta(Hand.META).man.position
	await _reload()
	_check(_man() == null and game.enemies.size() == crowd - 1, "no return to the fight on load")
	_check(game.level_root.get_meta(Hand.META).man.position.is_equal_approx(at), "same bowed pose in same place")
	_place(Vector3(0, .05, 13))
	_step(1)
	_check(not game.level_root.has_meta(Hand.META), "gone when left behind")
	await _reload()
	_check(not game.level_root.has_meta(Hand.META) and _man() == null, "stays gone")
	game._restart_chapter()
	await physics_frame
	_check(Memory.fact(game, "hand") == "" and _man() != null, "entry rollback")
	game.settings.reduced_effects = true
	game.settings.reduced_motion = true
	for route in [Hesk.PRIVATE, Hesk.PUBLIC, ""]:
		for heart in ["caelen", "ilse"]:
			await _wicket(route, heart, true)
	await _wicket(Hesk.PUBLIC, "ilse", false)
	await _wicket(Hesk.PRIVATE, "caelen", false)
	await _fresh()
	for key in game._state().keys():
		if key.begins_with("hand_"):
			game._state().erase(key)
	await _reload()
	_check(_man() != null and Memory.fact(game, "hand").is_empty(), "pre-feature save")
	_place(Breach.GATE_LEVER)
	_man().position = Breach.GATE_CRUSH_ZONE
	game._use()
	_step(60)
	_check(_man() != null and game._state().crush_kills >= 2, "even if led back, gate only takes the others")
	_place(Breach.FOUNDRY_LEVER)
	game._use()
	_step(8)
	_check(game._state().foundry_done and Memory.fact(game, "hand") == "", "walk past, proceed as usual")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	print("BREACH HAND: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


func _wicket(family: String, heart: String, spare: bool):
	await _fresh(heart, family)
	_place(EAST, 0, -.9)
	if spare:
		_step(80)
	else:
		var body := _man()
		game._damage_enemy(body, 9999)
		_check(Memory.fact(game, "hand") == "fell", "death recorded before next tick")
		# The yard goes on after his body has been freed.
		var limit := Time.get_ticks_msec() + 8000
		while is_instance_valid(body) and Time.get_ticks_msec() < limit:
			await process_frame
		_check(not is_instance_valid(body), "his body is cleared away")
		_step(5)
		await _reload()
		_check(_man() == null and game._state().dead.has(Hand.ID), "dead stays dead")
	_place(Breach.GATE_LEVER)
	game._use()
	_step(60)
	for e in game.enemies.duplicate():
		if not e.get_meta("boss"):
			game._damage_enemy(e, 9999)
	_walk(Vector3(0, 0, 28), Vector3(0, 0, 13))
	_walk(Vector3(0, 0, 13), Vector3(6.3, 0, 15))
	_place(Vector3(6.4, .08, 14))
	_step(80)
	_check(Wicket.runtime(game).phase == "knocking", "no combat left to bar the wicket")
	var admit := heart == "caelen"
	_place(Vector3(7.7 if admit else 5.2, .08, 16.25))
	game.unpick_held = admit
	game._use()
	_step(145)
	game.unpick_held = false
	_check(Wicket.choice(game._state()) == ("admit" if admit else "guide"), "arrivals came through")
	if family == Hesk.PUBLIC:
		await _reload(true)
		_check(Memory.fact(game, "hand") == ("spared" if spare else "fell"), "wicket checkpoint")
	_place(Vector3(6.30, .08, 14.95) if admit else Vector3(3.35, .08, 47.2))
	game.narrative.clear_chapter()
	_check(Breach.interact(game).contains("WOMAN WITH THE LANTERN"), "woman reachable")
	game._use()
	game._use()
	var said := str(game.narrative.queue) + str(game.narrative._active)
	var pages: Array = game.journal_entries.filter(func(row): return row.id == Wicket.MOTHER_FLAG)
	var page := str(pages[0].body) if pages.size() == 1 else ""
	_check(page.contains("crescent") and page.contains("right hand"), "one page, right palm, mark deferred")
	_check(said.contains("Has a Tomas" if family == Hesk.PUBLIC else "Has my husband"), "same question")
	_check(said.contains("ILSE" if admit else "CAELEN") and not said.contains("CAELEN" if admit else "ILSE"), "right voice")
	_check(said.contains("left hand") == spare and page.contains("thumb") == spare, "only the spared answer")
	_check(said.contains("shaking his head" if admit else "Not that I saw") != spare, "old answer only on fall")
	for word in ["Hesk", "Mara", "Pip", "Tomas"]:
		if word != "Tomas" or family != Hesk.PUBLIC:
			_check(not (said + page).contains(word), "no name leak: " + word)
	if family == Hesk.PRIVATE:
		await _reload()
		_check(Breach.interact(game) == "[ E ] SPEAK TO HER AGAIN", "she can be spoken to again")
		preload("res://tests/smoke.gd").hear_out(game)
		game._use()
		said = str(game.narrative.queue) + str(game.narrative._active)
		_check(said.contains("lantern up") and not said.contains("come through"), "no repeat after load")
