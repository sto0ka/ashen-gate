extends RefCounted

## CHAPTER VI — THE REGISTER (EAST DISTRICT: THE RED INDEXES)
## Footprint: x = 26..82, z = -22..22, main floor y = 0.
## West entrance at x = 26, z = -4..4 connects flush to the parent gangway.
##
## Two physical routes lead from the West Vestibule to the Great Red Index Governor (east):
##   1. South Furnace Type-Conveyor: ride two moving red-hot iron Type-Blocks across the
##      slag furnace trench past a telegraphed Furnace Press Ram (with walkable catch grates
##      and rescue stairs below, plus an Engraved Platen for a Last Word stamp bridge shortcut).
##   2. North Proofreaders' Balconies: climb the elevated reading gallery overlooking the
##      patrol aisle, drop the Suspended Iron Type-Rack onto the patrol below (via lever,
##      breakable pin, or Last Word stamp), and descend into the Governor Hall.
##
## Reversing the Governor (st.index_done = true) rolls the overhead Supply Train back west
## toward the Receiving Floor, spills fresh supplies, and opens the Central Crossover as a
## downhill charge straight back to the west entrance with a counterattack along the loop.
##
## Secret: a misprinted Hesk proof line hints at the backwards iron letter ("KƧƎH") on the
## north ground wall. Opening it reveals the Dead-Letter Vault containing the original Hesk
## sheet (reflecting earlier Hesk wording while preserving privacy), a full resupply, and
## a lever that frees a chained cathedral bell (st.bell_free = true).

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")

const META_KEY := "register_indexes"

# District bounds (flush west opening at x = 26, z = -4..4, y = 0)
const X_MIN := 26.0
const X_MAX := 82.0
const Z_MIN := -22.0
const Z_MAX := 22.0
const BALCONY_Y := 4.0
const CROSSOVER_HIGH_Y := 3.2
const GRATE_Y := -1.25

# Key landmarks & interaction positions
const ENTRY_GUIDE := Vector3(27.5, 0.5, 0.0)
const COMPOSITOR_DESK_POS := Vector3(31.2, 0.0, -4.6)

# South Furnace Route
const TYPE_BLOCK_1_Z := 6.6
const TYPE_BLOCK_1_X_MIN := 42.3
const TYPE_BLOCK_1_X_MAX := 49.7
const TYPE_BLOCK_2_Z := 11.2
const TYPE_BLOCK_2_X_MIN := 58.3
const TYPE_BLOCK_2_X_MAX := 63.7
const PRESS_LANE_POS := Vector3(54.0, 0.0, 8.8)
const PLATEN_BRIDGE_POS := Vector3(42.2, 0.4, 18.2)
const PLATEN_BRIDGE_EAST := Vector3(63.8, 0.4, 18.2)

# North Proofreaders' Balcony & Patrol Aisle
const RACK_POS := Vector3(52.0, 5.4, -6.5)
const RACK_DROP_GROUND := Vector3(52.0, 0.0, -6.5)
const RACK_LEVER_POS := Vector3(52.0, BALCONY_Y, -11.4)
const RACK_PIN_POS := Vector3(52.0, BALCONY_Y + 0.9, -10.55)
const RACK_STAMP_POS := Vector3(52.0, BALCONY_Y + 0.8, -10.3)
const RACK_PIN_ID := "index_rack_pin"
const AISLE_GRATE_POS := Vector3(66.0, 0.0, -6.4)

# Secret Hesk Vault & Chained Bell (x = 42..58, z = -21.6..-16.2, y = 0)
const MISPRINT_GALLEY_POS := Vector3(45.6, 0.0, -14.0)
const BALCONY_ERRATUM_POS := Vector3(48.5, BALCONY_Y, -14.8)
const SECRET_DOOR_POS := Vector3(49.0, 0.0, -15.9)
const SECRET_WEDGE_POS := Vector3(49.0, 1.3, -15.45)
const SECRET_WEDGE_ID := "index_secret_wedge"
const HESK_SHEET_POS := Vector3(46.0, 0.0, -19.0)
const BELL_LEVER_POS := Vector3(53.4, 0.0, -18.8)
const BELL_POS := Vector3(55.2, 4.3, -19.0)

# Governor Hall & Central Downhill Return Loop
const GOVERNOR_CORE_POS := Vector3(77.2, 0.0, 0.0)
const GOVERNOR_POS := Vector3(74.4, 0.0, 0.0)
const GOVERNOR_STAMP_POS := Vector3(74.8, 1.7, 0.0)
const CROSSOVER_WEST_GATE_POS := Vector3(35.0, 0.0, 0.0)
const CROSSOVER_EAST_GATE_POS := Vector3(65.6, CROSSOVER_HIGH_Y, 0.0)
const TRAIN_START_X := 71.5
const TRAIN_END_X := 29.0
const TRAIN_Y := 6.2

# Furnace press cycle (seconds)
const PRESS_PERIOD := 4.8
const PRESS_WARN_START := 2.6
const PRESS_STRIKE_T := 3.4
const PRESS_LIFT_T := 3.85

# Palette (brass, blue, green & seal-gold kept crisp against furnace crimson)
const FURNACE_RED := Color("ff4b2b")
const EMBER_GOLD := Color("ffb458")
const INK_TEAL := Color("5be8dc")
const SEAL_GOLD := Color("ffd980")
const BELL_BRONZE := Color("e6b868")
const PARCHMENT := Color("f2dfc4")


# =============================================================================
# Public Contract
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	_ensure_state_defaults(st)
	var m: Dictionary = game.mats

	var done: bool = bool(st.get("index_done", false))
	var bell_free: bool = bool(st.get("bell_free", false))
	var broken: Array = st.get("broken", [])
	var rack_dropped: bool = bool(st.get("index_rack_dropped", false)) or broken.has(RACK_PIN_ID)
	if rack_dropped and not bool(st.get("index_rack_dropped", false)):
		st["index_rack_dropped"] = true
	var secret_open: bool = bool(st.get("index_secret_open", false)) or broken.has(SECRET_WEDGE_ID) or bell_free
	if secret_open and not bool(st.get("index_secret_open", false)):
		st["index_secret_open"] = true
	var bridge_stamped: bool = bool(st.get("index_bridge_stamped", false))

	var idx: Dictionary = {
		"time": 0.0,
		"entered": false,
		"block1_t": 0.0,
		"block2_t": 2.4,
		"press_t": 0.0,
		"press_warned": false,
		"press_struck": false,
		"grate_tick": 0.0,
		"gov_speed": -2.4 if done else 2.2,
		"train_t": 1.0 if done else 0.0,
		"train_moving": false,
		"loop_t": 1.0 if done else 0.0,
		"loop_opening": false,
		"aisle_t": 1.0 if (rack_dropped or done) else 0.0,
		"aisle_opening": false,
		"secret_t": 1.0 if secret_open else 0.0,
		"secret_opening": false,
		"rack_falling": false,
		"rack_fall_t": 1.0 if rack_dropped else 0.0,
		"rack_impacted": rack_dropped,
		"bell_t": 1.0 if bell_free else 0.0,
		"bell_freeing": false,
		"rollers": [],
		"gov_lights": [],
		"pistons": [],
		"press_lights": [],
		"train_steam": [],
		"bell_chains": [],
		"reliefs": [],
		"speaking_tubes": [],
	}
	root.set_meta(META_KEY, idx)

	_build_shell_and_vestibule(game, root, m, idx)
	_build_central_crossover(game, root, m, idx, done)
	_build_south_furnace(game, root, m, idx, done, bridge_stamped)
	_build_north_balconies_and_patrol(game, root, m, idx, done, rack_dropped)
	_build_secret_hesk_vault(game, root, m, idx, secret_open, bell_free)
	_build_governor_hall(game, root, m, idx, done)
	_build_encounter(game, st, done, rack_dropped)


static func step(game, st: Dictionary, delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return
	if not game.level_root.has_meta(META_KEY):
		return
	if int(game.hp) <= 0 or _ui_paused(game):
		return

	var idx: Dictionary = game.level_root.get_meta(META_KEY)
	var dt := clampf(delta, 0.0, 0.1)
	idx.time = float(idx.time) + dt

	_check_entry_and_waves(game, st, idx)
	_step_breakables_and_ranged_cap(game, st, idx)
	_step_type_blocks(idx, dt)
	_step_furnace_press(game, st, idx, dt)
	_step_rack_drop(game, st, idx, dt)
	_step_machinery(game, st, idx, dt)
	_step_downhill_assist(game, st, dt)
	_step_catch_grate_heat(game, idx, dt)


static func interact(game, use := false) -> String:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return ""
	if not game.level_root.has_meta(META_KEY) or not is_instance_valid(game.player):
		return ""
	var p: Vector3 = game.player.global_position
	if p.x < X_MIN - 1.2 or p.x > X_MAX + 0.5 or p.z < Z_MIN - 0.5 or p.z > Z_MAX + 0.5:
		return ""

	var st: Dictionary = game._state()
	var idx: Dictionary = game.level_root.get_meta(META_KEY)
	var done: bool = bool(st.get("index_done", false))
	var rack_dropped: bool = bool(st.get("index_rack_dropped", false))
	var secret_open: bool = bool(st.get("index_secret_open", false))
	var bell_free: bool = bool(st.get("bell_free", false))

	# 1. Great Red Index Governor Reversing Wheel (East Hall)
	if _near(p, GOVERNOR_POS, 2.9, 2.0):
		if not done:
			if use:
				_reverse_governor(game, st, idx, "wheel")
			return "[ E ] REVERSE THE RED INDEX GOVERNOR"
		if use:
			game._sound_at("gear_grind", GOVERNOR_POS, 0.92)
			game._message("GOVERNOR REVERSED  •  SUPPLY TRAIN SENT WEST · CHARGE THE CROSSOVER", 3.4)
		return "[ E ] GOVERNOR REVERSED  •  TAKE THE DOWNHILL CROSSOVER WEST"

	# 2. Proofreaders' Balcony Type-Rack Release Lever
	if not rack_dropped and _near(p, RACK_LEVER_POS, 2.6, 1.8):
		if use:
			_drop_rack(game, st, idx, "lever")
		return "[ E ] DROP IRON TYPE-RACK ONTO PATROL BELOW"

	# 3. Secret Vault — Chained Cathedral Bell Release Lever
	if _near(p, BELL_LEVER_POS, 2.6, 2.0):
		if not bell_free:
			if use:
				_free_bell(game, st, idx)
			return "[ E ] FREE THE CHAINED CATHEDRAL BELL"
		if use:
			game._sound_at("bell", BELL_POS, 0.76)
			game._message("THE FREED BELL WAITS ON THE NAVE RAIL  •  ONE FEED CHAIN ALREADY BROKEN", 3.6)
		return "[ E ] THE CATHEDRAL BELL IS FREE"

	# 4. Secret Vault — Original Hesk Proof Sheet
	if _near(p, HESK_SHEET_POS, 2.5, 1.8):
		if use:
			_read_hesk_sheet(game, st)
		return "[ E ] READ THE ORIGINAL HESK SHEET"

	# 5. Backwards-Letter Iron Sort Wall (Secret Vault Entrance)
	if not secret_open and _near(p, SECRET_DOOR_POS, 2.8, 2.0):
		if use:
			_open_secret(game, st, idx, "pull")
		return "[ E ] PULL BACKWARDS IRON SORT  •  KƧƎH"

	# 6. Misprinted Hesk Galley (North Cloister Ground)
	if _near(p, MISPRINT_GALLEY_POS, 2.4, 1.8):
		if use:
			var body := (
				"PROOF GALLEY 3011-H — PRESS ERROR: "
				+ "Line struck reversed on the north iron sort wall: KƧƎH. "
				+ "Type-setter's note in red chalk: 'Pull or strike the backwards sort on the north wall behind the rack to clear the dead-letter vault. "
				+ "The original Hesk sheet and the cathedral bell latch were bricked up in there on Tithe night.'"
			)
			game._story_event("index_hesk_misprint", "THE MISPRINTED HESK GALLEY", body, "ERRATUM  •  BACKWARDS SORT ON THE NORTH WALL")
			game._message("MISPRINTED GALLEY: 'KƧƎH' — PULL OR STRIKE THE BACKWARDS LETTER ON THE NORTH WALL", 4.6)
			game._sound_at("key_turn", MISPRINT_GALLEY_POS, 1.05)
		return "[ E ] READ MISPRINTED HESK GALLEY"

	# 7. Balcony Proofreader's Erratum Slip
	if _near(p, BALCONY_ERRATUM_POS, 2.4, 1.8):
		if use:
			game._story_event(
				"index_balcony_erratum",
				"PROOFREADER'S MARGIN NOTE",
				"Margin note in red pencil: 'Drop the suspended type-rack from the rail above the aisle to clear the collector squad below. On the floor under this balcony, the Hesk sort was cast backwards — pull or stamp it.'",
				"DROP THE TYPE-RACK ABOVE  •  CHECK THE BACKWARDS SORT BELOW"
			)
			game._message("PROOFREADER'S NOTE: DROP THE TYPE-RACK · CHECK BACKWARDS SORT BELOW", 4.2)
			game._sound_at("key_turn", BALCONY_ERRATUM_POS, 1.1)
		return "[ E ] READ PROOFREADER'S MARGIN NOTE"

	# 8. Compositor's Route Desk (West Vestibule)
	if _near(p, COMPOSITOR_DESK_POS, 2.5, 1.8):
		if use:
			game._story_event(
				"index_compositor_desk",
				"RED INDEXES — ROUTING ORDERS",
				"Two paths reach the East Governor. South: ride the moving iron type-blocks through the slag furnace (or stamp the Engraved Brass Platen to lock a bridge). North: climb the Proofreaders' Balconies and drop the suspended type-rack onto the patrol below. Reverse the Governor to send the supply train back onto the Receiving Floor and open the central downhill crossover.",
				"TWO ROUTES EAST  •  FURNACE TYPE SOUTH · BALCONIES NORTH"
			)
			game._message("RED INDEXES: RIDE FURNACE TYPE SOUTH OR CLIMB BALCONIES NORTH", 4.6)
			game._sound_at("key_turn", COMPOSITOR_DESK_POS, 0.96)
		return "[ E ] READ COMPOSITOR'S ROUTING ORDERS"

	# 9. Context hints on closed crossover / platen
	if not done and _near(p, CROSSOVER_WEST_GATE_POS, 3.2, 2.0):
		return "CENTRAL CROSSOVER  •  REVERSE THE EAST GOVERNOR TO OPEN DOWNHILL CHARGE"
	if not done and _near(p, CROSSOVER_EAST_GATE_POS, 3.2, 2.0):
		return "RETURN CROSSOVER  •  REVERSE THE GOVERNOR TO LAUNCH SUPPLY TRAIN"
	if not bool(st.get("index_bridge_stamped", false)) and _near(p, PLATEN_BRIDGE_POS, 2.8, 1.8):
		return "ENGRAVED BRASS PLATEN  •  STAMP TO SLAM FURNACE BRIDGE INTO PLACE"

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("index_done", false)):
		return {"text": "GOVERNOR REVERSED · CHARGE WEST", "target": ENTRY_GUIDE}
	if bool(st.get("index_rack_dropped", false)) or bool(st.get("index_bridge_stamped", false)):
		return {"text": "REACH AND REVERSE THE GOVERNOR", "target": GOVERNOR_POS + Vector3.UP}
	return {"text": "CROSS INDEXES · REVERSE GOVERNOR", "target": GOVERNOR_POS + Vector3.UP}


