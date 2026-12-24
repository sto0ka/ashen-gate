extends RefCounted

## Chapter I — Layered Traversal, Alternate Physical Path & Environmental Encounters.
##
## 1. The Guild Aqueduct Walk (Y = 3.0 m): two-way elevated bridge and catwalk
##    loop linking the Court of Seals (East Arcade Stair & North-East Crane
##    Balcony) across the plaza into the West Cistern (Shrine Overlook Spur &
##    Sluice-Keep Descent Stair onto the Sluice Causeway).
## 2. The Tide-Lock Culvert (X: 9.8..15.8, Z: 2.6..12.8): an alternate physical
##    flooded storm-culvert linking the Court of Seals directly into the East
##    Ossuary's southern nave, gated by a two-step hydraulic puzzle with multiple
##    systemic solutions (turn the terrace spillway wheel or smash the jammed
##    counterweight chock; then freeze the burst culvert spillway with Frost or
##    bleed the south alcove valve).
## 3. Interactive Environmental Combat & Stealth Encounters:
##    - Two suspended fire-braziers projecting north of the Aqueduct Bridge that
##      drop molten fire patches and crush/ignite enemies (and shatter Executioner
##      shields) when their chain shackles are severed.
##    - Watchman's Signal-Bell pull-cords in the East Ossuary (including right at
##      the Tide-Lock Culvert exit) that ring a distant brass bell to lure blind
##      Keeper Avun through the north arch.

const L = preload("res://scripts/level_builder.gd")
const Visuals = preload("res://scripts/visuals.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")
const CombatSystems = preload("res://scripts/combat_systems.gd")
const ElementalComponent = preload("res://scripts/elemental.gd")

const AMBER := Color("ffbd70")
const CISTERN_LIGHT := Color("7ce5d0")
const CRYPT_LIGHT := Color("8adbee")

const WALK_Y := 3.0
const CULVERT_CHOCK_ID := "court_culvert_chock"
const CULVERT_VALVE_BAR_ID := "court_culvert_valve_bar"
const BRAZIER_SPECS := [
	{"id": "court_brazier_shackle_w", "pos": Vector3(-3.2, 4.15, 2.2)},
	{"id": "court_brazier_shackle_e", "pos": Vector3(3.2, 4.15, 2.2)},
]
const OSSUARY_BELL_POS := Vector3(25.2, 2.6, 2.4)


static func ensure_state_defaults(st: Dictionary) -> void:
	for k: String in ["culvert_gate_open", "culvert_ossuary_open"]:
		if not st.has(k):
			st[k] = false
	var broken: Variant = st.get("broken", [])
	if broken is Array and (broken as Array).has(CULVERT_CHOCK_ID):
		st["culvert_gate_open"] = true


static func build_all(game, root: Node3D, st: Dictionary, ctx: Dictionary) -> void:
	ensure_state_defaults(st)
	var m: Dictionary = game.mats
	var holder := Node3D.new()
	holder.name = "court_layered_routes"
	root.add_child(holder)
	_build_aqueduct_walk(game, holder, m)
	_build_hanging_braziers(game, holder, st, ctx, m)
	_build_tide_lock_culvert(game, holder, st, ctx, m)
	_build_ossuary_signal_bell(game, holder, ctx, m)


# =============================================================================
# 1. Layered Traversal — The Guild Aqueduct Walk (Court <-> West Cistern)
# =============================================================================

