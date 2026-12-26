extends RefCounted

## CHAPTER VI — THE REGISTER (HUB: THE RECEIVING FLOOR)
##
## A grand, terrifying infernal press cathedral and horseshoe combat arena
## (x = -22..22, z = -22..22, y = 0) overlooking a non-collision industrial hell
## skyline strictly outside the playable chapter bounds (x = -24..82, z = -86..60).
##
## Spatial contract:
##   * Hub floor: x -22..22, z -22..22, y = 0.
##   * South opening: x -4..4 at z = 22 (from Garden / personal lift).
##   * East opening:  z -4..4 at x = 22 (to The Red Indexes).
##   * North opening: x -4..4 at z = -22 (to The Walking Press).
##   * Clear center axis: x -3..3 unobstructed from z = -22 to z = 22 (parent
##     places The Last Word at (0, 0, 15)).
##   * No progression gates; parent provides connecting gangways/gates, ammo
##     slugs, music, and checkpoints.
##
## Gameplay contract:
##   * Static build(game, root: Node3D, st: Dictionary)
##   * Static step(game, st: Dictionary, delta: float)
##   * State uses game._state() under "ch6_register" and st.get() defaults.
##   * First rush starts when st.word_taken becomes true (6 rushers, 2 ranged,
##     1 armoured anchor; elevated shooter above first rush; visible chute
##     reinforcements as player advances).
##   * Second ambush starts when st.index_done is true and player returns to
##     the Receiving Floor (reversed supply train refills marked bins and
##     deploys the crossover downhill charge ramp).
##   * Supplies: 3 brass flasks (inside rail) + 6 mana pickups (3 blue, 3 green
##     split across outside rail and east siding), distinct from furnace light,
##     left in place at full capacity, refilled on index_done and chain breaks.
##   * Combat feel: max 1 simultaneous ranged windup, telegraphed press lanes
##     (sound, raised teeth, floor markings), close-kill recovery, catch grates.

const L = preload("res://scripts/level_builder.gd")
const Visuals = preload("res://scripts/visuals.gd")
const RegisterStream = preload("res://scripts/chapters/register_stream.gd")

const CHAPTER_ID := "ch6_register"
const META := "register_floor"
const VISTA_NODE_NAME := "industrial_hell_vista"

# Hub footprint & architectural constants
const HUB_MIN := -22.0
const HUB_MAX := 22.0
const WALL_H := 14.0
const CROSSOVER_Y := 4.4
const CROSSOVER_Z := -9.5
const PLAYABLE_BOUNDS := Rect2(-24.0, -86.0, 106.0, 146.0) # x -24..82, z -86..60

# Press lane cycle timings (seconds)
const PRESS_PERIOD := 7.6
const PRESS_WARN_AT := 4.8
const PRESS_SLAM_AT := 6.2
const PRESS_RISE_AT := 6.55
const PRESS_ENEMY_DMG := 95
const PRESS_PLAYER_DMG := 22

# Combat tuning
const MAX_RANGED_WINDUPS := 1
const CLOSE_KILL_DIST := 4.6
const PICKUP_RADIUS := 1.85
const RETURN_MARGIN := 20.5

# Palette (furnace hell contrasted with crisp brass, cyan, emerald, and pale moon)
const FURNACE_RED := Color("ff5824")
const FURNACE_EMBER := Color("ff8c38")
const CLERESTORY_AMBER := Color("ffd49a")
const MOON_GLASS := Color("bfe2ff")
const SUPPLY_BRASS := Color("ffe494")
const SUPPLY_BLUE := Color("3ceeff")
const SUPPLY_GREEN := Color("38ff88")

# Visible collector chutes (world position, outward yaw, spawn position)
const CHUTES := [
	{"name": "nw", "pos": Vector3(-13.5, 0.0, -20.5), "yaw": 0.0, "spawn": Vector3(-12.5, 0.0, -17.5)},
	{"name": "ne", "pos": Vector3(13.5, 0.0, -20.5), "yaw": 0.0, "spawn": Vector3(12.5, 0.0, -17.5)},
	{"name": "w", "pos": Vector3(-20.4, 0.0, -3.5), "yaw": PI * 0.5, "spawn": Vector3(-18.0, 0.0, -3.5)},
	{"name": "e", "pos": Vector3(20.4, 0.0, 9.5), "yaw": -PI * 0.5, "spawn": Vector3(18.0, 0.0, 9.5)},
]

# First rush roster (6 rushers + 2 ranged + 1 armoured anchor = 9 total)
const RUSH_INITIAL := [
	{"id": "rf_r1_rush_0", "pos": Vector3(-1.8, 0.0, -2.5), "armored": false, "kind": "shrieker", "chute": -1},
	{"id": "rf_r1_rush_1", "pos": Vector3(1.8, 0.0, -3.2), "armored": false, "kind": "shrieker", "chute": -1},
	{"id": "rf_r1_rush_2", "pos": Vector3(-1.4, 0.0, -6.2), "armored": false, "kind": "shrieker", "chute": -1},
	{"id": "rf_r1_rush_3", "pos": Vector3(1.6, 0.0, -6.8), "armored": false, "kind": "shrieker", "chute": -1},
	{"id": "rf_r1_rng_0", "pos": Vector3(3.6, CROSSOVER_Y + 0.05, CROSSOVER_Z), "armored": false, "kind": "acolyte", "chute": -1},
]

const RUSH_REINFORCE := [
	{"id": "rf_r1_rush_4", "pos": Vector3(-18.0, 0.0, -3.5), "armored": false, "kind": "shrieker", "chute": 2},
	{"id": "rf_r1_rush_5", "pos": Vector3(18.0, 0.0, 9.5), "armored": false, "kind": "shrieker", "chute": 3},
	{"id": "rf_r1_rng_1", "pos": Vector3(-5.2, CROSSOVER_Y + 0.05, CROSSOVER_Z), "armored": false, "kind": "acolyte", "chute": 0},
	{"id": "rf_r1_heavy_0", "pos": Vector3(-12.5, 0.0, -17.5), "armored": true, "kind": "executioner", "chute": 0},
]

# Second ambush roster (on index_done + player return: 4 rushers + 2 ranged + 2 heavy = 8 total)
const AMBUSH_INITIAL := [
	{"id": "rf_r2_heavy_0", "pos": Vector3(-4.8, 0.0, -4.5), "armored": true, "kind": "ash_sentinel", "chute": 0},
	{"id": "rf_r2_heavy_1", "pos": Vector3(6.2, 0.0, -14.5), "armored": true, "kind": "executioner", "chute": 1},
	{"id": "rf_r2_rng_0", "pos": Vector3(-4.4, CROSSOVER_Y + 0.05, CROSSOVER_Z), "armored": false, "kind": "acolyte", "chute": 0},
	{"id": "rf_r2_rng_1", "pos": Vector3(4.4, CROSSOVER_Y + 0.05, CROSSOVER_Z), "armored": false, "kind": "acolyte", "chute": 1},
	{"id": "rf_r2_rush_0", "pos": Vector3(-18.0, 0.0, -3.5), "armored": false, "kind": "shrieker", "chute": 2},
	{"id": "rf_r2_rush_1", "pos": Vector3(-12.5, 0.0, -17.5), "armored": false, "kind": "shrieker", "chute": 0},
]

const AMBUSH_REINFORCE := [
	{"id": "rf_r2_rush_2", "pos": Vector3(12.5, 0.0, -17.5), "armored": false, "kind": "shrieker", "chute": 1},
	{"id": "rf_r2_rush_3", "pos": Vector3(18.0, 0.0, 9.5), "armored": false, "kind": "shrieker", "chute": 3},
]

# Marked supply bins: 3 flasks (inside rail) + 6 mana (3 blue, 3 green across outside rail & east siding)
const SUPPLY_BINS := [
	{"base_id": "rf_sup_flask_0", "kind": "flask", "pos": Vector3(-11.6, 0.9, 12.2), "route": "inside_rail"},
	{"base_id": "rf_sup_flask_1", "kind": "flask", "pos": Vector3(-11.6, 0.9, 2.5), "route": "inside_rail"},
	{"base_id": "rf_sup_flask_2", "kind": "flask", "pos": Vector3(-11.6, 0.9, -15.0), "route": "inside_rail"},
	{"base_id": "rf_sup_mana_0", "kind": "mana", "pos": Vector3(-18.4, 0.9, 12.2), "route": "outside_rail"},
	{"base_id": "rf_sup_green_0", "kind": "green", "pos": Vector3(-18.4, 0.9, 2.5), "route": "outside_rail"},
	{"base_id": "rf_sup_mana_1", "kind": "mana", "pos": Vector3(-18.4, 0.9, -15.5), "route": "outside_rail"},
	{"base_id": "rf_sup_green_1", "kind": "green", "pos": Vector3(16.8, 0.9, 13.5), "route": "east_siding"},
	{"base_id": "rf_sup_mana_2", "kind": "mana", "pos": Vector3(16.8, 0.9, 5.2), "route": "east_siding"},
	{"base_id": "rf_sup_green_2", "kind": "green", "pos": Vector3(16.8, 0.9, -15.5), "route": "east_siding"},
]

# Two flanking press lanes (strictly outside x -3..3 center axis)
const PRESS_LANE_SPECS := [
	{"name": "west_press_lane", "rect": Rect2(-7.8, 2.8, 2.8, 8.8), "phase": 0.0, "nudge_x": -3.8},
	{"name": "east_press_lane", "rect": Rect2(5.0, 2.8, 2.8, 8.8), "phase": 3.8, "nudge_x": 3.8},
]


