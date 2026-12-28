extends RefCounted

## CHAPTER VIII — THE GREY REACH (EAST DISTRICT: THE OLD SLUICE-PUMP WORKS)
##
## Eerie STALKER-inspired dark-fantasy wet lowlands outside the city wall.
## Footprint: x = 17..49, z = -26..18. Open on all four sides (SW approach);
## parent supplies continuous solid ground at y = 0 and handles global storm damage.
##
## Architecture & Landmarks:
##   · Iconic rusted Water Wheel (diameter 7.8 m) jammed beside a flooded tailrace.
##   · Vaulted brick-and-stone Ruined Pump House with a continuous solid shelter roof
##     (plus a secondary SW Valve Shed shelter canopy) for the global storm.
##   · Elevated industrial routes: West Sluice Stair -> West Cistern Platform (y = 3.6)
##     -> North Iron Pipe Catwalk (y = 3.6) -> NE Descent Stair; East Exterior Stair ->
##     Pump House Roof Deck (y = 5.925) -> High Aqueduct Pipe-Bridge -> Cistern Crown Loft.
##   · Four shallow rain-puddles registered in `game.wet_zones` (splash + Voltaic chain).
##
## Objectives & Gameplay Systems:
##   · Primary Goal: Free the jammed Water Wheel to unlock the Resonance Governor inside
##     the Pump House and claim the Brass Tuning Reed (`st.reed_done = true`) for the
##     northern listening station.
##   · Two Physical Puzzle Solutions (no extra main.gd hooks required):
##       1. "counterweight": Move/Grasp/Repulse a Cast-Iron Ballast Weight onto the West
##          Cistern Counterweight Pan (y = 3.6) to lift the overhead sluice gate and drive
##          the wheel free with floodwater (includes a recall winch against soft-locks).
##       2. "brake_release": Shatter, shoot (Arbalest/Frost/Cinder), blast, or climb to the
##          Pump House Roof Deck to pry the Seized Brake Pawl jamming the upper wheel rim.
##   · Local Anomaly ("Mire-Vortex"): Swirling lowland gravity-voltaic eddy in the West
##     Anomaly Basin. Can be tripped safely with thrown pots/bolts (classic STALKER style)
##     or weaponized by luring/Repulsing drowned patrols into its discharge ring (140 dmg,
##     shield strip, stagger, launch). Reacts dynamically to calm / warning / storm phases.
##   · Optional Stash ("Sluice-Keeper's Cache"): Perched on the Cistern Crown Loft behind
##     a smashable timber barricade via the High Pipe-Bridge (+15 max HP, +1 flask, mana).
##
## Persistent state lives in `st` (plain JSON-safe values only, read via `.get`).
## Runtime node references live in `root` metadata under META_KEY with no reference cycles.

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const CombatSystems = preload("res://scripts/combat_systems.gd")

const META_KEY := &"reach_pump"
const OWNER_TAG := "reach_pump"

# Strict footprint boundaries (all solid bodies stay well inside; all 4 edges open)
const X_MIN := 17.0
const X_MAX := 49.0
const Z_MIN := -26.0
const Z_MAX := 18.0

# Key elevations
const FLOOR_Y := 0.0
const MID_Y := 3.6
const ROOF_Y := 5.925

# Landmark & interaction positions
const WHEEL_CENTER := Vector3(35.2, 4.5, -3.5)
const WHEEL_RADIUS := 3.9
const REED_POS := Vector3(41.6, 0.0, -3.5)
const PAN_POS := Vector3(24.6, MID_Y, -9.2)
const WEIGHT_TOP_START := Vector3(21.2, MID_Y + 0.6, -9.4)
const WEIGHT_YARD_START := Vector3(22.6, 0.6, 4.6)
const RECALL_POS := Vector3(22.6, MID_Y, -8.2)
const BRAKE_POS := Vector3(35.6, 6.35, -7.2)
const BRAKE_USE_POS := Vector3(37.0, ROOF_Y, -7.2)
const LOG_POS := Vector3(23.5, 0.0, 7.6)
const STASH_POS := Vector3(20.8, ROOF_Y, -13.4)
const STASH_BAR_POS := Vector3(24.4, ROOF_Y + 1.15, -13.1)
const ANOMALY_POS := Vector3(26.2, 0.05, -3.5)
const NORTH_STATION_GUIDE := Vector3(33.0, 0.0, -25.5)

# Breakable / pickup IDs
const BRAKE_WEDGE_ID := "reach_pump_brake_wedge"
const STASH_BAR_ID := "reach_pump_stash_bar"

# Mire-Vortex anomaly tuning
const ANOMALY_TRIGGER_R := 2.7
const ANOMALY_PULL_R := 4.3
const ANOMALY_ENEMY_R := 4.0
const ANOMALY_PLAYER_R := 3.1
const ANOMALY_CHARGE_TIME := 0.65
const ANOMALY_ENEMY_DMG := 140
const ANOMALY_PLAYER_DMG := 24

# Puddle definitions (shallow lowland rain pools registered in game.wet_zones)
const PUDDLES := [
	{"id": "sw_apron", "pos": Vector3(26.5, 0.03, 11.2), "half": Vector2(4.2, 3.0)},
	{"id": "tailrace", "pos": Vector3(34.2, 0.03, 4.0), "half": Vector2(2.8, 4.2)},
	{"id": "anomaly_basin", "pos": Vector3(26.2, 0.03, -3.5), "half": Vector2(3.8, 4.0)},
	{"id": "north_sump", "pos": Vector3(33.5, 0.03, -19.2), "half": Vector2(5.2, 3.2)},
]

# Enemy patrol placements (grounded on y = 0, positioned to engage near puddles & anomaly)
const ENEMY_SPAWNS := [
	{"id": "reach_pump_shr_0", "kind": "shrieker", "armored": false, "pos": Vector3(29.2, 0.05, 1.8)},
	{"id": "reach_pump_shr_1", "kind": "shrieker", "armored": false, "pos": Vector3(26.0, 0.05, -10.5)},
	{"id": "reach_pump_exe_0", "kind": "executioner", "armored": true, "pos": Vector3(31.8, 0.05, -11.4)},
	{"id": "reach_pump_aco_0", "kind": "acolyte", "armored": false, "pos": Vector3(41.6, 0.05, 1.6)},
]

# Palette
const AMBER := Color("ffb458")
const REED_CYAN := Color("72f0dc")
const BRAKE_ORANGE := Color("ff7c3a")
const ANOMALY_IDLE_COL := Color("4de0c4")
const ANOMALY_CHARGE_COL := Color("d882ff")
const ANOMALY_COOL_COL := Color("2d4f52")
const FROST_BLUE := Color("88e9f5")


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

	var reed_done := bool(st.get("reed_done", false))
	var wheel_freed := bool(st.get("wheel_freed", false)) or reed_done
	if wheel_freed and not bool(st.get("wheel_freed", false)):
		st["wheel_freed"] = true
	var stash_taken := bool(st.get("pump_stash", false))

	var holder := Node3D.new()
	holder.name = "ReachPumpDistrict"
	root.add_child(holder)

	var mats := _make_mats(game)
	var rt := {
		"holder": holder,
		"mats": mats,
		"time": 0.0,
		"wheel_angle": 0.0,
		"wheel_speed": 1.15 if wheel_freed else 0.0,
		"pan_depth": 0.36 if (wheel_freed and str(st.get("wheel_method", "")) == "counterweight") else 0.0,
		"pan_hold": 0.0,
		"sluice_open": 1.0 if wheel_freed else 0.0,
		"jaws_open": 1.0 if wheel_freed else 0.0,
		"weights": [],
		"shelter_lights": [],
		"sway_lamps": [],
		"gears": [],
		"anomaly_state": "idle",
		"anomaly_timer": 0.0,
		"anomaly_orbs": [],
		"storm_warned": false,
		"storm_creak_t": 4.0,
	}
	root.set_meta(META_KEY, rt)

	_build_puddles_and_approach(game, holder, mats, rt)
	_build_pump_house(game, holder, mats, rt, wheel_freed, reed_done)
	_build_water_wheel_and_sluice(game, holder, mats, rt, st, wheel_freed)
	_build_elevated_routes_and_cistern(game, holder, mats, rt, st, wheel_freed, stash_taken)
	_build_anomaly(holder, mats, rt)
	_build_enemies_and_props(game, holder, st)
	_sync_visuals(rt, st)


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return
	var rt := runtime(game)
	if rt.is_empty() or _ui_paused(game):
		return

	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	var norm_phase := phase if phase in ["calm", "warning", "storm"] else "calm"
	var p: Vector3 = game.player.global_position

	_step_storm_ambience(game, rt, dt, norm_phase, p)
	_step_wheel_and_governor(rt, st, dt, norm_phase)
	_step_puzzle_counterweight(game, st, rt, dt)
	_step_puzzle_brake(game, st, rt)
	_step_anomaly(game, st, rt, dt, norm_phase, p)
	_paint_anomaly(rt)
	if int(game.hp) > 0:
		_step_entry_beat(game, st, p)


static func interact(game, use := false) -> String:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return ""
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var p: Vector3 = game.player.global_position
	if not _in_district(p, 1.0):
		return ""

	var st: Dictionary = game._state()
	var wheel_freed := bool(st.get("wheel_freed", false)) or bool(st.get("reed_done", false))
	var reed_done := bool(st.get("reed_done", false))

	# 1. Tuning Reed Casing inside the Pump House
	if p.distance_to(REED_POS) < 2.6 and p.y < 2.2:
		if not wheel_freed:
			if use:
				_sound(game, "lever", REED_POS, 0.65)
				_msg(game, "CLAMPING JAWS LOCKED  ·  WEIGHT THE WEST SLUICE PAN OR BREAK THE WHEEL BRAKE", 3.4)
			return "REED CASING SEALED  ·  FREE THE WATER WHEEL"
		if not reed_done:
			if use:
				_claim_reed(game, st, rt)
			return "[ E ] TAKE TUNING REED"
		if use:
			_sound(game, "bell", REED_POS, 1.3)
			_msg(game, "GOVERNOR SPINNING TRUE  ·  CARRY THE TUNING REED NORTH", 2.8)
		return "[ E ] INSPECT RESONANCE GOVERNOR"

	# 2. Solution B manual roof pry on the Seized Brake Pawl
	if not wheel_freed and p.distance_to(BRAKE_USE_POS) < 2.45 and p.y > 4.6:
		if use:
			_free_wheel(game, st, rt, "brake_release")
		return "[ E ] PRY SEIZED BRAKE PAWL"

	# 3. Ballast Weight Recall Winch on the West Cistern Platform
	if not wheel_freed and p.distance_to(RECALL_POS) < 2.3 and absf(p.y - MID_Y) < 1.6:
		if use:
			_recall_weight(game, rt)
		return "[ E ] WINCH BALLAST WEIGHT TO PLATFORM"

	# 4. Optional Stash: Sluice-Keeper's Cache on the Cistern Crown Loft
	if not bool(st.get("pump_stash", false)) and p.distance_to(STASH_POS) < 2.35 and p.y > 4.9:
		if p.x < STASH_BAR_POS.x - 0.1 or not is_instance_valid(rt.get("stash_bar")):
			if use:
				_claim_stash(game, st, rt)
			return "[ E ] OPEN SLUICE-KEEPER'S CACHE"

	# 5. Engineer's Field Logbook at the SW Valve Shed
	if p.distance_to(LOG_POS) < 2.3 and p.y < 2.2:
		if use:
			_read_logbook(game, st)
		return "[ E ] READ SLUICE-KEEPER'S LOG"

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("reed_done", false)):
		return {
			"text": "TUNING REED SECURED  ·  NORTH TO THE LISTENING STATION",
			"target": NORTH_STATION_GUIDE,
		}
	if bool(st.get("wheel_freed", false)):
		return {
			"text": "PUMP HOUSE  ·  CLAIM THE TUNING REED",
			"target": REED_POS,
		}
	return {
		"text": "OLD PUMP WORKS  ·  FREE THE WATER WHEEL (WEST PAN OR ROOF BRAKE)",
		"target": WHEEL_CENTER,
	}


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game.level_root):
		return {}
	if game.level_root.has_meta(META_KEY):
		var rt: Dictionary = game.level_root.get_meta(META_KEY)
		if is_instance_valid(rt.get("holder")):
			return rt
	return {}


