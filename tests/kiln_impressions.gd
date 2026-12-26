extends SceneTree

## The double-thumb investigation: sliding, both false readings, evidence before and
## after the confession, showing it, the Watch strap, saves, and the untouched default.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Save = preload("res://scripts/save_system.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
const Vigil = preload("res://scripts/hesk_vigil.gd")
const K = preload("res://scripts/chapters/kiln_impressions.gd")

var game
var lines: Array[String] = []
var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(100).timeout.connect(func() -> void:
		print("FAIL: timed out")
		quit(1))
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	game.narrative.line_started.connect(func(id: String) -> void: lines.append(id))
	await physics_frame
	TestAudio.install(game)
	await _sliding_and_saves()
	_confession(false, false)
	_confession(false, true)
	_confession(true, false)
	_confession(true, true)
	_late()
	_strap()
	_privacy()
	_check(game.story_director.get_diagnostics().is_empty(), str(game.story_director.get_diagnostics()))
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if failures == 0:
		print("KILN IMPRESSIONS PASS — plates, false readings, saves, four confessions, late aftermath, strap, privacy")
	quit(1 if failures else 0)


func _sliding_and_saves() -> void:
	_mount()
	await physics_frame
	await physics_frame
	# The viewer can stand at the plates, and the bench is solid.
	var stand: Node3D = game.level_root.get_meta("kiln_impressions").stand
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var ground := PhysicsRayQueryParameters3D.create(stand.to_global(Vector3(0, 1, 1.4)), stand.to_global(Vector3(0, -1, 1.4)), 1)
	_check(not space.intersect_ray(ground).is_empty(), "floor in front of the plates")
	game.player.global_position = stand.to_global(Vector3(0, .1, 6))
	var hit = game.player.move_and_collide(-stand.global_basis.z * 8)
	var stopped := stand.to_local(game.player.global_position)
	_check(hit != null and stopped.z > .3 and stopped.z < 1.5, "walk from the hall stops at the bench: %s" % stopped)
	_check(not K.interact(game).is_empty(), "prompt where the walk stops")
	_stand(Vector3(0, 0, 4))
	_check(K.interact(game).is_empty(), "no prompt from afar")
	_stand(Vector3(0, 6, 1.4))
	_check(K.interact(game).is_empty(), "no prompt through the rim floor")

	# The live prompt and the use key reach the plates through main.gd.
	_stand(Vector3(1, 0, 1.4))
	game._update_prompt()
	_check(game.labels.prompt.text.contains("SLIDE THE FRONT PLATE RIGHT"), "live prompt")
	game._use()
	_check(K._notch(game) == 1, "live use")
	_slide_to(0)

	_stand(Vector3(-1, 0, 1.4))
	_check(K.interact(game).contains("LEFT STOP"), "left stop")
	K.interact(game, true)
	_check(K._notch(game) == 0, "stop holds")
	_stand(Vector3(1, 0, 1.4))
	K.interact(game)
	_check(K._notch(game) == 0, "a prompt never acts")
	for i in 9:
		K.interact(game, true)
	_check(K._notch(game) == K.LAST and K.interact(game).contains("RIGHT STOP"), "right stop")
	_slide_to(K.THUMBS_MEET)
	var rig: Dictionary = game.level_root.get_meta("kiln_impressions")
	K.step(game, 5)
	_check(is_equal_approx(_part(rig.stand.get_node("plate_one"), "thumb").x, _part(rig.front, "thumb").x), "thumbs really coincide")
	_check(not is_equal_approx(_part(rig.stand.get_node("plate_one"), "palm").x, _part(rig.front, "palm").x), "hands do not")
	_press()
	_check(not K.found(game) and game.labels.message.text.contains("forger"), "false reading")
	_check(Save.write_save(game), "save")
	game._load_game()
	_check(K._notch(game) == K.THUMBS_MEET, "notch survives JSON")
	_slide_to(K.HANDS_MEET)
	K.step(game, 5)
	rig = game.level_root.get_meta("kiln_impressions")
	_check(is_equal_approx(_part(rig.stand.get_node("plate_one"), "palm").x, _part(rig.front, "palm").x), "hands really coincide")
	_check(not is_equal_approx(_part(rig.stand.get_node("plate_one"), "thumb").x, _part(rig.front, "thumb").x), "two thumbs remain")
	_press()
	_press()
	_check(K.found_first(game) and _journals("SIX FINGERS") == 1 and _journals("ONE SMALL HAND") == 0, "found once")
	_check(not rig.strap.visible and K.interact(game).is_empty(), "plates are done")
	_check(Save.write_save(game), "save")
	game._load_game()
	_check(K.found_first(game) and not game.level_root.get_meta("kiln_impressions").strap.visible, "evidence survives reload")


