extends SceneTree
## Verification suite for Chapter I ("The Sunken Court") flooded-city redesign:
## - Flooded city silhouettes, opening streetscape & solid combat/stealth cover
## - Layered traversal (Guild Aqueduct Walk: Court <-> West Cistern high route + NE overlook)
## - Alternate physical path & 2-step hydraulic puzzle (Tide-Lock Culvert: both systemic paths)
## - Interactive combat/stealth encounters (Hanging Fire-Braziers + Ossuary Signal-Bell decoy)
## - Save/reload persistence & legacy save normalization
##
## Run with isolated XDG_DATA_HOME: ./run.sh --headless --script tests/ch1_drowned_city_redesign.gd

const Game = preload("res://scripts/main.gd")
const Saves = preload("res://scripts/save_system.gd")
const Court = preload("res://scripts/chapters/chapter_1_court.gd")
const Routes = preload("res://scripts/chapters/court_routes.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")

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
	await _physics_frames(3)

	_check(game.chapter_id == "ch1_court", "Expected initial chapter ch1_court")
	_check(game.water_channels.size() >= 2 and String(game.water_channels[0].node.name) == "rushing_water_channel",
		"East Seal-Plate rushing_water_channel must remain water_channels[0]")
	_check(game.buoyant_rafts.size() == 2, "Expected exactly 2 buoyant rafts in West Cistern")

	# 1. Opening silhouettes, flooded city landmarks & solid tactical cover.
	for landmark: String in [
		"drowned_tenement_0", "viaduct_customs_booth", "viaduct_evacuee_cart",
		"gatehouse_guardroom", "cloister_cover_sw", "court_sunken_fountain",
		"court_east_sky_0", "cistern_quay_crane", "ossuary_stealth_cenotaph",
		"causeway_arch_pier", "court_aqueduct_bridge", "cistern_high_catwalk",
	]:
		var node := game.level_root.find_child(landmark, true, false) as Node3D
		_check(node != null and node.is_visible_in_tree(), "Expected visible city landmark '%s'" % landmark)

	var space := game.get_world_3d().direct_space_state
	for ray_spec: Array in [
		[Vector3(-3.0, 0.7, 43.0), Vector3(-5.0, 0.7, 43.0), "Customs booth solid cover"],
		[Vector3(-1.5, 0.6, 25.9), Vector3(-4.5, 0.6, 25.9), "Cloister sandbag cover"],
		[Vector3(-2.6, 0.6, 5.2), Vector3(2.6, 0.6, 5.2), "Court sunken fountain solid cover"],
		[Vector3(16.6, -0.2, -9.4), Vector3(19.6, -0.2, -9.4), "Ossuary stealth cenotaph solid cover"],
	]:
		var q := PhysicsRayQueryParameters3D.create(ray_spec[0], ray_spec[1], Game.LAYER_WORLD)
		_check(not space.intersect_ray(q).is_empty(), "Missing solid cover collider: %s" % ray_spec[2])

	# 2. Layered traversal: real capsule walk up East Stair -> Aqueduct Bridge -> Cistern Catwalk -> Sluice Causeway.
	var up_east := await _walk_capsule(Vector3(1.8, 0.0, 8.1), Vector3(8.3, 3.0, 8.1))
	_check(up_east.distance_to(Vector3(8.3, 3.0, 8.1)) < 0.45, "Failed climbing East Arcade Stair (reached %s)" % up_east)
	var to_bridge := await _walk_capsule(Vector3(8.3, 3.0, 8.1), Vector3(8.3, 3.0, 5.7))
	_check(to_bridge.distance_to(Vector3(8.3, 3.0, 5.7)) < 0.45, "Failed turning onto East Guild Terrace (reached %s)" % to_bridge)
	var across_bridge := await _walk_capsule(Vector3(8.3, 3.0, 5.7), Vector3(-11.2, 3.0, 5.7))
	_check(across_bridge.distance_to(Vector3(-11.2, 3.0, 5.7)) < 0.45, "Failed crossing High Aqueduct Bridge (reached %s)" % across_bridge)
	var to_cistern_landing := await _walk_capsule(Vector3(-11.2, 3.0, 5.7), Vector3(-11.2, 3.0, 8.6))
	_check(to_cistern_landing.distance_to(Vector3(-11.2, 3.0, 8.6)) < 0.45, "Failed walking Cistern Catwalk to south landing (reached %s)" % to_cistern_landing)
	var down_sluice := await _walk_capsule(Vector3(-11.2, 3.0, 8.6), Vector3(-18.8, 0.0, 8.6))
	_check(down_sluice.distance_to(Vector3(-18.8, 0.0, 8.6)) < 0.45, "Failed descending Sluice-Keep Stair to Sluice Causeway (reached %s)" % down_sluice)
	var up_sluice := await _walk_capsule(Vector3(-18.8, 0.0, 8.6), Vector3(-11.2, 3.0, 8.6))
	_check(up_sluice.distance_to(Vector3(-11.2, 3.0, 8.6)) < 0.45, "Failed ascending Sluice-Keep Stair back onto Cistern Catwalk (reached %s)" % up_sluice)

	# Shrine Overlook Spur & North-East Overlook Balcony traversal + ground clearance under bridge.
	var to_spur := await _walk_capsule(Vector3(-11.2, 3.0, 5.7), Vector3(-11.2, 3.0, -1.0))
	_check(to_spur.distance_to(Vector3(-11.2, 3.0, -1.0)) < 0.45, "Failed walking north on Cistern Catwalk (reached %s)" % to_spur)
	var on_spur := await _walk_capsule(Vector3(-11.2, 3.0, -1.0), Vector3(-15.0, 3.0, -1.0))
	_check(on_spur.distance_to(Vector3(-15.0, 3.0, -1.0)) < 0.45, "Failed stepping onto Shrine Overlook Spur (reached %s)" % on_spur)
	var ne_neck := await _walk_capsule(Vector3(8.55, 3.0, 5.2), Vector3(8.55, 3.0, 1.5))
	_check(ne_neck.distance_to(Vector3(8.55, 3.0, 1.5)) < 0.45, "Failed passing NE Balcony neck past column (reached %s)" % ne_neck)
	var ne_end := await _walk_capsule(Vector3(8.1, 3.0, 1.5), Vector3(8.1, 3.0, -10.2))
	_check(ne_end.distance_to(Vector3(8.1, 3.0, -10.2)) < 0.45, "Failed walking NE Overlook Balcony (reached %s)" % ne_end)
	var under_bridge := await _walk_capsule(Vector3(-3.8, 0.0, 8.5), Vector3(-3.8, 0.0, 2.0))
	_check(under_bridge.distance_to(Vector3(-3.8, 0.0, 2.0)) < 0.45, "Ground passage under Aqueduct Bridge blocked (reached %s)" % under_bridge)

	# 3. Alternate physical path & 2-step hydraulic puzzle (Path A: Terrace Wheel + Frost).
	var st: Dictionary = game.level_states["ch1_court"]
	_check(not bool(st.culvert_gate_open) and not bool(st.culvert_ossuary_open), "Tide-Lock Culvert should start closed")
	var blocked_in := await _walk_capsule(Vector3(8.4, 0.0, 5.4), Vector3(11.2, 0.0, 5.4))
	_check(blocked_in.x < 9.5, "Closed Storm-Culvert Gate must block Court entry (reached %s)" % blocked_in)

	game.player.global_position = Vector3(8.2, 3.0, 5.4)
	game._update_prompt()
	_check(game.labels.prompt.text.contains("SPILLWAY WHEEL"), "Expected spillway wheel prompt, got '%s'" % game.labels.prompt.text)
	game._use()
	Court.step(game, TICK)
	await _physics_frames(2)
	var cgate := game.level_root.find_child("court_culvert_gate", true, false) as StaticBody3D
	_check(bool(st.culvert_gate_open) and cgate != null and cgate.collision_layer == 0, "Turning spillway wheel should open court_culvert_gate")

	var into_culvert := await _walk_capsule(Vector3(8.4, 0.0, 5.4), Vector3(11.3, 0.0, 5.4))
	_check(into_culvert.distance_to(Vector3(11.3, 0.0, 5.4)) < 0.45, "Failed walking into open Tide-Lock Culvert (reached %s)" % into_culvert)
	var down_culvert := await _walk_capsule(Vector3(11.3, 0.0, 5.4), Vector3(14.5, -0.7, 5.4))
	_check(down_culvert.distance_to(Vector3(14.5, -0.7, 5.4)) < 0.45, "Failed walking down culvert_steps (reached %s)" % down_culvert)
	var round_culvert := await _walk_capsule(Vector3(14.6, -0.7, 5.4), Vector3(14.6, -0.7, 8.5))
	_check(round_culvert.distance_to(Vector3(14.6, -0.7, 8.5)) < 0.45, "Failed walking from culvert_steps round to the channel (reached %s)" % round_culvert)
	var blocked_oss := await _walk_capsule(Vector3(14.5, -0.7, 8.5), Vector3(17.2, -0.7, 8.5))
	_check(blocked_oss.x < 15.6, "Pressurized Ossuary Culvert Grate must block exit before Frost/Bleed (reached %s)" % blocked_oss)

	# Freeze the culvert spillway channel with Frost -> opens Ossuary Culvert Grate.
	var culvert_ch: Dictionary = game.water_channels[1]
	game._handle_frost_world_hit(culvert_ch.node, culvert_ch.pos)
	Court.step(game, TICK)
	await _physics_frames(2)
	var ograte := game.level_root.find_child("culvert_ossuary_grate", true, false) as StaticBody3D
	_check(bool(st.culvert_ossuary_open) and ograte != null and ograte.collision_layer == 0, "Freezing culvert spillway should unlatch culvert_ossuary_grate")
	var into_ossuary := await _walk_capsule(Vector3(14.5, -0.7, 8.5), Vector3(17.2, -0.7, 8.5))
	_check(into_ossuary.distance_to(Vector3(17.2, -0.7, 8.5)) < 0.45, "Failed exiting Tide-Lock Culvert into East Ossuary (reached %s)" % into_ossuary)
	var back_up_culvert := await _walk_capsule(Vector3(14.5, -0.7, 5.4), Vector3(11.3, 0.0, 5.4))
	_check(back_up_culvert.distance_to(Vector3(11.3, 0.0, 5.4)) < 0.45, "Failed climbing culvert_steps back toward Court (reached %s)" % back_up_culvert)
	# Verify indoor Tide-Lock Culvert enclosure (ceiling + zero horizontal sky leaks from interior).
	for pt: Vector3 in [Vector3(11.2, 0.0, 5.4), Vector3(11.2, 0.0, 11.0), Vector3(14.0, -0.7, 8.2)]:
		var up_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pt + Vector3.UP * 1.5, pt + Vector3.UP * 12.0, Game.LAYER_WORLD))
		_check(not up_hit.is_empty(), "Culvert interior at %s lacks ceiling collider" % pt)
		for h: float in [0.6, 1.5, 2.4]:
			var orig := pt + Vector3.UP * h
			for i in 16:
				var ang := TAU * float(i) / 16.0
				var dir := Vector3(cos(ang), 0.0, sin(ang))
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(orig, orig + dir * 180.0, Game.LAYER_WORLD))
				_check(not hit.is_empty(), "Culvert interior sky leak from %s dir %s" % [orig, dir])
	# Verify culvert cache pickups are reachable and persist in st.taken.
	game.flasks = 1
	game.mana = 20
	for pspec: Array in [["court_culvert_flask", Vector3(10.9, 0.0, 11.8)], ["court_culvert_mana", Vector3(11.6, 0.0, 11.8)]]:
		game.player.global_position = pspec[1]
		game._update_pickups(TICK)
		_check((st.taken as Array).has(pspec[0]), "Culvert pickup %s should be reachable" % pspec[0])
	_check(game.flasks == 2 and game.mana == 55, "Culvert cache should grant +1 flask and +35 mana")

	# 4. Interactive stealth & combat encounters (Ossuary Signal-Bell + Hanging Fire-Brazier).
	game.noise_events.clear()
	game.player.global_position = Vector3(16.45, -0.7, 7.0)
	game._use()
	var bell_ping := PhysicsSandbox.get_nearest_noise(game.noise_events, Routes.OSSUARY_BELL_POS, 5.0)
	_check(not bell_ping.is_empty(), "Pulling Culvert Watch-Bell Cord should emit noise at the central Ossuary signal-bell")

	# Place an Executioner beneath the west hanging fire-brazier and sever its shackle.
	game._enemy(Vector3(-3.2, 0.0, 2.2), true, "test_brazier_exec", false, "executioner")
	var exec: CharacterBody3D = game.enemies.back()
	var hp_before: int = exec.get_meta("hp")
	var shackle := _find_breakable("court_brazier_shackle_w")
	_check(shackle != null, "Expected west hanging fire-brazier shackle breakable")
	if shackle != null:
		game._smash_pot(shackle)
	Court.step(game, TICK)
	for i in 20:
		await physics_frame
		Court.step(game, TICK)
	_check((st.broken as Array).has("court_brazier_shackle_w"), "Severed brazier shackle should persist in st.broken")
	_check(not is_instance_valid(exec) or not game.enemies.has(exec) or (int(exec.get_meta("hp")) < hp_before - 100 and not exec.get_meta("has_shield")),
		"Falling fire-brazier should crush & strip shield off Executioner underneath")
	_check(game.active_fire_patches.size() > 0, "Falling fire-brazier should leave a live burning fire patch")

	# 5. Save/reload persistence & legacy save normalization.
	_check(Saves.write_save(game, false), "Quicksave should succeed")
	game._init_level_states()
	game._load_chapter("ch1_court", true, false)
	await _physics_frames(2)
	_check(not bool(game.level_states["ch1_court"].culvert_gate_open), "Fresh chapter should start with culvert closed")

	# Exercise Path B (smash jammed chock + bleed south valve) before loading Path A save.
	var chock := _find_breakable(Routes.CULVERT_CHOCK_ID)
	_check(chock != null, "Expected jammed counterweight chock breakable on fresh chapter")
	if chock != null:
		game._smash_pot(chock)
	Court.step(game, TICK)
	await _physics_frames(2)
	_check(bool(game.level_states["ch1_court"].culvert_gate_open), "Smashing jammed counterweight chock should open Storm-Culvert Gate")
	var vbar := _find_breakable(Routes.CULVERT_VALVE_BAR_ID)
	if vbar != null:
		game._smash_pot(vbar)
	game.player.global_position = Vector3(11.1, 0.0, 11.45)
	game._use()
	Court.step(game, TICK)
	_check(bool(game.level_states["ch1_court"].culvert_ossuary_open), "Turning manual bleed valve should open Ossuary Culvert Grate")

	# Now load Path A save and verify restored gates & dropped brazier.
	game._load_game()
	await _physics_frames(3)
	var rst: Dictionary = game.level_states["ch1_court"]
	_check(bool(rst.culvert_gate_open) and bool(rst.culvert_ossuary_open), "Reloaded save should preserve open Tide-Lock Culvert")
	_check(_find_breakable("court_brazier_shackle_w") == null, "Reloaded save should keep dropped brazier shackle removed")
	var rcgate := game.level_root.find_child("court_culvert_gate", true, false) as StaticBody3D
	var rograte := game.level_root.find_child("culvert_ossuary_grate", true, false) as StaticBody3D
	_check(rcgate != null and rcgate.collision_layer == 0 and rograte != null and rograte.collision_layer == 0,
		"Reloaded save should mount both culvert gates open with collision disabled")

	var legacy := Saves.normalize_level_states({"ch1_court": {"gatehouse_open": true, "has_lever": true}})
	var lst: Dictionary = legacy["ch1_court"]
	_check(bool(lst.gatehouse_open) and bool(lst.has_lever) and not bool(lst.culvert_gate_open) and not bool(lst.culvert_ossuary_open),
		"Legacy save normalization should preserve progression and default culvert flags to false")

	await _check_cistern_guard(rst)
	game.audio_3d.stop_all()
	await _physics_frames(4)
	root.remove_child(game)
	game.free()
	game = null
	await _physics_frames(2)

	if failures.is_empty():
		print("CH1 DROWNED CITY REDESIGN PASS")
		quit(0)
	else:
		printerr("CH1 DROWNED CITY REDESIGN FAIL (%d checks)\n%s" % [failures.size(), "\n".join(failures)])
		quit(1)


