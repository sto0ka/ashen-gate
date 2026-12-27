extends RefCounted

## CHAPTER XIII — THE IRON PILGRIMAGE: steam diversion between engine and sleeper.
##
## "Whose ticket heats the car?" One steam supply feeds both the engine chapel
## forward and the sleeper carriage aft. A brass diverter valve beside the north
## sleeper bulkhead lets Caelen switch steam between "engine" (default) and
## "sleeper" at will, with no death timer and nobody dying of it.
##
## - WARM sleeper (freight_done and heat_to == "sleeper"): frost clears from the
##   panes, berth curtains part, the stove and wall radiators glow warm, and the
##   three passengers walk back to settle into their berths. Alone behind her
##   parted curtain, Sorrel speaks privately about what she saw at the Bellgate
##   booking window.
## - COLD sleeper (not warm): frost and rime coat the panes, berth curtains draw
##   shut, cold breath hangs in the air, and the three passengers walk up to the
##   north floor grate. Together they compare accounts, and Bram corrects Olla
##   about what lies forty yards past Hoarfrost Halt.
## - ENGINE side: head pressure gauge beside the firebox, twin firebox relief
##   plumes, and an east-flank relief flap that lifts and rattles under full
##   engine pressure (harmless) and falls quiet when steam is diverted to the sleeper.
##
## Persistent state (flat JSON-safe keys in ch13_iron):
##   heat_to    = "engine" | "sleeper"   (default "engine")
##   heat_heard = Array of "warm", "cold" (default [])
## Runtime nodes live only in root metadata under META_KEY with no cycles.

const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const L = preload("res://scripts/level_builder.gd")
const Dressing = preload("res://scripts/chapters/iron_dressing.gd")
const Trim = preload("res://scripts/chapters/cathedral_crossing.gd")

const CHAPTER := "ch13_iron"
const META_KEY := &"iron_heat"
const GROUP := "iron_heat"

const HEAT_VALUES := ["engine", "sleeper"]
const HEARD_VALUES := ["warm", "cold"]

# Sleeper interaction landmarks (all clear of the 1.4 m center aisle, stove,
# field radio, return mirror, and scripts/echoes/relay_bunks.gd).
const VALVE_POS := Vector3(3.15, 0.0, 1.35)
const VALVE_USE := Vector3(3.15, 0.0, 2.2)
const GRATE_POS := Vector3(-3.8, 0.0, 2.8)
const COLD_TALK_USE := Vector3(-2.4, 0.0, 3.8)
const WARM_TALK_POS := Vector3(-3.8, 0.0, 20.25)
const WARM_TALK_USE := Vector3(-2.2, 0.0, 21.1)

const VALVE_REACH := 2.25
const TALK_REACH := 2.75
const WALK_SPEED := 2.4
const LEAVE_DIST := 8.0

# Engine chapel feedback landmarks (inside x -6..6, z -64..-32, clear of
# firebox, witnesses, regulator, conductor, punch stand, and feed pipe hatch).
const ENGINE_GAUGE_POS := Vector3(-2.15, 2.35, -60.35)
const PLUME_L_POS := Vector3(-1.45, 3.05, -60.9)
const PLUME_R_POS := Vector3(1.45, 3.05, -60.9)
const VENT_PIPE_POS := Vector3(5.3, 1.05, -47.5)
const VENT_PERIOD := 5.2
const VENT_LIFT_T := 1.6

# Passenger polyline routes from warm berth (t = 0) to cold floor grate (t = len).
# Every segment skirts the existing benches without clipping and never stops in
# the central aisle (|x| <= 1.5).
const PASSENGERS := [
	{
		"id": "sorrel",
		"name": "SORREL",
		"height": 1.68,
		"coat": "4a3a4c",
		"scarf": "8a5248",
		"berth_z": 20.0,
		"berth_side": -1.0,
		"path": [
			Vector3(-3.8, 0.0, 20.25),
			Vector3(-3.8, 0.0, 21.15),
			Vector3(-1.85, 0.0, 21.15),
			Vector3(-1.85, 0.0, 4.1),
			Vector3(-4.7, 0.0, 3.2),
		],
	},
	{
		"id": "bram",
		"name": "BRAM",
		"height": 1.78,
		"coat": "3d463e",
		"scarf": "6e5a3e",
		"berth_z": 11.0,
		"berth_side": -1.0,
		"path": [
			Vector3(-3.8, 0.0, 11.25),
			Vector3(-3.8, 0.0, 12.15),
			Vector3(-1.85, 0.0, 12.15),
			Vector3(-1.85, 0.0, 1.75),
			Vector3(-3.7, 0.0, 1.75),
		],
	},
	{
		"id": "olla",
		"name": "OLLA",
		"height": 1.64,
		"coat": "4b3d34",
		"scarf": "586b7a",
		"berth_z": 11.0,
		"berth_side": 1.0,
		"path": [
			Vector3(3.8, 0.0, 11.25),
			Vector3(3.8, 0.0, 12.15),
			Vector3(1.85, 0.0, 12.15),
			Vector3(1.85, 0.0, 4.1),
			Vector3(-2.75, 0.0, 3.15),
		],
	},
]

const AMBER := Color("ffae52")
const FROST := Color("9fd2ff")
const STEAM := Color("d6eeff")
const BRASS := Color("e6be82")
const SORREL_COL := Color("e6c8a8")
const BRAM_COL := Color("c8d4c0")
const OLLA_COL := Color("d9c4d8")
const CAELEN_COL := Color("c8dcff")
const ILSE_COL := Color("e6d5ff")


# =============================================================================
# Public API
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"heat_to": "engine",
		"heat_heard": [],
	}


static func heat_to(st: Dictionary) -> String:
	var val := str(st.get("heat_to", "engine"))
	return val if HEAT_VALUES.has(val) else "engine"


static func is_sleeper_warm(st: Dictionary) -> bool:
	return bool(st.get("freight_done", false)) and heat_to(st) == "sleeper"


static func is_engine_full(st: Dictionary) -> bool:
	if not bool(st.get("freight_done", false)):
		return false
	if bool(st.get("engine_done", false)) and str(st.get("engine_choice", "")) == "burn":
		return false
	return heat_to(st) == "engine"


static func is_engine_live(st: Dictionary) -> bool:
	if not bool(st.get("freight_done", false)):
		return false
	return not (bool(st.get("engine_done", false)) and str(st.get("engine_choice", "")) == "burn")


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	var rt: Dictionary = game.level_root.get_meta(META_KEY)
	if not is_instance_valid(rt.get("holder")):
		return {}
	return rt


