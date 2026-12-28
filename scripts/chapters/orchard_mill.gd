extends RefCounted

## CHAPTER V — THE ORCHARD OF VOICES (EAST DISTRICT: THE VOICE-MILL)
## A colossal timber-and-brass windmill harvesting voices from captive orchard trees
## (x = 18..62, z = -16..16, y = 0). West entrance at x = 18, z = -3..3 connects flush
## to the central Orchard hub bridge.
##
## Three systemic physical solutions halt the Voice-Mill and open the East Voice-Silo:
##   1. Counterweight Brake ("ballast"): move both Heavy Millstone Ballast Blocks onto
##      the North & South Brake Pans (via Grasp [G], pushing, or Repulse — or 1 block
##      + player weight) to brake the flywheel cleanly (+bonus flask & mana at the sluice).
##   2. Governor Overload ("shatter"): ascend the North & South Galleries (stairs or
##      moving Counterweight Traverse Shuttle) and destroy both crimson Governor Pins
##      (via Repulse, melee weapons, bolts, or Explosive Casks) to snap the main axle,
##      shatter the Acoustic Sluice Gate, and crush any guard in the Mill-Throat.
##
##   3. Answer: catch the Chorus with the Fork on the first coil. Release it in calm on the second.
##
## Beyond the sluice lie a Voice-Silo ambush, Name-Vessel racks, speaking tubes,
## supplies/font, the captive Heart-Tree payoff (st.mill_done = true), and a barred
## South Cloister Shortcut returning to the West Bridge sheltered from Chorus gales.

const L = preload("res://scripts/level_builder.gd")
const Dressing = preload("res://scripts/chapters/orchard_dressing.gd")
const Resonator = preload("res://scripts/chapters/orchard_resonator.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")

const META_KEY := "orchard_mill"

# Footprint & landmarks
const X_MIN := 18.0
const X_MAX := 62.0
const Z_MIN := -16.0
const Z_MAX := 16.0
const SLUICE_X := 51.0
const GALLERY_Y := 3.4

const ENTRY_GUIDE := Vector3(19.5, 0.5, 0.0)
const LEDGER_POS := Vector3(22.4, 0.0, -4.4)
const RECALL_POS := Vector3(22.4, 0.0, 4.4)
const PAN_N := Vector3(33.2, 0.0, -5.6)
const PAN_S := Vector3(33.2, 0.0, 5.6)
const BALLAST_N_START := Vector3(25.8, 0.58, -6.2)
const BALLAST_S_START := Vector3(25.8, 0.58, 6.2)
const PIN_N_POS := Vector3(44.2, 4.45, -6.45)
const PIN_S_POS := Vector3(44.2, 4.45, 6.45)
const PIN_N_ID := "orchard_mill_pin_n"
const PIN_S_ID := "orchard_mill_pin_s"
const SHUTTLE_X := 38.6
const SHUTTLE_Z_MIN := -5.6
const SHUTTLE_Z_MAX := 5.6
const SAIL_HUB_POS := Vector3(41.8, 12.2, 0.0)
const PAYOFF_POS := Vector3(56.6, 0.0, 0.0)
const HEART_TREE_POS := Vector3(58.8, 0.0, 0.0)
const SHORTCUT_GATE_POS := Vector3(51.0, 0.0, 13.3)
const SHORTCUT_LEVER_POS := Vector3(52.4, 0.0, 11.2)

const HALT_IMPACT_T := 0.42
const HALT_DUR := 1.35

# Palette
const AMBER := Color("ffbe72")
const TEAL := Color("63e4dc")
const CRIMSON := Color("ff6e54")
const WIND_CALM := Color("7ec9b8")
const WIND_WARN := Color("e6a256")
const WIND_CHORUS := Color("b878f5")
const BLOSSOM_FREED := Color("74f0dc")


# =============================================================================
# Public Contract
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not st.has("mill_done"):
		st["mill_done"] = false
	if not st.has("mill_method"):
		st["mill_method"] = ""
	var broken: Array = st.get("broken", [])
	var both_pins: bool = broken.has(PIN_N_ID) and broken.has(PIN_S_ID)
	var done: bool = bool(st.get("mill_done", false))
	var halted: bool = bool(st.get("mill_halted", false)) or done or both_pins
	if halted and not bool(st.get("mill_halted", false)):
		st["mill_halted"] = true
	if halted and str(st.get("mill_method", "")).is_empty() and both_pins:
		st["mill_method"] = "shatter"
	var shortcut_open: bool = bool(st.get("mill_shortcut", false))
	var m: Dictionary = game.mats

	var mill: Dictionary = {
		"time": 0.0,
		"shuttle_t": 0.0,
		"last_phase": "calm",
		"entered": false,
		"chorus_tick": 0.0,
		"enemy_chorus_tick": 0.0,
		"balance_t": 0.0,
		"pan_down": [false, false],
		"n_broken": broken.has(PIN_N_ID),
		"s_broken": broken.has(PIN_S_ID),
		"halting": false,
		"halt_t": 0.0,
		"impacted": halted,
		"sail_speed": 0.0 if halted else 0.72,
		"gate_opening": false,
		"gate_t": 1.0 if shortcut_open else 0.0,
		"crates": [],
		"pan_plates": [],
		"pan_labels": [],
		"pan_conduits": [],
		"flank_gears": [],
		"bellows_arms": [],
		"pin_struts": [],
		"pins": [],
		"wind_lights": [],
		"wind_jets": [],
		"banners": [],
		"blossom_meshes": [],
		"blossom_lights": [],
		"speaking_tubes": [],
	}
	root.set_meta(META_KEY, mill)

	_build_shell_and_cloister(game, root, m, mill)
	_build_voice_trees(game, root, m, mill, done)
	_build_galleries_and_shuttle(game, root, m, mill)
	_build_sluice_wall(root, m, mill, halted, shortcut_open)
	_build_windmill(game, root, m, mill, halted, str(st.get("mill_method", "")))
	_build_puzzle_rig(game, root, m, mill, halted)
	_build_silo_and_payoff(game, root, st, m, mill, halted, done, shortcut_open)
	_build_encounter(game, st, halted)

	if halted:
		_apply_halted_state(mill, m, str(st.get("mill_method", "ballast")))
	if done:
		_apply_freed_state(mill, m)
	Resonator.build(game, st, mill)


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return
	if not game.level_root.has_meta(META_KEY):
		return
	if int(game.hp) <= 0:
		return
	if _ui_paused(game):
		return

	var mill: Dictionary = game.level_root.get_meta(META_KEY)
	var dt := clampf(delta, 0.0, 0.1)
	mill.time = float(mill.time) + dt
	var t: float = float(mill.time)

	_check_entry_beat(game, mill)
	_step_shuttle(mill, dt)
	_step_wind_and_machinery(game, st, mill, dt, t, phase)
	_step_shortcut_gate(mill, dt)
	Resonator.step(game, st, mill, dt)

	var halted: bool = bool(st.get("mill_halted", false)) or bool(st.get("mill_done", false))
	if not halted:
		_step_puzzle(game, st, mill, dt)
	elif bool(mill.halting):
		_step_halt(game, st, mill, dt)


static func interact(game, use := false) -> String:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return ""
	if not game.level_root.has_meta(META_KEY) or not is_instance_valid(game.player):
		return ""
	var p: Vector3 = game.player.global_position
	if p.x < X_MIN - 1.0 or p.x > X_MAX + 0.5 or p.z < Z_MIN - 0.5 or p.z > Z_MAX + 0.5:
		return ""

	var st: Dictionary = game._state()
	var mill: Dictionary = game.level_root.get_meta(META_KEY)
	var halted: bool = bool(st.get("mill_halted", false)) or bool(st.get("mill_done", false))
	var done: bool = bool(st.get("mill_done", false))
	var shortcut_open: bool = bool(st.get("mill_shortcut", false))

	# 1. Heart-Tree & Tuning Loom Payoff (East Voice-Silo)
	if p.distance_to(PAYOFF_POS) < 2.9:
		if not done:
			if use:
				_complete_mill(game, st, mill)
			return "[ E ] FREE THE HEART-TREE  •  RELEASE VOICES"
		if use:
			game._sound_at("vo_chime_echo", PAYOFF_POS, 1.05)
			game._message("THE ORCHARD BOUGHS ANSWER CLEAR  •  SOUTH CLOISTER LEADS WEST", 3.2)
		return "[ E ] LISTEN TO THE HEART-TREE"

	# 2. South Cloister Shortcut Gate / Lever
	if not shortcut_open:
		if p.x >= SLUICE_X and p.distance_to(SHORTCUT_LEVER_POS) < 2.6:
			if use:
				_open_shortcut(game, st, mill)
			return "[ E ] UNBAR SOUTH CLOISTER SHORTCUT"
		if p.x < SLUICE_X and p.distance_to(SHORTCUT_GATE_POS) < 2.6:
			if use:
				game._sound_at("lever", SHORTCUT_GATE_POS, 0.65)
				game._message("BARRED FROM THE EAST VOICE-SILO SIDE", 2.2)
			return "SOUTH CLOISTER SHORTCUT  •  BARRED FROM VOICE-SILO"

	# 3. Ballast Recall Lever (West Forecourt, active before halt)
	if not halted and p.distance_to(RECALL_POS) < 2.4:
		if use:
			_recall_ballast(game, mill)
		return "[ E ] RECALL MILLSTONE BALLAST BLOCKS"

	# 4. Miller's Harvest Ledger (West Forecourt)
	if p.distance_to(LEDGER_POS) < 2.5:
		if use:
			var writing := (
				"VOICE-MILL LEDGER — ORDERS OF THE SILO: "
				+ "Two ways to stop the sails and open the Voice-Silo sluice. "
				+ "Load both Millstone Ballast Blocks onto the North and South Brake Pans [G] to clamp the flywheel cleanly, "
				+ "or climb the galleries and shatter both red Governor Pins with Repulse or weapons to snap the main axle. "
				+ "A tuning fork can also catch a voice on coil I during the Chorus. Send it back through II in the quiet. "
				+ "When the Chorus wind rises, take shelter behind the windbreaks, galleries, or South Cloister."
			)
			game._story_event("orchard_mill_ledger", "THE VOICE-MILL LEDGER", writing)
			game._message("VOICE-MILL LEDGER\nWeight the pans, break the pins or tune the coils. See [J].", 5.0)
			game._sound_at("key_turn", LEDGER_POS, 1.0)
		return "[ E ] READ VOICE-MILL LEDGER"

	# 5. Sealed Acoustic Sluice Hint
	if not halted and p.x < SLUICE_X and p.distance_to(Vector3(SLUICE_X, 0.0, 0.0)) < 3.6:
		return "SEALED ACOUSTIC SLUICE  •  WEIGHT BRAKE PANS [G] OR BREAK GOVERNOR PINS"

	# 6. Optional Voice-Resonator: draw the trapped voice through a speaking tube.
	var lure_prompt: String = Resonator.interact(game, st, mill, use)
	if lure_prompt != "":
		return lure_prompt

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("mill_done", false)):
		return {"text": "VOICE-MILL SILENCED · RETURN WEST", "target": ENTRY_GUIDE}
	if bool(st.get("mill_halted", false)):
		return {"text": "ENTER SILO · FREE THE HEART-TREE", "target": PAYOFF_POS}
	var broken: Array = st.get("broken", [])
	var n_cut := broken.has(PIN_N_ID)
	var s_cut := broken.has(PIN_S_ID)
	if n_cut and not s_cut:
		return {"text": "BREAK THE SOUTH GOVERNOR PIN", "target": PIN_S_POS}
	if s_cut and not n_cut:
		return {"text": "BREAK THE NORTH GOVERNOR PIN", "target": PIN_N_POS}
	return {"text": "WEIGH THE PANS  •  OR BREAK THE PINS", "target": PAN_N + Vector3.UP * 0.5}


