extends SceneTree

## Standalone headless test for Chapter XVIII's duel district (isle_witness.gd).
## Verifies the Last Witness: dormancy outside the meadow (no free ranged kill),
## activation only with both halves, a telegraphed sweep, the two-stage overhead,
## the gale-driven whirlwind, parry/counter stance breaks, the yield-instead-of-
## death path, the alternative (offer the two halves), retry without a softlock,
## and persistence across a checkpoint save/reload.

const IsleWitness = preload("res://scripts/chapters/isle_witness.gd")
const Save = preload("res://scripts/save_system.gd")

var game
var failures := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: %s" % msg)
	assert(ok, msg)


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _boss() -> CharacterBody3D:
	return game.level_root.get_meta("isle_witness_boss") if game.level_root.has_meta("isle_witness_boss") else null


func _place(boss_pos: Vector3, player_pos: Vector3) -> void:
	var boss: CharacterBody3D = _boss()
	boss.global_position = boss_pos
	boss.rotation.y = PI
	boss.velocity = Vector3.ZERO
	game.player.global_position = player_pos
	game.player.velocity = Vector3.ZERO


func _step() -> void:
	await physics_frame
	game._update_enemies(1.0 / 60.0)
	IsleWitness.step(game, game._state(), 1.0 / 60.0)


func _fresh() -> Dictionary:
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game._load_chapter("ch18_isle", true, false)
	await physics_frame
	var st: Dictionary = game._state()
	st.village_done = true
	st.forge_done = true
	await physics_frame
	return st


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)

	await _dormancy_and_activation()
	await _attacks_and_parry()
	await _yield_not_death()
	await _alternative_solution()
	await _retreat_and_return()
	await _reload_persistence()

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if failures == 0:
		print("ISLE WITNESS PASS: dormancy, activation, telegraphs, parry/counter, yield-not-death, alternative, retry, reload")
	quit(failures)


# --------------------------------------------------------------------------
# 1. Dormant outside the meadow; active only with both halves inside it.
# --------------------------------------------------------------------------
func _dormancy_and_activation() -> void:
	var st := await _fresh()
	var boss: CharacterBody3D = _boss()
	_check(is_instance_valid(boss), "champion spawned")
	_check(not game.enemies.has(boss), "champion starts dormant (not in enemies)")

	# No free ranged kill from outside the meadow: dormant champion is untouchable.
	var hp0 := int(boss.get_meta("hp"))
	game._damage_enemy(boss, 9999)
	_check(int(boss.get_meta("hp")) == hp0, "dormant champion takes no damage")
	_check(is_instance_valid(boss) and not boss.is_queued_for_deletion(), "dormant champion survives a lethal hit")

	# Inside the meadow but missing a half: still dormant.
	game.player.global_position = Vector3(0.0, 0.05, -40.0)
	st.village_done = false
	for i in 12:
		await _step()
	_check(not game.enemies.has(boss), "champion stays dormant without the village half")
	_check(not bool(st.witness_active), "duel not yet activated")

	# Both halves restored: she wakes.
	st.village_done = true
	for i in 4:
		await _step()
	_check(game.enemies.has(boss), "champion active inside the meadow with both halves")
	_check(bool(st.witness_active), "witness_active recorded")


# --------------------------------------------------------------------------
# 2. Telegraphs: sweep, delayed overhead, gale whirlwind, and the parry counter.
# --------------------------------------------------------------------------
func _attacks_and_parry() -> void:
	var st := await _fresh()
	game.player.global_position = Vector3(0.0, 0.05, -40.0)
	for i in 4:
		await _step()
	var boss: CharacterBody3D = _boss()
	_check(game.enemies.has(boss), "champion active for combat checks")

	# --- Sweep: windup shows a telegraph, then damages a player in its arc. ---
	_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -43.0))
	boss = _boss()
	game.hp = 100
	game.hurt_cooldown = 0.0
	boss.set_meta("stagger", 0.0)
	boss.set_meta("witness_state", "windup")
	boss.set_meta("witness_attack", "sweep")
	boss.set_meta("witness_timer", 0.02)
	await _step()
	await _step()
	_check(game.hp < 100, "sweep damages a player in its arc (got hp=%d)" % game.hp)

	# --- Parry: a parried sweep staggers her and breaks one stance, no damage. ---
	_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -43.0))
	boss = _boss()
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.mana = 50
	game.parry_active_timer = 0.28
	boss.set_meta("stagger", 0.0)
	boss.set_meta("witness_state", "windup")
	boss.set_meta("witness_attack", "sweep")
	boss.set_meta("witness_timer", 0.01)
	await _step()
	_check(game.hp == 100, "parried sweep deals no damage")
	_check(float(boss.get_meta("stagger")) >= 1.8, "parry staggers the champion (%.2f)" % float(boss.get_meta("stagger")))
	await _step()
	_check(int(st.witness_stance) == 2, "parry breaks one stance (got %d)" % int(st.witness_stance))

	# --- Overhead: two-stage telegraph, then radial damage at the impact. ---
	_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -43.0))
	boss = _boss()
	game.hp = 100
	game.hurt_cooldown = 0.0
	boss.set_meta("stagger", 0.0)
	boss.set_meta("witness_state", "windup")
	boss.set_meta("witness_attack", "overhead")
	boss.set_meta("witness_timer", 0.02)
	await _step()
	await _step()
	_check(str(boss.get_meta("witness_state")) == "hold", "overhead enters its delayed hold")
	var ring: Node3D = boss.get_meta("witness_slam")
	_check(is_instance_valid(ring) and ring.visible, "overhead hold shows the target ring")
	boss.set_meta("witness_timer", 0.01)
	await _step()
	_check(game.hp < 100, "overhead damages a player at the impact point")

	# --- Read the wind: a gale turns a sweep into the committed whirlwind. ---
	_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -43.0))
	boss = _boss()
	st.gust = 0.8
	boss.set_meta("stagger", 0.0)
	boss.set_meta("witness_state", "idle")
	boss.set_meta("witness_timer", 0.0)
	boss.set_meta("witness_sequence", 0)
	boss.set_meta("witness_phase", 0)
	await _step()
	_check(str(boss.get_meta("witness_attack")) == "whirlwind", "gale turns a sweep into the whirlwind (got %s)" % str(boss.get_meta("witness_attack")))
	st.gust = 0.0