static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	_defaults(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()

	var holder := Node3D.new()
	holder.name = "IronHeat"
	root.add_child(holder)

	var warm := is_sleeper_warm(st)
	var m := _make_mats(game)
	var rt := {
		"holder": holder,
		"mats": m,
		"time": 0.0,
		"warm_t": 1.0 if warm else 0.0,
		"lever_t": 1.0 if heat_to(st) == "sleeper" else 0.0,
		"vent_t": 0.0,
		"vent_phase": 0,
		"talk_origin": Vector3.ZERO,
		"said": [],
		"actors": [],
		"curtains": [],
		"frost_panes": [],
		"rime_nodes": [],
		"radiator_lights": [],
		"plumes": [],
		"plume_particles": [],
	}
	root.set_meta(META_KEY, rt)

	_build_valve(holder, m, rt)
	_build_sleeper_pipes(holder, m, rt)
	_build_grate(holder, m, rt)
	_build_frost_and_curtains(holder, m, rt)
	_build_passengers(holder, m, rt, warm)
	_build_engine_feedback(holder, m, rt)
	_sync_all(game, st, rt, 0.0)


static func step(game, st: Dictionary, delta: float) -> void:
	if game == null or not is_instance_valid(game) or str(game.chapter_id) != CHAPTER:
		return
	var rt := runtime(game)
	if rt.is_empty() or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt

	# Smoothly blend sleeper warmth and valve handle angle.
	var target_warm := 1.0 if is_sleeper_warm(st) else 0.0
	var target_lever := 1.0 if heat_to(st) == "sleeper" else 0.0
	rt.warm_t = move_toward(float(rt.warm_t), target_warm, dt * 0.65)
	rt.lever_t = move_toward(float(rt.lever_t), target_lever, dt * 3.8)

	# Walk passengers physically along their polyline routes.
	_step_passengers(game, st, rt, dt)

	# Cancel sleeper conversation cleanly if the player leaves the car or walks away.
	var nar: Variant = game.get("narrative")
	if is_instance_valid(nar) and nar.has_method("is_group_live") and nar.is_group_live(GROUP):
		var origin: Vector3 = rt.get("talk_origin", Vector3.ZERO)
		var p := _player_pos(game)
		if p.z < 0.0 or _flat_dist(p, origin) > LEAVE_DIST:
			nar.cancel_group(GROUP)

	# Step the engine chapel's relief flap.
	_step_vent(game, st, rt, dt)

	# Update visuals across sleeper and engine car.
	_sync_all(game, st, rt, dt)


static func interact(game, use := false) -> String:
	if game == null or not is_instance_valid(game) or str(game.chapter_id) != CHAPTER:
		return ""
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var p := _player_pos(game)
	if p.z < -0.5 or absf(p.y) > 2.2:
		return ""

	var st: Dictionary = game._state()
	_defaults(st)

	# 1. Steam diverter valve beside the north sleeper doorway.
	if _flat_dist(p, VALVE_POS) < VALVE_REACH:
		var dest := "sleeper" if heat_to(st) == "engine" else "engine"
		if use:
			_toggle_valve(game, st, rt, dest)
		if not bool(st.get("freight_done", false)):
			return "[ E ] SET STEAM VALVE TO " + dest.to_upper() + "  •  NO PRESSURE YET"
		return "[ E ] DIVERT STEAM TO " + dest.to_upper()

	# Prevent restarting a live conversation mid-speech.
	var nar: Variant = game.get("narrative")
	var talking: bool = is_instance_valid(nar) and nar.has_method("is_group_live") and nar.is_group_live(GROUP)

	var warm := is_sleeper_warm(st)

	# 2. Warm sleeper: private berth conversation with Sorrel.
	if warm and _flat_dist(p, WARM_TALK_POS) < TALK_REACH:
		if not _actor_at_berth(rt, "sorrel"):
			return "SHE IS RETURNING TO HER BERTH"
		if talking:
			return "LISTENING"
		if use:
			_talk_warm(game, st, rt)
		if bool(st.get("engine_done", false)):
			return "[ E ] SPEAK WITH THE PASSENGER"
		var heard: Array = st.heat_heard
		return "[ E ] SPEAK AGAIN WITH THE CLERK" if heard.has("warm") else "[ E ] SPEAK QUIETLY AT THE PARTED CURTAIN"

	# 3. Cold sleeper: group corroboration around the north floor grate.
	if not warm and _flat_dist(p, GRATE_POS) < TALK_REACH:
		if not _all_at_grate(rt):
			return "PASSENGERS GATHERING AT THE GRATE"
		if talking:
			return "LISTENING"
		if use:
			_talk_cold(game, st, rt)
		if bool(st.get("engine_done", false)):
			return "[ E ] SPEAK AT THE STEAM GRATE"
		var heard: Array = st.heat_heard
		return "[ E ] LISTEN AGAIN AT THE GRATE" if heard.has("cold") else "[ E ] LISTEN AT THE STEAM GRATE"

	return ""


# =============================================================================
# State & Helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var val := str(st.get("heat_to", "engine"))
	st["heat_to"] = val if HEAT_VALUES.has(val) else "engine"
	var clean: Array = []
	var raw: Variant = st.get("heat_heard", [])
	if raw is Array:
		for item: Variant in raw:
			var s := str(item)
			if HEARD_VALUES.has(s) and not clean.has(s):
				clean.append(s)
	st["heat_heard"] = clean


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _player_pos(game) -> Vector3:
	var pl: Variant = game.get("player")
	if pl is Node3D and is_instance_valid(pl):
		return (pl as Node3D).global_position
	return Vector3(0.0, -100.0, 0.0)


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _reduced_motion(game) -> bool:
	var settings: Variant = game.get("settings")
	return settings is Dictionary and bool((settings as Dictionary).get("reduced_motion", false))


static func _reduced_effects(game) -> bool:
	var settings: Variant = game.get("settings")
	return settings is Dictionary and bool((settings as Dictionary).get("reduced_effects", false))


static func _heart(game) -> String:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get("ch5_orchard") is Dictionary:
		return str(((states as Dictionary)["ch5_orchard"] as Dictionary).get("heart_choice", ""))
	return ""


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats if game != null and game.get("mats") is Dictionary else {}
	var frost_pane := StandardMaterial3D.new()
	frost_pane.albedo_color = Color(0.80, 0.91, 1.0, 0.5)
	frost_pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost_pane.roughness = 0.25
	frost_pane.emission_enabled = true
	frost_pane.emission = Color("8cc2f0")
	frost_pane.emission_energy_multiplier = 0.45
	frost_pane.cull_mode = BaseMaterial3D.CULL_DISABLED

	var frost_look := ShaderMaterial.new()
	frost_look.shader = preload("res://shaders/iron_frost.gdshader")

	var rime := StandardMaterial3D.new()
	rime.albedo_color = Color("d8eeff")
	rime.roughness = 0.2
	rime.emission_enabled = true
	rime.emission = Color("96c8f2")
	rime.emission_energy_multiplier = 0.5

	var breath := ShaderMaterial.new()
	breath.shader = preload("res://shaders/iron_breath.gdshader")

	var curtain_cloth := StandardMaterial3D.new()
	curtain_cloth.albedo_color = Color("5e282d")
	curtain_cloth.roughness = 0.95
	curtain_cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var curtain := StandardMaterial3D.new()
	curtain.albedo_color = Color("5e282d")
	curtain.roughness = 0.92

	var red_handle := StandardMaterial3D.new()
	red_handle.albedo_color = Color("b5392c")
	red_handle.roughness = 0.45
	red_handle.metallic = 0.3

	var dial_face := StandardMaterial3D.new()
	dial_face.albedo_color = Color("efe4cc")
	dial_face.roughness = 0.7

	var engine_lamp := StandardMaterial3D.new()
	engine_lamp.albedo_color = AMBER
	engine_lamp.emission_enabled = true
	engine_lamp.emission = AMBER
	engine_lamp.emission_energy_multiplier = 2.4

	var sleeper_lamp := StandardMaterial3D.new()
	sleeper_lamp.albedo_color = AMBER
	sleeper_lamp.emission_enabled = true
	sleeper_lamp.emission = AMBER
	sleeper_lamp.emission_energy_multiplier = 0.0

	var warning_lamp := StandardMaterial3D.new()
	warning_lamp.albedo_color = Color("ff6e30")
	warning_lamp.emission_enabled = true
	warning_lamp.emission = Color("ff6e30")
	warning_lamp.emission_energy_multiplier = 0.0

	var steam_cone := StandardMaterial3D.new()
	steam_cone.albedo_color = Color(0.88, 0.96, 1.0, 0.28)
	steam_cone.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_cone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_cone.cull_mode = BaseMaterial3D.CULL_DISABLED

	var plume_mat := StandardMaterial3D.new()
	plume_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.30)
	plume_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plume_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("d8b89a")
	skin.roughness = 0.85

	var dark_iron := StandardMaterial3D.new()
	dark_iron.albedo_color = Color("2b2f38")
	dark_iron.metallic = 0.75
	dark_iron.roughness = 0.48

	return {
		"iron": gm.get("iron", dark_iron),
		"dark_iron": dark_iron,
		"brass": gm.get("brass", _solid(BRASS, 0.8, 0.3)),
		"copper": gm.get("copper", _solid(Color("b66c44"), 0.8, 0.35)),
		"timber": gm.get("timber", _solid(Color("7a5b44"), 0.0, 0.85)),
		"dark": gm.get("dark", _solid(Color("22242a"), 0.0, 0.8)),
		"frost_pane": frost_pane,
		"frost_look": frost_look,
		"rime": rime,
		"breath": breath,
		"curtain": curtain,
		"curtain_cloth": curtain_cloth,
		"red_handle": red_handle,
		"dial_face": dial_face,
		"engine_lamp": engine_lamp,
		"sleeper_lamp": sleeper_lamp,
		"warning_lamp": warning_lamp,
		"steam_cone": steam_cone,
		"plume_mat": plume_mat,
		"skin": skin,
	}