# =============================================================================
# Materials
# =============================================================================

static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats
	var rust: StandardMaterial3D = gm.iron.duplicate()
	rust.albedo_color = Color("b9694a")
	rust.metallic = 0.66
	rust.roughness = 0.64

	var rust_dark: StandardMaterial3D = gm.iron.duplicate()
	rust_dark.albedo_color = Color("8d817a")
	rust_dark.metallic = 0.52
	rust_dark.roughness = 0.56

	var wet_stone: StandardMaterial3D = gm.dark.duplicate()
	wet_stone.albedo_color = Color("5d6864")
	wet_stone.roughness = 0.48

	var brick_damp: StandardMaterial3D = gm.stone.duplicate()
	brick_damp.albedo_color = Color("6d534a")
	brick_damp.roughness = 0.72

	var rot_wood: StandardMaterial3D = gm.timber.duplicate()
	rot_wood.albedo_color = Color("6b5f52")
	rot_wood.roughness = 0.84

	var moss_wet := StandardMaterial3D.new()
	moss_wet.albedo_color = Color("243e2f")
	moss_wet.roughness = 0.90
	preload("res://scripts/surfaces.gd").grain(moss_wet, "stone")

	var silt := StandardMaterial3D.new()
	silt.albedo_color = Color("2b3230")
	silt.roughness = 0.68

	var puddle := StandardMaterial3D.new()
	puddle.albedo_color = Color(0.11, 0.21, 0.23, 0.78)
	puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle.metallic = 0.38
	puddle.roughness = 0.08

	var water_stream := StandardMaterial3D.new()
	water_stream.albedo_color = Color(0.56, 0.80, 0.84, 0.68)
	water_stream.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_stream.roughness = 0.14
	water_stream.emission_enabled = true
	water_stream.emission = Color("5aa8b5")
	water_stream.emission_energy_multiplier = 0.35

	var amber_lit := StandardMaterial3D.new()
	amber_lit.albedo_color = AMBER
	amber_lit.emission_enabled = true
	amber_lit.emission = AMBER
	amber_lit.emission_energy_multiplier = 2.0

	var reed_lit := StandardMaterial3D.new()
	reed_lit.albedo_color = REED_CYAN
	reed_lit.metallic = 0.75
	reed_lit.roughness = 0.25
	reed_lit.emission_enabled = true
	reed_lit.emission = REED_CYAN
	reed_lit.emission_energy_multiplier = 1.9

	var brake_lit := StandardMaterial3D.new()
	brake_lit.albedo_color = BRAKE_ORANGE
	brake_lit.metallic = 0.5
	brake_lit.roughness = 0.55
	brake_lit.emission_enabled = true
	brake_lit.emission = BRAKE_ORANGE
	brake_lit.emission_energy_multiplier = 1.35

	var hazard_paint := StandardMaterial3D.new()
	hazard_paint.albedo_color = Color("c9963b")
	hazard_paint.roughness = 0.62

	var anomaly_ring := StandardMaterial3D.new()
	anomaly_ring.albedo_color = Color(ANOMALY_IDLE_COL.r, ANOMALY_IDLE_COL.g, ANOMALY_IDLE_COL.b, 0.65)
	anomaly_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	anomaly_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	anomaly_ring.cull_mode = BaseMaterial3D.CULL_DISABLED

	var anomaly_core := StandardMaterial3D.new()
	anomaly_core.albedo_color = Color(ANOMALY_IDLE_COL.r, ANOMALY_IDLE_COL.g, ANOMALY_IDLE_COL.b, 0.34)
	anomaly_core.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	anomaly_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	anomaly_core.cull_mode = BaseMaterial3D.CULL_DISABLED

	return {
		"rust": rust,
		"rust_dark": rust_dark,
		"wet_stone": wet_stone,
		"brick": brick_damp,
		"wood": rot_wood,
		"moss": moss_wet,
		"silt": silt,
		"puddle": puddle,
		"water_stream": water_stream,
		"amber_lit": amber_lit,
		"reed_lit": reed_lit,
		"brake_lit": brake_lit,
		"hazard": hazard_paint,
		"anomaly_ring": anomaly_ring,
		"anomaly_core": anomaly_core,
		"brass": gm.brass,
		"iron": gm.iron,
		"stone": gm.stone,
		"basalt": gm.basalt,
		"copper": gm.copper,
	}


# =============================================================================
# Builders — Puddles, SW Approach & Secondary Shelter Shed
# =============================================================================