# --------------------------------------------------------------------------
# 3. Three parries break her stance; she yields instead of dying.
# --------------------------------------------------------------------------
func _yield_not_death() -> void:
	var st := await _fresh()
	game.player.global_position = Vector3(0.0, 0.05, -40.0)
	for i in 4:
		await _step()
	var boss: CharacterBody3D = _boss()
	_check(game.enemies.has(boss), "champion active for the yield test")

	for _parry in 3:
		_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -43.0))
		boss = _boss()
		game.hp = 100
		game.hurt_cooldown = 0.0
		game.parry_active_timer = 0.28
		boss.set_meta("stagger", 0.0)
		boss.set_meta("witness_state", "windup")
		boss.set_meta("witness_attack", "sweep")
		boss.set_meta("witness_timer", 0.01)
		await _step()
		await _step()

	_check(bool(st.witness_done), "witness_done set after three parries")
	_check(bool(st.witness_yielded), "witness_yielded recorded")
	_check(int(st.witness_stance) == 0, "stance drained to zero")
	_check(not st.get("dead", []).has(IsleWitness.BOSS_ID), "champion not added to the dead list")

	# She kneels and is removed cleanly — no gibs, no "FOE VANQUISHED".
	for i in 90:
		await _step()
	_check(not is_instance_valid(_boss()), "champion freed after the yield")


# --------------------------------------------------------------------------
# 4. Alternative solution: offer the two halves instead of fighting.
# --------------------------------------------------------------------------
func _alternative_solution() -> void:
	var st := await _fresh()
	game.player.global_position = Vector3(0.0, 0.05, -40.0)
	for i in 4:
		await _step()
	var boss: CharacterBody3D = _boss()
	_check(game.enemies.has(boss), "champion active for the alternative")
	_check(bool(st.witness_active), "witness_active true")

	_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -45.0))
	var hint := IsleWitness.interact(game, false)
	_check(hint.contains("OFFER THE TWO HALVES"), "offer prompt near the champion (got '%s')" % hint)
	IsleWitness.interact(game, true)
	_check(bool(st.witness_done), "offering the halves makes her yield")
	_check(bool(st.witness_yielded), "yield recorded via the alternative")


# --------------------------------------------------------------------------
# 5. Retreat to rest/retry: no softlock, no accidental death.
# --------------------------------------------------------------------------
func _retreat_and_return() -> void:
	var st := await _fresh()
	game.player.global_position = Vector3(0.0, 0.05, -40.0)
	for i in 4:
		await _step()
	var boss: CharacterBody3D = _boss()
	_check(game.enemies.has(boss), "champion active before retry")

	# Heavy damage can never kill her — the sentinel hp absorbs it, no death path.
	game._damage_enemy(boss, 9999)
	_check(is_instance_valid(boss) and game.enemies.has(boss), "champion survives heavy damage (yields, never dies)")
	_check(int(boss.get_meta("hp")) > 0, "sentinel hp stays positive")

	# Retreat south out of the meadow: she goes dormant again.
	game.player.global_position = Vector3(0.0, 0.05, 10.0)
	for i in 6:
		await _step()
	_check(not game.enemies.has(boss), "champion dormant after retreat")

	# Return: the duel resumes.
	game.player.global_position = Vector3(0.0, 0.05, -40.0)
	for i in 6:
		await _step()
	_check(game.enemies.has(boss), "champion re-activates on return")


# --------------------------------------------------------------------------
# 6. Checkpoint save/reload persistence (mid-duel and victory).
# --------------------------------------------------------------------------
func _reload_persistence() -> void:
	# Mid-duel stance survives a checkpoint reload, and rebuild restores her.
	var st := await _fresh()
	game.player.global_position = Vector3(0.0, 0.05, -40.0)
	for i in 4:
		await _step()
	var boss: CharacterBody3D = _boss()
	_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -43.0))
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.parry_active_timer = 0.28
	boss.set_meta("stagger", 0.0)
	boss.set_meta("witness_state", "windup")
	boss.set_meta("witness_attack", "sweep")
	boss.set_meta("witness_timer", 0.01)
	await _step()
	await _step()
	_check(int(st.witness_stance) == 2, "mid-duel stance 2 ready for save")
	_check(Save.write_save(game, true), "checkpoint written")
	game._load_game(true)
	await physics_frame
	st = game._state()
	_check(int(st.witness_stance) == 2, "stance restored from checkpoint")
	await physics_frame
	boss = _boss()
	_check(is_instance_valid(boss), "champion rebuilt after reload")
	_check(int(boss.get_meta("witness_phase")) == 0, "phase restored on rebuild")

	# Victory: witness_done survives, and the champion is not re-spawned.
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game._load_chapter("ch18_isle", true, false)
	await physics_frame
	st = game._state()
	st.village_done = true
	st.forge_done = true
	st.witness_done = true
	st.witness_yielded = true
	st.witness_stance = 0
	await physics_frame
	_check(Save.write_save(game, true), "victory checkpoint written")
	game._load_game(true)
	await physics_frame
	st = game._state()
	_check(bool(st.witness_done), "witness_done restored from checkpoint")
	_check(not is_instance_valid(_boss()), "champion not spawned after victory")
