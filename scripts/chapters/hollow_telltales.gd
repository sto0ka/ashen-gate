extends RefCounted

## Chapter IV ("The Inverted Quay") environmental tide anticipation & Porter Noll trail.
##
## Adds purely visual and spatial-audio physical signs on the open central quay:
##   * Twin brass tide gauges flanking the raft well (sliding float carriage,
##     brine sight-glass meniscus shader, eye-level pressure dial hand, crown lamp).
##   * Four overhead hanging freight lines & twin well-rim draft bollards whose
##     bales, chains, and telltale ribbons respond visibly to calm / warning / rise.
##   * Well-rim brine sheen strips that shimmer as the inverted sea builds.
##   * Rhythmic spatial audio anchored at the physical props using existing Audio3D
##     cues with strict cooldown discipline (never emits noise_events).
##   * Environmental breadcrumb path to the west Bonded Stores hatch (-19, 0, 1.65)
##     via Porter Noll's abandoned handcart, distinctive ochre/brass cargo, and
##     dry chalk bootprints — transforming into a squared-away stowed scene once
##     `st.get("porter_choice", "") == "help" and bool(st.get("porter_ready", false))`.
##
## Guarantees:
##   * Zero collision bodies / shapes (no player or patrol obstruction).
##   * Zero writes to `st` (read-only state inspection) and zero `noise_events`.
##   * Respects `reduced_effects` and `reduced_motion` in `game.settings`.

const Cloth = preload("res://scripts/cloth.gd")
const OCHRE_CLOTH := Color("8a6629")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Skyline = preload("res://scripts/chapters/hollow_skyline.gd")
const Passage = preload("res://scripts/chapters/bonded_passage.gd")
const TELLTALE_SHADER = preload("res://shaders/hollow_telltales.gdshader")

const META := &"hollow_telltales"
const CONTAINER_NAME := "hollow_telltales"

# Palette matching chapter_4_hollow.gd and hollow_stores.gd.
const AMBER := Color("ffbd6a")
const MIST := Color("7be9ff")
const CALM_COOL := Color("5689a3")
const OCHRE := Color("d9a338")
const CHALK := Color("dfd7c6")
const DARK_IRON := Color("3b444c")

# Central quay physical telltale coordinates (all on solid floor or overhead, zero collisions).
const PRIMARY_GAUGE_POS := Vector3(-3.65, 0.0, 3.65)
const COMPANION_GAUGE_POS := Vector3(3.65, 0.0, -3.65)
const BOLLARD_POSITIONS := [
	Vector3(-2.35, 0.0, 3.45),
	Vector3(2.35, 0.0, 3.45),
]
const FREIGHT_LINES := [
	{"anchor": Vector3(-7.6, 12.6, 4.6), "drop": 7.6, "kind": "crate", "phase_off": 0.0},
	{"anchor": Vector3(7.6, 12.6, 4.6), "drop": 7.4, "kind": "bale", "phase_off": 1.4},
	{"anchor": Vector3(-7.6, 12.6, -4.6), "drop": 7.5, "kind": "cask", "phase_off": 2.7},
	{"anchor": Vector3(7.6, 12.6, -4.6), "drop": 7.3, "kind": "plumb", "phase_off": 4.1},
]

# Porter Noll breadcrumb coordinates leading to Passage.WEST = (-19.0, 0.0, 1.65).
const CART_ABANDONED_POS := Vector3(-12.2, 0.0, 3.10)
const CART_STOWED_POS := Vector3(-13.3, 0.0, 3.35)
const HATCH_LANTERN_POS := Vector3(-17.75, 0.0, 2.42)
const BOOTPRINT_PATH := [
	Vector3(-7.2, 0.0, 2.96),
	Vector3(-8.1, 0.0, 2.94),
	Vector3(-9.0, 0.0, 2.92),
	Vector3(-9.9, 0.0, 2.90),
	Vector3(-10.8, 0.0, 2.86),
	Vector3(-11.7, 0.0, 2.74),
	Vector3(-12.7, 0.0, 2.62),
	Vector3(-13.7, 0.0, 2.54),
	Vector3(-14.7, 0.0, 2.45),
	Vector3(-15.6, 0.0, 2.26),
	Vector3(-16.5, 0.0, 2.04),
	Vector3(-17.3, 0.0, 1.86),
	Vector3(-18.0, 0.0, 1.74),
]

# Motion & gauge targets per tide phase.
const POINTER_CALM_Y := 0.70
const POINTER_WARN_Y := 2.25
const POINTER_RISE_Y := 4.05

const DIAL_CALM_RAD := -1.12
const DIAL_WARN_RAD := 0.04
const DIAL_RISE_RAD := 1.16

const FREIGHT_LIFT_CALM := 0.0
const FREIGHT_LIFT_WARN := 0.68
const FREIGHT_LIFT_RISE := 1.85

# Rhythmic spatial audio cadence & anti-spam guards.
const MIN_SOUND_GAP := 1.15
const SOUND_HEAR_RANGE := 38.0
const BEAT_CALM := 4.6
const BEAT_WARN := 1.35
const BEAT_RISE := 2.20


