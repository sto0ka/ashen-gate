extends RefCounted

## Chapter XI — The Drowned Cathedral: order-dependent wings ("Who is authorised to open this?").
##
## Both wings (Pressure Works west, Gillwrights' Quarter east) remain optional in
## order and converge on the same Cathedral Nave climax without changing any
## puzzle solution or existing choice (quarter_choice, cathedral_offer, cathedral_tide).
##
## Whichever wing is completed first changes how the other plays:
##   1. PRESSURE FIRST (`wing_first == "pressure"`):
##      Restored pressure from the west lifts the relief bar on the Gillwrights'
##      sealed lockhouse pressure door, opening a narrow 28 cm listening slit
##      (light, breath mist, moving shadows, barred so it is not a passage).
##      Listening at the slit sets `slit_heard = true`: Caelen overhears Fenn and
##      Idris talk about the salt crate blocking the breath duct to the south
##      scuttle and the middle gill staying shut, while warm draft light and mist
##      visibly leak from both the south scuttle and behind the salt crate.
##      When Caelen later opens the lockhouse and speaks to Fenn, Fenn reacts to
##      the slit opening (and to being listened to if `slit_heard` is true).
##
##   2. CONSENT FIRST (`wing_first == "consent"`):
##      The freed Gillwrights bleed the pressure main from the far side. Two
##      knocks ring along the pipe, amber lamps flare and the brass telltales
##      move; one stroke later steam blows through the two basin vents and
##      staggers any enemy standing in it. It never touches the player. Without
##      the family the vents are cold, and the works play exactly as before.
##
## Persistent flat state keys in `ch11_cathedral`:
##   `wing_first`: "" | "pressure" | "consent"
##   `slit_heard`: bool
## Old saves with one wing done derive a sensible `wing_first`; old saves with
## both wings done and no record keep `wing_first == ""` ("unknown", never blame).

const L = preload("res://scripts/level_builder.gd")

const CHAPTER := "ch11_cathedral"
const META_KEY := &"cathedral_slit"
const QUARTER_META := &"cathedral_quarter"
const WORKS_META := &"cathedral_works"

# Quarter landmarks (matching cathedral_quarter.gd)
const DOOR_POS := Vector3(48.0, 0.0, 0.0)
const DOOR_USE := Vector3(47.1, 0.0, 0.0)
const SLIT_Y := 1.52
const SCUTTLE_POS := Vector3(49.5, 0.0, 12.0)
const CRATE_POS := Vector3(23.75, 0.0, 13.0)
const CRATE_MOVED_POS := Vector3(25.9, 0.0, 12.0)
const SLIT_REACH := 1.35

# Works landmarks (strictly inside x -61..-17, z -17..17)
const PIPE_Y := 3.95
const PIPE_Z := 2.6
const STATION_VEST := Vector3(-22.5, PIPE_Y, PIPE_Z)
const STATION_BASIN := Vector3(-33.5, PIPE_Y, PIPE_Z)
const VENT_A := Vector3(-32.0, 0.0, 4.4)
const VENT_B := Vector3(-38.0, 0.0, -4.6)

# The family's stroke cycle: quiet, two knocks of warning, steam.
const STROKE_LEN := 3.0
const STROKE_REST := 0
const STROKE_KNOCK := 1
const STROKE_STEAM := 2
const COLLAR_SHIFT := -0.75
const VANE_SWING := 1.12
const STEAM_R := 1.9
const STEAM_STAGGER := 2.0

# Palette
const AMBER_WARM := Color("ffc670")
const AMBER_BRIGHT := Color("ffd485")
const BREATH_COL := Color("e6f4f5")
const STEAM_COL := Color("a8eef5")
const SHADOW_COL := Color("16110e")
const FENN_COL := Color("ffc98a")
const IDRIS_COL := Color("ffd7e0")
const YSABEL_COL := Color("bff3ff")
const PIPE_COL := Color("ffd27a")


# =============================================================================
# State helpers
# =============================================================================

static func ensure_state(st: Dictionary) -> void:
	if not (st is Dictionary):
		return
	var wf := str(st.get("wing_first", ""))
	if wf != "" and wf != "pressure" and wf != "consent":
		wf = ""
	var works := bool(st.get("works_done", false))
	var quarter := bool(st.get("quarter_done", false))
	if wf == "":
		if works and not quarter:
			wf = "pressure"
		elif quarter and not works:
			wf = "consent"
		# Both done with no record -> keep "" (old save, unknown).
	st["wing_first"] = wf
	st["slit_heard"] = bool(st.get("slit_heard", false))


static func is_slit_open(st: Dictionary) -> bool:
	ensure_state(st)
	return str(st.get("wing_first", "")) == "pressure" \
		and bool(st.get("works_done", false)) \
		and not bool(st.get("quarter_door_open", false))


static func is_consent_signal_active(st: Dictionary) -> bool:
	ensure_state(st)
	return str(st.get("wing_first", "")) == "consent" \
		and bool(st.get("quarter_done", false)) \
		and not bool(st.get("works_done", false))