static func _build_puddles_and_approach(game, holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# 1. Shallow lowland puddles (visual planes + dark silt aprons + game.wet_zones)
	for pspec: Dictionary in PUDDLES:
		var pos: Vector3 = pspec.pos
		var half: Vector2 = pspec.half
		L.box(
			holder,
			"silt_" + str(pspec.id),
			Vector3(pos.x, 0.014, pos.z),
			Vector3(half.x * 2.18, 0.02, half.y * 2.18),
			m.silt,
			false
		)
		L.box(
			holder,
			"puddle_" + str(pspec.id),
			pos,
			Vector3(half.x * 2.0, 0.022, half.y * 2.0),
			m.puddle,
			false
		)
		if game.get("wet_zones") is Array:
			game.wet_zones.append({
				"owner": OWNER_TAG,
				"id": str(pspec.id),
				"pos": pos,
				"half": half,
				"active": true,
			})

	# 2. SW Approach duckboards skimming the flooded apron (decorative thin timber planks)
	for i in 6:
		var t := float(i) / 5.0
		var dp := Vector3(lerpf(18.6, 29.8, t), 0.055, lerpf(15.2, 8.8, t))
		var plank := L.box(holder, "duckboard_%d" % i, dp, Vector3(2.2, 0.045, 0.88), m.wood, false)
		plank.rotation.y = 0.52 + sin(float(i) * 1.7) * 0.07

	# 3. SW Entry marker pylon & weathered signboard (open approach from SW)
	var post := L.cylinder(holder, "entry_post", Vector3(19.4, 1.55, 13.4), 0.13, 3.1, m.rust_dark, true, 8)
	post.rotation.z = 0.06
	Signs.board(_sign(holder, Vector3(19.6, 2.55, 13.56), "EAST PUMPING WORKS · INTAKE IV", AMBER), 0.0, m, {"mat": m.rust})

	# Low weathered flood-bollards framing the SW lane without restricting perimeter access
	for bpos: Vector3 in [Vector3(18.8, 0.45, 16.2), Vector3(23.2, 0.42, 15.6), Vector3(31.5, 0.45, 13.8)]:
		L.cylinder(holder, "bollard", bpos, 0.24, 0.9, m.wet_stone, true, 8)
		L.cylinder(holder, "bollard_cap", bpos + Vector3(0, 0.48, 0), 0.27, 0.08, m.rust, false, 8)

	# 4. SW Valve Shed — Secondary solid storm shelter canopy (x 19.0..24.6, z 3.4..8.4)
	var shed := Node3D.new()
	shed.name = "SWValveShed"
	holder.add_child(shed)
	for sx: float in [19.4, 24.2]:
		for sz: float in [3.8, 8.0]:
			L.box(shed, "shed_post", Vector3(sx, 1.6, sz), Vector3(0.36, 3.2, 0.36), m.rust_dark, true)
			L.box(shed, "shed_plinth", Vector3(sx, 0.28, sz), Vector3(0.56, 0.56, 0.56), m.wet_stone, false)
	# Continuous solid storm shelter roof slab (LAYER_WORLD)
	L.box(shed, "shed_shelter_roof", Vector3(21.8, 3.35, 5.9), Vector3(5.6, 0.36, 5.0), m.rust, true)
	L.box(shed, "shed_roof_trim", Vector3(21.8, 3.56, 5.9), Vector3(5.75, 0.12, 5.15), m.moss, false)
	# Rusting manifold standpipe along the west edge of the shed
	L.cylinder(shed, "shed_pipe", Vector3(19.6, 1.7, 5.9), 0.26, 3.3, m.rust, true, 10)
	var wheel_v := L.cylinder(shed, "shed_valve_ring", Vector3(20.0, 1.55, 5.9), 0.34, 0.08, m.brass, false, 12)
	wheel_v.rotation.z = PI * 0.5
	var stem := L.cylinder(shed, "shed_valve_stem", Vector3(19.92, 1.55, 5.9), 0.05, 0.3, m.iron, false, 8)
	stem.rotation.z = PI * 0.5
	_add_sway_lantern(shed, rt, Vector3(21.8, 2.75, 5.9), m, 2.0, 8.0)
	Signs.board(_sign(shed, Vector3(21.8, 3.35, 8.48), "VALVE SHELTER", AMBER), 0.0, m, {"mat": m.rust})

	# Engineer's Field Logbook on a tilted iron crate
	L.box(holder, "log_crate", LOG_POS + Vector3(0, 0.45, 0), Vector3(0.92, 0.9, 0.72), m.rust_dark, true)
	var book := L.box(holder, "log_folio", LOG_POS + Vector3(0, 0.95, 0), Vector3(0.46, 0.07, 0.34), m.brass, false)
	book.rotation.y = 0.28
	var log_glow := _light(holder, LOG_POS + Vector3(0, 1.35, 0), AMBER, 1.2, 4.2)
	rt.shelter_lights.append(log_glow)


# =============================================================================
# Builders — Ruined Pump House (Solid Shelter Roof + Tuning Reed Governor)
# =============================================================================

static func _build_pump_house(game, holder: Node3D, m: Dictionary, rt: Dictionary, wheel_freed: bool, reed_done: bool) -> void:
	var house := Node3D.new()
	house.name = "PumpHouse"
	holder.add_child(house)

	# Interior footprint: x 37.6..45.6, z -12.5..5.5 (height 5.4 m under solid roof)
	# Wall height = 5.4, thickness = 0.52
	var wh := 5.4
	var wt := 0.52

	# South wall (z = 5.5) with wide open doorway x = 39.8..43.4
	L.box(house, "wall_s_w", Vector3(38.55, wh * 0.5, 5.5), Vector3(2.5, wh, wt), m.wet_stone, true)
	L.box(house, "wall_s_e", Vector3(44.65, wh * 0.5, 5.5), Vector3(2.5, wh, wt), m.wet_stone, true)
	L.box(house, "wall_s_lintel", Vector3(41.6, 4.55, 5.5), Vector3(3.7, 1.7, wt + 0.14), m.brick, true)
	Signs.board(_sign(house, Vector3(41.6, 4.15, 5.91), "PUMP HOUSE · STORM SHELTER", AMBER), 0.0, m, {"mat": m.rust})

	# North wall (z = -12.5) with wide open doorway x = 39.8..43.4
	L.box(house, "wall_n_w", Vector3(38.55, wh * 0.5, -12.5), Vector3(2.5, wh, wt), m.wet_stone, true)
	L.box(house, "wall_n_e", Vector3(44.65, wh * 0.5, -12.5), Vector3(2.5, wh, wt), m.wet_stone, true)
	L.box(house, "wall_n_lintel", Vector3(41.6, 4.55, -12.5), Vector3(3.7, 1.7, wt + 0.14), m.brick, true)
	Signs.board(_sign(house, Vector3(41.6, 4.15, -12.91), "STORM SHELTER", AMBER), PI, m, {"mat": m.rust})

	# West wall (x = 37.6) with two wide doorways: z = 1.0..4.2 (south) and z = -11.6..-8.8 (north)
	L.box(house, "wall_w_s_corner", Vector3(37.6, wh * 0.5, 4.85), Vector3(wt, wh, 1.3), m.wet_stone, true)
	L.box(house, "wall_w_s_lintel", Vector3(37.6, 4.55, 2.6), Vector3(wt + 0.12, 1.7, 3.3), m.brick, true)
	L.box(house, "wall_w_center", Vector3(37.6, wh * 0.5, -3.9), Vector3(wt, wh, 9.8), m.brick, true)
	L.box(house, "wall_w_n_lintel", Vector3(37.6, 4.55, -10.2), Vector3(wt + 0.12, 1.7, 2.9), m.brick, true)
	L.box(house, "wall_w_n_corner", Vector3(37.6, wh * 0.5, -12.05), Vector3(wt, wh, 0.9), m.wet_stone, true)
	Signs.board(_sign(house, Vector3(37.20, 4.15, 2.6), "SHELTER", AMBER), -PI * 0.5, m, {"mat": m.rust})

	# East wall (x = 45.6) with two arched breached storm windows (sills y = 1.5, tops y = 4.2)
	L.box(house, "wall_e_s_pier", Vector3(45.6, wh * 0.5, 3.6), Vector3(wt, wh, 3.8), m.wet_stone, true)
	L.box(house, "wall_e_s_sill", Vector3(45.6, 0.75, 0.2), Vector3(wt, 1.5, 3.0), m.wet_stone, true)
	L.box(house, "wall_e_s_head", Vector3(45.6, 4.75, 0.2), Vector3(wt, 1.3, 3.0), m.brick, true)
	L.box(house, "wall_e_mid_pier", Vector3(45.6, wh * 0.5, -3.5), Vector3(wt, wh, 4.4), m.brick, true)
	L.box(house, "wall_e_n_sill", Vector3(45.6, 0.75, -7.2), Vector3(wt, 1.5, 3.0), m.wet_stone, true)
	L.box(house, "wall_e_n_head", Vector3(45.6, 4.75, -7.2), Vector3(wt, 1.3, 3.0), m.brick, true)
	L.box(house, "wall_e_n_pier", Vector3(45.6, wh * 0.5, -10.6), Vector3(wt, wh, 3.8), m.wet_stone, true)
	# Rusted iron window mullions (non-solid visual bars)
	for wz: float in [0.2, -7.2]:
		for off: float in [-0.75, 0.0, 0.75]:
			L.cylinder(house, "mullion", Vector3(45.6, 2.8, wz + off), 0.04, 2.7, m.rust_dark, false, 6)

	# Heavy corner buttresses & moss cornices
	for cx: float in [37.4, 45.8]:
		for cz: float in [-12.7, 5.7]:
			L.box(house, "buttress", Vector3(cx, 2.75, cz), Vector3(0.92, 5.5, 0.92), m.wet_stone, false)

	# SOLID STORM SHELTER ROOF SLAB (continuous LAYER_WORLD slab covering entire interior)
	# Center (41.6, 5.65, -3.5), size (9.0, 0.55, 19.0) -> x 37.1..46.1, z -13.0..6.0, top y = 5.925
	L.box(house, "shelter_roof_slab", Vector3(41.6, 5.65, -3.5), Vector3(9.0, 0.55, 19.0), m.wet_stone, true)
	# Interior iron roof trusses
	for tz: float in [-9.0, -3.5, 2.0]:
		L.box(house, "truss", Vector3(41.6, 5.2, tz), Vector3(7.6, 0.28, 0.34), m.rust_dark, false)

	# Roof deck crenellated parapet walls (y = 5.925..6.65) with clean openings:
	#   · West Brake Overhang open at z = -8.4..-6.2
	#   · West Pipe-Bridge open at z = -12.9..-10.9
	#   · East Stair arrival open at z = -11.8..-9.2
	var py := ROOF_Y + 0.38
	L.box(house, "parapet_s", Vector3(41.6, py, 5.82), Vector3(8.9, 0.76, 0.32), m.brick, true)
	L.box(house, "parapet_n", Vector3(41.6, py, -12.82), Vector3(8.9, 0.76, 0.32), m.brick, true)
	L.box(house, "parapet_w_s", Vector3(37.26, py, -0.2), Vector3(0.32, 0.76, 12.0), m.brick, true)
	L.box(house, "parapet_w_mid", Vector3(37.26, py, -9.65), Vector3(0.32, 0.76, 2.5), m.brick, true)
	L.box(house, "parapet_e_s", Vector3(45.94, py, -1.7), Vector3(0.32, 0.76, 15.0), m.brick, true)
	L.box(house, "parapet_e_n", Vector3(45.94, py, -12.35), Vector3(0.32, 0.76, 1.1), m.brick, true)

	# Wheel Inspection Overhang extending slightly west from the roof beside the Brake Pawl
	_lift(L.box(house, "brake_overhang", Vector3(36.75, ROOF_Y - 0.14, -7.2), Vector3(1.1, 0.28, 2.2), m.rust_dark, true), 0.012)
	L.box(house, "brake_overhang_rail_s", Vector3(36.75, ROOF_Y + 0.42, -6.18), Vector3(1.0, 0.84, 0.12), m.rust, true)
	L.box(house, "brake_overhang_rail_n", Vector3(36.75, ROOF_Y + 0.42, -8.22), Vector3(1.0, 0.84, 0.12), m.rust, true)

	# Broken NE Brick Smokestack (iconic STALKER industrial ruin silhouette, inside footprint)
	L.cylinder(house, "chimney_base", Vector3(44.5, 8.2, -11.4), 1.05, 4.6, m.brick, true, 10)
	L.cylinder(house, "chimney_top", Vector3(44.5, 10.6, -11.4), 0.86, 1.6, m.wet_stone, false, 10)
	L.cylinder(house, "chimney_band_1", Vector3(44.5, 7.6, -11.4), 1.12, 0.18, m.rust_dark, false, 10)
	L.cylinder(house, "chimney_band_2", Vector3(44.5, 9.8, -11.4), 0.94, 0.16, m.rust, false, 10)

	# Warm interior storm shelter lighting & doorway beacon lamps
	_add_sway_lantern(house, rt, Vector3(41.6, 4.4, 2.4), m, 2.2, 11.0)
	_add_sway_lantern(house, rt, Vector3(41.6, 4.4, -9.2), m, 2.2, 11.0)
	for bpos: Vector3 in [Vector3(41.6, 3.6, 5.95), Vector3(37.1, 3.6, 2.6), Vector3(41.6, 3.6, -12.95)]:
		L.box(house, "beacon_cage", bpos, Vector3(0.32, 0.42, 0.32), m.amber_lit, false)
		var bl := _light(house, bpos + Vector3(0, -0.25, 0), AMBER, 1.9, 8.5)
		rt.shelter_lights.append(bl)

	# Alchemical Mana Font in the Pump House NE alcove (safe under shelter roof)
	L.add_alchemical_font(game, Vector3(44.1, 0.0, -9.8))

	# Interior Drive Shaft, Bevel Gear & Resonance Governor (Tuning Reed Casing)
	var axle_in := L.cylinder(house, "drive_shaft_in", Vector3(39.6, 4.5, -3.5), 0.24, 4.2, m.rust_dark, false, 10)
	axle_in.rotation.z = PI * 0.5
	rt.gears.append({"node": axle_in, "axis": "x", "mult": 1.0})

	var bevel_hub := Node3D.new()
	bevel_hub.name = "BevelGear"
	bevel_hub.position = Vector3(41.6, 4.5, -3.5)
	house.add_child(bevel_hub)
	L.cylinder(bevel_hub, "bevel_disk", Vector3.ZERO, 0.85, 0.28, m.brass, false, 12)
	for ti in 8:
		var ang := float(ti) * TAU / 8.0
		var tooth := L.box(bevel_hub, "tooth_%d" % ti, Vector3(cos(ang) * 0.92, 0, sin(ang) * 0.92), Vector3(0.24, 0.24, 0.16), m.rust, false)
		tooth.rotation.y = -ang
	rt.gears.append({"node": bevel_hub, "axis": "y", "mult": 1.6})

	var v_shaft := L.cylinder(house, "governor_shaft", Vector3(41.6, 3.2, -3.5), 0.14, 2.7, m.brass, false, 8)
	rt.gears.append({"node": v_shaft, "axis": "y", "mult": 1.6})

	# Resonance Governor Pedestal & Tuning Reed Casing at REED_POS
	L.cylinder(house, "reed_plinth", REED_POS + Vector3(0, 0.45, 0), 0.96, 0.9, m.wet_stone, true, 12)
	L.cylinder(house, "reed_collar", REED_POS + Vector3(0, 0.96, 0), 0.72, 0.16, m.brass, false, 12)
	var gov_lbl := _sign(house, REED_POS + Vector3(0, 0.52, 1.02), "RESONANCE GOVERNOR", REED_CYAN)
	gov_lbl.pixel_size = 0.0038
	Signs.board(gov_lbl, 0.0, m, {"mat": m.rust_dark})

	var reed_node := Node3D.new()
	reed_node.name = "TuningReed"
	reed_node.position = REED_POS + Vector3(0, 1.38, 0)
	house.add_child(reed_node)
	L.box(reed_node, "reed_spine", Vector3.ZERO, Vector3(0.11, 0.62, 0.05), m.reed_lit, false)
	L.box(reed_node, "reed_tine_l", Vector3(-0.08, 0.18, 0), Vector3(0.05, 0.44, 0.04), m.brass, false)
	L.box(reed_node, "reed_tine_r", Vector3(0.08, 0.18, 0), Vector3(0.05, 0.44, 0.04), m.brass, false)
	L.cylinder(reed_node, "reed_ring", Vector3(0, -0.24, 0), 0.14, 0.08, m.brass, false, 10)
	reed_node.visible = not reed_done
	rt.reed_node = reed_node

	var reed_light := _light(house, REED_POS + Vector3(0, 1.55, 0), REED_CYAN if wheel_freed else AMBER, 1.4, 6.2)
	rt.reed_light = reed_light

	# Retracting iron clamping jaws around the reed
	var jaws: Array = []
	for ji in 4:
		var ang := float(ji) * PI * 0.5 + PI * 0.25
		var jaw := Node3D.new()
		jaw.name = "ReedJaw_%d" % ji
		jaw.position = REED_POS + Vector3(cos(ang) * 0.34, 1.35, sin(ang) * 0.34)
		jaw.rotation.y = -ang
		house.add_child(jaw)
		L.box(jaw, "jaw_bar", Vector3.ZERO, Vector3(0.12, 0.72, 0.14), m.rust, false)
		L.box(jaw, "jaw_claw", Vector3(-0.14, 0.3, 0), Vector3(0.26, 0.12, 0.14), m.rust_dark, false)
		jaws.append({"node": jaw, "ang": ang})
	rt.jaws = jaws


# =============================================================================
# Builders — Iconic Rusted Water Wheel, Overhead Sluice & Seized Brake (Sol B)
# =============================================================================

static func _build_water_wheel_and_sluice(game, holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary, wheel_freed: bool) -> void:
	# Stone wheel-race bearing pier (west side of wheel) and low tailrace flank wall
	L.box(holder, "wheel_pier_w", Vector3(33.4, 2.35, -3.5), Vector3(1.1, 4.7, 1.9), m.wet_stone, true)
	L.box(holder, "wheel_bearing_cap", Vector3(33.4, 4.78, -3.5), Vector3(1.24, 0.36, 1.4), m.rust_dark, false)
	L.box(holder, "tailrace_curb_w", Vector3(33.3, 0.65, -7.2), Vector3(0.65, 1.3, 4.8), m.wet_stone, true)
	L.box(holder, "tailrace_curb_s", Vector3(33.3, 0.55, 0.8), Vector3(0.65, 1.1, 3.6), m.wet_stone, true)
	L.box(holder, "tailrace_moss", Vector3(33.3, 1.32, -7.2), Vector3(0.72, 0.08, 4.8), m.moss, false)

	# Iconic Rusted Water Wheel rotating around X-axis at WHEEL_CENTER
	var wheel := Node3D.new()
	wheel.name = "GreatWaterWheel"
	wheel.position = WHEEL_CENTER
	holder.add_child(wheel)
	rt.wheel = wheel

	var hub := L.cylinder(wheel, "wheel_hub", Vector3.ZERO, 0.62, 2.5, m.rust_dark, false, 12)
	hub.rotation.z = PI * 0.5
	var axle := L.cylinder(wheel, "wheel_axle", Vector3(0.7, 0, 0), 0.28, 4.6, m.rust, false, 10)
	axle.rotation.z = PI * 0.5

	var segs := 12
	var r_outer := WHEEL_RADIUS
	var r_inner := WHEEL_RADIUS - 0.72
	var chord_o := 2.0 * r_outer * sin(PI / float(segs)) + 0.14
	var chord_i := 2.0 * r_inner * sin(PI / float(segs)) + 0.12

	for i in segs:
		var ang := float(i) * TAU / float(segs)
		var next_ang := float(i + 1) * TAU / float(segs)
		var mid_ang := (ang + next_ang) * 0.5
		# Radial spokes on both flanks
		for sx: float in [-0.95, 0.95]:
			var spoke := L.box(
				wheel,
				"spoke_%d_%d" % [i, 0 if sx < 0.0 else 1],
				Vector3(sx, cos(ang) * (r_outer * 0.5), sin(ang) * (r_outer * 0.5)),
				Vector3(0.16, r_outer, 0.18),
				m.rust,
				false
			)
			spoke.rotation.x = ang
			# Outer & inner rusted rim segments
			var rim_o := L.box(
				wheel,
				"rim_o_%d" % i,
				Vector3(sx, cos(mid_ang) * r_outer, sin(mid_ang) * r_outer),
				Vector3(0.22, 0.24, chord_o),
				m.rust,
				false
			)
			rim_o.rotation.x = mid_ang
			var rim_i := L.box(
				wheel,
				"rim_i_%d" % i,
				Vector3(sx, cos(mid_ang) * r_inner, sin(mid_ang) * r_inner),
				Vector3(0.18, 0.18, chord_i),
				m.rust_dark,
				false
			)
			rim_i.rotation.x = mid_ang
		# Soaked timber paddle buckets spanning between the two iron rims
		var pad := L.box(
			wheel,
			"paddle_%d" % i,
			Vector3(0.0, cos(ang) * (r_outer - 0.32), sin(ang) * (r_outer - 0.32)),
			Vector3(1.88, 0.86, 0.14),
			m.wood,
			false
		)
		pad.rotation.x = ang + 0.26
		# Iron paddle strap
		var strap := L.box(
			wheel,
			"strap_%d" % i,
			Vector3(0.0, cos(ang) * (r_outer - 0.32), sin(ang) * (r_outer - 0.32)),
			Vector3(1.94, 0.14, 0.18),
			m.rust_dark,
			false
		)
		strap.rotation.x = ang + 0.26

	# Overhead Intake Sluice Trough feeding the wheel from the West Cistern
	# Spans from x = 23.0 to x = 35.4 at y = 8.75, z = -6.2
	L.box(holder, "sluice_bed", Vector3(29.2, 8.65, -6.2), Vector3(12.6, 0.24, 1.5), m.rust_dark, false)
	L.box(holder, "sluice_wall_n", Vector3(29.2, 9.1, -6.9), Vector3(12.6, 0.8, 0.18), m.rust, false)
	L.box(holder, "sluice_wall_s", Vector3(29.2, 9.1, -5.5), Vector3(12.6, 0.8, 0.18), m.rust, false)
	# Trestle supports for the sluice trough
	L.box(holder, "sluice_trestle_w", Vector3(26.2, 6.1, -6.2), Vector3(0.45, 5.2, 1.4), m.rust_dark, false)
	L.box(holder, "sluice_trestle_e", Vector3(33.4, 6.7, -6.2), Vector3(0.55, 4.1, 1.4), m.rust_dark, false)

	# Animated Sluice Gate leaf at x = 33.4, z = -6.2 (lifts when counterweight pan sinks)
	var gate := L.box(holder, "sluice_gate", Vector3(33.4, 9.1, -6.2), Vector3(0.24, 1.35, 1.36), m.hazard, false)
	rt.sluice_gate = gate

	# Pouring water sheet & spillway foam (visible once wheel is freed)
	var stream := Node3D.new()
	stream.name = "SluiceWaterStream"
	holder.add_child(stream)
	L.box(stream, "trough_water", Vector3(29.5, 8.95, -6.2), Vector3(12.0, 0.22, 1.18), m.water_stream, false)
	var fall := L.box(stream, "wheel_cascade", Vector3(35.2, 5.4, -5.6), Vector3(1.55, 6.6, 0.38), m.water_stream, false)
	fall.rotation.x = 0.14
	L.cylinder(stream, "tailrace_foam", Vector3(35.2, 0.08, -3.5), 2.1, 0.06, m.water_stream, false, 14)
	stream.visible = wheel_freed
	rt.water_stream = stream

	# Solution B: Seized Brake Pawl & Breakable Salt-Crusted Wedge at BRAKE_POS
	var brake_arm := Node3D.new()
	brake_arm.name = "SeizedBrakePawl"
	brake_arm.position = BRAKE_POS
	holder.add_child(brake_arm)
	var pawl_bar := L.box(brake_arm, "pawl_arm", Vector3(0.35, 0.0, 0.0), Vector3(1.1, 0.26, 0.34), m.rust, false)
	pawl_bar.rotation.z = 0.22
	rt.brake_arm = brake_arm

	var brake_light := _light(holder, BRAKE_POS + Vector3(0.0, 0.45, -0.3), BRAKE_ORANGE, 1.8 if not wheel_freed else 0.0, 5.8)
	rt.brake_light = brake_light

	if not wheel_freed and not st.broken.has(BRAKE_WEDGE_ID):
		var wedge := RigidBody3D.new()
		wedge.name = "BrakeWedge_" + BRAKE_WEDGE_ID
		wedge.position = BRAKE_POS
		wedge.freeze = true
		wedge.collision_layer = L.LAYER_PUSHABLE
		wedge.collision_mask = L.LAYER_WORLD | L.LAYER_PLAYER
		holder.add_child(wedge)
		var vis := MeshInstance3D.new()
		var box_m := BoxMesh.new()
		box_m.size = Vector3(0.95, 0.85, 0.85)
		vis.mesh = box_m
		vis.material_override = m.brake_lit
		wedge.add_child(vis)
		var col := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(1.05, 0.95, 0.95)
		col.shape = bshape
		wedge.add_child(col)
		wedge.set_meta("breakable", true)
		wedge.set_meta("barricade", true)
		wedge.set_meta("secret", false)
		wedge.set_meta("id", BRAKE_WEDGE_ID)
		wedge.set_meta("loot", "none")
		wedge.set_meta("interact_hint", "SEIZED BRAKE WEDGE — SMASH, SHOOT, FREEZE, OR PRY [E]")
		if game.get("breakables") is Array:
			game.breakables.append(wedge)
		rt.brake_wedge = wedge


# =============================================================================
# Builders — Elevated Routes, West Cistern (Sol A) & Optional Stash Loft
# =============================================================================

static func _build_elevated_routes_and_cistern(
	game, holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary, wheel_freed: bool, stash_taken: bool
) -> void:
	# 1. West Sluice Stair (y = 0 -> 3.6) rising from SW yard flush onto West Cistern Platform
	L.staircase(holder, "west_sluice_stair", Vector3(20.2, 0.0, 1.0), Vector3(20.2, MID_Y, -7.45), 2.2, m.wet_stone, m.rust_dark)

	# 2. West Cistern Platform (x 19.0..26.4, z -16.4..-7.6, top y = 3.6)
	# Supported on 4 masonry piers so the wet ground beneath stays open & readable
	L.box(holder, "cistern_deck", Vector3(22.7, MID_Y - 0.2, -12.0), Vector3(7.4, 0.4, 8.8), m.wet_stone, true)
	for px: float in [19.55, 25.85]:
		for pz: float in [-15.85, -8.15]:
			L.box(holder, "cistern_pier", Vector3(px, (MID_Y - 0.4) * 0.5, pz), Vector3(0.9, MID_Y - 0.4, 0.9), m.wet_stone, true)
	# Side guardrails on West Cistern Platform (open at South stair arrival x 19.1..21.3,
	# open at East North Catwalk departure z -16.3..-14.1)
	L.box(holder, "cistern_rail_w", Vector3(19.14, MID_Y + 0.48, -12.0), Vector3(0.24, 0.96, 8.6), m.rust_dark, true)
	L.box(holder, "cistern_rail_s_e", Vector3(24.0, MID_Y + 0.48, -7.72), Vector3(4.8, 0.96, 0.24), m.rust_dark, true)
	L.box(holder, "cistern_rail_e_s", Vector3(26.28, MID_Y + 0.48, -10.8), Vector3(0.24, 0.96, 6.4), m.rust_dark, true)
	L.box(holder, "cistern_rail_n", Vector3(22.7, MID_Y + 0.48, -16.28), Vector3(7.2, 0.96, 0.24), m.rust_dark, true)

	# Solution A: Counterweight Pan at PAN_POS (24.6, 3.6, -9.2)
	var pan := Node3D.new()
	pan.name = "CounterweightPan"
	pan.position = PAN_POS
	holder.add_child(pan)
	L.box(pan, "pan_plate", Vector3(0, 0.08, 0), Vector3(2.05, 0.16, 2.05), m.rust, true)
	L.box(pan, "pan_rim_n", Vector3(0, 0.18, -0.96), Vector3(2.15, 0.14, 0.14), m.hazard, false)
	L.box(pan, "pan_rim_s", Vector3(0, 0.18, 0.96), Vector3(2.15, 0.14, 0.14), m.hazard, false)
	L.box(pan, "pan_rim_e", Vector3(0.96, 0.18, 0), Vector3(0.14, 0.14, 2.0), m.hazard, false)
	L.box(pan, "pan_rim_w", Vector3(-0.96, 0.18, 0), Vector3(0.14, 0.14, 2.0), m.hazard, false)
	rt.pan = pan
	Signs.board(
		_sign(holder, PAN_POS + Vector3(-0.15, 3.05, 0), "SLUICE COUNTERWEIGHT PAN", AMBER),
		-PI * 0.5,
		m,
		{"mat": m.rust_dark, "both": true, "chain": 2.05}
	)

	# Overhead pulley gantry & visible iron chains connecting Pan -> Sluice Gate
	L.box(holder, "pulley_post_n", Vector3(24.6, 6.2, -10.35), Vector3(0.28, 5.2, 0.28), m.rust_dark, false)
	L.box(holder, "pulley_post_s", Vector3(24.6, 6.2, -8.05), Vector3(0.28, 5.2, 0.28), m.rust_dark, false)
	L.box(holder, "pulley_beam", Vector3(24.6, 8.75, -9.2), Vector3(0.36, 0.32, 2.6), m.rust, false)
	var chain_v := L.cylinder(holder, "pan_chain_v", Vector3(24.6, 6.25, -9.2), 0.06, 5.0, m.rust_dark, false, 6)
	rt.pan_chain = chain_v
	var chain_h := L.cylinder(holder, "pan_chain_h", Vector3(29.0, 9.25, -7.7), 0.05, 9.2, m.rust_dark, false, 6)
	chain_h.rotation.z = PI * 0.5
	chain_h.rotation.y = 0.32

	# Recall Winch Crank on West Cistern Platform (prevents any ballast soft-lock)
	L.box(holder, "recall_stand", RECALL_POS + Vector3(0, 0.55, 0), Vector3(0.45, 1.1, 0.45), m.rust_dark, true)
	var crank := L.cylinder(holder, "recall_wheel", RECALL_POS + Vector3(0, 0.95, 0.28), 0.32, 0.08, m.brass, false, 10)
	crank.rotation.x = PI * 0.5
	rt.recall_crank = crank

	# Two Cast-Iron Ballast Weights (Grasp [G], Push, Repulse [Q])
	var w1_pos := PAN_POS + Vector3(0, 0.65, 0) if (wheel_freed and str(st.get("wheel_method", "")) == "counterweight") else WEIGHT_TOP_START
	var w1 := L.add_pushable_block(game, w1_pos, "reach_pump_weight_top", Vector3(1.15, 1.05, 1.15), m.rust_dark)
	w1.set_meta("interact_hint", "IRON BALLAST WEIGHT — GRASP [G], PUSH, OR REPULSE [Q]")
	rt.weights.append(w1)

	var w2 := L.add_pushable_block(game, WEIGHT_YARD_START, "reach_pump_weight_yard", Vector3(1.15, 1.05, 1.15), m.rust_dark)
	w2.set_meta("interact_hint", "IRON BALLAST WEIGHT — GRASP [G], PUSH, OR REPULSE [Q]")
	rt.weights.append(w2)

	# 3. North Iron Pipe Catwalk (y = 3.6, z = -15.2, x = 26.3..42.5) + NE Descent Stair
	_lift(L.box(holder, "north_catwalk_deck", Vector3(34.4, MID_Y - 0.14, -15.2), Vector3(16.2, 0.28, 2.2), m.rust_dark, true), 0.012, 0.02)
	L.box(holder, "north_catwalk_rail_s", Vector3(34.4, MID_Y + 0.48, -14.18), Vector3(16.0, 0.96, 0.16), m.rust, true)
	L.box(holder, "north_catwalk_rail_n_w", Vector3(33.3, MID_Y + 0.48, -16.22), Vector3(13.8, 0.96, 0.16), m.rust, true)
	for cx: float in [30.0, 35.5, 40.5]:
		L.cylinder(holder, "catwalk_leg", Vector3(cx, (MID_Y - 0.28) * 0.5, -15.2), 0.16, MID_Y - 0.28, m.rust_dark, false, 8)
	# Overhead rusted water main pipe running along the north catwalk
	var pipe_n := L.cylinder(holder, "north_main_pipe", Vector3(34.4, 2.6, -14.15), 0.34, 16.0, m.rust, false, 10)
	pipe_n.rotation.z = PI * 0.5
	# NE Descent Stair down to y = 0 near North Backwater & Pump House North Doorway
	L.staircase(holder, "ne_descent_stair", Vector3(41.4, MID_Y, -16.4), Vector3(41.4, 0.0, -24.2), 2.0, m.wet_stone, m.rust_dark)

	# 4. East Exterior Stair (y = 0 -> 3.0 -> 5.925) along Pump House East wall (strictly x <= 48.4)
	L.staircase(holder, "east_stair_lo", Vector3(47.15, 0.0, 7.2), Vector3(47.15, 3.0, 0.2), 1.8, m.wet_stone, m.rust_dark)
	L.box(holder, "east_landing_mid", Vector3(47.15, 2.85, -1.2), Vector3(2.2, 0.3, 2.8), m.wet_stone, true)
	L.box(holder, "east_landing_mid_rail", Vector3(48.18, 3.48, -1.2), Vector3(0.18, 0.96, 2.8), m.rust_dark, true)
	L.staircase(holder, "east_stair_hi", Vector3(47.15, 3.0, -2.6), Vector3(47.15, ROOF_Y, -9.2), 1.8, m.wet_stone, m.rust_dark)
	L.box(holder, "east_landing_top", Vector3(46.8, ROOF_Y - 0.15, -10.5), Vector3(2.8, 0.3, 2.6), m.wet_stone, true)
	L.box(holder, "east_landing_top_rail_e", Vector3(48.12, ROOF_Y + 0.48, -10.5), Vector3(0.18, 0.96, 2.6), m.rust_dark, true)
	L.box(holder, "east_landing_top_rail_n", Vector3(46.8, ROOF_Y + 0.48, -11.72), Vector3(2.6, 0.96, 0.18), m.rust_dark, true)

	# 5. High Aqueduct Pipe-Bridge (y = 5.925, z = -12.0, x = 25.4..37.3) -> Cistern Crown Loft
	_lift(L.box(holder, "pipe_bridge_deck", Vector3(31.35, ROOF_Y - 0.12, -12.0), Vector3(12.0, 0.24, 2.0), m.wood, true), 0.012, 0.02)
	L.box(holder, "pipe_bridge_rail_n", Vector3(31.35, ROOF_Y + 0.44, -12.94), Vector3(11.6, 0.88, 0.14), m.rust, true)
	L.box(holder, "pipe_bridge_rail_s", Vector3(31.35, ROOF_Y + 0.44, -11.06), Vector3(11.6, 0.88, 0.14), m.rust, true)
	var pipe_hi := L.cylinder(holder, "bridge_under_pipe", Vector3(31.35, ROOF_Y - 0.52, -12.0), 0.32, 12.2, m.rust, false, 10)
	pipe_hi.rotation.z = PI * 0.5

	# 6. Cistern Crown Loft (x 19.2..25.6, z -15.2..-11.0, top y = 5.925) — Optional Stash!
	# Underside at y = 5.705 -> 2.105 m clear headroom over the north back of the Cistern Platform.
	L.box(holder, "crown_loft_deck", Vector3(22.4, ROOF_Y - 0.11, -13.1), Vector3(6.4, 0.22, 4.2), m.wet_stone, true)
	for lx: float in [19.4, 25.4]:
		for lz: float in [-15.0, -11.2]:
			L.box(holder, "loft_col", Vector3(lx, (ROOF_Y + MID_Y) * 0.5 - 0.1, lz), Vector3(0.28, ROOF_Y - MID_Y - 0.2, 0.28), m.rust_dark, false)
	L.box(holder, "loft_parapet_w", Vector3(19.32, ROOF_Y + 0.55, -13.1), Vector3(0.24, 1.1, 4.2), m.brick, true)
	L.box(holder, "loft_parapet_n", Vector3(22.4, ROOF_Y + 0.55, -15.08), Vector3(6.4, 1.1, 0.24), m.brick, true)
	L.box(holder, "loft_parapet_s", Vector3(22.4, ROOF_Y + 0.55, -11.12), Vector3(6.4, 1.1, 0.24), m.brick, true)
	# Sloped corrugated tin lean-to overhead for atmosphere
	var lean_to := L.box(holder, "loft_lean_to", Vector3(21.2, ROOF_Y + 2.55, -13.1), Vector3(3.8, 0.16, 4.3), m.rust, false)
	lean_to.rotation.z = 0.12
	for px: float in [19.42, 22.98]:
		for pz: float in [-14.95, -11.25]:
			var under := ROOF_Y + 2.47 + (px - 21.2) * 0.12
			L.box(holder, "loft_post", Vector3(px, (ROOF_Y + 1.1 + under) * 0.5, pz), Vector3(0.12, under - ROOF_Y - 1.1, 0.12), m.wood, false)

	# Rotten Timber Barricade guarding the Stash Alcove
	if not st.broken.has(STASH_BAR_ID):
		L.add_rotten_barricade(game, STASH_BAR_POS, STASH_BAR_ID, Vector3(0.42, 2.25, 3.6), true)
		for b: RigidBody3D in game.breakables:
			if is_instance_valid(b) and str(b.get_meta("id", "")) == STASH_BAR_ID:
				rt.stash_bar = b
				# The battens go with the boards when the player breaks through.
				for side: float in [-1.0, 1.0]:
					L.box(b, "batten", Vector3(0.25, 0, side * 1.44), Vector3(0.09, 2.22, 0.16), m.wood, false)
				L.box(b, "brace", Vector3(0.25, 0, 0), Vector3(0.09, 0.19, 3.32), m.wood, false).rotation.x = 0.56
				break

	# Sluice-Keeper's Iron Strongbox (Optional Stash!)
	var chest := Node3D.new()
	chest.name = "SluiceKeeperCache"
	chest.position = STASH_POS
	holder.add_child(chest)
	L.box(chest, "chest_body", Vector3(0, 0.34, 0), Vector3(1.15, 0.68, 0.78), m.rust_dark, true)
	L.box(chest, "chest_band_l", Vector3(-0.36, 0.35, 0), Vector3(0.12, 0.72, 0.82), m.brass, false)
	L.box(chest, "chest_band_r", Vector3(0.36, 0.35, 0), Vector3(0.12, 0.72, 0.82), m.brass, false)
	var lid := Node3D.new()
	lid.name = "ChestLid"
	lid.position = Vector3(-0.56, 0.68, 0)
	chest.add_child(lid)
	L.box(lid, "lid_slab", Vector3(0.56, 0.08, 0), Vector3(1.18, 0.16, 0.82), m.rust, false)
	L.box(lid, "lid_clasp", Vector3(1.12, -0.02, 0), Vector3(0.1, 0.22, 0.18), m.brass, false)
	if stash_taken:
		lid.rotation.z = 1.35
	rt.stash_lid = lid
	var stash_light := _light(holder, STASH_POS + Vector3(0, 1.1, 0), Color("ffd875"), 0.0 if stash_taken else 2.0, 5.5)
	rt.stash_light = stash_light

	# Bonus pickups tucked beside the stash inside the loft
	game._pickup(STASH_POS + Vector3(0.4, 0.55, 1.15), "mana", "reach_pump_stash_mana")
	game._pickup(STASH_POS + Vector3(0.4, 0.55, -1.05), "green", "reach_pump_stash_green")


# =============================================================================
# Builders — Mire-Vortex Local Anomaly (STALKER-inspired Hazard / Weapon)
# =============================================================================

static func _build_anomaly(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var anom := Node3D.new()
	anom.name = "MireVortexAnomaly"
	anom.position = ANOMALY_POS
	holder.add_child(anom)
	rt.anomaly_node = anom

	# Concentric glowing ground rings (visual warning boundaries)
	var ring_inner := L.cylinder(anom, "anomaly_ring_in", Vector3(0, 0.05, 0), ANOMALY_TRIGGER_R, 0.03, m.anomaly_ring, false, 24)
	var ring_outer := L.cylinder(anom, "anomaly_ring_out", Vector3(0, 0.035, 0), ANOMALY_ENEMY_R, 0.02, m.anomaly_core, false, 28)
	var core := L.cylinder(anom, "anomaly_vortex_core", Vector3(0, 1.25, 0), 0.72, 2.4, m.anomaly_core, false, 14)
	rt.anomaly_ring_in = ring_inner
	rt.anomaly_ring_out = ring_outer
	rt.anomaly_core = core
	# The state still drives the plain materials. These read their colour from them.
	rt.anomaly_looks = [_mire(ring_inner, ANOMALY_TRIGGER_R, 0.0, 1.0), _mire(ring_outer, ANOMALY_ENEMY_R, 0.0, 0.5), _mire(core, 0.72, 2.4, 1.0)]

	# 8 hovering rusted iron fragments & bog stones orbiting lazily in midair
	for i in 8:
		var ang := float(i) * TAU / 8.0
		var rad := 1.05 + float(i % 3) * 0.52
		var h := 0.55 + float(i % 4) * 0.45
		var sz := 0.16 + float(i % 2) * 0.09
		var frag := L.box(
			anom,
			"orbit_debris_%d" % i,
			Vector3(cos(ang) * rad, h, sin(ang) * rad),
			Vector3(sz, sz * 0.75, sz * 1.2),
			m.rust if i % 2 == 0 else m.wet_stone,
			false
		)
		rt.anomaly_orbs.append({"node": frag, "ang": ang, "rad": rad, "h": h, "spd": 1.15 + float(i % 3) * 0.45})

	var al := _light(anom, Vector3(0, 1.5, 0), ANOMALY_IDLE_COL, 1.8, 9.5)
	rt.anomaly_light = al


static func _mire(body: Node3D, radius: float, tall: float, spin: float) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/reach_mire.gdshader")
	look.set_shader_parameter("radius", radius)
	look.set_shader_parameter("tall", tall)
	look.set_shader_parameter("spin", spin)
	(body.get_child(0) as MeshInstance3D).material_override = look
	return look


static func _paint_anomaly(rt: Dictionary) -> void:
	var looks: Array = rt.get("anomaly_looks", [])
	for i in looks.size():
		var source: StandardMaterial3D = rt.mats.anomaly_ring if i == 0 else rt.mats.anomaly_core
		looks[i].set_shader_parameter("tint", source.albedo_color)


# =============================================================================
# Builders — Enemies & Tactical Props
# =============================================================================

static func _build_enemies_and_props(game, _holder: Node3D, _st: Dictionary) -> void:
	for spec: Dictionary in ENEMY_SPAWNS:
		game._enemy(spec.pos, bool(spec.armored), str(spec.id), false, str(spec.kind))

	# Tactical breakable pots & explosive cask near the anomaly lane for STALKER bolt/pot play
	game._pot(Vector3(24.2, 0.0, 2.2), "reach_pump_pot_0", "mana")
	game._pot(Vector3(23.3, 0.0, 1.4), "reach_pump_pot_1", "green")
	game._pot(Vector3(31.2, 0.0, 8.6), "reach_pump_pot_2", "flask")
	game._pot(Vector3(39.4, 0.0, -9.2), "reach_pump_pot_3", "mana")
	L.add_explosive_cask(game, Vector3(25.2, 0.0, 2.6), "reach_pump_cask_0")
	L.add_explosive_cask(game, Vector3(31.6, 0.0, -7.8), "reach_pump_cask_1")


# =============================================================================
# Step — Storm Ambience, Machinery, Two Puzzle Solutions & Anomaly
# =============================================================================

static func _step_storm_ambience(game, rt: Dictionary, dt: float, phase: String, p: Vector3) -> void:
	var t := float(rt.time)
	var amp := 0.04 if phase == "calm" else (0.14 if phase == "warning" else 0.28)
	var freq := 1.6 if phase == "calm" else (3.4 if phase == "warning" else 5.8)
	for lamp: Variant in rt.sway_lamps:
		if is_instance_valid(lamp):
			(lamp as Node3D).rotation.z = sin(t * freq + float((lamp as Node3D).position.x)) * amp
			(lamp as Node3D).rotation.x = cos(t * freq * 0.78) * amp * 0.7

	var base_e := 1.9 if phase == "calm" else (2.75 if phase == "warning" else 3.25)
	var pulse := 0.15 if phase == "calm" else (0.65 if phase == "warning" else 0.45)
	for sl: Variant in rt.shelter_lights:
		if is_instance_valid(sl):
			(sl as OmniLight3D).light_energy = base_e + sin(t * (2.5 if phase == "calm" else 6.0)) * pulse

	if phase == "warning" and not bool(rt.storm_warned) and _in_district(p, 0.0):
		rt.storm_warned = true
		_sound(game, "wind_gust", Vector3(41.6, 4.0, 5.5), 0.92)
		if p.x < 37.2 or p.x > 46.0 or p.z < -12.8 or p.z > 5.8:
			_msg(game, "THE SKY TURNS IRON  ·  TAKE SHELTER UNDER THE PUMP HOUSE ROOF", 3.6)
	elif phase == "calm":
		rt.storm_warned = false

	if phase == "storm":
		rt.storm_creak_t = float(rt.storm_creak_t) - dt
		if float(rt.storm_creak_t) <= 0.0:
			rt.storm_creak_t = 6.5
			if _in_district(p, 4.0):
				_sound(game, "timber_groan", WHEEL_CENTER, 0.85)


static func _step_wheel_and_governor(rt: Dictionary, st: Dictionary, dt: float, phase: String) -> void:
	var freed := bool(st.get("wheel_freed", false)) or bool(st.get("reed_done", false))
	var target_spd := (1.55 if phase == "storm" else 1.15) if freed else 0.0
	rt.wheel_speed = move_toward(float(rt.wheel_speed), target_spd, dt * 1.1)

	var wheel: Node3D = rt.get("wheel")
	if is_instance_valid(wheel):
		if freed:
			rt.wheel_angle = fposmod(float(rt.wheel_angle) + float(rt.wheel_speed) * dt, TAU)
			wheel.rotation.x = float(rt.wheel_angle)
		else:
			# Strained metallic shudder against the jammed brake pawl
			var shudder_amp := 0.025 if phase == "calm" else 0.045
			wheel.rotation.x = sin(float(rt.time) * 5.2) * shudder_amp

	for g: Dictionary in rt.gears:
		var node: Node3D = g.get("node")
		if not is_instance_valid(node):
			continue
		var spin := float(rt.wheel_speed) * float(g.mult) * dt
		if g.axis == "x":
			node.rotation.x += spin
		else:
			node.rotation.y += spin

	# Sluice gate lift & counterweight pan depression animations
	var target_sluice := 1.0 if freed else 0.0
	rt.sluice_open = move_toward(float(rt.sluice_open), target_sluice, dt * 0.9)
	var gate: Node3D = rt.get("sluice_gate")
	if is_instance_valid(gate):
		gate.position.y = lerpf(9.1, 10.35, float(rt.sluice_open))

	var target_jaws := 1.0 if freed else 0.0
	rt.jaws_open = move_toward(float(rt.jaws_open), target_jaws, dt * 1.4)
	var jaws_t := float(rt.jaws_open)
	for j: Dictionary in rt.get("jaws", []):
		var jnode: Node3D = j.get("node")
		if is_instance_valid(jnode):
			var ang := float(j.ang)
			var r := lerpf(0.34, 0.72, jaws_t)
			jnode.position = REED_POS + Vector3(cos(ang) * r, lerpf(1.35, 1.72, jaws_t), sin(ang) * r)

	var reed_node: Node3D = rt.get("reed_node")
	if is_instance_valid(reed_node) and reed_node.visible:
		reed_node.rotation.y = float(rt.time) * (1.8 if freed else 0.35)
		reed_node.position.y = REED_POS.y + 1.38 + sin(float(rt.time) * 3.0) * (0.06 if freed else 0.015)

	var pan: Node3D = rt.get("pan")
	if is_instance_valid(pan):
		pan.position.y = PAN_POS.y - float(rt.pan_depth)


static func _step_puzzle_counterweight(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	if bool(st.get("wheel_freed", false)) or bool(st.get("reed_done", false)):
		if str(st.get("wheel_method", "")) == "counterweight":
			rt.pan_depth = move_toward(float(rt.pan_depth), 0.36, dt * 0.9)
		return

	var weighted := false
	for w_v: Variant in rt.weights:
		if not is_instance_valid(w_v):
			continue
		var w := w_v as RigidBody3D
		if game.get("held_body") == w:
			continue
		if _flat_dist(w.global_position, PAN_POS) < 1.38 and absf(w.global_position.y - (MID_Y + 0.6)) < 1.25:
			weighted = true
			break

	if weighted:
		rt.pan_depth = move_toward(float(rt.pan_depth), 0.36, dt * 1.2)
		rt.pan_hold = float(rt.pan_hold) + dt
		if float(rt.pan_hold) >= 0.22:
			_free_wheel(game, st, rt, "counterweight")
	else:
		rt.pan_hold = 0.0
		rt.pan_depth = move_toward(float(rt.pan_depth), 0.0, dt * 0.9)


static func _step_puzzle_brake(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("wheel_freed", false)) or bool(st.get("reed_done", false)):
		return

	# 1. Breakable wedge smashed via Axe / Arbalest / Repulse / Cinder / Grasp hurl
	if st.broken.has(BRAKE_WEDGE_ID) or (rt.has("brake_wedge") and not is_instance_valid(rt.brake_wedge)):
		_free_wheel(game, st, rt, "brake_release")
		return

	# 2. In-flight Frost / Arbalest / Cinder / Reflected bolts hitting near BRAKE_POS
	var bolts: Variant = game.get("bolts")
	if bolts is Array:
		for bolt: Variant in (bolts as Array).duplicate():
			if not bolt is Dictionary:
				continue
			var bnode: Node3D = (bolt as Dictionary).get("node")
			if not is_instance_valid(bnode):
				continue
			var bpos := bnode.global_position
			var bvel: Vector3 = (bolt as Dictionary).get("velocity", Vector3.ZERO)
			var next_pos := bpos + bvel * 0.06
			if _seg_dist(BRAKE_POS, bpos, next_pos) < 1.45:
				(bolts as Array).erase(bolt)
				bnode.queue_free()
				_free_wheel(game, st, rt, "brake_release")
				return

	# 3. Point-blank Frost impact light near BRAKE_POS
	for child: Node in game.level_root.get_children():
		if child is OmniLight3D and not child.has_meta("reach_pump_frost_seen"):
			var ol := child as OmniLight3D
			if ol.light_color.is_equal_approx(FROST_BLUE) and absf(ol.omni_range - 6.5) < 0.3:
				ol.set_meta("reach_pump_frost_seen", true)
				if ol.global_position.distance_to(BRAKE_POS) < 2.2:
					_free_wheel(game, st, rt, "brake_release")
					return

	# 4. Hurled physics object striking BRAKE_POS
	for w_v: Variant in rt.weights:
		if is_instance_valid(w_v):
			var w := w_v as RigidBody3D
			if w.global_position.distance_to(BRAKE_POS) < 1.55 and w.linear_velocity.length() > 4.0:
				_free_wheel(game, st, rt, "brake_release")
				return


static func _step_anomaly(game, st: Dictionary, rt: Dictionary, dt: float, phase: String, p: Vector3) -> void:
	var astate := str(rt.anomaly_state)
	var cool_dur := 3.6 if phase == "calm" else (2.4 if phase == "warning" else 1.4)
	var pull_r := ANOMALY_PULL_R + (0.85 if phase == "storm" else 0.0)
	var t := float(rt.time)

	# Visual animation of orbiting debris & glowing core
	var spin_mult := 1.0 if astate == "idle" else (4.2 if astate == "charge" else 0.35)
	var rad_mult := 1.0 if astate == "idle" else (lerpf(1.0, 0.38, clampf(float(rt.anomaly_timer) / ANOMALY_CHARGE_TIME, 0.0, 1.0)) if astate == "charge" else 1.25)
	for orb: Dictionary in rt.anomaly_orbs:
		var node: Node3D = orb.get("node")
		if not is_instance_valid(node):
			continue
		var ang := float(orb.ang) + t * float(orb.spd) * spin_mult
		var rad := float(orb.rad) * rad_mult
		var bob := sin(t * 2.6 + float(orb.ang)) * (0.22 if astate != "cooldown" else 0.05)
		node.position = Vector3(cos(ang) * rad, maxf(0.18, float(orb.h) + bob), sin(ang) * rad)
		node.rotation = Vector3(ang * 0.7, ang, ang * 0.5)

	var ring_mat: StandardMaterial3D = rt.mats.anomaly_ring
	var core_mat: StandardMaterial3D = rt.mats.anomaly_core
	var al: OmniLight3D = rt.get("anomaly_light")
	var core_node: Node3D = rt.get("anomaly_core")

	if astate == "idle":
		var base_col := ANOMALY_IDLE_COL if phase != "storm" else ANOMALY_IDLE_COL.lerp(ANOMALY_CHARGE_COL, 0.35)
		ring_mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, 0.52 + 0.14 * sin(t * 3.5))
		core_mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, 0.25)
		if is_instance_valid(al):
			al.light_color = base_col
			al.light_energy = (1.6 if phase == "calm" else 2.4) + 0.35 * sin(t * 4.5)
		if is_instance_valid(core_node):
			core_node.scale = Vector3.ONE * (0.95 + 0.08 * sin(t * 3.2))

		if _anomaly_triggered(game, rt, p):
			rt.anomaly_state = "charge"
			rt.anomaly_timer = 0.0
			_sound(game, "resonance_wave", ANOMALY_POS, 1.25)

	elif astate == "charge":
		rt.anomaly_timer = float(rt.anomaly_timer) + dt
		var k := clampf(float(rt.anomaly_timer) / ANOMALY_CHARGE_TIME, 0.0, 1.0)
		var col := ANOMALY_IDLE_COL.lerp(ANOMALY_CHARGE_COL, k)
		ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.88)
		core_mat.albedo_color = Color(col.r, col.g, col.b, 0.55)
		if is_instance_valid(al):
			al.light_color = col
			al.light_energy = lerpf(2.8, 6.2, k)
		if is_instance_valid(core_node):
			core_node.scale = Vector3(lerpf(1.0, 0.45, k), lerpf(1.0, 1.55, k), lerpf(1.0, 0.45, k))

		# Subtle vortex pull on nearby enemies (draws them deeper into the discharge!)
		var enemies: Variant = game.get("enemies")
		if enemies is Array:
			for e_v: Variant in enemies:
				if not is_instance_valid(e_v):
					continue
				var e := e_v as CharacterBody3D
				var d := _flat_dist(e.global_position, ANOMALY_POS)
				if d > 0.35 and d < pull_r and e.global_position.y < 2.5:
					var inward := Vector3(ANOMALY_POS.x - e.global_position.x, 0.0, ANOMALY_POS.z - e.global_position.z).normalized()
					e.velocity += inward * 14.0 * dt

		if float(rt.anomaly_timer) >= ANOMALY_CHARGE_TIME:
			_discharge_anomaly(game, st, rt, p)
			rt.anomaly_state = "cooldown"
			rt.anomaly_timer = cool_dur

	else:
		# Cooldown — safe window to cross the anomaly ring (STALKER bolt-throw payoff)
		rt.anomaly_timer = maxf(0.0, float(rt.anomaly_timer) - dt)
		ring_mat.albedo_color = Color(ANOMALY_COOL_COL.r, ANOMALY_COOL_COL.g, ANOMALY_COOL_COL.b, 0.24)
		core_mat.albedo_color = Color(ANOMALY_COOL_COL.r, ANOMALY_COOL_COL.g, ANOMALY_COOL_COL.b, 0.09)
		if is_instance_valid(al):
			al.light_color = ANOMALY_COOL_COL
			al.light_energy = 0.45
		if is_instance_valid(core_node):
			core_node.scale = Vector3(1.15, 0.4, 1.15)
		if float(rt.anomaly_timer) <= 0.0:
			rt.anomaly_state = "idle"