# =============================================================================
# Architecture: Floor, Perimeter, Windbreaks & Sheltered South Cloister
# =============================================================================

static func _build_shell_and_cloister(game, root: Node3D, m: Dictionary, mill: Dictionary) -> void:
	# Main walkable terrace floor covering x = 18..62, z = -16..16, top at y = 0.
	L.slab(root, "mill_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, Z_MAX - Z_MIN), 0.0, m.floor, 0.9)

	# Central Wind-Race resonance grates & brass intake guide rails.
	for gx: float in [29.0, 35.0, 41.0, 47.0]:
		L.iron_grate_floor(root, Vector3(gx, 0.0, 0.0), Vector2(4.2, 4.4), m.iron)
	for side: float in [-1.0, 1.0]:
		L.box(root, "wind_race_rail", Vector3(38.0, 0.035, side * 3.25), Vector3(24.0, 0.07, 0.16), m.brass, false)

	# Perimeter orchard walls (open sky above so the colossal windmill sails tower free!).
	L.box(root, "mill_wall_north", Vector3(40.0, 4.25, Z_MIN), Vector3(44.0, 8.5, 1.0), m.stone)
	L.box(root, "mill_wall_south", Vector3(40.0, 4.25, Z_MAX), Vector3(44.0, 8.5, 1.0), m.stone)
	L.box(root, "mill_wall_east", Vector3(X_MAX, 4.75, 0.0), Vector3(1.0, 9.5, 33.0), m.basalt)
	L.box(root, "wall_cap_north", Vector3(40.0, 8.6, Z_MIN), Vector3(44.2, 0.22, 1.18), m.brass, false)
	L.box(root, "wall_cap_south", Vector3(40.0, 8.6, Z_MAX), Vector3(44.2, 0.22, 1.18), m.brass, false)
	L.box(root, "wall_cap_east", Vector3(X_MAX, 9.6, 0.0), Vector3(1.18, 0.22, 33.2), m.brass, false)

	# West entrance wall at x = 18: keep z = -3.4..3.4 COMPLETELY CLEAR down to y = 0!
	L.box(root, "mill_wall_west_n", Vector3(X_MIN, 4.25, -9.7), Vector3(1.0, 8.5, 12.6), m.stone)
	L.box(root, "mill_wall_west_s", Vector3(X_MIN, 4.25, 9.7), Vector3(1.0, 8.5, 12.6), m.stone)
	L.box(root, "mill_wall_west_lintel", Vector3(X_MIN, 6.95, 0.0), Vector3(1.0, 3.1, 6.8), m.stone)

	# Framed Brass & Stone Orchard Mill Archway (jambs sit strictly outside z = ±3.4).
	for side: float in [-1.0, 1.0]:
		L.box(root, "entry_jamb", Vector3(18.42, 2.7, side * 3.62), Vector3(0.56, 5.4, 0.38), m.dark, false)
		L.box(root, "entry_trim", Vector3(18.55, 2.7, side * 3.42), Vector3(0.16, 5.4, 0.12), m.brass, false)
	L.box(root, "entry_keystone", Vector3(18.45, 5.52, 0.0), Vector3(0.68, 0.56, 7.4), m.brass, false)
	_sign(root, Vector3(17.44, 5.68, 0.0), -PI * 0.5, "THE VOICE-MILL  ·  EAST ORCHARD", AMBER, m)
	_sign(root, Vector3(18.84, 5.52, 0.0), PI * 0.5, "ORCHARD HUB  ·  WEST BRIDGE", TEAL, m)

	# Gothic stone buttresses rhythmically framing north wall & east silo.
	for bx: float in [24.0, 32.0, 40.0, 48.0, 56.0]:
		var bn := L.gothic_buttress(root, Vector3(bx, 0.0, -15.4), 8.2, 1.8, m.dark, m.brass)
		bn.rotation.y = 0.0
	for bx: float in [24.0, 32.0, 40.0, 48.0, 56.0]:
		var bs_y := 3.6 if bx < SLUICE_X else 0.0
		var bs_h := 4.8 if bx < SLUICE_X else 8.2
		var bs := L.gothic_buttress(root, Vector3(bx, bs_y, 15.4), bs_h, 1.8, m.dark, m.brass)
		bs.rotation.y = PI

	# Forecourt Stone Windbreak Baffles (clear shelter from Chorus drafts along flanks).
	for side: float in [-1.0, 1.0]:
		var wz := side * 4.15
		L.box(root, "windbreak_wall", Vector3(27.6, 1.35, wz), Vector3(0.62, 2.7, 1.95), m.stone)
		L.box(root, "windbreak_cap", Vector3(27.6, 2.78, wz), Vector3(0.76, 0.18, 2.15), m.brass, false)
		L.box(root, "windbreak_rib", Vector3(27.95, 1.35, wz), Vector3(0.18, 2.4, 0.24), m.iron, false)

	# Sheltered South Cloister along z = 11.4..15.5, x = 22.0..50.5 (safe return shortcut!).
	L.slab(root, "south_cloister_roof", Rect2(22.0, 11.4, 28.5, 4.1), 3.6, m.stone, 0.42)
	for cx: float in [23.0, 29.0, 35.0, 41.0, 47.0, 50.0]:
		L.cylinder(root, "cloister_pier", Vector3(cx, 1.65, 11.6), 0.22, 3.3, m.dark, true, 10)
		L.cylinder(root, "cloister_cap", Vector3(cx, 3.22, 11.6), 0.32, 0.2, m.brass, false, 10)
	game._light(Vector3(28.0, 2.8, 13.4), AMBER, 1.9, 9.5)
	game._light(Vector3(42.0, 2.8, 13.4), TEAL, 1.9, 9.5)
	_sign(root, Vector3(25.2, 2.95, 11.45), PI, "SHELTERED SOUTH CLOISTER", TEAL, m)

	# Wind-stream banners hung along the Wind-Race edges (visibly billow during Warning/Chorus!).
	for bx: float in [28.5, 36.5, 43.0]:
		for side: float in [-1.0, 1.0]:
			var pole := Vector3(bx, 2.6, side * 3.55)
			L.cylinder(root, "banner_pole", Vector3(bx, 1.45, side * 3.55), 0.07, 2.9, m.iron, false, 8)
			var pivot := Node3D.new()
			pivot.name = "wind_banner"
			pivot.position = pole
			root.add_child(pivot)
			L.box(pivot, "banner_cloth", Vector3(-0.55, 0.0, 0.0), Vector3(1.1, 0.42, 0.05), m.blood if side < 0.0 else m.copper, false)
			L.box(pivot, "banner_trim", Vector3(-1.08, 0.0, 0.0), Vector3(0.08, 0.44, 0.06), m.brass, false)
			mill.banners.append(pivot)

	# Overhead wind & orchard ambient lighting (modulated by calm/warning/chorus).
	for lp: Vector3 in [Vector3(26.0, 9.5, 0.0), Vector3(38.0, 10.0, 0.0), Vector3(55.5, 9.5, 0.0)]:
		mill.wind_lights.append(game._light(lp, WIND_CALM, 3.2, 20.0))

	# Warm orchard lanterns framing entry, brake pans, and mill throat.
	L.hanging_chain_lamp(game, root, Vector3(21.5, 4.8, -2.8), 2.2, AMBER, 2.6, 11.0)
	L.hanging_chain_lamp(game, root, Vector3(21.5, 4.8, 2.8), 2.2, AMBER, 2.6, 11.0)
	L.hanging_chain_lamp(game, root, Vector3(33.2, 5.0, -5.6), 3.4, TEAL, 2.1, 9.5)
	L.hanging_chain_lamp(game, root, Vector3(33.2, 5.0, 5.6), 3.4, TEAL, 2.1, 9.5)
	L.hanging_chain_lamp(game, root, Vector3(47.2, 5.1, 0.0), 1.4, AMBER, 2.6, 10.5)

	# Westward wind-draft mist jets telegraphing Warning / Chorus along the Wind-Race.
	for jp: Vector3 in [Vector3(45.5, 1.35, -1.6), Vector3(45.5, 1.35, 1.6), Vector3(37.2, 1.15, 0.0)]:
		var jet := L.add_steam_jet(root, jp, Vector3(-1.0, 0.08, 0.0), Color(0.76, 0.68, 0.98, 0.50))
		jet.emitting = false
		mill.wind_jets.append(jet)


# =============================================================================
# Captive Voice-Trees & Overhead Acoustic Harvester Pipes
# =============================================================================

static func _build_voice_trees(game, root: Node3D, m: Dictionary, mill: Dictionary, done: bool) -> void:
	var tree_specs := [
		{"pos": Vector3(22.2, 0.0, -11.6), "scale": 1.05, "pipe_to": Vector3(43.8, 6.8, -3.2)},
		{"pos": Vector3(31.2, 0.0, -13.6), "scale": 0.92, "pipe_to": Vector3(44.2, 7.2, -2.6)},
		{"pos": Vector3(22.0, 0.0, 8.6), "scale": 1.00, "pipe_to": Vector3(43.8, 6.8, 3.2)},
	]
	for i in tree_specs.size():
		var spec: Dictionary = tree_specs[i]
		var pos: Vector3 = spec.pos
		var sc: float = spec.scale
		_build_single_tree(game, root, "voice_tree_%d" % i, pos, sc, m, mill, done, true)
		# Overhead brass voice-harvester conduit drawing resonance from the tree canopy to the mill!
		var from_p := pos + Vector3(0.0, 4.4 * sc, 0.0)
		var to_p: Vector3 = spec.pipe_to
		var mid_p := (from_p + to_p) * 0.5 + Vector3.UP * 1.4
		_brass_pipe(root, from_p, mid_p, 0.11, m.copper)
		_brass_pipe(root, mid_p, to_p, 0.11, m.brass)


static func _build_single_tree(
	game, root: Node3D, tag: String, pos: Vector3, sc: float, m: Dictionary, mill: Dictionary, done: bool, harnessed: bool
) -> void:
	var tree := Node3D.new()
	tree.name = tag
	tree.position = pos
	root.add_child(tree)

	# Gnarled trunk & root buttresses (solid trunk core).
	Dressing.hide(L.cylinder(tree, "trunk_lower", Vector3(0.0, 1.3 * sc, 0.0), 0.52 * sc, 2.6 * sc, m.timber, true, 10))
	var tips := []
	for b in 5:
		var way := float(b) * TAU / 5.0 + 0.2
		tips.append(Vector3(cos(way) * 1.95, 4.7, sin(way) * 1.95) * sc)
	Dressing.grafted(tree, Dressing.bark(Color("b9a48f")), 3.9 * sc, 0.46 * sc, tips, int(pos.x * 10.0))
	var russet: Material = Dressing.Foliage.material(Color("c98a45"), Color("4a2415"), 0.05)

	# Spreading orchard boughs & glowing voice-blossom lanterns.
	var blossom_mat: Material = m.mana if done else m.ember
	for b in 5:
		var ang := float(b) * TAU / 5.0 + 0.2
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		# Canopy cluster + voice chime blossom.
		var tip := dir * (1.85 * sc) + Vector3.UP * (4.35 * sc)
		var crown := MeshInstance3D.new()
		crown.name = "foliage_%d" % b
		crown.mesh = Dressing.Foliage.crown(48)
		crown.material_override = russet
		crown.position = tip + Vector3.UP * (0.55 + 0.25 * (b % 2))
		crown.rotation.y = ang
		crown.scale = Vector3(1.45, 1.05, 1.45) * sc
		tree.add_child(crown)
		var blossom := L.cylinder(tree, "voice_blossom_%d" % b, tip + Vector3.DOWN * 0.35, 0.13 * sc, 0.34 * sc, blossom_mat, false, 8)
		mill.blossom_meshes.append(blossom.get_child(0))

	# Brass acoustic collector collar clamped around harnessed trees.
	if harnessed:
		L.cylinder(tree, "collector_collar", Vector3(0.0, 2.35 * sc, 0.0), 0.56 * sc, 0.26 * sc, m.brass, false, 12)
		L.cone(tree, "collector_horn", Vector3(0.0, 4.15 * sc, 0.0), 0.16 * sc, 0.52 * sc, 0.72 * sc, m.brass, 12)

	var tl: OmniLight3D = game._light(pos + Vector3(0.0, 4.1 * sc, 0.0), BLOSSOM_FREED if done else AMBER, 2.2 if done else 1.5, 9.0)
	mill.blossom_lights.append(tl)


# =============================================================================
# Upper Galleries (y = 3.4), Staircases & Moving Counterweight Shuttle
# =============================================================================

static func _build_galleries_and_shuttle(game, root: Node3D, m: Dictionary, mill: Dictionary) -> void:
	# North & South Timber Galleries with walkable staircases up from y = 0 to y = 3.4.
	L.staircase(
		root, "mill_stair_north",
		Vector3(29.0, 0.0, -10.2), Vector3(35.0, GALLERY_Y, -10.2),
		2.2, m.timber, m.iron
	)
	L.staircase(
		root, "mill_stair_south",
		Vector3(29.0, 0.0, 9.1), Vector3(35.0, GALLERY_Y, 9.1),
		2.2, m.timber, m.iron
	)

	# North Upper Gallery Deck (x = 35.0..49.5, z = -13.0..-7.0)
	L.slab(root, "gallery_deck_north", Rect2(35.0, -13.0, 14.5, 6.0), GALLERY_Y, m.timber, 0.34)
	# South Upper Gallery Deck (x = 35.0..49.5, z = 7.0..11.2) — cleanly north of South Cloister!
	L.slab(root, "gallery_deck_south", Rect2(35.0, 7.0, 14.5, 4.2), GALLERY_Y, m.timber, 0.34)

	# Structural support posts under both decks.
	for px: float in [35.5, 42.2, 48.9]:
		for pz: float in [-12.6, -7.4, 7.4, 10.8]:
			L.cylinder(root, "gallery_post", Vector3(px, GALLERY_Y * 0.5 - 0.16, pz), 0.2, GALLERY_Y - 0.32, m.iron, true, 10)

	# Guardrails with clean openings at the Shuttle Landing (x = 37.1..40.1) and Governor Pins (x = 42.6..45.8).
	for side: float in [-1.0, 1.0]:
		var inner_z := -7.05 if side < 0.0 else 7.05
		var outer_z := -12.95 if side < 0.0 else 11.15
		_rail(root, Vector3(35.0, GALLERY_Y, outer_z), Vector3(49.5, GALLERY_Y, outer_z), m)
		_rail(root, Vector3(49.45, GALLERY_Y, inner_z), Vector3(49.45, GALLERY_Y, outer_z), m)
		_rail(root, Vector3(35.0, GALLERY_Y, inner_z), Vector3(37.1, GALLERY_Y, inner_z), m)
		_rail(root, Vector3(40.1, GALLERY_Y, inner_z), Vector3(42.6, GALLERY_Y, inner_z), m)
		_rail(root, Vector3(45.8, GALLERY_Y, inner_z), Vector3(49.5, GALLERY_Y, inner_z), m)
		L.hanging_chain_lamp(game, root, Vector3(44.2, GALLERY_Y + 3.2, side * 9.0), 2.4, AMBER, 2.2, 9.0)
		_sign(
			root,
			Vector3(44.2, GALLERY_Y + 2.25, outer_z + (0.12 if side < 0.0 else -0.12)),
			0.0 if side < 0.0 else PI,
			"NORTH GOVERNOR GALLERY" if side < 0.0 else "SOUTH GOVERNOR GALLERY",
			CRIMSON,
			m
		)

	# Overhead Iron Rail Beam & Moving Counterweight Traverse Shuttle (AnimatableBody3D).
	L.box(root, "shuttle_overhead_beam", Vector3(SHUTTLE_X, GALLERY_Y + 4.0, 0.0), Vector3(0.45, 0.42, 16.0), m.iron, false)
	L.box(root, "shuttle_overhead_trim", Vector3(SHUTTLE_X, GALLERY_Y + 3.74, 0.0), Vector3(0.52, 0.1, 16.0), m.brass, false)
	for side: float in [-1.0, 1.0]:
		L.cylinder(root, "shuttle_rail_post", Vector3(SHUTTLE_X, GALLERY_Y + 2.0, side * 7.45), 0.18, 4.0, m.iron, false, 8)

	var shuttle := AnimatableBody3D.new()
	shuttle.name = "mill_traverse_shuttle"
	shuttle.set_meta(&"carries", true)
	shuttle.position = Vector3(SHUTTLE_X, GALLERY_Y - 0.17, SHUTTLE_Z_MIN)
	shuttle.sync_to_physics = true
	shuttle.collision_layer = L.LAYER_WORLD
	shuttle.collision_mask = 0
	root.add_child(shuttle)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.8, 0.34, 2.8)
	col.shape = shape
	shuttle.add_child(col)

	L.box(shuttle, "shuttle_deck", Vector3.ZERO, Vector3(2.8, 0.34, 2.8), m.timber, false)
	L.box(shuttle, "shuttle_trim", Vector3(0.0, 0.18, 0.0), Vector3(2.86, 0.06, 2.86), m.brass, false)
	# Side safety rails along east & west edges (north/south left open for smooth boarding!).
	for sx: float in [-1.32, 1.32]:
		L.box(shuttle, "shuttle_rail", Vector3(sx, 0.95, 0.0), Vector3(0.11, 0.12, 2.7), m.brass, false)
		for sz: float in [-1.2, 1.2]:
			L.cylinder(shuttle, "shuttle_cable", Vector3(sx, 2.05, sz), 0.055, 3.8, m.iron, false, 8)
	L.box(shuttle, "shuttle_trolley", Vector3(0.0, 3.85, 0.0), Vector3(2.9, 0.28, 2.6), m.brass, false)
	shuttle.set_meta("interact_hint", "COUNTERWEIGHT SHUTTLE  •  CROSSES BETWEEN GALLERIES")
	mill["shuttle"] = shuttle