static func _solid(color: Color, metal := 0.0, rough := 0.8) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = color
	mt.metallic = metal
	mt.roughness = rough
	return mt


static func _sphere(parent: Node3D, n: String, pos: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, col: Color, size := 34, px := 0.0048) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.rotation.y = rot_y
	lb.font_size = size
	lb.pixel_size = px
	lb.modulate = col
	lb.outline_size = 7
	parent.add_child(lb)
	return lb


static func _omni(parent: Node3D, pos: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = col
	lt.light_energy = energy
	lt.omni_range = reach
	lt.shadow_enabled = false
	parent.add_child(lt)
	return lt


# =============================================================================
# Builders — Sleeper Valve, Pipes, Grate, Frost, Curtains, Passengers
# =============================================================================

static func _build_valve(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var p := VALVE_POS
	# Solid pedestal tucked against the east north bulkhead (x 2.67..3.63, z 0.62..1.48).
	L.box(holder, "heat_valve_base", Vector3(p.x, 0.55, 1.05), Vector3(0.95, 1.1, 0.85), m.dark_iron, true)
	L.box(holder, "heat_valve_plate", Vector3(p.x, 1.13, 1.05), Vector3(1.02, 0.08, 0.92), m.brass, false)
	L.cylinder(holder, "heat_valve_drum", Vector3(p.x, 1.48, 1.05), 0.34, 0.62, m.copper, false, 14)

	# Forward branch piercing the north bulkhead toward the boiler and engine car.
	L.cylinder(holder, "branch_engine_v", Vector3(p.x, 2.05, 0.82), 0.12, 1.1, m.copper, false, 10)
	var eng_h := L.cylinder(holder, "branch_engine_h", Vector3(p.x, 2.55, 0.52), 0.12, 0.72, m.copper, false, 10)
	eng_h.rotation.x = PI * 0.5
	L.cylinder(holder, "branch_engine_lamp", Vector3(p.x - 0.36, 2.25, 1.02), 0.11, 0.22, m.engine_lamp, false, 10)
	rt.engine_branch_light = _omni(holder, Vector3(p.x - 0.4, 2.25, 1.35), AMBER, 1.4, 4.2)

	# Aft branch running east to the sleeper wall radiator main.
	var slp_h := L.cylinder(holder, "branch_sleeper_h", Vector3(p.x + 1.15, 1.45, 0.95), 0.11, 2.3, m.copper, false, 10)
	slp_h.rotation.z = PI * 0.5
	L.cylinder(holder, "branch_sleeper_lamp", Vector3(p.x + 0.42, 1.72, 1.05), 0.11, 0.22, m.sleeper_lamp, false, 10)
	rt.sleeper_branch_light = _omni(holder, Vector3(p.x + 0.45, 1.72, 1.4), AMBER, 0.0, 4.2)

	# Rotating diverter handle on the south face (+Z) of the drum.
	var pivot := Node3D.new()
	pivot.name = "heat_valve_lever"
	pivot.position = Vector3(p.x, 1.48, 1.42)
	holder.add_child(pivot)
	L.cylinder(pivot, "lever_hub", Vector3.ZERO, 0.12, 0.14, m.brass, false, 10).rotation.x = PI * 0.5
	L.box(pivot, "lever_arm", Vector3(0.0, 0.36, 0.04), Vector3(0.08, 0.72, 0.08), m.brass, false)
	L.cylinder(pivot, "lever_grip", Vector3(0.0, 0.74, 0.04), 0.09, 0.26, m.red_handle, false, 10).rotation.z = PI * 0.5
	rt.valve_lever = pivot

	# Small pressure dial beside the lever.
	var dial := L.cylinder(holder, "valve_dial", Vector3(p.x, 1.98, 1.34), 0.24, 0.05, m.dial_face, false, 14)
	dial.rotation.x = PI * 0.5
	var needle := Node3D.new()
	needle.position = Vector3(p.x, 1.98, 1.38)
	holder.add_child(needle)
	L.box(needle, "valve_needle", Vector3(0.0, 0.09, 0.0), Vector3(0.03, 0.19, 0.02), m.red_handle, false)
	rt.valve_needle = needle

	# Clear plaque and live route readout facing down the sleeper car (+Z), clear of pipes.
	_label(holder, Vector3(p.x, 2.86, 1.48), 0.0, "STEAM DIVERTER", BRASS, 34, 0.0046)
	rt.valve_status = _label(holder, Vector3(p.x, 2.56, 1.48), 0.0, "TO ENGINE", AMBER, 28, 0.0044)
	# Sits in front of the lever grip's sweep at full left (grip front z 1.55).
	_label(holder, Vector3(p.x - 0.58, 1.98, 1.60), 0.0, "ENGINE", STEAM, 22, 0.0038)
	_label(holder, Vector3(p.x + 0.62, 1.38, 1.48), 0.0, "SLEEPER", AMBER, 22, 0.0038)

	# Valve steam hiss particles (triggered when switched with steam up).
	var puff := L.add_steam_jet(holder, Vector3(p.x, 1.75, 1.25), Vector3(0.0, 1.0, 0.3), Color(0.85, 0.94, 1.0, 0.5))
	puff.emitting = false
	puff.one_shot = true
	rt.valve_puff = puff


static func _build_sleeper_pipes(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# East radiator steam main running along the side sill from the valve to the stove and beyond.
	var east_pipe := L.cylinder(holder, "sleeper_steam_east", Vector3(5.52, 0.96, 15.0), 0.075, 28.0, m.copper, false, 10)
	east_pipe.rotation.x = PI * 0.5
	var west_pipe := L.cylinder(holder, "sleeper_steam_west", Vector3(-5.52, 0.96, 15.0), 0.075, 28.0, m.copper, false, 10)
	west_pipe.rotation.x = PI * 0.5
	# Subtle overhead crossover connecting east and west mains against the north lintel (high at y = 4.6).
	var cross := L.cylinder(holder, "sleeper_steam_cross", Vector3(0.0, 4.65, 0.52), 0.07, 11.1, m.copper, false, 8)
	cross.rotation.z = PI * 0.5
	for side: float in [-1.0, 1.0]:
		L.cylinder(holder, "sleeper_riser", Vector3(side * 5.52, 2.8, 0.52), 0.07, 3.7, m.copper, false, 8)
	# Warm radiator accent lights along the sleeper bays (bright when warm, cold blue when cold).
	for z: float in [11.0, 20.0]:
		rt.radiator_lights.append(_omni(holder, Vector3(-4.2, 1.65, z + 0.4), AMBER, 0.0, 6.2))
	rt.radiator_lights.append(_omni(holder, Vector3(4.2, 1.65, 11.4), AMBER, 0.0, 6.2))
	rt.cold_wash = _omni(holder, Vector3(-1.0, 3.2, 14.0), FROST, 1.3, 18.0)


static func _build_grate(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var g := GRATE_POS
	# Flush non-solid brass-and-iron floor duct grate at the north-west end of the sleeper.
	L.box(holder, "grate_frame", g + Vector3(0.0, 0.02, 0.0), Vector3(1.68, 0.04, 1.68), m.brass, false)
	L.box(holder, "grate_pit", g + Vector3(0.0, 0.025, 0.0), Vector3(1.48, 0.03, 1.48), m.dark, false)
	for i in 7:
		var offset := -0.6 + float(i) * 0.2
		L.box(holder, "grate_bar_%d" % i, g + Vector3(offset, 0.04, 0.0), Vector3(0.06, 0.03, 1.46), m.dark_iron, false)
	# Faint draft rising up through the floor grate when the car is cold.
	var mist := L.add_steam_jet(holder, g + Vector3(0.0, 0.08, 0.0), Vector3.UP, Color(0.76, 0.89, 1.0, 0.34))
	mist.amount = 18
	rt.grate_mist = mist
	rt.grate_light = _omni(holder, g + Vector3(0.0, 0.55, 0.0), FROST, 0.9, 4.5)


static func _build_frost_and_curtains(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Frosted pane sheets and jagged rime strips just inside the sleeper windows (non-solid).
	for side: float in [-1.0, 1.0]:
		var px := side * 5.64
		for z: float in [4.0, 12.0, 20.0, 28.0]:
			var pane := L.box(holder, "frost_pane", Vector3(px, 1.95, z), Vector3(0.03, 1.8, 7.6), m.frost_pane, false)
			(pane.get_child(0) as MeshInstance3D).material_override = m.frost_look
			rt.frost_panes.append(pane)
		# Sculpted rime-ice crystals protruding inward along the sills and mullions (shape change, not only hue).
		for i in 8:
			var rz := 3.0 + float(i) * 3.8
			var rime := L.cone(holder, "rime_spike", Vector3(side * 5.52, 1.18, rz), 0.18, 0.02, 0.55, m.rime, 5)
			rime.rotation.z = side * 0.35
			rt.rime_nodes.append(rime)

	# Parting privacy curtains for the three occupied berths (non-solid).
	for spec: Dictionary in PASSENGERS:
		var side: float = float(spec.berth_side)
		var bz: float = float(spec.berth_z)
		var cz := bz + 0.58
		# Brass curtain rod and end posts spanning the berth width (x = side * 2.34 .. side * 5.64).
		var rod := L.cylinder(holder, "curtain_rod_" + str(spec.id), Vector3(side * 4.0, 2.36, cz), 0.03, 3.32, m.brass, false, 8)
		rod.rotation.z = PI * 0.5
		L.cylinder(holder, "curtain_post_in_" + str(spec.id), Vector3(side * 2.34, 1.2, cz), 0.032, 2.4, m.brass, false, 8)
		L.cylinder(holder, "curtain_post_out_" + str(spec.id), Vector3(side * 5.64, 1.2, cz), 0.032, 2.4, m.brass, false, 8)
		var inner_panel := L.box(holder, "curtain_in_" + str(spec.id), Vector3(side * 3.18, 1.44, cz), Vector3(1.62, 1.82, 0.06), m.curtain, false)
		var outer_panel := L.box(holder, "curtain_out_" + str(spec.id), Vector3(side * 4.82, 1.44, cz), Vector3(1.62, 1.82, 0.06), m.curtain, false)
		for panel: Node3D in [inner_panel, outer_panel]:
			var cloth := panel.get_child(0) as MeshInstance3D
			cloth.mesh = Dressing.pleats(Vector2(1.62, 1.82))
			cloth.material_override = m.curtain_cloth
		rt.curtains.append({
			"id": str(spec.id),
			"side": side,
			"z": cz,
			"inner": inner_panel,
			"outer": outer_panel,
		})


static func _build_passengers(holder: Node3D, m: Dictionary, rt: Dictionary, warm: bool) -> void:
	for spec: Dictionary in PASSENGERS:
		var path: Array = spec.path
		var seg_lens: Array = []
		var total_len := 0.0
		for i in path.size() - 1:
			var d := (path[i] as Vector3).distance_to(path[i + 1] as Vector3)
			seg_lens.append(d)
			total_len += d

		var coat_mat := _solid(Color(str(spec.coat)), 0.0, 0.88)
		var scarf_mat := _solid(Color(str(spec.scarf)), 0.0, 0.9)
		var h: float = float(spec.height)

		var root_node := Node3D.new()
		root_node.name = "Passenger_" + str(spec.id)
		holder.add_child(root_node)

		var body := Node3D.new()
		body.name = "body"
		root_node.add_child(body)

		var coat := _sphere(body, "coat", Vector3.UP * h * 0.55, h * 0.18, coat_mat)
		coat.scale = Vector3(0.92, 1.6, 0.74)
		L.cylinder(body, "hem", Vector3.UP * h * 0.36, h * 0.155, h * 0.24, coat_mat, false, 10)
		L.cylinder(body, "belt", Vector3.UP * h * 0.52, h * 0.145, h * 0.05, m.dark_iron, false, 10)
		var face_y := h * 0.88
		_sphere(body, "hood", Vector3(0.0, face_y + 0.03, -h * 0.045), h * 0.128, coat_mat)
		_sphere(body, "face", Vector3(0.0, face_y, h * 0.055), h * 0.088, m.skin)
		L.cylinder(body, "scarf", Vector3(0.0, face_y - h * 0.068, 0.0), h * 0.132, h * 0.072, scarf_mat, false, 10)

		var arms: Array = []
		var legs: Array = []
		for s: int in [-1, 1]:
			_sphere(body, "eye", Vector3(s * 0.034 * h, face_y + 0.012 * h, 0.135 * h), h * 0.011, m.dark_iron)
			var arm_pivot := Node3D.new()
			arm_pivot.position = Vector3(s * 0.165 * h, 0.72 * h, 0.0)
			body.add_child(arm_pivot)
			L.cylinder(arm_pivot, "sleeve", Vector3(0.0, -0.14 * h, 0.04 * h), h * 0.056, h * 0.30, coat_mat, false, 8)
			_sphere(arm_pivot, "glove", Vector3(0.0, -0.29 * h, 0.08 * h), h * 0.05, m.dark_iron)
			arms.append(arm_pivot)

			var leg_pivot := Node3D.new()
			leg_pivot.position = Vector3(s * 0.075 * h, 0.32 * h, 0.0)
			body.add_child(leg_pivot)
			L.cylinder(leg_pivot, "boot", Vector3(0.0, -0.16 * h, 0.0), h * 0.065, h * 0.32, m.dark_iron, false, 8)
			legs.append(leg_pivot)

		# Visible cold breath puff in front of the face (shown only when cold).
		var breath := _sphere(body, "breath", Vector3(0.0, face_y - 0.02, 0.24), 0.09, m.breath)
		breath.scale = Vector3(1.1, 0.75, 1.4)

		preload("res://scripts/cast.gd").swap(body, str(spec.id), h * 1.04, ["breath"])

		var start_t := 0.0 if warm else total_len
		var actor := {
			"id": str(spec.id),
			"node": root_node,
			"body": body,
			"arms": arms,
			"legs": legs,
			"breath": breath,
			"path": path,
			"seg_lens": seg_lens,
			"total_len": total_len,
			"route_t": start_t,
			"walk_dir": 1.0,
			"walk_phase": 0.0,
			"walking": false,
		}
		_apply_actor_transform(actor, 0.0, false)
		rt.actors.append(actor)


# =============================================================================
# Builders — Engine Chapel Side Feedback (Gauge, Plumes, Relief Vent Hazard)
# =============================================================================

static func _build_engine_feedback(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# 1. Head Pressure Gauge beside the west cheek of the firebox, facing +Z down the chapel.
	var gp := ENGINE_GAUGE_POS
	L.cylinder(holder, "engine_gauge_pipe", Vector3(gp.x, gp.y * 0.5, gp.z - 0.16), 0.07, gp.y, m.copper, false, 10)
	var bezel := L.cylinder(holder, "engine_gauge_bezel", gp, 0.52, 0.12, m.brass, false, 18)
	bezel.rotation.x = PI * 0.5
	var face := L.cylinder(holder, "engine_gauge_face", gp + Vector3(0.0, 0.0, 0.04), 0.45, 0.06, m.dial_face, false, 18)
	face.rotation.x = PI * 0.5
	# High-pressure red arc strip at the top-right of the dial face.
	L.box(holder, "engine_gauge_redzone", gp + Vector3(0.24, 0.2, 0.08), Vector3(0.22, 0.1, 0.02), m.red_handle, false).rotation.z = -0.55
	var needle := Node3D.new()
	needle.name = "engine_gauge_needle"
	needle.position = gp + Vector3(0.0, 0.0, 0.09)
	holder.add_child(needle)
	L.box(needle, "needle_bar", Vector3(0.0, 0.18, 0.0), Vector3(0.04, 0.36, 0.02), m.red_handle, false)
	rt.engine_needle = needle
	rt.engine_gauge_light = _omni(holder, gp + Vector3(0.0, 0.55, 0.65), AMBER, 1.15, 5.0)
	rt.engine_gauge_label = _label(holder, gp + Vector3(0.0, 0.82, 0.22), 0.0, "HEAD PRESSURE\nFULL STEAM", AMBER, 30, 0.0046)

	# 2. Twin firebox relief stacks and billowing plumes above the firebox altar.
	for pos: Vector3 in [PLUME_L_POS, PLUME_R_POS]:
		L.cylinder(holder, "relief_stack", pos - Vector3(0.0, 0.18, 0.0), 0.14, 0.45, m.brass, false, 10)
		var plume_root := Node3D.new()
		plume_root.position = pos + Vector3(0.0, 0.1, 0.0)
		holder.add_child(plume_root)
		var cone := L.cone(plume_root, "plume_cone", Vector3(0.0, 0.65, 0.0), 0.14, 0.46, 1.3, m.plume_mat, 10)
		var puff := _sphere(plume_root, "plume_cap", Vector3(0.0, 1.35, 0.0), 0.42, m.plume_mat)
		puff.scale = Vector3(1.0, 0.72, 1.0)
		rt.plumes.append({"root": plume_root, "cone": cone, "cap": puff})
		var jet := L.add_steam_jet(holder, pos + Vector3(0.0, 0.12, 0.0), Vector3.UP, Color(0.88, 0.94, 1.0, 0.48))
		jet.amount = 22
		rt.plume_particles.append(jet)

	# 3. East-wall pressure relief standpipe with a rattling flap (no hazard).
	var vp := VENT_PIPE_POS
	L.cylinder(holder, "vent_standpipe", Vector3(vp.x, 0.95, vp.z), 0.18, 1.9, m.copper, false, 12)
	var nozzle := L.cylinder(holder, "vent_nozzle", Vector3(vp.x - 0.25, vp.y, vp.z), 0.16, 0.46, m.brass, false, 12)
	nozzle.rotation.z = PI * 0.5
	var flap := Node3D.new()
	flap.name = "vent_flap"
	flap.position = Vector3(vp.x - 0.48, vp.y + 0.14, vp.z)
	holder.add_child(flap)
	L.box(flap, "flap_plate", Vector3(0.0, -0.14, 0.0), Vector3(0.04, 0.28, 0.28), m.red_handle, false)
	rt.vent_flap = flap

	L.cylinder(holder, "vent_warning_lamp", Vector3(vp.x - 0.08, 1.98, vp.z), 0.12, 0.24, m.warning_lamp, false, 10)
	rt.vent_light = _omni(holder, Vector3(vp.x - 0.55, 1.85, vp.z), Color("ff7638"), 0.0, 6.0)
	_label(holder, Vector3(vp.x - 0.18, 2.38, vp.z), -PI * 0.5, "RELIEF VENT", AMBER, 26, 0.0044)

	# Visible horizontal steam blast shooting west from the nozzle (soft core + billowing puffs).
	var jet_mesh := Node3D.new()
	jet_mesh.name = "vent_jet_mesh"
	jet_mesh.position = Vector3(vp.x - 0.48, vp.y, vp.z)
	holder.add_child(jet_mesh)
	var blast := L.cone(jet_mesh, "vent_blast", Vector3(-1.85, 0.0, 0.0), 0.14, 0.46, 3.7, m.steam_cone, 10)
	blast.rotation.z = PI * 0.5
	for i in 4:
		var puff_x := -0.7 - float(i) * 1.05
		var puff_r := 0.28 + float(i) * 0.13
		var sp := _sphere(jet_mesh, "vent_puff_%d" % i, Vector3(puff_x, 0.0, 0.0), puff_r, m.steam_cone)
		sp.scale = Vector3(1.5, 0.9, 0.9)
	jet_mesh.visible = false
	rt.vent_jet_mesh = jet_mesh



# =============================================================================
# Actions & Conversations
# =============================================================================

static func _toggle_valve(game, st: Dictionary, rt: Dictionary, dest: String) -> void:
	st["heat_to"] = dest
	var nar: Variant = game.get("narrative")
	if is_instance_valid(nar) and nar.has_method("cancel_group"):
		nar.cancel_group(GROUP)
	var lit := bool(st.get("freight_done", false))
	if lit:
		game._sound_at("lever", VALVE_POS + Vector3.UP * 1.4, 0.95)
		game._sound_at("steam_ram", VALVE_POS + Vector3.UP * 1.6, 0.85 if dest == "sleeper" else 1.15)
		var puff: GPUParticles3D = rt.get("valve_puff")
		if is_instance_valid(puff) and not _reduced_effects(game):
			puff.restart()
			puff.emitting = true
		if dest == "sleeper":
			game._message("STEAM DIVERTED TO SLEEPER  •  HEAD PRESSURE DROPS", 3.2)
		else:
			game._message("STEAM DIVERTED TO ENGINE  •  SLEEPER RUNS COLD", 3.2)
	else:
		game._sound_at("key_turn", VALVE_POS + Vector3.UP * 1.4, 0.9)
		game._message("VALVE SET TO " + dest.to_upper() + "  •  NO STEAM YET", 2.6)
	_sync_all(game, st, rt, 0.0)


static func _talk_warm(game, st: Dictionary, rt: Dictionary) -> void:
	rt.talk_origin = WARM_TALK_POS
	if bool(st.get("engine_done", false)):
		if str(st.get("engine_choice", "")) == "ride":
			_play(game, rt, [
				{"speaker": "SORREL", "line": "The Conductor came through with his pencil. My ticket is struck clean across. First time I have seen a Master's voucher used.", "duration": 5.0, "color": SORREL_COL},
			])
		else:
			_play(game, rt, [
				{"speaker": "SORREL", "line": "Look at the card in my hand. Nothing left on it at all. Not even the Bellgate stamp.", "duration": 4.6, "color": SORREL_COL},
			])
		return

	var heard: Array = st.heat_heard
	var first := not heard.has("warm")
	if first:
		heard.append("warm")
		st["heat_heard"] = heard
		var lines: Array = [
			{"speaker": "SORREL", "line": "Keep your voice down. The old platelayer thinks I'm a pilgrim like the rest of them.", "duration": 4.4, "color": SORREL_COL},
			{"speaker": "SORREL", "line": "I worked the booking window at Bellgate for four winters. The Conductor never punched a family's ticket until after Hoarfrost Halt.", "duration": 5.2, "color": SORREL_COL},
			{"speaker": "SORREL", "line": "When a car came back south on the Tuesday mail, the blankets were still warm, the racks still full, and the brass manifest box weighed less by one plate per berth.", "duration": 5.8, "color": SORREL_COL},
			{"speaker": "SORREL", "line": "One Master's voucher on the ledger used to clear a whole carriage at the Halt. We kept a stamp for it. Nobody ever brought one.", "duration": 5.2, "color": SORREL_COL},
		]
		if _heart(game) == "caelen":
			lines.append({"speaker": "ILSE", "line": "He touched his coat pocket. He has one of those vouchers, miss.", "duration": 3.8, "color": ILSE_COL})
		else:
			lines.append({"speaker": "CAELEN", "line": "One Master's voucher clears the carriage.", "duration": 3.2, "color": CAELEN_COL})
		_play(game, rt, lines)
		if game.has_method("_story_event"):
			game._story_event(
				"iron_heat_warm",
				"THE BOOKING WINDOW",
				"With steam in the sleeper the frost came off the panes and the clerk in the third berth drew her curtain back. Four winters at the Bellgate window, she said. Cars came back south with warm blankets, full racks, and one brass manifest plate missing per berth. A single Master's voucher used to clear a whole carriage at Hoarfrost Halt, if anyone ever brought one.",
				"THE BOOKING WINDOW  •  JOURNAL"
			)
	else:
		_play(game, rt, [
			{"speaker": "SORREL", "line": "One Master's voucher clears a whole carriage at Hoarfrost Halt. Keep it out of sight until you reach the engine.", "duration": 4.8, "color": SORREL_COL},
		])


static func _talk_cold(game, st: Dictionary, rt: Dictionary) -> void:
	rt.talk_origin = GRATE_POS
	game._sound_at("valve_breath", GRATE_POS + Vector3.UP, 0.8)
	if bool(st.get("engine_done", false)):
		if str(st.get("engine_choice", "")) == "ride":
			_play(game, rt, [
				{"speaker": "BRAM", "line": "We are slowing for the Halt. Every ticket in this car has a pencil line through it now.", "duration": 4.6, "color": BRAM_COL},
			])
		else:
			_play(game, rt, [
				{"speaker": "BRAM", "line": "The pipes went quiet under our boots. Whatever was breathing down the line just let go.", "duration": 4.8, "color": BRAM_COL},
			])
		return

	var heard: Array = st.heat_heard
	var first := not heard.has("cold")
	if first:
		heard.append("cold")
		st["heat_heard"] = heard
		_play(game, rt, [
			{"speaker": "OLLA", "line": "My brother took the winter train three years back. Sent a card from the Pilgrim Stair saying the snow stopped there and his debt was paid.", "duration": 5.4, "color": OLLA_COL},
			{"speaker": "BRAM", "line": "No, missus. I laid sleepers north of Hoarfrost for twelve years. There is no Pilgrim Stair. The track ends in a snow-shed forty yards past the Halt, right over a warm vent in the ice.", "duration": 6.0, "color": BRAM_COL},
			{"speaker": "OLLA", "line": "Then whose handwriting was on his card?", "duration": 3.0, "color": OLLA_COL},
			{"speaker": "BRAM", "line": "Same hand as the timetable. Feel the floor grate under your boots. That draught isn't coal smoke. Something down the line breathes back up the pipes, and it only chokes if a ticket hits the firebox instead of the punch.", "duration": 6.4, "color": BRAM_COL},
			{"speaker": "SORREL", "line": "He's right about the shed. My cousin waited at the Halt three Tuesdays running. The train went past it full, and came back down the grade before dawn with every blind pulled.", "duration": 5.8, "color": SORREL_COL},
		])
		if game.has_method("_story_event"):
			game._story_event(
				"iron_heat_cold",
				"FORTY YARDS PAST THE HALT",
				"With the sleeper cold they gathered over the north floor grate. A woman spoke of a postcard from the Pilgrim Stair. An old platelayer corrected her: there is no Stair. Forty yards past Hoarfrost Halt the rails end in a snow-shed over a warm vent in the ice. The breath in the pipes comes up from down there.",
				"FORTY YARDS PAST THE HALT  •  JOURNAL"
			)
	else:
		_play(game, rt, [
			{"speaker": "BRAM", "line": "Forty yards past Hoarfrost Halt. Track ends in a shed over a warm vent in the ice.", "duration": 4.4, "color": BRAM_COL},
			{"speaker": "OLLA", "line": "And the cars come back down before dawn with every blind pulled.", "duration": 3.8, "color": OLLA_COL},
		])


static func _play(game, rt: Dictionary, lines: Array) -> void:
	for entry: Variant in lines:
		if entry is Dictionary:
			(rt.said as Array).append([str(entry.get("speaker", "")), str(entry.get("line", ""))])
	var nar: Variant = game.get("narrative")
	if is_instance_valid(nar) and nar.has_method("play_sequence"):
		nar.cancel_group(GROUP)
		nar.play_sequence(lines, GROUP)


# =============================================================================
# Runtime — Walking Passengers & Engine Relief Vent
# =============================================================================

static func _step_passengers(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var warm := is_sleeper_warm(st)
	var red_motion := _reduced_motion(game)
	for i in rt.actors.size():
		var actor: Dictionary = rt.actors[i]
		var goal := 0.0 if warm else float(actor.total_len)
		var cur := float(actor.route_t)
		var dist := absf(goal - cur)
		actor.walking = dist > 0.02
		if actor.walking:
			actor.walk_dir = 1.0 if goal > cur else -1.0
			actor.route_t = move_toward(cur, goal, WALK_SPEED * dt)
			actor.walk_phase = float(actor.walk_phase) + dt * 7.2
		_apply_actor_transform(actor, float(rt.time), red_motion)
		var node: Node3D = actor.node
		if is_instance_valid(node):
			Footfalls.walk(game, rt, "passenger_%d" % i, node.global_position, dt if bool(actor.walking) else 0.0)


static func _apply_actor_transform(actor: Dictionary, t: float, red_motion: bool) -> void:
	var node: Node3D = actor.node
	if not is_instance_valid(node):
		return
	var route_t := float(actor.route_t)
	var total := float(actor.total_len)
	var sample := _sample_polyline(actor.path, actor.seg_lens, route_t)
	var pos: Vector3 = sample.pos
	var dir: Vector3 = sample.dir
	node.position = pos

	# Face direction of travel while walking, south (+Z) when seated in berth,
	# or toward the floor grate when gathered cold.
	var yaw := 0.0
	if bool(actor.walking):
		var move_dir := dir * float(actor.get("walk_dir", 1.0))
		if Vector2(move_dir.x, move_dir.z).length() > 0.01:
			yaw = atan2(move_dir.x, move_dir.z)
	elif route_t <= 0.05:
		yaw = 0.0
	else:
		var to_grate := GRATE_POS - pos
		yaw = atan2(to_grate.x, to_grate.z)
	node.rotation.y = yaw

	# Sit onto the quilted bench in the last 0.45 m of the berth approach.
	var sit := clampf(1.0 - route_t / 0.45, 0.0, 1.0)
	var body: Node3D = actor.body
	var bob := 0.0 if (red_motion or not bool(actor.walking)) else absf(sin(float(actor.walk_phase))) * 0.045
	body.position.y = sit * 0.24 + bob

	var swing := 0.0 if (red_motion or not bool(actor.walking)) else sin(float(actor.walk_phase)) * 0.48
	var arms: Array = actor.arms
	var legs: Array = actor.legs
	if arms.size() == 2 and legs.size() == 2:
		(arms[0] as Node3D).rotation.x = swing * 0.65 - sit * 0.35
		(arms[1] as Node3D).rotation.x = -swing * 0.65 - sit * 0.35
		(legs[0] as Node3D).rotation.x = -swing - sit * 1.05
		(legs[1] as Node3D).rotation.x = swing - sit * 1.05

	# Shiver slightly and show breath clouds when cold at the grate.
	var cold_at_grate := route_t > total - 0.5
	var breath: MeshInstance3D = actor.breath
	if is_instance_valid(breath):
		breath.visible = cold_at_grate
		if cold_at_grate:
			var pulse := 0.5 if red_motion else 0.5 + 0.5 * sin(t * 2.1 + float(actor.total_len))
			breath.scale = Vector3(0.85 + 0.45 * pulse, 0.6 + 0.35 * pulse, 1.0 + 0.6 * pulse)
			breath.position.z = 0.2 + 0.14 * pulse


static func _sample_polyline(path: Array, seg_lens: Array, dist: float) -> Dictionary:
	if path.size() < 2:
		return {"pos": Vector3.ZERO, "dir": Vector3.FORWARD}
	var rem := clampf(dist, 0.0, 9999.0)
	for i in seg_lens.size():
		var seg_l := float(seg_lens[i])
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		if rem <= seg_l or i == seg_lens.size() - 1:
			var u := 0.0 if seg_l <= 0.0001 else clampf(rem / seg_l, 0.0, 1.0)
			return {"pos": a.lerp(b, u), "dir": (b - a).normalized()}
		rem -= seg_l
	return {"pos": path[path.size() - 1], "dir": Vector3.FORWARD}


static func _actor_at_berth(rt: Dictionary, id: String) -> bool:
	for actor_v: Variant in rt.actors:
		var actor: Dictionary = actor_v
		if str(actor.id) == id:
			return float(actor.route_t) <= 0.35
	return false


static func _all_at_grate(rt: Dictionary) -> bool:
	for actor_v: Variant in rt.actors:
		var actor: Dictionary = actor_v
		if float(actor.route_t) < float(actor.total_len) - 0.45:
			return false
	return true


static func _step_vent(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var enabled := is_engine_full(st) and not bool(st.get("engine_done", false))
	if not enabled:
		rt.vent_t = 0.0
		rt.vent_phase = 0
		return

	# High pressure lifts the flap and lights the lamp. It never blows across the
	# aisle: full engine steam is the default, and the default run stays as it was.
	rt.vent_t = fmod(float(rt.vent_t) + dt, VENT_PERIOD)
	var phase := 1 if float(rt.vent_t) >= VENT_LIFT_T else 0
	if phase == 1 and int(rt.vent_phase) == 0 and _player_pos(game).z < -26.0:
		game._sound_at("valve_breath", VENT_PIPE_POS, 1.15)
	rt.vent_phase = phase


# =============================================================================
# Visual Sync
# =============================================================================

static func _sync_all(game, st: Dictionary, rt: Dictionary, _dt: float) -> void:
	var lit := bool(st.get("freight_done", false))
	var to_sleeper := heat_to(st) == "sleeper"
	var warm_lvl := float(rt.warm_t)
	var red_fx := _reduced_effects(game)
	var red_motion := _reduced_motion(game)
	var t := float(rt.time)

	# 1. Valve lever, status label, indicator lamps.
	var lever: Node3D = rt.get("valve_lever")
	if is_instance_valid(lever):
		lever.rotation.z = lerpf(0.85, -0.85, float(rt.lever_t))
	var v_needle: Node3D = rt.get("valve_needle")
	if is_instance_valid(v_needle):
		v_needle.rotation.z = 1.1 if not lit else (-0.85 if not to_sleeper else -0.35)
	var v_status: Label3D = rt.get("valve_status")
	if is_instance_valid(v_status):
		if not lit:
			v_status.text = "NO PRESSURE"
			v_status.modulate = FROST
		elif to_sleeper:
			v_status.text = "TO SLEEPER"
			v_status.modulate = AMBER
		else:
			v_status.text = "TO ENGINE"
			v_status.modulate = STEAM

	var m: Dictionary = rt.mats
	(m.engine_lamp as StandardMaterial3D).emission_energy_multiplier = 2.6 if (lit and not to_sleeper) else 0.1
	(m.sleeper_lamp as StandardMaterial3D).emission_energy_multiplier = 2.6 if (lit and to_sleeper) else 0.1
	var eng_lt: OmniLight3D = rt.get("engine_branch_light")
	if is_instance_valid(eng_lt):
		eng_lt.light_energy = 1.8 if (lit and not to_sleeper) else 0.0
	var slp_lt: OmniLight3D = rt.get("sleeper_branch_light")
	if is_instance_valid(slp_lt):
		slp_lt.light_energy = 1.8 if (lit and to_sleeper) else 0.0

	# 2. Sleeper frost panes, sculpted rime crystals, curtains, grate mist, and lighting.
	var frost_alpha := (1.0 - warm_lvl) * 0.5
	var frost_mat: StandardMaterial3D = m.frost_pane
	frost_mat.albedo_color.a = frost_alpha
	frost_mat.emission_energy_multiplier = (1.0 - warm_lvl) * 0.22
	(m.frost_look as ShaderMaterial).set_shader_parameter("cover", 1.0 - warm_lvl)
	for pane_v: Variant in rt.frost_panes:
		if is_instance_valid(pane_v):
			(pane_v as Node3D).visible = frost_alpha > 0.02
	for rime_v: Variant in rt.rime_nodes:
		if is_instance_valid(rime_v):
			var rnode := rime_v as Node3D
			var s := maxf(0.01, 1.0 - warm_lvl)
			rnode.visible = s > 0.04
			rnode.scale = Vector3.ONE * s

	for c_v: Variant in rt.curtains:
		var c: Dictionary = c_v
		var side := float(c.side)
		var inner: Node3D = c.inner
		var outer: Node3D = c.outer
		if is_instance_valid(inner) and is_instance_valid(outer):
			# Closed (cold, warm_lvl = 0): meet at side * 4.0 covering the berth.
			# Parted (warm, warm_lvl = 1): slide out and narrow to frame the open berth.
			var scale_x := lerpf(1.0, 0.28, warm_lvl)
			inner.scale.x = scale_x
			outer.scale.x = scale_x
			inner.position.x = side * lerpf(3.18, 2.52, warm_lvl)
			outer.position.x = side * lerpf(4.82, 5.48, warm_lvl)

	var grate_mist: GPUParticles3D = rt.get("grate_mist")
	if is_instance_valid(grate_mist):
		grate_mist.emitting = (warm_lvl < 0.5) and not red_fx
	var grate_lt: OmniLight3D = rt.get("grate_light")
	if is_instance_valid(grate_lt):
		grate_lt.light_energy = lerpf(1.1, 0.15, warm_lvl)
	var cold_wash: OmniLight3D = rt.get("cold_wash")
	if is_instance_valid(cold_wash):
		cold_wash.light_energy = lerpf(1.45, 0.0, warm_lvl)
	for rlt_v: Variant in rt.radiator_lights:
		if is_instance_valid(rlt_v):
			(rlt_v as OmniLight3D).light_energy = lerpf(0.0, 2.2, warm_lvl)

	# Modulate the existing sleeper stove & chandelier lights so warm vs cold reads instantly.
	if is_instance_valid(game.level_root) and game.level_root.has_meta("sleeper"):
		var slp_rt: Dictionary = game.level_root.get_meta("sleeper")
		var fire: Variant = slp_rt.get("fire")
		if fire is OmniLight3D and is_instance_valid(fire) and lit:
			(fire as OmniLight3D).light_energy = lerpf(0.7, 5.4, warm_lvl)
			(fire as OmniLight3D).light_color = Color("b0623c").lerp(Color("ff8628"), warm_lvl)
		for lt_v: Variant in slp_rt.get("lights", []):
			if lt_v is OmniLight3D and is_instance_valid(lt_v):
				var lt := lt_v as OmniLight3D
				if lit:
					lt.light_color = Color("b2d2f4").lerp(Color("ffb978"), warm_lvl)
					lt.light_energy *= lerpf(0.76, 1.24, warm_lvl)
				else:
					lt.light_color = Color("a8ccf0")

	# 3. Engine chapel head-pressure gauge, firebox steam plumes, and relief vent.
	var eng_full := is_engine_full(st)
	var eng_live := is_engine_live(st)
	var eng_needle: Node3D = rt.get("engine_needle")
	if is_instance_valid(eng_needle):
		var target_ang := 1.45
		if eng_full:
			target_ang = -1.18 + (0.0 if red_motion else sin(t * 9.0) * 0.05)
		elif eng_live:
			target_ang = 0.55
		eng_needle.rotation.z = target_ang
	var eng_glt: OmniLight3D = rt.get("engine_gauge_light")
	if is_instance_valid(eng_glt):
		eng_glt.light_energy = 1.15 if eng_full else (0.35 if eng_live else 0.0)
		eng_glt.light_color = AMBER if eng_full else FROST
	var eng_lbl: Label3D = rt.get("engine_gauge_label")
	if is_instance_valid(eng_lbl):
		if not eng_live:
			eng_lbl.text = "HEAD PRESSURE\nCOLD"
			eng_lbl.modulate = FROST
		elif eng_full:
			eng_lbl.text = "HEAD PRESSURE\nFULL STEAM"
			eng_lbl.modulate = AMBER
		else:
			eng_lbl.text = "HEAD PRESSURE\nTO SLEEPER"
			eng_lbl.modulate = STEAM

	# Modulate existing firebox glow slightly while the heart is alive.
	if is_instance_valid(game.level_root) and game.level_root.has_meta(&"iron_engine"):
		var eng_rt: Dictionary = game.level_root.get_meta(&"iron_engine")
		var e_fire: Variant = eng_rt.get("fire_light")
		if e_fire is OmniLight3D and is_instance_valid(e_fire) and eng_live:
			(e_fire as OmniLight3D).light_energy = 3.25 if eng_full else 1.85

	for i in rt.plumes.size():
		var pd: Dictionary = rt.plumes[i]
		var pr: Node3D = pd.root
		if is_instance_valid(pr):
			pr.visible = eng_live
			if eng_live:
				var pulse := 1.0 if red_motion else (1.0 + 0.09 * sin(t * 4.5 + float(i) * 1.7))
				if eng_full:
					pr.scale = Vector3(1.15 * pulse, 1.95 * pulse, 1.15 * pulse)
				else:
					pr.scale = Vector3(0.45, 0.52, 0.45)
	for jp_v: Variant in rt.plume_particles:
		if is_instance_valid(jp_v):
			(jp_v as GPUParticles3D).emitting = eng_full and not red_fx

	# Relief vent flap, warning lamp, and blast cone.
	var phase := int(rt.vent_phase)
	var flap: Node3D = rt.get("vent_flap")
	if is_instance_valid(flap):
		if phase == 1:
			var rattle := 0.0 if red_motion else sin(t * 28.0) * 0.14
			flap.rotation.z = -0.5 + rattle
		else:
			flap.rotation.z = 0.0
	var w_lamp: StandardMaterial3D = m.warning_lamp
	w_lamp.emission_energy_multiplier = 1.8 if phase == 1 else 0.0
	var v_lt: OmniLight3D = rt.get("vent_light")
	if is_instance_valid(v_lt):
		v_lt.light_energy = 1.2 if phase == 1 else 0.0
	var jet_mesh: Node3D = rt.get("vent_jet_mesh")
	if is_instance_valid(jet_mesh):
		jet_mesh.visible = phase >= 1
		if phase == 1:
			jet_mesh.scale = Vector3(0.32, 0.42, 0.42)
