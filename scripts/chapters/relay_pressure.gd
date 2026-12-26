extends RefCounted

## Chapter VII ("The Long Relay — Relay Exchange") spatial blowback advance cues
## & Dot Ferrance's upstream Dispatch pressure-dump warning.
##
## Wired exclusively through Exchange callbacks (`relay_exchange.gd`):
##   * Teaches dangerous blowback timing diegetically through three physical channels:
##       1. Rattling pipework (south condenser collars, catch-grate feeder pipe & flapper,
##          overhead N-S trunk sleeves, and North Manifold hinged blast louvers).
##       2. Condensation (custom `relay_pressure.gdshader` wet jackets on stressed pipework,
##          spreading floor condensation/steam bands painting the exact blowback lanes, and
##          accelerating MultiMesh condensation drip beads).
##       3. Directional spatial sound (existing non-major Audio3D cues emanating from the
##          nearest stressed pipework with strict anti-spam cooldowns and cue deduplication).
##   * If `st.get("drill_helped", false)` (Dot handled the pressure dump in Dispatch),
##     her Dispatch tie-in relay at the south wall (mirrored at the North Manifold riser)
##     fires a distinct rose-brass upstream warning 1.8s earlier (before local pipe rattle
##     even begins), sends a visible wave north along the trunk, and bleeds off the leading
##     pressure spike — widening the safe crossing window by +0.6s per cycle and softening
##     peak blowback impulse.
##
## Guarantees:
##   * Zero collision bodies / shapes / Area3D (preserves all geometry & manual routes).
##   * Zero writes to `st`, `story_flags`, or `noise_events`.
##   * No reference cycles to `root`, `game`, or `st` in metadata.
##   * Full `reduced_motion` and `reduced_effects` support in `game.settings`.

const L = preload("res://scripts/level_builder.gd")
const PRESSURE_SHADER = preload("res://shaders/relay_pressure.gdshader")

const META_KEY := &"relay_pressure"
const CONTAINER_NAME := "relay_pressure"

# Footprint & landmarks matching relay_exchange.gd (read-only constants)
const X_MIN := -26.0
const X_MAX := 24.0
const Z_MIN := -44.0
const Z_MAX := 2.0
const HIGH_Y := 6.2

const CONDENSER_POS := Vector3(-4.8, 1.45, -13.6)
const PISTON_NOZZLE_POS := Vector3(-1.4, 0.65, -14.3)
const NORTH_VENT_X := [-6.5, 6.5]
const NORTH_VENT_Z := -41.0
const NORTH_VENT_Y := HIGH_Y + 2.35

# Dot Ferrance's upstream Dispatch tie-in landmarks (south Dispatch wall & north riser repeater)
const DOT_SOUTH_POS := Vector3(-5.5, 2.55, 1.13)
const DOT_NORTH_POS := Vector3(-3.8, HIGH_Y + 2.35, -39.60)
const TRUNK_WAVE_X := -3.8
const TRUNK_WAVE_Y := 10.6
const TRUNK_WAVE_Z_START := 0.5
const TRUNK_WAVE_Z_END := -38.5

# Blowback cycle timing (9.6s preserved cadence)
const CYCLE_PERIOD := 9.6
const UPSTREAM_START := 2.6       # Dot's earlier upstream warning (drill_helped == true only)
const WARNING_START := 4.4        # Local Exchange rattling pipework & condensation buildup
const BLOWBACK_START_BASE := 6.8  # Normal dangerous blowback eruption (2.4s advance lead, 2.8s burst)
const BLOWBACK_START_DOT := 7.4   # Dot's upstream bleed delays eruption +0.6s (4.8s total lead, 2.2s burst)

# Tactical advantage modifiers when Dot performed the pressure dump in Dispatch
const PUSH_SCALE_BASE := 1.0
const PUSH_SCALE_DOT := 0.72
const SCALD_DAMAGE_BASE := 10
const SCALD_DAMAGE_DOT := 6

# Audio suppression & spatial range guards
const MIN_SOUND_GAP := 0.95
const SAME_CUE_GAP := 1.85
const SOUND_HEAR_RANGE := 32.0

# Palette (matching relay_exchange.gd and relay_shift.gd C_DOT)
const PRESSURE_RED := Color("ff5c2c")
const AMBER_BRASS := Color("ffbe68")
const FLOW_TEAL := Color("5be8dc")
const FROST_BLUE := Color("88e9f5")
const DOT_ROSE := Color("f2a3b4")
const DOT_WARM := Color("ffcf9e")

# Drip bead pool counts
const LOWER_DRIP_COUNT := 18
const NORTH_DRIP_COUNT := 24


# =============================================================================
# Public API (Wired via relay_exchange.gd callbacks)
# =============================================================================

static func build(game, root: Node3D, st: Dictionary, _exchange_refs: Dictionary = {}) -> void:
	if not is_instance_valid(root):
		return
	var existing: Node = root.get_node_or_null(CONTAINER_NAME)
	if is_instance_valid(existing):
		existing.queue_free()

	var holder := Node3D.new()
	holder.name = CONTAINER_NAME
	root.add_child(holder)

	var mats := _materials(game)
	var helped := is_dot_helped(st)
	var frozen := bool(st.get("exchange_frozen", false))
	var stabilized := bool(st.get("exchange_stabilized", false)) or frozen
	var done := bool(st.get("exchange_done", false))

	var rig := {
		"holder": holder,
		"mats": mats,
		"clock": 0.0,
		"cycle_t": 0.0,
		"cycle_index": 0,
		"phase": "calm",
		"drill_helped": helped,
		"warning_mix": 0.0,
		"blowback_mix": 0.0,
		"upstream_mix": 0.0,
		"lower_pipes": [],
		"north_pipes": [],
		"trunk_sleeves": [],
		"north_louvers": [],
		"lower_shader_mats": [],
		"north_shader_mats": [],
		"dot_shader_mats": [],
		"lower_drips": null,
		"lower_drip_seeds": [],
		"north_drips": null,
		"north_drip_seeds": [],
		"lower_plume": null,
		"north_plumes": [],
		"lower_light": null,
		"north_lights": [],
		"dot_root": null,
		"dot_clappers": [],
		"dot_lights": [],
		"dot_wave": null,
		"sound_cooldown": 0.0,
		"last_cue": "",
		"last_cue_time": -10.0,
		"last_upstream_cycle": -1,
		"last_upstream_mid_cycle": -1,
		"last_warning_cycle": -1,
		"last_warning_mid_cycle": -1,
		"last_blowback_cycle": -1,
		"warn_alt": 0,
		# Diagnostic snapshots for deterministic verification
		"last_rattle_offset": 0.0,
		"last_louver_angle": 0.0,
		"last_clapper_angle": 0.0,
		"last_wave_z": TRUNK_WAVE_Z_START,
	}

	_build_lower_pipework(game, holder, mats, rig)
	_build_trunk_sleeves(holder, mats, rig)
	_build_north_manifold_vents(game, holder, mats, rig)
	_build_dot_upstream_station(game, holder, mats, rig)
	_build_condensation_drips(holder, mats, rig)

	root.set_meta(META_KEY, rig)
	sync_state(game, st)
	_apply_visuals(game, rig, st, 0.0, true)


