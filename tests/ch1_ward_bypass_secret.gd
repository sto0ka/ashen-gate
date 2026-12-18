extends SceneTree
## Regression test for the Chapter I optional Ward-Smith's Inspection Vault secret
## (East Ossuary <-> Court of Seals physical bypass, environmental storytelling,
## supply rewards, unpickable Guild bolt, and save/reload compatibility).
## Run with isolated XDG_DATA_HOME: ./run.sh --headless --script tests/ch1_ward_bypass_secret.gd

const Game = preload("res://scripts/main.gd")
const Saves = preload("res://scripts/save_system.gd")
const Court = preload("res://scripts/chapters/chapter_1_court.gd")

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
	var st: Dictionary = game.level_states["ch1_court"]
	_check(not bool(st.get("ward_vault_open", false)) and not bool(st.get("ward_vault_bolt_unpicked", false)),
		"Ward vault should start closed and locked")
	_check(not bool(st.gate_open) and not bool(st.has_lever) and not bool(st.cistern_raised),
		"Main Chapter I progression flags should be untouched")

	# 1. Basin-side check: sealed masonry slab blocks entry and bolt cannot be unpicked through the wall.
	var slab := game.level_root.get_node_or_null("ward_vault_slab") as StaticBody3D
	_check(slab != null and slab.collision_layer == Game.LAYER_WORLD, "ward_vault_slab should exist and be solid initially")
	if slab != null:
		_check(str(slab.get_meta("interact_hint", "")).contains("BOLTED FROM THE EAST VAULT"),
			"Closed slab should hint that it is bolted from the east vault")
	_place_and_look(Vector3(8.2, 0.0, -15.6), Vector3(10.85, 0.75, -14.15))
	await _physics_frames(2)
	_check(game._find_unpick_lock() == null, "Must not unpick ward_vault_bolt through the sealed Basin wall")
	_check(not game.seen_echoes.has("echo_ward_smith_vault"), "Vault echo must not trigger from the Basin side")
	var blocked_reach := await _walk_capsule(Vector3(8.3, 0.0, -15.6), Vector3(11.4, 0.0, -15.6))
	_check(blocked_reach.x < 9.5, "Closed ward_vault_slab should physically block entry from the Court of Seals (reached %s)" % blocked_reach)

	# 2. Ossuary-side discovery: mortared pine shutter between the north niches.
	var shutter := _find_breakable("court_secret_bar_ward_vault")
	_check(shutter != null and bool(shutter.get_meta("secret", false)), "Secret shutter court_secret_bar_ward_vault should exist")
	if shutter != null:
		game._smash_pot(shutter)
	await _physics_frames(2)
	_check((st.broken as Array).has("court_secret_bar_ward_vault"), "Smashing shutter should persist in st.broken")
	_check(_find_breakable("court_secret_bar_ward_vault") == null, "Smashed shutter should be removed from breakables")
	_check(_find_pickup("loot_court_secret_bar_ward_vault") != null, "Smashing secret shutter should drop a flask loot pickup")

	# 3. Capsule walk from East Ossuary through the breached doorway, up the stairs, and back down.
	var up_pos := await _walk_capsule(Vector3(16.8, -0.7, -12.6), Vector3(11.8, 0.0, -12.6))
	_check(up_pos.distance_to(Vector3(11.8, 0.0, -12.6)) < 0.45,
		"Player should smoothly walk from Ossuary up ward_vault_steps into vault (stopped at %s)" % up_pos)
	var down_pos := await _walk_capsule(Vector3(11.8, 0.0, -12.6), Vector3(16.8, -0.7, -12.6))
	_check(down_pos.distance_to(Vector3(16.8, -0.7, -12.6)) < 0.45,
		"Player should smoothly walk back down ward_vault_steps into Ossuary (stopped at %s)" % down_pos)

	# 4. Environmental storytelling & rewards inside the vault.
	var cask := _find_breakable("court_cask_ward_vault")
	_check(cask != null and bool(cask.get_meta("explosive_cask", false)), "Tactical explosive cask should exist in vault")
	game.player.global_position = Vector3(13.5, 0.0, -8.8)
	await _physics_frames(2)
	game._use()
	var log_flag := "inscription_" + Court.WARD_VAULT_LOG_TITLE.to_lower().replace(" ", "_")
	_check(game.story_flags.has(log_flag), "Reading Ward-Smith's Bypass Log should record story flag %s" % log_flag)

	# Trigger Ware's echo inside the vault.
	game.player.global_position = Vector3(12.1, 0.0, -9.2)
	for i in 4:
		await physics_frame
	_check(game.seen_echoes.has("echo_ward_smith_vault"), "Ware's echo should trigger inside the Ward-Smith's vault")

	# Collect flask, green mana, and blue mana rewards.
	game.flasks = 1
	game.mana = 20
	game.green_mana = 15
	for item_spec: Array in [
		["court_ward_vault_flask", Vector3(13.5, 0.0, -9.8)],
		["court_ward_vault_green", Vector3(13.5, 0.0, -7.8)],
		["court_ward_vault_mana", Vector3(11.8, 0.0, -7.8)],
		["loot_court_secret_bar_ward_vault", Vector3(15.8, -0.7, -12.6)],
	]:
		var item_id: String = item_spec[0]
		var stand: Vector3 = item_spec[1]
		game.player.global_position = stand
		game._update_pickups(TICK)
		_check((st.taken as Array).has(item_id), "Pickup %s should be reachable and collected from %s" % [item_id, stand])
	_check(game.flasks == 3, "Expected flasks to increase from 1 to 3 (got %d)" % game.flasks)
	_check(game.green_mana == 45, "Expected green_mana to increase from 15 to 45 (got %d)" % game.green_mana)
	_check(game.mana == 55, "Expected mana to increase from 20 to 55 (got %d)" % game.mana)

	# 5. Unpick Master Caelen's bypass bolt from inside the vault -> opens Court of Seals shortcut.
	_place_and_look(Vector3(12.0, 0.0, -14.15), Vector3(10.85, 0.75, -14.15))
	await _physics_frames(2)
	var lock_node := game._find_unpick_lock()
	_check(lock_node != null and str(lock_node.get_meta("lock_id", "")) == "ward_vault_bolt",
		"Looking at ward_vault_bolt inside the vault should find lock_id 'ward_vault_bolt'")
	game.unpick_held = true
	for i in 70:
		await physics_frame
		game._step_unpick(TICK)
	game.unpick_held = false
	Court.step(game, TICK)
	await _physics_frames(3)
	_check(bool(st.ward_vault_bolt_unpicked) and bool(st.ward_vault_open),
		"Unpicking ward_vault_bolt should set ward_vault_bolt_unpicked and ward_vault_open")
	_check(slab != null and slab.collision_layer == 0, "Unbolted ward_vault_slab should disable collision")
	var padlock := game.level_root.find_child("ward_vault_padlock", true, false) as Node3D
	_check(padlock != null and not padlock.visible, "ward_vault_padlock should hide once unpicked")

	# Full two-way shortcut traversal: Vault -> Court of Seals -> Vault -> East Ossuary.
	var to_basin := await _walk_capsule(Vector3(11.6, 0.0, -15.6), Vector3(8.0, 0.0, -15.6))
	_check(to_basin.distance_to(Vector3(8.0, 0.0, -15.6)) < 0.45,
		"Player should walk straight out of the unbolted shortcut into the Court of Seals (stopped at %s)" % to_basin)
	var back_to_vault := await _walk_capsule(Vector3(8.0, 0.0, -15.6), Vector3(11.8, 0.0, -15.6))
	_check(back_to_vault.distance_to(Vector3(11.8, 0.0, -15.6)) < 0.45,
		"Player should walk back from the Court of Seals into the vault (stopped at %s)" % back_to_vault)

	# 6. Save & reload persistence + legacy save normalization.
	game.player.global_position = Vector3(8.0, 0.0, -15.6)
	var saved := Saves.write_save(game, false)
	_check(saved, "Quicksave should succeed")
	game._init_level_states()
	game._load_chapter("ch1_court", true, false)
	await _physics_frames(2)
	_check(not bool(game.level_states["ch1_court"].ward_vault_open), "Fresh reload should start closed before loading save")
	_check(not Saves.read_save(false).is_empty(), "Saved quicksave file should read back cleanly")
	game._load_game()
	await _physics_frames(3)
	var reloaded_st: Dictionary = game.level_states["ch1_court"]
	_check(bool(reloaded_st.ward_vault_open) and bool(reloaded_st.ward_vault_bolt_unpicked),
		"Reloaded save should keep ward_vault_open and ward_vault_bolt_unpicked true")
	_check((reloaded_st.broken as Array).has("court_secret_bar_ward_vault") and _find_breakable("court_secret_bar_ward_vault") == null,
		"Reloaded save should keep the Ossuary shutter broken")
	_check(_find_pickup("court_ward_vault_flask") == null and _find_pickup("court_ward_vault_green") == null and _find_pickup("court_ward_vault_mana") == null,
		"Reloaded save should not respawn collected vault rewards")
	var reloaded_slab := game.level_root.get_node_or_null("ward_vault_slab") as StaticBody3D
	_check(reloaded_slab != null and reloaded_slab.collision_layer == 0 and reloaded_slab.position.y >= 4.5,
		"Reloaded save should build ward_vault_slab already open")

	# Legacy save missing new fields normalizes cleanly without touching existing progression.
	var legacy := Saves.normalize_level_states({"ch1_court": {"gatehouse_open": true, "has_lever": true}})
	var leg_st: Dictionary = legacy["ch1_court"]
	_check(bool(leg_st.gatehouse_open) and bool(leg_st.has_lever) and not bool(leg_st.ward_vault_open) and not bool(leg_st.ward_vault_bolt_unpicked),
		"Legacy ch1_court save should preserve progression and default ward vault keys to false")

	game.audio_3d.stop_all()
	await _physics_frames(4)
	root.remove_child(game)
	game.free()
	game = null
	await _physics_frames(2)

	if failures.is_empty():
		print("CH1 WARD BYPASS SECRET PASS")
		quit(0)
	else:
		printerr("CH1 WARD BYPASS SECRET FAIL (%d checks)\n%s" % [failures.size(), "\n".join(failures)])
		quit(1)