# =============================================================================
# Acoustic Sluice Wall, Gate & South Cloister Shortcut Gate (x = 51.0)
# =============================================================================

static func _build_sluice_wall(root: Node3D, m: Dictionary, mill: Dictionary, halted: bool, shortcut_open: bool) -> void:
	# Masonry divider at x = 51.0 separating Mill Courtyard from East Voice-Silo.
	#   - Center Acoustic Sluice: z = -3.4..3.4, y = 0..5.6
	#   - South Cloister Shortcut: z = 11.8..14.8, y = 0..3.6
	L.box(root, "sluice_wall_n", Vector3(SLUICE_X, 4.75, -9.45), Vector3(1.0, 9.5, 12.1), m.basalt)
	L.box(root, "sluice_wall_mid", Vector3(SLUICE_X, 4.75, 7.6), Vector3(1.0, 9.5, 8.4), m.basalt)
	L.box(root, "sluice_wall_s", Vector3(SLUICE_X, 4.75, 15.15), Vector3(1.0, 9.5, 0.7), m.basalt)
	L.box(root, "sluice_lintel_center", Vector3(SLUICE_X, 7.55, 0.0), Vector3(1.0, 3.9, 6.8), m.basalt)
	L.box(root, "sluice_lintel_short", Vector3(SLUICE_X, 6.55, 13.3), Vector3(1.0, 5.9, 3.0), m.basalt)
	L.box(root, "sluice_cap", Vector3(SLUICE_X, 9.6, 0.0), Vector3(1.2, 0.24, 31.2), m.brass, false)

	# Heavy Riveted Acoustic Sluice Gate sealing center breach while the mill turns.
	var sluice := L.box(
		root, "mill_sluice_gate", Vector3(SLUICE_X, 2.8, 0.0), Vector3(0.92, 5.6, 6.8), m.iron
	) as StaticBody3D
	sluice.set_meta("interact_hint", "ACOUSTIC SLUICE  •  HALT THE VOICE-MILL TO OPEN")
	for dz: float in [-2.4, -1.2, 0.0, 1.2, 2.4]:
		L.cylinder(sluice, "reed_pipe", Vector3(-0.52, 0.0, dz), 0.14, 5.2, m.brass, false, 10)
	for dy: float in [-1.5, 0.0, 1.5]:
		L.box(sluice, "sluice_band", Vector3(-0.56, dy, 0.0), Vector3(0.14, 0.28, 6.6), m.copper, false)
	_sign(sluice, Vector3(-0.68, 0.45, 0.0), -PI * 0.5, "VOICE-SILO SLUICE  ·  HALT MILL TO OPEN", CRIMSON, m)
	mill["sluice_gate"] = sluice

	# Bent brass & splinter frame revealed if shattered violently via Governor Pins.
	var splinters := Node3D.new()
	splinters.name = "sluice_shatter_frame"
	splinters.visible = false
	root.add_child(splinters)
	for side: float in [-1.0, 1.0]:
		var beam := L.box(splinters, "bent_pipe", Vector3(SLUICE_X + 0.3, 1.3, side * 3.05), Vector3(0.9, 2.4, 0.32), m.brass, false)
		beam.rotation = Vector3(side * 0.24, side * 0.12, -0.22)
		L.box(splinters, "torn_plate", Vector3(SLUICE_X + 0.15, 5.15, side * 2.55), Vector3(0.75, 0.35, 0.85), m.iron, false).rotation.x = side * 0.42
	mill["splinters"] = splinters

	# South Cloister Shortcut Gate (barred from East Voice-Silo side).
	var gate_y := 5.5 if shortcut_open else 1.8
	var gate := L.box(
		root, "mill_shortcut_gate", Vector3(SLUICE_X, gate_y, 13.3), Vector3(0.38, 3.6, 3.0), m.iron
	) as StaticBody3D
	if shortcut_open:
		gate.collision_layer = 0
	for dz: float in [-1.0, 0.0, 1.0]:
		L.box(gate, "gate_rib", Vector3(0.0, 0.0, dz), Vector3(0.48, 3.6, 0.11), m.brass, false)
	gate.set_meta("interact_hint", "SOUTH CLOISTER GATE  •  BARRED FROM VOICE-SILO")
	mill["shortcut_gate"] = gate
	_sign(root, Vector3(SLUICE_X - 0.58, 3.75, 13.3), -PI * 0.5, "SOUTH SHORTCUT  ·  BARRED INSIDE", AMBER, m)
	_sign(root, Vector3(SLUICE_X + 0.58, 3.75, 13.3), PI * 0.5, "SOUTH CLOISTER  ·  TO WEST BRIDGE", TEAL, m)