func _confession(show_her: bool, planks: bool) -> void:
	_mount({"trough_flooded": true, "dam_broken": true, "rim_met": true}, planks)
	_her()
	_check(K.interact(game).is_empty(), "nothing to show yet")
	_find()
	_check(K.found_first(game), "found before the pour")
	if show_her:
		_her()
		_check(K.interact(game).contains("SHOW SERAPHINA"), "offer")
		K.interact(game, true)
		K.interact(game, true)
		_advance(14)
		for id: String in ["e1", "e2", "e3"]:
			_check(lines.count("c3.ser.thumb_" + id) == 1, "early line " + id)
		_check(K.interact(game).is_empty(), "shown once")
	lines.clear()
	_pour()
	var tag := "shown %s planks %s: %s" % [show_her, planks, lines]
	_check(lines.has("c3.ser.thumb_shown") == show_her and lines.has("c3.ser.thumb_seen") != show_her, tag)
	_check(lines.has("c3.ser.thumb_left") == planks, tag)
	for id: String in ["c3.ser.24a", "c3.ser.24b", "c3.ser.24c"]:
		_check(not lines.has(id), "replaced " + tag)
	_check(lines.has("c3.ser.25") and lines.has("c3.ser.28") and game._state().key_forged, "the confession still completes")
	_her()
	_check(K.interact(game).is_empty(), "no late offer after an early find")


func _late() -> void:
	# Ignoring the plates leaves the original confession and progress alone.
	_mount({"trough_flooded": true, "dam_broken": true, "rim_met": true}, true)
	_pour()
	_check(lines.has("c3.ser.24b") and lines.has("c3.ser.24c") and game._state().key_forged, "default confession")
	_check(not str(lines).contains("thumb"), "no evidence lines by default")
	_find()
	_check(game.story_flags.has(K.LATE) and not K.found_first(game), "late flag")
	_check(_journals("ONE SMALL HAND") == 1 and _journals("SIX FINGERS") == 0, "late journal")
	game._state().gauntlet_triggered = true
	_her()
	_check(K.interact(game).is_empty(), "not during the Ladle")
	game._state().gauntlet_triggered = false
	game.narrative.submit_line({"id": "busy", "speaker_id": "seraphina", "line": "Wait.", "duration": 1.0})
	_check(K.interact(game).is_empty(), "never talks over an unfinished line")
	_advance(30)
	lines.clear()
	_check(K.interact(game).contains("SHOW SERAPHINA"), "late offer")
	K.interact(game, true)
	_advance(12)
	for id: String in ["l1", "l2", "l3"]:
		_check(lines.count("c3.ser.thumb_" + id) == 1, "late line " + id)
	_check(not lines.has("c3.ser.thumb_e1") and K.interact(game).is_empty(), "late aftermath only")
	# Evidence taken while she is still speaking counts as late and never swaps her words.
	_mount({"trough_flooded": true, "dam_broken": true, "rim_met": true})
	_start_pour()
	_advance(10)
	_find()
	_check(game.story_flags.has(K.LATE), "found mid-confession")
	_advance(60)
	_check(lines.has("c3.ser.24b") and not lines.has("c3.ser.thumb_seen"), "words already spoken")


