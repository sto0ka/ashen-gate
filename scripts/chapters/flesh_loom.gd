extends RefCounted

## CHAPTER XIV — THE FLESHWORKS: the EAST nerve loom (scripts/chapters/flesh_loom.gd).
##
## The Fleshworks grow the City's living machinery below the Hollow. This module
## owns the eastern loom hall: a room of brass and ivory ribs over a heart of
## wine, electric cyan running its warp like a live nerve. The parent chapter
## (ch14_flesh) owns the hub to the west, travel and checkpoints; this part owns
## everything inside x 12..52, z -16..16, floor at y 0, with the west wall open
## across z ±3.5 onto the parent's hub.
##
## The loom blocks the way east. Two routes set `st.loom_done` and open the east
## gate:
##   · NERVES (intellect): turn four ganglia to conduct the loom's current from
##     the spine to the eye. The sight ledger gives the four-way pattern
##     (EAST · WEST · NORTH · SOUTH); a correct ganglion holds cyan, a wrong one
##     glows wine.
##   · SHUNT (physical): climb the south catwalk and throw the chymic shunt,
##     flooding the eye's socket with the rent-wine until the seal bursts open.
## Either route also blinds the warden (the City's rented sight returns to the
## loom).
##
## A smart stealth encounter guards the hall: the warden (a stalker) hunts only
## by the City's rented sight — sweeping cyan beams. Step into a beam with clear
## line of sight and it draws the warden to you; ivory screens block its view.
##
## THE STORY. The City keeps no eyes of its own: every watchman's eye is grown
## here and leased back by the hour, rinsed in wine between watches. The loom
## weaves sight, not cloth, and the City pays the rent in wine.
##
## ch13_iron.engine_choice shapes the room:
##   · RIDE (recognized apprentice): the loom expects him — the warden stands
##     down (dormant) and one ganglion already turns toward the eye.
##   · BURN (unregistered): nobody is expected — the warden hunts and every
##     ganglion sits scrambled.
##
## The parent drives `st.pulse` (0..1 over 8s: 0-.5 inhale, .5-1 exhale) and
## this module breathes with it. No travel or checkpoints are handled here.
## State is JSON-safe, prefixed `loom_`, read via `.get`; runtime node refs live
## in `game.level_root` metadata under META_KEY with no reference cycles.

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Trim = preload("res://scripts/chapters/cathedral_crossing.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")

const CHAPTER := "ch14_flesh"
const META_KEY := &"flesh_loom"

const X_MIN := 12.0
const X_MAX := 52.0
const Z_MIN := -16.0
const Z_MAX := 16.0
const WALL_H := 6.0
const WALL_T := 0.5
const DOOR_HALF := 3.5
const DOOR_H := 4.2

const WEST_ENTRY := Vector3(12.0, 0.0, 0.0)
const SPINE := Vector3(24.0, 0.0, 0.0)
const EYE := Vector3(46.0, 0.0, 0.0)
const GANGLIA := [Vector3(28, 0, 0), Vector3(33, 0, 0), Vector3(38, 0, 0), Vector3(43, 0, 0)]
const GANGLION_NAMES := ["I", "II", "III", "IV"]
const DIRECTIONS := ["N", "E", "S", "W"]
## The loom's four-way pattern: EAST, WEST, NORTH, SOUTH (0=N, 1=E, 2=S, 3=W).
const SOLUTION := [1, 3, 0, 2]

const LEDGER_POS := Vector3(17.0, 0.0, -9.0)
const SECRET_POS := Vector3(32.0, 0.0, -13.0)
const SHUNT_LEVER := Vector3(46.0, 3.1, 11.0)
const SHUNT_CATWALK_Y := 3.0
const WARDEN_HOME := Vector3(33.0, 0.0, -4.0)
const WARDEN_ID := "flesh_loom_warden"

const REACH := 2.3
const ALERT_TIME := 1.1
const ALERT_COOLDOWN := 2.6