static func _anomaly_triggered(game, rt: Dictionary, p: Vector3) -> bool:
	# The chapter's iron button can discharge the vortex from the bank.
	if game.level_root.has_meta("reach"):
		var reach: Dictionary = game.level_root.get_meta("reach")
		if reach.flight > 0.0 and reach.button.position.distance_to(ANOMALY_POS + Vector3.UP) < ANOMALY_TRIGGER_R:
			return true
	# 1. Player stepped inside trigger ring at lowland height
	if int(game.hp) > 0 and p.y < 2.2 and _flat_dist(p, ANOMALY_POS) < ANOMALY_TRIGGER_R:
		return true

	# 2. Any enemy entered trigger ring
	var enemies: Variant = game.get("enemies")
	if enemies is Array:
		for e_v: Variant in enemies:
			if is_instance_valid(e_v):
				var e := e_v as CharacterBody3D
				if e.global_position.y < 2.4 and _flat_dist(e.global_position, ANOMALY_POS) < ANOMALY_TRIGGER_R:
					return true

	# 3. Any spell bolt passes through the anomaly (STALKER bolt-tripping!)
	var bolts: Variant = game.get("bolts")
	if bolts is Array:
		for bolt: Variant in (bolts as Array).duplicate():
			if not bolt is Dictionary:
				continue
			var bnode: Node3D = (bolt as Dictionary).get("node")
			if is_instance_valid(bnode) and bnode.global_position.distance_to(ANOMALY_POS + Vector3(0, 1.0, 0)) < ANOMALY_TRIGGER_R:
				return true

	# 4. Thrown / pushed physics bodies (pots, casks, ballast weights) entering the ring
	var bodies: Array = []
	if game.get("breakables") is Array:
		bodies.append_array(game.breakables)
	bodies.append_array(rt.weights)
	for b_v: Variant in bodies:
		if is_instance_valid(b_v) and b_v is RigidBody3D:
			var rb := b_v as RigidBody3D
			if game.get("held_body") == rb:
				continue
			if rb.global_position.y < 2.6 and _flat_dist(rb.global_position, ANOMALY_POS) < ANOMALY_TRIGGER_R:
				if rb.linear_velocity.length() > 1.2 or not rb.freeze:
					return true

	return false


