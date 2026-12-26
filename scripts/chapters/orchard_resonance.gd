extends Node3D

## Chapter V Mother Tree amphitheatre diegetic sensory feedback for the two
## optional reversible rehearsals.
##
## Read-only contract:
##   * Reads `game.level_root.get_meta("orchard_heart", {}).get("rehearsal_mode", "")`:
##       - "caelen": Caelen rehearses muteness (voice rises vertically from his west
##                   socket & lane flanks into the canopy; warm living hearth glow
##                   follows Ilse along the stage and rehearsal lane).
##       - "ilse":   Ilse rehearses absence (her spot holds a hollow drifting trace;
##                   the five roots, drowned bowl, and flanking water answer outward
##                   while pale petals drift downward and outward across the arena).
##       - "":       idle / settled (also settles automatically once `heart_choice` is made).
##   * Zero writes to `orchard_heart` metadata, chapter state, `story_flags`, or `noise_events`.
##   * Zero `CollisionObject3D`, `CollisionShape3D`, or `Area3D` nodes.
##   * Restrained existing non-major Audio3D spatial cues only (no music, no dialogue,
##     no overlap with trial/rehearsal board cues).
##   * Respects `reduced_effects` and `reduced_motion` in `game.settings`.

const RESONANCE_SHADER = preload("res://shaders/orchard_resonance.gdshader")

const HEART_META := "orchard_heart"
const NODE_NAME := "orchard_resonance"

# Amphitheatre landmarks matching orchard_heart.gd & orchard_rehearsal.gd (read-only constants).
const CENTER := Vector3(0.0, 0.0, -50.0)
const HEART := Vector3(0.0, 0.0, -46.3)
const CAELEN_ROOT := Vector3(-3.4, 0.0, -46.9)
const ILSE_PLACE := Vector3(3.4, 0.0, -46.9)
const HUSH_STONE := Vector3(0.0, 0.0, -41.5)
const KNOT_R := 6.6
const KNOT_ANGLES := [200.0, 235.0, 270.0, 305.0, 340.0]
const WATER_Y := 0.07

# Distinct colour palettes (secondary to spatial movement, axis & silhouette differences).
const CAELEN_PRIMARY := Color("ffcb88")
const CAELEN_SECONDARY := Color("e69a4c")
const CAELEN_HEARTH := Color("ffe3ba")

const ILSE_PRIMARY := Color("e6d8ff")
const ILSE_SECONDARY := Color("a9c2ff")
const ILSE_HOLLOW := Color("cfc6e6")

# Mote counts & motion constants.
const CAELEN_SPIRE_MOTES := 36
const CAELEN_LANE_MOTES := 12
const CAELEN_HEARTH_MOTES := 8
const CAELEN_TOTAL_MOTES := CAELEN_SPIRE_MOTES + CAELEN_LANE_MOTES + CAELEN_HEARTH_MOTES
const ILSE_PETAL_MOTES := 48

# Restrained spatial audio cadence & anti-spam guards (existing non-major cues only).
const MIN_SOUND_GAP := 1.85
const SOUND_HEAR_RANGE := 36.0
const CAELEN_BEAT_SEC := 3.85
const ILSE_BEAT_SEC := 3.40
const SETTLE_EPSILON := 0.002

# Runtime state (strictly local to this visual/audio node; never written to game state).
var _game: Variant = null
var _built := false
var _last_explicit_frame := -1

var sim_time := 0.0
var active_mode := ""
var caelen_weight := 0.0
var ilse_weight := 0.0

var _sound_cooldown := 0.0
var _beat_timer := 0.0
var _beat_index := 0

# Node handles (all uncollided, shadowless).
var caelen_group: Node3D
var ilse_group: Node3D

var caelen_water_disc: MeshInstance3D
var caelen_ilse_halo: MeshInstance3D
var caelen_filaments: Array[MeshInstance3D] = []
var caelen_motes: MultiMeshInstance3D
var caelen_socket_light: OmniLight3D
var caelen_ilse_light: OmniLight3D

var ilse_water_disc: MeshInstance3D
var ilse_root_arcs: Array[MeshInstance3D] = []
var ilse_lane_arcs: Array[MeshInstance3D] = []
var ilse_absence_ring: MeshInstance3D
var ilse_absence_veils: Array[MeshInstance3D] = []
var ilse_motes: MultiMeshInstance3D
var ilse_heart_light: OmniLight3D
var ilse_root_light: OmniLight3D

var _caelen_shader_mats: Array[ShaderMaterial] = []
var _ilse_shader_mats: Array[ShaderMaterial] = []
var _caelen_mote_mat: StandardMaterial3D
var _ilse_mote_mat: StandardMaterial3D

var _caelen_mote_seeds: Array[Dictionary] = []
var _ilse_mote_seeds: Array[Dictionary] = []
var _crown_anchors: Array[Vector3] = []

# Diagnostic snapshots (read-only inspection for tests, including headless dummy renderer).
var last_caelen_avg_y := 0.0
var last_ilse_avg_y := 0.0
var last_ilse_avg_r := 0.0
var last_ilse_root_light_angle := 0.0
var caelen_mote_positions := PackedVector3Array()
var ilse_mote_positions := PackedVector3Array()


# =============================================================================
# Static Wiring (invoked from Blossoms callbacks or tests)
# =============================================================================

static func attach_from_blossoms(parent: Node3D, spray_node: MeshInstance3D = null) -> Node3D:
	if not is_instance_valid(parent):
		return null
	var level_root := _find_heart_root(parent)
	if not is_instance_valid(level_root):
		return null
	var node := _get_or_create(level_root)
	if is_instance_valid(spray_node):
		node.call("_register_crown_spray", spray_node)
	return node