# =============================================================================
# Public Contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"word_taken": false,
		"index_done": false,
		"floor_rush_started": false,
		"floor_rush_reinforce": false,
		"floor_rush_cleared": false,
		"floor_ambush_started": false,
		"floor_ambush_reinforce": false,
		"floor_ambush_cleared": false,
		"floor_supply_wave": 0,
		"floor_chains_seen": 0,
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	_ensure_base_arrays(st)
	var m: Dictionary = game.mats
	var index_done: bool = bool(st.get("index_done", false))
	var word_taken: bool = bool(st.get("word_taken", false))
	var supply_wave: int = int(st.get("floor_supply_wave", 1 if index_done else 0))
	if index_done and supply_wave < 1:
		supply_wave = 1
		st["floor_supply_wave"] = supply_wave

	var rewarded := {}
	for dead_id: Variant in st.get("dead", []):
		rewarded[str(dead_id)] = true

	var data: Dictionary = {
		"time": 0.0,
		"press_lanes": [],
		"chutes": [],
		"supply_bins": [],
		"supply_wave": supply_wave,
		"chains_seen": maxi(int(st.get("floor_chains_seen", 0)), _chain_break_count(st)),
		"index_applied": index_done,
		"shutter_open": word_taken or bool(st.get("floor_rush_started", false)),
		"shutter_t": 1.0 if (word_taken or bool(st.get("floor_rush_started", false))) else 0.0,
		"charge_t": 1.0 if index_done else 0.0,
		"train_t": 1.0 if index_done else 0.0,
		"bells": [],
		"vista_rams": [],
		"furnace_lights": [],
		"tracked_enemies": {},
		"rewarded_kills": rewarded,
		"shutter_left": null,
		"shutter_right": null,
		"seraphina_light": null,
		"charge_deck": null,
		"charge_chevrons": [],
		"relief_car": null,
		"relief_steam": [],
		"mats": _make_local_materials(game),
	}
	root.set_meta(META, data)

	_configure_environment(game)
	_build_shell_and_portals(game, root, m, data)
	_build_horseshoe_and_ceiling(game, root, m, data)
	_build_crossover_and_ramps(game, root, m, data, index_done)
	_build_supply_train_and_bins(game, root, st, m, data, index_done)
	_build_press_lanes(game, root, m, data)
	_build_collector_chutes(game, root, m, data)
	_build_seraphina_vitrine(game, root, m, data)
	_build_inscriptions(game)
	_build_industrial_hell_vista(root, m, data)
	RegisterStream.build(game, root, st)

	# Resume any encounter already in progress on reload (respecting st.dead).
	if bool(st.get("floor_rush_started", false)):
		_spawn_roster(game, st, data, RUSH_INITIAL, false)
		if bool(st.get("floor_rush_reinforce", false)):
			_spawn_roster(game, st, data, RUSH_REINFORCE, false)
	if bool(st.get("floor_ambush_started", false)):
		_spawn_roster(game, st, data, AMBUSH_INITIAL, false)
		if bool(st.get("floor_ambush_reinforce", false)):
			_spawn_roster(game, st, data, AMBUSH_REINFORCE, false)

	_sync_tracked_enemies(game, data)


static func step(game, st: Dictionary, delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return
	if not game.level_root.has_meta(META):
		return
	if int(game.hp) <= 0 or _ui_paused(game):
		return

	_ensure_base_arrays(st)
	var data: Dictionary = game.level_root.get_meta(META)
	var dt := clampf(delta, 0.0, 0.1)
	data["time"] = float(data.get("time", 0.0)) + dt
	var t: float = float(data["time"])

	_step_encounters(game, st, data)
	_step_ranged_windup_limit(game)
	_step_close_kill_recovery(game, st, data)
	_step_supplies(game, st, data, dt, t)
	_step_press_lanes(game, data, dt)
	_step_chutes(data, dt)
	_step_index_return_machinery(game, st, data, dt)
	_step_atmosphere(data, t, dt)
	RegisterStream.step(game, st, dt)


# =============================================================================
# Environment & Local Materials
# =============================================================================

static func _configure_environment(game) -> void:
	var env: Variant = game.get("world_env")
	if not (env is Environment) or not is_instance_valid(env):
		return
	var e := env as Environment
	e.fog_enabled = true
	e.fog_light_color = Color("5a1e16")
	e.fog_density = 0.011
	e.volumetric_fog_albedo = Color("7a3022")
	e.volumetric_fog_density = 0.016
	e.ambient_light_color = Color("bfa09a")
	e.ambient_light_energy = 0.68
	if e.sky != null and e.sky.sky_material is ShaderMaterial:
		var sky := e.sky.sky_material as ShaderMaterial
		sky.set_shader_parameter("zenith", Color("16080c"))
		sky.set_shader_parameter("horizon", Color("d8471c"))
		sky.set_shader_parameter("corona", Color("ff8c38"))
		sky.set_shader_parameter("moon_strength", 0.0)


static func _make_local_materials(game) -> Dictionary:
	var soot := StandardMaterial3D.new()
	soot.albedo_color = Color("1f1b1e")
	soot.roughness = 0.92
	soot.metallic = 0.35

	var furnace_glow := StandardMaterial3D.new()
	furnace_glow.albedo_color = Color("ff6c2b")
	furnace_glow.emission_enabled = true
	furnace_glow.emission = Color("ff581c")
	furnace_glow.emission_energy_multiplier = 2.6

	var tooth_idle := StandardMaterial3D.new()
	tooth_idle.albedo_color = Color("444a50")
	tooth_idle.metallic = 0.85
	tooth_idle.roughness = 0.42

	var tooth_hot := StandardMaterial3D.new()
	tooth_hot.albedo_color = Color("ff6a26")
	tooth_hot.emission_enabled = true
	tooth_hot.emission = Color("ff4c18")
	tooth_hot.emission_energy_multiplier = 3.0
	tooth_hot.metallic = 0.55

	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.70, 0.86, 0.98, 0.32)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.metallic = 0.25
	glass.emission_enabled = true
	glass.emission = MOON_GLASS
	glass.emission_energy_multiplier = 0.45

	var flask_brass := StandardMaterial3D.new()
	flask_brass.albedo_color = Color("f7d778")
	flask_brass.metallic = 0.90
	flask_brass.roughness = 0.22
	flask_brass.emission_enabled = true
	flask_brass.emission = SUPPLY_BRASS
	flask_brass.emission_energy_multiplier = 1.15

	var blue_gem := StandardMaterial3D.new()
	blue_gem.albedo_color = SUPPLY_BLUE
	blue_gem.roughness = 0.12
	blue_gem.metallic = 0.15
	blue_gem.emission_enabled = true
	blue_gem.emission = SUPPLY_BLUE
	blue_gem.emission_energy_multiplier = 2.4

	var green_gem := StandardMaterial3D.new()
	green_gem.albedo_color = SUPPLY_GREEN
	green_gem.roughness = 0.14
	green_gem.metallic = 0.15
	green_gem.emission_enabled = true
	green_gem.emission = SUPPLY_GREEN
	green_gem.emission_energy_multiplier = 2.2

	var chute_lamp_idle: StandardMaterial3D = game._material(Color("a07442"), true)
	chute_lamp_idle.emission_energy_multiplier = 0.9
	var chute_lamp_alert: StandardMaterial3D = game._material(Color("ff3a1a"), true)
	chute_lamp_alert.emission_energy_multiplier = 3.2

	var chevron_off: StandardMaterial3D = game._material(Color("4c4238"), false)
	var chevron_on: StandardMaterial3D = game._material(Color("ffd072"), true)
	chevron_on.emission_energy_multiplier = 2.2

	return {
		"soot": soot,
		"furnace_glow": furnace_glow,
		"tooth_idle": tooth_idle,
		"tooth_hot": tooth_hot,
		"glass": glass,
		"flask_brass": flask_brass,
		"blue_gem": blue_gem,
		"green_gem": green_gem,
		"chute_idle": chute_lamp_idle,
		"chute_alert": chute_lamp_alert,
		"chevron_off": chevron_off,
		"chevron_on": chevron_on,
	}


# =============================================================================
# Shell, Perimeter, Three Open Portals & Clear Center Axis
# =============================================================================

