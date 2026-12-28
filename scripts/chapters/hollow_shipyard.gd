extends RefCounted

## CHAPTER IV — THE HANGING SHIPYARD (BELL-SLIP)
## An inverted drydock beneath the Hollow's overhead sea (x = 22..60, z = -16..16, y = 0).
## West entrance at x = 22, z = -3..3 connects flush to the hub bridge.
##
## Two physical solutions release the suspended Bell-Barge ("BELL-SLIP IV") to smash
## through the sealed East Drydock Bulkhead (x = 50.5):
##   1. Counterweight Launch: load both Iron Ballast Crates onto the North & South
##      Scale Pans (or 1 crate + player weight) for a clean slip release (+bonus flask).
##   2. Chain-Cut Drop: climb the North & South Gantries (or shoot/blast from below)
##      and sever both crimson Tension Shackles to snap the barge loose violently.
##
## Beyond the breach lie an ambush encounter, the Harbormaster's Slip-Bell payoff
## (st.shipyard_done = true), supplies/font, and a barred North Arcade Shortcut back
## to the West Bridge that stays sheltered during the overhead sea "rise" phase.

const L = preload("res://scripts/level_builder.gd")
const Visuals = preload("res://scripts/visuals.gd")

const META_KEY := "hollow_shipyard"

# Footprint & landmarks
const X_MIN := 22.0
const X_MAX := 60.0
const Z_MIN := -16.0
const Z_MAX := 16.0
const BULKHEAD_X := 50.5
const GANTRY_Y := 3.2

const ENTRY_GUIDE := Vector3(23.0, 0.5, 0.0)
const MANIFEST_POS := Vector3(26.5, 0.0, -3.8)
const RECALL_POS := Vector3(26.5, 0.0, 4.0)
const PAN_N := Vector3(32.5, 0.0, -7.2)
const PAN_S := Vector3(32.5, 0.0, 7.2)
const CRATE_N_START := Vector3(27.8, 0.58, -8.2)
const CRATE_S_START := Vector3(32.5, 0.58, 12.8)
const SHACKLE_N_POS := Vector3(43.0, 4.35, -5.0)
const SHACKLE_S_POS := Vector3(43.0, 4.35, 5.0)
const SHACKLE_N_ID := "shipyard_shackle_n"
const SHACKLE_S_ID := "shipyard_shackle_s"
const SLIP_BELL_POS := Vector3(56.2, 0.0, 0.0)
const SHORTCUT_GATE_POS := Vector3(50.5, 0.0, -12.5)
const SHORTCUT_LEVER_POS := Vector3(51.45, 0.0, -10.55)

# Primary vessel poses
const SHIP_PARK_POS := Vector3(39.0, 4.4, 0.0)
const SHIP_IMPACT_POS := Vector3(45.2, 2.55, 0.0)
const SHIP_CRASH_POS := Vector3(47.8, 3.65, 0.0)
const SHIP_CRASH_ROT := Vector3(0.09, 0.03, -0.14)
const LAUNCH_IMPACT_T := 0.45
const LAUNCH_DUR := 1.35

# Palette
const AMBER := Color("ffbe72")
const TEAL := Color("63e4dc")
const CRIMSON := Color("ff6e54")
const SEA_CALM := Color("3ec2c8")
const SEA_WARN := Color("d69658")
const SEA_RISE := Color("8872f0")

# =============================================================================
# Public Contract
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not st.has("shipyard_done"):
		st["shipyard_done"] = false
	var broken: Array = st.get("broken", [])
	var both_shackles: bool = broken.has(SHACKLE_N_ID) and broken.has(SHACKLE_S_ID)
	var done: bool = bool(st.get("shipyard_done", false))
	var launched: bool = bool(st.get("shipyard_launched", false)) or done or both_shackles
	if launched and not bool(st.get("shipyard_launched", false)):
		st["shipyard_launched"] = true
	var shortcut_open: bool = bool(st.get("shipyard_shortcut", false))
	var m: Dictionary = game.mats

	var yard: Dictionary = {
		"time": 0.0,
		"last_phase": "calm",
		"entered": false,
		"rise_tick": 0.0,
		"enemy_rise_tick": 0.0,
		"balance_t": 0.0,
		"pan_down": [false, false],
		"n_snapped": broken.has(SHACKLE_N_ID),
		"s_snapped": broken.has(SHACKLE_S_ID),
		"launching": false,
		"launch_t": 0.0,
		"impacted": launched,
		"gate_opening": false,
		"gate_t": 1.0 if shortcut_open else 0.0,
		"crates": [],
		"pan_plates": [],
		"pan_labels": [],
		"pan_conduits": [],
		"winch_drums": [],
		"sea_lights": [],
		"rise_jets": [],
		"tension_chains": [],
		"shackles": [],
	}
	root.set_meta(META_KEY, yard)

	_build_shell(game, root, m, yard)
	_build_gantries_and_arcade(game, root, m)
	_build_bulkhead(root, m, yard, launched, shortcut_open)
	_build_ships(game, root, m, yard, launched)
	_build_puzzle_rig(game, root, m, yard, launched)
	_build_vault_and_payoff(game, root, st, m, yard, launched, done, shortcut_open)
	_build_encounter(game, st, launched)

	if launched:
		_apply_breached_state(yard, m)


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return
	if not game.level_root.has_meta(META_KEY):
		return
	if int(game.hp) <= 0:
		return
	if _ui_paused(game):
		return

	var yard: Dictionary = game.level_root.get_meta(META_KEY)
	var dt := clampf(delta, 0.0, 0.1)
	yard.time = float(yard.time) + dt
	var t: float = float(yard.time)

	_check_entry_beat(game, yard)
	_step_sea_and_ships(game, st, yard, dt, t, phase)
	_step_shortcut_gate(yard, dt)

	var launched: bool = bool(st.get("shipyard_launched", false)) or bool(st.get("shipyard_done", false))
	if not launched:
		_step_puzzle(game, st, yard, dt)
	elif bool(yard.launching):
		_step_launch(game, st, yard, dt)


static func interact(game, use := false) -> String:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return ""
	if not game.level_root.has_meta(META_KEY) or not is_instance_valid(game.player):
		return ""
	var p: Vector3 = game.player.global_position
	if p.x < X_MIN - 1.0 or p.x > X_MAX + 0.5 or p.z < Z_MIN - 0.5 or p.z > Z_MAX + 0.5:
		return ""

	var st: Dictionary = game._state()
	var yard: Dictionary = game.level_root.get_meta(META_KEY)
	var launched: bool = bool(st.get("shipyard_launched", false)) or bool(st.get("shipyard_done", false))
	var done: bool = bool(st.get("shipyard_done", false))
	var shortcut_open: bool = bool(st.get("shipyard_shortcut", false))

	# 1. Harbormaster's Slip-Bell Shrine (East Vault Payoff)
	if p.distance_to(SLIP_BELL_POS) < 2.8:
		if not done:
			if use:
				_complete_shipyard(game, st, yard)
			return "[ E ] RING THE SLIP-BELL  •  RELEASE BELL-SLIP IV"
		if use:
			game._sound_at("bell", SLIP_BELL_POS, 0.88)
			game._message("THE SLIP-BELL TOLLS CLEAR  •  NORTH ARCADE LEADS BACK TO THE BRIDGE", 3.2)
		return "[ E ] SOUND THE SLIP-BELL"

	# 2. North Arcade Shortcut Gate / Lever
	if not shortcut_open:
		if p.x >= BULKHEAD_X and p.distance_to(SHORTCUT_LEVER_POS) < 2.5:
			if use:
				_open_shortcut(game, st, yard)
			return "[ E ] UNBAR NORTH ARCADE SHORTCUT"
		if p.x < BULKHEAD_X and p.distance_to(SHORTCUT_GATE_POS) < 2.6:
			if use:
				game._sound_at("lever", SHORTCUT_GATE_POS, 0.65)
				game._message("BARRED FROM THE DRYDOCK VAULT SIDE", 2.2)
			return "NORTH ARCADE SHORTCUT  •  BARRED FROM DRYDOCK VAULT"

	# 3. Cargo Recall Lever (West Quay, active before launch)
	if not launched and p.distance_to(RECALL_POS) < 2.3:
		if use:
			_recall_crates(game, yard)
		return "[ E ] RECALL BALLAST CRATES TO DOCKS"

	# 4. Shipwright's Manifest Board (West Quay)
	if p.distance_to(MANIFEST_POS) < 2.4:
		if use:
			var writing := (
				"BELL-SLIP IV — LAUNCH ORDERS: "
				+ "Two ways to drop the hull into the drydock bulkhead. "
				+ "Load both Iron Ballast Crates onto the North and South Scale Pans for a clean slip launch, "
				+ "or climb the gantries and sever both red Tension Shackles to drop her nose-first. "
				+ "When the sea overhead rises, keep clear of the open centre trough."
			)
			game._story_event("hollow_shipyard_manifest", "BELL-SLIP IV MANIFEST", writing)
			game._message("BELL-SLIP IV MANIFEST\nWeight both Scale Pans [G] — or sever both red Tension Shackles on the gantries.", 5.0)
			game._sound_at("key_turn", MANIFEST_POS, 1.0)
		return "[ E ] READ BELL-SLIP IV MANIFEST"

	# 5. Sealed Bulkhead Hint
	if not launched and p.x < BULKHEAD_X and p.distance_to(Vector3(BULKHEAD_X, 0.0, 0.0)) < 3.5:
		return "SEALED BULKHEAD  •  WEIGHT BOTH SCALE PANS [G] OR SEVER BOTH SHACKLES"

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("shipyard_done", false)):
		return {"text": "BELL-SLIP COMPLETE  ·  RETURN TO THE WEST BRIDGE", "target": ENTRY_GUIDE}
	if bool(st.get("shipyard_launched", false)):
		return {"text": "BEYOND THE BREACH   •   RING THE SLIP-BELL", "target": SLIP_BELL_POS}
	var broken: Array = st.get("broken", [])
	var n_cut := broken.has(SHACKLE_N_ID)
	var s_cut := broken.has(SHACKLE_S_ID)
	if n_cut and not s_cut:
		return {"text": "BELL-SLIP  ·  SEVER THE SOUTH TENSION SHACKLE", "target": SHACKLE_S_POS}
	if s_cut and not n_cut:
		return {"text": "BELL-SLIP  ·  SEVER THE NORTH TENSION SHACKLE", "target": SHACKLE_N_POS}
	return {"text": "WEIGH BOTH PANS OR CUT BOTH SHACKLES", "target": PAN_N + Vector3.UP * 0.5}