static func stamp(game, point: Vector3, normal: Vector3) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return
	if not game.level_root.has_meta(META_KEY):
		return
	if point.x < X_MIN - 2.0 or point.x > X_MAX + 2.0 or point.z < Z_MIN - 2.0 or point.z > Z_MAX + 2.0:
		return

	var st: Dictionary = game._state()
	var idx: Dictionary = game.level_root.get_meta(META_KEY)
	var n := normal.normalized() if normal.length_squared() > 0.001 else Vector3.UP

	# Always emboss a visible seal relief onto the stamped surface (bounded pool).
	_emboss_relief(game.level_root, game.mats, idx, point, n)

	# Shortcut 1: Engraved Brass Platen -> slam permanent iron bridge over South Furnace Chasm!
	var near_bridge_platen := (
		point.distance_to(PLATEN_BRIDGE_POS) < 5.5
		or point.distance_to(PLATEN_BRIDGE_EAST) < 5.5
		or (point.x >= 41.0 and point.x <= 65.0 and point.z >= 15.6 and point.z <= 21.5)
	)
	if not bool(st.get("index_bridge_stamped", false)) and near_bridge_platen:
		_stamp_bridge(game, st, idx)

	# Shortcut 2: Suspended Type-Rack mount / balcony platen -> drop Type-Rack onto patrol!
	var near_rack := point.distance_to(RACK_STAMP_POS) < 5.5 or point.distance_to(RACK_POS) < 6.2
	if not bool(st.get("index_rack_dropped", false)) and near_rack:
		_drop_rack(game, st, idx, "stamp")

	# Shortcut 3: Backwards-Letter Iron Sort Wall -> blast open hidden Hesk Vault!
	var near_secret := point.distance_to(SECRET_DOOR_POS + Vector3(0.0, 1.6, 0.0)) < 4.5
	if not bool(st.get("index_secret_open", false)) and near_secret:
		_open_secret(game, st, idx, "stamp")

	# Shortcut 4: Governor Reversing Platen -> slam Governor directly into reverse!
	var near_gov := point.distance_to(GOVERNOR_STAMP_POS) < 4.8 or point.distance_to(GOVERNOR_POS + Vector3.UP) < 4.2
	if not bool(st.get("index_done", false)) and near_gov:
		_reverse_governor(game, st, idx, "stamp")

	# Tactical machinery synergy: floor stamps fling nearby index_* enemies toward machinery;
	# wall stamps stagger and strip heavy shields/armor from nearby index_* enemies.
	var is_floor := n.y > 0.65
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v) or not (e_v is CharacterBody3D):
			continue
		var e := e_v as CharacterBody3D
		if not str(e.get_meta("id", "")).begins_with("index_"):
			continue
		if e.global_position.distance_to(point) > 5.4:
			continue
		e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 1.15))
		e.set_meta("windup", 0.0)
		e.set_meta("pending", "")
		if bool(e.get_meta("has_shield", false)):
			e.set_meta("has_shield", false)
			e.set_meta("shield_hp", 0)
		if is_floor:
			var fling_dir := (PRESS_LANE_POS - e.global_position)
			fling_dir.y = 0.0
			fling_dir = fling_dir.normalized() if fling_dir.length() > 0.2 else Vector3.RIGHT
			e.velocity = fling_dir * 7.5 + Vector3.UP * 7.2
		else:
			e.set_meta("armored", false)
			e.velocity += n * 5.2 + Vector3.UP * 2.4


# =============================================================================
# Architecture: Shell, Vestibule, Vaulted Ribs & Rotating Index Rollers
# =============================================================================

static func _build_shell_and_vestibule(game, root: Node3D, m: Dictionary, idx: Dictionary) -> void:
	# Main floor slabs (y = 0.0) — flush at x = 26, z = -4..4 to parent gangway.
	L.slab(root, "idx_vestibule_floor", Rect2(26.0, -22.0, 14.0, 44.0), 0.0, m.floor, 0.8)
	L.slab(root, "idx_north_floor", Rect2(40.0, -22.0, 26.0, 19.8), 0.0, m.floor, 0.8)
	L.slab(root, "idx_governor_floor", Rect2(66.0, -22.0, 16.0, 44.0), 0.0, m.floor, 0.8)

	# Perimeter walls strictly within x = 26..82, z = -22..22.
	# West wall leaves z = -4..4, y = 0..6 completely open for parent gangway!
	L.box(root, "idx_wall_w_n", Vector3(26.2, 6.0, -13.0), Vector3(0.4, 12.0, 18.0), m.basalt)
	L.box(root, "idx_wall_w_s", Vector3(26.2, 6.0, 13.0), Vector3(0.4, 12.0, 18.0), m.basalt)
	L.box(root, "idx_wall_w_lintel", Vector3(26.2, 9.0, 0.0), Vector3(0.4, 6.0, 8.0), m.basalt)
	L.archway(root, "idx_west_arch", Vector3(26.6, 0.0, 0.0), 8.0, 6.0, 1.0, m.dark, m.brass, PI * 0.5)
	_sign(root, Vector3(27.2, 5.2, 0.0), PI * 0.5, "THE RED INDEXES", EMBER_GOLD, m)

	L.box(root, "idx_wall_e", Vector3(81.8, 6.0, 0.0), Vector3(0.4, 12.0, 44.0), m.basalt)
	L.box(root, "idx_wall_n", Vector3(54.0, 6.0, -21.8), Vector3(56.0, 12.0, 0.4), m.basalt)
	L.box(root, "idx_wall_s", Vector3(54.0, 6.0, 21.8), Vector3(56.0, 12.0, 0.4), m.basalt)

	# Soaring vaulted iron nave ribs & hellish rotating type-cylinders overhead!
	for rx: float in [32.0, 42.0, 52.0, 62.0, 72.0]:
		L.box(root, "idx_rib_n", Vector3(rx, 6.2, -20.8), Vector3(0.75, 11.6, 1.6), m.dark, false)
		L.box(root, "idx_rib_s", Vector3(rx, 6.2, 20.8), Vector3(0.75, 11.6, 1.6), m.dark, false)
		L.box(root, "idx_roof_tie", Vector3(rx, 11.6, 0.0), Vector3(0.65, 0.7, 42.4), m.iron, false)
		L.box(root, "idx_roof_trim", Vector3(rx, 11.15, 0.0), Vector3(0.72, 0.14, 42.0), m.brass, false)
	for rx: float in [37.0, 47.0, 57.0, 67.0]:
		for side: float in [-1.0, 1.0]:
			var roller := _build_index_roller(root, Vector3(rx, 8.6, side * 16.5), m)
			idx.rollers.append(roller)
			for end: float in [-4.9, 4.9]:
				L.box(root, "roller_hanger", Vector3(rx + end, 9.95, side * 16.5), Vector3(0.12, 2.9, 0.22), m.iron, false)

	# Visible Collector Delivery Chutes (where reinforcements enter as player advances).
	_build_chute(root, Vector3(76.2, 0.0, 16.8), -PI * 0.5, m)
	_build_chute(root, Vector3(58.0, 0.0, -10.0), 0.0, m)

	# Vestibule Compositor's Routing Desk & Route Signposts.
	var desk := Node3D.new()
	desk.name = "compositor_desk"
	desk.position = COMPOSITOR_DESK_POS
	root.add_child(desk)
	L.box(desk, "desk_base", Vector3(0.0, 0.55, 0.0), Vector3(1.5, 1.1, 0.9), m.iron, true)
	L.box(desk, "desk_top", Vector3(0.0, 1.14, 0.0), Vector3(1.66, 0.12, 1.04), m.brass, false)
	L.box(desk, "desk_sheet", Vector3(0.0, 1.22, 0.0), Vector3(0.85, 0.03, 0.55), m.ash, false)
	for side: float in [-0.7, 0.7]:
		L.cylinder(root, "sign_rod", COMPOSITOR_DESK_POS + Vector3(cos(PI * 0.25) * side, 1.5, sin(PI * 0.25) * side), 0.03, 0.7, m.iron, false, 6)
	_sign(root, COMPOSITOR_DESK_POS + Vector3(0.0, 2.05, 0.0), -PI * 0.25, "ROUTING DESK  ·  READ [E]", EMBER_GOLD, m)

	_sign(root, Vector3(37.2, 3.6, -13.0), -PI * 0.5, "NORTH: PROOFREADERS' BALCONIES", EMBER_GOLD, m)
	_sign(root, Vector3(37.2, 3.6, 8.8), -PI * 0.5, "SOUTH: FURNACE TYPE-CONVEYOR", FURNACE_RED, m)

	# Vestibule supply pockets (each open on two sides — never a dead-end trap).
	L.box(root, "vest_cover_n", Vector3(32.5, 0.65, -7.2), Vector3(0.7, 1.3, 2.6), m.dark)
	L.box(root, "vest_cover_s", Vector3(32.5, 0.65, 7.2), Vector3(0.7, 1.3, 2.6), m.dark)
	game._pickup(Vector3(30.2, 0.65, -8.4), "flask", "index_vest_flask_n")
	game._pickup(Vector3(30.2, 0.65, -6.0), "mana", "index_vest_mana_n")
	game._pickup(Vector3(30.2, 0.65, 8.4), "green", "index_vest_green_s")
	game._pickup(Vector3(30.2, 0.65, 6.0), "mana", "index_vest_mana_s")

	# Vestibule hanging lamps
	L.hanging_chain_lamp(game, root, Vector3(30.0, 5.8, -4.2), 3.6, EMBER_GOLD, 3.0, 12.0)
	L.hanging_chain_lamp(game, root, Vector3(30.0, 5.8, 4.2), 3.6, FURNACE_RED, 2.8, 12.0)


# =============================================================================
# Central Crossover -> Downhill Charge Ramp & Overhead Supply Train
# =============================================================================