static func _build_shell_and_portals(game, root: Node3D, m: Dictionary, data: Dictionary) -> void:
	var lm: Dictionary = data.mats
	# Main walkable Receiving Floor slab: x -22..22, z -22..22, top y = 0.0.
	L.slab(root, "receiving_floor_slab", Rect2(HUB_MIN, HUB_MIN, 44.0, 44.0), 0.0, m.floor, 1.0)

	# Central processional aisle markings (x -3..3 stays 100% clear of obstacles).
	L.box(root, "center_aisle_runner", Vector3(0.0, 0.012, 0.0), Vector3(5.6, 0.024, 43.4), m.basalt, false)
	for side: float in [-1.0, 1.0]:
		L.box(root, "axis_brass_rail", Vector3(side * 3.15, 0.022, 0.0), Vector3(0.14, 0.036, 43.6), m.brass, false)
	var cross_ties: Array[Transform3D] = []
	for i in range(-10, 11):
		var z := float(i) * 2.0
		cross_ties.append(Transform3D(Basis.from_scale(Vector3(5.9, 0.018, 0.16)), Vector3(0.0, 0.018, z)))
	L.instances(root, "aisle_cross_ties", BoxMesh.new(), m.iron, cross_ties)

	# Ceremonial weapon medallion at (0, 0, 15) — non-colliding, clear for parent weapon placement.
	L.cylinder(root, "last_word_ring_outer", Vector3(0.0, 0.018, 15.0), 2.15, 0.028, m.brass, false, 24)
	L.cylinder(root, "last_word_ring_inner", Vector3(0.0, 0.022, 15.0), 1.65, 0.028, m.basalt, false, 24)
	# Flanking low braziers outside x +-4 so the south opening and x +-3 axis stay spotless.
	for side: float in [-1.0, 1.0]:
		var bp := Vector3(side * 4.9, 0.0, 15.0)
		L.cylinder(root, "entry_brazier_base", bp + Vector3.UP * 0.45, 0.42, 0.9, m.iron, true, 10)
		L.cylinder(root, "entry_brazier_coal", bp + Vector3.UP * 0.96, 0.34, 0.18, m.ember, false, 10)
		game._light(bp + Vector3.UP * 1.5, CLERESTORY_AMBER, 3.2, 11.0)

	# Catch grates along far east/west furnace vents and under crossover (walkable solid floor underneath).
	for side: float in [-1.0, 1.0]:
		L.box(root, "vent_ember_trough", Vector3(side * 20.1, 0.004, 0.0), Vector3(1.4, 0.008, 36.0), lm.furnace_glow, false)
		L.iron_grate_floor(root, Vector3(side * 20.1, 0.01, -11.5), Vector2(1.5, 13.0), m.iron)
		L.iron_grate_floor(root, Vector3(side * 20.1, 0.01, 11.5), Vector2(1.5, 13.0), m.iron)

	# --- SOUTH WALL (z = 21.5): opening x -4..4 completely clear (from Garden / personal lift) ---
	for side: float in [-1.0, 1.0]:
		L.box(root, "south_wall", Vector3(side * 13.0, WALL_H * 0.5, 21.5), Vector3(18.0, WALL_H, 1.0), m.dark)
		L.box(root, "south_jamb", Vector3(side * 4.55, 3.7, 21.5), Vector3(0.9, 7.4, 1.4), m.stone)
		L.box(root, "south_jamb_trim", Vector3(side * 4.08, 3.7, 21.1), Vector3(0.12, 7.4, 0.5), m.brass, false)
	L.box(root, "south_lintel", Vector3(0.0, 10.6, 21.5), Vector3(8.0, 6.8, 1.0), m.dark)
	L.box(root, "south_crown", Vector3(0.0, 7.35, 21.2), Vector3(9.8, 0.55, 1.3), m.brass, false)
	_plaque(root, Vector3(0.0, 7.35, 20.45), PI, "GARDEN LIFT  ·  RECEIVING FLOOR", CLERESTORY_AMBER, m)

	# --- NORTH WALL (z = -21.5): opening x -4..4 completely clear (to Walking Press) ---
	for side: float in [-1.0, 1.0]:
		L.box(root, "north_wall", Vector3(side * 13.0, WALL_H * 0.5, -21.5), Vector3(18.0, WALL_H, 1.0), m.dark)
		L.box(root, "north_jamb", Vector3(side * 4.55, 3.9, -21.5), Vector3(0.9, 7.8, 1.5), m.stone)
		L.box(root, "north_jamb_trim", Vector3(side * 4.08, 3.9, -21.1), Vector3(0.14, 7.8, 0.55), m.brass, false)
		# Stamping relief target bays flanking the north portal ("The wall behind them is a perfect target").
		L.box(root, "stamp_target_bay", Vector3(side * 7.4, 3.4, -20.85), Vector3(4.6, 6.4, 0.32), m.stone, false)
		L.box(root, "stamp_target_frame_t", Vector3(side * 7.4, 6.55, -20.68), Vector3(4.9, 0.28, 0.26), m.brass, false)
		L.box(root, "stamp_target_frame_b", Vector3(side * 7.4, 0.22, -20.68), Vector3(4.9, 0.24, 0.26), m.brass, false)
		_plaque(root, Vector3(side * 7.4, 6.55, -20.48), 0.0, "DEPARTED", FURNACE_EMBER, m)
	L.box(root, "north_lintel", Vector3(0.0, 10.8, -21.5), Vector3(8.0, 6.4, 1.0), m.dark)
	L.box(root, "north_crown", Vector3(0.0, 7.75, -21.2), Vector3(10.0, 0.65, 1.4), m.brass, false)
	L.vaulted_rib(root, Vector3(0.0, 7.6, -20.8), 9.4, 3.8, m.basalt, m.brass)
	_plaque(root, Vector3(0.0, 7.75, -20.38), 0.0, "THE WALKING PRESS  ·  NAVE", FURNACE_EMBER, m)

	# --- EAST WALL (x = 21.5): opening z -4..4 completely clear (to The Red Indexes) ---
	for side: float in [-1.0, 1.0]:
		L.box(root, "east_wall", Vector3(21.5, WALL_H * 0.5, side * 13.0), Vector3(1.0, WALL_H, 18.0), m.dark)
		L.box(root, "east_jamb", Vector3(21.5, 3.7, side * 4.55), Vector3(1.4, 7.4, 0.9), m.stone)
		L.box(root, "east_jamb_trim", Vector3(21.1, 3.7, side * 4.08), Vector3(0.5, 7.4, 0.12), m.brass, false)
	L.box(root, "east_lintel", Vector3(21.5, 10.6, 0.0), Vector3(1.0, 6.8, 8.0), m.dark)
	L.box(root, "east_crown", Vector3(21.2, 7.35, 0.0), Vector3(1.3, 0.55, 9.8), m.brass, false)
	_plaque(root, Vector3(20.45, 7.35, 0.0), -PI * 0.5, "THE RED INDEXES", FURNACE_EMBER, m)
	game._light(Vector3(19.2, 4.2, 0.0), FURNACE_RED, 3.8, 13.0)

	# --- WEST WALL (x = -21.5): panoramic iron-grate clerestory overlooking Industrial Hell Vista ---
	L.box(root, "west_parapet", Vector3(-21.5, 1.15, 0.0), Vector3(1.0, 2.3, 44.0), m.basalt)
	L.box(root, "west_parapet_coping", Vector3(-21.35, 2.34, 0.0), Vector3(1.25, 0.16, 43.8), m.brass, false)
	L.box(root, "west_upper_frieze", Vector3(-21.5, 12.9, 0.0), Vector3(1.0, 2.2, 44.0), m.dark)
	# Transparent invisible solid barrier across west window openings so player cannot fall into vista.
	var west_barrier := StaticBody3D.new()
	west_barrier.name = "west_window_barrier"
	west_barrier.position = Vector3(-21.5, 7.0, 0.0)
	west_barrier.collision_layer = L.LAYER_WORLD
	west_barrier.collision_mask = 0
	var wb_col := CollisionShape3D.new()
	var wb_shape := BoxShape3D.new()
	wb_shape.size = Vector3(0.8, 10.0, 44.0)
	wb_col.shape = wb_shape
	west_barrier.add_child(wb_col)
	root.add_child(west_barrier)
	# Rhythmic Gothic foundry window piers & wrought-iron mullions framing the hellish vista.
	var mullions: Array[Transform3D] = []
	for z_pier: float in [-21.0, -13.0, -5.0, 3.0, 11.0, 21.0]:
		L.box(root, "west_window_pier", Vector3(-21.4, 7.0, z_pier), Vector3(1.3, 14.0, 1.35), m.stone, false)
		L.box(root, "west_pier_cap", Vector3(-21.25, 11.75, z_pier), Vector3(1.55, 0.35, 1.55), m.brass, false)
	for i in range(-19, 20, 2):
		if absf(float(i) - -13.0) < 0.9 or absf(float(i) - -5.0) < 0.9 or absf(float(i) - 3.0) < 0.9 or absf(float(i) - 11.0) < 0.9:
			continue
		mullions.append(Transform3D(Basis.from_scale(Vector3(0.14, 9.6, 0.14)), Vector3(-21.5, 7.1, float(i))))
	L.instances(root, "west_window_mullions", BoxMesh.new(), m.iron, mullions)
	# Warm crimson vista spill lights along the western clerestory.
	for z_glow: float in [-13.0, 0.0, 13.0]:
		data.furnace_lights.append(game._light(Vector3(-19.0, 5.2, z_glow), FURNACE_RED, 4.2, 16.0))


# =============================================================================
# Horseshoe Arcade, Vaulted Nave Ribs, Chained Bells & Overhead Gantries
# =============================================================================

static func _build_horseshoe_and_ceiling(game, root: Node3D, m: Dictionary, data: Dictionary) -> void:
	# Monumental nave arcade piers at x = +-9.4 leaving wide open arches between wings.
	for side: float in [-1.0, 1.0]:
		for z_p: float in [-17.0, -4.8, 4.8, 16.5]:
			var foot := Vector3(side * 9.4, 0.0, z_p)
			L.cylinder(root, "nave_pier", foot + Vector3.UP * 6.8, 0.62, 13.6, m.stone, true, 10)
			L.pier_trim(root, foot, 0.64, 13.6, m)
			L.box(root, "pier_plinth", foot + Vector3.UP * 0.25, Vector3(1.55, 0.5, 1.55), m.basalt)
		# High arcade entablature connecting piers overhead (y = 11.4, leaving y = 0..10.6 wide open).
		L.box(root, "arcade_beam", Vector3(side * 9.4, 11.6, 0.0), Vector3(1.1, 1.1, 42.0), m.basalt, false)
		L.box(root, "arcade_trim", Vector3(side * 9.4, 11.0, 0.0), Vector3(1.3, 0.18, 42.0), m.brass, false)
		# Overhead crane rails carrying giant red-hot type blocks.
		L.box(root, "gantry_rail", Vector3(side * 15.2, 12.2, 0.0), Vector3(0.45, 0.55, 41.5), m.iron, false)

	# Soaring pointed Gothic-foundry ribs spanning the central nave at y = 11.4..17.6.
	for z_rib: float in [-17.0, -4.8, 4.8, 16.5]:
		L.vaulted_rib(root, Vector3(0.0, 11.4, z_rib), 18.8, 6.2, m.basalt, m.brass)

	# High steel roof tie-beams (open industrial rafters so furnace sky glows through).
	for z_tie: float in [-14.0, -7.0, 0.0, 7.0, 14.0]:
		L.box(root, "nave_truss", Vector3(0.0, 13.8, z_tie), Vector3(42.5, 0.48, 0.55), m.iron, false)

	# Three colossal chained cathedral bells hanging high in the nave rafters (animated sway).
	for i in 3:
		var bz := -14.0 + float(i) * 14.0
		var bx := -5.4 if i % 2 == 0 else 5.4
		var pivot := Node3D.new()
		pivot.name = "nave_bell_%d" % i
		pivot.position = Vector3(bx, 14.6, bz)
		root.add_child(pivot)
		L.hanging_chain(pivot, Vector3.ZERO, Vector3(0.0, -3.2, 0.0), 0.14, m.iron)
		L.cone(pivot, "bell_crown", Vector3(0.0, -3.6, 0.0), 0.72, 0.34, 0.75, m.brass, 14)
		L.cone(pivot, "bell_skirt", Vector3(0.0, -4.45, 0.0), 1.38, 0.72, 1.05, m.brass, 16)
		L.cylinder(pivot, "bell_rim", Vector3(0.0, -5.0, 0.0), 1.44, 0.16, m.copper, false, 16)
		L.cylinder(pivot, "bell_clapper", Vector3(0.0, -5.25, 0.0), 0.18, 0.85, m.iron, false, 8)
		data.bells.append({"node": pivot, "phase": float(i) * 2.1, "amp": 0.055 + float(i) * 0.012})

	# Suspended glowing red-hot type blocks on overhead crane chains (far above floor).
	for spec: Array in [
		[Vector3(-14.8, 9.6, -3.2), Vector3(1.8, 1.4, 2.2)],
		[Vector3(14.8, 9.8, -14.2), Vector3(1.9, 1.5, 2.0)],
		[Vector3(14.8, 9.5, 13.0), Vector3(1.8, 1.4, 2.1)],
	]:
		var pos: Vector3 = spec[0]
		var sz: Vector3 = spec[1]
		L.hanging_chain(root, pos + Vector3.UP * 4.2, pos + Vector3.UP * (sz.y * 0.5), 0.1, m.iron)
		L.box(root, "hanging_type_block", pos, sz, m.basalt, false)
		L.box(root, "type_hot_face", pos + Vector3(0.0, -sz.y * 0.52, 0.0), Vector3(sz.x * 0.82, 0.16, sz.z * 0.82), data.mats.furnace_glow, false)

	# Crisp overhead navigation lighting along the central aisle & wings.
	for z_l: float in [-16.0, -3.5, 8.5]:
		game._light(Vector3(0.0, 8.6, z_l), CLERESTORY_AMBER, 4.4, 18.0)
	game._light(Vector3(14.5, 7.0, 12.0), CLERESTORY_AMBER, 3.0, 14.0)
	game._light(Vector3(14.5, 7.0, -14.0), CLERESTORY_AMBER, 3.0, 14.0)


# =============================================================================
# Elevated Crossover, Two Ramps & Downhill Charge Deck (on index_done)
# =============================================================================

