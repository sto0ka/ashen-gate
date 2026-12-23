extends SceneTree
## Scenery never lands the killing blow, enemies still can, a checkpoint never
## restores a dying player, the Ashen Key is in reach from the floor, and an
## executioner's shield lets part of a bolt through.
var game
var failed := 0


func _initialize():
	create_timer(100).timeout.connect(func(): quit(1))
	call_deferred("_run")


func check(ok: bool, what: String):
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame
	game.set_process(false)
	game.settings.difficulty = "Torment"
	game.hp = 5
	game.hurt_cooldown = 0.
	game._hurt(40, Vector3.ZERO, Color.RED, null, 1)
	check(game.hp == 1, "a hazard leaves one health")
	game.hurt_cooldown = 0.
	game._hurt(40, Vector3.ZERO, Color.RED, null, 1)
	check(game.hp == 1, "a hazard never heals or kills at one health")

	const Saves = preload("res://scripts/save_system.gd")
	game.hp = 5
	check(Saves.write_save(game, true) and Saves.write_save(game, false), "saves written")
	game._load_game(true)
	check(game.hp == game.max_hp / 2, "checkpoint restores to half health")
	game._load_game(false)
	check(game.hp == 5, "quicksave restores exact health")
	game.hurt_cooldown = 0.
	game._hurt(40)
	check(game.hp == 0, "enemies can still kill")
	game.hp = game.max_hp

	game._load_chapter("ch3_kiln", true, false)
	await physics_frame
	const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
	const Works = preload("res://scripts/chapters/kiln_works.gd")
	game.hp = 5
	game.hurt_cooldown = 0.
	game.player.global_position = Vector3(Works.LANE.position.x + .4, .05, Works.HZ)
	Works._scald(game, game.level_root)
	check(game.hp == 1, "steam scalds to one health, not zero (%d)" % game.hp)
	game.hp = 5
	game.hurt_cooldown = 0.
	game.player.global_position = Vector3(Works.HX, .05, Works.HZ)
	Works._slam(game, game.level_root, {})
	check(game.hp == 1, "the hammer crushes to one health, not zero (%d)" % game.hp)
	game.hp = game.max_hp
	game._pickup(Kiln.KEY_PICKUP, "ashen_key", "kiln_ashen_key")
	# Trough edge is z -3.6; the player's capsule stops about 0.45 m short of it.
	game.player.global_position = Vector3(0, .05, -3.1)
	game._update_pickups(.016)
	check(game.has_ashen_key, "key taken from the floor beside the trough")

	game._enemy(Vector3(0, .1, 20), true, "test_shield", false, "executioner")
	var foe: CharacterBody3D = game.enemies.back()
	check(foe.get_meta("has_shield", false), "test foe carries a shield")
	var before := int(foe.get_meta("hp"))
	var node := Node3D.new()
	node.set_meta("color", Color.WHITE)
	game.level_root.add_child(node)
	game._resolve_bolt_hit({"kind": "arbalest", "node": node, "velocity": Vector3.FORWARD}, {"collider": foe, "position": foe.global_position + Vector3.UP})
	var dealt := before - int(foe.get_meta("hp"))
	check(dealt > 0 and dealt < 42, "shield lets part of a bolt through, dealt %d" % dealt)
	foe.set_meta("hp", 1)
	foe.set_meta("shield_hp", 100.0)
	game._resolve_bolt_hit({"kind": "arbalest", "node": node, "velocity": Vector3.FORWARD}, {"collider": foe, "position": foe.global_position + Vector3.UP})
	check(not game.enemies.has(foe), "a bolt can finish a shielded foe")

	game._load_chapter("ch10_breach", true, false)
	await physics_frame
	const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
	var spike: Dictionary = game.level_root.get_meta("breach_spike_zones")[0]
	var spots := [Vector3(float(spike.x), .05, (float(spike.z0) + float(spike.z1)) * .5), game.level_root.get_meta("breach_vent_zones")[0]]
	for spot: Vector3 in spots:
		game.hp = 5
		game.hurt_cooldown = 0.
		game.player.global_position = spot
		Breach._detect_player_hazards(game)
		check(game.hp == 1, "Breach hazard at %s leaves one health (%d)" % [spot, game.hp])
	if failed == 0:
		print("FAIR HAZARDS PASS: hazards, checkpoints, key reach and shield bleed-through")
	game.queue_free()
	await process_frame
	await process_frame
	quit(mini(failed, 1))
