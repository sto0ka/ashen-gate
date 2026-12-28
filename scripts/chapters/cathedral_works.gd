extends RefCounted

## CHAPTER XI — THE DROWNED CATHEDRAL (WEST DISTRICT: THE PRESSURE WORKS)
##
## A gothic undersea industrial landmark. The player controls the Ballast Lock
## (rise / drain) from the east vestibule and must charge the West Seal turbine
## and ride the ballast raft up to the west balcony to claim `st.works_done`.
##
## Footprint: x = -61..-17, z = -17..17, floor y = 0. Entrance (east, x = -17,
## z = -3.5..3.5) stays clear for the parent hub corridor. All walls, roof and
## glass sea views are owned here; the parent supplies the sea vista beyond
## x ±62 / z -66..60 and owns checkpoints.
##
## Layout (all on the single y = 0 floor):
##   · East Vestibule (x -17..-27): Master Valve + Sluice-Keeper's Log.
##   · Flood Basin (x -27..-46): brine, ballast raft, counterweight pan, enemies.
##   · West Chamber (x -46..-60): turbine, voltaic conduit, secret reliquary.
##   · West Balcony (x -41.5..-46, y 2.6): the West Seal, reached by the risen raft.
##
## Puzzle — two physical solutions, no extra main.gd hooks:
##   1. "hydraulic": FLOOD the works. Brine drives the turbine (charging the seal)
##      and lifts the raft to the balcony. Ride up and strike the West Seal.
##   2. "electric + counterweight": DRAIN the works (opens the bulkhead), walk into
##      the West Chamber, ZAP the Voltaic Conduit (charges the turbine dry), then
##      push the Cast-Iron Ballast onto the Counterweight Pan to winch the raft up.
##
## Both solutions set `st.works_done = true`. The optional `st.works_secret` is the
## Pressure-Keeper's Reliquary in the West Chamber (reachable only while drained).
##
## The brine is visual + wet-zone only (non-solid) — no drowning. The bulkhead and
## raft are the only route gates, and both are always reversible, so no softlocks.
##
## Persistent state is JSON-safe and read via `.get`. Runtime node references live
## in `root` metadata under META_KEY with no reference cycles.

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Slit = preload("res://scripts/chapters/cathedral_slit.gd")

const META_KEY := &"cathedral_works"
const OWNER_TAG := "cathedral_works"

# Strict footprint boundaries (all solids stay inside; entrance gap stays clear).
const X_MIN := -61.0
const X_MAX := -17.0
const Z_MIN := -17.0
const Z_MAX := 17.0
const FLOOR_Y := 0.0
const GALLERY_Y := 2.6
const ROOF_Y := 8.5

# Landmark & interaction positions
const RETURN_GUIDE := Vector3(-18.5, 0.0, 0.0)
const VALVE_POS := Vector3(-21.0, 0.0, 0.0)
const LOG_POS := Vector3(-23.5, 0.0, 6.5)
const RAFT_CENTER := Vector3(-39.0, 0.0, 0.0)
const RAFT_SIZE := Vector3(4.4, 0.4, 4.2)
const PLANK_LENGTH := 7.0
const RAFT_UP_Y := 2.4
const RAFT_DOWN_Y := -0.22
const WATER_FLOOD_Y := 1.1 # Keep heads and attack tells above the brine.
const WATER_DRAIN_Y := -0.6
const BULKHEAD_POS := Vector3(-46.0, 0.0, 0.0)
const BULKHEAD_CLOSED_Y := 0.95
const BULKHEAD_OPEN_Y := -1.0
const SEAL_POS := Vector3(-44.0, GALLERY_Y, 0.0)
const TURBINE_POS := Vector3(-46.35, 1.7, 5.0)
const CONDUIT_POS := Vector3(-51.0, 0.0, 3.0)
const SECRET_POS := Vector3(-57.0, 0.0, 0.0)
const SECRET_BAR_POS := Vector3(-54.5, 1.15, 0.0)
const PAN_POS := Vector3(-35.0, 0.0, 7.0)
const WEIGHT_START := Vector3(-28.0, 0.6, 9.0)
const RECALL_POS := Vector3(-35.0, 0.0, 5.0)

# IDs
const CONDUIT_ID := "cathedral_turbine_conduit"
const SECRET_BAR_ID := "cathedral_secret_bar"
const WEIGHT_ID := "cathedral_ballast_weight"

# The line along the north grate is within one wet fork chain. The caster rides the raft.
const ENEMY_SPAWNS := [
	{"id": "cathedral_shr_0", "kind": "shrieker", "armored": false, "pos": Vector3(-33.0, 0.05, -8.0)},
	{"id": "cathedral_shr_1", "kind": "shrieker", "armored": false, "pos": Vector3(-38.0, 0.05, -9.0)},
	{"id": "cathedral_exe_0", "kind": "executioner", "armored": true, "pos": Vector3(-35.5, 0.05, -6.0)},
	{"id": "cathedral_aco_0", "kind": "acolyte", "armored": false, "pos": RAFT_CENTER + Vector3(-1.0, 0.05, 1.0)},
]

# Palette
const AMBER := Color("ffb458")
const SEA_CYAN := Color("6bf0ff")
const BRINE := Color("4db8c8")
const RUST_C := Color("86472c")
const SEAL_COLD := Color("5a84b8")
const SEAL_HOT := Color("7ff2ff")