static func _build_central_crossover(game, root: Node3D, m: Dictionary, idx: Dictionary, done: bool) -> void:
	# Support piers strictly beneath the ramp underside (zero protrusion through deck!)
	L.box(root, "crossover_base_footing", Vector3(50.5, -1.1, 0.0), Vector3(31.4, 2.2, 4.4), m.basalt)
	L.box(root, "crossover_east_pier", Vector3(59.1, 0.62, 0.0), Vector3(14.2, 1.24, 4.0), m.basalt)
	L.slab(root, "crossover_east_landing", Rect2(65.2, -2.2, 1.0, 4.4), CROSSOVER_HIGH_Y, m.iron, 0.45)

	# East Crossover Stair: climbs flush from Governor Hall (72.0, 0, 0) up to (66.2, 3.2, 0).
	L.staircase(
		root, "crossover_east_stair",
		Vector3(72.0, 0.0, 0.0), Vector3(66.2, CROSSOVER_HIGH_Y, 0.0),
		3.6, m.iron, m.brass
	)

	# Smooth 30.2m Downhill Charge Ramp: (65.2, 3.2, 0.0) down to (35.0, 0.0, 0.0) (6.0 deg slope).
	var start_p := Vector3(35.0, 0.0, 0.0)
	var end_p := Vector3(65.2, CROSSOVER_HIGH_Y, 0.0)
	var delta_v := end_p - start_p
	var ramp_len := delta_v.length()
	var ramp_angle := atan2(delta_v.y, delta_v.x)
	var ramp_nrm := Vector3(-sin(ramp_angle), cos(ramp_angle), 0.0)
	var ramp_mid := (start_p + end_p) * 0.5 - ramp_nrm * 0.22

	var ramp := StaticBody3D.new()
	ramp.name = "downhill_crossover_ramp"
	ramp.position = ramp_mid
	ramp.rotation.z = ramp_angle
	ramp.collision_layer = L.LAYER_WORLD
	ramp.collision_mask = 0
	root.add_child(ramp)
	var rcol := CollisionShape3D.new()
	var rshape := BoxShape3D.new()
	rshape.size = Vector3(ramp_len + 0.5, 0.44, 4.2)
	rcol.shape = rshape
	ramp.add_child(rcol)
	var rvis := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(ramp_len + 0.4, 0.44, 4.2)
	rvis.mesh = rmesh
	rvis.material_override = m.iron
	ramp.add_child(rvis)
	# Brass roller-guide strips & glowing chevron ties along the downhill charge!
	for i in 12:
		var u := (float(i) + 0.5) / 12.0
		var lx := lerpf(-ramp_len * 0.46, ramp_len * 0.46, u)
		L.box(ramp, "ramp_tie_%d" % i, Vector3(lx, 0.23, 0.0), Vector3(0.18, 0.03, 3.6), m.brass, false)
	for sz: float in [-2.12, 2.12]:
		L.box(ramp, "ramp_curb", Vector3(0.0, 0.72, sz), Vector3(ramp_len + 0.4, 1.0, 0.22), m.dark, true)
		L.box(ramp, "ramp_rail", Vector3(0.0, 1.26, sz), Vector3(ramp_len + 0.4, 0.12, 0.28), m.brass, false)

	# West & East Crossover Return Gates (closed before Governor reversal, open once index_done).
	var w_gate := L.box(
		root, "crossover_west_gate",
		Vector3(35.0, 6.2 if done else 1.85, 0.0),
		Vector3(0.55, 3.7, 4.1),
		m.iron
	) as StaticBody3D
	w_gate.collision_layer = 0 if done else L.LAYER_WORLD
	for dz: float in [-1.3, 0.0, 1.3]:
		L.box(w_gate, "w_bar", Vector3(-0.3, 0.0, dz), Vector3(0.12, 3.5, 0.18), m.brass, false)
	_sign(w_gate, Vector3(-0.42, 0.45, 0.0), -PI * 0.5, "CROSSOVER · REVERSE GOVERNOR", FURNACE_RED, m)
	idx["west_gate"] = w_gate

	var e_gate := L.box(
		root, "crossover_east_gate",
		Vector3(65.6, CROSSOVER_HIGH_Y + (6.2 if done else 1.85), 0.0),
		Vector3(0.55, 3.7, 4.1),
		m.iron
	) as StaticBody3D
	e_gate.collision_layer = 0 if done else L.LAYER_WORLD
	for dz: float in [-1.3, 0.0, 1.3]:
		L.box(e_gate, "e_bar", Vector3(0.3, 0.0, dz), Vector3(0.12, 3.5, 0.18), m.brass, false)
	_sign(e_gate, Vector3(0.42, 0.45, 0.0), PI * 0.5, "RETURN CHARGE · REVERSE GOVERNOR", EMBER_GOLD, m)
	idx["east_gate"] = e_gate

	# Overhead Supply Train Gantry & 3 Linked Iron Railcars (roll west on reversal!).
	for sz: float in [-1.45, 1.45]:
		L.box(root, "train_rail", Vector3(51.5, TRAIN_Y - 0.15, sz), Vector3(50.5, 0.28, 0.24), m.iron, false)
		L.box(root, "train_rail_trim", Vector3(51.5, TRAIN_Y + 0.02, sz), Vector3(50.5, 0.08, 0.14), m.brass, false)
	for px: float in [34.0, 46.0, 58.0, 70.0]:
		for sz: float in [-1.95, 1.95]:
			L.cylinder(root, "train_hanger", Vector3(px, TRAIN_Y + 2.6, sz), 0.1, 5.2, m.iron, false, 8)

	var train := Node3D.new()
	train.name = "register_supply_train"
	train.position = Vector3(TRAIN_END_X if done else TRAIN_START_X, TRAIN_Y, 0.0)
	root.add_child(train)
	for c in 3:
		var cx := float(c - 1) * 4.2
		L.box(train, "car_bed_%d" % c, Vector3(cx, 0.25, 0.0), Vector3(3.6, 0.32, 2.7), m.iron, false)
		L.box(train, "car_side_n_%d" % c, Vector3(cx, 0.95, -1.25), Vector3(3.5, 1.1, 0.16), m.copper, false)
		L.box(train, "car_side_s_%d" % c, Vector3(cx, 0.95, 1.25), Vector3(3.5, 1.1, 0.16), m.copper, false)
		L.box(train, "car_cargo_mana_%d" % c, Vector3(cx - 0.7, 0.95, -0.4), Vector3(0.8, 0.85, 0.8), m.mana, false)
		L.box(train, "car_cargo_green_%d" % c, Vector3(cx + 0.7, 0.95, 0.4), Vector3(0.8, 0.85, 0.8), m.acid, false)
		L.cylinder(train, "car_cargo_flask_%d" % c, Vector3(cx, 1.05, 0.0), 0.34, 0.85, m.blood, false, 8)
		if c < 2:
			L.box(train, "car_coupler_%d" % c, Vector3(cx + 2.1, 0.28, 0.0), Vector3(0.8, 0.16, 0.24), m.brass, false)
	var headlamp := L.cylinder(train, "train_headlamp", Vector3(-6.15, 0.95, 0.0), 0.32, 0.25, m.ember, false, 10)
	headlamp.rotation.z = PI * 0.5
	var jet := L.add_steam_jet(train, Vector3(-5.8, 1.4, 0.0), Vector3(0.4, 1.0, 0.0), Color(1.0, 0.78, 0.45, 0.55))
	jet.emitting = false
	idx.train_steam.append(jet)
	idx["supply_train"] = train


# =============================================================================
# Route 1 (South): Furnace Slag Trench, Moving Type-Blocks, Press Ram & Platen Bridge
# =============================================================================

static func _build_south_furnace(game, root: Node3D, m: Dictionary, idx: Dictionary, done: bool, bridge_stamped: bool) -> void:
	# Sunken molten slag furnace pit (x = 40..66, z = 2.2..21.6)
	L.slab(root, "furnace_pit_bed", Rect2(40.0, 2.2, 26.0, 19.4), -2.2, m.basalt, 0.5)
	L.box(root, "furnace_slag_surface", Vector3(53.0, -1.75, 11.9), Vector3(25.8, 0.14, 19.2), m.slag, false)
	game._light(Vector3(46.0, -0.4, 9.0), FURNACE_RED, 4.5, 16.0)
	game._light(Vector3(60.0, -0.4, 10.5), FURNACE_RED, 4.5, 16.0)

	# Walkable Iron Catch Grates below the moving Type-Blocks (y = -1.25) so slipping
	# is NEVER instant death — two rescue stairs climb straight back to y = 0!
	L.slab(root, "furnace_catch_grate_w", Rect2(40.0, 2.6, 12.0, 18.8), GRATE_Y, m.iron, 0.16)
	L.slab(root, "furnace_catch_grate_e", Rect2(56.0, 2.6, 10.0, 18.8), GRATE_Y, m.iron, 0.16)
	L.iron_grate_floor(root, Vector3(46.0, GRATE_Y + 0.02, 10.0), Vector2(11.6, 12.0), m.dark)
	L.iron_grate_floor(root, Vector3(61.0, GRATE_Y + 0.02, 10.0), Vector2(9.6, 12.0), m.dark)
	# Rescue Stair West: climbs from catch grate (43.4, -1.25, 14.9) back to Vestibule (40.0, 0, 14.9).
	L.staircase(
		root, "furnace_rescue_stair_w",
		Vector3(43.6, GRATE_Y, 14.9), Vector3(40.0, 0.0, 14.9),
		2.0, m.iron, m.brass
	)
	# Rescue Stair East: climbs from east catch grate (59.6, -1.25, 14.9) back to Central Island (56.0, 0, 14.9).
	L.staircase(
		root, "furnace_rescue_stair_e",
		Vector3(59.6, GRATE_Y, 14.9), Vector3(56.0, 0.0, 14.9),
		2.0, m.iron, m.brass
	)

	# Central Furnace Refuge Island (x = 52.0..56.0, z = 4.2..16.2, y = 0.0).
	L.slab(root, "furnace_center_island", Rect2(52.0, 4.2, 4.0, 12.0), 0.0, m.stone, 2.2)
	L.box(root, "island_trim_w", Vector3(52.05, 0.02, 10.2), Vector3(0.14, 0.06, 11.9), m.brass, false)
	L.box(root, "island_trim_e", Vector3(55.95, 0.02, 10.2), Vector3(0.14, 0.06, 11.9), m.brass, false)
	# Island supply cache (south end, clear of press teeth!) + Explosive Cask.
	game._pickup(Vector3(54.0, 0.65, 13.8), "flask", "index_furnace_flask")
	game._pickup(Vector3(54.0, 0.65, 15.0), "mana", "index_furnace_mana")
	L.add_explosive_cask(game, Vector3(54.0, 0.0, 5.2), "index_cask_furnace")

	# Telegraphed Overhead Furnace Press Ram straddling the center island (x = 54.0, z = 6.6..11.0).
	L.box(root, "press_floor_mark", Vector3(54.0, 0.03, 8.8), Vector3(3.4, 0.04, 4.2), m.warning, false)
	for dz: float in [-1.8, 1.8]:
		L.box(root, "press_floor_stripe", Vector3(54.0, 0.04, 8.8 + dz), Vector3(3.5, 0.05, 0.22), m.ember, false)
	for sx: float in [-1.75, 1.75]:
		for sz: float in [-2.15, 2.15]:
			L.cylinder(root, "press_guide_rod", Vector3(54.0 + sx, 3.6, 8.8 + sz), 0.14, 7.2, m.iron, false, 8)
	L.box(root, "press_crown", Vector3(54.0, 7.1, 8.8), Vector3(4.0, 0.9, 4.8), m.dark, false)

	var ram := Node3D.new()
	ram.name = "furnace_press_ram"
	ram.position = Vector3(54.0, 4.2, 8.8)
	root.add_child(ram)
	L.box(ram, "ram_block", Vector3(0.0, 0.55, 0.0), Vector3(3.2, 1.1, 3.8), m.iron, false)
	L.box(ram, "ram_platen", Vector3(0.0, -0.08, 0.0), Vector3(3.3, 0.22, 3.9), m.brass, false)
	# Raised iron press teeth underneath so the press lane reads unmistakably!
	for tx: float in [-1.1, 0.0, 1.1]:
		for tz: float in [-1.3, 0.0, 1.3]:
			L.cone(ram, "press_tooth", Vector3(tx, -0.36, tz), 0.04, 0.22, 0.36, m.cinder, 6)
	var ram_light: OmniLight3D = game._light(Vector3(54.0, 2.4, 8.8), FURNACE_RED, 1.6 if done else 3.2, 10.0)
	idx.press_lights.append(ram_light)
	var ram_jet := L.add_steam_jet(root, Vector3(54.0, 0.3, 10.8), Vector3(0.0, 0.6, 1.0), Color(1.0, 0.45, 0.22, 0.55))
	ram_jet.emitting = false
	idx["press_ram"] = ram
	idx["press_jet"] = ram_jet

	# Twin Brass Furnace Rails & Moving Iron Type-Blocks (AnimatableBody3D, flush at y = 0.0!).
	for rz: float in [5.4, 7.8]:
		L.box(root, "type_rail_1", Vector3(46.0, -0.45, rz), Vector3(12.2, 0.2, 0.24), m.brass, false)
	for rz: float in [10.0, 12.4]:
		L.box(root, "type_rail_2", Vector3(61.0, -0.45, rz), Vector3(10.2, 0.2, 0.24), m.brass, false)

	idx["type_block_1"] = _build_moving_type_block(root, "type_block_1", Vector3(TYPE_BLOCK_1_X_MIN, -0.20, TYPE_BLOCK_1_Z), "D", m)
	idx["type_block_2"] = _build_moving_type_block(root, "type_block_2", Vector3(TYPE_BLOCK_2_X_MIN, -0.20, TYPE_BLOCK_2_Z), "R", m)

	# Engraved Brass Platen Shortcut along the South Wall (x = 40..66, z = 16.4..21.6)!
	L.slab(root, "platen_abutment_w", Rect2(40.0, 16.2, 2.4, 5.4), 0.0, m.stone, 2.2)
	L.slab(root, "platen_abutment_e", Rect2(63.6, 16.2, 2.4, 5.4), 0.0, m.stone, 2.2)
	game._pickup(Vector3(65.0, 0.65, 19.6), "green", "index_south_green")
	game._pickup(Vector3(65.0, 0.65, 17.4), "mana", "index_south_mana")

	# Glowing Engraved Brass Platens (distinct SEAL_GOLD glow!)
	for px: float in [PLATEN_BRIDGE_POS.x, PLATEN_BRIDGE_EAST.x]:
		L.box(root, "engraved_platen", Vector3(px, 0.09, 18.2), Vector3(1.5, 0.18, 2.6), m.brass, false)
		L.box(root, "platen_glyph", Vector3(px, 0.20, 18.2), Vector3(0.95, 0.05, 1.9), m.mana, false)
		game._light(Vector3(px, 1.4, 18.2), SEAL_GOLD, 2.8, 8.0)
	_sign(root, Vector3(44.2, 2.2, 20.6), PI, "ENGRAVED PLATEN · STAMP", SEAL_GOLD, m)

	# Stamped Iron Type-Bridge (spans x = 42.2..63.8, z = 16.4..20.2, y = 0.0 once stamped!)
	var bridge := L.box(
		root, "stamped_furnace_bridge",
		Vector3(53.0, -0.22 if bridge_stamped else -3.6, 18.3),
		Vector3(21.8, 0.44, 3.8),
		m.iron
	) as StaticBody3D
	bridge.visible = bridge_stamped
	bridge.collision_layer = L.LAYER_WORLD if bridge_stamped else 0
	for i in 7:
		var bx := -9.0 + float(i) * 3.0
		L.box(bridge, "bridge_rib_%d" % i, Vector3(bx, 0.24, 0.0), Vector3(0.24, 0.05, 3.6), m.brass, false)
	idx["stamped_bridge"] = bridge


