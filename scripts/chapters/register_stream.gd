extends RefCounted

## Chapter VI ("The Register" — Receiving Floor) diegetic name-slip sorting stream
## and occupied berth storytelling.
##
## Physical story inside the Receiving Floor (strictly within x -21..21, z -21..21):
##   * A brass sorting raceway descends from the high south-east clerestory gallery
##     (below Seraphina's desk upstairs), runs through an eye-level Brass Sorting
##     Reader & Diverter Gate beside the East Arcade, climbs overhead above the
##     east corridor and east crossover ramp, and curves into a Brass Press Feed
##     Hood aimed directly toward The Walking Press at the north portal.
##   * Physical parchment name slips (inked rulings + brass clip carriers) travel
##     continuously along the sorting machinery toward the Press.
##   * Beside the reader, linked by an overhead brass signal conduit, sits one
##     occupied worker's berth: a slatted iron berth hatch/alcove, personal objects
##     (folded ochre scarf, ceramic mug, brass locket, tally peg, hanging brass
##     berth tag), and a responding warm brass cage lamp.
##
## State reflection (strictly read-only on flat `st.get("proof_stage", 0)`):
##   * 0 (normal): inked name slips flow steadily toward the Press; the occupied
##                 berth's responding lamp burns warm and steady; grille is still.
##   * 1 (interrupted): a stark blank proof slip jams inside the Sorting Reader;
##                      upstream slips queue and shudder, downstream track to the
##                      Press runs empty, the signal conduit & berth lamp go dark,
##                      yet persistent human knocking (visual shutter rap, latch
##                      kick, swinging brass tag, shader ripple, and restrained
##                      spatial knock audio) continues from inside the dark berth.
##   * 2 (restored via redirect): the hinged brass redirect vane swings open,
##                                shunting the blank slip aside into a side proof
##                                pocket; inked slips route smoothly through the
##                                glowing west-side bypass spur toward the Press,
##                                the berth lamp reignites warmly, and knocking
##                                settles to rest.
##
## Guarantees:
##   * Zero UI / HUD messages / prompts / Label3D text.
##   * Zero CollisionObject3D, CollisionShape3D, or Area3D nodes.
##   * Zero writes to `st`, `story_flags`, `noise_events`, or `checkpoint_triggers`.
##   * Respects `reduced_effects` and `reduced_motion` in `game.settings`.
##   * Restrained existing non-major Audio3D cues only, with strict anti-spam
##     cooldown and Receiving Floor listener gating.

const Cloth = preload("res://scripts/cloth.gd")
const SCARF := Color("8a6629")
const L = preload("res://scripts/level_builder.gd")
const STREAM_SHADER = preload("res://shaders/register_stream.gdshader")

const META := &"register_stream"
const CONTAINER_NAME := "register_stream"

# Footprint & landmarks (strictly inside Receiving Floor x -21..21, z -21..21, y 0..12.2).
const HUB_BOUND := 22.0
const INTAKE_TOP := Vector3(11.4, 11.4, 16.0)
const INTAKE_MOUTH := Vector3(11.4, 3.55, 15.6)
const READER_POS := Vector3(11.4, 0.0, 6.6)
const READER_JAW_POS := Vector3(11.4, 2.24, 6.6)
const REJECT_POCKET_POS := Vector3(12.22, 2.02, 6.6)
const PRESS_HOOD_POS := Vector3(3.8, 6.25, -20.5)
const BERTH_POS := Vector3(13.9, 0.0, 6.6)
const BERTH_YAW := -0.22
const BERTH_LIGHT_OFFSET := Vector3(0.0, 2.34, -0.32)

# Main sorting raceway polyline (Intake -> Reader -> High East Run -> North Press Feed Hood).
const TRACK_MAIN := [
	Vector3(11.4, 3.55, 15.6),
	Vector3(11.4, 2.85, 11.4),
	Vector3(11.4, 2.25, 7.45),
	Vector3(11.4, 2.25, 6.60),
	Vector3(11.4, 2.25, 5.75),
	Vector3(11.4, 3.55, 4.30),
	Vector3(11.4, 5.85, 1.80),
	Vector3(11.4, 5.85, -16.8),
	Vector3(8.60, 6.05, -18.8),
	Vector3(5.20, 6.20, -19.6),
	Vector3(3.80, 6.25, -20.5),
]

# Redirect bypass polyline: detours cleanly around the west (aisle) side of the Sorting Reader.
const TRACK_REDIRECT := [
	Vector3(11.4, 3.55, 15.6),
	Vector3(11.4, 2.85, 11.4),
	Vector3(11.4, 2.25, 7.45),
	Vector3(10.38, 2.25, 7.05),
	Vector3(10.16, 2.25, 6.60),
	Vector3(10.38, 2.25, 6.15),
	Vector3(11.4, 2.25, 5.75),
	Vector3(11.4, 3.55, 4.30),
	Vector3(11.4, 5.85, 1.80),
	Vector3(11.4, 5.85, -16.8),
	Vector3(8.60, 6.05, -18.8),
	Vector3(5.20, 6.20, -19.6),
	Vector3(3.80, 6.25, -20.5),
]

# Stream simulation constants.
const SLIP_COUNT := 18
const SLIP_SPEED := 0.058
const SLIP_QUEUE_GAP := 0.022
const DIVERTER_OPEN_RAD := 0.64

# Warm human & brass palette (clearly distinct from furnace red and cyan/green mana).
const LAMP_WARM := Color("ffd27d")
const LAMP_RESTORED := Color("ffe098")
const OCHRE_CLOTH := Color("cf9838")
const OCHRE_STRIPE := Color("845322")
const CERAMIC_CREAM := Color("e8dec8")
const CERAMIC_DARK := Color("4b352a")
const WARM_TIMBER := Color("7d593a")

# Restrained spatial audio constants (non-major cues only, strict anti-spam cooldown).
const MIN_SOUND_GAP := 1.15
const SOUND_HEAR_RANGE := 26.0
const FLOW_BEAT_SEC := 4.4
const REDIRECT_BEAT_SEC := 4.6
const KNOCK_CADENCE := [1.30, 1.30, 3.50]


# =============================================================================
# Public Static API
# =============================================================================