# =============================================================================
# Public API
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	for key: String in ["dead", "taken", "broken"]:
		if not st.get(key) is Array:
			st[key] = []
	if not root.has_meta("chapter_id") and not str(game.get("chapter_id")).is_empty():
		root.set_meta("chapter_id", str(game.get("chapter_id")))
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).queue_free()
	_purge_old_wet_zones(game)

	var holder := Node3D.new()
	holder.name = "CathedralPressureWorks"
	root.add_child(holder)

	var m := _make_mats(game)
	var flooded := bool(st.get("flooded", false))
	var rt := {
		"holder": holder,
		"mats": m,
		"time": 0.0,
		"water_y": WATER_FLOOD_Y if flooded else WATER_DRAIN_Y,
		"raft_y": RAFT_UP_Y if _raft_up(st) else RAFT_DOWN_Y,
		"bulkhead_y": BULKHEAD_CLOSED_Y if flooded else BULKHEAD_OPEN_Y,
		"turbine_angle": 0.0,
		"wet_zone": {},
	}
	root.set_meta(META_KEY, rt)

	_build_shell(holder, m)
	_build_vestibule(game, holder, m, rt)
	_build_basin(game, holder, m, rt, st)
	_build_west_chamber(game, holder, m, rt, st)
	_build_enemies_and_props(game, rt)
	_sync_visuals(rt, st)


static func step(game, st: Dictionary, delta: float) -> void:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return
	var rt := runtime(game)
	if rt.is_empty():
		return

	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt

	# Let the player reach the valve before the guard pours through the arch.
	# Crossing dry or firing through the arch also starts the fight.
	if not rt.guards.is_empty():
		var p: Vector3 = game.player.global_position
		var wake := _in_bounds(p) and (p.x <= -26.0 or bool(st.get("flooded", false)))
		for guard in rt.guards:
			if not is_instance_valid(guard) or guard.get_meta("hp") < guard.get_meta("max_hp"):
				wake = true
		if wake:
			for guard in rt.guards:
				if is_instance_valid(guard):
					guard.set_meta("dormant", false)
			rt.guards.clear()

	_step_ballast(game, st, rt, dt)
	_step_turbine(game, st, rt, dt)
	_step_seal(rt, st, dt)


static func interact(game, use := false) -> String:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return ""
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var p: Vector3 = game.player.global_position
	if not _in_bounds(p, 1.0):
		return ""

	var st: Dictionary = game._state()
	var flooded := bool(st.get("flooded", false))
	var charged := _turbine_charged(st)
	var done := bool(st.get("works_done", false))

	# 1. Master Pressure Valve — the rise / drain control.
	if p.distance_to(VALVE_POS + Vector3.UP) < 2.8:
		if use:
			_toggle_flood(game, st, rt, not flooded)
			_sound(game, "lever", VALVE_POS, 1.0)
		return "[ E ] DRAIN THE WORKS  ·  OPEN THE BULKHEAD" if flooded else "[ E ] FLOOD THE WORKS  ·  RAISE THE RAFT"

	# 2. West Seal — requires a charged turbine and the balcony (y 2.6).
	if not done and p.distance_to(SEAL_POS + Vector3.UP) < 2.8 and p.y > GALLERY_Y - 1.2:
		if not charged:
			if use:
				_sound(game, "hit", SEAL_POS, 0.6)
				_msg(game, "SEAL UNPOWERED  ·  FLOOD THE WORKS OR ZAP THE TURBINE CONDUIT", 3.4)
			return "WEST SEAL  ·  UNPOWERED (FLOOD OR CHARGE CONDUIT)"
		if use:
			_activate_seal(game, st, rt)
		return "[ E ] STRIKE THE WEST SEAL"

	# 3. Pressure-Keeper's Reliquary (optional secret, West Chamber).
	if not bool(st.get("works_secret", false)) and p.distance_to(SECRET_POS + Vector3.UP) < 2.4 and p.y < 2.2:
		if not st.broken.has(SECRET_BAR_ID):
			return "THE RELIQUARY IS SHUT IN  •  BREAK THE ROTTEN BOARDS"
		if int(game.flasks) >= 5:
			return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
		if use:
			_claim_secret(game, st, rt)
		return "[ E ] OPEN THE PRESSURE-KEEPER'S RELIQUARY"

	# 4. Ballast Recall Winch — anti-softlock for the counterweight solution.
	if p.distance_to(RECALL_POS + Vector3.UP) < 2.3 and p.y < 1.8:
		if use:
			_recall_weight(game, rt)
		return "[ E ] WINCH BALLAST TO THE PAN APRON"

	# 5. Sluice-Keeper's Log — hints both solutions.
	if p.distance_to(LOG_POS + Vector3.UP) < 2.4 and p.y < 2.2:
		if use:
			_read_log(game, st)
		return "[ E ] READ SLUICE-KEEPER'S LOG"

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("works_done", false)):
		return {"text": "WEST SEAL OPEN  ·  RETURN TO THE HUB", "target": RETURN_GUIDE}
	if not _turbine_charged(st):
		if not bool(st.get("valve_used", false)):
			return {"text": "FLOOD THE WORKS  ·  TURN THE VALVE", "target": VALVE_POS}
		return {"text": "CHARGE TURBINE  ·  FLOOD OR ZAP CONDUIT", "target": VALVE_POS}
	if not _raft_up(st):
		return {"text": "RAISE THE RAFT  ·  FLOOD OR WEIGHT PAN", "target": VALVE_POS}
	return {"text": "CROSS THE RAFT TO THE WEST SEAL", "target": SEAL_POS}


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game.level_root):
		return {}
	if game.level_root.has_meta(META_KEY):
		var rt: Dictionary = game.level_root.get_meta(META_KEY)
		if is_instance_valid(rt.get("holder")):
			return rt
	return {}


# =============================================================================
# State helpers
# =============================================================================

static func _turbine_charged(st: Dictionary) -> bool:
	return bool(st.get("flooded", false)) or bool(st.get("conduit_powered", false))


static func _raft_up(st: Dictionary) -> bool:
	return bool(st.get("flooded", false)) or bool(st.get("pan_weighted", false))


# =============================================================================
# Materials
# =============================================================================