static func _build_aqueduct_walk(game, root: Node3D, m: Dictionary) -> void:
	# East Court Stair ascending cleanly in the column-free Z = 4.0..9.8 band (rise 3.0 over run 5.2 -> 30 deg).
	L.staircase(root, "court_east_arcade_stair", Vector3(2.3, 0.0, 8.1), Vector3(7.5, WALK_Y - 0.02, 8.1), 1.5, m.timber, m.iron)
	# Support piers under the stair stringer (visual only so ground traversal stays clean).
	L.box(root, "east_stair_support", Vector3(5.8, 1.0, 8.1), Vector3(0.45, 2.0, 1.45), m.stone, false)

	# East Guild Terrace overlooking the Court & directly above the Storm-Culvert Gate (X: 7.5..9.35, Z: 4.6..9.0).
	L.slab(root, "court_east_terrace", Rect2(7.5, 4.6, 1.85, 4.4), WALK_Y, m.stone, 0.34)
	_parapet_rail(root, "east_terrace_rail_s", Vector3(8.42, WALK_Y + 0.5, 8.95), Vector3(1.85, 1.0, 0.16), m)
	L.hanging_chain_lamp(game, root, Vector3(8.35, 5.1, 6.2), 1.2, AMBER, 2.2, 8.5)

	# High Aqueduct Bridge spanning East -> West across the Court of Seals above the Sunken Fountain (Y = 3.0, bottom 2.66).
	L.slab(root, "court_aqueduct_bridge", Rect2(-10.0, 4.6, 17.5, 2.2), WALK_Y, m.stone, 0.34)
	_parapet_rail(root, "aqueduct_rail_n", Vector3(-1.3, WALK_Y + 0.5, 4.68), Vector3(17.2, 1.0, 0.16), m)
	_parapet_rail(root, "aqueduct_rail_s", Vector3(-1.3, WALK_Y + 0.5, 6.72), Vector3(17.2, 1.0, 0.16), m)
	# Visual arched underside masonry ribs & copper aqueduct pipe running along the north fascia.
	for x: float in [-5.4, 0.0, 5.4]:
		L.box(root, "aqueduct_corbel", Vector3(x, WALK_Y - 0.34, 5.7), Vector3(0.55, 0.36, 2.3), m.dark, false)
	var pipe := L.cylinder(root, "aqueduct_copper_main", Vector3(-1.3, WALK_Y - 0.24, 4.52), 0.13, 17.6, m.copper, false, 10)
	pipe.rotation.z = PI * 0.5
	for x: float in [-4.5, 0.0, 4.5]:
		L.hanging_chain_lamp(game, root, Vector3(x, WALK_Y + 2.35, 5.7), 1.4, AMBER, 2.1, 9.0)
		L.box(root, "aqueduct_lamp_arch", Vector3(x, WALK_Y + 2.5, 5.7), Vector3(0.18, 0.18, 2.4), m.iron, false)
		for side: float in [-1.0, 1.0]:
			L.box(root, "aqueduct_lamp_post", Vector3(x, WALK_Y + 1.25, 5.7 + side * 1.12), Vector3(0.14, 2.5, 0.14), m.iron, false)
	_chalk(root, "GUILD AQUEDUCT WALK  •  W: CISTERN  •  E: SPILLWAY & OVERLOOK",
		Vector3(0.0, WALK_Y + 0.52, 6.82), Vector3.ZERO, 24, Color(0.92, 0.86, 0.72, 0.82))

	# North-East Court Overlook Balcony (passes east of column (7.2, 0, 3.0) via 1.35m neck, then widens to X: 7.0..9.35, Z: -11.4..2.2).
	L.slab(root, "court_ne_balcony_neck", Rect2(7.95, 2.1, 1.4, 2.6), WALK_Y, m.timber, 0.34)
	L.slab(root, "court_ne_balcony", Rect2(7.0, -11.4, 2.35, 13.6), WALK_Y, m.timber, 0.34)
	# Railings along west edge of balcony; north tip (Z = -11.4) stays open as an intentional flank drop behind court_north_exec.
	_parapet_rail(root, "ne_balcony_rail_w", Vector3(7.08, WALK_Y + 0.5, -4.6), Vector3(0.16, 1.0, 13.4), m)
	for z: float in [-9.6, -4.2, 0.8]:
		L.box(root, "ne_balcony_bracket", Vector3(8.5, WALK_Y - 0.36, z), Vector3(1.6, 0.34, 0.28), m.iron, false)
	# Tactical ammo/resource cache on the NE overlook overlooking the Suspended Counterweight Cage!
	L.box(root, "ne_overlook_crate", Vector3(8.75, WALK_Y + 0.34, -9.2), Vector3(0.75, 0.68, 0.85), m.timber)
	game._pickup(Vector3(8.2, WALK_Y + 0.55, -8.1), "mana", "court_overlook_mana")
	_chalk(root, "COUNTERWEIGHT CAGE — SHOOT ROPE [2]", Vector3(9.26, WALK_Y + 1.45, -9.5), Vector3(0, -PI * 0.5, 0), 22, Color(0.95, 0.86, 0.66, 0.82))

	# West Cistern High Catwalk (X: -12.6..-9.8, Z: -5.2..8.9, Y = 3.0, bottom 2.66 — well above cistern_entry_steps!).
	L.slab(root, "cistern_high_catwalk", Rect2(-12.6, -5.2, 2.8, 14.1), WALK_Y, m.timber, 0.34)
	L.slab(root, "cistern_catwalk_landing_s", Rect2(-12.6, 7.6, 2.6, 1.9), WALK_Y, m.timber, 0.34)
	_parapet_rail(root, "cistern_catwalk_rail_n", Vector3(-11.2, WALK_Y + 0.5, -5.12), Vector3(2.6, 1.0, 0.16), m)
	_parapet_rail(root, "cistern_catwalk_rail_e_n", Vector3(-9.88, WALK_Y + 0.5, -0.35), Vector3(0.16, 1.0, 9.5), m)
	_parapet_rail(root, "cistern_catwalk_rail_e_s", Vector3(-9.88, WALK_Y + 0.5, 7.85), Vector3(0.16, 1.0, 2.1), m)
	_parapet_rail(root, "cistern_catwalk_rail_s", Vector3(-11.5, WALK_Y + 0.5, 9.42), Vector3(2.2, 1.0, 0.16), m)
	# West edge rail split around the Shrine Overlook Spur (Z: -2.0..0.0) and Sluice-Keep Stair (Z: 7.7..9.4).
	_parapet_rail(root, "cistern_catwalk_rail_w_n", Vector3(-12.52, WALK_Y + 0.5, -3.55), Vector3(0.16, 1.0, 3.1), m)
	_parapet_rail(root, "cistern_catwalk_rail_w_m", Vector3(-12.52, WALK_Y + 0.5, 3.8), Vector3(0.16, 1.0, 7.6), m)
	game._light(Vector3(-11.2, WALK_Y + 2.2, 1.5), CISTERN_LIGHT, 1.6, 8.5)

	# Shrine Overlook Spur projecting over the eastern edge of arbalest_altar_island (safe 3.05 m tactical drop!).
	L.slab(root, "cistern_shrine_spur", Rect2(-16.0, -2.0, 3.5, 2.0), WALK_Y, m.timber, 0.34)
	_parapet_rail(root, "shrine_spur_rail_n", Vector3(-14.25, WALK_Y + 0.5, -1.92), Vector3(3.4, 1.0, 0.16), m)
	_parapet_rail(root, "shrine_spur_rail_s", Vector3(-14.25, WALK_Y + 0.5, -0.08), Vector3(3.4, 1.0, 0.16), m)
	for side: float in [-1.0, 1.0]:
		var brace := L.box(root, "shrine_spur_brace", Vector3(-13.4, WALK_Y - 0.85, -1.0 + side * 0.85), Vector3(2.0, 0.22, 0.22), m.iron, false)
		brace.rotation.z = 0.62

	# Sluice-Keep Descent Stair descending smoothly from (-12.6, 3.0, 8.6) down onto sluice_causeway (-18.2, 0.0, 8.6)
	# (Z: 7.59..9.61 — completely clear of cistern_entry_steps Z=4.0..7.2 and court_cask_west at Z=10.4!).
	L.staircase(root, "court_cistern_catwalk_stair", Vector3(-12.6, WALK_Y - 0.02, 8.6), Vector3(-18.2, 0.0, 8.6), 1.3, m.timber, m.iron)