static func _build_crossover_and_ramps(game, root: Node3D, m: Dictionary, data: Dictionary, index_done: bool) -> void:
	# Central elevated crossover spanning x = -8.4..+8.4 at z = -11.4..-7.6, top y = 4.4.
	# Underside sits at y = 4.04 so the x -3..3 ground aisle has >4m vertical headroom.
	L.slab(root, "crossover_deck", Rect2(-8.4, CROSSOVER_Z - 1.9, 16.8, 3.8), CROSSOVER_Y, m.iron, 0.36)
	L.iron_grate_floor(root, Vector3(0.0, CROSSOVER_Y + 0.01, CROSSOVER_Z), Vector2(16.2, 3.3), m.iron)

	# Catch grates directly beneath the crossover on the solid ground floor.
	L.iron_grate_floor(root, Vector3(0.0, 0.01, CROSSOVER_Z), Vector2(15.6, 3.6), m.iron)

	# Support columns outside the press lanes and outside x +-3 (at x = +-8.1).
	for sx: float in [-8.1, 8.1]:
		for sz: float in [CROSSOVER_Z - 1.6, CROSSOVER_Z + 1.6]:
			L.cylinder(root, "crossover_col", Vector3(sx, CROSSOVER_Y * 0.5 - 0.15, sz), 0.34, CROSSOVER_Y - 0.3, m.iron, true, 10)
			L.cylinder(root, "crossover_cap", Vector3(sx, CROSSOVER_Y - 0.42, sz), 0.48, 0.22, m.brass, false, 10)

	# Low non-obstructing brass edge curbs & corner lanterns on the crossover.
	for sz: float in [CROSSOVER_Z - 1.82, CROSSOVER_Z + 1.82]:
		L.box(root, "crossover_curb", Vector3(0.0, CROSSOVER_Y + 0.18, sz), Vector3(16.6, 0.28, 0.16), m.brass, false)
	for sx: float in [-4.2, 4.2]:
		var lp := Vector3(sx, CROSSOVER_Y + 0.5, CROSSOVER_Z + 1.75)
		L.cylinder(root, "crossover_post", lp, 0.1, 1.0, m.iron, false, 8)
		L.cylinder(root, "crossover_lamp", lp + Vector3.UP * 0.56, 0.16, 0.32, m.ember, false, 8)
	game._light(Vector3(0.0, CROSSOVER_Y + 2.4, CROSSOVER_Z), CLERESTORY_AMBER, 3.4, 14.0)

	# Two smooth walkable ramps rising from the West and East wings up to the Crossover (y 0 -> 4.4).
	# Both run east-west at z = -9.5, keeping the East Opening (z -4..4) and West/East outer avenues clear.
	L.staircase(
		root,
		"crossover_ramp_west",
		Vector3(-16.4, 0.0, CROSSOVER_Z),
		Vector3(-8.4, CROSSOVER_Y, CROSSOVER_Z),
		2.8,
		m.iron,
		m.brass
	)
	L.staircase(
		root,
		"crossover_ramp_east",
		Vector3(16.4, 0.0, CROSSOVER_Z),
		Vector3(8.4, CROSSOVER_Y, CROSSOVER_Z),
		2.8,
		m.iron,
		m.brass
	)

	# Downhill Charge Deck: hinges down from the west shoulder of the crossover (x = -6.4, z = -7.6 -> 0.6)
	# when st.index_done is true, turning the old crossover into a downhill charge while keeping x -3..3 clear!
	var charge_holder := Node3D.new()
	charge_holder.name = "downhill_charge_deck"
	charge_holder.position = Vector3(-6.4, CROSSOVER_Y, CROSSOVER_Z + 1.9)
	root.add_child(charge_holder)

	var start_local := Vector3.ZERO
	var end_local := Vector3(0.0, -CROSSOVER_Y, 8.2)
	var span := end_local - start_local
	var horiz := Vector2(span.x, span.z).length()
	var length := span.length()
	var slope := -atan2(span.y, horiz)

	var ramp_body := StaticBody3D.new()
	ramp_body.name = "charge_deck_body"
	ramp_body.position = span * 0.5 - Vector3(0.0, 0.18, 0.0)
	ramp_body.rotation.x = slope
	ramp_body.collision_layer = L.LAYER_WORLD if index_done else 0
	ramp_body.collision_mask = 0
	charge_holder.add_child(ramp_body)

	var vis := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(2.4, 0.36, length + 0.35)
	vis.mesh = bmesh
	vis.material_override = m.iron
	ramp_body.add_child(vis)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 0.36, length + 0.35)
	col.shape = shape
	ramp_body.add_child(col)

	for side: float in [-1.0, 1.0]:
		L.box(ramp_body, "charge_trim", Vector3(side * 1.18, 0.24, 0.0), Vector3(0.14, 0.18, length + 0.3), m.brass, false)

	var chevrons: Array = []
	for i in 4:
		var t_c := (float(i) + 0.5) / 4.0
		var cz := (t_c - 0.5) * length
		var chev := L.box(
			ramp_body,
			"charge_chevron_%d" % i,
			Vector3(0.0, 0.20, cz),
			Vector3(1.1, 0.04, 0.22),
			data.mats.chevron_on if index_done else data.mats.chevron_off,
			false
		)
		chevrons.append(chev.get_child(0))

	charge_holder.visible = index_done
	data["charge_deck"] = charge_holder
	data["charge_body"] = ramp_body
	data["charge_chevrons"] = chevrons


# =============================================================================
# Ruptured Supply Train & Marked Supply Bins (Brass Flasks, Blue & Green Mana)
# =============================================================================

static func _build_supply_train_and_bins(game, root: Node3D, st: Dictionary, m: Dictionary, data: Dictionary, index_done: bool) -> void:
	# Double iron rails in the West Wing: Inside Rail (x = -11.6, flasks) & Outside Rail (x = -18.4, mana).
	var rails: Array[Transform3D] = []
	var sleepers: Array[Transform3D] = []
	for rx: float in [-11.6, -18.4]:
		for off: float in [-0.55, 0.55]:
			rails.append(Transform3D(Basis.from_scale(Vector3(0.12, 0.07, 40.8)), Vector3(rx + off, 0.035, 0.0)))
		for i in range(-19, 20, 2):
			sleepers.append(Transform3D(Basis.from_scale(Vector3(1.6, 0.04, 0.22)), Vector3(rx, 0.02, float(i))))
	L.instances(root, "supply_rails", BoxMesh.new(), m.iron, rails)
	L.instances(root, "supply_sleepers", BoxMesh.new(), m.timber, sleepers)

	# Two ruptured supply train shells between inside & outside rails (wide passages on all 4 sides).
	_build_train_car(root, "ruptured_car_south", Vector3(-15.0, 0.0, 10.5), 6.4, 0.09, m, data)
	_build_train_car(root, "ruptured_car_north", Vector3(-15.0, 0.0, -16.2), 5.0, -0.07, m, data)

	# Relief hopper car on the north-west inside rail (surges forward onto floor when index_done triggers).
	var relief := Node3D.new()
	relief.name = "relief_supply_car"
	relief.position = Vector3(-11.6, 0.0, -18.8 if index_done else -20.2)
	root.add_child(relief)
	L.box(relief, "relief_chassis", Vector3(0.0, 0.42, 0.0), Vector3(1.65, 0.55, 2.3), m.iron, false)
	L.box(relief, "relief_hopper", Vector3(0.0, 1.05, 0.0), Vector3(1.45, 0.72, 1.9), m.brass, false)
	L.cylinder(relief, "relief_headlamp", Vector3(0.0, 0.95, 1.15), 0.22, 0.14, data.mats.flask_brass, false, 12).rotation.x = PI * 0.5
	var s_jet := L.add_steam_jet(relief, Vector3(0.0, 1.5, -0.4), Vector3(0.0, 1.0, 0.25), Color(0.95, 0.85, 0.72, 0.42))
	s_jet.emitting = index_done
	data["relief_car"] = relief
	data["relief_steam"] = [s_jet]

	# Marked supply bins (3 brass flasks + 3 blue mana + 3 green mana).
	var wave: int = int(data.supply_wave)
	var taken: Array = st.get("taken", [])
	for spec: Dictionary in SUPPLY_BINS:
		var pos: Vector3 = spec.pos
		var kind: String = spec.kind
		var base_id: String = spec.base_id
		var item_id := _supply_id(base_id, wave)
		var bin_root := Node3D.new()
		bin_root.name = "supply_bin_" + base_id
		bin_root.position = Vector3(pos.x, 0.0, pos.z)
		root.add_child(bin_root)

		var accent: Material = (
			data.mats.flask_brass if kind == "flask"
			else (data.mats.blue_gem if kind == "mana" else data.mats.green_gem)
		)
		# Physical riveted supply bin cradle (non-colliding low platform so movement never snags).
		L.box(bin_root, "bin_base", Vector3(0.0, 0.14, 0.0), Vector3(1.05, 0.28, 1.05), m.iron, false)
		L.box(bin_root, "bin_trim", Vector3(0.0, 0.29, 0.0), Vector3(1.12, 0.08, 1.12), accent, false)

		var pickup_vis := _build_supply_pickup_mesh(bin_root, kind, m, data.mats)
		pickup_vis.position = Vector3(0.0, pos.y, 0.0)
		var available: bool = not taken.has(item_id)
		pickup_vis.visible = available

		data.supply_bins.append({
			"base_id": base_id,
			"item_id": item_id,
			"kind": kind,
			"pos": pos,
			"route": spec.route,
			"node": pickup_vis,
			"available": available,
			"phase": pos.x * 0.4 + pos.z * 0.3,
		})


static func _build_train_car(root: Node3D, car_name: String, pos: Vector3, length: float, tilt: float, m: Dictionary, data: Dictionary) -> void:
	# Clean box collider on base chassis so movement stays smooth around the car.
	var body := L.box(root, car_name, pos + Vector3(0.0, 1.25, 0.0), Vector3(2.9, 2.5, length), m.basalt, true)
	# Ruptured outer ribcage & tilted upper iron plates (decorative, non-colliding).
	var shell := Node3D.new()
	shell.name = car_name + "_rupture"
	shell.position = Vector3(0.0, 0.1, 0.0)
	shell.rotation.z = tilt
	body.add_child(shell)
	for side: float in [-1.0, 1.0]:
		L.box(shell, "car_rib_band", Vector3(side * 1.48, 0.45, 0.0), Vector3(0.16, 0.28, length + 0.1), m.brass, false)
		L.box(shell, "car_rib_bot", Vector3(side * 1.48, -0.85, 0.0), Vector3(0.18, 0.24, length + 0.1), m.iron, false)
		for k in [-0.36, 0.0, 0.36]:
			L.box(shell, "car_strut", Vector3(side * 1.5, 0.0, k * length), Vector3(0.14, 2.55, 0.22), m.iron, false)
	# Torn furnace glow inside the ruptured shell.
	L.box(shell, "car_core_glow", Vector3(0.0, -0.35, 0.0), Vector3(2.98, 0.48, length * 0.46), data.mats.furnace_glow, false)
	# Torn roof beam jutting skyward.
	var roof := L.box(shell, "car_torn_roof", Vector3(0.15, 1.38, 0.0), Vector3(2.7, 0.18, length * 0.78), m.iron, false)
	roof.rotation.z = tilt * 1.8