static func _build_moving_type_block(root: Node3D, node_name: String, pos: Vector3, glyph: String, m: Dictionary) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = node_name
	body.set_meta(&"carries", true)
	body.position = pos
	body.sync_to_physics = true
	body.collision_layer = L.LAYER_WORLD
	body.collision_mask = 0
	root.add_child(body)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.6, 0.40, 3.6)
	col.shape = shape
	body.add_child(col)

	L.box(body, "type_deck", Vector3.ZERO, Vector3(4.6, 0.40, 3.6), m.iron, false)
	L.box(body, "type_glow_trim", Vector3(0.0, -0.10, 0.0), Vector3(4.72, 0.14, 3.72), m.cinder, false)
	L.box(body, "type_top_border", Vector3(0.0, 0.21, 0.0), Vector3(4.52, 0.04, 3.52), m.brass, false)
	var lbl := Label3D.new()
	lbl.text = glyph
	lbl.font_size = 72
	lbl.pixel_size = 0.014
	lbl.position = Vector3(0.0, 0.24, 0.0)
	lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lbl.modulate = EMBER_GOLD
	lbl.outline_size = 8
	lbl.shaded = false
	body.add_child(lbl)
	body.set_meta("interact_hint", "MOVING IRON TYPE-BLOCK  •  RIDE ACROSS THE FURNACE")
	return body


# =============================================================================
# Route 2 (North): Proofreaders' Balconies, Type-Rack Drop & Patrol Aisle
# =============================================================================

static func _build_north_balconies_and_patrol(
	game, root: Node3D, m: Dictionary, idx: Dictionary, done: bool, rack_dropped: bool
) -> void:
	# West & East Balcony Staircases (smooth 29.7 deg slope, width 2.6m, y = 0 <-> 4.0)
	L.staircase(
		root, "balcony_stair_west",
		Vector3(34.0, 0.0, -13.0), Vector3(41.0, BALCONY_Y, -13.0),
		2.6, m.timber, m.brass
	)
	L.staircase(
		root, "balcony_stair_east",
		Vector3(66.0, BALCONY_Y, -13.0), Vector3(73.0, 0.0, -13.0),
		2.6, m.timber, m.brass
	)

	# Elevated Proofreaders' Balcony Deck (x = 41.0..66.0, z = -15.6..-10.5, y = 4.0, underside y = 3.66)
	L.slab(root, "proofreaders_balcony", Rect2(41.0, -15.6, 25.0, 5.1), BALCONY_Y, m.timber, 0.34)
	# Iron support piers leaving generous open arches into the Lower Proof-Sorting Cloister!
	for px: float in [41.5, 46.5, 51.5, 56.5, 61.5, 65.5]:
		L.cylinder(root, "balcony_pier", Vector3(px, (BALCONY_Y - 0.34) * 0.5, -10.8), 0.22, BALCONY_Y - 0.34, m.iron, true, 10)
		L.cylinder(root, "balcony_cap", Vector3(px, BALCONY_Y - 0.45, -10.8), 0.36, 0.22, m.brass, false, 10)

	# South balcony guardrail with clear overlook bay at the Rack Release Lever (x = 50.2..53.8)
	_rail(root, Vector3(41.0, BALCONY_Y, -10.6), Vector3(50.2, BALCONY_Y, -10.6), m)
	_rail(root, Vector3(53.8, BALCONY_Y, -10.6), Vector3(66.0, BALCONY_Y, -10.6), m)

	# Proofreaders' desks, lamps, Name-Vessel racks, speaking tubes, erratum note & supplies.
	for dx: float in [46.2, 57.5, 62.4]:
		L.box(root, "proof_desk", Vector3(dx, BALCONY_Y + 0.5, -14.7), Vector3(1.8, 1.0, 0.9), m.dark, true)
		L.box(root, "proof_blotter", Vector3(dx, BALCONY_Y + 1.03, -14.7), Vector3(1.5, 0.05, 0.65), m.brass, false)
	L.hanging_chain_lamp(game, root, Vector3(45.5, BALCONY_Y + 3.4, -13.0), 2.8, EMBER_GOLD, 2.8, 11.0)
	L.hanging_chain_lamp(game, root, Vector3(59.0, BALCONY_Y + 3.4, -13.0), 2.8, EMBER_GOLD, 2.8, 11.0)
	L.add_name_vessel_rack(root, Vector3(43.5, BALCONY_Y, -15.4), 0.0, 3, 6, m.iron, m.ember, PackedStringArray(["3011", "VANT", "HESK", "MARA"]))
	var tube := L.add_speaking_tube(root, "index_balcony_tube", Vector3(55.0, BALCONY_Y + 1.35, -15.2), 0.0, m.brass, m.iron)
	L.set_speaking_tube_active(tube, done)
	idx.speaking_tubes.append(tube)
	_sign(root, BALCONY_ERRATUM_POS + Vector3(0.0, 1.45, -0.5), 0.0, "ERRATUM SLIP · READ [E]", EMBER_GOLD, m)

	# Balcony supplies & Explosive Cask!
	game._pickup(Vector3(48.0, BALCONY_Y + 0.65, -13.5), "flask", "index_balc_flask")
	game._pickup(Vector3(61.5, BALCONY_Y + 0.65, -13.8), "mana", "index_balc_mana")
	game._pickup(Vector3(61.5, BALCONY_Y + 0.65, -12.0), "green", "index_balc_green")
	L.add_explosive_cask(game, Vector3(55.6, BALCONY_Y, -12.6), "index_cask_balcony")

	# Rack Drop Control Station: Release Lever + Breakable Crimson Latch Pin + Engraved Platen!
	var rack_lever := L.lever(root, "rack_release_lever", RACK_LEVER_POS, m.iron, m.brass, "[ E ] DROP IRON TYPE-RACK")
	var r_arm: Node3D = rack_lever.get_meta("lever_arm")
	if rack_dropped:
		r_arm.rotation.x = -0.75
	idx["rack_arm"] = r_arm
	_sign(root, RACK_LEVER_POS + Vector3(0.0, 2.05, 0.0), 0.0, "TYPE-RACK RELEASE · [E] OR STAMP", SEAL_GOLD, m)
	L.box(root, "rack_stamp_platen", RACK_STAMP_POS, Vector3(1.6, 0.9, 0.22), m.brass, false)
	L.box(root, "rack_stamp_glyph", RACK_STAMP_POS + Vector3(0.0, 0.0, 0.14), Vector3(1.0, 0.55, 0.05), m.mana, false)

	if not rack_dropped:
		L.add_rotten_barricade(game, RACK_PIN_POS, RACK_PIN_ID, Vector3(0.85, 1.0, 0.42))
		var pin: RigidBody3D = game.breakables.back()
		pin.get_child(0).material_override = m.blood
		pin.set_meta("loot", "none")
		pin.set_meta("interact_hint", "RACK LATCH PIN  •  SMASH OR REPULSE TO DROP TYPE-RACK")
		idx["rack_pin"] = pin
	else:
		idx["rack_pin"] = null

	# Overhead Gantry & Suspended Iron Type-Rack hanging directly over the Patrol Aisle!
	L.box(root, "rack_gantry_beam", Vector3(52.0, 9.8, -6.5), Vector3(5.6, 0.5, 0.55), m.iron, false)
	L.box(root, "rack_gantry_hanger", Vector3(52.0, 10.6, -6.5), Vector3(0.4, 1.2, 0.3), m.iron, false)
	var rack_chains := Node3D.new()
	rack_chains.name = "type_rack_chains"
	rack_chains.visible = not rack_dropped
	root.add_child(rack_chains)
	for sx: float in [-2.0, 2.0]:
		for sz: float in [-1.5, 1.5]:
			L.hanging_chain(rack_chains, Vector3(52.0 + sx, 9.6, -6.5 + sz), Vector3(52.0 + sx, 6.1, -6.5 + sz), 0.08, m.iron)
	idx["rack_chains"] = rack_chains

	var rack := Node3D.new()
	rack.name = "suspended_type_rack"
	rack.position = Vector3(52.0, 0.72 if rack_dropped else RACK_POS.y, -6.5)
	rack.rotation = Vector3(0.12, 0.08, -0.06) if rack_dropped else Vector3.ZERO
	root.add_child(rack)
	L.box(rack, "rack_frame", Vector3.ZERO, Vector3(4.6, 1.25, 3.6), m.iron, false)
	L.box(rack, "rack_brass_rim", Vector3(0.0, -0.62, 0.0), Vector3(4.72, 0.16, 3.72), m.brass, false)
	for i in 5:
		var lx := -1.6 + float(i) * 0.8
		L.box(rack, "type_plate_%d" % i, Vector3(lx, 0.1, 0.0), Vector3(0.32, 0.95, 3.1), m.cinder if i % 2 == 0 else m.copper, false)
	idx["type_rack"] = rack
	L.box(root, "patrol_drop_mark", Vector3(52.0, 0.03, -6.5), Vector3(5.0, 0.04, 4.0), m.warning, false)

	# Lower Patrol Aisle East Press Grate (x = 66.0, z = -10.5..-2.2) — opens on rack drop or reversal!
	var aisle_open := rack_dropped or done
	var grate := L.box(
		root, "aisle_press_grate",
		Vector3(66.0, 6.0 if aisle_open else 1.9, -6.35),
		Vector3(0.45, 3.8, 8.1),
		m.iron
	) as StaticBody3D
	grate.collision_layer = 0 if aisle_open else L.LAYER_WORLD
	for dz: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		L.box(grate, "grate_bar", Vector3(-0.25, 0.0, dz), Vector3(0.12, 3.7, 0.14), m.brass, false)
	idx["aisle_grate"] = grate

	# Lower Proof-Sorting Cloister: Giant Cast-Iron Letter Wall (z = -15.8) + Misprinted Hesk Galley!
	# Wall divider separating Cloister (z > -15.8) from Hidden Hesk Vault (z < -16.0).
	# Door opening at x = 47.2..50.8 (3.6m wide, 3.6m tall) sealed by the Backwards-Letter Sort!
	L.box(root, "cloister_wall_w", Vector3(43.6, 2.0, -15.9), Vector3(7.2, 4.0, 0.45), m.basalt)
	L.box(root, "cloister_wall_e", Vector3(58.4, 2.0, -15.9), Vector3(15.2, 4.0, 0.45), m.basalt)
	L.box(root, "cloister_wall_top", Vector3(49.0, 3.8, -15.9), Vector3(3.8, 0.45, 0.45), m.basalt)
	L.box(root, "cloister_upper_wall", Vector3(53.0, 8.0, -15.9), Vector3(26.0, 8.0, 0.45), m.basalt)

	# Flanking giant cast-iron alphabet sort plaques along z = -15.6
	for spec: Array in [[43.2, "F"], [45.6, "G"], [52.8, "I"], [55.6, "J"]]:
		var sx: float = float(spec[0])
		L.box(root, "sort_plaque_%s" % spec[1], Vector3(sx, 1.8, -15.62), Vector3(1.7, 2.2, 0.14), m.iron, false)
		var l3 := Label3D.new()
		l3.text = str(spec[1])
		l3.font_size = 76
		l3.pixel_size = 0.013
		l3.position = Vector3(sx, 1.8, -15.52)
		l3.modulate = EMBER_GOLD
		l3.outline_size = 8
		l3.shaded = false
		root.add_child(l3)

	# Misprinted Hesk Proof Galley pedestal right beside the backwards letter!
	L.box(root, "galley_stand", MISPRINT_GALLEY_POS + Vector3(0.0, 0.55, 0.0), Vector3(1.1, 1.1, 0.75), m.iron, true)
	L.box(root, "galley_tray", MISPRINT_GALLEY_POS + Vector3(0.0, 1.14, 0.0), Vector3(1.2, 0.1, 0.85), m.brass, false)
	L.box(root, "galley_ink", MISPRINT_GALLEY_POS + Vector3(0.0, 1.22, 0.0), Vector3(0.8, 0.04, 0.5), m.cinder, false)
	_sign(root, MISPRINT_GALLEY_POS + Vector3(0.0, 1.95, 0.0), 0.0, "MISPRINTED HESK GALLEY · [E]", FURNACE_RED, m)
	game._light(MISPRINT_GALLEY_POS + Vector3(1.8, 2.2, -1.0), EMBER_GOLD, 2.6, 8.5)