# =============================================================================
# 2. Interactive Combat Traps — Two Suspended Iron Fire-Braziers
# =============================================================================

static func _build_hanging_braziers(game, root: Node3D, st: Dictionary, ctx: Dictionary, m: Dictionary) -> void:
	var braziers: Array = []
	var broken: Array = st.get("broken", [])
	for spec: Dictionary in BRAZIER_SPECS:
		var bid: String = spec.id
		var pos: Vector3 = spec.pos
		var fallen := broken.has(bid)
		# Projecting iron crane-boom extending north from the High Aqueduct Bridge (Z = 4.6 -> 2.0).
		L.box(root, "brazier_boom_" + bid, Vector3(pos.x, 5.28, 3.35), Vector3(0.24, 0.24, 2.75), m.iron, false)
		var brace := L.box(root, "brazier_boom_brace_" + bid, Vector3(pos.x, 4.55, 4.1), Vector3(0.2, 0.2, 1.9), m.iron, false)
		brace.rotation.x = 0.72
		var basket := Node3D.new()
		basket.name = "hanging_brazier_" + bid
		basket.position = Vector3(pos.x, 0.18 if fallen else pos.y, pos.z)
		root.add_child(basket)
		L.cylinder(basket, "brazier_bowl", Vector3(0, 0, 0), 0.68, 0.36, m.iron, false, 10)
		L.cylinder(basket, "brazier_rim", Vector3(0, 0.2, 0), 0.74, 0.08, m.brass, false, 10)
		var coals := L.cylinder(basket, "brazier_coals", Vector3(0, 0.16, 0), 0.56, 0.14, m.cinder if not fallen else m.ash, false, 10)
		var glow: OmniLight3D = game._light(Vector3(pos.x, pos.y + 0.45, pos.z), Color("ff8c38"), 0.0 if fallen else 2.6, 8.5)
		var chain := Node3D.new()
		chain.name = "brazier_chain_" + bid
		root.add_child(chain)
		L.hanging_chain(chain, Vector3(pos.x, 5.2, pos.z), Vector3(pos.x, pos.y + 0.2, pos.z), 0.045, m.iron)
		chain.visible = not fallen
		if fallen:
			basket.rotation = Vector3(0.22, 0.4, -0.35)
			Visuals.spawn_decal(root, Vector3(pos.x, 0.0, pos.z), "scorch", 3.4)
		else:
			var shackle := RigidBody3D.new()
			shackle.name = "brazier_shackle_" + bid
			shackle.position = Vector3(pos.x, 5.1, pos.z)
			shackle.freeze = true
			shackle.collision_layer = L.LAYER_PUSHABLE | L.LAYER_TARGET
			shackle.collision_mask = L.LAYER_WORLD
			root.add_child(shackle)
			var vis := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.46, 0.48, 0.46)
			vis.mesh = box
			vis.material_override = m.brass
			shackle.add_child(vis)
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.58, 0.6, 0.58)
			cs.shape = shape
			shackle.add_child(cs)
			shackle.set_meta("breakable", true)
			shackle.set_meta("barricade", true)
			shackle.set_meta("secret", false)
			shackle.set_meta("id", bid)
			shackle.set_meta("loot", "none")
			shackle.set_meta("interact_hint", "BRAZIER CHAIN SHACKLE — SEVER [1 / 2 / 3] TO DROP FIRE")
			game.breakables.append(shackle)
		braziers.append({
			"id": bid, "pos": pos, "basket": basket, "coals": coals,
			"glow": glow, "chain": chain, "dropped": fallen,
		})
	ctx["hanging_braziers"] = braziers


