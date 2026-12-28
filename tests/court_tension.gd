extends SceneTree

## Isolated integration suite for Chapter I awareness-driven suspense (CourtTension).
## Exercises the real main scene, real EnemyAI, real PhysicsSandbox noises & walls,
## real LevelBuilder hanging chain lamps, real NarrativeSystem captions, and real
## Audio3D combat crossfade + shutdown cleanup.

const AI = preload("res://scripts/enemy_ai.gd")
const Audio3D = preload("res://scripts/audio_3d.gd")
const CourtTension = preload("res://scripts/chapters/court_tension.gd")
const LevelBuilder = preload("res://scripts/level_builder.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")

const DT := 1.0 / 60.0

var game
var failures: Array[String] = []
var serial := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 60
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("COURT TENSION TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		printerr("FAIL: ", msg)


# =============================================================================
# Isolated Arena Harness
# =============================================================================

func _reset_arena() -> Node3D:
	for e in game.enemies.duplicate():
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			e.free()
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.npc_nodes.clear()
	game.pickups.clear()
	game.noise_events.clear()
	game.torches.clear()
	game.crypt_torches.clear()
	game.active_fire_patches.clear()
	game.active_shockwaves.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	game.ambush_dark_timer = 0.0
	game.ambush_pending = false
	game.narrative.clear_chapter()
	game.chapter_id = "ch1_court"
	var st: Dictionary = game._state()
	st["siege_stage"] = 0
	st["gate_open"] = false

	if is_instance_valid(game.level_root):
		game.level_root.free()
	var root := Node3D.new()
	root.name = "CourtTensionArena"
	game.add_child(root)
	game.level_root = root
	root.set_meta("court_state", st)
	LevelBuilder.slab(root, "arena_floor", Rect2(-40.0, -40.0, 80.0, 80.0), 0.0, game.mats.floor)

	# Reset combat audio mix cleanly between isolated cases.
	game.audio_3d.set_combat_intensity(false)
	game.audio_3d._combat_mix = 0.0
	game.audio_3d._combat_target = 0.0
	return root


func _prep_player(pos: Vector3 = Vector3(0.0, 0.1, 0.0), yaw: float = 0.0, hp: int = 100) -> void:
	game.player.global_position = pos
	game.player.rotation = Vector3(0.0, yaw, 0.0)
	game.player.velocity = Vector3.ZERO
	game.head.rotation = Vector3.ZERO
	game.camera.rotation = Vector3.ZERO
	game.hp = hp
	game.max_hp = maxi(100, hp)
	game.hurt_cooldown = 0.0
	game.parry_window = 0.0
	game.parry_active_timer = 0.0
	game.parry_cooldown = 0.0


func _spawn(kind: String, pos: Vector3) -> CharacterBody3D:
	serial += 1
	var eid := "ct_%s_%d" % [kind, serial]
	game._enemy(pos, false, eid, false, kind)
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == eid:
			return e
	return null


func _step(run_ai: bool = true) -> bool:
	await physics_frame
	game.hurt_cooldown = maxf(0.0, float(game.hurt_cooldown) - DT)
	game.parry_window = maxf(0.0, float(game.parry_window) - DT)
	game.parry_active_timer = maxf(0.0, float(game.parry_active_timer) - DT)
	game.parry_cooldown = maxf(0.0, float(game.parry_cooldown) - DT)
	game.elapsed += DT
	game.narrative.tick(DT)
	if run_ai:
		AI.update_all(game, DT)
		PhysicsSandbox.tick_noises(game.noise_events, DT)
	var combat := CourtTension.step(game, DT)
	game.audio_3d.set_combat_intensity(combat)
	game.audio_3d.tick(DT)
	return combat


func _tick(frames: int, run_ai: bool = true) -> bool:
	var last := false
	for _i in frames:
		last = await _step(run_ai)
	return last


# =============================================================================
# Suite
# =============================================================================

func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	for _i in 4:
		await process_frame
	game.set_physics_process(false)
	if is_instance_valid(game.pause_menu):
		game.pause_menu.close_menu()
	game.narrative.set_gameplay_hud_visible(true)
	game.story_director.cancel_chapter("test_isolated")
	game.audio_3d.set_chapter("ch1_court")

	await _test_no_music_radar_behind_wall()
	await _test_sound_investigation_cues_and_no_hud_spam()
	await _test_real_contact_visual_and_damage()
	await _test_search_eases_combat_and_wrong_turn()
	await _test_recovery_wind_down_quiet_interval_and_interrupt()
	await _test_authored_siege_and_blackout()
	await _test_other_chapters_unaffected_and_audio_shutdown()

	game.audio_3d.stop_all()
	for _i in 6:
		await process_frame
	game.free()
	for _i in 4:
		await process_frame

	if not failures.is_empty():
		printerr("COURT TENSION FAILED (%d): %s" % [failures.size(), str(failures)])
		quit(1)
		return
	print("COURT TENSION PASS: no-radar, sound investigation + chain/caption cues, real contact + damage, post-contact search + wrong turn, recovery quiet interval + interrupts, authored siege, ch-isolation & audio shutdown")
	quit()


# 1. Unaware enemy behind stone wall inside old 20m radar range stays calm.
func _test_no_music_radar_behind_wall() -> void:
	var arena := _reset_arena()
	_prep_player(Vector3(0.0, 0.1, 4.0))
	LevelBuilder.box(arena, "stone_partition", Vector3(0.0, 2.5, 0.0), Vector3(18.0, 5.0, 1.0), game.mats.dark, true)
	var foe := _spawn("shrieker", Vector3(0.0, 0.05, -3.5))
	_check(foe != null, "no-radar: shrieker spawned")
	# 7.5 m apart (< old 20 m proximity check), separated by solid stone wall.
	var combat := await _tick(30)
	var snap := CourtTension.snapshot(game)
	_check(not combat, "no-radar: enemy 7.5m behind stone wall must not open combat layer")
	_check(snap.phase == "calm", "no-radar: expected calm phase, got %s" % str(snap.phase))
	_check(CourtTension.quiet(game), "no-radar: room must be quiet when enemy is unaware behind wall")
	_check(int(snap.caption_count) == 0, "no-radar: unaware enemy must emit zero captions")
	_check(game.audio_3d._combat_mix < 0.01, "no-radar: combat mix stayed silent (%.2f)" % game.audio_3d._combat_mix)


# 2. Blind stalker (Avun) investigates sound: combat stays out, chain sways,
#    directional audio & single brief caption fire without HUD spam or interrupting dialogue.
func _test_sound_investigation_cues_and_no_hud_spam() -> void:
	var arena := _reset_arena()
	_prep_player(Vector3(0.0, 0.1, 0.0), 0.0) # Facing -Z (north)
	var lamp := LevelBuilder.hanging_chain_lamp(game, arena, Vector3(7.0, 3.6, -7.5), 2.0, Color("8adbee"), 1.6, 8.0)
	var avun := _spawn("stalker", Vector3(9.0, 0.05, -8.5))
	_check(avun != null, "investigate: stalker spawned")

	# Silent player at ~12.4 m in open room: Avun is blind -> calm, no radar.
	var calm_combat := await _tick(15)
	_check(not calm_combat, "investigate: blind stalker at 12m in silence stays out of combat")
	_check(CourtTension.phase(game) == "calm", "investigate: phase calm before noise")
	_check(CourtTension.quiet(game), "investigate: quiet before noise")

	# Throw urn / ring decoy bell to the ahead-right of the player.
	game._emit_noise(Vector3(12.0, 0.2, -12.0), 26.0, 3.2)
	var inv_combat := await _tick(8)
	var snap := CourtTension.snapshot(game)
	_check(float(avun.get_meta("search_time", 0.0)) > 0.0, "investigate: EnemyAI stalker entered sound search")
	_check(not inv_combat, "investigate: sound investigation must keep combat layer OUT")
	_check(snap.phase == "investigate", "investigate: expected investigate phase, got %s" % str(snap.phase))
	_check(not CourtTension.quiet(game), "investigate: room is not quiet while enemy investigates")
	_check(int(snap.disturbed_chains) >= 1, "investigate: nearby hanging chain disturbed")
	_check(absf(lamp.rotation.x) + absf(lamp.rotation.z) > 0.005, "investigate: hanging chain lamp visibly swayed")
	_check(int(snap.step_cues) >= 1, "investigate: grounded directional footstep cue fired")
	_check(int(snap.caption_count) == 1, "investigate: expected 1 brief directional caption, got %d" % int(snap.caption_count))
	_check(str(snap.last_caption.get("direction", "")).contains("RIGHT"), "investigate: directional caption reflects right-side source (%s)" % str(snap.last_caption))
	_check(game.narrative.sub_panel.visible and game.narrative.sub_speaker_lbl.text.begins_with("SOUND"), "investigate: accessible caption displayed in subtitle lane")

	# Stepping 45 more frames during the same investigation must not spam captions.
	await _tick(45)
	_check(int(CourtTension.snapshot(game).caption_count) == 1, "investigate: no HUD/caption spam during ongoing investigation")

	# Story dialogue priority: active story line is never clobbered by sound captions.
	_reset_arena()
	_prep_player(Vector3(0.0, 0.1, 0.0), 0.0)
	_spawn("stalker", Vector3(8.5, 0.05, -8.5))
	await _tick(4)
	game.narrative.chapter_timer = 0.0
	game.narrative.say("ARCHIVIST SERAPHINA", "Listen to the Lull.", 4.0)
	game._emit_noise(Vector3(11.0, 0.2, -11.0), 26.0, 3.2)
	await _tick(10)
	_check(game.narrative.sub_text_lbl.text == "Listen to the Lull.", "investigate: sound caption never interrupts story dialogue")
	_check(int(CourtTension.snapshot(game).caption_count) == 0, "investigate: caption skipped cleanly while story line owns subtitle lane")


# 3. Real contact: visible recognition opens combat mix; incoming damage opens combat
#    even without visual LOS.
func _test_real_contact_visual_and_damage() -> void:
	# 3a: Direct visual recognition in open room.
	_reset_arena()
	_prep_player(Vector3(0.0, 0.1, 0.0))
	var foe := _spawn("shrieker", Vector3(0.0, 0.05, -9.0))
	_check(foe != null, "contact: shrieker spawned")
	var combat := await _tick(60) # 1.0 s -> enough for combat stem to fade in (>0.7s)
	_check(combat, "contact: visible hostile recognition opens combat layer")
	_check(CourtTension.phase(game) == "contact", "contact: phase is contact")
	_check(not CourtTension.quiet(game), "contact: quiet is false during combat")
	_check(game.audio_3d._combat_mix > 0.85, "contact: Audio3D combat mix rose (%.2f)" % game.audio_3d._combat_mix)

	# 3b: Incoming damage from unseen source (no LOS, wall between enemy and player).
	var arena := _reset_arena()
	_prep_player(Vector3(0.0, 0.1, 5.0))
	LevelBuilder.box(arena, "ambush_wall", Vector3(0.0, 2.5, 0.0), Vector3(18.0, 5.0, 1.0), game.mats.dark, true)
	_spawn("acolyte", Vector3(0.0, 0.05, -4.0))
	await _tick(10)
	_check(not CourtTension.step(game, DT), "damage: calm before hit behind wall")
	game._hurt(14, Vector3(0.0, 0.0, -4.0))
	var after_hit := await _tick(2)
	_check(after_hit, "damage: incoming damage immediately opens combat layer even without LOS")
	_check(CourtTension.phase(game) == "contact", "damage: phase is contact after _hurt")
	_check(not CourtTension.quiet(game), "damage: not quiet after taking hit")


func _advance_calm(seconds: float, step_dt: float = 0.1) -> bool:
	var remaining := seconds
	var last := false
	while remaining > 0.0001:
		var dt := minf(step_dt, remaining)
		remaining -= dt
		game.hurt_cooldown = maxf(0.0, float(game.hurt_cooldown) - dt)
		game.elapsed += dt
		game.narrative.tick(dt)
		last = CourtTension.step(game, dt)
		game.audio_3d.set_combat_intensity(last)
		game.audio_3d.tick(dt)
	return last


# 4. Breaking LOS transitions contact -> search: combat layer eases down while
#    enemy pursues stale last known position and commits a wrong turn.
func _test_search_eases_combat_and_wrong_turn() -> void:
	var arena := _reset_arena()
	# L-shaped stone corner: north wall (X=-12..4, Z=-3) + east wing (X=4, Z=-3..9)
	# so slipping around the corner genuinely blocks LOS even when the enemy reaches the doorway.
	LevelBuilder.box(arena, "cover_wall_n", Vector3(-4.0, 2.5, -3.0), Vector3(16.0, 5.0, 1.0), game.mats.dark, true)
	LevelBuilder.box(arena, "cover_wall_e", Vector3(4.0, 2.5, 3.0), Vector3(1.0, 5.0, 12.0), game.mats.dark, true)
	_prep_player(Vector3(7.0, 0.1, -3.0), 0.0)
	var foe := _spawn("shrieker", Vector3(7.0, 0.05, -18.5))
	_check(foe != null, "search: shrieker spawned")

	# Establish real visual contact in the open doorway.
	var in_contact := await _tick(48)
	_check(in_contact and CourtTension.phase(game) == "contact", "search: entered real contact first")
	_check(game.audio_3d._combat_mix > 0.75, "search: combat mix active before breaking LOS")

	# Slip around the L-corner behind the east stone wall, 12 m from last known position.
	game.player.global_position = Vector3(-4.0, 0.1, 3.0)
	# Wait past contact hold (0.9 s = 54 frames) + fade time (1.5 s = 90 frames),
	# while shrieker is still ~6 m from stale (7.0, -3.0) with active sensed memory.
	var eased := await _tick(145)
	var snap := CourtTension.snapshot(game)
	_check(not eased, "search: combat layer eases down once immediate attacks/LOS end")
	_check(snap.phase == "search", "search: expected search phase while enemy chases stale position, got %s" % str(snap.phase))
	_check(not CourtTension.quiet(game), "search: room is NOT quiet while enemy is still searching")
	_check(game.audio_3d._combat_mix < 0.2, "search: Audio3D combat mix eased down (%.2f)" % game.audio_3d._combat_mix)
	_check(bool(snap.wrong_turn_noted), "search: wrong-turn cue triggered when enemy moved to stale spot away from player")


# 5. Recovery: distinguishes fight wind-down (quiet == false) from the 10 s
#    unclaimed quiet interval (quiet == true), tracks interruptions, then settles to calm.
func _test_recovery_wind_down_quiet_interval_and_interrupt() -> void:
	_reset_arena()
	_prep_player(Vector3(0.0, 0.1, 0.0))
	var foe := _spawn("shrieker", Vector3(0.0, 0.05, -7.0))
	await _tick(48)
	_check(CourtTension.phase(game) == "contact", "recovery: started in contact")

	# Vanquish the only enemy.
	game._damage_enemy(foe, 999)
	_check(game.enemies.is_empty(), "recovery: enemy cleared")

	# Immediately after kill (0.25 s): combat layer is OFF, but fight is still
	# winding down so quiet(game) MUST still be false!
	var after_kill := await _tick(15)
	var snap_wind := CourtTension.snapshot(game)
	_check(not after_kill, "recovery: combat layer turns off once room is cleared")
	_check(snap_wind.phase == "recovery", "recovery: entered recovery phase, got %s" % str(snap_wind.phase))
	_check(float(snap_wind.wind_down) > 0.5, "recovery: wind-down timer active immediately after kill")
	_check(not CourtTension.quiet(game), "recovery: quiet(game) must be false while fight is still winding down")

	# Advance past 1.6 s wind-down (total ~1.9 s since kill): now in the 10 s quiet breather!
	_advance_calm(1.75)
	var snap_quiet := CourtTension.snapshot(game)
	_check(snap_quiet.phase == "recovery", "recovery: still in unclaimed recovery interval (got %s)" % str(snap_quiet.phase))
	_check(CourtTension.quiet(game), "recovery: quiet(game) becomes true once wind-down settles")
	_check(float(snap_quiet.recovery_remaining) >= 8.0 and float(snap_quiet.recovery_remaining) <= 10.0,
		"recovery: quiet interval in 8-12 s target window (%.2f s left)" % float(snap_quiet.recovery_remaining))
	_check(game.audio_3d._combat_mix < 0.05, "recovery: Audio3D combat mix fully faded before quiet interval")

	# Interrupt the recovery breather with real contact (incoming hit) -> counted!
	game._hurt(10, Vector3(0.0, 0.0, -5.0))
	var interrupted := await _tick(2)
	_check(interrupted and CourtTension.phase(game) == "contact", "recovery: real contact interrupts breather")
	_check(not CourtTension.quiet(game), "recovery: quiet drops to false on interruption")
	_check(int(CourtTension.snapshot(game).recovery_interrupts) == 1, "recovery: interruption counted")

	# Let damage contact hold expire (3.5 s), wind-down finish (1.6 s), and full
	# 10 s quiet interval complete undisturbed -> returns to calm.
	_advance_calm(3.7)
	_check(CourtTension.phase(game) == "recovery", "recovery: re-entered recovery after damage hold")
	_advance_calm(1.8)
	_check(CourtTension.quiet(game), "recovery: quiet true during undisturbed recovery")
	_advance_calm(10.5)
	_check(CourtTension.phase(game) == "calm", "recovery: returns to calm after 10 s recovery window")
	_check(CourtTension.quiet(game), "recovery: remains quiet in calm")


# 6. Authored siege stays hot across wave lulls until gate_open, then eases into
#    quiet recovery; blackout ambush keeps room non-quiet without premature radar.
func _test_authored_siege_and_blackout() -> void:
	_reset_arena()
	_prep_player(Vector3(0.0, 0.1, -14.0))
	var st: Dictionary = game._state()
	st["siege_stage"] = 1
	st["gate_open"] = false

	# Zero enemies present (between siege waves): authored siege holds combat layer.
	var siege_combat := await _tick(15)
	_check(siege_combat, "siege: authored siege opens combat layer even between wave spawns")
	_check(CourtTension.phase(game) == "contact", "siege: phase is contact during siege")
	_check(not CourtTension.quiet(game), "siege: room is not quiet during siege")

	# Portcullis finishes opening -> siege ends -> combat eases out -> Torin aftermath gets quiet!
	st["gate_open"] = true
	var after_gate := await _tick(10)
	_check(not after_gate, "siege: combat layer drops once portcullis opens")
	_check(not CourtTension.quiet(game), "siege: wind-down holds quiet briefly right after gate opens")
	_advance_calm(1.8)
	_check(CourtTension.quiet(game), "siege: quiet becomes true after post-siege wind-down for Torin aftermath")

	# Ossuary blackout dark pause: not quiet, but does not prematurely open combat before foes rise.
	_reset_arena()
	_prep_player(Vector3(22.0, 0.1, -13.0))
	game.ambush_dark_timer = 1.5
	game.ambush_pending = true
	var blackout_combat := await _tick(10)
	_check(not blackout_combat, "blackout: keeps combat layer out during dark pause before foes rise")
	_check(not CourtTension.quiet(game), "blackout: room is not quiet during ambush blackout")


# 7. Other chapters are untouched by CourtTension, and Audio3D shutdown stays clean.
func _test_other_chapters_unaffected_and_audio_shutdown() -> void:
	_reset_arena()
	_prep_player(Vector3(0.0, 0.1, 0.0))
	_spawn("shrieker", Vector3(0.0, 0.05, -4.0))
	for other_ch: String in ["ch2_tower", "ch8_reach", "ch12_house", "ch13_iron", "ch18_isle"]:
		game.chapter_id = other_ch
		_check(not CourtTension.step(game, DT), "isolation: CourtTension.step returns false for %s" % other_ch)
		_check(not CourtTension.quiet(game), "isolation: CourtTension.quiet returns false for %s" % other_ch)
	game.chapter_id = "ch1_court"

	# Standalone Audio3D lifecycle check verifying existing shutdown fix works cleanly.
	var audio := Audio3D.new()
	root.add_child(audio)
	audio.setup(root)
	audio.set_chapter("ch1_court")
	audio.set_combat_intensity(true)
	audio.tick(0.5)
	audio.play_at(game.level_root, "chain_strain", Vector3.ZERO, 1.0, 24.0, -10.0)
	audio.duck_music(1.2, -3.5)
	audio.tick(0.2)
	audio.stop_all()
	_check(audio.get_voice_count() == 0 and audio.get_music_deck_count() == 0, "audio: stop_all clears voices and decks")
	audio.free()
	await process_frame
