extends SceneTree

## Standalone headless test for Chapter XVII's boss district (briar_duel.gd).
## Verifies the Rust-Crowned Knight duel: dormancy outside the ring (no free
## ranged kill), activation, a telegraphed sweep, the delayed slam, parry and
## dodge openings, a distinct phase two, defeat, retry without a tether reset,
## and persistence across a checkpoint save/reload.

const BriarDuel = preload("res://scripts/chapters/briar_duel.gd")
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
	return game.level_root.get_meta("briar_duel_boss") if game.level_root.has_meta("briar_duel_boss") else null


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
	BriarDuel.step(game, game._state(), 1.0 / 60.0)


# Rebuild a fresh ch17 visit and hand back the duel state (duel keys merged).
func _fresh() -> Dictionary:
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game._load_chapter("ch17_briars", true, false)
	await physics_frame
	var st: Dictionary = game._state()
	st.keep_done = true
	st.barrow_done = true
	game._update_puzzles(1./60.)
	return st


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)

	await _dormancy_and_activation()
	await _combat_openings()
	await _phase_two_and_defeat()
	await _retry_without_reset()
	await _reload_persistence()

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if failures == 0:
		print("BRIAR DUEL PASS: dormancy, activation, sweep, slam, parry/dodge, phase two, defeat, retry, reload")
	quit(failures)


# --------------------------------------------------------------------------
# 1. Dormant outside the ring; active inside it.
# --------------------------------------------------------------------------
func _dormancy_and_activation() -> void:
	var st := await _fresh()
	var boss: CharacterBody3D = _boss()
	_check(is_instance_valid(boss), "boss spawned")
	_check(not game.enemies.has(boss), "boss starts dormant (not in enemies)")
	_check(game.boss == null, "no boss HUD while dormant")

	# No free ranged kill from outside: dormant boss is untouchable.
	var hp0 := int(boss.get_meta("hp"))
	game._damage_enemy(boss, 9999)
	_check(int(boss.get_meta("hp")) == hp0, "dormant boss takes no damage")
	_check(is_instance_valid(boss) and not boss.is_queued_for_deletion(), "dormant boss survives a lethal hit")

	for i in 12:
		await _step()
	_check(not game.enemies.has(boss), "still dormant while player stays outside")
	_check(not bool(st.duel_active), "duel not yet activated")

	# Enter the ring.
	game.player.global_position = Vector3(0.0, 0.05, -30.0)
	for i in 20:
		await _step()
	_check(game.enemies.has(boss), "boss active inside the ring")
	_check(game.boss == boss, "boss HUD shows the active knight")
	_check(bool(st.duel_active), "duel_active recorded")


# --------------------------------------------------------------------------
# 2. Telegraphed sweep + delayed slam + parry + dodge openings.
# --------------------------------------------------------------------------
func _combat_openings() -> void:
	var st := await _fresh()
	game.player.global_position = Vector3(0.0, 0.05, -30.0)
	for i in 4:
		await _step()
	var boss: CharacterBody3D = _boss()
	_check(game.enemies.has(boss), "boss active for combat checks")

	# --- Sweep: windup shows a telegraph, then damages a player in its arc. ---
	_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -42.0))
	boss = _boss()
	game.hp = 100
	game.hurt_cooldown = 0.0
	boss.set_meta("stagger", 0.)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "sweep")
	boss.set_meta("duel_timer", 0.02)
	await _step()
	await _step()
	_check(game.hp < 100, "sweep damages a player in its arc (got hp=%d)" % game.hp)

	# --- Delayed slam: two-stage telegraph, then radial damage at the impact. ---
	_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -43.0))
	boss = _boss()
	game.hp = 100
	game.hurt_cooldown = 0.0
	boss.set_meta("stagger", 0.)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "slam")
	boss.set_meta("duel_timer", 0.02)
	await _step()
	await _step()
	_check(str(boss.get_meta("duel_state")) == "slam_hold", "slam enters its delayed hold")
	var slam_ring: Node3D = boss.get_meta("duel_slam")
	_check(is_instance_valid(slam_ring) and slam_ring.visible, "slam hold shows the target ring")
	boss.set_meta("duel_timer", 0.01)
	await _step()
	_check(game.hp < 100, "slam damages a player at the impact point")

	# --- Parry opening: a parried swing staggers the knight and deals no damage. ---
	_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -42.0))
	boss = _boss()
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.mana = 50
	game.parry_active_timer = 0.28
	boss.set_meta("stagger", 0.0)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "sweep")
	boss.set_meta("duel_timer", 0.01)
	await _step()
	_check(game.hp == 100, "parried sweep deals no damage")
	_check(float(boss.get_meta("stagger")) >= 1.8, "parry staggers the knight (%.2f)" % float(boss.get_meta("stagger")))
	_check(game.mana >= 74, "parry refunds mana")

	# --- Dodge opening: leaving the arc before the swing avoids the hit. ---
	_place(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -42.0))
	boss = _boss()
	game.hp = 100
	game.hurt_cooldown = 0.0
	boss.set_meta("stagger", 0.)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "sweep")
	boss.set_meta("duel_timer", 0.02)
	await _step()
	_check(game.hp == 100, "sweep not yet released during windup")
	game.player.global_position = Vector3(0.0, 0.0, -60.0)  # dodge out of the arc
	await _step()
	_check(game.hp == 100, "dodged sweep misses")