# =============================================================================
# 3. Alternate Physical Path & Hydraulic Puzzle — The Tide-Lock Culvert
#    (Enclosed cavity X: 9.8..15.8, Z: 2.6..12.8 linking Court <-> East Ossuary)
# =============================================================================

static func _build_tide_lock_culvert(game, root: Node3D, st: Dictionary, ctx: Dictionary, m: Dictionary) -> void:
	# Sealed roof & south end wall (north/west/east walls are sealed by ossuary_entry_south_wall, basin_east_wall_*, ossuary_west_cutoff_*).
	L.box(root, "culvert_roof", Vector3(12.8, 5.65, 7.9), Vector3(6.8, 0.7, 11.8), m.dark)
	L.box(root, "culvert_south_wall", Vector3(12.8, 2.5, 13.0), Vector3(6.8, 7.4, 0.9), m.dark)
	# Floor slabs: west dry inspection walkway (Y = 0.0) and east flooded spillway bed (Y = -0.7).
	L.slab(root, "culvert_floor_w", Rect2(9.4, 2.5, 2.9, 10.3), 0.0, m.floor)
	L.slab(root, "culvert_floor_e", Rect2(12.2, 2.5, 4.1, 10.3), -0.7, m.stone)
	# Smooth steps down from the dry inspection landing to the flooded spillway bed. The foot stays
	# well short of the east wall, or the rail ends leave no room to walk round to the channel.
	L.staircase(root, "culvert_steps", Vector3(12.2, 0.0, 5.4), Vector3(13.6, -0.7, 5.4), 2.0, m.stone, m.iron)
	# Low weir dividing the dry south-west valve alcove from the flooded east channel.
	L.box(root, "culvert_weir_curb", Vector3(12.25, 0.15, 9.7), Vector3(0.36, 1.7, 6.2), m.stone)
	for z: float in [4.2, 7.8, 11.2]:
		L.vaulted_rib(root, Vector3(12.8, 3.05, z), 5.2, 2.4, m.stone, m.brass)
	L.hanging_chain_lamp(game, root, Vector3(11.1, 3.65, 6.2), 1.65, AMBER, 2.0, 7.8)
	game._light(Vector3(14.0, 1.9, 8.2), CISTERN_LIGHT, 1.9, 7.5)
	game._light(Vector3(11.1, 1.8, 11.2), AMBER, 1.4, 5.5)

	# --- Step 1: Court-side Storm-Culvert Gate (X = 9.8, Z = 5.4) + Terrace Wheel & Jammed Counterweight ---
	var gate_open := bool(st.get("culvert_gate_open", false))
	var cgate := L.box(root, "court_culvert_gate", Vector3(9.8, 3.95 if gate_open else 1.28, 5.4), Vector3(0.32, 2.56, 2.18), m.iron, true) as StaticBody3D
	(cgate.get_child(0) as MeshInstance3D).visible = false
	for i in 6:
		L.box(cgate, "culvert_bar", Vector3(0, 0, -0.92 + 0.368 * i), Vector3(0.14, 2.54, 0.12), m.iron, false)
	for y: float in [-0.95, 0.0, 0.95]:
		L.box(cgate, "culvert_brace", Vector3(0, y, 0), Vector3(0.22, 0.14, 2.16), m.brass, false)
	cgate.set_meta("interact_hint", "STORM-CULVERT GATE — OPEN" if gate_open else "STORM-CULVERT GATE — OPERATED FROM THE EAST TERRACE ABOVE")
	if gate_open:
		cgate.collision_layer = 0
	ctx["culvert_gate"] = cgate
	ctx["culvert_gate_opened"] = gate_open
	# Visual stone frame & chains running straight UP to the East Guild Terrace above!
	L.box(root, "culvert_court_header", Vector3(9.26, 2.66, 5.4), Vector3(0.16, 0.24, 2.45), m.stone, false)
	for z: float in [4.55, 6.25]:
		L.hanging_chain(root, Vector3(9.2, 4.4, z), Vector3(9.2, 2.6, z), 0.045, m.iron)
	_chalk(root, "STORM CULVERT — EAST OSSUARY", Vector3(9.24, 2.35, 7.25), Vector3(0, -PI * 0.5, 0), 22, Color(0.86, 0.92, 0.88, 0.82))

	# Terrace Spillway Wheel-Valve at (8.6, 3.0, 5.4) — turns via [E] to open the Storm-Culvert Gate!
	var wheel_stand := Node3D.new()
	wheel_stand.name = "culvert_terrace_valve"
	wheel_stand.position = Vector3(8.75, WALK_Y, 5.4)
	root.add_child(wheel_stand)
	L.box(wheel_stand, "valve_pedestal", Vector3(0, 0.5, 0), Vector3(0.42, 1.0, 0.42), m.dark)
	var wheel_node := L.cylinder(wheel_stand, "valve_wheel", Vector3(-0.26, 0.82, 0), 0.36, 0.08, m.brass, false, 12)
	wheel_node.rotation.z = PI * 0.5
	L.box(wheel_node, "valve_spoke_a", Vector3(0, 0, 0), Vector3(0.68, 0.1, 0.08), m.iron, false)
	L.box(wheel_node, "valve_spoke_b", Vector3(0, 0, 0), Vector3(0.08, 0.1, 0.68), m.iron, false)
	ctx["culvert_terrace_wheel"] = wheel_node
	game._inscription(Vector3(8.55, WALK_Y, 5.4), "SPILLWAY SLUICE WHEEL",
		"Counterweighted iron ratchet for Line II Storm Culvert. Releases the flooded east serviceway under the Court wall.")
	var terrace_entry: Dictionary = game.inscriptions.back()
	for c: Node in (terrace_entry.node as Node3D).get_children():
		if c is Node3D:
			(c as Node3D).visible = false
	terrace_entry["interact_hint"] = "[ E ] SPILLWAY WHEEL (CULVERT OPEN)" if gate_open else "[ E ] TURN SPILLWAY WHEEL — RAISE CULVERT GATE"
	terrace_entry["on_read"] = func() -> void:
		if not bool(st.get("culvert_gate_open", false)):
			st["culvert_gate_open"] = true
			_sync_culvert_gate(game, st, game.level_root.get_meta("court_ctx"), true)
	ctx["culvert_terrace_entry"] = terrace_entry

	# Alternate physical release on the same terrace: jammed counterweight chock (smash [1/2/3] to drop the weight!).
	L.box(root, "culvert_counterweight", Vector3(8.95, 3.65 if gate_open else 4.55, 6.45), Vector3(0.52, 0.68, 0.52), m.iron, false)
	if not gate_open:
		var before_b: int = game.breakables.size()
		L.add_rotten_barricade(game, Vector3(8.95, 3.92, 6.45), CULVERT_CHOCK_ID, Vector3(0.56, 0.42, 0.56), false)
		if game.breakables.size() > before_b:
			var chock: RigidBody3D = game.breakables.back()
			chock.set_meta("loot", "none")
			chock.set_meta("interact_hint", "JAMMED COUNTERWEIGHT CHOCK — SMASH [1/2/3] TO OPEN CULVERT")

	# --- Step 2: Inside the Culvert — Burst Spillway Pipe (Frost [RMB]) OR South Bleed Valve ([E]) ---
	var oss_open := bool(st.get("culvert_ossuary_open", false))
	# Burst copper pipe & rushing spillway water channel (appended AFTER East Seal-Plate so water_channels[0] is unchanged!).
	var burst_pipe := L.cylinder(root, "culvert_burst_pipe", Vector3(14.0, 0.55, 2.85), 0.22, 0.9, m.copper, false, 10)
	burst_pipe.rotation.x = PI * 0.5
	var ch_pos := Vector3(14.0, -0.7, 8.0)
	var ch_node := L.box(root, "culvert_seepage_channel", ch_pos + Vector3(0, 0.08, 0), Vector3(2.4, 0.14, 5.4), m.water, true, L.LAYER_TARGET)
	ch_node.set_meta("interact_hint", "PRESSURIZED CULVERT SPILLWAY — FREEZE WITH FROST [RMB] TO UNLATCH GRATE")
	var spray := L.add_steam_jet(root, Vector3(14.0, 0.5, 3.35), Vector3(0, -0.15, 1.0), Color(0.68, 0.92, 1.0, 0.34))
	spray.amount = 24
	spray.emitting = not oss_open
	ctx["culvert_spray"] = spray
	var ch_dict := {
		"node": ch_node, "pos": ch_pos, "size": Vector3(2.4, 1.4, 5.4),
		"push_dir": Vector3.BACK, "frozen_timer": 0.0,
	}
	game.water_channels.append(ch_dict)
	ctx["culvert_channel"] = ch_dict

	# East Ossuary-side hydraulic sluice grate at (15.8, 0.65, 8.5) — opens permanently when pressure is frozen OR bled!
	var ograte := L.box(root, "culvert_ossuary_grate", Vector3(15.8, 3.35 if oss_open else 0.65, 8.5), Vector3(0.32, 2.68, 2.2), m.iron, true) as StaticBody3D
	(ograte.get_child(0) as MeshInstance3D).visible = false
	for i in 6:
		L.box(ograte, "ograte_bar", Vector3(0, 0, -0.92 + 0.368 * i), Vector3(0.14, 2.65, 0.12), m.iron, false)
	for y: float in [-0.9, 0.0, 0.9]:
		L.box(ograte, "ograte_brace", Vector3(0, y, 0), Vector3(0.2, 0.14, 2.18), m.brass, false)
	ograte.set_meta("interact_hint", "OSSUARY CULVERT GRATE — OPEN" if oss_open else "HYDRAULIC SLUICE GRATE — FREEZE SPILLWAY [RMB] OR BLEED SOUTH VALVE")
	if oss_open:
		ograte.collision_layer = 0
	ctx["culvert_ossuary_grate"] = ograte
	ctx["culvert_ossuary_opened"] = oss_open

	# South-West dry alcove manual bleed valve behind a smashable plank barrier + Guild Supply Cache.
	L.add_rotten_barricade(game, Vector3(11.15, 1.15, 9.65), CULVERT_VALVE_BAR_ID, Vector3(1.85, 2.3, 0.42), false)
	var bstand := Node3D.new()
	bstand.name = "culvert_bleed_valve"
	bstand.position = Vector3(10.55, 0.0, 11.45)
	root.add_child(bstand)
	L.box(bstand, "bleed_base", Vector3(0, 0.48, 0), Vector3(0.4, 0.96, 0.4), m.dark)
	var bwheel := L.cylinder(bstand, "bleed_wheel", Vector3(0.24, 0.78, 0), 0.34, 0.08, m.copper, false, 12)
	bwheel.rotation.z = PI * 0.5
	ctx["culvert_bleed_wheel"] = bwheel
	game._inscription(Vector3(11.1, 0.0, 11.45), "CULVERT BLEED VALVE",
		"Manual pressure release for Line II. Stops the eastern spillway surge and unlatches the Ossuary flank grate.")
	var bleed_entry: Dictionary = game.inscriptions.back()
	for c: Node in (bleed_entry.node as Node3D).get_children():
		if c is Node3D:
			(c as Node3D).visible = false
	bleed_entry["interact_hint"] = "[ E ] BLEED VALVE (PRESSURE BLED)" if oss_open else "[ E ] TURN BLEED VALVE — UNLATCH OSSUARY GRATE"
	bleed_entry["on_read"] = func() -> void:
		if not bool(st.get("culvert_ossuary_open", false)):
			st["culvert_ossuary_open"] = true
			_sync_culvert_ossuary(game, st, game.level_root.get_meta("court_ctx"), true)
	ctx["culvert_bleed_entry"] = bleed_entry
	_chalk(root, "LINE II STORM CULVERT\nFREEZE SPILLWAY [RMB] OR BLEED SOUTH VALVE",
		Vector3(10.34, 1.9, 6.8), Vector3(0, PI * 0.5, 0), 22, Color(0.86, 0.92, 0.88, 0.82))
	game._pickup(Vector3(10.9, 0.52, 12.1), "flask", "court_culvert_flask")
	game._pickup(Vector3(11.65, 0.52, 12.1), "mana", "court_culvert_mana")