# =============================================================================
# Architecture: Floor, Walls, Overhead Inverted Sea
# =============================================================================

static func _build_shell(game, root: Node3D, m: Dictionary, yard: Dictionary) -> void:
	# Main walkable floor slab covering x = 22..60, z = -16..16, top at y = 0.
	L.slab(root, "shipyard_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, Z_MAX - Z_MIN), 0.0, m.floor, 0.9)

	# Slip-trough visual grates & brass keel-guide rails along the exposed center channel.
	for gx: float in [35.0, 40.0, 45.0]:
		L.iron_grate_floor(root, Vector3(gx, 0.0, 0.0), Vector2(4.4, 3.8), m.iron)
	for side: float in [-1.0, 1.0]:
		L.box(root, "slip_guide_rail", Vector3(41.0, 0.035, side * 2.35), Vector3(17.5, 0.07, 0.16), m.brass, false)

	# Perimeter walls (11.5m high, open sky above so the inverted sea & hanging city at y=32 remain visible!).
	L.box(root, "shipyard_wall_north", Vector3(41.0, 5.75, Z_MIN), Vector3(39.0, 11.5, 1.0), m.basalt)
	L.box(root, "shipyard_wall_south", Vector3(41.0, 5.75, Z_MAX), Vector3(39.0, 11.5, 1.0), m.basalt)
	L.box(root, "shipyard_wall_east", Vector3(X_MAX, 5.75, 0.0), Vector3(1.0, 11.5, 33.0), m.basalt)
	# Brass coping caps along the perimeter wall tops.
	L.box(root, "wall_cap_north", Vector3(41.0, 11.6, Z_MIN), Vector3(39.2, 0.24, 1.2), m.brass, false)
	L.box(root, "wall_cap_south", Vector3(41.0, 11.6, Z_MAX), Vector3(39.2, 0.24, 1.2), m.brass, false)
	L.box(root, "wall_cap_east", Vector3(X_MAX, 11.6, 0.0), Vector3(1.2, 0.24, 33.2), m.brass, false)

	# West wall at x = 22: keep z = -3..3 completely clear for hub bridge arrival!
	# Wall tops at y = 11.5 sit cleanly below hollow_skyline's kitchen roof (y = 13.1 at x = 21).
	L.box(root, "shipyard_wall_west_n", Vector3(X_MIN, 5.75, -9.6), Vector3(1.0, 11.5, 12.8), m.basalt)
	L.box(root, "shipyard_wall_west_s", Vector3(X_MIN, 5.75, 9.6), Vector3(1.0, 11.5, 12.8), m.basalt)
	L.box(root, "shipyard_wall_west_lintel", Vector3(X_MIN, 8.25, 0.0), Vector3(1.0, 6.5, 6.4), m.basalt)

	# Framed Brass & Stone Entry Arch at x = 22 (piers sit outside z = ±3.2).
	for side: float in [-1.0, 1.0]:
		L.box(root, "entry_jamb", Vector3(22.45, 2.5, side * 3.38), Vector3(0.55, 5.0, 0.36), m.stone, false)
		L.box(root, "entry_trim", Vector3(22.58, 2.5, side * 3.16), Vector3(0.18, 5.0, 0.12), m.brass, false)
	L.box(root, "entry_keystone", Vector3(22.5, 5.15, 0.0), Vector3(0.65, 0.65, 6.9), m.brass, false)
	_sign(root, Vector3(21.42, 4.55, 0.0), -PI * 0.5, "THE HANGING SHIPYARD  ·  BELL-SLIP IV", AMBER, m)
	_sign(root, Vector3(22.62, 4.55, 0.0), PI * 0.5, "WEST BRIDGE  ·  HUB", TEAL, m)

	# Gothic flying buttresses & mooring ribs along north (above arcade) and south walls.
	for bx: float in [26.5, 33.5, 40.5, 47.5, 55.0]:
		var bn_y := 3.55 if bx < BULKHEAD_X else 0.0
		var bn_h := 7.8 if bx < BULKHEAD_X else 11.2
		var bn := L.gothic_buttress(root, Vector3(bx, bn_y, -15.4), bn_h, 2.2, m.dark, m.brass)
		bn.rotation.y = 0.0
		var bs := L.gothic_buttress(root, Vector3(bx, 0.0, 15.4), 11.2, 2.6, m.dark, m.brass)
		bs.rotation.y = PI

	# Open overhead gantry trusses & inverted slip-rails running east-west at y = 13.5,
	# suspended by tall anchor chains up toward the Hollow's sea ceiling (y = 32).
	for rx: float in [27.0, 35.0, 43.0, 50.0, 56.0]:
		L.box(root, "overhead_truss", Vector3(rx, 13.8, 0.0), Vector3(0.7, 0.85, 31.0), m.iron, false)
		L.box(root, "truss_brass_cap", Vector3(rx, 13.32, 0.0), Vector3(0.76, 0.14, 31.0), m.brass, false)
		for cz: float in [-13.0, 13.0]:
			L.cylinder(root, "sky_anchor_chain", Vector3(rx, 22.8, cz), 0.11, 18.0, m.iron, false, 8)
	for rz: float in [-2.6, 2.6]:
		L.box(root, "slip_overhead_rail", Vector3(41.5, 13.25, rz), Vector3(24.0, 0.55, 0.38), m.iron, false)
		L.box(root, "slip_rail_bronze", Vector3(41.5, 12.92, rz), Vector3(24.0, 0.12, 0.44), m.brass, false)

	# Open Hanging Tide-Caisson Rig (inverted pilings & sea-mooring floats that heave with phase
	# without occluding the open sky_sea at y = 32!).
	var sea_canopy := Node3D.new()
	sea_canopy.name = "inverted_sea_canopy"
	sea_canopy.position = Vector3(41.0, 15.4, 0.0)
	root.add_child(sea_canopy)
	for p_pos: Vector3 in [
		Vector3(-12.0, -0.7, -10.5), Vector3(-4.0, -1.1, 10.0),
		Vector3(5.0, -0.9, -11.5), Vector3(13.0, -1.2, -9.0), Vector3(12.0, -0.8, 11.5)
	]:
		L.cylinder(sea_canopy, "inverted_piling", p_pos, 0.46, 3.2, m.timber, false, 10)
		L.cylinder(sea_canopy, "piling_ring", p_pos + Vector3.DOWN * 1.1, 0.56, 0.2, m.brass, false, 10)
		L.cylinder(sea_canopy, "piling_mooring_line", p_pos + Vector3.UP * 8.0, 0.08, 15.0, m.iron, false, 8)
	yard["sea_canopy"] = sea_canopy

	# Overhead sea lighting (modulated by calm/warning/rise phase).
	for lp: Vector3 in [Vector3(30.0, 12.2, 0.0), Vector3(41.0, 12.2, 0.0), Vector3(55.0, 12.2, 0.0)]:
		yard.sea_lights.append(game._light(lp, SEA_CALM, 3.6, 20.0))

	# Warm harbour lanterns framing the entry quay & work bays.
	L.hanging_chain_lamp(game, root, Vector3(25.2, 4.6, -2.8), 2.4, AMBER, 2.6, 11.0)
	L.hanging_chain_lamp(game, root, Vector3(25.2, 4.6, 2.8), 2.4, AMBER, 2.6, 11.0)
	L.hanging_chain_lamp(game, root, Vector3(32.5, 5.2, -7.2), 3.6, TEAL, 2.2, 9.5)
	L.hanging_chain_lamp(game, root, Vector3(32.5, 5.2, 7.2), 3.6, TEAL, 2.2, 9.5)
	L.hanging_chain_lamp(game, root, Vector3(48.2, 5.4, 0.0), 3.2, AMBER, 2.8, 11.0)

	# Brine mist jets along the center slip-trough (telegraph warning/rise phase).
	for jx: float in [35.0, 41.0, 47.0]:
		var jet := L.add_steam_jet(root, Vector3(jx, 0.12, 0.0), Vector3.UP, Color(0.45, 0.92, 0.96, 0.52))
		jet.emitting = false
		yard.rise_jets.append(jet)


# =============================================================================
# Gantries (y = 3.2) & Sheltered North Arcade
# =============================================================================

static func _build_gantries_and_arcade(game, root: Node3D, m: Dictionary) -> void:
	# Sheltered North Arcade Ceiling along z = -15.5..-11.0 (protects ground shortcut).
	L.slab(root, "north_arcade_roof", Rect2(24.5, -15.5, 25.8, 4.5), 3.55, m.stone, 0.45)
	for ax: float in [26.0, 32.0, 38.0, 44.0, 49.2]:
		L.cylinder(root, "arcade_pier", Vector3(ax, 1.65, -11.15), 0.24, 3.3, m.dark, true, 10)
		L.cylinder(root, "arcade_cap", Vector3(ax, 3.18, -11.15), 0.34, 0.22, m.brass, false, 10)
	game._light(Vector3(31.0, 2.7, -13.2), AMBER, 1.8, 9.0)
	game._light(Vector3(43.0, 2.7, -13.2), TEAL, 1.8, 9.0)
	_sign(root, Vector3(26.0, 2.85, -10.91), 0.0, "SHELTERED NORTH ARCADE", TEAL, m)

	# Twin elevated Gantries (North & South, y = 3.2) for reaching both Tension Shackles.
	for side: float in [-1.0, 1.0]:
		var tag := "north" if side < 0.0 else "south"
		var stair_z := side * 9.3
		L.staircase(
			root,
			"gantry_stair_" + tag,
			Vector3(35.5, 0.0, stair_z),
			Vector3(41.0, GANTRY_Y, stair_z),
			2.2,
			m.timber,
			m.iron
		)
		var rect := Rect2(41.0, -10.5, 7.5, 4.7) if side < 0.0 else Rect2(41.0, 5.8, 7.5, 4.7)
		L.slab(root, "gantry_deck_" + tag, rect, GANTRY_Y, m.timber, 0.34)
		for cx: float in [41.4, 48.1]:
			var cz := -10.1 if side < 0.0 else 10.1
			L.cylinder(root, "gantry_post_" + tag, Vector3(cx, GANTRY_Y * 0.5 - 0.15, cz), 0.22, GANTRY_Y - 0.3, m.iron, true, 10)
		# Guardrails leaving the shackle-facing cutout (x = 41.8..44.2) open for clean melee swings.
		var inner_z := -5.85 if side < 0.0 else 5.85
		var outer_z := -10.45 if side < 0.0 else 10.45
		_rail(root, Vector3(41.0, GANTRY_Y, outer_z), Vector3(48.5, GANTRY_Y, outer_z), m)
		_rail(root, Vector3(48.45, GANTRY_Y, inner_z), Vector3(48.45, GANTRY_Y, outer_z), m)
		_rail(root, Vector3(41.0, GANTRY_Y, inner_z), Vector3(41.9, GANTRY_Y, inner_z), m)
		_rail(root, Vector3(44.1, GANTRY_Y, inner_z), Vector3(48.5, GANTRY_Y, inner_z), m)
		L.hanging_chain_lamp(game, root, Vector3(44.8, GANTRY_Y + 3.2, side * 8.2), 2.5, AMBER, 2.1, 8.5)
		_sign(
			root,
			Vector3(44.8, GANTRY_Y + 2.2, outer_z + (-0.12 if side > 0.0 else 0.12)),
			0.0 if side < 0.0 else PI,
			"NORTH SHACKLE GANTRY" if side < 0.0 else "SOUTH SHACKLE GANTRY",
			CRIMSON,
			m
		)


# =============================================================================
# Drydock Bulkhead Wall, Barricade & North Shortcut Gate (x = 50.5)
# =============================================================================

static func _build_bulkhead(root: Node3D, m: Dictionary, yard: Dictionary, launched: bool, shortcut_open: bool) -> void:
	# Solid masonry divider at x = 50.5 (11.5m high) with two apertures:
	#   - Center Slip Breach: z = -3.4..3.4, y = 0..6.2
	#   - North Arcade Shortcut: z = -14.0..-11.0, y = 0..3.8
	L.box(root, "bulkhead_wall_nn", Vector3(BULKHEAD_X, 5.75, -14.75), Vector3(1.0, 11.5, 1.5), m.basalt)
	L.box(root, "bulkhead_wall_nm", Vector3(BULKHEAD_X, 5.75, -7.2), Vector3(1.0, 11.5, 7.6), m.basalt)
	L.box(root, "bulkhead_wall_s", Vector3(BULKHEAD_X, 5.75, 9.45), Vector3(1.0, 11.5, 12.1), m.basalt)
	L.box(root, "bulkhead_lintel_center", Vector3(BULKHEAD_X, 8.85, 0.0), Vector3(1.0, 5.3, 6.8), m.basalt)
	L.box(root, "bulkhead_lintel_short", Vector3(BULKHEAD_X, 7.65, -12.5), Vector3(1.0, 7.7, 3.0), m.basalt)
	L.box(root, "bulkhead_cap", Vector3(BULKHEAD_X, 11.6, 0.0), Vector3(1.2, 0.24, 31.2), m.brass, false)

	# Massive riveted Bulkhead Barricade sealing the center breach before ship release.
	var barricade := L.box(
		root, "shipyard_bulkhead_barricade", Vector3(BULKHEAD_X, 3.1, 0.0), Vector3(0.95, 6.2, 6.8), m.timber
	) as StaticBody3D
	barricade.set_meta("interact_hint", "REINFORCED BULKHEAD  •  LAUNCH BELL-SLIP IV TO SMASH")
	for dz: float in [-2.4, -1.2, 0.0, 1.2, 2.4]:
		L.box(barricade, "iron_rib", Vector3(-0.5, 0.0, dz), Vector3(0.16, 6.0, 0.22), m.iron, false)
	for dy: float in [-1.8, 0.0, 1.8]:
		L.box(barricade, "cross_brace", Vector3(-0.54, dy, 0.0), Vector3(0.14, 0.34, 6.6), m.brass, false)
	for side: float in [-1.0, 1.0]:
		var slash := L.box(barricade, "warning_brace", Vector3(-0.58, 0.0, 0.0), Vector3(0.08, 4.6, 0.24), m.blood, false)
		slash.rotation.x = side * 0.68
	_sign(barricade, Vector3(-0.66, 0.55, 0.0), -PI * 0.5, "SEALED BULKHEAD  ·  LAUNCH HULL TO BREACH", CRIMSON, m)
	yard["barricade"] = barricade

	# Jagged splintered doorway frame revealed once the barricade is smashed.
	var splinters := Node3D.new()
	splinters.name = "breach_splinters"
	splinters.visible = launched
	root.add_child(splinters)
	for side: float in [-1.0, 1.0]:
		var beam := L.box(splinters, "jagged_timber", Vector3(BULKHEAD_X + 0.35, 1.4, side * 3.08), Vector3(1.1, 2.6, 0.36), m.timber, false)
		beam.rotation = Vector3(side * 0.22, side * 0.15, -0.18)
		L.box(splinters, "bent_iron", Vector3(BULKHEAD_X + 0.15, 5.75, side * 2.65), Vector3(0.8, 0.35, 0.9), m.iron, false).rotation.x = side * 0.45
	yard["splinters"] = splinters

	# North Arcade Shortcut Gate (barred from East Vault side).
	var gate_y := 5.8 if shortcut_open else 1.9
	var gate := L.box(
		root, "shipyard_shortcut_gate", Vector3(BULKHEAD_X, gate_y, -12.5), Vector3(0.38, 3.8, 3.0), m.iron
	) as StaticBody3D
	if shortcut_open:
		gate.collision_layer = 0
	for dz: float in [-1.0, 0.0, 1.0]:
		L.box(gate, "gate_rib", Vector3(0.0, 0.0, dz), Vector3(0.48, 3.8, 0.11), m.brass, false)
	gate.set_meta("interact_hint", "NORTH SHORTCUT GATE  •  BARRED FROM DRYDOCK VAULT")
	yard["shortcut_gate"] = gate
	_sign(root, Vector3(BULKHEAD_X - 0.58, 3.95, -12.5), -PI * 0.5, "NORTH SHORTCUT  ·  BARRED INSIDE", AMBER, m)
	_sign(root, Vector3(BULKHEAD_X + 0.58, 3.95, -12.5), PI * 0.5, "NORTH ARCADE  ·  TO WEST BRIDGE", TEAL, m)


# =============================================================================
# Impressive Suspended Ships
# =============================================================================

static func _build_ships(game, root: Node3D, m: Dictionary, yard: Dictionary, launched: bool) -> void:
	# 1. Primary Hero Vessel: BELL-SLIP IV (prow aimed +X directly at the Bulkhead Barricade).
	var ship := Node3D.new()
	ship.name = "bell_slip_vessel"
	ship.position = SHIP_CRASH_POS if launched else SHIP_PARK_POS
	ship.rotation = SHIP_CRASH_ROT if launched else Vector3.ZERO
	root.add_child(ship)

	# Stepped timber hull & iron ram-prow (length ~13.6m along X, beam ~4.0m along Z).
	L.box(ship, "keel_spine", Vector3(0.0, -1.05, 0.0), Vector3(11.2, 0.48, 1.25), m.iron, false)
	L.box(ship, "lower_hull", Vector3(-0.3, -0.45, 0.0), Vector3(10.8, 0.95, 2.75), m.timber, false)
	L.box(ship, "upper_hull", Vector3(-0.4, 0.35, 0.0), Vector3(11.6, 0.95, 3.75), m.timber, false)
	# Tapered prow & forged iron battering beak (+X).
	L.box(ship, "prow_cheek", Vector3(5.6, 0.05, 0.0), Vector3(2.1, 1.35, 2.2), m.timber, false)
	var ram := L.cone(ship, "iron_ram_beak", Vector3(6.85, -0.05, 0.0), 0.72, 0.14, 2.1, m.iron, 6)
	ram.rotation.z = -PI * 0.5
	L.cylinder(ship, "ram_collar", Vector3(6.1, -0.05, 0.0), 0.82, 0.28, m.brass, false, 10).rotation.z = PI * 0.5
	# Stern castle & transom (-X).
	L.box(ship, "stern_transom", Vector3(-6.2, 0.55, 0.0), Vector3(1.4, 1.5, 3.1), m.dark, false)
	L.box(ship, "stern_rail", Vector3(-6.7, 1.45, 0.0), Vector3(0.24, 0.6, 3.2), m.brass, false)
	# Gunwales & external brass/iron hull ribs.
	for side: float in [-1.0, 1.0]:
		L.box(ship, "gunwale", Vector3(-0.3, 1.02, side * 1.82), Vector3(11.8, 0.46, 0.24), m.dark, false)
		L.box(ship, "gunwale_trim", Vector3(-0.3, 1.28, side * 1.82), Vector3(11.8, 0.1, 0.3), m.brass, false)
		_sign(ship, Vector3(0.5, 0.38, side * 1.94), 0.0 if side > 0.0 else PI, "BELL-SLIP IV", AMBER, m)
	for rx: float in [-4.5, -2.5, -0.5, 1.5, 3.5]:
		L.box(ship, "hull_rib", Vector3(rx, -0.1, 0.0), Vector3(0.24, 2.05, 3.92), m.iron, false)
		L.box(ship, "hull_brass_band", Vector3(rx, 0.35, 0.0), Vector3(0.28, 0.24, 3.98), m.brass, false)

	# Mid-deck belfry cradle with bronze ship's bell.
	for sx: float in [-0.95, 0.95]:
		for sz: float in [-0.85, 0.85]:
			L.cylinder(ship, "belfry_post", Vector3(sx, 2.05, sz), 0.11, 2.2, m.iron, false, 8)
	L.box(ship, "belfry_cap", Vector3(0.0, 3.15, 0.0), Vector3(2.4, 0.28, 2.2), m.brass, false)
	L.cone(ship, "vessel_bell", Vector3(0.0, 2.25, 0.0), 0.56, 0.24, 0.88, m.brass, 12)

	# Bow & stern hanging lantern glows.
	var bow_glow := OmniLight3D.new()
	bow_glow.position = Vector3(6.2, 1.35, 0.0)
	bow_glow.light_color = AMBER
	bow_glow.light_energy = 2.6
	bow_glow.omni_range = 10.0
	ship.add_child(bow_glow)
	L.cylinder(ship, "bow_lamp_core", Vector3(6.2, 1.35, 0.0), 0.22, 0.42, m.ember, false, 8)
	L.cylinder(ship, "stern_lamp_core", Vector3(-6.4, 1.9, 0.0), 0.22, 0.42, m.mana, false, 8)

	# Overhead suspension sling chains attached to the vessel's slip-trolley.
	for sx: float in [-4.2, 4.2]:
		for sz: float in [-1.85, 1.85]:
			L.hanging_chain(ship, Vector3(sx, 8.8, sz), Vector3(sx, 1.1, sz), 0.11, m.iron)
		L.box(ship, "trolley_bogie", Vector3(sx, 8.85, 0.0), Vector3(1.1, 0.42, 4.3), m.brass, false)
	yard["ship"] = ship

	# 2. Secondary Vessel: TIDE-WRIGHT (inverted keel-up hulk suspended high in the north bay!).
	var hulk := Node3D.new()
	hulk.name = "inverted_hulk_tide_wright"
	hulk.position = Vector3(33.5, 10.6, -9.2)
	hulk.rotation = Vector3(PI, 0.12, 0.04)
	root.add_child(hulk)
	L.box(hulk, "hulk_keel", Vector3(0.0, -0.95, 0.0), Vector3(10.2, 0.42, 1.0), m.iron, false)
	L.box(hulk, "hulk_belly", Vector3(0.0, -0.35, 0.0), Vector3(9.8, 0.9, 2.5), m.timber, false)
	L.box(hulk, "hulk_body", Vector3(0.0, 0.45, 0.0), Vector3(10.6, 0.9, 3.3), m.dark, false)
	L.cone(hulk, "hulk_prow", Vector3(5.6, 0.1, 0.0), 0.95, 0.12, 1.9, m.timber, 6).rotation.z = -PI * 0.5
	for rx: float in [-3.5, -1.2, 1.2, 3.5]:
		L.box(hulk, "hulk_rib", Vector3(rx, 0.0, 0.0), Vector3(0.2, 1.85, 3.46), m.brass, false)
	# Dangling inverted mast-stump & sea-lantern hanging down toward the shipyard floor.
	L.cylinder(hulk, "inverted_mast", Vector3(0.0, 1.8, 0.0), 0.2, 2.6, m.timber, false, 8)
	L.cylinder(hulk, "hulk_lamp", Vector3(0.0, 3.1, 0.0), 0.24, 0.46, m.mana, false, 8)
	for sx: float in [-3.6, 3.6]:
		for sz: float in [-1.5, 1.5]:
			L.hanging_chain(hulk, Vector3(sx, -4.8, sz), Vector3(sx, -0.6, sz), 0.095, m.iron)
	yard["hulk"] = hulk

	# 3. Third Accent Skiff hanging upside-down over the East Vault.
	var skiff := Node3D.new()
	skiff.name = "vault_hanging_skiff"
	skiff.position = Vector3(55.5, 10.8, 6.2)
	skiff.rotation = Vector3(PI, -0.35, -0.05)
	root.add_child(skiff)
	L.box(skiff, "skiff_hull", Vector3(0.0, 0.0, 0.0), Vector3(5.6, 0.85, 2.0), m.timber, false)
	L.box(skiff, "skiff_keel", Vector3(0.0, -0.52, 0.0), Vector3(5.8, 0.24, 0.48), m.brass, false)
	for sx: float in [-2.0, 2.0]:
		L.hanging_chain(skiff, Vector3(sx, -4.6, 0.0), Vector3(sx, -0.4, 0.0), 0.08, m.iron)
	yard["skiff"] = skiff


# =============================================================================
# Two-Solution Puzzle Rig (Counterweights + Tension Shackles)
# =============================================================================

static func _build_puzzle_rig(game, root: Node3D, m: Dictionary, yard: Dictionary, launched: bool) -> void:
	# Shipwright's Manifest Post (West Quay).
	var post := Node3D.new()
	post.name = "shipyard_manifest_post"
	post.position = MANIFEST_POS
	root.add_child(post)
	L.cylinder(post, "post_shaft", Vector3(0.0, 0.72, 0.0), 0.09, 1.44, m.brass, true, 10)
	var board := _sign(post, Vector3(0.0, 1.55, 0.0), PI * 0.25, "BELL-SLIP IV  ·  MANIFEST", AMBER, m)
	board.font_size = 34

	# Ballast Cargo Recall Lever (West Quay).
	var recall := L.lever(root, "ballast_recall_lever", RECALL_POS, m.iron, m.brass, "[ E ] RECALL BALLAST CRATES")
	recall.rotation.y = PI * 0.5
	_sign(root, RECALL_POS + Vector3(0.0, 2.05, 0.0), PI * 0.5, "RECALL BALLAST", AMBER, m)
	yard["recall_arm"] = recall.get_meta("lever_arm")

	# Solution A: Twin Floor Counterweight Scale Pans + Floor Conduits + Winch Drums.
	for i in 2:
		var pan: Vector3 = PAN_N if i == 0 else PAN_S
		var side := -1.0 if i == 0 else 1.0
		L.cylinder(root, "scale_pan_rim_%d" % i, pan + Vector3.UP * 0.024, 1.32, 0.048, m.brass, false, 24)
		var plate := L.cylinder(root, "scale_pan_plate_%d" % i, pan + Vector3.UP * 0.052, 1.12, 0.036, m.mana if launched else m.dark, false, 24)
		yard.pan_plates.append(plate.get_child(0))
		for corner: Vector2 in [Vector2(-0.55, -0.55), Vector2(0.55, -0.55), Vector2(-0.55, 0.55), Vector2(0.55, 0.55)]:
			L.box(plate, "corner_rivet", Vector3(corner.x, 0.025, corner.y), Vector3(0.14, 0.03, 0.14), m.copper, false)
		var lbl := _sign(
			root,
			pan + Vector3(0.0, 2.35, side * 1.45),
			0.0 if i == 0 else PI,
			"SLIP RELEASED" if launched else "SCALE PAN  ·  LOAD BALLAST",
			TEAL if launched else AMBER,
			m
		)
		yard.pan_labels.append(lbl)
		var conduit := L.add_floor_conduit(
			root,
			PackedVector3Array([pan + Vector3(1.25, 0.0, 0.0), Vector3(38.5, 0.0, pan.z), Vector3(38.5, 0.0, side * 2.5)]),
			m.copper,
			m.mana,
			0.18
		)
		L.set_floor_conduit_powered(conduit, launched)
		yard.pan_conduits.append(conduit)
		# Overhead winding drum paired with each scale pan.
		var drum := _build_drum(root, Vector3(38.5, 12.6, side * 3.1), 1.15, m)
		yard.winch_drums.append(drum)

	# Two Iron-Bound Ballast Cargo Crates (pushable / graspable with [G]).
	var starts := [CRATE_N_START, CRATE_S_START]
	for i in 2:
		var cid := "shipyard_ballast_%d" % i
		var crate := L.add_pushable_block(game, starts[i], cid, Vector3(1.12, 1.08, 1.12), m.copper)
		crate.set_meta("interact_hint", "IRON BALLAST CRATE  •  PUSH OR GRASP [G] ONTO SCALE PAN")
		L.cylinder(crate, "lift_ring", Vector3(0.0, 0.62, 0.0), 0.18, 0.24, m.brass, false, 12)
		for sz: float in [-0.585, 0.585]:
			L.box(crate, "ballast_plate", Vector3(0.0, 0.0, sz), Vector3(0.52, 0.52, 0.04), m.brass, false).rotation.z = PI * 0.25
			L.cylinder(crate, "ballast_glyph", Vector3(0.0, 0.0, sz + signf(sz) * 0.02), 0.14, 0.03, m.mana, false, 8).rotation.x = PI * 0.5
		yard.crates.append(crate)

	# Solution B: Twin Tension Shackles on North & South Gantries + Diagonal Tension Chains.
	var shackle_specs := [
		{"id": SHACKLE_N_ID, "pos": SHACKLE_N_POS, "side": -1.0},
		{"id": SHACKLE_S_ID, "pos": SHACKLE_S_POS, "side": 1.0},
	]
	for i in 2:
		var spec: Dictionary = shackle_specs[i]
		var sp: Vector3 = spec.pos
		var side: float = spec.side
		var sid: String = spec.id
		# Fixed iron bollard housing on the gantry edge.
		L.box(root, "shackle_arm_%d" % i, Vector3(sp.x, 3.5, side * 5.25), Vector3(1.0, 0.6, 1.2), m.iron, false)
		L.box(root, "shackle_housing_%d" % i, sp + Vector3(0.0, -0.55, side * 0.65), Vector3(1.15, 1.25, 0.42), m.iron, false)
		L.box(root, "shackle_cap_%d" % i, sp + Vector3(0.0, 0.635, side * 0.35), Vector3(1.25, 0.16, 0.55), m.brass, false)
		# Read from the hall below and from the gantry, where the breaking is done.
		for face: float in [0.0, 1.0]:
			_sign(
				root,
				sp + Vector3(0.0, 0.98, side * (0.55 + face * 0.09)),
				PI * face if side < 0.0 else PI * (1.0 - face),
				"TENSION SHACKLE  ·  SMASH TO CUT",
				CRIMSON,
				m
			)
		# Diagonal iron tension chain connecting shackle to parked ship flank.
		var chain_holder := Node3D.new()
		chain_holder.name = "tension_chain_%d" % i
		root.add_child(chain_holder)
		L.hanging_chain(chain_holder, sp, Vector3(41.2, 4.95, side * 1.85), 0.1, m.iron)
		var already_cut: bool = launched or (yard.n_snapped if i == 0 else yard.s_snapped)
		chain_holder.visible = not already_cut
		yard.tension_chains.append(chain_holder)

		# Breakable crimson shackle block (if not launched and not already broken).
		if not already_cut:
			L.add_rotten_barricade(game, sp, sid, Vector3(0.86, 1.15, 0.42))
			var shackle: RigidBody3D = game.breakables.back()
			shackle.get_child(0).material_override = m.blood
			shackle.set_meta("loot", "none")
			shackle.set_meta("interact_hint", "RED TENSION SHACKLE  •  SMASH [1/2/3/4] TO SEVER")
			for s_rot: float in [-1.0, 1.0]:
				L.box(shackle, "caution_x", Vector3(0.0, 0.0, side * 0.23), Vector3(0.11, 0.96, 0.05), m.brass, false).rotation.z = s_rot * 0.55
			yard.shackles.append(shackle)
		else:
			yard.shackles.append(null)

	# Two tactical Explosive Alchemical Casks on the gantries (usable on shackles or enemies!).
	L.add_explosive_cask(game, Vector3(43.2, GANTRY_Y, -7.4), "shipyard_cask_n")
	L.add_explosive_cask(game, Vector3(46.2, GANTRY_Y, 8.2), "shipyard_cask_s")


# =============================================================================
# East Drydock Vault: Payoff, Font, Pickups & Shortcut Lever
# =============================================================================

static func _build_vault_and_payoff(
	game, root: Node3D, st: Dictionary, m: Dictionary, yard: Dictionary, launched: bool, done: bool, shortcut_open: bool
) -> void:
	# Harbormaster's Slip-Bell Shrine at (56.2, 0, 0).
	var shrine := Node3D.new()
	shrine.name = "harbormaster_slip_bell"
	shrine.position = SLIP_BELL_POS
	root.add_child(shrine)
	L.cylinder(shrine, "dais_step", Vector3(0.0, 0.08, 0.0), 2.1, 0.16, m.stone, false, 8)
	L.cylinder(shrine, "dais_trim", Vector3(0.0, 0.17, 0.0), 1.85, 0.06, m.brass, false, 8)
	for side: float in [-1.0, 1.0]:
		L.cylinder(shrine, "belfry_pillar", Vector3(0.0, 1.75, side * 1.15), 0.16, 3.5, m.iron, true, 10)
		L.cylinder(shrine, "pillar_collar", Vector3(0.0, 3.45, side * 1.15), 0.24, 0.18, m.brass, false, 10)
	L.box(shrine, "belfry_yoke", Vector3(0.0, 3.52, 0.0), Vector3(0.45, 0.34, 2.75), m.brass, false)
	L.hanging_chain(shrine, Vector3(0.0, 3.4, 0.0), Vector3(0.0, 2.55, 0.0), 0.07, m.iron)
	L.cone(shrine, "slip_bell_body", Vector3(0.0, 2.08, 0.0), 0.62, 0.25, 0.95, m.brass, 14)
	L.box(shrine, "ledger_lectern", Vector3(-0.95, 0.55, 0.0), Vector3(0.55, 1.1, 0.85), m.dark, false)
	L.box(shrine, "ledger_plate", Vector3(-0.95, 1.14, 0.0), Vector3(0.42, 0.06, 0.68), m.brass, false)

	var bell_light: OmniLight3D = game._light(SLIP_BELL_POS + Vector3(-0.4, 2.4, 0.0), TEAL if done else AMBER, 3.8 if done else 2.8, 12.0)
	var bell_sign := _sign(
		root,
		SLIP_BELL_POS + Vector3(-0.26, 3.44, 0.0),
		-PI * 0.5,
		"BELL-SLIP RELEASED" if done else "HARBOURMASTER'S SLIP-BELL",
		TEAL if done else AMBER,
		m
	)
	yard["bell_light"] = bell_light
	yard["bell_sign"] = bell_sign

	# Vault lighting, supplies & Alchemical Font.
	L.hanging_chain_lamp(game, root, Vector3(54.8, 5.2, -8.5), 3.4, TEAL, 2.4, 11.0)
	L.hanging_chain_lamp(game, root, Vector3(54.8, 5.2, 8.5), 3.4, AMBER, 2.4, 11.0)
	L.add_alchemical_font(game, Vector3(56.2, 0.0, 10.5))
	game._pickup(Vector3(56.2, 0.65, -3.2), "flask", "hollow_shipyard_vault_flask")
	game._pickup(Vector3(56.2, 0.65, 3.2), "mana", "hollow_shipyard_vault_mana")
	game._pickup(Vector3(54.2, 0.65, 6.2), "green", "hollow_shipyard_vault_green")
	if launched and str(st.get("shipyard_method", "")) == "counterweight":
		game._pickup(Vector3(52.5, 0.65, 0.0), "flask", "hollow_shipyard_clean_flask")

	# North Shortcut Lever inside East Vault.
	var sc_lever := L.lever(root, "shortcut_unbar_lever", SHORTCUT_LEVER_POS, m.iron, m.brass, "[ E ] UNBAR NORTH SHORTCUT")
	sc_lever.rotation.y = -PI * 0.5
	var sc_arm: Node3D = sc_lever.get_meta("lever_arm")
	if shortcut_open:
		sc_arm.rotation.x = -0.75
	yard["shortcut_arm"] = sc_arm


# =============================================================================
# Enemies / Encounter
# =============================================================================

static func _build_encounter(game, st: Dictionary, launched: bool) -> void:
	# Initial dockside crew: shrieker on floor, acolyte on North Gantry,
	# armored executioner guarding the slipway directly in front of the bulkhead!
	game._enemy(Vector3(31.5, 0.0, -3.4), false, "hollow_shipyard_shr_1", false, "shrieker")
	game._enemy(Vector3(45.5, GANTRY_Y, -8.4), false, "hollow_shipyard_aco_1", false, "acolyte")
	game._enemy(Vector3(44.5, 0.0, 0.0), true, "hollow_shipyard_exec_1", false, "executioner")
	if launched and bool(st.get("shipyard_ambush", false)):
		_spawn_vault_ambush(game, st)


static func _spawn_vault_ambush(game, st: Dictionary) -> void:
	st["shipyard_ambush"] = true
	game._enemy(Vector3(54.5, 0.0, -4.5), false, "hollow_shipyard_stk_1", false, "stalker")
	game._enemy(Vector3(54.5, 0.0, 4.5), false, "hollow_shipyard_shr_2", false, "shrieker")


# =============================================================================
# Runtime Step Logic
# =============================================================================

static func _step_sea_and_ships(game, st: Dictionary, yard: Dictionary, dt: float, t: float, phase: String) -> void:
	var prev_phase := str(yard.last_phase)
	if phase != prev_phase:
		yard.last_phase = phase
		if _player_in_shipyard(game):
			if phase == "warning":
				game._sound_at("chain_strain", SHIP_PARK_POS, 0.92)
				game._message("OVERHEAD SEA SWELLS  •  CLEAR THE CENTRE SLIP-TROUGH", 2.8)
			elif phase == "rise":
				game._sound_at("flood_rush", Vector3(41.0, 4.0, 0.0), 0.85)

	# Overhead inverted sea height & lighting response.
	var target_y := 15.4 + sin(t * 0.7) * 0.12
	var target_col := SEA_CALM
	var target_energy := 3.5
	var sway_amp := 0.025
	var sway_freq := 0.8
	if phase == "warning":
		target_y = 14.95 + sin(t * 2.2) * 0.22
		target_col = SEA_WARN
		target_energy = 4.4 + sin(t * 6.0) * 0.65
		sway_amp = 0.065
		sway_freq = 2.0
	elif phase == "rise":
		target_y = 14.35 + sin(t * 3.4) * 0.30
		target_col = SEA_RISE
		target_energy = 5.4 + sin(t * 7.5) * 0.85
		sway_amp = 0.11
		sway_freq = 3.1

	var sea_canopy: Node3D = yard.get("sea_canopy")
	if is_instance_valid(sea_canopy):
		sea_canopy.position.y = lerpf(sea_canopy.position.y, target_y, minf(1.0, dt * 4.0))
	for light_v: Variant in yard.sea_lights:
		if is_instance_valid(light_v):
			var l := light_v as OmniLight3D
			l.light_color = l.light_color.lerp(target_col, minf(1.0, dt * 4.5))
			l.light_energy = lerpf(l.light_energy, target_energy, minf(1.0, dt * 4.5))

	# Brine mist jets telegraphing warning/rise along the center slip-trough.
	var jets_on := phase == "warning" or phase == "rise"
	for jet_v: Variant in yard.rise_jets:
		if is_instance_valid(jet_v):
			(jet_v as GPUParticles3D).emitting = jets_on

	# Sway inverted secondary ships continuously with the overhead sea.
	var hulk: Node3D = yard.get("hulk")
	if is_instance_valid(hulk):
		hulk.rotation.x = PI + sin(t * sway_freq + 0.6) * sway_amp
		hulk.rotation.z = 0.04 + cos(t * sway_freq * 0.7) * (sway_amp * 0.6)
	var skiff: Node3D = yard.get("skiff")
	if is_instance_valid(skiff):
		skiff.rotation.x = PI + sin(t * sway_freq + 1.8) * (sway_amp * 1.15)
		skiff.rotation.z = -0.05 + cos(t * sway_freq * 0.85) * (sway_amp * 0.7)

	# Sway primary vessel while parked (including heel tilt if one shackle was severed).
	var launched: bool = bool(st.get("shipyard_launched", false)) or bool(st.get("shipyard_done", false))
	var ship: Node3D = yard.get("ship")
	if not launched and is_instance_valid(ship):
		var heel := 0.0
		if bool(yard.n_snapped) and not bool(yard.s_snapped):
			heel = 0.22
		elif bool(yard.s_snapped) and not bool(yard.n_snapped):
			heel = -0.22
		ship.rotation.x = lerpf(ship.rotation.x, heel + sin(t * sway_freq) * sway_amp, minf(1.0, dt * 5.0))
		ship.rotation.z = cos(t * sway_freq * 0.65) * (sway_amp * 0.5)
		ship.position.y = SHIP_PARK_POS.y + sin(t * sway_freq * 1.1) * (0.06 if phase == "calm" else 0.14)

	# Non-lethal brine undertow hazard in the exposed center slip-trough during "rise".
	if phase == "rise":
		yard.rise_tick = maxf(0.0, float(yard.rise_tick) - dt)
		if float(yard.rise_tick) <= 0.0 and _apply_player_rise_undertow(game):
			yard.rise_tick = 1.35
		yard.enemy_rise_tick = maxf(0.0, float(yard.enemy_rise_tick) - dt)
		if float(yard.enemy_rise_tick) <= 0.0 and _apply_enemy_rise_undertow(game):
			yard.enemy_rise_tick = 1.35
	else:
		yard.rise_tick = 0.0
		yard.enemy_rise_tick = 0.0


static func _apply_player_rise_undertow(game) -> bool:
	if not is_instance_valid(game.player):
		return false
	var p: Vector3 = game.player.global_position
	if not _in_slip_trough(p):
		return false
	# Push safely clear toward the nearer shelter edge; NEVER instant-kill.
	var push_dir := 1.0 if p.z >= 0.0 else -1.0
	game.player.global_position.z = clampf(p.z + push_dir * 0.75, -4.2, 4.2)
	var dmg := mini(8, maxi(0, int(game.hp) - 1))
	if dmg > 0:
		game._hurt(dmg, Vector3(p.x, 4.0, 0.0), SEA_RISE)
	game._message("OVERHEAD SEA SURGE  •  TAKE SHELTER UNDER ARCADES OR GANTRIES", 2.0)
	return true


static func _apply_enemy_rise_undertow(game) -> bool:
	var hit_any := false
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v) or not (e_v is CharacterBody3D):
			continue
		var e := e_v as CharacterBody3D
		if bool(e.get_meta("boss", false)):
			continue
		if _in_slip_trough(e.global_position):
			game._damage_enemy(e, 12, false)
			hit_any = true
	return hit_any