static func _discharge_anomaly(game, st: Dictionary, rt: Dictionary, p: Vector3) -> void:
	_sound(game, "voltaic", ANOMALY_POS, 0.78)
	_sound(game, "impact_deep", ANOMALY_POS, 1.15)
	if game.has_method("_shockwave"):
		game._shockwave(ANOMALY_POS + Vector3(0, 0.25, 0), ANOMALY_CHARGE_COL, ANOMALY_ENEMY_R + 0.5)
	if game.has_method("_spell_impact"):
		game._spell_impact(ANOMALY_POS + Vector3(0, 1.1, 0), ANOMALY_IDLE_COL)
	if _flat_dist(p, ANOMALY_POS) < 12.0:
		game.camera_shake = maxf(float(game.get("camera_shake")), 0.26)

	# Heavy lethal blast against enemies lured/pushed into the anomaly
	var hit_enemies := 0
	var killed_enemies := 0
	var enemies: Variant = game.get("enemies")
	if enemies is Array:
		for e_v: Variant in (enemies as Array).duplicate():
			if not is_instance_valid(e_v):
				continue
			var e := e_v as CharacterBody3D
			if e.global_position.y > 2.8 or _flat_dist(e.global_position, ANOMALY_POS) > ANOMALY_ENEMY_R:
				continue
			hit_enemies += 1
			var away := Vector3(e.global_position.x - ANOMALY_POS.x, 0.0, e.global_position.z - ANOMALY_POS.z)
			away = away.normalized() if away.length() > 0.05 else Vector3.RIGHT
			e.velocity += away * 12.0 + Vector3.UP * 5.8
			e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 1.6))
			if e.get_meta("has_shield", false):
				CombatSystems.damage_executioner_shield(game, e, 120.0, away * 10.0 + Vector3.UP * 5.0)
			if game.has_method("_damage_enemy"):
				game._damage_enemy(e, ANOMALY_ENEMY_DMG, false)
			if not is_instance_valid(e) or not (enemies as Array).has(e):
				killed_enemies += 1

	if hit_enemies > 0:
		st["anomaly_kills"] = int(st.get("anomaly_kills", 0)) + maxi(1, killed_enemies)
		_banner(
			game,
			"MIRE-VORTEX KILL!" if killed_enemies > 0 else "MIRE-VORTEX SURGE!",
			ANOMALY_CHARGE_COL
		)

	# Dangerous to a careless player caught inside the core radius
	if int(game.hp) > 0 and p.y < 2.4 and _flat_dist(p, ANOMALY_POS) < ANOMALY_PLAYER_R:
		if game.has_method("_hurt"):
			game._hurt(ANOMALY_PLAYER_DMG, ANOMALY_POS, ANOMALY_IDLE_COL)
		var p_away := Vector3(p.x - ANOMALY_POS.x, 0.0, p.z - ANOMALY_POS.z)
		p_away = p_away.normalized() if p_away.length() > 0.05 else Vector3(-1, 0, 1).normalized()
		game.player.velocity += p_away * 7.0 + Vector3.UP * 2.5

	# Detonate nearby breakables/casks caught inside the vortex
	var breakables: Variant = game.get("breakables")
	if breakables is Array:
		for b_v: Variant in (breakables as Array).duplicate():
			if is_instance_valid(b_v) and b_v is RigidBody3D:
				var rb := b_v as RigidBody3D
				if rb != rt.get("brake_wedge") and rb != rt.get("stash_bar"):
					if rb.global_position.y < 2.5 and _flat_dist(rb.global_position, ANOMALY_POS) < ANOMALY_TRIGGER_R:
						if game.has_method("_smash_pot"):
							game._smash_pot(rb)