static func _build_supply_pickup_mesh(parent: Node3D, kind: String, m: Dictionary, lm: Dictionary) -> Node3D:
	var holder := Node3D.new()
	holder.name = "pickup_" + kind
	parent.add_child(holder)
	if kind == "flask":
		# Distinct gleaming brass alembic flask (unmistakable against red furnace light).
		L.cylinder(holder, "flask_body", Vector3.ZERO, 0.23, 0.46, lm.flask_brass, false, 8)
		L.cone(holder, "flask_shoulder", Vector3(0.0, 0.31, 0.0), 0.23, 0.10, 0.18, lm.flask_brass, 8)
		L.cylinder(holder, "flask_neck", Vector3(0.0, 0.44, 0.0), 0.09, 0.12, m.brass, false, 8)
		L.cylinder(holder, "flask_collar", Vector3(0.0, 0.02, 0.0), 0.30, 0.06, m.brass, false, 12)
	elif kind == "mana":
		# Tall faceted electric-cyan double-pyramid crystal in an iron halo.
		L.cone(holder, "mana_top", Vector3(0.0, 0.24, 0.0), 0.26, 0.02, 0.48, lm.blue_gem, 6)
		L.cone(holder, "mana_bot", Vector3(0.0, -0.24, 0.0), 0.02, 0.26, 0.48, lm.blue_gem, 6)
		L.cylinder(holder, "mana_ring", Vector3.ZERO, 0.34, 0.05, lm.blue_gem, false, 12)
	else:
		# Tall vivid emerald hexagonal spindle crystal with twin brass bands.
		L.cylinder(holder, "green_prism", Vector3.ZERO, 0.20, 0.62, lm.green_gem, false, 6)
		L.cone(holder, "green_cap_t", Vector3(0.0, 0.40, 0.0), 0.20, 0.02, 0.20, lm.green_gem, 6)
		L.cone(holder, "green_cap_b", Vector3(0.0, -0.40, 0.0), 0.02, 0.20, 0.20, lm.green_gem, 6)
		L.cylinder(holder, "green_band", Vector3(0.0, 0.16, 0.0), 0.27, 0.05, m.brass, false, 8)
		L.cylinder(holder, "green_band_b", Vector3(0.0, -0.16, 0.0), 0.27, 0.05, m.brass, false, 8)
	return holder


# =============================================================================
# Telegraphed Press Lanes (Sound, Raised Teeth, Floor Markings & Platens)
# =============================================================================

static func _build_press_lanes(game, root: Node3D, m: Dictionary, data: Dictionary) -> void:
	var lm: Dictionary = data.mats
	for spec: Dictionary in PRESS_LANE_SPECS:
		var rect: Rect2 = spec.rect
		var center := Vector3(rect.get_center().x, 0.0, rect.get_center().y)
		var lane_node := Node3D.new()
		lane_node.name = spec.name
		lane_node.position = center
		root.add_child(lane_node)

		# Floor markings: recessed dark iron press bed + hazard rails + stamped brass chevrons.
		L.box(lane_node, "lane_bed", Vector3(0.0, 0.014, 0.0), Vector3(rect.size.x, 0.024, rect.size.y), lm.soot, false)
		var stripes: Array = []
		for sx: float in [-rect.size.x * 0.48, rect.size.x * 0.48]:
			var st_node := L.box(lane_node, "lane_stripe", Vector3(sx, 0.028, 0.0), Vector3(0.16, 0.026, rect.size.y), lm.tooth_idle, false)
			stripes.append(st_node.get_child(0))
		for k in range(-3, 4):
			var mark := L.box(lane_node, "lane_mark", Vector3(0.0, 0.024, float(k) * 1.25), Vector3(rect.size.x * 0.68, 0.016, 0.18), m.brass, false)
			stripes.append(mark.get_child(0))

		# Animated raised iron type-teeth along both sides of the lane.
		var teeth_holder := Node3D.new()
		teeth_holder.name = "raised_teeth"
		teeth_holder.position = Vector3(0.0, -0.22, 0.0)
		lane_node.add_child(teeth_holder)
		var tooth_meshes: Array = []
		for sx: float in [-rect.size.x * 0.44, rect.size.x * 0.44]:
			for k in range(-4, 5):
				var tooth := L.box(teeth_holder, "press_tooth", Vector3(sx, 0.0, float(k) * 0.96), Vector3(0.24, 0.42, 0.32), lm.tooth_idle, false)
				tooth_meshes.append(tooth.get_child(0))

		# Overhead stamping platen suspended from massive hydraulic piston rods (non-colliding to avoid traps).
		var platen := Node3D.new()
		platen.name = "press_platen"
		platen.position = Vector3(0.0, 5.6, 0.0)
		lane_node.add_child(platen)
		L.box(platen, "platen_head", Vector3.ZERO, Vector3(rect.size.x * 0.94, 0.9, rect.size.y * 0.94), m.basalt, false)
		L.box(platen, "platen_face", Vector3(0.0, -0.48, 0.0), Vector3(rect.size.x * 0.88, 0.16, rect.size.y * 0.88), m.brass, false)
		for rz: float in [-2.6, 2.6]:
			L.cylinder(platen, "piston_rod", Vector3(0.0, 4.2, rz), 0.28, 7.6, m.iron, false, 10)
			L.cylinder(platen, "piston_collar", Vector3(0.0, 0.6, rz), 0.44, 0.34, m.brass, false, 10)

		var warn_light: OmniLight3D = game._light(center + Vector3.UP * 1.4, FURNACE_RED, 0.0, 9.5)

		data.press_lanes.append({
			"name": spec.name,
			"rect": rect,
			"center": center,
			"nudge_x": float(spec.nudge_x),
			"cycle_t": float(spec.phase),
			"state": "idle",
			"warned": false,
			"slammed": false,
			"teeth": teeth_holder,
			"tooth_meshes": tooth_meshes,
			"stripes": stripes,
			"platen": platen,
			"light": warn_light,
		})


# =============================================================================
# Visible Collector Chutes & Seraphina Under Glass
# =============================================================================

static func _build_collector_chutes(game, root: Node3D, m: Dictionary, data: Dictionary) -> void:
	for spec: Dictionary in CHUTES:
		var holder := Node3D.new()
		holder.name = "collector_chute_" + str(spec.name)
		holder.position = spec.pos
		holder.rotation.y = float(spec.yaw)
		root.add_child(holder)

		# Heavy riveted foundry chute housing & sloped iron discharge slide.
		L.box(holder, "chute_throat", Vector3(0.0, 2.6, -0.15), Vector3(2.8, 3.6, 0.9), m.basalt, false)
		L.box(holder, "chute_mouth_glow", Vector3(0.0, 1.8, 0.26), Vector3(2.1, 2.4, 0.14), data.mats.furnace_glow, false)
		var slide := L.box(holder, "chute_slide", Vector3(0.0, 0.42, 0.85), Vector3(2.3, 0.18, 1.45), m.iron, false)
		slide.rotation.x = 0.26
		for sx: float in [-1.25, 1.25]:
			L.box(holder, "chute_jamb", Vector3(sx, 1.9, 0.35), Vector3(0.28, 3.6, 0.6), m.iron, false)
		L.box(holder, "chute_lintel", Vector3(0.0, 3.65, 0.4), Vector3(3.0, 0.45, 0.72), m.brass, false)

		# Animated hinged iron hatch flap that swings up when collectors pour out.
		var hatch_pivot := Node3D.new()
		hatch_pivot.name = "chute_hatch_pivot"
		hatch_pivot.position = Vector3(0.0, 3.3, 0.42)
		holder.add_child(hatch_pivot)
		L.box(hatch_pivot, "chute_hatch", Vector3(0.0, -1.15, 0.0), Vector3(2.2, 2.3, 0.16), m.iron, false)

		var lamp := L.cylinder(holder, "chute_beacon", Vector3(0.0, 4.15, 0.52), 0.22, 0.46, data.mats.chute_idle, false, 10)
		var light: OmniLight3D = game._light(spec.pos + Vector3.UP * 3.8, FURNACE_RED, 0.8, 8.0)

		data.chutes.append({
			"name": spec.name,
			"pos": spec.pos,
			"spawn": spec.spawn,
			"hatch": hatch_pivot,
			"lamp": lamp.get_child(0),
			"light": light,
			"open_timer": 0.0,
		})


static func _build_seraphina_vitrine(game, root: Node3D, m: Dictionary, data: Dictionary) -> void:
	# High south clerestory gallery (z = 20.7, y = 10.6): Seraphina under glass overlooking the floor.
	var vitrine := Node3D.new()
	vitrine.name = "seraphina_vitrine"
	vitrine.position = Vector3(0.0, 10.6, 20.65)
	root.add_child(vitrine)

	# Pale moonlit conservatory alcove behind glass.
	L.box(vitrine, "vitrine_recess", Vector3(0.0, 0.0, 0.25), Vector3(4.6, 3.2, 0.16), m.stone, false)
	L.box(vitrine, "vitrine_glass", Vector3(0.0, 0.0, -0.08), Vector3(4.4, 3.0, 0.08), data.mats.glass, false)
	for sx: float in [-2.3, -1.1, 1.1, 2.3]:
		L.box(vitrine, "vitrine_muntin", Vector3(sx, 0.0, -0.14), Vector3(0.14, 3.2, 0.16), m.brass, false)
	for sy: float in [-1.55, 1.55]:
		L.box(vitrine, "vitrine_rail", Vector3(0.0, sy, -0.14), Vector3(4.8, 0.22, 0.22), m.brass, false)

	# Silhouette of Seraphina at her writing desk under moonlit glass.
	L.box(vitrine, "vitrine_desk", Vector3(0.0, -0.95, 0.12), Vector3(2.2, 0.72, 0.45), m.timber, false)
	L.cylinder(vitrine, "seraphina_figure", Vector3(0.0, -0.15, 0.16), 0.26, 1.25, m.dark, false, 8)
	L.cylinder(vitrine, "seraphina_head", Vector3(0.0, 0.68, 0.16), 0.17, 0.34, m.ash, false, 8)
	L.cylinder(vitrine, "vitrine_lamp", Vector3(0.72, -0.45, 0.1), 0.12, 0.36, m.mana, false, 8)

	# Twin brass shutters that part once the first rush begins, opening the sightline to Seraphina.
	var shutter_open: bool = bool(data.shutter_open)
	var sl := L.box(vitrine, "vitrine_shutter_l", Vector3(-3.3 if shutter_open else -1.15, 0.0, -0.22), Vector3(2.25, 3.05, 0.14), m.iron, false)
	var sr := L.box(vitrine, "vitrine_shutter_r", Vector3(3.3 if shutter_open else 1.15, 0.0, -0.22), Vector3(2.25, 3.05, 0.14), m.iron, false)
	var s_light: OmniLight3D = game._light(Vector3(0.0, 10.6, 19.6), MOON_GLASS, 3.8 if shutter_open else 0.4, 15.0)
	data["shutter_left"] = sl
	data["shutter_right"] = sr
	data["seraphina_light"] = s_light


