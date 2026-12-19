extends SceneTree

## Standalone headless verification for Chapter IX — The Glass Parish
## (East District: The Neon Viaduct & Transit Rail, scripts/chapters/glass_rail.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/glass_rail.gd

const L = preload("res://scripts/level_builder.gd")
const Rail = preload("res://scripts/chapters/glass_rail.gd")

const TICK := 1.0 / 60.0
const CID := "ch9_glass"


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
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("GLASS RAIL TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _mount(initial_st: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.enemies.clear()
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.fonts.clear()
	game.wet_zones.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	game.held_body = null

	var level := Node3D.new()
	level.name = "GlassRailTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = CID
	game.level_states[CID] = initial_st

	# Continuous parent ground at y = 0 covering district + west/south/north/east approaches
	L.box(level, "parent_ground_y0", Vector3(37.5, -0.5, -4.0), Vector3(88.0, 1.0, 88.0), game.mats.floor, true)

	Rail.build(game, level, initial_st)
	game.hp = game.max_hp
	game.mana = game.max_mana
	game.hurt_cooldown = 0.0
	return initial_st


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _step_for(st: Dictionary, seconds: float, phase: String = "live") -> void:
	var n := int(ceil(seconds / TICK))
	for _i in n:
		Rail.step(game, st, TICK, phase)


func _walk(from: Vector3, to: Vector3, st: Dictionary, phase: String = "live", max_steps: int = 360) -> Vector3:
	_place(from)
	for _i in max_steps:
		await physics_frame
		Rail.step(game, st, TICK, phase)
		var pos := game.player.global_position
		var flat := Vector3(to.x - pos.x, 0.0, to.z - pos.z)
		if flat.length() < 0.35:
			break
		var dir := flat.normalized()
		var vy := -0.45 if game.player.is_on_floor() else game.player.velocity.y - 18.0 * TICK
		game.player.velocity = Vector3(dir.x * 6.4, vy, dir.z * 6.4)
		game.player.move_and_slide()
	return game.player.global_position


func _json_roundtrip(st: Dictionary) -> Dictionary:
	var encoded := JSON.stringify(st)
	var parsed: Variant = JSON.parse_string(encoded)
	_check(parsed is Dictionary, "State failed JSON round-trip")
	return parsed as Dictionary if parsed is Dictionary else {}


func _check_no_cycles(rt: Dictionary, level_root: Node3D, g: Node, st: Dictionary) -> void:
	for k: Variant in rt.keys():
		var v: Variant = rt[k]
		if v is Object:
			_check(v != level_root and v != g, "Runtime key '%s' references root or game" % str(k))
		elif v is Dictionary:
			_check(v != st, "Runtime key '%s' references st" % str(k))


func _check_footprint(holder: Node3D) -> void:
	var ok := true
	for node in holder.find_children("*", "StaticBody3D", true, false):
		var sb := node as StaticBody3D
		for child in sb.get_children():
			if not child is CollisionShape3D:
				continue
			var cs := child as CollisionShape3D
			var shape := cs.shape
			var half := Vector3.ZERO
			if shape is BoxShape3D:
				half = (shape as BoxShape3D).size * 0.5
			elif shape is CylinderShape3D:
				var cyl := shape as CylinderShape3D
				half = Vector3(cyl.radius, cyl.height * 0.5, cyl.radius)
			else:
				continue
			var xf := cs.global_transform
			var min_x := INF
			var max_x := -INF
			var min_z := INF
			var max_z := -INF
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					for sz: float in [-1.0, 1.0]:
						var corner := xf * Vector3(half.x * sx, half.y * sy, half.z * sz)
						min_x = minf(min_x, corner.x)
						max_x = maxf(max_x, corner.x)
						min_z = minf(min_z, corner.z)
						max_z = maxf(max_z, corner.z)
			if min_x < Rail.X_MIN - 0.02 or max_x > Rail.X_MAX + 0.02 or min_z < Rail.Z_MIN - 0.02 or max_z > Rail.Z_MAX + 0.02:
				ok = false
				printerr("  Solid body outside x 19..56 z -26..18: ", sb.name, " x=[%.2f..%.2f] z=[%.2f..%.2f]" % [min_x, max_x, min_z, max_z])
	_check(ok, "All StaticBody3D solids must stay strictly inside x 19..56, z -26..18")


func _check_guide_limit(st: Dictionary, label: String) -> void:
	var g := Rail.guide(st)
	var txt := str(g.get("text", ""))
	_check(not txt.is_empty() and txt.length() <= 42, "guide(%s) must be 1..42 chars (got %d: '%s')" % [label, txt.length(), txt])
	_check(g.get("target") is Vector3, "guide(%s) must return Vector3 target" % label)


func _ray_hits_world_near(from: Vector3, target: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.level_root.get_world_3d().direct_space_state
	var dir := (target - from).normalized()
	var q := PhysicsRayQueryParameters3D.create(from, target + dir * 0.6, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	return (hit.position as Vector3).distance_to(target) < 1.8


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await _frames(3)

	# =========================================================================
	# PASS 1: Footprint, open west (z=0) & south approaches, guide <=42 chars,
	#         Neon Kinetic Rail Ride (Way 1: kinetic_ride), Transit Seal claim,
	#         West Return Shortcut Ramp, East Alley Climb + Secret Stash,
	#         Vesper reactive dialogue, and JSON round-trip persistence.
	# =========================================================================
	var st := _mount({})
	await _frames(2)

	var rt := Rail.runtime(game)
	_check(not rt.is_empty(), "Runtime metadata missing after build")
	_check_no_cycles(rt, game.level_root, game, st)
	_check_footprint(rt.holder)

	# Verify idempotent rebuild does not duplicate wet zones or leak nodes
	var wz_before := game.wet_zones.size()
	Rail.build(game, game.level_root, st)
	await _frames(2)
	rt = Rail.runtime(game)
	_check(game.wet_zones.size() == wz_before and wz_before == 3, "Rebuild must preserve exactly 3 wet_zones (got %d)" % game.wet_zones.size())
	_check_footprint(rt.holder)

	# Verify guide() length <= 42 chars across every state permutation
	_check_guide_limit({}, "empty")
	_check_guide_limit({"rail_car_dir": 1}, "in_transit")
	_check_guide_limit({"rail_shunt_w": true}, "shunt_w")
	_check_guide_limit({"rail_shunt_e": true}, "shunt_e")
	_check_guide_limit({"rail_vault_open": true}, "vault_open")
	_check_guide_limit({"rail_done": true}, "done")

	# Open West approach at z = 0: walk straight from x = 17.2 into Lantern Plaza x = 23.8
	var end_w := await _walk(Vector3(17.2, 0.05, 0.0), Vector3(23.8, 0.05, 0.0), st)
	_check(end_w.x > 23.0 and absf(end_w.z) < 0.8, "West z=0 approach must be open (reached %s)" % str(end_w))

	# Open South approach at z = 18: walk from z = 19.6 into z = 15.2
	var end_s := await _walk(Vector3(38.5, 0.05, 19.6), Vector3(38.5, 0.05, 15.2), st)
	_check(end_s.z < 15.8, "South approach must be open (reached %s)" % str(end_s))

	# Speak with Vesper under the SW rain awning
	_place(Rail.VESPER_POS + Vector3(0.0, 0.05, 1.4))
	var vp := Rail.interact(game, true)
	_check("VESPER" in vp, "Vesper interact prompt missing (got '%s')" % vp)
	_check(bool(st.get("rail_vesper_talked", false)), "Talking to Vesper must set rail_vesper_talked")

	# Walk physically up the South Boarding Stair to South Concourse (y = 4.2), then onto the docked Rail Car!
	var conc_pos := await _walk(Vector3(23.8, 0.05, 13.8), Vector3(34.5, Rail.DECK_Y + 0.05, 13.8), st)
	_check(conc_pos.y > 3.85 and conc_pos.x > 33.4, "Player must walk smoothly up South Boarding Stair to y=4.2 (got %s)" % str(conc_pos))
	var boarded_pos := await _walk(Vector3(Rail.RAIL_X, Rail.DECK_Y + 0.05, 10.2), Vector3(Rail.RAIL_X, Rail.DECK_Y + 0.05, Rail.CAR_SOUTH_Z), st)
	_check(absf(boarded_pos.z - Rail.CAR_SOUTH_Z) < 0.7 and boarded_pos.y > 3.9, "Player must walk seamlessly across South Concourse onto docked Rail Car (got %s)" % str(boarded_pos))

	# Read the Line IV Schematic Board on South Concourse
	_place(Rail.LEDGER_POS + Vector3(0.0, 0.05, -1.1))
	var lp := Rail.interact(game, true)
	_check("SCHEMATIC" in lp, "Schematic prompt missing (got '%s')" % lp)
	_check(bool(st.get("rail_ledger_read", false)), "Reading schematic must set rail_ledger_read")

	# Board the Neon Kinetic Rail Car & launch ride north (Way 1: kinetic_ride)
	_place(Vector3(Rail.RAIL_X, Rail.DECK_Y + 0.05, Rail.CAR_SOUTH_Z))
	var car_p := Rail.interact(game, false)
	_check("NORTH TERMINUS" in car_p, "Expected aboard rail prompt (got '%s')" % car_p)
	Rail.interact(game, true)
	_check(int(st.get("rail_car_dir", 0)) == 1, "Launching rail car from South must set rail_car_dir = 1")
	_step_for(st, Rail.RIDE_TIME_LIVE + 0.5, "live")
	_check(int(st.get("rail_car_dir", 0)) == 0, "Rail car must arrive and stop at North Terminus")
	_check(absf(game.player.global_position.z - Rail.CAR_NORTH_Z) < 1.0, "Rail car must carry player to North dock (got %s)" % str(game.player.global_position))
	_check(bool(st.get("rail_vault_open", false)), "Kinetic rail ride arrival must unlock Seal Reliquary")
	_check(str(st.get("rail_method", "")) == "kinetic_ride", "Expected rail_method == 'kinetic_ride'")

	# Walk seamlessly off the docked Rail Car onto the North Terminus and claim the Transit Seal
	var disembark_pos := await _walk(Vector3(Rail.RAIL_X, Rail.DECK_Y + 0.05, Rail.CAR_NORTH_Z), Vector3(Rail.RAIL_X, Rail.DECK_Y + 0.05, -19.2), st)
	_check(disembark_pos.z < -18.4 and disembark_pos.y > 3.9, "Player must walk seamlessly off docked Rail Car onto North Terminus (got %s)" % str(disembark_pos))
	_place(Rail.SEAL_POS + Vector3(0.0, 0.05, 1.8))
	var seal_p := Rail.interact(game, false)
	_check("CLAIM TRANSIT SEAL" in seal_p, "Expected claim seal prompt (got '%s')" % seal_p)
	Rail.interact(game, true)
	_check(bool(st.get("rail_done", false)), "Claiming Transit Seal must set st.rail_done = true")

	# Deploy West Return Shortcut Ramp from NW Return Balcony and walk physically down to West Approach
	_place(Rail.SHORTCUT_LEVER_POS + Vector3(0.0, 0.05, 1.1))
	var sc_p := Rail.interact(game, true)
	_check("RETURN RAMP" in sc_p, "Shortcut lever prompt missing (got '%s')" % sc_p)
	_check(bool(st.get("rail_shortcut", false)), "Pulling shortcut lever must set st.rail_shortcut = true")
	await _frames(2)
	_check_footprint(rt.holder)
	var sc_end := await _walk(Vector3(22.8, Rail.DECK_Y + 0.05, -13.0), Vector3(22.8, 0.05, -2.5), st)
	_check(sc_end.y < 0.45 and sc_end.z > -3.4, "Player must walk smoothly down deployed Return Ramp to ground (got %s)" % str(sc_end))
	var sc_up := await _walk(Vector3(22.8, 0.05, -2.8), Vector3(22.8, Rail.DECK_Y + 0.05, -13.4), st)
	_check(sc_up.y > 3.85 and sc_up.z < -12.8, "Player must walk smoothly UP deployed Return Ramp to NW Balcony (got %s)" % str(sc_up))

	# Climb East Alley Stair -> Upper Signal Loft -> Break Stash Barricade -> Loot Secret Stash
	var east_top := await _walk(Vector3(51.4, 0.05, 6.2), Vector3(51.4, Rail.DECK_Y + 0.05, -4.4), st)
	_check(east_top.y > 3.85, "East Alley Stair must reach y=4.2 cleanly (got %s)" % str(east_top))
	var loft_top := await _walk(Vector3(48.0, Rail.DECK_Y + 0.05, -5.2), Vector3(48.0, Rail.UPPER_Y + 0.05, -13.0), st)
	_check(loft_top.y > 6.65, "East Upper Stair must reach y=7.0 loft cleanly (got %s)" % str(loft_top))

	# Barricade blocks stash before breaking
	_place(Rail.STASH_POS + Vector3(0.0, 0.05, 2.8))
	_check(Rail.interact(game, false) == "", "Stash must not be reachable from south of intact barricade")
	if is_instance_valid(rt.get("stash_bar")):
		var bar: RigidBody3D = rt.stash_bar
		game.breakables.erase(bar)
		bar.queue_free()
		(st.broken as Array).append(Rail.STASH_BAR_ID)
	await _frames(2)
	var hp_before := int(game.max_hp)
	var fl_before := int(game.flasks)
	_place(Rail.STASH_POS + Vector3(0.0, 0.05, 1.3))
	var stash_p := Rail.interact(game, true)
	_check("STASH" in stash_p, "Secret stash interact prompt missing (got '%s')" % stash_p)
	_check(bool(st.get("rail_stash", false)), "Looting secret stash must set rail_stash = true")
	_check(int(game.max_hp) == hp_before + 15 and int(game.flasks) == fl_before + 1, "Secret stash must grant +15 max HP and +1 flask")

	# JSON round-trip persistence check
	var saved := _json_roundtrip(st)
	var st_reloaded := _mount(saved)
	await _frames(2)
	_check(bool(st_reloaded.get("rail_done", false)), "rail_done must survive JSON reload")
	_check(bool(st_reloaded.get("rail_shortcut", false)), "rail_shortcut must survive JSON reload")
	_check(bool(st_reloaded.get("rail_stash", false)), "rail_stash must survive JSON reload")
	_check_guide_limit(st_reloaded, "reloaded_done")

	# =========================================================================
	# PASS 2: Remote Splicing Tool (`splice(game, point)` <= 30 m on WORLD),
	#         Rain-Arc Pylon Combat, Scanner Bypass, Way 2 (`splice_shunt`),
	#         Remote Rail Call & Remote Shortcut Latch.
	# =========================================================================
	var st2 := _mount({})
	await _frames(2)

	# Verify real LAYER_WORLD raycast hits solid colliders at splice targets
	_place(Vector3(24.0, 0.05, 1.2))
	_check(_ray_hits_world_near(Vector3(24.0, 1.6, 1.2), Rail.SPLICE_SHUNT_W), "West Shunt must have a solid LAYER_WORLD collider")
	_check(_ray_hits_world_near(Vector3(24.0, 1.6, 1.2), Rail.SPLICE_ARC_W), "West Arc Pylon must have a solid LAYER_WORLD collider")
	_check(_ray_hits_world_near(Vector3(38.5, 5.7, -18.5), Rail.SPLICE_VAULT_LOCK), "Vault Lock must have a solid LAYER_WORLD collider")

	# Range guard (> 30.2 m rejected) and non-target surface rejected
	_place(Vector3(0.0, 0.05, 0.0))
	_check(not Rail.splice(game, Rail.SPLICE_SHUNT_E), "splice() must return false when target is > 30 m away")
	_place(Vector3(25.0, 0.05, 2.0))
	_check(not Rail.splice(game, Vector3(25.0, 0.0, 6.0)), "splice() must return false on blank ground")

	# Splice West Rain-Arc Pylon from 12 m away -> blasts puddle enemies!
	_place(Vector3(21.0, 0.05, 5.0))
	var enemies_before := game.enemies.size()
	var arc_ok := Rail.splice(game, Rail.SPLICE_ARC_W)
	_check(arc_ok, "Splicing West Rain-Arc Pylon within 30 m must succeed")
	_check(int(st2.get("rail_arc_kills", 0)) > 0 or game.enemies.size() < enemies_before, "West Arc Pylon must hit/kill West Plaza puddle enemies")

	# Splice Underpass Scanner Emitter -> disables scanner beam
	_place(Vector3(30.0, 0.05, -6.0))
	_check(Rail.splice(game, Rail.SPLICE_SCANNER), "Splicing scanner_ctrl must succeed")
	_check(bool(st2.get("rail_scanner_off", false)), "Splicing scanner_ctrl must disable scanner")
	_place(Vector3(Rail.RAIL_X, 0.05, Rail.SCANNER_Z))
	_step_for(st2, 0.25, "live")
	_check(not bool(st2.get("rail_alarm_spawned", false)), "Disabled scanner must not trigger alarm reinforcement")

	# Way 2: Remote-splice BOTH Seal-Ward Shunt Relays -> unlocks Reliquary
	_place(Vector3(30.0, 0.05, -1.0))
	_check(Rail.splice(game, Rail.SPLICE_SHUNT_W), "Splicing shunt_west must succeed")
	_check(bool(st2.get("rail_shunt_w", false)) and not bool(st2.get("rail_vault_open", false)), "Single shunt must not yet open vault")
	_check(Rail.splice(game, Rail.SPLICE_SHUNT_E), "Splicing shunt_east must succeed")
	_check(bool(st2.get("rail_vault_open", false)), "Splicing both shunts must unlock Seal Reliquary")
	_check(str(st2.get("rail_method", "")) == "splice_shunt", "Expected rail_method == 'splice_shunt'")

	# Remote-splice rail call-box and shortcut latch
	_check(Rail.splice(game, Rail.SPLICE_RAIL_S), "Splicing rail_call_s must dispatch rail car")
	_check(int(st2.get("rail_car_dir", 0)) == 1, "Remote rail splice must launch car north")
	_place(Vector3(24.0, 0.05, -6.0))
	_check(Rail.splice(game, Rail.SPLICE_SHORTCUT), "Splicing shortcut_latch must succeed")
	_check(bool(st2.get("rail_shortcut", false)), "Remote shortcut splice must deploy return ramp")

	# Claim Transit Seal on Way 2
	_place(Rail.SEAL_POS + Vector3(0.0, 0.05, 1.8))
	Rail.interact(game, true)
	_check(bool(st2.get("rail_done", false)), "Way 2 must complete st.rail_done = true")

	# =========================================================================
	# PASS 3: Phases (live -> blackout -> free), Scanner Alarm Encounter,
	#         Blackout Direct Vault Splice, Blackout Direct Seal Claim &
	#         Way 3 (fuse_breach via bolt & roof lever).
	# =========================================================================
	var st3 := _mount({})
	await _frames(2)

	# Trip live Underpass Scanner -> triggers reactive alarm reinforcement
	_place(Vector3(Rail.RAIL_X, 0.05, Rail.SCANNER_Z))
	_step_for(st3, 0.25, "live")
	_check(bool(st3.get("rail_alarm_spawned", false)), "Crossing live underpass scanner must trigger alarm reinforcement")

	# Live Vault Lock splice hits firewall (returns true, stays locked)
	_place(Vector3(38.5, Rail.DECK_Y + 0.05, -18.5))
	_check(Rail.splice(game, Rail.SPLICE_VAULT_LOCK), "Live vault_lock splice should register hit")
	_check(not bool(st3.get("rail_vault_open", false)), "Live vault_lock splice must not bypass firewall without blackout")

	# Transition into blackout -> disorients enemies & drops vault firewall
	_step_for(st3, 0.25, "blackout")
	var any_stagger := false
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v) and float((e_v as CharacterBody3D).get_meta("stagger", 0.0)) > 1.0:
			any_stagger = true
			break
	_check(any_stagger, "Blackout transition must disorient/stagger district enemies")
	_check(Rail.splice(game, Rail.SPLICE_VAULT_LOCK), "Blackout vault_lock splice must succeed")
	_check(bool(st3.get("rail_vault_open", false)), "Blackout vault_lock splice must permanently unlock Seal Reliquary")

	# Fresh mount for Way 3A (Overload Glass Fuse bolt shatter)
	var st4 := _mount({})
	await _frames(2)
	var bolt_node := Node3D.new()
	bolt_node.position = Rail.FUSE_POS + Vector3(0.0, 0.0, 0.5)
	game.level_root.add_child(bolt_node)
	game.bolts.append({"node": bolt_node, "velocity": Vector3(0.0, 0.0, -18.0)})
	_step_for(st4, 0.2, "live")
	_check(bool(st4.get("rail_vault_open", false)), "Bolt striking Overload Glass Fuse must unlock Seal Reliquary")
	_check(str(st4.get("rail_method", "")) == "fuse_breach", "Expected rail_method == 'fuse_breach'")

	# Fresh mount for Way 3B (Manual Roof Interlock Lever pry) + Free Phase
	var st5 := _mount({})
	await _frames(2)
	_place(Rail.FUSE_LEVER_POS + Vector3(0.6, 0.05, 0.0))
	var rl_p := Rail.interact(game, true)
	_check("INTERLOCK" in rl_p, "Roof interlock lever prompt missing (got '%s')" % rl_p)
	_check(bool(st5.get("rail_vault_open", false)) and str(st5.get("rail_method", "")) == "fuse_breach", "Roof interlock pry must unlock via fuse_breach")

	# Transition to "free" phase after finale
	_step_for(st5, 0.4, "free")
	_place(Rail.VESPER_POS + Vector3(0.0, 0.05, 1.3))
	Rail.interact(game, true)
	_check(str(Rail.runtime(game).get("phase", "")) == "free", "District must track 'free' phase cleanly")

	# Way 4: Direct blackout breach claim on foot at the Reliquary
	var st6 := _mount({})
	await _frames(2)
	_step_for(st6, 0.25, "blackout")
	_place(Rail.SEAL_POS + Vector3(0.0, 0.05, 1.8))
	var bo_p := Rail.interact(game, true)
	_check("CLAIM TRANSIT SEAL" in bo_p and bool(st6.get("rail_done", false)), "Blackout must allow direct on-foot Transit Seal claim")
	_check(str(st6.get("rail_method", "")) == "blackout_breach", "Expected rail_method == 'blackout_breach'")

	# Clean shutdown
	game.audio_3d.stop_all()
	await _frames(4)
	root.remove_child(game)
	game.free()
	game = null
	await _frames(2)

	if failures.is_empty():
		print("GLASS RAIL TEST PASS")
		quit(0)
	else:
		printerr("GLASS RAIL TEST FAIL (%d checks)\n%s" % [failures.size(), "\n".join(failures)])
		quit(1)