# =============================================================================
# State Transitions & Actions
# =============================================================================

static func _free_wheel(game, st: Dictionary, rt: Dictionary, method: String) -> void:
	if bool(st.get("wheel_freed", false)):
		return
	st["wheel_freed"] = true
	st["wheel_method"] = method

	# Remove the brake wedge cleanly if it still exists
	var wedge: Variant = rt.get("brake_wedge")
	if is_instance_valid(wedge):
		if game.get("breakables") is Array:
			game.breakables.erase(wedge)
		if not st.broken.has(BRAKE_WEDGE_ID):
			st.broken.append(BRAKE_WEDGE_ID)
		(wedge as Node).queue_free()
		rt.erase("brake_wedge")

	_sync_visuals(rt, st)
	_sound(game, "iron_release", WHEEL_CENTER, 0.92)
	_sound(game, "flood_rush", WHEEL_CENTER, 1.0)
	game.camera_shake = maxf(float(game.get("camera_shake")), 0.25)

	if method == "counterweight":
		_banner(game, "SLUICE GATE LIFTED  ·  WATER WHEEL FREE!", REED_CYAN)
		_msg(game, "THE GREAT WHEEL TURNS  ·  ENTER THE PUMP HOUSE TO CLAIM THE TUNING REED", 4.2)
	else:
		_banner(game, "BRAKE PAWL SHATTERED  ·  WATER WHEEL FREE!", REED_CYAN)
		_msg(game, "THE JAM SNAPS  ·  RESONANCE CASING UNLOCKED INSIDE THE PUMP HOUSE", 4.2)

	if game.has_method("_story_event"):
		game._story_event(
			"reach_pump_wheel_freed",
			"THE OLD SLUICE-PUMP WORKS",
			"The rusted water wheel broke free of its salt-crust lock and began turning again. Inside the brick pump house, the pressure jaws around the brass tuning reed have drawn back.",
			""
		)