# =============================================================================
# Colossal Voice-Windmill & Animated Moving Machinery
# =============================================================================

static func _build_windmill(game, root: Node3D, m: Dictionary, mill: Dictionary, halted: bool, method: String) -> void:
	# Twin massive straddling masonry piers (x = 44.5..49.5, z = ±3.8..±6.4)
	# leaving the vaulted central Mill-Throat (z = -3.8..3.8, y = 0..5.6) open to walk through!
	for side: float in [-1.0, 1.0]:
		L.box(root, "mill_pier", Vector3(47.0, 2.8, side * 5.1), Vector3(5.0, 5.6, 2.6), m.basalt)
		L.box(root, "mill_pier_trim", Vector3(47.0, 5.55, side * 5.1), Vector3(5.3, 0.28, 2.9), m.brass, false)
		L.box(root, "mill_pier_rib", Vector3(44.45, 2.8, side * 4.2), Vector3(0.28, 5.4, 0.36), m.iron, false)
	# Vaulted arch lintel above the Mill-Throat (y = 5.6..6.4) + overhead Brass Intake Horn!
	L.box(root, "mill_throat_vault", Vector3(47.0, 6.0, 0.0), Vector3(5.2, 0.85, 12.8), m.dark)
	var horn := L.cone(root, "voice_intake_horn", Vector3(44.2, 4.95, 0.0), 0.72, 1.65, 2.1, m.brass, 14)
	horn.rotation.z = PI * 0.5
	Dressing.horn(horn, m)
	L.cylinder(root, "intake_collar", Vector3(45.25, 4.95, 0.0), 0.85, 0.25, m.copper, false, 14).rotation.z = PI * 0.5

	# Octagonal Tapered Windmill Tower rising from y = 6.4 to y = 15.2!
	var tower := Node3D.new()
	tower.name = "colossal_windmill_tower"
	tower.position = Vector3(47.0, 6.4, 0.0)
	root.add_child(tower)
	L.cylinder(tower, "tower_base_drum", Vector3(0.0, 1.8, 0.0), 4.25, 3.6, m.stone, false, 8)
	L.cylinder(tower, "tower_brass_band_1", Vector3(0.0, 3.65, 0.0), 4.1, 0.28, m.brass, false, 8)
	L.cylinder(tower, "tower_mid_drum", Vector3(0.0, 5.4, 0.0), 3.72, 3.4, m.timber, false, 8)
	L.cylinder(tower, "tower_brass_band_2", Vector3(0.0, 7.15, 0.0), 3.55, 0.28, m.brass, false, 8)
	# External timber ribs & glowing acoustic organ louvers around the tower drum.
	for i in 8:
		var a := float(i) * TAU / 8.0
		var rib := L.box(tower, "tower_rib_%d" % i, Vector3(cos(a) * 3.95, 3.8, sin(a) * 3.95), Vector3(0.28, 7.2, 0.34), m.dark, false)
		rib.rotation.y = -a
		if i % 2 == 0:
			var louver := L.box(tower, "tower_louver_%d" % i, Vector3(cos(a) * 3.85, 5.2, sin(a) * 3.85), Vector3(0.14, 1.6, 0.72), m.ember, false)
			louver.rotation.y = -a

	# Revolving Copper-and-Timber Mill Cap (y = 13.8..18.0 world) + East Tail-Vane!
	L.cone(tower, "mill_cap_dome", Vector3(0.0, 9.2, 0.0), 3.75, 0.7, 3.8, m.copper, 8)
	L.cylinder(tower, "mill_cap_finial", Vector3(0.0, 11.4, 0.0), 0.14, 1.8, m.brass, false, 8)
	L.box(tower, "mill_nacelle", Vector3(-1.8, 6.2, 0.0), Vector3(5.6, 2.3, 2.8), m.timber, false)
	L.box(tower, "mill_nacelle_cap", Vector3(-1.8, 7.45, 0.0), Vector3(5.9, 0.24, 3.1), m.brass, false)
	# East Fantail Vane steering the cap into the Orchard wind.
	L.box(tower, "tail_boom", Vector3(4.2, 6.4, 0.0), Vector3(4.2, 0.28, 0.28), m.iron, false)
	L.box(tower, "tail_vane", Vector3(6.2, 6.9, 0.0), Vector3(0.16, 2.4, 2.6), m.brass, false)
	# Central Vertical Spindle & Horizontal Crown Gear inside the open drum window.
	L.cylinder(tower, "main_spindle", Vector3(0.0, 3.0, 0.0), 0.42, 6.2, m.iron, false, 10)
	var crown := _build_gear(tower, Vector3(0.0, 1.2, 0.0), 2.6, true, m)
	mill["crown_gear"] = crown

	# Colossal 4-Blade Windmill Sails mounted on the West Windshaft (x = 41.8, y = 12.2, z = 0)!
	var hub := Node3D.new()
	hub.name = "windmill_sail_hub"
	hub.position = SAIL_HUB_POS
	if halted and method == "shatter":
		hub.rotation = Vector3(0.38, 0.0, -0.11)
	root.add_child(hub)
	L.cylinder(hub, "windshaft", Vector3(1.6, 0.0, 0.0), 0.48, 3.4, m.iron, false, 12).rotation.z = PI * 0.5
	Dressing.hub_nose(hub, m)

	# 4 colossal 8.6m lattice sails (tips clear ground floor at y >= 3.6m!).
	for s in 4:
		var arm := Node3D.new()
		arm.name = "sail_blade_%d" % s
		arm.rotation.x = float(s) * PI * 0.5 + 0.35
		hub.add_child(arm)
		# Main timber stock radiating along +Y in arm-local space.
		L.box(arm, "sail_stock", Vector3(0.0, 4.3, 0.0), Vector3(0.28, 8.6, 0.28), m.timber, false)
		L.box(arm, "sail_brass_spine", Vector3(-0.16, 4.3, 0.0), Vector3(0.08, 8.4, 0.14), m.brass, false)
		# Angled sail-cloth & timber lattice panels pitched to catch wind!
		var lattice := Node3D.new()
		lattice.position = Vector3(0.0, 5.1, 0.72)
		lattice.rotation.y = 0.22
		arm.add_child(lattice)
		L.box(lattice, "sail_canvas", Vector3(0.0, 0.0, 0.0), Vector3(0.07, 6.4, 1.38), m.stone, false)
		L.box(lattice, "sail_outer_spar", Vector3(0.0, 0.0, 0.68), Vector3(0.14, 6.5, 0.12), m.timber, false)
		for r in 7:
			var ry := -2.9 + float(r) * 0.96
			L.box(lattice, "sail_rib_%d" % r, Vector3(-0.04, ry, 0.0), Vector3(0.11, 0.1, 1.44), m.dark, false)
		# Glowing resonance lantern near each sail tip.
		var tip_lamp := L.cylinder(arm, "sail_tip_lantern", Vector3(-0.18, 7.9, 0.0), 0.16, 0.38, m.mana if halted else m.ember, false, 8)
		mill.blossom_meshes.append(tip_lamp.get_child(0))
	mill["sail_hub"] = hub

	# Twin External Flank Gear-Wheels & Reciprocating Bellows Pistons visible from Upper Galleries!
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var gear := _build_gear(root, Vector3(47.2, 5.25, side * 6.55), 1.62, false, m)
		mill.flank_gears.append(gear)
		# Reciprocating bellows arm beside the pier.
		var piston := Node3D.new()
		piston.name = "bellows_piston_%d" % i
		piston.position = Vector3(49.1, 4.6, side * 6.55)
		root.add_child(piston)
		L.cylinder(piston, "piston_rod", Vector3(0.0, 0.0, 0.0), 0.14, 2.2, m.iron, false, 8)
		L.box(piston, "piston_head", Vector3(0.0, -1.05, 0.0), Vector3(0.75, 0.45, 0.55), m.copper, false)
		mill.bellows_arms.append(piston)

	# Warm focal light illuminating the colossal sails from the forecourt.
	game._light(Vector3(38.0, 12.2, 0.0), AMBER, 3.4, 18.0)


