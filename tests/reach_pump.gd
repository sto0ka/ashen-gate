extends SceneTree

## Standalone headless verification for Chapter VIII — The Grey Reach (East District:
## The Old Sluice-Pump Works, scripts/chapters/reach_pump.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) .tools/Godot_v4.7.2-stable_linux.x86_64 \
##       --headless --path . --script tests/reach_pump.gd

const L = preload("res://scripts/level_builder.gd")
const Pump = preload("res://scripts/chapters/reach_pump.gd")

const TICK := 1.0 / 60.0
const CID := "ch8_reach"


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
		printerr("REACH PUMP TEST TIMEOUT")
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
	level.name = "ReachPumpTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = CID
	game.level_states[CID] = initial_st

	# Parent supplies continuous solid ground at y = 0 across the district and surrounding lowlands
	L.box(level, "parent_ground_y0", Vector3(33.0, -0.5, -4.0), Vector3(72.0, 1.0, 80.0), game.mats.floor, true)

	Pump.build(game, level, initial_st)
	game.hp = game.max_hp
	game.mana = game.max_mana
	game.hurt_cooldown = 0.0
	return initial_st


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _step_for(st: Dictionary, seconds: float, phase: String = "calm") -> void:
	var n := int(ceil(seconds / TICK))
	for _i in n:
		Pump.step(game, st, TICK, phase)


func _walk(from: Vector3, to: Vector3, st: Dictionary, phase: String = "calm", max_steps: int = 340) -> Vector3:
	_place(from)
	for _i in max_steps:
		await physics_frame
		Pump.step(game, st, TICK, phase)
		var pos := game.player.global_position
		var flat := Vector3(to.x - pos.x, 0.0, to.z - pos.z)
		if flat.length() < 0.35:
			break
		var dir := flat.normalized()
		var vy := -0.45 if game.player.is_on_floor() else game.player.velocity.y - 18.0 * TICK
		game.player.velocity = Vector3(dir.x * 6.4, vy, dir.z * 6.4)
		game.player.move_and_slide()
	return game.player.global_position