# --------------------------------------------------------------------------
# 3. Distinct phase two and defeat.
# --------------------------------------------------------------------------
func _phase_two_and_defeat() -> void:
	var st := await _fresh()
	game.player.global_position = Vector3(0.0, 0.05, -30.0)
	for i in 4:
		await _step()
	var boss: CharacterBody3D = _boss()
	_check(game.enemies.has(boss), "boss active for phase/defeat")

	boss.set_meta("hp", 300)
	await _step()
	_check(int(boss.get_meta("duel_phase")) == 1, "phase two triggers below half health")
	_check(int(st.duel_phase) == 1, "phase persisted to state")

	_check(boss.get_meta("duel_state") == "stagger", "transition gives an opening")
	for i in 100:
		await _step()
	_check(boss.get_meta("duel_state") != "stagger", "knight resumes after phase stagger")

	boss.get_meta("elemental").apply_frost(.1, true)
	await _step()
	_check(boss.get_meta("duel_state") == "frozen", "solid frost interrupts the knight")
	for i in 12:
		await _step()
	_check(boss.get_meta("duel_state") == "windup", "knight attacks again after thawing")

	# Killing the knight before his slam lands must remove the ground warning.
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "slam")
	boss.set_meta("duel_timer", .2)
	await _step()
	var ring: Node3D = boss.get_meta("duel_slam")
	_check(ring.visible, "ground warning visible before defeat")
	game._damage_enemy(boss, 9999)
	await _step()
	_check(not is_instance_valid(ring), "ground warning freed with knight")
	_check(bool(st.duel_done), "duel_done set on defeat")
	_check(int(st.duel_hp) == 0, "duel_hp cleared on defeat")
	_check(game.boss == null, "boss HUD cleared after defeat")
	_check(not is_instance_valid(_boss()) or not game.enemies.has(_boss()), "boss removed after defeat")


# --------------------------------------------------------------------------
# 4. Retreat to rest/retry keeps hp (no tether reset).
# --------------------------------------------------------------------------
func _retry_without_reset() -> void:
	var st := await _fresh()
	game.player.global_position = Vector3(0.0, 0.05, -30.0)
	for i in 4:
		await _step()
	var boss: CharacterBody3D = _boss()
	_check(game.enemies.has(boss), "boss active before retry")

	boss.set_meta("hp", 320)
	await _step()
	_check(int(st.duel_hp) == 320, "damage synced to state")

	# Retreat out of the ring.
	game.player.global_position = Vector3(0.0, 0.05, 10.0)
	for i in 6:
		await _step()
	_check(not game.enemies.has(boss), "boss dormant after retreat")
	_check(int(boss.get_meta("hp")) == 320, "hp preserved after retreat (no reset)")

	# Re-enter: same hp, fight resumes.
	game.player.global_position = Vector3(0.0, 0.05, -30.0)
	for i in 6:
		await _step()
	_check(game.enemies.has(boss), "boss re-activates on return")
	_check(int(boss.get_meta("hp")) == 320, "hp still 320 after re-entry")


# --------------------------------------------------------------------------
# 5. Checkpoint save/reload persistence (mid-fight and victory).
# --------------------------------------------------------------------------
func _reload_persistence() -> void:
	# Mid-fight: hp and phase survive a checkpoint reload.
	var st := await _fresh()
	game.player.global_position = Vector3(0.0, 0.05, -30.0)
	for i in 4:
		await _step()
	var boss: CharacterBody3D = _boss()
	boss.set_meta("hp", 300)
	await _step()
	_check(int(st.duel_hp) == 300 and int(st.duel_phase) == 1, "mid-fight state ready for save")
	_check(Save.write_save(game, true), "checkpoint written")
	game._load_game(true)
	await physics_frame
	st = game._state()
	_check(int(st.duel_hp) == 300 and int(st.duel_phase) == 1, "mid-fight hp/phase restored from checkpoint")
	await physics_frame
	boss = _boss()
	_check(is_instance_valid(boss) and int(boss.get_meta("hp")) == 300, "rebuilt knight resumes at 300 hp")

	_check(boss.has_meta("duel_aura") and is_instance_valid(boss.get_meta("duel_aura")), "phase two aura restores on reload")

	# Victory: duel_done survives, and the knight is not re-spawned.
	st = await _fresh()
	game.player.global_position = Vector3(0.0, 0.05, -30.0)
	for i in 4:
		await _step()
	boss = _boss()
	game._damage_enemy(boss, 9999)
	await _step()
	_check(bool(st.duel_done), "victory before save")
	_check(Save.write_save(game, true), "victory checkpoint written")
	game._load_game(true)
	await physics_frame
	st = game._state()
	_check(bool(st.duel_done), "duel_done restored from checkpoint")
	await physics_frame
	_check(not is_instance_valid(_boss()), "knight not re-spawned after victory")