func _place_and_look(pos: Vector3, target: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO
	game.head.position = Vector3(0, 1.55, 0)
	game.camera.position = Vector3.ZERO
	game.camera.rotation = Vector3.ZERO
	var eye := pos + Vector3.UP * 1.55
	var dir := (target - eye).normalized()
	game.player.rotation.y = atan2(-dir.x, -dir.z)
	game.pitch = asin(clampf(dir.y, -0.95, 0.95))
	game.head.rotation.x = game.pitch

func _walk_capsule(start: Vector3, end: Vector3) -> Vector3:
	game.player.global_position = start + Vector3.UP * 0.12
	game.player.velocity = Vector3.ZERO
	for i in 18:
		await physics_frame
		_move_capsule(Vector3.ZERO)
	var flat_dir := Vector3(end.x - start.x, 0.0, end.z - start.z).normalized()
	var max_steps := ceili(start.distance_to(end) / (2.5 * TICK)) + 45
	for i in max_steps:
		await physics_frame
		var rem := Vector2(end.x - game.player.global_position.x, end.z - game.player.global_position.z)
		if rem.length() <= 0.18:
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

func _find_pickup(id: String) -> Variant:
	for item: Dictionary in game.pickups:
		if str(item.get("id", "")) == id and is_instance_valid(item.get("node")):
			return item
	return null

func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