static func _step_puzzle(game, st: Dictionary, yard: Dictionary, dt: float) -> void:
	var m: Dictionary = game.mats

	# Check Solution B: Tension Shackles severed via melee/bolt/spell/cask.
	var broken: Array = st.get("broken", [])
	var n_cut := broken.has(SHACKLE_N_ID)
	var s_cut := broken.has(SHACKLE_S_ID)
	if n_cut and not bool(yard.n_snapped):
		yard.n_snapped = true
		_hide_chain(yard, 0)
		game._sound_at("chain_snap", SHACKLE_N_POS, 1.05)
		if not s_cut:
			_banner(game, "NORTH SLIP-CHAIN PARTED  •  SEVER THE SOUTH SHACKLE!", CRIMSON)
	if s_cut and not bool(yard.s_snapped):
		yard.s_snapped = true
		_hide_chain(yard, 1)
		game._sound_at("chain_snap", SHACKLE_S_POS, 0.95)
		if not n_cut:
			_banner(game, "SOUTH SLIP-CHAIN PARTED  •  SEVER THE NORTH SHACKLE!", CRIMSON)
	if n_cut and s_cut:
		_start_launch(game, st, yard, "shackles")
		return

	# Check Solution A: Twin Counterweight Scale Pans.
	var both := true
	var pans := [PAN_N, PAN_S]
	for i in 2:
		var weighted := _pan_weighted(game, pans[i], yard.crates)
		if weighted != bool(yard.pan_down[i]):
			yard.pan_down[i] = weighted
			_set_pan_visual(yard, m, i, weighted)
			game._sound_at("lever", pans[i], 1.25 if weighted else 0.8)
		both = both and weighted

	if both:
		yard.balance_t = float(yard.balance_t) + dt
		if float(yard.balance_t) >= 0.35:
			_start_launch(game, st, yard, "counterweight")
	else:
		yard.balance_t = 0.0