static func build(game, root: Node3D, _st: Dictionary = {}) -> Node3D:
	if not is_instance_valid(root):
		return null
	var node := _get_or_create(root)
	if game != null:
		node.set("_game", game)
	return node


static func step(game, st: Dictionary = {}, delta: float = 0.016, phase: String = "") -> void:
	if game == null:
		return
	var root: Node3D = game.get("level_root") as Node3D
	if not is_instance_valid(root) or not root.has_meta(HEART_META):
		return
	var node := _get_or_create(root)
	node.set("_game", game)
	node.set("_last_explicit_frame", Engine.get_process_frames())
	node.call("tick", delta, st, phase)


static func get_instance(root: Node3D) -> Node3D:
	if not is_instance_valid(root):
		return null
	return root.get_node_or_null(NODE_NAME) as Node3D


static func knot_pos(i: int) -> Vector3:
	var a := deg_to_rad(float(KNOT_ANGLES[i % KNOT_ANGLES.size()]))
	return CENTER + Vector3(cos(a) * KNOT_R, 0.0, sin(a) * KNOT_R)


static func _find_heart_root(start: Node) -> Node3D:
	var cur: Node = start
	var saw_mother_tree := false
	for _depth in 8:
		if not is_instance_valid(cur):
			break
		if cur.name == "mother_tree":
			saw_mother_tree = true
		if cur is Node3D and cur.has_meta(HEART_META):
			return cur as Node3D if saw_mother_tree else null
		cur = cur.get_parent()
	return null


static func _get_or_create(root: Node3D) -> Node3D:
	var existing: Node = root.get_node_or_null(NODE_NAME)
	if is_instance_valid(existing):
		return existing as Node3D
	var script_res: Script = load("res://scripts/chapters/orchard_resonance.gd")
	var node: Node3D = script_res.new() as Node3D
	node.name = NODE_NAME
	root.add_child(node)
	node.call("_ensure_built")
	return node


# =============================================================================
# Lifecycle
# =============================================================================

func _ready() -> void:
	_ensure_built()
	set_process(true)


func _process(delta: float) -> void:
	if _last_explicit_frame == Engine.get_process_frames():
		return
	tick(delta)


func _register_crown_spray(spray_node: MeshInstance3D) -> void:
	if is_instance_valid(spray_node) and _crown_anchors.size() < 24:
		_crown_anchors.append(spray_node.position)


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_build_caelen_rig()
	_build_ilse_rig()
	_apply_visuals(0.0, false, false)


# =============================================================================
# Per-Frame Tick (Read-Only on Game State)
# =============================================================================

func tick(delta: float, st_override: Dictionary = {}, _phase: String = "") -> void:
	_ensure_built()
	var dt := clampf(delta, 0.0, 0.15)
	if dt <= 0.0:
		return

	var game: Variant = _resolve_game()
	if _is_paused(game):
		return

	var reduced_fx := _reduced_fx(game)
	var reduced_mo := _reduced_motion(game)
	var effective_mode := _read_effective_mode(game, st_override)

	_sound_cooldown = maxf(0.0, _sound_cooldown - dt)

	if effective_mode != active_mode:
		var prev_mode := active_mode
		active_mode = effective_mode
		_on_mode_change(game, prev_mode, effective_mode, reduced_fx)

	var in_rate := 0.95 if reduced_mo else 1.25
	var out_rate := 1.15 if reduced_mo else 1.45
	var c_target := 1.0 if effective_mode == "caelen" else 0.0
	var i_target := 1.0 if effective_mode == "ilse" else 0.0

	caelen_weight = move_toward(caelen_weight, c_target, dt * (in_rate if c_target > caelen_weight else out_rate))
	ilse_weight = move_toward(ilse_weight, i_target, dt * (in_rate if i_target > ilse_weight else out_rate))

	var time_scale := 0.28 if reduced_mo else 1.0
	if caelen_weight > SETTLE_EPSILON or ilse_weight > SETTLE_EPSILON:
		sim_time += dt * time_scale

	if not effective_mode.is_empty():
		_step_audio(game, effective_mode, dt, reduced_fx)

	_apply_visuals(dt, reduced_fx, reduced_mo)


# =============================================================================
# Build: Caelen Rehearsal Rig (Mute Caelen / Voice Rising / Ilse Warm & Present)
# =============================================================================

