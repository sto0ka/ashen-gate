extends SceneTree

## Isolated verification for Chapter VII Relay Exchange spatial blowback cues &
## Dot Ferrance's upstream Dispatch pressure-dump warning.
##
## Headless run:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/relay_pressure.gd
## Render check (OpenGL compatibility under Xvfb):
##   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a ./run.sh --rendering-method gl_compatibility --script tests/relay_pressure.gd

const L = preload("res://scripts/level_builder.gd")
const Exchange = preload("res://scripts/chapters/relay_exchange.gd")
const Pressure = preload("res://scripts/chapters/relay_pressure.gd")
const Audio3DScript = preload("res://scripts/audio_3d.gd")

const DT := 1.0 / 60.0
const CID := "ch7_relay"


class Ear extends "res://scripts/audio_3d.gd":
	var events: Array = []
	var sim_time := 0.0

	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass

	func play_2d(_cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		pass

	func play_at(
		_parent: Node3D,
		cue: String,
		pos: Vector3,
		pitch: float = 1.0,
		distance: float = 30.0,
		volume: float = -6.0
	) -> void:
		events.append({
			"cue": cue,
			"pos": pos,
			"pitch": pitch,
			"distance": distance,
			"vol_db": volume,
			"time": sim_time,
		})

	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass


class TestGame extends "res://scripts/main.gd":
	var ear: Ear

	func _setup_audio() -> void:
		ear = Ear.new()
		audio_3d = ear
		add_child(audio_3d)


var game: TestGame
var ear: Ear
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(150.0, true, false, true).timeout.connect(func() -> void:
		printerr("RELAY PRESSURE TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func _supported_cues() -> Dictionary:
	var out := {}
	for n: String in Audio3DScript.WAV_NAMES:
		out[n] = true
	for n: String in Audio3DScript.SYNTH_LENGTHS:
		out[n] = true
	for n: String in Audio3DScript.STORY_LENGTHS:
		out[n] = true
	return out


func _count_colliders(node: Node) -> int:
	var n := 0
	if node is CollisionObject3D or node is CollisionShape3D or node is Area3D:
		n += 1
	for child: Node in node.get_children():
		n += _count_colliders(child)
	return n


func _check_no_cycles(dict: Dictionary, root_node: Node3D, g: Node, st: Dictionary, tag: String) -> void:
	for k: Variant in dict.keys():
		var v: Variant = dict[k]
		_check(
			not is_same(v, root_node) and not is_same(v, g) and not is_same(v, st),
			"%s[%s] must not reference root/game/st" % [tag, str(k)]
		)


func _mount(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.level_root.free()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.level_root.set_meta("chapter_id", CID)
	game.add_child(game.level_root)
	game.chapter_id = CID
	game.level_states[CID] = state.duplicate(true)
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.shootable_targets.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	game.fonts.clear()
	game.inscriptions.clear()
	game.npc_nodes.clear()
	game.noise_events.clear()
	game.held_body = null
	game.hp = game.max_hp
	game.hurt_cooldown = 0.0
	game.camera_shake = 0.0
	game.flash = 0.0
	L.slab(game.level_root, "stub_south_approach", Rect2(-5.0, 2.0, 10.0, 6.0), 0.0, game.mats.stone, 0.9)
	L.slab(game.level_root, "stub_east_approach", Rect2(24.0, -27.0, 6.0, 10.0), 0.0, game.mats.stone, 0.9)
	var st: Dictionary = game._state()
	Exchange.build(game, game.level_root, st)
	_place(Vector3(0.0, 0.05, -6.0))
	ear.events.clear()
	ear.sim_time = 0.0
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _step_for(st: Dictionary, seconds: float) -> void:
	var frames := maxi(1, roundi(seconds / DT))
	for _i in frames:
		ear.sim_time += DT
		Exchange.step(game, st, DT)


func _walk_north_lane(from_x: float, to_x: float, st: Dictionary) -> Dictionary:
	_place(Vector3(from_x, Exchange.HIGH_Y + 0.05, -39.0))
	var start_hp := int(game.hp)
	var player: CharacterBody3D = game.player
	for _tick in 180:
		await physics_frame
		ear.sim_time += DT
		Exchange.step(game, st, DT)
		var dx := to_x - player.global_position.x
		if absf(dx) < 0.25:
			break
		player.velocity = Vector3(signf(dx) * 5.2, -0.5 if player.is_on_floor() else player.velocity.y - 0.32, 0.0)
		player.move_and_slide()
	return {
		"reached": absf(player.global_position.x - to_x) < 0.5,
		"hurt": int(game.hp) < start_hp,
		"end_x": player.global_position.x,
		"hp": int(game.hp),
	}


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	ear = game.ear
	await _frames(3)

	var valid_cues := _supported_cues()

	# =========================================================================
	# 1. NORMAL MANUAL ROUTE (drill_helped == false):
	#    Zero collisions, grounded decals, no cycles, no st mutation,
	#    rattling pipework + condensation + directional sound before blowback.
	# =========================================================================
	var st := _mount({"shift_done": true})
	await _frames(2)

	var holder: Node3D = game.level_root.get_node_or_null(Pressure.CONTAINER_NAME) as Node3D
	_check(is_instance_valid(holder), "relay_pressure container should mount under level_root")
	_check(game.level_root.has_meta(Pressure.META_KEY), "level_root should hold relay_pressure metadata")
	var rig: Dictionary = game.level_root.get_meta(Pressure.META_KEY)
	_check_no_cycles(rig, game.level_root, game, st, "relay_pressure")
	_check(_count_colliders(holder) == 0, "relay_pressure must add zero collision bodies/shapes/areas")
	_check(not (rig.dot_root as Node3D).visible, "Dot upstream station must stay hidden when drill_helped is false")

	# Verify floor condensation slicks rest on solid geometry (South Catch Grate & North Gallery).
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for spot: Array in [
		["lower_slick_center", Vector3(-1.2, 0.0, -12.75)],
		["lower_slick_west", Vector3(-4.2, 0.0, -12.75)],
		["lower_slick_east", Vector3(1.8, 0.0, -12.75)],
		["north_slick_west", Vector3(-6.5, Exchange.HIGH_Y, -39.0)],
		["north_slick_east", Vector3(6.5, Exchange.HIGH_Y, -39.0)],
	]:
		var p: Vector3 = spot[1]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p - Vector3.UP * 0.5, 1))
		_check(not hit.is_empty(), "%s must sit on solid floor geometry" % spot[0])

	# Guide untouched (no extra objectives).
	var g0 := Exchange.guide(st)
	_check(str(g0.text).contains("WEST PAN") or str(g0.text).contains("CONDENSER"), "guide() must remain unchanged (no extra objectives)")

	# Step through one full normal cycle (9.6s) and capture phase transitions, rattle, condensation, louvers & audio.
	_place(Vector3(-2.0, 0.05, -8.5))
	var st_before := JSON.stringify(st)
	game.noise_events.clear()
	ear.events.clear()
	ear.sim_time = 0.0

	# Calm sample (t = 1.5s)
	_step_for(st, 1.5)
	_check(Pressure.current_phase(game, st) == "calm", "t=1.5s normal should be calm (got %s)" % Pressure.current_phase(game, st))
	var calm_rattle := float(rig.last_rattle_offset)
	var calm_louver := float(rig.last_louver_angle)
	var calm_warn_u := float((rig.lower_shader_mats[0] as ShaderMaterial).get_shader_parameter("warning_mix"))
	_check(not Pressure.is_blowback_active(game, st), "blowback must be inactive in calm")

	# Advance to t = 3.4s (still calm when drill_helped == false — no upstream phase!)
	_step_for(st, 1.9)
	_check(Pressure.current_phase(game, st) == "calm", "t=3.4s normal must still be calm, never upstream (got %s)" % Pressure.current_phase(game, st))

	# Warning sample (advance to t = 6.2s, deep into warning before blowback at 6.8s)
	var peak_warn_rattle := 0.0
	for _i in roundi(2.8 / DT):
		ear.sim_time += DT
		Exchange.step(game, st, DT)
		if Pressure.current_phase(game, st) == "warning":
			peak_warn_rattle = maxf(peak_warn_rattle, float(rig.last_rattle_offset))
	_check(Pressure.current_phase(game, st) == "warning", "t=6.2s normal should be warning (got %s)" % Pressure.current_phase(game, st))
	_check(not Pressure.is_blowback_active(game, st), "blowback must still be inactive during advance warning")
	var warn_louver := float(rig.last_louver_angle)
	var warn_u := float((rig.lower_shader_mats[0] as ShaderMaterial).get_shader_parameter("warning_mix"))
	var warn_blow_u := float((rig.lower_shader_mats[0] as ShaderMaterial).get_shader_parameter("blowback_mix"))

	_check(peak_warn_rattle > calm_rattle + 0.012, "pipework should visibly rattle in warning (calm=%.4f warn=%.4f)" % [calm_rattle, peak_warn_rattle])
	_check(warn_louver > calm_louver + 0.35, "north louvers should chatter open in warning (calm=%.2f warn=%.2f)" % [calm_louver, warn_louver])
	_check(warn_u > calm_warn_u + 0.55 and warn_blow_u < 0.15, "condensation warning_mix should climb cleanly before blowback (warn=%.2f blow=%.2f)" % [warn_u, warn_blow_u])

	# Verify directional spatial warning audio fired BEFORE blowback started, and no Dot upstream cue fired.
	var warn_cues_before_blow := ear.events.duplicate()
	_check(warn_cues_before_blow.size() >= 1, "advance warning should emit spatial pipework sound before blowback")
	for ev: Dictionary in warn_cues_before_blow:
		_check(ev.cue != "vo_chime_echo", "normal route must not emit Dot's upstream chime")
		_check((ev.pos as Vector3).z < -10.0, "lower warning sound should emanate from sump/condenser pipework (z=%.1f)" % (ev.pos as Vector3).z)

	# Blowback sample (advance to t = 8.0s)
	_step_for(st, 1.8)
	_check(Pressure.current_phase(game, st) == "blowback", "t=8.0s normal should be blowback (got %s)" % Pressure.current_phase(game, st))
	_check(Pressure.is_blowback_active(game, st), "blowback must be active at t=8.0s")
	var blow_louver := float(rig.last_louver_angle)
	var blow_u := float((rig.lower_shader_mats[0] as ShaderMaterial).get_shader_parameter("blowback_mix"))
	_check(blow_louver > warn_louver + 0.25, "north louvers should fling wide in blowback (warn=%.2f blow=%.2f)" % [warn_louver, blow_louver])
	_check(blow_u > 0.70, "condensation shader blowback_mix should peak in blowback (got %.2f)" % blow_u)

	# Complete cycle + second cycle for audio anti-spam verification.
	_step_for(st, 11.2)
	_check(JSON.stringify(st) == st_before, "Pressure.step must never mutate st")
	_check(game.noise_events.is_empty(), "Pressure.step must never emit noise_events")

	var min_gap := INF
	var last_seen_by_cue := {}
	var same_cue_ok := true
	for i in ear.events.size():
		var ev: Dictionary = ear.events[i]
		_check(valid_cues.has(ev.cue), "emitted cue '%s' must exist in Audio3D" % ev.cue)
		if i > 0:
			min_gap = minf(min_gap, float(ev.time) - float(ear.events[i - 1].time))
		if last_seen_by_cue.has(ev.cue):
			if float(ev.time) - float(last_seen_by_cue[ev.cue]) < Pressure.SAME_CUE_GAP - 0.05:
				same_cue_ok = false
		last_seen_by_cue[ev.cue] = float(ev.time)
	_check(ear.events.size() >= 4 and ear.events.size() <= 10, "two normal cycles should emit restrained audio count (got %d)" % ear.events.size())
	_check(min_gap >= Pressure.MIN_SOUND_GAP - 0.05, "strict inter-cue spacing prevents spam (min gap %.2fs)" % min_gap)
	_check(same_cue_ok, "same cue must not repeat inside SAME_CUE_GAP")

	# =========================================================================
	# 2. HAZARD FAIRNESS & NORMAL MANUAL ROUTE VIABILITY (drill_helped == false)
	# =========================================================================
	# Safe crossing across North Manifold -6.5 vent lane during calm/warning.
	var st_norm := _mount({"shift_done": true, "exchange_stabilized": true})
	await _frames(2)
	var rig_norm: Dictionary = game.level_root.get_meta(Pressure.META_KEY)
	rig_norm.cycle_t = 4.6
	var cross_warn := await _walk_north_lane(-8.4, -4.6, st_norm)
	_check(cross_warn.reached and not cross_warn.hurt, "normal route must cross North vent safely during warning (%s)" % str(cross_warn))

	# Standing in North vent lane during active blowback (t = 7.0s) hits & scalds non-lethally (hp floor = 1).
	rig_norm.cycle_t = 7.0
	game.hp = 4
	game.hurt_cooldown = 0.0
	var refs_norm: Dictionary = game.level_root.get_meta(Exchange.META_KEY)
	refs_norm.jet_push_cd = 0.0
	_place(Vector3(-6.5, Exchange.HIGH_Y + 0.05, -39.0))
	Exchange.step(game, st_norm, DT)
	_check(int(game.hp) == 1, "blowback scald must never kill — leaves 1 HP (got %d)" % int(game.hp))
	_check(game.player.velocity.length() > 1.5, "active blowback must physically push the player")

	# Repeated hits inside cooldown suppress audio & message spam.
	ear.events.clear()
	game.hurt_cooldown = 0.0
	for _i in 30:
		ear.sim_time += DT
		Exchange.step(game, st_norm, DT)
	_check(ear.events.size() <= 1, "repeated blowback contact must suppress rapid audio spam (got %d)" % ear.events.size())

	# =========================================================================
	# 3. DOT'S UPSTREAM WARNING & TACTICAL ADVANTAGE (drill_helped == true)
	# =========================================================================
	var st_dot := _mount({"shift_done": true, "drill_helped": true})
	await _frames(2)
	var rig_dot: Dictionary = game.level_root.get_meta(Pressure.META_KEY)
	_check((rig_dot.dot_root as Node3D).visible, "Dot upstream station must be visible when drill_helped is true")
	_check(Pressure.warning_lead_time(true) > Pressure.warning_lead_time(false) + 2.0, "Dot upstream warning should add major advance lead time")
	_check(Pressure.safe_window_duration(true) > Pressure.safe_window_duration(false) + 0.5, "Dot pressure dump should widen safe crossing window")
	_check(Pressure.blowback_duration(true) < Pressure.blowback_duration(false) - 0.5, "Dot pressure dump should shorten dangerous blowback burst")
	_check(Pressure.blowback_damage(st_dot) < Pressure.blowback_damage({"drill_helped": false}), "Dot pressure dump should soften peak blowback scald")

	_place(Vector3(-4.5, 0.05, -3.5))
	ear.events.clear()
	ear.sim_time = 0.0

	# Calm before 2.6s
	_step_for(st_dot, 1.8)
	_check(Pressure.current_phase(game, st_dot) == "calm", "t=1.8s Dot route should be calm")
	var dot_calm_clap := float(rig_dot.last_clapper_angle)

	# Upstream warning fires at t = 2.6s (1.8s earlier than local warning at 4.4s!)
	_step_for(st_dot, 1.4) # t = 3.2s
	_check(Pressure.current_phase(game, st_dot) == "upstream", "t=3.2s Dot route should be in upstream warning (got %s)" % Pressure.current_phase(game, st_dot))
	var dot_up_clap := float(rig_dot.last_clapper_angle)
	var dot_up_u := float((rig_dot.dot_shader_mats[0] as ShaderMaterial).get_shader_parameter("upstream_mix"))
	var wave_z_mid := float(rig_dot.last_wave_z)
	_check(dot_up_clap > dot_calm_clap + 0.9, "Dot semaphore clapper should snap upright in upstream warning (calm=%.2f up=%.2f)" % [dot_calm_clap, dot_up_clap])
	_check(dot_up_u > 0.55, "Dot upstream shader uniform should ignite in upstream phase (got %.2f)" % dot_up_u)
	_check((rig_dot.dot_wave as Node3D).visible, "Traveling upstream trunk wave should be visible during upstream phase")

	# Verify distinct directional upstream chime came from Dot's South Dispatch station BEFORE local warning!
	var saw_dot_chime := false
	for ev: Dictionary in ear.events:
		if ev.cue == "vo_chime_echo":
			saw_dot_chime = true
			_check((ev.pos as Vector3).distance_to(Pressure.DOT_SOUTH_POS) < 0.5, "Lower Dot upstream cue should originate at South Dispatch tie-in (%s)" % str(ev.pos))
		_check(ev.cue != "chain_strain", "Local pipe rattle audio must not fire yet during early upstream phase")
	_check(saw_dot_chime, "Dot upstream phase should emit distinct vo_chime_echo from her station")

	# Continue to t = 4.3s -> trunk wave travels north toward North Manifold!
	_step_for(st_dot, 1.1)
	var wave_z_late := float(rig_dot.last_wave_z)
	_check(wave_z_late < wave_z_mid - 10.0, "Upstream wave should travel north along trunk (%.1f -> %.1f)" % [wave_z_mid, wave_z_late])

	# Concrete tactical advantage test at t = 6.95s:
	# Normal route is ALREADY in blowback at t = 6.95s, while Dot's route is still safely in warning until 7.4s!
	var st_dot_north := _mount({"shift_done": true, "exchange_stabilized": true, "drill_helped": true})
	await _frames(2)
	var rig_dn: Dictionary = game.level_root.get_meta(Pressure.META_KEY)
	rig_dn.cycle_t = 6.55
	var cross_dot := await _walk_north_lane(-8.4, -4.6, st_dot_north)
	_check(cross_dot.reached and not cross_dot.hurt, "Dot upstream bleed should allow safe North vent crossing through t=6.55..7.35 (%s)" % str(cross_dot))

	# Verify upper North repeater emits Dot's upstream chime from DOT_NORTH_POS when player is on North Gallery.
	ear.events.clear()
	ear.sim_time = 0.0
	rig_dn.cycle_t = 2.4
	rig_dn.cycle_index = 10
	rig_dn.sound_cooldown = 0.0
	_place(Vector3(-2.0, Exchange.HIGH_Y + 0.05, -39.0))
	_step_for(st_dot_north, 0.6)
	var saw_north_dot := false
	for ev: Dictionary in ear.events:
		if ev.cue == "vo_chime_echo" and (ev.pos as Vector3).distance_to(Pressure.DOT_NORTH_POS) < 0.5:
			saw_north_dot = true
	_check(saw_north_dot, "On North Gallery, Dot's upstream chime should localize to her North riser repeater")

	# =========================================================================
	# 4. STATE TRANSITIONS (Frozen / Stabilized / Done) & FOOTPRINT SILENCE
	# =========================================================================
	var st_tr := _mount({"shift_done": true, "drill_helped": true})
	await _frames(2)
	var rig_tr: Dictionary = game.level_root.get_meta(Pressure.META_KEY)
	_check(Exchange.freeze_at(game, Exchange.CONDENSER_POS), "Frost hook on condenser should still work cleanly")
	_check(bool(st_tr.get("exchange_frozen", false)), "Condenser freeze should set exchange_frozen")
	var fr_u := float((rig_tr.lower_shader_mats[0] as ShaderMaterial).get_shader_parameter("freeze_mix"))
	var lo_calm := float((rig_tr.lower_shader_mats[0] as ShaderMaterial).get_shader_parameter("calm_mix"))
	_check(fr_u > 0.9 and lo_calm > 0.9, "Freezing condenser should set freeze_mix=1 and lower calm_mix=1")
	_check(not (rig_tr.lower_drips as MultiMeshInstance3D).visible, "Stabilized/frozen lower drips should stop")

	# Redirect Diverter -> exchange_done = true -> ALL cues & audio silence!
	_place(Exchange.DIVERTER_POS + Vector3(0.0, 0.05, 1.3))
	Exchange.interact(game, true)
	_check(bool(st_tr.get("exchange_done", false)), "Diverter should set exchange_done")
	ear.events.clear()
	_step_for(st_tr, 11.0)
	_check(ear.events.is_empty(), "Completed Exchange must emit zero pressure audio (got %d)" % ear.events.size())
	_check(not (rig_tr.north_drips as MultiMeshInstance3D).visible, "Completed Exchange must stop North condensation drips")
	_check(float(rig_tr.last_rattle_offset) < 0.001, "Completed Exchange must stop all pipework rattle")

	# Outside Exchange footprint -> zero audio!
	var st_far := _mount({"shift_done": true, "drill_helped": true})
	await _frames(2)
	_place(Vector3(0.0, 0.05, 14.0)) # Back in Dispatch
	ear.events.clear()
	_step_for(st_far, 10.0)
	_check(ear.events.is_empty(), "Listener outside Exchange (in Dispatch) must hear zero Exchange pressure cues (got %d)" % ear.events.size())

	# =========================================================================
	# 5. REDUCED SETTINGS (reduced_motion & reduced_effects)
	# =========================================================================
	game.settings["reduced_motion"] = false
	game.settings["reduced_effects"] = false
	var st_full := _mount({"shift_done": true, "drill_helped": true})
	await _frames(2)
	var rig_full: Dictionary = game.level_root.get_meta(Pressure.META_KEY)
	_place(Vector3(-2.0, 0.05, -8.5))
	rig_full.cycle_t = 5.2
	var full_peak_rattle := 0.0
	var full_peak_light := 0.0
	ear.events.clear()
	for _i in roundi(2.5 / DT):
		ear.sim_time += DT
		Exchange.step(game, st_full, DT)
		full_peak_rattle = maxf(full_peak_rattle, float(rig_full.last_rattle_offset))
		full_peak_light = maxf(full_peak_light, (rig_full.lower_light as OmniLight3D).light_energy)
	var full_vol := float(ear.events[0].vol_db) if not ear.events.is_empty() else -10.0

	game.settings["reduced_motion"] = true
	game.settings["reduced_effects"] = true
	var st_red := _mount({"shift_done": true, "drill_helped": true})
	await _frames(2)
	var rig_red: Dictionary = game.level_root.get_meta(Pressure.META_KEY)
	_place(Vector3(-2.0, 0.05, -8.5))
	rig_red.cycle_t = 5.2
	var red_peak_rattle := 0.0
	var red_peak_light := 0.0
	ear.events.clear()
	for _i in roundi(2.5 / DT):
		ear.sim_time += DT
		Exchange.step(game, st_red, DT)
		red_peak_rattle = maxf(red_peak_rattle, float(rig_red.last_rattle_offset))
		red_peak_light = maxf(red_peak_light, (rig_red.lower_light as OmniLight3D).light_energy)
	var red_vol := float(ear.events[0].vol_db) if not ear.events.is_empty() else -10.0

	_check(red_peak_rattle < full_peak_rattle * 0.35, "reduced_motion must damp pipework rattle (full=%.4f red=%.4f)" % [full_peak_rattle, red_peak_rattle])
	_check(red_peak_light < full_peak_light * 0.65, "reduced_effects must damp cue light energy (full=%.2f red=%.2f)" % [full_peak_light, red_peak_light])
	_check(red_vol <= full_vol - 2.5, "reduced_effects must attenuate spatial audio volume (full=%.1f red=%.1f)" % [full_vol, red_vol])
	_check(float((rig_red.lower_shader_mats[0] as ShaderMaterial).get_shader_parameter("reduced_fx")) > 0.9, "shader reduced_fx uniform must reflect setting")
	_check(float((rig_red.lower_shader_mats[0] as ShaderMaterial).get_shader_parameter("reduced_motion")) > 0.9, "shader reduced_motion uniform must reflect setting")

	# Blowback hit camera shake clamped under reduced_motion.
	rig_red.cycle_t = 7.8
	game.camera_shake = 0.0
	game.hurt_cooldown = 0.0
	(game.level_root.get_meta(Exchange.META_KEY) as Dictionary).jet_push_cd = 0.0
	_place(Vector3(1.2, 0.05, -16.0))
	Exchange.step(game, st_red, DT)
	_check(float(game.camera_shake) <= 0.06, "reduced_motion must clamp blowback camera shake (got %.3f)" % float(game.camera_shake))

	# =========================================================================
	# 6. LIVE RENDER CHECK (when invoked under a real renderer / Xvfb)
	# =========================================================================
	if DisplayServer.get_name() != "headless":
		game.settings["reduced_motion"] = false
		game.settings["reduced_effects"] = false
		var st_vis := _mount({"shift_done": true, "drill_helped": true})
		var rig_vis: Dictionary = game.level_root.get_meta(Pressure.META_KEY)
		var cam := Camera3D.new()
		cam.current = true
		game.level_root.add_child(cam)
		# Frame 1: South Intake looking at Dot's upstream relay & condenser during upstream phase
		cam.position = Vector3(-1.5, 2.2, -5.0)
		cam.look_at(Pressure.DOT_SOUTH_POS, Vector3.UP)
		rig_vis.cycle_t = 3.2
		Exchange.step(game, st_vis, DT)
		await process_frame
		await process_frame
		# Frame 2: South Catch Grate looking at condenser & feeder rattle/condensation during warning
		cam.position = Vector3(0.5, 2.4, -7.5)
		cam.look_at(Pressure.CONDENSER_POS, Vector3.UP)
		rig_vis.cycle_t = 5.8
		Exchange.step(game, st_vis, DT)
		await process_frame
		await process_frame
		# Frame 3: North Manifold Gallery looking across -6.5 vent lane & Dot north repeater during blowback
		cam.position = Vector3(-13.0, Exchange.HIGH_Y + 1.8, -38.5)
		cam.look_at(Vector3(-5.0, Exchange.HIGH_Y + 1.4, -40.2), Vector3.UP)
		rig_vis.cycle_t = 8.0
		Exchange.step(game, st_vis, DT)
		await process_frame
		await process_frame
		var img := root.get_viewport().get_texture().get_image()
		_check(img != null and img.get_width() > 0 and img.get_height() > 0, "live viewport should render valid frame")
		print("RELAY PRESSURE RENDER CHECK OK (%dx%d via %s)" % [img.get_width(), img.get_height(), RenderingServer.get_current_rendering_method()])

	if failures.is_empty():
		print("RELAY PRESSURE TEST PASSED")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: " + f)
		printerr("RELAY PRESSURE TEST FAILED (%d)" % failures.size())
		quit(1)
