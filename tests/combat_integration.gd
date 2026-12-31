extends SceneTree

const Combat = preload("res://scripts/combat_systems.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)


# A supply that cannot be used stays, and says why once per approach.
func _check_full_supplies(game) -> void:
	var kept: Array = game.pickups.duplicate()
	var card: float = game.narrative.chapter_timer
	var had := [game.mana, game.green_mana, game.flasks]
	var spot := Vector3(10, .05, 15.7)
	game.pickups.clear()
	game.narrative.chapter_timer = 0.0
	for row in [["mana", "BLUE"], ["green", "GREEN"], ["flask", "FLASK"]]:
		var kind: String = row[0]
		var line: String = row[1] + " ALREADY FULL"
		var id := "full_test_" + kind
		game.mana = game.max_mana
		game.green_mana = game.max_mana
		game.flasks = 5
		game.player.position = spot + Vector3(6, 0, 0)
		game._pickup(spot + Vector3.UP * .8, kind, id)
		_quiet(game)
		game._update_pickups(.01)
		_check(game.message_raw == "", kind + ": silent from afar")

		game.player.position = spot
		game._message("SOMETHING MORE IMPORTANT", 2.0)
		game._update_pickups(.01)
		_check(game.message_raw == "SOMETHING MORE IMPORTANT", kind + ": another line is not covered")
		_quiet(game)
		game.narrative.chapter_timer = 1.0
		game._update_pickups(.01)
		_check(game.message_raw == "", kind + ": waits for the chapter card")
		game.narrative.chapter_timer = 0.0
		game._update_pickups(.01)
		_check(game.message_raw == line and game.message_time > 1.0, kind + ": says it is full")
		_check(game.labels.message.text == line, kind + ": the line is on screen")

		_quiet(game)
		for i in 30:
			game._update_pickups(.05)
		_check(game.message_raw == "", kind + ": no repeat while standing there")
		game.player.position = spot + Vector3(2.0, 0, 0)
		game._update_pickups(.01)
		game.player.position = spot
		game._update_pickups(.01)
		_check(game.message_raw == "", kind + ": no repeat at the edge of the reach")
		game.player.position = spot + Vector3(6, 0, 0)
		game._update_pickups(.01)
		game.player.position = spot
		game._update_pickups(.01)
		_check(game.message_raw == line, kind + ": says it again on the next approach")
		_check(game.pickups.size() == 1 and id not in game._state().taken, kind + ": stays in the world")

		match kind:
			"mana": game.mana -= 6
			"green": game.green_mana -= 6
			"flask": game.flasks -= 1
		game._update_pickups(.01)
		_check(game.pickups.is_empty() and id in game._state().taken, kind + ": is taken once there is room")
		game._state().taken.erase(id)
	_quiet(game)
	game.pickups.assign(kept)
	game.narrative.chapter_timer = card
	game.mana = had[0]
	game.green_mana = had[1]
	game.flasks = had[2]


func _quiet(game) -> void:
	game.message_raw = ""
	game.message_time = 0.0
	game.labels.message.text = ""


func _run() -> void:
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch2_tower", true, false)
	await physics_frame
	var ids := {}
	for enemy in game.enemies:
		ids[enemy.get_meta("id")] = enemy
	var stalker: CharacterBody3D = ids.tower_west_shr_b
	_check(stalker.get_meta("kind") == "stalker", "sound hunter behind gear")
	_check(stalker.get_meta("role", "") == "ambusher", "ambusher role")
	_check(ids.tower_west_exec.get_meta("armored"), "armour retained")
	game.player.position = Vector3(10, .05, 15.7)
	game.mana = game.max_mana
	game._update_pickups(.01)
	_check("tower_blue_1" not in game._state().taken, "full mana leaves crystal")
	game.mana -= 6
	game._update_pickups(.01)
	_check(game.mana == game.max_mana and game.labels.message.text == "BLUE MANA +6", "report actual gain")
	_check(game._state().taken.count("tower_blue_1") == 1, "consume crystal once")
	game.flasks = 5
	_check(game._take_supply("flask") == 0, "hold capped flask")
	game.green_mana = 0
	_check(game._take_supply("green") == 30 and game.green_mana == 30, "green crystal")

	_check_full_supplies(game)

	game.player.position = Vector3(-31, .05, -4.5)
	game.camera.look_at(stalker.position + Vector3.UP, Vector3.UP)
	await physics_frame
	stalker.set_meta("attack", 0.0)
	game._update_enemies(1.0 / 60)
	var cue := stalker.get_node_or_null("combat_cues") as Node3D
	_check(is_instance_valid(cue) and cue.visible, "visible windup through the game loop")
	stalker.set_meta("dormant", true)
	game._update_enemies(1.0 / 60)
	_check(is_instance_valid(cue) and not cue.visible, "dormancy hides existing warning")
	stalker.set_meta("dormant", false)

	# Give this target enough health to survive two overloads. No time passes
	# between applications except the simulated thaw and stagger recovery.
	stalker.set_meta("hp", 450)
	stalker.set_meta("max_hp", 1000)
	var elem = stalker.get_meta("elemental")
	game._apply_frost_to_enemy(stalker)
	_check(elem.is_solid_frozen() and is_equal_approx(elem.frozen_time, 5.0), "first hard freeze")
	elem.frozen_time = 1.0
	game._apply_frost_to_enemy(stalker)
	_check(is_equal_approx(elem.frozen_time, 1.0), "frozen target cannot be refreshed")
	elem.solid_frozen = false
	elem.frozen_time = 0.0
	game._apply_frost_to_enemy(stalker)
	_check(is_equal_approx(elem.frozen_time, 2.5), "repeat hard freeze is shorter")
	var water: Array[AABB] = []
	Combat._shock_enemy(game, stalker, water)
	_check(is_equal_approx(stalker.get_meta("stagger"), 1.4), "fresh shock after frost")
	stalker.set_meta("stagger", 0.0)
	Combat._shock_enemy(game, stalker, water)
	var repeated: float = stalker.get_meta("stagger")
	_check(repeated > 0 and repeated < 1.4, "repeat overload is shorter")
	game._state().dead.append("tower_west_shr_b")
	game._load_chapter("ch2_tower", true, false)
	await physics_frame
	for enemy in game.enemies:
		_check(enemy.get_meta("id") != "tower_west_shr_b", "respect legacy kill")
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("COMBAT INTEGRATION PASS: gallery, capped resources, control channels and legacy kill")
	quit(int(not failures.is_empty()))
