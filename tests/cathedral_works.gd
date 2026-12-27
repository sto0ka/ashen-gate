extends SceneTree

## Standalone headless verification for Chapter XI — The Drowned Cathedral
## (West District: The Pressure Works, scripts/chapters/cathedral_works.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) .tools/Godot_v4.7.2-stable_linux.x86_64 \
##       --headless --path . --script tests/cathedral_works.gd

const L = preload("res://scripts/level_builder.gd")
const Works = preload("res://scripts/chapters/cathedral_works.gd")

const TICK := 1.0 / 60.0
const CID := "ch11_cathedral"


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
		printerr("CATHEDRAL WORKS TEST TIMEOUT")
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
	game.npc_nodes.clear()
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.fonts.clear()
	game.wet_zones.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	game.voltaic_conduits.clear()
	game.shootable_targets.clear()
	game.checkpoint_triggers.clear()
	game.held_body = null

	var level := Node3D.new()
	level.name = "CathedralWorksTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = CID
	game.level_states[CID] = initial_st

	# Parent supplies continuous solid ground at y = 0 across the district.
	L.box(level, "parent_ground_y0", Vector3(-39.0, -0.5, 0.0), Vector3(72.0, 1.0, 40.0), game.mats.floor, true)

	Works.build(game, level, initial_st)
	game.hp = game.max_hp
	game.mana = game.max_mana
	game.hurt_cooldown = 0.0
	return initial_st


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _step_for(st: Dictionary, seconds: float) -> void:
	var n := int(ceil(seconds / TICK))
	for _i in n:
		Works.step(game, st, TICK)


func _walk(from: Vector3, to: Vector3, st: Dictionary, max_steps: int = 340) -> Vector3:
	_place(from)
	for _i in max_steps:
		await physics_frame
		Works.step(game, st, TICK)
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
			if min_x < Works.X_MIN - 0.03 or max_x > Works.X_MAX + 0.03 or min_z < Works.Z_MIN - 0.03 or max_z > Works.Z_MAX + 0.03:
				ok = false
				printerr("  Solid body outside footprint x -61..-17 z -17..17: ", sb.name, " x=[%.2f..%.2f] z=[%.2f..%.2f]" % [min_x, max_x, min_z, max_z])
	_check(ok, "All StaticBody3D solids must stay strictly inside x -61..-17, z -17..17")


