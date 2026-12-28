extends RefCounted

## CHAPTER XII — THE HOUSE OF YESTERDAY (WEST WING: THE HOROLOGIST'S WORKSHOP)
##
## A Guild horologist's workshop in the west wing of the House of Yesterday. The
## player can shift between "yesterday" (the workshop intact, the fire not yet
## set) and "today" (the workshop burnt) at will — the parent chapter owns the
## switch; this part exposes `set_era` (called after `st.yesterday` changes) and
## `can_shift` (called before the switch to reject an unsafe destination).
##
## Each era opens a different route to the same prize, the brass escapement.
##
## Footprint: x = -54..-14, z = -16..16, floor y = 0. The east threshold at
## x = -14, z = -3..3 stays open to the parent hub. Floor, walls and roof are
## owned here.
##
## Layout (single y = 0 floor):
##   · East Entry (x -14..-22): workbenches, ledger, the reactive combat spawn.
##   · Main Hall (x -22..-42): the Clockwork Regulator (kinetic puzzle), the
##     Horologist's Ledger, gear train and benches.
##   · West Alcove (x -42..-54): the Brass Escapement in its case, and the
##     Master Horologist's secret cache.
##
## Puzzle — two physical routes, one per era:
##   · "kinetic" (yesterday, intact): set the Clockwork Regulator's three barrel
##     pins to the code in the Horologist's Ledger (I STOP · II LOOSE · III
##     STOP). The mainspring engages, the gear train runs and the case unseals.
##     Take the escapement.
##   · "physical" (today, burnt): the fire shattered the case and dropped a heavy
##     beam across the alcove. Push the fallen beam clear and pry the escapement
##     free of the wreck.
##
## Both routes set `st.workshop_done = true`. The optional `st.workshop_secret`
## is the Master Horologist's Cache behind a decayed panel. Pushing the beam
## clear stirs the embers — a couple of shriekers wake (modest reactive combat).
##
## Persistent state is JSON-safe and read via `.get`. Runtime node references
## live in `root` metadata under META_KEY with no reference cycles.

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Rings = preload("res://scripts/chapters/cathedral_crossing.gd")
const Combat = preload("res://scripts/combat_systems.gd")
const WINDUP := 2.2
const DIAL_RADIUS := 4.1

const META_KEY := &"house_workshop"
const OWNER_TAG := "house_workshop"

# Strict footprint boundaries (all solids stay inside; the east gap stays clear).
const X_MIN := -54.0
const X_MAX := -14.0
const Z_MIN := -16.0
const Z_MAX := 16.0
const FLOOR_Y := 0.0
const ROOF_Y := 8.0

# Landmark & interaction positions.
const RETURN_GUIDE := Vector3(-15.5, 0.0, 0.0)
const REG_POS := Vector3(-32.0, 0.0, 0.0)
const LEDGER_POS := Vector3(-23.0, 0.0, 6.0)
const ESC_POS := Vector3(-48.0, 0.0, 0.0)
const BARRIER_POS := Vector3(-42.5, 0.6, 0.0)
const SECRET_POS := Vector3(-50.0, 0.0, 9.0)
const SECRET_BAR_POS := Vector3(-48.5, 1.15, 9.0)

# Regulator pins: three knobs, positions 0 = LOOSE, 1 = HALF, 2 = STOP.
const PIN_NAMES := ["I", "II", "III"]
const PIN_CODE := [2, 0, 2]
const PIN_OFFSETS := [
	Vector3(-1.7, 1.15, 0.7),
	Vector3(0.0, 1.15, 1.0),
	Vector3(1.7, 1.15, 0.7),
]

# IDs
const BARRIER_ID := "house_workshop_beam"
const SECRET_BAR_ID := "house_workshop_secret_panel"

# Enemy patrol placements (grounded on y = 0).
const ENEMY_SPAWNS := [
	{"id": "house_shr_0", "kind": "shrieker", "armored": false, "pos": Vector3(-25.0, 0.05, -8.0)},
	{"id": "house_shr_1", "kind": "shrieker", "armored": false, "pos": Vector3(-28.0, 0.05, 8.0)},
	{"id": "house_exe_0", "kind": "executioner", "armored": true, "pos": Vector3(-19.0, 0.05, 4.0)},
	{"id": "house_aco_0", "kind": "acolyte", "armored": false, "pos": Vector3(-37.0, 0.05, -10.0)},
]
const REACTIVE_SPAWNS := [
	{"id": "house_ember_0", "kind": "shrieker", "armored": false, "pos": Vector3(-40.0, 0.05, -6.0)},
	{"id": "house_ember_1", "kind": "shrieker", "armored": false, "pos": Vector3(-40.0, 0.05, 6.0)},
]

# Palette
const AMBER := Color("ffb458")
const EMBER := Color("ff8a3a")
const SEA_CYAN := Color("6bf0ff")
const BRASS_HOT := Color("ffe0a0")