const IVORY := Color("e7e0cf")
const BONE := Color("cfc2a8")
const WINE := Color("7d2431")
const WINE_GLOW := Color("c8505a")
const CYAN := Color("4fe3ff")
const BRASS_C := Color("e6be82")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"loom_done": false,
		"loom_route": "",
		"loom_ganglia": [0, 0, 0, 0],
		"loom_ledger": false,
		"loom_secret": false,
		"loom_seen": false,
		"loom_warden_seen": false,
		"loom_ride_boost": false,
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	_defaults(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).queue_free()
	var holder := Node3D.new()
	holder.name = "FleshLoom"
	root.add_child(holder)
	var rt := {
		"holder": holder, "mats": _make_mats(game), "time": 0.0,
		"alert": 0.0, "cooldown": 0.0, "beams": [], "ganglion_cores": [],
	}
	root.set_meta(META_KEY, rt)
	_apply_ride_boost(game, st)
	_build_shell(holder, rt.mats, rt)
	_build_loom(holder, rt.mats, rt)
	_build_ganglia(holder, rt.mats, rt)
	_build_ledger(holder, rt.mats, rt)
	_build_shunt(holder, rt.mats, rt)
	_build_secret(holder, rt.mats, rt)
	_build_beams(holder, rt.mats, rt)
	_build_props(holder, rt.mats)
	_build_warden(game, st, rt)
	_sync(game, st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	if str(game.chapter_id) != CHAPTER:
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	if not bool(st.loom_seen) and _entered(game):
		_enter(game, st, rt)
	_animate(game, st, rt)
	_sight_detect(game, st, rt, dt)
	_sync(game, st, rt)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var pl: Variant = game.get("player")
	if not (pl is Node3D) or not is_instance_valid(pl):
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	var p := _player_pos(game)
	if not _inside(p, 1.0):
		return ""

	if not bool(st.loom_secret) and _near(p, SECRET_POS):
		if int(game.flasks) >= 5:
			return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
		if use:
			_claim_secret(game, st, rt)
		return "[ E ] TAKE THE WINE OF SIGHT"

	if _near(p, LEDGER_POS, 2.2):
		if use and not bool(st.loom_ledger):
			_read_ledger(game, st, rt)
		if bool(st.loom_ledger):
			return "THE SIGHT LEDGER  •  READ"
		return "[ E ] READ THE SIGHT LEDGER"

	if not bool(st.loom_done) and _near(p, SHUNT_LEVER, 2.2):
		if use:
			_pull_shunt(game, st, rt)
		return "[ E ] PULL THE CHYMIC SHUNT"

	if not bool(st.loom_done):
		var ganglia: Array = st.get("loom_ganglia", [0, 0, 0, 0])
		for i in 4:
			if _near(p, GANGLIA[i], 1.9):
				var val := int(ganglia[i]) if i < ganglia.size() else 0
				if use:
					_turn_ganglion(game, st, rt, i)
				return "[ E ] TURN GANGLION %s  •  %s" % [GANGLION_NAMES[i], DIRECTIONS[val]]

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("loom_done", false)):
		return {"text": "THE LOOM SEES  •  RETURN WEST", "target": WEST_ENTRY}
	if not bool(st.get("loom_seen", false)):
		return {"text": "ENTER THE EAST NERVE LOOM", "target": WEST_ENTRY}
	if not bool(st.get("loom_ledger", false)):
		return {"text": "READ THE SIGHT LEDGER", "target": LEDGER_POS}
	return {"text": "ROUTE THE NERVES  •  OR PULL THE SHUNT", "target": GANGLIA[0]}


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game.level_root):
		return {}
	if game.level_root.has_meta(META_KEY):
		var rt: Dictionary = game.level_root.get_meta(META_KEY)
		if is_instance_valid(rt.get("holder")):
			return rt
	return {}


# =============================================================================
# State helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k]
	for key: String in ["dead", "taken", "broken"]:
		if not st.get(key) is Array:
			st[key] = []
	st.loom_done = bool(st.loom_done)
	st.loom_ledger = bool(st.loom_ledger)
	st.loom_secret = bool(st.loom_secret)
	st.loom_seen = bool(st.loom_seen)
	st.loom_warden_seen = bool(st.loom_warden_seen)
	st.loom_ride_boost = bool(st.loom_ride_boost)
	if not str(st.get("loom_route", "")) in ["", "nerves", "shunt"]:
		st.loom_route = ""
	var g: Array = []
	if st.get("loom_ganglia") is Array:
		for v: Variant in st.loom_ganglia:
			if v is int or v is float:
				g.append(posmod(int(v), 4))
	while g.size() < 4:
		g.append(0)
	if g.size() > 4:
		g.resize(4)
	st.loom_ganglia = g
	if bool(st.loom_done) and str(st.loom_route).is_empty():
		st.loom_route = "nerves"