# =============================================================================
# Secret Vault: Backwards-Letter Wall ("KƧƎH"), Original Hesk Sheet & Chained Bell
# =============================================================================

static func _build_secret_hesk_vault(
	game, root: Node3D, m: Dictionary, idx: Dictionary, secret_open: bool, bell_free: bool
) -> void:
	# Enclosing East & West Vault Walls strictly inside x = 42..58, z = -21.6..-16.1
	L.box(root, "vault_wall_w", Vector3(42.0, 4.0, -18.85), Vector3(0.45, 8.0, 5.7), m.basalt)
	L.box(root, "vault_wall_e", Vector3(58.0, 4.0, -18.85), Vector3(0.45, 8.0, 5.7), m.basalt)
	L.box(root, "vault_ceiling", Vector3(50.0, 7.6, -18.85), Vector3(16.4, 0.4, 5.9), m.dark, false)

	# Backwards-Letter Iron Sort Door (x = 49.0, z = -15.9, slides east into wall cavity when opened!)
	var door := L.box(
		root, "backwards_letter_door",
		Vector3(52.8 if secret_open else 49.0, 1.8, -15.9),
		Vector3(3.6, 3.6, 0.42),
		m.iron
	) as StaticBody3D
	door.collision_layer = 0 if secret_open else L.LAYER_WORLD
	L.box(door, "sort_frame", Vector3(0.0, 0.0, 0.24), Vector3(3.2, 3.0, 0.12), m.copper, false)
	# Physically backwards relief glyph ("KƧƎH") with glowing ember outline!
	var rev := Label3D.new()
	rev.text = "KƧƎH"
	rev.font_size = 76
	rev.pixel_size = 0.011
	rev.position = Vector3(0.0, 0.15, 0.34)
	rev.modulate = FURNACE_RED
	rev.outline_size = 9
	rev.shaded = false
	door.add_child(rev)
	door.set_meta("interact_hint", "BACKWARDS IRON SORT (KƧƎH)  •  PULL [E], SMASH OR STAMP")
	idx["secret_door"] = door

	# Breakable Crimson Retaining Wedge (allows weapon/Repulse opening in addition to [E] & stamp!)
	if not secret_open:
		L.add_rotten_barricade(game, SECRET_WEDGE_POS, SECRET_WEDGE_ID, Vector3(0.7, 0.9, 0.32), true)
		var wedge: RigidBody3D = game.breakables.back()
		wedge.get_child(0).material_override = m.blood
		wedge.set_meta("loot", "none")
		wedge.set_meta("interact_hint", "SORT RETAINING WEDGE  •  SMASH OR PULL [E]")
		idx["secret_wedge"] = wedge
	else:
		idx["secret_wedge"] = null

	# --- Vault West Side: Original Hesk Proof Sheet Lectern & Full Resupply ---
	var lect := Node3D.new()
	lect.name = "hesk_sheet_lectern"
	lect.position = HESK_SHEET_POS
	root.add_child(lect)
	L.cylinder(lect, "lect_foot", Vector3(0.0, 0.55, 0.0), 0.24, 1.1, m.brass, true, 10)
	var desk_slab := L.box(lect, "lect_slab", Vector3(0.0, 1.18, 0.0), Vector3(1.1, 0.1, 0.85), m.timber, false)
	desk_slab.rotation.x = 0.28
	var sheet := L.box(lect, "original_hesk_sheet", Vector3(0.0, 1.25, 0.02), Vector3(0.82, 0.03, 0.62), m.ash, false)
	sheet.rotation.x = 0.28
	var header := Label3D.new()
	header.text = "HESK  ·  ORIGINAL SHEET"
	header.font_size = 34
	header.pixel_size = .00225
	header.position = Vector3(0, .02, -.2)
	header.rotation.x = -PI * .5
	header.modulate = Color("2a1e19")
	header.outline_size = 0
	header.shaded = true
	sheet.add_child(header)
	game._light(HESK_SHEET_POS + Vector3(0.0, 2.2, 0.6), PARCHMENT, 3.0, 9.0)

	# Full Resupply inside the Hesk Vault (Alchemical Font + Flasks + Blue & Green Mana)
	L.add_alchemical_font(game, Vector3(43.8, 0.0, -19.0))
	game._pickup(Vector3(45.2, 0.65, -17.4), "flask", "index_hesk_flask_1")
	game._pickup(Vector3(47.2, 0.65, -20.5), "flask", "index_hesk_flask_2")
	game._pickup(Vector3(49.2, 0.65, -17.4), "mana", "index_hesk_mana_1")
	game._pickup(Vector3(51.0, 0.65, -20.5), "mana", "index_hesk_mana_2")
	game._pickup(Vector3(49.2, 0.65, -20.5), "green", "index_hesk_green_1")
	game._pickup(Vector3(51.0, 0.65, -17.4), "green", "index_hesk_green_2")

	# --- Vault East Side: Towering Chained Cathedral Bell & Release Lever ---
	var bell_piv := Node3D.new()
	bell_piv.name = "chained_cathedral_bell"
	bell_piv.position = Vector3(BELL_POS.x, 6.8, BELL_POS.z)
	bell_piv.rotation.x = -0.35 if bell_free else 0.0
	root.add_child(bell_piv)
	L.cylinder(bell_piv, "bell_yoke", Vector3(0.0, -0.3, 0.0), 0.28, 1.6, m.iron, false, 8).rotation.z = PI * 0.5
	L.cone(bell_piv, "bell_crown", Vector3(0.0, -1.65, 0.0), 1.45, 0.55, 2.1, m.brass, 16)
	L.cylinder(bell_piv, "bell_lip", Vector3(0.0, -2.72, 0.0), 1.58, 0.24, m.copper, false, 16)
	L.cylinder(bell_piv, "bell_clapper", Vector3(0.0, -2.65, 0.0), 0.24, 1.1, m.iron, false, 10)
	idx["bell_pivot"] = bell_piv

	# Heavy restraining chains (vanish when the bell is freed!)
	for cz: float in [-20.8, -17.2]:
		var ch_holder := Node3D.new()
		ch_holder.name = "bell_restraint_chain"
		ch_holder.visible = not bell_free
		root.add_child(ch_holder)
		L.hanging_chain(ch_holder, Vector3(BELL_POS.x, 4.1, BELL_POS.z), Vector3(BELL_POS.x + 1.8, 0.3, cz), 0.11, m.iron)
		idx.bell_chains.append(ch_holder)

	var bell_lever := L.lever(root, "bell_release_lever", BELL_LEVER_POS, m.iron, m.brass, "[ E ] FREE CHAINED BELL")
	var b_arm: Node3D = bell_lever.get_meta("lever_arm")
	if bell_free:
		b_arm.rotation.x = -0.75
	idx["bell_arm"] = b_arm
	var bell_sign := _sign(
		root,
		BELL_LEVER_POS + Vector3(0.0, 2.1, -0.5),
		0.0,
		"CATHEDRAL BELL FREED" if bell_free else "CHAINED BELL · RELEASE [E]",
		INK_TEAL if bell_free else BELL_BRONZE,
		m
	)
	idx["bell_sign"] = bell_sign
	idx["bell_light"] = game._light(BELL_POS + Vector3(0.0, -0.4, 0.0), INK_TEAL if bell_free else BELL_BRONZE, 3.6, 11.0)


# =============================================================================
# East Governor Hall: Great Red Index Governor & Resupply Pockets
# =============================================================================

static func _build_governor_hall(game, root: Node3D, m: Dictionary, idx: Dictionary, done: bool) -> void:
	# Massive Cast-Iron Governor Plinth & Spindle at (77.2, 0.0, 0.0)
	var gov := Node3D.new()
	gov.name = "red_index_governor"
	gov.position = GOVERNOR_CORE_POS
	root.add_child(gov)
	L.cylinder(gov, "gov_base", Vector3(0.0, 0.7, 0.0), 3.2, 1.4, m.basalt, true, 12)
	L.cylinder(gov, "gov_collar", Vector3(0.0, 1.45, 0.0), 3.35, 0.24, m.brass, false, 12)
	L.cylinder(gov, "gov_drum", Vector3(0.0, 3.8, 0.0), 2.1, 4.6, m.iron, true, 12)
	for i in 6:
		var a := float(i) * TAU / 6.0
		var louver := L.box(gov, "gov_louver_%d" % i, Vector3(cos(a) * 2.12, 3.8, sin(a) * 2.12), Vector3(0.18, 2.6, 0.55), m.mana if done else m.cinder, false)
		louver.rotation.y = -a
	L.cylinder(gov, "gov_spindle", Vector3(0.0, 7.6, 0.0), 0.42, 4.4, m.brass, false, 10)

	# Whirling Centrifugal Flyweights Assembly (spins & reverses cleanly!)
	var flyweights := Node3D.new()
	flyweights.name = "governor_flyweights"
	flyweights.position = Vector3(0.0, 7.4, 0.0)
	gov.add_child(flyweights)
	for side: float in [-1.0, 1.0]:
		var arm := L.box(flyweights, "fly_arm", Vector3(0.0, -0.5, side * 1.15), Vector3(0.22, 0.22, 2.3), m.iron, false)
		arm.rotation.x = side * 0.42
		L.cylinder(flyweights, "fly_weight", Vector3(0.0, -1.0, side * 2.15), 0.62, 1.0, m.brass, false, 12)
	idx["gov_flyweights"] = flyweights

	# Giant Horizontal-Axle Brass Flywheel on the West Face of the Governor
	var flywheel := _build_gear(root, Vector3(74.8, 4.8, 0.0), 2.55, false, m)
	flywheel.rotation.y = PI * 0.5
	idx["gov_flywheel"] = flywheel

	# Twin Reciprocating Governor Steam Pistons flanking North & South
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var piston := Node3D.new()
		piston.name = "gov_piston_%d" % i
		piston.position = Vector3(77.0, 3.2, side * 4.4)
		root.add_child(piston)
		L.cylinder(root, "gov_piston_base_%d" % i, Vector3(77.0, 0.625, side * 4.4), 0.72, 1.25, m.basalt, false, 10)
		L.cylinder(piston, "p_rod", Vector3.ZERO, 0.22, 3.4, m.iron, false, 10)
		L.box(piston, "p_head", Vector3(0.0, -1.6, 0.0), Vector3(1.1, 0.7, 1.1), m.copper, false)
		idx.pistons.append(piston)

	# Governor Reversing Wheel Pedestal & Engraved Stamp Platen at (74.4, 0.0, 0.0)
	L.box(root, "gov_console", GOVERNOR_POS + Vector3(0.2, 0.65, 0.0), Vector3(1.1, 1.3, 1.6), m.iron, true)
	var wheel := _build_gear(root, GOVERNOR_POS + Vector3(-0.42, 1.15, 0.0), 0.62, false, m)
	wheel.rotation.y = PI * 0.5
	idx["gov_wheel"] = wheel
	L.box(root, "gov_stamp_platen", GOVERNOR_STAMP_POS, Vector3(0.24, 0.95, 1.4), m.brass, false)
	L.box(root, "gov_stamp_glyph", GOVERNOR_STAMP_POS + Vector3(-0.14, 0.0, 0.0), Vector3(0.06, 0.62, 0.95), m.mana, false)
	var gov_sign := _sign(
		root,
		GOVERNOR_POS + Vector3(-0.35, 2.75, 0.0),
		-PI * 0.5,
		"GOVERNOR REVERSED · CHARGE WEST" if done else "RED INDEX GOVERNOR · REVERSE [E]",
		INK_TEAL if done else FURNACE_RED,
		m
	)
	idx["gov_sign"] = gov_sign
	idx.gov_lights.append(game._light(GOVERNOR_POS + Vector3(-1.5, 3.4, 0.0), INK_TEAL if done else FURNACE_RED, 4.6, 18.0))
	idx.gov_lights.append(game._light(GOVERNOR_CORE_POS + Vector3(0.0, 7.6, 0.0), INK_TEAL if done else EMBER_GOLD, 4.2, 18.0))

	# Tactical cover pillars, Alchemical Font & Supply Bins (each with two ways out!)
	for sz: float in [-7.5, 7.5]:
		L.box(root, "gov_cover_pillar", Vector3(71.2, 1.8, sz), Vector3(1.5, 3.6, 1.5), m.dark)
		L.hanging_chain_lamp(game, root, Vector3(72.5, 5.8, sz * 1.4), 3.6, EMBER_GOLD, 2.8, 12.0)
	L.add_alchemical_font(game, Vector3(78.8, 0.0, -10.2))
	L.add_explosive_cask(game, Vector3(73.2, 0.0, 5.2), "index_cask_gov")

	game._pickup(Vector3(75.0, 0.65, -14.8), "flask", "index_gov_flask_n")
	game._pickup(Vector3(76.8, 0.65, -14.8), "mana", "index_gov_mana_n")
	game._pickup(Vector3(75.0, 0.65, 14.8), "flask", "index_gov_flask_s")
	game._pickup(Vector3(76.8, 0.65, 14.8), "green", "index_gov_green_s")


