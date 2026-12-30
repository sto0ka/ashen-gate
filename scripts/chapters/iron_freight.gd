extends RefCounted

## CHAPTER XIII — THE IRON PILGRIMAGE (FREIGHT / BOILER WAGON)
##
## A freight wagon of the moving cathedral train, its steam long cold in the
## frozen wastes. The parent chapter owns the train and the gangways fore and
## aft; this part owns the wagon's floor, its windowed side walls, its roof and
## the boiler that must be brought back to steam.
##
## Footprint: x = -6..6, z = -28..-4, floor y = 0. The north end (z = -4) and
## south end (z = -28) stay open across x -2.5..2.5 to the parent's gangways,
## and are sealed everywhere else. Every solid lives inside this footprint.
##
## Two distinct physical routes to the same steam:
##   · COAL (kinetic): push two coal blocks across the deck into the firebox
##     grate. When both are over the grate the fire catches.
##   · COCKS (tactile): turn the three steam cocks to HALF · SHUT · OPEN (the
##     code in the stoker's log). The frozen feed thaws and the boiler primes.
## Either route sets `st.freight_done = true`. The optional `st.freight_secret`
## is the stoker's cache behind a rotten panel on the west catwalk.
##
## A catwalk at y = 2.65 loops the boiler — up the east stairs, around the south
## and down the west — so the wagon reads as two levels. Restoring steam wakes a
## pair of frost-touched shriekers and vents both sides of the firebox.
##
## Persistent state is JSON-safe and read via `.get`. Runtime node references
## live in `root` metadata under META_KEY with no reference cycles.

const Trim = preload("res://scripts/chapters/cathedral_crossing.gd")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")

const META_KEY := &"iron_freight"

# Strict footprint boundaries (all solids stay inside).
const X_MIN := -6.0
const X_MAX := 6.0
const Z_MIN := -28.0
const Z_MAX := -4.0
const FLOOR_Y := 0.0
const ROOF_Y := 5.25
const CATWALK_Y := 2.65
const WALL_T := 0.5

# Landmark & interaction positions.
const RETURN_GUIDE := Vector3(0.0, 0.0, -5.5)
const BOILER_POS := Vector3(0.0, 0.0, -16.0)
const BOILER_R := 2.2
const BOILER_FRONT := Vector3(0.0, 0.0, -11.0)
# Mirrored across the centre aisle. The stairs and the middle cock stay clear.
const VENT := AABB(Vector3(1.0, -0.2, -11.35), Vector3(2.6, 1.6, 3.1))
const WARNING_TIME := 2.5
const VENT_PERIOD := 5.0
const VENTS_SHUT := 12.0
const GRATE_CENTER := Vector3(0.0, 0.0, -10.3)
const GRATE_HALF_X := 1.7
const GRATE_HALF_Z := 1.5
const LOG_POS := Vector3(-5.03, 0.0, -5.21)
const SECRET_BAR_POS := Vector3(-5.02, 3.65, -21.0)
const SECRET_BAR_ID := "iron_freight_secret_panel"
const SECRET_POS := Vector3(-4.92, 2.65, -21.0)

# Steam cocks: three wheels, positions 0 = OPEN, 1 = HALF, 2 = SHUT.
const VALVE_NAMES := ["I", "II", "III"]
const VALVE_CODE := [1, 2, 0]
const VALVE_POS := [
	Vector3(-1.5, 2.75, -11.9),
	Vector3(0.0, 2.95, -11.9),
	Vector3(1.5, 2.75, -11.9),
]

const COAL_START := [Vector3(-2.2, 0.7, -6.6), Vector3(2.2, 0.7, -6.6)]
const COAL_IDS := ["iron_freight_coal_0", "iron_freight_coal_1"]

# Enemy patrol placements (grounded on y = 0).
const ENEMY_SPAWNS := [
	{"id": "iron_freight_aco_0", "kind": "acolyte", "armored": false, "pos": Vector3(2.8, 0.05, -13.0)},
	{"id": "iron_freight_shr_0", "kind": "shrieker", "armored": false, "pos": Vector3(-4.2, 0.05, -24.0)},
]
const REACTIVE_SPAWNS := [
	{"id": "iron_freight_frost_0", "kind": "shrieker", "armored": false, "pos": Vector3(4.6, 0.05, -18.4)},
	{"id": "iron_freight_frost_1", "kind": "shrieker", "armored": false, "pos": Vector3(-4.6, 0.05, -18.4)},
]

# Palette
const STEAM_CYAN := Color("9fe8ff")
const AMBER := Color("ffb458")
const EMBER := Color("ff8a3a")
const BRASS_HOT := Color("ffe0a0")