# =============================================================================
# 4. East Ossuary — Interactive Watchman's Signal-Bell Acoustic Decoy (STALKER)
# =============================================================================

static func _build_ossuary_signal_bell(game, root: Node3D, ctx: Dictionary, m: Dictionary) -> void:
	# Suspended brass signal-bell in the central-south Ossuary (25.2, 2.6, 2.4) — audible across Avun's patrol!
	var bell_pivot := Node3D.new()
	bell_pivot.name = "ossuary_signal_bell_pivot"
	bell_pivot.position = OSSUARY_BELL_POS + Vector3(0, 0.9, 0)
	root.add_child(bell_pivot)
	L.hanging_chain(root, Vector3(OSSUARY_BELL_POS.x, 5.75, OSSUARY_BELL_POS.z), OSSUARY_BELL_POS + Vector3(0, 0.9, 0), 0.04, m.iron)
	L.cone(bell_pivot, "signal_bell_body", Vector3(0, -0.9, 0), 0.42, 0.14, 0.62, m.brass, 12)
	L.cylinder(bell_pivot, "signal_bell_clapper", Vector3(0, -1.25, 0), 0.08, 0.24, m.iron, false, 8)
	game._light(OSSUARY_BELL_POS + Vector3(0, -0.2, 0), AMBER, 1.0, 4.5)
	ctx["ossuary_signal_bell"] = bell_pivot

	# Two brass pull-cords: one right beside the Tide-Lock Culvert's Ossuary exit, one beside the main Ossuary descent.
	var cords: Array = [
		[Vector3(16.45, -0.7, 7.0), PI * 0.5, "CULVERT WATCH-BELL CORD"],
		[Vector3(17.9, 0.0, -3.7), 0.0, "OSSUARY WATCH-BELL CORD"],
	]
	for spec: Array in cords:
		var pos: Vector3 = spec[0]
		var yaw: float = spec[1]
		var title: String = spec[2]
		var cord := Node3D.new()
		cord.name = "watch_bell_cord_" + title.left(8).validate_node_name()
		cord.position = pos
		cord.rotation.y = yaw
		root.add_child(cord)
		L.cylinder(cord, "cord_rope", Vector3(0, 1.9, 0), 0.025, 3.6, m.clay, false, 6)
		L.cylinder(cord, "cord_handle", Vector3(0, 1.15, 0), 0.08, 0.22, m.brass, false, 8)
		L.box(cord, "cord_bracket", Vector3(0, 3.7, 0), Vector3(0.24, 0.18, 0.24), m.iron, false)
		game._inscription(pos, title,
			"A watchman's brass lure-cord wired to the central Ossuary signal-bell. Its ring carries through the northern arch.")
		var entry: Dictionary = game.inscriptions.back()
		for c: Node in (entry.node as Node3D).get_children():
			if c is Node3D:
				(c as Node3D).visible = false
		entry["interact_hint"] = "[ E ] PULL WATCH-BELL CORD — RING DECOY BELL"
		entry["on_read"] = func() -> void: _ring_ossuary_bell(game, ctx)