static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.30, 0.58, 0.68, 0.34)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.metallic = 0.28
	glass.emission_enabled = true
	glass.emission = Color("1e3a42")
	glass.emission_energy_multiplier = 0.55

	var wet_stone: StandardMaterial3D = gm.stone.duplicate()
	wet_stone.albedo_color = Color("4e5a5c")
	wet_stone.roughness = 0.62

	var rust: StandardMaterial3D = gm.iron.duplicate()
	rust.albedo_color = RUST_C
	rust.metallic = 0.72
	rust.roughness = 0.60

	var rust_dark: StandardMaterial3D = gm.iron.duplicate()
	rust_dark.albedo_color = Color("3c3837")
	rust_dark.metallic = 0.80
	rust_dark.roughness = 0.54

	var brine: Material = null
	if gm.get("water") is Material:
		brine = (gm.water as Material).duplicate()

	var amber_lit := StandardMaterial3D.new()
	amber_lit.albedo_color = AMBER
	amber_lit.emission_enabled = true
	amber_lit.emission = AMBER
	amber_lit.emission_energy_multiplier = 2.0

	var seal_lit := StandardMaterial3D.new()
	seal_lit.albedo_color = SEAL_COLD
	seal_lit.emission_enabled = true
	seal_lit.emission = SEAL_COLD
	seal_lit.emission_energy_multiplier = 1.4

	return {
		"glass": glass,
		"wet_stone": wet_stone,
		"rust": rust,
		"rust_dark": rust_dark,
		"brine": brine,
		"amber_lit": amber_lit,
		"seal_lit": seal_lit,
		"stone": gm.stone,
		"dark": gm.dark,
		"basalt": gm.basalt,
		"floor": gm.floor,
		"timber": gm.timber,
		"iron": gm.iron,
		"brass": gm.brass,
		"copper": gm.copper,
		"mana": gm.mana,
	}


# =============================================================================
# Builders — Shell (floor, roof, gothic sea-view walls, east entry)
# =============================================================================