func _build_caelen_rig() -> void:
	caelen_group = Node3D.new()
	caelen_group.name = "caelen_resonance"
	add_child(caelen_group)

	# 1. Inward-contracting hush ripples on the black water at CAELEN_ROOT.
	var water_mat := _make_shader_mat(0.0, CAELEN_PRIMARY, CAELEN_SECONDARY, 0.0)
	_caelen_shader_mats.append(water_mat)
	caelen_water_disc = _make_disc("caelen_water_disc", Vector2(7.6, 7.6), CAELEN_ROOT + Vector3(0.0, WATER_Y + 0.022, 0.0), water_mat)
	caelen_group.add_child(caelen_water_disc)

	# 2. Five ascending helical voice filaments climbing from CAELEN_ROOT into the crown,
	#    plus two delicate flanking upward filaments framing the south rehearsal lane.
	var spire_offsets := [
		Vector2(-0.88, 0.35),
		Vector2(0.82, 0.42),
		Vector2(-0.55, -0.78),
		Vector2(0.58, -0.72),
		Vector2(0.05, 0.92),
	]
	for idx in spire_offsets.size():
		var off: Vector2 = spire_offsets[idx]
		var pts: Array[Vector3] = []
		var widths: Array[float] = []
		var steps := 18
		var base_angle := atan2(off.y, off.x)
		for s in steps + 1:
			var frac := float(s) / float(steps)
			var spin := base_angle + frac * (1.85 + 0.22 * float(idx % 2))
			var rad := lerpf(1.02, 1.62 + 0.25 * float(idx % 3), smoothstep(0.0, 1.0, frac))
			var center_pt := CAELEN_ROOT.lerp(CENTER + Vector3(-0.6, 0.0, 0.8), smoothstep(0.08, 0.95, frac))
			var y := lerpf(0.28, 9.1 + 0.45 * float(idx % 3), pow(frac, 0.92))
			pts.append(Vector3(center_pt.x + cos(spin) * rad, y, center_pt.z + sin(spin) * rad))
			widths.append(lerpf(0.11, 0.20, sin(frac * PI)) + 0.03)
		var fmat := _make_shader_mat(1.0, CAELEN_PRIMARY, CAELEN_SECONDARY, float(idx) * 1.27)
		_caelen_shader_mats.append(fmat)
		var rib := MeshInstance3D.new()
		rib.name = "caelen_filament_%d" % idx
		rib.mesh = _make_ribbon_mesh(pts, widths, Vector3.RIGHT)
		rib.material_override = fmat
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		caelen_group.add_child(rib)
		caelen_filaments.append(rib)

	# Symmetrical flanking upward wisps outside the south rehearsal boards (x = +-4.75).
	for side_i in [-1, 1]:
		for z_off: float in [-38.6, -33.2]:
			var pts: Array[Vector3] = []
			var widths: Array[float] = []
			var steps := 14
			for s in steps + 1:
				var frac := float(s) / float(steps)
				var x := float(side_i) * lerpf(4.85, 4.15, frac) + sin(frac * PI * 1.5) * 0.25 * float(side_i)
				var z := z_off - frac * 1.6
				var y := lerpf(0.24, 5.1, frac)
				pts.append(Vector3(x, y, z))
				widths.append(lerpf(0.08, 0.16, sin(frac * PI)))
			var lmat := _make_shader_mat(1.0, CAELEN_PRIMARY, CAELEN_SECONDARY, float(side_i) * 1.1 + z_off * 0.2)
			_caelen_shader_mats.append(lmat)
			var rib := MeshInstance3D.new()
			rib.name = "caelen_lane_filament_%d_%d" % [side_i + 1, roundi(absf(z_off))]
			rib.mesh = _make_ribbon_mesh(pts, widths, Vector3.FORWARD)
			rib.material_override = lmat
			rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			caelen_group.add_child(rib)
			caelen_filaments.append(rib)

	# 3. Warm grounded living hearth halo tracking Ilse's figure (sits on water below board height 0.14).
	var halo_mat := _make_shader_mat(2.0, CAELEN_HEARTH, CAELEN_PRIMARY, 0.4)
	_caelen_shader_mats.append(halo_mat)
	caelen_ilse_halo = _make_disc("caelen_ilse_halo", Vector2(2.55, 2.55), ILSE_PLACE + Vector3(0.0, WATER_Y + 0.018, 0.0), halo_mat)
	caelen_group.add_child(caelen_ilse_halo)

	# 4. Ascending upright ember-flecks (vertical silhouette) + close hearth motes around Ilse.
	_caelen_mote_mat = _make_mote_mat(CAELEN_PRIMARY)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _make_diamond_fleck_mesh(0.048, 0.135)
	mm.instance_count = CAELEN_TOTAL_MOTES
	caelen_motes = MultiMeshInstance3D.new()
	caelen_motes.name = "caelen_motes"
	caelen_motes.multimesh = mm
	caelen_motes.material_override = _caelen_mote_mat
	caelen_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caelen_group.add_child(caelen_motes)

	var rng := RandomNumberGenerator.new()
	rng.seed = 5011
	_caelen_mote_seeds.clear()
	for i in CAELEN_TOTAL_MOTES:
		if i < CAELEN_SPIRE_MOTES:
			_caelen_mote_seeds.append({
				"kind": "spire",
				"phase": rng.randf_range(0.0, 1.0),
				"angle": rng.randf_range(0.0, TAU),
				"radius": rng.randf_range(0.65, 2.25),
				"speed": rng.randf_range(0.085, 0.155),
				"height": rng.randf_range(6.8, 9.6),
				"scale": rng.randf_range(0.72, 1.25),
				"spin": rng.randf_range(-1.4, 1.4),
			})
		elif i < CAELEN_SPIRE_MOTES + CAELEN_LANE_MOTES:
			var side := -1.0 if i % 2 == 0 else 1.0
			_caelen_mote_seeds.append({
				"kind": "lane",
				"side": side,
				"z_base": rng.randf_range(-41.0, -29.5),
				"x_base": side * rng.randf_range(4.35, 5.55),
				"phase": rng.randf_range(0.0, 1.0),
				"speed": rng.randf_range(0.09, 0.14),
				"height": rng.randf_range(4.4, 6.8),
				"scale": rng.randf_range(0.75, 1.15),
				"spin": rng.randf_range(-1.2, 1.2),
			})
		else:
			_caelen_mote_seeds.append({
				"kind": "hearth",
				"phase": rng.randf_range(0.0, 1.0),
				"angle": rng.randf_range(0.0, TAU),
				"radius": rng.randf_range(0.55, 0.88),
				"speed": rng.randf_range(0.28, 0.46),
				"height": rng.randf_range(0.45, 1.75),
				"scale": rng.randf_range(0.72, 1.15),
				"spin": rng.randf_range(-1.0, 1.0),
			})

	# 5. Restrained warm lights (zero shadows, low energy so core cues stay clear).
	caelen_socket_light = _make_soft_light("caelen_socket_light", CAELEN_ROOT + Vector3(0.0, 1.35, 0.35), CAELEN_PRIMARY, 5.2)
	caelen_ilse_light = _make_soft_light("caelen_ilse_light", ILSE_PLACE + Vector3(0.0, 1.45, 0.35), CAELEN_HEARTH, 5.0)
	caelen_group.add_child(caelen_socket_light)
	caelen_group.add_child(caelen_ilse_light)
	caelen_group.visible = false