static func step(game, st: Dictionary, _exchange_refs: Dictionary, delta: float) -> void:
	if game == null:
		return
	var root: Node3D = game.get("level_root") as Node3D
	if not is_instance_valid(root) or not root.has_meta(META_KEY):
		return
	var rig: Dictionary = root.get_meta(META_KEY)
	if not is_instance_valid(rig.get("holder")):
		return
	if _is_paused(game):
		return

	var dt := clampf(delta, 0.0, 0.1)
	if dt <= 0.0:
		return

	var helped := is_dot_helped(st)
	if helped != bool(rig.drill_helped):
		rig.drill_helped = helped
		_sync_dot_visibility(rig, helped)

	rig.clock = float(rig.clock) + dt
	rig.sound_cooldown = maxf(0.0, float(rig.sound_cooldown) - dt)

	var done := bool(st.get("exchange_done", false))
	if done:
		rig.phase = "settled"
		rig.warning_mix = move_toward(float(rig.warning_mix), 0.0, dt * 3.5)
		rig.blowback_mix = move_toward(float(rig.blowback_mix), 0.0, dt * 4.5)
		rig.upstream_mix = move_toward(float(rig.upstream_mix), 0.0, dt * 3.5)
		_apply_visuals(game, rig, st, dt, false)
		return

	var prev_t := float(rig.cycle_t)
	var next_t := prev_t + dt
	if next_t >= CYCLE_PERIOD:
		next_t = fposmod(next_t, CYCLE_PERIOD)
		rig.cycle_index = int(rig.cycle_index) + 1
	rig.cycle_t = next_t

	var phase := phase_at(next_t, helped)
	rig.phase = phase

	var blow_start := blowback_start(helped)
	var target_up := 0.0
	var target_warn := 0.0
	var target_blow := 0.0

	if phase == "upstream":
		var u := clampf((next_t - UPSTREAM_START) / maxf(0.01, WARNING_START - UPSTREAM_START), 0.0, 1.0)
		target_up = sin(u * PI * 0.85 + 0.15)
	elif phase == "warning":
		var w := clampf((next_t - WARNING_START) / maxf(0.01, blow_start - WARNING_START), 0.0, 1.0)
		target_warn = clampf(0.28 + 0.72 * w, 0.0, 1.0)
		if helped:
			target_up = maxf(0.0, 1.0 - w * 1.4)
	elif phase == "blowback":
		var b := clampf((next_t - blow_start) / maxf(0.01, CYCLE_PERIOD - blow_start), 0.0, 1.0)
		target_warn = 1.0
		target_blow = clampf(sin(minf(1.0, b * 1.15) * PI) * 0.35 + 0.78, 0.0, 1.0)

	var reduced_mo := _reduced_motion(game)
	var rate := 3.2 if reduced_mo else 6.0
	rig.upstream_mix = move_toward(float(rig.upstream_mix), target_up, dt * rate)
	rig.warning_mix = move_toward(float(rig.warning_mix), target_warn, dt * rate)
	rig.blowback_mix = move_toward(float(rig.blowback_mix), target_blow, dt * (rate * 1.35))

	_step_directional_audio(game, rig, st, phase, next_t, helped)
	_apply_visuals(game, rig, st, dt, false)


static func sync_state(game, st: Dictionary) -> void:
	if game == null:
		return
	var root: Node3D = game.get("level_root") as Node3D
	if not is_instance_valid(root) or not root.has_meta(META_KEY):
		return
	var rig: Dictionary = root.get_meta(META_KEY)
	var helped := is_dot_helped(st)
	rig.drill_helped = helped
	_sync_dot_visibility(rig, helped)
	if bool(st.get("exchange_done", false)):
		rig.phase = "settled"
		rig.warning_mix = 0.0
		rig.blowback_mix = 0.0
		rig.upstream_mix = 0.0
	_apply_visuals(game, rig, st, 0.0, true)


# =============================================================================
# Query Helpers (Used by relay_exchange.gd & tests)
# =============================================================================

static func is_dot_helped(st: Dictionary) -> bool:
	var v: Variant = st.get("drill_helped", false)
	return v is bool and v


static func blowback_start(helped: bool) -> float:
	return BLOWBACK_START_DOT if helped else BLOWBACK_START_BASE


static func warning_lead_time(helped: bool) -> float:
	if helped:
		return BLOWBACK_START_DOT - UPSTREAM_START
	return BLOWBACK_START_BASE - WARNING_START


static func safe_window_duration(helped: bool) -> float:
	return blowback_start(helped)


static func blowback_duration(helped: bool) -> float:
	return CYCLE_PERIOD - blowback_start(helped)


static func phase_at(cycle_t: float, helped: bool) -> String:
	var t := fposmod(cycle_t, CYCLE_PERIOD)
	var blow_s := blowback_start(helped)
	if t >= blow_s:
		return "blowback"
	if t >= WARNING_START:
		return "warning"
	if helped and t >= UPSTREAM_START:
		return "upstream"
	return "calm"


static func is_blowback_active(game, st: Dictionary) -> bool:
	if bool(st.get("exchange_done", false)):
		return false
	var rig := runtime(game)
	if rig.is_empty():
		return false
	return str(rig.get("phase", "calm")) == "blowback"


static func current_phase(game, st: Dictionary) -> String:
	if bool(st.get("exchange_done", false)):
		return "settled"
	var rig := runtime(game)
	if rig.is_empty():
		return "calm"
	return str(rig.get("phase", "calm"))


static func blowback_push_scale(st: Dictionary) -> float:
	return PUSH_SCALE_DOT if is_dot_helped(st) else PUSH_SCALE_BASE


static func blowback_damage(st: Dictionary) -> int:
	return SCALD_DAMAGE_DOT if is_dot_helped(st) else SCALD_DAMAGE_BASE


static func play_hazard_hit_audio(game, pos: Vector3) -> bool:
	var rig := runtime(game)
	if rig.is_empty():
		return false
	return _play_spatial(game, rig, "wind_gust", pos, 1.12, -8.5, _reduced_fx(game), true)


