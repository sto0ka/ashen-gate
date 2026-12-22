extends SceneTree

const AI = preload("res://scripts/enemy_ai.gd")
const ChapterRegistry = preload("res://scripts/chapters/chapter_registry.gd")
const LevelBuilder = preload("res://scripts/level_builder.gd")
const Patrols = preload("res://scripts/chapters/hollow_patrols.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")
const Smoke = preload("res://tests/smoke.gd")

const DT := 1.0 / 60.0

var game
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("HOLLOW PATROLS TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _build_standalone_arena(root: Node3D) -> void:
	var m: Dictionary = game.mats
	# Hub floor: y = 0, x = -15..15, z = -10..10 with open central hole x = -3..3, z = -3..3.
	LevelBuilder.slab(root, "hub_south", Rect2(-15.0, 3.0, 30.0, 7.0), 0.0, m.floor)
	LevelBuilder.slab(root, "hub_north", Rect2(-15.0, -10.0, 30.0, 7.0), 0.0, m.floor)
	LevelBuilder.slab(root, "hub_west", Rect2(-15.0, -3.0, 12.0, 6.0), 0.0, m.floor)
	LevelBuilder.slab(root, "hub_east", Rect2(3.0, -3.0, 12.0, 6.0), 0.0, m.floor)
	# Cross bridges: z = -3..3, x = -22..-15 and x = 15..22.
	LevelBuilder.slab(root, "bridge_west", Rect2(-22.0, -3.0, 7.0, 6.0), 0.0, m.timber)
	LevelBuilder.slab(root, "bridge_east", Rect2(15.0, -3.0, 7.0, 6.0), 0.0, m.timber)
	for side in [-1.0, 1.0]:
		for z in [-3.0, 3.0]:
			LevelBuilder.box(root, "bridge_rail", Vector3(side * 18.5, 0.55, z), Vector3(7.0, 1.1, 0.24), m.dark)
	# Remote parking pad for player during no-input tests.
	LevelBuilder.slab(root, "player_pad", Rect2(-4.0, 26.0, 8.0, 8.0), 0.0, m.stone)
	# Side chamber "elsewhere in chapter" (x = 26..40, z = -6..6) + low-ceiling alcove (x = 42..48, z = -16..-10).
	LevelBuilder.slab(root, "wing_floor", Rect2(26.0, -6.0, 14.0, 12.0), 0.0, m.stone)
	LevelBuilder.box(root, "wing_east_wall", Vector3(40.2, 3.0, 0.0), Vector3(0.5, 6.0, 12.0), m.basalt)
	LevelBuilder.slab(root, "low_alcove_floor", Rect2(42.0, -16.0, 6.0, 6.0), 0.0, m.stone)
	LevelBuilder.box(root, "low_alcove_ceiling", Vector3(45.0, 2.55, -13.0), Vector3(6.0, 0.4, 6.0), m.basalt)


func _reset_arena(st: Dictionary) -> Node3D:
	for e in game.enemies.duplicate():
		if is_instance_valid(e):
			e.free()
	game.enemies.clear()
	game.npc_nodes.clear()
	game.bosses.clear()
	game.noise_events.clear()
	game.torches.clear()
	game.active_fire_patches.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	if is_instance_valid(game.level_root):
		game.level_root.free()
	var root := Node3D.new()
	root.name = "HollowTestRoot"
	game.add_child(root)
	game.level_root = root
	_build_standalone_arena(root)
	Patrols.build(game, root, st)
	return root


func _tick(st: Dictionary, phase: String, frames: int) -> void:
	for _i in frames:
		await physics_frame
		game.elapsed += DT
		AI.update_all(game, DT)
		Patrols.step(game, st, DT, phase)
		PhysicsSandbox.tick_noises(game.noise_events, DT)


func _find_enemy(enemy_id: String) -> CharacterBody3D:
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == enemy_id:
			return e
	return null


func _in_open_hole(pos: Vector3) -> bool:
	return absf(pos.x) < 2.85 and absf(pos.z) < 2.85


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	Smoke.TestAudio.install(game)
	for _i in 4:
		await process_frame
	game.set_physics_process(false)
	game.hp = game.max_hp
	game.mana = game.max_mana

	# -------------------------------------------------------------------------
	# 1. Build & Spawn Verification
	# -------------------------------------------------------------------------
	var st := {"dead": []}
	var arena := _reset_arena(st)
	await physics_frame
	_check(arena.has_meta("hollow_patrols"), "Runtime metadata missing on level_root")
	var rt: Dictionary = arena.get_meta("hollow_patrols")
	var watch_count := 0
	var scav_count := 0
	for u in rt.units:
		var e := u as CharacterBody3D
		_check(is_instance_valid(e), "Spawned patrol unit invalid")
		_check(not _in_open_hole(e.global_position), "Unit spawned inside open central hole: %s" % str(e.get_meta("id", "")))
		_check(absf(e.global_position.x) <= 15.0 and absf(e.global_position.z) <= 10.0, "Unit spawned outside hub bounds")
		var faction := str(e.get_meta("faction", ""))
		if faction == "watch":
			watch_count += 1
			_check(bool(e.get_meta("sound_hunter", false)), "Watch unit missing sound_hunter meta")
		elif faction == "scavenger":
			scav_count += 1
			_check(bool(e.get_meta("light_wary", false)), "Scavenger unit missing light_wary meta")
	_check(watch_count >= 2, "Expected >= 2 Watch patrol units, got %d" % watch_count)
	_check(scav_count >= 2, "Expected >= 2 Scavenger patrol units, got %d" % scav_count)

	# -------------------------------------------------------------------------
	# 2. Autonomous Patrol, Hole Avoidance, Bridge Crossing & Skirmish (No Player Input)
	# -------------------------------------------------------------------------
	game.player.global_position = Vector3(0.0, 0.1, 30.0)
	game.player.velocity = Vector3.ZERO
	var start_positions := {}
	var start_hp := {}
	for u in rt.units:
		start_positions[u.get_instance_id()] = u.global_position
		start_hp[u.get_instance_id()] = int(u.get_meta("hp", 0))

	var saw_telegraph := false
	var saw_bridge := false
	var hole_violation := ""
	var free_skirmish_stagger := false
	for _frame in 420:
		await physics_frame
		game.elapsed += DT
		AI.update_all(game, DT)
		Patrols.step(game, st, DT, "calm")
		PhysicsSandbox.tick_noises(game.noise_events, DT)
		for u in rt.units:
			if not is_instance_valid(u):
				continue
			if _in_open_hole(u.global_position):
				hole_violation = "%s entered hole at %s" % [str(u.get_meta("id", "")), str(u.global_position)]
			if absf(u.global_position.x) > 15.2:
				saw_bridge = true
			var w: Node3D = u.get_meta("warning") if u.has_meta("warning") else null
			if is_instance_valid(w) and w.visible and float(u.get_meta("windup", 0.0)) > 0.0:
				saw_telegraph = true
			if float(u.get_meta("stagger", 0.0)) > 0.0:
				free_skirmish_stagger = true

	var moved_units := 0
	var damaged_units := 0
	for u in rt.units:
		if not is_instance_valid(u):
			damaged_units += 1
			continue
		var sid: int = u.get_instance_id()
		if start_positions.has(sid) and u.global_position.distance_to(start_positions[sid]) > 1.8:
			moved_units += 1
		if start_hp.has(sid) and int(u.get_meta("hp", 0)) < int(start_hp[sid]):
			damaged_units += 1
	_check(hole_violation.is_empty(), "Autonomous patrol entered central hole: %s" % hole_violation)
	_check(moved_units >= 3, "Expected autonomous patrol movement across units, moved=%d" % moved_units)
	_check(saw_telegraph, "Expected fair windup telegraph warning ring during autonomous skirmish")
	_check(int(rt.skirmish_hits) > 0 and damaged_units > 0, "Expected autonomous skirmish hits without player input (hits=%d, damaged=%d)" % [int(rt.skirmish_hits), damaged_units])
	_check(not free_skirmish_stagger, "Autonomous skirmish inflicted stagger (would expose bystanders to free tide lift)")

	# Dedicated bridge-crossing check on a fresh arena so prior skirmish state
	# (a dead or engaged stalker, stray noise) can't mask the crossing.
	if not saw_bridge:
		st = {"dead": []}
		arena = _reset_arena(st)
		rt = arena.get_meta("hollow_patrols")
		await physics_frame
	var stalker := _find_enemy("hollow_patrol_watch_stalker")
	if not saw_bridge and is_instance_valid(stalker):
		# Park every other unit out of sight so the stalker patrols, not skirmishes.
		for u in rt.units:
			if u != stalker:
				u.global_position = Vector3(13.5, 0.05, 8.5)
				u.velocity = Vector3.ZERO
		stalker.global_position = Vector3(-13.5, 0.05, 0.0)
		stalker.velocity = Vector3.ZERO
		stalker.set_meta("patrol_index", 2) # Vector3(-18.5, 0, 0) on west bridge
		stalker.set_meta("search_time", 0.0)
		stalker.set_meta("sound_focus", 0.0)
		stalker.set_meta("player_aggro", 0.0)
		for _f in 180:
			await physics_frame
			game.elapsed += DT
			AI.update_all(game, DT)
			Patrols.step(game, st, DT, "calm")
			if stalker.global_position.x < -16.0:
				saw_bridge = true
				break
	_check(saw_bridge, "Expected patrol unit to cross onto hub cross bridge (|x| > 16)")

	# -------------------------------------------------------------------------
	# A flank must last beyond the warning. A new perception tick used to
	# overwrite the maneuver before the first sideways step.
	st = {"dead": []}
	arena = _reset_arena(st)
	stalker = _find_enemy("hollow_patrol_watch_stalker")
	for u in arena.get_meta("hollow_patrols").units:
		if u != stalker:
			u.global_position = Vector3(13, .05, 11)
	stalker.global_position = Vector3(-10, .05, -2)
	game.player.global_position = Vector3(-10, .05, -7)
	await _tick(st, "calm", 8)
	var tactics = stalker.get_meta("blackboard")
	_check(tactics.mode == "flank" and tactics.flank_telegraph > 0, "Watch warns before circling")
	await _tick(st, "calm", 38)
	_check(tactics.mode == "flank" and absf(stalker.position.x + 10) > .35, "Watch commits to a sideways flank")
	game.player.position = Vector3(0, .05, 30)
	await _tick(st, "calm", 3)
	_check(tactics.mode == "search", "Watch searches last sighting")
	await _tick(st, "calm", 265)
	_check(tactics.mode == "patrol", "Watch abandons a stale sighting")

	# 3. Hearing Reaction (Watch Sound-Hunter)
	# -------------------------------------------------------------------------
	st = {"dead": []}
	arena = _reset_arena(st)
	rt = arena.get_meta("hollow_patrols")
	game.player.global_position = Vector3(0.0, 0.1, 30.0)
	stalker = _find_enemy("hollow_patrol_watch_stalker")
	var watch_exec := _find_enemy("hollow_patrol_watch_exec")
	# Move scavengers out of immediate sight so hearing drives the Watch cleanly.
	for u in rt.units:
		if str(u.get_meta("faction", "")) == "scavenger":
			u.global_position = Vector3(13.5, 0.05, 8.5)
	stalker.global_position = Vector3(-9.0, 0.05, -6.5)
	watch_exec.global_position = Vector3(-4.0, 0.05, -7.5)
	var lure := Vector3(-11.0, 0.0, 4.5)
	await physics_frame
	PhysicsSandbox.emit_noise(game.noise_events, lure, 22.0, 2.2)
	var dist_before := stalker.global_position.distance_to(lure)
	await _tick(st, "calm", 3)
	var board = stalker.get_meta("blackboard")
	_check(board.mode == "investigate", "noise changes Watch tactics before contact")
	_check(board.last_known.distance_to(lure) < .2, "Watch remembers the reported position")
	await _tick(st, "calm", 107)
	var dist_after := stalker.global_position.distance_to(lure)
	_check(stalker.get_meta("sound_target", Vector3.ZERO).distance_to(lure) < 0.2, "Watch stalker did not lock onto noise target")
	_check(dist_after < dist_before - 2.0, "Watch stalker did not move toward lure (before=%.2f after=%.2f)" % [dist_before, dist_after])
	_check(watch_exec.get_meta("sound_target", Vector3.ZERO).distance_to(lure) < 0.2, "Watch stalker did not relay loud noise to nearby Watch ally")

	# -------------------------------------------------------------------------
	# 4. Light Wariness (Scavengers Recoil from Bright Light)
	# -------------------------------------------------------------------------
	var raider := _find_enemy("hollow_patrol_scav_raider")
	raider.global_position = Vector3(6.5, 0.05, 5.5)
	raider.velocity = Vector3.ZERO
	raider.set_meta("light_wary_timer", 0.0)
	var lamp := OmniLight3D.new()
	lamp.name = "test_lantern"
	lamp.position = Vector3(5.2, 1.3, 5.2)
	lamp.light_energy = 4.2
	lamp.omni_range = 8.5
	arena.add_child(lamp)
	game.torches.append(lamp)
	var lamp_dist_before := Vector2(raider.global_position.x - lamp.global_position.x, raider.global_position.z - lamp.global_position.z).length()
	await _tick(st, "calm", 90)
	var lamp_dist_after := Vector2(raider.global_position.x - lamp.global_position.x, raider.global_position.z - lamp.global_position.z).length()
	_check(int(rt.light_recoils) > 0, "Scavenger did not register light recoil")
	_check(lamp_dist_after > lamp_dist_before + 2.0, "Scavenger did not retreat from bright light (before=%.2f after=%.2f)" % [lamp_dist_before, lamp_dist_after])
	_check(not _in_open_hole(raider.global_position), "Scavenger backed into open central hole while fleeing light")
	lamp.visible = false
	await _tick(st, "calm", 100)
	_check(float(raider.get_meta("light_wary_timer", 0.0)) <= 0.01, "Scavenger stayed wary after light was extinguished")

	# -------------------------------------------------------------------------
	# 5. Player Reactivity & Fair Telegraphs + Parry Integration
	# -------------------------------------------------------------------------
	st = {"dead": []}
	arena = _reset_arena(st)
	rt = arena.get_meta("hollow_patrols")
	watch_exec = _find_enemy("hollow_patrol_watch_exec")
	watch_exec.global_position = Vector3(0.0, 0.05, 6.2)
	watch_exec.set_meta("attack", 0.0)
	# Park other units away.
	for u in rt.units:
		if u != watch_exec:
			u.global_position = Vector3(-13.5, 0.05, -8.5)
	game.player.global_position = Vector3(0.0, 0.05, 8.3)
	game.player.velocity = Vector3.ZERO
	game.hp = game.max_hp
	var saw_player_windup := false
	var parried := false
	for _f in 120:
		await physics_frame
		game.elapsed += DT
		if float(watch_exec.get_meta("windup", 0.0)) > 0.0 and float(watch_exec.get_meta("windup", 0.0)) < 0.20:
			var warn: Node3D = watch_exec.get_meta("warning")
			if is_instance_valid(warn) and warn.visible:
				saw_player_windup = true
			game.parry_active_timer = 0.22
		AI.update_all(game, DT)
		Patrols.step(game, st, DT, "calm")
		if float(watch_exec.get_meta("stagger", 0.0)) > 1.0:
			parried = true
			break
	_check(saw_player_windup, "Watch executioner did not show fair telegraph warning before striking player")
	_check(parried, "Player could not parry autonomous enemy telegraphed melee strike")

	# -------------------------------------------------------------------------
	# 6. Grey Tide Lifting (Staggered / Repulsed Only, Never Player, Elsewhere, Quest Safe)
	# -------------------------------------------------------------------------
	st = {"dead": []}
	arena = _reset_arena(st)
	rt = arena.get_meta("hollow_patrols")
	game.player.global_position = Vector3(0.0, 0.05, 8.0)
	game.player.velocity = Vector3.ZERO
	var player_start_y: float = game.player.global_position.y

	# Hub staggered unit (should lift during rise).
	var hub_staggered := _find_enemy("hollow_patrol_scav_raider")
	hub_staggered.global_position = Vector3(8.5, 0.05, 6.0)
	var hub_staggered_hp_before := int(hub_staggered.get_meta("hp", 65))
	hub_staggered.set_meta("stagger", 1.6)

	# Hub unstaggered bystander (must NOT lift during rise).
	var hub_bystander := _find_enemy("hollow_patrol_watch_exec")
	hub_bystander.global_position = Vector3(-11.0, 0.05, -7.5)
	hub_bystander.set_meta("stagger", 0.0)
	hub_bystander.velocity = Vector3.ZERO
	var bystander_hp_before := int(hub_bystander.get_meta("hp", 125))

	# Move other hub units out of sight of bystander so they don't skirmish bystander.
	for u in rt.units:
		if u != hub_staggered and u != hub_bystander:
			u.global_position = Vector3(-13.5, 0.05, 8.5)

	# Non-hub regular enemy elsewhere in chapter (Repulsed by real game._repulse()!).
	game._enemy(Vector3(31.0, 0.05, 0.0), false, "wing_repulse_target", false, "shrieker")
	var wing_repulsed := _find_enemy("wing_repulse_target")
	# Non-hub unstaggered bystander elsewhere in chapter.
	game._enemy(Vector3(35.0, 0.05, 4.0), false, "wing_bystander", false, "shrieker")
	var wing_bystander := _find_enemy("wing_bystander")
	# Quest enemies (flagged via meta, via keeper ID, and via boss) - must NEVER lift even when staggered!
	game._enemy(Vector3(29.0, 0.05, -4.0), true, "wing_quest_guard", false, "executioner")
	var quest_guard := _find_enemy("wing_quest_guard")
	quest_guard.set_meta("quest_enemy", true)
	quest_guard.set_meta("stagger", 2.0)
	game._enemy(Vector3(33.0, 0.05, -4.0), true, "lk_keeper", false, "executioner")
	var lk_keeper := _find_enemy("lk_keeper")
	lk_keeper.set_meta("stagger", 2.0)
	# Low-ceiling enemy elsewhere in chapter (headroom < 0.75 m, must skip lift safely).
	game._enemy(Vector3(45.0, 0.05, -13.0), false, "low_ceil_shr", false, "shrieker")
	var low_ceil := _find_enemy("low_ceil_shr")
	low_ceil.set_meta("stagger", 2.0)

	# Phase: warning (must NOT lift yet!).
	await _tick(st, "warning", 30)
	_check(not bool(hub_staggered.get_meta("tide_lifted", false)), "Enemy lifted early during warning phase")
	_check(hub_staggered.global_position.y < 0.6, "Enemy rose during warning phase")

	# Re-apply stagger and fire real Repulse at wing_repulsed right as rise begins.
	hub_staggered.set_meta("stagger", 1.6)
	quest_guard.set_meta("stagger", 2.0)
	lk_keeper.set_meta("stagger", 2.0)
	low_ceil.set_meta("stagger", 2.0)
	game.player.global_position = Vector3(28.0, 0.05, 0.0)
	game.player.look_at(Vector3(31.0, 0.05, 0.0), Vector3.UP)
	game.camera.rotation = Vector3.ZERO
	game.mana = game.max_mana
	game.offhand_cooldown = 0.0
	await physics_frame
	game._repulse()
	# Move player back onto hub floor to verify player is NEVER lifted during rise.
	game.player.global_position = Vector3(0.0, 0.05, 8.0)
	game.player.velocity = Vector3.ZERO

	# Phase: rise (110 frames ~ 1.83 s).
	await _tick(st, "rise", 110)
	_check(bool(hub_staggered.get_meta("tide_lifted", false)), "Staggered hub enemy was not lifted by rise tide")
	_check(hub_staggered.global_position.y > 2.2, "Staggered hub enemy did not rise high enough (y=%.2f)" % hub_staggered.global_position.y)
	_check(bool(wing_repulsed.get_meta("tide_lifted", false)), "Repulsed enemy elsewhere in chapter was not lifted by rise tide")
	_check(wing_repulsed.global_position.y > 2.2, "Repulsed enemy elsewhere in chapter did not rise high enough (y=%.2f)" % wing_repulsed.global_position.y)
	_check(not bool(hub_bystander.get_meta("tide_lifted", false)) and hub_bystander.global_position.y < 0.5, "Unstaggered hub bystander was wrongly lifted by tide")
	_check(not bool(wing_bystander.get_meta("tide_lifted", false)) and wing_bystander.global_position.y < 0.5, "Unstaggered chapter bystander was wrongly lifted by tide")
	_check(int(hub_bystander.get_meta("hp", 0)) == bystander_hp_before, "Unstaggered hub bystander lost HP from tide")
	_check(not bool(quest_guard.get_meta("tide_lifted", false)) and quest_guard.global_position.y < 0.5, "Quest enemy (quest_enemy meta) was disrupted by tide")
	_check(not bool(lk_keeper.get_meta("tide_lifted", false)) and lk_keeper.global_position.y < 0.5, "Lockyard keeper enemy was disrupted by tide")
	_check(not bool(low_ceil.get_meta("tide_lifted", false)) and low_ceil.global_position.y < 0.5, "Low-ceiling enemy was lifted into ceiling")
	_check(absf(game.player.global_position.y - player_start_y) < 0.3, "Player was wrongly lifted by tide (y=%.2f)" % game.player.global_position.y)

	# Phase: calm (release lifted enemies cleanly and land).
	await _tick(st, "calm", 110)
	_check(not bool(hub_staggered.get_meta("tide_lifted", false)), "Hub enemy stayed lifted after tide returned to calm")
	_check(hub_staggered.global_position.y < 0.45, "Hub enemy did not fall back down on calm (y=%.2f)" % hub_staggered.global_position.y)
	_check(int(hub_staggered.get_meta("hp", 0)) < hub_staggered_hp_before and int(hub_staggered.get_meta("hp", 0)) > 0, "Expected tactical non-instant-kill drop damage after tide release (before=%d after=%d)" % [hub_staggered_hp_before, int(hub_staggered.get_meta("hp", 0))])
	_check(not bool(wing_repulsed.get_meta("tide_lifted", false)) and wing_repulsed.global_position.y < 0.45, "Wing Repulsed enemy did not return to floor on calm")

	# -------------------------------------------------------------------------
	# 7. Dead Persistence on Rebuild
	# -------------------------------------------------------------------------
	var dead_st := {"dead": ["hollow_patrol_watch_stalker"]}
	arena = _reset_arena(dead_st)
	await physics_frame
	_check(_find_enemy("hollow_patrol_watch_stalker") == null, "Dead patrol unit respawned despite being in st.dead")
	_check(_find_enemy("hollow_patrol_watch_exec") != null, "Living patrol unit missing after rebuild")

	# -------------------------------------------------------------------------
	# 8. Optional Live Chapter IV Integration Check (if ch4_hollow is registered)
	# -------------------------------------------------------------------------
	if ChapterRegistry.CHAPTERS.has("ch4_hollow"):
		game._load_chapter("ch4_hollow", true, false)
		await physics_frame
		_check(game.level_root.has_meta("hollow_patrols"), "ch4_hollow did not invoke HollowPatrols.build")

	game.audio_3d.stop_all()
	for _i in 6:
		await process_frame
	game.free()
	for _i in 3:
		await process_frame

	if not failures.is_empty():
		printerr("HOLLOW PATROLS FAILED (%d): %s" % [failures.size(), str(failures)])
		quit(1)
		return
	print("HOLLOW PATROLS PASS: spawns, autonomous patrols/skirmishes, hole & bridge navigation, Watch hearing, Scavenger light-wariness, fair parryable telegraphs, tide lift (staggered/Repulsed only, player & quest immune), persistence")
	quit()