# =============================================================================
# Build: Ilse Rehearsal Rig (Absent Ilse / Five Roots & Water Answer Outward)
# =============================================================================

func _build_ilse_rig() -> void:
	ilse_group = Node3D.new()
	ilse_group.name = "ilse_resonance"
	add_child(ilse_group)

	# 1. Wide outward-expanding 5-lobed answering ripples across the amphitheatre bowl.
	var water_mat := _make_shader_mat(3.0, ILSE_PRIMARY, ILSE_SECONDARY, 0.0)
	_ilse_shader_mats.append(water_mat)
	ilse_water_disc = _make_disc("ilse_water_disc", Vector2(20.4, 20.4), CENTER + Vector3(0.0, WATER_Y + 0.015, 0.0), water_mat)
	ilse_group.add_child(ilse_water_disc)

	# 2. Five low horizontal outward-answering root-spoke arcs along KNOT_ANGLES.
	for i in KNOT_ANGLES.size():
		var ang := deg_to_rad(float(KNOT_ANGLES[i]))
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		var tangent := Vector3(-sin(ang), 0.0, cos(ang))
		var pts: Array[Vector3] = []
		var widths: Array[float] = []
		var steps := 16
		for s in steps + 1:
			var frac := float(s) / float(steps)
			var dist := lerpf(2.55, 8.65, frac)
			# Gently skirt around the knot bulb at r=6.6 so knot mouth & label stay crisp.
			var skirt := sin(clampf((dist - 4.8) / 3.4, 0.0, 1.0) * PI) * 0.62 * (1.0 if i % 2 == 0 else -1.0)
			var y := 0.24 + sin(frac * PI) * 0.26
			pts.append(CENTER + radial * dist + tangent * skirt + Vector3.UP * y)
			widths.append(lerpf(0.26, 0.44, sin(frac * PI)))
		var rmat := _make_shader_mat(4.0, ILSE_PRIMARY, ILSE_SECONDARY, float(i) * 0.21)
		_ilse_shader_mats.append(rmat)
		var arc := MeshInstance3D.new()
		arc.name = "ilse_root_arc_%d" % i
		arc.mesh = _make_ribbon_mesh(pts, widths, Vector3.UP, true)
		arc.material_override = rmat
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ilse_group.add_child(arc)
		ilse_root_arcs.append(arc)

	# Two symmetrical outer-water answering arcs running south outside the humming bulbs (x = +-4.95).
	for side_i in [-1, 1]:
		var pts: Array[Vector3] = []
		var widths: Array[float] = []
		var steps := 16
		for s in steps + 1:
			var frac := float(s) / float(steps)
			var z := lerpf(-42.5, -28.0, frac)
			var x := float(side_i) * (4.95 + sin(frac * PI) * 0.45)
			var y := 0.14 + sin(frac * PI) * 0.12
			pts.append(Vector3(x, y, z))
			widths.append(lerpf(0.26, 0.42, sin(frac * PI)))
		var lmat := _make_shader_mat(4.0, ILSE_PRIMARY, ILSE_SECONDARY, 0.12 if side_i < 0 else 0.62)
		_ilse_shader_mats.append(lmat)
		var arc := MeshInstance3D.new()
		arc.name = "ilse_lane_arc_%d" % (side_i + 1)
		arc.mesh = _make_ribbon_mesh(pts, widths, Vector3.UP, true)
		arc.material_override = lmat
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ilse_group.add_child(arc)
		ilse_lane_arcs.append(arc)

	# 3. Hollow broken absence ring at ILSE_PLACE + two horizontal wisps drifting into HEART.
	var abs_ring_mat := _make_shader_mat(5.0, ILSE_HOLLOW, ILSE_SECONDARY, 0.3, 0.0)
	_ilse_shader_mats.append(abs_ring_mat)
	ilse_absence_ring = _make_disc("ilse_absence_ring", Vector2(2.45, 2.45), ILSE_PLACE + Vector3(0.0, WATER_Y + 0.024, 0.0), abs_ring_mat)
	ilse_group.add_child(ilse_absence_ring)

	for w in 2:
		var pts: Array[Vector3] = []
		var widths: Array[float] = []
		var steps := 14
		var y_start := 0.85 + float(w) * 0.55
		var y_end := 1.75 + float(w) * 0.45
		var z_bow := 0.55 if w == 0 else -0.35
		for s in steps + 1:
			var frac := float(s) / float(steps)
			var p := (ILSE_PLACE + Vector3(0.0, y_start, 0.0)).lerp(HEART + Vector3(0.22, y_end, -1.25), frac)
			p.z += sin(frac * PI) * z_bow
			p.y += sin(frac * PI) * 0.18
			pts.append(p)
			widths.append(lerpf(0.16, 0.28, sin(frac * PI)))
		var vmat := _make_shader_mat(5.0, ILSE_PRIMARY, ILSE_HOLLOW, float(w) * 1.9, 1.0)
		_ilse_shader_mats.append(vmat)
		var veil := MeshInstance3D.new()
		veil.name = "ilse_absence_veil_%d" % w
		veil.mesh = _make_ribbon_mesh(pts, widths, Vector3.UP)
		veil.material_override = vmat
		veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ilse_group.add_child(veil)
		ilse_absence_veils.append(veil)

	# 4. Downward-falling & outward-drifting broad blossom petals across the bowl & south lane.
	_ilse_mote_mat = _make_mote_mat(ILSE_PRIMARY)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _make_petal_mesh(0.135, 0.085)
	mm.instance_count = ILSE_PETAL_MOTES
	ilse_motes = MultiMeshInstance3D.new()
	ilse_motes.name = "ilse_motes"
	ilse_motes.multimesh = mm
	ilse_motes.material_override = _ilse_mote_mat
	ilse_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ilse_group.add_child(ilse_motes)

	var rng := RandomNumberGenerator.new()
	rng.seed = 6022
	_ilse_mote_seeds.clear()
	for i in ILSE_PETAL_MOTES:
		# Cover both the northern root bowl and the southern rehearsal lane symmetrically.
		var base_deg := lerpf(35.0, 395.0, float(i) / float(ILSE_PETAL_MOTES)) + rng.randf_range(-12.0, 12.0)
		_ilse_mote_seeds.append({
			"phase": rng.randf_range(0.0, 1.0),
			"angle": deg_to_rad(base_deg),
			"r_start": rng.randf_range(2.6, 5.2),
			"r_span": rng.randf_range(4.2, 6.8),
			"y_top": rng.randf_range(6.4, 9.2),
			"y_bot": rng.randf_range(0.32, 0.90),
			"speed": rng.randf_range(0.065, 0.115),
			"scale": rng.randf_range(0.75, 1.25),
			"flutter": rng.randf_range(0.8, 1.7),
		})

	# 5. Restrained cool silver-lavender lights (zero shadows, low energy).
	ilse_heart_light = _make_soft_light("ilse_heart_light", HEART + Vector3(0.0, 2.0, 0.75), ILSE_PRIMARY, 6.0)
	ilse_root_light = _make_soft_light("ilse_root_light", knot_pos(2) + Vector3(0.0, 1.1, 0.0), ILSE_SECONDARY, 5.0)
	ilse_group.add_child(ilse_heart_light)
	ilse_group.add_child(ilse_root_light)
	ilse_group.visible = false