# =============================================================================
# Public API
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"yesterday": false,
		"workshop_done": false,
		"workshop_wound": false,
		"workshop_forced": false,
		"workshop_secret": false,
		"workshop_ledger_read": false,
		"workshop_pins": [0, 0, 0],
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	# Repair JSON-safe defaults (existing values win).
	for key: String in ["dead", "taken", "broken"]:
		if not st.get(key) is Array:
			st[key] = []
	if not st.get("workshop_pins") is Array or (st.workshop_pins as Array).size() != 3:
		st["workshop_pins"] = [0, 0, 0]
	if not st.has("yesterday"):
		st["yesterday"] = false
	for key: String in ["workshop_done", "workshop_wound", "workshop_forced", "workshop_secret", "workshop_ledger_read"]:
		if not st.has(key):
			st[key] = false
	if (st.broken as Array).has(BARRIER_ID):
		st["workshop_forced"] = true

	if not root.has_meta("chapter_id") and not str(game.get("chapter_id")).is_empty():
		root.set_meta("chapter_id", str(game.get("chapter_id")))
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).queue_free()

	var holder := Node3D.new()
	holder.name = "HouseWorkshop"
	root.add_child(holder)

	var m := _make_mats(game)
	var rt := {
		"holder": holder,
		"mats": m,
		"time": 0.0,
		"reacted": false,
	}
	root.set_meta(META_KEY, rt)

	_build_shell(holder, m)
	_build_regulator(holder, m, rt)
	_build_train(holder,m,rt)
	_build_escapement(game, holder, m, rt)
	_build_secret(game, holder, m, rt, st)
	_build_props(game, holder, m, st)
	if not st.get("workshop_dial") is Dictionary or not st.workshop_dial.has_all(["x","z","past"]):
		st.workshop_dial = {}
	_build_dial(rt)
	_build_enemies(game, st)
	_sync_pins(rt, st)
	_sync_visuals(rt, st)
	set_era(game, st)


static func step(game, st: Dictionary, delta: float) -> void:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return
	var rt := runtime(game)
	if rt.is_empty():
		return
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt

	# Physical route (today only): the fallen beam has been pushed clear.
	if not bool(st.get("workshop_forced", false)) and not bool(st.get("yesterday", false)):
		var bar: Node3D = rt.get("barrier")
		if is_instance_valid(bar) and (_flat_dist(bar.global_position, BARRIER_POS) > 1.9 or bar.global_position.y < -1.0):
			_on_forced(game, st, rt)

	_step_regulator(rt, st)
	_step_dial(game, st, rt, dt)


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
	var yesterday := bool(st.get("yesterday", false))
	var done := bool(st.get("workshop_done", false))
	var wound := bool(st.get("workshop_wound", false))
	var forced := bool(st.get("workshop_forced", false))

	# 1. Brass escapement — take (yesterday) or pry (today).
	if not done and _flat_dist(p, ESC_POS) < 2.6:
		if yesterday:
			if not wound:
				if use:
					_msg(game, "THE CASE IS SEALED · WIND THE CLOCKWORK REGULATOR", 3.4)
					_sound(game, "hit", ESC_POS, 0.6)
				return "BRASS ESCAPEMENT · CASE SEALED (WIND THE REGULATOR)"
			if use:
				_claim_escapement(game, st, rt)
			return "[ E ] TAKE THE BRASS ESCAPEMENT"
		if not forced:
			if use:
				_msg(game, "A FALLEN BEAM PINS THE CASE · PUSH IT CLEAR", 3.4)
				_sound(game, "hit", ESC_POS, 0.6)
			return "BRASS ESCAPEMENT · PINNED BY THE FALLEN BEAM"
		if use:
			_claim_escapement(game, st, rt)
		return "[ E ] PRY THE ESCAPEMENT FREE"

	# 2. Regulator pins (kinetic, yesterday only).
	if yesterday and not wound and not done:
		for i in 3:
			if _flat_dist(p, REG_POS + PIN_OFFSETS[i]) < 1.5:
				if use:
					_turn_pin(game, st, rt, i)
				return "[ E ] TURN PIN " + PIN_NAMES[i] + "  •  " + ["LOOSE","HALF","STOP"][int(st.workshop_pins[i])]

	# 3. Fused regulator (today).
	if not yesterday and _flat_dist(p, REG_POS) < 2.4:
		if use:
			_msg(game, "THE FIRE FUSED THE REGULATOR · ITS PINS ARE SNAPPED", 3.0)
			_sound(game, "hit", REG_POS, 0.55)
		return "REGULATOR FUSED · THE PINS ARE SNAPPED"

	# 4. Horologist's Ledger (hints the pin code).
	if _flat_dist(p, LEDGER_POS) < 2.4:
		if use:
			_read_ledger(game, st)
		return "[ E ] READ THE HOROLOGIST'S LEDGER"

	# 5. Master Horologist's Cache (optional secret).
	if SECRET_BAR_ID in st.broken and not bool(st.get("workshop_secret", false)) and _flat_dist(p, SECRET_POS) < 2.4:
		if int(game.flasks) >= 5:
			return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
		if use:
			_claim_secret(game, st, rt)
		return "[ E ] OPEN THE MASTER HOROLOGIST'S CACHE"

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("workshop_done", false)):
		return {"text": "ESCAPEMENT SECURED · RETURN TO THE HUB", "target": RETURN_GUIDE}
	if bool(st.get("yesterday", false)):
		if not bool(st.get("workshop_wound", false)):
			if not bool(st.get("workshop_ledger_read", false)):
				return {"text": "READ THE HOROLOGIST'S LEDGER", "target": LEDGER_POS}
			return {"text": "SET THE THREE REGULATOR PINS", "target": REG_POS}
		return {"text": "TAKE THE BRASS ESCAPEMENT", "target": ESC_POS}
	if not bool(st.get("workshop_forced", false)):
		return {"text": "PUSH THE FALLEN BEAM OFF THE CASE", "target": BARRIER_POS}
	return {"text": "PRY THE BRASS ESCAPEMENT FREE", "target": ESC_POS}