static func _start_launch(game, st: Dictionary, yard: Dictionary, method: String) -> void:
	st["shipyard_launched"] = true
	st["shipyard_method"] = method
	yard.launching = true
	yard.launch_t = 0.0
	yard.impacted = false

	# Clear any remaining tension shackles/chains cleanly.
	for i in 2:
		_hide_chain(yard, i)
		var sh: Variant = yard.shackles[i]
		if is_instance_valid(sh):
			var rb := sh as RigidBody3D
			game.breakables.erase(rb)
			rb.collision_layer = 0
			rb.hide()
		_set_pan_visual(yard, game.mats, i, true)
		var lbl: Label3D = yard.pan_labels[i]
		if is_instance_valid(lbl):
			lbl.text = "LAUNCHING!"

	if method == "counterweight":
		game._sound_at("bell", SHIP_PARK_POS, 1.15)
		game._sound_at("iron_release", SHIP_PARK_POS, 0.9)
		_banner(game, "COUNTERWEIGHTS BALANCED  •  BELL-SLIP IV LAUNCHING!", TEAL)
	else:
		game._sound_at("chain_snap", SHIP_PARK_POS, 0.85)
		game._sound_at("bell_crack", SHIP_PARK_POS, 0.95)
		_banner(game, "SHACKLES SEVERED  •  BELL-SLIP IV BREAKING LOOSE!", CRIMSON)