static func _ring_ossuary_bell(game, ctx: Dictionary) -> void:
	game._sound_at("bell", OSSUARY_BELL_POS, 1.32)
	PhysicsSandbox.emit_noise(game.noise_events, OSSUARY_BELL_POS, 26.0, 3.2)
	if game.has_method("_message"):
		game._message("SIGNAL-BELL RINGS IN THE CENTRAL OSSUARY — KEEPER AVUN LISTENS", 2.8)
	var pivot: Variant = ctx.get("ossuary_signal_bell")
	if pivot is Node3D and is_instance_valid(pivot) and (pivot as Node3D).is_inside_tree():
		var p := pivot as Node3D
		var tw := p.create_tween()
		tw.tween_property(p, "rotation:z", 0.42, 0.18).set_trans(Tween.TRANS_SINE)
		tw.tween_property(p, "rotation:z", -0.34, 0.28).set_trans(Tween.TRANS_SINE)
		tw.tween_property(p, "rotation:z", 0.16, 0.24).set_trans(Tween.TRANS_SINE)
		tw.tween_property(p, "rotation:z", 0.0, 0.22).set_trans(Tween.TRANS_SINE)


# =============================================================================
# Live Per-Frame Step (Called from ChapterCourt._tick)
# =============================================================================

static func step(game, st: Dictionary, ctx: Dictionary, _delta: float) -> void:
	ensure_state_defaults(st)
	var broken: Array = st.get("broken", [])

	# 1. Check jammed counterweight chock -> opens Storm-Culvert Gate.
	if not bool(st.get("culvert_gate_open", false)) and broken.has(CULVERT_CHOCK_ID):
		st["culvert_gate_open"] = true
	_sync_culvert_gate(game, st, ctx, true)

	# 2. Check Frost on culvert_seepage_channel -> relieves pressure and opens Ossuary Culvert Grate.
	var ch: Variant = ctx.get("culvert_channel")
	if not bool(st.get("culvert_ossuary_open", false)) and ch is Dictionary and float((ch as Dictionary).get("frozen_timer", 0.0)) > 0.0:
		st["culvert_ossuary_open"] = true
	_sync_culvert_ossuary(game, st, ctx, true)

	# 3. Check severed brazier chain shackles -> drop molten fire onto enemies below!
	var braziers: Variant = ctx.get("hanging_braziers")
	if braziers is Array:
		for item: Variant in braziers:
			if not item is Dictionary:
				continue
			var b := item as Dictionary
			if bool(b.get("dropped", false)):
				continue
			if broken.has(str(b.id)):
				b["dropped"] = true
				_trigger_brazier_drop(game, ctx, b)