# Called by the parent after `st.yesterday` has been changed.
static func set_era(game, st: Dictionary) -> void:
	if game == null or not is_instance_valid(game.level_root):
		return
	var rt := runtime(game)
	if rt.is_empty():
		return
	var yesterday := bool(st.get("yesterday", false))
	var forced := bool(st.get("workshop_forced", false))
	var done := bool(st.get("workshop_done", false))

	_toggle_solid(rt.get("case"), yesterday)
	_toggle_solid(rt.get("burnt_case"), not yesterday)

	# Fallen beam: active in "today" until cleared, else stowed below the floor.
	var bar: Node3D = rt.get("barrier")
	if is_instance_valid(bar):
		if not yesterday and not forced:
			bar.freeze = false
			bar.linear_velocity = Vector3.ZERO
			bar.angular_velocity = Vector3.ZERO
			bar.rotation = Vector3.ZERO
			bar.visible = true
			bar.global_position = BARRIER_POS
		else:
			bar.freeze = true
			bar.visible = false
			bar.global_position = Vector3(BARRIER_POS.x, -20.0, BARRIER_POS.z)

	_set_pins_era(rt, yesterday)
	if yesterday:
		_sync_pins(rt,st)
	rt.live.visible = yesterday
	rt.burnt.visible = not yesterday

	# Ambience: amber (yesterday) vs ember (today).
	var rl: OmniLight3D = rt.get("regulator_light")
	if is_instance_valid(rl):
		rl.light_color = AMBER if yesterday else EMBER
		rl.light_energy = 1.6 if yesterday else 0.9
	var cl: OmniLight3D = rt.get("case_light")
	if is_instance_valid(cl):
		cl.visible = yesterday
		cl.light_color = SEA_CYAN if done else AMBER
	var bl: OmniLight3D = rt.get("burnt_light")
	if is_instance_valid(bl):
		bl.visible = not yesterday
		bl.light_energy = 1.6 if not yesterday else 0.0


# Called by the parent before toggling `st.yesterday` to reject an unsafe shift.
static func can_shift(game, st: Dictionary) -> bool:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return true
	var p: Vector3 = game.player.global_position
	var yesterday := bool(st.get("yesterday", false))
	if yesterday:
		# Destination: today (burnt). The fallen beam spans the alcove mouth
		# unless it has already been cleared.
		if not st.get("workshop_forced", false) and absf(p.x-BARRIER_POS.x)<.95 and absf(p.z)<2.7:
			return false
	else:
		# Destination: yesterday (intact). The solid escapement case reappears.
		if _flat_dist(p, ESC_POS) < 1.6:
			return false
	return true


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
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.62, 0.66, 0.30)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.3
	glass.emission_enabled = true
	glass.emission = Color("2a3a44")
	glass.emission_energy_multiplier = 0.4

	var char_stone: StandardMaterial3D = gm.stone.duplicate()
	char_stone.albedo_color = Color("3a3330")
	char_stone.roughness = 0.95

	var char_timber: StandardMaterial3D = gm.timber.duplicate()
	char_timber.albedo_color = Color("2e2420")
	char_timber.roughness = 1.0

	var brass_lit := StandardMaterial3D.new()
	brass_lit.albedo_color = BRASS_HOT
	brass_lit.metallic = 0.9
	brass_lit.roughness = 0.35
	brass_lit.emission_enabled = true
	brass_lit.emission = BRASS_HOT
	brass_lit.emission_energy_multiplier = 1.6

	return {
		"glass": glass,
		"char_stone": char_stone,
		"char_timber": char_timber,
		"brass_lit": brass_lit,
		"stone": gm.stone,
		"dark": gm.dark,
		"basalt": gm.basalt,
		"floor": gm.floor,
		"timber": gm.timber,
		"iron": gm.iron,
		"brass": gm.brass,
		"copper": gm.copper,
		"mana": gm.mana,
		"ember": gm.ember,
		"cinder": gm.cinder,
	}


# =============================================================================
# Builders — Shell (floor, roof, walls, east threshold)
# =============================================================================