# =============================================================================
# Public API
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"freight_done": false,
		"freight_secret": false,
		"freight_valves": [0, 0, 0],
		"freight_stoked": false,
		"freight_primed": false,
		"freight_route": "",
		"freight_log_read": false,
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	# Repair JSON-safe defaults (existing values win).
	for key: String in ["dead", "taken", "broken"]:
		if not st.get(key) is Array:
			st[key] = []
	if not st.get("freight_valves") is Array or (st.freight_valves as Array).size() != 3:
		st["freight_valves"] = [0, 0, 0]
	for key: String in ["freight_done", "freight_secret", "freight_stoked", "freight_primed", "freight_log_read"]:
		if not st.has(key):
			st[key] = false
	if not st.has("freight_route"):
		st["freight_route"] = ""
	# Pages written with the first released build still name its old code.
	if game.get("journal_entries") is Array:
		for page in game.journal_entries:
			for word: Array in [["SHUT · OPEN · SHUT", "HALF · SHUT · OPEN"], ["Shut · Open · Shut", "Half · Shut · Open"]]:
				if page is Dictionary and word[0] in str(page.get("body", "")):
					page.body = str(page.body).replace(word[0], word[1])

	if not root.has_meta("chapter_id") and not str(game.get("chapter_id")).is_empty():
		root.set_meta("chapter_id", str(game.get("chapter_id")))
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).queue_free()

	var holder := Node3D.new()
	holder.name = "IronFreight"
	root.add_child(holder)

	var m := _make_mats(game)
	var rt := {
		"holder": holder,
		"mats": m,
		"time": 0.0,
		"vent_time": 0.0,
	}
	root.set_meta(META_KEY, rt)

	_build_shell(holder, m)
	_build_boiler(holder, m, rt)
	_build_firebox(holder, m, rt)
	_build_valves(holder, m, rt)
	_build_coal(game, holder, m, rt)
	_build_catwalk(holder, m, rt)
	_build_secret(game, holder, m, rt, st)
	_build_props(game, holder, m)
	_build_enemies(game, rt)
	_sync_valves(rt, st)
	_sync_steam(rt, st)
	_sync_visuals(rt, st)


static func step(game, st: Dictionary, delta: float) -> void:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return
	var rt := runtime(game)
	if rt.is_empty():
		return
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt

	# Kinetic route: both coal blocks over the grate lights the fire.
	if not bool(st.get("freight_done", false)) and not bool(st.get("freight_stoked", false)):
		var in_grate := 0
		for i in 2:
			var blk: Node3D = rt.get("coal_%d" % i)
			if is_instance_valid(blk) and _in_grate(blk.global_position):
				in_grate += 1
		if in_grate >= 2:
			st["freight_stoked"] = true
			_restore_steam(game, st, rt, "coal")
		if in_grate > 0:
			_wake(rt.watch, true)

	# Either stoking or turning a cock draws the watch. Both groups can
	# also be attacked before the boiler is hot.
	var hot := bool(st.freight_done)
	_wake(rt.watch, hot or game.player.position.z < -11.4 or st.freight_valves != [0, 0, 0])
	_wake(rt.frost, hot)
	if hot:
		_step_vents(game, rt, dt)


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
	var done := bool(st.get("freight_done", false))

	# 1. Stoker's cache (optional secret, behind the smashed panel).
	if SECRET_BAR_ID in st.broken and not bool(st.get("freight_secret", false)) and p.distance_to(SECRET_POS) < 2.4:
		if int(game.flasks) >= 5:
			return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
		if use:
			_claim_secret(game, st, rt)
		return "[ E ] OPEN THE STOKER'S CACHE"

	# 2. Stoker's log (hints the cock code and the coal route).
	if _flat_dist(p, LOG_POS) < 2.4:
		if use:
			_read_log(game, st)
		return "[ E ] READ THE STOKER'S LOG"

	# 3. Steam cocks (tactile route).
	if not done and not bool(st.get("freight_primed", false)):
		var valves: Array = st.get("freight_valves", [0, 0, 0])
		var i := clampi(roundi(p.x / 1.5) + 1, 0, 2)
		if _flat_dist(p, VALVE_POS[i]) < 1.9:
			var pos: int = int(valves[i]) if i < valves.size() else 0
			if use:
				_turn_valve(game, st, rt, i)
			return "[ E ] TURN COCK " + VALVE_NAMES[i] + "  •  " + ["OPEN", "HALF", "SHUT"][pos]

	# 4. Firebox (kinetic route) — count the coals over the grate.
	if not done and not bool(st.get("freight_stoked", false)) and _flat_dist(p, GRATE_CENTER) < 3.2:
		var n := 0
		for i in 2:
			var blk: Node3D = rt.get("coal_%d" % i)
			if is_instance_valid(blk) and _in_grate(blk.global_position):
				n += 1
		if n < 2:
			return "STOKE THE FIREBOX  •  %d/2 COALS IN THE GRATE" % n

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("freight_done", false)):
		return {"text": "STEAM RESTORED · ONWARD NORTH", "target": RETURN_GUIDE}
	if not bool(st.get("freight_log_read", false)):
		return {"text": "READ THE STOKER'S LOG", "target": LOG_POS}
	return {"text": "RESTORE STEAM · COAL OR THE COCKS", "target": BOILER_FRONT}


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
	glass.albedo_color = Color(0.58, 0.72, 0.80, 0.30)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.06
	glass.metallic = 0.2
	glass.emission_enabled = true
	glass.emission = Color("22303a")
	glass.emission_energy_multiplier = 0.5

	var coal := StandardMaterial3D.new()
	coal.albedo_color = Color("181614")
	coal.roughness = 0.95
	coal.metallic = 0.15

	var steel: StandardMaterial3D = gm.iron.duplicate()
	steel.albedo_color = Color("98a0a6")
	steel.roughness = 0.6
	steel.metallic = 0.45

	var iron_dark: StandardMaterial3D = gm.iron.duplicate()
	iron_dark.albedo_color = Color("7f868c")
	iron_dark.roughness = 0.58
	iron_dark.metallic = 0.4

	var brass_lit := StandardMaterial3D.new()
	brass_lit.albedo_color = BRASS_HOT
	brass_lit.metallic = 0.9
	brass_lit.roughness = 0.35
	brass_lit.emission_enabled = true
	brass_lit.emission = BRASS_HOT
	brass_lit.emission_energy_multiplier = 1.6

	return {
		"glass": glass, "coal": coal, "steel": steel, "iron_dark": iron_dark, "brass_lit": brass_lit,
		"iron": gm.iron, "brass": gm.brass, "copper": gm.copper, "timber": gm.timber,
		"dark": gm.dark, "floor": gm.floor, "stone": gm.stone, "ember": gm.ember,
		"cinder": gm.cinder, "mana": gm.mana, "ice": gm.ice, "basalt": gm.basalt,
	}