func _check_cistern_guard(st: Dictionary) -> void:
	# The armoured guard has the long way round. Keep a clear approach for
	# first-time players while they deal with the two faster attackers.
	var quay := Vector3(-11, 0.1, -1)
	var count := 0
	for enemy in game.enemies:
		var id: String = enemy.get_meta("id")
		if id in ["court_west_1", "court_west_2", "court_cistern_exec"]:
			count += 1
			_check(enemy.position.distance_to(quay) >= 8 and enemy.position.x < quay.x, "Cistern approach clear of " + id)
			if id == "court_cistern_exec":
				_check(enemy.position.x < -20, "Keep the shield behind the island")
	_check(count == 3, "Only the original guard before the sluice")
	game.player.position = Vector3(-24, 0.1, 10)
	st.cistern_raised = true
	var audio := game.audio_3d as TestAudio
	audio.cues.clear()
	Court._on_risen(game, st)
	_check(audio.cues.count("splash") == 2, "Both risers give audible warning at the sluice")
	for enemy in game.enemies.duplicate():
		if enemy.get_meta("id") in Court.RISEN_IDS:
			_check(enemy.get_meta("emerge_timer") >= 1.0, "Give the player time to turn")
			if enemy.get_meta("id") == Court.RISEN_IDS[0]:
				game._damage_enemy(enemy, 1000, false)

	_check(Saves.write_save(game, false), "Save during the rise")
	game._load_game()
	await _physics_frames(2)
	_check(not Court._alive(game, Court.RISEN_IDS[0]) and Court._alive(game, Court.RISEN_IDS[1]), "Restore only the living riser")


func _walk_capsule(start: Vector3, end: Vector3) -> Vector3:
	game.player.global_position = start + Vector3.UP * 0.12
	game.player.velocity = Vector3.ZERO
	for i in 18:
		await physics_frame
		_move_capsule(Vector3.ZERO)
	var flat_dir := Vector3(end.x - start.x, 0.0, end.z - start.z).normalized()
	var max_steps := ceili(start.distance_to(end) / (2.2 * TICK)) + 50
	for i in max_steps:
		await physics_frame
		var rem := Vector2(end.x - game.player.global_position.x, end.z - game.player.global_position.z)
		if rem.length() <= 0.2:
			break
		_move_capsule(flat_dir * 3.5)
	return game.player.global_position


func _move_capsule(horizontal: Vector3) -> void:
	var vertical := -0.1 if game.player.is_on_floor() else game.player.velocity.y - Game.GRAVITY * TICK
	game.player.velocity = horizontal + Vector3.UP * vertical
	game.player.move_and_slide()


func _find_breakable(id: String) -> RigidBody3D:
	for b: RigidBody3D in game.breakables:
		if is_instance_valid(b) and str(b.get_meta("id", "")) == id:
			return b
	return null


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