static func _build_inscriptions(game) -> void:
	game._inscription(
		Vector3(-9.5, 0.0, 18.0),
		"THE RECEIVING TALLY",
		"THREE THOUSAND ELEVEN ENTRIES. Every unanswered roll call casts a collector in the chutes below. When the press stamps DEPARTED, the iron steps out wearing the name."
	)
	game._inscription(
		Vector3(11.8, 0.0, 17.5),
		"SUPPLY TRAIN MANIFEST",
		"INSIDE RAIL: ALCHEMICAL FLASKS. OUTSIDE RAIL AND EAST SIDING: BLUE AND GREEN CHARGES. Reverse the Red Index governor to send the relief car back onto the receiving floor."
	)


# =============================================================================
# Industrial Hell Vista (Strictly Non-Collision, Outside x -24..82, z -86..60)
# =============================================================================

static func _build_industrial_hell_vista(root: Node3D, m: Dictionary, data: Dictionary) -> void:
	var vista := Node3D.new()
	vista.name = VISTA_NODE_NAME
	root.add_child(vista)

	var lm: Dictionary = data.mats
	var rng := RandomNumberGenerator.new()
	rng.seed = 301106

	# Four vast non-collision molten slag seas framing the perimeter OUTSIDE x -24..82, z -86..60.
	L.box(vista, "vista_slag_west", Vector3(-102.0, -24.0, -15.0), Vector3(136.0, 0.4, 240.0), m.slag, false)   # x -170..-34
	L.box(vista, "vista_slag_east", Vector3(148.0, -24.0, -15.0), Vector3(116.0, 0.4, 240.0), m.slag, false)    # x 90..206
	L.box(vista, "vista_slag_north", Vector3(29.0, -24.0, -142.0), Vector3(260.0, 0.4, 92.0), m.slag, false)    # z -188..-96
	L.box(vista, "vista_slag_south", Vector3(29.0, -24.0, 114.0), Vector3(260.0, 0.4, 92.0), m.slag, false)     # z 68..160

	var tower_frames: Array[Transform3D] = []
	var chimney_frames: Array[Transform3D] = []
	var ember_slits: Array[Transform3D] = []
	var brass_hoops: Array[Transform3D] = []
	var truss_frames: Array[Transform3D] = []

	# 1. WEST FURNACE ABYSS (x <= -38, hero skyline visible through the panoramic west clerestory).
	for i in 22:
		var z := -115.0 + float(i) * 9.8 + rng.randf_range(-2.2, 2.2)
		var x := rng.randf_range(-108.0, -40.0)
		var w := rng.randf_range(5.0, 10.5)
		var d := rng.randf_range(5.0, 10.5)
		var h := rng.randf_range(42.0, 92.0)
		var base_y := -24.0
		tower_frames.append(Transform3D(Basis.from_scale(Vector3(w, h, d)), Vector3(x, base_y + h * 0.5, z)))
		# Glowing furnace throat on top of tower.
		ember_slits.append(Transform3D(Basis.from_scale(Vector3(w * 0.72, 1.4, d * 0.72)), Vector3(x, base_y + h + 0.6, z)))
		# Ranks of red-hot embossed type slits down the east-facing flank.
		var rows := int(h / 9.5)
		for r in range(2, rows):
			var ry := base_y + float(r) * 9.0
			ember_slits.append(Transform3D(Basis.from_scale(Vector3(0.35, 1.15, d * 0.66)), Vector3(x + w * 0.52, ry, z)))
		# Boiler hoops wrapping the foundry monolith.
		for band_y in [base_y + h * 0.35, base_y + h * 0.72]:
			brass_hoops.append(Transform3D(Basis.from_scale(Vector3(w + 0.6, 0.75, d + 0.6)), Vector3(x, band_y, z)))
		# Twin smokestacks on every other monolith.
		if i % 2 == 0:
			var sh := rng.randf_range(18.0, 34.0)
			chimney_frames.append(Transform3D(Basis.from_scale(Vector3(1.8, sh, 1.8)), Vector3(x - 1.2, base_y + h + sh * 0.5, z)))
			ember_slits.append(Transform3D(Basis.from_scale(Vector3(2.2, 1.2, 2.2)), Vector3(x - 1.2, base_y + h + sh + 0.4, z)))

	# Hero chained cathedral bell-gantries looming directly west of the Receiving Floor (x = -46).
	for i in 4:
		var gz := -44.0 + float(i) * 28.0
		var gx := -46.0
		truss_frames.append(Transform3D(Basis.from_scale(Vector3(3.2, 58.0, 3.2)), Vector3(gx, 5.0, gz - 7.0)))
		truss_frames.append(Transform3D(Basis.from_scale(Vector3(3.2, 58.0, 3.2)), Vector3(gx, 5.0, gz + 7.0)))
		truss_frames.append(Transform3D(Basis.from_scale(Vector3(4.0, 3.0, 18.0)), Vector3(gx, 32.0, gz)))
		L.hanging_chain(vista, Vector3(gx, 30.5, gz), Vector3(gx, 14.5, gz), 0.36, m.iron)
		L.cone(vista, "vista_cathedral_bell_%d" % i, Vector3(gx, 11.2, gz), 4.6, 1.6, 6.4, m.brass, 12)
		ember_slits.append(Transform3D(Basis.from_scale(Vector3(4.2, 0.8, 4.2)), Vector3(gx, 8.2, gz)))

	# 5 colossal animated distant press rams hammering the western inferno (x = -56..-40, max X <= -37).
	for i in 5:
		var rz := -56.0 + float(i) * 28.0
		var rx := -58.0 if i % 2 == 0 else -42.0
		truss_frames.append(Transform3D(Basis.from_scale(Vector3(7.5, 4.0, 7.5)), Vector3(rx, 40.0, rz)))
		var ram := Node3D.new()
		ram.name = "vista_press_ram_%d" % i
		ram.position = Vector3(rx, 18.0, rz)
		vista.add_child(ram)
		L.box(ram, "ram_shaft", Vector3(0.0, 12.0, 0.0), Vector3(2.2, 24.0, 2.2), m.iron, false)
		L.box(ram, "ram_head", Vector3(0.0, -1.5, 0.0), Vector3(5.6, 5.4, 5.6), m.basalt, false)
		L.box(ram, "ram_hot_die", Vector3(0.0, -4.4, 0.0), Vector3(5.2, 0.8, 5.2), lm.furnace_glow, false)
		data.vista_rams.append({"node": ram, "base_y": 16.0, "phase": float(i) * 1.35, "speed": 1.15 + float(i % 3) * 0.22})

	# 2. NORTH BOILER-CATHEDRAL HORIZON (z <= -100, towering behind The Walking Press).
	for i in 16:
		var nx := -85.0 + float(i) * 13.5 + rng.randf_range(-2.0, 2.0)
		var nz := rng.randf_range(-152.0, -104.0)
		var nw := rng.randf_range(6.0, 12.0)
		var nd := rng.randf_range(6.0, 11.0)
		var nh := rng.randf_range(48.0, 102.0)
		tower_frames.append(Transform3D(Basis.from_scale(Vector3(nw, nh, nd)), Vector3(nx, -24.0 + nh * 0.5, nz)))
		ember_slits.append(Transform3D(Basis.from_scale(Vector3(nw * 0.64, 1.8, 0.4)), Vector3(nx, -24.0 + nh * 0.65, nz + nd * 0.52)))
		ember_slits.append(Transform3D(Basis.from_scale(Vector3(nw * 0.64, 1.8, 0.4)), Vector3(nx, -24.0 + nh * 0.42, nz + nd * 0.52)))
		brass_hoops.append(Transform3D(Basis.from_scale(Vector3(nw + 0.7, 0.9, nd + 0.7)), Vector3(nx, -24.0 + nh * 0.82, nz)))

	# 3. EAST INDEX-FOUNDRY SKYLINE (x >= 96, beyond The Red Indexes).
	for i in 14:
		var ez := -98.0 + float(i) * 13.5 + rng.randf_range(-2.0, 2.0)
		var ex := rng.randf_range(98.0, 152.0)
		var ew := rng.randf_range(6.0, 11.0)
		var ed := rng.randf_range(6.0, 11.0)
		var eh := rng.randf_range(44.0, 88.0)
		tower_frames.append(Transform3D(Basis.from_scale(Vector3(ew, eh, ed)), Vector3(ex, -24.0 + eh * 0.5, ez)))
		ember_slits.append(Transform3D(Basis.from_scale(Vector3(0.4, 1.6, ed * 0.65)), Vector3(ex - ew * 0.52, -24.0 + eh * 0.58, ez)))
		chimney_frames.append(Transform3D(Basis.from_scale(Vector3(2.0, 26.0, 2.0)), Vector3(ex, -24.0 + eh + 13.0, ez)))

	# 4. SOUTH SOOT-VIADUCT HORIZON (z >= 74, far beyond the Garden approach).
	for i in 12:
		var sx := -84.0 + float(i) * 16.5
		var sz := rng.randf_range(76.0, 118.0)
		var sh := rng.randf_range(38.0, 74.0)
		tower_frames.append(Transform3D(Basis.from_scale(Vector3(7.5, sh, 7.5)), Vector3(sx, -24.0 + sh * 0.5, sz)))
		ember_slits.append(Transform3D(Basis.from_scale(Vector3(5.0, 1.6, 0.4)), Vector3(sx, -24.0 + sh * 0.55, sz - 3.9)))
		if i > 0:
			truss_frames.append(Transform3D(Basis.from_scale(Vector3(16.5, 3.2, 4.2)), Vector3(sx - 8.25, 14.0, 96.0)))

	# Batch all distant skyline geometry via MultiMeshInstance3D (zero colliders).
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.85
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 10
	L.instances(vista, "vista_monoliths", BoxMesh.new(), lm.soot, tower_frames).set_meta("instance_frames", tower_frames)
	L.instances(vista, "vista_smokestacks", cyl, m.basalt, chimney_frames).set_meta("instance_frames", chimney_frames)
	L.instances(vista, "vista_ember_ranks", BoxMesh.new(), lm.furnace_glow, ember_slits).set_meta("instance_frames", ember_slits)
	L.instances(vista, "vista_brass_hoops", BoxMesh.new(), m.brass, brass_hoops).set_meta("instance_frames", brass_hoops)
	L.instances(vista, "vista_gantry_trusses", BoxMesh.new(), m.iron, truss_frames).set_meta("instance_frames", truss_frames)


# =============================================================================
# Runtime Step: Encounters, Ranged Cap, Close-Kill Recovery
# =============================================================================