# =============================================================================
# Combat Encounter & Chute Reinforcements (All enemy IDs strictly index_*)
# =============================================================================

static func _build_encounter(game, st: Dictionary, done: bool, rack_dropped: bool) -> void:
	# West Vestibule vanguard + elevated Balcony shooter to draw sightline upward.
	game._enemy(Vector3(36.5, 0.0, -3.6), false, "index_vanguard_1", false, "shrieker")
	game._enemy(Vector3(43.2, BALCONY_Y, -12.4), false, "index_balcony_ranged_1", false, "acolyte")

	# North Patrol Aisle squad under the Suspended Type-Rack (armored anchor + 2 rushers).
	game._enemy(Vector3(52.0, 0.0, -6.5), true, "index_anchor_1", false, "executioner")
	game._enemy(Vector3(50.2, 0.0, -5.2), false, "index_patrol_1", false, "shrieker")
	game._enemy(Vector3(53.8, 0.0, -7.8), false, "index_patrol_2", false, "shrieker")
	game._enemy(Vector3(57.8, BALCONY_Y, -13.0), false, "index_balcony_1", false, "shrieker")

	# South Furnace Island guard (timed press hazard opportunity!) + East Quay flanking shooter.
	game._enemy(Vector3(54.0, 0.0, 8.8), false, "index_furnace_1", false, "shrieker")
	game._enemy(Vector3(68.8, 0.0, 14.0), false, "index_furnace_ranged_1", false, "acolyte")

	# Governor Hall defense.
	game._enemy(Vector3(72.0, 0.0, 3.2), true, "index_gov_anchor", false, "executioner")
	game._enemy(Vector3(71.5, 0.0, -4.2), false, "index_gov_rush_1", false, "shrieker")

	# Reload persistence for already-triggered reinforcement waves & bonus pickups.
	if rack_dropped:
		_spawn_rack_supplies(game)
	if bool(st.get("index_gov_wave", false)):
		_spawn_gov_wave(game, st)
	if done:
		_spawn_loop_supplies(game)
		if bool(st.get("index_loop_wave", false)):
			_spawn_loop_wave(game, st)


static func _spawn_gov_wave(game, st: Dictionary) -> void:
	st["index_gov_wave"] = true
	game._enemy(Vector3(75.5, 0.0, 15.6), false, "index_chute_gov_1", false, "shrieker")
	game._enemy(Vector3(75.5, 0.0, -13.0), false, "index_chute_gov_2", false, "acolyte")


static func _spawn_loop_wave(game, st: Dictionary) -> void:
	st["index_loop_wave"] = true
	game._enemy(Vector3(55.5, 2.15, -1.15), false, "index_loop_1", false, "shrieker")
	game._enemy(Vector3(46.0, 1.15, 1.15), false, "index_loop_2", false, "shrieker")
	game._enemy(Vector3(38.5, 0.40, -1.15), false, "index_loop_3", false, "stalker")
	game._enemy(Vector3(32.5, 0.0, -2.4), false, "index_loop_ranged", false, "acolyte")


static func _spawn_rack_supplies(game) -> void:
	game._pickup(Vector3(52.0, 0.65, -9.2), "flask", "index_rack_flask")
	game._pickup(Vector3(50.2, 0.65, -9.2), "mana", "index_rack_mana")
	game._pickup(Vector3(53.8, 0.65, -9.2), "green", "index_rack_green")


static func _spawn_loop_supplies(game) -> void:
	game._pickup(Vector3(59.0, 2.95, 0.0), "flask", "index_loop_flask")
	game._pickup(Vector3(49.5, 1.95, 0.8), "mana", "index_loop_mana")
	game._pickup(Vector3(41.5, 1.15, -0.8), "green", "index_loop_green")


# =============================================================================
# Runtime Step Loops (Zero Per-Frame Raycasts)
# =============================================================================

static func _check_entry_and_waves(game, st: Dictionary, idx: Dictionary) -> void:
	if not is_instance_valid(game.player):
		return
	var p: Vector3 = game.player.global_position
	if not bool(idx.entered) and p.x >= X_MIN + 1.4 and p.x <= X_MAX - 1.0 and absf(p.z) <= 21.0:
		idx.entered = true
		game._story_event(
			"index_enter",
			"THE RED INDEXES",
			"Ranks of glowing cast-iron type clatter over a slag furnace while proofreaders' galleries tower to the north. Ride the moving type-blocks south or drop the suspended rack from the north balconies to reach the East Governor.",
			"THE RED INDEXES  •  TWO ROUTES TO THE GOVERNOR"
		)
	if not bool(st.get("index_gov_wave", false)) and p.x >= 68.5 and absf(p.z) <= 18.0:
		_spawn_gov_wave(game, st)
		game._sound_at("alarm", Vector3(76.2, 3.0, 16.8), 1.08)
		game._message("CHUTE ALARM  •  COLLECTORS DROPPING INTO THE GOVERNOR HALL", 2.6)


static func _step_breakables_and_ranged_cap(game, st: Dictionary, idx: Dictionary) -> void:
	var broken: Array = st.get("broken", [])
	if not bool(st.get("index_rack_dropped", false)) and broken.has(RACK_PIN_ID):
		_drop_rack(game, st, idx, "pin")
	if not bool(st.get("index_secret_open", false)) and broken.has(SECRET_WEDGE_ID):
		_open_secret(game, st, idx, "wedge")

	# Limit simultaneous ranged windups among index_* acolytes (at most 1 at a time).
	var active_windups := 0
	for e_v: Variant in game.enemies:
		if not is_instance_valid(e_v) or not (e_v is CharacterBody3D):
			continue
		var e := e_v as CharacterBody3D
		if str(e.get_meta("kind", "")) != "acolyte" or not str(e.get_meta("id", "")).begins_with("index_"):
			continue
		if float(e.get_meta("windup", 0.0)) > 0.0:
			active_windups += 1
			if active_windups > 1:
				e.set_meta("windup", 0.0)
				e.set_meta("pending", "")
				e.set_meta("attack", maxf(float(e.get_meta("attack", 0.5)), 0.75))


static func _step_type_blocks(idx: Dictionary, dt: float) -> void:
	# Smooth dwell-and-glide cycles (8.0s period: 1.4s dwell at each end, 2.6s smoothstep glide).
	var period := 8.0
	idx.block1_t = fposmod(float(idx.block1_t) + dt, period)
	idx.block2_t = fposmod(float(idx.block2_t) + dt, period)

	var b1: AnimatableBody3D = idx.get("type_block_1")
	if is_instance_valid(b1):
		var u1 := _dwell_glide(float(idx.block1_t), 1.4, 2.6)
		b1.position = Vector3(lerpf(TYPE_BLOCK_1_X_MIN, TYPE_BLOCK_1_X_MAX, u1), -0.20, TYPE_BLOCK_1_Z)

	var b2: AnimatableBody3D = idx.get("type_block_2")
	if is_instance_valid(b2):
		var u2 := _dwell_glide(float(idx.block2_t), 1.4, 2.6)
		b2.position = Vector3(lerpf(TYPE_BLOCK_2_X_MIN, TYPE_BLOCK_2_X_MAX, u2), -0.20, TYPE_BLOCK_2_Z)


static func _step_furnace_press(game, st: Dictionary, idx: Dictionary, dt: float) -> void:
	var ram: Node3D = idx.get("press_ram")
	if not is_instance_valid(ram):
		return
	var done: bool = bool(st.get("index_done", false))
	if done:
		ram.position.y = lerpf(ram.position.y, 4.6, minf(1.0, dt * 3.0))
		return

	var prev_t: float = float(idx.press_t)
	var pt: float = fposmod(prev_t + dt, PRESS_PERIOD)
	if pt < prev_t:
		idx.press_warned = false
		idx.press_struck = false
	idx.press_t = pt

	var ram_y := 4.2
	var light_e := 2.6
	if pt >= PRESS_WARN_START and pt < PRESS_STRIKE_T:
		if not bool(idx.press_warned):
			idx.press_warned = true
			if _player_in_district(game) and game.player.global_position.distance_to(PRESS_LANE_POS) < 22.0:
				game._sound_at("chain_strain", PRESS_LANE_POS + Vector3.UP * 2.5, 1.05)
		ram_y = 4.2 - sin((pt - PRESS_WARN_START) * 28.0) * 0.08
		light_e = 5.4 + sin(pt * 20.0) * 1.1
	elif pt >= PRESS_STRIKE_T and pt < PRESS_LIFT_T:
		var u := clampf((pt - PRESS_STRIKE_T) / 0.14, 0.0, 1.0)
		ram_y = lerpf(4.2, 0.72, u * u)
		light_e = 6.2
		if u >= 0.95 and not bool(idx.press_struck):
			idx.press_struck = true
			_resolve_press_strike(game, idx)
	elif pt >= PRESS_LIFT_T:
		var u := clampf((pt - PRESS_LIFT_T) / (PRESS_PERIOD - PRESS_LIFT_T), 0.0, 1.0)
		ram_y = lerpf(0.72, 4.2, u)
		light_e = lerpf(4.8, 2.6, u)

	ram.position.y = ram_y
	for lv: Variant in idx.press_lights:
		if is_instance_valid(lv):
			(lv as OmniLight3D).light_energy = light_e


static func _resolve_press_strike(game, idx: Dictionary) -> void:
	if _player_in_district(game) and game.player.global_position.distance_to(PRESS_LANE_POS) < 28.0:
		game._sound_at("impact_deep", PRESS_LANE_POS, 1.08)
		game._sound_at("steam_ram", PRESS_LANE_POS, 0.95)
	var jet: GPUParticles3D = idx.get("press_jet")
	if is_instance_valid(jet):
		jet.emitting = true
		var tw := jet.create_tween()
		tw.tween_interval(0.35)
		tw.tween_callback(func() -> void:
			if is_instance_valid(jet):
				jet.emitting = false
		)

	# Crush any non-boss enemy standing in the Furnace Press lane!
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v) or not (e_v is CharacterBody3D):
			continue
		var e := e_v as CharacterBody3D
		if bool(e.get_meta("boss", false)):
			continue
		# While Caelen is elsewhere the machine runs empty: nobody dies unseen.
		if _in_press_lane(e.global_position) and _player_in_district(game):
			game._damage_enemy(e, 340)
			_banner(game, "FURNACE PRESS CRUSH!", FURNACE_RED)

	# Never instant-kill the player: push safely onto the island shoulder + non-lethal bruise!
	if is_instance_valid(game.player) and _in_press_lane(game.player.global_position):
		game.player.global_position.z = 11.8 if game.player.global_position.z >= 8.8 else 5.6
		var dmg := mini(14, maxi(0, int(game.hp) - 1))
		if dmg > 0:
			game._hurt(dmg, PRESS_LANE_POS, FURNACE_RED)
		game._message("FURNACE PRESS RAM  •  WATCH THE FLOOR TEETH & WARNING STRAIN!", 2.4)


static func _step_rack_drop(game, st: Dictionary, idx: Dictionary, dt: float) -> void:
	if not bool(idx.rack_falling):
		return
	idx.rack_fall_t = minf(1.0, float(idx.rack_fall_t) + dt / 0.32)
	var u: float = float(idx.rack_fall_t)
	var rack: Node3D = idx.get("type_rack")
	if is_instance_valid(rack):
		rack.position.y = lerpf(RACK_POS.y, 0.72, u * u)
		rack.rotation = Vector3(0.12 * u, 0.08 * u, -0.06 * u)
	if u >= 1.0 and not bool(idx.rack_impacted):
		idx.rack_impacted = true
		idx.rack_falling = false
		_resolve_rack_impact(game, st, idx)