static func _build_shell(holder: Node3D, m: Dictionary) -> void:
	var cx := (X_MIN + X_MAX) * 0.5
	var t := 0.6
	L.slab(holder, "workshop_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, Z_MAX - Z_MIN), FLOOR_Y, m.floor)
	L.box(holder, "workshop_roof", Vector3(cx, ROOF_Y, 0.0), Vector3(X_MAX - X_MIN - 0.04, 0.7, Z_MAX - Z_MIN - 0.04), m.dark, true)

	# Outer walls — inner faces land exactly on the footprint boundary.
	L.box(holder, "wall_north", Vector3(cx, 4.0, Z_MAX - t * 0.5), Vector3(X_MAX - X_MIN, 8.0, t), m.stone, true)
	L.box(holder, "wall_south", Vector3(cx, 4.0, Z_MIN + t * 0.5), Vector3(X_MAX - X_MIN, 8.0, t), m.stone, true)
	L.box(holder, "wall_west", Vector3(X_MIN + t * 0.5, 4.0, 0.0), Vector3(t, 8.0, Z_MAX - Z_MIN), m.stone, true)

	# East wall (x = X_MAX) split around the 6m threshold (z -3..3) to the hub.
	var ex := X_MAX - t * 0.5
	L.box(holder, "wall_east_n", Vector3(ex, 4.0, 9.5), Vector3(t, 8.0, 13.0), m.stone, true)
	L.box(holder, "wall_east_s", Vector3(ex, 4.0, -9.5), Vector3(t, 8.0, 13.0), m.stone, true)
	L.box(holder, "wall_east_header", Vector3(ex, 6.2, 0.0), Vector3(t, 3.6, 6.0), m.stone, true)
	L.box(holder, "wall_east_lintel", Vector3(ex + 0.07, 3.75, 0.0), Vector3(t + 0.06, 0.26, 6.6), m.brass, false)
	_light(holder, Vector3(cx, 7.0, 0.0), Color("9ac8d8"), 1.4, 20.0)


# =============================================================================
# Builders — Clockwork Regulator (the kinetic puzzle)
# =============================================================================

static func _build_regulator(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var reg := Node3D.new()
	reg.name = "ClockworkRegulator"
	reg.position = REG_POS
	holder.add_child(reg)
	L.box(reg, "reg_plinth", Vector3(0.0, 0.5, 0.0), Vector3(3.0, 1.0, 2.6), m.stone, true)
	L.cylinder(reg, "reg_column", Vector3(0.0, 1.9, 0.0), 0.6, 2.2, m.brass, false, 12)
	L.cylinder(reg, "reg_face", Vector3(0.0, 3.2, 0.42), 1.25, 0.18, m.brass, false, 16)
	L.cylinder(reg, "reg_face_inner", Vector3(0.0, 3.2, 0.52), 0.95, 0.08, m.char_stone, false, 16)
	rt.gear = L.cylinder(reg, "reg_gear", Vector3(0.0, 3.7, 0.0), 0.9, 0.22, m.copper, false, 12)
	L.cylinder(reg, "reg_gear_hub", Vector3(0.0, 3.7, 0.0), 0.26, 0.3, m.brass, false, 10)
	for i in 8:
		var ang := float(i) * TAU / 8.0
		L.box(rt.gear, "reg_gear_tooth_%d" % i, Vector3(sin(ang) * 0.95, 0, cos(ang) * 0.95), Vector3(0.2, 0.24, 0.2), m.brass, false)

	rt.pins = []
	rt.pin_knobs = []
	rt.pin_pointers = []
	for i in 3:
		var pin := Node3D.new()
		pin.name = "regulator_pin_" + PIN_NAMES[i]
		pin.position = PIN_OFFSETS[i]
		reg.add_child(pin)
		L.box(pin, "pin_socket", Vector3(0.0, 0.0, 0.0), Vector3(0.4, 0.3, 0.4), m.iron, false)
		var knob := L.cylinder(pin, "pin_knob", Vector3(0.0, 0.22, 0.0), 0.16, 0.24, m.brass, false, 10)
		var pointer := L.box(pin, "pin_pointer", Vector3(0.0, 0.28, 0.0), Vector3(0.05, 0.03, 0.42), m.ember, false)
		rt.pin_knobs.append(knob)
		rt.pin_pointers.append(pointer)
		rt.pins.append(pin)
		var pin_lbl := _sign(reg, PIN_OFFSETS[i] + Vector3(0.0, 0.02, 0.25), PIN_NAMES[i], AMBER)
		pin_lbl.pixel_size = 0.0035
		Signs.board(pin_lbl, 0.0, m, {"mat": m.iron})

	var reg_lbl := _sign(holder, REG_POS + Vector3(0.0, 0.55, 1.36), "CLOCKWORK REGULATOR", AMBER)
	reg_lbl.pixel_size = 0.0045
	Signs.board(reg_lbl, 0.0, m, {"mat": m.iron})
	rt.regulator = reg
	rt.regulator_light = _light(holder, REG_POS + Vector3(0.0, 4.0, 0.0), AMBER, 1.6, 7.0)


# =============================================================================
# Builders — Escapement (intact case, burnt case, fallen beam)
# =============================================================================

static func _build_escapement(game, holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Shared pedestal.
	L.box(holder, "esc_pedestal", ESC_POS + Vector3(0.0, 0.55, 0.0), Vector3(1.5, 1.1, 1.5), m.stone, true)

	# Yesterday (intact): the locked glass case.
	var case := Node3D.new()
	case.name = "EscapementCase"
	case.position = ESC_POS + Vector3(0.0, 1.1, 0.0)
	holder.add_child(case)
	L.box(case, "case_base", Vector3(0.0, 0.0, 0.0), Vector3(1.25, 0.2, 1.25), m.brass, true)
	L.box(case, "case_glass", Vector3(0.0, 0.55, 0.0), Vector3(1.1, 1.1, 1.1), m.glass, true)
	L.cylinder(case, "escape_wheel", Vector3(0.0, 0.55, 0.0), 0.4, 0.1, m.brass_lit, false, 10)
	L.cylinder(case, "escape_anchor", Vector3(0.0, 0.6, 0.0), 0.14, 0.5, m.copper, false, 8)
	rt.case_lid = L.box(case, "case_lid", Vector3(0.0, 1.12, 0.0), Vector3(1.3, 0.14, 1.3), m.brass, false)
	rt.case = case
	rt.case_light = _light(holder, ESC_POS + Vector3(0.0, 1.8, 0.0), AMBER, 1.4, 6.0)

	# Today (burnt): shattered glass, exposed wheel, charred base.
	var burnt := Node3D.new()
	burnt.name = "BurntEscapement"
	burnt.position = ESC_POS + Vector3(0.0, 1.1, 0.0)
	holder.add_child(burnt)
	L.box(burnt, "burnt_base", Vector3(0.0, 0.0, 0.0), Vector3(1.25, 0.2, 1.25), m.char_stone, true)
	L.cylinder(burnt, "burnt_wheel", Vector3(0.0, 0.15, 0.0), 0.4, 0.1, m.cinder, false, 10)
	for i in 4:
		var ang := float(i) * PI * 0.5 + 0.3
		var shard := L.box(burnt, "glass_shard_%d" % i, Vector3(sin(ang) * 0.42, 0.35 + float(i % 2) * 0.25, cos(ang) * 0.42), Vector3(0.12, 0.4, 0.05), m.glass, false)
		shard.rotation.y = -ang
		shard.rotation.z = 0.2 * float(i % 2 + 1)
	rt.burnt_case = burnt
	rt.burnt_light = _light(holder, ESC_POS + Vector3(0.0, 1.8, 0.0), EMBER, 1.6, 5.0)

	# Today (burnt): the fallen beam across the alcove mouth (physical route).
	var beam := L.add_pushable_block(game, BARRIER_POS, BARRIER_ID, Vector3(0.9, 0.9, 4.4), m.char_timber)
	beam.set_meta("interact_hint", "FALLEN BEAM — PUSH [G] OR REPULSE [Q]")
	rt.barrier = beam

	var esc_lbl := _sign(holder, ESC_POS + Vector3(0.81, 0.58, 0.0), "BRASS ESCAPEMENT", SEA_CYAN)
	esc_lbl.pixel_size = 0.004
	Signs.board(esc_lbl, PI * 0.5, m, {"mat": m.iron})


# =============================================================================
# Builders — Secret cache
# =============================================================================

static func _build_secret(game, holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	if not st.broken.has(SECRET_BAR_ID):
		L.add_rotten_barricade(game, SECRET_BAR_POS, SECRET_BAR_ID, Vector3(0.5, 2.3, 3.6), true)
		for b: RigidBody3D in game.breakables:
			if is_instance_valid(b) and str(b.get_meta("id", "")) == SECRET_BAR_ID:
				rt.secret_bar = b
				for side: float in [-1.0, 1.0]:
					L.box(b, "batten", Vector3(0.29, 0, side * 1.52), Vector3(0.1, 2.22, 0.18), m.char_timber, false)
					for y in [-0.88, 0.88]:
						L.cylinder(b, "nail", Vector3(0.35, y, side * 1.52), 0.045, 0.04, m.brass, false, 8).rotation.z = PI / 2
				L.box(b, "brace", Vector3(0.29, 0, 0), Vector3(0.1, 0.2, 3.35), m.char_timber, false).rotation.x = 0.56
				break
	var chest := Node3D.new()
	chest.name = "MastersCache"
	chest.position = SECRET_POS
	holder.add_child(chest)
	L.box(chest, "cache_body", Vector3(0.0, 0.34, 0.0), Vector3(1.15, 0.68, 0.78), m.char_timber, true)
	L.box(chest, "cache_band", Vector3(0.0, 0.35, 0.0), Vector3(1.2, 0.12, 0.82), m.brass, false)
	rt.secret_lid = L.box(chest, "cache_lid", Vector3(0.0, 0.72, 0.0), Vector3(1.2, 0.14, 0.82), m.timber, false)
	rt.secret = chest
	rt.secret_light = _light(holder, SECRET_POS + Vector3(0.0, 1.15, 0.0), Color("ffd875"), 0.0 if bool(st.get("workshop_secret", false)) else 2.0, 5.5)


# =============================================================================
# Builders — Props, enemies
# =============================================================================

static func _build_props(game, holder: Node3D, m: Dictionary, _st: Dictionary) -> void:
	for i in 3:
		var bx := -30.0 + float(i) * 6.0
		L.box(holder, "workbench_%d" % i, Vector3(bx, 0.5, 12.5), Vector3(3.2, 1.0, 1.2), m.timber, true)
		L.box(holder, "bench_vice_%d" % i, Vector3(bx, 1.15, 13.0), Vector3(0.5, 0.5, 0.3), m.iron, false)

	L.box(holder, "ledger_crate", LEDGER_POS + Vector3(0.0, 0.45, 0.0), Vector3(0.92, 0.9, 0.72), m.char_stone, true)
	var book := L.box(holder, "ledger_folio", LEDGER_POS + Vector3(0.0, 0.95, 0.0), Vector3(0.46, 0.07, 0.34), m.brass, false)
	book.rotation.y = 0.28
	_light(holder, LEDGER_POS + Vector3(0.0, 1.35, 0.0), AMBER, 1.2, 4.2)

	L.add_alchemical_font(game, Vector3(-22.0, 0.0, -9.0))
	game._pickup(Vector3(-17.5, 0.6, 8.0), "mana", "house_mana_entry")
	game._torch(Vector3(-20.0, 3.0, 14.0))
	game._torch(Vector3(-20.0, 3.0, -14.0))
	game._pot(Vector3(-26.0, 0.0, 4.0), "house_pot_0", "mana")
	game._pot(Vector3(-44.0, 0.0, 11.0), "house_pot_1", "flask")
	game._pot(Vector3(-35.0, 0.0, -12.0), "house_pot_2", "green")


static func _build_enemies(game, st: Dictionary) -> void:
	if not st.has("workshop_watch"):
		st.workshop_watch = not st.workshop_done and ENEMY_SPAWNS.any(func(spec): return not spec.id in st.dead)
	if st.workshop_watch:
		game._enemy(Vector3(-38., .05, 4.), true, "house_exe_1", false, "executioner")
	if st.get("workshop_forced",false):
		for spec: Dictionary in REACTIVE_SPAWNS:
			game._enemy(spec.pos,bool(spec.armored),str(spec.id),false,str(spec.kind))
	for spec: Dictionary in ENEMY_SPAWNS:
		game._enemy(spec.pos, bool(spec.armored), str(spec.id), false, str(spec.kind))


# =============================================================================
# Step
# =============================================================================

# The gear train casts its dial on the floor. Turn the hour before the
# hand gets back to twelve and the stroke falls in the abandoned hour.
static func _build_dial(rt: Dictionary) -> void:
	var dial := Node3D.new()
	rt.holder.add_child(dial)
	rt.dial = dial
	dial.visible = false
	rt.stroke = 0.
	rt.ink = rt.mats.brass_lit.duplicate()
	rt.ink.metallic = .2
	Rings._ring(dial, Vector3.UP * .08, DIAL_RADIUS, rt.ink, .05)
	Rings._ring(dial, Vector3.UP * .08, .42, rt.ink, .048)
	rt.hand = Node3D.new()
	dial.add_child(rt.hand)
	L.box(rt.hand, "hand", Vector3(0, .1, -1.9), Vector3(.115, .04, 3.), rt.ink, false)
	rt.teeth = Node3D.new()
	dial.add_child(rt.teeth)
	for i in 36:
		var a := i * TAU / 36.
		var ray := Vector3.FORWARD.rotated(Vector3.UP, a)
		var tick := i % 3 == 0
		L.box(dial, "minute", ray * 3.62 + Vector3.UP * .08, Vector3(.085, .035, .63 if tick else .22), rt.ink, false).rotation.y = a
		L.box(rt.teeth, "tooth", ray * 3.12 + Vector3.UP * .44, Vector3(.34, .87, .36), rt.mats.brass, false).rotation.y = a
	Rings._ring(rt.teeth, Vector3.UP * .5, 2.88, rt.ink, .18)
	rt.glow = _light(dial, Vector3.UP * 1.2, EMBER, 1.6, 6.)


static func _step_dial(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var p: Vector3 = game.player.position
	var inside := _in_bounds(p)
	var near := false
	for guard in game.enemies:
		# Leave the rest of the house out of the fight.
		if not str(guard.get_meta("id")).begins_with("house_"):
			continue
		guard.set_meta("dormant", not inside and int(guard.get_meta("hp", 1)) >= int(guard.get_meta("max_hp", 1)))
		if guard.position.distance_to(p) < 10.:
			near = true
	if not inside or game.enemies.is_empty():
		rt.dial.visible = false
		rt.stroke = 0.
		st.workshop_dial.clear()
		return
	if rt.stroke == 0.:
		if st.workshop_dial.is_empty():
			if not near:
				return
			st.workshop_dial = {"x":clampf(p.x, -49., -18.5), "z":clampf(p.z, -11., 11.), "past":st.yesterday}
		# The floor remembers where the hand started. Reload with a full turn.
		var mark: Dictionary = st.workshop_dial
		rt.dial.position = Vector3(mark.x, 0., mark.z)
		rt.dial.visible = true
		_sound(game, "gear_grind", rt.dial.position)
		_msg(game, "THE CLOCK WILL STRIKE  ·  TURN THE HOUR OR STEP CLEAR", WINDUP)
	rt.stroke += dt
	var t: float = rt.stroke - WINDUP
	if t > .75:
		rt.dial.visible = false
		if t > 3.:
			rt.stroke = 0.
		return
	if not st.workshop_dial.is_empty():
		rt.turned = st.workshop_dial.past != st.yesterday
	var colour := SEA_CYAN if rt.turned else EMBER
	rt.ink.albedo_color = colour
	rt.ink.emission = colour
	rt.glow.light_color = colour
	rt.glow.light_energy = 4. if t >= 0. and not game.settings.get("reduced_effects", false) else 1.6
	rt.hand.rotation.y = minf(1., rt.stroke / WINDUP) * TAU * (1. if rt.turned else -1.)
	rt.teeth.visible = t >= 0.
	rt.teeth.scale.y = .02 + smoothstep(0., .12, t) * (1. - smoothstep(.32, .75, t))
	rt.teeth.rotation.y = maxf(0., t) * (1. if rt.turned else -1.)
	if t < 0. or st.workshop_dial.is_empty():
		return
	st.workshop_dial = {}
	_strike(game, rt.dial.position, rt.turned)


static func _strike(game, at: Vector3, turned: bool) -> void:
	_sound(game, "iron_release", at, 1.25 if turned else .75)
	if not turned and _flat_dist(game.player.position, at) <= DIAL_RADIUS:
		game._hurt(10, at, EMBER, null, 1)
	for guard in game.enemies.duplicate():
		if _flat_dist(guard.position, at) <= DIAL_RADIUS:
			Combat._stagger(guard, 1.8 if turned else .45)
			game._damage_enemy(guard, 85 if turned else 25, false)


static func _step_regulator(rt: Dictionary, st: Dictionary) -> void:
	var wound := bool(st.get("workshop_wound", false))
	var gear: Node3D = rt.get("gear")
	if is_instance_valid(gear):
		gear.rotation.y = fposmod(float(rt.time) * (2.6 if wound else 0.0), TAU)
	for i in rt.wheels.size():
		var wheel: Node3D = rt.wheels[i]
		wheel.rotation.z = (1. if i%2 else -1.) * (rt.time * (.74 if wound else .09) if st.yesterday else .5)


static func _on_forced(game, st: Dictionary, rt: Dictionary) -> void:
	st["workshop_forced"] = true
	if game.held_body == rt.barrier:
		game._toggle_grasp()
	var bar: Node3D = rt.get("barrier")
	if is_instance_valid(bar):
		bar.freeze = true
		bar.visible = false
		bar.global_position = Vector3(BARRIER_POS.x, -20.0, BARRIER_POS.z)
	_sound(game, "iron_release", BARRIER_POS, 0.9)
	_banner(game, "THE BEAM GIVES WAY · THE ESCAPEMENT IS FREE", EMBER)
	_msg(game, "PUSHED CLEAR · PRY THE BRASS ESCAPEMENT", 3.2)
	# Modest reactive combat: the embers stir.
	if not bool(rt.get("reacted", false)) and game.has_method("_enemy"):
		rt["reacted"] = true
		for spec: Dictionary in REACTIVE_SPAWNS:
			game._enemy(spec.pos, bool(spec.armored), str(spec.id), false, str(spec.kind))


# =============================================================================
# Actions
# =============================================================================

static func _claim_escapement(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("workshop_done", false)):
		return
	st["workshop_done"] = true
	_sync_visuals(rt, st)
	_sound(game, "pickup", ESC_POS, 1.0)
	_sound(game, "bell", ESC_POS, 1.25)
	_banner(game, "BRASS ESCAPEMENT SECURED!", SEA_CYAN)
	if game.has_method("_story_event"):
		game._story_event(
			"house_workshop_escapement",
			"THE BRASS ESCAPEMENT",
			"The escapement came away whole — a cage of brass teeth that refuses to turn for the wrong hand. Whatever the House of Yesterday is counting toward, this is the heart that keeps its time.",
			"BRASS ESCAPEMENT SECURED"
		)
	else:
		_msg(game, "BRASS ESCAPEMENT SECURED", 4.2)


static func _claim_secret(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("workshop_secret", false)):
		return
	st["workshop_secret"] = true
	_sync_visuals(rt, st)
	game.mana = mini(int(game.max_mana), int(game.mana) + 40)
	game.flasks = int(game.flasks) + 1
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	_sound(game, "pickup", SECRET_POS, 1.0)
	_banner(game, "MASTER HOROLOGIST'S CACHE (+1 FLASK)", Color("ffd875"))
	if game.has_method("_story_event"):
		game._story_event(
			"house_workshop_secret",
			"MASTER HOROLOGIST'S CACHE",
			"Beneath a false panel: a mainspring of seamless brass, a jewelled balance wheel, and a folded note. 'Keep the regulator at STOP, LOOSE, STOP. Time forgives the hand that lets the wheels rest.'",
			"SECRET: MASTER'S CACHE LOOTED"
		)


static func _read_ledger(game, st: Dictionary) -> void:
	st["workshop_ledger_read"] = true
	_sound(game, "pickup", LEDGER_POS, 0.85)
	if game.has_method("_story_event"):
		game._story_event(
			"house_workshop_ledger",
			"HOROLOGIST'S LEDGER",
			"The escapement case opens for one combination and one only. Pin I — STOP. Pin II — LOOSE. Pin III — STOP. If the house burns again before the wheels rest, prise the case from the wreck instead.",
			"LEDGER READ · PIN I STOP · PIN II LOOSE · PIN III STOP"
		)
	else:
		_msg(game, "LEDGER: PIN I STOP · PIN II LOOSE · PIN III STOP", 3.8)


static func _turn_pin(game, st: Dictionary, rt: Dictionary, i: int) -> void:
	var pins: Array = st.get("workshop_pins", [0, 0, 0])
	while pins.size() < 3:
		pins.append(0)
	pins[i] = (int(pins[i]) + 1) % 3
	st["workshop_pins"] = pins
	_sound(game, "key_turn", REG_POS, 1.0)
	_sync_pins(rt, st)
	if _pins_match(pins):
		st["workshop_wound"] = true
		_sync_visuals(rt, st)
		_sound(game, "bell", REG_POS, 1.2)
		_banner(game, "THE REGULATOR SETS · THE CASE UNSEALS", AMBER)
		_msg(game, "MAINSPRING ENGAGED · TAKE THE ESCAPEMENT", 3.2)


static func _pins_match(pins: Array) -> bool:
	return pins.size() >= 3 and int(pins[0]) == PIN_CODE[0] and int(pins[1]) == PIN_CODE[1] and int(pins[2]) == PIN_CODE[2]


# =============================================================================
# Visual sync
# =============================================================================

static func _sync_pins(rt: Dictionary, st: Dictionary) -> void:
	var pins: Array = st.get("workshop_pins", [0, 0, 0])
	var pointers: Array = rt.get("pin_pointers", [])
	for i in 3:
		if i >= pointers.size():
			break
		var node: Node3D = pointers[i]
		if is_instance_valid(node):
			var pos := int(pins[i]) if i < pins.size() else 0
			node.rotation.y = lerpf(-0.9, 0.9, float(pos) / 2.0)


static func _sync_visuals(rt: Dictionary, st: Dictionary) -> void:
	var wound := bool(st.get("workshop_wound", false))
	var done := bool(st.get("workshop_done", false))
	var secret_taken := bool(st.get("workshop_secret", false))

	var lid: Node3D = rt.get("case_lid")
	if is_instance_valid(lid):
		lid.rotation.x = -1.2 if (wound or done) else 0.0
	var cl: OmniLight3D = rt.get("case_light")
	if is_instance_valid(cl):
		cl.light_color = SEA_CYAN if done else AMBER
		cl.light_energy = 0.7 if done else 1.4

	var sld: Node3D = rt.get("secret_lid")
	if is_instance_valid(sld):
		sld.rotation.z = -1.35 if secret_taken else 0.0
	var sl: OmniLight3D = rt.get("secret_light")
	if is_instance_valid(sl):
		sl.light_energy = 0.0 if secret_taken else 2.0


static func _toggle_solid(node: Node, on: bool) -> void:
	if not is_instance_valid(node):
		return
	node.visible = on
	for c in node.find_children("*", "StaticBody3D", true, false):
		(c as StaticBody3D).collision_layer = L.LAYER_WORLD if on else 0


static func _set_pins_era(rt: Dictionary, yesterday: bool) -> void:
	var mats: Dictionary = rt.get("mats", {})
	var knobs: Array = rt.get("pin_knobs", [])
	var pointers: Array = rt.get("pin_pointers", [])
	for i in 3:
		if i < knobs.size():
			var knob: Node3D = knobs[i]
			if is_instance_valid(knob):
				var mi := _first_mesh(knob)
				if mi != null:
					mi.material_override = mats.get("brass") if yesterday else mats.get("char_stone")
		if i < pointers.size():
			var ptr: Node3D = pointers[i]
			if is_instance_valid(ptr) and not yesterday:
				ptr.rotation.y = -0.75 - float(i) * 0.12


static func _first_mesh(node: Node3D) -> MeshInstance3D:
	for c in node.get_children():
		if c is MeshInstance3D:
			return c as MeshInstance3D
	return null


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


static func _build_train(root: Node3D, m: Dictionary, rt: Dictionary):
	rt.live = Node3D.new()
	rt.burnt = Node3D.new()
	root.add_child(rt.live)
	root.add_child(rt.burnt)
	rt.wheels = []
	# Three bays of counter-rotating gears drive the escapement behind them.
	for x in [-42.5,-32.,-21.5]:
		for side: int in [-1,1]:
			var p := Vector3(x,0,side*6.7)
			L.cylinder(root,"foot",p+Vector3.UP*.47,.92,.94,m.basalt,true,8)
			L.cylinder(root,"axle_post",p+Vector3.UP*3.8,.48,7.6,m.iron,true,12)
			for y in [1.,1.3,4.3,6.4]:
				L.cylinder(root,"brass_band",p+Vector3.UP*y,.55,.16,m.brass)
			L.box(root,"shaft",Vector3(x,5.63,side*10.8),Vector3(.3,.3,8.7),m.copper,false)
			var wheel := Node3D.new()
			root.add_child(wheel)
			wheel.position = Vector3(x,4.45,side*5.87)
			rt.wheels.append(wheel)
			L.cylinder(wheel,"boss",Vector3.ZERO,.49,1.8,m.brass,false,12).rotation.x = PI/2
			for i in 16:
				var a := TAU*i/16.
				var r := Vector3(sin(a),cos(a),0)
				L.box(wheel,"rim",r*2.13,Vector3(.86,.27,.31),m.copper,false).rotation.z=-a
				L.box(wheel,"tooth",r*2.33,Vector3(.25,.24,.28),m.brass,false).rotation.z=-a
				if i%2==0:
					L.box(wheel,"spoke",r*1.15,Vector3(.19,1.94,.17),m.brass,false).rotation.z=-a
			L.box(rt.live,"furnace",Vector3(x,3.75,side*15.32),Vector3(5.5,4.8,.1),m.brass_lit,false)
			for n in range(-2,3):
				L.box(root,"vent",Vector3(x+n*1.12,3.75,side*15.18),Vector3(.16,5.1,.21),m.iron,false)
			_light(rt.live,p+Vector3.UP*4,AMBER,2.,8.)
			_light(rt.burnt,p+Vector3.UP*2,EMBER,.9,6.)
		L.box(root,"girder",Vector3(x,7.,0),Vector3(.48,.53,30.7),m.iron,false)
	for z in [7.,11.]:
		L.box(root,"locker",Vector3(-51,1.55,z),Vector3(5,3.1,.32),m.timber,true)
	L.box(root,"locker_top",Vector3(-51,2.8,9),Vector3(5,1.2,4),m.timber,true)