static func _step_launch(game, st: Dictionary, yard: Dictionary, dt: float) -> void:
	yard.launch_t = float(yard.launch_t) + dt
	var lt: float = float(yard.launch_t)
	var ship: Node3D = yard.get("ship")

	# Spin overhead winch drums during the surge.
	for i in yard.winch_drums.size():
		var drum: Node3D = yard.winch_drums[i]
		if is_instance_valid(drum):
			drum.rotation.z += dt * (7.0 if i == 0 else -7.0)

	if lt < LAUNCH_IMPACT_T:
		var u := clampf(lt / LAUNCH_IMPACT_T, 0.0, 1.0)
		var ease_in := u * u
		if is_instance_valid(ship):
			ship.position = SHIP_PARK_POS.lerp(SHIP_IMPACT_POS, ease_in)
			ship.rotation = Vector3(0.0, 0.0, lerpf(0.0, -0.18, ease_in))
		return

	if not bool(yard.impacted):
		_resolve_ship_impact(game, st, yard)

	var v := clampf((lt - LAUNCH_IMPACT_T) / maxf(0.01, LAUNCH_DUR - LAUNCH_IMPACT_T), 0.0, 1.0)
	var ease_out := 1.0 - (1.0 - v) * (1.0 - v)
	if is_instance_valid(ship):
		ship.position = SHIP_IMPACT_POS.lerp(SHIP_CRASH_POS, ease_out)
		ship.rotation = Vector3(0.0, 0.0, -0.18).lerp(SHIP_CRASH_ROT, ease_out)

	if lt >= LAUNCH_DUR:
		yard.launching = false
		_apply_breached_state(yard, game.mats)


