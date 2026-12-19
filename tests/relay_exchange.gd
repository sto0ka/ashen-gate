extends SceneTree

## Standalone headless verification for Chapter VII — The Long Relay (The Relay Exchange).
## Runs via:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/relay_exchange.gd
## Mounts the district standalone under ch7_relay with stub approaches outside the
## open South entrance (z = 2, x = -4..4) and open East exit (x = 24, z = -26..-18).

const L = preload("res://scripts/level_builder.gd")
const Exchange = preload("res://scripts/chapters/relay_exchange.gd")

const TICK := 1.0 / 60.0
const CID := "ch7_relay"


class TestAudio extends "res://scripts/audio_3d.gd":
	var cues: Array[String] = []

	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass

	func play_2d(cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_at(_parent: Node3D, cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass


class TestGame extends "res://scripts/main.gd":
	func _setup_audio() -> void:
		audio_3d = TestAudio.new()
		add_child(audio_3d)


var game: TestGame
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(180.0).timeout.connect(func() -> void:
		printerr("RELAY EXCHANGE TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)

	# =========================================================================
	# PASS 1: Empty state defaults, open boundaries, South intake, catch pit
	#         recovery, Solution A (Ballast Counterweight via Grasp/Push),
	#         Moving Freight Carrier + West Piston Lift, North Diverter,
	#         reactive ambush, East Exit, Looping Shortcut & backtracking.
	# =========================================================================
	var st := _mount({"shift_done": true})
	await _frames(2)

	_check(game.level_root.has_meta(Exchange.META_KEY), "Runtime refs should live in level_root metadata")
	var refs: Dictionary = game.level_root.get_meta(Exchange.META_KEY)
	_check_no_cycles(refs, game.level_root, game, st)
	_check_plain_state(st, "fresh")
	_check_guide(Exchange.guide({}), "empty_defaults")
	_check_guide(Exchange.guide(st), "initial")
	_check(str(Exchange.guide(st).text).contains("WEST PAN") or str(Exchange.guide(st).text).contains("CONDENSER"), "Initial guide should direct to counterweight/condenser")

	# 1. Open South entrance (z = 2, x = -4..4) is clear at both sides.
	for x_off: float in [-2.8, 0.0, 2.8]:
		var entered := await _walk(Vector3(x_off, 0.05, 5.0), Vector3(x_off, 0.05, -2.5), st)
		_check(entered.z < -2.0, "South entrance should be open at x=%.1f (stopped at %s)" % [x_off, entered])
	_check(game.story_flags.has("relay_exchange_enter"), "Entering the exchange should log entry story beat")

	# 2. Dispatch log inspectable.
	_place(Exchange.LEDGER_POS + Vector3(1.1, 0.05, 0.0))
	_check(Exchange.interact(game, false).contains("DISPATCH LOG"), "Dispatch log should prompt on approach")
	Exchange.interact(game, true)
	_check(game.story_flags.has("relay_exchange_ledger"), "Reading dispatch log should record story event")

	# 3. Shortcut bulkhead is barred from the south side before traversal.
	var blocked := await _walk(Vector3(20.5, 0.05, -9.5), Vector3(20.5, 0.05, -16.0), st)
	_check(blocked.z > -12.6, "Service bulkhead should block south-to-east bypass before unbarring (stopped at %s)" % blocked)
	_place(Vector3(20.5, 0.05, -10.8))
	_check(Exchange.interact(game, false).contains("BARRED"), "South side of bulkhead should say barred from east")

	# 4. Forgiving catch pit + Sump Recovery Stair returns player safely to y = 0.
	var rescued := await _walk(Vector3(-4.0, Exchange.SUMP_Y + 0.05, -20.0), Vector3(-9.5, Exchange.SUMP_Y + 0.05, -17.5), st)
	rescued = await _walk(rescued, Vector3(-9.5, 0.05, -9.0), st)
	_check(rescued.z > -9.6 and absf(rescued.y) < 0.35, "Sump recovery stair should return player from pit to y=0 (stopped at %s)" % rescued)

	# 5. Climb West Service Stair to West Valve Mezzanine (y = 3.2).
	var up_west := await _walk(Vector3(-22.8, 0.05, -9.2), Vector3(-22.8, Exchange.MID_Y + 0.05, -18.2), st)
	_check(up_west.z < -17.5 and absf(up_west.y - Exchange.MID_Y) < 0.35, "West stair should reach mezzanine y=3.2 (stopped at %s)" % up_west)

	# 6. Machinery starts stalled before stabilization.
	var carrier: AnimatableBody3D = refs.carrier
	var start_cx := carrier.position.x
	_run_steps(st, 2.5)
	_check(absf(carrier.position.x - start_cx) < 0.25, "Freight carrier must remain stalled before pressure is stabilized")

	# 7. Recall lever returns a displaced ballast canister cleanly.
	var blk: RigidBody3D = refs.ballast[0]
	blk.global_position = Vector3(-16.0, Exchange.SUMP_Y + 1.0, -24.0)
	_place(Exchange.RECALL_POS + Vector3(1.0, 0.05, 0.0))
	_check(Exchange.interact(game, false).contains("RECALL"), "Recall lever should prompt before stabilization")
	Exchange.interact(game, true)
	_check(blk.global_position.distance_to(Exchange.BALLAST_WEST_START) < 0.5, "Recall lever should return ballast canister to mezzanine")

	# 8. Solution A: Move Brass Ballast Canister onto West Counterweight Pan (Grasp/Push).
	blk.linear_velocity = Vector3.ZERO
	blk.global_position = Exchange.PAN_POS + Vector3(0.0, 0.6, 0.0)
	_run_steps(st, 0.35)
	_check(bool(st.get("exchange_stabilized", false)), "Weighting counterweight pan should stabilize machinery")
	_check(str(st.get("exchange_method", "")) == "ballast", "Method should record 'ballast' (got '%s')" % st.get("exchange_method", ""))
	_check_guide(Exchange.guide(st), "stabilized")
	_check(str(Exchange.guide(st).text).contains("DIVERTER"), "Guide after stabilization should point to North Diverter")

	# 9. Moving Freight Carrier glides across the chasm and carries the player to East Transfer Pier.
	refs.carrier_t = 1.6
	_place(Vector3(Exchange.CARRIER_X_MIN, Exchange.MID_Y + 0.05, Exchange.CARRIER_Z))
	var reached_east_carrier := false
	for _i in 320:
		await physics_frame
		Exchange.step(game, st, TICK)
		game.player.velocity = Vector3(0.0, -0.5 if game.player.is_on_floor() else game.player.velocity.y - 0.32, 0.0)
		game.player.move_and_slide()
		if carrier.global_position.x > Exchange.CARRIER_X_MAX - 0.5:
			reached_east_carrier = true
			break
	_check(reached_east_carrier, "Stabilized freight carrier should glide to the East dock (max x=%.2f)" % carrier.global_position.x)
	_check(game.player.global_position.x > 7.0 and absf(game.player.global_position.y - Exchange.MID_Y) < 0.4, "Freight carrier should physically carry player east (player at %s)" % game.player.global_position)

	# 10. West Vertical Pneumatic Piston Lift cycles cleanly from y = 3.2 to North Gallery y = 6.2 and carries player up.
	var w_lift: AnimatableBody3D = refs.west_lift
	refs.west_lift_t = 1.5
	_place(Vector3(Exchange.WEST_LIFT_POS.x, Exchange.MID_Y + 0.05, Exchange.WEST_LIFT_POS.z))
	var reached_north_top := false
	for _i in 260:
		await physics_frame
		Exchange.step(game, st, TICK)
		game.player.velocity = Vector3(0.0, -0.5 if game.player.is_on_floor() else game.player.velocity.y - 0.32, 0.0)
		game.player.move_and_slide()
		if w_lift.global_position.y + 0.22 > Exchange.HIGH_Y - 0.15:
			reached_north_top = true
			break
	_check(reached_north_top, "West vertical piston lift should rise to North Gallery y=6.2 (top y=%.2f)" % (w_lift.global_position.y + 0.22))
	_check(absf(game.player.global_position.y - Exchange.HIGH_Y) < 0.45, "West piston lift should carry player up to y=6.2 (player at %s)" % game.player.global_position)

	# 11. Ride/step onto North Manifold Gallery and throw the Master Pressure Diverter.
	_place(Exchange.DIVERTER_POS + Vector3(0.0, 0.05, 1.4))
	_check(Exchange.interact(game, false).contains("REDIRECT"), "Master diverter should offer redirect prompt")
	Exchange.interact(game, true)
	_check(bool(st.get("exchange_done", false)), "Throwing Master Pressure Diverter should set st.exchange_done")
	_check(game.story_flags.has("relay_exchange_redirected"), "Redirect should record story event")
	_check(bool(st.get("exchange_ambush", false)), "Redirecting pressure should spring the reactive East Dispatch ambush")
	_check(_exchange_enemy_count() == 4, "Reactive ambush should spawn 4 enemies (got %d)" % _exchange_enemy_count())
	_check_guide(Exchange.guide(st), "done")
	_check(str(Exchange.guide(st).text).contains("EAST"), "Completed guide should point to East Exit")

	# 12. Walk down East Service Stair (y=6.2->3.2), along the Pier, and down East Dispatch Stair (y=3.2->0.0).
	var down_mid := await _walk(Vector3(19.5, Exchange.HIGH_Y + 0.05, -36.5), Vector3(19.5, Exchange.MID_Y + 0.05, -28.6), st)
	_check(down_mid.z > -29.2 and absf(down_mid.y - Exchange.MID_Y) < 0.35, "East service stair should descend to y=3.2 (stopped at %s)" % down_mid)
	var to_balcony_w := await _walk(down_mid, Vector3(13.3, Exchange.MID_Y + 0.05, -28.6), st)
	var to_pier := await _walk(to_balcony_w, Vector3(13.3, Exchange.MID_Y + 0.05, -16.4), st)
	var down_floor := await _walk(to_pier, Vector3(21.2, 0.05, -16.4), st)
	_check(down_floor.x > 20.4 and absf(down_floor.y) < 0.35, "East dispatch stair should descend to y=0 (stopped at %s)" % down_floor)

	# 13. East Dispatch speaking-tube plays open-line transmission once pressure is redirected.
	_place(Exchange.TUBE_EAST_POS + Vector3(0.0, 0.05, 1.2))
	_check(Exchange.interact(game, false).contains("VOICE-TUBE"), "East speaking-tube should be inspectable")
	Exchange.interact(game, true)
	_check(game.story_flags.has("relay_exchange_voice"), "Listening after redirect should record open-line story event")

	# 14. Open East Exit (x = 24, z = -26..-18) is completely unobstructed.
	for z_off: float in [-24.6, -22.0, -19.4]:
		var exited := await _walk(Vector3(20.5, 0.05, z_off), Vector3(26.5, 0.05, z_off), st)
		_check(exited.x > 25.5, "East exit should be open at z=%.1f (stopped at %s)" % [z_off, exited])

	# 15. Unbar Looping Shortcut from East Dispatch and backtrack all the way to South Entrance!
	_place(Exchange.SHORTCUT_LEVER_POS + Vector3(0.5, 0.05, -0.6))
	_check(Exchange.interact(game, false).contains("SHORTCUT"), "East shortcut lever should prompt on East side")
	Exchange.interact(game, true)
	_check(bool(st.get("exchange_shortcut", false)), "Pulling shortcut lever should persist exchange_shortcut")
	_run_steps(st, 1.3)
	var back_mid := await _walk(Vector3(21.4, 0.05, -22.0), Vector3(21.2, 0.05, -14.0), st)
	var back_south := await _walk(back_mid, Vector3(20.5, 0.05, -7.0), st)
	_check(back_south.z > -8.0, "Unbarred shortcut bulkhead should allow flat y=0 backtracking south (stopped at %s)" % back_south)
	var back_west := await _walk(back_south, Vector3(0.0, 0.05, -5.0), st)
	var back_door := await _walk(back_west, Vector3(0.0, 0.05, 4.5), st)
	_check(back_door.z > 3.5, "Player should be able to backtrack all the way out South entrance (stopped at %s)" % back_door)
	_check_plain_state(st, "completed_ballast")

	# =========================================================================
	# PASS 2: Solution B — Frost [RMB] Physical Alternate Solution!
	#         Cast actual Frost bolt at the Ruptured Steam Condenser; verify
	#         freezing seals blowback, aligns central pistons, frees carrier,
	#         and allows reaching East Dispatch & throwing Diverter (including
	#         purge-vent damage on already-triggered ambush enemies!).
	# =========================================================================
	game.story_flags.clear()
	var st2 := _mount({"shift_done": true})
	await _frames(2)
	var refs2: Dictionary = game.level_root.get_meta(Exchange.META_KEY)

	# Fire a real Frost bolt from South Intake toward the Ruptured Condenser!
	var aim_origin := Exchange.CONDENSER_POS + Vector3(0.0, 0.2, 4.2)
	var aim_dir := (Exchange.CONDENSER_POS - aim_origin).normalized()
	var frost_orb: Node3D = game._spell_orb(aim_origin, "frost")
	game.bolts.append({
		"node": frost_orb,
		"direction": aim_dir,
		"velocity": aim_dir * 28.0,
		"gravity": 0.0,
		"life": 1.8,
		"kind": "frost",
	})
	for _i in 25:
		game._update_bolts(TICK)
		Exchange.step(game, st2, TICK)
		if bool(st2.get("exchange_frozen", false)):
			break
	_check(bool(st2.get("exchange_frozen", false)), "Real Frost bolt hitting Ruptured Condenser should set exchange_frozen")
	_check(bool(st2.get("exchange_stabilized", false)), "Freezing condenser should stabilize pressure and unlock machinery")
	_check(str(st2.get("exchange_method", "")) == "frost", "Method should record 'frost' (got '%s')" % st2.get("exchange_method", ""))
	_check(not (refs2.condenser_jet as GPUParticles3D).emitting, "Frozen condenser steam jet should stop emitting")
	_check(not (refs2.piston_jet as GPUParticles3D).emitting, "Stabilized piston blowback jet should stop emitting")

	# Verify Central Pistons stroke up cleanly to transfer heights (y=1.6, y=3.2, y=3.2).
	var p0_hi := false
	var p1_hi := false
	for _i in 320:
		await physics_frame
		Exchange.step(game, st2, TICK)
		var y0 := (refs2.pistons[0] as AnimatableBody3D).global_position.y + 0.25
		var y1 := (refs2.pistons[1] as AnimatableBody3D).global_position.y + 0.25
		if y0 > 1.45:
			p0_hi = true
		if y1 > 3.05:
			p1_hi = true
		if p0_hi and p1_hi:
			break
	_check(p0_hi and p1_hi, "Stabilized central pistons should reach full transfer heights (p0=%s p1=%s)" % [p0_hi, p1_hi])

	# Trigger ambush by stepping onto East Dispatch FIRST, then throw Diverter from above to verify purge blast!
	_place(Vector3(14.5, Exchange.MID_Y + 0.05, -22.0))
	Exchange.step(game, st2, TICK)
	_check(bool(st2.get("exchange_ambush", false)), "Reaching East Transfer Pier should trigger reactive ambush")
	var pre_hp := _enemy_hp("exchange_amb_exe_0")
	_check(pre_hp > 0, "Executioner should spawn with full HP (got %d)" % pre_hp)
	_place(Exchange.DIVERTER_POS + Vector3(0.0, 0.05, 1.2))
	Exchange.interact(game, true)
	var post_hp := _enemy_hp("exchange_amb_exe_0")
	_check(post_hp < pre_hp, "Throwing diverter while ambush is below should damage lower enemies via purge vent (%d -> %d)" % [pre_hp, post_hp])
	_check(bool(st2.get("exchange_done", false)), "Diverter should complete st.exchange_done on Frost path too")
	_check_plain_state(st2, "completed_frost")

	# =========================================================================
	# PASS 3: Reload Persistence (mid-state and completed state with dead list)
	# =========================================================================
	st2["dead"] = ["exchange_amb_shr_0", "exchange_amb_shr_1", "exchange_amb_aco_0", "exchange_amb_exe_0"]
	st2["exchange_shortcut"] = true
	var saved := st2.duplicate(true)
	var st3 := _mount(saved)
	await _frames(2)
	var refs3: Dictionary = game.level_root.get_meta(Exchange.META_KEY)
	_check(_exchange_enemy_count() == 0, "Reloaded cleared district should spawn zero dead ambush enemies")
	_check(not (refs3.condenser_jet as GPUParticles3D).emitting, "Reloaded frozen condenser should stay sealed")
	_check((refs3.shortcut_gate as StaticBody3D).collision_layer == 0, "Reloaded unbarred shortcut should stay open")
	_check(str(Exchange.guide(st3).text).contains("EAST"), "Reloaded completed guide should point to East Exit")
	var reload_back := await _walk(Vector3(21.0, 0.05, -14.0), Vector3(20.5, 0.05, -8.0), st3)
	_check(reload_back.z > -9.0, "Reloaded shortcut corridor should remain walkable (stopped at %s)" % reload_back)
	_check_plain_state(st3, "reloaded")

	if failures.is_empty():
		print("RELAY EXCHANGE TEST PASSED")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: " + f)
		printerr("RELAY EXCHANGE TEST FAILED (%d)" % failures.size())
		quit(1)


func _mount(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.level_root.free()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.level_root.set_meta("chapter_id", CID)
	game.add_child(game.level_root)
	game.chapter_id = CID
	game.level_states[CID] = state.duplicate(true)
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.shootable_targets.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	game.fonts.clear()
	game.inscriptions.clear()
	game.npc_nodes.clear()
	game.held_body = null
	game.hp = game.max_hp
	# Stub approaches outside parent-gated openings (South z=2 x±4 and East x=24 z=-26..-18).
	L.slab(game.level_root, "stub_south_approach", Rect2(-5.0, 2.0, 10.0, 6.0), 0.0, game.mats.stone, 0.9)
	L.slab(game.level_root, "stub_east_approach", Rect2(24.0, -27.0, 6.0, 10.0), 0.0, game.mats.stone, 0.9)
	var st: Dictionary = game._state()
	Exchange.build(game, game.level_root, st)
	_place(Vector3(0.0, 0.05, 4.5))
	return st


func _run_steps(st: Dictionary, seconds: float) -> void:
	for _i in int(seconds / TICK):
		Exchange.step(game, st, TICK)


func _exchange_enemy_count() -> int:
	var n := 0
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v) and str((e_v as Node).get_meta("id", "")).begins_with("exchange_"):
			n += 1
	return n


func _enemy_hp(id: String) -> int:
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v) and str((e_v as Node).get_meta("id", "")) == id:
			return int((e_v as Node).get_meta("hp", 0))
	return -1


func _check_plain_state(st: Dictionary, tag: String) -> void:
	for k: Variant in st.keys():
		_check(_plain(st[k]), "st[%s] must hold only plain values (%s)" % [str(k), tag])


func _plain(v: Variant) -> bool:
	if v is Object:
		return false
	if v is Array:
		for x: Variant in v:
			if not _plain(x):
				return false
	if v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			if not _plain(x):
				return false
	return true


func _check_guide(g: Dictionary, tag: String) -> void:
	_check(g.has("text") and g.has("target"), "guide(%s) must include text and target" % tag)
	var txt := str(g.get("text", ""))
	_check(txt.length() > 0 and txt.length() <= 42, "guide(%s) text length must be 1..42 (got '%s')" % [tag, txt])
	_check(g.get("target") is Vector3, "guide(%s) target must be Vector3" % tag)


func _check_no_cycles(refs: Dictionary, root_node: Node3D, g: Node, st: Dictionary) -> void:
	for k: Variant in refs.keys():
		var v: Variant = refs[k]
		_check(
			not is_same(v, root_node) and not is_same(v, g) and not is_same(v, st),
			"refs[%s] must not reference root/game/st" % str(k)
		)


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _walk(from_pos: Vector3, target: Vector3, st: Dictionary) -> Vector3:
	_place(from_pos)
	var player: CharacterBody3D = game.player
	for _tick in 560:
		await physics_frame
		Exchange.step(game, st, TICK)
		var offset := target - player.global_position
		offset.y = 0.0
		if offset.length() < 0.22:
			break
		player.velocity = offset.normalized() * 5.2 + Vector3.UP * (-0.5 if player.is_on_floor() else player.velocity.y - 0.32)
		player.move_and_slide()
	return player.global_position


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