# =============================================================================
# Visual Application
# =============================================================================

func _apply_visuals(_dt: float, reduced_fx: bool, reduced_mo: bool) -> void:
	var rf := 1.0 if reduced_fx else 0.0
	var rm := 1.0 if reduced_mo else 0.0
	var fx_light_scale := 0.42 if reduced_fx else 1.0
	var pulse_scale := 0.20 if reduced_fx else 1.0

	# --- Caelen visuals ---
	var c_active := caelen_weight > SETTLE_EPSILON
	caelen_group.visible = c_active
	if c_active:
		for mat: ShaderMaterial in _caelen_shader_mats:
			mat.set_shader_parameter("intensity", caelen_weight)
			mat.set_shader_parameter("sim_time", sim_time)
			mat.set_shader_parameter("reduced_fx", rf)
			mat.set_shader_parameter("reduced_motion", rm)

		var ilse_pos := _read_ilse_xz()
		caelen_ilse_halo.position = Vector3(ilse_pos.x, WATER_Y + 0.018, ilse_pos.z)
		caelen_ilse_light.position = Vector3(ilse_pos.x, 1.45, ilse_pos.z + 0.35)

		var c_pulse := 1.0 + 0.14 * sin(sim_time * 1.65) * pulse_scale
		caelen_socket_light.light_energy = 1.05 * caelen_weight * fx_light_scale * c_pulse
		caelen_ilse_light.light_energy = 1.18 * caelen_weight * fx_light_scale * (1.0 + 0.10 * sin(sim_time * 1.3 + 0.9) * pulse_scale)

		_update_caelen_motes(ilse_pos, reduced_fx, reduced_mo)
	else:
		caelen_socket_light.light_energy = 0.0
		caelen_ilse_light.light_energy = 0.0
		for mat: ShaderMaterial in _caelen_shader_mats:
			mat.set_shader_parameter("intensity", 0.0)

	# --- Ilse visuals ---
	var i_active := ilse_weight > SETTLE_EPSILON
	ilse_group.visible = i_active
	if i_active:
		for mat: ShaderMaterial in _ilse_shader_mats:
			mat.set_shader_parameter("intensity", ilse_weight)
			mat.set_shader_parameter("sim_time", sim_time)
			mat.set_shader_parameter("reduced_fx", rf)
			mat.set_shader_parameter("reduced_motion", rm)

		# Glide the answering root shimmer gently around the 5-root semicircle (200..340 deg).
		var sweep_u := 0.5 + 0.5 * sin(sim_time * (0.18 if reduced_mo else 0.42))
		var deg := lerpf(float(KNOT_ANGLES[0]), float(KNOT_ANGLES[KNOT_ANGLES.size() - 1]), sweep_u)
		var rad := deg_to_rad(deg)
		last_ilse_root_light_angle = deg
		ilse_root_light.position = CENTER + Vector3(cos(rad) * 7.35, 1.12, sin(rad) * 7.35)

		var i_pulse := 1.0 + 0.16 * sin(sim_time * 1.45) * pulse_scale
		ilse_heart_light.light_energy = 1.00 * ilse_weight * fx_light_scale * i_pulse
		ilse_root_light.light_energy = 0.82 * ilse_weight * fx_light_scale * (0.85 + 0.15 * sin(sim_time * 2.1) * pulse_scale)

		_update_ilse_motes(reduced_fx, reduced_mo)
	else:
		ilse_heart_light.light_energy = 0.0
		ilse_root_light.light_energy = 0.0
		for mat: ShaderMaterial in _ilse_shader_mats:
			mat.set_shader_parameter("intensity", 0.0)


