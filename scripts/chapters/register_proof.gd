extends RefCounted

## Chapter VI — The Register: the side proof press and the berth lamps.
##
## An optional, post-boss investigation wired through the Walking Press's own
## callbacks (register_press.gd forwards build / step / interact here). Once the
## warrant is VOID (st.press_done), Caelen can run a blank impression through a
## small side press, follow the sheet north along a low rail, and see which
## occupied berth loses its lamp while its occupant knocks from the dark.
## Rerouting the next print to the unused type restores the light.
##
## The whole beat is observation + spatial action with the consequence visible
## without text: no narration, no journal entries and no damage. The hall is all
## furnace orange, so everything a name keeps alight here burns cold blue: the
## live type, the berth lamps and the pilot on the diverter. The sheet runs on an
## overhead rail so nobody has to walk through it. It sits on the west side floor,
## clear of the press lanes, shortcuts, pickups, enemy spawns and the garden lift.
##
## Persistent state is the single flat int st.proof_stage:
##   0 = untouched (all berths lit), 1 = dark (occupied lamp out, occupant knocks),
##   2 = restored (lamp relit, next print diverted to the unused type).
## The chapter supplies the default value; everything here reads it defensively
## via st.get() and writes it only at the two commit points (arrival, reroute),
## so a save mid-cycle is safe. Runtime refs live in root metadata under META_KEY
## and are never saved.

const SmallThings = preload("res://scripts/small_things.gd")
const Cloth = preload("res://scripts/cloth.gd")
const L = preload("res://scripts/level_builder.gd")

const META_KEY := "register_proof"

# West side floor, north of where the first chain drops its ramp (z = -54.5).
const PRESS_POS := Vector3(-19.0, 0.0, -59.4)
const DIVERTER_POS := Vector3(-15.4, 0.0, -59.2)
const TYPE_USED_POS := Vector3(-15.4, 0.0, -61.7)   # live type, in use (north of the diverter)
const TYPE_FREE_POS := Vector3(-13.2, 0.0, -59.2)   # dead type, unused (east of the diverter)
const RAIL_START := Vector3(-19.3, 2.62, -60.0)
const RAIL_END := Vector3(-19.3, 2.62, -72.0)
const BERTH_X := -18.5
const BERTH_ZS := [-63.8, -68.2, -72.0]   # northmost (last) is the occupied berth
const OCCUPIED := 2
const RUN_DIST := 3.0
const DIVERT_DIST := 2.5
const RUN_TIME := 2.6
const KNOCK_EVERY := 2.6
const LAMP_ENERGY := 3.4
const LAMP_REACH := 8.0
const RAP_TIME := 0.42

const VOID_WHITE := Color("f3efe2")
const NAME_BLUE := Color("8fd0ff")
const SCARF := Color("8a6629")


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(game) or not is_instance_valid(root):
		return
	var m: Dictionary = game.mats
	var stage := int(st.get("proof_stage", 0))
	var refs := {
		"stage": stage,
		"sheet_t": -1.0,
		"knock_t": 0.0,
		"sheet": null,
		"lamp": null,
		"lamp_glow": null,
		"diverter_pivot": null,
		"pilot": null,
		"shutter": null,
		"rap": 0.0,
		"cold": game._material(NAME_BLUE, true),
	}
	root.set_meta(META_KEY, refs)
	_build_press(game, root, m, refs)
	_build_rail(game, root, m, refs)
	_build_diverter(root, m, refs)
	_build_berths(game, root, m, refs)
	_sync_diverter(refs, stage)
	_sync_lamp(refs, stage)