static func _resolve_ship_impact(game, st: Dictionary, yard: Dictionary) -> void:
	yard.impacted = true
	var impact := Vector3(BULKHEAD_X, 2.0, 0.0)

	# Shatter bulkhead barricade.
	var barricade: StaticBody3D = yard.get("barricade")
	if is_instance_valid(barricade):
		barricade.collision_layer = 0
		barricade.hide()
	var splinters: Node3D = yard.get("splinters")
	if is_instance_valid(splinters):
		splinters.visible = true

	game._sound_at("collapse", impact, 0.9)
	game._sound_at("impact_deep", impact, 0.85)
	game._sound_at("bell", impact, 0.72)
	game._shockwave(impact, AMBER, 8.5)
	if game.get("camera_shake") is float:
		game.camera_shake = maxf(float(game.camera_shake), 0.62)
	for i in 12:
		var mat: Material = game.mats.timber if i % 3 != 0 else game.mats.iron
		var offset := Vector3(
			(float(i % 3) - 1.0) * 0.45,
			0.5 + float(i % 4) * 0.75,
			(float(i % 5) - 2.0) * 0.95
		)
		var vel := Vector3(4.5 + float(i % 4) * 1.4, 2.5 + float(i % 3) * 1.6, (float(i % 5) - 2.0) * 1.8)
		game._debris_piece(impact + offset, Vector3(0.32, 0.24, 0.44), mat, vel)

	# Crush any non-boss enemy caught in the slip-smash corridor!
	var crushed_any := false
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v) or not (e_v is CharacterBody3D):
			continue
		var e := e_v as CharacterBody3D
		if bool(e.get_meta("boss", false)):
			continue
		var ep := e.global_position
		if ep.x >= 36.0 and ep.x <= 52.0 and absf(ep.z) <= 3.5 and ep.y < 4.5:
			game._damage_enemy(e, 340)
			crushed_any = true
	if crushed_any:
		_banner(game, "BELL-SLIP CRUSH  •  BULKHEAD BREACHED!", AMBER)
	else:
		_banner(game, "BULKHEAD BREACHED  •  DRYDOCK VAULT OPEN!", AMBER)

	# Never instant-kill the player if they ran into the smash corridor: push clear + non-lethal bruise.
	if is_instance_valid(game.player):
		var p: Vector3 = game.player.global_position
		if p.x >= 37.5 and p.x <= 51.8 and absf(p.z) <= 3.3 and p.y < 3.6:
			var side := 1.0 if p.z >= 0.0 else -1.0
			game.player.global_position.z = side * 4.5
			var bruise := mini(20, maxi(0, int(game.hp) - 1))
			if bruise > 0:
				game._hurt(bruise, impact, AMBER)
			game._message("THROWN CLEAR OF THE LAUNCHING HULL!", 2.5)

	# Story beat & clean-launch bonus reward.
	var method := str(st.get("shipyard_method", "counterweight"))
	if method == "counterweight":
		game._pickup(Vector3(52.5, 0.65, 0.0), "flask", "hollow_shipyard_clean_flask")
		game._story_event(
			"hollow_shipyard_breach_clean",
			"A CLEAN LAUNCH",
			"Both ballast pans sank together. Bell-Slip IV slid true down her grease-rails and broke the bulkhead cleanly, leaving an intact flask amid the stern rigging.",
			"CLEAN LAUNCH  •  BONUS FLASK AT THE BREACH"
		)
	else:
		game._story_event(
			"hollow_shipyard_breach_cut",
			"SEVERED AT THE SHACKLES",
			"Both red tension shackles parted at once. Bell-Slip IV pitched off her cradle and tore straight through the drydock bulkhead in a storm of iron and splinters.",
			"BULKHEAD SHATTERED  •  ENTER THE DRYDOCK VAULT"
		)

	# Spawn East Drydock Vault ambush guardians.
	if not bool(st.get("shipyard_ambush", false)):
		_spawn_vault_ambush(game, st)