static func read_stage(st: Dictionary) -> int:
	if st == null:
		return 0
	var raw: Variant = st.get("proof_stage", 0)
	if raw is int:
		return clampi(raw, 0, 2)
	if raw is float:
		return clampi(int(round(raw)), 0, 2)
	return 0


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	var existing: Node = root.get_node_or_null(CONTAINER_NAME)
	if is_instance_valid(existing):
		existing.queue_free()

	var holder := Node3D.new()
	holder.name = CONTAINER_NAME
	root.add_child(holder)

	var stage := read_stage(st)
	var mats := _materials(game)
	var main_curve := _precompute_path(TRACK_MAIN)
	var redirect_curve := _precompute_path(TRACK_REDIRECT)
	var reader_s := _path_s_at_vertex(main_curve, 3)
	var split_s := _path_s_at_vertex(main_curve, 2)
	var rejoin_s := _path_s_at_vertex(main_curve, 4)
	var redirect_split_s := _path_s_at_vertex(redirect_curve, 2)
	var redirect_rejoin_s := _path_s_at_vertex(redirect_curve, 6)

	var rig := {
		"holder": holder,
		"mats": mats,
		"main_curve": main_curve,
		"redirect_curve": redirect_curve,
		"reader_s": reader_s,
		"split_s": split_s,
		"rejoin_s": rejoin_s,
		"redirect_split_s": redirect_split_s,
		"redirect_rejoin_s": redirect_rejoin_s,
		"jam_stop_s": maxf(0.02, split_s - 0.008),
		"stage": stage,
		"clock": 0.0,
		"sim_time": 0.0,
		"lit_level": 0.0 if stage == 1 else (1.0 if stage == 2 else 0.88),
		"diverter_angle": DIVERTER_OPEN_RAD if stage == 2 else 0.0,
		"bypass_lit": 1.0 if stage == 2 else 0.0,
		"flow_state": 0.5 if stage == 1 else (1.0 if stage == 2 else 0.0),
		"slips": [],
		"slip_mats": [],
		"conduit_mats": [],
		"bypass_mats": [],
		"blank_slip": null,
		"blank_mat": null,
		"diverter_vane": null,
		"rollers": [],
		"berth_grille": null,
		"berth_grille_mat": null,
		"berth_grille_base_z": 0.0,
		"knock_latch": null,
		"berth_tag": null,
		"berth_lamp_mat": null,
		"berth_light": null,
		"berth_personal": null,
		"knock_pulse": 0.0,
		"knock_timer": 0.65,
		"knock_step": 0,
		"knock_count": 0,
		"tag_vel": 0.0,
		"tag_angle": 0.0,
		"sound_cooldown": 0.0,
		"flow_beat_timer": FLOW_BEAT_SEC * 0.5,
		"stall_groan_timer": 2.6,
		"upstream_queued_count": 0,
		"downstream_active_count": 0,
	}

	_build_intake_and_raceway(holder, mats, rig)
	_build_sorting_reader_and_bypass(holder, mats, rig)
	_build_press_feed_hood(holder, mats)
	_build_name_slips(holder, mats, rig, stage)
	_build_signal_conduit(holder, mats, rig)
	_build_occupied_berth(holder, mats, rig)

	root.set_meta(META, rig)
	_apply_visuals(game, rig, stage, 0.0, true)


static func step(game, st: Dictionary, delta: float) -> void:
	if game == null:
		return
	var root: Node3D = game.get("level_root") as Node3D
	if not is_instance_valid(root) or not root.has_meta(META):
		return
	var rig: Dictionary = root.get_meta(META)
	if not is_instance_valid(rig.get("holder")):
		return

	var dt := clampf(delta, 0.0, 0.15)
	if dt <= 0.0 or _is_paused(game):
		return
	var hp_v: Variant = game.get("hp")
	if hp_v is int and hp_v <= 0:
		return

	var reduced_fx := _reduced_fx(game)
	var reduced_mo := _reduced_motion(game)
	var stage := read_stage(st)
	var prev_stage: int = int(rig.stage)

	rig.clock = float(rig.clock) + dt
	rig.sim_time = float(rig.sim_time) + dt * (0.45 if reduced_mo else 1.0)
	rig.sound_cooldown = maxf(0.0, float(rig.sound_cooldown) - dt)

	if stage != prev_stage:
		rig.stage = stage
		_on_stage_change(game, rig, prev_stage, stage, reduced_fx)

	_step_slips_and_machinery(rig, stage, dt, reduced_mo)
	_step_berth_and_knocking(game, rig, stage, dt, reduced_fx, reduced_mo)
	_step_ambient_audio(game, rig, stage, dt, reduced_fx)
	_apply_visuals(game, rig, stage, dt, false)


# =============================================================================
# Build: Intake Trunk, Sorting Raceway & Press Feed Hood
# =============================================================================