# =============================================================================
# Two-Solution Puzzle Rig (Ballast Brake Pans + Upper Governor Pins)
# =============================================================================

static func _build_puzzle_rig(game, root: Node3D, m: Dictionary, mill: Dictionary, halted: bool) -> void:
	# Miller's Harvest Ledger Post (West Forecourt).
	var post := Node3D.new()
	post.name = "mill_ledger_post"
	post.position = LEDGER_POS
	root.add_child(post)
	L.cylinder(post, "post_shaft", Vector3(0.0, 0.72, 0.0), 0.09, 1.44, m.brass, true, 10)
	var board := _sign(post, Vector3(0.0, 1.58, 0.0), PI * 0.25, "VOICE-MILL  ·  LEDGER", AMBER, m)
	board.font_size = 34

	# Millstone Ballast Recall Lever (West Forecourt).
	var recall := L.lever(root, "ballast_recall_lever", RECALL_POS, m.iron, m.brass, "[ E ] RECALL BALLAST BLOCKS")
	recall.rotation.y = PI * 0.5
	_sign(root, RECALL_POS + Vector3(0.0, 2.05, 0.0), PI * 0.5, "RECALL BALLAST", AMBER, m)
	mill["recall_arm"] = recall.get_meta("lever_arm")

	# Solution 1: Twin Ground Counterweight Brake Pans + Floor Conduits.
	for i in 2:
		var pan: Vector3 = PAN_N if i == 0 else PAN_S
		var side := -1.0 if i == 0 else 1.0
		L.cylinder(root, "brake_pan_rim_%d" % i, pan + Vector3.UP * 0.024, 1.28, 0.048, m.brass, false, 24)
		var plate := L.cylinder(root, "brake_pan_plate_%d" % i, pan + Vector3.UP * 0.052, 1.08, 0.036, m.mana if halted else m.dark, false, 24)
		mill.pan_plates.append(plate.get_child(0))
		for corner: Vector2 in [Vector2(-0.52, -0.52), Vector2(0.52, -0.52), Vector2(-0.52, 0.52), Vector2(0.52, 0.52)]:
			L.box(plate, "pan_rivet", Vector3(corner.x, 0.025, corner.y), Vector3(0.13, 0.03, 0.13), m.copper, false)
		var lbl := _sign(
			root,
			pan + Vector3(0.0, 2.25, side * 1.38),
			0.0 if i == 0 else PI,
			"BRAKE LOCKED" if halted else "BRAKE PAN  ·  LOAD BALLAST",
			TEAL if halted else AMBER,
			m
		)
		mill.pan_labels.append(lbl)
		var conduit := L.add_floor_conduit(
			root,
			PackedVector3Array([pan + Vector3(1.2, 0.0, 0.0), Vector3(44.5, 0.0, pan.z)]),
			m.copper,
			m.mana,
			0.18
		)
		L.set_floor_conduit_powered(conduit, halted)
		mill.pan_conduits.append(conduit)

	# Two Heavy Millstone Ballast Blocks (pushable / graspable with [G] / pushable with Repulse!).
	var starts := [BALLAST_N_START, BALLAST_S_START]
	for i in 2:
		var cid := "orchard_mill_ballast_%d" % i
		var crate := L.add_pushable_block(game, starts[i], cid, Vector3(1.12, 1.08, 1.12), m.copper)
		crate.set_meta("interact_hint", "MILLSTONE BALLAST  •  PUSH OR GRASP [G] ONTO BRAKE PAN")
		L.cylinder(crate, "lift_ring", Vector3(0.0, 0.62, 0.0), 0.18, 0.24, m.brass, false, 12)
		for sz: float in [-0.57, 0.57]:
			L.box(crate, "ballast_glyph", Vector3(0.0, 0.0, sz), Vector3(0.46, 0.46, 0.04), m.mana, false).rotation.z = PI * 0.25
		mill.crates.append(crate)

	# Solution 2: Twin Crimson Governor Pins on North & South Upper Galleries (y = 3.4).
	# Frozen breakable RigidBodies -> smashable via Repulse, melee weapons, bolts, or Explosive Casks!
	var pin_specs := [
		{"id": PIN_N_ID, "pos": PIN_N_POS, "side": -1.0},
		{"id": PIN_S_ID, "pos": PIN_S_POS, "side": 1.0},
	]
	for i in 2:
		var spec: Dictionary = pin_specs[i]
		var sp: Vector3 = spec.pos
		var side: float = spec.side
		var pid: String = spec.id
		# Brass governor housing bracket on the mill pier edge.
		L.box(root, "pin_housing_%d" % i, sp + Vector3(0.0, -0.58, -side * 0.35), Vector3(1.18, 1.2, 0.45), m.iron, false)
		L.box(root, "pin_cap_%d" % i, sp + Vector3(0.0, 0.72, -side * 0.2), Vector3(1.26, 0.16, 0.52), m.brass, false)
		_sign(
			root,
			sp + Vector3(-0.45, 1.32, side * 0.05),
			PI if side < 0.0 else 0.0,
			"GOVERNOR PIN  ·  SMASH OR REPULSE",
			CRIMSON,
			m
		)
		# Brass linkage rod connecting Governor Pin to the turning Flank Gear.
		var strut := Node3D.new()
		strut.name = "governor_strut_%d" % i
		root.add_child(strut)
		_brass_pipe(strut, sp + Vector3(0.35, 0.1, 0.0), Vector3(47.0, 5.25, side * 6.5), 0.11, m.brass)
		var already_broken: bool = halted or (mill.n_broken if i == 0 else mill.s_broken)
		strut.visible = not already_broken
		mill.pin_struts.append(strut)

		if not already_broken:
			L.add_rotten_barricade(game, sp, pid, Vector3(0.92, 1.18, 0.46))
			var pin: RigidBody3D = game.breakables.back()
			pin.get_child(0).material_override = m.blood
			pin.set_meta("loot", "none")
			pin.set_meta("interact_hint", "RED GOVERNOR PIN  •  REPULSE OR SMASH [1/2/3/4]")
			for s_rot: float in [-1.0, 1.0]:
				L.box(pin, "pin_chevron", Vector3(0.0, 0.0, side * 0.25), Vector3(0.11, 0.96, 0.05), m.ember, false).rotation.z = s_rot * 0.55
			mill.pins.append(pin)
		else:
			mill.pins.append(null)

	# Two tactical Explosive Alchemical Casks on the upper galleries (usable on pins or enemies!).
	L.add_explosive_cask(game, Vector3(41.8, GALLERY_Y, -9.2), "orchard_mill_cask_n")
	L.add_explosive_cask(game, Vector3(41.8, GALLERY_Y, 9.0), "orchard_mill_cask_s")


# =============================================================================
# East Voice-Silo: Heart-Tree Payoff, Name-Vessel Racks, Font & Shortcut Lever
# =============================================================================