func _update_caelen_motes(ilse_pos: Vector3, reduced_fx: bool, reduced_mo: bool) -> void:
	var mm := caelen_motes.multimesh
	if caelen_mote_positions.size() != CAELEN_TOTAL_MOTES:
		caelen_mote_positions.resize(CAELEN_TOTAL_MOTES)
	var alpha_cap := 0.44 if reduced_fx else 0.78
	var sum_y := 0.0
	var rising_count := 0
	var sway_scale := 0.25 if reduced_mo else 1.0

	for i in CAELEN_TOTAL_MOTES:
		var s: Dictionary = _caelen_mote_seeds[i]
		var kind: String = str(s.kind)
		var pos := Vector3.ZERO
		var fade := 1.0
		var col := CAELEN_PRIMARY
		var basis := Basis.IDENTITY
		if kind == "hearth":
			# Steady warm hearth motes hovering gently around Ilse (present).
			var ang: float = float(s.angle) + sim_time * float(s.speed) * (0.35 if reduced_mo else 1.0)
			var r: float = float(s.radius)
			var bob := sin(sim_time * 1.4 + float(s.phase) * TAU) * 0.08 * sway_scale
			pos = Vector3(ilse_pos.x + cos(ang) * r, float(s.height) + bob, ilse_pos.z + sin(ang) * r)
			col = CAELEN_HEARTH
			fade = 0.72 + 0.28 * sin(sim_time * 1.8 + float(s.phase) * TAU)
			basis = Basis(Vector3.UP, ang)
		elif kind == "lane":
			# Flanking rising voice sparks along the south rehearsal lane margins.
			var life := fposmod(float(s.phase) + sim_time * float(s.speed), 1.0)
			var y: float = lerpf(0.32, float(s.height), life)
			var x: float = float(s.x_base) - float(s.side) * life * 0.55 + sin(life * 5.0 + float(s.phase) * TAU) * 0.16 * sway_scale
			var z: float = float(s.z_base) - life * 1.15
			pos = Vector3(x, y, z)
			fade = sin(life * PI)
			col = CAELEN_SECONDARY.lerp(CAELEN_PRIMARY, life)
			basis = Basis(Vector3.UP, sim_time * float(s.spin) * 0.4)
			sum_y += y
			rising_count += 1
		else:
			# Ascending voice sparks rising UPWARD from CAELEN_ROOT into the crown.
			var life := fposmod(float(s.phase) + sim_time * float(s.speed), 1.0)
			var ang: float = float(s.angle) + life * 2.4 * sway_scale
			var anchor := CAELEN_ROOT.lerp(CENTER + Vector3(-0.7, 0.0, 0.6), smoothstep(0.05, 0.95, life))
			var rad: float = lerpf(float(s.radius) * 0.65, float(s.radius) * 1.35, life)
			var y: float = lerpf(0.35, float(s.height), life)
			pos = Vector3(anchor.x + cos(ang) * rad, y, anchor.z + sin(ang) * rad)
			fade = sin(life * PI)
			col = CAELEN_SECONDARY.lerp(CAELEN_PRIMARY, life)
			basis = Basis(Vector3.UP, ang + sim_time * float(s.spin) * 0.4)
			sum_y += y
			rising_count += 1

		var sc: float = float(s.scale) * (0.75 + 0.25 * fade) * (0.82 if reduced_fx else 1.0)
		caelen_mote_positions[i] = pos
		mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * sc), pos))
		mm.set_instance_color(i, Color(col.r, col.g, col.b, clampf(fade * caelen_weight * alpha_cap, 0.0, 0.9)))

	last_caelen_avg_y = sum_y / float(maxi(1, rising_count))


func _update_ilse_motes(reduced_fx: bool, reduced_mo: bool) -> void:
	var mm := ilse_motes.multimesh
	if ilse_mote_positions.size() != ILSE_PETAL_MOTES:
		ilse_mote_positions.resize(ILSE_PETAL_MOTES)
	var alpha_cap := 0.42 if reduced_fx else 0.74
	var sum_y := 0.0
	var sum_r := 0.0
	var sway_scale := 0.24 if reduced_mo else 1.0

	for i in ILSE_PETAL_MOTES:
		var s: Dictionary = _ilse_mote_seeds[i]
		# Life progresses 0 -> 1: petals fall DOWNWARD and drift OUTWARD across the bowl & lane.
		var life := fposmod(float(s.phase) + sim_time * float(s.speed), 1.0)
		var r: float = float(s.r_start) + life * float(s.r_span)
		var ang: float = float(s.angle) + sin(life * TAU + float(s.flutter)) * 0.14 * sway_scale
		var y: float = lerpf(float(s.y_top), float(s.y_bot), life)
		var pos := CENTER + Vector3(cos(ang) * r, y, sin(ang) * r)
		# Keep petals gently spread over the south lane too without clustering on the boards.
		pos.z = clampf(pos.z, -61.0, -27.5)
		var fade := sin(life * PI)
		var col := ILSE_PRIMARY.lerp(ILSE_SECONDARY, life * 0.75)

		var tilt_x := sin(sim_time * float(s.flutter) + float(s.phase) * TAU) * 0.48 * sway_scale
		var tilt_z := cos(sim_time * float(s.flutter) * 0.8 + float(s.phase) * 5.0) * 0.42 * sway_scale
		var basis := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, tilt_x) * Basis(Vector3.FORWARD, tilt_z)
		var sc: float = float(s.scale) * (0.72 + 0.28 * fade) * (0.82 if reduced_fx else 1.0)

		ilse_mote_positions[i] = pos
		mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * sc), pos))
		mm.set_instance_color(i, Color(col.r, col.g, col.b, clampf(fade * ilse_weight * alpha_cap, 0.0, 0.85)))
		sum_y += y
		sum_r += r

	last_ilse_avg_y = sum_y / float(ILSE_PETAL_MOTES)
	last_ilse_avg_r = sum_r / float(ILSE_PETAL_MOTES)


# =============================================================================
# Restrained Spatial Audio (Existing Non-Major Cues Only, Strict Cooldown)
# =============================================================================