static func _step_encounters(game, st: Dictionary, data: Dictionary) -> void:
	var p: Vector3 = game.player.global_position
	var word_taken: bool = bool(st.get("word_taken", false))
	var index_done: bool = bool(st.get("index_done", false))
	var dead: Array = st.get("dead", [])

	# --- FIRST RUSH: starts when st.word_taken is true ---
	if word_taken and not bool(st.get("floor_rush_started", false)):
		st["floor_rush_started"] = true
		data["shutter_open"] = true
		_spawn_roster(game, st, data, RUSH_INITIAL, true)
		game._sound_at("alarm", Vector3(0.0, 6.0, -12.0), 0.82)
		game._sound_at("impact_deep", Vector3(0.0, 2.0, -18.0), 0.78)
		game._message("THE REGISTER OPENS — COLLECTORS IN THE AISLE", 3.4)
		_banner(game, "THE RECEIVING FLOOR — FIRST PROCESSION", FURNACE_EMBER)

	# First rush chute reinforcements as player advances (z < 5.0) or drops 2+ initial foes.
	if bool(st.get("floor_rush_started", false)) and not bool(st.get("floor_rush_reinforce", false)):
		var initial_dead := _count_dead(dead, RUSH_INITIAL)
		if (p.z < 5.0 and _in_hub(p)) or initial_dead >= 2:
			st["floor_rush_reinforce"] = true
			_spawn_roster(game, st, data, RUSH_REINFORCE, true)
			game._sound_at("steam_ram", Vector3(-12.5, 2.0, -17.5), 0.92)
			game._message("CHUTES OPEN — ARMOURED ANCHOR INCOMING", 3.0)

	# First rush cleared check.
	if bool(st.get("floor_rush_started", false)) and bool(st.get("floor_rush_reinforce", false)) and not bool(st.get("floor_rush_cleared", false)):
		if _all_dead(dead, RUSH_INITIAL) and _all_dead(dead, RUSH_REINFORCE):
			st["floor_rush_cleared"] = true
			game._sound_at("bell", Vector3(0.0, 10.0, -6.0), 0.92)
			game._message("FIRST PROCESSION CLEARED", 2.8)

	# --- SECOND AMBUSH: starts when st.index_done is true AND player returns to the hub ---
	if index_done and not bool(st.get("floor_ambush_started", false)) and _in_hub(p):
		st["floor_ambush_started"] = true
		data["shutter_open"] = true
		_spawn_roster(game, st, data, AMBUSH_INITIAL, true)
		game._sound_at("alarm", Vector3(0.0, 6.0, -10.0), 0.72)
		game._sound_at("slag_surge", Vector3(-4.8, 1.5, -4.5), 0.88)
		game._message("AMBUSH ON THE RECEIVING FLOOR — HOLD THE CROSSOVER", 3.6)
		_banner(game, "THE REGISTER ANSWERS — SECOND AMBUSH", FURNACE_RED)

	# Second ambush chute reinforcements once player pushes west or kills 2+ ambushers.
	if bool(st.get("floor_ambush_started", false)) and not bool(st.get("floor_ambush_reinforce", false)):
		var amb_dead := _count_dead(dead, AMBUSH_INITIAL)
		if (p.x < 4.0 and _in_hub(p)) or amb_dead >= 2:
			st["floor_ambush_reinforce"] = true
			_spawn_roster(game, st, data, AMBUSH_REINFORCE, true)
			game._sound_at("door_slam", Vector3(13.5, 2.0, -18.5), 0.85)

	if bool(st.get("floor_ambush_started", false)) and bool(st.get("floor_ambush_reinforce", false)) and not bool(st.get("floor_ambush_cleared", false)):
		if _all_dead(dead, AMBUSH_INITIAL) and _all_dead(dead, AMBUSH_REINFORCE):
			st["floor_ambush_cleared"] = true
			game._sound_at("bell", Vector3(0.0, 10.0, -12.0), 0.84)
			game._message("THE RECEIVING FLOOR STANDS CLEAR", 3.0)


static func _spawn_roster(game, st: Dictionary, data: Dictionary, roster: Array, trigger_fx: bool) -> void:
	var dead: Array = st.get("dead", [])
	var gs: Dictionary = game._state()
	if not gs.has("dead"):
		gs["dead"] = []
	for spec: Dictionary in roster:
		var eid: String = spec.id
		if dead.has(eid) or _enemy_exists(game, eid):
			continue
		game._enemy(spec.pos, bool(spec.armored), eid, false, str(spec.kind))
		var chute_idx: int = int(spec.get("chute", -1))
		if trigger_fx and chute_idx >= 0 and chute_idx < data.chutes.size():
			_open_chute(game, data.chutes[chute_idx])


static func _step_ranged_windup_limit(game) -> void:
	# Enforce at most MAX_RANGED_WINDUPS simultaneous ranged windups among Receiving Floor enemies.
	var winding: Array = []
	for e_v: Variant in game.enemies:
		if not is_instance_valid(e_v):
			continue
		var e := e_v as CharacterBody3D
		if not str(e.get_meta("id", "")).begins_with("rf_"):
			continue
		var w := float(e.get_meta("windup", 0.0))
		var pend := str(e.get_meta("pending", ""))
		if w > 0.0 and pend in ["cast", "cinder_lob", "sonic_volley", "boss_triple"]:
			winding.append(e)
	if winding.size() <= MAX_RANGED_WINDUPS:
		return
	winding.sort_custom(func(a: CharacterBody3D, b: CharacterBody3D) -> bool:
		return float(a.get_meta("windup", 0.0)) < float(b.get_meta("windup", 0.0))
	)
	for i in range(MAX_RANGED_WINDUPS, winding.size()):
		var extra: CharacterBody3D = winding[i]
		extra.set_meta("windup", 0.0)
		extra.set_meta("pending", "")
		extra.set_meta("attack", maxf(float(extra.get_meta("attack", 0.0)), 0.75))
		var warn: Variant = extra.get_meta("warning", null)
		if warn is Node3D and is_instance_valid(warn):
			(warn as Node3D).visible = false


static func _step_close_kill_recovery(game, st: Dictionary, data: Dictionary) -> void:
	var dead: Array = st.get("dead", [])
	var tracked: Dictionary = data.tracked_enemies
	var rewarded: Dictionary = data.rewarded_kills
	var p: Vector3 = game.player.global_position
	var live_ids := {}

	for e_v: Variant in game.enemies:
		if not is_instance_valid(e_v):
			continue
		var e := e_v as CharacterBody3D
		var eid := str(e.get_meta("id", ""))
		if eid.begins_with("rf_"):
			live_ids[eid] = true
			tracked[eid] = e.global_position

	for eid: String in tracked.keys():
		if live_ids.has(eid):
			continue
		var last_pos: Vector3 = tracked[eid]
		tracked.erase(eid)
		if rewarded.has(eid):
			continue
		if dead.has(eid):
			rewarded[eid] = true
			if p.distance_to(last_pos) <= CLOSE_KILL_DIST:
				game.hp = mini(int(game.max_hp), int(game.hp) + 10)
				game.mana = mini(int(game.max_mana), int(game.mana) + 10)
				game.green_mana = mini(int(game.max_mana), int(game.green_mana) + 8)
				if game.has_method("_refresh_hud_numbers"):
					game._refresh_hud_numbers()
				game._sound_at("pickup", p, 1.28)


static func _sync_tracked_enemies(game, data: Dictionary) -> void:
	var tracked: Dictionary = data.tracked_enemies
	tracked.clear()
	for e_v: Variant in game.enemies:
		if not is_instance_valid(e_v):
			continue
		var e := e_v as CharacterBody3D
		var eid := str(e.get_meta("id", ""))
		if eid.begins_with("rf_"):
			tracked[eid] = e.global_position


# =============================================================================
# Runtime Step: Supplies (Leave at Full Capacity & Refill on Return / Chain Break)
# =============================================================================

static func _step_supplies(game, st: Dictionary, data: Dictionary, dt: float, t: float) -> void:
	# Check for marked-bin refills on Press chain breaks.
	var chains := _chain_break_count(st)
	if chains > int(data.chains_seen):
		data["chains_seen"] = chains
		st["floor_chains_seen"] = chains
		_refill_supply_bins(game, st, data, maxi(int(data.supply_wave) + 1, 1 + chains))

	var p: Vector3 = game.player.global_position
	var taken: Array = st.get("taken", [])
	for bin: Dictionary in data.supply_bins:
		if not bool(bin.available):
			continue
		var node: Node3D = bin.node
		if not is_instance_valid(node):
			continue
		node.rotation.y += dt * 1.9
		node.position.y = float(bin.pos.y) + sin(t * 3.1 + float(bin.phase)) * 0.08

		var flat_dist := Vector2(p.x - float(bin.pos.x), p.z - float(bin.pos.z)).length()
		if flat_dist >= PICKUP_RADIUS or absf(p.y - (float(bin.pos.y) - 0.9)) > 1.8:
			continue

		var kind: String = bin.kind
		# Leave pickups in place at full capacity (campaign inventory caps: 5 flasks, max_mana).
		if kind == "flask":
			if int(game.flasks) >= 5:
				continue
			game.flasks = mini(5, int(game.flasks) + 1)
			game._message("ALCHEMICAL FLASK +1", 1.6)
		elif kind == "mana":
			if int(game.mana) >= int(game.max_mana):
				continue
			game.mana = mini(int(game.max_mana), int(game.mana) + 35)
			game._message("BLUE MANA +35", 1.6)
		else:
			if int(game.green_mana) >= int(game.max_mana):
				continue
			game.green_mana = mini(int(game.max_mana), int(game.green_mana) + 30)
			game._message("GREEN MANA +30", 1.6)

		bin["available"] = false
		node.visible = false
		var item_id: String = bin.item_id
		if not taken.has(item_id):
			taken.append(item_id)
		if game.has_method("_refresh_hud_numbers"):
			game._refresh_hud_numbers()
		game._sound_at("pickup", bin.pos, 1.0)


static func _refill_supply_bins(game, st: Dictionary, data: Dictionary, new_wave: int) -> void:
	if new_wave <= int(data.supply_wave):
		return
	data["supply_wave"] = new_wave
	st["floor_supply_wave"] = new_wave
	var taken: Array = st.get("taken", [])
	var refilled := 0
	for bin: Dictionary in data.supply_bins:
		var next_id := _supply_id(str(bin.base_id), new_wave)
		bin["item_id"] = next_id
		var available: bool = not taken.has(next_id)
		bin["available"] = available
		if is_instance_valid(bin.node):
			(bin.node as Node3D).visible = available
		if available:
			refilled += 1
	if refilled > 0:
		game._sound_at("quench_hiss", Vector3(-11.6, 1.2, 2.5), 1.05)


# =============================================================================
# Runtime Step: Telegraphed Press Lanes
# =============================================================================