static func _engine_choice(game) -> String:
	var iron: Dictionary = {}
	var states: Variant = game.get("level_states")
	if states is Dictionary:
		var s: Variant = (states as Dictionary).get("ch13_iron", {})
		if s is Dictionary:
			iron = s
	return "burn" if str(iron.get("engine_choice", "")) == "burn" else "ride"


static func _apply_ride_boost(game, st: Dictionary) -> void:
	if _engine_choice(game) == "burn":
		return
	if bool(st.get("loom_ride_boost", false)) or bool(st.get("loom_done", false)):
		return
	var g: Array = st.get("loom_ganglia", [0, 0, 0, 0])
	if g.size() >= 1 and int(g[0]) != SOLUTION[0]:
		g[0] = SOLUTION[0]
		st.loom_ganglia = g
	st.loom_ride_boost = true


static func _player_pos(game) -> Vector3:
	var pl: Variant = game.get("player")
	if pl is Node3D and is_instance_valid(pl):
		return (pl as Node3D).global_position
	return Vector3(0, -100, 0)


static func _inside(p: Vector3, margin := 0.0) -> bool:
	return p.x >= X_MIN - margin and p.x <= X_MAX + margin and p.z >= Z_MIN - margin and p.z <= Z_MAX + margin


static func _entered(game) -> bool:
	var p := _player_pos(game)
	return p.x > 13.0 and p.x < 51.0 and p.z > -15.0 and p.z < 15.0 and p.y > -2.0


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.2


static func _conducts(ganglia: Array) -> bool:
	if ganglia.size() < 4:
		return false
	for i in 4:
		if int(ganglia[i]) != SOLUTION[i]:
			return false
	return true


# =============================================================================
# Story beats
# =============================================================================

static func _enter(game, st: Dictionary, rt: Dictionary) -> void:
	st.loom_seen = true
	_sound(game, "iron_whistle", SPINE + Vector3.UP * 4.0, 0.7)
	var body := "The east loom of the Fleshworks breathes under me: brass and ivory ribs over a heart of wine, electric cyan running its warp like a live nerve."
	if _engine_choice(game) == "burn":
		body += " Nothing down here is expecting anyone. The warden is up, hunting by a sight it does not own, and every ganglion of the loom sits scrambled."
	else:
		body += " Below the Hollow they were expecting an apprentice in his master's seat, and the loom knows it. Its warden has stood down, and one ganglion already turns toward the eye."
	_story(game, "flesh_loom_enter", "THE FLESHWORKS LOOM", body, "THE EAST NERVE LOOM")


static func _read_ledger(game, st: Dictionary, rt: Dictionary) -> void:
	st.loom_ledger = true
	_sound(game, "pickup", LEDGER_POS, 0.9)
	_story(game, "flesh_loom_ledger", "THE SIGHT LEDGER",
		"The City keeps no eyes of its own. Every watchman's eye is grown on a loom like this one and leased back by the hour. When a shift ends the eye is returned to the warp, rinsed in wine, and lent to the next warden — the wine is the rent. The loom weaves sight, not cloth: one optic nerve at a time, four ways. The watch turns one eye: morning east, evening west, the wall north, the Hollow south.",
		"RENTED SIGHT  •  EAST WEST NORTH SOUTH")


static func _turn_ganglion(game, st: Dictionary, rt: Dictionary, i: int) -> void:
	var ganglia: Array = st.get("loom_ganglia", [0, 0, 0, 0])
	while ganglia.size() < 4:
		ganglia.append(0)
	ganglia[i] = (int(ganglia[i]) + 1) % 4
	st.loom_ganglia = ganglia
	_sound(game, "key_turn", GANGLIA[i] + Vector3.UP * 1.2, 1.0)
	_sync(game, st, rt)
	if _conducts(ganglia):
		_complete_loom(game, st, rt, "nerves")


static func _pull_shunt(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.loom_done):
		return
	_complete_loom(game, st, rt, "shunt")


