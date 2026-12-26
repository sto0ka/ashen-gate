extends SceneTree

## Headless verification for Chapter V Mother Tree amphitheatre rehearsal resonance.
## Simulates both reversible rehearsals ("caelen" and "ilse") as well as idle, cancel,
## choice settling, accessibility settings, zero collisions, zero state writes,
## and automatic wiring through Blossoms callbacks.

const Heart = preload("res://scripts/chapters/orchard_heart.gd")
const Blossoms = preload("res://scripts/chapters/orchard_blossoms.gd")
const Resonance = preload("res://scripts/chapters/orchard_resonance.gd")
const Audio3DScript = preload("res://scripts/audio_3d.gd")

const DT := 1.0 / 60.0


class Ear extends "res://tests/smoke.gd".TestAudio:
	var events: Array = []
	var sim_clock := 0.0
	var music_calls := 0

	func play_at(
		_parent: Node3D,
		sname: String,
		pos: Vector3,
		pitch: float = 1.0,
		max_dist: float = 30.0,
		vol_db: float = -6.0
	) -> void:
		events.append({
			"cue": sname,
			"pos": pos,
			"pitch": pitch,
			"max_dist": max_dist,
			"vol_db": vol_db,
			"time": sim_clock,
		})

	func play_2d(_sname: String, _pitch: float = 1.0, _vol_db: float = -6.0) -> void:
		music_calls += 1