static func _build_shell(holder: Node3D, m: Dictionary) -> void:
	L.slab(holder, "works_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, Z_MAX - Z_MIN), FLOOR_Y, m.floor)
	L.box(holder, "works_roof", Vector3(-39.0, ROOF_Y, 0.0), Vector3(X_MAX - X_MIN, 0.7, Z_MAX - Z_MIN), m.dark, true)

	# Outer walls with a solid translucent sea-glass clerestory band.
	_sea_wall_x(holder, m, "wall_north", -17.0, -1)
	_sea_wall_x(holder, m, "wall_south", 17.0, 1)
	_sea_wall_z(holder, m, "wall_west", -61.0, -1)

	# East wall (x = -17.3) split around the 7m entrance gap (z -3.5..3.5).
	var ex := -17.3
	L.box(holder, "wall_east_n", Vector3(ex, 4.25, 10.25), Vector3(0.6, 8.5, 13.5), m.dark, true)
	L.box(holder, "wall_east_s", Vector3(ex, 4.25, -10.25), Vector3(0.6, 8.5, 13.5), m.dark, true)
	L.box(holder, "wall_east_header", Vector3(ex, 6.0, 0.0), Vector3(0.6, 5.0, 7.0), m.dark, true)
	L.box(holder, "wall_east_lintel", Vector3(ex - 0.04, 3.62, 0.0), Vector3(0.72, 0.24, 7.2), m.brass, false)
	Signs.board(_sign(holder, Vector3(ex - 0.38, 4.6, 0.0), "WEST PRESSURE WORKS", AMBER), -PI * 0.5, m, {"mat": m.rust_dark})


static func _sea_wall_x(holder: Node3D, m: Dictionary, name: String, z: float, sign: float) -> void:
	var x_min := -61.0
	var x_max := -17.0
	var length := x_max - x_min
	var cx := (x_min + x_max) * 0.5
	var t := 0.6
	var z_in := z - sign * (t * 0.5)
	L.box(holder, name + "_sill", Vector3(cx, 0.9, z_in), Vector3(length, 1.8, t), m.wet_stone, true)
	L.box(holder, name + "_spandrel", Vector3(cx, 7.35, z_in), Vector3(length, 2.3, t), m.wet_stone, true)
	L.box(holder, name + "_glass", Vector3(cx, 4.0, z_in), Vector3(length, 4.4, t), m.glass, true)
	var mullions := 9
	for i in mullions:
		var mx := lerpf(x_min + 1.0, x_max - 1.0, float(i) / float(mullions - 1))
		L.box(holder, name + "_mullion_%d" % i, Vector3(mx, 4.0, z_in), Vector3(0.42, 4.6, t + 0.1), m.wet_stone, false)
		L.box(holder, name + "_tracery_%d" % i, Vector3(mx, 6.45, z_in), Vector3(1.1, 0.22, t + 0.06), m.brass, false)
	L.box(holder, name + "_drip", Vector3(cx, 1.95, z_in), Vector3(length, 0.14, t + 0.08), m.basalt, false)


static func _sea_wall_z(holder: Node3D, m: Dictionary, name: String, x: float, sign: float) -> void:
	var z_min := -17.0
	var z_max := 17.0
	var length := z_max - z_min
	var cz := (z_min + z_max) * 0.5
	var t := 0.6
	var x_in := x - sign * (t * 0.5)
	L.box(holder, name + "_sill", Vector3(x_in, 0.9, cz), Vector3(t, 1.8, length), m.wet_stone, true)
	L.box(holder, name + "_spandrel", Vector3(x_in, 7.35, cz), Vector3(t, 2.3, length), m.wet_stone, true)
	L.box(holder, name + "_glass", Vector3(x_in, 4.0, cz), Vector3(t, 4.4, length), m.glass, true)
	var mullions := 6
	for i in mullions:
		var mz := lerpf(z_min + 1.0, z_max - 1.0, float(i) / float(mullions - 1))
		L.box(holder, name + "_mullion_%d" % i, Vector3(x_in, 4.0, mz), Vector3(t + 0.1, 4.6, 0.42), m.wet_stone, false)
		L.box(holder, name + "_tracery_%d" % i, Vector3(x_in, 6.45, mz), Vector3(t + 0.06, 0.22, 1.1), m.brass, false)
	L.box(holder, name + "_drip", Vector3(x_in, 1.95, cz), Vector3(t + 0.08, 0.14, length), m.basalt, false)


# =============================================================================
# Builders — East Vestibule (valve, log, sustain, basin doorway)
# =============================================================================

static func _build_vestibule(game, holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Vestibule <-> basin wall (x = -27) with a wide gothic doorway (z -2..2, y 0..3.3).
	var wx := -27.0
	L.box(holder, "vest_wall_n", Vector3(wx, 4.25, 9.5), Vector3(0.6, 8.5, 15.0), m.wet_stone, true)
	L.box(holder, "vest_wall_s", Vector3(wx, 4.25, -9.5), Vector3(0.6, 8.5, 15.0), m.wet_stone, true)
	L.box(holder, "vest_wall_header", Vector3(wx, 5.9, 0.0), Vector3(0.6, 5.2, 4.0), m.wet_stone, true)
	L.archway(holder, "vest_arch", Vector3(wx, 0.0, 0.0), 3.4, 3.3, 0.9, m.wet_stone, m.brass, PI * 0.5)

	# Master Pressure Valve.
	var valve := L.lever(holder, "master_valve", VALVE_POS, m.rust_dark, m.brass, "MASTER VALVE — RISE/DRAIN [E]")
	rt.valve = valve
	rt.valve_light = _light(holder, VALVE_POS + Vector3.UP * 2.1, AMBER, 2.0, 9.0)
	L.cylinder(holder, "valve_pipe_riser", VALVE_POS + Vector3(-0.5, 3.4, 0.0), 0.16, 4.4, m.rust, false, 8)
	L.cylinder(holder, "valve_pipe_run", Vector3(-22.5, 5.6, 0.0), 0.16, 5.0, m.rust, false, 8).rotation.z = PI * 0.5
	Signs.board(_sign(holder, VALVE_POS + Vector3(-0.28, 2.55, 0.0), "BALLAST LOCK", AMBER), PI * 0.5, m, {"mat": m.rust_dark})

	# Sluice-Keeper's Log on a tilted iron crate.
	L.box(holder, "log_crate", LOG_POS + Vector3(0.0, 0.45, 0.0), Vector3(0.92, 0.9, 0.72), m.rust_dark, true)
	var book := L.box(holder, "log_folio", LOG_POS + Vector3(0.0, 0.95, 0.0), Vector3(0.46, 0.07, 0.34), m.brass, false)
	book.rotation.y = 0.28
	_light(holder, LOG_POS + Vector3.UP * 1.35, AMBER, 1.2, 4.2)

	# Sustain & lighting.
	L.add_alchemical_font(game, Vector3(-24.5, 0.0, -6.0))
	game._pickup(Vector3(-19.5, 0.6, 8.0), "mana", "cathedral_mana_vestibule")
	game._torch(Vector3(-25.6, 3.0, 14.0))
	game._torch(Vector3(-25.6, 3.0, -14.0))
	_light(holder, Vector3(-22.0, 7.0, 0.0), Color("9ac8d8"), 1.6, 18.0)


# =============================================================================
# Builders — Flood Basin (water, raft, bulkhead, balcony, pan, weight)
# =============================================================================

static func _build_basin(game, holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	var flooded := bool(st.get("flooded", false))

	L.iron_grate_floor(holder, Vector3(-36.5, 0.02, 0.0), Vector2(18.0, 24.0), m.iron)

	# Water plane (visual only; non-solid, no drowning) spanning the basin.
	var water := L.box(holder, "basin_water", Vector3(-36.5, rt.water_y, 0.0), Vector3(20.0, 0.1, 26.0), m.brine if m.brine != null else m.mana, false)
	rt.water = water

	# Wet zone (feet-level slab) for Voltaic chaining & wet landings while flooded.
	var zone := {
		"owner": OWNER_TAG,
		"id": "basin_brine",
		"pos": Vector3(-36.5, 0.03, 0.0),
		"half": Vector2(9.5, 13.0),
		"active": flooded,
	}
	if game.get("wet_zones") is Array:
		game.wet_zones.append(zone)
	rt.wet_zone = zone

	# Ballast Raft (Node3D wrapper + solid deck child; rides up when flood/pan is set).
	var raft := Node3D.new()
	raft.name = "BallastRaft"
	raft.position = Vector3(RAFT_CENTER.x, rt.raft_y, RAFT_CENTER.z)
	holder.add_child(raft)
	L.box(raft, "raft_deck", Vector3.ZERO, RAFT_SIZE, m.timber, true)
	for sx: float in [-RAFT_SIZE.x * 0.5 + 0.12, RAFT_SIZE.x * 0.5 - 0.12]:
		L.box(raft, "raft_strap", Vector3(sx, 0.02, 0.0), Vector3(0.05, 0.42, RAFT_SIZE.z), m.rust, false)
	for off: float in [-1.0, 1.0]:
		L.box(raft, "raft_rail", Vector3(off * RAFT_SIZE.x * 0.5, 0.42, 0.0), Vector3(0.14, 0.14, RAFT_SIZE.z), m.rust, false)
	rt.raft = raft
	# The master valve is across the basin. Keep a walkable approach even
	# after the raft rises without its rider, including on a flooded reload.
	var hinge := Node3D.new()
	raft.add_child(hinge)
	hinge.position = Vector3(RAFT_SIZE.x * .5, RAFT_SIZE.y * .5, 0)
	rt.hinge = hinge
	L.box(hinge, "boarding_plank", Vector3(PLANK_LENGTH * .5, -.09, 0), Vector3(PLANK_LENGTH, .18, 2.6), m.timber, true)
	for side in [-1, 1]:
		L.box(hinge, "boarding_trim", Vector3(PLANK_LENGTH * .5, 0, side * 1.26), Vector3(PLANK_LENGTH, .04, .08), m.brass, false)
	_pitch_plank(rt)

	# Overhead pulley gantry & chains: pan -> pulley -> raft (counterweight route).
	L.box(holder, "pulley_post_n", Vector3(-35.0, 4.6, 8.4), Vector3(0.26, 6.4, 0.26), m.rust_dark, false)
	L.box(holder, "pulley_post_s", Vector3(-35.0, 4.6, 5.6), Vector3(0.26, 6.4, 0.26), m.rust_dark, false)
	L.box(holder, "pulley_beam", Vector3(-35.0, 7.7, 7.0), Vector3(0.34, 0.3, 3.0), m.rust, false)
	rt.pan_chain = L.cylinder(holder, "pan_chain", Vector3(-35.0, 5.4, 7.0), 0.05, 5.0, m.rust_dark, false, 6)
	var chain_h := L.cylinder(holder, "raft_chain_h", Vector3(-37.0, 8.2, 3.5), 0.05, 7.4, m.rust_dark, false, 6)
	chain_h.rotation.z = PI * 0.5
	chain_h.rotation.y = 0.12

	# Counterweight Pan on the basin floor (south apron).
	var pan := Node3D.new()
	pan.name = "CounterweightPan"
	pan.position = PAN_POS
	holder.add_child(pan)
	L.box(pan, "pan_plate", Vector3(0.0, 0.08, 0.0), Vector3(2.05, 0.16, 2.05), m.rust, true)
	L.box(pan, "pan_rim_n", Vector3(0.0, 0.18, -0.96), Vector3(2.15, 0.14, 0.14), m.brass, false)
	L.box(pan, "pan_rim_s", Vector3(0.0, 0.18, 0.96), Vector3(2.15, 0.14, 0.14), m.brass, false)
	L.box(pan, "pan_rim_e", Vector3(0.96, 0.18, 0.0), Vector3(0.14, 0.14, 2.0), m.brass, false)
	L.box(pan, "pan_rim_w", Vector3(-0.96, 0.18, 0.0), Vector3(0.14, 0.14, 2.0), m.brass, false)
	rt.pan = pan
	Signs.board(
		_sign(holder, PAN_POS + Vector3(0.18, 4.85, 0.0), "COUNTERWEIGHT PAN", AMBER),
		PI * 0.5,
		m,
		{"mat": m.rust_dark, "both": true, "chain": 2.75}
	)

	# Recall winch stand.
	L.box(holder, "recall_stand", RECALL_POS + Vector3(0.0, 0.55, 0.0), Vector3(0.45, 1.1, 0.45), m.rust_dark, true)
	var crank := L.cylinder(holder, "recall_wheel", RECALL_POS + Vector3(0.0, 0.95, 0.28), 0.32, 0.08, m.brass, false, 10)
	crank.rotation.x = PI * 0.5
	rt.recall_crank = crank

	# Cast-Iron Ballast (Grasp / Push / Repulse).
	var w_pos := PAN_POS + Vector3(0.0, 0.7, 0.0) if (bool(st.get("pan_weighted", false)) and not flooded) else WEIGHT_START
	var weight := L.add_pushable_block(game, w_pos, WEIGHT_ID, Vector3(1.15, 1.05, 1.15), m.rust_dark)
	weight.set_meta("interact_hint", "IRON BALLAST — GRASP [G], PUSH, OR REPULSE [Q]")
	rt.weight = weight

	# West basin wall (x = -46, y 0..2.2) with the bulkhead tunnel mouth (z -2..2).
	var bwx := -46.0
	L.box(holder, "basin_wall_n", Vector3(bwx, 1.1, 10.0), Vector3(0.6, 2.2, 14.0), m.wet_stone, true)
	L.box(holder, "basin_wall_s", Vector3(bwx, 1.1, -10.0), Vector3(0.6, 2.2, 14.0), m.wet_stone, true)
	L.box(holder, "basin_wall_head_n", Vector3(bwx, 1.1, 2.9), Vector3(0.6, 2.2, 1.8), m.wet_stone, true)
	L.box(holder, "basin_wall_head_s", Vector3(bwx, 1.1, -2.9), Vector3(0.6, 2.2, 1.8), m.wet_stone, true)
	# Bulkhead door over the tunnel mouth (z -2..2, y 0..1.9).
	var bulk := L.box(holder, "bulkhead_door", Vector3(bwx, rt.bulkhead_y, 0.0), Vector3(0.5, 1.9, 4.0), m.rust, true)
	(bulk as StaticBody3D).collision_layer = L.LAYER_WORLD if flooded else 0
	L.box(bulk, "bulkhead_rib", Vector3(0.0, 0.0, 0.0), Vector3(0.6, 0.3, 3.4), m.brass, false)
	rt.bulkhead = bulk

	# West Balcony (x -41.5..-46, y 2.6) reached by the risen raft; East Seal lives here.
	L.slab(holder, "balcony_floor", Rect2(-46.0, -8.0, 4.5, 16.0), GALLERY_Y, m.wet_stone, 0.4)
	L.box(holder, "balcony_rail_n", Vector3(-43.75, GALLERY_Y + 0.5, -8.1), Vector3(4.5, 1.0, 0.24), m.rust_dark, true)
	L.box(holder, "balcony_rail_s", Vector3(-43.75, GALLERY_Y + 0.5, 8.1), Vector3(4.5, 1.0, 0.24), m.rust_dark, true)
	# Low east lip (drop-ledge for the loop back; too tall to re-climb without the raft).
	L.box(holder, "balcony_east_lip", Vector3(-41.55, GALLERY_Y + 0.14, 0.0), Vector3(0.24, 0.28, 16.0), m.brass, false)
	for cx: float in [-44.5, -43.0]:
		L.box(holder, "balcony_corbel", Vector3(cx, GALLERY_Y - 0.45, 0.0), Vector3(0.4, 0.9, 0.4), m.wet_stone, false)


# =============================================================================
# Builders — West Chamber (turbine, conduit, secret reliquary)
# =============================================================================

static func _build_west_chamber(game, holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	# Turbine wheel (spins when charged) mounted on the east face of the west basin wall.
	var turbine := Node3D.new()
	turbine.name = "PressureTurbine"
	turbine.position = TURBINE_POS
	holder.add_child(turbine)
	var segs := 10
	var r_outer := 1.5
	for i in segs:
		var ang := float(i) * TAU / float(segs)
		var mid := ang + TAU / float(segs) * 0.5
		L.box(turbine, "turbine_spoke_%d" % i, Vector3(0.0, cos(ang) * 0.75, sin(ang) * 0.75), Vector3(0.28, 1.5, 0.18), m.rust, false).rotation.x = ang
		L.box(turbine, "turbine_blade_%d" % i, Vector3(0.0, cos(mid) * r_outer, sin(mid) * r_outer), Vector3(0.34, 0.7, 0.16), m.rust_dark, false).rotation.x = mid
	L.cylinder(turbine, "turbine_hub", Vector3.ZERO, 0.34, 1.1, m.brass, false, 10).rotation.z = PI * 0.5
	rt.turbine = turbine

	# West Seal pedestal & sigil on the balcony.
	var seal := Node3D.new()
	seal.name = "WestSeal"
	seal.position = SEAL_POS
	holder.add_child(seal)
	L.cylinder(seal, "seal_plinth", Vector3(0.0, 0.45, 0.0), 0.9, 0.9, m.wet_stone, true, 12)
	L.cylinder(seal, "seal_collar", Vector3(0.0, 0.96, 0.0), 0.7, 0.16, m.brass, false, 12)
	rt.seal_sigil = L.cylinder(seal, "seal_sigil", Vector3(0.0, 1.10, 0.0), 0.56, 0.12, m.iron, false, 8)
	L.Vessels.sign_plate(rt.seal_sigil, "seal", 1.0, m.seal_lit, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.UP * 0.066))
	rt.seal = seal
	rt.seal_light = _light(holder, SEAL_POS + Vector3.UP * 1.7, SEAL_COLD, 1.4, 6.5)
	var seal_lbl := _sign(holder, SEAL_POS + Vector3(0.96, 0.52, 0.0), "WEST SEAL", SEA_CYAN)
	seal_lbl.pixel_size = 0.004
	Signs.board(seal_lbl, PI * 0.5, m, {"mat": m.rust_dark})

	# Voltaic Conduit (charges the turbine dry — the electrical alternate).
	var conduit := L.add_voltaic_conduit(game, CONDUIT_POS, CONDUIT_ID, "TURBINE DYNAMO")
	rt.conduit = conduit
	Signs.board(_sign(holder, CONDUIT_POS + Vector3(-0.65, 1.55, 0.0), "TURBINE DYNAMO", SEA_CYAN), PI * 0.5, m, {"mat": m.rust_dark, "post": 1.55})

	# Pressure-Keeper's Reliquary (optional secret) behind a rotten barricade.
	if not st.broken.has(SECRET_BAR_ID):
		L.add_rotten_barricade(game, SECRET_BAR_POS, SECRET_BAR_ID, Vector3(0.5, 2.3, 3.6), true)
		for b: RigidBody3D in game.breakables:
			if is_instance_valid(b) and str(b.get_meta("id", "")) == SECRET_BAR_ID:
				rt.secret_bar = b
				break
	var chest := Node3D.new()
	chest.name = "PressureKeepersReliquary"
	chest.position = SECRET_POS
	holder.add_child(chest)
	L.box(chest, "chest_body", Vector3(0.0, 0.34, 0.0), Vector3(1.15, 0.68, 0.78), m.rust_dark, true)
	L.box(chest, "chest_band", Vector3(0.0, 0.35, 0.0), Vector3(1.2, 0.12, 0.82), m.brass, false)
	rt.secret_lid = L.box(chest, "chest_lid", Vector3(0.0, 0.72, 0.0), Vector3(1.2, 0.14, 0.82), m.rust, false)
	rt.secret = chest
	rt.secret_light = _light(holder, SECRET_POS + Vector3.UP * 1.15, Color("ffd875"), 0.0 if bool(st.get("works_secret", false)) else 2.0, 5.5)

	# Memory echo for lore.
	L.add_memory_echo(game, Vector3(-52.0, 0.0, -4.0), "cathedral_pressure_keeper", "PRESSURE-KEEPER",
		"THE PRESSURE-KEEPER'S LAST WATCH", "Flood her slow, or feed the dynamo and winch the raft by hand. Mind the brine — it carries the fork's spark.", "4db8c8")


# =============================================================================
# Builders — Enemies & Tactical Props
# =============================================================================

static func _build_enemies_and_props(game, rt: Dictionary) -> void:
	rt.guards = []
	for spec: Dictionary in ENEMY_SPAWNS:
		if spec.id in game._state().dead:
			continue
		var pos: Vector3 = spec.pos
		if spec.kind == "acolyte":
			pos.y += float(rt.raft_y) - RAFT_DOWN_Y
		game._enemy(pos, bool(spec.armored), str(spec.id), false, str(spec.kind))
		var guard: CharacterBody3D = game.enemies.back()
		guard.set_meta("dormant", true)
		rt.guards.append(guard)
	game._pot(Vector3(-29.0, 0.0, 3.0), "cathedral_pot_0", "mana")
	game._pot(Vector3(-43.0, 0.0, 11.0), "cathedral_pot_1", "flask")
	game._pot(Vector3(-52.0, 0.0, -3.0), "cathedral_pot_2", "green")


# =============================================================================
# Step — ballast lock, turbine, seal & wet-zone animation
# =============================================================================

static func _pitch_plank(rt: Dictionary) -> void:
	rt.hinge.rotation.z = -asin((float(rt.raft_y) + RAFT_SIZE.y * .5 + .04) / PLANK_LENGTH)


static func _step_ballast(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var flooded := bool(st.get("flooded", false))

	# Water plane.
	var target_water := WATER_FLOOD_Y if flooded else WATER_DRAIN_Y
	rt.water_y = move_toward(float(rt.water_y), target_water, dt * 1.5)
	var water: Node3D = rt.get("water")
	if is_instance_valid(water):
		water.position.y = float(rt.water_y)

	# One jolt as the water breaks over the grate and lifts the deck. A
	# flooded save starts wet, so returning never repeats the interruption.
	var wet: Dictionary = rt.wet_zone
	if not wet.active and rt.water_y >= 0.0:
		for enemy in game.enemies:
			var offset: Vector3 = enemy.global_position - wet.pos
			if absf(offset.x) <= wet.half.x and absf(offset.z) <= wet.half.y and offset.y < 0.55:
				CombatSystems._stagger(enemy, 2.5 if offset.y > 0.2 else 2.0)
				_sound(game, "splash", enemy.global_position, 0.85)
	L.set_wet_zone_active(wet, rt.water_y >= 0.0)

	# Bulkhead: closed (covers the tunnel) when flooded, open (retracted) when drained.
	var bulk_target := BULKHEAD_CLOSED_Y if flooded else BULKHEAD_OPEN_Y
	rt.bulkhead_y = move_toward(float(rt.bulkhead_y), bulk_target, dt * 1.8)
	var bulk: Node3D = rt.get("bulkhead")
	if is_instance_valid(bulk):
		bulk.position.y = float(rt.bulkhead_y)
		var sb := bulk as StaticBody3D
		sb.collision_layer = L.LAYER_WORLD if flooded else 0

	# Raft: raised by flood OR by the counterweight pan.
	var pan_weighted := _pan_is_weighted(game, rt)
	if pan_weighted != bool(st.get("pan_weighted", false)):
		st["pan_weighted"] = pan_weighted
	var raft_target := RAFT_UP_Y if _raft_up(st) else RAFT_DOWN_Y
	rt.raft_y = move_toward(float(rt.raft_y), raft_target, dt * 0.9)
	var raft: Node3D = rt.get("raft")
	if is_instance_valid(raft):
		raft.position.y = float(rt.raft_y)
		_pitch_plank(rt)

	# Valve arm feedback.
	var valve: Node3D = rt.get("valve")
	if is_instance_valid(valve):
		var arm: Node3D = valve.get_meta("lever_arm", null)
		if is_instance_valid(arm):
			arm.rotation.x = -0.45 if flooded else 0.4
		var vl: OmniLight3D = rt.get("valve_light")
		if is_instance_valid(vl):
			vl.light_color = SEA_CYAN if flooded else AMBER


static func _step_turbine(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	# The Voltaic Conduit in the West Chamber charges the turbine dry (alternate).
	var conduit: Node3D = rt.get("conduit")
	if is_instance_valid(conduit) and conduit.get_meta("powered", false) and not bool(st.get("conduit_powered", false)):
		st["conduit_powered"] = true
		_banner(game, "TURBINE DYNAMO CHARGED!", SEA_CYAN)
		_sound(game, "voltaic", CONDUIT_POS, 0.9)

	var charged := _turbine_charged(st)
	var turbine: Node3D = rt.get("turbine")
	if is_instance_valid(turbine):
		if charged:
			rt.turbine_angle = fposmod(float(rt.turbine_angle) + dt * 2.6, TAU)
		turbine.rotation.x = float(rt.turbine_angle)


static func _step_seal(rt: Dictionary, st: Dictionary, dt: float) -> void:
	var charged := _turbine_charged(st)
	var done := bool(st.get("works_done", false))
	var sigil: Node3D = rt.get("seal_sigil")
	var light: OmniLight3D = rt.get("seal_light")
	if is_instance_valid(sigil):
		sigil.rotation.y = float(rt.time) * (2.0 if charged else 0.4)
		if charged:
			sigil.scale = Vector3.ONE * (1.0 + 0.12 * sin(float(rt.time) * 4.0))
	if is_instance_valid(light):
		if done:
			light.light_color = SEA_CYAN
			light.light_energy = 0.8
		elif charged:
			light.light_color = SEAL_HOT
			light.light_energy = 2.6 + 0.5 * sin(float(rt.time) * 5.0)
		else:
			light.light_color = SEAL_COLD
			light.light_energy = 1.1
	var sm: Material = rt.get("mats", {}).get("seal_lit")
	if sm is StandardMaterial3D:
		var smm := sm as StandardMaterial3D
		if done:
			smm.emission = SEA_CYAN
		elif charged:
			smm.emission = SEAL_HOT
		else:
			smm.emission = SEAL_COLD


static func _pan_is_weighted(game, rt: Dictionary) -> bool:
	var weight: Variant = rt.get("weight")
	if not is_instance_valid(weight):
		return false
	var w := weight as RigidBody3D
	if game.get("held_body") == w:
		return false
	return _flat_dist(w.global_position, PAN_POS) < 1.4 and absf(w.global_position.y - 0.7) < 1.25


# =============================================================================
# Actions
# =============================================================================

static func _toggle_flood(game, st: Dictionary, rt: Dictionary, flooded: bool) -> void:
	st["flooded"] = flooded
	st["valve_used"] = true
	if flooded:
		_banner(game, "THE WORKS FLOOD  ·  BRINE RISES", BRINE)
		_msg(game, "RAFT RISING  ·  BRINE CARRIES THE FORK’S SPARK", 3.2)
		_sound(game, "flood_rush", VALVE_POS, 1.0)
	else:
		_banner(game, "THE WORKS DRAIN  ·  BULKHEAD OPENS", BRINE)
		_msg(game, "BULKHEAD OPEN  ·  THE LOWER TUNNEL IS CLEAR", 3.2)
		_sound(game, "iron_release", VALVE_POS, 0.9)
	_sync_visuals(rt, st)


static func _activate_seal(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("works_done", false)):
		return
	st["works_done"] = true
	Slit.ensure_state(st)
	_sync_visuals(rt, st)
	_sound(game, "voltaic", SEAL_POS, 1.0)
	_sound(game, "bell", SEAL_POS, 1.3)
	_banner(game, "THE WEST SEAL IS OPEN!", SEA_CYAN)
	if game.has_method("_story_event"):
		game._story_event(
			"cathedral_west_seal",
			"THE WEST SEAL",
			"The ballast lock fell silent and the west seal slid open like a held breath released. Beyond it, the drowned nave of the cathedral waits in the dark.",
			"WEST SEAL OPEN  ·  RETURN TO THE HUB"
		)
	else:
		_msg(game, "WEST SEAL OPEN  ·  RETURN TO THE HUB", 4.2)


static func _claim_secret(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("works_secret", false)):
		return
	st["works_secret"] = true
	_sync_visuals(rt, st)
	game.mana = mini(int(game.max_mana), int(game.mana) + 40)
	game.flasks = int(game.flasks) + 1
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	_sound(game, "pickup", SECRET_POS, 1.0)
	_banner(game, "PRESSURE-KEEPER'S RELIQUARY (+1 FLASK)", Color("ffd875"))
	if game.has_method("_story_event"):
		game._story_event(
			"cathedral_reliquary",
			"PRESSURE-KEEPER'S RELIQUARY",
			"A brass sallet, a coil of blessed wick, and a single undamaged vial of the old brine. 'Flood slow. Drain slower. The sea forgives neither haste nor greed.'",
			"SECRET: RELIQUARY LOOTED"
		)


static func _recall_weight(game, rt: Dictionary) -> void:
	var weight: Variant = rt.get("weight")
	if not is_instance_valid(weight):
		return
	var w := weight as RigidBody3D
	if game.get("held_body") == w:
		game.held_body = null
		w.gravity_scale = 1.0
	w.linear_velocity = Vector3.ZERO
	w.angular_velocity = Vector3.ZERO
	w.global_position = WEIGHT_START
	_sound(game, "chain_strain", RECALL_POS, 1.05)
	_msg(game, "BALLAST WINCHED BACK TO THE APRON", 2.4)


static func _read_log(game, st: Dictionary) -> void:
	st["cathedral_log_read"] = true
	_sound(game, "pickup", LOG_POS, 0.85)
	if game.has_method("_story_event"):
		game._story_event(
			"cathedral_log",
			"SLUICE-KEEPER'S LOG",
			"The Ballast Lock has two keys. Flood the works and the brine drives the turbine and lifts the raft to the balcony. Or drain her, walk the lower tunnel, feed the dynamo with the fork, and winch the raft up by hand with a counterweight. Never stand beneath the bulkhead when the tide turns.",
			"LOG READ  ·  FLOOD TO RISE, DRAIN TO DESCEND"
		)
	else:
		_msg(game, "LOG: FLOOD TO RAISE THE RAFT, OR DRAIN & CHARGE THE DYNAMO", 3.8)


static func _sync_visuals(rt: Dictionary, st: Dictionary) -> void:
	var flooded := bool(st.get("flooded", false))
	var secret_taken := bool(st.get("works_secret", false))

	var lid: Node3D = rt.get("secret_lid")
	if is_instance_valid(lid):
		lid.rotation.z = -1.35 if secret_taken else 0.0
	var sl: OmniLight3D = rt.get("secret_light")
	if is_instance_valid(sl):
		sl.light_energy = 0.0 if secret_taken else 2.0
	var vl: OmniLight3D = rt.get("valve_light")
	if is_instance_valid(vl):
		vl.light_color = SEA_CYAN if flooded else AMBER


# =============================================================================
# Helpers
# =============================================================================

static func _light(parent: Node3D, pos: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	parent.add_child(l)
	return l


static func _sign(parent: Node3D, pos: Vector3, words: String, col: Color) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.text = words
	label.modulate = col
	label.font_size = 38
	label.outline_size = 8
	label.pixel_size = 0.0055
	parent.add_child(label)
	return label


static func _purge_old_wet_zones(game) -> void:
	if not game.get("wet_zones") is Array:
		return
	var zones: Array = game.wet_zones
	for i in range(zones.size() - 1, -1, -1):
		if zones[i] is Dictionary and str((zones[i] as Dictionary).get("owner", "")) == OWNER_TAG:
			zones.remove_at(i)


static func _in_bounds(p: Vector3, margin: float = 0.0) -> bool:
	return p.x >= X_MIN - margin and p.x <= X_MAX + margin and p.z >= Z_MIN - margin and p.z <= Z_MAX + margin


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _sound(game, sname: String, pos: Vector3, pitch: float = 1.0) -> void:
	if game.has_method("_sound_at"):
		game._sound_at(sname, pos, pitch)


static func _msg(game, text: String, secs: float = 3.0) -> void:
	if game.has_method("_message"):
		game._message(text, secs)


static func _banner(game, text: String, col: Color) -> void:
	var nar: Variant = game.get("narrative")
	if is_instance_valid(nar) and nar.has_method("show_style_banner"):
		nar.show_style_banner(text, col)