static func _complete_loom(game, st: Dictionary, rt: Dictionary, route: String) -> void:
	if bool(st.loom_done):
		return
	st.loom_done = true
	st.loom_route = route
	_sync(game, st, rt)
	if route == "nerves":
		_sound(game, "vo_chime_echo", EYE + Vector3.UP * 2.0, 1.0)
		_banner(game, "THE LOOM OPENS ITS EYE", CYAN)
		_story(game, "flesh_loom_nerves", "THE LOOM SEES",
			"The last ganglion turns and the current runs the whole warp in one breath. The eye flares cyan and the eastern shutter opens. For a moment I see through it — the whole Fleshworks by the City's rented sight, every nerve alive and watching. It is not cloth the loom weaves. It is sight, and the City pays for it in wine.",
			"THE EYE TURNS EAST")
	else:
		_sound(game, "steam_ram", SHUNT_LEVER, 1.0)
		_banner(game, "THE WINE FLOODS THE EYE", WINE_GLOW)
		_story(game, "flesh_loom_shunt", "THE CHYMIC SHUNT",
			"I threw the shunt and the rent-wine came down the feed in a rush, flooding the eye's socket until the seal burst open by force. The loom shudders, half-blind, its current running wild. The City's sight will cost it more wine tonight.",
			"THE EYE FORCED OPEN")
	_neutralize_warden(game, st, rt)
	_msg(game, "SIGHT RESTORED  •  RETURN TO THE HALL", 4.0)


static func _claim_secret(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.loom_secret):
		return
	st.loom_secret = true
	game.mana = mini(int(game.max_mana), int(game.mana) + 40)
	game.flasks = mini(5, int(game.flasks) + 1)
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	_sound(game, "pickup", SECRET_POS, 1.0)
	_banner(game, "THE WINE OF SIGHT (+1 FLASK)", Color("ffd875"))
	_story(game, "flesh_loom_secret", "THE WINE OF SIGHT",
		"A warden's off-duty eye floats in a jar of the rent-wine, turning slowly to face me. On the jar, in the loom's own hand: RETURNED 6:40 — RINSED — READY FOR THE NEXT WATCH. The City does not see. It borrows seeing from the dead machinery, and pays in this.",
		"SECRET: THE WINE OF SIGHT")
	_sync(game, st, rt)


static func _neutralize_warden(game, st: Dictionary, rt: Dictionary) -> void:
	# The stalker can be killed, and its freed body stays in the table.
	var warden: Variant = rt.get("warden")
	if is_instance_valid(warden):
		warden.set_meta("dormant", true)
		warden.visible = false


# =============================================================================
# Stealth: the warden hunts only by the City's rented sight
# =============================================================================

static func _warden_active(game, st: Dictionary) -> bool:
	return _engine_choice(game) == "burn" and not bool(st.get("loom_done", false))