func _check_guard() -> void:
	var st := _mount({})
	_place(Works.VALVE_POS + Vector3.RIGHT)
	await _frames(2)
	_step_for(st, 1.0)
	_check(game.enemies.size() == 4, "All four guards present before the valve")
	for guard in game.enemies:
		_check(guard.get_meta("dormant"), "Guard waits until the player chooses a route")
		_check(guard.position.distance_to(Vector3(-28.8, 0, 0)) >= 8.0, "Leave the doorway clear")
	var caster: CharacterBody3D = game.enemies.back()
	Works.interact(game, true)
	for i in 60:
		await physics_frame
		game._update_enemies(TICK)
		Works.step(game, st, TICK)
	for guard in game.enemies:
		_check(not guard.get_meta("dormant"), "Valve wakes guard")
		if guard != caster:
			_check(guard.get_meta("stagger") > 0.0, "Brine interrupts the melee line")
	_check(caster.position.y > 0.8, "Caster should ride up with the raft")
	_check(caster.get_meta("stagger") > 0.0, "Raft jolt holds the caster through the lift")
	_place(Vector3(-28.8, 0.05, 0))
	var eye := game.player.position + Vector3.UP * 1.55
	var arc := CombatSystems.fire_voltaic_arc(game, eye, eye.direction_to(Vector3(-33, 0, -7)))
	_check(arc.hit_type == "water" and arc.chained == 2, "One fork cast through the grate should chain twice")
	_check(game.enemies.size() == 2 and caster in game.enemies, "Wet chain should kill both shriekers")
	for guard in game.enemies:
		if guard != caster:
			_check(guard.get_meta("hp") == 31 and not guard.get_meta("has_shield"), "Overload strips shield and deals 94")
	for i in 113:
		await physics_frame
		game._update_enemies(TICK)
		Works.step(game, st, TICK)
	_check(caster.position.y > 2.5, "Caster reaches the top of the lift")

	st = _mount(_json_roundtrip(st))
	_step_for(st, 0.2)
	_check(game.enemies.size() == 2, "Flooded reload respects the dead list")
	for guard in game.enemies:
		_check(guard.get_meta("stagger") == 0.0, "Reload does not replay the surge")
		if guard.get_meta("kind") == "acolyte":
			_check(guard.position.y > 2.5, "Reload caster above raised deck")
	st = _mount({})
	_step_for(st, 0.2)
	for guard in game.enemies:
		_check(not guard.get_meta("dormant"), "Dry approach also wakes guard")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await _frames(3)
	await _check_guard()

	# =========================================================================
	# PASS 1: contract, drained defaults, routes, rise/drain toggle, no drowning
	# =========================================================================
	var st := _mount({})
	await _frames(2)
	var rt := Works.runtime(game)
	_check(not rt.is_empty(), "Runtime metadata missing after build")
	_check_no_cycles(rt, game.level_root, game, st)
	_check_footprint(rt.holder)

	# Contract: guide() returns {text, target} with a short text.
	var g0 := Works.guide({})
	_check(g0.has("text") and g0.has("target") and g0.target is Vector3, "guide({}) must return {text, target}")
	_check(str(g0.text).length() <= 42, "guide text must be <= 42 chars (got %d: '%s')" % [str(g0.text).length(), g0.text])
	_check(str(g0.text).contains("VALVE"), "Initial guide should point to the Master Valve")
	for _k in ["works_done", "works_secret", "flooded", "conduit_powered"]:
		_check(Works.guide(st).has("text"), "guide(st) must tolerate missing keys")

	# Stray prompt outside the district returns empty.
	_place(Vector3(-10.0, 0.05, 16.0))
	_check(Works.interact(game, false) == "", "interact() outside the district must return empty")

	# Drained defaults: raft down, bulkhead open, water hidden, wet zone inactive.
	_check((rt.raft as Node3D).position.y < 0.5, "Drained raft should sit low on the basin floor")
	_check((rt.bulkhead as StaticBody3D).collision_layer == 0, "Drained bulkhead should be open (no collision)")
	_check((rt.water as Node3D).position.y < 0.0, "Drained water plane should be hidden below the floor")
	var wet: Dictionary = rt.get("wet_zone", {})
	_check(not wet.is_empty() and not bool(wet.get("active", true)), "Drained basin wet zone should be inactive")
	_check(not game._is_wet_landing(Vector3(-36.5, 0.0, 0.0)), "Drained basin floor should not read as wet")

	# Route A: vestibule -> basin through the gothic doorway.
	var vest_end := await _walk(Vector3(-24.0, 0.05, 0.0), Vector3(-30.0, 0.05, 0.0), st)
	_check(vest_end.x < -28.0, "Vestibule->basin doorway blocked (stopped at %s)" % vest_end)

	# Route B: basin -> West Chamber through the open bulkhead (drained).
	var ch_end := await _walk(Vector3(-43.0, 0.05, 0.0), Vector3(-52.0, 0.05, 0.0), st)
	_check(ch_end.x < -50.0, "Drained bulkhead should open the lower tunnel (stopped at %s)" % ch_end)

	# Rise: turn the Master Valve to FLOOD.
	_place(Works.VALVE_POS + Vector3(0.0, 0.05, 0.0))
	_check(Works.interact(game, false).contains("FLOOD"), "Valve should offer FLOOD while drained")
	Works.interact(game, true)
	_step_for(st, 3.0)
	_check(bool(st.get("flooded", false)), "Turning valve must set st.flooded = true")
	_check(bool(st.get("valve_used", false)), "Turning valve must set st.valve_used = true")
	_check((rt.raft as Node3D).position.y > 2.0, "Flooded raft should rise to the balcony (y=%.2f)" % (rt.raft as Node3D).position.y)
	_check((rt.bulkhead as StaticBody3D).collision_layer == L.LAYER_WORLD, "Flooded bulkhead should close (collision on)")
	_check(bool(wet.get("active", true)), "Flooded basin wet zone should be active")
	_check(game._is_wet_landing(Vector3(-36.5, 0.0, 0.0)), "Flooded basin floor should read as wet (Voltaic chain)")
	_check((rt.water as Node3D).position.y > 1.0, "Flooded water plane should rise")

	# Turbine spins when charged (flooded).
	var t_ang0 := (rt.turbine as Node3D).rotation.x
	_step_for(st, 0.5)
	_check((rt.turbine as Node3D).rotation.x != t_ang0, "Flooded turbine should spin")

	# Flooded: the bulkhead blocks the lower tunnel.
	var block_end := await _walk(Vector3(-43.0, 0.05, 0.0), Vector3(-52.0, 0.05, 0.0), st)
	_check(block_end.x > -46.6, "Flooded bulkhead should block the lower tunnel (reached %s)" % block_end)

	# No drowning: the basin floor stays walkable even while flooded.
	var hp_before := game.hp
	var swim_end := await _walk(Vector3(-30.0, 0.05, 0.0), Vector3(-43.0, 0.05, 0.0), st)
	_check(swim_end.x < -41.0, "Flooded basin floor should remain walkable (stopped at %s)" % swim_end)
	_check(game.hp == hp_before, "Flooding must never damage or drown the player")

	# Drain back: everything reverses.
	_place(Works.VALVE_POS + Vector3(0.0, 0.05, 0.0))
	Works.interact(game, true)
	_step_for(st, 3.0)
	_check(not bool(st.get("flooded", false)), "Valve should drain the works again")
	_check((rt.raft as Node3D).position.y < 0.5, "Drained raft should sink again")
	_check((rt.bulkhead as StaticBody3D).collision_layer == 0, "Drained bulkhead should reopen")

	# =========================================================================
	# PASS 2: Solution 1 (hydraulic) — flood -> ride raft -> strike seal.
	# =========================================================================
	var st_a := _mount({})
	await _frames(2)
	var rt_a := Works.runtime(game)
	_place(Works.VALVE_POS + Vector3(0.0, 0.05, 0.0))
	Works.interact(game, true)
	_step_for(st_a, 3.0)
	_check(bool(st_a.get("flooded", false)), "Solution 1 requires flooding")
	_check(Works._turbine_charged(st_a), "Flooding should charge the turbine")
	# On the balcony, the charged seal is strikable.
	_place(Works.SEAL_POS + Vector3(0.0, 0.05, 0.0))
	_check(Works.interact(game, false).contains("STRIKE"), "Charged West Seal should be strikable")
	Works.interact(game, true)
	_check(bool(st_a.get("works_done", false)), "Striking the charged seal must set st.works_done = true")
	_check(Works.guide(st_a).text.contains("HUB"), "Completed guide should point back to the hub")

	# Seal is unpowered while drained with no conduit charge.
	var st_b := _mount({})
	await _frames(2)
	_place(Works.SEAL_POS + Vector3(0.0, 0.05, 0.0))
	_check(Works.interact(game, false).contains("UNPOWERED"), "Uncharged West Seal should report UNPOWERED")
	Works.interact(game, true)
	_check(not bool(st_b.get("works_done", false)), "Uncharged seal must not open")

	# =========================================================================
	# PASS 3: Solution 2 (electric + counterweight) — drain, zap, weight the pan.
	# =========================================================================
	var st_c := _mount({})
	await _frames(2)
	var rt_c := Works.runtime(game)
	_check(not bool(st_c.get("flooded", false)), "Solution 2 starts drained")
	# Walk into the West Chamber and zap the Voltaic Conduit.
	var conduit: Node3D = rt_c.get("conduit")
	_check(is_instance_valid(conduit), "Voltaic conduit missing from West Chamber")
	game._activate_voltaic_conduit(conduit)
	_step_for(st_c, 0.3)
	_check(bool(st_c.get("conduit_powered", false)), "Zapping the conduit must set st.conduit_powered")
	_check(Works._turbine_charged(st_c), "Conduit should charge the turbine while drained")
	_check(not bool(st_c.get("pan_weighted", false)), "Raft should still be down before weighting the pan")
	# Push the ballast onto the counterweight pan (winch raises the raft dry).
	var weight: RigidBody3D = rt_c.get("weight")
	weight.linear_velocity = Vector3.ZERO
	weight.global_position = Works.PAN_POS + Vector3(0.0, 0.7, 0.0)
	_step_for(st_c, 3.0)
	_check(bool(st_c.get("pan_weighted", false)), "Ballast on the pan should set st.pan_weighted")
	_check((rt_c.raft as Node3D).position.y > 2.0, "Counterweight should raise the raft while drained (y=%.2f)" % (rt_c.raft as Node3D).position.y)
	# Ride up and strike the seal.
	_place(Works.SEAL_POS + Vector3(0.0, 0.05, 0.0))
	Works.interact(game, true)
	_check(bool(st_c.get("works_done", false)), "Solution 2 (electric + counterweight) must set works_done")

	# =========================================================================
	# PASS 4: optional secret — the Pressure-Keeper's Reliquary (drained only).
	# =========================================================================
	var st_d := _mount({})
	await _frames(2)
	var rt_d := Works.runtime(game)
	var bar: RigidBody3D = rt_d.get("secret_bar")
	_check(is_instance_valid(bar), "Secret barricade missing")
	var flasks_before := game.flasks
	game._smash_pot(bar)
	await _frames(2)
	_check(not is_instance_valid(bar) or bar.is_queued_for_deletion(), "Secret barricade should shatter")
	_place(Works.SECRET_POS + Vector3(0.0, 0.05, 1.6))
	_check(Works.interact(game, false).contains("RELIQUARY"), "Reliquary prompt missing")
	Works.interact(game, true)
	_check(bool(st_d.get("works_secret", false)), "Opening reliquary must set st.works_secret = true")
	_check(game.flasks == flasks_before + 1, "Reliquary should grant +1 flask")
	_check((rt_d.secret_lid as Node3D).rotation.z < -0.9, "Reliquary lid should open visually")

	# =========================================================================
	# PASS 5: JSON save/reload persistence.
	# =========================================================================
	var st_e := {"works_done": true, "works_secret": true, "flooded": false, "conduit_powered": true, "pan_weighted": true, "valve_used": true, "dead": [], "taken": [], "broken": []}
	var saved := _json_roundtrip(st_e)
	_mount(saved)
	await _frames(2)
	var rt_e := Works.runtime(game)
	_check(bool(saved.get("works_done", false)) and bool(saved.get("works_secret", false)), "Saved flags lost in reload")
	_check((rt_e.secret_lid as Node3D).rotation.z < -0.9, "Reloaded reliquary lid should stay open")
	_check(Works.guide(saved).text.contains("HUB"), "Reloaded completed guide should point to hub")

	if failures.is_empty():
		print("CATHEDRAL WORKS PASS: contract, footprint, drained/flooded routes, no-drowning, both solutions, secret, save restore")
		quit(0)
	else:
		printerr("CATHEDRAL WORKS FAILED (%d failure(s))" % failures.size())
		quit(1)