static func step(game, st: Dictionary, delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return
	if not game.level_root.has_meta(META_KEY):
		return
	var refs: Dictionary = game.level_root.get_meta(META_KEY)
	var dt := clampf(delta, 0.0, 0.1)

	# Animate the sheet north to the occupied berth.
	if float(refs.sheet_t) >= 0.0:
		refs.sheet_t = minf(1.0, float(refs.sheet_t) + dt / RUN_TIME)
		var sheet: Node3D = refs.get("sheet")
		if is_instance_valid(sheet):
			sheet.visible = true
			sheet.position = RAIL_START.lerp(RAIL_END, _smooth(float(refs.sheet_t)))
		if float(refs.sheet_t) >= 1.0:
			_arrive(game, st, refs)

	# The shutter jumps in its frame with each knock, so the sound has a place.
	if float(refs.rap) > 0.0:
		refs.rap = maxf(0.0, float(refs.rap) - dt)
		var shutter: Node3D = refs.get("shutter")
		if is_instance_valid(shutter):
			var kick := absf(sin(float(refs.rap) / RAP_TIME * TAU)) * float(refs.rap) / RAP_TIME
			shutter.position.x = float(refs.shutter_x) + kick * 0.13

	# While a berth is dark, its occupant knocks from inside.
	if int(st.get("proof_stage", 0)) == 1:
		refs.knock_t = float(refs.knock_t) + dt
		if float(refs.knock_t) >= KNOCK_EVERY:
			refs.knock_t = 0.0
			_knock(game, refs, 0.6)


static func interact(game, use := false) -> String:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return ""
	if not game.level_root.has_meta(META_KEY):
		return ""
	var st: Dictionary = game._state()
	if not bool(st.get("press_done", false)):
		return ""
	var refs: Dictionary = game.level_root.get_meta(META_KEY)
	var p: Vector3 = game.player.global_position
	var stage := int(st.get("proof_stage", 0))
	# One sheet at a time: a second press must not call it back to the start.
	if stage == 0 and float(refs.sheet_t) < 0.0 and _flat_dist(p, PRESS_POS) < RUN_DIST:
		if use:
			_start_run(game, refs)
		return "[ E ] RUN A BLANK IMPRESSION"
	if stage == 1 and _flat_dist(p, DIVERTER_POS) < DIVERT_DIST:
		if use:
			_reroute(game, st, refs)
		return "[ E ] REROUTE THE NEXT PRINT"
	return ""


# =============================================================================
# Build
# =============================================================================

static func _build_press(game, root: Node3D, m: Dictionary, refs: Dictionary) -> void:
	var p := PRESS_POS
	L.box(root, "proof_press_base", p + Vector3(0.0, 0.45, 0.0), Vector3(1.7, 0.9, 1.2), m.iron)
	L.box(root, "proof_press_bed", p + Vector3(0.0, 0.96, 0.0), Vector3(1.9, 0.12, 1.4), m.brass, false)
	for x: float in [-0.78, 0.78]:
		L.box(root, "proof_press_cheek", p + Vector3(x, 1.75, 0.0), Vector3(0.18, 1.6, 0.5), m.iron, false)
	L.box(root, "proof_press_crown", p + Vector3(0.0, 2.55, 0.0), Vector3(1.9, 0.3, 0.8), m.brass, false)
	L.cylinder(root, "proof_press_screw", p + Vector3(0.0, 2.0, 0.0), 0.09, 0.9, m.brass, false, 10)
	L.box(root, "proof_press_platen", p + Vector3(0.0, 1.5, 0.0), Vector3(1.3, 0.14, 1.0), m.iron, false)
	# A blank waits on the bed, pale enough to find across the hall.
	game._light(p + Vector3(1.3, 2.3, 0.4), NAME_BLUE, 1.6, 5.5)
	L.box(root, "proof_blank", p + Vector3(0.0, 1.05, 0.0), Vector3(0.9, 0.03, 0.9), refs.cold, false)


static func _build_rail(game, root: Node3D, m: Dictionary, refs: Dictionary) -> void:
	var mid_z := (RAIL_START.z + RAIL_END.z) * 0.5
	var length := absf(RAIL_END.z - RAIL_START.z)
	for x: float in [-0.3, 0.3]:
		L.box(root, "proof_rail", Vector3(RAIL_START.x + x, RAIL_START.y - 0.07, mid_z), Vector3(0.06, 0.07, length), m.brass, false)
	for i in 4:
		var z := lerpf(RAIL_START.z - 1.6, RAIL_END.z, float(i) / 3.0)
		L.cylinder(root, "proof_rail_leg", Vector3(RAIL_START.x - 0.42, 1.28, z), 0.05, 2.56, m.iron, false, 6)
	var sheet_mat: StandardMaterial3D = game._material(VOID_WHITE, true)
	var sheet := L.box(root, "proof_sheet", RAIL_START, Vector3(0.9, 0.03, 1.4), sheet_mat, false)
	sheet.visible = false
	refs["sheet"] = sheet


static func _build_diverter(root: Node3D, m: Dictionary, refs: Dictionary) -> void:
	var d := DIVERTER_POS
	L.box(root, "diverter_pedestal", d + Vector3(0.0, 0.45, 0.0), Vector3(0.7, 0.9, 0.7), m.iron)
	L.cylinder(root, "diverter_post", d + Vector3(0.0, 1.0, 0.0), 0.06, 0.6, m.iron, false, 8)
	var pivot := Node3D.new()
	pivot.name = "diverter_pivot"
	pivot.position = d + Vector3(0.0, 1.3, 0.0)
	root.add_child(pivot)
	refs["diverter_pivot"] = pivot
	L.box(pivot, "diverter_arm", Vector3(0.0, 0.0, 0.55), Vector3(0.16, 0.12, 1.1), m.brass, false)
	L.cone(pivot, "diverter_tip", Vector3(0.0, 0.0, 1.15), 0.18, 0.02, 0.3, m.brass, 4).rotation.x = PI * 0.5
	# Lit only while a berth is dark: the way to put it right.
	refs["pilot"] = L.cylinder(root, "diverter_pilot", d + Vector3(0.0, 1.55, 0.0), 0.15, 0.22, refs.cold, false, 10)
	_type_rack(root, m, refs, TYPE_USED_POS, true)
	_type_rack(root, m, refs, TYPE_FREE_POS, false)


static func _type_rack(root: Node3D, m: Dictionary, refs: Dictionary, pos: Vector3, live: bool) -> void:
	if live:
		var frame := L.box(root, "type_rack_frame", pos + Vector3(0.0, 0.7, 0.0), Vector3(1.1, 1.4, 0.4), m.iron)
		for i in 9:
			var at := Vector3(-0.32 + float(i % 3) * 0.32, -0.32 + floorf(i / 3.0) * 0.36, 0.0)
			L.box(frame, "type_sort", at, Vector3(0.2, 0.22, 0.5), refs.cold, false)
		return
	# Nobody's names: a low open case, so the lever shows over it from the hall.
	var case := L.box(root, "type_case_unused", pos + Vector3(0.0, 0.28, 0.0), Vector3(0.7, 0.56, 1.2), m.timber)
	for i in 12:
		var at := Vector3(-0.2 + float(i % 3) * 0.2, 0.31, -0.42 + floorf(i / 3.0) * 0.28)
		L.box(case, "type_sort_unused", at, Vector3(0.13, 0.1, 0.18), m.basalt, false)


static func _build_berths(game, root: Node3D, m: Dictionary, refs: Dictionary) -> void:
	for i in BERTH_ZS.size():
		var pos := Vector3(BERTH_X, 0.0, float(BERTH_ZS[i]))
		var occupied := i == OCCUPIED
		L.box(root, "berth_back", pos + Vector3(-0.15, 1.05, 0.0), Vector3(0.12, 2.1, 2.5), m.timber)
		L.box(root, "berth_bunk", pos + Vector3(0.5, 0.3, 0.0), Vector3(1.2, 0.6, 2.3), m.timber)
		L.box(root, "berth_roof", pos + Vector3(0.45, 2.14, 0.0), Vector3(1.4, 0.1, 2.6), m.iron, false)
		for z: float in [-1.22, 1.22]:
			L.box(root, "berth_end", pos + Vector3(0.45, 1.05, z), Vector3(1.3, 2.1, 0.1), m.iron, false)
		if occupied:
			_build_occupied(game, root, m, refs, pos)
		else:
			# Stripped: a bare mattress and nobody to need the lamp.
			L.box(root, "berth_mattress", pos + Vector3(0.5, 0.66, 0.0), Vector3(1.0, 0.12, 2.1), m.basalt, false)
		# The lamp hangs clear of the roof so all three read from the press.
		var lamp_pos := pos + Vector3(1.35, 2.3, 0.0)
		L.box(root, "berth_lamp_arm", pos + Vector3(1.05, 2.5, 0.0), Vector3(0.7, 0.05, 0.05), m.iron, false)
		var glow := L.cylinder(root, "berth_lamp_coal", lamp_pos, 0.17, 0.34, refs.cold, false, 10)
		L.cone(root, "berth_lamp_hood", lamp_pos + Vector3.UP * 0.22, 0.27, 0.06, 0.16, m.brass, 10)
		var light: OmniLight3D = game._light(lamp_pos + Vector3(0.3, -0.2, 0.0), NAME_BLUE, LAMP_ENERGY if occupied else LAMP_ENERGY * 0.45, LAMP_REACH)
		if occupied:
			refs["lamp"] = light
			refs["lamp_glow"] = glow


## Somebody lives behind this shutter: boots by the step, a mug, a scarf on a nail.
static func _build_occupied(game, root: Node3D, m: Dictionary, refs: Dictionary, pos: Vector3) -> void:
	var shutter := Node3D.new()
	shutter.name = "berth_shutter"
	shutter.position = pos + Vector3(1.12, 1.3, 0.0)
	root.add_child(shutter)
	for i in 6:
		L.box(shutter, "slat", Vector3(0.0, -0.6 + float(i) * 0.24, 0.0), Vector3(0.06, 0.17, 2.3), m.timber, false).rotation.z = -0.35
	L.box(shutter, "latch", Vector3(0.07, -0.05, 0.85), Vector3(0.08, 0.3, 0.12), m.brass, false)
	refs["shutter"] = shutter
	refs["shutter_x"] = shutter.position.x
	Cloth.hang(root, "berth_scarf", pos + Vector3(1.12, 1.35, 1.24), Vector2(0.26, 1.06), SCARF, {"torn": .04, "wind": .012, "band": Color("4a2a16"), "bands": 3}).rotation.y = -PI * 0.5
	for z: float in [-0.55, -0.3]:
		SmallThings.shoe(root, "berth_boot", pos + Vector3(1.37, 0.0, z), Vector3(0.15, 0.13, 0.36), Color("3b2a20"), 0.26).rotation.y = -PI * 0.5 + z * 0.2
	L.cylinder(root, "berth_mug", pos + Vector3(1.36, 0.1, 0.4), 0.08, 0.18, m.brass, false, 10)


# =============================================================================
# Runtime
# =============================================================================

static func _start_run(game, refs: Dictionary) -> void:
	refs.sheet_t = 0.0
	var sheet: Node3D = refs.get("sheet")
	if is_instance_valid(sheet):
		sheet.position = RAIL_START
		sheet.visible = true
	game._sound_at("gear_grind", PRESS_POS + Vector3.UP * 0.5, 0.7)


static func _arrive(game, st: Dictionary, refs: Dictionary) -> void:
	refs.sheet_t = -1.0
	var sheet: Node3D = refs.get("sheet")
	if is_instance_valid(sheet):
		sheet.visible = false
	if int(st.get("proof_stage", 0)) >= 1:
		return
	st["proof_stage"] = 1
	refs.stage = 1
	_sync_lamp(refs, 1)
	_knock(game, refs, 0.7)


static func _knock(game, refs: Dictionary, pitch: float) -> void:
	refs.rap = RAP_TIME
	game._sound_at("maul", _occupied_berth_pos() + Vector3(0.8, 1.0, 0.0), pitch)


static func _reroute(game, st: Dictionary, refs: Dictionary) -> void:
	st["proof_stage"] = 2
	refs.stage = 2
	_sync_diverter(refs, 2)
	_sync_lamp(refs, 2)
	game._sound_at("lever", DIVERTER_POS + Vector3.UP * 1.2, 0.8)
	game._sound_at("resonance_wave", _occupied_berth_pos() + Vector3(0.0, 1.4, 0.0), 0.9)


static func _sync_lamp(refs: Dictionary, stage: int) -> void:
	var lamp: OmniLight3D = refs.get("lamp")
	if is_instance_valid(lamp):
		lamp.light_energy = 0.0 if stage == 1 else LAMP_ENERGY
	var glow: Node3D = refs.get("lamp_glow")
	if is_instance_valid(glow):
		glow.visible = stage != 1
	var pilot: Node3D = refs.get("pilot")
	if is_instance_valid(pilot):
		pilot.visible = stage == 1


static func _sync_diverter(refs: Dictionary, stage: int) -> void:
	var pivot: Node3D = refs.get("diverter_pivot")
	if is_instance_valid(pivot):
		pivot.rotation.y = PI * 0.5 if stage >= 2 else PI


# =============================================================================
# Helpers
# =============================================================================

static func _occupied_berth_pos() -> Vector3:
	return Vector3(BERTH_X, 0.0, float(BERTH_ZS[OCCUPIED]))


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _smooth(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)
