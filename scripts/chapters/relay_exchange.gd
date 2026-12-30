extends RefCounted

## CHAPTER VII — THE LONG RELAY (MAIN TRAVERSAL DISTRICT: THE RELAY EXCHANGE)
## Footprint: x = -26..24, z = -44..2, floor y = 0.
## Open boundaries (parent supplies gates outside both):
##   · South entrance: z = 2, x = -4..4, y = 0 (player arrives with st.shift_done = true)
##   · East exit:      x = 24, z = -26..-18, y = 0 (opens once st.exchange_done = true)
##
## Dark fantasy pneumatic voice-tube infrastructure after catastrophic pressure reversal.
## A deep central Blowback Pit (y = -2.8) with safe recovery stairs separates the South
## Intake Concourse and West Pump Bay from the East Dispatch Vestibule and North Manifold
## Gallery (y = 6.2).
##
## Two systemic physical solutions calm the blowback and engage traversal machinery:
##   1. Counterweight Clutch ("ballast"): climb to the West Valve Mezzanine (y = 3.2) and
##      load a Brass Ballast Canister onto the Counterweight Pan via Grasp [G], pushing,
##      or Repulse [Q]. Releases the overhead Moving Freight Carrier (x = -9.85 <-> 9.85,
##      y = 3.2) and the West Vertical Piston Lift (y = 3.2 <-> 6.2).
##   2. Flash-Freeze Seal ("frost"): shoot the hissing Ruptured Steam Condenser beside the
##      South Catch Grate with Frost [RMB]. Encases the burst seam in ice, silences the
##      blowback jet, aligns the three Central Pneumatic Pistons into a smooth ascending
##      lift (y = 0 -> 1.6 -> 3.2), and frees both the Freight Carrier and West Piston Lift.
##
## Reach the North Manifold Gallery (y = 6.2) via the West Piston Lift or East Service
## Stair and throw the Master Pressure Diverter to redirect the Long Relay (st.exchange_done
## = true). A small reactive ambush springs on the East Dispatch deck (weakened by the
## diverter's purge vent if triggered from above). Unbar the South-East Service Bulkhead
## from the East Dispatch side to open a flat y = 0 looping shortcut back to the South
## Entrance. Backtracking is always possible at every stage.
##
## Persistent state lives in `st` (plain values only). Node references live in root
## metadata under META_KEY and never reference root, game, or st.

const L = preload("res://scripts/level_builder.gd")
const Pressure = preload("res://scripts/chapters/relay_pressure.gd")

const META_KEY := "relay_exchange"

# Footprint & boundary landmarks
const X_MIN := -26.0
const X_MAX := 24.0
const Z_MIN := -44.0
const Z_MAX := 2.0

const SUMP_Y := -2.8
const FLOOR_Y := 0.0
const MID_Y := 3.2
const HIGH_Y := 6.2
const ROOF_Y := 13.5

const SOUTH_ENTRANCE := Vector3(0.0, 0.0, 2.0)
const EAST_EXIT := Vector3(24.0, 0.0, -22.0)

# Puzzle & interaction landmarks
const LEDGER_POS := Vector3(-5.8, 0.0, -2.6)
const CONDENSER_POS := Vector3(-4.8, 1.45, -13.6)
const PAN_POS := Vector3(-16.5, MID_Y, -19.5)
const BALLAST_WEST_START := Vector3(-19.5, MID_Y + 0.65, -24.5)
const BALLAST_SOUTH_START := Vector3(-13.5, 0.65, -4.5)
const RECALL_POS := Vector3(-19.6, MID_Y, -19.5)
const DIVERTER_POS := Vector3(0.0, HIGH_Y, -39.5)
const SHORTCUT_GATE_POS := Vector3(20.5, 0.0, -12.5)
const SHORTCUT_LEVER_POS := Vector3(17.6, 0.0, -13.6)
const TUBE_EAST_POS := Vector3(18.6, 0.0, -26.2)

# Moving machinery constants
const CARRIER_Z := -22.0
const CARRIER_X_MIN := -9.85
const CARRIER_X_MAX := 9.85
const CARRIER_DECK_H := 0.44
const CARRIER_PERIOD := 10.0

const WEST_LIFT_POS := Vector3(-15.5, MID_Y, -33.6)
const WEST_LIFT_PERIOD := 8.4

const PISTON_X := [1.5, 5.8, 9.9]
const PISTON_Z := [-16.8, -17.8, -17.8]
const PISTON_LO := [0.0, 1.6, 2.2]
const PISTON_HI := [1.6, 3.2, 3.2]
const PISTON_PERIOD := 7.2

# Ambush definitions (small reactive squad on East Dispatch)
const AMBUSH_SPAWNS := [
	{"id": "exchange_amb_shr_0", "kind": "shrieker", "armored": false, "pos": Vector3(19.2, 0.05, -19.0)},
	{"id": "exchange_amb_shr_1", "kind": "shrieker", "armored": false, "pos": Vector3(16.2, 0.05, -24.5)},
	{"id": "exchange_amb_aco_0", "kind": "acolyte", "armored": false, "pos": Vector3(16.5, MID_Y + 0.05, -31.0)},
	{"id": "exchange_amb_exe_0", "kind": "executioner", "armored": true, "pos": Vector3(21.2, 0.05, -23.5)},
]

# Palette
const PRESSURE_RED := Color("ff5c2c")
const AMBER_BRASS := Color("ffbe68")
const FLOW_TEAL := Color("5be8dc")
const FROST_BLUE := Color("88e9f5")
const VOICE_GOLD := Color("ffe09e")


# =============================================================================
# Public Contract
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	for key: String in ["dead", "taken", "broken"]:
		if not st.get(key) is Array:
			st[key] = []
	if not root.has_meta("chapter_id") and not str(game.get("chapter_id")).is_empty():
		root.set_meta("chapter_id", str(game.get("chapter_id")))

	var done := bool(st.get("exchange_done", false))
	var frozen := bool(st.get("exchange_frozen", false))
	var stabilized := bool(st.get("exchange_stabilized", false)) or frozen or done
	if stabilized and not bool(st.get("exchange_stabilized", false)):
		st["exchange_stabilized"] = true
	var shortcut_open := bool(st.get("exchange_shortcut", false))
	var ambush_triggered := bool(st.get("exchange_ambush", false))
	var m: Dictionary = game.mats

	var refs := {
		"time": 0.0,
		"entered": false,
		"carrier_t": 0.0,
		"west_lift_t": 0.0,
		"piston_t": 0.0,
		"pan_hold": 0.0,
		"jet_push_cd": 0.0,
		"jet_msg_cd": 0.0,
		"shortcut_t": 1.0 if shortcut_open else 0.0,
		"shortcut_opening": false,
		"diverter_t": 1.0 if done else 0.0,
		"diverter_turning": false,
		"purge_t": -1.0,
		"ballast": [],
		"pistons": [],
		"piston_lamps": [],
		"gears": [],
		"needles": [],
		"conduits": [],
		"pressure_lights": [],
		"speaking_tubes": [],
		"north_jets": [],
	}
	root.set_meta(META_KEY, refs)

	_build_shell_and_floors(game, root, m, refs, shortcut_open)
	_build_vertical_structures(game, root, m, refs)
	_build_pneumatic_infrastructure(game, root, m, refs, done)
	_build_moving_machinery(game, root, m, refs, stabilized, frozen)
	_build_puzzle_rig(game, root, m, refs, st, stabilized, frozen, done)
	_build_supplies_and_details(game, root, m, refs, st, done)

	if frozen:
		_apply_frozen_visual(refs, m)
	if stabilized:
		_apply_stabilized_visual(refs, m)
	if done:
		_apply_done_visual(refs, m)
	Pressure.build(game, root, st, refs)
	if ambush_triggered:
		_spawn_ambush(game, st)