# =============================================================================
# Builders — Shell (floor, windowed side walls, roof, open ends)
# =============================================================================

static func _build_shell(holder: Node3D, m: Dictionary) -> void:
	var cx := (X_MIN + X_MAX) * 0.5
	var cz := (Z_MIN + Z_MAX) * 0.5
	var length := Z_MAX - Z_MIN

	L.slab(holder, "wagon_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, length), FLOOR_Y, m.steel)
	L.box(holder, "wagon_roof", Vector3(cx, ROOF_Y, cz), Vector3(X_MAX - X_MIN + 0.03, 0.5, length + 0.03), m.dark, true)

	for end in [Z_MIN+.25,Z_MAX-.25]:
		L.box(holder,"door_header",Vector3(0,4.18,end),Vector3(5,1.64,.5),m.steel)

	# Windowed side walls (east x = +6, west x = -6).
	for side: int in [-1, 1]:
		_build_side_wall(holder, m, side, length)

	# North end (z = -4): open x -2.5..2.5, sealed otherwise.
	var nz := Z_MAX - WALL_T * 0.5
	L.box(holder, "end_north_west", Vector3(-4.25, 2.6, nz), Vector3(3.5, 5.2, WALL_T), m.steel, true)
	L.box(holder, "end_north_east", Vector3(4.25, 2.6, nz), Vector3(3.5, 5.2, WALL_T), m.steel, true)

	# South end (z = -28): open x -2.5..2.5, sealed otherwise.
	var sz := Z_MIN + WALL_T * 0.5
	L.box(holder, "end_south_west", Vector3(-4.25, 2.6, sz), Vector3(3.5, 5.2, WALL_T), m.steel, true)
	L.box(holder, "end_south_east", Vector3(4.25, 2.6, sz), Vector3(3.5, 5.2, WALL_T), m.steel, true)

	Signs.board(_sign(holder, Vector3(0.0, 4.0, Z_MAX + 0.07), "FREIGHT · BOILER", STEAM_CYAN), 0.0, m, {"mat": m.iron})
	Signs.board(_sign(holder, Vector3(0.0, 4.0, Z_MIN - 0.07), "FREIGHT · BOILER", STEAM_CYAN), PI, m, {"mat": m.iron})
	_light(holder, Vector3(cx, 4.6, cz), Color("9ac8d8"), 1.2, 16.0)


static func _build_side_wall(holder: Node3D, m: Dictionary, side: int, length: float) -> void:
	var wx := X_MAX - WALL_T * 0.5 if side > 0 else X_MIN + WALL_T * 0.5
	var cz := (Z_MIN + Z_MAX) * 0.5
	# Sill keeps the player in at foot level.
	L.box(holder, "sill_%s" % ("east" if side > 0 else "west"), Vector3(wx, 0.55, cz), Vector3(WALL_T, 1.1, length), m.steel, true)
	# Solid glass band — generous views out over the wastes, sealed against falls.
	L.box(holder, "glass_%s" % ("east" if side > 0 else "west"), Vector3(wx, 2.85, cz), Vector3(WALL_T, 3.5, length), m.glass, true)
	# Top rail and mullions (decorative framing).
	L.box(holder, "toprail_%s" % ("east" if side > 0 else "west"), Vector3(wx, 4.85, cz), Vector3(WALL_T, 0.5, length), m.steel, true)
	var i := 0
	var z := Z_MAX - 0.6
	while z > Z_MIN + 0.6:
		L.box(holder, "mullion_%s_%d" % ["east" if side > 0 else "west", i], Vector3(wx, 2.85, z), Vector3(0.34, 3.6, 0.3), m.steel, true)
		z -= 2.4
		i += 1


# =============================================================================
# Builders — Boiler, firebox, valves, coal
# =============================================================================

static func _build_boiler(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	L.cylinder(holder, "boiler_body", BOILER_POS + Vector3(0.0, 2.5, 0.0), BOILER_R, 5.0, m.iron_dark, true, 20)
	L.cylinder(holder, "boiler_band_top", BOILER_POS + Vector3(0.0, 4.6, 0.0), BOILER_R + 0.06, 0.16, m.brass, false, 20)
	L.cylinder(holder, "boiler_band_bot", BOILER_POS + Vector3(0.0, 0.5, 0.0), BOILER_R + 0.06, 0.16, m.brass, false, 20)
	L.cylinder(holder, "boiler_dome", BOILER_POS + Vector3(0.0, 5.15, 0.0), 1.3, 0.5, m.brass, false, 16)
	# Whistle and its steam jet (dead until steam returns).
	L.cylinder(holder, "whistle", BOILER_POS + Vector3(0.0, 5.55, 0.6), 0.1, 0.5, m.brass, false, 8)
	rt.steam_jet = L.add_steam_jet(holder, BOILER_POS + Vector3(0.0, 5.9, 0.6), Vector3.UP, Color(0.75, 0.92, 1.0, 0.55))
	(rt.steam_jet as GPUParticles3D).emitting = false


static func _build_firebox(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var fb := Vector3(0.0, 1.3, -12.1)
	L.box(holder, "firebox_body", fb, Vector3(3.6, 2.6, 1.4), m.iron_dark, true)
	L.box(holder, "firebox_door", fb + Vector3(0.0, -0.2, 0.72), Vector3(2.0, 2.0, 0.12), m.brass, false)
	rt.fire_glow = L.box(holder, "fire_glow", fb + Vector3(0.0, 0.3, 0.78), Vector3(1.6, 1.4, 0.1), m.ember, false)
	(rt.fire_glow as Node3D).visible = false
	# Two relief outlets beside the existing brass door. Mark the exact
	# footprint on the deck even when particles or local lights are reduced.
	rt.warning = Node3D.new()
	holder.add_child(rt.warning)
	rt.warning.visible = false
	rt.jets = []
	for side in [-1, 1]:
		var centre := VENT.get_center()
		centre.x *= side
		centre.y = 0.11
		_light(rt.warning, centre + Vector3.UP * 0.65, EMBER, 3.6, 3.1)
		for end in [-1, 1]:
			L.box(rt.warning, "vent_edge", centre + Vector3.RIGHT * end * VENT.size.x * 0.5, Vector3(.055, .02, VENT.size.z), m.brass_lit, false)
			L.box(rt.warning, "vent_end", centre + Vector3.BACK * end * VENT.size.z * 0.5, Vector3(VENT.size.x, .02, .055), m.brass_lit, false)
		var outlet := Vector3(side * 1.56, 0.88, -11.27)
		L.cylinder(holder, "relief", outlet, .14, .26, m.brass, false, 10).rotation.x = PI / 2
		var jet := L.add_steam_jet(holder, outlet, Vector3(side * .38, -.15, 1), Color(0.9, 0.98, 1, 0.8))
		# A short discharge needs a denser plume than the steady roof whistle.
		jet.amount *= 3
		var mist := (jet.draw_pass_1 as QuadMesh).material as ShaderMaterial
		mist.set_shader_parameter("underglow", STEAM_CYAN * 0.65)
		jet.emitting = false
		rt.jets.append(jet)
	# The grate — the floor target the coal is pushed onto.
	L.box(holder, "firebox_grate", GRATE_CENTER + Vector3(0.0, 0.03, 0.0), Vector3(GRATE_HALF_X * 2.0, 0.06, GRATE_HALF_Z * 2.0), m.cinder, false)
	for i in 12:
		L.box(holder,"grid",GRATE_CENTER+Vector3((i-5.5)*.28,.078,0),Vector3(.19,.04,2.96),m.iron_dark,false)
	rt.fire_light = _light(holder, fb + Vector3(0.0, 1.6, 1.2), EMBER, 0.6, 6.0)


static func _build_valves(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	L.box(holder, "cock_manifold", Vector3(0.0, 2.6, -11.9), Vector3(3.8, 0.3, 0.7), m.steel, true)
	rt.valve_wheels = []
	for i in 3:
		var wheel := Node3D.new()
		wheel.name = "steam_cock_" + VALVE_NAMES[i]
		wheel.position = VALVE_POS[i] + Vector3.BACK*.64
		wheel.rotation.x = PI/2
		holder.add_child(wheel)
		L.cylinder(wheel, "cock_stem", Vector3(0.0, -0.2, 0.0), 0.08, 0.5, m.iron, false, 8)
		Trim._ring(wheel,Vector3.ZERO,.39,m.brass_lit,.035)
		for s in 4:
			var ang := float(s) * PI * 0.5
			L.box(wheel, "cock_spoke_%d" % s, Vector3(sin(ang) * .2, 0.0, cos(ang) * .2), Vector3(.06, .06, .38), m.brass, false).rotation.y = ang
		var pointer := L.box(wheel, "cock_pointer", Vector3(0.0, 0.1, 0.0), Vector3(0.05, 0.05, 0.4), m.ember, false)
		var dial := Node3D.new()
		wheel.add_child(dial)
		pointer.reparent(dial,false)
		pointer.position.z = -.17
		wheel.set_meta("pointer", dial)
		rt.valve_wheels.append(wheel)
		var cock_lbl := _sign(holder, Vector3(VALVE_POS[i].x, VALVE_POS[i].y + 0.92, -11.75), "COCK " + VALVE_NAMES[i], AMBER)
		cock_lbl.pixel_size = 0.0038
		Signs.board(cock_lbl, 0.0, m, {"mat": m.iron, "post": VALVE_POS[i].y + 0.92 - 2.75})
	Signs.board(_sign(holder, VALVE_POS[1] + Vector3(0.0, 1.5, 0.0), "STEAM COCKS", STEAM_CYAN), 0.0, m, {"mat": m.iron, "chain": 0.75})


static func _build_coal(game, holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	for i in 2:
		var blk: RigidBody3D = L.add_pushable_block(game, COAL_START[i], COAL_IDS[i], Vector3(1.1, 1.0, 1.1), m.coal)
		blk.set_meta("interact_hint", "COAL — PUSH INTO THE FIREBOX GRATE")
		rt["coal_%d" % i] = blk
		# A little spill from the coupling lamps catches the bands on the coal.
		_light(holder, COAL_START[i] + Vector3(0.0, 1.35, 1.4), AMBER, 1.2, 3.6)


static func _build_catwalk(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Upper deck looping the boiler: east run, south cross, west run.
	L.box(holder, "catwalk_east", Vector3(4.7, CATWALK_Y - .15, -18.5), Vector3(2.6, 0.3, 13.0), m.timber, true)
	L.box(holder, "catwalk_west", Vector3(-4.7, CATWALK_Y - .15, -18.5), Vector3(2.6, 0.3, 13.0), m.timber, true)
	L.box(holder, "catwalk_south", Vector3(0.0, CATWALK_Y - .15, -24.0), Vector3(6.8, 0.3, 2.0), m.timber, true)
	# The outer rails leave the inner edge open for a drop back to the aisle.
	L.box(holder, "rail_east", Vector3(5.38, CATWALK_Y + 0.8, -18.5), Vector3(0.1, .12, 13.0), m.iron, false)
	L.box(holder, "rail_west", Vector3(-5.38, CATWALK_Y + 0.8, -18.5), Vector3(0.1, .12, 13.0), m.iron, false)
	L.box(holder, "rail_south", Vector3(0.0, CATWALK_Y + 0.8, -24.95), Vector3(10.8, .12, 0.1), m.iron, false)
	# Stairs: up the east side, down the west — a full loop around the boiler.
	L.staircase(holder, "stairs_east", Vector3(4.5, 0.0, -7.8), Vector3(4.5, CATWALK_Y, -12.0), 1.65, m.timber, m.iron)
	L.staircase(holder, "stairs_west", Vector3(-4.5, CATWALK_Y, -12.0), Vector3(-4.5, 0.0, -7.8), 1.65, m.timber, m.iron)
	# Pressure gauge on the south cross (visual feedback of steam).
	var gauge := Node3D.new()
	gauge.name = "pressure_gauge"
	gauge.position = Vector3(0.0, CATWALK_Y + 0.9, -24.9)
	gauge.rotation.x = PI/2
	holder.add_child(gauge)
	for x in [-5.38,-3.4,0,3.4,5.38]:
		L.cylinder(holder,"rail_post",Vector3(x,CATWALK_Y+.4,-24.95),.06,.8,m.brass)
	L.cylinder(gauge, "gauge_face", Vector3.ZERO, 0.5, 0.1, m.brass, false, 16)
	L.cylinder(gauge, "gauge_hub", Vector3(0.0, 0.06, 0.0), 0.1, 0.1, m.iron, false, 8)
	var needle := L.box(gauge, "gauge_needle", Vector3(0.0, 0.12, 0.0), Vector3(0.04, 0.03, 0.78), m.ember, false)
	needle.rotation.y = 0.3
	rt.gauge_needle = needle
	var pres_lbl := _sign(holder, Vector3(0.0, CATWALK_Y + 1.62, -24.86), "PRESSURE", STEAM_CYAN)
	pres_lbl.pixel_size = 0.0042
	Signs.board(pres_lbl, 0.0, m, {"mat": m.iron, "post": 0.82})


# =============================================================================
# Builders — Secret cache, props, enemies
# =============================================================================

static func _build_secret(game, holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	if not st.broken.has(SECRET_BAR_ID):
		L.add_rotten_barricade(game, SECRET_BAR_POS, SECRET_BAR_ID, Vector3(0.5, 2.0, 3.0), true)
		for b: RigidBody3D in game.breakables:
			if is_instance_valid(b) and str(b.get_meta("id", "")) == SECRET_BAR_ID:
				rt.secret_bar = b
				break
	var chest := Node3D.new()
	chest.name = "StokersCache"
	chest.position = SECRET_POS
	holder.add_child(chest)
	L.box(chest, "cache_body", Vector3(0.0, 0.34, 0.0), Vector3(1.15, 0.68, 0.78), m.dark, true)
	L.box(chest, "cache_band", Vector3(0.0, 0.35, 0.0), Vector3(1.2, 0.12, 0.82), m.brass, false)
	rt.secret_lid = L.box(chest, "cache_lid", Vector3(0.0, 0.72, 0.0), Vector3(1.2, 0.14, 0.82), m.timber, false)
	rt.secret_light = _light(holder, SECRET_POS + Vector3(0.0, 1.2, 0.0), Color("ffd875"), 0.0 if bool(st.get("freight_secret", false)) else 2.0, 5.5)


static func _build_props(game, holder: Node3D, m: Dictionary) -> void:
	L.box(holder, "log_crate", LOG_POS + Vector3(0.0, 0.45, 0.0), Vector3(0.92, 0.9, 0.72), m.dark, true)
	var book := L.box(holder, "log_folio", LOG_POS + Vector3(0.0, 0.95, 0.0), Vector3(0.46, 0.07, 0.34), m.brass, false)
	book.rotation.y = 0.28
	_light(holder, LOG_POS + Vector3(0.0, 1.35, 0.0), AMBER, 1.2, 4.2)
	L.box(holder, "crate_0", Vector3(3.4, 0.6, -23.0), Vector3(1.6, 1.2, 1.6), m.timber, true)
	L.box(holder, "crate_1", Vector3(-3.1, 0.5, -18.0), Vector3(1.2, 1.0, 1.2), m.timber, true)
	game._pickup(Vector3(2.6, 0.6, -20.0), "mana", "iron_freight_mana_0")
	game._pickup(Vector3(-2.6, 0.6, -23.5), "green", "iron_freight_green_0")
	game._torch(Vector3(5.4, 2.6, -6.5))
	game._torch(Vector3(-5.4, 2.6, -26.0))


static func _build_enemies(game, rt: Dictionary) -> void:
	# Place both ranks on the deck up front. No spawns at the player's back
	# when a coal block settles or a save is resumed by the boiler.
	rt.watch = []
	rt.frost = []
	for spec: Dictionary in ENEMY_SPAWNS + REACTIVE_SPAWNS:
		if spec.id in game._state().dead:
			continue
		game._enemy(spec.pos, spec.armored, spec.id, false, spec.kind)
		var enemy: CharacterBody3D = game.enemies.back()
		enemy.set_meta("dormant", true)
		var rank: Array = rt.watch if spec in ENEMY_SPAWNS else rt.frost
		rank.append(enemy)


static func _wake(rank: Array, wake: bool) -> void:
	for enemy in rank:
		if not is_instance_valid(enemy) or enemy.get_meta("hp") < enemy.get_meta("max_hp"):
			wake = true
	if wake:
		for enemy in rank:
			if is_instance_valid(enemy):
				enemy.set_meta("dormant", false)
		rank.clear()


static func _in_vent(p: Vector3) -> bool:
	p.x = absf(p.x)
	return VENT.has_point(p)


## Frost on the boiler front or the vents holds the steam back for a while.
static func freeze_vents(game, hit: Vector3) -> bool:
	var rt := runtime(game)
	if rt.is_empty() or not rt.has("jets") or game.enemies.is_empty() or not (_in_vent(hit) or hit.distance_to(BOILER_FRONT + Vector3.UP) < 2.6):
		return false
	rt.vents_shut = VENTS_SHUT
	rt.vent_time = 0.0
	rt.warning.visible = false
	for jet in rt.jets:
		jet.emitting = false
	_sound(game, "quench_hiss", BOILER_FRONT)
	_msg(game, "THE VENTS FREEZE SHUT", 1.8)
	return true


static func _step_vents(game, rt: Dictionary, dt: float) -> void:
	# Re-entering the wagon or reloading always gives a full warning.
	if not _in_bounds(game.player.position) or game.enemies.is_empty():
		rt.vent_time = 0.0
		rt.warning.visible = false
		for jet in rt.jets:
			jet.emitting = false
		return
	if float(rt.get("vents_shut", 0.0)) > 0.0:
		rt.vents_shut = float(rt.vents_shut) - dt
		return
	var t: float = rt.vent_time
	if t == 0.0:
		rt.warning.visible = true
		_sound(game, "valve_breath", BOILER_FRONT, 0.95)
		if _in_vent(game.player.position):
			_msg(game, "STEAM VENTS  ·  STEP CLEAR OF THE LIGHT", WARNING_TIME)
	if t < WARNING_TIME and t + dt >= WARNING_TIME:
		rt.warning.visible = false
		_sound(game, "steam_ram", BOILER_FRONT)
		for jet in rt.jets:
			jet.emitting = true
		if _in_vent(game.player.position):
			game._hurt(12, BOILER_FRONT, STEAM_CYAN, null, 1)
			_msg(game, "SCALDING STEAM  ·  STEP CLEAR OF THE LIGHT", 2.0)
		for enemy in game.enemies.duplicate():
			if _in_vent(enemy.position):
				game._damage_enemy(enemy, 35, false)
				CombatSystems._stagger(enemy, 0.85)
	if t < WARNING_TIME + 0.55 and t + dt >= WARNING_TIME + 0.55:
		for jet in rt.jets:
			jet.emitting = false
	rt.vent_time = 0.0 if t + dt >= VENT_PERIOD else t + dt


# =============================================================================
# Actions
# =============================================================================

static func _restore_steam(game, st: Dictionary, rt: Dictionary, route: String) -> void:
	if bool(st.get("freight_done", false)):
		return
	st["freight_done"] = true
	st["freight_route"] = route
	_sync_steam(rt, st)
	_sound(game, "iron_whistle", BOILER_POS + Vector3(0.0, 5.4, 0.0), 1.0)
	_banner(game, "THE BOILER FINDS ITS VOICE", STEAM_CYAN)
	if game.has_method("_story_event"):
		game._story_event(
			"iron_freight_steam",
			"THE BOILER FINDS ITS VOICE",
			"Steam climbs the whistle and the whole wagon shudders into life — a sound the frozen waste has not heard since the line went silent. The brakes ease. Warm water begins to knock in the pipes behind me.",
			"STEAM RESTORED"
		)
	else:
		_msg(game, "STEAM RESTORED", 4.2)


static func _turn_valve(game, st: Dictionary, rt: Dictionary, i: int) -> void:
	var valves: Array = st.get("freight_valves", [0, 0, 0])
	while valves.size() < 3:
		valves.append(0)
	valves[i] = (int(valves[i]) + 1) % 3
	st["freight_valves"] = valves
	_sound(game, "key_turn", VALVE_POS[i], 1.0)
	_sync_valves(rt, st)
	if _valves_match(valves):
		st["freight_primed"] = true
		_restore_steam(game, st, rt, "cocks")
		return
	# The gauge answers every cock, so the code can be heard out as well as read.
	var right := 0
	for k in 3:
		right += int(int(valves[k]) == VALVE_CODE[k])
	_sound(game, "iron_release", VALVE_POS[i], .8 + .2 * right)
	_msg(game, ["THE GAUGE LIES DEAD", "THE GAUGE STIRS  •  ONE COCK HOLDS", "THE GAUGE CLIMBS  •  TWO COCKS HOLD"][right], 2.2)
	var needle: Node3D = rt.get("gauge_needle")
	if is_instance_valid(needle):
		needle.create_tween().tween_property(needle, "rotation:y", .3 - .5 * right, .5)


static func _read_log(game, st: Dictionary) -> void:
	st["freight_log_read"] = true
	_sound(game, "pickup", LOG_POS, 0.85)
	if game.has_method("_story_event"):
		game._story_event(
			"iron_freight_log",
			"STOKER'S LOG",
			"Feed the firebox two blocks of coal, or set the three cocks to HALF · SHUT · OPEN to thaw the frozen feed. Either way the boiler finds its voice. The stoker kept a cache behind the west panel.",
			"LOG READ · COAL OR COCKS: HALF · SHUT · OPEN"
		)
	else:
		_msg(game, "LOG: COAL OR COCKS HALF · SHUT · OPEN", 3.8)


static func _claim_secret(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("freight_secret", false)):
		return
	st["freight_secret"] = true
	_sync_visuals(rt, st)
	game.mana = mini(int(game.max_mana), int(game.mana) + 40)
	game.flasks = int(game.flasks) + 1
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	_sound(game, "pickup", SECRET_POS, 1.0)
	_banner(game, "STOKER'S CACHE (+1 FLASK)", Color("ffd875"))
	if game.has_method("_story_event"):
		game._story_event(
			"iron_freight_secret",
			"STOKER'S CACHE",
			"Behind the rotten panel: a brass mainspring, a flask of mulled cordial, and a folded note. 'Half · Shut · Open. The wheels rest only when the line runs.'",
			"SECRET: STOKER'S CACHE LOOTED"
		)


# =============================================================================
# Visual sync
# =============================================================================

static func _sync_valves(rt: Dictionary, st: Dictionary) -> void:
	var valves: Array = st.get("freight_valves", [0, 0, 0])
	var wheels: Array = rt.get("valve_wheels", [])
	for i in 3:
		if i >= wheels.size():
			break
		var wheel: Node3D = wheels[i]
		if is_instance_valid(wheel):
			var pointer: Node3D = wheel.get_meta("pointer", null)
			if is_instance_valid(pointer):
				var pos: int = int(valves[i]) if i < valves.size() else 0
				pointer.rotation.y = lerpf(-0.9, 0.9, float(pos) / 2.0)


static func _sync_steam(rt: Dictionary, st: Dictionary) -> void:
	var lit := bool(st.get("freight_done", false)) or bool(st.get("freight_stoked", false))
	var glow: Node3D = rt.get("fire_glow")
	if is_instance_valid(glow):
		glow.visible = lit
	var fl: OmniLight3D = rt.get("fire_light")
	if is_instance_valid(fl):
		fl.light_energy = 2.6 if lit else 0.6
	var jet: GPUParticles3D = rt.get("steam_jet")
	if is_instance_valid(jet):
		jet.emitting = bool(st.get("freight_done", false))
	var needle: Node3D = rt.get("gauge_needle")
	if is_instance_valid(needle):
		needle.rotation.y = -2.2 if bool(st.get("freight_done", false)) else 0.3


static func _sync_visuals(rt: Dictionary, st: Dictionary) -> void:
	var secret_taken := bool(st.get("freight_secret", false))
	var sld: Node3D = rt.get("secret_lid")
	if is_instance_valid(sld):
		sld.rotation.z = -1.35 if secret_taken else 0.0
	var sl: OmniLight3D = rt.get("secret_light")
	if is_instance_valid(sl):
		sl.light_energy = 0.0 if secret_taken else 2.0


# =============================================================================
# Helpers
# =============================================================================

static func _valves_match(valves: Array) -> bool:
	return valves.size() >= 3 and int(valves[0]) == VALVE_CODE[0] and int(valves[1]) == VALVE_CODE[1] and int(valves[2]) == VALVE_CODE[2]


static func _in_grate(p: Vector3) -> bool:
	return absf(p.x - GRATE_CENTER.x) < GRATE_HALF_X and absf(p.z - GRATE_CENTER.z) < GRATE_HALF_Z and p.y < 2.0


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
