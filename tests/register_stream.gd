extends SceneTree

## Standalone headless verification for Chapter VI — Receiving Floor diegetic
## name-slip sorting stream and occupied berth storytelling.
##
## Run isolated:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/register_stream.gd

const L = preload("res://scripts/level_builder.gd")
const RegisterFloor = preload("res://scripts/chapters/register_floor.gd")
const RegisterStream = preload("res://scripts/chapters/register_stream.gd")
const Audio3DScript = preload("res://scripts/audio_3d.gd")

const DT := 1.0 / 60.0


class Ear extends "res://tests/smoke.gd".TestAudio:
	var events: Array = []
	var sim_time := 0.0
	var calls_2d := 0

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
			"time": sim_time,
		})

	func play_2d(_sname: String, _pitch: float = 1.0, _vol_db: float = -6.0) -> void:
		calls_2d += 1


var game
var ear: Ear
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(120.0, true, false, true).timeout.connect(func() -> void:
		printerr("REGISTER STREAM TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("REGISTER STREAM FAIL: ", msg)


func _supported_non_major_cues() -> Dictionary:
	var out := {}
	for n: String in Audio3DScript.WAV_NAMES:
		if not Audio3DScript.MAJOR_CUES.has(n):
			out[n] = true
	for n: String in Audio3DScript.SYNTH_LENGTHS:
		if not Audio3DScript.MAJOR_CUES.has(n):
			out[n] = true
	for n: String in Audio3DScript.STORY_LENGTHS:
		if not Audio3DScript.MAJOR_CUES.has(n):
			out[n] = true
	return out


func _count_colliders(node: Node) -> int:
	var count := 0
	if node is CollisionObject3D or node is CollisionShape3D or node is Area3D:
		count += 1
	for child: Node in node.get_children():
		count += _count_colliders(child)
	return count


func _count_labels(node: Node) -> int:
	var count := 0
	if node is Label3D or node is Control:
		count += 1
	for child: Node in node.get_children():
		count += _count_labels(child)
	return count


func _audit_footprint(holder: Node3D) -> void:
	var mesh_count := 0
	var out_of_bounds := 0
	var low_center_axis := 0
	var stack: Array[Node] = [holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			mesh_count += 1
			var aabb := mi.global_transform * mi.get_aabb()
			var min_p := aabb.position
			var max_p := aabb.position + aabb.size
			if (
				min_p.x < -RegisterStream.HUB_BOUND
				or max_p.x > RegisterStream.HUB_BOUND
				or min_p.z < -RegisterStream.HUB_BOUND
				or max_p.z > RegisterStream.HUB_BOUND
				or min_p.y < -0.2
				or max_p.y > 13.5
			):
				out_of_bounds += 1
				failures.append("Mesh '%s' outside Receiving Floor footprint: %s..%s" % [mi.name, min_p, max_p])
			# Keep the clear center aisle (x -3..3) unobstructed below y = 5.5.
			if max_p.x > -3.0 and min_p.x < 3.0 and min_p.y < 5.5:
				low_center_axis += 1
				failures.append("Mesh '%s' intrudes into low center axis x -3..3: %s..%s" % [mi.name, min_p, max_p])
	_check(mesh_count >= 40, "Expected rich physical sorting & berth geometry (got %d meshes)" % mesh_count)
	_check(out_of_bounds == 0, "All register_stream geometry must stay within Receiving Floor footprint (found %d violations)" % out_of_bounds)
	_check(low_center_axis == 0, "No register_stream geometry may intrude into low center axis x -3..3 (found %d)" % low_center_axis)


func _check_no_cycles(rig: Dictionary, root_node: Node3D, g: Node, st: Dictionary) -> void:
	for k: Variant in rig.keys():
		var v: Variant = rig[k]
		_check(
			not is_same(v, root_node) and not is_same(v, g) and not is_same(v, st),
			"register_stream meta[%s] must not retain root/game/st reference" % str(k)
		)


func _mount_chapter(st_override: Dictionary = {}) -> Dictionary:
	var st: Dictionary = {
		"page": 1.0,
		"travel": 0,
		"word_taken": false,
		"charges": 0,
		"index_done": false,
		"bell_free": false,
		"press_done": false,
		"dead": [],
		"taken": [],
		"broken": [],
	}
	st.merge(st_override, true)
	game.level_states["ch6_register"] = st
	game._load_chapter("ch6_register", true, false)
	await physics_frame
	game.player.position = Vector3(11.8, 0.08, 3.2)
	game.player.velocity = Vector3.ZERO
	return game._state()


func _step_via_floor(st: Dictionary, seconds: float) -> void:
	var frames := maxi(1, roundi(seconds / DT))
	for _i in frames:
		ear.sim_time += DT
		RegisterFloor.step(game, st, DT)


func _step_stream_only(st: Dictionary, seconds: float) -> void:
	var frames := maxi(1, roundi(seconds / DT))
	for _i in frames:
		ear.sim_time += DT
		RegisterStream.step(game, st, DT)


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.audio_3d.stop_all()
	game.audio_3d.queue_free()
	ear = Ear.new()
	game.audio_3d = ear
	game.add_child(ear)

	# =========================================================================
	# PASS 1: Wired through Receiving Floor callbacks, default proof_stage = 0,
	#         zero collisions, zero UI/Label3D, grounded inside Receiving Floor,
	#         zero state writes, normal slip flow & warm berth light
	# =========================================================================
	var st := await _mount_chapter({})
	var root_node: Node3D = game.level_root
	var holder: Node3D = root_node.get_node_or_null(RegisterStream.CONTAINER_NAME) as Node3D
	_check(is_instance_valid(holder), "register_stream mounted via Receiving Floor build()")
	_check(root_node.has_meta(RegisterStream.META), "level_root holds register_stream metadata")
	var rig: Dictionary = root_node.get_meta(RegisterStream.META)

	_check_no_cycles(rig, root_node, game, st)
	_check(_count_colliders(holder) == 0, "register_stream must have zero collision bodies/shapes/areas")
	_check(_count_labels(holder) == 0, "register_stream must convey without UI or Label3D")
	_audit_footprint(holder)

	# Grounding check for Sorting Reader and Occupied Berth on solid Receiving Floor slab.
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for item: Array in [
		["sorting_reader", RegisterStream.READER_POS],
		["occupied_berth", RegisterStream.BERTH_POS],
	]:
		var p: Vector3 = item[1]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p - Vector3.UP * 0.5, 1))
		_check(not hit.is_empty() and absf((hit.position as Vector3).y) < 0.08, "%s stands on solid Receiving Floor" % item[0])

	# Player walks freely across both Reader and Occupied Berth footprints without snagging.
	game.player.position = Vector3(15.2, 0.08, 6.6)
	for _i in 95:
		game.player.velocity = Vector3(-4.0, -0.4, 0.0)
		game.player.move_and_slide()
	_check(game.player.position.x < 10.2, "Player walks freely through berth & reader footprints (stopped at %s)" % game.player.position)
	game.player.position = Vector3(11.8, 0.08, 3.2)

	# Verify Stage 0 (missing proof_stage defaults cleanly to 0) and zero state / UI / noise writes.
	st.erase("proof_stage")
	game.noise_events.clear()
	var flags_before: String = JSON.stringify(game.story_flags)
	var st_before: String = JSON.stringify(st)
	var msg_before: String = game.labels.message.text if game.labels.has("message") else ""
	var slip0_s_before: float = float(rig.slips[0].s)

	ear.events.clear()
	ear.calls_2d = 0
	ear.sim_time = 0.0
	_step_via_floor(st, 2.0)

	var slip0_s_after: float = float(rig.slips[0].s)
	var berth_light: OmniLight3D = rig.berth_light as OmniLight3D
	var lamp_mat: ShaderMaterial = rig.berth_lamp_mat as ShaderMaterial
	var blank_slip: Node3D = rig.blank_slip as Node3D
	var vane: Node3D = rig.diverter_vane as Node3D

	_check(int(rig.stage) == 0, "Missing proof_stage defaults to stage 0")
	_check(not st.has("proof_stage"), "RegisterStream must never inject proof_stage into st")
	_check(JSON.stringify(st) == st_before, "Stage 0 step via Receiving Floor never mutates st")
	_check(JSON.stringify(game.story_flags) == flags_before, "RegisterStream never mutates story_flags")
	_check(game.noise_events.is_empty(), "RegisterStream never emits noise_events")
	if game.labels.has("message"):
		_check(game.labels.message.text == msg_before, "RegisterStream emits zero HUD messages")
	_check(not blank_slip.visible, "Blank proof slip is hidden in stage 0")
	_check(absf(vane.rotation.y) < 0.05, "Redirect vane stays straight in stage 0")
	_check(int(rig.downstream_active_count) >= 8, "Stage 0 keeps downstream stream flowing toward Press (%d)" % int(rig.downstream_active_count))
	_check(absf(slip0_s_after - slip0_s_before) > 0.05, "Physical name slips advance along track in stage 0")
	_check(berth_light.light_energy > 1.5, "Occupied berth responding light burns warm in stage 0 (%.2f)" % berth_light.light_energy)
	_check(float(lamp_mat.get_shader_parameter("lit_level")) > 0.75, "Berth lamp shader lit_level active in stage 0")
	_check(int(rig.knock_count) == 0, "Occupied berth does not knock in stage 0")

	# =========================================================================
	# PASS 2: Stage 1 — Blank slip interrupts flow, downstream drains empty,
	#         associated light goes dark, persistent knocking (visual + audio)
	# =========================================================================
	st["proof_stage"] = 1
	var st1_snap := JSON.stringify(st)
	ear.events.clear()
	ear.calls_2d = 0
	ear.sim_time = 0.0

	var max_latch_kick := 0.0
	var max_grille_shift := 0.0
	var max_tag_swing := 0.0
	var max_knock_pulse := 0.0
	var knock_frames := roundi(14.5 / DT)
	for _i in knock_frames:
		ear.sim_time += DT
		RegisterStream.step(game, st, DT)
		max_latch_kick = maxf(max_latch_kick, absf((rig.knock_latch as Node3D).rotation.z))
		max_grille_shift = maxf(max_grille_shift, absf((rig.berth_grille as Node3D).position.z - float(rig.berth_grille_base_z)))
		max_tag_swing = maxf(max_tag_swing, absf((rig.berth_tag as Node3D).rotation.z))
		max_knock_pulse = maxf(max_knock_pulse, float((rig.berth_grille_mat as ShaderMaterial).get_shader_parameter("knock_pulse")))

	_check(JSON.stringify(st) == st1_snap, "Stage 1 step never mutates st")
	_check(int(rig.stage) == 1, "Live proof_stage=1 updates rig stage to 1")
	_check(blank_slip.visible and blank_slip.position.distance_to(RegisterStream.READER_JAW_POS) < 0.15,
		"Stage 1 wedges blank slip inside Sorting Reader jaws (pos %s)" % blank_slip.position)
	_check(int(rig.downstream_active_count) == 0,
		"Stage 1 drains downstream raceway toward Press empty (got %d)" % int(rig.downstream_active_count))
	_check(int(rig.upstream_queued_count) >= 1,
		"Stage 1 queues upstream slips behind jammed blank slip (got %d)" % int(rig.upstream_queued_count))
	_check(berth_light.light_energy < 0.05,
		"Stage 1 turns associated berth responding light dark (energy %.3f)" % berth_light.light_energy)
	_check(float(lamp_mat.get_shader_parameter("lit_level")) < 0.05,
		"Stage 1 darkens berth lamp globe shader")
	_check(int(rig.knock_count) >= 5, "Stage 1 sustains persistent knocking beats (got %d)" % int(rig.knock_count))
	_check(max_latch_kick > 0.35 and max_grille_shift > 0.03 and max_tag_swing > 0.05 and max_knock_pulse > 0.7,
		"Stage 1 knocking is visibly legible without audio (latch=%.2f, grille=%.3f, tag=%.3f, pulse=%.2f)" % [
			max_latch_kick, max_grille_shift, max_tag_swing, max_knock_pulse
		])

	# Audit stage 1 audio: existing non-major cues only, berth knocks localized, strict min gap, no spam.
	var valid_cues := _supported_non_major_cues()
	var berth_knocks := 0
	var min_gap := INF
	for i in ear.events.size():
		var ev: Dictionary = ear.events[i]
		_check(valid_cues.has(ev.cue), "Audio cue '%s' must be an existing non-major Audio3D cue" % ev.cue)
		if (ev.pos as Vector3).distance_to(RegisterStream.BERTH_POS + Vector3(0.0, 1.35, 0.0)) < 0.5:
			berth_knocks += 1
		if i > 0:
			min_gap = minf(min_gap, float(ev.time) - float(ear.events[i - 1].time))
	_check(berth_knocks >= 4 and berth_knocks <= 11,
		"Stage 1 emits rhythmic non-spam berth knock audio cues (got %d in 14.5s)" % berth_knocks)
	_check(min_gap >= RegisterStream.MIN_SOUND_GAP - 0.05,
		"Strict inter-cue cooldown prevents audio spam (min gap %.2fs)" % min_gap)
	_check(ear.calls_2d == 0, "RegisterStream never plays 2D/music cues")
	_check(game.noise_events.is_empty(), "Stage 1 knocking emits zero noise_events")

	# =========================================================================
	# PASS 3: Stage 2 — Restored via redirect (diverter opens, blank slip shunted
	#         aside, slips traverse west bypass spur & refill Press stream, berth
	#         light restored, knocking stops)
	# =========================================================================
	st["proof_stage"] = 2
	var st2_snap := JSON.stringify(st)
	ear.events.clear()
	ear.sim_time = 0.0
	var saw_bypass_slip := false
	for _i in roundi(3.5 / DT):
		ear.sim_time += DT
		RegisterStream.step(game, st, DT)
		for slip: Dictionary in rig.slips:
			var n: Node3D = slip.node as Node3D
			if bool(slip.active) and n.position.x < 10.65 and absf(n.position.z - 6.6) < 1.0:
				saw_bypass_slip = true

	var knocks_at_settle: int = int(rig.knock_count)
	ear.events.clear()
	_step_stream_only(st, 6.0)
	var stage2_berth_knocks := 0
	for ev: Dictionary in ear.events:
		if (ev.pos as Vector3).distance_to(RegisterStream.BERTH_POS + Vector3(0.0, 1.35, 0.0)) < 0.5:
			stage2_berth_knocks += 1

	_check(JSON.stringify(st) == st2_snap, "Stage 2 step never mutates st")
	_check(absf(vane.rotation.y - RegisterStream.DIVERTER_OPEN_RAD) < 0.08,
		"Stage 2 pivots brass redirect vane open (rot %.2f)" % vane.rotation.y)
	_check(blank_slip.visible and blank_slip.position.distance_to(RegisterStream.REJECT_POCKET_POS) < 0.12,
		"Stage 2 shunts blank slip into side proof-hold pocket (pos %s)" % blank_slip.position)
	_check(saw_bypass_slip, "Stage 2 visibly routes physical name slips through the west-side redirect bypass spur")
	_check(int(rig.downstream_active_count) >= 4,
		"Stage 2 restores downstream flow toward the Press (got %d)" % int(rig.downstream_active_count))
	_check(berth_light.light_energy > 2.0,
		"Stage 2 restores occupied berth responding light (energy %.2f)" % berth_light.light_energy)
	_check(int(rig.knock_count) == knocks_at_settle and stage2_berth_knocks == 0,
		"Stage 2 stops berth knocking completely")
	_audit_footprint(holder)

	# =========================================================================
	# PASS 4: Fresh builds directly in proof_stage 1 and 2 + live dispatch
	# =========================================================================
	var st_fresh1 := await _mount_chapter({"proof_stage": 1})
	var rig1: Dictionary = game.level_root.get_meta(RegisterStream.META)
	_check(int(rig1.stage) == 1 and int(rig1.downstream_active_count) == 0,
		"Fresh build with proof_stage=1 starts immediately jammed with empty downstream track")
	_check((rig1.berth_light as OmniLight3D).light_energy < 0.05,
		"Fresh build with proof_stage=1 starts with dark berth light")
	_check(_count_colliders(rig1.holder) == 0, "Fresh stage 1 build has zero colliders")

	# Listener outside Receiving Floor (Garden, Red Indexes, Walking Press) hears zero stream audio.
	ear.events.clear()
	for outside_pos: Vector3 in [Vector3(0.0, 12.08, 43.0), Vector3(42.0, 0.08, 0.0), Vector3(0.0, 0.08, -45.0)]:
		game.player.position = outside_pos
		_step_stream_only(st_fresh1, 3.0)
	_check(ear.events.is_empty(), "No register_stream spatial audio plays when player is outside Receiving Floor")

	# =========================================================================
	# PASS 5: Accessibility (reduced_effects & reduced_motion)
	# =========================================================================
	game.player.position = Vector3(11.8, 0.08, 3.2)
	game.settings["reduced_effects"] = false
	game.settings["reduced_motion"] = false
	var st_acc := await _mount_chapter({"proof_stage": 2})
	var rig_acc: Dictionary = game.level_root.get_meta(RegisterStream.META)
	_step_stream_only(st_acc, 0.5)
	var normal_lit_energy: float = (rig_acc.berth_light as OmniLight3D).light_energy

	st_acc["proof_stage"] = 1
	ear.events.clear()
	ear.sim_time = 0.0
	var normal_grille_max := 0.0
	for _i in roundi(8.0 / DT):
		ear.sim_time += DT
		RegisterStream.step(game, st_acc, DT)
		normal_grille_max = maxf(normal_grille_max, absf((rig_acc.berth_grille as Node3D).position.z - float(rig_acc.berth_grille_base_z)))
	var normal_cues := ear.events.size()
	var normal_db: float = float(ear.events[0].vol_db) if not ear.events.is_empty() else 0.0

	game.settings["reduced_effects"] = true
	game.settings["reduced_motion"] = true
	st_acc["proof_stage"] = 2
	_step_stream_only(st_acc, 0.8)
	var reduced_lit_energy: float = (rig_acc.berth_light as OmniLight3D).light_energy
	var acc_lamp_mat: ShaderMaterial = rig_acc.berth_lamp_mat as ShaderMaterial
	_check(is_equal_approx(float(acc_lamp_mat.get_shader_parameter("reduced_fx")), 1.0),
		"reduced_effects sets shader reduced_fx == 1.0")
	_check(is_equal_approx(float(acc_lamp_mat.get_shader_parameter("reduced_motion")), 1.0),
		"reduced_motion sets shader reduced_motion == 1.0")
	_check(reduced_lit_energy < normal_lit_energy * 0.75 and reduced_lit_energy > 1.0,
		"reduced_effects softens berth light while keeping it clearly lit (%.2f vs %.2f)" % [reduced_lit_energy, normal_lit_energy])

	st_acc["proof_stage"] = 1
	ear.events.clear()
	ear.sim_time = 0.0
	var reduced_grille_max := 0.0
	var reduced_latch_max := 0.0
	for _i in roundi(8.0 / DT):
		ear.sim_time += DT
		RegisterStream.step(game, st_acc, DT)
		reduced_grille_max = maxf(reduced_grille_max, absf((rig_acc.berth_grille as Node3D).position.z - float(rig_acc.berth_grille_base_z)))
		reduced_latch_max = maxf(reduced_latch_max, absf((rig_acc.knock_latch as Node3D).rotation.z))
	var reduced_cues := ear.events.size()
	var reduced_db: float = float(ear.events[0].vol_db) if not ear.events.is_empty() else 0.0

	_check(reduced_grille_max < normal_grille_max * 0.6 and reduced_latch_max > 0.2,
		"reduced_motion damps knock vibration while preserving crisp readable latch cue (grille %.3f vs %.3f, latch %.2f)" % [
			reduced_grille_max, normal_grille_max, reduced_latch_max
		])
	_check(reduced_cues <= normal_cues and reduced_db < normal_db - 1.5,
		"reduced_effects slows and softens spatial audio (%d @ %.1fdB vs %d @ %.1fdB)" % [
			reduced_cues, reduced_db, normal_cues, normal_db
		])

	# Verify full live game._update_puzzles(DT) dispatch drives RegisterStream through Receiving Floor!
	st_acc["proof_stage"] = 2
	game._update_puzzles(DT)
	_check(int(rig_acc.stage) == 2, "Live game._update_puzzles() dispatches to RegisterStream via RegisterFloor.step()")

	# Clean shutdown.
	game.audio_3d.stop_all()
	for _i in 4:
		await process_frame
	game.free()
	await process_frame

	if not failures.is_empty():
		quit(1)
		return
	print("REGISTER STREAM PASS: wired via Receiving Floor, footprint & grounding, zero collisions/UI/state/noise, proof_stage 0/1/2 (normal flow, blank slip jam + dark lamp + persistent knocking, redirect bypass + restored lamp), anti-spam audio, accessibility")
	quit()