static func runtime(game) -> Dictionary:
	if game == null:
		return {}
	var root: Node3D = game.get("level_root") as Node3D
	if is_instance_valid(root) and root.has_meta(META_KEY):
		return root.get_meta(META_KEY)
	return {}


# =============================================================================
# Build: Lower Condenser & South Catch-Grate Rattling Pipework + Condensation
# =============================================================================

static func _build_lower_pipework(game, parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	var lower := Node3D.new()
	lower.name = "lower_blowback_cues"
	parent.add_child(lower)

	# 1. Condensation jacket hugging the Ruptured Condenser (uncollided, shadowless).
	var cond_mat := _make_shader_mat(0.0)
	rig.lower_shader_mats.append(cond_mat)
	var jacket := _cylinder_noshadow(lower, "condenser_condensation", CONDENSER_POS, 0.59, 2.55, cond_mat, 16)
	rig.lower_pipes.append({"node": jacket, "base": CONDENSER_POS, "amp": 0.022, "phase_off": 0.0})

	# 2. Rattling brass pressure collars stacked along the condenser seam.
	for i in 3:
		var cy := CONDENSER_POS.y - 0.72 + float(i) * 0.72
		var collar := Node3D.new()
		collar.name = "condenser_rattle_collar_%d" % i
		collar.position = Vector3(CONDENSER_POS.x, cy, CONDENSER_POS.z)
		lower.add_child(collar)
		_cylinder_noshadow(collar, "band", Vector3.ZERO, 0.67, 0.11, mats.brass, 16)
		_box_noshadow(collar, "lug_e", Vector3(0.68, 0.0, 0.08), Vector3(0.16, 0.15, 0.16), mats.iron)
		rig.lower_pipes.append({"node": collar, "base": collar.position, "amp": 0.036, "phase_off": float(i) * 1.3})

	# 3. Horizontal feeder pipe linking Condenser (-4.2) -> Piston 1 Nozzle (-1.4) along Catch Grate rim.
	var feeder_base := Vector3(-2.8, 0.62, -14.15)
	var feeder := Node3D.new()
	feeder.name = "south_feeder_pipe"
	feeder.position = feeder_base
	lower.add_child(feeder)
	var f_cyl := _cylinder_noshadow(feeder, "pipe_body", Vector3.ZERO, 0.18, 3.1, mats.copper, 12)
	f_cyl.rotation.z = PI * 0.5
	var f_coat_mat := _make_shader_mat(0.0)
	rig.lower_shader_mats.append(f_coat_mat)
	var f_coat := _cylinder_noshadow(feeder, "pipe_wet", Vector3.ZERO, 0.21, 2.95, f_coat_mat, 12)
	f_coat.rotation.z = PI * 0.5
	for fx: float in [-1.15, 0.0, 1.15]:
		var clamp_ring := _cylinder_noshadow(feeder, "clamp", Vector3(fx, 0.0, 0.0), 0.24, 0.14, mats.brass, 12)
		clamp_ring.rotation.z = PI * 0.5
	# Nozzle bell & vibrating flapper ring at Piston 1 edge.
	var bell := _cylinder_noshadow(feeder, "nozzle_bell", Vector3(1.52, 0.02, -0.14), 0.27, 0.22, mats.iron, 12)
	bell.rotation.z = PI * 0.5
	rig.lower_pipes.append({"node": feeder, "base": feeder_base, "amp": 0.044, "phase_off": 0.85})

	# 4. Floor condensation slick & steam warning strip across the South Catch Grate (100% on solid grate).
	var floor_mat := _make_shader_mat(1.0)
	rig.lower_shader_mats.append(floor_mat)
	var floor_band := _quad_noshadow(
		lower, "lower_condensation_slick",
		Vector3(-1.2, 0.028, -12.75),
		Vector2(6.6, 3.2),
		floor_mat,
		Vector3(-PI * 0.5, 0.0, 0.0)
	)
	floor_band.name = "lower_condensation_slick"

	# 5. Surge plume sheath projecting across Piston 1 during warning/blowback.
	var plume_mat := _make_shader_mat(1.0)
	rig.lower_shader_mats.append(plume_mat)
	var plume := _cylinder_noshadow(lower, "lower_blowback_plume", Vector3(0.55, 0.92, -15.65), 0.72, 4.2, plume_mat, 12)
	plume.rotation = Vector3(PI * 0.5, -0.68, 0.0)
	plume.scale = Vector3(0.45, 0.45, 0.45)
	rig.lower_plume = plume

	# 6. Dedicated warning glow light at the feeder nozzle (damped under reduced_effects).
	var l_light := OmniLight3D.new()
	l_light.name = "lower_pressure_cue_light"
	l_light.position = PISTON_NOZZLE_POS + Vector3(0.4, 0.65, -0.25)
	l_light.light_color = AMBER_BRASS
	l_light.light_energy = 0.0
	l_light.omni_range = 7.2
	lower.add_child(l_light)
	rig.lower_light = l_light


# =============================================================================
# Build: Overhead N-S Copper Trunk Rattling Sleeves (South Dispatch -> North)
# =============================================================================

static func _build_trunk_sleeves(parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	var sleeves := Node3D.new()
	sleeves.name = "trunk_rattle_sleeves"
	parent.add_child(sleeves)

	var z_spots := [-4.0, -12.0, -20.0, -28.0, -36.0]
	for idx in z_spots.size():
		var sz: float = z_spots[idx]
		for tx: float in [-3.8, 3.8]:
			var sl := Node3D.new()
			sl.name = "trunk_sleeve_%d_%s" % [idx, "w" if tx < 0.0 else "e"]
			sl.position = Vector3(tx, TRUNK_WAVE_Y, sz)
			sleeves.add_child(sl)
			var ring := _cylinder_noshadow(sl, "rattle_ring", Vector3.ZERO, 0.65, 0.28, mats.brass, 12)
			ring.rotation.x = PI * 0.5
			_box_noshadow(sl, "hanger_rod", Vector3(0.0, 1.35, 0.0), Vector3(0.11, 2.2, 0.11), mats.iron)
			rig.trunk_sleeves.append({
				"node": sl,
				"base": sl.position,
				"z_norm": float(idx) / float(z_spots.size() - 1),
				"phase_off": float(idx) * 0.9 + (0.45 if tx > 0.0 else 0.0),
			})


# =============================================================================
# Build: North Manifold Gallery Blowback Vent Cowls, Louvers & Floor Bands
# =============================================================================

static func _build_north_manifold_vents(game, parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	var north := Node3D.new()
	north.name = "north_blowback_cues"
	parent.add_child(north)

	for i in NORTH_VENT_X.size():
		var vx: float = float(NORTH_VENT_X[i])
		var vent_pos := Vector3(vx, NORTH_VENT_Y, NORTH_VENT_Z)

		# 1. Rattling iron vent cowl & brass collar mounted on the North Manifold drum.
		var cowl := Node3D.new()
		cowl.name = "north_vent_cowl_%d" % i
		cowl.position = vent_pos
		north.add_child(cowl)
		var housing := _cylinder_noshadow(cowl, "cowl_housing", Vector3(0.0, 0.0, 0.28), 0.56, 0.72, mats.iron, 14)
		housing.rotation.x = PI * 0.5
		var brass_rim := _cylinder_noshadow(cowl, "cowl_rim", Vector3(0.0, 0.0, 0.62), 0.62, 0.14, mats.brass, 14)
		brass_rim.rotation.x = PI * 0.5
		rig.north_pipes.append({"node": cowl, "base": vent_pos, "amp": 0.042, "phase_off": float(i) * 1.7})

		# 2. Hinged blast louver flap (hangs slack in calm, chatters in warning, flings open in blowback).
		var louver_pivot := Node3D.new()
		louver_pivot.name = "north_louver_%d" % i
		louver_pivot.position = vent_pos + Vector3(0.0, 0.48, 0.68)
		north.add_child(louver_pivot)
		_box_noshadow(louver_pivot, "louver_blade", Vector3(0.0, -0.44, 0.06), Vector3(1.06, 0.88, 0.08), mats.brass)
		_box_noshadow(louver_pivot, "louver_rib", Vector3(0.0, -0.44, 0.11), Vector3(0.92, 0.12, 0.06), mats.iron)
		rig.north_louvers.append({"pivot": louver_pivot, "angle": 0.08, "phase_off": float(i) * 1.4})

		# 3. Vertical condensation curtain / wet riser below the vent cowl down to the gallery floor.
		var jacket_mat := _make_shader_mat(0.0)
		rig.north_shader_mats.append(jacket_mat)
		var riser_pos := Vector3(vx, HIGH_Y + 1.15, -41.45)
		var riser_wet := _cylinder_noshadow(north, "north_riser_wet_%d" % i, riser_pos, 0.42, 2.3, jacket_mat, 12)
		rig.north_pipes.append({"node": riser_wet, "base": riser_pos, "amp": 0.025, "phase_off": float(i) * 2.1 + 0.5})

		# 4. Floor condensation slick & steam warning strip painting the EXACT crossing lane (x = ±6.5).
		var floor_mat := _make_shader_mat(1.0)
		rig.north_shader_mats.append(floor_mat)
		_quad_noshadow(
			north, "north_floor_condensation_%d" % i,
			Vector3(vx, HIGH_Y + 0.028, -39.0),
			Vector2(3.1, 6.2),
			floor_mat,
			Vector3(-PI * 0.5, 0.0, 0.0)
		)

		# 5. Blowback blast cone spanning southward across the gallery deck.
		var plume_mat := _make_shader_mat(1.0)
		rig.north_shader_mats.append(plume_mat)
		var plume := _cylinder_noshadow(
			north, "north_blowback_plume_%d" % i,
			Vector3(vx, HIGH_Y + 1.55, -38.7),
			0.82, 4.6, plume_mat, 12
		)
		plume.rotation = Vector3(PI * 0.5 - 0.24, 0.0, 0.0)
		plume.scale = Vector3(0.4, 0.4, 0.4)
		rig.north_plumes.append(plume)

		# 6. Focused vent cue light (calm dim -> amber warning -> red blowback; damped in reduced_effects).
		var nl := OmniLight3D.new()
		nl.name = "north_vent_light_%d" % i
		nl.position = Vector3(vx, HIGH_Y + 2.1, -39.8)
		nl.light_color = AMBER_BRASS
		nl.light_energy = 0.0
		nl.omni_range = 7.8
		north.add_child(nl)
		rig.north_lights.append(nl)


# =============================================================================
# Build: Dot Ferrance's Upstream Dispatch Station Warning (drill_helped == true)
# =============================================================================

static func _build_dot_upstream_station(game, parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	var dot_root := Node3D.new()
	dot_root.name = "dot_upstream_station"
	parent.add_child(dot_root)
	rig.dot_root = dot_root

	# 1. South Dispatch Wall Tie-In Relay (flush on inner south wall, facing north into Exchange).
	var south := Node3D.new()
	south.name = "dot_south_relay"
	south.position = DOT_SOUTH_POS
	south.rotation.y = PI
	dot_root.add_child(south)
	_box_noshadow(south, "tiein_box", Vector3.ZERO, Vector3(0.86, 0.92, 0.34), mats.iron)
	_box_noshadow(south, "tiein_trim", Vector3(0.0, 0.0, 0.16), Vector3(0.76, 0.80, 0.06), mats.brass)
	# Vertical copper feed pipe rising cleanly into the overhead West Copper Trunk (x = -3.8, y = 10.6).
	_cylinder_noshadow(south, "dispatch_riser", Vector3(-1.7, 4.0, -0.04), 0.14, 8.1, mats.copper, 10)
	_cylinder_noshadow(south, "dispatch_elbow", Vector3(-0.85, 0.25, -0.04), 0.16, 1.72, mats.brass, 10).rotation.z = PI * 0.5
	# Rose-brass upstream signal lens & glowing pressure tube.
	var lens_mat := _make_shader_mat(2.0)
	rig.dot_shader_mats.append(lens_mat)
	_cylinder_noshadow(south, "upstream_lens", Vector3(0.0, 0.12, 0.22), 0.26, 0.12, lens_mat, 14).rotation.x = PI * 0.5
	# Hinged brass semaphore clapper arm (hangs down in calm, kicks upright in upstream warning!).
	var s_clapper := Node3D.new()
	s_clapper.name = "south_clapper_arm"
	s_clapper.position = Vector3(0.46, 0.28, 0.18)
	south.add_child(s_clapper)
	_box_noshadow(s_clapper, "arm_rod", Vector3(0.44, 0.0, 0.0), Vector3(0.88, 0.09, 0.08), mats.brass)
	_box_noshadow(s_clapper, "arm_flag", Vector3(0.82, 0.0, 0.02), Vector3(0.28, 0.42, 0.06), lens_mat)
	rig.dot_clappers.append({"pivot": s_clapper, "angle": -0.85, "side": 1.0})

	var s_label := Label3D.new()
	s_label.name = "dot_tiein_plate"
	s_label.position = Vector3(0.0, -0.68, 0.22)
	s_label.text = "DISPATCH LINE · D. FERRANCE"
	s_label.font_size = 30
	s_label.pixel_size = 0.0038
	s_label.outline_size = 6
	s_label.modulate = DOT_ROSE
	s_label.visibility_range_end = 18.0
	s_label.visibility_range_end_margin = 2.5
	south.add_child(s_label)

	var s_light := OmniLight3D.new()
	s_light.name = "dot_south_light"
	s_light.position = Vector3(0.0, 0.15, 0.65)
	s_light.light_color = DOT_ROSE
	s_light.light_energy = 0.8
	s_light.omni_range = 8.5
	south.add_child(s_light)
	rig.dot_lights.append(s_light)

	# 2. Upper Repeater on the North Manifold Gallery West Riser (visible while crossing North vents!).
	var north_rep := Node3D.new()
	north_rep.name = "dot_north_repeater"
	north_rep.position = DOT_NORTH_POS
	dot_root.add_child(north_rep)
	_box_noshadow(north_rep, "rep_box", Vector3.ZERO, Vector3(0.72, 0.78, 0.30), mats.iron)
	var rep_mat := _make_shader_mat(2.0)
	rig.dot_shader_mats.append(rep_mat)
	_cylinder_noshadow(north_rep, "rep_lens", Vector3(0.0, 0.08, 0.18), 0.24, 0.12, rep_mat, 14).rotation.x = PI * 0.5
	var n_clapper := Node3D.new()
	n_clapper.name = "north_clapper_arm"
	n_clapper.position = Vector3(-0.38, 0.22, 0.16)
	north_rep.add_child(n_clapper)
	_box_noshadow(n_clapper, "arm_rod", Vector3(-0.42, 0.0, 0.0), Vector3(0.84, 0.09, 0.08), mats.brass)
	_box_noshadow(n_clapper, "arm_flag", Vector3(-0.78, 0.0, 0.02), Vector3(0.26, 0.38, 0.06), rep_mat)
	rig.dot_clappers.append({"pivot": n_clapper, "angle": 0.85, "side": -1.0})

	var n_light := OmniLight3D.new()
	n_light.name = "dot_north_light"
	n_light.position = Vector3(0.0, 0.1, 0.65)
	n_light.light_color = DOT_ROSE
	n_light.light_energy = 0.8
	n_light.omni_range = 8.5
	north_rep.add_child(n_light)
	rig.dot_lights.append(n_light)

	# 3. Traveling Upstream Pressure Wave Collar gliding south -> north along the West Overhead Trunk.
	var wave_mat := _make_shader_mat(2.0)
	rig.dot_shader_mats.append(wave_mat)
	var wave := _cylinder_noshadow(
		dot_root, "dot_trunk_wave",
		Vector3(TRUNK_WAVE_X, TRUNK_WAVE_Y, TRUNK_WAVE_Z_START),
		0.76, 3.2, wave_mat, 14
	)
	wave.rotation.x = PI * 0.5
	wave.visible = false
	rig.dot_wave = wave

	_sync_dot_visibility(rig, bool(rig.drill_helped))


# =============================================================================
# Build: Falling Condensation Drip Beads (MultiMeshInstance3D, zero collisions)
# =============================================================================

static func _build_condensation_drips(parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	var drop_mesh := BoxMesh.new()
	drop_mesh.size = Vector3(0.055, 0.18, 0.055)
	var drip_mat := StandardMaterial3D.new()
	drip_mat.albedo_color = Color(0.76, 0.90, 0.96, 0.72)
	drip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drip_mat.roughness = 0.08
	drip_mat.metallic = 0.1
	drip_mat.emission_enabled = true
	drip_mat.emission = Color(0.55, 0.82, 0.92)
	drip_mat.emission_energy_multiplier = 0.45

	# Lower drips falling from the condenser rim and south feeder pipe onto catch_grate_south.
	var lower_mm := MultiMesh.new()
	lower_mm.transform_format = MultiMesh.TRANSFORM_3D
	lower_mm.mesh = drop_mesh
	lower_mm.instance_count = LOWER_DRIP_COUNT
	var lower_mmi := MultiMeshInstance3D.new()
	lower_mmi.name = "lower_condensation_drips"
	lower_mmi.multimesh = lower_mm
	lower_mmi.material_override = drip_mat
	lower_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(lower_mmi)
	rig.lower_drips = lower_mmi
	for i in LOWER_DRIP_COUNT:
		var frac := float(i) / float(LOWER_DRIP_COUNT)
		var origin: Vector3
		if i < 8:
			var ang := frac * TAU * 2.25
			origin = Vector3(CONDENSER_POS.x + cos(ang) * 0.62, 2.35 - fposmod(frac * 1.7, 0.9), CONDENSER_POS.z + sin(ang) * 0.62)
		else:
			var t_pipe := float(i - 8) / float(LOWER_DRIP_COUNT - 8)
			origin = Vector3(lerpf(-4.2, -1.3, t_pipe), 0.56, -14.15 + sin(t_pipe * 5.0) * 0.14)
		rig.lower_drip_seeds.append({
			"origin": origin,
			"floor_y": 0.05,
			"phase": fposmod(float(i) * 0.371, 1.0),
			"speed": 0.75 + fposmod(float(i) * 0.19, 0.55),
		})

	# North Manifold drips falling from the ±6.5 vent cowls onto the gallery floor (y = 6.2).
	var north_mm := MultiMesh.new()
	north_mm.transform_format = MultiMesh.TRANSFORM_3D
	north_mm.mesh = drop_mesh
	north_mm.instance_count = NORTH_DRIP_COUNT
	var north_mmi := MultiMeshInstance3D.new()
	north_mmi.name = "north_condensation_drips"
	north_mmi.multimesh = north_mm
	north_mmi.material_override = drip_mat
	north_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(north_mmi)
	rig.north_drips = north_mmi
	for i in NORTH_DRIP_COUNT:
		var vx: float = float(NORTH_VENT_X[i % 2])
		var lane := float(i / 2) / float(NORTH_DRIP_COUNT / 2)
		var ox := vx + (lane - 0.5) * 1.65
		var oz := -40.6 + fposmod(float(i) * 0.43, 1.0) * 1.35
		rig.north_drip_seeds.append({
			"origin": Vector3(ox, NORTH_VENT_Y - 0.15, oz),
			"floor_y": HIGH_Y + 0.06,
			"phase": fposmod(float(i) * 0.293, 1.0),
			"speed": 0.85 + fposmod(float(i) * 0.23, 0.60),
		})


# =============================================================================
# Runtime Visuals (Rattle, Condensation Shader, Louvers, Dot Upstream Signal)
# =============================================================================

static func _apply_visuals(game, rig: Dictionary, st: Dictionary, dt: float, immediate: bool) -> void:
	var t := float(rig.clock)
	var ct := float(rig.cycle_t)
	var phase := str(rig.phase)
	var helped := bool(rig.drill_helped)
	var frozen := bool(st.get("exchange_frozen", false))
	var stabilized := bool(st.get("exchange_stabilized", false)) or frozen
	var done := bool(st.get("exchange_done", false))

	var reduced_fx := _reduced_fx(game)
	var reduced_mo := _reduced_motion(game)
	var motion_damp := 0.22 if reduced_mo else (0.55 if reduced_fx else 1.0)
	var rf := 1.0 if reduced_fx else 0.0
	var rm := 1.0 if reduced_mo else 0.0

	var warn_val := float(rig.warning_mix)
	var blow_val := float(rig.blowback_mix)
	var up_val := float(rig.upstream_mix) if helped else 0.0

	var lower_calm := 1.0 if (stabilized or done) else 0.0
	var north_calm := 1.0 if done else 0.0
	var freeze_val := 1.0 if frozen else 0.0

	# 1. Update shader uniforms.
	for sm: ShaderMaterial in rig.lower_shader_mats:
		sm.set_shader_parameter("warning_mix", warn_val * (1.0 - lower_calm))
		sm.set_shader_parameter("blowback_mix", blow_val * (1.0 - lower_calm))
		sm.set_shader_parameter("upstream_mix", 0.0)
		sm.set_shader_parameter("freeze_mix", freeze_val)
		sm.set_shader_parameter("calm_mix", lower_calm)
		sm.set_shader_parameter("reduced_fx", rf)
		sm.set_shader_parameter("reduced_motion", rm)

	for sm: ShaderMaterial in rig.north_shader_mats:
		sm.set_shader_parameter("warning_mix", warn_val * (1.0 - north_calm))
		sm.set_shader_parameter("blowback_mix", blow_val * (1.0 - north_calm))
		sm.set_shader_parameter("upstream_mix", 0.0)
		sm.set_shader_parameter("freeze_mix", 0.0)
		sm.set_shader_parameter("calm_mix", north_calm)
		sm.set_shader_parameter("reduced_fx", rf)
		sm.set_shader_parameter("reduced_motion", rm)

	for sm: ShaderMaterial in rig.dot_shader_mats:
		sm.set_shader_parameter("warning_mix", warn_val * (1.0 - north_calm))
		sm.set_shader_parameter("blowback_mix", blow_val * (1.0 - north_calm))
		sm.set_shader_parameter("upstream_mix", up_val * (1.0 - north_calm))
		sm.set_shader_parameter("freeze_mix", 0.0)
		sm.set_shader_parameter("calm_mix", north_calm)
		sm.set_shader_parameter("reduced_fx", rf)
		sm.set_shader_parameter("reduced_motion", rm)

	# 2. Pipework rattling displacement (teaches escalating timing cleanly).
	var rattle_freq := (11.0 if reduced_mo else 24.0) + blow_val * (6.0 if reduced_mo else 14.0)
	var max_rattle := 0.0

	var lower_stress := clampf(warn_val * 0.7 + blow_val * 1.15, 0.0, 1.25) * (1.0 - lower_calm)
	for entry: Dictionary in rig.lower_pipes:
		var node: Node3D = entry.node
		if not is_instance_valid(node):
			continue
		var base: Vector3 = entry.base
		var amp: float = float(entry.amp) * lower_stress * motion_damp
		var off: float = float(entry.phase_off)
		var dx := sin(t * rattle_freq + off) * amp
		var dy := cos(t * rattle_freq * 1.27 + off * 1.4) * amp * 0.65
		var dz := sin(t * rattle_freq * 0.89 + off * 2.1) * amp * 0.55
		node.position = base + Vector3(dx, dy, dz)
		max_rattle = maxf(max_rattle, Vector3(dx, dy, dz).length())

	var north_stress := clampf(warn_val * 0.72 + blow_val * 1.15, 0.0, 1.25) * (1.0 - north_calm)
	for entry: Dictionary in rig.north_pipes:
		var node: Node3D = entry.node
		if not is_instance_valid(node):
			continue
		var base: Vector3 = entry.base
		var amp: float = float(entry.amp) * north_stress * motion_damp
		var off: float = float(entry.phase_off)
		var dx := sin(t * rattle_freq + off) * amp
		var dy := cos(t * rattle_freq * 1.19 + off) * amp * 0.72
		node.position = base + Vector3(dx, dy, 0.0)
		max_rattle = maxf(max_rattle, Vector3(dx, dy, 0.0).length())

	# Overhead N-S trunk sleeves shudder in a wave from South (Dispatch) to North.
	var trunk_stress := clampf(up_val * 0.45 + warn_val * 0.68 + blow_val * 0.95, 0.0, 1.1) * (1.0 - north_calm)
	for entry: Dictionary in rig.trunk_sleeves:
		var node: Node3D = entry.node
		if not is_instance_valid(node):
			continue
		var base: Vector3 = entry.base
		var zn: float = float(entry.z_norm)
		var off: float = float(entry.phase_off)
		var wave_bias := 1.0 - zn * 0.45 if phase == "upstream" else 1.0
		var amp := 0.032 * trunk_stress * wave_bias * motion_damp
		node.position = base + Vector3(sin(t * rattle_freq + off) * amp, cos(t * rattle_freq * 1.1 + off) * amp * 0.5, 0.0)

	rig.last_rattle_offset = max_rattle

	# 3. North Manifold hinged blast louvers (slack in calm -> chattering open in warning -> flung wide in blowback).
	var louver_target := 0.06
	if not done:
		if phase == "blowback":
			louver_target = 1.28
		elif phase == "warning":
			louver_target = lerpf(0.32, 0.86, warn_val)
		elif phase == "upstream" and helped:
			louver_target = 0.16
	var louver_chatter := (sin(t * (16.0 if reduced_mo else 32.0)) * 0.11 * warn_val * motion_damp) if (not done and phase == "warning") else 0.0
	var louver_speed := 3.2 if reduced_mo else 6.8
	var last_la := 0.0
	for l_entry: Dictionary in rig.north_louvers:
		if immediate:
			l_entry.angle = louver_target
		else:
			l_entry.angle = move_toward(float(l_entry.angle), louver_target, dt * louver_speed)
		var pv: Node3D = l_entry.pivot
		if is_instance_valid(pv):
			var a := maxf(0.02, float(l_entry.angle) + louver_chatter)
			pv.rotation.x = -a
			last_la = a
	rig.last_louver_angle = last_la

	# 4. Blowback surge plume sheaths & warning lights.
	var lower_plume: Node3D = rig.get("lower_plume") as Node3D
	if is_instance_valid(lower_plume):
		lower_plume.visible = (not stabilized) and (not done) and (warn_val > 0.08 or blow_val > 0.05)
		var s_lo := lerpf(0.35, 1.12, clampf(warn_val * 0.42 + blow_val * 0.72, 0.0, 1.0))
		lower_plume.scale = Vector3(s_lo, lerpf(0.45, 1.05, clampf(warn_val * 0.35 + blow_val * 0.8, 0.0, 1.0)), s_lo)

	var l_light: OmniLight3D = rig.get("lower_light") as OmniLight3D
	if is_instance_valid(l_light):
		if stabilized or done:
			l_light.light_energy = 0.0
		else:
			var pulse := 0.0 if reduced_fx else (0.35 * sin(t * 9.5))
			l_light.light_color = AMBER_BRASS.lerp(PRESSURE_RED, blow_val)
			var base_e := (warn_val * 1.8 + blow_val * 2.8) * (0.48 if reduced_fx else 1.0)
			l_light.light_energy = maxf(0.0, base_e + pulse * warn_val)

	for i in rig.north_plumes.size():
		var np: Node3D = rig.north_plumes[i]
		if is_instance_valid(np):
			np.visible = (not done) and (warn_val > 0.08 or blow_val > 0.05)
			var s_n := lerpf(0.32, 1.18, clampf(warn_val * 0.42 + blow_val * 0.75, 0.0, 1.0))
			np.scale = Vector3(s_n, lerpf(0.42, 1.08, clampf(warn_val * 0.35 + blow_val * 0.82, 0.0, 1.0)), s_n)
	for i in rig.north_lights.size():
		var nl: OmniLight3D = rig.north_lights[i]
		if is_instance_valid(nl):
			if done:
				nl.light_energy = 0.0
			else:
				var pulse := 0.0 if reduced_fx else (0.32 * sin(t * 9.0 + float(i)))
				nl.light_color = AMBER_BRASS.lerp(PRESSURE_RED, blow_val)
				var base_e := (warn_val * 1.9 + blow_val * 2.9) * (0.48 if reduced_fx else 1.0)
				nl.light_energy = maxf(0.0, base_e + pulse * warn_val)

	# 5. Dot Ferrance's Upstream Dispatch Station (semaphore clapper, rose-brass beacon, traveling trunk wave).
	var clapper_target := -0.85
	if done:
		clapper_target = -0.35
	elif helped:
		if phase == "upstream":
			clapper_target = 0.55
		elif phase == "warning":
			clapper_target = 0.28
		elif phase == "blowback":
			clapper_target = 0.05
	var clapper_tap := (sin(t * (9.0 if reduced_mo else 18.0)) * 0.14 * up_val * motion_damp) if (helped and not done and phase == "upstream") else 0.0
	var last_ca := clapper_target
	for c_entry: Dictionary in rig.dot_clappers:
		var side: float = float(c_entry.side)
		var tgt := clapper_target * side
		if immediate:
			c_entry.angle = tgt
		else:
			c_entry.angle = move_toward(float(c_entry.angle), tgt, dt * (3.5 if reduced_mo else 7.5))
		var pv: Node3D = c_entry.pivot
		if is_instance_valid(pv):
			pv.rotation.z = float(c_entry.angle) + clapper_tap * side
			last_ca = float(c_entry.angle) * side
	rig.last_clapper_angle = last_ca

	for dl_v: Variant in rig.dot_lights:
		var dl := dl_v as OmniLight3D
		if not is_instance_valid(dl):
			continue
		if not helped:
			dl.light_energy = 0.0
		elif done:
			dl.light_color = FLOW_TEAL
			dl.light_energy = 0.55 if reduced_fx else 0.9
		else:
			dl.light_color = DOT_ROSE.lerp(DOT_WARM, up_val * 0.4)
			var up_pulse := 0.0 if reduced_fx else (0.45 * sin(t * 7.5) * up_val)
			var e := (0.65 + up_val * 2.8 + warn_val * 0.7) * (0.52 if reduced_fx else 1.0)
			dl.light_energy = maxf(0.25, e + up_pulse)

	var wave_node: Node3D = rig.get("dot_wave") as Node3D
	if is_instance_valid(wave_node):
		var show_wave := helped and (not done) and (phase == "upstream" or (phase == "warning" and ct < WARNING_START + 0.45))
		wave_node.visible = show_wave
		if show_wave:
			var frac := clampf((ct - UPSTREAM_START) / maxf(0.01, (WARNING_START + 0.35) - UPSTREAM_START), 0.0, 1.0)
			var wz := lerpf(TRUNK_WAVE_Z_START, TRUNK_WAVE_Z_END, frac)
			wave_node.position = Vector3(TRUNK_WAVE_X, TRUNK_WAVE_Y, wz)
			rig.last_wave_z = wz

	# 6. Condensation drip beads (accelerate during warning, settle/freeze when calmed).
	var drip_speed_scale := (0.35 if reduced_mo else 1.0) * (1.0 + warn_val * 1.9 + blow_val * 1.2)
	_update_drip_pool(rig.lower_drips as MultiMeshInstance3D, rig.lower_drip_seeds, t, drip_speed_scale, not stabilized and not done)
	_update_drip_pool(rig.north_drips as MultiMeshInstance3D, rig.north_drip_seeds, t, drip_speed_scale, not done)


static func _update_drip_pool(mmi: MultiMeshInstance3D, seeds: Array, t: float, speed_scale: float, active: bool) -> void:
	if not is_instance_valid(mmi) or mmi.multimesh == null:
		return
	mmi.visible = active
	if not active:
		return
	var mm := mmi.multimesh
	for i in seeds.size():
		var sd: Dictionary = seeds[i]
		var origin: Vector3 = sd.origin
		var floor_y: float = float(sd.floor_y)
		var u := fposmod(float(sd.phase) + t * float(sd.speed) * speed_scale * 0.55, 1.0)
		var drop_y := lerpf(origin.y, floor_y, u * u)
		var stretch := lerpf(0.65, 1.55, u)
		var xf := Transform3D(Basis.from_scale(Vector3(1.0, stretch, 1.0)), Vector3(origin.x, drop_y, origin.z))
		mm.set_instance_transform(i, xf)


static func _sync_dot_visibility(rig: Dictionary, helped: bool) -> void:
	var dr: Node3D = rig.get("dot_root") as Node3D
	if is_instance_valid(dr):
		dr.visible = helped


# =============================================================================
# Directional Spatial Audio (Existing Audio3D Cues Only, Strict Suppression)
# =============================================================================

static func _step_directional_audio(
	game,
	rig: Dictionary,
	st: Dictionary,
	phase: String,
	cycle_t: float,
	helped: bool
) -> void:
	var reduced_fx := _reduced_fx(game)
	var cycle_idx := int(rig.cycle_index)
	var stabilized := bool(st.get("exchange_stabilized", false))

	if phase == "upstream" and helped:
		if int(rig.last_upstream_cycle) != cycle_idx:
			var up_pos := _dot_audio_pos(game, stabilized)
			if _play_spatial(game, rig, "vo_chime_echo", up_pos, 1.24, -10.5, reduced_fx, false):
				rig.last_upstream_cycle = cycle_idx
		elif cycle_t >= UPSTREAM_START + 0.95 and int(rig.last_upstream_mid_cycle) != cycle_idx:
			var up_pos := _dot_audio_pos(game, stabilized)
			if _play_spatial(game, rig, "key_turn", up_pos, 1.18, -12.0, reduced_fx, false):
				rig.last_upstream_mid_cycle = cycle_idx
		return

	if phase == "warning":
		var warn_pos := _active_pipe_audio_pos(game, stabilized)
		if int(rig.last_warning_cycle) != cycle_idx:
			if _play_spatial(game, rig, "chain_strain", warn_pos, 1.08, -11.0, reduced_fx, false):
				rig.last_warning_cycle = cycle_idx
		else:
			var mid_t := WARNING_START + (blowback_start(helped) - WARNING_START) * 0.52
			if cycle_t >= mid_t and int(rig.last_warning_mid_cycle) != cycle_idx:
				var alt_cue := "valve_breath" if (int(rig.warn_alt) % 2 == 0) else "quench_hiss"
				if _play_spatial(game, rig, alt_cue, warn_pos, 1.14, -11.5, reduced_fx, false):
					rig.last_warning_mid_cycle = cycle_idx
					rig.warn_alt = int(rig.warn_alt) + 1
		return

	if phase == "blowback":
		if int(rig.last_blowback_cycle) != cycle_idx:
			var blow_pos := _active_pipe_audio_pos(game, stabilized)
			var pitch := 1.04 if helped else 0.94
			var vol := -11.0 if helped else -9.5
			if _play_spatial(game, rig, "steam_ram", blow_pos, pitch, vol, reduced_fx, false):
				rig.last_blowback_cycle = cycle_idx


static func _dot_audio_pos(game, stabilized: bool) -> Vector3:
	var player: Node3D = game.get("player") as Node3D
	if is_instance_valid(player):
		var p := player.global_position
		if p.y > 4.2 or (stabilized and p.z < -26.0):
			return DOT_NORTH_POS
	return DOT_SOUTH_POS


static func _active_pipe_audio_pos(game, stabilized: bool) -> Vector3:
	var player: Node3D = game.get("player") as Node3D
	var p := player.global_position if is_instance_valid(player) else Vector3(0.0, 0.0, -6.0)
	if stabilized or p.y > 4.0 or p.z < -28.0:
		var left := Vector3(float(NORTH_VENT_X[0]), NORTH_VENT_Y, NORTH_VENT_Z)
		var right := Vector3(float(NORTH_VENT_X[1]), NORTH_VENT_Y, NORTH_VENT_Z)
		return left if p.distance_to(left) <= p.distance_to(right) else right
	return CONDENSER_POS if p.distance_to(CONDENSER_POS) <= p.distance_to(PISTON_NOZZLE_POS) else PISTON_NOZZLE_POS


static func _play_spatial(
	game,
	rig: Dictionary,
	cue: String,
	pos: Vector3,
	pitch: float,
	vol_db: float,
	reduced_fx: bool,
	is_hit: bool
) -> bool:
	if float(rig.sound_cooldown) > 0.0:
		return false
	var now_t := float(rig.clock)
	var same_gap := SAME_CUE_GAP * (1.4 if reduced_fx else 1.0)
	if str(rig.last_cue) == cue and (now_t - float(rig.last_cue_time)) < same_gap:
		return false
	if not _listener_in_exchange(game, pos):
		return false

	var root: Node3D = game.get("level_root") as Node3D
	if not is_instance_valid(root):
		return false

	var final_db := vol_db - (3.5 if reduced_fx else 0.0)
	var gap := MIN_SOUND_GAP * (1.45 if reduced_fx else 1.0)
	if is_hit:
		gap = maxf(gap, 1.1)

	var audio: Variant = game.get("audio_3d")
	if is_instance_valid(audio) and audio.has_method("play_at"):
		audio.play_at(root, cue, pos, pitch, 28.0, final_db)
		rig.sound_cooldown = gap
		rig.last_cue = cue
		rig.last_cue_time = now_t
		return true
	if game.has_method("_sound_at"):
		game._sound_at(cue, pos, pitch)
		rig.sound_cooldown = gap
		rig.last_cue = cue
		rig.last_cue_time = now_t
		return true
	return false


static func _listener_in_exchange(game, source_pos: Vector3) -> bool:
	var player: Node3D = game.get("player") as Node3D
	if not is_instance_valid(player):
		return true
	var p := player.global_position
	if p.x < X_MIN - 2.0 or p.x > X_MAX + 2.0 or p.z < Z_MIN - 2.0 or p.z > Z_MAX + 3.0:
		return false
	return p.distance_to(source_pos) <= SOUND_HEAR_RANGE


# =============================================================================
# Visual Primitive, Shader & Read-Only Setting Helpers (Zero Collisions)
# =============================================================================

static func _make_shader_mat(mode_val: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = PRESSURE_SHADER
	sm.set_shader_parameter("mode", mode_val)
	return sm


static func _box_noshadow(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> Node3D:
	var n := L.box(parent, node_name, pos, size, mat, false)
	if n.get_child_count() > 0 and n.get_child(0) is GeometryInstance3D:
		(n.get_child(0) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static func _cylinder_noshadow(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, mat: Material, sides: int = 12) -> Node3D:
	var n := L.cylinder(parent, node_name, pos, radius, height, mat, false, sides)
	if n.get_child_count() > 0 and n.get_child(0) is GeometryInstance3D:
		(n.get_child(0) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static func _quad_noshadow(parent: Node3D, node_name: String, pos: Vector3, size: Vector2, mat: Material, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _is_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	var p: Variant = game.get("paused")
	if p is bool and p:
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
		"iron": [Color("59636b"), 0.48, 0.80],
		"brass": [Color("d4a868"), 0.36, 0.86],
		"copper": [Color("b97349"), 0.42, 0.78],
	}
	for key: String in fallbacks:
		if src.has(key) and src[key] is Material:
			out[key] = src[key]
		else:
			var spec: Array = fallbacks[key]
			var mat := StandardMaterial3D.new()
			mat.albedo_color = spec[0]
			mat.roughness = float(spec[1])
			mat.metallic = float(spec[2])
			out[key] = mat
	return out