static func _step_shortcut_gate(yard: Dictionary, dt: float) -> void:
	if not bool(yard.gate_opening):
		return
	yard.gate_t = minf(1.0, float(yard.gate_t) + dt / 0.75)
	var gate: StaticBody3D = yard.get("shortcut_gate")
	if is_instance_valid(gate):
		var u := float(yard.gate_t)
		gate.position.y = lerpf(1.9, 5.8, 1.0 - (1.0 - u) * (1.0 - u))
	if float(yard.gate_t) >= 1.0:
		yard.gate_opening = false


# =============================================================================
# Actions & State Sync Helpers
# =============================================================================

static func _complete_shipyard(game, st: Dictionary, yard: Dictionary) -> void:
	st["shipyard_done"] = true
	st["shipyard_launched"] = true
	game._sound_at("bell", SLIP_BELL_POS, 0.78)
	game._sound_at("chime", SLIP_BELL_POS, 1.15)
	game._shockwave(SLIP_BELL_POS + Vector3.UP * 1.6, TEAL, 6.5)

	# Restore vitality & mana as the shipyard ward payoff.
	game.hp = maxi(int(game.hp), int(game.max_hp))
	game.mana = int(game.max_mana)
	game.green_mana = int(game.max_mana)
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()

	var bell_light: OmniLight3D = yard.get("bell_light")
	if is_instance_valid(bell_light):
		bell_light.light_color = TEAL
		bell_light.light_energy = 4.0
	var bell_sign: Label3D = yard.get("bell_sign")
	if is_instance_valid(bell_sign):
		bell_sign.text = "BELL-SLIP RELEASED"
		bell_sign.modulate = TEAL

	game._story_event(
		"hollow_shipyard_done",
		"THE BELL-SLIP LEDGER",
		"Every raft promised to the Lower Ward on Tithe Night ended up strung here beneath an upside-down sea, ballast still lashed to the deck. When the Slip-Bell rang, the brass tallies fell silent. The north service gate leads back under shelter to the bridge.",
		"BELL-SLIP RELEASED  •  VITALITY RESTORED"
	)
	_banner(game, "BELL-SLIP COMPLETE  •  UNBAR THE NORTH ARCADE SHORTCUT", TEAL)