static func _build_intake_and_raceway(parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	# Vertical intake chute descending from the high south-east gallery (ledger above).
	var intake_h := INTAKE_TOP.y - INTAKE_MOUTH.y
	var intake_mid := (INTAKE_TOP + INTAKE_MOUTH) * 0.5
	L.box(parent, "intake_trunk", intake_mid, Vector3(0.72, intake_h, 0.56), mats.iron, false)
	for band_y: float in [4.5, 6.8, 9.2, 11.1]:
		L.box(parent, "intake_collar", Vector3(INTAKE_TOP.x, band_y, INTAKE_TOP.z - 0.15), Vector3(0.84, 0.16, 0.68), mats.brass, false)
	L.cone(parent, "intake_hopper", INTAKE_MOUTH + Vector3(0.0, 0.42, 0.0), 0.34, 0.52, 0.85, mats.brass, 8)
	L.cylinder(parent, "intake_roller", INTAKE_MOUTH + Vector3(0.0, 0.08, 0.0), 0.16, 0.72, mats.brass, false, 10).rotation.z = PI * 0.5

	# Twin brass carrier rails along the full sorting raceway.
	for i in TRACK_MAIN.size() - 1:
		var a: Vector3 = TRACK_MAIN[i]
		var b: Vector3 = TRACK_MAIN[i + 1]
		_build_rail_segment(parent, "sort_rail_%d" % i, a, b, mats.brass, mats.iron, 0.18)

	# Slender overhead hanging iron drop-rods anchoring the high east track to the rafters.
	for anchor_z: float in [-16.0, -9.5, -2.5, 1.8]:
		var rod_top := 11.5
		var rod_bot := 5.95
		var mid_y := (rod_top + rod_bot) * 0.5
		L.cylinder(parent, "track_hanger", Vector3(11.4, mid_y, anchor_z), 0.035, rod_top - rod_bot, mats.iron, false, 6)
		L.box(parent, "track_hanger_yoke", Vector3(11.4, 5.98, anchor_z), Vector3(0.46, 0.12, 0.14), mats.brass, false)
	# Overhead diagonal hanger near the north curve into the Press Feed Hood.
	L.cylinder(parent, "north_curve_hanger", Vector3(8.6, 8.95, -18.8), 0.035, 5.6, mats.iron, false, 6)
	L.box(parent, "north_curve_yoke", Vector3(8.6, 6.18, -18.8), Vector3(0.46, 0.12, 0.14), mats.brass, false)

	# Light iron support stanchion under the south approach rail (clear of piers & bins).
	L.cylinder(parent, "approach_post", Vector3(11.4, 1.42, 11.4), 0.06, 2.84, mats.iron, false, 8)
	L.box(parent, "approach_foot", Vector3(11.4, 0.06, 11.4), Vector3(0.42, 0.12, 0.42), mats.basalt, false)


static func _build_sorting_reader_and_bypass(parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	var reader := Node3D.new()
	reader.name = "sorting_reader"
	reader.position = READER_POS
	parent.add_child(reader)

	# Grounded iron trestle frame holding the eye-level sorting deck (zero collisions).
	L.box(reader, "reader_plinth", Vector3(0.0, 0.10, 0.0), Vector3(1.18, 0.20, 1.96), mats.basalt, false)
	for sx: float in [-0.46, 0.46]:
		for sz: float in [-0.82, 0.82]:
			L.cylinder(reader, "reader_leg", Vector3(sx, 1.15, sz), 0.055, 2.10, mats.iron, false, 8)
	L.box(reader, "reader_table", Vector3(0.0, 1.72, 0.0), Vector3(1.06, 0.14, 1.84), mats.iron, false)
	L.box(reader, "reader_trim", Vector3(0.0, 1.80, 0.0), Vector3(1.12, 0.05, 1.90), mats.brass, false)

	# Brass sorting reader jaws & optical inspection arch right at y = 2.25.
	for sx: float in [-0.42, 0.42]:
		L.box(reader, "reader_cheek", Vector3(sx, 2.26, 0.0), Vector3(0.14, 0.96, 1.15), mats.iron, false)
		L.box(reader, "reader_brass_lip", Vector3(sx * 0.84, 2.25, 0.0), Vector3(0.05, 0.56, 0.96), mats.brass, false)
	L.box(reader, "reader_arch_top", Vector3(0.0, 2.74, 0.0), Vector3(1.04, 0.18, 1.18), mats.brass, false)

	# Glowing brass reading bar / tally sight glass inside the arch.
	var lens_mat := _make_shader_mat(1.0, LAMP_WARM, 0.4)
	rig.conduit_mats.append(lens_mat)
	L.box(reader, "reader_sight_bar", Vector3(0.0, 2.60, 0.0), Vector3(0.72, 0.10, 0.34), lens_mat, false)

	# Twin rotating brass feed rollers & side ratchet wheel.
	for rz: float in [-0.44, 0.44]:
		var r_pivot := Node3D.new()
		r_pivot.name = "feed_roller"
		r_pivot.position = Vector3(0.0, 2.34, rz)
		reader.add_child(r_pivot)
		L.cylinder(r_pivot, "roller_drum", Vector3.ZERO, 0.11, 0.78, mats.brass, false, 10).rotation.z = PI * 0.5
		L.box(r_pivot, "roller_cleat_a", Vector3(0.0, 0.0, 0.0), Vector3(0.74, 0.25, 0.04), mats.iron, false)
		L.box(r_pivot, "roller_cleat_b", Vector3(0.0, 0.0, 0.0), Vector3(0.74, 0.04, 0.25), mats.iron, false)
		rig.rollers.append(r_pivot)

	# Hinged Brass Redirect Vane & tall visible semaphore flag at the south split (z = +0.85 local).
	var vane := Node3D.new()
	vane.name = "redirect_vane"
	vane.position = Vector3(0.0, 2.25, 0.85)
	reader.add_child(vane)
	L.cylinder(vane, "vane_spindle", Vector3(0.0, 0.32, 0.0), 0.06, 0.96, mats.brass, false, 8)
	L.box(vane, "vane_blade", Vector3(0.0, 0.02, -0.34), Vector3(0.07, 0.28, 0.72), mats.brass, false)
	var flag_mat := _make_shader_mat(1.0, LAMP_RESTORED, 1.3)
	rig.bypass_mats.append(flag_mat)
	L.box(vane, "vane_flag", Vector3(0.0, 0.68, -0.22), Vector3(0.06, 0.30, 0.56), flag_mat, false)
	rig.diverter_vane = vane

	# Side Proof-Hold / Reject Pocket on the east flank of the reader (where blank slip rests in stage 2).
	var pocket := Node3D.new()
	pocket.name = "proof_hold_pocket"
	pocket.position = REJECT_POCKET_POS - READER_POS
	reader.add_child(pocket)
	L.box(pocket, "pocket_bracket", Vector3(-0.26, -0.18, 0.0), Vector3(0.56, 0.07, 0.36), mats.iron, false)
	L.box(pocket, "pocket_cradle", Vector3(0.0, -0.28, 0.0), Vector3(0.18, 0.10, 0.46), mats.brass, false)
	for pz: float in [-0.20, 0.20]:
		L.box(pocket, "pocket_clip", Vector3(0.0, -0.02, pz), Vector3(0.14, 0.42, 0.04), mats.brass, false)

	# West-side Brass Bypass Spur (curved around the aisle side of the reader).
	var bypass_mat := _make_shader_mat(1.0, LAMP_RESTORED, 2.2)
	rig.bypass_mats.append(bypass_mat)
	var spur_pts := [
		TRACK_REDIRECT[2],
		TRACK_REDIRECT[3],
		TRACK_REDIRECT[4],
		TRACK_REDIRECT[5],
		TRACK_REDIRECT[6],
	]
	for i in spur_pts.size() - 1:
		_build_rail_segment(parent, "bypass_spur_%d" % i, spur_pts[i], spur_pts[i + 1], bypass_mat, mats.iron, 0.14)
	# Slender strut tying the bypass apex cleanly back to the reader frame.
	L.box(reader, "bypass_arm", Vector3(-0.62, 2.20, 0.0), Vector3(1.18, 0.08, 0.14), mats.iron, false)

	# The singular Blank Proof Slip (hidden in stage 0, jammed in jaws in stage 1, parked in pocket in stage 2).
	var blank := Node3D.new()
	blank.name = "blank_proof_slip"
	blank.position = READER_JAW_POS
	parent.add_child(blank)
	var blank_mat := _make_shader_mat(0.0, Color.WHITE, 9.7)
	blank_mat.set_shader_parameter("blank_mix", 1.0)
	rig.blank_mat = blank_mat
	L.box(blank, "blank_clip", Vector3(0.0, 0.05, 0.0), Vector3(0.12, 0.07, 0.18), mats.iron, false)
	var sheet := _make_slip_sheet_mesh("blank_sheet", Vector2(0.42, 0.50), blank_mat)
	sheet.position = Vector3(0.0, -0.24, 0.0)
	sheet.rotation.y = PI * 0.5
	blank.add_child(sheet)
	# Cross-plane at slight angle so blank slip stays unmistakably legible from both front and side!
	var sheet_b := _make_slip_sheet_mesh("blank_sheet_side", Vector2(0.42, 0.50), blank_mat)
	sheet_b.position = Vector3(0.0, -0.24, 0.0)
	sheet_b.rotation.y = 0.0
	blank.add_child(sheet_b)
	rig.blank_slip = blank


static func _build_press_feed_hood(parent: Node3D, mats: Dictionary) -> void:
	var hood := Node3D.new()
	hood.name = "press_feed_hood"
	hood.position = PRESS_HOOD_POS
	parent.add_child(hood)
	L.box(hood, "hood_casing", Vector3(0.0, 0.0, -0.18), Vector3(1.15, 1.05, 0.72), mats.basalt, false)
	L.box(hood, "hood_frame", Vector3(0.0, 0.0, 0.18), Vector3(1.24, 1.14, 0.14), mats.brass, false)
	L.box(hood, "hood_throat", Vector3(0.0, 0.0, 0.12), Vector3(0.86, 0.78, 0.18), mats.dark, false)
	for sy: float in [-0.26, 0.0, 0.26]:
		L.box(hood, "hood_louver", Vector3(0.0, sy, 0.24), Vector3(0.92, 0.05, 0.14), mats.iron, false)


static func _build_name_slips(parent: Node3D, mats: Dictionary, rig: Dictionary, stage: int) -> void:
	var slips_root := Node3D.new()
	slips_root.name = "name_slips"
	parent.add_child(slips_root)

	var jam_stop: float = float(rig.jam_stop_s)
	var slip_group_count := SLIP_COUNT
	for i in slip_group_count:
		var holder := Node3D.new()
		holder.name = "name_slip_%02d" % i
		slips_root.add_child(holder)

		var smat := _make_shader_mat(0.0, LAMP_WARM, float(i) * 1.37 + 0.5)
		smat.set_shader_parameter("blank_mix", 0.0)
		rig.slip_mats.append(smat)

		L.box(holder, "carrier_clip", Vector3(0.0, 0.02, 0.0), Vector3(0.14, 0.08, 0.14), mats.brass, false)
		L.cylinder(holder, "carrier_hook", Vector3(0.0, -0.05, 0.0), 0.022, 0.10, mats.iron, false, 6)
		var sheet := _make_slip_sheet_mesh("slip_sheet", Vector2(0.36, 0.44), smat)
		sheet.position = Vector3(0.0, -0.30, 0.0)
		# Angled slightly so slips catch sightlines from both the center aisle and the east wing.
		sheet.rotation.y = 0.48 if (i % 2 == 0) else -0.48
		holder.add_child(sheet)

		var base_s := float(i) / float(slip_group_count)
		var active := true
		var cur_s := base_s
		if stage == 1:
			# On fresh build in stage 1: downstream track to Press is starved/empty;
			# upstream slips are bunched behind the jammed blank slip.
			if i < 6:
				cur_s = maxf(0.012, jam_stop - float(i) * SLIP_QUEUE_GAP)
				active = true
			else:
				cur_s = jam_stop - 0.01
				active = false

		rig.slips.append({
			"node": holder,
			"s": cur_s,
			"active": active,
			"phase": float(i) * 1.13,
			"rank": i,
		})


# =============================================================================
# Build: Overhead Brass Signal Conduit & Occupied Berth
# =============================================================================

static func _build_signal_conduit(parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	var a := Vector3(READER_POS.x + 0.42, 2.68, READER_POS.z)
	var b := Vector3(BERTH_POS.x - 0.42, 2.68, BERTH_POS.z)
	var mid := (a + b) * 0.5
	var length := a.distance_to(b)

	L.cylinder(parent, "conduit_pipe", mid + Vector3(0.0, 0.07, 0.0), 0.04, length, mats.iron, false, 8).rotation.z = PI * 0.5
	var glow_mat := _make_shader_mat(1.0, LAMP_WARM, 0.0)
	rig.conduit_mats.append(glow_mat)
	L.cylinder(parent, "conduit_glass", mid - Vector3(0.0, 0.04, 0.0), 0.036, length - 0.12, glow_mat, false, 8).rotation.z = PI * 0.5
	for frac: float in [0.15, 0.5, 0.85]:
		var cp := a.lerp(b, frac)
		L.box(parent, "conduit_clamp", cp, Vector3(0.10, 0.22, 0.14), mats.brass, false)


static func _build_occupied_berth(parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	var berth := Node3D.new()
	berth.name = "occupied_berth"
	berth.position = BERTH_POS
	berth.rotation.y = BERTH_YAW
	parent.add_child(berth)

	# Grounded iron threshold plinth & berth back frame (zero collisions).
	L.box(berth, "berth_floor_pad", Vector3(0.0, 0.06, 0.0), Vector3(1.88, 0.12, 1.32), mats.basalt, false)
	L.box(berth, "berth_frame_l", Vector3(-0.86, 1.36, 0.36), Vector3(0.14, 2.62, 0.26), mats.iron, false)
	L.box(berth, "berth_frame_r", Vector3(0.86, 1.36, 0.36), Vector3(0.14, 2.62, 0.26), mats.iron, false)
	L.box(berth, "berth_lintel", Vector3(0.0, 2.68, 0.36), Vector3(1.94, 0.20, 0.34), mats.brass, false)
	L.box(berth, "berth_back_dark", Vector3(0.0, 1.34, 0.44), Vector3(1.58, 2.44, 0.08), mats.dark, false)

	# Slatted iron berth hatch/grille (vibrates visibly when occupied knocking persists in stage 1).
	var grille_mat := _make_shader_mat(3.0, LAMP_WARM, 0.0)
	rig.berth_grille_mat = grille_mat
	var grille := Node3D.new()
	grille.name = "berth_grille"
	grille.position = Vector3(0.0, 1.48, 0.30)
	berth.add_child(grille)
	var grille_panel := MeshInstance3D.new()
	var gmesh := BoxMesh.new()
	gmesh.size = Vector3(1.42, 1.62, 0.06)
	grille_panel.mesh = gmesh
	grille_panel.material_override = grille_mat
	grille_panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grille.add_child(grille_panel)
	for sx: float in [-0.71, 0.71]:
		L.box(grille, "grille_stile", Vector3(sx, 0.0, -0.02), Vector3(0.07, 1.66, 0.08), mats.iron, false)
	for sy: float in [-0.80, 0.0, 0.80]:
		L.box(grille, "grille_rail", Vector3(0.0, sy, -0.02), Vector3(1.48, 0.07, 0.08), mats.brass, false)
	for li in 6:
		var ly := lerpf(-0.66, 0.66, float(li) / 5.0)
		if absf(ly) < 0.09:
			continue
		var louver := L.box(grille, "grille_louver", Vector3(0.0, ly, -0.04), Vector3(1.36, 0.045, 0.06), mats.iron, false)
		louver.rotation.x = 0.32
	rig.berth_grille = grille
	rig.berth_grille_base_z = grille.position.z

	# Mechanical brass knock-latch arm on the grille frame (kicks cleanly on each knock beat).
	var latch := Node3D.new()
	latch.name = "berth_knock_latch"
	latch.position = Vector3(-0.62, 1.38, 0.23)
	berth.add_child(latch)
	L.cylinder(latch, "latch_pin", Vector3.ZERO, 0.04, 0.12, mats.iron, false, 8).rotation.x = PI * 0.5
	L.box(latch, "latch_arm", Vector3(0.18, 0.0, -0.04), Vector3(0.36, 0.06, 0.05), mats.brass, false)
	rig.knock_latch = latch

	# Warm timber berth bench / shelf right in front of the grille holding the personal objects.
	L.box(berth, "berth_shelf_top", Vector3(0.0, 0.72, -0.18), Vector3(1.56, 0.09, 0.62), mats.warm_timber, false)
	for sx: float in [-0.66, 0.66]:
		L.box(berth, "berth_shelf_leg", Vector3(sx, 0.38, -0.18), Vector3(0.09, 0.62, 0.50), mats.iron, false)

	# --- PERSONAL OBJECTS (warm human presence: folded ochre scarf, glazed mug, brass locket, tally peg, berth tag) ---
	var personal := Node3D.new()
	personal.name = "personal_objects"
	personal.position = Vector3(0.0, 0.77, -0.18)
	berth.add_child(personal)

	# 1. Folded ochre wool worker's scarf/cap draped over the west corner of the shelf.
	Cloth.soft(personal, "scarf_fold_base", Vector3(-0.42, 0.06, 0.02), Vector3(0.48, 0.12, 0.36), SCARF, {"layers": 2, "band": Color("4a2a16"), "bands": 2}).rotation.y = 0.14
	Cloth.soft(personal, "scarf_fold_top", Vector3(-0.40, 0.15, 0.0), Vector3(0.40, 0.08, 0.30), SCARF, {"lumps": .08, "band": Color("4a2a16"), "bands": 2}).rotation.y = -0.08
	var tail := Cloth.hang(personal, "scarf_drape", Vector3(-0.56, -0.12, -0.26), Vector2(0.20, 0.40), SCARF, {"torn": .05, "band": Color("4a2a16"), "bands": 2})
	tail.rotation.x = 0.20

	# 2. Glazed cream ceramic mug with handle.
	L.cylinder(personal, "ceramic_mug", Vector3(0.18, 0.11, -0.04), 0.085, 0.20, mats.ceramic_cream, false, 12)
	L.cylinder(personal, "mug_rim", Vector3(0.18, 0.205, -0.04), 0.087, 0.02, mats.ceramic_dark, false, 12)
	L.box(personal, "mug_handle", Vector3(0.275, 0.11, -0.04), Vector3(0.055, 0.11, 0.03), mats.ceramic_cream, false)

	# 3. Small brass pocket-locket / watch & hand-notched wooden tally peg beside the mug.
	L.cylinder(personal, "brass_locket", Vector3(0.44, 0.028, -0.10), 0.072, 0.042, mats.brass, false, 12)
	L.cylinder(personal, "locket_face", Vector3(0.44, 0.052, -0.10), 0.056, 0.01, mats.ceramic_cream, false, 12)
	L.cylinder(personal, "tally_peg", Vector3(0.0, 0.035, 0.12), 0.026, 0.28, mats.warm_timber, false, 8).rotation = Vector3(0.0, 0.42, PI * 0.5)
	rig.berth_personal = personal

	# 4. Hanging stamped brass berth-tag on a cord from the right frame post (swings on knocks!).
	var tag_pivot := Node3D.new()
	tag_pivot.name = "berth_tag_pivot"
	tag_pivot.position = Vector3(0.68, 1.98, 0.22)
	berth.add_child(tag_pivot)
	L.cylinder(tag_pivot, "tag_cord", Vector3(0.0, -0.14, 0.0), 0.01, 0.28, mats.iron, false, 6)
	L.box(tag_pivot, "tag_plate", Vector3(0.0, -0.32, 0.0), Vector3(0.14, 0.20, 0.025), mats.brass, false)
	rig.berth_tag = tag_pivot

	# --- RESPONDING BERTH CAGE LAMP ---
	var lamp_root := Node3D.new()
	lamp_root.name = "berth_cage_lamp"
	lamp_root.position = BERTH_LIGHT_OFFSET
	berth.add_child(lamp_root)
	# Wall bracket tying lamp to the berth lintel & overhead conduit.
	L.box(lamp_root, "lamp_arm", Vector3(0.0, 0.30, 0.34), Vector3(0.10, 0.10, 0.72), mats.iron, false)
	L.cone(lamp_root, "lamp_hood", Vector3(0.0, 0.19, 0.0), 0.26, 0.10, 0.16, mats.brass, 12)
	L.cylinder(lamp_root, "lamp_base_cap", Vector3(0.0, -0.22, 0.0), 0.16, 0.06, mats.brass, false, 12)
	for ang_i in 4:
		var ang := float(ang_i) * PI * 0.5 + PI * 0.25
		L.cylinder(lamp_root, "lamp_cage_bar", Vector3(cos(ang) * 0.17, -0.02, sin(ang) * 0.17), 0.014, 0.36, mats.iron, false, 6)

	var lamp_mat := _make_shader_mat(2.0, LAMP_WARM, 0.0)
	rig.berth_lamp_mat = lamp_mat
	var globe := L.cylinder(lamp_root, "lamp_globe", Vector3(0.0, -0.02, 0.0), 0.135, 0.32, lamp_mat, false, 14)
	(globe.get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var light := OmniLight3D.new()
	light.name = "berth_responding_light"
	light.position = Vector3(0.0, -0.08, -0.06)
	light.light_color = LAMP_WARM
	light.light_energy = 2.35
	light.omni_range = 8.5
	light.shadow_enabled = false
	lamp_root.add_child(light)
	rig.berth_light = light


# =============================================================================
# Runtime Step: Slips, Sorting Machinery, Berth Light & Knocking
# =============================================================================

static func _on_stage_change(game, rig: Dictionary, prev: int, now: int, reduced_fx: bool) -> void:
	if now == 1:
		rig.knock_timer = 0.45
		rig.knock_step = 0
		rig.stall_groan_timer = 2.4
		_play_spatial(game, rig, "gear_grind", READER_JAW_POS, 0.84, -12.5, reduced_fx)
	elif now == 2:
		rig.flow_beat_timer = REDIRECT_BEAT_SEC * 0.7
		_reseed_redirect_slips(rig)
		_play_spatial(game, rig, "key_turn", READER_JAW_POS, 0.94, -12.5, reduced_fx)
	elif now == 0 and prev != 0:
		rig.flow_beat_timer = FLOW_BEAT_SEC * 0.7
		_reseed_normal_slips(rig)


static func _reseed_redirect_slips(rig: Dictionary) -> void:
	# Reactivate drained slips cleanly spaced around the circuit so the redirected
	# stream resumes smoothly with even spacing and zero bunching behind the diverter.
	var n: int = rig.slips.size()
	var split_s: float = float(rig.redirect_split_s)
	var step_s := 1.0 / float(maxi(1, n))
	for i in n:
		var slip: Dictionary = rig.slips[i]
		if not bool(slip.active):
			slip.active = true
		# Preserve any queued slips near the split while smoothly spacing the rest.
		if i < 6:
			slip.s = fposmod(split_s - float(i) * step_s * 0.75, 1.0)
		else:
			slip.s = fposmod(split_s - float(i) * step_s, 1.0)


static func _reseed_normal_slips(rig: Dictionary) -> void:
	var n: int = rig.slips.size()
	for i in n:
		var slip: Dictionary = rig.slips[i]
		slip.active = true
		slip.s = float(i) / float(maxi(1, n))


static func _step_slips_and_machinery(rig: Dictionary, stage: int, dt: float, reduced_mo: bool) -> void:
	var speed := SLIP_SPEED * (0.55 if reduced_mo else 1.0)
	var jam_stop: float = float(rig.jam_stop_s)
	var rejoin_s: float = float(rig.rejoin_s)

	var diverter_target := DIVERTER_OPEN_RAD if stage == 2 else 0.0
	rig.diverter_angle = move_toward(float(rig.diverter_angle), diverter_target, dt * (2.2 if reduced_mo else 4.2))
	rig.bypass_lit = move_toward(float(rig.bypass_lit), 1.0 if stage == 2 else 0.0, dt * 3.0)
	var flow_target := 0.5 if stage == 1 else (1.0 if stage == 2 else 0.0)
	rig.flow_state = move_toward(float(rig.flow_state), flow_target, dt * 2.8)

	# Spin sorting feed rollers: steady in stage 0 & 2, hesitating/jammed shudder in stage 1.
	var roller_step := dt * (1.8 if reduced_mo else 4.0)
	for r_v: Variant in rig.rollers:
		var r := r_v as Node3D
		if not is_instance_valid(r):
			continue
		if stage == 1:
			var jitter := sin(float(rig.clock) * 14.0) * (0.015 if reduced_mo else 0.055)
			r.rotation.x = lerpf(r.rotation.x, jitter, minf(1.0, dt * 10.0))
		else:
			r.rotation.x = fposmod(r.rotation.x + roller_step, TAU)

	# Advance slips according to stage.
	if stage == 1:
		# Sort upstream slips by s descending so they stack cleanly behind the jammed blank slip.
		var upstream: Array = []
		for slip: Dictionary in rig.slips:
			if not bool(slip.active):
				continue
			var s_val: float = float(slip.s)
			if s_val > rejoin_s:
				# Downstream slips drain out into the Press Feed Hood and do NOT recycle.
				s_val += speed * 1.45 * dt
				if s_val >= 1.0:
					slip.active = false
					slip.s = jam_stop
				else:
					slip.s = s_val
			else:
				upstream.append(slip)

		upstream.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a.s) > float(b.s)
		)
		for idx in upstream.size():
			var slip: Dictionary = upstream[idx]
			var cap_s := maxf(0.012, jam_stop - float(idx) * SLIP_QUEUE_GAP)
			var next_s := float(slip.s) + speed * dt
			if next_s >= cap_s:
				slip.s = cap_s
			else:
				slip.s = next_s
	else:
		# Smooth continuous circulation toward the Press (via main rail in 0, bypass spur in 2).
		for slip: Dictionary in rig.slips:
			slip.active = true
			slip.s = fposmod(float(slip.s) + speed * dt, 1.0)


static func _step_berth_and_knocking(
	game,
	rig: Dictionary,
	stage: int,
	dt: float,
	reduced_fx: bool,
	reduced_mo: bool
) -> void:
	var lit_target := 0.0 if stage == 1 else (1.0 if stage == 2 else 0.88)
	var lit_rate := 2.6 if reduced_fx else 4.5
	rig.lit_level = move_toward(float(rig.lit_level), lit_target, dt * lit_rate)

	# Decay knock impulse smoothly.
	rig.knock_pulse = maxf(0.0, float(rig.knock_pulse) - dt * (1.85 if reduced_mo else 2.8))

	if stage == 1:
		rig.knock_timer = float(rig.knock_timer) - dt
		if float(rig.knock_timer) <= 0.0:
			var step_i: int = int(rig.knock_step)
			var base_wait: float = float(KNOCK_CADENCE[step_i % KNOCK_CADENCE.size()])
			rig.knock_step = (step_i + 1) % KNOCK_CADENCE.size()
			rig.knock_timer = base_wait * (1.45 if reduced_fx else 1.0)

			# Trigger visible & spatial-audio knock from inside the dark occupied berth!
			rig.knock_pulse = 1.0
			rig.knock_count = int(rig.knock_count) + 1
			var kick := (0.45 if reduced_mo else 1.35) * (1.0 if (step_i % 2 == 0) else -0.85)
			rig.tag_vel = float(rig.tag_vel) + kick
			var pitch := 0.70 if (step_i % 2 == 0) else 0.76
			_play_spatial(game, rig, "lever", BERTH_POS + Vector3(0.0, 1.35, 0.0), pitch, -11.5, reduced_fx)
	else:
		rig.knock_timer = 0.55

	# Spring-damper physics on the hanging brass berth tag.
	var ang: float = float(rig.tag_angle)
	var vel: float = float(rig.tag_vel)
	var stiffness := 14.0 if reduced_mo else 24.0
	var damping := 5.2 if reduced_mo else 3.4
	vel += (-stiffness * ang - damping * vel) * dt
	ang += vel * dt
	rig.tag_angle = clampf(ang, -0.45, 0.45)
	rig.tag_vel = vel


static func _step_ambient_audio(game, rig: Dictionary, stage: int, dt: float, reduced_fx: bool) -> void:
	if stage == 1:
		# Subtle stalled sorting roller groan only during the long quiet rest of the knock phrase.
		rig.stall_groan_timer = float(rig.stall_groan_timer) - dt
		if float(rig.stall_groan_timer) <= 0.0:
			rig.stall_groan_timer = 5.4 * (1.45 if reduced_fx else 1.0)
			if float(rig.knock_timer) > 1.35:
				_play_spatial(game, rig, "gear_grind", READER_JAW_POS, 0.86, -16.0, reduced_fx)
		return

	rig.flow_beat_timer = float(rig.flow_beat_timer) - dt
	if float(rig.flow_beat_timer) <= 0.0:
		var base := REDIRECT_BEAT_SEC if stage == 2 else FLOW_BEAT_SEC
		rig.flow_beat_timer = base * (1.45 if reduced_fx else 1.0)
		var pitch := 1.04 if stage == 2 else 1.12
		_play_spatial(game, rig, "key_turn", READER_JAW_POS, pitch, -16.5, reduced_fx)


static func _apply_visuals(game, rig: Dictionary, stage: int, _dt: float, immediate: bool) -> void:
	var reduced_fx := _reduced_fx(game)
	var reduced_mo := _reduced_motion(game)
	var rfx := 1.0 if reduced_fx else 0.0
	var rmo := 1.0 if reduced_mo else 0.0
	var sim_t: float = float(rig.sim_time)
	var clk: float = float(rig.clock)
	var lit: float = float(rig.lit_level)
	var flow_st: float = float(rig.flow_state)
	var kpulse: float = float(rig.knock_pulse)
	var motion_damp := 0.25 if reduced_mo else 1.0

	if immediate:
		lit = 0.0 if stage == 1 else (1.0 if stage == 2 else 0.88)
		rig.lit_level = lit
		rig.diverter_angle = DIVERTER_OPEN_RAD if stage == 2 else 0.0
		rig.bypass_lit = 1.0 if stage == 2 else 0.0
		flow_st = 0.5 if stage == 1 else (1.0 if stage == 2 else 0.0)
		rig.flow_state = flow_st

	# 1. Update diverter vane angle.
	var vane: Node3D = rig.diverter_vane as Node3D
	if is_instance_valid(vane):
		vane.rotation.y = float(rig.diverter_angle)

	# 2. Update blank proof slip placement (hidden in 0, jammed in jaws in 1, parked in side pocket in 2).
	var blank: Node3D = rig.blank_slip as Node3D
	if is_instance_valid(blank):
		blank.visible = (stage != 0)
		if stage == 1:
			var shudder := sin(clk * 20.0) * 0.018 * motion_damp
			blank.position = READER_JAW_POS + Vector3(shudder, 0.0, 0.0)
			blank.rotation = Vector3(0.06, 0.12, 0.14 + shudder * 1.4)
		elif stage == 2:
			blank.position = REJECT_POCKET_POS
			blank.rotation = Vector3(0.0, 0.0, 0.0)
	if rig.blank_mat is ShaderMaterial:
		var bm: ShaderMaterial = rig.blank_mat as ShaderMaterial
		bm.set_shader_parameter("sim_time", sim_t)
		bm.set_shader_parameter("flow_state", flow_st)
		bm.set_shader_parameter("reduced_fx", rfx)
		bm.set_shader_parameter("reduced_motion", rmo)

	# 3. Position all physical name slips along active track (main in 0/1, redirect spur in 2).
	var curve: Dictionary = rig.redirect_curve if stage == 2 else rig.main_curve
	var rejoin_s: float = float(rig.redirect_rejoin_s) if stage == 2 else float(rig.rejoin_s)
	var jam_stop: float = float(rig.jam_stop_s)
	var upstream_q := 0
	var downstream_n := 0

	for i in rig.slips.size():
		var slip: Dictionary = rig.slips[i]
		var node: Node3D = slip.node as Node3D
		if not is_instance_valid(node):
			continue
		var active: bool = bool(slip.active)
		node.visible = active
		var smat: ShaderMaterial = rig.slip_mats[i] as ShaderMaterial
		if smat != null:
			smat.set_shader_parameter("sim_time", sim_t)
			smat.set_shader_parameter("flow_state", flow_st)
			smat.set_shader_parameter("reduced_fx", rfx)
			smat.set_shader_parameter("reduced_motion", rmo)
		if not active:
			continue
		var s_val: float = float(slip.s)
		var sample := _sample_path(curve, s_val)
		var pos: Vector3 = sample.pos
		var tangent: Vector3 = sample.dir
		if stage == 1 and s_val <= jam_stop + 0.005:
			upstream_q += 1
			var bump := sin(clk * 11.0 + float(slip.phase)) * 0.014 * motion_damp
			pos += Vector3(bump, 0.0, 0.0)
		elif s_val > rejoin_s:
			downstream_n += 1
		node.position = pos
		var yaw := atan2(tangent.x, tangent.z)
		var sway := sin(sim_t * 2.4 + float(slip.phase)) * 0.05 * motion_damp
		node.rotation = Vector3(sway * 0.4, yaw, sway)

	rig.upstream_queued_count = upstream_q
	rig.downstream_active_count = downstream_n

	# 4. Update conduit, reader lens, and redirect bypass shader materials.
	for mat_v: Variant in rig.conduit_mats:
		if mat_v is ShaderMaterial:
			var sm: ShaderMaterial = mat_v as ShaderMaterial
			sm.set_shader_parameter("sim_time", sim_t)
			sm.set_shader_parameter("lit_level", lit)
			sm.set_shader_parameter("flow_state", flow_st)
			sm.set_shader_parameter("reduced_fx", rfx)
			sm.set_shader_parameter("reduced_motion", rmo)
	for mat_v: Variant in rig.bypass_mats:
		if mat_v is ShaderMaterial:
			var sm: ShaderMaterial = mat_v as ShaderMaterial
			sm.set_shader_parameter("sim_time", sim_t)
			sm.set_shader_parameter("lit_level", float(rig.bypass_lit))
			sm.set_shader_parameter("flow_state", 1.0)
			sm.set_shader_parameter("reduced_fx", rfx)
			sm.set_shader_parameter("reduced_motion", rmo)

	# 5. Update Occupied Berth responding lamp, slatted grille knock motion, latch & hanging tag.
	if rig.berth_lamp_mat is ShaderMaterial:
		var lm: ShaderMaterial = rig.berth_lamp_mat as ShaderMaterial
		lm.set_shader_parameter("sim_time", sim_t)
		lm.set_shader_parameter("lit_level", lit)
		lm.set_shader_parameter("reduced_fx", rfx)
		lm.set_shader_parameter("reduced_motion", rmo)

	var berth_light: OmniLight3D = rig.berth_light as OmniLight3D
	if is_instance_valid(berth_light):
		var target_col := LAMP_RESTORED if stage == 2 else LAMP_WARM
		berth_light.light_color = target_col
		var base_energy := (1.55 if stage == 2 else 1.40) if reduced_fx else (2.70 if stage == 2 else 2.35)
		var breath := 1.0 if reduced_fx else (0.94 + 0.06 * sin(clk * 2.2))
		berth_light.light_energy = base_energy * lit * breath

	var grille: Node3D = rig.berth_grille as Node3D
	if is_instance_valid(grille):
		var rap_z := -kpulse * (0.022 if reduced_mo else 0.055)
		grille.position.z = float(rig.berth_grille_base_z) + rap_z
	if rig.berth_grille_mat is ShaderMaterial:
		var gm: ShaderMaterial = rig.berth_grille_mat as ShaderMaterial
		gm.set_shader_parameter("knock_pulse", kpulse)
		gm.set_shader_parameter("lit_level", lit)
		gm.set_shader_parameter("reduced_fx", rfx)
		gm.set_shader_parameter("reduced_motion", rmo)

	var latch: Node3D = rig.knock_latch as Node3D
	if is_instance_valid(latch):
		# Crisp mechanical kick on the knock-latch arm (remains readable even in reduced_motion!).
		latch.rotation.z = kpulse * (0.28 if reduced_mo else 0.52)

	var tag: Node3D = rig.berth_tag as Node3D
	if is_instance_valid(tag):
		tag.rotation.z = float(rig.tag_angle)


# =============================================================================
# Restrained Spatial Audio (Existing Non-Major Cues Only, Anti-Spam)
# =============================================================================

static func _play_spatial(
	game,
	rig: Dictionary,
	cue: String,
	pos: Vector3,
	pitch: float,
	vol_db: float,
	reduced_fx: bool
) -> bool:
	if float(rig.sound_cooldown) > 0.0:
		return false
	if not _listener_in_receiving_floor(game, pos):
		return false
	var root: Node3D = game.get("level_root") as Node3D
	if not is_instance_valid(root):
		return false
	var final_db := vol_db - (3.0 if reduced_fx else 0.0)
	var audio: Variant = game.get("audio_3d")
	if is_instance_valid(audio) and audio.has_method("play_at"):
		audio.play_at(root, cue, pos, pitch, SOUND_HEAR_RANGE, final_db)
		rig.sound_cooldown = MIN_SOUND_GAP * (1.35 if reduced_fx else 1.0)
		return true
	if game.has_method("_sound_at"):
		game._sound_at(cue, pos, pitch)
		rig.sound_cooldown = MIN_SOUND_GAP * (1.35 if reduced_fx else 1.0)
		return true
	return false


static func _listener_in_receiving_floor(game, source_pos: Vector3) -> bool:
	var player: Node3D = game.get("player") as Node3D
	if not is_instance_valid(player):
		return true
	var p: Vector3 = player.global_position
	if absf(p.x) > 23.0 or absf(p.z) > 23.0 or p.y > 9.0:
		return false
	return p.distance_to(source_pos) <= SOUND_HEAR_RANGE


# =============================================================================
# Geometry, Path & Read-Only Helpers
# =============================================================================

static func _build_rail_segment(
	parent: Node3D,
	seg_name: String,
	a: Vector3,
	b: Vector3,
	rail_mat: Material,
	tie_mat: Material,
	half_sep: float
) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.01:
		return
	var mid := (a + b) * 0.5
	var dir := delta / length
	var up := Vector3.UP if absf(dir.y) < 0.96 else Vector3.RIGHT
	var basis := Basis.looking_at(dir, up)

	var seg := Node3D.new()
	seg.name = seg_name
	seg.position = mid
	seg.basis = basis
	parent.add_child(seg)

	for sx: float in [-half_sep, half_sep]:
		var bar := L.box(seg, "rail_bar", Vector3(sx, 0.0, 0.0), Vector3(0.055, 0.065, length + 0.04), rail_mat, false)
		(bar.get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var tie_count := maxi(1, int(floor(length / 2.2)))
	for k in tie_count:
		var tz := lerpf(-length * 0.42, length * 0.42, (float(k) + 0.5) / float(tie_count))
		var tie := L.box(seg, "rail_tie", Vector3(0.0, 0.045, tz), Vector3(half_sep * 2.35, 0.04, 0.10), tie_mat, false)
		(tie.get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _make_slip_sheet_mesh(mesh_name: String, size: Vector2, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	var q := QuadMesh.new()
	q.size = size
	q.subdivide_depth = 4
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _precompute_path(points: Array) -> Dictionary:
	var cum := PackedFloat32Array()
	var total := 0.0
	cum.append(0.0)
	for i in range(1, points.size()):
		total += (points[i] as Vector3).distance_to(points[i - 1] as Vector3)
		cum.append(total)
	return {"points": points, "cum": cum, "total": maxf(0.001, total)}


static func _path_s_at_vertex(curve: Dictionary, idx: int) -> float:
	var cum: PackedFloat32Array = curve.cum
	if idx <= 0:
		return 0.0
	if idx >= cum.size():
		return 1.0
	return float(cum[idx]) / float(curve.total)


static func _sample_path(curve: Dictionary, s: float) -> Dictionary:
	var points: Array = curve.points
	var cum: PackedFloat32Array = curve.cum
	var total: float = float(curve.total)
	var dist := clampf(s, 0.0, 1.0) * total
	for i in range(1, cum.size()):
		if dist <= float(cum[i]) or i == cum.size() - 1:
			var seg_start: float = float(cum[i - 1])
			var seg_len: float = maxf(0.0001, float(cum[i]) - seg_start)
			var u := clampf((dist - seg_start) / seg_len, 0.0, 1.0)
			var a: Vector3 = points[i - 1]
			var b: Vector3 = points[i]
			var d := (b - a).normalized()
			return {"pos": a.lerp(b, u), "dir": d if d.length_squared() > 0.001 else Vector3.FORWARD}
	return {"pos": points[0], "dir": Vector3.FORWARD}


static func _make_shader_mat(mode_val: float, warm: Color, phase: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = STREAM_SHADER
	sm.set_shader_parameter("mode", mode_val)
	sm.set_shader_parameter("warm_color", Vector3(warm.r, warm.g, warm.b))
	sm.set_shader_parameter("phase_offset", phase)
	return sm


static func _is_paused(game) -> bool:
	var p: Variant = game.get("paused")
	if p is bool and p:
		return true
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	var tree: Variant = game.get_tree() if game.has_method("get_tree") else null
	if tree is SceneTree and (tree as SceneTree).paused:
		return true
	return false


static func _reduced_fx(game) -> bool:
	var s: Variant = game.get("settings")
	if not (s is Dictionary):
		return false
	var v: Variant = (s as Dictionary).get("reduced_effects", false)
	return v is bool and v


static func _reduced_motion(game) -> bool:
	var s: Variant = game.get("settings")
	if not (s is Dictionary):
		return false
	var v: Variant = (s as Dictionary).get("reduced_motion", false)
	return v is bool and v


static func _materials(game) -> Dictionary:
	var src: Dictionary = {}
	if game != null and game.get("mats") is Dictionary:
		src = game.mats as Dictionary
	var out := {}
	var fallbacks := {
		"basalt": [Color("3f383c"), 0.88, 0.08],
		"dark": [Color("1c181b"), 0.82, 0.25],
		"iron": [Color("6b727a"), 0.48, 0.82],
		"brass": [Color("d8ab64"), 0.34, 0.88],
	}
	for key: String in fallbacks:
		if src.has(key) and src[key] is Material:
			out[key] = src[key]
		else:
			var spec: Array = fallbacks[key]
			out[key] = _make_mat(spec[0], float(spec[1]), float(spec[2]))

	out["warm_timber"] = preload("res://scripts/surfaces.gd").grain(_make_mat(WARM_TIMBER, 0.84, 0.04), "timber", .48, true)
	out["ochre_cloth"] = _make_mat(OCHRE_CLOTH, 0.90, 0.0)
	out["ochre_stripe"] = _make_mat(OCHRE_STRIPE, 0.92, 0.0)
	out["ceramic_cream"] = _make_mat(CERAMIC_CREAM, 0.28, 0.04)
	out["ceramic_dark"] = _make_mat(CERAMIC_DARK, 0.35, 0.06)
	return out


static func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	return mat