# =============================================================================
# Public Static API
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	var existing: Node = root.get_node_or_null(CONTAINER_NAME)
	if is_instance_valid(existing):
		existing.queue_free()

	var holder := Node3D.new()
	holder.name = CONTAINER_NAME
	root.add_child(holder)

	var mats := _materials(game)
	var initial_phase := _infer_phase(st)
	var helped := _is_porter_helped(st)

	var rig := {
		"holder": holder,
		"mats": mats,
		"clock": 0.0,
		"phase": initial_phase,
		"phase_mix": _phase_target(initial_phase),
		"fill_level": _fill_target(initial_phase, st),
		"gauges": [],
		"freight": [],
		"bollards": [],
		"rim_strips": [],
		"gauge_shader_mats": [],
		"ribbon_shader_mats": [],
		"porter_helped": helped,
		"porter_abandoned": null,
		"porter_helped_node": null,
		"porter_helped_light": null,
		"porter_helped_flame": null,
		"porter_abandoned_light": null,
		"sound_cooldown": 0.0,
		"beat_timer": _beat_interval(initial_phase, false) * 0.55,
		"beat_index": 0,
	}

	_build_tide_gauge(game, holder, mats, rig, "tide_gauge_primary", PRIMARY_GAUGE_POS, PI * 0.25, true)
	_build_tide_gauge(game, holder, mats, rig, "tide_gauge_companion", COMPANION_GAUGE_POS, -PI * 0.75, false)
	_build_freight_lines(holder, mats, rig)
	_build_well_rim_and_bollards(holder, mats, rig)
	_build_porter_scene(game, holder, mats, rig)

	root.set_meta(META, rig)
	_apply_porter_state(rig, helped)
	_apply_visuals(game, rig, initial_phase, 0.0, true)


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	if game == null:
		return
	var root: Node3D = game.get("level_root") as Node3D
	if not is_instance_valid(root) or not root.has_meta(META):
		return
	var rig: Dictionary = root.get_meta(META)
	if not is_instance_valid(rig.get("holder")):
		return

	var dt := clampf(delta, 0.0, 0.15)
	if dt <= 0.0:
		return
	if _is_paused(game):
		return

	var now := _norm_phase(phase)
	var prev: String = str(rig.phase)
	rig.clock = float(rig.clock) + dt
	rig.sound_cooldown = maxf(0.0, float(rig.sound_cooldown) - dt)

	var helped := _is_porter_helped(st)
	if helped != bool(rig.porter_helped):
		rig.porter_helped = helped
		_apply_porter_state(rig, helped)

	var target_mix := _phase_target(now)
	var target_fill := _fill_target(now, st)
	var reduced_fx := _reduced_fx(game)
	var reduced_mo := _reduced_motion(game)
	var blend_rate := 2.4 if (reduced_mo or reduced_fx) else 4.2
	rig.phase_mix = move_toward(float(rig.phase_mix), target_mix, dt * blend_rate)
	rig.fill_level = move_toward(float(rig.fill_level), target_fill, dt * (1.8 if reduced_mo else 3.2))

	if now != prev:
		rig.phase = now
		_on_phase_transition(game, rig, prev, now, reduced_fx)

	_step_rhythmic_audio(game, rig, now, dt, reduced_fx)
	_apply_visuals(game, rig, now, dt, false)


# =============================================================================
# Build: Brass Tide Gauges
# =============================================================================

static func _build_tide_gauge(
	game,
	parent: Node3D,
	mats: Dictionary,
	rig: Dictionary,
	node_name: String,
	pos: Vector3,
	yaw: float,
	with_dial_and_sign: bool
) -> void:
	var g := Node3D.new()
	g.name = node_name
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)

	# Heavy basalt plinth & bolted brass collar (all uncollided).
	L.box(g, "plinth", Vector3(0, 0.16, 0), Vector3(0.86, 0.32, 0.86), mats.basalt, false)
	L.cylinder(g, "collar_base", Vector3(0, 0.36, 0), 0.34, 0.14, mats.brass, false, 12)
	for corner_x: float in [-0.30, 0.30]:
		for corner_z: float in [-0.30, 0.30]:
			L.cylinder(g, "bolt", Vector3(corner_x, 0.35, corner_z), 0.04, 0.08, mats.iron, false, 6)

	# Twin vertical brass guide rails up to high-tide mark (y = 4.45).
	for side: float in [-0.20, 0.20]:
		L.cylinder(g, "guide_rod", Vector3(side, 2.38, 0), 0.032, 4.08, mats.brass, false, 8)
	L.cylinder(g, "back_spine", Vector3(0, 2.38, -0.17), 0.045, 4.10, mats.iron, false, 8)

	# Graduated tide-height rings along the staff, prominent collar at high-tide LIFT (4.10).
	for tick_y: float in [0.85, 1.50, 2.15, 2.80, 3.45, 4.10]:
		var is_high := is_equal_approx(tick_y, 4.10)
		var ring_r := 0.27 if is_high else 0.23
		var ring_h := 0.09 if is_high else 0.035
		L.cylinder(
			g,
			"tick_high" if is_high else "tick_ring",
			Vector3(0, tick_y, 0),
			ring_r,
			ring_h,
			mats.copper if is_high else mats.iron,
			false,
			12
		)

	# Sight-glass column with rising brine meniscus shader.
	var tube_mat := ShaderMaterial.new()
	tube_mat.shader = TELLTALE_SHADER
	tube_mat.set_shader_parameter("mode", 0.0)
	tube_mat.set_shader_parameter("accent_color", Vector3(MIST.r, MIST.g, MIST.b))
	rig.gauge_shader_mats.append(tube_mat)
	L.cylinder(g, "sight_tube", Vector3(0, 2.28, 0), 0.145, 3.76, tube_mat, false, 14)

	# Sliding brass float carriage / tide pointer.
	var pointer := Node3D.new()
	pointer.name = "tide_pointer"
	pointer.position = Vector3(0, POINTER_CALM_Y, 0)
	g.add_child(pointer)
	L.cylinder(pointer, "float_sleeve", Vector3.ZERO, 0.27, 0.18, mats.brass, false, 12)
	L.box(pointer, "pointer_arm_l", Vector3(-0.34, 0, 0), Vector3(0.26, 0.075, 0.075), mats.brass, false)
	L.box(pointer, "pointer_arm_r", Vector3(0.34, 0, 0), Vector3(0.26, 0.075, 0.075), mats.brass, false)
	var pointer_band: Node3D = L.cylinder(pointer, "pointer_glow", Vector3(0, 0.11, 0), 0.20, 0.07, mats.mana, false, 12)

	# Top brass cap & beacon lantern.
	L.cylinder(g, "crown_cap", Vector3(0, 4.38, 0), 0.28, 0.16, mats.brass, false, 12)
	L.cone(g, "crown_finial", Vector3(0, 4.62, 0), 0.20, 0.03, 0.34, mats.iron, 10)
	var crown_glow: Node3D = L.cylinder(g, "crown_beacon", Vector3(0, 4.24, 0), 0.15, 0.18, mats.mana, false, 10)

	var dial_hand: Node3D = null
	var crown_light: OmniLight3D = null
	if with_dial_and_sign:
		# Eye-level brass pressure dial facing outward (+Z in local gauge space).
		var dial := Node3D.new()
		dial.name = "pressure_dial"
		dial.position = Vector3(0, 1.62, 0.26)
		g.add_child(dial)
		var rim: Node3D = L.cylinder(dial, "dial_bezel", Vector3.ZERO, 0.32, 0.08, mats.brass, false, 16)
		rim.rotation.x = PI * 0.5
		var face: Node3D = L.cylinder(dial, "dial_face", Vector3(0, 0, 0.015), 0.27, 0.06, mats.dark, false, 16)
		face.rotation.x = PI * 0.5
		# Three phase pips along the upper arc (calm left, warning top, rise right).
		L.box(dial, "pip_calm", Vector3(-0.18, 0.11, 0.055), Vector3(0.045, 0.045, 0.02), mats.copper, false)
		L.box(dial, "pip_warn", Vector3(0.0, 0.21, 0.055), Vector3(0.055, 0.055, 0.025), mats.ember, false)
		L.box(dial, "pip_rise", Vector3(0.18, 0.11, 0.055), Vector3(0.045, 0.045, 0.02), mats.mana, false)
		dial_hand = Node3D.new()
		dial_hand.name = "dial_hand"
		dial_hand.position = Vector3(0, 0, 0.065)
		dial.add_child(dial_hand)
		L.box(dial_hand, "needle", Vector3(0, 0.095, 0), Vector3(0.032, 0.22, 0.022), mats.brass, false)
		L.cylinder(dial_hand, "pivot_pin", Vector3.ZERO, 0.04, 0.04, mats.iron, false, 8).rotation.x = PI * 0.5

		crown_light = OmniLight3D.new()
		crown_light.name = "gauge_crown_light"
		crown_light.position = Vector3(0, 4.35, 0.25)
		crown_light.light_color = CALM_COOL
		crown_light.light_energy = 1.2
		crown_light.omni_range = 7.5
		g.add_child(crown_light)

	rig.gauges.append({
		"node": g,
		"pos": pos,
		"pointer": pointer,
		"pointer_mesh": pointer_band.get_child(0) as MeshInstance3D,
		"crown_mesh": crown_glow.get_child(0) as MeshInstance3D,
		"dial_hand": dial_hand,
		"light": crown_light,
		"pointer_y": POINTER_CALM_Y,
		"dial_rot": DIAL_CALM_RAD,
	})