static func step(game, st: Dictionary, delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return
	if not game.level_root.has_meta(META_KEY) or not is_instance_valid(game.player):
		return
	if _ui_paused(game):
		return

	var refs: Dictionary = game.level_root.get_meta(META_KEY)
	var dt := clampf(delta, 0.0, 0.1)
	refs.time = float(refs.time) + dt
	refs.jet_push_cd = maxf(0.0, float(refs.jet_push_cd) - dt)
	refs.jet_msg_cd = maxf(0.0, float(refs.get("jet_msg_cd", 0.0)) - dt)

	_step_ambient_machinery(refs, st, dt)
	_step_shortcut_gate(refs, dt)
	_step_diverter_anim(refs, dt)
	_step_moving_platforms(refs, st, dt)
	Pressure.step(game, st, refs, dt)

	if int(game.hp) <= 0:
		return

	_step_entry_beat(game, st, refs)
	_step_frost_detection(game, st, refs)
	_step_ballast_pan(game, st, refs, dt)
	_step_blowback_hazards(game, st, refs, dt)
	_step_reactive_ambush(game, st, refs)


static func interact(game, use := false) -> String:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return ""
	if not game.level_root.has_meta(META_KEY) or not is_instance_valid(game.player):
		return ""
	var p: Vector3 = game.player.global_position
	if p.x < X_MIN - 0.8 or p.x > X_MAX + 0.8 or p.z < Z_MIN - 0.8 or p.z > Z_MAX + 0.8:
		return ""

	var st: Dictionary = game._state()
	var refs: Dictionary = game.level_root.get_meta(META_KEY)
	var stabilized := bool(st.get("exchange_stabilized", false))
	var done := bool(st.get("exchange_done", false))
	var shortcut_open := bool(st.get("exchange_shortcut", false))

	# 1. Master Pressure Diverter (North Manifold Gallery, y = 6.2)
	if p.distance_to(DIVERTER_POS) < 2.8:
		if not done:
			if use:
				_redirect_pressure(game, st, refs)
			return "[ E ] REDIRECT PRESSURE DIVERTER"
		if use:
			game._sound_at("gear_grind", DIVERTER_POS, 1.05)
			game._message("PRESSURE ROUTED EAST  •  LINE IV STEADY", 2.8)
		return "[ E ] INSPECT PRESSURE DIVERTER"

	# 2. East Service Shortcut Lever (North / East Dispatch side of partition)
	if not shortcut_open:
		if p.z < -12.5 and p.distance_to(SHORTCUT_LEVER_POS) < 2.5:
			if use:
				_open_shortcut(game, st, refs)
			return "[ E ] UNBAR SOUTH-EAST SHORTCUT"
		if p.z >= -12.5 and p.distance_to(SHORTCUT_GATE_POS) < 2.9:
			if use:
				game._sound_at("lever", SHORTCUT_GATE_POS, 0.65)
				game._message("BARRED FROM THE EAST DISPATCH SIDE", 2.4)
			return "SERVICE BULKHEAD  •  BARRED FROM EAST"

	# 3. Ballast Canister Recall Lever (West Mezzanine, before stabilized)
	if not stabilized and p.distance_to(RECALL_POS) < 2.4:
		if use:
			_recall_ballast(game, refs)
		return "[ E ] RECALL BALLAST CANISTER"

	# 4. South Intake Dispatch Log
	if p.distance_to(LEDGER_POS) < 2.5:
		if use:
			var body := (
				"EXCHANGE DISPATCH LOG — LINE IV BLOWBACK REPORT: "
				+ "When the warrant voided, the main trunk reversed at twelve atmospheres. "
				+ "The overhead freight carrier stalled at the west dock and the sump condenser split its seam. "
				+ "Two ways across to the North Manifold: haul a brass ballast canister onto the West Mezzanine "
				+ "counterweight pan [G] to clutch the freight rails and west lift, or chill the ruptured sump condenser "
				+ "with Frost [RMB] to freeze the leak and align the central pistons. "
				+ "Throw the high North Diverter to redirect pressure east and unbar the south-east service bulkhead from inside."
			)
			game._story_event("relay_exchange_ledger", "THE EXCHANGE DISPATCH LOG", body)
			game._message("DISPATCH LOG\nWeight the West Pan [G] or freeze the Condenser [RMB]. See [J].", 4.6)
			game._sound_at("key_turn", LEDGER_POS, 1.0)
		return "[ E ] READ DISPATCH LOG"

	# 5. East Dispatch Speaking-Tube Receiver
	if p.distance_to(TUBE_EAST_POS) < 2.6:
		if use:
			if done:
				game._sound_at("vo_chime_echo", TUBE_EAST_POS, 1.05)
				game._story_event(
					"relay_exchange_voice",
					"THE OPEN LINE",
					"With the back-pressure reversed, the copper horn stopped screaming. Down the east trunk a clerk's voice came through clear: 'Line four holds. Carry the ledger past the gate—half the lower wards are still waiting on an answer.'"
				)
				game.narrative.say(
					"RELAY CLERK",
					"Line four holds. Pressure is east-bound again. Carry it through the gate.",
					4.2,
					VOICE_GOLD
				)
			else:
				game._sound_at("quench_hiss", TUBE_EAST_POS, 0.8)
				game._message("ONLY BACKWARD STATIC  •  THROW THE NORTH DIVERTER FIRST", 3.0)
		return "[ E ] LISTEN AT VOICE-TUBE"

	# 6. Proximity puzzle prompts (non-blocking guidance)
	if not stabilized:
		if p.distance_to(PAN_POS) < 2.6:
			return "COUNTERWEIGHT PAN  •  PLACE BALLAST CANISTER [G]"
		if p.distance_to(CONDENSER_POS) < 3.6:
			return "RUPTURED CONDENSER  •  FREEZE [RMB] OR WEIGHT WEST PAN [G]"

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if not bool(st.get("shift_done", false)):
		return {"text": "OPEN THE SOUTH SHIFT FIRST", "target": SOUTH_ENTRANCE + Vector3(0.0, 0.5, -2.0)}
	if bool(st.get("exchange_done", false)):
		return {"text": "PROCEED EAST  •  DISPATCH EXIT", "target": EAST_EXIT + Vector3(-1.0, 0.5, 0.0)}
	if not bool(st.get("exchange_stabilized", false)):
		return {"text": "WEIGHT WEST PAN OR FREEZE CONDENSER", "target": CONDENSER_POS}
	return {"text": "THROW THE NORTH PRESSURE DIVERTER", "target": DIVERTER_POS + Vector3.UP * 0.8}


## Optional direct Frost hook if a caller forwards frost hits explicitly.
static func freeze_at(game, hit_pos: Vector3) -> bool:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return false
	if not game.level_root.has_meta(META_KEY):
		return false
	var st: Dictionary = game._state()
	if bool(st.get("exchange_frozen", false)):
		return false
	if hit_pos.distance_to(CONDENSER_POS) <= 2.4:
		var refs: Dictionary = game.level_root.get_meta(META_KEY)
		_freeze_condenser(game, st, refs)
		return true
	return false


# =============================================================================
# Architecture: Perimeter Shell, Floor Slabs, Blowback Sump & Service Shortcut
# =============================================================================

static func _build_shell_and_floors(game, root: Node3D, m: Dictionary, refs: Dictionary, shortcut_open: bool) -> void:
	# 1. Ground Floor Slabs (y = 0.0)
	# South Intake Concourse + South-East Service Bay (x = -26..24, z = -10..2)
	L.slab(root, "exchange_south_floor", Rect2(X_MIN, -10.0, 50.0, 12.0), FLOOR_Y, m.floor, 0.9)
	# West Pump Bay Floor (x = -26..-12, z = -44..-10)
	L.slab(root, "exchange_west_floor", Rect2(X_MIN, Z_MIN, 14.0, 34.0), FLOOR_Y, m.stone, 0.9)
	# East Dispatch Floor + South-East Corridor (x = 12..24, z = -44..-10)
	L.slab(root, "exchange_east_floor", Rect2(12.0, Z_MIN, 12.0, 34.0), FLOOR_Y, m.floor, 0.9)

	# 2. Central Blowback Sump Pit (x = -12..12, z = -44..-10, floor y = -2.8)
	L.slab(root, "exchange_sump_floor", Rect2(-12.2, Z_MIN, 24.4, 34.2), SUMP_Y, m.basalt, 0.9)
	# Sump decorative drainage grates & glowing steam floor ribs
	for gz: float in [-36.0, -28.0, -20.0]:
		L.iron_grate_floor(root, Vector3(0.0, SUMP_Y + 0.02, gz), Vector2(18.0, 3.2), m.iron)
	# Pit retaining walls (y = -2.8..0.0) — offset only the drawn mesh child 1.5 cm inward
	# and 1.2 cm down so neither the face nor the top z-fights with the floor slabs while collision stays exact.
	var pw_w := L.box(root, "pit_wall_west", Vector3(-12.15, SUMP_Y * 0.5, -27.0), Vector3(0.3, -SUMP_Y, 34.0), m.dark)
	(pw_w.get_child(0) as Node3D).position += Vector3(0.015, -0.012, 0)
	var pw_e := L.box(root, "pit_wall_east", Vector3(12.15, SUMP_Y * 0.5, -27.0), Vector3(0.3, -SUMP_Y, 34.0), m.dark)
	(pw_e.get_child(0) as Node3D).position += Vector3(-0.015, -0.012, 0)
	# South pit retaining wall (split around the Sump Recovery Stair cutout at x = -11.0..-8.0)
	var pw_se := L.box(root, "pit_wall_south_e", Vector3(2.0, SUMP_Y * 0.5, -9.85), Vector3(20.0, -SUMP_Y, 0.3), m.dark)
	(pw_se.get_child(0) as Node3D).position += Vector3(0, -0.012, -0.015)
	var pw_sw := L.box(root, "pit_wall_south_w", Vector3(-11.5, SUMP_Y * 0.5, -9.85), Vector3(1.0, -SUMP_Y, 0.3), m.dark)
	(pw_sw.get_child(0) as Node3D).position += Vector3(0, -0.012, -0.015)

	# Forgiving Sump Recovery Staircase (smooth 21.3 deg slope climbing out of the pit to South Intake y=0)
	L.staircase(
		root, "sump_recovery_stair",
		Vector3(-9.5, SUMP_Y, -17.2), Vector3(-9.5, FLOOR_Y, -10.0),
		2.6, m.stone, m.brass
	)
	_sign(root, Vector3(-9.5, SUMP_Y + 2.3, -17.0), 0.0, "RECOVERY STAIR", FLOW_TEAL, m.iron)
	game._light(Vector3(-9.5, SUMP_Y + 1.8, -16.0), FLOW_TEAL, 2.2, 8.0)

	# Forgiving Catch Grate Platforms (y = 0.0) directly under elevated machinery
	# West Catch Grate along west pit edge (catches slips off Freight Carrier / West Mezzanine)
	L.slab(root, "catch_grate_west", Rect2(-12.0, -34.0, 3.2, 16.0), FLOOR_Y, m.iron, 0.35)
	L.box(root, "catch_west_trim", Vector3(-8.85, 0.08, -26.0), Vector3(0.14, 0.16, 16.0), m.brass, false)
	# South-Central Catch Grate & Piston Approach (x = -5.5..5.5, z = -14.5..-10.0)
	L.slab(root, "catch_grate_south", Rect2(-5.5, -14.5, 11.0, 4.5), FLOOR_Y, m.iron, 0.35)
	L.box(root, "catch_south_trim", Vector3(0.0, 0.08, -14.45), Vector3(11.0, 0.14, 0.14), m.brass, false)
	# Guardrail along South Pit rim east of the approach (x = 5.5..12.0)
	L.box(root, "south_rim_rail", Vector3(8.75, 0.55, -10.15), Vector3(6.5, 1.1, 0.18), m.iron)
	L.box(root, "south_rim_cap", Vector3(8.75, 1.12, -10.15), Vector3(6.5, 0.08, 0.24), m.brass, false)
	# Low curb on East Dispatch pit edge (keeps footing legible)
	L.box(root, "east_rim_rail_s", Vector3(12.15, 0.55, -14.2), Vector3(0.18, 1.1, 3.2), m.iron)
	L.box(root, "east_rim_rail_n", Vector3(12.15, 0.55, -31.0), Vector3(0.18, 1.1, 14.0), m.iron)

	# 3. Perimeter Walls (inner faces inside footprint; open South z=2 x±4 and East x=24 z=-26..-18)
	var wall_h := ROOF_Y
	var wall_y := wall_h * 0.5
	# South Wall (z = 1.65, thick 0.7 -> z = 1.3..2.0; opening x = -4.2..4.2 clear!)
	L.box(root, "wall_south_w", Vector3(-15.1, wall_y, 1.65), Vector3(21.8, wall_h, 0.7), m.dark)
	L.box(root, "wall_south_e", Vector3(14.1, wall_y, 1.65), Vector3(19.8, wall_h, 0.7), m.dark)
	L.box(root, "wall_south_hdr", Vector3(0.0, 9.15, 1.65), Vector3(8.8, 8.7, 0.7), m.dark)
	L.archway(root, "south_entrance_arch", Vector3(0.0, 0.0, 1.45), 9.4, 4.8, 0.9, m.stone, m.brass, 0.0)
	_sign(root, Vector3(0.0, 4.55, 0.85), 0.0, "THE RELAY EXCHANGE", AMBER_BRASS, m.iron)

	# North Wall (z = -43.65, thick 0.7 -> z = -44.0..-43.3)
	L.box(root, "wall_north", Vector3(-1.0, (ROOF_Y - SUMP_Y) * 0.5 + SUMP_Y, -43.65), Vector3(50.0, ROOF_Y - SUMP_Y, 0.7), m.dark)

	# West Wall (x = -25.65, thick 0.7 -> x = -26.0..-25.3)
	L.box(root, "wall_west", Vector3(-25.65, wall_y, -21.0), Vector3(0.7, wall_h, 46.0), m.dark)

	# East Wall (x = 23.65, thick 0.7 -> x = 23.3..24.0; opening z = -26.2..-17.8 clear!)
	L.box(root, "wall_east_n", Vector3(23.65, wall_y, -35.1), Vector3(0.7, wall_h, 17.8), m.dark)
	L.box(root, "wall_east_s", Vector3(23.65, wall_y, -7.9), Vector3(0.7, wall_h, 19.8), m.dark)
	L.box(root, "wall_east_hdr", Vector3(23.65, 9.15, -22.0), Vector3(0.7, 8.7, 8.8), m.dark)
	L.archway(root, "east_exit_arch", Vector3(23.45, 0.0, -22.0), 9.4, 4.8, 0.9, m.stone, m.brass, PI * 0.5)
	_sign(root, Vector3(22.85, 4.55, -22.0), -PI * 0.5, "EAST DISPATCH  •  LINE IV", FLOW_TEAL, m.iron)

	# Vaulted Roof & Gothic Stone Ribs
	L.box(root, "exchange_roof", Vector3(-1.0, ROOF_Y + 0.4, -21.0), Vector3(50.2, 0.8, 46.2), m.basalt)
	for rz: float in [-4.0, -12.0, -20.0, -28.0, -36.0]:
		L.vaulted_rib(root, Vector3(-1.0, 9.2, rz), 47.0, 4.2, m.stone, m.brass)

	# 4. South-East Service Partition Wall & Looping Shortcut Bulkhead (z = -12.5, x = 12..23.3)
	L.box(root, "shortcut_wall_w", Vector3(15.25, wall_y, -12.5), Vector3(6.5, wall_h, 0.7), m.stone)
	L.box(root, "shortcut_wall_e", Vector3(22.9, wall_y, -12.5), Vector3(0.8, wall_h, 0.7), m.stone)
	L.box(root, "shortcut_wall_hdr", Vector3(20.5, 8.55, -12.5), Vector3(4.2, 9.9, 0.7), m.stone)
	L.archway(root, "shortcut_arch", Vector3(20.5, 0.0, -12.5), 4.7, 3.6, 0.85, m.dark, m.brass, 0.0)
	_sign(root, Vector3(20.5, 3.95, -11.74), 0.0, "SERVICE BULKHEAD", AMBER_BRASS, m.iron)
	_sign(root, Vector3(20.5, 3.95, -13.26), PI, "SOUTH INTAKE SHORTCUT", FLOW_TEAL, m.iron)

	var gate := L.box(
		root, "shortcut_bulkhead",
		Vector3(20.5, 5.4 if shortcut_open else 1.8, -12.5),
		Vector3(4.1, 3.6, 0.36),
		m.iron
	) as StaticBody3D
	gate.collision_layer = 0 if shortcut_open else L.LAYER_WORLD
	for bx: float in [-1.5, -0.75, 0.0, 0.75, 1.5]:
		L.box(gate, "gate_rib", Vector3(bx, 0.0, 0.0), Vector3(0.11, 3.55, 0.48), m.brass, false)
	L.box(gate, "gate_bar", Vector3(0.0, 0.25, 0.0), Vector3(4.0, 0.22, 0.46), m.copper, false)
	gate.set_meta("interact_hint", "SERVICE BULKHEAD  •  BARRED FROM EAST DISPATCH")
	refs["shortcut_gate"] = gate

	var s_lever := L.lever(root, "shortcut_lever", SHORTCUT_LEVER_POS, m.iron, m.brass, "UNBAR SOUTH-EAST SHORTCUT [E]")
	s_lever.rotation.y = PI
	var s_arm: Node3D = s_lever.get_meta("lever_arm")
	if shortcut_open:
		s_arm.rotation.x = -0.72
	refs["shortcut_arm"] = s_arm


# =============================================================================
# Vertical Structures: West Mezzanine, North Manifold Gallery, East Decks & Stairs
# =============================================================================

static func _build_vertical_structures(game, root: Node3D, m: Dictionary, refs: Dictionary) -> void:
	# 1. West Service Staircase (y = 0.0 -> 3.2, smooth 26.9 deg slope)
	L.staircase(
		root, "west_service_stair",
		Vector3(-22.8, FLOOR_Y, -10.5), Vector3(-22.8, MID_Y, -16.8),
		2.6, m.stone, m.brass
	)
	_sign(root, Vector3(-22.8, 2.4, -10.6), 0.0, "WEST VALVE MEZZANINE", AMBER_BRASS, m.iron)

	# 2. West Valve Mezzanine (y = 3.2, x = -25.3..-12.0, z = -31.7..-16.8)
	L.slab(root, "west_mezzanine", Rect2(-25.3, -31.7, 13.3, 14.9), MID_Y, m.stone, 0.45)
	# Support piers beneath mezzanine (keep West Pump Alcove open & navigable at y = 0)
	for pz: float in [-18.5, -25.0, -30.5]:
		L.cylinder(root, "west_pier", Vector3(-13.2, MID_Y * 0.5 - 0.1, pz), 0.38, MID_Y - 0.2, m.iron, true, 10)
	# Mezzanine guardrails (leaving openings for Stair, Freight Carrier Dock z=-24.2..-19.8, and West Piston Lift x=-17.4..-13.6)
	L.box(root, "west_rail_e_s", Vector3(-12.15, MID_Y + 0.55, -18.3), Vector3(0.18, 1.1, 3.0), m.iron)
	L.box(root, "west_rail_e_n", Vector3(-12.15, MID_Y + 0.55, -28.0), Vector3(0.18, 1.1, 7.4), m.iron)
	L.box(root, "west_rail_n_w", Vector3(-21.35, MID_Y + 0.55, -31.85), Vector3(7.9, 1.1, 0.18), m.iron)
	L.box(root, "west_rail_n_e", Vector3(-12.8, MID_Y + 0.55, -31.85), Vector3(1.6, 1.1, 0.18), m.iron)
	L.box(root, "west_rail_s", Vector3(-16.6, MID_Y + 0.55, -16.95), Vector3(9.2, 1.1, 0.18), m.iron)

	# 3. North Manifold Gallery (y = 6.2, x = -18.0..21.5, z = -43.3..-35.5)
	L.slab(root, "north_manifold_gallery", Rect2(-18.0, -43.3, 39.5, 7.8), HIGH_Y, m.iron, 0.5)
	# Massive stone-and-iron support columns anchoring North Gallery down into the pit/floors
	for cx: float in [-17.2, -10.5, 0.0, 10.5, 17.2]:
		var base_y := SUMP_Y if absf(cx) < 11.5 else FLOOR_Y
		var h := (HIGH_Y - 0.45) - base_y
		L.cylinder(root, "north_col", Vector3(cx, base_y + h * 0.5, -36.2), 0.52, h, m.stone, true, 10)
		L.cylinder(root, "north_col_cap", Vector3(cx, HIGH_Y - 0.55, -36.2), 0.74, 0.25, m.brass, false, 10)
	# North Gallery guardrails (leaving openings for West Piston Lift x=-17.4..-13.6 and East Service Stair x=18.1..20.9)
	L.box(root, "north_rail_mid", Vector3(2.25, HIGH_Y + 0.55, -35.65), Vector3(31.7, 1.1, 0.18), m.iron)
	L.box(root, "north_rail_cap", Vector3(2.25, HIGH_Y + 1.12, -35.65), Vector3(31.7, 0.08, 0.26), m.brass, false)
	L.box(root, "north_rail_w", Vector3(-17.9, HIGH_Y + 0.55, -39.4), Vector3(0.18, 1.1, 7.6), m.iron)
	L.box(root, "north_rail_e", Vector3(21.4, HIGH_Y + 0.55, -39.4), Vector3(0.18, 1.1, 7.6), m.iron)

	# 4. East Service Staircase (y = 6.2 -> 3.2, smooth 26.6 deg slope)
	L.staircase(
		root, "east_service_stair",
		Vector3(19.5, HIGH_Y, -35.5), Vector3(19.5, MID_Y, -29.5),
		2.6, m.iron, m.brass
	)

	# 5. North-East Upper Balcony (y = 3.2, x = 12.0..23.3, z = -35.5..-27.0)
	L.slab(root, "east_upper_balcony", Rect2(12.0, -35.5, 11.3, 8.5), MID_Y, m.stone, 0.45)
	L.box(root, "east_balcony_rail_s", Vector3(18.95, MID_Y + 0.55, -27.15), Vector3(8.7, 1.1, 0.18), m.iron)
	L.box(root, "east_balcony_rail_w", Vector3(12.15, MID_Y + 0.55, -31.25), Vector3(0.18, 1.1, 8.3), m.iron)
	for px: float in [13.2, 22.0]:
		L.cylinder(root, "east_balcony_pier", Vector3(px, MID_Y * 0.5 - 0.1, -28.0), 0.36, MID_Y - 0.2, m.iron, true, 10)

	# 6. East Freight Receiving Pier (y = 3.2, x = 12.0..14.6, z = -27.0..-14.6)
	L.slab(root, "east_freight_pier", Rect2(12.0, -27.0, 2.6, 12.4), MID_Y, m.iron, 0.45)
	L.cylinder(root, "east_pier_col_n", Vector3(13.3, MID_Y * 0.5 - 0.1, -25.8), 0.32, MID_Y - 0.2, m.iron, true, 10)
	L.cylinder(root, "east_pier_col_s", Vector3(13.3, MID_Y * 0.5 - 0.1, -15.4), 0.32, MID_Y - 0.2, m.iron, true, 10)
	# Rail on east edge of Freight Pier (leaves opening for East Dispatch Stair at z=-17.3..-14.7)
	L.box(root, "east_pier_rail_e", Vector3(14.45, MID_Y + 0.55, -22.2), Vector3(0.18, 1.1, 9.6), m.iron)
	L.box(root, "east_pier_rail_s", Vector3(13.3, MID_Y + 0.55, -14.7), Vector3(2.5, 1.1, 0.18), m.iron)

	# 7. East Dispatch Staircase (y = 3.2 -> 0.0, smooth 29.7 deg slope, 3.1m clear east corridor!)
	L.staircase(
		root, "east_dispatch_stair",
		Vector3(14.6, MID_Y, -16.0), Vector3(19.15, FLOOR_Y, -16.0),
		2.4, m.stone, m.brass
	)
	_sign(root, Vector3(13.3, MID_Y + 2.3, -22.0), -PI * 0.5, "EAST TRANSFER PIER", AMBER_BRASS, m.iron)


# =============================================================================
# Dark Fantasy Pneumatic Voice-Tube Infrastructure & Environmental Storytelling
# =============================================================================

static func _build_pneumatic_infrastructure(game, root: Node3D, m: Dictionary, refs: Dictionary, done: bool) -> void:
	# 1. Great North Manifold Pressure Drum (overhead centerpiece at z = -41.5, y = 9.4)
	var drum := L.cylinder(root, "north_manifold_drum", Vector3(0.0, 9.4, -41.5), 1.85, 16.0, m.copper, false, 18)
	drum.rotation.z = PI * 0.5
	for bx: float in [-7.2, -3.6, 0.0, 3.6, 7.2]:
		var band := L.cylinder(root, "drum_band", Vector3(bx, 9.4, -41.5), 1.98, 0.35, m.brass, false, 18)
		band.rotation.z = PI * 0.5

	# Animated Brass Pressure Flywheels on the North Manifold
	for gx: float in [-9.2, 9.2]:
		var gear := Node3D.new()
		gear.name = "manifold_flywheel"
		gear.position = Vector3(gx, 9.4, -41.5)
		root.add_child(gear)
		var hub := L.cylinder(gear, "hub", Vector3.ZERO, 0.6, 0.5, m.brass, false, 12)
		hub.rotation.x = PI * 0.5
		for sp in 6:
			var spoke := L.box(gear, "spoke_%d" % sp, Vector3.ZERO, Vector3(0.22, 3.4, 0.18), m.iron, false)
			spoke.rotation.z = float(sp) * PI / 6.0
		refs.gears.append(gear)

	# 2. Sweeping Overhead Copper Pneumatic Voice-Tube Trunks
	# Main North-South Trunk (overhead at y = 10.6, x = -3.8 and x = 3.8)
	for tx: float in [-3.8, 3.8]:
		var trunk := L.cylinder(root, "voice_trunk_ns", Vector3(tx, 10.6, -20.0), 0.48, 42.0, m.copper, false, 12)
		trunk.rotation.x = PI * 0.5
		for fz: float in [-36.0, -28.0, -20.0, -12.0, -4.0]:
			var flange := L.cylinder(root, "trunk_flange", Vector3(tx, 10.6, fz), 0.58, 0.22, m.brass, false, 12)
			flange.rotation.x = PI * 0.5
	# East-bound Dispatch Trunk branching out toward East Exit header (x = 4..23, y = 8.4, z = -22)
	var east_trunk := L.cylinder(root, "voice_trunk_east", Vector3(13.5, 8.4, -22.0), 0.52, 19.5, m.copper, false, 12)
	east_trunk.rotation.z = PI * 0.5
	for fx: float in [6.0, 12.0, 18.0, 22.6]:
		var ef := L.cylinder(root, "east_flange", Vector3(fx, 8.4, -22.0), 0.62, 0.22, m.brass, false, 12)
		ef.rotation.z = PI * 0.5
	# Vertical Riser Pipes anchoring trunks into walls and pit sumps
	for rp: Vector3 in [
		Vector3(-3.8, 5.2, -41.5), Vector3(3.8, 5.2, -41.5),
		Vector3(-23.8, 5.4, -24.0), Vector3(-23.8, 5.4, -36.0),
		Vector3(22.2, 5.4, -36.0), Vector3(-10.8, 4.0, -2.5),
	]:
		L.cylinder(root, "voice_riser", rp, 0.42, 10.4, m.copper, false, 10)
		L.cylinder(root, "riser_collar", rp + Vector3(0.0, 1.6, 0.0), 0.54, 0.24, m.brass, false, 10)

	# 3. Animated Wall Pressure Gauges (South Intake + North Manifold + East Dispatch)
	var gauge_spots := [
		{"pos": Vector3(-5.8, 3.0, -9.5), "yaw": 0.0},
		{"pos": Vector3(0.0, HIGH_Y + 3.1, -42.9), "yaw": 0.0},
		{"pos": Vector3(18.2, 2.8, -13.05), "yaw": PI},
	]
	for gs: Dictionary in gauge_spots:
		var g_holder := Node3D.new()
		g_holder.name = "pressure_gauge"
		g_holder.position = gs.pos
		g_holder.rotation.y = float(gs.yaw)
		root.add_child(g_holder)
		if gs.pos.y < HIGH_Y and gs.yaw == 0.0:
			# No wall behind this one. It stands on its own feed pipe.
			L.cylinder(g_holder, "gauge_pipe", Vector3(0, -gs.pos.y * 0.5, -0.05), 0.07, gs.pos.y, m.brass, false, 10)
			L.cylinder(g_holder, "gauge_foot", Vector3(0, 0.06 - gs.pos.y, -0.05), 0.2, 0.12, m.iron, false, 10)
		var dial := L.cylinder(g_holder, "dial_face", Vector3.ZERO, 0.78, 0.14, m.brass, false, 16)
		dial.rotation.x = PI * 0.5
		var glass := L.cylinder(g_holder, "dial_core", Vector3(0.0, 0.0, 0.06), 0.64, 0.06, m.mana if done else m.ember, false, 16)
		glass.rotation.x = PI * 0.5
		var needle := L.box(g_holder, "needle", Vector3(0.0, 0.0, 0.12), Vector3(0.08, 0.56, 0.06), m.iron, false)
		needle.rotation.z = -0.65 if done else 0.85
		refs.needles.append({"needle": needle, "core": glass.get_child(0)})

	# 4. Speaking-Tube Trumpets (environmental voice-tube infrastructure)
	var tube_specs := [
		{"id": "exchange_tube_south", "pos": Vector3(-7.4, 0.0, -2.6), "yaw": 0.4},
		{"id": "exchange_tube_west", "pos": Vector3(-24.0, MID_Y, -21.5), "yaw": PI * 0.5},
		{"id": "exchange_tube_north", "pos": Vector3(-5.5, HIGH_Y, -43.22), "yaw": 0.0},
		{"id": "exchange_tube_east", "pos": TUBE_EAST_POS, "yaw": -PI * 0.35},
	]
	for ts: Dictionary in tube_specs:
		var tube := L.add_speaking_tube(root, str(ts.id), ts.pos + Vector3.UP * 1.15, float(ts.yaw), m.brass, m.iron)
		L.set_speaking_tube_active(tube, not done)
		refs.speaking_tubes.append(tube)

	# 5. Name-Vessel / Pneumatic Canister Sorting Racks
	L.add_name_vessel_rack(root, Vector3(7.6, 0.0, -1.2), PI, 3, 5, m.iron, m.mana if done else m.ember)
	L.add_name_vessel_rack(root, Vector3(22.4, 0.0, -30.5), -PI * 0.5, 3, 4, m.iron, m.mana if done else m.ember)
	L.add_name_vessel_rack(root, Vector3(-24.4, 0.0, -22.0), PI * 0.5, 3, 4, m.iron, m.mana)

	# 6. Ruptured Blowback Steam Jets on North Manifold (cut off once redirected)
	for jx: float in [-6.5, 6.5]:
		var njet := L.add_steam_jet(root, Vector3(jx, HIGH_Y + 2.4, -41.0), Vector3(0.0, -0.35, 1.0), Color(1.0, 0.72, 0.52, 0.55))
		njet.emitting = not done
		refs.north_jets.append(njet)

	# 7. Layered Industrial Lighting (Pressure hazard lights cross-fade to teal on completion)
	var p_col := FLOW_TEAL if done else PRESSURE_RED
	for lp: Vector3 in [
		Vector3(0.0, 5.2, -20.0),
		Vector3(0.0, HIGH_Y + 3.2, -39.0),
		Vector3(16.0, 4.2, -22.0),
		Vector3(-16.0, MID_Y + 3.0, -24.0),
	]:
		refs.pressure_lights.append(game._light(lp, p_col, 4.0, 18.0))
	# Warm hanging chain lamps for clean architectural silhouette & readability
	for hp: Vector3 in [
		Vector3(0.0, 9.6, -4.0),
		Vector3(-19.5, 9.6, -18.0),
		Vector3(19.0, 9.6, -22.0),
		Vector3(0.0, 10.2, -37.0),
	]:
		L.hanging_chain_lamp(game, root, hp, 3.6, AMBER_BRASS, 4.2, 16.0)


# =============================================================================
# Moving Machinery: Freight Carrier, West Piston Lift & Central Pneumatic Pistons
# =============================================================================

static func _build_moving_machinery(game, root: Node3D, m: Dictionary, refs: Dictionary, stabilized: bool, frozen: bool) -> void:
	# 1. Overhead Freight Carrier Suspension Rails (z = -22.0, x = -13..13, y = 7.4)
	for rz: float in [CARRIER_Z - 1.5, CARRIER_Z + 1.5]:
		L.box(root, "carrier_rail", Vector3(0.0, 7.4, rz), Vector3(26.5, 0.34, 0.28), m.iron, false)
		L.box(root, "carrier_rail_brass", Vector3(0.0, 7.22, rz), Vector3(26.5, 0.1, 0.34), m.brass, false)

	# Moving Freight Carrier (AnimatableBody3D, deck top flush at y = MID_Y = 3.2)
	var carrier := AnimatableBody3D.new()
	carrier.name = "pneumatic_freight_carrier"
	carrier.set_meta(&"carries", true)
	carrier.position = Vector3(CARRIER_X_MIN, MID_Y - CARRIER_DECK_H * 0.5, CARRIER_Z)
	carrier.sync_to_physics = true
	carrier.collision_layer = L.LAYER_WORLD
	carrier.collision_mask = 0
	root.add_child(carrier)
	var c_col := CollisionShape3D.new()
	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(4.2, CARRIER_DECK_H, 3.8)
	c_col.shape = c_shape
	carrier.add_child(c_col)
	L.box(carrier, "deck", Vector3.ZERO, Vector3(4.2, CARRIER_DECK_H, 3.8), m.iron, false)
	L.box(carrier, "deck_trim", Vector3(0.0, CARRIER_DECK_H * 0.5 + 0.02, 0.0), Vector3(4.0, 0.04, 3.6), m.brass, false)
	# Overhead suspension rods + trolley yoke
	for sx: float in [-1.85, 1.85]:
		for sz: float in [-1.6, 1.6]:
			L.cylinder(carrier, "rod", Vector3(sx, 2.2, sz), 0.075, 4.4, m.brass, false, 8)
	L.box(carrier, "yoke", Vector3(0.0, 4.34, 0.0), Vector3(4.3, 0.34, 3.5), m.copper, false)
	L.box(carrier, "status_housing", Vector3(0.0, 4.05, 1.72), Vector3(1.94, 0.24, 0.14), m.iron, false)
	var c_lamp := L.cylinder(carrier, "status_lamp", Vector3(0.0, 4.05, 1.80), 0.075, 1.76, m.mana if stabilized else m.ember, false, 10)
	c_lamp.rotation.z = PI * 0.5
	# Low north/south side rails with grounded vertical stanchion posts to the carrier deck.
	for sz: float in [-1.82, 1.82]:
		L.box(carrier, "side_rail", Vector3(0.0, 0.72, sz), Vector3(4.1, 0.14, 0.12), m.brass, false)
		for sx: float in [-1.92, 0.0, 1.92]:
			L.box(carrier, "side_post", Vector3(sx, 0.44, sz), Vector3(0.09, 0.56, 0.09), m.iron, false)
	carrier.set_meta("interact_hint", "PNEUMATIC FREIGHT CARRIER  •  RIDE TO EAST PIER")
	refs["carrier"] = carrier
	refs["carrier_lamp"] = c_lamp.get_child(0)

	# 2. West Vertical Pneumatic Piston Lift (AnimatableBody3D, x = -15.5, z = -33.6, y = 3.2 <-> 6.2)
	var w_lift := AnimatableBody3D.new()
	w_lift.name = "west_piston_lift"
	w_lift.set_meta(&"carries", true)
	w_lift.position = Vector3(WEST_LIFT_POS.x, MID_Y - 0.22, WEST_LIFT_POS.z)
	w_lift.sync_to_physics = true
	w_lift.collision_layer = L.LAYER_WORLD
	w_lift.collision_mask = 0
	root.add_child(w_lift)
	var wl_col := CollisionShape3D.new()
	var wl_shape := BoxShape3D.new()
	wl_shape.size = Vector3(3.8, 0.44, 3.8)
	wl_col.shape = wl_shape
	w_lift.add_child(wl_col)
	L.box(w_lift, "lift_deck", Vector3.ZERO, Vector3(3.8, 0.44, 3.8), m.iron, false)
	L.box(w_lift, "lift_border", Vector3(0.0, 0.24, 0.0), Vector3(3.65, 0.04, 3.65), m.brass, false)
	# Telescoping copper piston shaft reaching down to floor y = 0
	L.cylinder(w_lift, "lift_ram", Vector3(0.0, -3.4, 0.0), 0.72, 6.4, m.copper, false, 14)
	L.cylinder(w_lift, "lift_collar", Vector3(0.0, -0.45, 0.0), 0.92, 0.26, m.brass, false, 14)
	L.box(w_lift, "lift_lamp_frame", Vector3(0.0, 0.0, 1.88), Vector3(2.34, 0.24, 0.10), m.iron, false)
	var wl_lamp := L.cylinder(w_lift, "lift_lamp", Vector3(0.0, 0.0, 1.94), 0.07, 2.16, m.mana if stabilized else m.ember, false, 10)
	wl_lamp.rotation.z = PI * 0.5
	w_lift.set_meta("interact_hint", "WEST PNEUMATIC LIFT  •  ASCEND TO NORTH MANIFOLD")
	# Guide rails flanking the lift shaft
	for lx: float in [-17.6, -13.4]:
		L.box(root, "west_lift_guide", Vector3(lx, 4.7, WEST_LIFT_POS.z), Vector3(0.24, 9.4, 0.28), m.iron, false)
	refs["west_lift"] = w_lift
	refs["west_lift_lamp"] = wl_lamp.get_child(0)

	# 3. Three Vertical Central Pneumatic Pistons (stepping causeway across pit y = 0 -> 1.6 -> 3.2)
	for i in 3:
		var p_body := AnimatableBody3D.new()
		p_body.name = "central_piston_%d" % i
		var start_y: float = float(PISTON_LO[i])
		p_body.position = Vector3(float(PISTON_X[i]), start_y - 0.25, float(PISTON_Z[i]))
		p_body.sync_to_physics = true
		p_body.collision_layer = L.LAYER_WORLD
		p_body.collision_mask = 0
		root.add_child(p_body)
		var p_col := CollisionShape3D.new()
		var p_shape := BoxShape3D.new()
		p_shape.size = Vector3(3.6, 0.5, 3.6)
		p_col.shape = p_shape
		p_body.add_child(p_col)
		L.box(p_body, "piston_head", Vector3.ZERO, Vector3(3.6, 0.5, 3.6), m.ice if frozen else m.iron, false)
		L.box(p_body, "piston_top", Vector3(0.0, 0.27, 0.0), Vector3(3.4, 0.04, 3.4), m.brass, false)
		L.cylinder(p_body, "piston_shaft", Vector3(0.0, -3.2, 0.0), 0.68, 6.0, m.copper, false, 12)
		L.box(p_body, "piston_lamp_frame", Vector3(0.0, 0.0, 1.79), Vector3(2.14, 0.24, 0.08), m.iron, false)
		var plamp := L.cylinder(p_body, "piston_lamp", Vector3(0.0, 0.0, 1.84), 0.068, 1.96, m.mana if stabilized else m.ember, false, 10)
		plamp.rotation.z = PI * 0.5
		p_body.set_meta("interact_hint", "PNEUMATIC PISTON %d" % (i + 1))
		refs.pistons.append(p_body)
		refs.piston_lamps.append(plamp.get_child(0))


# =============================================================================
# Systemic Puzzle Rig: Ballast Counterweight Pan, Ruptured Condenser & Diverter
# =============================================================================

static func _build_puzzle_rig(
	game, root: Node3D, m: Dictionary, refs: Dictionary, st: Dictionary,
	stabilized: bool, frozen: bool, done: bool
) -> void:
	# 1. South Intake Dispatch Desk / Ledger
	L.box(root, "dispatch_desk", LEDGER_POS + Vector3(0.0, 0.55, 0.0), Vector3(1.4, 1.1, 0.9), m.timber)
	L.box(root, "dispatch_book", LEDGER_POS + Vector3(0.0, 1.14, 0.0), Vector3(0.7, 0.1, 0.52), m.brass, false)
	game._light(LEDGER_POS + Vector3(0.0, 2.0, 0.0), VOICE_GOLD, 2.2, 6.0)
	_sign(root, LEDGER_POS + Vector3(0.0, 2.15, 0.0), 0.0, "DISPATCH LOG", VOICE_GOLD, m.iron)

	# 2. Solution A — West Counterweight Balance Pan + Brass Ballast Canisters (Grasp [G] / Push / Repulse)
	L.box(root, "pan_frame", PAN_POS + Vector3(0.0, 0.06, 0.0), Vector3(2.5, 0.12, 2.5), m.iron, false)
	var pan_plate := L.box(
		root, "pan_plate",
		PAN_POS + Vector3(0.0, 0.04 if stabilized else 0.14, 0.0),
		Vector3(2.15, 0.1, 2.15),
		m.mana if stabilized else m.brass, false
	)
	refs["pan_plate"] = pan_plate
	refs["pan_light"] = game._light(PAN_POS + Vector3(0.0, 1.5, 0.0), FLOW_TEAL if stabilized else AMBER_BRASS, 2.8, 7.5)
	_sign(root, PAN_POS + Vector3(0.0, 2.2, -1.3), 0.0, "COUNTERWEIGHT PAN  •  [G]", AMBER_BRASS, m.iron)

	# Floor conduit tracing West Pan -> Freight Dock & West Lift
	var c_pan := L.add_floor_conduit(
		root,
		PackedVector3Array([
			PAN_POS + Vector3(1.2, 0.04, 0.0),
			Vector3(-12.5, MID_Y + 0.04, -19.5),
			Vector3(-12.5, MID_Y + 0.04, CARRIER_Z),
		]),
		m.ember, m.mana, 0.24
	)
	L.set_floor_conduit_powered(c_pan, stabilized)
	refs.conduits.append(c_pan)

	var c_lift := L.add_floor_conduit(
		root,
		PackedVector3Array([
			PAN_POS + Vector3(0.0, 0.04, -1.2),
			Vector3(-16.5, MID_Y + 0.04, -31.4),
		]),
		m.ember, m.mana, 0.24
	)
	L.set_floor_conduit_powered(c_lift, stabilized)
	refs.conduits.append(c_lift)

	# Brass Ballast Canisters (pushable_blocks -> Grasp [G], walk-push, or Repulse [Q])
	var west_pos := (PAN_POS + Vector3(0.0, 0.65, 0.0)) if (stabilized and str(st.get("exchange_method", "")) == "ballast") else BALLAST_WEST_START
	var b_west := L.add_pushable_block(game, west_pos, "exchange_ballast_west", Vector3(1.25, 1.15, 1.25), m.brass)
	b_west.set_meta("interact_hint", "BRASS BALLAST CANISTER  •  GRASP [G] ONTO COUNTERWEIGHT PAN")
	refs.ballast.append(b_west)

	var b_south := L.add_pushable_block(game, BALLAST_SOUTH_START, "exchange_ballast_south", Vector3(1.25, 1.15, 1.25), m.copper)
	b_south.set_meta("interact_hint", "SPARE BALLAST CANISTER  •  PUSH OR GRASP [G]")
	refs.ballast.append(b_south)

	# Ballast Recall Lever (prevents any accidental pit loss)
	var recall := L.lever(root, "ballast_recall_lever", RECALL_POS, m.iron, m.brass, "RECALL BALLAST CANISTER [E]")
	recall.rotation.y = PI * 0.5
	refs["recall_arm"] = recall.get_meta("lever_arm")

	# 3. Solution B — Ruptured Steam Condenser (Frost [RMB] Physical Alternate!)
	var cond := L.cylinder(root, "ruptured_condenser", CONDENSER_POS, 0.52, 2.7, m.ice if frozen else m.copper, true, 16)
	cond.set_meta("interact_hint", "PRESSURE SEALED" if frozen else "RUPTURED CONDENSER  •  FREEZE [RMB]")
	for ry: float in [-1.1, -0.35, 0.35, 1.1]:
		L.cylinder(cond, "cond_ring", Vector3(0.0, ry, 0.0), 0.62, 0.14, m.brass, false, 16)
	var cond_crack := L.cylinder(cond, "cond_seam", Vector3(0.45, 0.0, 0.25), 0.095, 1.2, m.ice if frozen else m.cinder, false, 8)
	var cond_jet := L.add_steam_jet(root, CONDENSER_POS + Vector3(0.6, 0.1, 0.0), Vector3(1.0, 0.15, -0.25), Color(0.88, 0.95, 1.0, 0.62))
	cond_jet.emitting = not frozen
	# Secondary blowback jet sweeping Piston 1 until stabilized
	var piston_jet := L.add_steam_jet(root, Vector3(-1.4, 0.65, -14.3), Vector3(0.95, 0.1, -0.75), Color(1.0, 0.76, 0.56, 0.62))
	piston_jet.emitting = not stabilized
	refs["condenser"] = cond
	refs["condenser_seam"] = cond_crack.get_child(0)
	refs["condenser_jet"] = cond_jet
	refs["piston_jet"] = piston_jet
	refs["condenser_light"] = game._light(CONDENSER_POS + Vector3(0.8, 0.7, 0.0), FROST_BLUE if frozen else PRESSURE_RED, 3.2, 8.5)
	_sign(root, CONDENSER_POS + Vector3(0.0, 1.59, 0.0), 0.0, "RUPTURED CONDENSER  •  FROST [RMB]", FROST_BLUE, m.iron)

	# Floor conduit tracing Condenser -> Piston Causeway
	var c_cond := L.add_floor_conduit(
		root,
		PackedVector3Array([
			Vector3(-4.2, 0.04, -13.6),
			Vector3(1.5, 0.04, -13.6),
			Vector3(1.5, 0.04, -14.4),
		]),
		m.ember, m.mana, 0.22
	)
	L.set_floor_conduit_powered(c_cond, stabilized)
	refs.conduits.append(c_cond)

	# 4. Master Pressure Diverter (North Manifold Gallery, y = 6.2 -> sets st.exchange_done = true)
	var div_base := L.box(root, "diverter_pedestal", DIVERTER_POS + Vector3(0.0, 0.75, 0.0), Vector3(1.8, 1.5, 1.2), m.iron)
	div_base.set_meta("interact_hint", "MASTER PRESSURE DIVERTER  •  REDIRECT [E]")
	L.box(root, "diverter_trim", DIVERTER_POS + Vector3(0.0, 1.54, 0.0), Vector3(1.9, 0.12, 1.3), m.brass, false)
	var wheel := Node3D.new()
	wheel.name = "diverter_wheel"
	wheel.position = DIVERTER_POS + Vector3(0.0, 1.15, 0.68)
	root.add_child(wheel)
	var rim := L.cylinder(wheel, "wheel_hub", Vector3.ZERO, 0.22, 0.25, m.brass, false, 12)
	rim.rotation.x = PI * 0.5
	for i in 4:
		var sp := L.box(wheel, "wheel_spoke_%d" % i, Vector3.ZERO, Vector3(0.11, 1.35, 0.11), m.brass, false)
		sp.rotation.z = float(i) * PI * 0.25
	wheel.rotation.z = PI if done else 0.0
	var div_beacon := L.cylinder(root, "diverter_beacon", DIVERTER_POS + Vector3(0.0, 2.05, 0.0), 0.34, 0.6, m.mana if done else m.cinder, false, 12)
	refs["diverter_wheel"] = wheel
	refs["diverter_beacon"] = div_beacon.get_child(0)
	refs["diverter_light"] = game._light(DIVERTER_POS + Vector3(0.0, 2.4, 0.5), FLOW_TEAL if done else PRESSURE_RED, 4.4, 12.0)
	_sign(root, DIVERTER_POS + Vector3(0.0, 3.05, 0.0), 0.0, "MASTER PRESSURE DIVERTER", FLOW_TEAL if done else AMBER_BRASS, m.iron)

	# Floor conduit tracing Diverter -> East Service Stair & East Exit
	var c_div := L.add_floor_conduit(
		root,
		PackedVector3Array([
			DIVERTER_POS + Vector3(1.2, 0.04, 0.0),
			Vector3(19.5, HIGH_Y + 0.04, -39.5),
			Vector3(19.5, HIGH_Y + 0.04, -35.8),
		]),
		m.ember, m.mana, 0.26
	)
	L.set_floor_conduit_powered(c_div, done)
	refs.conduits.append(c_div)

	var c_exit := L.add_floor_conduit(
		root,
		PackedVector3Array([
			Vector3(19.5, 0.04, -27.2),
			Vector3(19.5, 0.04, -22.0),
			Vector3(23.2, 0.04, -22.0),
		]),
		m.ember, m.mana, 0.26
	)
	L.set_floor_conduit_powered(c_exit, done)
	refs.conduits.append(c_exit)


# =============================================================================
# Supplies, Explosive Casks & Environmental Props
# =============================================================================

static func _build_supplies_and_details(game, root: Node3D, m: Dictionary, _refs: Dictionary, _st: Dictionary, _done: bool) -> void:
	# Sheltered West Pump Alcove (beneath West Mezzanine): Alchemical Font + Mana
	L.add_alchemical_font(game, Vector3(-21.5, 0.0, -26.0))
	game._pickup(Vector3(-18.5, 0.65, -28.5), "mana", "exchange_west_mana")
	game._pickup(Vector3(-23.2, MID_Y + 0.65, -29.5), "green", "exchange_mezz_green")

	# South Intake supplies (clearly visible along arrival path)
	game._pickup(Vector3(6.2, 0.65, -4.5), "flask", "exchange_south_flask")
	game._pickup(Vector3(-10.5, 0.65, -5.5), "mana", "exchange_south_mana")

	# North Manifold & East Dispatch supplies + Explosive Cask for reactive ambush
	game._pickup(Vector3(-9.5, HIGH_Y + 0.65, -40.5), "flask", "exchange_north_flask")
	game._pickup(Vector3(15.5, 0.65, -31.5), "green", "exchange_east_green")
	game._pickup(Vector3(17.5, 0.65, -31.5), "flask", "exchange_east_flask")
	L.add_explosive_cask(game, Vector3(20.6, 0.0, -21.2), "exchange_east_cask")

	# Environmental storytelling: blown-out brass message canisters along non-blocking corners
	var canisters := [
		Vector3(-8.4, 0.22, -7.8),
		Vector3(-7.7, 0.22, -8.3),
		Vector3(4.8, 0.22, -8.4),
		Vector3(14.0, 0.22, -8.8),
		Vector3(-2.5, SUMP_Y + 0.22, -26.5),
		Vector3(3.6, SUMP_Y + 0.22, -29.0),
	]
	for idx in canisters.size():
		var can := L.cylinder(root, "fallen_canister_%d" % idx, canisters[idx], 0.16, 0.68, m.brass, false, 10)
		can.rotation = Vector3(PI * 0.5, float(idx) * 0.85, 0.15)


# =============================================================================
# Step Helpers: Machinery, Dual Physical Solutions, Hazards & Reactive Ambush
# =============================================================================

static func _step_entry_beat(game, st: Dictionary, refs: Dictionary) -> void:
	if bool(refs.entered):
		return
	var p: Vector3 = game.player.global_position
	if p.x >= X_MIN and p.x <= X_MAX and p.z <= Z_MAX - 1.2 and p.z >= Z_MIN:
		refs.entered = true
		if not game.story_flags.has("relay_exchange_enter"):
			game._story_event(
				"relay_exchange_enter",
				"THE RELAY EXCHANGE",
				"The pneumatic trunks are screaming backward. Copper joints have burst over the sump, the overhead freight carrier hangs dead at the west dock, and the east dispatch gate sits across the chasm. Weight the west counterweight pan [G] or chill the ruptured sump condenser with Frost [RMB] to calm the line and reach the North Diverter.",
				"THE RELAY EXCHANGE  •  CALM THE BLOWBACK & REDIRECT PRESSURE"
			)
			game._sound_at("steam_ram", CONDENSER_POS, 0.9)


static func _step_ambient_machinery(refs: Dictionary, st: Dictionary, dt: float) -> void:
	var done := bool(st.get("exchange_done", false))
	var stabilized := bool(st.get("exchange_stabilized", false))
	var t := float(refs.time)
	var spin := 1.45 if done else (-0.85 if stabilized else -2.6)
	for g_v: Variant in refs.gears:
		if is_instance_valid(g_v):
			(g_v as Node3D).rotation.z += dt * spin
	var target_ang := -0.68 if done else (0.12 if stabilized else (0.88 + sin(t * 14.0) * 0.11))
	for nd: Dictionary in refs.needles:
		var needle: Node3D = nd.get("needle")
		if is_instance_valid(needle):
			needle.rotation.z = lerpf(needle.rotation.z, target_ang, minf(1.0, dt * 6.0))


static func _step_shortcut_gate(refs: Dictionary, dt: float) -> void:
	if not bool(refs.shortcut_opening):
		return
	refs.shortcut_t = minf(1.0, float(refs.shortcut_t) + dt / 1.1)
	var gate: StaticBody3D = refs.get("shortcut_gate")
	if is_instance_valid(gate):
		gate.position.y = lerpf(1.8, 5.4, _smooth(float(refs.shortcut_t)))
		if float(refs.shortcut_t) >= 0.65:
			gate.collision_layer = 0
	var arm: Node3D = refs.get("shortcut_arm")
	if is_instance_valid(arm):
		arm.rotation.x = lerpf(0.4, -0.72, _smooth(float(refs.shortcut_t)))
	if float(refs.shortcut_t) >= 1.0:
		refs.shortcut_opening = false


static func _step_diverter_anim(refs: Dictionary, dt: float) -> void:
	if not bool(refs.diverter_turning):
		return
	refs.diverter_t = minf(1.0, float(refs.diverter_t) + dt / 1.2)
	var wheel: Node3D = refs.get("diverter_wheel")
	if is_instance_valid(wheel):
		wheel.rotation.z = lerpf(0.0, TAU, _smooth(float(refs.diverter_t)))
	if float(refs.diverter_t) >= 1.0:
		refs.diverter_turning = false


static func _step_moving_platforms(refs: Dictionary, st: Dictionary, dt: float) -> void:
	var stabilized := bool(st.get("exchange_stabilized", false)) or bool(st.get("exchange_done", false))
	var t := float(refs.time)

	# 1. Overhead Freight Carrier (stalled with blowback shudder until stabilized; glides smoothly once active)
	var carrier: AnimatableBody3D = refs.get("carrier")
	if is_instance_valid(carrier):
		if stabilized:
			refs.carrier_t = fposmod(float(refs.carrier_t) + dt, CARRIER_PERIOD)
			var u := _dwell_glide(float(refs.carrier_t), 2.0, 3.0)
			carrier.position = Vector3(lerpf(CARRIER_X_MIN, CARRIER_X_MAX, u), MID_Y - CARRIER_DECK_H * 0.5, CARRIER_Z)
		else:
			var shudder := sin(t * 17.0) * 0.04
			carrier.position = Vector3(CARRIER_X_MIN + shudder, MID_Y - CARRIER_DECK_H * 0.5, CARRIER_Z)

	# 2. West Vertical Piston Lift (locked at y = 3.2 until stabilized; smoothly cycles 3.2 <-> 6.2 once active)
	var w_lift: AnimatableBody3D = refs.get("west_lift")
	if is_instance_valid(w_lift):
		if stabilized:
			refs.west_lift_t = fposmod(float(refs.west_lift_t) + dt, WEST_LIFT_PERIOD)
			var u := _dwell_glide(float(refs.west_lift_t), 1.8, 2.4)
			w_lift.position = Vector3(WEST_LIFT_POS.x, lerpf(MID_Y, HIGH_Y, u) - 0.22, WEST_LIFT_POS.z)
		else:
			w_lift.position = Vector3(WEST_LIFT_POS.x, MID_Y - 0.22 + sin(t * 13.0) * 0.03, WEST_LIFT_POS.z)

	# 3. Three Central Pneumatic Pistons
	refs.piston_t = fposmod(float(refs.piston_t) + dt, PISTON_PERIOD)
	for i in refs.pistons.size():
		var pb: AnimatableBody3D = refs.pistons[i]
		if not is_instance_valid(pb):
			continue
		var lo := float(PISTON_LO[i])
		var hi := float(PISTON_HI[i])
		var target_y: float
		if stabilized:
			# Synchronized rhythmic ascending lifts with long flat dwells at transfer heights
			var phase := fposmod(float(refs.piston_t) + float(i) * 1.1, PISTON_PERIOD)
			var u := _dwell_glide(phase, 1.6, 2.0)
			target_y = hi if i == 2 else lerpf(lo, hi, u)
		else:
			# Erratic surging blowback stroke before pressure is calmed
			var surge := 0.5 + 0.5 * sin(t * (3.1 + float(i) * 0.7) + float(i) * 1.7)
			target_y = lerpf(SUMP_Y + 1.0, lo + 0.6, surge)
		pb.position = Vector3(float(PISTON_X[i]), target_y - 0.25, float(PISTON_Z[i]))


static func _step_frost_detection(game, st: Dictionary, refs: Dictionary) -> void:
	if bool(st.get("exchange_frozen", false)):
		return

	# 1. Inspect in-flight Frost bolts in game.bolts (handles mid-air interception + direct tests)
	var bolts: Variant = game.get("bolts")
	if bolts is Array:
		for bolt: Variant in (bolts as Array).duplicate():
			if not bolt is Dictionary or str((bolt as Dictionary).get("kind", "")) != "frost":
				continue
			var bnode: Node3D = (bolt as Dictionary).get("node")
			if not is_instance_valid(bnode):
				continue
			var bpos := bnode.global_position
			var bvel: Vector3 = (bolt as Dictionary).get("velocity", Vector3.ZERO)
			var next_pos := bpos + bvel * 0.06
			if _segment_dist(CONDENSER_POS, bpos, next_pos) < 1.85:
				(bolts as Array).erase(bolt)
				bnode.queue_free()
				_freeze_condenser(game, st, refs)
				return

	# 2. Detect recent Frost impact lights spawned by main.gd::_spell_impact (handles point-blank shots!)
	for child: Node in game.level_root.get_children():
		if child is OmniLight3D and not child.has_meta("relay_frost_seen"):
			var ol := child as OmniLight3D
			if ol.light_color.is_equal_approx(FROST_BLUE) and absf(ol.omni_range - 6.5) < 0.25:
				ol.set_meta("relay_frost_seen", true)
				if ol.global_position.distance_to(CONDENSER_POS) < 2.2:
					_freeze_condenser(game, st, refs)
					return


static func _step_ballast_pan(game, st: Dictionary, refs: Dictionary, dt: float) -> void:
	if bool(st.get("exchange_stabilized", false)):
		return
	var weighted := false
	for blk_v: Variant in refs.ballast:
		if not is_instance_valid(blk_v):
			continue
		var blk := blk_v as RigidBody3D
		if game.held_body == blk:
			continue
		var d := _flat_dist(blk.global_position, PAN_POS)
		if d < 1.45 and absf(blk.global_position.y - (MID_Y + 0.6)) < 1.15:
			weighted = true
			break
	if weighted:
		refs.pan_hold = float(refs.pan_hold) + dt
		if float(refs.pan_hold) >= 0.12:
			_stabilize(game, st, refs, "ballast")
	else:
		refs.pan_hold = 0.0


static func _step_blowback_hazards(game, st: Dictionary, refs: Dictionary, _dt: float) -> void:
	if bool(st.get("exchange_done", false)):
		return
	if not Pressure.is_blowback_active(game, st):
		return
	if float(refs.jet_push_cd) > 0.0:
		return
	var p: Vector3 = game.player.global_position
	var stabilized := bool(st.get("exchange_stabilized", false))
	var push_scale := Pressure.blowback_push_scale(st)
	var scald_dmg := Pressure.blowback_damage(st)
	var settings: Variant = game.get("settings")
	var reduced_mo := settings is Dictionary and bool((settings as Dictionary).get("reduced_motion", false))
	var reduced_fx := settings is Dictionary and bool((settings as Dictionary).get("reduced_effects", false))

	# 1. Lower scalding blowback jet across Piston 1 threshold (active until stabilized).
	if not stabilized and p.x > -0.8 and p.x < 3.6 and p.z < -14.6 and p.z > -18.8 and p.y > -1.0 and p.y < 2.4:
		refs.jet_push_cd = 1.15
		if game.has_method("_hurt"):
			game._hurt(scald_dmg, Vector3(-1.4, 0.65, -14.3), PRESSURE_RED, null, 1)
			if reduced_mo:
				game.camera_shake = minf(float(game.camera_shake), 0.05)
			if reduced_fx:
				game.flash = minf(float(game.flash), 0.35)
		game.player.velocity += Vector3(-1.6, 1.8, 4.8) * push_scale
		Pressure.play_hazard_hit_audio(game, Vector3(1.5, 1.0, -15.5))
		if float(refs.get("jet_msg_cd", 0.0)) <= 0.0:
			refs.jet_msg_cd = 3.0
			game._message("BLOWBACK JET  •  FREEZE CONDENSER [RMB] OR WEIGHT WEST PAN [G]", 2.8)
		return

	# 2. North Manifold Gallery blowback vents at x = ±6.5 (active until Diverter is thrown).
	if p.y > HIGH_Y - 0.5 and p.y < HIGH_Y + 3.0 and p.z > -42.8 and p.z < -35.7:
		for vx: float in Pressure.NORTH_VENT_X:
			if absf(p.x - vx) < 1.55:
				refs.jet_push_cd = 1.15
				var vent_src := Vector3(vx, HIGH_Y + 1.2, -41.0)
				if game.has_method("_hurt"):
					game._hurt(scald_dmg, vent_src, PRESSURE_RED, null, 1)
					if reduced_mo:
						game.camera_shake = minf(float(game.camera_shake), 0.05)
					if reduced_fx:
						game.flash = minf(float(game.flash), 0.35)
				var side_push := -1.0 if p.x < vx else 1.0
				game.player.velocity += Vector3(side_push * 2.2, 0.9, 2.4) * push_scale
				Pressure.play_hazard_hit_audio(game, Vector3(vx, HIGH_Y + 1.8, -40.5))
				if float(refs.get("jet_msg_cd", 0.0)) <= 0.0:
					refs.jet_msg_cd = 3.2
					game._message("MANIFOLD BLOWBACK  •  CROSS BETWEEN PIPEWORK SURGES", 2.6)
				return


static func _step_reactive_ambush(game, st: Dictionary, refs: Dictionary) -> void:
	if bool(st.get("exchange_ambush", false)):
		return
	var p: Vector3 = game.player.global_position
	if p.x > 12.2 and p.z < -13.0 and p.z > -35.5:
		_trigger_ambush(game, st, refs)


# =============================================================================
# State Transitions & Visual Sync
# =============================================================================

static func _freeze_condenser(game, st: Dictionary, refs: Dictionary) -> void:
	if bool(st.get("exchange_frozen", false)):
		return
	st["exchange_frozen"] = true
	_apply_frozen_visual(refs, game.mats)
	Pressure.sync_state(game, st)
	game._sound_at("frost", CONDENSER_POS, 1.0)
	game._sound_at("quench_hiss", CONDENSER_POS, 0.92)
	if not bool(st.get("exchange_stabilized", false)):
		_stabilize(game, st, refs, "frost")
	else:
		game.narrative.show_style_banner("CONDENSER SEALED IN ICE", FROST_BLUE)


static func _stabilize(game, st: Dictionary, refs: Dictionary, method: String) -> void:
	st["exchange_stabilized"] = true
	if str(st.get("exchange_method", "")).is_empty():
		st["exchange_method"] = method
	_apply_stabilized_visual(refs, game.mats)
	Pressure.sync_state(game, st)
	game._sound_at("iron_release", PAN_POS if method == "ballast" else CONDENSER_POS, 1.0)
	game._sound_at("gear_grind", Vector3(0.0, MID_Y, CARRIER_Z), 0.95)
	if method == "frost":
		game.narrative.show_style_banner("CONDENSER FROZEN  •  PISTONS & FREIGHT FREE", FROST_BLUE)
		game._message("BLOWBACK SEALED  •  RIDE THE PISTONS, FREIGHT CARRIER OR WEST LIFT", 4.0)
	else:
		game.narrative.show_style_banner("COUNTERWEIGHT CLUTCHED  •  FREIGHT & LIFT ACTIVE", FLOW_TEAL)
		game._message("PRESSURE BALANCED  •  RIDE THE FREIGHT CARRIER OR WEST PISTON LIFT", 4.0)


static func _redirect_pressure(game, st: Dictionary, refs: Dictionary) -> void:
	if bool(st.get("exchange_done", false)):
		return
	st["exchange_done"] = true
	if not bool(st.get("exchange_stabilized", false)):
		st["exchange_stabilized"] = true
	refs.diverter_turning = true
	refs.diverter_t = 0.0
	_apply_stabilized_visual(refs, game.mats)
	_apply_done_visual(refs, game.mats)
	Pressure.sync_state(game, st)

	game._sound_at("steam_ram", DIVERTER_POS, 0.85)
	game._sound_at("iron_release", Vector3(0.0, 9.0, -41.5), 0.92)
	game._sound_at("bell", Vector3(0.0, 9.0, -41.5), 1.08)
	game.camera_shake = maxf(float(game.camera_shake), 0.24)

	# Purge Vent Blast: if ambush enemies are already on the lower East Dispatch floor, stagger & scorch them!
	var purged := 0
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v):
			continue
		var e := e_v as CharacterBody3D
		if str(e.get_meta("id", "")).begins_with("exchange_") and e.global_position.y < 2.2 and e.global_position.x > 11.0:
			e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 2.5))
			game._damage_enemy(e, 45)
			purged += 1

	game._story_event(
		"relay_exchange_redirected",
		"PRESSURE REDIRECTED",
		"The north diverter wheel bit home and the great copper drum reversed its beat. The backward scream died out of the speaking tubes, and east-bound pressure surged toward the Dispatch gate.",
		"PRESSURE REDIRECTED  •  PROCEED TO EAST DISPATCH"
	)
	if purged > 0:
		game.narrative.show_style_banner("PURGE VENT BLAST!  •  EAST DISPATCH OPEN", FLOW_TEAL)
	else:
		game.narrative.show_style_banner("PRESSURE REDIRECTED  •  EAST DISPATCH OPEN", FLOW_TEAL)

	# Reactive ambush: if the player reached the North Diverter via the West Lift before visiting East Dispatch,
	# the Relay Watch springs out on the East Dispatch deck to contest the exit!
	if not bool(st.get("exchange_ambush", false)):
		_trigger_ambush(game, st, refs)