func _on_mode_change(game: Variant, _prev: String, now: String, reduced_fx: bool) -> void:
	_beat_index = 0
	if now == "caelen":
		_beat_timer = _beat_interval("caelen", reduced_fx)
		# Quiet breath leaving Caelen's socket upward (avoids board timber_groan cue).
		_play_spatial(game, "valve_breath", CAELEN_ROOT + Vector3(0.0, 1.5, 0.0), 0.76, -16.5, reduced_fx)
	elif now == "ilse":
		_beat_timer = _beat_interval("ilse", reduced_fx)
		# Quiet silver chime from inside the Mother Tree heart.
		_play_spatial(game, "cue_ilse", HEART + Vector3(0.0, 1.8, 0.0), 0.86, -16.5, reduced_fx)
	else:
		# Cancel or final choice: settle silently without fighting choice audio.
		_beat_timer = 0.0


func _step_audio(game: Variant, mode: String, dt: float, reduced_fx: bool) -> void:
	_beat_timer -= dt
	if _beat_timer > 0.0:
		return
	_beat_timer = _beat_interval(mode, reduced_fx)
	var idx := _beat_index
	_beat_index += 1

	if mode == "caelen":
		# Vertical rising warm cues: overhead canopy -> upper west flank -> socket latch.
		match idx % 3:
			0:
				_play_spatial(game, "wind_gust", Vector3(-0.6, 8.0, -40.0), 0.88, -18.0, reduced_fx)
			1:
				_play_spatial(game, "valve_breath", Vector3(-3.6, 5.2, -37.0), 0.78, -17.5, reduced_fx)
			_:
				_play_spatial(game, "key_turn", CAELEN_ROOT + Vector3(0.0, 1.3, 0.0), 0.72, -18.5, reduced_fx)
	elif mode == "ilse":
		# Horizontal answering call-and-response travelling across the 5 roots & flanking water.
		var root_i := idx % KNOT_ANGLES.size()
		var kpos := knot_pos(root_i)
		match idx % 3:
			0:
				_play_spatial(game, "choir_whisper", kpos + Vector3(0.0, 1.1, 0.0), 1.08 + 0.04 * float(root_i % 3), -17.5, reduced_fx)
			1:
				var outward := (kpos - CENTER).normalized()
				_play_spatial(game, "underwater_bell", CENTER + outward * 7.8 + Vector3(0.0, 0.65, 0.0), 1.12, -18.0, reduced_fx)
			_:
				var side := -1.0 if idx % 2 == 0 else 1.0
				_play_spatial(game, "isle_pluck", Vector3(side * 5.2, 0.85, -35.5), 1.16 + 0.03 * float(root_i % 3), -18.5, reduced_fx)


func _play_spatial(game: Variant, cue: String, pos: Vector3, pitch: float, vol_db: float, reduced_fx: bool) -> bool:
	if _sound_cooldown > 0.0 or game == null:
		return false
	if not _listener_in_amphitheatre(game, pos):
		return false
	var root := _level_root()
	if not is_instance_valid(root):
		return false
	var final_db := vol_db - (3.0 if reduced_fx else 0.0)
	var audio: Variant = game.get("audio_3d")
	if is_instance_valid(audio) and audio.has_method("play_at"):
		audio.play_at(root, cue, pos, pitch, 28.0, final_db)
		_sound_cooldown = MIN_SOUND_GAP * (1.40 if reduced_fx else 1.0)
		return true
	return false


func _beat_interval(mode: String, reduced_fx: bool) -> float:
	var base := CAELEN_BEAT_SEC if mode == "caelen" else ILSE_BEAT_SEC
	return base * (1.45 if reduced_fx else 1.0)


func _listener_in_amphitheatre(game: Variant, source_pos: Vector3) -> bool:
	var player: Node3D = game.get("player") as Node3D
	if not is_instance_valid(player):
		return true
	var p := player.global_position
	if p.z > -16.0:
		return false
	return p.distance_to(source_pos) <= SOUND_HEAR_RANGE


# =============================================================================
# Read-Only State & Environment Helpers
# =============================================================================

func _level_root() -> Node3D:
	return get_parent() as Node3D


func _resolve_game() -> Variant:
	if is_instance_valid(_game):
		return _game
	var lr := _level_root()
	if is_instance_valid(lr):
		var p := lr.get_parent()
		if is_instance_valid(p) and (p.get("level_root") == lr or p.get("audio_3d") != null):
			_game = p
			return _game
	return null


func _read_effective_mode(game: Variant, st_override: Dictionary) -> String:
	var lr := _level_root()
	if not is_instance_valid(lr) or not lr.has_meta(HEART_META):
		return ""
	var room: Variant = lr.get_meta(HEART_META, {})
	if not (room is Dictionary):
		return ""
	var raw := str((room as Dictionary).get("rehearsal_mode", "")).strip_edges().to_lower()
	if raw != "caelen" and raw != "ilse":
		return ""
	# Settle automatically if the final irreversible choice has already been made.
	var st := _read_orchard_state(game, st_override)
	if bool(st.get("heart_done", false)) or not str(st.get("heart_choice", "")).is_empty():
		return ""
	return raw


func _read_orchard_state(game: Variant, st_override: Dictionary) -> Dictionary:
	if not st_override.is_empty():
		return st_override
	if game == null:
		return {}
	var states: Variant = game.get("level_states")
	if states is Dictionary:
		var ch5: Variant = (states as Dictionary).get("ch5_orchard", {})
		if ch5 is Dictionary:
			return ch5 as Dictionary
	return {}


func _read_ilse_xz() -> Vector3:
	var lr := _level_root()
	if is_instance_valid(lr) and lr.has_meta(HEART_META):
		var room: Variant = lr.get_meta(HEART_META, {})
		if room is Dictionary:
			var ilse: Variant = (room as Dictionary).get("ilse")
			if is_instance_valid(ilse) and ilse is Node3D and (ilse as Node3D).visible:
				var p := (ilse as Node3D).position
				return Vector3(p.x, 0.0, p.z)
	return ILSE_PLACE