static func _build_silo_and_payoff(
	game, root: Node3D, st: Dictionary, m: Dictionary, mill: Dictionary, halted: bool, done: bool, shortcut_open: bool
) -> void:
	# Captive Heart-Tree at (58.8, 0, 0) & Tuning Loom Payoff Shrine right in front at (56.6, 0, 0).
	_build_single_tree(game, root, "heart_tree_silo", HEART_TREE_POS, 1.32, m, mill, done, false)

	var shrine := Node3D.new()
	shrine.name = "heart_tree_tuning_loom"
	shrine.position = PAYOFF_POS
	root.add_child(shrine)
	L.cylinder(shrine, "dais_step", Vector3(0.0, 0.08, 0.0), 1.95, 0.16, m.stone, false, 8)
	L.cylinder(shrine, "dais_trim", Vector3(0.0, 0.17, 0.0), 1.72, 0.06, m.brass, false, 8)
	for side: float in [-1.0, 1.0]:
		L.cylinder(shrine, "loom_pillar", Vector3(0.0, 1.7, side * 1.1), 0.14, 3.4, m.iron, true, 10)
		L.cylinder(shrine, "loom_collar", Vector3(0.0, 3.35, side * 1.1), 0.22, 0.18, m.brass, false, 10)
	L.box(shrine, "loom_yoke", Vector3(0.0, 3.42, 0.0), Vector3(0.42, 0.32, 2.65), m.brass, false)
	# Tuning Bell & resonant golden chime cords.
	L.hanging_chain(shrine, Vector3(0.0, 3.3, 0.0), Vector3(0.0, 2.45, 0.0), 0.065, m.iron)
	L.cone(shrine, "tuning_bell", Vector3(0.0, 2.02, 0.0), 0.56, 0.22, 0.88, m.brass, 14)
	L.cylinder(shrine, "tuning_bell_lip", Vector3(0.0, 1.58, 0.0), 0.62, 0.13, m.copper, false, 14)

	var loom_light: OmniLight3D = game._light(PAYOFF_POS + Vector3(-0.35, 2.35, 0.0), BLOSSOM_FREED if done else AMBER, 3.8 if done else 2.8, 12.5)
	var loom_sign := _sign(
		root,
		PAYOFF_POS + Vector3(-0.26, 3.44, 0.0),
		-PI * 0.5,
		"HEART-TREE VOICES FREED" if done else "HEART-TREE  ·  TUNING LOOM",
		TEAL if done else AMBER,
		m
	)
	mill["loom_light"] = loom_light
	mill["loom_sign"] = loom_sign

	# Name-Vessel Racks storing harvested voices along the East Voice-Silo walls!
	# Pip has a label only if the player put her on the record.
	var small := "PIP" if game.story_flags.has(Hesk.PUBLIC) else "WILM"
	var vessel_names := PackedStringArray(["ILSE", small, "TORIN", "BRAN", "MERA", "KEST"])
	L.add_name_vessel_rack(root, Vector3(60.8, 0.0, -12.6), -PI * 0.5, 4, 8, m.iron, m.mana if done else m.ember, vessel_names)
	L.add_name_vessel_rack(root, Vector3(60.8, 0.0, -8.5), -PI * 0.5, 4, 6, m.iron, m.mana if done else m.ember, vessel_names)
	L.add_name_vessel_rack(root, Vector3(60.8, 0.0, 8.5), -PI * 0.5, 4, 6, m.iron, m.mana if done else m.ember, vessel_names)

	# Speaking Tubes flanking the Heart-Tree (glow warmly once voices are freed!).
	for side: float in [-1.0, 1.0]:
		var tube := L.add_speaking_tube(root, "mill_silo_%s" % ("n" if side < 0.0 else "s"), Vector3(55.4, 1.4, side * 5.6), -PI * 0.5, m.brass, m.iron)
		L.set_speaking_tube_active(tube, done)
		mill.speaking_tubes.append(tube)

	# Voice-Silo lighting, Alchemical Font & Pickups.
	L.hanging_chain_lamp(game, root, Vector3(55.2, 5.2, -8.5), 3.0, TEAL, 2.4, 11.0)
	L.hanging_chain_lamp(game, root, Vector3(55.2, 5.2, 8.5), 3.0, AMBER, 2.4, 11.0)
	L.add_alchemical_font(game, Vector3(57.2, 0.0, -10.4))
	game._pickup(Vector3(56.6, 0.65, -3.4), "flask", "orchard_mill_silo_flask")
	game._pickup(Vector3(56.6, 0.65, 3.4), "mana", "orchard_mill_silo_mana")
	game._pickup(Vector3(54.8, 0.65, -7.2), "green", "orchard_mill_silo_green")
	if halted and str(st.get("mill_method", "")) in ["ballast","answer"]:
		game._pickup(Vector3(53.0, 0.65, 0.0), "flask", "orchard_mill_clean_flask")

	# South Cloister Shortcut Lever inside East Voice-Silo.
	var sc_lever := L.lever(root, "shortcut_unbar_lever", SHORTCUT_LEVER_POS, m.iron, m.brass, "[ E ] UNBAR SOUTH SHORTCUT")
	sc_lever.rotation.y = -PI * 0.5
	var sc_arm: Node3D = sc_lever.get_meta("lever_arm")
	if shortcut_open:
		sc_arm.rotation.x = -0.75
	mill["shortcut_arm"] = sc_arm


# =============================================================================
# Enemies / Encounter
# =============================================================================

static func _build_encounter(game, st: Dictionary, halted: bool) -> void:
	# Fair courtyard crew: shrieker on forecourt, acolyte guarding North Governor Gallery,
	# armored executioner holding the Mill-Throat right in front of the Acoustic Sluice.
	game._enemy(Vector3(31.2, 0.0, -3.0), false, "orchard_mill_shr_1", false, "shrieker")
	game._enemy(Vector3(46.8, GALLERY_Y, -9.8), false, "orchard_mill_aco_1", false, "acolyte")
	game._enemy(Vector3(46.8, 0.0, -1.8), true, "orchard_mill_exec_1", false, "executioner")
	if halted and bool(st.get("mill_ambush", false)):
		_spawn_silo_ambush(game, st)


static func _spawn_silo_ambush(game, st: Dictionary) -> void:
	st["mill_ambush"] = true
	game._enemy(Vector3(55.2, 0.0, -4.8), false, "orchard_mill_stk_1", false, "stalker")
	game._enemy(Vector3(55.2, 0.0, 4.8), false, "orchard_mill_shr_2", false, "shrieker")


# =============================================================================
# Runtime Step Logic (Zero per-frame raycasts!)
# =============================================================================

static func _step_shuttle(mill: Dictionary, dt: float) -> void:
	var shuttle: AnimatableBody3D = mill.get("shuttle")
	if not is_instance_valid(shuttle):
		return
	# Smooth dwell-and-glide cycle (8.8s period: 1.4s dwell at each gallery, 3.0s glide across).
	var period := 8.8
	mill.shuttle_t = fposmod(float(mill.shuttle_t) + dt, period)
	var st_t: float = float(mill.shuttle_t)
	var u := 0.0
	if st_t < 1.4:
		u = 0.0
	elif st_t < 4.4:
		var s := (st_t - 1.4) / 3.0
		u = s * s * (3.0 - 2.0 * s)
	elif st_t < 5.8:
		u = 1.0
	else:
		var s := (st_t - 5.8) / 3.0
		u = 1.0 - s * s * (3.0 - 2.0 * s)
	shuttle.position = Vector3(SHUTTLE_X, GALLERY_Y - 0.17, lerpf(SHUTTLE_Z_MIN, SHUTTLE_Z_MAX, u))


static func _step_wind_and_machinery(game, st: Dictionary, mill: Dictionary, dt: float, t: float, phase: String) -> void:
	var halted: bool = bool(st.get("mill_halted", false)) or bool(st.get("mill_done", false))
	var done: bool = bool(st.get("mill_done", false))
	var prev_phase := str(mill.last_phase)
	if phase != prev_phase:
		mill.last_phase = phase
		if _player_in_mill(game) and not halted:
			if phase == "warning":
				game._sound_at("chain_strain", SAIL_HUB_POS, 0.95)
				game._sound_at("wind_gust", Vector3(40.0, 4.0, 0.0), 0.85)
				game._message("CHORUS GALE RISING  •  USE WINDBREAKS OR GALLERIES", 2.8)
			elif phase == "chorus":
				game._sound_at("choir_whisper", Vector3(44.0, 3.5, 0.0), 0.92)
				game._sound_at("wind_gust", Vector3(36.0, 3.0, 0.0), 1.08)

	# Determine sail target angular speed & lighting from phase + mill state.
	var target_speed := 0.0
	var target_col := BLOSSOM_FREED if done else WIND_CALM
	var target_energy := 3.4 if done else 3.1
	var banner_flutter := 0.12
	if not halted:
		if phase == "warning":
			target_speed = 1.35
			target_col = WIND_WARN
			target_energy = 4.3 + sin(t * 6.0) * 0.55
			banner_flutter = 0.34
		elif phase == "chorus":
			target_speed = 2.45
			target_col = WIND_CHORUS
			target_energy = 5.2 + sin(t * 7.8) * 0.75
			banner_flutter = 0.58
		else:
			target_speed = 0.72
			target_col = WIND_CALM
			target_energy = 3.1
			banner_flutter = 0.14
	elif phase == "chorus":
		# Once halted, Chorus becomes a gentle harmonic shimmer rather than a violent gale.
		target_col = BLOSSOM_FREED if done else TEAL
		target_energy = 4.0 + sin(t * 3.5) * 0.35
		banner_flutter = 0.18

	mill.sail_speed = lerpf(float(mill.sail_speed), target_speed, minf(1.0, dt * 3.2))
	var spd: float = float(mill.sail_speed)

	# Spin colossal windmill sails, crown gear, flank gears & reciprocating bellows!
	var hub: Node3D = mill.get("sail_hub")
	if is_instance_valid(hub) and spd > 0.002:
		hub.rotation.x += spd * dt
		# Visible asymmetrical shudder if one Governor Pin has been broken!
		var one_pin: bool = bool(mill.n_broken) != bool(mill.s_broken)
		hub.rotation.z = sin(t * 11.0) * 0.055 if (one_pin and not halted) else lerpf(hub.rotation.z, 0.0, minf(1.0, dt * 4.0))
	var crown: Node3D = mill.get("crown_gear")
	if is_instance_valid(crown) and spd > 0.002:
		crown.rotation.y += spd * 1.4 * dt
	for i in mill.flank_gears.size():
		var gear: Node3D = mill.flank_gears[i]
		var pin_broken: bool = bool(mill.n_broken) if i == 0 else bool(mill.s_broken)
		if is_instance_valid(gear) and spd > 0.002 and not pin_broken:
			gear.rotation.z += spd * (1.8 if i == 0 else -1.8) * dt
	for i in mill.bellows_arms.size():
		var piston: Node3D = mill.bellows_arms[i]
		if is_instance_valid(piston) and spd > 0.002:
			piston.position.y = 4.6 + sin(t * (2.6 + spd * 1.5) + float(i) * PI) * 0.42

	# Billow Wind-Race banners & modulate lights.
	for i in mill.banners.size():
		var b: Node3D = mill.banners[i]
		if is_instance_valid(b):
			b.rotation.y = sin(t * (3.2 + banner_flutter * 8.0) + float(i) * 1.1) * banner_flutter
			b.rotation.z = -banner_flutter * 0.35 + cos(t * 5.0 + float(i)) * 0.08
	for light_v: Variant in mill.wind_lights:
		if is_instance_valid(light_v):
			var l := light_v as OmniLight3D
			l.light_color = l.light_color.lerp(target_col, minf(1.0, dt * 4.2))
			l.light_energy = lerpf(l.light_energy, target_energy, minf(1.0, dt * 4.2))

	# Telegraph jets during warning/chorus while the mill is still running.
	var jets_on: bool = (not halted) and (phase == "warning" or phase == "chorus")
	for jet_v: Variant in mill.wind_jets:
		if is_instance_valid(jet_v):
			(jet_v as GPUParticles3D).emitting = jets_on

	# Physical Chorus Wind Draft in the exposed center Wind-Race (only while mill is active!).
	if not halted and phase == "chorus":
		_apply_chorus_wind_to_ballast(game, mill)
		_apply_chorus_wind_to_player(game, mill, dt)
		mill.enemy_chorus_tick = maxf(0.0, float(mill.enemy_chorus_tick) - dt)
		if float(mill.enemy_chorus_tick) <= 0.0 and _apply_chorus_wind_to_enemies(game):
			mill.enemy_chorus_tick = 1.35
	else:
		mill.chorus_tick = 0.0
		mill.enemy_chorus_tick = 0.0


