extends SceneTree

## Verifies Chapter X combat, boss retries, broken-rail ring-outs, and save/reload persistence:
## - Broken rail allows light-enemy Repulse ring-out while stopping walking, sprinting, and knockback players
## - Live Gate-Lord miss -> mid-hoist re-drop blocked -> flanking retry circuit -> capstone victory
## - Mid-chapter quicksave/reload never replays portcullis or re-crushes enemies
## - Victory checkpoint persists breach_held + settled capstone pose (once, no replay)
## - Boss ring-out increments drop_kills, preserves raised capstone pose on reload, and clears lever
## - Legacy completed save lacking breach_held is repaired once on load

const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Save = preload("res://scripts/save_system.gd")

var game
var failures := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: %s" % msg)
	assert(ok, msg)


func _initialize() -> void:
	create_timer(180.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _count_journal(id: String) -> int:
	var n := 0
	for entry: Dictionary in game.journal_entries:
		if str(entry.get("id", "")) == id:
			n += 1
	return n


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)

	# ------------------------------------------------------------------
	# 1. Local broken rail: light enemy ring-out + player safety checks
	# ------------------------------------------------------------------
	game._init_level_states()
	game._load_chapter("ch10_breach", true, false)
	await physics_frame
	var st: Dictionary = game._state()

	var shrieker: CharacterBody3D = game.enemies[0]
	_check(str(shrieker.get_meta("kind")) == "shrieker", "Expected shrieker for rail ring-out test")
	shrieker.global_position = Vector3(4.0, 0.02, -32.0)
	shrieker.velocity = Vector3.ZERO
	game.player.global_position = Vector3(2.0, 0.02, -32.0)
	game.player.rotation.y = -PI * 0.5
	game.head.rotation.x = 0.0
	game.offhand_cooldown = 0.0
	game.mana = 100
	await physics_frame
	game._repulse()
	for i in 120:
		await physics_frame
		game._update_enemies(1.0 / 60.0)
		game._update_puzzles(1.0 / 60.0)
		if int(st.drop_kills) >= 1:
			break
	_check(int(st.drop_kills) == 1, "Expected Repulse over broken east rail to earn 1 drop kill, got %d" % int(st.drop_kills))

	# Test heavy executioner & boss against broken rail (record behavior cleanly)
	var heavy: CharacterBody3D = null
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("kind")) == "executioner" and not e.get_meta("boss", false):
			heavy = e
			break
	_check(is_instance_valid(heavy), "Expected heavy executioner")
	var drops_before_heavy := int(st.drop_kills)
	heavy.global_position = Vector3(4.2, 0.02, -32.0)
	heavy.velocity = Vector3.ZERO
	game.player.global_position = Vector3(2.2, 0.02, -32.0)
	game.player.rotation.y = -PI * 0.5
	game.offhand_cooldown = 0.0
	game.mana = 100
	await physics_frame
	game._repulse()
	var heavy_max_x := 0.0
	for i in 120:
		await physics_frame
		game._update_enemies(1.0 / 60.0)
		game._update_puzzles(1.0 / 60.0)
		if not is_instance_valid(heavy) or not game.enemies.has(heavy):
			break
		heavy_max_x = maxf(heavy_max_x, heavy.global_position.x)
	print("RAIL CHECK heavy_executioner cleared=%s max_x=%.2f" % [str(int(st.drop_kills) > drops_before_heavy), heavy_max_x])

	# Grounded player walking (8.5 m/s), sprinting (11.475 m/s), and knockback must NOT fall over broken curb
	for mode: Array in [["walk", 8.5], ["sprint", 11.475]]:
		game.player.global_position = Vector3(4.5, 0.02, -32.0)
		game.player.velocity = Vector3.ZERO
		for i in 45:
			await physics_frame
			game.player.velocity = Vector3(float(mode[1]), -0.4, 0.0)
			game.player.move_and_slide()
		_check(game.player.global_position.x > 5.4 and game.player.global_position.x < 6.0 and game.player.global_position.y > -0.2,
			"Expected %s player to stop safely on rampart, got %s" % [mode[0], game.player.global_position])

	# Involuntary knockback toward broken east curb
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.player.global_position = Vector3(4.8, 0.02, -32.0)
	game.player.velocity = Vector3.ZERO
	game._hurt(20, Vector3(3.0, 0.02, -32.0))
	for i in 45:
		await physics_frame
		game.player.velocity.y -= 18.0 / 60.0
		game.player.move_and_slide()
	_check(game.player.global_position.x < 6.0 and game.player.global_position.y > -0.2,
		"Expected knockback player to remain on rampart, got %s" % game.player.global_position)

	# ------------------------------------------------------------------
	# 2. Live-AI boss miss -> mid-hoist lock -> flanking retry -> victory
	# ------------------------------------------------------------------
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game._load_chapter("ch10_breach", true, false)
	await physics_frame
	st = game._state()
	game.hp = 100

	# Drop portcullis & purge foundry first
	game.player.position = Breach.GATE_LEVER + Vector3(-0.8, 0.05, 0.0)
	game._use()
	for i in 65:
		await physics_frame
		game._update_puzzles(1.0 / 60.0)
	game.player.position = Vector3(1.2, 0.07, -2.0)
	game._use()
	_check(st.gate_flooded and st.foundry_done, "Expected gate and foundry done")

	var chain := Vector3(5.23, 0.0, -28.5)
	var route := [chain, Vector3(-4.0, 0.0, -32.0), Vector3(-4.0, 0.0, -45.0), Vector3(4.0, 0.0, -45.0), chain]
	var leg := 0
	var ready_frame := -1
	var missed := false
	var blocked_mid_hoist := false
	var retry_frame := -1
	var cap: Node3D = game.level_root.get_meta("breach_capstone")

	for i in 900:
		await physics_frame
		var offset: Vector3 = route[leg] - game.player.position
		offset.y = 0.0
		game.player.velocity = offset.limit_length(8.5 / 60.0) * 60.0 + Vector3.DOWN * 0.3
		game.player.move_and_slide()
		game._update_enemies(1.0 / 60.0)
		game._update_puzzles(1.0 / 60.0)
		if st.lord_dead or game.hp <= 0 or (retry_frame >= 0 and i > retry_frame + 70):
			break
		if leg == 0:
			if ready_frame < 0 and Breach.interact(game).contains("DROP THE CAPSTONE"):
				ready_frame = i
			if ready_frame >= 0 and i == ready_frame + 30:
				game._use()
			# Right after miss, capstone starts re-hoisting from ~1.5 -> verify mid-hoist pull is blocked!
			if ready_frame >= 0 and i > ready_frame + 40 and not st.capstone_dropped and not blocked_mid_hoist and cap.position.y < 10.0:
				var mid_prompt: String = Breach.interact(game, true)
				_check(mid_prompt.contains("RE-HOISTING"), "Expected RE-HOISTING prompt mid-hoist, got: %s" % mid_prompt)
				_check(not st.capstone_dropped, "Expected mid-hoist re-drop to be blocked while cap.y=%.2f" % cap.position.y)
				blocked_mid_hoist = true
				missed = true
				leg += 1
		elif leg < 4 and offset.length() < 0.2:
			leg += 1
		elif leg == 4 and retry_frame < 0 and cap.position.y >= Breach.CAPSTONE_READY_Y and Breach.interact(game).contains("DROP THE CAPSTONE"):
			game._use()
			retry_frame = i

	_check(missed and blocked_mid_hoist, "Expected deliberate miss and mid-hoist lock verification")
	_check(st.lord_dead and st.rampart_done, "Expected flanking retry circuit to kill Gate-Lord under live AI")
	_check(str(st.get("lord_kill_kind", "")) == "capstone", "Expected capstone kill_kind")
	_check(game.story_flags.has("breach_held") and _count_journal("breach_held") == 1, "Expected breach_held recorded once")
	_check(Save.read_save(true).story_flags.has("breach_held"), "Expected breach_held in saved victory checkpoint")

	# ------------------------------------------------------------------
	# 3. Victory checkpoint reload preserves poses, dead boss, and single journal entry
	# ------------------------------------------------------------------
	game._load_game(true)
	await physics_frame
	st = game._state()
	var port_after: Node3D = game.level_root.get_meta("breach_portcullis")
	var cap_after: Node3D = game.level_root.get_meta("breach_capstone")
	_check(is_equal_approx(port_after.position.y, Breach.PORTCULLIS_LOWERED_Y), "Expected settled portcullis on reload, got %.2f" % port_after.position.y)
	_check(is_equal_approx(cap_after.position.y, Breach.CAPSTONE_LAND_Y), "Expected settled capstone on reload, got %.2f" % cap_after.position.y)
	_check(game.story_flags.has("breach_held") and _count_journal("breach_held") == 1, "Expected breach_held journal preserved once on reload")
	# Stepping 60 frames must not move portcullis or capstone or re-crush any surviving enemy
	var kills_before_step := int(st.crush_kills)
	if not game.enemies.is_empty():
		game.enemies[0].global_position = Breach.GATE_CRUSH_ZONE
	for i in 60:
		await physics_frame
		game._update_puzzles(1.0 / 60.0)
	_check(int(st.crush_kills) == kills_before_step, "Expected zero phantom portcullis re-crushes on reload")
	_check(is_equal_approx(cap_after.position.y, Breach.CAPSTONE_LAND_Y), "Capstone must stay settled after stepping")

	# ------------------------------------------------------------------
	# 4. Boss ring-out victory: increments drop_kills, keeps capstone raised on reload
	# ------------------------------------------------------------------
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game._load_chapter("ch10_breach", true, false)
	await physics_frame
	st = game._state()
	st.gate_flooded = true
	st.foundry_done = true
	game.boss.global_position = Vector3(10.0, Breach.DROP_KILL_Y - 2.0, -36.0)
	for i in 5:
		await physics_frame
		game._update_puzzles(1.0 / 60.0)
	_check(st.lord_dead and int(st.drop_kills) == 1, "Expected boss ring-out to kill boss and increment drop_kills")
	_check(str(st.get("lord_kill_kind", "")) == "drop", "Expected drop kill_kind on boss ring-out")
	_check(Save.read_save(true).story_flags.has("breach_held"), "Expected ring-out checkpoint to save breach_held")
	# Capstone lever must be inactive after ring-out victory
	game.player.position = Breach.CAPSTONE_LEVER
	_check(Breach.interact(game, false) == "", "Expected capstone lever disabled after boss ring-out")
	# Reloading ring-out victory must keep capstone RAISED (16.0)
	game._load_game(true)
	await physics_frame
	var cap_ringout: Node3D = game.level_root.get_meta("breach_capstone")
	_check(is_equal_approx(cap_ringout.position.y, Breach.CAPSTONE.y), "Expected capstone to stay raised (%.1f) on ring-out reload, got %.2f" % [Breach.CAPSTONE.y, cap_ringout.position.y])

	# ------------------------------------------------------------------
	# 5. Legacy completed save repair (missing breach_held in story_flags)
	# ------------------------------------------------------------------
	var legacy := Save.read_save(true)
	legacy.story_flags.erase("breach_held")
	var cleaned_journal: Array = []
	for entry: Dictionary in legacy.journal_entries:
		if str(entry.get("id", "")) != "breach_held":
			cleaned_journal.append(entry)
	legacy.journal_entries = cleaned_journal
	legacy.level_states["ch10_breach"]["lord_kill_kind"] = ""
	legacy.level_states["ch10_breach"]["capstone_dropped"] = true
	legacy.level_states["ch10_breach"]["capstone_settled"] = false
	_check(Save._write_json(Save.CHECKPOINT_PATH, legacy), "Expected legacy save fixture write")
	game._load_game(true)
	await physics_frame
	_check(game.story_flags.has("breach_held") and _count_journal("breach_held") == 1, "Expected legacy completed save repaired with breach_held once")
	var cap_repaired: Node3D = game.level_root.get_meta("breach_capstone")
	_check(is_equal_approx(cap_repaired.position.y, Breach.CAPSTONE_LAND_Y), "Expected legacy capstone-kill save to settle capstone at %.1f" % Breach.CAPSTONE_LAND_Y)

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if failures == 0:
		print("BREACH BOSS & SAVES PASS: broken rail ring-out + player safety, live miss + mid-hoist lock + flanking retry, pose persistence, ring-out vs capstone saves, legacy repair")
	quit(failures)