static func runtime(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	var rt: Dictionary = game.level_root.get_meta(META_KEY)
	if is_instance_valid(rt.get("holder")):
		return rt
	return {}


# =============================================================================
# Public API: build / step / interact
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	ensure_state(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()

	var holder := Node3D.new()
	holder.name = "CathedralSlitAndSignal"
	root.add_child(holder)

	var mats := _make_mats(game)
	var rt := {
		"holder": holder,
		"mats": mats,
		"time": 0.0,
		"slit_k": 1.0 if is_slit_open(st) else 0.0,
		"approach_notified": false,
		# Works stroke state (runtime-only, deterministic from cycle clock)
		"cycle_clock": 0.0,
		"last_stroke": -1,
		"knock_stage": 0,
		"knock_flash": 0.0,
		"signal_intro_shown": false,
		"steamed": [],
		"collar_k": 0.0,
		"quarter_built": false,
		"works_built": false,
	}
	root.set_meta(META_KEY, rt)

	if root.has_meta(QUARTER_META):
		_build_quarter_slit(game, root, holder, mats, rt)
		rt.quarter_built = true
	if root.has_meta(WORKS_META):
		_build_works_signal(game, holder, mats, rt)
		rt.works_built = true

	_sync_quarter_visuals(game, st, rt, 0.0)
	_sync_works_visuals(game, st, rt, 0.0)


static func step(game, st: Dictionary, delta: float) -> void:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return
	ensure_state(st)
	var rt := runtime(game)
	if rt.is_empty():
		return
	if _ui_paused(game):
		return

	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt

	if bool(rt.quarter_built):
		_step_quarter_slit(game, st, rt, dt)
	if bool(rt.works_built):
		_step_works_signal(game, st, rt, dt)


static func interact(game, use := false) -> String:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return ""
	var st: Dictionary = game._state()
	ensure_state(st)
	if not is_slit_open(st) or bool(st.get("quarter_lever", false)):
		return ""
	var p: Vector3 = game.player.global_position
	if Vector2(p.x - DOOR_USE.x, p.z - DOOR_USE.z).length() > SLIT_REACH or absf(p.y - DOOR_USE.y) >= 2.0:
		return ""
	var qrt: Dictionary = game.level_root.get_meta(QUARTER_META) if game.level_root.has_meta(QUARTER_META) else {}
	return listen_at_slit(game, st, qrt, use)


# =============================================================================
# Quarter hooks (called from cathedral_quarter.gd or interact())
# =============================================================================

static func listen_at_slit(game, st: Dictionary, qrt: Dictionary, use: bool) -> String:
	ensure_state(st)
	if not use:
		return "[ E ] LISTEN AT THE PRESSURE SLIT"
	if bool(st.get("slit_heard", false)):
		_say(game, qrt, "FENN GILLWRIGHT (THROUGH THE SLIT)",
			"Still out there? Open the door if you have business with us. Step back from the gap.", 4.2, FENN_COL)
		_sound(game, "valve_breath", DOOR_POS + Vector3(-0.4, SLIT_Y, 0.0), 0.95)
		return "FENN KNOWS YOU ARE AT THE SLIT"

	st["slit_heard"] = true
	_sound(game, "valve_breath", DOOR_POS + Vector3(-0.4, SLIT_Y, 0.0), 1.0)
	_say(game, qrt, "FENN GILLWRIGHT (THROUGH THE SLIT)",
		"Stay back from the slit, Idris. The west pressure lifted the relief bar a hand's width.", 4.4, FENN_COL)
	_say(game, qrt, "IDRIS (THROUGH THE SLIT)",
		"Can we slip out the south scuttle?", 2.8, IDRIS_COL)
	_say(game, qrt, "FENN GILLWRIGHT (THROUGH THE SLIT)",
		"Not while the salt crate sits against the breath duct by the west plaza. And leave the middle gill rod alone. The outer two drink, the middle sleeps.", 5.6, FENN_COL)
	_say(game, qrt, "IDRIS (THROUGH THE SLIT)",
		"Wait. Someone's boots stopped outside.", 3.0, IDRIS_COL)

	if game.has_method("_story_event"):
		game._story_event(
			"cathedral_slit_heard",
			"THE LISTENING SLIT",
			"Pressure from the west works lifted the relief bar on the lockhouse door by a hand's width. Warm lamp light and breath came through. Inside, Fenn told the child the south scuttle runs through the breath duct to behind the salt crate by the west plaza, and that the two outer gills drink while the middle sleeps. Then the child noticed my boots.",
			"OVERHEARD  •  THE SALT CRATE HIDES THE BREATH DUCT"
		)
	else:
		_msg(game, "OVERHEARD  •  THE SALT CRATE HIDES THE BREATH DUCT", 4.0)
	return "OVERHEARD THROUGH THE SLIT"


static func fenn_slit_reaction(game, st: Dictionary, qrt: Dictionary) -> void:
	ensure_state(st)
	if str(st.get("wing_first", "")) != "pressure":
		return
	if bool(st.get("slit_heard", false)):
		if bool(st.get("quarter_crate", false)) and bool(st.get("quarter_lever", false)):
			_say(game, qrt, "FENN GILLWRIGHT",
				"The west pressure lifted our slit, Idris saw your boots stop, and next thing you come crawling through our breath duct. Next time, knock.", 5.0, FENN_COL)
		else:
			_say(game, qrt, "FENN GILLWRIGHT",
				"The west pressure lifted our slit, and Idris saw your boots stop outside. You heard more than we meant to share. Next time, knock.", 4.8, FENN_COL)
	else:
		_say(game, qrt, "FENN GILLWRIGHT",
			"The west pressure lifted our relief slit a while back. I half expected an ear at the iron, so I am glad you opened the door properly.", 4.6, FENN_COL)


static func ysabel_slit_note(game, st: Dictionary, qrt: Dictionary) -> void:
	ensure_state(st)
	if not is_slit_open(st) or bool(st.get("slit_heard", false)):
		return
	_say(game, qrt, "YSABEL GILLWRIGHT",
		"The west pressure lifted the relief bar on the door a hand's width. Warm air is coming through the slit.", 4.2, YSABEL_COL)


static func fenn_consent_works_hint(game, st: Dictionary, qrt: Dictionary) -> void:
	ensure_state(st)
	if str(st.get("wing_first", "")) != "consent" or bool(st.get("works_done", false)):
		return
	_say(game, qrt, "FENN GILLWRIGHT",
		"You still need the pressure works, and it isn't empty. We can bleed the main from this side. Two knocks, then the steam. Whatever is standing in the basin won't be looking at you.", 5.8, FENN_COL)


static func fenn_repeat_line(game, st: Dictionary, qrt: Dictionary) -> bool:
	ensure_state(st)
	if str(st.get("wing_first", "")) == "consent" and not bool(st.get("works_done", false)):
		_say(game, qrt, "FENN GILLWRIGHT",
			"Two knocks on the pipe, then the steam. Idris is counting the strokes. Cross behind it.", 4.2, FENN_COL)
		return true
	return false


# =============================================================================
# Build — Quarter: Listening Slit + Scuttle & Crate Draft Cues
# =============================================================================

static func _build_quarter_slit(game, root: Node3D, holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var qrt: Dictionary = root.get_meta(QUARTER_META)
	var doors: Dictionary = qrt.get("doors", {})
	var door_info: Dictionary = doors.get("door", {})
	var leaf: Variant = door_info.get("leaf")

	# Replace the monolithic door visual mesh with an articulated pressure-slit leaf,
	# keeping leaf_door's original StaticBody3D CollisionShape3D intact (never a passage).
	if leaf is Node3D and is_instance_valid(leaf):
		var leaf_node := leaf as Node3D
		for child in leaf_node.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).visible = false
		var door_vis := Node3D.new()
		door_vis.name = "slit_door_panels"
		leaf_node.add_child(door_vis)
		# Local y=0 is world y=2.5. Slit sits at world y 1.38..1.66 (local y -1.12..-0.84).
		L.box(door_vis, "panel_lower", Vector3(0.0, -1.81, 0.0), Vector3(0.4, 1.38, 6.0), m.iron, false)
		L.box(door_vis, "panel_upper", Vector3(0.0, 0.83, 0.0), Vector3(0.4, 3.34, 6.0), m.iron, false)
		L.box(door_vis, "cheek_n", Vector3(0.0, -0.98, -2.35), Vector3(0.4, 0.28, 1.3), m.iron, false)
		L.box(door_vis, "cheek_s", Vector3(0.0, -0.98, 2.35), Vector3(0.4, 0.28, 1.3), m.iron, false)
		# Brass slit casing & vertical bars (unmistakably a narrow listening slit, not a passage).
		L.box(door_vis, "slit_sill", Vector3(0.0, -1.13, 0.0), Vector3(0.48, 0.06, 3.56), m.brass, false)
		L.box(door_vis, "slit_head", Vector3(0.0, -0.83, 0.0), Vector3(0.48, 0.06, 3.56), m.brass, false)
		for bz: float in [-1.1, -0.36, 0.36, 1.1]:
			L.cylinder(door_vis, "slit_bar", Vector3(-0.08, -0.98, bz), 0.024, 0.28, m.brass, false, 8)
		# Sliding relief shutter: flush closed at local y=-0.98, lifted to y=-0.66 when open.
		var shutter := Node3D.new()
		shutter.name = "slit_shutter"
		shutter.position = Vector3(0.0, -0.98, 0.0)
		door_vis.add_child(shutter)
		L.box(shutter, "shutter_plate", Vector3.ZERO, Vector3(0.32, 0.28, 3.4), m.iron, false)
		L.box(shutter, "shutter_rib", Vector3(-0.18, 0.0, 0.0), Vector3(0.06, 0.08, 3.2), m.brass, false)
		rt["slit_shutter"] = shutter

	# World-space slit glow, moving shadows, breath mist & floor light spill.
	var slit_fx := Node3D.new()
	slit_fx.name = "SlitEffects"
	holder.add_child(slit_fx)
	rt["slit_fx"] = slit_fx

	# Warm amber light spilling out into the alley.
	rt["slit_light_out"] = _omni(slit_fx, Vector3(47.25, SLIT_Y, 0.0), AMBER_WARM, 3.2, 8.0)
	rt["slit_light_in"] = _omni(slit_fx, Vector3(49.2, SLIT_Y + 0.15, 0.0), AMBER_WARM, 2.8, 6.5)

	# Hanging brass interior lantern inside the lockhouse (looks grounded from inside too).
	var lantern := Node3D.new()
	lantern.name = "lockhouse_lantern"
	lantern.position = Vector3(49.45, 1.85, 0.0)
	slit_fx.add_child(lantern)
	L.cylinder(lantern, "chain", Vector3(0.0, 1.5, 0.0), 0.025, 3.0, m.iron, false, 6)
	L.cone(lantern, "hood", Vector3(0.0, 0.16, 0.0), 0.24, 0.06, 0.16, m.brass, 8)
	L.cylinder(lantern, "globe", Vector3(0.0, -0.02, 0.0), 0.14, 0.24, m.amber_glow, false, 8)

	# Alley sill rim (the OmniLight3D casts natural warm light onto the wet flagstones).
	L.box(slit_fx, "slit_sill_glow", Vector3(47.88, 1.40, 0.0), Vector3(0.18, 0.02, 3.35), m.slit_warm, false)

	# Backlit amber scrim & two dark moving silhouettes seen through the slit from outside.
	var shadow_box := Node3D.new()
	shadow_box.name = "slit_shadow_box"
	slit_fx.add_child(shadow_box)
	L.box(shadow_box, "slit_backlit", Vector3(48.46, SLIT_Y, 0.0), Vector3(0.04, 0.42, 3.35), m.slit_warm, false)
	var shadow_fenn := Node3D.new()
	shadow_fenn.name = "shadow_fenn"
	shadow_fenn.position = Vector3(48.34, SLIT_Y, -0.45)
	shadow_box.add_child(shadow_fenn)
	L.box(shadow_fenn, "shoulders", Vector3(0.0, -0.08, 0.0), Vector3(0.04, 0.22, 0.46), m.shadow, false)
	L.box(shadow_fenn, "head", Vector3(0.0, 0.08, 0.0), Vector3(0.04, 0.18, 0.24), m.shadow, false)
	var shadow_idris := Node3D.new()
	shadow_idris.name = "shadow_idris"
	shadow_idris.position = Vector3(48.32, SLIT_Y - 0.05, 0.55)
	shadow_box.add_child(shadow_idris)
	L.box(shadow_idris, "shoulders", Vector3(0.0, -0.07, 0.0), Vector3(0.04, 0.15, 0.28), m.shadow, false)
	L.box(shadow_idris, "head", Vector3(0.0, 0.04, 0.0), Vector3(0.04, 0.13, 0.17), m.shadow, false)
	rt["shadow_box"] = shadow_box
	rt["shadow_fenn"] = shadow_fenn
	rt["shadow_idris"] = shadow_idris

	# Breath condensation wisps drifting out of the slit into the cold alley.
	var wisps: Array = []
	for i in 6:
		var w := _wisp(slit_fx, "slit_breath_%d" % i, Vector3(47.8, SLIT_Y, -1.1 + float(i) * 0.44), 0.14, m.breath)
		wisps.append(w)
	rt["slit_wisps"] = wisps

	# Physical breath-duct cues: south scuttle + salt crate seam.
	var duct_fx := Node3D.new()
	duct_fx.name = "BreathDuctCues"
	holder.add_child(duct_fx)
	rt["duct_fx"] = duct_fx

	# South scuttle: warm lantern inside sill + subtle sill gleam + 3 draft wisps.
	L.cylinder(duct_fx, "scuttle_lamp_body", SCUTTLE_POS + Vector3(0.0, 0.18, -0.55), 0.11, 0.24, m.amber_glow, false, 8)
	L.cone(duct_fx, "scuttle_lamp_hood", SCUTTLE_POS + Vector3(0.0, 0.34, -0.55), 0.18, 0.05, 0.12, m.brass, 8)
	L.box(duct_fx, "scuttle_spill", SCUTTLE_POS + Vector3(0.0, 0.025, 0.15), Vector3(0.92, 0.015, 0.42), m.amber_spill, false)
	rt["scuttle_light"] = _omni(duct_fx, SCUTTLE_POS + Vector3(0.0, 0.65, 0.35), AMBER_WARM, 2.4, 5.8)
	var scuttle_wisps: Array = []
	for i in 3:
		scuttle_wisps.append(_wisp(duct_fx, "scuttle_draft_%d" % i, SCUTTLE_POS + Vector3(-0.2 + float(i) * 0.2, 0.35, 0.2), 0.13, m.breath))
	rt["scuttle_wisps"] = scuttle_wisps

	# Salt crate seam: warm under-seam gleam + light + 3 draft wisps leaking out around the crate.
	var crate_spill := L.box(duct_fx, "crate_spill", CRATE_POS + Vector3(0.0, 0.025, -0.68), Vector3(1.25, 0.015, 0.22), m.amber_spill, false)
	rt["crate_spill"] = crate_spill
	rt["crate_light"] = _omni(duct_fx, CRATE_POS + Vector3(0.0, 0.55, -0.75), AMBER_WARM, 2.0, 4.8)
	var crate_wisps: Array = []
	for i in 3:
		crate_wisps.append(_wisp(duct_fx, "crate_draft_%d" % i, CRATE_POS + Vector3(-0.35 + float(i) * 0.35, 0.25, -0.7), 0.12, m.breath))
	rt["crate_wisps"] = crate_wisps


# =============================================================================
# Build — Works: Far-Side Signal Pipe, Lamps, Sliding Collars & Relief Vents
# =============================================================================

static func _build_works_signal(game, holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var wf := Node3D.new()
	wf.name = "WorksSignalAndVents"
	holder.add_child(wf)
	rt["works_fx"] = wf

	# Main overhead signal pipe from east wall (x -17.6) through vestibule & basin to x -40.5,
	# then rising clear above the west balcony (y 5.8) into the west basin wall (x -45.7).
	var main_len := 22.9
	var main_pipe := L.cylinder(wf, "signal_pipe_main", Vector3(-29.05, PIPE_Y, PIPE_Z), 0.11, main_len, m.copper, false, 10)
	main_pipe.rotation.z = PI * 0.5
	L.cylinder(wf, "signal_pipe_riser", Vector3(-40.5, 4.88, PIPE_Z), 0.11, 1.9, m.copper, false, 8)
	var high_run := L.cylinder(wf, "signal_pipe_high", Vector3(-43.1, 5.8, PIPE_Z), 0.11, 5.2, m.copper, false, 8)
	high_run.rotation.z = PI * 0.5
	for fx: float in [-17.65, -26.65, -27.35, -40.5]:
		L.cylinder(wf, "pipe_flange", Vector3(fx, PIPE_Y, PIPE_Z), 0.18, 0.16, m.brass, false, 10).rotation.z = PI * 0.5

	# Two Gillwright signal stations (vestibule + flood basin):
	# each has a bulkhead signal lamp, sliding brass telltale collar, swinging semaphore vane, and knock ring.
	var stations: Array = []
	for spec: Array in [[STATION_VEST, "vest"], [STATION_BASIN, "basin"]]:
		var pos: Vector3 = spec[0]
		var tag: String = spec[1]
		var st_node := Node3D.new()
		st_node.name = "signal_station_" + tag
		st_node.position = pos
		wf.add_child(st_node)

		# Fixed bracket & lamp housing below the pipe.
		L.box(st_node, "lamp_stem", Vector3(0.0, -0.34, 0.0), Vector3(0.08, 0.56, 0.08), m.iron, false)
		L.cone(st_node, "lamp_hood", Vector3(0.0, -0.56, 0.0), 0.30, 0.08, 0.18, m.brass, 10)
		var lens := L.cylinder(st_node, "lamp_lens", Vector3(0.0, -0.74, 0.0), 0.18, 0.28, m.lamp_off, false, 10)
		var halo := L.cylinder(st_node, "lamp_halo", Vector3(0.0, -0.74, 0.0), 0.36, 0.06, m.amber_spill, false, 12)
		halo.visible = false
		var light := _omni(st_node, Vector3(0.0, -0.82, 0.0), AMBER_BRIGHT, 0.0, 11.0)

		# Sliding brass telltale sleeve + swinging semaphore flag directly on the pipe.
		var collar := Node3D.new()
		collar.name = "telltale_collar"
		collar.position = Vector3.ZERO
		st_node.add_child(collar)
		L.cylinder(collar, "sleeve", Vector3.ZERO, 0.20, 0.62, m.brass, false, 10).rotation.z = PI * 0.5
		L.box(collar, "sleeve_band", Vector3(0.0, 0.0, 0.0), Vector3(0.18, 0.44, 0.44), m.iron, false)
		var vane_pivot := Node3D.new()
		vane_pivot.name = "semaphore_vane"
		vane_pivot.position = Vector3(0.0, 0.22, 0.0)
		collar.add_child(vane_pivot)
		L.box(vane_pivot, "vane_arm", Vector3(0.0, 0.34, 0.0), Vector3(0.07, 0.68, 0.18), m.brass, false)
		var vane_tip := L.box(vane_pivot, "vane_tip", Vector3(0.0, 0.62, 0.0), Vector3(0.12, 0.22, 0.34), m.lamp_off, false)

		# Expanding knock ring around the pipe.
		var ring := L.cylinder(st_node, "knock_ring", Vector3.ZERO, 0.30, 0.07, m.amber_glow, false, 12)
		ring.rotation.z = PI * 0.5
		ring.visible = false

		stations.append({
			"node": st_node,
			"pos": pos,
			"lens": lens,
			"halo": halo,
			"light": light,
			"collar": collar,
			"vane": vane_pivot,
			"vane_tip": vane_tip,
			"ring": ring,
		})
	rt["stations"] = stations

	# Two basin pressure-relief vents (non-solid floor grates + overhead feeder spouts + steam plumes).
	# Branch pipes stay well above player head height (y 3.95 south, y 5.3 north over raft).
	var branch_a := L.cylinder(wf, "vent_a_branch", Vector3(VENT_A.x, PIPE_Y, (PIPE_Z + VENT_A.z) * 0.5), 0.08, absf(VENT_A.z - PIPE_Z), m.iron, false, 8)
	branch_a.rotation.x = PI * 0.5
	L.cylinder(wf, "vent_a_drop", Vector3(VENT_A.x, 3.40, VENT_A.z), 0.09, 1.10, m.iron, false, 8)

	L.cylinder(wf, "vent_b_rise", Vector3(VENT_B.x, 4.62, PIPE_Z), 0.08, 1.35, m.iron, false, 8)
	var branch_b := L.cylinder(wf, "vent_b_branch", Vector3(VENT_B.x, 5.30, (PIPE_Z + VENT_B.z) * 0.5), 0.08, absf(VENT_B.z - PIPE_Z), m.iron, false, 8)
	branch_b.rotation.x = PI * 0.5
	L.cylinder(wf, "vent_b_drop", Vector3(VENT_B.x, 4.08, VENT_B.z), 0.09, 2.45, m.iron, false, 8)

	var vents: Array = []
	for spec: Array in [[VENT_A, "vent_a"], [VENT_B, "vent_b"]]:
		var vpos: Vector3 = spec[0]
		var vtag: String = spec[1]
		var vn := Node3D.new()
		vn.name = vtag
		vn.position = vpos
		wf.add_child(vn)
		L.cylinder(vn, "grate_ring", Vector3(0.0, 0.04, 0.0), 0.72, 0.06, m.brass, false, 12)
		L.cylinder(vn, "nozzle", Vector3(0.0, 2.84, 0.0), 0.22, 0.26, m.brass, false, 10)
		var plume := Node3D.new()
		plume.name = "steam_plume"
		vn.add_child(plume)
		L.cylinder(plume, "jet_core", Vector3(0.0, 1.42, 0.0), 0.42, 2.7, m.steam, false, 10)
		L.cylinder(plume, "jet_cloud", Vector3(0.0, 0.45, 0.0), 1.55, 0.75, m.steam_soft, false, 10)
		plume.visible = false
		var hiss := _wisp(vn, "hiss_wisp", Vector3(0.0, 2.45, 0.0), 0.26, m.steam_soft)
		hiss.visible = false
		var vlight := _omni(vn, Vector3(0.0, 1.4, 0.0), STEAM_COL, 0.0, 5.5)
		vents.append({
			"node": vn,
			"pos": vpos,
			"plume": plume,
			"hiss": hiss,
			"light": vlight,
		})
	rt["vents"] = vents


# =============================================================================
# Step — Quarter Listening Slit & Physical Breath-Duct Cues
# =============================================================================

static func _step_quarter_slit(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	_sync_quarter_visuals(game, st, rt, dt)
	if not is_slit_open(st):
		return
	var p: Vector3 = game.player.global_position
	if not bool(rt.approach_notified) and not bool(st.get("slit_heard", false)):
		if Vector2(p.x - DOOR_POS.x, p.z - DOOR_POS.z).length() < 6.5 and p.x < DOOR_POS.x:
			rt.approach_notified = true
			_sound(game, "valve_breath", DOOR_POS + Vector3(-0.3, SLIT_Y, 0.0), 0.92)
			_msg(game, "WARM AIR AND VOICES DRIFT THROUGH THE PRESSURE SLIT", 3.6)


static func _sync_quarter_visuals(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var open := is_slit_open(st)
	var target := 1.0 if open else 0.0
	rt.slit_k = move_toward(float(rt.slit_k), target, dt * 2.4) if dt > 0.0 else target

	var shutter: Variant = rt.get("slit_shutter")
	if shutter is Node3D and is_instance_valid(shutter):
		(shutter as Node3D).position.y = lerpf(-0.98, -0.66, float(rt.slit_k))

	var slit_fx: Variant = rt.get("slit_fx")
	if slit_fx is Node3D and is_instance_valid(slit_fx):
		(slit_fx as Node3D).visible = open

	var duct_fx: Variant = rt.get("duct_fx")
	if duct_fx is Node3D and is_instance_valid(duct_fx):
		(duct_fx as Node3D).visible = open

	if not open:
		return

	var reduced_mo := _reduced_motion(game)
	var reduced_fx := _reduced_effects(game)
	var t := float(rt.time)
	var p: Vector3 = game.player.global_position if is_instance_valid(game.player) else Vector3.ZERO

	# Hide backlit silhouette scrim if player enters the lockhouse via hatch/duct before opening door.
	var shadow_box: Variant = rt.get("shadow_box")
	if shadow_box is Node3D and is_instance_valid(shadow_box):
		(shadow_box as Node3D).visible = p.x < DOOR_POS.x - 0.1

	# Animate warm slit lights (steady under reduced_effects).
	var flicker := 1.0 if reduced_fx else (0.92 + 0.08 * sin(t * 5.2))
	var lo: Variant = rt.get("slit_light_out")
	if lo is OmniLight3D and is_instance_valid(lo):
		(lo as OmniLight3D).light_energy = 3.2 * flicker
	var li: Variant = rt.get("slit_light_in")
	if li is OmniLight3D and is_instance_valid(li):
		(li as OmniLight3D).light_energy = 2.8 * flicker

	# Animate Fenn and Idris shadows behind the slit.
	var heard := bool(st.get("slit_heard", false))
	var sf: Variant = rt.get("shadow_fenn")
	var si: Variant = rt.get("shadow_idris")
	if sf is Node3D and is_instance_valid(sf):
		if reduced_mo:
			(sf as Node3D).position.z = -0.75 if heard else -0.35
		else:
			(sf as Node3D).position.z = (-0.78 + 0.16 * sin(t * 0.7)) if heard else (-0.35 + 0.55 * sin(t * 0.85))
	if si is Node3D and is_instance_valid(si):
		if reduced_mo:
			(si as Node3D).position.z = 0.85 if heard else 0.45
		else:
			(si as Node3D).position.z = (0.82 + 0.14 * cos(t * 0.9)) if heard else (0.42 + 0.48 * cos(t * 1.15))

	# Animate breath wisps drifting from the slit into the alley.
	var wisps: Array = rt.get("slit_wisps", [])
	for i in wisps.size():
		var w: Variant = wisps[i]
		if not (w is Node3D) or not is_instance_valid(w):
			continue
		var wn := w as Node3D
		if reduced_mo or reduced_fx:
			wn.position = Vector3(47.62, SLIT_Y + 0.04 * float(i % 2), -1.05 + float(i) * 0.42)
			wn.scale = Vector3.ONE * 0.85
		else:
			var age := fposmod(t * 0.42 + float(i) * 0.1667, 1.0)
			wn.position = Vector3(47.88 - age * 1.25, SLIT_Y + age * 0.34, -1.1 + float(i) * 0.44 + 0.12 * sin(t * 1.6 + float(i)))
			var s := (0.65 + age * 0.75) * (1.0 - smoothstep(0.7, 1.0, age))
			wn.scale = Vector3.ONE * maxf(0.05, s)

	# Animate physical breath-duct cues at south scuttle & salt crate.
	var swisps: Array = rt.get("scuttle_wisps", [])
	for i in swisps.size():
		var w: Variant = swisps[i]
		if w is Node3D and is_instance_valid(w):
			var wn := w as Node3D
			if reduced_mo or reduced_fx:
				wn.position = SCUTTLE_POS + Vector3(-0.2 + float(i) * 0.2, 0.36, 0.35)
				wn.scale = Vector3.ONE * 0.8
			else:
				var age := fposmod(t * 0.38 + float(i) * 0.33, 1.0)
				wn.position = SCUTTLE_POS + Vector3(-0.22 + float(i) * 0.22, 0.25 + age * 0.42, 0.05 + age * 1.05)
				wn.scale = Vector3.ONE * maxf(0.05, (0.6 + age * 0.65) * (1.0 - smoothstep(0.7, 1.0, age)))

	var crate_moved := bool(st.get("quarter_crate", false))
	var crate_anchor := CRATE_POS + Vector3(0.0, 0.0, 0.65) if crate_moved else CRATE_POS + Vector3(0.0, 0.0, -0.78)
	var cspill: Variant = rt.get("crate_spill")
	if cspill is Node3D and is_instance_valid(cspill):
		(cspill as Node3D).position = Vector3(crate_anchor.x, 0.025, crate_anchor.z)
	var clight: Variant = rt.get("crate_light")
	if clight is OmniLight3D and is_instance_valid(clight):
		(clight as OmniLight3D).position = Vector3(crate_anchor.x, 0.55, crate_anchor.z)
	var cwisps: Array = rt.get("crate_wisps", [])
	for i in cwisps.size():
		var w: Variant = cwisps[i]
		if w is Node3D and is_instance_valid(w):
			var wn := w as Node3D
			if reduced_mo or reduced_fx:
				wn.position = Vector3(crate_anchor.x - 0.3 + float(i) * 0.3, 0.3, crate_anchor.z)
				wn.scale = Vector3.ONE * 0.75
			else:
				var age := fposmod(t * 0.4 + float(i) * 0.33, 1.0)
				wn.position = Vector3(crate_anchor.x - 0.32 + float(i) * 0.32, 0.16 + age * 0.48, crate_anchor.z - age * 0.65)
				wn.scale = Vector3.ONE * maxf(0.05, (0.55 + age * 0.6) * (1.0 - smoothstep(0.7, 1.0, age)))


# =============================================================================
# Step — Works Pressure Cycle & Consent-First Far-Side Signal
# =============================================================================

static func _step_works_signal(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	rt.knock_flash = maxf(0.0, float(rt.knock_flash) - dt * 2.8)

	if bool(st.get("works_done", false)):
		_sync_works_visuals(game, st, rt, dt)
		return

	rt.cycle_clock = float(rt.cycle_clock) + dt
	var stroke := current_stroke(rt)
	var stroke_t := current_stroke_progress(rt)
	var consent := is_consent_signal_active(st)
	var p: Vector3 = game.player.global_position
	var in_works := p.x < -16.8 and p.x > -62.0 and absf(p.z) < 18.0

	if stroke != int(rt.last_stroke):
		rt.last_stroke = stroke
		rt.knock_stage = 0
		rt.steamed = []
		if stroke == STROKE_STEAM and consent and in_works:
			_sound(game, "steam_ram", VENT_A + Vector3.UP, 0.92)

	# Two knocks on the pipe, one full stroke ahead of the steam.
	if consent and stroke == STROKE_KNOCK:
		if int(rt.knock_stage) == 0 and stroke_t >= 0.05:
			rt.knock_stage = 1
			rt.knock_flash = 1.0
			if in_works:
				_sound(game, "maul", STATION_VEST, 1.18)
				_sound(game, "maul", STATION_BASIN, 1.18)
				if not bool(rt.signal_intro_shown):
					rt.signal_intro_shown = true
					_say(game, {}, "ON THE PIPE", "Two knocks, from the east side.", 2.8, PIPE_COL)
		elif int(rt.knock_stage) == 1 and stroke_t >= 0.22:
			rt.knock_stage = 2
			rt.knock_flash = 1.0
			if in_works:
				_sound(game, "maul", STATION_VEST, 1.24)
				_sound(game, "maul", STATION_BASIN, 1.24)

	if consent and stroke == STROKE_STEAM and in_works:
		_steam_enemies(game, rt)

	_sync_works_visuals(game, st, rt, dt)


## Steam staggers each enemy in a vent once per stroke. The player is never touched.
static func _steam_enemies(game, rt: Dictionary) -> void:
	for e: Variant in game.enemies:
		if not is_instance_valid(e) or (rt.steamed as Array).has(e.get_instance_id()):
			continue
		var at: Vector3 = (e as Node3D).global_position
		for vpos: Vector3 in [VENT_A, VENT_B]:
			if at.y < 2.2 and Vector2(at.x - vpos.x, at.z - vpos.z).length() < STEAM_R:
				(rt.steamed as Array).append(e.get_instance_id())
				e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), STEAM_STAGGER))
				_sound(game, "quench_hiss", vpos + Vector3.UP, 1.05)
				break


static func _sync_works_visuals(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var done := bool(st.get("works_done", false))
	var consent := is_consent_signal_active(st)
	var stroke := STROKE_REST if done else current_stroke(rt)
	var reduced_mo := _reduced_motion(game)
	var reduced_fx := _reduced_effects(game)
	var t := float(rt.time)
	var m: Dictionary = rt.mats

	# Telltale collar & semaphore vane move with the knocks and hold through the steam.
	var signaled := consent and not done and (stroke == STROKE_KNOCK or stroke == STROKE_STEAM)
	var target_k := 1.0 if signaled else 0.0
	rt.collar_k = move_toward(float(rt.collar_k), target_k, dt * 3.8) if dt > 0.0 else target_k
	var k := float(rt.collar_k)

	var stations: Array = rt.get("stations", [])
	for s: Dictionary in stations:
		var collar: Node3D = s.collar
		var vane: Node3D = s.vane
		var lens: Node3D = s.lens
		var halo: Node3D = s.halo
		var light: OmniLight3D = s.light
		var vane_tip: Node3D = s.vane_tip
		var ring: Node3D = s.ring

		var knock_kick := 0.0 if reduced_mo else (float(rt.knock_flash) * 0.08 * sin(t * 40.0))
		collar.position.x = COLLAR_SHIFT * k + knock_kick
		vane.rotation.z = VANE_SWING * k

		if consent and not done:
			if stroke == STROKE_KNOCK:
				var pulse := 1.0 if reduced_fx else (0.85 + 0.15 * sin(t * 10.0) + float(rt.knock_flash) * 0.35)
				light.light_energy = 4.2 * pulse
				_set_box_mat(lens, m.amber_glow)
				_set_box_mat(vane_tip, m.amber_glow)
				halo.visible = true
			elif stroke == STROKE_STEAM:
				light.light_energy = 2.6
				_set_box_mat(lens, m.amber_glow)
				_set_box_mat(vane_tip, m.amber_glow)
				halo.visible = true
			else:
				light.light_energy = 0.45
				_set_box_mat(lens, m.lamp_standby)
				_set_box_mat(vane_tip, m.lamp_standby)
				halo.visible = false
		else:
			light.light_energy = 0.0
			_set_box_mat(lens, m.lamp_off)
			_set_box_mat(vane_tip, m.lamp_off)
			halo.visible = false

		var show_ring := consent and not done and float(rt.knock_flash) > 0.05
		ring.visible = show_ring
		if show_ring:
			var grow := 1.0 + (1.0 - float(rt.knock_flash)) * (0.35 if reduced_fx else 1.25)
			ring.scale = Vector3(1.0, grow, grow)

	# Basin vents: cold unless the family is bleeding the main. Hiss on the knocks, then blow.
	var vents: Array = rt.get("vents", [])
	for v: Dictionary in vents:
		var plume: Node3D = v.plume
		var hiss: Node3D = v.hiss
		var vlight: OmniLight3D = v.light
		if done or not consent or stroke == STROKE_REST:
			plume.visible = false
			hiss.visible = false
			vlight.light_energy = 0.0
		elif stroke == STROKE_KNOCK:
			plume.visible = false
			hiss.visible = true
			hiss.position.y = 2.45 if reduced_mo else (2.35 + 0.18 * sin(t * 5.0))
			vlight.light_energy = 0.6
		else:
			plume.visible = true
			hiss.visible = false
			if not reduced_mo:
				plume.scale = Vector3(0.95 + 0.1 * sin(t * 18.0), 1.0, 0.95 + 0.1 * cos(t * 16.0))
			else:
				plume.scale = Vector3.ONE
			vlight.light_energy = 2.2 if reduced_fx else (2.0 + 0.6 * sin(t * 12.0))


static func current_stroke(rt: Dictionary) -> int:
	return int(floor(float(rt.get("cycle_clock", 0.0)) / STROKE_LEN)) % 3


static func current_stroke_progress(rt: Dictionary) -> float:
	return fposmod(float(rt.get("cycle_clock", 0.0)), STROKE_LEN) / STROKE_LEN


# =============================================================================
# Materials & small helpers
# =============================================================================

static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats
	return {
		"iron": gm.get("iron", _mat(Color("3b454e"), 0.0, 1.0, 0.7, 0.5)),
		"brass": gm.get("brass", _mat(Color("c99858"), 0.0, 1.0, 0.6, 0.35)),
		"copper": gm.get("copper", _mat(Color("529e8a"), 0.0, 1.0, 0.6, 0.4)),
		"amber_glow": _mat(AMBER_BRIGHT, 2.4, 1.0, 0.0, 0.25),
		"slit_warm": _mat(Color("e89a38"), 1.35, 1.0, 0.0, 0.35),
		"amber_spill": _mat(AMBER_WARM, 0.65, 0.18, 0.0, 0.4),
		"lamp_standby": _mat(Color("8a6635"), 0.45, 1.0, 0.1, 0.4),
		"lamp_off": _mat(Color("272c30"), 0.0, 1.0, 0.3, 0.65),
		"breath": _mat(BREATH_COL, 0.45, 0.28, 0.0, 0.6),
		"steam": _mat(STEAM_COL, 1.1, 0.42, 0.0, 0.35),
		"steam_soft": _mat(BREATH_COL, 0.65, 0.24, 0.0, 0.45),
		"shadow": _mat(SHADOW_COL, 0.0, 0.96, 0.0, 0.95),
	}


static func _mat(color: Color, glow := 0.0, alpha := 1.0, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(color, alpha)
	mm.roughness = rough
	mm.metallic = metal
	if glow > 0.0:
		mm.emission_enabled = true
		mm.emission = color
		mm.emission_energy_multiplier = glow
	if alpha < 1.0:
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mm


static func _wisp(parent: Node3D, node_name: String, pos: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 1.4
	s.radial_segments = 10
	s.rings = 5
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _omni(parent: Node3D, pos: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	parent.add_child(l)
	return l


static func _set_box_mat(node: Node3D, mat: Material) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = mat


static func _reduced_motion(game) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get("reduced_motion", false))


static func _reduced_effects(game) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get("reduced_effects", false))


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _sound(game, cue: String, pos: Vector3, pitch := 1.0) -> void:
	if game.has_method("_sound_at"):
		game._sound_at(cue, pos, pitch)


static func _msg(game, text: String, secs := 3.0) -> void:
	if game.has_method("_message"):
		game._message(text, secs)


static func _say(game, qrt: Dictionary, speaker: String, line: String, secs: float, col: Color) -> void:
	if qrt.get("said") is Array:
		(qrt.said as Array).append([speaker, line])
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, secs, col)