func _is_paused(game: Variant) -> bool:
	var tree := get_tree()
	if is_instance_valid(tree) and tree.paused:
		return true
	if game == null:
		return false
	var p: Variant = game.get("paused")
	if p is bool and p:
		return true
	for panel_name: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var panel: Variant = game.get(panel_name)
		if is_instance_valid(panel) and panel is CanvasItem and (panel as CanvasItem).visible:
			return true
	return false


func _reduced_fx(game: Variant) -> bool:
	if game == null:
		return false
	var s: Variant = game.get("settings")
	if not (s is Dictionary):
		return false
	var v: Variant = (s as Dictionary).get("reduced_effects", false)
	return v is bool and v


func _reduced_motion(game: Variant) -> bool:
	if game == null:
		return false
	var s: Variant = game.get("settings")
	if not (s is Dictionary):
		return false
	var v: Variant = (s as Dictionary).get("reduced_motion", false)
	return v is bool and v


# =============================================================================
# Procedural Mesh & Material Builders (Zero Collisions, Zero Shadows)
# =============================================================================

static func _make_shader_mat(
	mode: float,
	primary: Color,
	secondary: Color,
	phase_off: float,
	accent := 0.0
) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = RESONANCE_SHADER
	sm.set_shader_parameter("effect_mode", mode)
	sm.set_shader_parameter("intensity", 0.0)
	sm.set_shader_parameter("sim_time", 0.0)
	sm.set_shader_parameter("phase_offset", phase_off)
	sm.set_shader_parameter("accent_mix", accent)
	sm.set_shader_parameter("primary_color", Vector3(primary.r, primary.g, primary.b))
	sm.set_shader_parameter("secondary_color", Vector3(secondary.r, secondary.g, secondary.b))
	return sm


static func _make_disc(node_name: String, size: Vector2, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	mi.mesh = plane
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _make_ribbon_mesh(
	points: Array[Vector3],
	widths: Array[float],
	up_hint: Vector3,
	flat_horizontal := false
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := points.size()
	if count < 2:
		return st.commit()

	var lefts: Array[Vector3] = []
	var rights: Array[Vector3] = []
	var vs: Array[float] = []
	var prev_side := Vector3.ZERO

	for i in count:
		var prev_p := points[maxi(0, i - 1)]
		var next_p := points[mini(count - 1, i + 1)]
		var tangent := (next_p - prev_p).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.UP
		var side: Vector3
		if flat_horizontal:
			side = tangent.cross(Vector3.UP)
			if side.length_squared() < 0.0001:
				side = Vector3.RIGHT
			side = side.normalized()
		elif prev_side.length_squared() > 0.0001:
			# Parallel transport keeps curved vertical helices completely kink-free.
			side = prev_side - tangent * prev_side.dot(tangent)
			if side.length_squared() < 0.0001:
				var ref := up_hint if absf(tangent.dot(up_hint)) < 0.85 else Vector3.RIGHT
				side = tangent.cross(ref)
			side = side.normalized()
		else:
			var ref := up_hint if absf(tangent.dot(up_hint)) < 0.85 else Vector3.RIGHT
			side = tangent.cross(ref).normalized()
		prev_side = side
		var half_w: float = widths[i] * 0.5
		lefts.append(points[i] - side * half_w)
		rights.append(points[i] + side * half_w)
		vs.append(float(i) / float(count - 1))

	for i in count - 1:
		var a := lefts[i]
		var b := rights[i]
		var c := lefts[i + 1]
		var d := rights[i + 1]
		var v0 := vs[i]
		var v1 := vs[i + 1]

		st.set_uv(Vector2(0.0, v0))
		st.add_vertex(a)
		st.set_uv(Vector2(1.0, v0))
		st.add_vertex(b)
		st.set_uv(Vector2(0.0, v1))
		st.add_vertex(c)

		st.set_uv(Vector2(1.0, v0))
		st.add_vertex(b)
		st.set_uv(Vector2(1.0, v1))
		st.add_vertex(d)
		st.set_uv(Vector2(0.0, v1))
		st.add_vertex(c)

	st.generate_normals()
	st.index()
	return st.commit()


static func _make_diamond_fleck_mesh(half_w: float, half_h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, half_h, 0.0)
	var bot := Vector3(0.0, -half_h, 0.0)
	var l := Vector3(-half_w, 0.0, 0.0)
	var r := Vector3(half_w, 0.0, 0.0)
	var f := Vector3(0.0, 0.0, half_w * 0.85)
	var bk := Vector3(0.0, 0.0, -half_w * 0.85)
	# Crossed upright diamond so sparks read softly from every horizontal angle.
	for tri in [
		[top, r, bot], [top, bot, l],
		[top, f, bot], [top, bot, bk],
	]:
		for v: Vector3 in tri:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _make_petal_mesh(half_w: float, half_d: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front := Vector3(0.0, 0.015, half_d)
	var back := Vector3(0.0, 0.012, -half_d)
	var left := Vector3(-half_w, -0.01, 0.0)
	var right := Vector3(half_w, -0.01, 0.0)
	var mid := Vector3(0.0, 0.022, 0.0)
	for tri in [
		[front, right, mid],
		[right, back, mid],
		[back, left, mid],
		[left, front, mid],
	]:
		for v: Vector3 in tri:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _make_mote_mat(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = tint
	return m


static func _make_soft_light(node_name: String, pos: Vector3, col: Color, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = pos
	light.light_color = col
	light.light_energy = 0.0
	light.omni_range = reach
	light.shadow_enabled = false
	return light