static func _claim_reed(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("reed_done", false)):
		return
	st["reed_done"] = true
	st["wheel_freed"] = true
	_sync_visuals(rt, st)
	_sound(game, "pickup", REED_POS, 1.05)
	_sound(game, "bell", REED_POS, 1.38)
	_banner(game, "TUNING REED RECOVERED!", REED_CYAN)
	if game.has_method("_story_event"):
		game._story_event(
			"reach_pump_reed",
			"THE BRASS TUNING REED",
			"Drawn warm from the pump house governor. Its tines hum softly whenever the Grey Reach wind rises — the northern listening station can finally be tuned.",
			"TUNING REED CLAIMED  ·  HEAD NORTH TO THE LISTENING STATION"
		)
	else:
		_msg(game, "TUNING REED CLAIMED  ·  HEAD NORTH TO THE LISTENING STATION", 4.2)


static func _claim_stash(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("pump_stash", false)):
		return
	st["pump_stash"] = true
	_sync_visuals(rt, st)
	game.max_hp = int(game.max_hp) + 15
	game.hp = mini(int(game.max_hp), int(game.hp) + 40)
	game.flasks = int(game.flasks) + 1
	game.mana = int(game.max_mana)
	game.green_mana = mini(int(game.max_mana), int(game.green_mana) + 45)
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	_sound(game, "key_turn", STASH_POS, 1.1)
	_sound(game, "pickup", STASH_POS, 1.0)
	_banner(game, "SLUICE-KEEPER'S CACHE (+15 MAX HP, +1 FLASK)", Color("ffd875"))
	if game.has_method("_story_event"):
		game._story_event(
			"reach_pump_stash",
			"SLUICE-KEEPER'S CACHE",
			"Tucked beneath the cistern lean-to: spare oil, surgical bandages, and a brass-backed tally card. 'When the storm rolls in off the Reach, hold inside the brick hall. Never trust the green rings in the mud — toss a pot ahead of your boots.'",
			"CACHE LOOTED  ·  +15 MAX HP & +1 HEALING FLASK"
		)