static func _open_shortcut(game, st: Dictionary, yard: Dictionary) -> void:
	st["shipyard_shortcut"] = true
	var gate: StaticBody3D = yard.get("shortcut_gate")
	if is_instance_valid(gate):
		gate.collision_layer = 0
	var arm: Node3D = yard.get("shortcut_arm")
	if is_instance_valid(arm):
		arm.rotation.x = -0.75
	yard.gate_opening = true
	yard.gate_t = 0.0
	game._sound_at("iron_release", SHORTCUT_GATE_POS, 1.0)
	game._sound_at("gate_grind", SHORTCUT_GATE_POS, 0.92)
	_banner(game, "NORTH ARCADE SHORTCUT OPEN  •  SHELTERED ROUTE TO WEST BRIDGE", TEAL)


static func _recall_crates(game, yard: Dictionary) -> void:
	var starts := [CRATE_N_START, CRATE_S_START]
	for i in mini(2, yard.crates.size()):
		var crate: RigidBody3D = yard.crates[i]
		if not is_instance_valid(crate):
			continue
		if game.held_body == crate and game.has_method("_toggle_grasp"):
			game._toggle_grasp()
		crate.linear_velocity = Vector3.ZERO
		crate.angular_velocity = Vector3.ZERO
		crate.global_position = starts[i]
		crate.sleeping = false
	yard.balance_t = 0.0
	game._sound_at("lever", RECALL_POS, 1.05)
	game._message("BALLAST CRATES RETURNED TO THE DOCKS", 2.2)


static func _apply_breached_state(yard: Dictionary, m: Dictionary) -> void:
	var barricade: StaticBody3D = yard.get("barricade")
	if is_instance_valid(barricade):
		barricade.collision_layer = 0
		barricade.hide()
	var splinters: Node3D = yard.get("splinters")
	if is_instance_valid(splinters):
		splinters.visible = true
	var ship: Node3D = yard.get("ship")
	if is_instance_valid(ship):
		ship.position = SHIP_CRASH_POS
		ship.rotation = SHIP_CRASH_ROT
	for i in 2:
		_hide_chain(yard, i)
		_set_pan_visual(yard, m, i, true)
		var lbl: Label3D = yard.pan_labels[i]
		if is_instance_valid(lbl):
			lbl.text = "SLIP RELEASED"


static func _check_entry_beat(game, yard: Dictionary) -> void:
	if bool(yard.entered) or not is_instance_valid(game.player):
		return
	var p: Vector3 = game.player.global_position
	if p.x >= X_MIN + 1.2 and p.x <= X_MAX - 1.0 and absf(p.z) <= 15.0:
		yard.entered = true
		game._story_event(
			"hollow_shipyard_enter",
			"THE HANGING SHIPYARD",
			"Above the rafters, a dark sea holds its own keel-up hulls in iron slings. Bell-Slip IV hangs pointed straight at the sealed drydock bulkhead. Weight both ballast scale pans — or climb the gantries to sever both red tension shackles.",
			"THE HANGING SHIPYARD  •  RELEASE BELL-SLIP IV"
		)


static func _pan_weighted(game, pan: Vector3, crates: Array) -> bool:
	if is_instance_valid(game.player):
		var pf: Vector3 = game.player.global_position - pan
		if absf(pf.y) < 0.25 and Vector2(pf.x, pf.z).length() < 1.15:
			return true
	for c_v: Variant in crates:
		if not is_instance_valid(c_v):
			continue
		var crate := c_v as RigidBody3D
		if game.held_body == crate:
			continue
		if crate.linear_velocity.length_squared() > 1.21:
			continue
		var d := crate.global_position - pan
		if absf(d.y - 0.54) < 0.35 and Vector2(d.x, d.z).length() < 1.15:
			return true
	return false


static func _set_pan_visual(yard: Dictionary, m: Dictionary, i: int, on: bool) -> void:
	var plate: MeshInstance3D = yard.pan_plates[i]
	if is_instance_valid(plate):
		plate.material_override = m.mana if on else m.dark
	var lbl: Label3D = yard.pan_labels[i]
	if is_instance_valid(lbl):
		lbl.text = "SCALE WEIGHTED" if on else "SCALE PAN  ·  LOAD BALLAST"
		lbl.modulate = TEAL if on else AMBER
	var conduit: Node3D = yard.pan_conduits[i]
	if is_instance_valid(conduit):
		L.set_floor_conduit_powered(conduit, on)


static func _hide_chain(yard: Dictionary, i: int) -> void:
	if i < yard.tension_chains.size() and is_instance_valid(yard.tension_chains[i]):
		(yard.tension_chains[i] as Node3D).visible = false


static func _in_slip_trough(p: Vector3) -> bool:
	return p.x >= 32.5 and p.x <= 49.5 and absf(p.z) < 2.6 and p.y < 2.2


static func _player_in_shipyard(game) -> bool:
	if not is_instance_valid(game.player):
		return false
	var p: Vector3 = game.player.global_position
	return p.x >= X_MIN and p.x <= X_MAX and p.z >= Z_MIN and p.z <= Z_MAX


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


# =============================================================================
# Local Visual Builders
# =============================================================================

static func _sign(parent: Node3D, pos: Vector3, yaw: float, value: String, tint: Color, m: Dictionary) -> Label3D:
	var board := L.box(parent, "enamel_plate", pos, Vector3(3.1, 0.52, 0.09), m.iron, false)
	board.rotation.y = yaw
	board.add_to_group(&"hung_plates")
	var text := Label3D.new()
	text.text = value
	text.font_size = 36
	text.pixel_size = 0.0048
	text.position.z = 0.055
	text.modulate = tint
	text.outline_size = 7
	text.outline_modulate = Color("110d14")
	text.shaded = false
	board.add_child(text)
	return text


static func _rail(root: Node3D, a: Vector3, b: Vector3, m: Dictionary) -> void:
	var span := b - a
	var length := span.length()
	if length < 0.05:
		return
	var rail := L.box(root, "gantry_handrail", (a + b) * 0.5 + Vector3.UP * 0.98, Vector3(0.11, 0.13, length), m.brass)
	rail.rotation.y = atan2(span.x, span.z)
	var posts := maxi(1, ceili(length / 1.8))
	for i in range(posts + 1):
		L.box(root, "gantry_baluster", a.lerp(b, float(i) / float(posts)) + Vector3.UP * 0.49, Vector3(0.1, 0.98, 0.1), m.iron, false)


static func _build_drum(root: Node3D, center: Vector3, radius: float, m: Dictionary) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = "slip_winch_drum"
	wheel.position = center
	root.add_child(wheel)
	L.cylinder(wheel, "hub", Vector3.ZERO, radius * 0.24, 0.6, m.brass, false, 12).rotation.x = PI * 0.5
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.outer_radius = radius
	torus.inner_radius = radius * 0.78
	rim.mesh = torus
	rim.rotation.x = PI * 0.5
	rim.material_override = m.copper
	wheel.add_child(rim)
	for i in 6:
		var a := float(i) * PI / 6.0
		L.box(wheel, "spoke", Vector3.ZERO, Vector3(radius * 1.8, 0.11, 0.15), m.iron, false).rotation.z = a
	return wheel


static func _banner(game, text: String, color: Color) -> void:
	var narrative: Variant = game.get("narrative")
	if narrative is Object and is_instance_valid(narrative) and (narrative as Object).has_method("show_style_banner"):
		(narrative as Object).call("show_style_banner", text, color)