static func _open_shortcut(game, st: Dictionary, refs: Dictionary) -> void:
	if bool(st.get("exchange_shortcut", false)):
		return
	st["exchange_shortcut"] = true
	refs.shortcut_opening = true
	refs.shortcut_t = 0.0
	game._sound_at("iron_release", SHORTCUT_GATE_POS, 1.0)
	game._sound_at("door_groan", SHORTCUT_GATE_POS, 0.95)
	game.narrative.show_style_banner("SOUTH-EAST SHORTCUT UNBARRED", FLOW_TEAL)
	game._message("SERVICE BULKHEAD RAISED  •  DIRECT ROUTE TO SOUTH ENTRANCE", 3.4)


static func _recall_ballast(game, refs: Dictionary) -> void:
	if refs.ballast.is_empty():
		return
	var blk: RigidBody3D = refs.ballast[0]
	if not is_instance_valid(blk):
		return
	if game.held_body == blk and game.has_method("_toggle_grasp"):
		game._toggle_grasp()
	blk.linear_velocity = Vector3.ZERO
	blk.angular_velocity = Vector3.ZERO
	blk.global_position = BALLAST_WEST_START
	game._sound_at("lever", RECALL_POS, 1.05)
	game._message("BALLAST CANISTER RECALLED TO WEST MEZZANINE", 2.4)


