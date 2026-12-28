extends SceneTree
## The big fights are fair at both ends: nothing a boss called up kills the player
## during its last words, nobody can shoot one that only stands there, and the ring on
## the ground is as wide as the blow.
const Duel = preload("res://scripts/chapters/briar_duel.gd")
const Witness = preload("res://scripts/chapters/isle_witness.gd")
const Tower = preload("res://scripts/chapters/chapter_2_tower.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Cues = preload("res://scripts/depth/combat_cues.gd")
const DT := 1.0 / 60.0
var game
var failures := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	create_timer(150).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _warden()
	await _ladle()
	await _knight()
	await _witness()
	await _gate_lord()
	await _avun()
	if failures == 0:
		print("BIG FIGHTS PASS")
	quit(mini(failures, 1))


func _load(chapter: String) -> Dictionary:
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game._load_chapter(chapter, true, false)
	await physics_frame
	return game._state()


func _stand(at: Vector3) -> void:
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	game.hp = game.max_hp
	game.hurt_cooldown = 0.0


func _fight(frames: int) -> void:
	for i in frames:
		await physics_frame
		game.hurt_cooldown = maxf(0.0, game.hurt_cooldown - DT)
		game._update_enemies(DT)
		game._update_enemy_bolts(DT)
		game._update_shockwaves(DT)
		game._update_puzzles(DT)


func _called(prefix: String) -> int:
	return game.enemies.filter(func(e): return str(e.get_meta("id")).begins_with(prefix)).size()


func _warden() -> void:
	var st := await _load("ch2_tower")
	for ward in game.wards.duplicate():
		game._shatter_ward(ward)
	_stand(Vector3(0, 8.4, -27.64))
	Tower._spawn_warden(game)
	game.triggered_volumes["belfry_sanctum"] = true
	var boss: CharacterBody3D = game.boss
	boss.global_position = Vector3(0, 9.5, -32)
	await _fight(150)
	_check(game.hp == game.max_hp and boss.global_position.distance_to(Vector3(0, 9.5, -32)) < .5, "he lets a player on the stairs be")
	game._damage_enemy(boss, 40)
	var answered := false
	for i in 300:
		await _fight(1)
		answered = answered or not game.enemy_bolts.is_empty()
	_check(answered and game.hp < game.max_hp, "he answers a shot from the stairs: %d" % game.hp)
	_check(boss.global_position.z < -30.5, "he stays in the belfry")
	_stand(Vector3(0, 9.6, -38))
	boss.global_position = Vector3(0, 9.5, -44.2)
	for i in 2:
		game._enemy(Vector3(2.5 - 5.0 * i, 9.65, -38.5), false, "warden_shr_0_%d" % i, false, "shrieker")
	game._enemy_cast_triple(boss)
	game._damage_enemy(boss, 9999)
	_check(st.boss_dead and _called("warden_shr_") == 0 and game.enemy_bolts.is_empty(), "the shriekers go down with him")
	game.hp = 18
	await _fight(240)
	_check(game.hp == 18, "nothing hurts anybody during the confession: %d" % game.hp)


func _ladle() -> void:
	var st := await _load("ch3_kiln")
	Kiln.spawn_meltdown_encounter(game)
	var boss: CharacterBody3D = game.boss
	_stand(Vector3(0, .1, -3))
	boss.set_meta("emerge_timer", 0.0)
	await _fight(30)
	var from := boss.global_position
	game._damage_enemy(boss, 20)
	game.hp = 100000
	await _fight(300)
	_check(boss.global_position.distance_to(from) > 1.0 or not str(boss.get_meta("pending")).is_empty(), "the Ladle comes for a player shooting from the hall")
	_check(_called("kiln_meltdown_") == 2, "it called two")
	game._damage_enemy(boss, 9999)
	_check(st.colossus_dead and _called("kiln_meltdown_") == 0, "they go down with it")


## Distance of the farthest hit against the ring drawn for it.
func _reach(module, state: Dictionary, boss: CharacterBody3D, key: String, attack: String, warn: MeshInstance3D) -> void:
	var farthest := 0.0
	var ring := 0.0
	for tenth in range(20, 62, 2):
		boss.global_position = Vector3(0, 0, -46)
		boss.rotation.y = PI
		boss.velocity = Vector3.ZERO
		boss.set_meta("stagger", 0.0)
		_stand(Vector3(0, .05, -46 + tenth * .1))
		boss.set_meta(key + "_state", "windup")
		boss.set_meta(key + "_attack", attack)
		boss.set_meta(key + "_timer", .03)
		if attack == "lunge":
			boss.set_meta("duel_lunge_dir", Vector3(0, 0, 1))
		for i in 30 if attack == "lunge" else 4:
			await physics_frame
			module.step(game, state, DT)
			if warn.visible:
				ring = (warn.mesh as TorusMesh).outer_radius
		if game.hp < game.max_hp:
			farthest = tenth * .1
	_check(farthest > 1.9 and ring >= farthest and ring - farthest < .75, "%s reaches %.1f, its ring %.2f" % [attack, farthest, ring])


func _knight() -> void:
	var st := await _load("ch17_briars")
	st.keep_done = true
	st.barrow_done = true
	_stand(Vector3(0, .05, -30))
	for i in 4:
		await physics_frame
		Duel.step(game, st, DT)
	var boss: CharacterBody3D = game.level_root.get_meta("briar_duel_boss")
	for attack: String in ["sweep", "lunge"]:
		await _reach(Duel, st, boss, "duel", attack, boss.get_meta("duel_warn"))
	_check(Duel._player_inside_arena(Vector3(20.6, 0, -40)) and Duel._player_inside_arena(Vector3(0, 0, -66.9)), "no safe strip along the wall")


func _witness() -> void:
	var st := await _load("ch18_isle")
	st.village_done = true
	st.forge_done = true
	_stand(Vector3(0, .05, -40))
	for i in 4:
		await physics_frame
		Witness.step(game, st, DT)
	var boss: CharacterBody3D = game.level_root.get_meta("isle_witness_boss")
	for attack: String in ["sweep", "thrust", "whirlwind"]:
		await _reach(Witness, st, boss, "witness", attack, boss.get_meta("witness_warn"))
	_check(Witness._player_inside_meadow(Vector3(0, 0, -75.0)), "no safe strip by the sea wall")


func _gate_lord() -> void:
	var st := await _load("ch10_breach")
	var lord: CharacterBody3D = game.boss
	# Clear the breaker behind us so his own charge cannot hit us in the back.
	for enemy in game.enemies.duplicate():
		if enemy.get_meta("id") == "breach_breaker_3":
			game._damage_enemy(enemy, 9999)
	_stand(Vector3(0, .05, -30.9))
	_check(lord.get_meta("env_only"), "the wall alone can fell him")
	_check(not Cues._is_eligible(lord), "no opening is promised on one who cannot be wounded")
	lord.set_meta("attack", 0.0)
	await _fight(1)
	_check(Cues._is_eligible(lord), "the path of his charge is shown")
	var cap: Node3D = game.level_root.get_meta("breach_capstone")
	_check(not cap.get_meta("lined_up"), "no charge shortcut past the foundry")
	st.gate_flooded = true
	st.foundry_done = true
	await _fight(15)
	_check(cap.get_meta("lined_up") and not st.capstone_dropped, "the ring warns during windup")
	var gate_kills := int(st.crush_kills)
	_stand(Vector3(3, .05, -30.9))
	await _fight(40)
	_check(st.capstone_dropped and Breach._lord_in_ring(game) and lord.get_meta("stagger") > 0.0 and lord.get_meta("rush_timer") == 0.0, "a sidestep lets his charge trip the chain and stop him")
	await _fight(45)
	_check(st.lord_dead and st.capstone_settled and st.crush_kills == gate_kills + 1, "one drop without the lever")
	_check(game.hp == game.max_hp, "the charge missed: %d HP" % game.hp)


func _avun() -> void:
	await _load("ch1_court")
	for enemy in game.enemies.duplicate():
		if enemy.get_meta("id") == "court_stalker":
			game._damage_enemy(enemy, 9999)
	_check("avun_quiet" in game.story_flags, "Keeper Avun gets his quiet")