# =============================================================================
# Build: Hanging Freight Lines
# =============================================================================

static func _build_freight_lines(parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	for idx in FREIGHT_LINES.size():
		var spec: Dictionary = FREIGHT_LINES[idx]
		var anchor: Vector3 = spec.anchor
		var drop: float = float(spec.drop)
		var kind: String = str(spec.kind)

		var line_root := Node3D.new()
		line_root.name = "freight_line_%d" % idx
		line_root.position = anchor
		parent.add_child(line_root)

		# Upper suspension cable rising into the inverted harbour ceiling.
		L.cylinder(line_root, "sky_cable", Vector3(0, 6.8, 0), 0.035, 13.6, mats.iron, false, 6)
		L.cylinder(line_root, "pulley_sheave", Vector3(0, 0.0, 0), 0.26, 0.14, mats.brass, false, 10).rotation.x = PI * 0.5
		L.box(line_root, "pulley_cheek", Vector3(0, 0.16, 0), Vector3(0.18, 0.42, 0.34), mats.iron, false)

		# Swinging pendulum pivot below the pulley.
		var pendulum := Node3D.new()
		pendulum.name = "pendulum"
		line_root.add_child(pendulum)

		# Slender line & iron chain segment down to the cargo carriage.
		L.hanging_chain(pendulum, Vector3.ZERO, Vector3(0, -drop * 0.45, 0), 0.075, mats.iron)
		var lower_cable: Node3D = L.cylinder(pendulum, "hoist_cable", Vector3(0, -drop * 0.5, 0), 0.025, drop, mats.iron, false, 6)

		var carriage := Node3D.new()
		carriage.name = "cargo_carriage"
		carriage.position = Vector3(0, -drop, 0)
		pendulum.add_child(carriage)

		# Brass swivel hook & spreader bar.
		L.cylinder(carriage, "swivel", Vector3(0, 0.52, 0), 0.09, 0.20, mats.brass, false, 8)
		L.box(carriage, "spreader", Vector3(0, 0.34, 0), Vector3(0.95, 0.07, 0.09), mats.iron, false)

		match kind:
			"crate":
				L.box(carriage, "freight_crate", Vector3(0, -0.18, 0), Vector3(0.86, 0.74, 0.72), mats.timber, false)
				for bx: float in [-0.36, 0.36]:
					L.box(carriage, "crate_strap", Vector3(bx, -0.18, 0), Vector3(0.07, 0.78, 0.76), mats.brass, false)
			"bale":
				Cloth.soft(carriage, "freight_bale", Vector3(0, -0.16, 0), Vector3(0.96, 0.64, 0.70), OCHRE_CLOTH, {"square": .75, "lumps": .035})
				L.box(carriage, "bale_lash", Vector3(0, -0.16, 0), Vector3(0.98, 0.12, 0.72), mats.iron, false)
				L.box(carriage, "bale_lash_v", Vector3(0, -0.16, 0), Vector3(0.14, 0.66, 0.72), mats.brass, false)
			"cask":
				L.cylinder(carriage, "freight_cask", Vector3(0, -0.20, 0), 0.38, 0.84, mats.timber, false, 12)
				for hy: float in [-0.46, 0.06]:
					L.cylinder(carriage, "cask_hoop", Vector3(0, hy, 0), 0.40, 0.07, mats.iron, false, 12)
			_:
				L.cone(carriage, "plumb_bob", Vector3(0, -0.22, 0), 0.06, 0.36, 0.76, mats.brass, 10)
				L.cylinder(carriage, "plumb_collar", Vector3(0, 0.16, 0), 0.38, 0.10, mats.copper, false, 10)

		# Hanging telltale ribbon beneath the carriage — flares upward in warning/rise.
		var ribbon_pivot := Node3D.new()
		ribbon_pivot.name = "telltale_ribbon_pivot"
		ribbon_pivot.position = Vector3(0, -0.62, 0)
		carriage.add_child(ribbon_pivot)
		var ribbon_mat := _make_ribbon_mat(rig)
		var ribbon := MeshInstance3D.new()
		ribbon.name = "telltale_ribbon"
		var quad := QuadMesh.new()
		quad.size = Vector2(0.18, 1.15)
		quad.subdivide_depth = 8
		ribbon.mesh = quad
		ribbon.material_override = ribbon_mat
		ribbon.position = Vector3(0, -0.57, 0)
		ribbon_pivot.add_child(ribbon)

		rig.freight.append({
			"anchor": anchor,
			"drop": drop,
			"phase_off": float(spec.phase_off),
			"pendulum": pendulum,
			"cable": lower_cable,
			"carriage": carriage,
			"ribbon_pivot": ribbon_pivot,
			"lift": 0.0,
		})


# =============================================================================
# Build: Well-Rim Brine Sheen & South Draft Bollards
# =============================================================================

static func _build_well_rim_and_bollards(parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	var rim_mat := _make_ribbon_mat(rig)
	var rim_specs := [
		[Vector3(0, -0.05, 3.01), Vector3(5.86, 0.18, 0.05)],
		[Vector3(0, -0.05, -3.01), Vector3(5.86, 0.18, 0.05)],
		[Vector3(-3.01, -0.05, 0), Vector3(0.05, 0.18, 5.86)],
		[Vector3(3.01, -0.05, 0), Vector3(0.05, 0.18, 5.86)],
	]
	for i in rim_specs.size():
		var strip: Node3D = L.box(parent, "well_rim_brine_%d" % i, rim_specs[i][0], rim_specs[i][1], rim_mat, false)
		rig.rim_strips.append(strip)

	for i in BOLLARD_POSITIONS.size():
		var pos: Vector3 = BOLLARD_POSITIONS[i]
		var b := Node3D.new()
		b.name = "draft_bollard_%d" % i
		b.position = pos
		parent.add_child(b)
		L.cylinder(b, "post", Vector3(0, 0.42, 0), 0.13, 0.84, mats.iron, false, 10)
		L.cylinder(b, "cap", Vector3(0, 0.88, 0), 0.18, 0.11, mats.brass, false, 10)
		L.cylinder(b, "ring_lug", Vector3(0, 0.74, -0.15), 0.04, 0.12, mats.brass, false, 8).rotation.x = PI * 0.5

		# Draft pennant anchored to the lug; hangs limp in calm, lifts straight up in rise.
		var streamer_pivot := Node3D.new()
		streamer_pivot.name = "streamer_pivot"
		streamer_pivot.position = Vector3(0, 0.74, -0.19)
		b.add_child(streamer_pivot)
		var smat := _make_ribbon_mat(rig)
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.name = "draft_streamer"
		var quad := QuadMesh.new()
		quad.size = Vector2(0.15, 0.64)
		quad.subdivide_depth = 6
		mesh_inst.mesh = quad
		mesh_inst.material_override = smat
		mesh_inst.position = Vector3(0, -0.32, 0)
		streamer_pivot.add_child(mesh_inst)

		rig.bollards.append({
			"node": b,
			"pivot": streamer_pivot,
			"pitch": 0.0,
			"phase_off": float(i) * 1.9,
		})


# =============================================================================
# Build: Porter Noll's West-Stores Breadcrumb Trail & Changed Scene
# =============================================================================

static func _build_porter_scene(game, parent: Node3D, mats: Dictionary, rig: Dictionary) -> void:
	# --- State A: Abandoned hurried handcart & one-way trail to west Stores hatch ---
	var abandoned := Node3D.new()
	abandoned.name = "porter_abandoned"
	parent.add_child(abandoned)
	rig.porter_abandoned = abandoned

	_build_handcart(abandoned, mats, CART_ABANDONED_POS, 0.22, true)

	# Resting lantern dropped beside the abandoned cart wheel.
	var drop_lamp := Node3D.new()
	drop_lamp.name = "noll_dropped_lantern"
	drop_lamp.position = CART_ABANDONED_POS + Vector3(-0.72, 0.0, -0.52)
	abandoned.add_child(drop_lamp)
	L.cylinder(drop_lamp, "lamp_base", Vector3(0, 0.06, 0), 0.13, 0.12, mats.brass, false, 8)
	L.cylinder(drop_lamp, "lamp_glass", Vector3(0, 0.22, 0), 0.09, 0.20, mats.ember, false, 8)
	L.cone(drop_lamp, "lamp_hood", Vector3(0, 0.37, 0), 0.14, 0.04, 0.11, mats.iron, 8)
	var drop_light := OmniLight3D.new()
	drop_light.name = "noll_dropped_light"
	drop_light.position = Vector3(0, 0.30, 0)
	drop_light.light_color = AMBER
	drop_light.light_energy = 1.6
	drop_light.omni_range = 6.5
	drop_lamp.add_child(drop_light)
	rig.porter_abandoned_light = drop_light

	# Spilled chalk streak & distinctive ochre/brass breadcrumbs toward Passage.WEST.
	L.box(abandoned, "chalk_spill_cart", CART_ABANDONED_POS + Vector3(-0.42, 0.01, -0.18), Vector3(0.75, 0.016, 0.42), mats.chalk, false)
	# Tipped ochre salt bundle east of the cart (catches the eye from central quay).
	var bundle := Node3D.new()
	bundle.name = "dropped_ochre_bundle"
	bundle.position = Vector3(-9.3, 0.0, 2.95)
	bundle.rotation.y = 0.35
	abandoned.add_child(bundle)
	Cloth.soft(bundle, "bundle_body", Vector3(0, 0.18, 0), Vector3(0.58, 0.36, 0.42), OCHRE_CLOTH, {"square": .6, "lumps": .05})
	L.box(bundle, "bundle_strap", Vector3(0, 0.18, 0), Vector3(0.58, 0.08, 0.42), mats.brass, false)
	L.box(bundle, "bundle_chalk", Vector3(-0.34, 0.008, 0.04), Vector3(0.46, 0.012, 0.28), mats.chalk, false)

	# Set-down brass tally tin & coiled yellow cord just west of the weigh-house arch.
	var tin := Node3D.new()
	tin.name = "dropped_tally_tin"
	tin.position = Vector3(-15.7, 0.0, 2.25)
	tin.rotation.y = -0.25
	abandoned.add_child(tin)
	L.box(tin, "tin_box", Vector3(0, 0.11, 0), Vector3(0.36, 0.22, 0.26), mats.brass, false)
	L.cylinder(tin, "cord_coil", Vector3(-0.32, 0.05, 0.08), 0.17, 0.08, mats.ochre, false, 10)

	# Hatch-lip dry satchel & folded chalk cloth directly beside Passage.WEST (-19, 0, 1.65).
	var lip_cue := Node3D.new()
	lip_cue.name = "hatch_lip_satchel"
	lip_cue.position = Vector3(-17.8, 0.0, 1.85)
	lip_cue.rotation.y = 0.18
	abandoned.add_child(lip_cue)
	Cloth.soft(lip_cue, "satchel", Vector3(0, 0.11, 0), Vector3(0.40, 0.22, 0.24), OCHRE_CLOTH, {"square": .7, "lumps": .05})
	Cloth.soft(lip_cue, "chalk_cloth", Vector3(-0.24, 0.022, -0.06), Vector3(0.36, 0.04, 0.30), mats.chalk, {"square": .7, "lumps": .10})
	L.cylinder(lip_cue, "brass_pin", Vector3(-0.36, 0.12, -0.14), 0.025, 0.24, mats.brass, false, 6)

	# Dry chalk bootprints marching west to the Stores hatch.
	_build_bootprints(abandoned, mats.chalk, "abandoned_bootprints", false)

	# --- State B: Helped scene once porter_choice == "help" and porter_ready == true ---
	var helped_node := Node3D.new()
	helped_node.name = "porter_helped"
	parent.add_child(helped_node)
	rig.porter_helped_node = helped_node

	# Neatly chocked, upright stowed handcart tucked cleanly by the south quay edge.
	_build_handcart(helped_node, mats, CART_STOWED_POS, 0.0, false)

	# Dry timber duckboards laid cleanly from west arch toward the Stores hatch.
	for plank_pos: Vector3 in [Vector3(-16.15, 0.015, 2.02), Vector3(-17.35, 0.015, 1.80)]:
		var plank: Node3D = L.box(helped_node, "dry_duckboard", plank_pos, Vector3(1.12, 0.03, 0.56), mats.timber, false)
		plank.rotation.y = 0.18

	# Steady storm lantern on an iron tripod crook beside the West Stores hatch + coiled dry line.
	var staging := Node3D.new()
	staging.name = "hatch_dry_staging"
	staging.position = HATCH_LANTERN_POS
	helped_node.add_child(staging)
	L.cylinder(staging, "crook_post", Vector3(0, 0.56, 0), 0.032, 1.12, mats.iron, false, 8)
	L.box(staging, "crook_arm", Vector3(-0.14, 1.10, 0), Vector3(0.30, 0.04, 0.04), mats.iron, false)
	L.cylinder(staging, "crook_base", Vector3(0, 0.04, 0), 0.16, 0.08, mats.basalt, false, 8)
	L.cylinder(staging, "storm_hood", Vector3(-0.26, 1.00, 0), 0.12, 0.08, mats.brass, false, 8)
	var storm_flame: Node3D = L.cylinder(staging, "storm_flame", Vector3(-0.26, 0.85, 0), 0.085, 0.22, mats.ember, false, 8)
	L.cylinder(staging, "storm_cup", Vector3(-0.26, 0.72, 0), 0.11, 0.07, mats.brass, false, 8)
	# Neatly coiled yellow mooring line and squared brass-strapped freight crate ready for haulage.
	L.cylinder(staging, "stowed_coil", Vector3(0.32, 0.07, -0.06), 0.22, 0.14, mats.ochre, false, 12)
	L.box(staging, "ready_crate", Vector3(0.45, 0.24, 0.26), Vector3(0.52, 0.48, 0.46), mats.timber, false)
	L.box(staging, "ready_crate_band", Vector3(0.45, 0.24, 0.26), Vector3(0.55, 0.10, 0.49), mats.brass, false)

	var storm_light := OmniLight3D.new()
	storm_light.name = "noll_helped_light"
	storm_light.position = Vector3(-0.26, 0.86, 0)
	storm_light.light_color = AMBER
	storm_light.light_energy = 2.4
	storm_light.omni_range = 8.5
	staging.add_child(storm_light)

	rig.porter_helped_light = storm_light
	rig.porter_helped_flame = storm_flame.get_child(0) as MeshInstance3D

	# Calm return dry bootprints showing Noll squared his crossing cleanly.
	_build_bootprints(helped_node, mats.chalk, "helped_bootprints", true)


static func _build_handcart(
	parent: Node3D,
	mats: Dictionary,
	pos: Vector3,
	yaw: float,
	abandoned: bool
) -> void:
	var cart := Node3D.new()
	cart.name = "noll_handcart_abandoned" if abandoned else "noll_handcart_stowed"
	cart.position = pos
	cart.rotation.y = yaw
	parent.add_child(cart)

	# Twin iron-rimmed wooden wheels resting cleanly on floor (radius = 0.34).
	for side: float in [-0.52, 0.52]:
		var wheel := Node3D.new()
		wheel.name = "wheel"
		wheel.position = Vector3(0.05, 0.34, side)
		cart.add_child(wheel)
		L.cylinder(wheel, "rim", Vector3.ZERO, 0.34, 0.07, mats.iron, false, 14).rotation.x = PI * 0.5
		L.cylinder(wheel, "hub", Vector3.ZERO, 0.11, 0.12, mats.brass, false, 10).rotation.x = PI * 0.5
		for spoke in 3:
			var sp: Node3D = L.box(wheel, "spoke", Vector3.ZERO, Vector3(0.60, 0.05, 0.04), mats.timber, false)
			sp.rotation.z = float(spoke) * PI / 3.0
		if not abandoned:
			# Wooden chocks wedged tightly under both wheels when stowed.
			L.box(cart, "wheel_chock", Vector3(-0.26, 0.06, side), Vector3(0.18, 0.12, 0.14), mats.timber, false)

	L.cylinder(cart, "axle", Vector3(0.05, 0.34, 0), 0.04, 1.18, mats.iron, false, 8).rotation.x = PI * 0.5

	# Tilted bed (abandoned, shafts dropped onto flagstones) vs. level propped bed (stowed).
	var bed := Node3D.new()
	bed.name = "cart_bed"
	bed.position = Vector3(0.05, 0.42, 0)
	bed.rotation.z = 0.18 if abandoned else 0.0
	cart.add_child(bed)

	L.box(bed, "deck", Vector3(0, 0.04, 0), Vector3(1.56, 0.08, 0.94), mats.timber, false)
	for side: float in [-0.44, 0.44]:
		L.box(bed, "rail", Vector3(0, 0.24, side), Vector3(1.52, 0.32, 0.06), mats.timber, false)
		L.box(bed, "shaft", Vector3(-1.02, -0.02, side * 0.72), Vector3(0.92, 0.06, 0.06), mats.timber, false)
	L.box(bed, "front_board", Vector3(0.75, 0.24, 0), Vector3(0.06, 0.32, 0.94), mats.timber, false)
	L.box(bed, "handle_bar", Vector3(-1.46, -0.02, 0), Vector3(0.06, 0.06, 0.70), mats.iron, false)

	if abandoned:
		# Hurried half-unloaded cargo: ochre tarp askew, two brass-bound boxes, spilled chalk sack.
		var tarp: Node3D = Cloth.soft(bed, "ochre_tarp", Vector3(0.24, 0.34, -0.06), Vector3(0.88, 0.46, 0.72), OCHRE_CLOTH, {"square": .72, "lumps": .06})
		tarp.rotation.y = 0.14
		L.box(bed, "bonded_crate", Vector3(-0.36, 0.25, 0.14), Vector3(0.46, 0.34, 0.42), mats.timber, false)
		L.box(bed, "bonded_strap", Vector3(-0.36, 0.25, 0.14), Vector3(0.49, 0.08, 0.45), mats.brass, false)
		Cloth.soft(bed, "salt_sack", Vector3(-0.34, 0.22, -0.22), Vector3(0.48, 0.27, 0.35), mats.chalk, {"square": .45, "lumps": .05})
		var tag: Label3D = Skyline.sign(bed, Vector3(0, .29, .53), "NOLL   •   BONDED STORES")
		tag.pixel_size = .0025
		Signs.board(tag, 0, mats, {"mat": mats.iron})
		tag.visibility_range_end = 11.0
		tag.visibility_range_end_margin = 2.0
	else:
		# Neatly propped resting legs, smooth lashed ochre tarp, brass tie-down straps.
		for side: float in [-0.32, 0.32]:
			L.cylinder(bed, "prop_leg", Vector3(-0.72, -0.21, side), 0.035, 0.42, mats.iron, false, 6)
		Cloth.soft(bed, "stowed_tarp", Vector3(0.04, 0.38, 0), Vector3(1.38, 0.52, 0.82), OCHRE_CLOTH, {"square": .85, "lumps": .025})
		for sx: float in [-0.42, 0.04, 0.48]:
			L.box(bed, "tie_strap", Vector3(sx, 0.38, 0), Vector3(0.06, 0.54, 0.84), mats.brass, false)
		var tag_done: Label3D = Skyline.sign(bed, Vector3(0, .29, .53), "NOLL   •   DRY CROSSING")
		tag_done.pixel_size = .0025
		Signs.board(tag_done, 0, mats, {"mat": mats.iron})
		tag_done.modulate = MIST
		tag_done.visibility_range_end = 11.0
		tag_done.visibility_range_end_margin = 2.0


static func _build_bootprints(parent: Node3D, chalk_mat: Material, label: String, return_track: bool) -> void:
	var frames: Array[Transform3D] = []
	var count := BOOTPRINT_PATH.size()
	for i in count:
		var p: Vector3 = BOOTPRINT_PATH[i]
		var next_p: Vector3 = BOOTPRINT_PATH[mini(i + 1, count - 1)]
		var prev_p: Vector3 = BOOTPRINT_PATH[maxi(i - 1, 0)]
		var fwd := (next_p - prev_p)
		fwd.y = 0.0
		if fwd.length_squared() < 0.0001:
			fwd = Vector3.LEFT
		fwd = fwd.normalized()
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var yaw := atan2(fwd.x, fwd.z)
		var side_sign := -1.0 if (i % 2 == 0) else 1.0
		var offset_z := 0.14 if not return_track else 0.18
		var boot_pos := p + right * (side_sign * offset_z) + Vector3(0, 0.009, 0)
		var b := Basis(Vector3.UP, yaw)
		# Sole + heel silhouette via scaled unit boxes.
		frames.append(Transform3D(b * Basis.from_scale(Vector3(0.12, 0.008, 0.22)), boot_pos + fwd * 0.04))
		frames.append(Transform3D(b * Basis.from_scale(Vector3(0.10, 0.008, 0.10)), boot_pos - fwd * 0.11))
		if return_track and i >= 5 and i % 2 == 1:
			# Second parallel dry return track heading back toward the stowed cart.
			var ret_pos := p + right * (-side_sign * 0.34) + Vector3(0, 0.009, 0)
			var rb := Basis(Vector3.UP, yaw + PI)
			frames.append(Transform3D(rb * Basis.from_scale(Vector3(0.11, 0.008, 0.20)), ret_pos - fwd * 0.03))
	L.instances(parent, label, BoxMesh.new(), chalk_mat, frames)


# =============================================================================
# Runtime Animation & State Sync
# =============================================================================

static func _apply_porter_state(rig: Dictionary, helped: bool) -> void:
	var ab: Node3D = rig.get("porter_abandoned") as Node3D
	var hp: Node3D = rig.get("porter_helped_node") as Node3D
	if is_instance_valid(ab):
		ab.visible = not helped
	if is_instance_valid(hp):
		hp.visible = helped


static func _apply_visuals(game, rig: Dictionary, now: String, dt: float, immediate: bool) -> void:
	var t: float = float(rig.clock)
	var mix_val: float = float(rig.phase_mix)
	var fill_val: float = float(rig.fill_level)
	var reduced_fx := _reduced_fx(game)
	var reduced_mo := _reduced_motion(game)
	var motion_damp := 0.25 if (reduced_mo or reduced_fx) else 1.0
	var mats: Dictionary = rig.mats

	# 1. Update shader uniforms (sight-glass meniscus + updraft ribbons/well-rim).
	var rf := 1.0 if reduced_fx else 0.0
	var rm := 1.0 if reduced_mo else 0.0
	for smat: ShaderMaterial in rig.gauge_shader_mats:
		smat.set_shader_parameter("phase_mix", mix_val)
		smat.set_shader_parameter("fill_level", fill_val)
		smat.set_shader_parameter("reduced_fx", rf)
		smat.set_shader_parameter("reduced_motion", rm)
	for rmat: ShaderMaterial in rig.ribbon_shader_mats:
		rmat.set_shader_parameter("phase_mix", mix_val)
		rmat.set_shader_parameter("reduced_fx", rf)
		rmat.set_shader_parameter("reduced_motion", rm)

	# 2. Update brass tide gauges (float carriage, dial hand, crown material & light).
	var ptr_target := _pointer_target(now, fill_val)
	var dial_target := _dial_target(now, fill_val)
	var warn_tremble := (sin(t * 17.0) * 0.035 * motion_damp) if now == "warning" else 0.0
	var calm_bob := sin(t * 1.45) * 0.025 * motion_damp
	var rise_hover := sin(t * 2.8) * 0.045 * motion_damp if now == "rise" else 0.0
	var beacon_mat: Material = mats.ember if now == "warning" else (mats.mana if now == "rise" else mats.copper)

	for g: Dictionary in rig.gauges:
		if immediate:
			g.pointer_y = ptr_target
			g.dial_rot = dial_target
		else:
			var ptr_speed := 2.6 if reduced_mo else 4.5
			g.pointer_y = move_toward(float(g.pointer_y), ptr_target, dt * ptr_speed)
			g.dial_rot = move_toward(float(g.dial_rot), dial_target, dt * (2.2 if reduced_mo else 3.8))
		var ptr_node: Node3D = g.pointer
		if is_instance_valid(ptr_node):
			ptr_node.position.y = float(g.pointer_y) + calm_bob + warn_tremble + rise_hover
		var ptr_mesh: MeshInstance3D = g.pointer_mesh
		if is_instance_valid(ptr_mesh):
			ptr_mesh.material_override = beacon_mat
		var crown_mesh: MeshInstance3D = g.crown_mesh
		if is_instance_valid(crown_mesh):
			crown_mesh.material_override = beacon_mat
		var hand: Node3D = g.dial_hand
		if is_instance_valid(hand):
			var hand_jitter := (sin(t * 21.0) * 0.07 * motion_damp) if now == "warning" else 0.0
			hand.rotation.z = -(float(g.dial_rot) + hand_jitter)
		var light: OmniLight3D = g.light
		if is_instance_valid(light):
			if now == "warning":
				light.light_color = AMBER
				var pulse := 0.5 + 0.5 * sin(t * 5.2)
				light.light_energy = 1.6 if reduced_fx else (2.4 + pulse * 1.6)
			elif now == "rise":
				light.light_color = MIST
				light.light_energy = 1.8 if reduced_fx else (3.4 + 0.4 * sin(t * 2.6))
			else:
				light.light_color = CALM_COOL
				light.light_energy = 0.85 if reduced_fx else 1.25

	# 3. Update hanging freight lines (upward inverted-tide lift, sway, ribbon pitch).
	var lift_target := FREIGHT_LIFT_RISE if now == "rise" else (FREIGHT_LIFT_WARN if now == "warning" else FREIGHT_LIFT_CALM)
	var sway_amp := (0.095 if now == "rise" else (0.068 if now == "warning" else 0.022)) * motion_damp
	var sway_freq := 2.45 if now == "rise" else (3.6 if now == "warning" else 0.95)
	var ribbon_target_pitch := 2.85 if now == "rise" else (1.35 if now == "warning" else 0.14)

	for f: Dictionary in rig.freight:
		var off: float = float(f.phase_off)
		if immediate:
			f.lift = lift_target
		else:
			var lift_speed := 1.4 if reduced_mo else 2.5
			f.lift = move_toward(float(f.lift), lift_target, dt * lift_speed)
		var bob := sin(t * (2.6 if now == "rise" else 1.3) + off) * (0.08 if now != "calm" else 0.03) * motion_damp
		var drop: float = float(f.drop)
		var current_drop := maxf(2.2, drop - (float(f.lift) + bob))

		var carriage: Node3D = f.carriage
		if is_instance_valid(carriage):
			carriage.position.y = -current_drop
		var cable: Node3D = f.cable
		if is_instance_valid(cable):
			cable.position.y = -current_drop * 0.5
			cable.scale.y = current_drop / drop
		var pendulum: Node3D = f.pendulum
		if is_instance_valid(pendulum):
			pendulum.rotation.z = sin(t * sway_freq + off) * sway_amp
			pendulum.rotation.x = cos(t * sway_freq * 0.78 + off * 1.3) * sway_amp * 0.65
		var rpivot: Node3D = f.ribbon_pivot
		if is_instance_valid(rpivot):
			var flutter := sin(t * (5.0 if now != "calm" else 1.4) + off) * 0.18 * motion_damp
			rpivot.rotation.x = ribbon_target_pitch + flutter

	# 4. Update south well-rim draft bollards.
	var bollard_target := 2.95 if now == "rise" else (1.42 if now == "warning" else 0.12)
	for b: Dictionary in rig.bollards:
		var off: float = float(b.phase_off)
		if immediate:
			b.pitch = bollard_target
		else:
			b.pitch = move_toward(float(b.pitch), bollard_target, dt * (2.2 if reduced_mo else 4.2))
		var bpivot: Node3D = b.pivot
		if is_instance_valid(bpivot):
			var flutter := sin(t * (4.6 if now != "calm" else 1.2) + off) * 0.16 * motion_damp
			bpivot.rotation.x = float(b.pitch) + flutter

	# 5. Update Porter Noll lantern intensity (respects reduced_effects, reacts subtly to rise).
	var ab_light: OmniLight3D = rig.get("porter_abandoned_light") as OmniLight3D
	if is_instance_valid(ab_light):
		ab_light.light_energy = 1.1 if reduced_fx else (1.55 + 0.18 * sin(t * 3.1))
	var hp_light: OmniLight3D = rig.get("porter_helped_light") as OmniLight3D
	if is_instance_valid(hp_light):
		if now == "rise":
			hp_light.light_color = AMBER.lerp(MIST, 0.35)
			hp_light.light_energy = 1.6 if reduced_fx else (2.6 + 0.22 * sin(t * 2.4))
		else:
			hp_light.light_color = AMBER
			hp_light.light_energy = 1.4 if reduced_fx else (2.2 + 0.15 * sin(t * 2.1))


# =============================================================================
# Rhythmic Spatial Audio (Existing Cues Only, Strict Cooldown, No noise_events)
# =============================================================================

static func _on_phase_transition(game, rig: Dictionary, prev: String, now: String, reduced_fx: bool) -> void:
	rig.beat_timer = _beat_interval(now, reduced_fx)
	if now == "warning":
		_play_spatial(game, rig, "chain_strain", _freight_sound_pos(rig, 0), 0.96, -11.5, reduced_fx)
	elif now == "rise":
		_play_spatial(game, rig, "flood_rush", PRIMARY_GAUGE_POS + Vector3.UP * 1.4, 0.92, -11.0, reduced_fx)
	elif now == "calm" and prev == "rise":
		_play_spatial(game, rig, "timber_groan", _freight_sound_pos(rig, 1), 0.88, -14.0, reduced_fx)


static func _step_rhythmic_audio(game, rig: Dictionary, now: String, dt: float, reduced_fx: bool) -> void:
	rig.beat_timer = float(rig.beat_timer) - dt
	if float(rig.beat_timer) > 0.0:
		return
	rig.beat_timer = _beat_interval(now, reduced_fx)
	var idx: int = int(rig.beat_index)
	rig.beat_index = idx + 1

	if now == "warning":
		if idx % 2 == 0:
			var line_idx := (idx / 2) % FREIGHT_LINES.size()
			var pitch := 0.98 + 0.05 * float(idx % 3)
			_play_spatial(game, rig, "chain_strain", _freight_sound_pos(rig, line_idx), pitch, -11.5, reduced_fx)
		else:
			var gauge_pos := PRIMARY_GAUGE_POS if (idx % 4 == 1) else COMPANION_GAUGE_POS
			_play_spatial(game, rig, "gear_grind", gauge_pos + Vector3.UP * 1.6, 1.04, -12.5, reduced_fx)
	elif now == "rise":
		if idx % 2 == 0:
			_play_spatial(game, rig, "valve_breath", PRIMARY_GAUGE_POS + Vector3.UP * 2.2, 0.90, -11.0, reduced_fx)
		else:
			var line_idx := (idx / 2) % FREIGHT_LINES.size()
			_play_spatial(game, rig, "chain_strain", _freight_sound_pos(rig, line_idx), 1.14, -11.5, reduced_fx)
	else:
		if idx % 2 == 0:
			_play_spatial(game, rig, "splash", PRIMARY_GAUGE_POS + Vector3.UP * 0.4, 0.78, -15.0, reduced_fx)
		else:
			var line_idx := (idx / 2) % FREIGHT_LINES.size()
			_play_spatial(game, rig, "timber_groan", _freight_sound_pos(rig, line_idx), 0.85, -15.5, reduced_fx)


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
	if not _listener_on_quay(game, pos):
		return false
	var root: Node3D = game.get("level_root") as Node3D
	if not is_instance_valid(root):
		return false
	var final_db := vol_db - (3.0 if reduced_fx else 0.0)
	var audio: Variant = game.get("audio_3d")
	if is_instance_valid(audio) and audio.has_method("play_at"):
		audio.play_at(root, cue, pos, pitch, 28.0, final_db)
		rig.sound_cooldown = MIN_SOUND_GAP * (1.35 if reduced_fx else 1.0)
		return true
	if game.has_method("_sound_at"):
		game._sound_at(cue, pos, pitch)
		rig.sound_cooldown = MIN_SOUND_GAP * (1.35 if reduced_fx else 1.0)
		return true
	return false


static func _listener_on_quay(game, source_pos: Vector3) -> bool:
	var player: Node3D = game.get("player") as Node3D
	if not is_instance_valid(player):
		return true
	var p: Vector3 = player.position
	if Passage.inside(p):
		return false
	return p.distance_to(source_pos) <= SOUND_HEAR_RANGE


static func _freight_sound_pos(rig: Dictionary, idx: int) -> Vector3:
	var list: Array = rig.freight
	if list.is_empty():
		return PRIMARY_GAUGE_POS + Vector3.UP * 4.0
	var f: Dictionary = list[idx % list.size()]
	var anchor: Vector3 = f.anchor
	return Vector3(anchor.x, anchor.y - 3.2, anchor.z)


static func _beat_interval(phase: String, reduced_fx: bool) -> float:
	var base := BEAT_WARN if phase == "warning" else (BEAT_RISE if phase == "rise" else BEAT_CALM)
	return base * (1.45 if reduced_fx else 1.0)


# =============================================================================
# Read-Only Helpers & Material Palette
# =============================================================================

static func _is_paused(game) -> bool:
	var p: Variant = game.get("paused")
	if p is bool and p:
		return true
	var tree: Variant = game.get_tree() if game.has_method("get_tree") else null
	if tree is SceneTree and (tree as SceneTree).paused:
		return true
	return false


static func _is_porter_helped(st: Dictionary) -> bool:
	var ready: Variant = st.get("porter_ready", false)
	return str(st.get("porter_choice", "")) == "help" and (ready is bool and ready)


static func _norm_phase(phase: String) -> String:
	var p := phase.strip_edges().to_lower()
	if p == "warning" or p == "rise":
		return p
	return "calm"


static func _infer_phase(st: Dictionary) -> String:
	var tt := float(st.get("tide_time", 0.0))
	if tt >= 17.0:
		return "rise"
	if tt >= 14.0:
		return "warning"
	return "calm"


static func _phase_target(phase: String) -> float:
	if phase == "rise":
		return 1.0
	if phase == "warning":
		return 0.5
	return 0.0


static func _fill_target(phase: String, st: Dictionary) -> float:
	var tt := float(st.get("tide_time", -1.0))
	if phase == "rise":
		if tt >= 17.0 and tt <= 23.0:
			return clampf(0.86 + 0.10 * sin(((tt - 17.0) / 6.0) * PI), 0.84, 0.96)
		return 0.92
	if phase == "warning":
		if tt >= 14.0 and tt < 17.0:
			return lerpf(0.45, 0.72, (tt - 14.0) / 3.0)
		return 0.58
	if tt >= 0.0 and tt < 14.0:
		return lerpf(0.14, 0.30, tt / 14.0)
	return 0.18


static func _pointer_target(phase: String, fill_val: float) -> float:
	if phase == "rise":
		return POINTER_RISE_Y
	if phase == "warning":
		return lerpf(POINTER_WARN_Y - 0.28, POINTER_WARN_Y + 0.32, clampf((fill_val - 0.45) / 0.27, 0.0, 1.0))
	return lerpf(POINTER_CALM_Y, POINTER_CALM_Y + 0.26, clampf((fill_val - 0.14) / 0.16, 0.0, 1.0))


static func _dial_target(phase: String, fill_val: float) -> float:
	if phase == "rise":
		return DIAL_RISE_RAD
	if phase == "warning":
		return lerpf(DIAL_WARN_RAD - 0.22, DIAL_WARN_RAD + 0.30, clampf((fill_val - 0.45) / 0.27, 0.0, 1.0))
	return lerpf(DIAL_CALM_RAD, DIAL_CALM_RAD + 0.25, clampf((fill_val - 0.14) / 0.16, 0.0, 1.0))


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


static func _make_ribbon_mat(rig: Dictionary) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = TELLTALE_SHADER
	sm.set_shader_parameter("mode", 1.0)
	sm.set_shader_parameter("accent_color", Vector3(MIST.r, MIST.g, MIST.b))
	rig.ribbon_shader_mats.append(sm)
	return sm


static func _materials(game) -> Dictionary:
	var src: Dictionary = {}
	if game != null and game.get("mats") is Dictionary:
		src = game.mats as Dictionary
	var out := {}
	var fallbacks := {
		"basalt": [Color("544a4e"), 0.85, 0.0, false],
		"dark": [DARK_IRON, 0.75, 0.2, false],
		"timber": [Color("8e6d4d"), 0.82, 0.0, false],
		"iron": [Color("727d87"), 0.45, 0.82, false],
		"brass": [Color("d4a868"), 0.38, 0.86, false],
		"copper": [Color("529e8a"), 0.42, 0.74, false],
		"mana": [MIST, 0.25, 0.0, true],
		"ember": [AMBER, 0.25, 0.0, true],
	}
	for key: String in fallbacks:
		if src.has(key) and src[key] is Material:
			out[key] = src[key]
		else:
			var spec: Array = fallbacks[key]
			out[key] = _make_mat(spec[0], float(spec[1]), float(spec[2]), bool(spec[3]))

	# Distinct waxed ochre canvas & dry salt-chalk materials (reusing game's timber/stone normal feel where available).
	var ochre := _make_mat(OCHRE, 0.78, 0.04, false)
	if src.has("timber") and src.timber is StandardMaterial3D:
		var tm: StandardMaterial3D = src.timber as StandardMaterial3D
		ochre.normal_enabled = tm.normal_enabled
		ochre.normal_texture = tm.normal_texture
		ochre.normal_scale = 0.65
		ochre.uv1_triplanar = true
		ochre.uv1_scale = Vector3(0.7, 0.7, 0.7)
	out["ochre"] = ochre

	var chalk := _make_mat(CHALK, 0.94, 0.0, false)
	out["chalk"] = chalk
	return out


static func _make_mat(col: Color, rough: float, metal: float, emissive: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	if emissive:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.4
	return mat
