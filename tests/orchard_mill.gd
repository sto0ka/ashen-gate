extends SceneTree

## Headless verification for Chapter V — Orchard of Voices (East District: The Voice-Mill).
## Runs via:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/orchard_mill.gd
## Tests the Voice-Mill in isolation with a stub west approach bridge ending flush
## at x = 18, z = -3..3, y = 0.

const L = preload("res://scripts/level_builder.gd")
const Mill = preload("res://scripts/chapters/orchard_mill.gd")

const TICK := 1.0 / 60.0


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
	create_timer(120.0).timeout.connect(func() -> void:
		printerr("ORCHARD MILL TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)

	# =========================================================================
	# PASS 1: Fresh build, west entrance, stairs & shuttle traversal, wind &
	#         machinery phases, Solution 1 (ballast), payoff & South Cloister shortcut.
	# =========================================================================
	var st := _mount_mill({"dead": [], "taken": [], "broken": []})
	await _frames(2)

	_check(game.chapter_id == "ch5_orchard", "chapter_id should be ch5_orchard")
	_check(st.has("mill_done") and not bool(st.mill_done), "build() should default st.mill_done to false")
	_check(st.has("mill_method") and str(st.mill_method) == "", "build() should default st.mill_method to empty string")
	_check(game.level_root.has_meta(Mill.META_KEY), "Runtime refs should be stored in root metadata")
	var mill: Dictionary = game.level_root.get_meta(Mill.META_KEY)
	_check_no_cycles(mill, game.level_root, game, st)

	var g0 := Mill.guide(st)
	_check_guide(g0, "initial")
	_check(g0.target == Mill.COILS[0] and "CHORUS" in g0.text, "The first coil leads without the bell walk")
	_check(mill.pins == [null, null], "The governors stay down without the song")
	var audio := game.audio_3d as TestAudio
	audio.cues.clear()

	# 1. West entrance z = -3..3 connects flush to west hub bridge at x = 18.
	for z_off: float in [-2.2, 0.0, 2.2]:
		var entered := await _walk(Vector3(15.0, 0.05, z_off), Vector3(22.0, 0.05, z_off))
		_check(entered.x > 21.3 and absf(entered.y) < 0.25, "West entrance at z=%.1f should be clear from bridge (stopped at %s)" % [z_off, entered])

	# Step once inside to fire entry story beat.
	Mill.step(game, st, TICK, "calm")
	_check(game.story_flags.has("orchard_mill_enter"), "Entering Voice-Mill should record entry story event")

	for i in 120:
		Mill.step(game, st, TICK, "calm")
	_check(audio.cues.count("choir_whisper") == 2, "Call and answer sound even on a calm entry")
	_check(not st.get("mill_caught", false), "Hearing the mill leaves the catching to the player")

	# 2. Ledger board & Ballast Recall lever interactions.
	_place(Mill.LEDGER_POS + Vector3(0.0, 0.05, 1.3))
	var ledger_hint := Mill.interact(game, false)
	_check(ledger_hint.contains("LEDGER"), "Ledger post should show prompt (got '%s')" % ledger_hint)
	Mill.interact(game, true)
	_check(game.story_flags.has("orchard_mill_ledger"), "Reading ledger should record story event")

	var crate0: RigidBody3D = mill.crates[0]
	crate0.global_position = Vector3(28.5, 0.58, 0.0)
	_place(Mill.RECALL_POS + Vector3(1.1, 0.05, 0.0))
	var recall_hint := Mill.interact(game, false)
	_check(recall_hint.contains("RECALL"), "Recall lever should show prompt (got '%s')" % recall_hint)
	Mill.interact(game, true)
	_check(crate0.global_position.distance_to(Mill.BALLAST_N_START) < 0.1, "Recall lever should reset ballast blocks to forecourt")

	# 3. Acoustic Sluice and South Cloister Shortcut Gate block passage before halt.
	_freeze_enemies()
	var blocked_center := await _walk(Vector3(46.0, 0.05, 0.0), Vector3(54.5, 0.05, 0.0))
	_check(blocked_center.x < Mill.SLUICE_X - 0.3, "Sealed acoustic sluice should block center passage before halt (reached %s)" % blocked_center)
	var blocked_short := await _walk(Vector3(47.0, 0.05, 13.3), Vector3(54.5, 0.05, 13.3))
	_check(blocked_short.x < Mill.SLUICE_X - 0.3, "Barred south shortcut gate should block west-to-east entry (reached %s)" % blocked_short)
	_place(Vector3(49.5, 0.05, 13.3))
	_check(Mill.interact(game, false).contains("BARRED"), "West side of shortcut gate should report barred")

	# 4. Physical traversal: both staircases walkable to y = 3.4 & moving shuttle crosses cleanly!
	var up_n := await _walk(Vector3(28.0, 0.05, -10.2), Vector3(36.5, Mill.GALLERY_Y, -10.2))
	_check(up_n.x > 35.5 and absf(up_n.y - Mill.GALLERY_Y) < 0.35, "North stair should be walkable to y=3.4 (stopped at %s)" % up_n)
	var up_s := await _walk(Vector3(28.0, 0.05, 9.1), Vector3(36.5, Mill.GALLERY_Y, 9.1))
	_check(up_s.x > 35.5 and absf(up_s.y - Mill.GALLERY_Y) < 0.35, "South stair should be walkable to y=3.4 (stopped at %s)" % up_s)

	var shuttle: AnimatableBody3D = mill.shuttle
	var sh_z0 := shuttle.position.z
	_place(Vector3(Mill.SHUTTLE_X, Mill.GALLERY_Y + 0.05, sh_z0))
	for _i in 80: # 4.0 seconds of real physics ticks -> shuttle glides across from North to South gallery!
		Mill.step(game, st, 0.05, "calm")
		game.player.velocity = Vector3(0.0, -0.5, 0.0)
		game.player.move_and_slide()
		await physics_frame
	_check(shuttle.position.z > sh_z0 + 8.0, "Counterweight shuttle should traverse across to South gallery (z0=%.2f z1=%.2f)" % [sh_z0, shuttle.position.z])
	_check(game.player.global_position.z > sh_z0 + 6.0 and absf(game.player.global_position.y - Mill.GALLERY_Y) < 0.35, "Counterweight shuttle should physically carry standing player across galleries (pos=%s)" % game.player.global_position)

	# 5. Moving windmill machinery & phase transitions (calm / warning / chorus).
	var hub: Node3D = mill.sail_hub
	var rot_before := hub.rotation.x
	for _i in 30:
		Mill.step(game, st, TICK, "warning")
	_check(hub.rotation.x > rot_before + 0.3, "Colossal windmill sails should spin actively during warning")
	_check((mill.wind_jets[0] as GPUParticles3D).emitting, "Wind-Race mist jets should telegraph during warning")

	# Sheltered South Cloister takes zero wind push & zero damage during chorus.
	game.hp = 80
	game.hurt_cooldown = 0.0
	_place(Vector3(38.0, 0.05, 13.3))
	for _i in 90:
		Mill.step(game, st, TICK, "chorus")
	_check(game.hp == 80, "Sheltered South Cloister must be safe during chorus (hp=%d)" % game.hp)
	_check(absf(game.player.global_position.x - 38.0) < 0.1, "Sheltered South Cloister must block wind push")

	# Upper Galleries (y = 3.4) also stay clear of ground Wind-Race draft.
	_place(Vector3(41.0, Mill.GALLERY_Y + 0.05, -9.5))
	for _i in 30:
		Mill.step(game, st, TICK, "chorus")
	_check(game.hp == 80, "Upper galleries should stay clear of ground Wind-Race draft (hp=%d)" % game.hp)

	# Exposed Wind-Race pushes player westward, deals mild non-lethal chip, NEVER instant-kills!
	game.hp = 50
	game.hurt_cooldown = 0.0
	mill.chorus_tick = 0.0
	_place(Vector3(41.0, 0.05, 0.2))
	for _i in 20:
		Mill.step(game, st, TICK, "chorus")
	_check(game.player.global_position.x < 40.5, "Chorus wind in Wind-Race should physically push player westward (x=%.2f)" % game.player.global_position.x)
	_check(game.hp < 50 and game.hp >= 40, "Exposed Wind-Race during chorus should deal mild non-lethal chip (hp=%d)" % game.hp)

	game.hp = 1
	game.hurt_cooldown = 0.0
	mill.chorus_tick = 0.0
	_place(Vector3(41.0, 0.05, 0.0))
	Mill.step(game, st, TICK, "chorus")
	_check(game.hp >= 1, "Chorus hazard must NEVER instant-kill player (hp=%d)" % game.hp)

	# Ballast block left in exposed Wind-Race feels physical westward wind force.
	crate0.global_position = Vector3(40.0, 0.58, 0.0)
	crate0.linear_velocity = Vector3.ZERO
	for _i in 25:
		Mill.step(game, st, TICK, "chorus")
		await physics_frame
	_check(crate0.global_position.x < 39.85, "Chorus wind should physically push loose ballast block westward (x=%.2f)" % crate0.global_position.x)

	# Return to calm before solving.
	for _i in 10:
		Mill.step(game, st, TICK, "calm")

	# 6. Solution 1: Counterweight Brake ("ballast")!
	var crate1: RigidBody3D = mill.crates[1]
	crate0.global_position = Mill.PAN_N + Vector3(0.0, 0.56, 0.0)
	crate0.linear_velocity = Vector3.ZERO
	for i in 30:
		Mill.step(game, st, TICK, "calm")
	_check(mill.pan_labels[0].text == "VOICE HELD" and not st.get("mill_halted", false), "One pan holds one voice")
	crate1.global_position = Mill.PAN_S + Vector3(0.0, 0.56, 0.0)
	crate1.linear_velocity = Vector3.ZERO

	for _i in 35:
		Mill.step(game, st, TICK, "calm")
	_check(bool(st.get("mill_halted", false)), "Weighting both brake pans should halt the Voice-Mill")
	_check(str(st.get("mill_method", "")) == "ballast", "Method should record ballast brake")

	for _i in 100:
		Mill.step(game, st, TICK, "calm")
	await _frames(2)

	var sluice: StaticBody3D = mill.sluice_gate
	_check(sluice.collision_layer == 0 and sluice.position.y > 7.5, "Ballast brake should lift Acoustic Sluice open cleanly")
	_check(bool(st.get("mill_ambush", false)), "Opening sluice should trigger East Voice-Silo ambush")
	_check(game.pickups.any(func(p: Dictionary) -> bool: return str(p.id) == "orchard_mill_clean_flask"), "Clean ballast brake should grant bonus flask")
	var g_halted := Mill.guide(st)
	_check_guide(g_halted, "halted")
	_check(g_halted.target.distance_to(Mill.PAYOFF_POS) < 0.5, "After halt, guide() should point to Heart-Tree payoff")

	# 7. Walk through opened sluice into East Voice-Silo, claim Heart-Tree payoff, open South Cloister Shortcut!
	_freeze_enemies()
	var silo_pos := await _walk(Vector3(45.0, 0.05, 0.0), Vector3(55.2, 0.05, 0.0))
	_check(silo_pos.x > 54.4, "Player should walk cleanly through opened sluice into East Voice-Silo (stopped at %s)" % silo_pos)

	game.hp = 35
	game.mana = 10
	_place(Mill.PAYOFF_POS + Vector3(-1.4, 0.05, 0.0))
	_check(Mill.interact(game, false).contains("FREE THE HEART-TREE"), "Heart-Tree tuning loom should show interact prompt")
	Mill.interact(game, true)
	_check(bool(st.mill_done), "Freeing Heart-Tree should set st.mill_done = true")
	_check(game.hp >= game.max_hp and game.mana >= game.max_mana, "Heart-Tree payoff should restore HP and mana")
	var g_done := Mill.guide(st)
	_check_guide(g_done, "done")
	_check(g_done.target.distance_to(Mill.ENTRY_GUIDE) < 0.5, "Completed guide() should point back to west bridge")

	# Open South Cloister Shortcut from East Voice-Silo side & walk all the way back to West Bridge!
	_place(Mill.SHORTCUT_LEVER_POS + Vector3(0.8, 0.05, 0.4))
	_check(Mill.interact(game, false).contains("UNBAR SOUTH CLOISTER SHORTCUT"), "Shortcut lever should prompt from silo side")
	Mill.interact(game, true)
	_check(bool(st.get("mill_shortcut", false)), "Pulling shortcut lever should set st.mill_shortcut = true")
	for _i in 50:
		Mill.step(game, st, TICK, "calm")
	var sc_gate: StaticBody3D = mill.shortcut_gate
	_check(sc_gate.collision_layer == 0 and sc_gate.position.y > 5.0, "Shortcut gate should open and rise clear")

	var s1 := await _walk(Vector3(53.5, 0.05, 13.3), Vector3(20.5, 0.05, 13.3))
	_check(s1.x < 21.5, "South Cloister shortcut should run clear back to west forecourt (stopped at %s)" % s1)
	var s2 := await _walk(Vector3(20.5, 0.05, 13.3), Vector3(20.5, 0.05, 0.0))
	var s3 := await _walk(s2, Vector3(15.5, 0.05, 0.0))
	_check(s3.x < 16.5, "Shortcut return route should reach the west hub bridge cleanly (stopped at %s)" % s3)

	# =========================================================================
	# PASS 2: A caught song on reload. One blow snaps both pins.
	# =========================================================================
	var st2 := _mount_mill({"dead": [], "taken": [], "broken": [], "mill_done": false, "mill_caught": true})
	await _frames(2)
	var mill2: Dictionary = game.level_root.get_meta(Mill.META_KEY)
	_freeze_enemies()

	var pin_n: RigidBody3D = mill2.pins[0]
	var pin_s: RigidBody3D = mill2.pins[1]
	_check(is_instance_valid(pin_n) and is_instance_valid(pin_s), "Both crimson Governor Pins should spawn before halt")

	# Trigger Repulse right on North Gallery beside North Governor Pin!
	game.mana = game.max_mana
	game.offhand_cooldown = 0.0
	_place(Vector3(44.2, Mill.GALLERY_Y + 0.05, -8.2))
	game._repulse()
	Mill.step(game, st2, TICK, "calm")
	_check(st2.broken.has(Mill.PIN_N_ID), "Repulse from North Gallery should shatter the North Governor Pin")
	_check(st2.broken.has(Mill.PIN_S_ID), "The caught note should break the other governor too")
	_check(not mill2.pin_struts[0].visible and not mill2.pin_struts[1].visible, "Both struts part together")

	# Put player inside Mill-Throat at low HP to prove axle-overload shockwave never instant-kills!
	game.hp = 10
	game.hurt_cooldown = 0.0
	_place(Vector3(46.0, 0.05, 0.2))

	# Let the axle overload reach the throat.
	for _i in 100:
		Mill.step(game, st2, TICK, "calm")
	await _frames(2)
	_check(bool(st2.get("mill_halted", false)), "Breaking both Governor Pins should halt the Voice-Mill")
	_check(str(st2.get("mill_method", "")) == "shatter", "Method should record shatter overload")
	_check((mill2.sluice_gate as StaticBody3D).collision_layer == 0 and not (mill2.sluice_gate as StaticBody3D).visible, "Governor overload should shatter Acoustic Sluice gate")
	_check(st2.dead.has("orchard_mill_exec_1"), "Executioner guarding Mill-Throat should be crushed by axle-overload blast")
	_check(game.hp >= 1, "Axle-overload shockwave must NEVER instant-kill player (hp=%d)" % game.hp)
	_check(game.player.global_position.x < 42.0, "Player caught in Mill-Throat should be pushed safely clear (x=%.2f)" % game.player.global_position.x)
	_check(not game.pickups.any(func(p: Dictionary) -> bool: return str(p.id) == "orchard_mill_clean_flask"), "Violent governor shatter should not spawn clean-brake bonus flask")

	# =========================================================================
	# PASS 3: Minimal reload state (only mill_done = true & mill_shortcut = true)
	# =========================================================================
	var st3 := _mount_mill({"dead": ["orchard_mill_exec_1"], "taken": [], "broken": [], "mill_done": true, "mill_shortcut": true})
	await _frames(2)
	var mill3: Dictionary = game.level_root.get_meta(Mill.META_KEY)
	_check((mill3.sluice_gate as StaticBody3D).collision_layer == 0, "Reloading with mill_done=true should keep Acoustic Sluice open")
	_check((mill3.shortcut_gate as StaticBody3D).collision_layer == 0, "Reloading with mill_shortcut=true should keep South Cloister shortcut open")
	_check(is_zero_approx(float(mill3.sail_speed)), "Reloading with mill_done=true should keep sails halted")
	_check(not game.enemies.any(func(e: CharacterBody3D) -> bool: return is_instance_valid(e) and str(e.get_meta("id", "")) == "orchard_mill_exec_1"), "Dead enemies must not respawn on reload")
	Mill.step(game, st3, TICK, "chorus")

	var old := _mount_mill({"dead": [], "taken": [], "broken": [Mill.PIN_N_ID, Mill.PIN_S_ID]})
	var restored: Dictionary = game.level_root.get_meta(Mill.META_KEY)
	_check(old.mill_halted and old.mill_method == "shatter" and not restored.sluice_gate.visible, "Old broken pins still mean a shattered axle")
	_check("orchard_mill_halt_shatter" in game.story_flags, "The broken axle still has its story")

	# Clean shutdown.
	game.audio_3d.stop_all()
	await _frames(4)
	game.free()
	await process_frame

	if not failures.is_empty():
		for msg: String in failures:
			printerr("ORCHARD MILL FAIL: ", msg)
		quit(1)
		return
	print("ORCHARD MILL PASS: west entrance, stairs & shuttle traversal, wind/machinery phases (no instant death), ballast brake, Repulse/shatter governor overload, throat crush, Heart-Tree payoff, South Cloister shortcut, guide <=42 chars, and reload persistence")
	quit()


func _mount_mill(state: Dictionary) -> Dictionary:
	# Standalone harness mirroring ch5_orchard's east hub bridge ending flush at x = 18, z = -3..3, y = 0.
	if is_instance_valid(game.level_root):
		game.level_root.free()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.level_root.set_meta("chapter_id", "ch5_orchard")
	game.add_child(game.level_root)
	game.chapter_id = "ch5_orchard"
	game.level_states["ch5_orchard"] = state.duplicate(true)
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.shootable_targets.clear()
	game.voltaic_conduits.clear()
	game.fonts.clear()
	game.inscriptions.clear()
	game.npc_nodes.clear()
	game.wet_zones.clear()
	game.held_body = null
	game.hp = game.max_hp
	game.mana = game.max_mana
	game.green_mana = game.max_mana

	# Stub west hub bridge ending flush at x = 18, z = -3..3, y = 0.
	L.slab(game.level_root, "stub_west_bridge", Rect2(12.0, -3.0, 6.0, 6.0), 0.0, game.mats.stone, 0.9)

	var st: Dictionary = game._state()
	Mill.build(game, game.level_root, st)
	_place(Vector3(15.0, 0.05, 0.0))
	return st


func _check_guide(g: Dictionary, tag: String) -> void:
	_check(g.has("text") and g.has("target"), "guide(%s) must include text and target" % tag)
	var txt := str(g.get("text", ""))
	_check(txt.length() > 0 and txt.length() <= 42, "guide(%s) text length must be 1..42 (got %d: '%s')" % [tag, txt.length(), txt])
	_check(g.get("target") is Vector3, "guide(%s) target must be Vector3" % tag)


func _check_no_cycles(mill: Dictionary, root_node: Node3D, g: Node, st: Dictionary) -> void:
	for k: Variant in mill.keys():
		var v: Variant = mill[k]
		_check(not is_same(v, root_node) and not is_same(v, g) and not is_same(v, st), "mill[%s] must not create a reference cycle to root/game/st" % str(k))
		if v is Array:
			for item: Variant in (v as Array):
				_check(not is_same(item, root_node) and not is_same(item, g) and not is_same(item, st), "mill[%s] element must not reference root/game/st" % str(k))


func _freeze_enemies() -> void:
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v):
			(e_v as Node).set_physics_process(false)


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _walk(from_pos: Vector3, target: Vector3) -> Vector3:
	_place(from_pos)
	var player: CharacterBody3D = game.player
	for _tick in 440:
		await physics_frame
		var offset := target - player.global_position
		offset.y = 0.0
		if offset.length() < 0.2:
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
