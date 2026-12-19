extends SceneTree
## Standalone verification for Chapter V Orchard of Voices signature echo system
## and hub encounter (scripts/chapters/orchard_echo.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=/tmp/orchard_echo_xdg .tools/Godot_v4.7.2-stable_linux.x86_64 \
##       --headless --path . --script tests/orchard_echo.gd

const AI = preload("res://scripts/enemy_ai.gd")
const Echo = preload("res://scripts/chapters/orchard_echo.gd")
const L = preload("res://scripts/level_builder.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")
const Smoke = preload("res://tests/smoke.gd")

const DT := 1.0 / 60.0

var game
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("ORCHARD ECHO TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _build_courtyard(root: Node3D) -> CharacterBody3D:
	var m: Dictionary = game.mats
	# Central courtyard x,z +-14 floor y=0 + south approach z > 14 + separate west wing.
	L.slab(root, "courtyard", Rect2(-14.0, -14.0, 28.0, 28.0), 0.0, m.floor)
	L.slab(root, "approach", Rect2(-8.0, 14.0, 16.0, 24.0), 0.0, m.stone)
	L.slab(root, "west_path", Rect2(-18.0, -3.0, 4.0, 6.0), 0.0, m.floor)
	L.slab(root, "west_wing", Rect2(-34.0, -10.0, 16.0, 20.0), 0.0, m.stone)
	# Parent's 4 courtyard trees (r = 0.8 at x +-8, z +-8) with solid trunk collision
	# and static overhead canopy lights (matching chapter_5_orchard.gd).
	for sx in [-8.0, 8.0]:
		for sz in [-8.0, 8.0]:
			L.cylinder(root, "tree_trunk_%d_%d" % [int(sx), int(sz)], Vector3(sx, 2.5, sz), 0.8, 5.0, m.timber, true, 12)
			game._light(Vector3(sx, 3.2, sz), Color("ffc678"), 4.0, 10.0)
	# Unrelated wing enemy to verify Echo never touches wing enemies.
	game._enemy(Vector3(-26.0, 0.05, 0.0), false, "orchard_wing_sentinel", false, "shrieker")
	var wing_enemy: CharacterBody3D = game.enemies.back()
	wing_enemy.set_meta("wing_tag", "hospital")
	return wing_enemy


func _reset_hub(st: Dictionary) -> Dictionary:
	for e in game.enemies.duplicate():
		if is_instance_valid(e):
			e.free()
	game.enemies.clear()
	game.npc_nodes.clear()
	game.bosses.clear()
	game.pickups.clear()
	game.noise_events.clear()
	game.torches.clear()
	game.active_fire_patches.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	var level := Node3D.new()
	level.name = "OrchardEchoTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = "ch5_orchard"
	level.set_meta("chapter_id", "ch5_orchard")
	game.level_states["ch5_orchard"] = st
	var wing_enemy := _build_courtyard(level)
	Echo.build(game, level, st)
	return {"root": level, "wing_enemy": wing_enemy}


func _tick(st: Dictionary, phase: String, frames: int, run_ai: bool = true) -> void:
	for _i in frames:
		await physics_frame
		game.elapsed += DT
		if run_ai:
			AI.update_all(game, DT)
		Echo.step(game, st, DT, phase)
		PhysicsSandbox.tick_noises(game.noise_events, DT)


func _clear_of_center_paths(pos: Vector3) -> bool:
	return absf(pos.x) >= 3.0 and absf(pos.z) >= 3.0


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
	game.green_mana = game.max_mana

	# -------------------------------------------------------------------------
	# 1. Build, Spatial Clearance, Tree Devices & Hub Hunters (Wing Untouched)
	# -------------------------------------------------------------------------
	var st: Dictionary = {"dead": [], "taken": [], "broken": []}
	var env := _reset_hub(st)
	var level: Node3D = env.root
	var wing_enemy: CharacterBody3D = env.wing_enemy
	await physics_frame

	_check(level.has_meta(Echo.META_KEY), "Orchard echo runtime metadata missing on level_root")
	var rt: Dictionary = level.get_meta(Echo.META_KEY)
	_check(rt.trees.size() == 4, "Expected 4 echo trees, got %d" % rt.trees.size())
	_check(rt.hunters.size() >= 2 and rt.hunters.size() <= 3, "Expected 2-3 hub sound hunters, got %d" % rt.hunters.size())

	for tid: String in rt.tree_order:
		var tree: Dictionary = rt.trees[tid]
		var dpos: Vector3 = tree.device_pos
		var tpos: Vector3 = tree.pos
		_check(absf(tpos.x) == 8.0 and absf(tpos.z) == 8.0, "Tree %s not at x+-8 z+-8" % tid)
		_check(Vector2(dpos.x - tpos.x, dpos.z - tpos.z).length() > 0.85, "Tree %s device overlaps r=0.8 trunk" % tid)
		_check(absf(dpos.x) < 14.0 and absf(dpos.z) < 14.0, "Tree %s device outside courtyard" % tid)
		_check(_clear_of_center_paths(dpos), "Tree %s device intrudes on center cross paths: %s" % [tid, str(dpos)])

	_check(absf(Echo.CACHE_POS.x) < 14.0 and absf(Echo.CACHE_POS.z) < 14.0, "Cache outside courtyard")
	_check(_clear_of_center_paths(Echo.CACHE_POS), "Cache intrudes on center cross paths")

	for h in rt.hunters:
		var enemy := h as CharacterBody3D
		_check(is_instance_valid(enemy), "Spawned hub hunter invalid")
		_check(str(enemy.get_meta("kind", "")) == "stalker", "Hub hunter should reuse stalker kind")
		_check(absf(enemy.global_position.x) < 14.0 and absf(enemy.global_position.z) < 14.0, "Hunter spawned outside hub")
		_check(enemy.global_position.z < 14.0, "Hunter spawned on approach z>14")
	_check(not rt.hunters.has(wing_enemy) and not wing_enemy.has_meta("orchard_hub_hunter"), "Wing enemy was touched by OrchardEcho")

	# -------------------------------------------------------------------------
	# 2. Autonomous Hub Roaming (Player Parked on Approach z > 14)
	# -------------------------------------------------------------------------
	game.player.global_position = Vector3(0.0, 0.1, 30.0)
	game.player.velocity = Vector3.ZERO
	var hunter_starts := {}
	for h in rt.hunters:
		hunter_starts[h.get_instance_id()] = h.global_position
	var wing_start := wing_enemy.global_position

	await _tick(st, "calm", 180, true)

	var moved_hunters := 0
	var stayed_in_hub := true
	for h in rt.hunters:
		if h.global_position.distance_to(hunter_starts[h.get_instance_id()]) > 1.2:
			moved_hunters += 1
		if absf(h.global_position.x) > 14.2 or h.global_position.z > 14.0:
			stayed_in_hub = false
	_check(moved_hunters >= 2, "Expected roaming hub hunters to patrol autonomously, moved=%d" % moved_hunters)
	_check(stayed_in_hub, "Hub hunter wandered outside courtyard or onto approach z>14")
	_check(wing_enemy.global_position.distance_to(wing_start) < 0.5 and str(wing_enemy.get_meta("wing_tag", "")) == "hospital", "Wing enemy disturbed during hub step")
	for tid: String in rt.tree_order:
		_check(not bool(rt.trees[tid].mem_light), "Static overhead canopy light falsely triggered mem_light on tree %s" % tid)

	# -------------------------------------------------------------------------
	# 3. Loud Sound Capture -> Warning Telegraph -> Chorus Decoy Lures Hunter
	# -------------------------------------------------------------------------
	var nw: Dictionary = rt.trees["nw"]
	# Quiet sound should NOT be captured.
	PhysicsSandbox.emit_noise(game.noise_events, Vector3(-6.8, 0.1, -6.8), 6.0, 0.5)
	await _tick(st, "calm", 10, false)
	_check(not bool(nw.mem_sound), "Quiet sound (strength 0.5) should not imprint sound memory")

	# Loud player sound (e.g. Repulse/crash) near NW tree MUST be captured.
	PhysicsSandbox.emit_noise(game.noise_events, Vector3(-6.5, 0.1, -6.5), 20.0, 2.0)
	await _tick(st, "calm", 8, false)
	_check(bool(nw.mem_sound), "Loud player sound near NW tree was not captured")
	_check(bool(st.get("echo_learned_capture", false)), "echo_learned_capture flag not persisted in st")
	_check(game.story_flags.has("orchard_echo_capture"), "orchard_echo_capture discovery not recorded")

	# Clear the original player noise and wait for warning phase.
	game.noise_events.clear()
	await _tick(st, "warning", 30, false)
	_check(nw.ring.visible, "Warning telegraph ring should be visible on charged NW tree")
	_check(str(nw.sign.text).contains("WAKING"), "Warning sign should indicate WAKING, got: %s" % str(nw.sign.text))
	_check(nw.light.light_energy > 2.0, "Warning light energy did not rise")

	# Place hub hunter NW across the courtyard and transition into Chorus.
	var hunter_nw: CharacterBody3D = rt.hunters[0]
	hunter_nw.global_position = Vector3(2.0, 0.05, -2.0)
	hunter_nw.velocity = Vector3.ZERO
	hunter_nw.set_meta("search_time", 0.0)
	hunter_nw.set_meta("sound_route", [])
	hunter_nw.set_meta("last_event", {})
	var dist_before := Vector2(hunter_nw.global_position.x - nw.device_pos.x, hunter_nw.global_position.z - nw.device_pos.z).length()

	var replays_before := int(rt.replays_emitted)
	await _tick(st, "chorus", 130, true)
	var dist_after := Vector2(hunter_nw.global_position.x - nw.device_pos.x, hunter_nw.global_position.z - nw.device_pos.z).length()

	_check(int(rt.replays_emitted) > replays_before, "Chorus did not emit decoy replay noise")
	_check(nw.beam.visible and nw.ring.visible, "Chorus replay visual beam/ring telegraph not visible")
	_check(dist_after < dist_before - 2.5, "Hub sound hunter was not drawn toward replayed NW decoy (before=%.2f after=%.2f)" % [dist_before, dist_after])
	_check(int(st.get("echo_lure_count", 0)) >= 1, "Successful chorus hunter lure was not registered in st.echo_lure_count")
	_check(st.get("echo_lured_trees", []).has("nw"), "NW tree was not recorded in st.echo_lured_trees")

	# Returning to calm consumes replayed memory and does NOT recapture its own echo.
	await _tick(st, "calm", 15, false)
	_check(not bool(nw.mem_sound) and not bool(nw.active_replay), "Replayed memory did not clear after chorus ended")
	_check(not nw.beam.visible, "Chorus beam stayed visible in calm")

	# -------------------------------------------------------------------------
	# 4. Deliberate Priming with [E] + Light Memory -> Harmonic Unseals Cache (0 Kills!)
	# -------------------------------------------------------------------------
	var sw: Dictionary = rt.trees["sw"]
	game.noise_events.clear()
	game.player.global_position = sw.device_pos + Vector3(0.9, 0.05, 0.0)
	await physics_frame
	var prime_prompt := Echo.interact(game, false)
	_check(prime_prompt.contains("PRIME") and prime_prompt.contains("SOUTH-WEST"), "Expected prime prompt near SW tree, got: '%s'" % prime_prompt)
	Echo.interact(game, true)
	_check(bool(sw.primed) and bool(sw.mem_sound), "Pressing E did not prime SW tree")
	_check(bool(st.get("echo_primed_ever", false)), "echo_primed_ever not recorded in st")
	_check(game.noise_events.is_empty(), "Priming tree emitted loud noise (should stay stealthy until chorus)")
	_check(Echo.interact(game, false).contains("PRIMED"), "Already-primed prompt did not report PRIMED")

	# Imprint light memory on SW tree using a bright dynamic light source.
	var lantern := OmniLight3D.new()
	lantern.name = "player_test_lantern"
	lantern.position = sw.pos + Vector3(2.2, 1.4, -1.8)
	lantern.light_color = Color("ffaa44")
	lantern.light_energy = 4.5
	lantern.omni_range = 8.0
	level.add_child(lantern)
	game.torches.append(lantern)
	await _tick(st, "calm", 10, false)
	_check(bool(sw.mem_light), "SW tree did not capture nearby bright light memory")
	_check(bool(st.get("echo_learned_light", false)), "echo_learned_light not persisted in st")
	_check(game.story_flags.has("orchard_echo_light"), "orchard_echo_light discovery not recorded")
	_check(str(sw.sign.text).contains("HARMONIC"), "Sound + Light tree did not show HARMONIC READY telegraph")

	# Turn off external lantern so the chorus flare comes purely from SW tree's stored memory.
	lantern.visible = false
	game.player.global_position = Vector3(0.0, 0.1, 30.0)
	var hunter_se: CharacterBody3D = rt.hunters[rt.hunters.size() - 1]
	hunter_se.global_position = Vector3(-1.5, 0.05, 4.5)
	hunter_se.velocity = Vector3.ZERO
	hunter_se.set_meta("search_time", 0.0)
	hunter_se.set_meta("sound_route", [])
	hunter_se.set_meta("last_event", {})

	await _tick(st, "warning", 20, false)
	await _tick(st, "chorus", 130, true)

	_check(sw.light.light_energy > 4.0, "Harmonic light memory did not flare brightly during chorus")
	_check(bool(st.get("echo_cache_opened", false)), "Clever decoy play did not unseal the Listener's Cache")
	_check(st.dead.is_empty() and rt.hunters.size() == 3, "Opening cache should require zero kills (dead=%s alive=%d)" % [str(st.dead), rt.hunters.size()])
	_check(game.story_flags.has("orchard_echo_cache"), "orchard_echo_cache discovery not recorded")
	_check(not rt.cache.lid.visible, "Listener's Cache lid stayed shut after unsealing")
	_check(game.pickups.any(func(p): return p.id == "orchard_echo_cache_flask"), "Cache flask reward not spawned")
	_check(game.pickups.any(func(p): return p.id == "orchard_echo_cache_mana"), "Cache blue mana reward not spawned")
	_check(game.pickups.any(func(p): return p.id == "orchard_echo_cache_green"), "Cache green mana reward not spawned")

	# Claim the Echo-Tuner's Draught blessing at the unsealed cache.
	game.hp = 60
	game.mana = 30
	game.green_mana = 20
	game.player.global_position = Echo.CACHE_POS + Vector3(-1.2, 0.05, 1.0)
	await physics_frame
	var cache_prompt := Echo.interact(game, false)
	_check(cache_prompt.contains("DRAUGHT"), "Expected cache reward claim prompt, got: '%s'" % cache_prompt)
	Echo.interact(game, true)
	_check(bool(st.get("echo_cache_claimed", false)), "echo_cache_claimed not set after claiming blessing")
	_check(game.hp > 60 and game.mana > 30 and game.green_mana > 20, "Cache blessing did not restore vitality/mana")

	# -------------------------------------------------------------------------
	# 5. State Prefix Discipline & JSON Save/Reload Persistence
	# -------------------------------------------------------------------------
	# Return to calm, prime NE tree, then round-trip st through JSON & rebuild.
	await _tick(st, "calm", 10, false)
	var ne: Dictionary = rt.trees["ne"]
	game.player.global_position = ne.device_pos + Vector3(-0.8, 0.05, 0.6)
	await physics_frame
	Echo.interact(game, true)
	_check(bool(ne.primed), "NE tree should be primed before reload")

	for k in st.keys():
		var ks := str(k)
		if ks not in ["dead", "taken", "broken"]:
			_check(ks.begins_with("echo_"), "Non-echo_ key written into st: '%s'" % ks)

	var json_str := JSON.stringify(st)
	var parsed: Variant = JSON.parse_string(json_str)
	_check(parsed is Dictionary, "st with echo_ keys failed JSON round-trip")
	var reloaded_st: Dictionary = parsed
	var reloaded_env := _reset_hub(reloaded_st)
	var reloaded_rt: Dictionary = reloaded_env.root.get_meta(Echo.META_KEY)
	await physics_frame
	_check(bool(reloaded_st.get("echo_cache_opened", false)) and not reloaded_rt.cache.lid.visible, "Opened cache state did not persist across reload")
	_check(bool(reloaded_st.get("echo_cache_claimed", false)) and not reloaded_rt.cache.core.visible, "Claimed cache state did not persist across reload")
	_check(bool(reloaded_rt.trees["ne"].primed), "Primed NE tree memory did not persist across reload")

	# -------------------------------------------------------------------------
	# 6. Choir Chord Fallback (3 Primed Trees Open Cache With All Hunters Dead)
	# -------------------------------------------------------------------------
	var empty_hub_st: Dictionary = {
		"dead": ["orchard_hub_hunter_nw", "orchard_hub_hunter_ne", "orchard_hub_hunter_se"],
		"taken": [],
		"broken": [],
	}
	var env2 := _reset_hub(empty_hub_st)
	var rt2: Dictionary = env2.root.get_meta(Echo.META_KEY)
	await physics_frame
	_check(rt2.hunters.is_empty(), "Dead hub hunters should not respawn")
	for tid: String in ["nw", "ne", "sw"]:
		var tr: Dictionary = rt2.trees[tid]
		game.player.global_position = tr.device_pos + Vector3(0.5, 0.05, 0.5)
		Echo.interact(game, true)
	await _tick(empty_hub_st, "warning", 10, false)
	await _tick(empty_hub_st, "chorus", 15, false)
	_check(bool(empty_hub_st.get("echo_cache_opened", false)), "3-tree harmonic chorus chord did not open Listener's Cache when hub hunters were dead")

	# Clean shutdown.
	game.audio_3d.stop_all()
	for _i in 6:
		await process_frame
	game.free()
	for _i in 3:
		await process_frame

	if not failures.is_empty():
		printerr("ORCHARD ECHO FAILURES (%d): %s" % [failures.size(), str(failures)])
		quit(1)
		return
	print("PASS: Orchard Echo — 4-tree noise/light memory, E-priming, visible telegraphs, chorus decoys luring native stalkers, zero-kill cache reward, reload persistence, clearances & wing isolation")
	quit()