static func _apply_chorus_wind_to_ballast(game, mill: Dictionary) -> void:
	for c_v: Variant in mill.crates:
		if not is_instance_valid(c_v):
			continue
		var crate := c_v as RigidBody3D
		if game.held_body == crate:
			continue
		if _in_wind_race(crate.global_position):
			crate.sleeping = false
			crate.apply_central_force(Vector3(-26.0, 0.0, 0.0))


static func _apply_chorus_wind_to_player(game, mill: Dictionary, dt: float) -> void:
	if not is_instance_valid(game.player):
		return
	var p: Vector3 = game.player.global_position
	if not _in_wind_race(p):
		return
	# Smooth westward wind push down the Wind-Race (clamped safely away from walls).
	game.player.global_position.x = maxf(24.2, p.x - dt * 2.6)
	mill.chorus_tick = maxf(0.0, float(mill.chorus_tick) - dt)
	if float(mill.chorus_tick) <= 0.0:
		mill.chorus_tick = 1.35
		# Non-lethal resonance chip; NEVER instant-kills even at 1 HP!
		var dmg := mini(7, maxi(0, int(game.hp) - 1))
		if dmg > 0:
			game._hurt(dmg, Vector3(47.0, 3.0, 0.0), WIND_CHORUS)
		game._message("CHORUS WIND DRAUGHT  •  SHELTER BEHIND WINDBREAKS OR GALLERIES", 2.0)


static func _apply_chorus_wind_to_enemies(game) -> bool:
	var hit_any := false
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v) or not (e_v is CharacterBody3D):
			continue
		var e := e_v as CharacterBody3D
		if bool(e.get_meta("boss", false)):
			continue
		if _in_wind_race(e.global_position):
			e.velocity.x -= 4.5
			game._damage_enemy(e, 10, false)
			hit_any = true
	return hit_any


# =============================================================================
# Puzzle Detection & Mill Halt Sequences
# =============================================================================

static func _step_puzzle(game, st: Dictionary, mill: Dictionary, dt: float) -> void:
	var m: Dictionary = game.mats

	# Solution 2: Check crimson Governor Pins broken via Repulse / weapon / bolt / cask.
	var broken: Array = st.get("broken", [])
	var n_cut := broken.has(PIN_N_ID)
	var s_cut := broken.has(PIN_S_ID)
	if n_cut and not bool(mill.n_broken):
		mill.n_broken = true
		_hide_strut(mill, 0)
		game._sound_at("chain_snap", PIN_N_POS, 1.05)
		game._sound_at("gear_grind", PIN_N_POS, 0.9)
		if not s_cut:
			_banner(game, "NORTH GOVERNOR SHATTERED  •  BREAK THE SOUTH PIN!", CRIMSON)
	if s_cut and not bool(mill.s_broken):
		mill.s_broken = true
		_hide_strut(mill, 1)
		game._sound_at("chain_snap", PIN_S_POS, 0.95)
		game._sound_at("gear_grind", PIN_S_POS, 0.85)
		if not n_cut:
			_banner(game, "SOUTH GOVERNOR SHATTERED  •  BREAK THE NORTH PIN!", CRIMSON)
	if n_cut and s_cut:
		_start_halt(game, st, mill, "shatter")
		return

	# Solution 1: Check Twin Ground Counterweight Brake Pans.
	var both := true
	var pans := [PAN_N, PAN_S]
	for i in 2:
		var weighted := _pan_weighted(game, pans[i], mill.crates)
		if weighted != bool(mill.pan_down[i]):
			mill.pan_down[i] = weighted
			_set_pan_visual(mill, m, i, weighted)
			game._sound_at("lever", pans[i], 1.25 if weighted else 0.8)
		both = both and weighted

	if both:
		mill.balance_t = float(mill.balance_t) + dt
		if float(mill.balance_t) >= 0.35:
			_start_halt(game, st, mill, "ballast")
	else:
		mill.balance_t = 0.0


static func _start_halt(game, st: Dictionary, mill: Dictionary, method: String) -> void:
	st["mill_halted"] = true
	st["mill_method"] = method
	mill.halting = true
	mill.halt_t = 0.0
	mill.impacted = false

	# Clear remaining pins cleanly and light brake pans.
	for i in 2:
		_hide_strut(mill, i)
		var pin_v: Variant = mill.pins[i]
		if is_instance_valid(pin_v):
			var rb := pin_v as RigidBody3D
			game.breakables.erase(rb)
			rb.collision_layer = 0
			rb.hide()
		_set_pan_visual(mill, game.mats, i, true)
		var lbl: Label3D = mill.pan_labels[i]
		if is_instance_valid(lbl):
			lbl.text = "BRAKE ENGAGED!"

	if method in ["ballast","answer"]:
		game._sound_at("gear_grind", SAIL_HUB_POS, 0.78)
		game._sound_at("iron_release", Vector3(SLUICE_X, 2.5, 0.0), 0.95)
		_banner(game, "THE MILL ANSWERS" if method == "answer" else "COUNTERWEIGHTS LOCKED  •  VOICE-MILL BRAKING!", TEAL)
	else:
		game._sound_at("bell_crack", SAIL_HUB_POS, 0.9)
		game._sound_at("timber_groan", SAIL_HUB_POS, 0.85)
		_banner(game, "GOVERNORS SHATTERED  •  AXLE OVERLOADING!", CRIMSON)


static func _step_halt(game, st: Dictionary, mill: Dictionary, dt: float) -> void:
	mill.halt_t = float(mill.halt_t) + dt
	var ht: float = float(mill.halt_t)
	var method := str(st.get("mill_method", "ballast"))

	if method in ["ballast","answer"]:
		# Smooth flywheel deceleration & Acoustic Sluice raising cleanly!
		var sluice: StaticBody3D = mill.get("sluice_gate")
		var u := clampf(ht / HALT_DUR, 0.0, 1.0)
		var ease_out := 1.0 - (1.0 - u) * (1.0 - u)
		if is_instance_valid(sluice):
			sluice.position.y = lerpf(2.8, 8.4, ease_out)
		if ht >= HALT_IMPACT_T and not bool(mill.impacted):
			_resolve_mill_open(game, st, mill, method)
	else:
		# Violent governor overload -> axle lurches crooked & shatters Acoustic Sluice!
		var hub: Node3D = mill.get("sail_hub")
		if is_instance_valid(hub):
			var u := clampf(ht / HALT_DUR, 0.0, 1.0)
			hub.rotation.z = lerpf(0.0, -0.11, u)
		if ht >= HALT_IMPACT_T and not bool(mill.impacted):
			_resolve_mill_open(game, st, mill, "shatter")

	if ht >= HALT_DUR:
		mill.halting = false
		_apply_halted_state(mill, game.mats, method)


static func _resolve_mill_open(game, st: Dictionary, mill: Dictionary, method: String) -> void:
	mill.impacted = true
	var impact := Vector3(SLUICE_X, 2.2, 0.0)
	var sluice: StaticBody3D = mill.get("sluice_gate")
	if is_instance_valid(sluice):
		sluice.collision_layer = 0
		if method == "shatter":
			sluice.hide()

	if method == "shatter":
		var splinters: Node3D = mill.get("splinters")
		if is_instance_valid(splinters):
			splinters.visible = true
		game._sound_at("collapse", impact, 0.9)
		game._sound_at("impact_deep", impact, 0.86)
		game._sound_at("resonance_wave", impact, 0.95)
		game._shockwave(impact, CRIMSON, 9.0)
		if game.get("camera_shake") is float:
			game.camera_shake = maxf(float(game.camera_shake), 0.6)
		for i in 12:
			var mat: Material = game.mats.brass if i % 3 == 0 else game.mats.iron
			var off := Vector3((float(i % 3) - 1.0) * 0.4, 0.5 + float(i % 4) * 0.7, (float(i % 5) - 2.0) * 0.9)
			var vel := Vector3(4.5 + float(i % 4) * 1.4, 2.4 + float(i % 3) * 1.5, (float(i % 5) - 2.0) * 1.9)
			game._debris_piece(impact + off, Vector3(0.3, 0.24, 0.4), mat, vel)

		# Axle-overload blast crushes any non-boss enemy standing in the Mill-Throat!
		var crushed_any := false
		for e_v: Variant in game.enemies.duplicate():
			if not is_instance_valid(e_v) or not (e_v is CharacterBody3D):
				continue
			var e := e_v as CharacterBody3D
			if bool(e.get_meta("boss", false)):
				continue
			var ep := e.global_position
			if ep.x >= 42.0 and ep.x <= 52.0 and absf(ep.z) <= 3.6 and ep.y < 4.5:
				game._damage_enemy(e, 340)
				crushed_any = true
		if crushed_any:
			_banner(game, "AXLE OVERLOAD CRUSH  •  VOICE-SILO BREACHED!", AMBER)
		else:
			_banner(game, "ACOUSTIC SLUICE SHATTERED  •  ENTER THE VOICE-SILO!", AMBER)

		# Never instant-kill the player if caught in the Mill-Throat: push safely aside + non-lethal bruise.
		if is_instance_valid(game.player):
			var p: Vector3 = game.player.global_position
			if p.x >= 42.5 and p.x <= 51.8 and absf(p.z) <= 3.3 and p.y < 3.4:
				game.player.global_position.x = 41.2
				var bruise := mini(18, maxi(0, int(game.hp) - 1))
				if bruise > 0:
					game._hurt(bruise, impact, CRIMSON)
				game._message("THROWN CLEAR OF THE SHATTERING SLUICE!", 2.4)

		game._story_event(
			"orchard_mill_halt_shatter",
			"THE BROKEN AXLE",
			"Both red governor pins parted at once. The Voice-Mill shuddered off its collar, tore open the Acoustic Sluice in a shower of brass reeds, and silenced the harvest gale.",
			"SLUICE SHATTERED  •  ENTER THE VOICE-SILO"
		)
	else:
		game._sound_at("gate_grind", impact, 0.92)
		game._sound_at("bell", impact, 0.95)
		game._shockwave(impact, TEAL, 6.8)
		# Clean counterweight brake preserves an intact flask at the open sluice!
		game._pickup(Vector3(53.0, 0.65, 0.0), "flask", "orchard_mill_clean_flask")
		if method == "ballast":
			game._story_event(
				"orchard_mill_halt_ballast",
				"A SILENT BRAKE",
				"Both millstone pans sank together. The flywheel brake bit smoothly, the colossal sails drifted to a halt, and the Acoustic Sluice lifted intact without breaking the voice-vessels inside.",
				"CLEAN BRAKE  •  BONUS FLASK AT THE SLUICE"
			)
		_banner(game, "VOICE-MILL HALTED  •  ENTER THE EAST VOICE-SILO!", TEAL)

	# Spawn East Voice-Silo ambush once the sluice opens.
	if not bool(st.get("mill_ambush", false)):
		_spawn_silo_ambush(game, st)