static func _step_machinery(game, st: Dictionary, idx: Dictionary, dt: float) -> void:
	var done: bool = bool(st.get("index_done", false))
	var target_spd := -2.4 if done else 2.2
	idx.gov_speed = lerpf(float(idx.gov_speed), target_spd, minf(1.0, dt * 2.8))
	var spd: float = float(idx.gov_speed)
	var t: float = float(idx.time)

	# Spin Governor flyweights, drive flywheel, reciprocating pistons & wall index rollers!
	var fw: Node3D = idx.get("gov_flyweights")
	if is_instance_valid(fw):
		fw.rotation.y += spd * 1.45 * dt
	var fly: Node3D = idx.get("gov_flywheel")
	if is_instance_valid(fly):
		fly.rotation.x += spd * 1.1 * dt
	for i in idx.pistons.size():
		var pnode: Node3D = idx.pistons[i]
		if is_instance_valid(pnode):
			pnode.position.y = 3.2 + sin(t * (3.0 if done else 4.2) + float(i) * PI) * 0.55
	for i in idx.rollers.size():
		var roll: Node3D = idx.rollers[i]
		if is_instance_valid(roll):
			roll.rotation.x += spd * (0.9 if i % 2 == 0 else -0.9) * dt

	# Animate Overhead Supply Train gliding west toward the Receiving Floor!
	if bool(idx.train_moving):
		idx.train_t = minf(1.0, float(idx.train_t) + dt / 2.2)
		var u: float = float(idx.train_t)
		var ease_u := u * u * (3.0 - 2.0 * u)
		var train: Node3D = idx.get("supply_train")
		if is_instance_valid(train):
			train.position.x = lerpf(TRAIN_START_X, TRAIN_END_X, ease_u)
		if u >= 1.0:
			idx.train_moving = false
			for jv: Variant in idx.train_steam:
				if is_instance_valid(jv):
					(jv as GPUParticles3D).emitting = false
			game._sound_at("door_slam", Vector3(TRAIN_END_X, TRAIN_Y, 0.0), 0.78)

	# Animate Central Crossover Return Gates lifting open!
	if bool(idx.loop_opening):
		idx.loop_t = minf(1.0, float(idx.loop_t) + dt / 0.75)
		var u: float = float(idx.loop_t)
		var ease_u := 1.0 - (1.0 - u) * (1.0 - u)
		var wg: StaticBody3D = idx.get("west_gate")
		var eg: StaticBody3D = idx.get("east_gate")
		if is_instance_valid(wg):
			wg.position.y = lerpf(1.85, 6.2, ease_u)
		if is_instance_valid(eg):
			eg.position.y = CROSSOVER_HIGH_Y + lerpf(1.85, 6.2, ease_u)
		if u >= 1.0:
			idx.loop_opening = false

	# Animate Lower Patrol Aisle Press Grate opening!
	if bool(idx.aisle_opening):
		idx.aisle_t = minf(1.0, float(idx.aisle_t) + dt / 0.7)
		var u: float = float(idx.aisle_t)
		var ag: StaticBody3D = idx.get("aisle_grate")
		if is_instance_valid(ag):
			ag.position.y = lerpf(1.9, 6.0, 1.0 - (1.0 - u) * (1.0 - u))
		if u >= 1.0:
			idx.aisle_opening = false

	# Animate Backwards-Letter Secret Door sliding aside!
	if bool(idx.secret_opening):
		idx.secret_t = minf(1.0, float(idx.secret_t) + dt / 0.65)
		var u: float = float(idx.secret_t)
		var sd: StaticBody3D = idx.get("secret_door")
		if is_instance_valid(sd):
			sd.position.x = lerpf(49.0, 52.8, 1.0 - (1.0 - u) * (1.0 - u))
		if u >= 1.0:
			idx.secret_opening = false

	# Animate Freed Cathedral Bell swinging clear!
	if bool(idx.bell_freeing):
		idx.bell_t = minf(1.0, float(idx.bell_t) + dt / 0.9)
		var u: float = float(idx.bell_t)
		var bp: Node3D = idx.get("bell_pivot")
		if is_instance_valid(bp):
			bp.rotation.x = -0.35 * sin(u * PI * 0.5) - sin(u * PI * 3.0) * (1.0 - u) * 0.22
		if u >= 1.0:
			idx.bell_freeing = false


static func _step_downhill_assist(game, st: Dictionary, dt: float) -> void:
	if not bool(st.get("index_done", false)) or not is_instance_valid(game.player):
		return
	var p: Vector3 = game.player.global_position
	if p.x >= 35.5 and p.x <= 65.5 and absf(p.z) <= 2.1 and p.y >= -0.2 and p.y <= 3.8:
		# Gentle downhill conveyor tailwind when charging west toward the Receiving Floor!
		if game.player.velocity.x < -0.5:
			game.player.global_position.x = maxf(35.0, p.x - dt * 2.2)


static func _step_catch_grate_heat(game, idx: Dictionary, dt: float) -> void:
	if not is_instance_valid(game.player):
		return
	var p: Vector3 = game.player.global_position
	var on_grate := p.x >= 40.0 and p.x <= 66.0 and p.z >= 3.0 and p.z <= 21.0 and p.y < -0.65
	if not on_grate:
		idx.grate_tick = 0.0
		return
	idx.grate_tick = maxf(0.0, float(idx.grate_tick) - dt)
	if float(idx.grate_tick) <= 0.0:
		idx.grate_tick = 1.25
		# Mild non-lethal furnace scorch; NEVER instant-kills even at 1 HP!
		var dmg := mini(6, maxi(0, int(game.hp) - 1))
		if dmg > 0:
			game._hurt(dmg, Vector3(p.x, -2.0, p.z), FURNACE_RED)
		game._message("RED-HOT CATCH GRATE  •  TAKE THE RESCUE STAIR BACK UP!", 2.0)


# =============================================================================
# Actions: Drop Type-Rack, Stamp Bridge, Open Secret, Free Bell, Reverse Governor
# =============================================================================

static func _drop_rack(game, st: Dictionary, idx: Dictionary, method: String) -> void:
	if bool(st.get("index_rack_dropped", false)):
		return
	st["index_rack_dropped"] = true
	idx.rack_falling = true
	idx.rack_fall_t = 0.0
	idx.rack_impacted = false

	var arm: Node3D = idx.get("rack_arm")
	if is_instance_valid(arm):
		arm.rotation.x = -0.75
	var chains: Node3D = idx.get("rack_chains")
	if is_instance_valid(chains):
		chains.visible = false
	var pin_v: Variant = idx.get("rack_pin")
	if is_instance_valid(pin_v):
		var rb := pin_v as RigidBody3D
		game.breakables.erase(rb)
		rb.collision_layer = 0
		rb.hide()
		idx["rack_pin"] = null

	game._sound_at("chain_snap", RACK_POS, 0.92)
	game._sound_at("iron_release", RACK_LEVER_POS, 1.0)
	_banner(game, "TYPE-RACK RELEASED!" if method != "stamp" else "SEAL STAMP · TYPE-RACK DROPPED!", EMBER_GOLD)


static func _resolve_rack_impact(game, st: Dictionary, idx: Dictionary) -> void:
	game._sound_at("collapse", RACK_DROP_GROUND, 0.88)
	game._sound_at("impact_deep", RACK_DROP_GROUND, 0.85)
	game._shockwave(RACK_DROP_GROUND + Vector3.UP * 0.4, FURNACE_RED, 8.5)
	if game.get("camera_shake") is float:
		game.camera_shake = maxf(float(game.camera_shake), 0.48)
	for i in 10:
		var off := Vector3((float(i % 5) - 2.0) * 0.7, 0.5 + float(i % 3) * 0.4, (float(i % 3) - 1.0) * 0.7)
		game._debris_piece(RACK_DROP_GROUND + off, Vector3(0.32, 0.22, 0.36), game.mats.iron if i % 2 == 0 else game.mats.brass, Vector3(off.x * 2.2, 3.2, off.z * 2.4))

	# Crush any patrol enemies underneath the Type-Rack!
	var crushed := 0
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v) or not (e_v is CharacterBody3D):
			continue
		var e := e_v as CharacterBody3D
		if bool(e.get_meta("boss", false)):
			continue
		var ep := e.global_position
		if ep.x >= 48.0 and ep.x <= 56.0 and ep.z >= -9.8 and ep.z <= -3.2 and ep.y < 3.4:
			game._damage_enemy(e, 360)
			crushed += 1

	# Safe non-lethal push if player stood underneath the rack!
	if is_instance_valid(game.player):
		var pp: Vector3 = game.player.global_position
		if pp.x >= 49.0 and pp.x <= 55.0 and pp.z >= -9.0 and pp.z <= -4.0 and pp.y < 3.4:
			game.player.global_position.x = 46.8
			var bruise := mini(16, maxi(0, int(game.hp) - 1))
			if bruise > 0:
				game._hurt(bruise, RACK_DROP_GROUND, FURNACE_RED)

	# Open the East Patrol Aisle Grate & spill fresh supplies!
	_open_aisle_grate(game, idx)
	_spawn_rack_supplies(game)
	game._story_event(
		"index_rack_dropped",
		"THE FALLEN TYPE-RACK",
		"Four tons of cast-iron sorts crashed through the north patrol aisle, smashing the collectors below and springing the east press grate toward the Governor Hall.",
		("TYPE-RACK CRUSH (%d)  •  LOWER AISLE OPEN" % crushed) if crushed > 0 else "TYPE-RACK DROPPED  •  LOWER AISLE OPEN"
	)
	_banner(game, "PATROL CRUSHED · LOWER AISLE OPEN!" if crushed > 0 else "TYPE-RACK FALLEN · LOWER AISLE OPEN!", EMBER_GOLD)


static func _open_aisle_grate(game, idx: Dictionary) -> void:
	var ag: StaticBody3D = idx.get("aisle_grate")
	if is_instance_valid(ag) and ag.collision_layer != 0:
		ag.collision_layer = 0
		idx.aisle_opening = true
		idx.aisle_t = 0.0
		game._sound_at("gate_grind", AISLE_GRATE_POS, 0.95)


static func _stamp_bridge(game, st: Dictionary, idx: Dictionary) -> void:
	if bool(st.get("index_bridge_stamped", false)):
		return
	st["index_bridge_stamped"] = true
	var bridge: StaticBody3D = idx.get("stamped_bridge")
	if is_instance_valid(bridge):
		bridge.visible = true
		bridge.position.y = -0.22
		bridge.collision_layer = L.LAYER_WORLD
	game._sound_at("impact_deep", Vector3(53.0, 0.5, 18.2), 0.85)
	game._sound_at("iron_release", PLATEN_BRIDGE_POS, 1.0)
	game._sound_at("resonance_wave", Vector3(53.0, 1.0, 18.2), 1.05)
	game._shockwave(Vector3(53.0, 0.5, 18.2), SEAL_GOLD, 9.5)
	if game.get("camera_shake") is float:
		game.camera_shake = maxf(float(game.camera_shake), 0.42)
	game._story_event(
		"index_platen_bridge",
		"THE STAMPED BRIDGE",
		"The Last Word bit into the engraved brass platen. A slab of cast type slammed across the south furnace chasm, locking a direct road straight to the Governor Hall.",
		"PLATEN STAMPED  •  SOUTH FURNACE BRIDGE LOCKED"
	)
	_banner(game, "PLATEN STAMPED · FURNACE BRIDGE LOCKED!", SEAL_GOLD)


static func _open_secret(game, st: Dictionary, idx: Dictionary, _method: String) -> void:
	if bool(st.get("index_secret_open", false)):
		return
	st["index_secret_open"] = true
	var door: StaticBody3D = idx.get("secret_door")
	if is_instance_valid(door):
		door.collision_layer = 0
	var wedge_v: Variant = idx.get("secret_wedge")
	if is_instance_valid(wedge_v):
		var rb := wedge_v as RigidBody3D
		game.breakables.erase(rb)
		rb.collision_layer = 0
		rb.hide()
		idx["secret_wedge"] = null
	idx.secret_opening = true
	idx.secret_t = 0.0
	game._sound_at("gate_grind", SECRET_DOOR_POS, 0.88)
	game._sound_at("pickup", SECRET_DOOR_POS, 0.95)
	_banner(game, "DEAD-LETTER VAULT UNCOVERED!", SEAL_GOLD)


static func _read_hesk_sheet(game, st: Dictionary) -> void:
	var first_time := not bool(st.get("index_hesk_read", false))
	st["index_hesk_read"] = true
	var body := _hesk_sheet_body(game)
	game._story_event("index_hesk_sheet", "THE ORIGINAL HESK SHEET", body, "DEAD-LETTER VAULT  •  THE ORIGINAL HESK SHEET")
	game._message(body, 6.2)
	game._sound_at("key_turn", HESK_SHEET_POS, 0.92)
	if first_time:
		# Quiet grace of the secret vault: top off vitality & mana on first read!
		game.hp = maxi(int(game.hp), int(game.max_hp))
		game.mana = int(game.max_mana)
		game.green_mana = int(game.max_mana)
		if game.has_method("_refresh_hud_numbers"):
			game._refresh_hud_numbers()