static func _trigger_ambush(game, st: Dictionary, _refs: Dictionary) -> void:
	st["exchange_ambush"] = true
	_spawn_ambush(game, st)
	game._sound_at("alarm", Vector3(18.0, 3.0, -22.0), 1.05)
	game.narrative.say(
		"RELAY WATCH",
		"Intruder on Line Four! Seal the east vestibule—hold the dispatch floor!",
		3.8,
		PRESSURE_RED
	)


static func _spawn_ambush(game, st: Dictionary) -> void:
	var dead: Array = st.get("dead", [])
	for spec: Dictionary in AMBUSH_SPAWNS:
		var eid := str(spec.id)
		if dead.has(eid) or _enemy_exists(game, eid):
			continue
		game._enemy(spec.pos, bool(spec.armored), eid, false, str(spec.kind))


static func _apply_frozen_visual(refs: Dictionary, m: Dictionary) -> void:
	var cond: Node3D = refs.get("condenser")
	if is_instance_valid(cond):
		(cond.get_child(0) as MeshInstance3D).material_override = m.ice
		cond.set_meta("interact_hint", "PRESSURE SEALED IN ICE")
	var seam: MeshInstance3D = refs.get("condenser_seam")
	if is_instance_valid(seam):
		seam.material_override = m.ice
	var cjet: GPUParticles3D = refs.get("condenser_jet")
	if is_instance_valid(cjet):
		cjet.emitting = false
	var cl: OmniLight3D = refs.get("condenser_light")
	if is_instance_valid(cl):
		cl.light_color = FROST_BLUE
		cl.light_energy = 2.4
	for pb_v: Variant in refs.pistons:
		if is_instance_valid(pb_v):
			var head_node := (pb_v as Node3D).get_node_or_null("piston_head")
			if is_instance_valid(head_node):
				(head_node.get_child(0) as MeshInstance3D).material_override = m.ice


