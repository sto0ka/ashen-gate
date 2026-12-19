extends SceneTree

## Standalone headless verification for Chapter VI — The Register (Receiving Floor).
## Run with isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/register_floor.gd

const L = preload("res://scripts/level_builder.gd")
const RegisterFloor = preload("res://scripts/chapters/register_floor.gd")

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
		printerr("REGISTER FLOOR TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)

	# =========================================================================
	# PASS 1: Fresh build with empty state {}, geometry, openings, clear center
	#         axis, ramps/crossover, noncollision vista outside bounds, supplies
	# =========================================================================
	var st := _mount({})
	await _frames(2)

	_check(game.chapter_id == "ch6_register", "chapter_id should be ch6_register")
	_check(game.level_root.has_meta(RegisterFloor.META), "Runtime refs should live in level_root metadata")
	_check(game.checkpoint_triggers.is_empty(), "Parent owns checkpoints; register_floor must not add checkpoints")
	var data: Dictionary = game.level_root.get_meta(RegisterFloor.META)
	_check_no_cycles(data, game.level_root, game, st)

	# 1. Noncollision industrial hell vista strictly outside playable bounds x -24..82 z -86..60.
	_audit_vista()

	# 2. All three openings (south, east, north) clear & walkable with no progression gates.
	for x_off: float in [-2.8, 0.0, 2.8]:
		var from_south := await _walk(Vector3(x_off, 0.05, 26.0), Vector3(x_off, 0.05, 14.0))
		_check(from_south.z < 14.8 and absf(from_south.y) < 0.25, "South opening x=%.1f blocked at %s" % [x_off, from_south])
		var to_north := await _walk(Vector3(x_off, 0.05, -16.0), Vector3(x_off, 0.05, -26.0))
		_check(to_north.z < -25.2 and absf(to_north.y) < 0.25, "North opening x=%.1f blocked at %s" % [x_off, to_north])

	for z_off: float in [-2.8, 0.0, 2.8]:
		var from_east := await _walk(Vector3(26.0, 0.05, z_off), Vector3(2.0, 0.05, z_off))
		_check(from_east.x < 2.8 and absf(from_east.y) < 0.25, "East opening z=%.1f blocked at %s" % [z_off, from_east])

	# 3. Center axis x -3..3 completely clear end-to-end (including parent weapon spot (0, 0, 15)).
	for x_axis: float in [-2.4, 0.0, 2.4]:
		var axis_walk := await _walk(Vector3(x_axis, 0.05, 21.0), Vector3(x_axis, 0.05, -21.0))
		_check(axis_walk.z < -20.2 and absf(axis_walk.y) < 0.25, "Center axis x=%.1f obstructed at %s" % [x_axis, axis_walk])

	# 4. West perimeter barrier prevents falling into vista.
	var west_stop := await _walk(Vector3(-18.5, 0.05, 0.0), Vector3(-25.0, 0.05, 0.0))
	_check(west_stop.x > -21.5, "West window barrier should keep player inside hub (reached %s)" % west_stop)

	# 5. Both ramps & elevated crossover are smoothly walkable end-to-end.
	var up_west := await _walk(Vector3(-18.0, 0.05, RegisterFloor.CROSSOVER_Z), Vector3(-7.0, RegisterFloor.CROSSOVER_Y, RegisterFloor.CROSSOVER_Z))
	_check(up_west.x > -7.8 and absf(up_west.y - RegisterFloor.CROSSOVER_Y) < 0.35, "West ramp to crossover failed (at %s)" % up_west)
	var across := await _walk(up_west, Vector3(7.0, RegisterFloor.CROSSOVER_Y, RegisterFloor.CROSSOVER_Z))
	_check(across.x > 6.2 and absf(across.y - RegisterFloor.CROSSOVER_Y) < 0.35, "Crossover deck walk failed (at %s)" % across)
	var down_east := await _walk(across, Vector3(18.0, 0.05, RegisterFloor.CROSSOVER_Z))
	_check(down_east.x > 17.2 and absf(down_east.y) < 0.35, "East ramp descent failed (at %s)" % down_east)

	# 6. Supply pockets: 3 flasks (inside rail) + 6 mana (3 blue, 3 green across outside rail & east siding).
	var flask_bins: Array = []
	var blue_bins: Array = []
	var green_bins: Array = []
	for bin: Dictionary in data.supply_bins:
		if bin.kind == "flask":
			flask_bins.append(bin)
		elif bin.kind == "mana":
			blue_bins.append(bin)
		elif bin.kind == "green":
			green_bins.append(bin)
	_check(flask_bins.size() == 3, "Expected 3 flask supply bins, got %d" % flask_bins.size())
	_check(blue_bins.size() == 3 and green_bins.size() == 3, "Expected 3 blue + 3 green mana bins, got %d+%d" % [blue_bins.size(), green_bins.size()])

	# Two ways out of the inside & outside rail supply pockets (north & south exits around train car).
	var pocket_n := await _walk(Vector3(-11.6, 0.05, 12.2), Vector3(-11.6, 0.05, 2.5))
	_check(pocket_n.z < 3.4, "Inside rail supply pocket north exit blocked (at %s)" % pocket_n)
	var pocket_s := await _walk(Vector3(-11.6, 0.05, 12.2), Vector3(-5.0, 0.05, 17.5))
	_check(pocket_s.x > -5.8, "Inside rail supply pocket south/east exit blocked (at %s)" % pocket_s)
	var outer_n := await _walk(Vector3(-18.4, 0.05, 12.2), Vector3(-18.4, 0.05, 2.5))
	_check(outer_n.z < 3.4, "Outside rail supply pocket north exit blocked (at %s)" % outer_n)

	# Leave pickups in place at full capacity!
	game.flasks = 5
	game.mana = game.max_mana
	game.green_mana = game.max_mana
	_place(Vector3(flask_bins[0].pos.x, 0.05, flask_bins[0].pos.z))
	RegisterFloor.step(game, st, TICK)
	_check(bool(flask_bins[0].available) and st.taken.is_empty(), "Flask must stay in place when player is at cap (5)")
	_place(Vector3(blue_bins[0].pos.x, 0.05, blue_bins[0].pos.z))
	RegisterFloor.step(game, st, TICK)
	_check(bool(blue_bins[0].available) and st.taken.is_empty(), "Blue mana must stay in place at full mana")
	_place(Vector3(green_bins[0].pos.x, 0.05, green_bins[0].pos.z))
	RegisterFloor.step(game, st, TICK)
	_check(bool(green_bins[0].available) and st.taken.is_empty(), "Green mana must stay in place at full green mana")

	# Collect when below capacity and verify campaign caps + st.taken persistence.
	game.flasks = 3
	game.mana = 40
	game.green_mana = 40
	_place(Vector3(flask_bins[0].pos.x, 0.05, flask_bins[0].pos.z))
	RegisterFloor.step(game, st, TICK)
	_check(game.flasks == 4 and not bool(flask_bins[0].available) and st.taken.has(flask_bins[0].item_id), "Flask pickup should increment count and record in st.taken")
	_place(Vector3(blue_bins[0].pos.x, 0.05, blue_bins[0].pos.z))
	RegisterFloor.step(game, st, TICK)
	_check(game.mana == 75 and not bool(blue_bins[0].available), "Blue mana pickup should grant +35")
	_place(Vector3(green_bins[0].pos.x, 0.05, green_bins[0].pos.z))
	RegisterFloor.step(game, st, TICK)
	_check(game.green_mana == 70 and not bool(green_bins[0].available), "Green mana pickup should grant +30")

	# =========================================================================
	# PASS 2: Combat — quiet before word_taken, first rush on word_taken,
	#         chute reinforcements, ranged windup cap, close-kill recovery,
	#         telegraphed press lanes
	# =========================================================================
	_place(Vector3(0.0, 0.05, 15.0))
	for _i in 10:
		RegisterFloor.step(game, st, TICK)
	_check(game.enemies.is_empty(), "No enemies should spawn before st.word_taken is true")

	# Take The Last Word -> first rush begins!
	st["word_taken"] = true
	RegisterFloor.step(game, st, TICK)
	_check(bool(st.get("floor_rush_started", false)), "First rush should start immediately on st.word_taken = true")
	_check(game.enemies.size() == 5, "Initial rush pack should spawn 4 rushers + 1 elevated shooter (got %d)" % game.enemies.size())
	var elevated := _find_enemy("rf_r1_rng_0")
	_check(elevated != null and elevated.global_position.y >= RegisterFloor.CROSSOVER_Y - 0.1, "First shooter should spawn above the first rush on crossover")

	# Advance north into arena -> visible chutes deploy reinforcements!
	_place(Vector3(0.0, 0.05, 3.0))
	RegisterFloor.step(game, st, TICK)
	_check(bool(st.get("floor_rush_reinforce", false)), "Advancing should deploy chute reinforcements")
	_check(game.enemies.size() == 9, "Full first rush should total 6 rushers + 2 ranged + 1 armoured anchor = 9 (got %d)" % game.enemies.size())
	var heavy := _find_enemy("rf_r1_heavy_0")
	_check(heavy != null and bool(heavy.get_meta("armored", false)), "Armoured anchor should deploy from chute")

	# Simultaneous ranged windup cap (max 1).
	var rng0 := _find_enemy("rf_r1_rng_0")
	var rng1 := _find_enemy("rf_r1_rng_1")
	_check(rng0 != null and rng1 != null, "Both ranged attackers must be alive for windup cap test")
	if rng0 != null and rng1 != null:
		rng0.set_meta("pending", "cast")
		rng0.set_meta("windup", 0.40)
		rng1.set_meta("pending", "cast")
		rng1.set_meta("windup", 0.25)
		RegisterFloor.step(game, st, TICK)
		var active_windups := 0
		for re: CharacterBody3D in [rng0, rng1]:
			if float(re.get_meta("windup", 0.0)) > 0.0:
				active_windups += 1
		_check(active_windups == 1, "Ranged windup cap must limit simultaneous ranged windups to 1 (got %d)" % active_windups)

	# Close-kill recovery (killing an enemy within CLOSE_KILL_DIST restores HP + both mana).
	var rush0 := _find_enemy("rf_r1_rush_0")
	_check(rush0 != null, "rf_r1_rush_0 should exist for close-kill recovery test")
	if rush0 != null:
		_place(rush0.global_position + Vector3(1.5, 0.05, 0.0))
		RegisterFloor.step(game, st, TICK)
		game.hp = 60
		game.mana = 40
		game.green_mana = 40
		game._damage_enemy(rush0, 999, false)
		RegisterFloor.step(game, st, TICK)
		_check(game.hp == 70 and game.mana == 50 and game.green_mana == 48, "Close kill should grant +10 HP, +10 blue, +8 green (got %d/%d/%d)" % [game.hp, game.mana, game.green_mana])

	# Telegraphed press lane: warning (sound + raised teeth) -> slam crushes enemy & hurts/nudges player.
	var lane0: Dictionary = data.press_lanes[0]
	var test_audio := game.audio_3d as TestAudio
	test_audio.cues.clear()
	lane0["cycle_t"] = RegisterFloor.PRESS_WARN_AT - 0.02
	lane0["warned"] = false
	lane0["slammed"] = false
	for _i in 6:
		RegisterFloor.step(game, st, 0.05)
	_check(str(lane0.state) == "warning", "Press lane should enter warning state (got %s)" % lane0.state)
	_check((lane0.teeth as Node3D).position.y > -0.05, "Press lane warning should raise floor teeth")
	_check(test_audio.cues.has("gear_grind"), "Press lane warning should emit telegraph sound")

	var victim := _find_enemy("rf_r1_rush_1")
	if victim != null:
		victim.global_position = Vector3(lane0.center.x, 0.05, lane0.center.z)
	_place(Vector3(lane0.center.x, 0.05, lane0.center.z + 1.5))
	game.hp = 90
	game.hurt_cooldown = 0.0
	lane0["cycle_t"] = RegisterFloor.PRESS_SLAM_AT - 0.02
	RegisterFloor.step(game, st, 0.05)
	_check(str(lane0.state) == "slam", "Press lane should enter slam state")
	_check(st.dead.has("rf_r1_rush_1"), "Press lane slam should crush enemy standing inside lane")
	_check(game.hp < 90 and absf(game.player.global_position.x - float(lane0.nudge_x)) < 0.2, "Press lane slam should hurt and nudge player clear")

	# Clear remainder of first rush.
	_kill_all_rf()
	RegisterFloor.step(game, st, TICK)
	_check(bool(st.get("floor_rush_cleared", false)), "Clearing all 9 first rush enemies should set floor_rush_cleared")

	# =========================================================================
	# PASS 3: Second ambush on st.index_done + player return, supply refill,
	#         downhill charge deck deployment & traversal
	# =========================================================================
	# Place player OUTSIDE hub (on east Indexes gangway) before setting index_done.
	_place(Vector3(25.0, 0.05, 0.0))
	st["index_done"] = true
	for _i in 10:
		RegisterFloor.step(game, st, 0.05)
	_check(not bool(st.get("floor_ambush_started", false)), "Second ambush must wait until player returns inside hub")
	_check(bool(flask_bins[0].available) and bool(blue_bins[0].available), "index_done should refill marked supply bins via supply train")
	_check((data.charge_deck as Node3D).visible and (data.charge_body as StaticBody3D).collision_layer == L.LAYER_WORLD, "index_done should deploy crossover downhill charge deck")

	# Return through East opening into hub -> Second Ambush triggers!
	_place(Vector3(18.0, 0.05, 0.0))
	RegisterFloor.step(game, st, TICK)
	_check(bool(st.get("floor_ambush_started", false)), "Returning to hub after index_done should start second ambush")
	_check(game.enemies.size() == 6, "Second ambush initial wave should spawn 6 enemies (got %d)" % game.enemies.size())

	# Push west -> second ambush chute reinforcements deploy!
	_place(Vector3(2.0, 0.05, 0.0))
	RegisterFloor.step(game, st, TICK)
	_check(bool(st.get("floor_ambush_reinforce", false)), "Pushing west should deploy second ambush reinforcements")
	_check(game.enemies.size() == 8, "Full second ambush should total 8 enemies (got %d)" % game.enemies.size())

	# Freeze enemies and verify downhill charge ramp from crossover (-6.4, 4.4, -7.6) down to (-6.4, 0, 1.2) is walkable!
	_freeze_enemies()
	var charge_end := await _walk(Vector3(-6.4, RegisterFloor.CROSSOVER_Y + 0.05, -8.2), Vector3(-6.4, 0.05, 1.4))
	_check(charge_end.z > 0.6 and absf(charge_end.y) < 0.35, "Downhill charge deck should be smoothly walkable from crossover to floor (stopped at %s)" % charge_end)

	# Chain break refills empty bins again!
	game.flasks = 2
	_place(Vector3(flask_bins[0].pos.x, 0.05, flask_bins[0].pos.z))
	RegisterFloor.step(game, st, TICK)
	_check(not bool(flask_bins[0].available) and game.flasks == 3, "Collected refilled flask bin should empty")
	_place(Vector3(0.0, 0.05, 15.0))
	st["chains_broken"] = 1
	RegisterFloor.step(game, st, TICK)
	_check(bool(flask_bins[0].available) and int(st.get("floor_supply_wave", 0)) >= 2, "Press chain break should refill marked supply bins")

	# =========================================================================
	# PASS 4: Reload persistence (dead stay dead, taken stay taken, downhill stays deployed)
	# =========================================================================
	var saved := st.duplicate(true)
	var st_reload := _mount(saved)
	await _frames(2)
	var data_reload: Dictionary = game.level_root.get_meta(RegisterFloor.META)
	_check((data_reload.charge_deck as Node3D).visible, "Reload with index_done should keep downhill charge deck deployed")
	_check(_find_enemy("rf_r1_rush_0") == null, "Dead first-rush enemies must not respawn on reload")
	_check(game.enemies.size() == 8, "Unkilled second-ambush enemies should resume on reload (got %d)" % game.enemies.size())
	RegisterFloor.step(game, st_reload, TICK)

	# Clean shutdown.
	game.audio_3d.stop_all()
	await _frames(4)
	game.free()
	await process_frame

	if not failures.is_empty():
		for msg: String in failures:
			printerr("REGISTER FLOOR FAIL: ", msg)
		quit(1)
		return
	print("REGISTER FLOOR PASS: hub/openings/x+-3 clear axis, ramps/crossover/downhill charge, noncollision vista outside bounds, 3+6 supplies w/ cap & refills, word_taken rush + chutes + windup cap + close-kill recovery + press lanes, index_done return ambush, reload persistence")
	quit()


func _mount(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.level_root.free()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.level_root.set_meta("chapter_id", "ch6_register")
	game.add_child(game.level_root)
	game.chapter_id = "ch6_register"
	game.level_states["ch6_register"] = state.duplicate(true)
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.shootable_targets.clear()
	game.voltaic_conduits.clear()
	game.checkpoint_triggers.clear()
	game.fonts.clear()
	game.inscriptions.clear()
	game.npc_nodes.clear()
	game.wet_zones.clear()
	game.held_body = null
	game.hp = game.max_hp
	game.mana = game.max_mana
	game.green_mana = game.max_mana
	game.flasks = 2

	# Stub parent gangways flush at the 3 openings (south z=22, east x=22, north z=-22).
	L.slab(game.level_root, "stub_south_gangway", Rect2(-4.0, 22.0, 8.0, 6.0), 0.0, game.mats.stone, 0.9)
	L.slab(game.level_root, "stub_east_gangway", Rect2(22.0, -4.0, 6.0, 8.0), 0.0, game.mats.stone, 0.9)
	L.slab(game.level_root, "stub_north_gangway", Rect2(-4.0, -28.0, 8.0, 6.0), 0.0, game.mats.stone, 0.9)

	var st: Dictionary = game._state()
	RegisterFloor.build(game, game.level_root, st)
	_place(Vector3(0.0, 0.05, 15.0))
	return st


func _audit_vista() -> void:
	var vista := game.level_root.get_node_or_null(RegisterFloor.VISTA_NODE_NAME) as Node3D
	_check(vista != null, "Industrial hell vista node '%s' must exist" % RegisterFloor.VISTA_NODE_NAME)
	if vista == null:
		return
	var colliders := 0
	var visual_count := 0
	var violations := 0
	var stack: Array[Node] = [vista]
	var forbidden := RegisterFloor.PLAYABLE_BOUNDS
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is CollisionObject3D or n is CollisionShape3D:
			colliders += 1
		if n is MeshInstance3D:
			visual_count += 1
			var mi := n as MeshInstance3D
			var aabb := mi.global_transform * mi.get_aabb()
			var rect := Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z)
			if rect.intersects(forbidden):
				violations += 1
				failures.append("Vista mesh '%s' intersects playable bounds %s: %s" % [mi.name, forbidden, rect])
		elif n is MultiMeshInstance3D:
			var mmi := n as MultiMeshInstance3D
			if mmi.multimesh != null and mmi.multimesh.mesh != null:
				var base_aabb := mmi.multimesh.mesh.get_aabb()
				var mm := mmi.multimesh
				var frames: Array = mmi.get_meta("instance_frames", [])
				var count := frames.size() if not frames.is_empty() else mm.instance_count
				visual_count += count
				for i in count:
					var local_xf: Transform3D = frames[i] if i < frames.size() else mm.get_instance_transform(i)
					var inst_xf := mmi.global_transform * local_xf
					var aabb := inst_xf * base_aabb
					var rect := Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z)
					if rect.intersects(forbidden):
						violations += 1
						if violations <= 4:
							failures.append("Vista instance %s[%d] intersects playable bounds: %s" % [mmi.name, i, rect])
	_check(colliders == 0, "Vista must be strictly non-collision (found %d collision nodes)" % colliders)
	_check(visual_count >= 50, "Vista should be rich and grand (found %d visual elements)" % visual_count)
	_check(violations == 0, "All vista elements must lie strictly outside playable bounds x -24..82 z -86..60 (found %d overlaps)" % violations)


func _check_no_cycles(data: Dictionary, root_node: Node3D, g: Node, st: Dictionary) -> void:
	for k: Variant in data.keys():
		var v: Variant = data[k]
		_check(not is_same(v, root_node) and not is_same(v, g) and not is_same(v, st), "meta[%s] must not reference root/game/st" % str(k))


func _find_enemy(eid: String) -> CharacterBody3D:
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v) and str((e_v as Node).get_meta("id", "")) == eid:
			return e_v as CharacterBody3D
	return null


func _kill_all_rf() -> void:
	for e_v: Variant in game.enemies.duplicate():
		if is_instance_valid(e_v) and str((e_v as Node).get_meta("id", "")).begins_with("rf_"):
			game._damage_enemy(e_v as CharacterBody3D, 9999, false)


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
	for _tick in 480:
		await physics_frame
		var offset := target - player.global_position
		offset.y = 0.0
		if offset.length() < 0.22:
			break
		player.velocity = offset.normalized() * 14.0 + Vector3.UP * (-0.8 if player.is_on_floor() else player.velocity.y - 0.5)
		player.move_and_slide()
	return player.global_position


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