func _strap() -> void:
	_mount()
	game.player.global_position = K.RACK_FRONT
	_check(K.interact(game).is_empty(), "no strap yet")
	_find()
	game.player.global_position = K.RACK_FRONT
	lines.clear()
	K.interact(game, true)
	K.interact(game, true)
	_advance(7)
	_check(lines.count("c3.war.thumb") == 1 and lines.count("c3.tor.thumb") == 1, "Ware and Torin answer once")
	_check(_journals("TWO FROM THE WATCH") == 1, "strap journal")
	_check(Save.write_save(game), "save")
	game._load_game()
	_check(game.level_root.get_node("fresh_pour_rack").has_node("watch_strap"), "strap stays buckled")
	# After the vessels fall silent it can still be returned, without voices.
	_mount({"act_complete": true, "great_gate_open": true, "colossus_dead": true, "key_forged": true})
	_find()
	game.player.global_position = K.RACK_FRONT
	K.interact(game, true)
	_advance(4)
	_check(game.story_flags.has(K.STRAPPED) and not lines.has("c3.war.thumb"), "silent vessels stay silent")


func _privacy() -> void:
	for choice: String in ["", Vigil.PUBLIC, Vigil.PRIVATE]:
		_mount()
		if not choice.is_empty():
			game.story_flags.append(choice)
		_find()
		_check(Vigil.result(game) == choice, "evidence leaves the vigil's choice alone")
	var spoken := str(K.LINES) + str(game.journal_entries)
	_check(not spoken.contains("Pip") and not spoken.contains("PIP"), "the child's name is never written here")


func _mount(extra := {}, planks := false) -> void:
	game.story_flags.clear()
	game.journal_entries.clear()
	game.has_ashen_key = false
	game.level_states["ch1_court"]["read_hesk_planks"] = planks
	var st := Registry.default_state("ch3_kiln")
	st.merge(extra, true)
	# The rim introduction has already played, so its lines never overlap these scenes.
	for seq: String in [Kiln.SEQ_ARRIVAL, Kiln.SEQ_RIM, Kiln.SEQ_VESSELS, Kiln.SEQ_TORIN, Kiln.SEQ_BRIEF]:
		st.story_world.completed_sequences[seq] = true
	game.level_states["ch3_kiln"] = st
	game._load_chapter("ch3_kiln", true, false)
	for enemy: CharacterBody3D in game.enemies.duplicate():
		game._damage_enemy(enemy, 9999)
	lines.clear()


func _stand(local: Vector3) -> void:
	game.player.global_position = game.level_root.get_meta("kiln_impressions").stand.to_global(local)


func _slide_to(notch: int) -> void:
	for i in K.LAST:
		if K._notch(game) == notch:
			return
		_stand(Vector3(signf(notch - K._notch(game)), 0, 1.4))
		K.interact(game, true)


func _press() -> void:
	_stand(Vector3(0, 0, 1.4))
	K.interact(game, true)


func _find() -> void:
	_slide_to(K.HANDS_MEET)
	_press()


func _her() -> void:
	game.player.global_position = game.level_root.get_meta("seraphina_holder").global_position + Vector3(1.2, 0, 0)


func _start_pour() -> void:
	game.player.global_position = game.hoist_lever.global_position + Vector3.UP
	_check(Kiln.pull_hoist_lever(game).is_empty(), "the pour starts without evidence gating it")


func _pour() -> void:
	_start_pour()
	_advance(76)


func _part(plate: Node3D, part: String) -> Vector3:
	return plate.get_node("hand/" + part).global_position


func _journals(title: String) -> int:
	return game.journal_entries.filter(func(entry: Dictionary) -> bool: return entry.title == title).size()


func _advance(seconds: float) -> void:
	for i in ceili(seconds / .05):
		game.elapsed += .05
		game.story_director.step_physics(.05)
		game.narrative.tick(.05)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)