static func _apply_stabilized_visual(refs: Dictionary, m: Dictionary) -> void:
	var pjet: GPUParticles3D = refs.get("piston_jet")
	if is_instance_valid(pjet):
		pjet.emitting = false
	var plate: Node3D = refs.get("pan_plate")
	if is_instance_valid(plate):
		plate.position.y = PAN_POS.y + 0.04
		(plate.get_child(0) as MeshInstance3D).material_override = m.mana
	var pl: OmniLight3D = refs.get("pan_light")
	if is_instance_valid(pl):
		pl.light_color = FLOW_TEAL
	var clamp_m: MeshInstance3D = refs.get("carrier_lamp")
	if is_instance_valid(clamp_m):
		clamp_m.material_override = m.mana
	var wlamp: MeshInstance3D = refs.get("west_lift_lamp")
	if is_instance_valid(wlamp):
		wlamp.material_override = m.mana
	for plm: Variant in refs.piston_lamps:
		if is_instance_valid(plm):
			(plm as MeshInstance3D).material_override = m.mana
	for i in mini(3, refs.conduits.size()):
		if is_instance_valid(refs.conduits[i]):
			L.set_floor_conduit_powered(refs.conduits[i], true)


static func _apply_done_visual(refs: Dictionary, m: Dictionary) -> void:
	for nj: Variant in refs.north_jets:
		if is_instance_valid(nj):
			(nj as GPUParticles3D).emitting = false
	for cd: Variant in refs.conduits:
		if is_instance_valid(cd):
			L.set_floor_conduit_powered(cd, true)
	for l_v: Variant in refs.pressure_lights:
		if is_instance_valid(l_v):
			(l_v as OmniLight3D).light_color = FLOW_TEAL
	var dl: OmniLight3D = refs.get("diverter_light")
	if is_instance_valid(dl):
		dl.light_color = FLOW_TEAL
	var db: MeshInstance3D = refs.get("diverter_beacon")
	if is_instance_valid(db):
		db.material_override = m.mana
	for nd: Dictionary in refs.needles:
		var core: MeshInstance3D = nd.get("core")
		if is_instance_valid(core):
			core.material_override = m.mana
	for tube: Variant in refs.speaking_tubes:
		if is_instance_valid(tube):
			L.set_speaking_tube_active(tube, false)