static func _step_press_lanes(game, data: Dictionary, dt: float) -> void:
	var lm: Dictionary = data.mats
	for lane: Dictionary in data.press_lanes:
		var ct := fmod(float(lane.cycle_t) + dt, PRESS_PERIOD)
		if ct < float(lane.cycle_t):
			lane["warned"] = false
			lane["slammed"] = false
		lane["cycle_t"] = ct

		var platen: Node3D = lane.platen
		var teeth: Node3D = lane.teeth
		var light: OmniLight3D = lane.light

		if ct < PRESS_WARN_AT:
			lane["state"] = "idle"
			platen.position.y = lerpf(platen.position.y, 5.6, minf(1.0, dt * 6.0))
			teeth.position.y = lerpf(teeth.position.y, -0.22, minf(1.0, dt * 8.0))
			light.light_energy = lerpf(light.light_energy, 0.0, minf(1.0, dt * 6.0))
			_set_lane_mat(lane, lm.tooth_idle)
		elif ct < PRESS_SLAM_AT:
			lane["state"] = "warning"
			var u := (ct - PRESS_WARN_AT) / (PRESS_SLAM_AT - PRESS_WARN_AT)
			if not bool(lane.warned):
				lane["warned"] = true
				game._sound_at("gear_grind", lane.center + Vector3.UP * 1.5, 0.94)
				game._sound_at("chain_strain", lane.center + Vector3.UP * 3.5, 1.08)
			# Raised iron type-teeth erupt from floor + glowing stripes + shuddering platen.
			teeth.position.y = lerpf(-0.22, 0.22, minf(1.0, u * 2.2))
			platen.position.y = lerpf(5.6, 4.15, u) + sin(ct * 42.0) * 0.05
			light.light_energy = 1.6 + 2.8 * u
			_set_lane_mat(lane, lm.tooth_hot)
		elif ct < PRESS_RISE_AT:
			lane["state"] = "slam"
			var u := (ct - PRESS_SLAM_AT) / (PRESS_RISE_AT - PRESS_SLAM_AT)
			platen.position.y = lerpf(4.15, 0.62, minf(1.0, u * 3.2))
			teeth.position.y = 0.24
			light.light_energy = 4.8
			if not bool(lane.slammed):
				lane["slammed"] = true
				_trigger_press_slam(game, lane)
		else:
			lane["state"] = "retract"
			var u := (ct - PRESS_RISE_AT) / (PRESS_PERIOD - PRESS_RISE_AT)
			platen.position.y = lerpf(0.62, 5.6, smoothstep(0.0, 1.0, u))
			teeth.position.y = lerpf(0.24, -0.22, smoothstep(0.0, 1.0, u))
			light.light_energy = lerpf(3.2, 0.0, u)
			if u > 0.35:
				_set_lane_mat(lane, lm.tooth_idle)


static func _trigger_press_slam(game, lane: Dictionary) -> void:
	var center: Vector3 = lane.center
	var rect: Rect2 = lane.rect
	game._sound_at("impact_deep", center, 0.92)
	game._sound_at("steam_ram", center + Vector3.UP, 1.0)
	Visuals.spawn_dust_burst(game.level_root, center + Vector3.UP * 0.2, Vector3.UP, "dust", int(absf(center.x) * 100.0))

	# Crush any enemy standing inside the press lane!
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v):
			continue
		var e := e_v as CharacterBody3D
		var ep: Vector3 = e.global_position
		if ep.y < 2.2 and rect.has_point(Vector2(ep.x, ep.z)):
			e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 1.1))
			game._damage_enemy(e, PRESS_ENEMY_DMG, true)

	# Hurt & nudge player clear if caught in the lane after the 1.4s telegraph.
	var p: Vector3 = game.player.global_position
	if p.y < 2.2 and rect.has_point(Vector2(p.x, p.z)):
		game._hurt(PRESS_PLAYER_DMG, center, FURNACE_RED)
		game.player.global_position.x = float(lane.nudge_x)


static func _set_lane_mat(lane: Dictionary, mat: Material) -> void:
	for mesh_v: Variant in lane.tooth_meshes:
		if mesh_v is MeshInstance3D and is_instance_valid(mesh_v):
			(mesh_v as MeshInstance3D).material_override = mat
	for s_v: Variant in lane.stripes:
		if s_v is MeshInstance3D and is_instance_valid(s_v):
			(s_v as MeshInstance3D).material_override = mat


# =============================================================================
# Runtime Step: Chutes, Index Return Transformation & Vista Animation
# =============================================================================

static func _open_chute(game, chute: Dictionary) -> void:
	chute["open_timer"] = 2.6
	Visuals.spawn_dust_burst(game.level_root, chute.spawn + Vector3.UP * 0.6, Vector3.UP, "dust", int(absf(chute.pos.x * 13.0 + chute.pos.z * 7.0)))
	game._sound_at("door_slam", chute.pos + Vector3.UP * 1.5, 0.9)


static func _step_chutes(data: Dictionary, dt: float) -> void:
	var lm: Dictionary = data.mats
	for chute: Dictionary in data.chutes:
		var timer := maxf(0.0, float(chute.open_timer) - dt)
		chute["open_timer"] = timer
		var open_amt := clampf(timer / 1.4, 0.0, 1.0)
		var hatch: Node3D = chute.hatch
		if is_instance_valid(hatch):
			hatch.rotation.x = lerpf(hatch.rotation.x, -1.25 * open_amt, minf(1.0, dt * 8.0))
		var lamp: MeshInstance3D = chute.lamp
		if is_instance_valid(lamp):
			lamp.material_override = lm.chute_alert if timer > 0.0 else lm.chute_idle
		var light: OmniLight3D = chute.light
		if is_instance_valid(light):
			light.light_energy = 3.2 if timer > 0.0 else 0.8


static func _step_index_return_machinery(game, st: Dictionary, data: Dictionary, dt: float) -> void:
	if bool(st.get("index_done", false)) and not bool(data.index_applied):
		data["index_applied"] = true
		_refill_supply_bins(game, st, data, maxi(int(data.supply_wave) + 1, 1))
		if is_instance_valid(data.charge_deck):
			(data.charge_deck as Node3D).visible = true
		if is_instance_valid(data.get("charge_body")):
			(data.get("charge_body") as StaticBody3D).collision_layer = L.LAYER_WORLD
		for chev_v: Variant in data.charge_chevrons:
			if chev_v is MeshInstance3D and is_instance_valid(chev_v):
				(chev_v as MeshInstance3D).material_override = data.mats.chevron_on
		for jet_v: Variant in data.relief_steam:
			if jet_v is GPUParticles3D and is_instance_valid(jet_v):
				(jet_v as GPUParticles3D).emitting = true
		game._sound_at("iron_release", Vector3(-6.4, 3.0, -5.0), 0.85)
		game._sound_at("gate_grind", Vector3(-11.6, 1.0, -18.0), 0.92)

	if bool(data.index_applied):
		data["train_t"] = minf(1.0, float(data.train_t) + dt * 0.7)
		if is_instance_valid(data.relief_car):
			(data.relief_car as Node3D).position.z = lerpf(-20.2, -18.8, smoothstep(0.0, 1.0, float(data.train_t)))


static func _step_atmosphere(data: Dictionary, t: float, dt: float) -> void:
	# Gentle cathedral bell sway in the rafters.
	for b: Dictionary in data.bells:
		if is_instance_valid(b.node):
			(b.node as Node3D).rotation.z = sin(t * 0.65 + float(b.phase)) * float(b.amp)

	# Distant industrial hell press rams plunging outside the playable bounds.
	for r: Dictionary in data.vista_rams:
		if is_instance_valid(r.node):
			var cyc := fmod(t * float(r.speed) + float(r.phase), TAU)
			var plunge := pow(maxf(0.0, sin(cyc)), 4.0)
			(r.node as Node3D).position.y = float(r.base_y) - plunge * 14.0

	# Furnace light pulse along the western clerestory.
	for i in data.furnace_lights.size():
		var l: OmniLight3D = data.furnace_lights[i]
		if is_instance_valid(l):
			l.light_energy = 3.8 + sin(t * 2.3 + float(i) * 1.9) * 0.75

	# Seraphina under glass shutter opening animation.
	if bool(data.shutter_open) and float(data.shutter_t) < 1.0:
		data["shutter_t"] = minf(1.0, float(data.shutter_t) + dt * 0.9)
		var u := smoothstep(0.0, 1.0, float(data.shutter_t))
		if is_instance_valid(data.shutter_left):
			(data.shutter_left as Node3D).position.x = lerpf(-1.15, -3.3, u)
		if is_instance_valid(data.shutter_right):
			(data.shutter_right as Node3D).position.x = lerpf(1.15, 3.3, u)
		if is_instance_valid(data.seraphina_light):
			(data.seraphina_light as OmniLight3D).light_energy = lerpf(0.4, 3.8, u)


# =============================================================================
# Helpers
# =============================================================================

static func _ensure_base_arrays(st: Dictionary) -> void:
	if not st.has("dead"):
		st["dead"] = []
	if not st.has("taken"):
		st["taken"] = []
	if not st.has("broken"):
		st["broken"] = []


static func _in_hub(pos: Vector3) -> bool:
	return absf(pos.x) <= RETURN_MARGIN and absf(pos.z) <= RETURN_MARGIN


static func _supply_id(base_id: String, wave: int) -> String:
	return base_id if wave <= 0 else "%s_r%d" % [base_id, wave]


static func _chain_break_count(st: Dictionary) -> int:
	var snapped := 0
	for id in preload("res://scripts/chapters/register_press.gd").CHAIN_IDS:
		if id in st.get("broken", []):
			snapped += 1
	return maxi(snapped, maxi(
		maxi(int(st.get("chains_broken", 0)), int(st.get("press_chains_broken", 0))),
		int(st.get("press_chains", 0))
	))


static func _enemy_exists(game, enemy_id: String) -> bool:
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v) and str((e_v as Node).get_meta("id", "")) == enemy_id:
			return true
	return false


static func _count_dead(dead: Array, roster: Array) -> int:
	var n := 0
	for spec: Dictionary in roster:
		if dead.has(spec.id):
			n += 1
	return n


static func _all_dead(dead: Array, roster: Array) -> bool:
	for spec: Dictionary in roster:
		if not dead.has(spec.id):
			return false
	return true


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _plaque(parent: Node3D, pos: Vector3, yaw: float, words: String, tint: Color, m: Dictionary) -> Label3D:
	var board := Node3D.new()
	board.name = "foundry_plaque"
	board.position = pos
	board.rotation.y = yaw
	parent.add_child(board)
	var width := clampf(float(words.length()) * 0.17 + 0.6, 2.2, 6.4)
	L.box(board, "plaque_backing", Vector3.ZERO, Vector3(width, 0.56, 0.08), m.iron, false)
	var lbl := Label3D.new()
	lbl.text = words
	lbl.position = Vector3(0.0, 0.0, 0.06)
	lbl.font_size = 38
	lbl.pixel_size = 0.0052
	lbl.modulate = tint
	lbl.outline_size = 6
	lbl.outline_modulate = Color("12080a")
	lbl.shaded = false
	board.add_child(lbl)
	return lbl


static func _banner(game, text: String, color: Color) -> void:
	var narrative: Variant = game.get("narrative")
	if narrative is Object and is_instance_valid(narrative) and (narrative as Object).has_method("show_style_banner"):
		(narrative as Object).call("show_style_banner", text, color)