static func _sync_culvert_gate(game, st: Dictionary, ctx: Dictionary, animate: bool) -> void:
	var opened := bool(st.get("culvert_gate_open", false))
	var entry: Variant = ctx.get("culvert_terrace_entry")
	if entry is Dictionary:
		(entry as Dictionary)["interact_hint"] = "[ E ] SPILLWAY WHEEL (CULVERT OPEN)" if opened else "[ E ] TURN SPILLWAY WHEEL — RAISE CULVERT GATE"
	if not opened or bool(ctx.get("culvert_gate_opened", false)):
		return
	ctx["culvert_gate_opened"] = true
	var gate: Variant = ctx.get("culvert_gate")
	if gate is StaticBody3D and is_instance_valid(gate):
		var g := gate as StaticBody3D
		g.collision_layer = 0
		g.set_meta("interact_hint", "STORM-CULVERT GATE — OPEN")
		if animate and g.is_inside_tree():
			g.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(g, "position:y", 3.95, 0.85).set_trans(Tween.TRANS_SINE)
			game._sound_at("gear_grind", g.global_position, 0.85)
			if game.has_method("_message"):
				game._message("STORM-CULVERT GATE RAISED — FLOODED EAST ROUTE OPEN", 2.8)
		else:
			g.position.y = 3.95
	var wheel: Variant = ctx.get("culvert_terrace_wheel")
	if wheel is Node3D and is_instance_valid(wheel) and animate and (wheel as Node3D).is_inside_tree():
		(wheel as Node3D).create_tween().tween_property(wheel, "rotation:x", TAU, 0.75).set_trans(Tween.TRANS_SINE)