# =============================================================================
# Utility Helpers
# =============================================================================

static func _sign(parent: Node3D, pos: Vector3, yaw: float, text: String, tint: Color, metal: Material = null) -> Label3D:
	if metal != null:
		var plate := L.box(
			parent, "sign_plate",
			pos - Vector3.BACK.rotated(Vector3.UP, yaw) * 0.055,
			Vector3(maxf(2.6, float(text.length()) * 0.145), 0.46, 0.09),
			metal, false
		)
		plate.rotation.y = yaw
		plate.add_to_group(&"hung_plates")
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = yaw
	label.text = text
	label.font_size = 38
	label.pixel_size = 0.0052
	label.outline_size = 8
	label.modulate = tint
	parent.add_child(label)
	return label


static func _dwell_glide(t: float, dwell: float, glide: float) -> float:
	if t < dwell:
		return 0.0
	if t < dwell + glide:
		return _smooth((t - dwell) / glide)
	if t < dwell * 2.0 + glide:
		return 1.0
	return 1.0 - _smooth((t - dwell * 2.0 - glide) / glide)


static func _smooth(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _segment_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 1e-6:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _enemy_exists(game, enemy_id: String) -> bool:
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v) and str((e_v as Node).get_meta("id", "")) == enemy_id:
			return true
	return false


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false
