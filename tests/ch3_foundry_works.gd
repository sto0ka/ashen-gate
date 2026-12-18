extends SceneTree
## Chapter III foundry works: the Charging Bridge (stair, raised bascule barrier,
## quench-driven lowering, full capsule crossing and the two-step hopper drop),
## the trip-hammer (crush, blowdown scald, cart catch, frost-seized governor,
## steam main), save/reload and legacy-save normalisation.
## Run with isolated XDG_DATA_HOME: ./run.sh --headless --script tests/ch3_foundry_works.gd

const Game = preload("res://scripts/main.gd")
const Saves = preload("res://scripts/save_system.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
const Works = preload("res://scripts/chapters/kiln_works.gd")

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
	call_deferred("_run")

func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	_mount(Registry.default_state("ch3_kiln"))
	await _frames(3)
	var st: Dictionary = game._state()
	_check(not bool(st.steam_main_shut), "steam_main_shut should default to false")

	# --- 1. The Charging Bridge stands raised; its barrier holds on the west deck.
	_check(not Works.bridge_lowered(game.level_root), "Bascule should start raised before the trough floods")
	var west_leaf := game.level_root.get_node_or_null("bascule_leaf_west") as Node3D
	_check(west_leaf != null and west_leaf.rotation.z > 1.0, "West bascule leaf should be raised")
	var up := await _walk(Vector3(-22.4, 3.02, Works.BZ), Vector3(-15.0, 6.5, Works.BZ))
	_check(up.distance_to(Vector3(-15.0, 6.5, Works.BZ)) < 0.45, "Capsule should climb the stokers' stair from the valve deck (stopped at %s)" % up)
	var blocked := await _walk(Vector3(-15.0, 6.5, Works.BZ), Vector3(-4.0, 6.5, Works.BZ))
	_check(blocked.x < -7.4 and blocked.y > 6.2, "Raised bridge barrier should stop the capsule at the hall edge (reached %s)" % blocked)
	_place(Vector3(-9.7, 6.5, -8.6))
	game._use()
	_check(game.story_flags.has("inscription_" + Works.PULPIT_TITLE.to_lower().replace(" ", "_")), "Orrun's pour log should be readable on the pulpit")

	# --- 2. Turning the valve drives the rams: the bridge lowers over five seconds.
	st.aqueduct_powered = true
	_place(game.aqueduct_valve.global_position + Vector3.UP)
	game._use()
	_check(bool(st.trough_flooded), "Valve should flood the trough")
	await _frames(30)
	_check(not Works.bridge_lowered(game.level_root), "Bridge should still be lowering half a second in")
	await _frames(int(Works.LOWER_TIME / TICK) + 10)
	_check(Works.bridge_lowered(game.level_root) and absf(west_leaf.rotation.z) < 0.001, "Bridge should be fully lowered after the rams finish")
	_check(game.story_flags.has("kiln_charging_bridge"), "Lowering should journal the Charging Bridge")
	var barrier := game.level_root.get_node_or_null("bascule_barrier_west") as StaticBody3D
	_check(barrier != null and barrier.collision_layer == 0, "Bridge barrier should open once lowered")

	# Full crossing: valve deck -> over the hall -> east landing -> hopper -> smeltery floor.
	var aco_found := false
	for e: CharacterBody3D in game.enemies.duplicate():
		aco_found = aco_found or str(e.get_meta("id", "")) == "kiln_bridge_aco"
		game._damage_enemy(e, 9999)
	_check(aco_found, "An acolyte should hold the bridge's east landing")
	await _frames(2)
	game.hp = 100
	game._fall_grace_time = 0.0
	var across := await _walk(Vector3(-15.0, 6.5, Works.BZ), Vector3(13.6, 6.5, Works.BZ))
	_check(across.distance_to(Vector3(13.6, 6.5, Works.BZ)) < 0.45, "Capsule should cross the lowered Charging Bridge to the east landing (stopped at %s)" % across)
	var hopper := await _walk(Vector3(13.6, 6.5, Works.BZ), Vector3(15.3, 3.25, Works.BZ))
	_check(absf(hopper.y - Works.HOPPER_TOP) < 0.2 and hopper.x > 14.4, "Stepping off the landing should land on the ash hopper (at %s)" % hopper)
	var floor_pos := await _walk(Vector3(15.3, 3.25, Works.BZ), Vector3(17.4, 0.0, Works.BZ))
	_check(floor_pos.y < 0.2 and floor_pos.x > 16.7, "Stepping off the hopper should reach the smeltery floor (at %s)" % floor_pos)
	_check(game.hp == 100, "Two 3.25 m hopper drops should be safe (hp %d)" % game.hp)

	# --- 3. The trip-hammer: crush, scald, cart catch.
	game._enemy(Vector3(Works.HX, 0.0, Works.HZ), false, "test_hammer_victim", false, "stalker")
	var victim: CharacterBody3D = game.enemies.back()
	victim.set_physics_process(false)
	_set_phase(Works.SLAM_AT - 0.2)
	await _frames(int(0.5 / TICK))
	_check(not is_instance_valid(victim) or not game.enemies.has(victim), "A stalker under the hammer should be crushed by the stroke")
	_check(st.dead.has("test_hammer_victim"), "Crushed enemy should be recorded dead")
	var head := game.level_root.get_node("trip_hammer_head") as StaticBody3D
	_set_phase(Works.SLAM_END + 0.1)
	await _frames(1)
	_check(head.position.y < 0.3 and head.collision_layer != 0, "A resting head with nothing under it should be solid (y %.2f)" % head.position.y)

	game.hp = 100
	game.hurt_cooldown = 0.0
	_place(Vector3(13.5, 0.0, Works.HZ))
	_set_phase(Works.SLAM_AT - 0.1)
	await _frames(int(0.4 / TICK))
	_check(game.hp < 100, "Standing in the blowdown lane should scald after the stroke (hp %d)" % game.hp)
	game.hp = 100
	game.hurt_cooldown = 0.0
	_place(Vector3(Works.HX, 0.0, Works.HZ + 0.2))
	_set_phase(Works.SLAM_AT - 0.1)
	await _frames(int(0.3 / TICK))
	_check(game.hp <= 100 - 30, "Standing under the stroke should crush hard (hp %d)" % game.hp)
	_check(absf(game.player.global_position.z - Works.HZ) > 1.2, "The crush should throw the player clear of the head")
	_check(head.collision_layer == 0, "An occupied stroke must not leave a solid head inside the player")
	game.hp = 100
	_place(Vector3(13.0, 0.0, 8.0))

	# The cart meets a lowered head and is thrown back south.
	var cart: RigidBody3D = game.ore_cart
	_set_phase(Works.SLAM_END + 0.05)
	cart.global_position = Vector3(Works.HX, 0.67, Works.HZ + 3.4)
	cart.linear_velocity = Vector3(0, 0, -7.0)
	await _frames(20)
	_check(cart.global_position.z > Works.HZ + 2.0 and cart.linear_velocity.z >= 0.0, "A lowered head should stop and throw back the cart (z %.2f vz %.2f)" % [cart.global_position.z, cart.linear_velocity.z])
	_check(not bool(st.dam_broken), "A caught cart must not break the dam")

	# --- 4. Frost on the governor seizes the stroke raised; the cart rolls under.
	var gov := game.level_root.get_node("trip_hammer_governor") as StaticBody3D
	_set_phase(0.2)
	game._handle_frost_world_hit(gov, gov.global_position)
	await _frames(int(2.6 / TICK))
	var hs := Works.hammer_state(game.level_root)
	_check(float(hs.frozen) > 8.0 and float(hs.bottom) >= Works.HEAD_UP - 0.01, "Frozen governor should hold the hammer raised (%s)" % hs)
	_check(game.labels.message.text.contains("GOVERNOR FROZEN"), "Freezing the governor should explain itself")
	cart.global_position = Vector3(Works.HX, 0.67, 4.0)
	cart.linear_velocity = Vector3(0, 0, -9.0)
	for i in 120:
		await physics_frame
		game._update_puzzles(TICK)
		if bool(st.dam_broken):
			break
	_check(bool(st.dam_broken), "With the hammer seized the cart should run under it into the slag dam")
	await _frames(int(10.5 / TICK))
	hs = Works.hammer_state(game.level_root)
	_check(is_zero_approx(float(hs.frozen)) and gov.collision_layer == Game.LAYER_TARGET, "Governor should thaw after 12 s")

	# --- 5. Shutting the steam main parks the hammer for good.
	_place(Works.STEAM_MAIN)
	game._update_prompt()
	_check(game.labels.prompt.text.contains("STEAM MAIN"), "Steam main should prompt on the outer catwalk (got '%s')" % game.labels.prompt.text)
	game._use()
	_check(bool(st.steam_main_shut), "Using the steam main should shut it")
	await _frames(int(Works.CYCLE / TICK) + 10)
	hs = Works.hammer_state(game.level_root)
	_check(float(hs.bottom) >= Works.HEAD_UP - 0.01 and not bool(hs.solid), "A shut steam main parks the head raised (%s)" % hs)
	game.hp = 100
	game.hurt_cooldown = 0.0
	_place(Vector3(13.5, 0.0, Works.HZ))
	await _frames(int(Works.CYCLE * 1.5 / TICK))
	_check(game.hp == 100, "No blowdown once the steam main is shut (hp %d)" % game.hp)

	# --- 6. Save / reload, then a legacy save without the new keys.
	_place(Vector3(13.0, 0.0, 8.0))
	_check(Saves.write_save(game, false), "Quicksave should succeed")
	game._init_level_states()
	game._load_chapter("ch3_kiln", true, false)
	await _frames(3)
	_check(not bool(game._state().steam_main_shut) and not Works.bridge_lowered(game.level_root), "Fresh chapter should reset before loading the save")
	game._load_game()
	await _frames(3)
	st = game._state()
	_check(bool(st.steam_main_shut) and bool(st.trough_flooded) and bool(st.dam_broken), "Reload should keep the works progress")
	_check(Works.bridge_lowered(game.level_root), "Reloaded bridge should be built lowered")
	await _frames(int(Works.CYCLE / TICK))
	hs = Works.hammer_state(game.level_root)
	_check(float(hs.bottom) >= Works.HEAD_UP - 0.01, "Reloaded hammer should stay parked")
	var legacy := Saves.normalize_level_states({"ch3_kiln": {"trough_flooded": true, "dam_broken": true, "key_forged": true}})
	var leg: Dictionary = legacy["ch3_kiln"]
	_check(bool(leg.trough_flooded) and bool(leg.dam_broken) and bool(leg.key_forged) and not bool(leg.steam_main_shut),
		"Legacy saves keep progression and default the steam main open")
	game.level_states["ch3_kiln"] = leg
	game._load_chapter("ch3_kiln", true, false)
	await _frames(3)
	_check(Works.bridge_lowered(game.level_root) and _has_pickup("kiln_ashen_key"), "Legacy flooded save loads with the bridge down and the key waiting")

	game.audio_3d.stop_all()
	await _frames(4)
	root.remove_child(game)
	game.free()
	game = null
	await _frames(2)
	if failures.is_empty():
		print("CH3 FOUNDRY WORKS PASS")
		quit(0)
	else:
		printerr("CH3 FOUNDRY WORKS FAIL (%d checks)\n%s" % [failures.size(), "\n".join(failures)])
		quit(1)

func _mount(st: Dictionary) -> void:
	game.has_ashen_key = false
	game.level_states["ch3_kiln"] = st
	game._load_chapter("ch3_kiln", true, false)

func _set_phase(t: float) -> void:
	var works: Dictionary = game.level_root.get_meta("kiln_works")
	works.t = t
	works.slammed = false
	works.scalded = false
	works.head_clear = true

func _has_pickup(id: String) -> bool:
	for item: Dictionary in game.pickups:
		if str(item.get("id", "")) == id and is_instance_valid(item.get("node")):
			return true
	return false

func _place(pos: Vector3) -> void:
	game.player.global_position = pos + Vector3.UP * 0.05
	game.player.velocity = Vector3.ZERO

func _walk(start: Vector3, end: Vector3) -> Vector3:
	game.player.global_position = start + Vector3.UP * 0.12
	game.player.velocity = Vector3.ZERO
	for i in 18:
		await physics_frame
		_move(Vector3.ZERO)
	var flat := Vector3(end.x - start.x, 0.0, end.z - start.z).normalized()
	var steps := ceili(Vector2(end.x - start.x, end.z - start.z).length() / (2.5 * TICK)) + 90
	for i in steps:
		await physics_frame
		var rem := Vector2(end.x - game.player.global_position.x, end.z - game.player.global_position.z)
		if rem.length() <= 0.18:
			break
		_move(flat * 3.5)
	for i in 40:
		await physics_frame
		_move(Vector3.ZERO)
		if game.player.is_on_floor():
			break
	return game.player.global_position

func _move(horizontal: Vector3) -> void:
	var vertical := -0.1 if game.player.is_on_floor() else game.player.velocity.y - Game.GRAVITY * TICK
	game.player.velocity = horizontal + Vector3.UP * vertical
	var was_airborne := not game.player.is_on_floor()
	var falling := game.player.velocity.y
	game.player.move_and_slide()
	# Real landing damage path, so the hopper drops are proven safe.
	if was_airborne and game.player.is_on_floor() and falling < -3.0:
		game._play_landing(absf(falling))

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
