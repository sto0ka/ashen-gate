extends SceneTree

## Headless verification for Chapter IV — Hanging Shipyard (Bell-Slip).
## Runs via:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/hollow_shipyard.gd
## Tests the shipyard in isolation
## with a west approach bridge ending at x = 22, z = -3..3.

const L = preload("res://scripts/level_builder.gd")
const Shipyard = preload("res://scripts/chapters/hollow_shipyard.gd")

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
		printerr("SHIPYARD TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)

	# =========================================================================
	# PASS 1: Fresh build (minimal state), geometry, entrance, phase, Solution A,
	#         bulkhead smash, enemy crush, payoff, and North Arcade shortcut.
	# =========================================================================
	var st := _mount_yard({"dead": [], "taken": [], "broken": []})
	await _frames(2)

	_check(st.has("shipyard_done") and not bool(st.shipyard_done), "build() should default st.shipyard_done to false")
	_check(game.level_root.has_meta(Shipyard.META_KEY), "Runtime refs should be stored in root metadata")
	var yard: Dictionary = game.level_root.get_meta(Shipyard.META_KEY)
	_check_no_cycles(yard, game.level_root, game, st)

	var g0 := Shipyard.guide(st)
	_check(g0.has("text") and g0.has("target") and str(g0.text).length() > 0, "guide() should return non-empty text and target")

	# 1. West entrance z = -3..3 connects flush to west bridge at x = 22.
	for z_off: float in [-2.0, 0.0, 2.0]:
		var entered := await _walk(Vector3(19.0, 0.05, z_off), Vector3(26.0, 0.05, z_off))
		_check(entered.x > 25.3 and absf(entered.y) < 0.25, "West entrance at z=%.1f should be clear from bridge (stopped at %s)" % [z_off, entered])

	# Step once inside to fire entry story beat.
	Shipyard.step(game, st, TICK, "calm")
	_check(game.story_flags.has("hollow_shipyard_enter"), "Entering shipyard should record entry story event")

	# 2. Manifest board & Ballast Recall lever interactions.
	_place(Shipyard.MANIFEST_POS + Vector3(0.0, 0.05, 1.2))
	var manifest_hint := Shipyard.interact(game, false)
	_check(manifest_hint.contains("MANIFEST"), "Manifest board should show prompt (got '%s')" % manifest_hint)
	Shipyard.interact(game, true)
	_check(game.story_flags.has("hollow_shipyard_manifest"), "Reading manifest should record story event")

	var crate0: RigidBody3D = yard.crates[0]
	crate0.global_position = Vector3(29.5, 0.58, 0.0)
	_place(Shipyard.RECALL_POS + Vector3(1.1, 0.05, 0.0))
	var recall_hint := Shipyard.interact(game, false)
	_check(recall_hint.contains("RECALL"), "Recall lever should show prompt (got '%s')" % recall_hint)
	Shipyard.interact(game, true)
	_check(crate0.global_position.distance_to(Shipyard.CRATE_N_START) < 0.1, "Recall lever should reset ballast crates to docks")

	# 3. Bulkhead and North Shortcut Gate block passage before launch.
	_freeze_enemies()
	var blocked_center := await _walk(Vector3(46.0, 0.05, 0.0), Vector3(54.0, 0.05, 0.0))
	_check(blocked_center.x < Shipyard.BULKHEAD_X - 0.3, "Sealed bulkhead should block center passage before launch (reached %s)" % blocked_center)
	var blocked_short := await _walk(Vector3(47.0, 0.05, -12.5), Vector3(54.0, 0.05, -12.5))
	_check(blocked_short.x < Shipyard.BULKHEAD_X - 0.3, "Barred north shortcut gate should block west-to-east entry (reached %s)" % blocked_short)
	_place(Vector3(49.2, 0.05, -12.5))
	_check(Shipyard.interact(game, false).contains("BARRED"), "West side of shortcut gate should report barred")

	# 4. Both North and South Gantry staircases are walkable up to y = 3.2.
	var up_n := await _walk(Vector3(34.5, 0.05, -9.3), Vector3(42.5, Shipyard.GANTRY_Y, -9.3))
	_check(up_n.x > 41.5 and absf(up_n.y - Shipyard.GANTRY_Y) < 0.35, "North gantry stair should be walkable to y=3.2 (stopped at %s)" % up_n)
	var up_s := await _walk(Vector3(34.5, 0.05, 9.3), Vector3(42.5, Shipyard.GANTRY_Y, 9.3))
	_check(up_s.x > 41.5 and absf(up_s.y - Shipyard.GANTRY_Y) < 0.35, "South gantry stair should be walkable to y=3.2 (stopped at %s)" % up_s)

	# 5. Overhead sea phases (calm / warning / rise) & strict no-instant-death guarantee.
	var sea: Node3D = yard.sea_canopy
	var calm_y := sea.position.y
	for _i in 30:
		Shipyard.step(game, st, TICK, "warning")
	var warn_y := sea.position.y
	_check(warn_y < calm_y - 0.1, "Overhead sea should descend during warning phase (calm=%.2f warn=%.2f)" % [calm_y, warn_y])
	_check((yard.rise_jets[0] as GPUParticles3D).emitting, "Slip-trough mist jets should telegraph during warning")

	# Sheltered North Arcade takes zero damage during rise.
	game.hp = 80
	game.hurt_cooldown = 0.0
	_place(Vector3(38.0, 0.05, -13.0))
	for _i in 90:
		Shipyard.step(game, st, TICK, "rise")
	_check(game.hp == 80, "Sheltered North Arcade must be safe during rise phase (hp=%d)" % game.hp)

	# Exposed center slip-trough deals mild non-lethal chip & pushes player clear; never instant-kills even at 1 HP.
	game.hp = 50
	game.hurt_cooldown = 0.0
	_place(Vector3(41.0, 0.05, 0.4))
	Shipyard.step(game, st, TICK, "rise")
	_check(game.hp < 50 and game.hp >= 40, "Exposed slip-trough during rise should deal mild non-lethal damage (hp=%d)" % game.hp)
	game.hp = 1
	game.hurt_cooldown = 0.0
	yard.rise_tick = 0.0
	_place(Vector3(41.0, 0.05, 0.2))
	Shipyard.step(game, st, TICK, "rise")
	_check(game.hp >= 1, "Rise hazard must NEVER instant-kill player (hp=%d)" % game.hp)

	# Return to calm before solving.
	for _i in 10:
		Shipyard.step(game, st, TICK, "calm")

	# 6. Solution A: Physical Cargo Counterweight Launch!
	var crate1: RigidBody3D = yard.crates[1]
	crate0.global_position = Shipyard.PAN_N + Vector3(0.0, 0.56, 0.0)
	crate0.linear_velocity = Vector3.ZERO
	crate1.global_position = Shipyard.PAN_S + Vector3(0.0, 0.56, 0.0)
	crate1.linear_velocity = Vector3.ZERO
	# Put player inside smash corridor at low HP to prove smash pushes clear with NO instant death!
	game.hp = 10
	game.hurt_cooldown = 0.0
	_place(Vector3(43.0, 0.05, 0.5))

	for _i in 35:
		Shipyard.step(game, st, TICK, "calm")
	_check(bool(st.get("shipyard_launched", false)), "Weighting both scale pans should launch Bell-Slip IV")
	_check(str(st.get("shipyard_method", "")) == "counterweight", "Method should record counterweight launch")

	# Advance launch animation through impact and settling.
	for _i in 100:
		Shipyard.step(game, st, TICK, "calm")
	await _frames(2)

	var bar: StaticBody3D = yard.barricade
	_check(bar.collision_layer == 0 and not bar.visible, "Ship impact should shatter bulkhead barricade")
	_check(game.hp >= 1, "Ship smash must never instant-kill player (hp=%d)" % game.hp)
	_check(absf(game.player.global_position.z) > 3.5, "Player caught in smash zone should be pushed clear (z=%.2f)" % game.player.global_position.z)
	_check(st.dead.has("hollow_shipyard_exec_1"), "Executioner standing in the slipway should be crushed by the launching ship")
	_check(bool(st.get("shipyard_ambush", false)), "Breaching bulkhead should trigger East Vault ambush")
	_check(game.pickups.any(func(p: Dictionary) -> bool: return str(p.id) == "hollow_shipyard_clean_flask"), "Clean counterweight launch should grant bonus flask")
	_check(Shipyard.guide(st).target.distance_to(Shipyard.SLIP_BELL_POS) < 0.5, "After breach, guide() should point to Slip-Bell")

	# 7. Walk through breached bulkhead into East Vault, claim Slip-Bell payoff, open Shortcut!
	_freeze_enemies()
	var vault_pos := await _walk(Vector3(44.0, 0.05, 0.0), Vector3(54.8, 0.05, 0.0))
	_check(vault_pos.x > 54.0, "Player should walk cleanly through breached bulkhead into East Vault (stopped at %s)" % vault_pos)

	game.hp = 35
	game.mana = 10
	_place(Shipyard.SLIP_BELL_POS + Vector3(-1.4, 0.05, 0.0))
	_check(Shipyard.interact(game, false).contains("RING THE SLIP-BELL"), "Slip-Bell shrine should show interact prompt")
	Shipyard.interact(game, true)
	_check(bool(st.shipyard_done), "Ringing Slip-Bell should set st.shipyard_done = true")
	_check(game.hp >= game.max_hp and game.mana >= game.max_mana, "Slip-Bell payoff should restore HP and mana")
	_check(Shipyard.guide(st).target.distance_to(Shipyard.ENTRY_GUIDE) < 0.5, "Completed guide() should point back to west bridge")

	# Open North Arcade Shortcut from East Vault side & walk all the way back to West Bridge!
	_place(Shipyard.SHORTCUT_LEVER_POS + Vector3(0.9, 0.05, -0.4))
	_check(Shipyard.interact(game, false).contains("UNBAR NORTH ARCADE SHORTCUT"), "Shortcut lever should prompt from vault side")
	Shipyard.interact(game, true)
	_check(bool(st.get("shipyard_shortcut", false)), "Pulling shortcut lever should set st.shipyard_shortcut = true")
	for _i in 50:
		Shipyard.step(game, st, TICK, "calm")
	var sc_gate: StaticBody3D = yard.shortcut_gate
	_check(sc_gate.collision_layer == 0 and sc_gate.position.y > 5.0, "Shortcut gate should open and rise clear")

	var s1 := await _walk(Vector3(53.0, 0.05, -12.5), Vector3(25.0, 0.05, -12.5))
	_check(s1.x < 26.0, "North Arcade shortcut should run clear back to west end (stopped at %s)" % s1)
	var s2 := await _walk(Vector3(25.0, 0.05, -12.5), Vector3(25.0, 0.05, 0.0))
	var s3 := await _walk(s2, Vector3(19.5, 0.05, 0.0))
	_check(s3.x < 20.5, "Shortcut return route should reach the west bridge cleanly (stopped at %s)" % s3)

	# =========================================================================
	# PASS 2: Solution B — Sever Both Red Tension Shackles!
	# =========================================================================
	var st2 := _mount_yard({"dead": [], "taken": [], "broken": [], "shipyard_done": false})
	await _frames(2)
	var yard2: Dictionary = game.level_root.get_meta(Shipyard.META_KEY)
	_freeze_enemies()

	var sh_n: RigidBody3D = yard2.shackles[0]
	var sh_s: RigidBody3D = yard2.shackles[1]
	_check(is_instance_valid(sh_n) and is_instance_valid(sh_s), "Both tension shackles should spawn before launch")

	# Smash North Shackle only -> heels ship, does NOT launch yet, updates guide to South Shackle.
	game._smash_pot(sh_n)
	Shipyard.step(game, st2, TICK, "calm")
	_check(not bool(st2.get("shipyard_launched", false)), "Severing only one shackle must not launch the ship yet")
	_check(not (yard2.tension_chains[0] as Node3D).visible, "North tension chain should vanish once severed")
	_check(Shipyard.guide(st2).target.distance_to(Shipyard.SHACKLE_S_POS) < 0.5, "With north shackle cut, guide() should point to south shackle")

	# Smash South Shackle -> launches violently via "shackles" method!
	game._smash_pot(sh_s)
	for _i in 100:
		Shipyard.step(game, st2, TICK, "calm")
	await _frames(2)
	_check(bool(st2.get("shipyard_launched", false)), "Severing both shackles should launch Bell-Slip IV")
	_check(str(st2.get("shipyard_method", "")) == "shackles", "Method should record shackles launch")
	_check((yard2.barricade as StaticBody3D).collision_layer == 0, "Shackle launch should smash the bulkhead barricade")
	_check(not game.pickups.any(func(p: Dictionary) -> bool: return str(p.id) == "hollow_shipyard_clean_flask"), "Violent shackle drop should not spawn clean-launch bonus flask")

	# =========================================================================
	# PASS 3: Minimal reload state (only shipyard_done = true, plus shortcut reload)
	# =========================================================================
	var st3 := _mount_yard({"dead": ["hollow_shipyard_exec_1"], "taken": [], "broken": [], "shipyard_done": true, "shipyard_shortcut": true})
	await _frames(2)
	var yard3: Dictionary = game.level_root.get_meta(Shipyard.META_KEY)
	_check((yard3.barricade as StaticBody3D).collision_layer == 0, "Reloading with shipyard_done=true should keep bulkhead breached")
	_check((yard3.shortcut_gate as StaticBody3D).collision_layer == 0, "Reloading with shipyard_shortcut=true should keep shortcut open")
	_check((yard3.ship as Node3D).position.distance_to(Shipyard.SHIP_CRASH_POS) < 0.1, "Reloading with shipyard_done=true should place ship in breached pose")
	_check(not game.enemies.any(func(e: CharacterBody3D) -> bool: return is_instance_valid(e) and str(e.get_meta("id", "")) == "hollow_shipyard_exec_1"), "Dead enemies must not respawn on reload")
	Shipyard.step(game, st3, TICK, "calm")

	# Clean shutdown.
	game.audio_3d.stop_all()
	await _frames(4)
	game.free()
	await process_frame

	if not failures.is_empty():
		for msg: String in failures:
			printerr("SHIPYARD FAIL: ", msg)
		quit(1)
		return
	print("SHIPYARD PASS: entrance, gantries, sea phases (no instant death), both puzzle solutions, ship smash, enemy crush, vault payoff, North Arcade shortcut, and reload persistence")
	quit()


func _mount_yard(state: Dictionary) -> Dictionary:
	# Standalone harness mirroring ch4_hollow's east gangplank (Rect2(16, -3, 6, 6), y = 0)
	# so Shipyard verification stays isolated from sibling districts under active work.
	if is_instance_valid(game.level_root):
		game.level_root.free()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.level_root.set_meta("chapter_id", "ch4_hollow")
	game.add_child(game.level_root)
	game.chapter_id = "ch4_hollow"
	game.level_states["ch4_hollow"] = state.duplicate(true)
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

	# Stub west hub bridge ending flush at x = 22, z = -3..3, y = 0.
	L.slab(game.level_root, "stub_west_bridge", Rect2(16.0, -3.0, 6.0, 6.0), 0.0, game.mats.stone, 0.9)

	var st: Dictionary = game._state()
	Shipyard.build(game, game.level_root, st)
	_place(Vector3(19.0, 0.05, 0.0))
	return st


func _check_no_cycles(yard: Dictionary, root_node: Node3D, g: Node, st: Dictionary) -> void:
	for k: Variant in yard.keys():
		var v: Variant = yard[k]
		_check(not is_same(v, root_node) and not is_same(v, g) and not is_same(v, st), "yard[%s] must not create a reference cycle to root/game/st" % str(k))
		if v is Array:
			for item: Variant in (v as Array):
				_check(not is_same(item, root_node) and not is_same(item, g) and not is_same(item, st), "yard[%s] element must not reference root/game/st" % str(k))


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
	for _tick in 420:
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
