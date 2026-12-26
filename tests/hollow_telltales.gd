extends SceneTree

## Integrated regression suite for Chapter IV environmental tide telltales & Porter Noll trail.

const Telltales = preload("res://scripts/chapters/hollow_telltales.gd")
const Hollow = preload("res://scripts/chapters/chapter_4_hollow.gd")
const Passage = preload("res://scripts/chapters/bonded_passage.gd")
const Audio3DScript = preload("res://scripts/audio_3d.gd")

const DT := 1.0 / 60.0


class Ear extends "res://tests/smoke.gd".TestAudio:
	var events: Array = []
	var sim_time := 0.0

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


var game
var ear: Ear
var failures := 0


func _initialize() -> void:
	create_timer(120.0, true, false, true).timeout.connect(func() -> void:
		print("FAIL timeout")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failures += 1


func _supported_cues() -> Dictionary:
	var out := {}
	for n: String in Audio3DScript.WAV_NAMES:
		out[n] = true
	for n: String in Audio3DScript.SYNTH_LENGTHS:
		out[n] = true
	for n: String in Audio3DScript.STORY_LENGTHS:
		out[n] = true
	return out


func _mount(st_override: Dictionary = {}) -> Dictionary:
	var st := Hollow.default_state()
	st.merge(st_override, true)
	game.level_states["ch4_hollow"] = st
	game._load_chapter("ch4_hollow", true, false)
	await physics_frame
	return game._state()


func _step_for(st: Dictionary, seconds: float, phase: String, advance_tide := false) -> void:
	var frames := maxi(1, roundi(seconds / DT))
	for i in frames:
		ear.sim_time += DT
		if advance_tide:
			# Simulate chapter_4_hollow advancing tide_time externally (never by Telltales).
			st["tide_time"] = fposmod(float(st["tide_time"]) + DT, Hollow.PERIOD)
			phase = Hollow.phase(st)
		Telltales.step(game, st, DT, phase)


func _count_colliders(node: Node) -> int:
	var count := 0
	if node is CollisionObject3D or node is CollisionShape3D:
		count += 1
	for child: Node in node.get_children():
		count += _count_colliders(child)
	return count


func _max_pendulum_sway(rig: Dictionary, st: Dictionary, seconds: float, phase: String) -> float:
	var peak := 0.0
	var frames := maxi(1, roundi(seconds / DT))
	for i in frames:
		ear.sim_time += DT
		Telltales.step(game, st, DT, phase)
		for f: Dictionary in rig.freight:
			var pend: Node3D = f.pendulum
			peak = maxf(peak, absf(pend.rotation.z))
	return peak


func _max_light_energy(rig: Dictionary, st: Dictionary, seconds: float, phase: String) -> float:
	var peak := 0.0
	var frames := maxi(1, roundi(seconds / DT))
	for i in frames:
		ear.sim_time += DT
		Telltales.step(game, st, DT, phase)
		var l: OmniLight3D = rig.gauges[0].light
		peak = maxf(peak, l.light_energy)
	return peak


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

	var st := await _mount()
	var root_node: Node3D = game.level_root
	var holder: Node3D = root_node.get_node_or_null(Telltales.CONTAINER_NAME) as Node3D
	_check(is_instance_valid(holder), "hollow_telltales container mounted under level_root")
	_check(root_node.has_meta(Telltales.META), "level_root has hollow_telltales metadata")
	var rig: Dictionary = root_node.get_meta(Telltales.META)

	# 1. Zero collisions anywhere in the telltales subtree.
	_check(_count_colliders(holder) == 0, "zero CollisionObject3D or CollisionShape3D under hollow_telltales")

	# 2. All ground-mounted props stand on solid Chapter IV quay floor.
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var grounded := [
		["primary_gauge", Telltales.PRIMARY_GAUGE_POS],
		["companion_gauge", Telltales.COMPANION_GAUGE_POS],
		["bollard_0", Telltales.BOLLARD_POSITIONS[0]],
		["bollard_1", Telltales.BOLLARD_POSITIONS[1]],
		["cart_abandoned", Telltales.CART_ABANDONED_POS],
		["cart_stowed", Telltales.CART_STOWED_POS],
		["hatch_lantern", Telltales.HATCH_LANTERN_POS],
		["boot_start", Telltales.BOOTPRINT_PATH[0]],
		["boot_end", Telltales.BOOTPRINT_PATH[Telltales.BOOTPRINT_PATH.size() - 1]],
	]
	for item: Array in grounded:
		var p: Vector3 = item[1]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p - Vector3.UP * 0.5, 1))
		_check(not hit.is_empty(), "%s stands on solid quay geometry" % item[0])

	# Bootprint trail leads westward straight to the West Stores hatch (-19, 0, 1.65).
	var first_bp: Vector3 = Telltales.BOOTPRINT_PATH[0]
	var last_bp: Vector3 = Telltales.BOOTPRINT_PATH[Telltales.BOOTPRINT_PATH.size() - 1]
	_check(first_bp.x > Telltales.CART_ABANDONED_POS.x and last_bp.x < Telltales.CART_ABANDONED_POS.x,
		"bootprint trail spans from central quay past Noll's handcart toward west arch")
	_check(last_bp.distance_to(Passage.WEST) < 1.35,
		"final bootprint reaches west Stores hatch (dist %.2f)" % last_bp.distance_to(Passage.WEST))

	# Player can walk freely right through handcart & gauge footprints with no slide block.
	game.player.position = Telltales.CART_ABANDONED_POS + Vector3(1.4, 0.08, 0.0)
	for i in 45:
		game.player.velocity = Vector3(-3.2, -0.4, 0.0)
		game.player.move_and_slide()
	_check(game.player.position.x < Telltales.CART_ABANDONED_POS.x - 0.5,
		"player walks straight past Noll's handcart without collision obstruction")

	# 3. Visible reaction to calm -> warning -> rise -> calm AND zero st / noise_events mutation.
	game.player.position = Vector3(0.0, 0.08, 6.0)
	game.noise_events.clear()
	var st_before: String = JSON.stringify(st)

	_step_for(st, 2.0, "calm")
	var calm_ptr_y: float = (rig.gauges[0].pointer as Node3D).position.y
	var calm_dial: float = (rig.gauges[0].dial_hand as Node3D).rotation.z
	var calm_cargo_y: float = (rig.freight[0].carriage as Node3D).position.y
	var calm_bollard: float = (rig.bollards[0].pivot as Node3D).rotation.x
	var calm_fill: float = float((rig.gauge_shader_mats[0] as ShaderMaterial).get_shader_parameter("fill_level"))
	var calm_mix: float = float((rig.gauge_shader_mats[0] as ShaderMaterial).get_shader_parameter("phase_mix"))

	_step_for(st, 2.2, "warning")
	var warn_ptr_y: float = (rig.gauges[0].pointer as Node3D).position.y
	var warn_dial: float = (rig.gauges[0].dial_hand as Node3D).rotation.z
	var warn_cargo_y: float = (rig.freight[0].carriage as Node3D).position.y
	var warn_bollard: float = (rig.bollards[0].pivot as Node3D).rotation.x
	var warn_fill: float = float((rig.gauge_shader_mats[0] as ShaderMaterial).get_shader_parameter("fill_level"))
	var warn_mix: float = float((rig.gauge_shader_mats[0] as ShaderMaterial).get_shader_parameter("phase_mix"))

	_step_for(st, 2.6, "rise")
	var rise_ptr_y: float = (rig.gauges[0].pointer as Node3D).position.y
	var rise_dial: float = (rig.gauges[0].dial_hand as Node3D).rotation.z
	var rise_cargo_y: float = (rig.freight[0].carriage as Node3D).position.y
	var rise_bollard: float = (rig.bollards[0].pivot as Node3D).rotation.x
	var rise_fill: float = float((rig.gauge_shader_mats[0] as ShaderMaterial).get_shader_parameter("fill_level"))
	var rise_mix: float = float((rig.gauge_shader_mats[0] as ShaderMaterial).get_shader_parameter("phase_mix"))

	_step_for(st, 2.6, "calm")
	var settled_ptr_y: float = (rig.gauges[0].pointer as Node3D).position.y

	_check(warn_ptr_y > calm_ptr_y + 1.0 and rise_ptr_y > warn_ptr_y + 1.0,
		"brass tide gauge pointer rises calm(%.2f) < warning(%.2f) < rise(%.2f)" % [calm_ptr_y, warn_ptr_y, rise_ptr_y])
	_check(settled_ptr_y < calm_ptr_y + 0.4,
		"brass tide gauge pointer returns smoothly in calm (%.2f)" % settled_ptr_y)
	_check(absf(warn_dial - calm_dial) > 0.6 and absf(rise_dial - warn_dial) > 0.6,
		"pressure dial needle sweeps across calm(%.2f) -> warning(%.2f) -> rise(%.2f)" % [calm_dial, warn_dial, rise_dial])
	_check(warn_cargo_y > calm_cargo_y + 0.45 and rise_cargo_y > warn_cargo_y + 0.8,
		"hanging freight line lifts upward calm(%.2f) < warning(%.2f) < rise(%.2f)" % [calm_cargo_y, warn_cargo_y, rise_cargo_y])
	_check(warn_bollard > calm_bollard + 0.8 and rise_bollard > warn_bollard + 1.0,
		"draft bollard streamer lifts calm(%.2f) < warning(%.2f) < rise(%.2f)" % [calm_bollard, warn_bollard, rise_bollard])
	_check(warn_fill > calm_fill + 0.25 and rise_fill > warn_fill + 0.2,
		"sight-glass shader fill_level climbs calm(%.2f) < warning(%.2f) < rise(%.2f)" % [calm_fill, warn_fill, rise_fill])
	_check(warn_mix > calm_mix + 0.35 and rise_mix > warn_mix + 0.35,
		"shader phase_mix climbs calm(%.2f) < warning(%.2f) < rise(%.2f)" % [calm_mix, warn_mix, rise_mix])

	_check(JSON.stringify(st) == st_before, "step() never mutates chapter state dictionary")
	_check(game.noise_events.is_empty(), "step() never emits noise_events")

	# 4. Rhythmic spatial audio over a full 23s cycle: existing cues only, distinct positions, no spam.
	ear.events.clear()
	ear.sim_time = 0.0
	var cycle_st: Dictionary = st.duplicate(true)
	cycle_st["tide_time"] = 0.0
	_step_for(cycle_st, 23.0, "calm", true)
	var valid_cues := _supported_cues()
	var distinct_cues := {}
	var distinct_spots := {}
	var min_gap := INF
	for i in ear.events.size():
		var ev: Dictionary = ear.events[i]
		_check(valid_cues.has(ev.cue), "emitted cue '%s' is an existing Audio3D cue" % ev.cue)
		distinct_cues[ev.cue] = true
		distinct_spots[str(snappedf((ev.pos as Vector3).x, 0.5)) + "," + str(snappedf((ev.pos as Vector3).z, 0.5))] = true
		if i > 0:
			min_gap = minf(min_gap, float(ev.time) - float(ear.events[i - 1].time))
	_check(ear.events.size() >= 5 and ear.events.size() <= 16,
		"full 23s cycle emits rhythmic non-spam spatial cue count (%d)" % ear.events.size())
	_check(min_gap >= Telltales.MIN_SOUND_GAP - 0.05,
		"strict inter-cue spacing prevents spam (min gap %.2fs)" % min_gap)
	_check(distinct_cues.size() >= 3, "uses multiple distinct existing spatial cues (%s)" % str(distinct_cues.keys()))
	_check(distinct_spots.size() >= 2, "spatial cues emanate from multiple physical quay props (%d)" % distinct_spots.size())
	_check(game.noise_events.is_empty(), "full audio cycle emits zero noise_events")

	# Player inside Bonded Stores cellar hears zero quay telltale cues.
	ear.events.clear()
	game.player.position = Passage.RETURN
	_step_for(cycle_st, 8.0, "warning")
	_check(ear.events.is_empty(), "player inside Bonded Stores cellar hears no quay telltale cues")
	game.player.position = Vector3(0.0, 0.08, 6.0)

	# 5. Porter Noll scene states (default, partial flags, and help + ready).
	var ab: Node3D = rig.porter_abandoned
	var hp: Node3D = rig.porter_helped_node
	_check(ab.visible and not hp.visible, "default state shows abandoned handcart & west trail")

	var partial_a: Dictionary = st.duplicate(true)
	partial_a["porter_choice"] = "help"
	partial_a["porter_ready"] = false
	_step_for(partial_a, 0.2, "calm")
	_check(ab.visible and not hp.visible, "porter_choice=='help' without porter_ready keeps abandoned scene")

	var partial_b: Dictionary = st.duplicate(true)
	partial_b["porter_choice"] = "self"
	partial_b["porter_ready"] = true
	_step_for(partial_b, 0.2, "calm")
	_check(ab.visible and not hp.visible, "porter_ready without porter_choice=='help' keeps abandoned scene")

	var helped_st: Dictionary = st.duplicate(true)
	helped_st["porter_choice"] = "help"
	helped_st["porter_ready"] = true
	var helped_snap := JSON.stringify(helped_st)
	_step_for(helped_st, 0.2, "calm")
	_check((not ab.visible) and hp.visible, "porter_choice=='help' and porter_ready switches live to stowed/helped scene")
	_check(JSON.stringify(helped_st) == helped_snap, "porter transition never mutates state dictionary")

	# Re-mounting fresh with porter helped already true builds directly in helped state.
	var fresh_helped := await _mount({"porter_choice": "help", "porter_ready": true})
	var rig2: Dictionary = game.level_root.get_meta(Telltales.META)
	_check((not (rig2.porter_abandoned as Node3D).visible) and (rig2.porter_helped_node as Node3D).visible,
		"fresh build() with porter helped starts directly in changed scene")
	_check(_count_colliders(rig2.holder) == 0, "fresh helped build also has zero colliders")

	# 6. Respect reduced_effects and reduced_motion.
	game.player.position = Vector3(0.0, 0.08, 6.0)
	game.settings["reduced_effects"] = false
	game.settings["reduced_motion"] = false
	_step_for(fresh_helped, 1.5, "warning")
	var normal_light_peak := _max_light_energy(rig2, fresh_helped, 2.0, "warning")
	var normal_sway_peak := _max_pendulum_sway(rig2, fresh_helped, 2.5, "warning")
	ear.events.clear()
	_step_for(fresh_helped, 10.0, "warning")
	var normal_warn_cues := ear.events.size()
	var normal_db: float = float(ear.events[0].vol_db) if not ear.events.is_empty() else 0.0

	game.settings["reduced_effects"] = true
	game.settings["reduced_motion"] = true
	_step_for(fresh_helped, 0.5, "warning")
	var smat: ShaderMaterial = rig2.gauge_shader_mats[0]
	_check(is_equal_approx(float(smat.get_shader_parameter("reduced_fx")), 1.0),
		"reduced_effects sets shader reduced_fx == 1.0")
	_check(is_equal_approx(float(smat.get_shader_parameter("reduced_motion")), 1.0),
		"reduced_motion sets shader reduced_motion == 1.0")
	var reduced_light_peak := _max_light_energy(rig2, fresh_helped, 2.0, "warning")
	var reduced_sway_peak := _max_pendulum_sway(rig2, fresh_helped, 2.5, "warning")
	ear.events.clear()
	_step_for(fresh_helped, 10.0, "warning")
	var reduced_warn_cues := ear.events.size()
	var reduced_db: float = float(ear.events[0].vol_db) if not ear.events.is_empty() else 0.0

	_check(reduced_light_peak < normal_light_peak * 0.65,
		"reduced_effects dims/stabilizes gauge warning light (%.2f vs %.2f)" % [reduced_light_peak, normal_light_peak])
	_check(reduced_sway_peak < normal_sway_peak * 0.45,
		"reduced_motion damps freight sway (%.3f vs %.3f)" % [reduced_sway_peak, normal_sway_peak])
	_check(reduced_warn_cues < normal_warn_cues and reduced_db < normal_db - 1.5,
		"reduced_effects slows and softens rhythmic audio (%d @ %.1fdB vs %d @ %.1fdB)" % [
			reduced_warn_cues, reduced_db, normal_warn_cues, normal_db
		])
	_check(game.noise_events.is_empty(), "reduced-effects verification emits zero noise_events")

	# Exercise the same dispatch that runs in play, including rollover.
	for boundary in [14.0, 17.0, 23.0]:
		fresh_helped.tide_time = boundary - DT * .5
		game._update_puzzles(DT)
		_check(rig2.phase == Hollow.phase(fresh_helped), "live tide drives the gauges at %s" % boundary)

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if failures == 0:
		print("HOLLOW TELLTALES PASS: brass gauges, hanging freight, phase reactions, rhythmic spatial cues, Porter Noll trail & helped scene, reduced effects, zero collisions/state/noise")
	quit(failures)