static func _recall_weight(game, rt: Dictionary) -> void:
	if rt.weights.is_empty():
		return
	var w: Variant = rt.weights[0]
	if is_instance_valid(w):
		var rb := w as RigidBody3D
		if game.get("held_body") == rb:
			game.held_body = null
			rb.gravity_scale = 1.0
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		rb.global_position = WEIGHT_TOP_START
	_sound(game, "chain_strain", RECALL_POS, 1.05)
	_msg(game, "BALLAST WEIGHT WINCHED BACK TO THE PLATFORM", 2.4)


static func _read_logbook(game, st: Dictionary) -> void:
	st["pump_log_read"] = true
	_sound(game, "pickup", LOG_POS, 0.85)
	if game.has_method("_story_event"):
		game._story_event(
			"reach_pump_log",
			"SLUICE-KEEPER'S FIELD LOG",
			"Intake IV seized solid last thaw. Two ways to break her loose: drop a cast-iron ballast onto the west cistern pan to flood the flume, or climb to the pump-house roof and shatter the salt-welded brake wedge up on the north rim. Keep clear of the Mire-Vortex in the western mud — throw a clay pot to trip it safe, or drive the drowned straight into its teeth. When the storm warns, get under the vaulted pump-house roof.",
			"LOG READ  ·  FREE THE WHEEL VIA WEST PAN OR ROOF BRAKE"
		)
	else:
		_msg(game, "LOG: WEIGHT THE WEST PAN OR SHATTER THE UPPER WHEEL BRAKE", 3.8)


static func _step_entry_beat(game, st: Dictionary, p: Vector3) -> void:
	if bool(st.get("pump_entered", false)):
		return
	if _in_district(p, -0.5):
		st["pump_entered"] = true
		_sound(game, "wind_gust", p, 0.88)
		if game.has_method("_story_event"):
			game._story_event(
				"reach_pump_enter",
				"EAST PUMPING WORKS · INTAKE IV",
				"Beyond the city wall the lowlands swallow everything slowly. The great rusted water wheel stands dead beside the brick pump house, while a pale eddy of suspended silt hums in the rain-puddles.",
				"OLD PUMP WORKS  ·  FREE THE WATER WHEEL FOR THE TUNING REED"
			)


static func _sync_visuals(rt: Dictionary, st: Dictionary) -> void:
	var reed_done := bool(st.get("reed_done", false))
	var freed := bool(st.get("wheel_freed", false)) or reed_done
	var stash_taken := bool(st.get("pump_stash", false))

	var stream: Node3D = rt.get("water_stream")
	if is_instance_valid(stream):
		stream.visible = freed

	var brake_arm: Node3D = rt.get("brake_arm")
	if is_instance_valid(brake_arm):
		brake_arm.rotation.z = -0.95 if freed else 0.0

	var brake_light: OmniLight3D = rt.get("brake_light")
	if is_instance_valid(brake_light):
		brake_light.light_energy = 0.0 if freed else 1.8

	var reed_node: Node3D = rt.get("reed_node")
	if is_instance_valid(reed_node):
		reed_node.visible = not reed_done

	var reed_light: OmniLight3D = rt.get("reed_light")
	if is_instance_valid(reed_light):
		reed_light.light_color = REED_CYAN if freed else AMBER
		reed_light.light_energy = 0.6 if reed_done else (2.4 if freed else 1.2)

	var lid: Node3D = rt.get("stash_lid")
	if is_instance_valid(lid):
		lid.rotation.z = 1.35 if stash_taken else 0.0

	var sl: OmniLight3D = rt.get("stash_light")
	if is_instance_valid(sl):
		sl.light_energy = 0.0 if stash_taken else 2.0


# =============================================================================
# Helpers
# =============================================================================

static func _add_sway_lantern(parent: Node3D, rt: Dictionary, pos: Vector3, m: Dictionary, energy: float, reach: float) -> void:
	var pivot := Node3D.new()
	pivot.name = "SwayLantern"
	pivot.position = pos + Vector3(0, 0.7, 0)
	parent.add_child(pivot)
	L.cylinder(pivot, "chain", Vector3(0, -0.35, 0), 0.025, 0.7, m.rust_dark, false, 6)
	L.box(pivot, "cage", Vector3(0, -0.75, 0), Vector3(0.28, 0.38, 0.28), m.amber_lit, false)
	L.box(pivot, "cap", Vector3(0, -0.54, 0), Vector3(0.38, 0.08, 0.38), m.rust_dark, false)
	var light := _light(pivot, Vector3(0, -0.82, 0), AMBER, energy, reach)
	rt.sway_lamps.append(pivot)
	rt.shelter_lights.append(light)


static func _light(parent: Node3D, pos: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	parent.add_child(l)
	return l


## Two decks that meet at one height flicker. This raises the drawn deck a hair and leaves the walk surface alone.
static func _lift(deck: Node3D, up: float, trim := 0.0) -> void:
	var look := deck.get_child(0) as MeshInstance3D
	look.position.y += up
	look.scale.z = 1.0 - trim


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


static func _in_district(p: Vector3, margin: float = 0.0) -> bool:
	return (
		p.x >= X_MIN - margin
		and p.x <= X_MAX + margin
		and p.z >= Z_MIN - margin
		and p.z <= Z_MAX + margin
	)


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _seg_dist(pt: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.00001:
		return pt.distance_to(a)
	var t := clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return pt.distance_to(a + ab * t)


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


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