static func _sight_detect(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	if not _warden_active(game, st):
		return
	# The stalker can be killed, and its freed body stays in the table.
	var warden: Variant = rt.get("warden")
	if not is_instance_valid(warden):
		return
	if bool(warden.get_meta("dormant", false)):
		return
	var p := _player_pos(game)
	if not _inside(p, 0.5):
		return
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var seen := false
	for beam: Dictionary in rt.get("beams", []):
		var origin: Vector3 = beam.origin
		var angle: float = float(beam.get("angle", beam.base))
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		var to := p - origin
		var dist := Vector2(to.x, to.z).length()
		if dist < 1.2 or dist > float(beam.range):
			continue
		var fwd := Vector2(dir.x, dir.z).normalized()
		var to_n := Vector2(to.x, to.z).normalized()
		if fwd.dot(to_n) < cos(deg_to_rad(float(beam.half))):
			continue
		var q := PhysicsRayQueryParameters3D.create(origin + Vector3(0, -0.3, 0), p + Vector3(0, 0.6, 0), L.LAYER_WORLD)
		if space.intersect_ray(q).is_empty():
			seen = true
			break
	if seen:
		rt.alert = float(rt.get("alert", 0.0)) + dt
	else:
		rt.alert = maxf(0.0, float(rt.get("alert", 0.0)) - dt * 0.8)
	var cooldown := float(rt.get("cooldown", 0.0))
	if cooldown > 0.0:
		rt.cooldown = cooldown - dt
	if float(rt.get("alert", 0.0)) >= ALERT_TIME and cooldown <= 0.0:
		rt.alert = 0.0
		rt.cooldown = ALERT_COOLDOWN
		st.loom_warden_seen = true
		PhysicsSandbox.emit_noise(game.noise_events, p, 26.0, 2.6)
		_sound(game, "stalker", p, 1.0)
		_msg(game, "THE WARDEN'S RENTED EYE TURNS", 2.6)


# =============================================================================
# Runtime visuals
# =============================================================================

static func _animate(game, st: Dictionary, rt: Dictionary) -> void:
	var pulse := clampf(float(st.get("pulse", 0.0)), 0.0, 1.0)
	var breath := sin(PI * pulse)  # 0 at 0, 1 at the inhale/exhale crest (0.5), 0 at 1
	var frame: Node3D = rt.get("rib_frame")
	if frame is Node3D and is_instance_valid(frame):
		frame.scale = Vector3(1.0 + 0.045 * breath, 1.0 + 0.02 * breath, 1.0 + 0.045 * breath)
	var warp: OmniLight3D = rt.get("warp_light")
	if warp is OmniLight3D and is_instance_valid(warp):
		warp.light_energy = 1.1 + 2.8 * breath
	for beam: Dictionary in rt.get("beams", []):
		var angle: float = float(beam.base) + sin(float(rt.time) * float(beam.speed)) * float(beam.arc)
		beam.angle = angle
		var hub: Node3D = beam.node
		if hub is Node3D and is_instance_valid(hub):
			hub.rotation.y = angle


static func _sync(game, st: Dictionary, rt: Dictionary) -> void:
	var done := bool(st.get("loom_done", false))
	var gate: Node3D = rt.get("eye_gate")
	if gate is Node3D and is_instance_valid(gate):
		gate.visible = not done
		if gate is StaticBody3D:
			(gate as StaticBody3D).collision_layer = 0 if done else L.LAYER_WORLD
	var seal: Node3D = rt.get("eye_seal")
	if seal is Node3D and is_instance_valid(seal):
		seal.visible = not done
	var core: Node3D = rt.get("eye_core")
	if core is Node3D and is_instance_valid(core):
		core.visible = done
	var eye_light: OmniLight3D = rt.get("eye_light")
	if eye_light is OmniLight3D and is_instance_valid(eye_light):
		eye_light.light_energy = 3.0 if done else 0.0
	var ganglia: Array = st.get("loom_ganglia", [0, 0, 0, 0])
	var cores: Array = rt.get("ganglion_cores", [])
	for i in 4:
		var asm: Node3D = rt.get("ganglion_%d" % i)
		if asm is Node3D and is_instance_valid(asm):
			var val := int(ganglia[i]) if i < ganglia.size() else 0
			asm.rotation.y = PI - float(val) * PI * 0.5  # The prong starts at +Z. North is -Z.
		if i >= cores.size():
			continue
		var c: MeshInstance3D = cores[i]
		if is_instance_valid(c):
			var ok: bool = i < ganglia.size() and int(ganglia[i]) == SOLUTION[i]
			c.material_override = rt.mats.cyan if ok else rt.mats.wine
	var arm: Node3D = rt.get("shunt_arm")
	if arm is Node3D and is_instance_valid(arm):
		arm.rotation.x = -1.2 if done else -0.4
	var taken := bool(st.get("loom_secret", false))
	var vessel: Node3D = rt.get("secret_vessel")
	if vessel is Node3D and is_instance_valid(vessel):
		vessel.visible = not taken
	var sl: OmniLight3D = rt.get("secret_light")
	if sl is OmniLight3D and is_instance_valid(sl):
		sl.light_energy = 0.0 if taken else 1.2


# =============================================================================
# Materials
# =============================================================================

static func _mat(color: Color, glow := 0.0, alpha := 1.0, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(color, alpha)
	mt.roughness = rough
	mt.metallic = metal
	if glow > 0.0:
		mt.emission_enabled = true
		mt.emission = color
		mt.emission_energy_multiplier = glow
	if alpha < 1.0:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mt


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats if game != null and game.get("mats") is Dictionary else {}
	return {
		"floor": gm.get("floor", _mat(Color("6b6f72"))),
		"dark": gm.get("dark", _mat(Color("3a3d42"))),
		"iron": gm.get("iron", _mat(Color("3a3d42"), 0.0, 1.0, 0.7, 0.4)),
		"stone": gm.get("stone", _mat(Color("8e9491"))),
		"brass": gm.get("brass", _mat(BRASS_C, 0.0, 1.0, 0.8, 0.3)),
		"ivory": _mat(IVORY, 0.0, 1.0, 0.0, 0.55),
		"bone": _mat(BONE, 0.0, 1.0, 0.0, 0.7),
		"wine": _mat(WINE, 1.4),
		"cyan": _mat(CYAN, 2.4),
		"beam": _mat(CYAN, 1.2, 0.28),
		"flesh": _mat(WINE_GLOW, 0.9),
	}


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
	label.font_size = 34
	label.outline_size = 8
	label.pixel_size = 0.0055
	parent.add_child(label)
	return label


# =============================================================================
# Builders
# =============================================================================

static func _build_shell(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var cx := (X_MIN + X_MAX) * 0.5
	var wid := X_MAX - X_MIN
	var len := Z_MAX - Z_MIN
	L.slab(holder, "loom_floor", Rect2(X_MIN, Z_MIN, wid, len), 0.0, m.floor, 0.7)
	# Boundary walls are inset half a thickness so their outer faces sit exactly
	# on the footprint edges.
	var wx := X_MIN + WALL_T * 0.5
	var ex := X_MAX - WALL_T * 0.5
	var nz := Z_MAX - WALL_T * 0.5
	var sz := Z_MIN + WALL_T * 0.5
	# West wall (open door z -3.5..3.5 onto the hub).
	L.box(holder, "west_south", Vector3(wx, WALL_H * 0.5, -9.75), Vector3(WALL_T, WALL_H, 12.5), m.dark, true)
	L.box(holder, "west_north", Vector3(wx, WALL_H * 0.5, 9.75), Vector3(WALL_T, WALL_H, 12.5), m.dark, true)
	L.box(holder, "west_lintel", Vector3(wx, (DOOR_H + WALL_H) * 0.5, 0.0), Vector3(WALL_T, WALL_H - DOOR_H, DOOR_HALF * 2.0), m.dark, true)
	# East wall (eye gate, gated on loom_done).
	L.box(holder, "east_south", Vector3(ex, WALL_H * 0.5, -9.75), Vector3(WALL_T, WALL_H, 12.5), m.dark, true)
	L.box(holder, "east_north", Vector3(ex, WALL_H * 0.5, 9.75), Vector3(WALL_T, WALL_H, 12.5), m.dark, true)
	L.box(holder, "east_lintel", Vector3(ex, (DOOR_H + WALL_H) * 0.5, 0.0), Vector3(WALL_T, WALL_H - DOOR_H, DOOR_HALF * 2.0), m.dark, true)
	rt.eye_gate = L.box(holder, "eye_gate", Vector3(ex, DOOR_H * 0.5, 0.0), Vector3(WALL_T, DOOR_H, DOOR_HALF * 2.0), m.bone, true)
	rt.eye_seal = Trim._ring(holder, Vector3(ex - WALL_T * 0.5, DOOR_H * 0.5, 0.0), 1.9, m.brass, 0.1)
	rt.eye_seal.rotation.z = PI * 0.5
	# North and south walls + roof.
	L.box(holder, "north_wall", Vector3(cx, WALL_H * 0.5, nz), Vector3(wid, WALL_H, WALL_T), m.dark, true)
	L.box(holder, "south_wall", Vector3(cx, WALL_H * 0.5, sz), Vector3(wid, WALL_H, WALL_T), m.dark, true)
	L.slab(holder, "loom_roof", Rect2(X_MIN, Z_MIN, wid, len), WALL_H, m.dark, 0.4)


static func _build_loom(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# The breathing rib frame (brass ribs over ivory plates) around the warp.
	var frame := Node3D.new()
	frame.name = "RibFrame"
	frame.position = Vector3(34, 0, 0)
	holder.add_child(frame)
	rt.rib_frame = frame
	for side: int in [-1, 1]:
		var z := side * 6.0
		var idx := 0
		var x := 24.0
		while x <= 44.0:
			L.cylinder(frame, "rib_%d_%d" % [side, idx], Vector3(x - 34.0, 2.6, z), 0.14, 5.2, m.brass, false, 10)
			x += 2.5
			idx += 1
		L.box(frame, "plate_%d" % side, Vector3(-1.5, 2.2, z), Vector3(17.0, 2.6, 0.3), m.ivory, false)
	# The spine (brain-stem) at the west end of the warp.
	L.cylinder(holder, "spine", SPINE + Vector3(0, 2.6, 0), 0.55, 5.2, m.bone, true, 14)
	L.cylinder(holder, "spine_cap", SPINE + Vector3(0, 5.3, 0), 0.7, 0.4, m.brass, false, 14)
	_sphere(holder, "loom_heart", SPINE + Vector3(0, 1.0, 1.4), 0.6, m.wine)
	# The warp: vertical nerve threads running spine to eye.
	var wi := 0
	var wx := 25.0
	while wx <= 45.0:
		L.cylinder(holder, "warp_%d" % wi, Vector3(wx, 2.8, 0.0), 0.03, 5.6, m.cyan, false, 6)
		wx += 1.6
		wi += 1
	# The eye socket at the east end.
	Trim._ring(holder, EYE + Vector3(0, 2.2, 0), 1.5, m.brass, 0.12).rotation.z = PI * 0.5
	Trim._ring(holder, EYE + Vector3(0, 2.2, 0), 1.15, m.bone, 0.08).rotation.z = PI * 0.5
	for side: float in [-1.0, 1.0]:
		L.cylinder(holder, "eye_stay", EYE + Vector3(0, 2.9, side * 1.15), 0.055, 5.8, m.brass, false, 8)
	rt.eye_core = _sphere(holder, "eye_core", EYE + Vector3(0, 2.2, 0), 0.9, m.cyan)
	(rt.eye_core as Node3D).visible = false
	rt.eye_light = _light(holder, EYE + Vector3(0, 2.2, 0), CYAN, 0.0, 8.0)
	rt.warp_light = _light(holder, Vector3(34, 3.2, 0), CYAN, 1.2, 14.0)
	# Solid ivory screens: the only cover against the warden's rented sight.
	L.box(holder, "screen_a", Vector3(26, 2.0, -8), Vector3(1.0, 4.0, 7.0), m.ivory, true)
	L.box(holder, "screen_b", Vector3(34, 2.0, 8), Vector3(1.0, 4.0, 7.0), m.ivory, true)
	L.box(holder, "screen_c", Vector3(42, 2.0, -8), Vector3(1.0, 4.0, 7.0), m.ivory, true)


static func _build_ganglia(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	rt.ganglion_cores = []
	for i in 4:
		var pos: Vector3 = GANGLIA[i]
		L.cylinder(holder, "ganglion_ped_%d" % i, pos + Vector3(0, 0.55, 0), 0.5, 1.1, m.bone, true, 10)
		Trim._ring(holder, pos + Vector3(0, 1.15, 0), 0.62, m.brass, 0.05)
		var asm := Node3D.new()
		asm.name = "ganglion_%d" % i
		asm.position = pos + Vector3(0, 1.2, 0)
		holder.add_child(asm)
		rt["ganglion_%d" % i] = asm
		# A single cyan pointer prong turns to face N / E / S / W.
		L.box(asm, "pointer", Vector3(0, 0, 0.4), Vector3(0.1, 0.1, 0.7), m.cyan, false)
		var core := _sphere(asm, "core", Vector3.ZERO, 0.22, m.cyan)
		rt.ganglion_cores.append(core)
		# Fixed tick marks on the pedestal ring.
		for k in 4:
			var ang := k * PI * 0.5
			var tick := L.box(holder, "tick_%d_%d" % [i, k], pos + Vector3(sin(ang) * 0.75, 1.15, cos(ang) * 0.75), Vector3(0.06, 0.06, 0.12), m.brass, false)
			tick.rotation.y = ang
		var g_lbl := _sign(holder, pos + Vector3(-0.56, 0.62, 0), "GANGLION " + GANGLION_NAMES[i], CYAN)
		g_lbl.pixel_size = 0.0038
		Signs.board(g_lbl, -PI * 0.5, m, {"mat": m.iron})


static func _build_ledger(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var p := LEDGER_POS
	L.box(holder, "ledger_stand", p + Vector3(0, 0.55, 0), Vector3(0.7, 1.1, 0.7), m.bone, true)
	L.box(holder, "ledger_board", p + Vector3(0, 1.15, 0), Vector3(1.0, 0.75, 0.12), m.brass, false)
	L.box(holder, "ledger_page", p + Vector3(0, 1.15, 0.05), Vector3(0.85, 0.6, 0.04), m.ivory, false)
	Signs.board(_sign(holder, p + Vector3(0, 1.76, 0.09), "SIGHT LEDGER", CYAN), 0.0, m, {"mat": m.iron, "post": 0.24})
	_light(holder, p + Vector3(0, 2.3, 0), Color("ffd875"), 1.4, 5.0)


static func _build_shunt(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# South catwalk and the chymic shunt lever (the physical alternate route).
	L.slab(holder, "shunt_catwalk", Rect2(40, 9, 10, 5), SHUNT_CATWALK_Y, m.floor, 0.4)
	L.staircase(holder, "shunt_stairs", Vector3(43, 0, 2.5), Vector3(43, SHUNT_CATWALK_Y, 8.85), 2.2, m.bone, m.brass)
	L.box(holder, "shunt_rail_n", Vector3(45, SHUNT_CATWALK_Y + 0.85, 13.5), Vector3(10, 0.12, 0.1), m.brass, false)
	L.box(holder, "shunt_pedestal", SHUNT_LEVER + Vector3(0, -0.1, 0), Vector3(0.7, 1.0, 0.7), m.bone, true)
	var arm := L.box(holder, "shunt_arm", SHUNT_LEVER + Vector3(0, 0.35, 0.15), Vector3(0.14, 0.6, 0.14), m.brass, false)
	arm.rotation.x = -0.4
	rt.shunt_arm = arm
	var sh_lbl := _sign(holder, SHUNT_LEVER + Vector3(-0.41, 0.22, 0), "CHYMIC SHUNT", WINE_GLOW)
	sh_lbl.pixel_size = 0.0038
	Signs.board(sh_lbl, -PI * 0.5, m, {"mat": m.iron})
	_light(holder, SHUNT_LEVER + Vector3(0, 1.6, 0), WINE_GLOW, 1.2, 5.0)
	L.cylinder(holder, "wine_feed", Vector3(48, 3.0, 14), 0.16, 6.0, m.wine, false, 10)


static func _build_secret(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var p := SECRET_POS
	L.box(holder, "secret_shelf", p + Vector3(0, 0.6, -1.4), Vector3(1.4, 0.1, 0.8), m.bone, true)
	var vessel := _sphere(holder, "secret_vessel", p + Vector3(0, 1.1, -1.7), 0.34, m.wine)
	vessel.scale = Vector3(1, 1.2, 1)
	_sphere(holder, "secret_eye", p + Vector3(0, 1.15, -1.65), 0.2, m.ivory)
	rt.secret_vessel = vessel
	rt.secret_light = _light(holder, p + Vector3(0, 1.6, -1.5), CYAN, 1.2, 5.0)


static func _build_beams(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var beams: Array = []
	var specs: Array = [
		{"origin": Vector3(24.0, 5.2, 8.0), "range": 30.0, "base": 0.4, "speed": 0.35, "arc": 1.05, "half": 13.0},
		{"origin": Vector3(46.0, 5.2, -8.0), "range": 30.0, "base": 2.5, "speed": 0.42, "arc": 1.0, "half": 15.0},
	]
	for spec: Dictionary in specs:
		var hub := Node3D.new()
		hub.name = "SightBeam"
		hub.position = spec.origin
		holder.add_child(hub)
		L.box(hub, "beam", Vector3(0, 0, float(spec.range) * 0.5), Vector3(0.7, 0.5, float(spec.range)), m.beam, false)
		L.cylinder(hub, "lens", Vector3(0, 0, 0), 0.26, 0.5, m.cyan, false, 12)
		spec.node = hub
		beams.append(spec)
	rt.beams = beams


static func _build_props(holder: Node3D, m: Dictionary) -> void:
	_light(holder, Vector3(16, 3.5, 0), CYAN, 0.9, 10.0)
	_light(holder, Vector3(46, 3.0, 0), WINE_GLOW, 1.0, 9.0)
	_light(holder, Vector3(32, 4.5, 0), CYAN, 1.0, 12.0)


static func _build_warden(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("loom_done", false)):
		return
	game._enemy(WARDEN_HOME, false, WARDEN_ID, false, "stalker")
	for e: Node in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == WARDEN_ID:
			rt.warden = e
			e.set_meta("dormant", _engine_choice(game) != "burn")
			e.set_meta("home_pos", WARDEN_HOME)
			break


# =============================================================================
# Small helpers
# =============================================================================

static func _story(game, id: String, title: String, body: String, short: String) -> void:
	if game.has_method("_story_event"):
		game._story_event(id, title, body, short)
	elif game.has_method("_message") and not short.is_empty():
		game._message(short, 4.0)


static func _sound(game, sname: String, pos: Vector3, pitch := 1.0) -> void:
	if game.has_method("_sound_at"):
		game._sound_at(sname, pos, pitch)


static func _msg(game, text: String, secs := 3.0) -> void:
	if game.has_method("_message"):
		game._message(text, secs)


static func _banner(game, text: String, col: Color) -> void:
	var nar: Variant = game.get("narrative")
	if is_instance_valid(nar) and (nar as Object).has_method("show_style_banner"):
		(nar as Object).call("show_style_banner", text, col)