func _has_roof_overhead(pos: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.level_root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 1.4, 0.0), pos + Vector3(0.0, 18.0, 0.0), L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return not space.intersect_ray(q).is_empty()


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
			if min_x < Pump.X_MIN - 0.02 or max_x > Pump.X_MAX + 0.02 or min_z < Pump.Z_MIN - 0.02 or max_z > Pump.Z_MAX + 0.02:
				ok = false
				printerr("  Solid body outside footprint x 17..49 z -26..18: ", sb.name, " x=[%.2f..%.2f] z=[%.2f..%.2f]" % [min_x, max_x, min_z, max_z])
	_check(ok, "All StaticBody3D solids must stay strictly inside x 17..49, z -26..18")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await _frames(3)

	# =========================================================================
	# PASS 1: Footprint, open 4-side perimeter, storm shelter roof & phases,
	#         puddles, elevated routes, optional stash, Mire-Vortex anomaly
	#         (hazard, bolt-trip, enemy kill), Solution A (counterweight),
	#         Tuning Reed (st.reed_done = true), and JSON reload persistence.
	# =========================================================================
	var st := _mount({})
	await _frames(2)

	var rt := Pump.runtime(game)
	_check(not rt.is_empty(), "Runtime metadata missing after build")
	_check_no_cycles(rt, game.level_root, game, st)
	_check_footprint(rt.holder)

	# Guide defaults on empty state
	var g0 := Pump.guide({})
	_check(g0.has("text") and g0.has("target") and g0.target is Vector3, "guide({}) must return {text, target}")
	_check(str(g0.text).contains("WHEEL"), "Initial guide should point to the Water Wheel")

	# Stray prompt outside district
	_place(Vector3(10.0, 0.05, 16.0))
	_check(Pump.interact(game, false) == "", "interact() outside district must return empty string")

	# 1. Open approach from all four sides (SW, West, South, East, North)
	var sw_end := await _walk(Vector3(14.5, 0.05, 15.5), Vector3(21.5, 0.05, 12.0), st)
	_check(sw_end.x > 20.5 and sw_end.z < 13.0, "SW approach blocked (stopped at %s)" % sw_end)
	_check(bool(st.get("pump_entered", false)), "Entering from SW should trigger arrival beat")

	var w_end := await _walk(Vector3(14.5, 0.05, 11.5), Vector3(20.5, 0.05, 11.5), st)
	_check(w_end.x > 19.5, "West-south perimeter blocked (stopped at %s)" % w_end)

	var wn_end := await _walk(Vector3(14.5, 0.05, -18.5), Vector3(21.5, 0.05, -18.5), st)
	_check(wn_end.x > 20.5, "West-north perimeter blocked (stopped at %s)" % wn_end)

	var s_end := await _walk(Vector3(33.0, 0.05, 20.5), Vector3(33.0, 0.05, 13.5), st)
	_check(s_end.z < 14.5, "South perimeter blocked (stopped at %s)" % s_end)

	var e_end := await _walk(Vector3(51.5, 0.05, 11.5), Vector3(44.5, 0.05, 11.5), st)
	_check(e_end.x < 45.5, "East perimeter blocked (stopped at %s)" % e_end)

	var n_end := await _walk(Vector3(33.0, 0.05, -28.5), Vector3(33.0, 0.05, -21.5), st)
	_check(n_end.z > -22.5, "North perimeter blocked (stopped at %s)" % n_end)

	# 2. Puddles registered in game.wet_zones
	_check(game.wet_zones.size() >= 4, "Expected 4 puddles in game.wet_zones (got %d)" % game.wet_zones.size())
	for pspec: Dictionary in Pump.PUDDLES:
		_check(game._is_wet_landing(pspec.pos), "Puddle '%s' not recognized as wet landing" % str(pspec.id))

	# 3. Engineer's Field Log at SW Valve Shed
	_place(Pump.LOG_POS + Vector3(1.0, 0.05, 0.4))
	_check(Pump.interact(game, false).contains("LOG"), "Field log prompt missing")
	Pump.interact(game, true)
	_check(bool(st.get("pump_log_read", false)), "Reading field log did not record state")

	# 4. Solid storm shelter roofs & Pump House walk-in doorways (South, North, West-S, West-N)
	for inside_pt: Vector3 in [
		Vector3(41.6, 0.05, 2.0),
		Vector3(41.6, 0.05, -3.5),
		Vector3(41.6, 0.05, -9.5),
		Vector3(39.0, 0.05, -1.0),
		Vector3(44.2, 0.05, -6.0),
		Vector3(21.8, 0.05, 5.9), # Secondary SW Valve Shed roof
	]:
		_check(_has_roof_overhead(inside_pt), "Shelter point %s lacks solid LAYER_WORLD roof overhead" % inside_pt)
	for outdoor_pt: Vector3 in [
		Vector3(20.0, 0.05, 14.0),
		Vector3(32.0, 0.05, 7.0),
		Vector3(41.6, Pump.ROOF_Y + 0.1, -3.5),
	]:
		_check(not _has_roof_overhead(outdoor_pt), "Outdoor point %s unexpectedly blocked overhead" % outdoor_pt)

	var ph_s := await _walk(Vector3(41.6, 0.05, 8.0), Vector3(41.6, 0.05, 2.5), st)
	_check(ph_s.z < 3.2, "Pump House South doorway blocked (stopped at %s)" % ph_s)
	var ph_n := await _walk(Vector3(41.6, 0.05, -15.0), Vector3(41.6, 0.05, -9.8), st)
	_check(ph_n.z > -10.5, "Pump House North doorway blocked (stopped at %s)" % ph_n)
	var ph_ws := await _walk(Vector3(35.0, 0.05, 2.6), Vector3(40.0, 0.05, 2.6), st)
	_check(ph_ws.x > 39.2, "Pump House West-South doorway blocked (stopped at %s)" % ph_ws)
	var ph_wn := await _walk(Vector3(35.0, 0.05, -10.2), Vector3(40.0, 0.05, -10.2), st)
	_check(ph_wn.x > 39.2, "Pump House West-North doorway blocked (stopped at %s)" % ph_wn)

	# Storm phase ambience reacts without applying duplicate storm damage
	_place(Vector3(20.0, 0.05, 14.0))
	var hp_before_storm := game.hp
	_step_for(st, 0.5, "calm")
	var e_calm := (rt.shelter_lights[0] as OmniLight3D).light_energy
	_step_for(st, 0.5, "warning")
	_check(bool(rt.storm_warned), "Warning phase should trigger storm shelter callout")
	_step_for(st, 0.5, "storm")
	var e_storm := (rt.shelter_lights[0] as OmniLight3D).light_energy
	_check(e_storm > e_calm, "Shelter beacon lights should brighten during storm (calm=%.2f, storm=%.2f)" % [e_calm, e_storm])
	_check(game.hp == hp_before_storm, "District must not apply storm damage itself (parent handles storm damage)")
	_step_for(st, 0.2, "calm")

	# 5. Reed Casing locked before wheel is freed; wheel does not spin
	_place(Pump.REED_POS + Vector3(0.0, 0.05, 1.5))
	_check(Pump.interact(game, false).contains("SEALED"), "Reed casing should report SEALED while wheel is jammed")
	Pump.interact(game, true)
	_check(not bool(st.get("reed_done", false)), "Reed claimed while wheel still jammed")
	_step_for(st, 1.0, "calm")
	_check(absf((rt.wheel as Node3D).rotation.x) < 0.08, "Jammed wheel should only shudder, not spin freely")

	# 6. Elevated Routes: West Stair -> Cistern Platform -> North Catwalk -> NE Stair
	var up_west := await _walk(Vector3(20.2, 0.05, 2.0), Vector3(20.2, Pump.MID_Y + 0.05, -8.5), st)
	_check(up_west.z < -7.6 and absf(up_west.y - Pump.MID_Y) < 0.35, "West Sluice Stair failed to reach y=3.6 (at %s)" % up_west)
	var cat_e := await _walk(Vector3(24.8, Pump.MID_Y + 0.05, -15.2), Vector3(41.4, Pump.MID_Y + 0.05, -15.2), st)
	_check(cat_e.x > 40.5 and absf(cat_e.y - Pump.MID_Y) < 0.35, "North Iron Pipe Catwalk blocked (at %s)" % cat_e)
	var ne_down := await _walk(Vector3(41.4, Pump.MID_Y + 0.05, -15.5), Vector3(41.4, 0.05, -24.8), st)
	_check(ne_down.z < -23.5 and absf(ne_down.y) < 0.35, "NE Descent Stair failed to reach y=0 (at %s)" % ne_down)

	# 7. Elevated Routes: East Exterior Stair -> Pump House Roof -> Pipe-Bridge -> Optional Stash
	var e_mid := await _walk(Vector3(47.15, 0.05, 8.2), Vector3(47.15, 3.05, -1.2), st)
	_check(e_mid.z < -0.5 and absf(e_mid.y - 3.0) < 0.4, "East Exterior lower stair failed (at %s)" % e_mid)
	var e_top := await _walk(e_mid, Vector3(47.15, Pump.ROOF_Y + 0.05, -10.4), st)
	_check(e_top.z < -9.5 and absf(e_top.y - Pump.ROOF_Y) < 0.4, "East Exterior upper stair failed (at %s)" % e_top)
	var on_roof := await _walk(e_top, Vector3(38.5, Pump.ROOF_Y + 0.05, -11.8), st)
	_check(on_roof.x < 39.2 and absf(on_roof.y - Pump.ROOF_Y) < 0.4, "Pump House Roof entry blocked (at %s)" % on_roof)
	var bridge_end := await _walk(on_roof, Vector3(25.2, Pump.ROOF_Y + 0.05, -12.0), st)
	_check(bridge_end.x < 26.0 and absf(bridge_end.y - Pump.ROOF_Y) < 0.4, "High Pipe-Bridge failed to reach Cistern Crown (at %s)" % bridge_end)

	# Stash blocked by rotten barricade until smashed, then claimable with real rewards
	var blocked_stash := await _walk(Vector3(25.2, Pump.ROOF_Y + 0.05, -13.1), Vector3(21.5, Pump.ROOF_Y + 0.05, -13.1), st)
	_check(blocked_stash.x > 24.4, "Rotten barricade should block stash before smashing (stopped at %s)" % blocked_stash)
	var stash_bar: RigidBody3D = rt.get("stash_bar")
	_check(is_instance_valid(stash_bar), "Stash barricade missing")
	game._smash_pot(stash_bar)
	await _frames(2)
	var in_loft := await _walk(Vector3(25.2, Pump.ROOF_Y + 0.05, -13.4), Vector3(21.8, Pump.ROOF_Y + 0.05, -13.4), st)
	_check(in_loft.x < 22.6, "Could not enter Cistern Crown Loft after smashing barricade (at %s)" % in_loft)
	var max_hp_before := game.max_hp
	var flasks_before := game.flasks
	_place(Pump.STASH_POS + Vector3(1.1, 0.05, 0.0))
	_check(Pump.interact(game, false).contains("CACHE"), "Stash prompt missing")
	Pump.interact(game, true)
	_check(bool(st.get("pump_stash", false)), "Stash did not set st.pump_stash")
	_check(game.max_hp == max_hp_before + 15, "Stash did not grant +15 max HP")
	_check(game.flasks == flasks_before + 1, "Stash did not grant +1 flask")
	_check((rt.stash_lid as Node3D).rotation.z > 1.0, "Stash lid did not open visually")

	# 8. Mire-Vortex Anomaly: player danger, STALKER bolt-trip cooldown, storm scaling, enemy kill!
	_place(Pump.ANOMALY_POS + Vector3(0.5, 0.05, 0.0))
	game.hp = game.max_hp
	game.hurt_cooldown = 0.0
	var hp_pre_anom := game.hp
	_step_for(st, 0.2, "calm")
	_check(rt.anomaly_state == "charge", "Anomaly should enter 'charge' telegraph on player entry")
	_step_for(st, Pump.ANOMALY_CHARGE_TIME + 0.1, "calm")
	_check(game.hp < hp_pre_anom, "Anomaly burst should damage a careless player inside core radius")
	_check(rt.anomaly_state == "cooldown", "Anomaly should enter cooldown after discharge")
	var cool_calm := float(rt.anomaly_timer)
	_place(Vector3(18.0, 0.05, 14.0))
	_step_for(st, cool_calm + 0.2, "calm")
	_check(rt.anomaly_state == "idle", "Anomaly should re-arm after cooldown")

	# STALKER bolt-trip in storm phase: bolt triggers charge -> burst -> shorter storm cooldown!
	var fake_bolt := Node3D.new()
	game.level_root.add_child(fake_bolt)
	fake_bolt.global_position = Pump.ANOMALY_POS + Vector3(0.0, 1.0, 0.0)
	game.bolts.append({"node": fake_bolt, "kind": "arbalest", "velocity": Vector3(0, 0, -20), "life": 1.0})
	_step_for(st, 0.1, "storm")
	_check(rt.anomaly_state == "charge", "Spell bolt should trip Mire-Vortex anomaly")
	game.bolts.clear()
	fake_bolt.queue_free()
	_step_for(st, Pump.ANOMALY_CHARGE_TIME + 0.05, "storm")
	var cool_storm := float(rt.anomaly_timer)
	_check(cool_storm < cool_calm - 1.5, "Storm phase should accelerate anomaly recharge (calm=%.2f, storm=%.2f)" % [cool_calm, cool_storm])
	_step_for(st, cool_storm + 0.2, "calm")
	_check(rt.anomaly_state == "idle", "Anomaly should re-arm cleanly after storm cooldown")

	# Weaponizing Mire-Vortex against enemies (kills Shrieker & rips Executioner's shield!)
	var shr: CharacterBody3D = null
	var exe: CharacterBody3D = null
	for e: CharacterBody3D in game.enemies:
		if str(e.get_meta("id", "")) == "reach_pump_shr_0":
			shr = e
		elif str(e.get_meta("id", "")) == "reach_pump_exe_0":
			exe = e
	_check(is_instance_valid(shr) and is_instance_valid(exe), "Expected Shrieker and Executioner enemies spawned")
	var exe_hp_before := int(exe.get_meta("hp", 0))
	shr.global_position = Pump.ANOMALY_POS + Vector3(1.2, 0.05, 0.0)
	exe.global_position = Pump.ANOMALY_POS + Vector3(-1.4, 0.05, 0.8)
	_step_for(st, 0.15, "calm")
	_check(rt.anomaly_state == "charge", "Enemies entering anomaly should trigger charge")
	_step_for(st, Pump.ANOMALY_CHARGE_TIME + 0.1, "calm")
	_check(not game.enemies.has(shr), "Mire-Vortex burst should slay Shrieker lured into ring")
	_check(not game.enemies.has(exe) or int(exe.get_meta("hp", 999)) < exe_hp_before, "Mire-Vortex should heavily damage/kill armored Executioner")
	_check(int(st.get("anomaly_kills", 0)) >= 1, "Anomaly kill counter should increment")

	# 9. Solution A: Recall winch + Ballast Weight onto West Counterweight Pan -> Tuning Reed!
	var w0: RigidBody3D = rt.weights[0]
	w0.global_position = Vector3(26.0, 0.6, 5.0)
	_place(Pump.RECALL_POS + Vector3(0.0, 0.05, 0.8))
	_check(Pump.interact(game, false).contains("WINCH"), "Recall winch prompt missing")
	Pump.interact(game, true)
	_check(w0.global_position.distance_to(Pump.WEIGHT_TOP_START) < 0.5, "Recall winch did not return ballast weight")

	w0.linear_velocity = Vector3.ZERO
	w0.global_position = Pump.PAN_POS + Vector3(0.0, 0.6, 0.0)
	_step_for(st, 0.4, "calm")
	_check(bool(st.get("wheel_freed", false)), "Counterweight pan did not free the Water Wheel")
	_check(str(st.get("wheel_method", "")) == "counterweight", "Expected wheel_method='counterweight'")
	_check((rt.water_stream as Node3D).visible, "Sluice water cascade should appear when wheel is freed")
	_step_for(st, 1.2, "calm")
	_check((rt.wheel as Node3D).rotation.x > 0.6, "Freed Water Wheel should visibly rotate")
	_check(Pump.guide(st).text.contains("TUNING REED"), "Guide after freeing wheel should point to Tuning Reed")

	# Claim Tuning Reed -> sets st.reed_done = true
	_place(Pump.REED_POS + Vector3(0.0, 0.05, 1.5))
	_check(Pump.interact(game, false).contains("TAKE TUNING REED"), "Reed pickup prompt missing")
	Pump.interact(game, true)
	_check(bool(st.get("reed_done", false)), "Claiming reed must set st.reed_done = true")
	_check(not (rt.reed_node as Node3D).visible, "Reed visual should disappear once claimed")
	var g_done := Pump.guide(st)
	_check(str(g_done.text).contains("LISTENING STATION") and (g_done.target as Vector3).z < -24.0, "Post-reed guide should direct north to listening station")

	# JSON save/reload persistence check
	var saved := _json_roundtrip(st)
	_mount(saved)
	await _frames(2)
	var rt_re := Pump.runtime(game)
	_check(bool(saved.get("reed_done", false)) and bool(saved.get("pump_stash", false)), "Saved flags lost in reload")
	_check(not (rt_re.reed_node as Node3D).visible and (rt_re.water_stream as Node3D).visible, "Reloaded state did not restore wheel/reed visuals")
	_check((rt_re.stash_lid as Node3D).rotation.z > 1.0, "Reloaded state did not keep stash lid open")

	# =========================================================================
	# PASS 2: Solution B (Brake Pawl Shatter via Frost / Arbalest bolt)
	# =========================================================================
	var st_b := _mount({})
	await _frames(2)
	var bolt_node := Node3D.new()
	game.level_root.add_child(bolt_node)
	bolt_node.global_position = Pump.BRAKE_POS + Vector3(0.0, 0.0, 0.6)
	game.bolts.append({"node": bolt_node, "kind": "frost", "velocity": Vector3(0.0, 0.0, -24.0), "life": 1.0})
	_step_for(st_b, 0.1, "calm")
	_check(bool(st_b.get("wheel_freed", false)), "Frost/spell bolt hitting BRAKE_POS should free Water Wheel")
	_check(str(st_b.get("wheel_method", "")) == "brake_release", "Expected wheel_method='brake_release' via bolt")
	_place(Pump.REED_POS + Vector3(0.0, 0.05, 1.5))
	Pump.interact(game, true)
	_check(bool(st_b.get("reed_done", false)), "Solution B (bolt) should unlock Tuning Reed and set st.reed_done=true")

	# =========================================================================
	# PASS 3: Solution B (Manual Roof Overhang Pry [E])
	# =========================================================================
	var st_c := _mount({})
	await _frames(2)
	_place(Pump.BRAKE_USE_POS + Vector3(0.0, 0.05, 0.0))
	_check(Pump.interact(game, false).contains("BRAKE PAWL"), "Roof overhang brake pry prompt missing")
	Pump.interact(game, true)
	_check(bool(st_c.get("wheel_freed", false)) and str(st_c.get("wheel_method", "")) == "brake_release", "Manual roof pry should free Water Wheel")

	if failures.is_empty():
		print("REACH PUMP PASS: footprint, 4-side open perimeter, shelter roofs & storm phases, puddles, elevated routes, stash, Mire-Vortex anomaly, both puzzle solutions, st.reed_done, save restore")
		quit(0)
	else:
		printerr("REACH PUMP FAILED (%d failure(s))" % failures.size())
		quit(1)