static func _sync_culvert_ossuary(game, st: Dictionary, ctx: Dictionary, animate: bool) -> void:
	var opened := bool(st.get("culvert_ossuary_open", false))
	var entry: Variant = ctx.get("culvert_bleed_entry")
	if entry is Dictionary:
		(entry as Dictionary)["interact_hint"] = "[ E ] BLEED VALVE (PRESSURE BLED)" if opened else "[ E ] TURN BLEED VALVE — UNLATCH OSSUARY GRATE"
	var spray: Variant = ctx.get("culvert_spray")
	if spray is GPUParticles3D and is_instance_valid(spray):
		(spray as GPUParticles3D).emitting = not opened
	if not opened or bool(ctx.get("culvert_ossuary_opened", false)):
		return
	ctx["culvert_ossuary_opened"] = true
	var gate: Variant = ctx.get("culvert_ossuary_grate")
	if gate is StaticBody3D and is_instance_valid(gate):
		var g := gate as StaticBody3D
		g.collision_layer = 0
		g.set_meta("interact_hint", "OSSUARY CULVERT GRATE — OPEN")
		if animate and g.is_inside_tree():
			g.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(g, "position:y", 3.35, 0.85).set_trans(Tween.TRANS_SINE)
			game._sound_at("gear_grind", g.global_position, 0.9)
			if game.has_method("_message"):
				game._message("CULVERT PRESSURE RELEASED — EAST OSSUARY FLANK OPEN!", 2.8)
		else:
			g.position.y = 3.35
	var wheel: Variant = ctx.get("culvert_bleed_wheel")
	if wheel is Node3D and is_instance_valid(wheel) and animate and (wheel as Node3D).is_inside_tree():
		(wheel as Node3D).create_tween().tween_property(wheel, "rotation:x", TAU, 0.7).set_trans(Tween.TRANS_SINE)


static func _trigger_brazier_drop(game, ctx: Dictionary, b: Dictionary) -> void:
	var chain: Variant = b.get("chain")
	if chain is Node3D and is_instance_valid(chain):
		(chain as Node3D).visible = false
	var pos: Vector3 = b.pos
	var impact := Vector3(pos.x, 0.15, pos.z)
	var basket: Variant = b.get("basket")
	var glow: Variant = b.get("glow")
	var coals: Variant = b.get("coals")
	var on_impact := func() -> void:
		if coals is MeshInstance3D and is_instance_valid(coals):
			(coals as MeshInstance3D).material_override = game.mats.ash
		if glow is OmniLight3D and is_instance_valid(glow):
			(glow as OmniLight3D).light_energy = 0.0
		game._sound_at("maul", impact, 0.88)
		PhysicsSandbox.emit_noise(game.noise_events, impact, 28.0, 3.0)
		game.camera_shake = maxf(float(game.camera_shake), 0.3)
		if game.has_method("_shockwave"):
			game._shockwave(impact, Color("ff6c22"), 4.6)
		if game.has_method("_cinder_aoe_burst"):
			game._cinder_aoe_burst(impact)
		var root: Variant = ctx.get("root")
		if root is Node3D and is_instance_valid(root):
			Visuals.spawn_decal(root as Node3D, Vector3(pos.x, 0.0, pos.z), "scorch", 3.4)
		for entry: Variant in game.enemies.duplicate():
			if not entry is CharacterBody3D or not is_instance_valid(entry):
				continue
			var e := entry as CharacterBody3D
			if Vector2(e.global_position.x - pos.x, e.global_position.z - pos.z).length() < 4.2:
				var elem: Variant = e.get_meta("elemental", null)
				if elem is ElementalComponent:
					(elem as ElementalComponent).apply_burn(5.0)
				CombatSystems.damage_executioner_shield(game, e, CombatSystems.SHIELD_HP)
				game._damage_enemy(e, 140)
				if game.narrative != null and game.narrative.has_method("show_style_banner"):
					game.narrative.show_style_banner("BRAZIER CRUSH!", Color("ff8c42"))
	if basket is Node3D and is_instance_valid(basket) and (basket as Node3D).is_inside_tree():
		var node := basket as Node3D
		var tw := node.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tw.tween_property(node, "position:y", 0.18, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(node, "rotation", Vector3(0.22, 0.4, -0.35), 0.22)
		tw.tween_callback(on_impact)
	else:
		on_impact.call()


# =============================================================================
# Helpers
# =============================================================================

static func _parapet_rail(root: Node3D, node_name: String, pos: Vector3, size: Vector3, m: Dictionary) -> void:
	L.box(root, node_name, pos, size, m.stone, true)
	L.box(root, node_name + "_cap", pos + Vector3(0, size.y * 0.5 + 0.04, 0), Vector3(size.x + 0.06, 0.08, size.z + 0.06), m.iron, false)


static func _chalk(parent: Node3D, text: String, pos: Vector3, rot: Vector3, font_size: int = 36, color: Color = Color(0.9, 0.88, 0.8, 0.85)) -> Label3D:
	var label := Label3D.new()
	label.name = "chalk_" + text.left(12).validate_node_name()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.006
	label.modulate = color
	label.outline_size = 0
	label.double_sided = true
	label.shaded = true
	label.position = pos
	label.rotation = rot
	parent.add_child(label)
	return label