static func _step_shortcut_gate(mill: Dictionary, dt: float) -> void:
	if not bool(mill.gate_opening):
		return
	mill.gate_t = minf(1.0, float(mill.gate_t) + dt / 0.75)
	var gate: StaticBody3D = mill.get("shortcut_gate")
	if is_instance_valid(gate):
		var u := float(mill.gate_t)
		gate.position.y = lerpf(1.8, 5.5, 1.0 - (1.0 - u) * (1.0 - u))
	if float(mill.gate_t) >= 1.0:
		mill.gate_opening = false


# =============================================================================
# Actions & State Sync Helpers
# =============================================================================

static func _complete_mill(game, st: Dictionary, mill: Dictionary) -> void:
	st["mill_done"] = true
	st["mill_halted"] = true
	game._sound_at("bell", PAYOFF_POS, 0.84)
	game._sound_at("vo_chime_echo", PAYOFF_POS, 1.1)
	game._sound_at("resonance_wave", PAYOFF_POS, 1.05)
	game._shockwave(PAYOFF_POS + Vector3.UP * 1.6, BLOSSOM_FREED, 7.5)

	# Restore vitality & mana as the Orchard Heart-Tree payoff.
	game.hp = maxi(int(game.hp), int(game.max_hp))
	game.mana = int(game.max_mana)
	game.green_mana = int(game.max_mana)
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()

	_apply_freed_state(mill, game.mats)

	game._story_event(
		"orchard_mill_done",
		"THE FREED ORCHARD",
		"When the tuning loom parted its brass chord, the glass voice-vessels along the silo walls sang out at once. The stolen names rushed back through the copper pipes into the boughs outside. The South Cloister gate opens a sheltered path back to the west bridge.",
		"VOICES RESTORED  •  VITALITY RENEWED"
	)
	_banner(game, "VOICE-MILL SILENCED  •  UNBAR SOUTH CLOISTER SHORTCUT", TEAL)


static func _open_shortcut(game, st: Dictionary, mill: Dictionary) -> void:
	st["mill_shortcut"] = true
	var gate: StaticBody3D = mill.get("shortcut_gate")
	if is_instance_valid(gate):
		gate.collision_layer = 0
	var arm: Node3D = mill.get("shortcut_arm")
	if is_instance_valid(arm):
		arm.rotation.x = -0.75
	mill.gate_opening = true
	mill.gate_t = 0.0
	game._sound_at("iron_release", SHORTCUT_GATE_POS, 1.0)
	game._sound_at("gate_grind", SHORTCUT_GATE_POS, 0.92)
	_banner(game, "SOUTH CLOISTER SHORTCUT OPEN  •  SHELTERED ROUTE WEST", TEAL)


static func _recall_ballast(game, mill: Dictionary) -> void:
	var starts := [BALLAST_N_START, BALLAST_S_START]
	for i in mini(2, mill.crates.size()):
		var crate: RigidBody3D = mill.crates[i]
		if not is_instance_valid(crate):
			continue
		if game.held_body == crate and game.has_method("_toggle_grasp"):
			game._toggle_grasp()
		crate.linear_velocity = Vector3.ZERO
		crate.angular_velocity = Vector3.ZERO
		crate.global_position = starts[i]
		crate.sleeping = false
	mill.balance_t = 0.0
	game._sound_at("lever", RECALL_POS, 1.05)
	game._message("MILLSTONE BALLAST BLOCKS RETURNED TO FORECOURT", 2.2)


static func _apply_halted_state(mill: Dictionary, m: Dictionary, method: String) -> void:
	mill.sail_speed = 0.0
	var sluice: StaticBody3D = mill.get("sluice_gate")
	if is_instance_valid(sluice):
		sluice.collision_layer = 0
		if method == "shatter":
			sluice.hide()
		else:
			sluice.position.y = 8.4
	var splinters: Node3D = mill.get("splinters")
	if is_instance_valid(splinters):
		splinters.visible = (method == "shatter")
	var hub: Node3D = mill.get("sail_hub")
	if is_instance_valid(hub) and method == "shatter":
		hub.rotation.z = -0.11
	for i in 2:
		_hide_strut(mill, i)
		_set_pan_visual(mill, m, i, true)
		var lbl: Label3D = mill.pan_labels[i]
		if is_instance_valid(lbl):
			lbl.text = "MILL HALTED"


static func _apply_freed_state(mill: Dictionary, m: Dictionary) -> void:
	var loom_light: OmniLight3D = mill.get("loom_light")
	if is_instance_valid(loom_light):
		loom_light.light_color = BLOSSOM_FREED
		loom_light.light_energy = 4.2
	var loom_sign: Label3D = mill.get("loom_sign")
	if is_instance_valid(loom_sign):
		loom_sign.text = "HEART-TREE VOICES FREED"
		loom_sign.modulate = TEAL
	for bm_v: Variant in mill.blossom_meshes:
		if is_instance_valid(bm_v):
			(bm_v as MeshInstance3D).material_override = m.mana
	for bl_v: Variant in mill.blossom_lights:
		if is_instance_valid(bl_v):
			var l := bl_v as OmniLight3D
			l.light_color = BLOSSOM_FREED
			l.light_energy = 2.6
	for tube_v: Variant in mill.speaking_tubes:
		if is_instance_valid(tube_v):
			L.set_speaking_tube_active(tube_v as Node3D, true)


static func _check_entry_beat(game, mill: Dictionary) -> void:
	if bool(mill.entered) or not is_instance_valid(game.player):
		return
	var p: Vector3 = game.player.global_position
	if p.x >= X_MIN + 1.2 and p.x <= X_MAX - 1.0 and absf(p.z) <= 15.0:
		mill.entered = true
		game._story_event(
			"orchard_mill_enter",
			"THE VOICE-MILL",
			"A colossal timber windmill rises over the eastern orchard, copper pipes drinking voices straight from the boughs. Weight both Brake Pans with millstone ballast — or ride the galleries to shatter both red Governor Pins.",
			"THE VOICE-MILL  •  HALT THE HARVEST SAILS"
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


static func _set_pan_visual(mill: Dictionary, m: Dictionary, i: int, on: bool) -> void:
	var plate: MeshInstance3D = mill.pan_plates[i]
	if is_instance_valid(plate):
		plate.material_override = m.mana if on else m.dark
	var lbl: Label3D = mill.pan_labels[i]
	if is_instance_valid(lbl):
		lbl.text = "BRAKE WEIGHTED" if on else "BRAKE PAN  ·  LOAD BALLAST"
		lbl.modulate = TEAL if on else AMBER
	var conduit: Node3D = mill.pan_conduits[i]
	if is_instance_valid(conduit):
		L.set_floor_conduit_powered(conduit, on)


static func _hide_strut(mill: Dictionary, i: int) -> void:
	if i < mill.pin_struts.size() and is_instance_valid(mill.pin_struts[i]):
		(mill.pin_struts[i] as Node3D).visible = false


static func _in_wind_race(p: Vector3) -> bool:
	return p.x >= 25.5 and p.x <= 49.5 and absf(p.z) < 3.4 and p.y < 3.0


static func _player_in_mill(game) -> bool:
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
	var rail := L.box(root, "gallery_handrail", (a + b) * 0.5 + Vector3.UP * 0.98, Vector3(0.11, 0.13, length), m.brass)
	rail.rotation.y = atan2(span.x, span.z)
	var posts := maxi(1, ceili(length / 1.8))
	for i in range(posts + 1):
		L.box(root, "gallery_baluster", a.lerp(b, float(i) / float(posts)) + Vector3.UP * 0.49, Vector3(0.1, 0.98, 0.1), m.iron, false)


static func _brass_pipe(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.05:
		return
	var seg := L.cylinder(parent, "voice_pipe", (a + b) * 0.5, radius, length, mat, false, 8)
	var up := delta / length
	if absf(up.dot(Vector3.UP)) > 0.995:
		return
	var right := up.cross(Vector3.UP).normalized()
	var fwd := right.cross(up).normalized()
	seg.basis = Basis(right, up, fwd)


static func _build_gear(parent: Node3D, center: Vector3, radius: float, horizontal: bool, m: Dictionary) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = "mill_gear_wheel"
	wheel.position = center
	parent.add_child(wheel)
	var hub := L.cylinder(wheel, "gear_hub", Vector3.ZERO, radius * 0.26, 0.55, m.brass, false, 12)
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