var game
var ear: Ear
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(120.0, true, false, true).timeout.connect(func() -> void:
		printerr("FAIL timeout")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		printerr("RESONANCE FAIL: ", what)


func _supported_non_major_cues() -> Dictionary:
	var out := {}
	for n: String in Audio3DScript.WAV_NAMES:
		out[n] = true
	for n: String in Audio3DScript.SYNTH_LENGTHS:
		out[n] = true
	for n: String in Audio3DScript.STORY_LENGTHS:
		out[n] = true
	return out


func _count_colliders(node: Node) -> int:
	var count := 0
	if node is CollisionObject3D or node is CollisionShape3D or node is Area3D:
		count += 1
	for child: Node in node.get_children():
		count += _count_colliders(child)
	return count


func _mount_heart(extra: Dictionary = {}) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.queue_free()
	game.enemies.clear()
	game.level_root = Node3D.new()
	game.add_child(game.level_root)
	game.chapter_id = "ch5_orchard"
	var st := {
		"dead": [],
		"taken": [],
		"broken": [],
		"checkpoint_id": "",
		"mill_done": true,
		"hospital_done": true,
		"graft_choice": "free",
		"heart_met": true,
		"heart_woken": true,
		"heart_knots": 3,
		"heart_echo": "heard",
		"heart_heard": true,
		"heart_done": false,
		"heart_choice": "",
	}
	st.merge(extra, true)
	game.level_states["ch4_hollow"] = {"barge_dark": false}
	game.level_states["ch5_orchard"] = st
	Heart.build(game, game.level_root, st)
	await physics_frame
	await physics_frame
	return game.level_root.get_meta(Heart.META)


func _step_resonance(st: Dictionary, seconds: float) -> void:
	var frames := maxi(1, roundi(seconds / DT))
	for _i in frames:
		ear.sim_clock += DT
		Blossoms.step(game, st, DT, "calm")


func _snapshot_meta_keys(room: Dictionary) -> Array:
	var keys := room.keys()
	keys.sort()
	return keys


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	if is_instance_valid(game.audio_3d):
		game.audio_3d.stop_all()
		game.audio_3d.queue_free()
	ear = Ear.new()
	game.audio_3d = ear
	game.add_child(ear)
	game._load_chapter("ch1_court", true, false)
	await physics_frame
	# Close menus and unpause the tree so resonance ticks as in live gameplay.
	if is_instance_valid(game.pause_menu):
		game.pause_menu.close_menu()
	if is_instance_valid(game.map_overlay):
		game.map_overlay.visible = false
	if is_instance_valid(game.journal_panel):
		game.journal_panel.visible = false
	paused = false
	game.settings["reduced_effects"] = false
	game.settings["reduced_motion"] = false

	# 0. Non-Mother-Tree Blossoms.spray() (e.g. hospital / register) must NOT mount resonance.
	var dummy_root := Node3D.new()
	root.add_child(dummy_root)
	var dummy_tree := Node3D.new()
	dummy_tree.name = "graft_tree"
	dummy_root.add_child(dummy_tree)
	Blossoms.spray(dummy_tree, 1.4, 1.0, 0.5)
	_check(Resonance.get_instance(dummy_root) == null, "Blossoms.spray outside Mother Tree does not attach resonance")
	dummy_root.queue_free()

	# 1. Heart.build() automatically wires resonance via Blossoms.spray() callbacks.
	var room: Dictionary = await _mount_heart()
	var st: Dictionary = game.level_states["ch5_orchard"]
	var res := Resonance.get_instance(game.level_root)
	_check(is_instance_valid(res), "Heart.build auto-attaches orchard_resonance via Blossoms.spray")
	_check(_count_colliders(res) == 0, "zero colliders or Area3D under orchard_resonance")

	# Calling Blossoms.build is idempotent (no duplicate nodes).
	Blossoms.build(game, game.level_root, st)
	var res_count := 0
	for c: Node in game.level_root.get_children():
		if c.name == Resonance.NODE_NAME:
			res_count += 1
	_check(res_count == 1, "Blossoms.build is idempotent (single orchard_resonance node)")

	# 2. Idle state (""): completely dormant, hidden, zero lights, zero audio.
	game.player.position = Heart.HUSH_STONE + Vector3(0.0, 0.05, 0.0)
	ear.events.clear()
	game.noise_events.clear()
	var st_snap := JSON.stringify(st)
	var flags_snap := JSON.stringify(game.story_flags)
	var room_keys_before := _snapshot_meta_keys(room)
	_step_resonance(st, 2.5)
	_check(not res.caelen_group.visible and not res.ilse_group.visible, "idle hides both rehearsal visual groups")
	_check(is_zero_approx(res.caelen_weight) and is_zero_approx(res.ilse_weight), "idle weights stay 0.0")
	_check(
		res.caelen_socket_light.light_energy == 0.0
		and res.caelen_ilse_light.light_energy == 0.0
		and res.ilse_heart_light.light_energy == 0.0
		and res.ilse_root_light.light_energy == 0.0,
		"idle lights stay 0.0"
	)
	_check(ear.events.is_empty(), "idle emits zero audio")
	_check(JSON.stringify(st) == st_snap, "idle makes zero writes to chapter state")
	_check(JSON.stringify(game.story_flags) == flags_snap, "idle makes zero writes to story_flags")
	_check(_snapshot_meta_keys(room) == room_keys_before, "idle makes zero writes to orchard_heart meta")

	# 3. Mode 'caelen' (Caelen mute, Ilse present): upward rising voice + warm hearth around Ilse.
	room["rehearsal_mode"] = "caelen"
	var caelen_keys := _snapshot_meta_keys(room)
	ear.events.clear()
	ear.music_calls = 0
	ear.sim_clock = 0.0
	_step_resonance(st, 1.5)
	_check(res.caelen_group.visible and not res.ilse_group.visible, "caelen mode shows caelen group only")
	_check(res.caelen_weight > 0.95 and res.ilse_weight < 0.01, "caelen weight ramps cleanly to ~1.0")
	_check(res.caelen_socket_light.light_energy > 0.3 and res.caelen_socket_light.light_energy <= 1.35, "caelen socket light restrained")
	_check(res.caelen_ilse_light.light_energy > 0.3 and res.caelen_ilse_light.light_energy <= 1.45, "caelen hearth light around Ilse restrained")

	# Hearth halo tracks Ilse's live position.
	var ilse_node: Node3D = room.ilse
	var moved_ilse := Heart.ILSE_PLACE + Vector3(0.45, 0.0, -0.35)
	ilse_node.position = moved_ilse
	_step_resonance(st, 0.1)
	_check(
		Vector2(res.caelen_ilse_halo.position.x - moved_ilse.x, res.caelen_ilse_halo.position.z - moved_ilse.z).length() < 0.05,
		"caelen hearth halo tracks Ilse's live stage position"
	)
	ilse_node.position = Heart.ILSE_PLACE

	# Measure spatial motion direction for Caelen spire motes: ascending UPWARD (+Y).
	var c_y_before: Array[float] = []
	for i in Resonance.CAELEN_SPIRE_MOTES:
		c_y_before.append(res.caelen_mote_positions[i].y)
	_step_resonance(st, 0.35)
	var rising_count := 0
	for i in Resonance.CAELEN_SPIRE_MOTES:
		var y_now: float = res.caelen_mote_positions[i].y
		if y_now > c_y_before[i] + 0.02:
			rising_count += 1
	_check(rising_count >= int(Resonance.CAELEN_SPIRE_MOTES * 0.8),
		"caelen spire motes ascend vertically (%d / %d rising)" % [rising_count, Resonance.CAELEN_SPIRE_MOTES])

	# Collect caelen spatial audio over 10 seconds.
	_step_resonance(st, 10.0)
	var caelen_events := ear.events.duplicate(true)
	var valid_cues := _supported_non_major_cues()
	var caelen_cues := {}
	var caelen_min_gap := INF
	for i in caelen_events.size():
		var ev: Dictionary = caelen_events[i]
		_check(valid_cues.has(ev.cue), "caelen cue '%s' exists in Audio3D" % ev.cue)
		_check(not Audio3DScript.MAJOR_CUES.has(ev.cue), "caelen cue '%s' is non-major (no music duck)" % ev.cue)
		_check(float(ev.vol_db) <= -15.0, "caelen cue '%s' volume restrained (%.1f dB)" % [ev.cue, float(ev.vol_db)])
		caelen_cues[ev.cue] = true
		if i > 0:
			caelen_min_gap = minf(caelen_min_gap, float(ev.time) - float(caelen_events[i - 1].time))
	_check(caelen_events.size() >= 2 and caelen_events.size() <= 6,
		"caelen audio cadence is restrained (%d cues over ~12s)" % caelen_events.size())
	_check(caelen_min_gap >= Resonance.MIN_SOUND_GAP - 0.05,
		"caelen audio respects cooldown (min gap %.2fs)" % caelen_min_gap)
	_check(ear.music_calls == 0, "no 2D/music audio calls in caelen mode")
	_check(game.noise_events.is_empty(), "caelen rehearsal emits zero noise_events")
	_check(JSON.stringify(st) == st_snap and _snapshot_meta_keys(room) == caelen_keys and room["rehearsal_mode"] == "caelen",
		"caelen rehearsal makes zero writes to state or orchard_heart meta")

	# 4. Cancel back to idle ("") settles smoothly.
	room["rehearsal_mode"] = ""
	ear.events.clear()
	_step_resonance(st, 1.5)
	_check(res.caelen_weight <= Resonance.SETTLE_EPSILON and not res.caelen_group.visible, "cancel settles caelen resonance cleanly")
	_check(res.caelen_socket_light.light_energy == 0.0 and res.caelen_ilse_light.light_energy == 0.0, "cancel zeros caelen lights")
	_check(ear.events.is_empty(), "cancel settles quietly without intrusive audio")

	# 5. Mode 'ilse' (Ilse absent, roots answer): outward ripples, 5 answering root arcs, downward+outward petals.
	room["rehearsal_mode"] = "ilse"
	ear.events.clear()
	ear.music_calls = 0
	ear.sim_clock = 0.0
	_step_resonance(st, 1.5)
	_check(res.ilse_group.visible and not res.caelen_group.visible, "ilse mode shows ilse group only")
	_check(res.ilse_weight > 0.95 and res.caelen_weight < 0.01, "ilse weight ramps cleanly to ~1.0")
	_check(res.ilse_root_arcs.size() == 5 and res.ilse_lane_arcs.size() == 2, "ilse mode builds all 5 root-spoke arcs + 2 south lane arcs")
	_check(res.ilse_absence_ring.visible and res.ilse_absence_veils.size() == 2, "ilse mode shows hollow absence trace at her spot")

	# Measure spatial motion direction for Ilse petals: falling DOWNWARD (-Y) and drifting OUTWARD (+R).
	var i_y_before: Array[float] = []
	var i_r_before: Array[float] = []
	for i in Resonance.ILSE_PETAL_MOTES:
		var o: Vector3 = res.ilse_mote_positions[i]
		i_y_before.append(o.y)
		i_r_before.append(Vector2(o.x - Resonance.CENTER.x, o.z - Resonance.CENTER.z).length())
	var root_angle_before: float = res.last_ilse_root_light_angle
	_step_resonance(st, 0.45)
	var falling_and_outward := 0
	for i in Resonance.ILSE_PETAL_MOTES:
		var o: Vector3 = res.ilse_mote_positions[i]
		var r_now := Vector2(o.x - Resonance.CENTER.x, o.z - Resonance.CENTER.z).length()
		if o.y < i_y_before[i] - 0.02 and r_now > i_r_before[i] + 0.02:
			falling_and_outward += 1
	_check(falling_and_outward >= int(Resonance.ILSE_PETAL_MOTES * 0.8),
		"ilse petals fall downward and drift outward (%d / %d)" % [falling_and_outward, Resonance.ILSE_PETAL_MOTES])
	_check(absf(res.last_ilse_root_light_angle - root_angle_before) > 1.5,
		"ilse answering root shimmer glides around the 5-root arc")

	# Collect ilse spatial audio over 10 seconds and verify spatial/timbral distinction from caelen.
	_step_resonance(st, 10.0)
	var ilse_events := ear.events.duplicate(true)
	var ilse_cues := {}
	var ilse_spots := {}
	var ilse_min_gap := INF
	for i in ilse_events.size():
		var ev: Dictionary = ilse_events[i]
		_check(valid_cues.has(ev.cue), "ilse cue '%s' exists in Audio3D" % ev.cue)
		_check(not Audio3DScript.MAJOR_CUES.has(ev.cue), "ilse cue '%s' is non-major (no music duck)" % ev.cue)
		_check(float(ev.vol_db) <= -15.0, "ilse cue '%s' volume restrained (%.1f dB)" % [ev.cue, float(ev.vol_db)])
		ilse_cues[ev.cue] = true
		var p: Vector3 = ev.pos
		ilse_spots["%d,%d" % [roundi(p.x), roundi(p.z)]] = true
		if i > 0:
			ilse_min_gap = minf(ilse_min_gap, float(ev.time) - float(ilse_events[i - 1].time))
	_check(ilse_events.size() >= 2 and ilse_events.size() <= 7,
		"ilse audio cadence is restrained (%d cues over ~12s)" % ilse_events.size())
	_check(ilse_min_gap >= Resonance.MIN_SOUND_GAP - 0.05,
		"ilse audio respects cooldown (min gap %.2fs)" % ilse_min_gap)
	_check(ilse_spots.size() >= 2, "ilse answering audio moves across multiple spatial root/heart positions")
	var shared_cues := 0
	for k in ilse_cues.keys():
		if caelen_cues.has(k):
			shared_cues += 1
	_check(shared_cues == 0, "caelen and ilse use distinct spatial cue palettes (%s vs %s)" % [str(caelen_cues.keys()), str(ilse_cues.keys())])
	_check(game.noise_events.is_empty(), "ilse rehearsal emits zero noise_events")

	# Out-of-amphitheatre player hears zero rehearsal audio.
	ear.events.clear()
	game.player.position = Vector3(0.0, 0.05, 8.0)
	_step_resonance(st, 8.0)
	_check(ear.events.is_empty(), "player outside amphitheatre hears zero rehearsal audio")
	game.player.position = Heart.HUSH_STONE + Vector3(0.0, 0.05, 0.0)

	# 6. Respect reduced_effects and reduced_motion.
	room["rehearsal_mode"] = "caelen"
	game.settings["reduced_effects"] = false
	game.settings["reduced_motion"] = false
	_step_resonance(st, 1.5)
	var normal_light: float = res.caelen_ilse_light.light_energy
	var t_before_normal: float = res.sim_time
	_step_resonance(st, 1.0)
	var normal_dt: float = res.sim_time - t_before_normal

	game.settings["reduced_effects"] = true
	game.settings["reduced_motion"] = true
	ear.events.clear()
	ear.sim_clock = 0.0
	var t_before_reduced: float = res.sim_time
	_step_resonance(st, 1.0)
	var reduced_dt: float = res.sim_time - t_before_reduced
	var reduced_light: float = res.caelen_ilse_light.light_energy
	_step_resonance(st, 10.0)
	var reduced_db: float = float(ear.events[0].vol_db) if not ear.events.is_empty() else -25.0
	_check(reduced_light < normal_light * 0.55,
		"reduced_effects lowers rehearsal light energy (%.2f vs %.2f)" % [reduced_light, normal_light])
	_check(reduced_dt < normal_dt * 0.40,
		"reduced_motion slows shader/mote progression (%.2f vs %.2f)" % [reduced_dt, normal_dt])
	_check(reduced_db <= -19.0, "reduced_effects softens spatial audio volume (%.1f dB)" % reduced_db)
	game.settings["reduced_effects"] = false
	game.settings["reduced_motion"] = false

	# 7. Final choice automatically settles resonance even if rehearsal_mode was still set.
	room["rehearsal_mode"] = "ilse"
	_step_resonance(st, 1.5)
	_check(res.ilse_weight > 0.9, "ilse active before final choice")
	var chosen_st := st.duplicate(true)
	chosen_st["heart_choice"] = "ilse"
	chosen_st["heart_done"] = true
	ear.events.clear()
	_step_resonance(chosen_st, 1.5)
	_check(res.ilse_weight <= Resonance.SETTLE_EPSILON and not res.ilse_group.visible,
		"final choice settles resonance cleanly even if rehearsal_mode lingered")
	_check(res.ilse_heart_light.light_energy == 0.0 and res.ilse_root_light.light_energy == 0.0,
		"final choice zeros all resonance lights")
	_check(ear.events.is_empty(), "final choice emits no competing rehearsal audio")

	# 8. Automatic _process ticking works with zero explicit Blossoms.step() calls.
	room["rehearsal_mode"] = "caelen"
	for _f in 12:
		await process_frame
	_check(res.caelen_weight > 0.05 and res.caelen_group.visible,
		"automatic _process ticks resonance without explicit step calls")
	room["rehearsal_mode"] = ""

	# 9. Core cues & sightlines remain completely clear (raycasts from WATCH to all 5 roots).
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for i in Heart.KNOT_NAMES.size():
		var ray := PhysicsRayQueryParameters3D.create(
			Heart.WATCH + Vector3.UP * 1.6,
			Heart.knot_pos(i) + Vector3.UP * 1.9,
			1,
			[game.player.get_rid()]
		)
		_check(space.intersect_ray(ray).is_empty(), "sightline to %s root stays unobstructed" % Heart.KNOT_NAMES[i])

	# Player can walk unobstructed through CAELEN_ROOT and ILSE_PLACE.
	game.player.position = Heart.CAELEN_ROOT + Vector3(0.0, 0.08, 1.8)
	for _i in 60:
		await physics_frame
		game.player.velocity = Vector3(0.0, -0.4, -4.0)
		game.player.move_and_slide()
	_check(game.player.position.z < Heart.CAELEN_ROOT.z,
		"player walks unobstructed through CAELEN_ROOT (at z=%.2f)" % game.player.position.z)

	game.player.position = Heart.ILSE_PLACE + Vector3(0.0, 0.08, 1.8)
	for _i in 60:
		await physics_frame
		game.player.velocity = Vector3(0.0, -0.4, -4.0)
		game.player.move_and_slide()
	_check(game.player.position.z < Heart.ILSE_PLACE.z,
		"player walks unobstructed through ILSE_PLACE (at z=%.2f)" % game.player.position.z)

	game.audio_3d.stop_all()
	for _i in 4:
		await process_frame
	game.free()
	await process_frame

	if not failures.is_empty():
		printerr("ORCHARD RESONANCE FAILURES: ", failures)
		quit(1)
		return

	print("ORCHARD RESONANCE PASS: auto-wiring, idle, caelen (upward/hearth/audio), ilse (outward/5-roots/absence/audio), cancel & choice settle, reduced settings, zero collisions & state writes")
	quit()