static func _hesk_sheet_body(game) -> String:
	var hesk := Hesk.result(game)
	var line := ""
	if hesk == Hesk.PUBLIC:
		line = (
			"ORIGINAL SHEET — HESK, MARA. HESK, TOMAS. HESK, ANNA. HESK, PIP. "
			+ "The fourth name is cut in my own narrow locksmith's punch. "
			+ "The Register copied it onto every iron plate down the aisle and stamped the margin DEPARTED — someone crossed the stamp out twice in pencil."
		)
	elif hesk == Hesk.PRIVATE:
		line = (
			"ORIGINAL SHEET — HESK, MARA. HESK, TOMAS. HESK, ANNA. "
			+ "The fourth line is left blank, and the paper there is still warm. "
			+ "No name cut for the King; the press tried to print a collector's number into the empty space and jammed on its own ink."
		)
	else:
		line = (
			"ORIGINAL SHEET — HESK, MARA. HESK, TOMAS. HESK, ANNA. HESK — INFANT, UNNAMED. "
			+ "The clerk's first sheet from before the Third Bell. "
			+ "The youngest was never given to the Crown, and the press left only a grey smudge where a name should have stood."
		)
	var read_planks: bool = bool(game.level_states.get("ch1_court", {}).get("read_hesk_planks", false))
	if game.story_flags.has(Hesk.DOLL) or read_planks:
		line += " Four small chalk handprints are pressed along the bottom margin."
	return line


static func _free_bell(game, st: Dictionary, idx: Dictionary) -> void:
	if bool(st.get("bell_free", false)):
		return
	st["bell_free"] = true
	idx.bell_freeing = true
	idx.bell_t = 0.0

	var arm: Node3D = idx.get("bell_arm")
	if is_instance_valid(arm):
		arm.rotation.x = -0.75
	for cv: Variant in idx.bell_chains:
		if is_instance_valid(cv):
			(cv as Node3D).visible = false
	var bs: Label3D = idx.get("bell_sign")
	if is_instance_valid(bs):
		bs.text = "CATHEDRAL BELL FREED"
		bs.modulate = INK_TEAL
	var bl: OmniLight3D = idx.get("bell_light")
	if is_instance_valid(bl):
		bl.light_color = INK_TEAL
		bl.light_energy = 4.6

	game._sound_at("chain_snap", BELL_POS, 0.85)
	game._sound_at("bell", BELL_POS, 0.72)
	game._sound_at("resonance_wave", BELL_POS, 0.94)
	game._shockwave(BELL_POS, INK_TEAL, 8.0)
	if game.get("camera_shake") is float:
		game.camera_shake = maxf(float(game.camera_shake), 0.36)

	game._story_event(
		"index_bell_freed",
		"THE FREED CATHEDRAL BELL",
		"The iron retaining pin parted with a deep bronze note. Freed from its collar, the cathedral bell swung onto the nave rail — poised to smash one of the Walking Press's feed chains the instant it rises.",
		"CATHEDRAL BELL FREED  •  ONE FEED CHAIN BROKEN AHEAD"
	)
	_banner(game, "CATHEDRAL BELL FREED!", INK_TEAL)


static func _reverse_governor(game, st: Dictionary, idx: Dictionary, method: String) -> void:
	if bool(st.get("index_done", false)):
		return
	st["index_done"] = true
	st["index_route"] = method

	# Open both Central Crossover Return Gates & the Lower Patrol Aisle Grate!
	var wg: StaticBody3D = idx.get("west_gate")
	var eg: StaticBody3D = idx.get("east_gate")
	if is_instance_valid(wg):
		wg.collision_layer = 0
	if is_instance_valid(eg):
		eg.collision_layer = 0
	idx.loop_opening = true
	idx.loop_t = 0.0
	_open_aisle_grate(game, idx)

	# Launch Overhead Supply Train west back toward the Receiving Floor!
	idx.train_moving = true
	idx.train_t = 0.0
	for jv: Variant in idx.train_steam:
		if is_instance_valid(jv):
			(jv as GPUParticles3D).emitting = true

	# Shift Governor lights, signage & speaking tubes to reversed teal-gold!
	var gs: Label3D = idx.get("gov_sign")
	if is_instance_valid(gs):
		gs.text = "GOVERNOR REVERSED · CHARGE WEST"
		gs.modulate = INK_TEAL
	for lv: Variant in idx.gov_lights:
		if is_instance_valid(lv):
			(lv as OmniLight3D).light_color = INK_TEAL
	for tv: Variant in idx.speaking_tubes:
		if is_instance_valid(tv):
			L.set_speaking_tube_active(tv as Node3D, true)

	game._sound_at("gear_grind", GOVERNOR_CORE_POS, 0.78)
	game._sound_at("iron_release", GOVERNOR_POS, 0.92)
	game._sound_at("steam_ram", GOVERNOR_CORE_POS, 0.86)
	game._sound_at("bell", GOVERNOR_POS, 0.9)
	game._shockwave(GOVERNOR_POS + Vector3.UP * 1.5, INK_TEAL, 10.0)
	if game.get("camera_shake") is float:
		game.camera_shake = maxf(float(game.camera_shake), 0.52)

	# Spill fresh supply bins & spawn the downhill counterattack!
	_spawn_loop_supplies(game)
	if not bool(st.get("index_loop_wave", false)):
		_spawn_loop_wave(game, st)

	game._story_event(
		"index_governor_reversed",
		"THE REVERSED GOVERNOR",
		"The great drive flywheel shrieked, locked, and spun backwards. Overhead, the supply train roared west back onto the Receiving Floor while the central crossover gates slammed open into a downhill charge.",
		"GOVERNOR REVERSED  •  SUPPLY TRAIN SENT WEST · CHARGE DOWNHILL"
	)
	_banner(game, "GOVERNOR REVERSED · CHARGE THE DOWNHILL CROSSOVER!", INK_TEAL)


# =============================================================================
# Helpers & Local Visual Builders
# =============================================================================

static func _ensure_state_defaults(st: Dictionary) -> void:
	if not st.has("dead"):
		st["dead"] = []
	if not st.has("taken"):
		st["taken"] = []
	if not st.has("broken"):
		st["broken"] = []
	if not st.has("index_done"):
		st["index_done"] = false
	if not st.has("bell_free"):
		st["bell_free"] = false


static func _dwell_glide(t: float, dwell: float, glide: float) -> float:
	if t < dwell:
		return 0.0
	if t < dwell + glide:
		var s := (t - dwell) / glide
		return s * s * (3.0 - 2.0 * s)
	if t < dwell * 2.0 + glide:
		return 1.0
	var s := (t - (dwell * 2.0 + glide)) / glide
	return 1.0 - s * s * (3.0 - 2.0 * s)


static func _in_press_lane(p: Vector3) -> bool:
	return p.x >= 52.2 and p.x <= 55.8 and p.z >= 6.8 and p.z <= 10.8 and p.y >= -0.3 and p.y < 3.2


static func _player_in_district(game) -> bool:
	if not is_instance_valid(game.player):
		return false
	var p: Vector3 = game.player.global_position
	return p.x >= X_MIN and p.x <= X_MAX and p.z >= Z_MIN and p.z <= Z_MAX


static func _near(p: Vector3, target: Vector3, reach: float, max_dy: float = 1.8) -> bool:
	return Vector2(p.x - target.x, p.z - target.z).length() < reach and absf(p.y - target.y) < max_dy


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _emboss_relief(root: Node3D, m: Dictionary, idx: Dictionary, point: Vector3, normal: Vector3) -> void:
	var holder := Node3D.new()
	holder.name = "seal_relief"
	holder.position = point + normal * 0.04
	var up := Vector3.UP if absf(normal.y) < 0.92 else Vector3.FORWARD
	var right := up.cross(normal).normalized()
	var true_up := normal.cross(right).normalized()
	holder.basis = Basis(right, true_up, normal)
	root.add_child(holder)
	L.box(holder, "relief_frame", Vector3.ZERO, Vector3(1.5, 1.1, 0.06), m.brass, false)
	L.box(holder, "relief_plate", Vector3(0.0, 0.0, 0.02), Vector3(1.28, 0.86, 0.05), m.dark, false)
	var mark := Label3D.new()
	mark.text = "PRESENT"
	mark.font_size = 32
	mark.pixel_size = 0.0052
	mark.position.z = 0.06
	mark.modulate = SEAL_GOLD
	mark.outline_size = 6
	mark.shaded = false
	holder.add_child(mark)
	idx.reliefs.append(holder)
	while idx.reliefs.size() > 12:
		var old: Variant = idx.reliefs.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()


static func _build_index_roller(parent: Node3D, pos: Vector3, m: Dictionary) -> Node3D:
	var roller := Node3D.new()
	roller.name = "index_type_roller"
	roller.position = pos
	parent.add_child(roller)
	var drum := L.cylinder(roller, "roller_drum", Vector3.ZERO, 0.88, 6.2, m.iron, false, 12)
	drum.rotation.z = PI * 0.5
	L.cylinder(roller, "roller_axle", Vector3.ZERO, 0.1, 10.0, m.iron, false, 8).rotation.z = PI * 0.5
	for i in 4:
		var a := float(i) * PI * 0.5
		L.box(roller, "roller_bar_%d" % i, Vector3(0.0, cos(a) * 0.92, sin(a) * 0.92), Vector3(5.8, 0.14, 0.14), m.cinder if i % 2 == 0 else m.brass, false)
	return roller


static func _build_chute(parent: Node3D, pos: Vector3, yaw: float, m: Dictionary) -> void:
	var chute := Node3D.new()
	chute.name = "collector_chute"
	chute.position = pos
	chute.rotation.y = yaw
	parent.add_child(chute)
	L.box(chute, "chute_throat", Vector3(0.0, 2.2, 0.0), Vector3(2.4, 3.5, 1.3), m.dark, false)
	L.box(chute, "chute_rim", Vector3(0.0, 0.45, 0.65), Vector3(2.6, 0.25, 0.35), m.brass, false)
	L.box(chute, "chute_glow", Vector3(0.0, 2.2, 0.62), Vector3(1.8, 2.8, 0.1), L.furnace_mouth(Vector2(1.8, 2.8)), false)


static func _sign(parent: Node3D, pos: Vector3, yaw: float, value: String, tint: Color, m: Dictionary) -> Label3D:
	var board := L.box(parent, "enamel_plate", pos, Vector3(3.3, 0.52, 0.09), m.iron, false)
	board.rotation.y = yaw
	board.add_to_group(&"hung_plates")
	var text := Label3D.new()
	text.text = value
	text.font_size = 34
	text.pixel_size = 0.0046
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
	var rail := L.box(root, "balcony_handrail", (a + b) * 0.5 + Vector3.UP * 0.98, Vector3(0.11, 0.13, length), m.brass)
	rail.rotation.y = atan2(span.x, span.z)
	var posts := maxi(1, ceili(length / 1.8))
	for i in range(posts + 1):
		L.box(root, "balcony_baluster", a.lerp(b, float(i) / float(posts)) + Vector3.UP * 0.49, Vector3(0.1, 0.98, 0.1), m.iron, false)


static func _build_gear(parent: Node3D, center: Vector3, radius: float, horizontal: bool, m: Dictionary) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = "index_gear_wheel"
	wheel.position = center
	parent.add_child(wheel)
	var hub := L.cylinder(wheel, "gear_hub", Vector3.ZERO, radius * 0.25, 0.48, m.brass, false, 12)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.outer_radius = radius
	torus.inner_radius = radius * 0.78
	rim.mesh = torus
	rim.material_override = m.copper
	wheel.add_child(rim)
	if not horizontal:
		hub.rotation.x = PI * 0.5
		rim.rotation.x = PI * 0.5
		for i in 6:
			var a := float(i) * PI / 6.0
			L.box(wheel, "gear_spoke", Vector3.ZERO, Vector3(radius * 1.82, 0.12, 0.16), m.iron, false).rotation.z = a
		for i in 12:
			var a := float(i) * TAU / 12.0
			var cog := L.box(wheel, "gear_cog", Vector3(cos(a) * (radius + 0.1), sin(a) * (radius + 0.1), 0.0), Vector3(0.24, 0.16, 0.22), m.brass, false)
			cog.rotation.z = a
	else:
		for i in 6:
			var a := float(i) * PI / 6.0
			L.box(wheel, "gear_spoke", Vector3.ZERO, Vector3(radius * 1.82, 0.16, 0.12), m.iron, false).rotation.y = a
		for i in 12:
			var a := float(i) * TAU / 12.0
			var cog := L.box(wheel, "gear_cog", Vector3(cos(a) * (radius + 0.12), 0.0, sin(a) * (radius + 0.12)), Vector3(0.24, 0.22, 0.16), m.brass, false)
			cog.rotation.y = -a
	return wheel


static func _banner(game, text: String, color: Color) -> void:
	var narrative: Variant = game.get("narrative")
	if narrative is Object and is_instance_valid(narrative) and (narrative as Object).has_method("show_style_banner"):
		(narrative as Object).call("show_style_banner", text, color)
