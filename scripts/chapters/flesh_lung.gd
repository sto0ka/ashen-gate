extends RefCounted

## CHAPTER XIV — THE FLESHWORKS: the west breathing-pump gallery of ch14_flesh.
##
## The Fleshworks is one living machine that breathes through the west bellows,
## thinks through the east nerve loom, and beats once every eight seconds at the
## Core to the north. This module owns the west lung: x -52..-12, z -16..16,
## floor at y 0, its own walls and vaulted ivory-and-brass ribs, all inside the
## footprint. The only way out is the east opening on x -12, z ±3.5, which the
## parent's Breathing Hall (flesh_hall) faces on its west wall, signed
## "I · LUNGS". The parent handles travel, checkpoints and the shared breath.
##
## The parent drives the shared breath: st.pulse, 0..1 over eight seconds
## (0..0.5 inhale, 0.5..1 exhale). The great bellows fills on the inhale and
## blows on the exhale, and its exhale lifts the brass piston staircase inside
## the shaft.
##
## THE PUZZLE. Reach the BREATHLOCK on the high west balcony and turn it so the
## lung breathes true. Two distinct physical routes cross the shaft:
##   · RIDE   (timing) — the exhale raises three piston platforms. They keep a
##          constant 0.9 m rise between them, so the whole staircase lifts
##          together; board the first at the floor and climb while the breath
##          carries you to the balcony. Miss a beat and you drift back down to
##          the solid floor — safe, no death, try again.
##   · DIVERT (tactile) — turn the WINDWAY valve on the north wall of the entry
##          gallery to bleed the breath into a ram that slides open the sealed
##          windway stair, then simply walk up.
## Either route sets st.lung_done = true at the breathlock. The optional
## st.lung_secret is a bioluminescent cache in a west alcove. After the lung is
## open a counterweight lift cycles at the shaft's south edge as a shortcut.
##
## The first gust wakes the guard at the shaft. Diverting it calms the floor. No
## instant death: the shaft has a solid floor, every fall is survivable, and a
## mid-level ledge catches the worst of it. State is JSON-safe, prefixed lung_,
## read with defaults; runtime node references live in root metadata (META_KEY).

const Signs = preload("res://scripts/signs.gd")
const Rings = preload("res://scripts/chapters/cathedral_crossing.gd")
const L = preload("res://scripts/level_builder.gd")

const CHAPTER := "ch14_flesh"
const META_KEY := &"flesh_lung"

# Strict footprint (all solids stay inside).
const X_MIN := -52.0
const X_MAX := -12.0
const Z_MIN := -16.0
const Z_MAX := 16.0
const FLOOR_Y := 0.0
const WALL_H := 9.0
const DOOR_HALF := 3.5
const DOOR_H := 4.2

# Vertical levels.
const BALCONY_Y := 6.2
const MID_Y := 3.2

# Landmark & interaction positions.
const ENTRY := Vector3(-12.0, 0.0, 0.0)
const BREATHLOCK := Vector3(-49.0, BALCONY_Y, 0.0)
const BREATHLOCK_USE := Vector3(-47.0, BALCONY_Y, 0.0)
const GUIDE_BREATH := Vector3(-37.5, 0.0, 0.0)
const GUIDE_STAIR := Vector3(-29.5, 0.0, -14.0)
const VALVE_POS := Vector3(-22.0, 1.6, -14.6)
const GATE_POS := Vector3(-28.25, 1.5, -13.0)
const GATE_SIZE := Vector3(0.5, 3.0, 6.0)
const STAIR_START := Vector3(-29.5, 0.0, -14.0)
const STAIR_END := Vector3(-38.85, BALCONY_Y, -14.0)
const LIFT_POS := Vector3(-37.42, 0.0, 8.0)
const SECRET_POS := Vector3(-51.0, BALCONY_Y, 9.0)
const LOG_POS := Vector3(-15.0, 0.0, -11.0)

# Piston staircase (Solution A). Deck-top heights: constant 0.9 m rise between
# neighbours, equal 3.4 m travel, so the whole stair moves as one.
const PISTON_X := [-31.5, -34.5, -37.5]
const PISTON_Z := 0.0
const PISTON_REST := [0.1, 1.0, 1.9]
const PISTON_APEX := [3.5, 4.4, 5.3]
const PISTON_DECK := 0.5
const PISTON_SIZE := Vector3(2.94, 0.5, 3.6)

const REACH := 1.4
const ENEMY_SPAWNS := [
	{"id": "flesh_lung_aco_0", "kind": "acolyte", "armored": false, "pos": Vector3(-18.0, 0.05, 4.0)},
	{"id": "flesh_lung_shr_0", "kind": "shrieker", "armored": false, "pos": Vector3(-24.0, 0.05, -4.0)},
]

const SHAFT_GUARD := [
	{"id": "flesh_lung_exe_0", "kind": "executioner", "armored": true, "pos": Vector3(-29.0, 0.05, 1.0)},
	{"id": "flesh_lung_shr_1", "kind": "shrieker", "armored": false, "pos": Vector3(-33.0, 0.05, -5.0)},
	{"id": "flesh_lung_aco_1", "kind": "acolyte", "armored": false, "pos": Vector3(-34.0, 0.05, 7.5)},
]
const DRAW := AABB(Vector3(-39.0, -0.2, -9.0), Vector3(25.5, 0.55, 18.0))
const WARNING := 1.0
const GUST := 0.85

# Palette.
const WINE := Color("4a1828")
const IVORY := Color("e8dcc4")
const FLESH := Color("c8505a")
const BRASS := Color("e6be82")
const BIOLUME := Color("6dffa8")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"lung_done": false,
		"lung_seen": false,
		"lung_guard": "",
		"lung_windway": false,
		"lung_secret": false,
		"lung_route": "",
		"lung_log_read": false,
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
	holder.name = "FleshLung"
	root.add_child(holder)
	var rt := {
		"holder": holder, "time": 0.0, "pulse": clampf(float(st.get("pulse", 0.0)), 0.0, 1.0), "lift_t": 0.0,
		"mats": _make_mats(game), "armed": false,
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_balcony(holder, rt)
	_build_pistons(holder, rt)
	_build_windway(holder, rt)
	_build_bellows(holder, rt)
	_build_draft(holder, rt)
	_build_lift(holder, rt)
	_build_props(game, holder, rt, st)
	_build_enemies(game, st, rt)
	_sync(st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	var before_inhale := float(rt.pulse) < 0.5
	_read_pulse(st, rt)
	var after_inhale := float(rt.pulse) < 0.5
	var p := _player_pos(game)
	var was_armed: bool = rt.armed
	_step_draft(game, st, rt, dt)
	if _inside(p) and (before_inhale != after_inhale or (rt.armed and not was_armed)):
		game._sound_at("valve_breath", Vector3(clampf(p.x, X_MIN + 2.0, X_MAX - 2.0), 3.0, clampf(p.z, Z_MIN + 2.0, Z_MAX - 2.0)), 0.82 if after_inhale else 1.1)
	if not bool(st.lung_seen) and _inside(p):
		_enter(game, st, rt)
	_animate(st, rt, dt)
	_breathe_sounds(game, st, rt)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return ""
	var pl: Variant = game.get("player")
	if not (pl is Node3D) or not is_instance_valid(pl):
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	var p := _player_pos(game)
	if not _inside(p, 1.0):
		return ""
	if _near(p, BREATHLOCK_USE):
		return _breathlock_prompt(game, st, rt, use)
	if not bool(st.lung_done):
		if not bool(st.lung_windway) and _near(p, VALVE_POS, 2.2):
			return _valve_prompt(game, st, rt, use)
		if _near(p, LOG_POS, 2.4):
			return _log_prompt(game, st, rt, use)
	if not bool(st.lung_secret) and _near(p, SECRET_POS, 2.4):
		return _secret_prompt(game, st, rt, use)
	return ""


static func guide(st: Dictionary, height := 0.0) -> Dictionary:
	if bool(st.get("lung_done", false)):
		return {"text": "THE LUNG BREATHES  •  RETURN EAST", "target": ENTRY}
	if height > BALCONY_Y - 1.0:
		return {"text": "TURN THE BREATHLOCK", "target": BREATHLOCK_USE}
	if bool(st.get("lung_windway", false)):
		return {"text": "CLIMB THE WINDWAY STAIR", "target": GUIDE_STAIR}
	return {"text": "BREATHE THE BELLOWS  •  RIDE OR DIVERT", "target": GUIDE_BREATH}


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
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
	for k: String in ["dead", "taken", "broken"]:
		if not st.get(k) is Array:
			st[k] = []
	for k: String in ["lung_done", "lung_seen", "lung_windway", "lung_secret", "lung_log_read"]:
		st[k] = bool(st[k])
	if not str(st.get("lung_route", "")) in ["ride", "windway"]:
		st["lung_route"] = ""
	if bool(st.lung_done) and str(st.lung_route).is_empty():
		st.lung_route = "ride"


static func _read_pulse(st: Dictionary, rt: Dictionary) -> void:
	var p := -1.0
	for k: String in ["pulse", "flesh_pulse"]:
		var v: Variant = st.get(k)
		if v is float or v is int:
			p = clampf(float(v), 0.0, 1.0)
			break
	if p < 0.0:
		# No parent pulse: keep a soft self-beat every eight seconds.
		var phase := fmod(float(rt.time), 8.0) / 8.0
		p = maxf(0.0, 1.0 - phase * 3.0)
	rt.pulse = p


static func _breath_rise(pulse: float) -> float:
	# Give riders a level landing at each end. An instantaneous reset at
	# the wrap would throw them off the moving body on the next inhale.
	if pulse < 0.5:
		return 1.0 - smoothstep(0.0, 0.24, pulse)
	return smoothstep(0.5, 0.79, pulse)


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
	return Vector3(0, -100, 0)


static func _inside(p: Vector3, margin := 0.0) -> bool:
	return p.x >= X_MIN - margin and p.x <= X_MAX + margin and p.z >= Z_MIN - margin and p.z <= Z_MAX + margin and p.y > -2.0


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.4


static func _banner(game, text: String, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("show_style_banner"):
		(n as Object).call("show_style_banner", text, color)


# =============================================================================
# Story beats
# =============================================================================

static func _enter(game, st: Dictionary, rt: Dictionary) -> void:
	st.lung_seen = true
	game._sound_at("valve_breath", BREATHLOCK + Vector3.UP * 2.0, 0.7)
	var body := "The west lung. A bellows the size of a house hangs on the far wall, breathing — brass ribs over wine-coloured hide, and where the hide parts, a green light like something alive is keeping time. Between it and me the floor falls away into a shaft, and in the shaft three brass pistons ride the breath, up on the exhale, down on the inhale, one long staircase that is never still."
	body += " A stair is sealed behind a gate to the north. On the wall beside it, a wheel: the windway. Either I ride the breath, or I bleed it and walk."
	game._story_event("flesh_lung_arrival", "THE WEST LUNG", body, "THE WEST LUNG  •  JOURNAL")


static func _breathlock_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.lung_done):
		return "THE BREATHLOCK  •  OPEN  •  THE LUNG BREATHES"
	if use:
		_open_breathlock(game, st, rt)
		return ""
	return "[ E ] TURN THE BREATHLOCK"


static func _open_breathlock(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.lung_done):
		return
	st.lung_done = true
	st.lung_route = "windway" if bool(st.lung_windway) else "ride"
	_sync(st, rt)
	game._sound_at("iron_release", BREATHLOCK + Vector3.UP * 1.6, 1.0)
	_banner(game, "THE LUNG BREATHES TRUE", BIOLUME)
	var body := "I turned the breathlock and the lung let go — a long, easy breath that went down the west wall and under the floor toward the Core. The pistons slowed and held. Somewhere north of here the whole machine leaned toward me, the way a sleeper turns toward a light."
	if str(st.lung_route) == "windway":
		body += " The windway I opened is already quiet; the stair stands ready for the way back."
	else:
		body += " The breath I rode is quiet now too. The stair to the north slid open on its own, in case I come this way again."
	game._story_event("flesh_lung_open", "THE BREATHLOCK", body, "THE LUNG BREATHES  •  JOURNAL")


static func _valve_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.lung_windway):
		return "THE WINDWAY  •  OPEN"
	if use:
		_open_windway(game, st, rt)
		return ""
	return "[ E ] TURN THE WINDWAY VALVE"


static func _open_windway(game, st: Dictionary, rt: Dictionary) -> void:
	st.lung_windway = true
	_sync(st, rt)
	game._sound_at("key_turn", VALVE_POS, 1.0)
	game._message("THE WINDWAY GATE SLIDES OPEN  •  CLIMB THE STAIR", 3.6)
	if not bool(st.lung_log_read):
		game._story_event("flesh_lung_windway", "THE WINDWAY", "The valve turned easy, like a stop on an organ. Somewhere behind the north wall a ram slid back and the sealed stair was suddenly just a stair. The lung doesn't mind how I climb it.", "THE WINDWAY  •  JOURNAL")


static func _log_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if use:
		_read_log(game, st)
	return "[ E ] READ THE ATTENDANT'S NOTICE"


static func _read_log(game, st: Dictionary) -> void:
	st.lung_log_read = true
	game._sound_at("pickup", LOG_POS + Vector3.UP, 0.85)
	game._story_event("flesh_lung_log", "ATTENDANT'S NOTICE", "A hand-lettered card pinned by the door: 'The lung breathes in eight beats. In — the bellows fill. Out — the pistons ride. Board at the floor and climb on the out-breath, or bleed the breath through the windway valve and take the stair. Either way the breathlock is at the top. Mind the shaft: the floor is flesh, but it will catch you.'", "NOTICE  •  RIDE THE EXHALE OR OPEN THE WINDWAY")


static func _secret_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if int(game.flasks) >= 5:
		return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
	if use:
		_claim_secret(game, st, rt)
	return "[ E ] OPEN THE GLOWING CACHE"


static func _claim_secret(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.lung_secret):
		return
	st.lung_secret = true
	_sync(st, rt)
	game.mana = mini(int(game.max_mana), int(game.mana) + 40)
	game.flasks = mini(5, int(game.flasks) + 1)
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	game._sound_at("pickup", SECRET_POS + Vector3.UP * 0.4, 1.0)
	_banner(game, "A LUNG-SEED CACHE  •  +1 FLASK", BIOLUME)
	game._story_event("flesh_lung_secret", "A LUNG-SEED", "Behind the west pillar, in a niche grown shut with green light: a flask and a knot of living brass. A tag in a careful hand — 'Spare seed. In case it stops breathing. — T.' The Tender has been down here before me.", "SECRET  •  A LUNG-SEED")


# =============================================================================
# Runtime visuals
# =============================================================================

static func _breathe_sounds(game, st: Dictionary, rt: Dictionary) -> void:
	var p := _player_pos(game)
	var rise := _breath_rise(float(rt.pulse))
	var up := float(rt.get("piston_up", -1.0))
	if up < 0.0:
		rt.piston_up = 1.0 if rise > 0.5 else 0.0
	elif rise > 0.99 and up == 0.0:
		rt.piston_up = 1.0
		_piston_sound(game, rt, p, 0.8)
	elif rise < 0.01 and up == 1.0:
		rt.piston_up = 0.0
		_piston_sound(game, rt, p, 0.65)
	var lift: AnimatableBody3D = rt.get("lift")
	if is_instance_valid(lift):
		var ly := lift.position.y
		if bool(st.lung_done) and rt.has("lift_y") and (float(rt.lift_y) < 3.0) != (ly < 3.0):
			game._sound_at("lift", lift.global_position, 0.9)
		rt.lift_y = ly


static func _piston_sound(game, rt: Dictionary, p: Vector3, pitch: float) -> void:
	var nearest := Vector3((PISTON_X[0] + PISTON_X[2]) * 0.5, 0.0, PISTON_Z)
	var best := INF
	for body_v: Variant in rt.get("pistons", []):
		if body_v is Node3D and is_instance_valid(body_v):
			var d := (body_v as Node3D).global_position.distance_to(p)
			if d < best:
				best = d
				nearest = (body_v as Node3D).global_position
	if best > 14.0:
		return
	var now := float(rt.time)
	if now - float(rt.get("piston_sounded", -10.0)) < 1.0:
		return
	rt.piston_sounded = now
	game._sound_at("iron_release", nearest, pitch)


static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var pulse := float(rt.pulse)
	var rise := _breath_rise(pulse)
	var expansion := 0.5 - 0.5 * cos(TAU * pulse)

	# Pistons rise on the exhale.
	var pistons: Array = rt.get("pistons", [])
	for i in pistons.size():
		var body: AnimatableBody3D = pistons[i]
		if is_instance_valid(body):
			var deck_top := lerpf(float(PISTON_REST[i]), float(PISTON_APEX[i]), rise)
			body.position = Vector3(float(PISTON_X[i]), deck_top - PISTON_DECK * 0.5, PISTON_Z)

	# The great bellows fills on the inhale, blows on the exhale.
	var bag: Node3D = rt.get("bellows_bag")
	if is_instance_valid(bag):
		bag.scale = Vector3(lerpf(0.55, 1.1, expansion), lerpf(0.7, 1.3, expansion), 1.0)
	var top: Node3D = rt.get("bellows_top")
	if is_instance_valid(top):
		top.rotation = Vector3(top.rotation.x, top.rotation.y, lerpf(-0.35, 0.12, expansion))

	# Shortcut lift: inert until the lung is open, then it cycles.
	var lift: AnimatableBody3D = rt.get("lift")
	if is_instance_valid(lift):
		if bool(st.lung_done):
			rt.lift_t = fposmod(float(rt.lift_t) + dt, 12.0)
			var u := 0.5 - 0.5 * cos(float(rt.lift_t) / 12.0 * TAU)
			lift.position = Vector3(LIFT_POS.x, lerpf(0.0, BALCONY_Y, u) - 0.22, LIFT_POS.z)
		else:
			lift.position = Vector3(LIFT_POS.x, -0.22, LIFT_POS.z)

	# Green bioluminescence breathes along with the machine.
	for lamp: Variant in rt.get("lamps", []):
		if lamp is OmniLight3D and is_instance_valid(lamp):
			(lamp as OmniLight3D).light_energy = 1.2 + 1.6 * expansion


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var open := bool(st.lung_windway) or bool(st.lung_done)
	var gate: StaticBody3D = rt.get("gate")
	if is_instance_valid(gate):
		gate.collision_layer = 0 if open else L.LAYER_WORLD
		rt.sealed.visible = not open
		gate.position = Vector3(GATE_POS.x, 5.6 if open else GATE_POS.y, GATE_POS.z)
	var wheel: Node3D = rt.get("valve_wheel")
	if is_instance_valid(wheel):
		wheel.rotation = Vector3(wheel.rotation.x, wheel.rotation.y, 1.15 if bool(st.lung_windway) else 0.0)
	var vlabel: Label3D = rt.get("valve_label")
	if is_instance_valid(vlabel):
		vlabel.text = "WINDWAY  •  OPEN" if bool(st.lung_windway) else "WINDWAY"
	var vlight: OmniLight3D = rt.get("valve_light")
	if is_instance_valid(vlight):
		vlight.light_energy = 2.6 if bool(st.lung_windway) else 1.1
	var secret: Node3D = rt.get("secret_node")
	if is_instance_valid(secret):
		secret.visible = not bool(st.lung_secret)
	var slight: OmniLight3D = rt.get("secret_light")
	if is_instance_valid(slight):
		slight.light_energy = 0.0 if bool(st.lung_secret) else 2.6
	var block: Node3D = rt.get("breathlock_wheel")
	if is_instance_valid(block):
		block.basis = Basis(Vector3.RIGHT, 1.6 if bool(st.lung_done) else 0.0) * Basis(Vector3.BACK, -PI * 0.5)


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
		"floor": gm.get("floor", _mat(Color("6e3a40"))),
		"wall": gm.get("basalt", _mat(Color("5a202e"))),
		"wine": _mat(WINE, 0.0, 1.0, 0.1, 0.45),
		"ivory": _mat(IVORY, 0.12, 1.0, 0.0, 0.5),
		"flesh": _mat(FLESH, 0.9, 1.0, 0.1, 0.35),
		"dark": _mat(Color("2c1018"), 0.0, 1.0, 0.0, 0.8),
		"brass": gm.get("brass", _mat(BRASS, 0.0, 1.0, 0.8, 0.3)),
		"iron": gm.get("iron", _mat(Color("2c2f36"), 0.0, 1.0, 0.8, 0.45)),
		"copper": gm.get("copper", _mat(Color("529e8a"))),
		"timber": gm.get("timber", _mat(Color("cdb7a0"))),
		"biolume": _mat(BIOLUME, 2.2),
		"marker": _mat(BIOLUME, 2.0, 0.8),
	}


static func _omni(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = color
	lt.light_energy = energy
	lt.omni_range = reach
	lt.shadow_enabled = false
	parent.add_child(lt)
	return lt


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 42) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.font_size = size
	lb.pixel_size = 0.006
	lb.modulate = color
	lb.outline_size = 8
	parent.add_child(lb)
	lb.rotation = Vector3(0, rot_y, 0)
	return lb


# =============================================================================
# Builders — shell, balcony, pistons, windway, bellows, lift, props, enemies
# =============================================================================

static func _build_shell(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var cx := (X_MIN + X_MAX) * 0.5
	var cz := (Z_MIN + Z_MAX) * 0.5
	var xl := X_MAX - X_MIN
	var zl := Z_MAX - Z_MIN

	L.slab(holder, "lung_floor", Rect2(X_MIN, Z_MIN, xl, zl), FLOOR_Y, m.floor, 0.6)

	# Walls. The east wall carries the opening to the Breathing Hall.
	L.box(holder, "west_wall", Vector3(X_MIN + 0.25, WALL_H * 0.5, cz), Vector3(0.5, WALL_H, zl), m.wall)
	L.box(holder, "north_wall", Vector3(cx, WALL_H * 0.5, Z_MIN + 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	L.box(holder, "south_wall", Vector3(cx, WALL_H * 0.5, Z_MAX - 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	var leaf_z := (Z_MAX - DOOR_HALF)  # 12.5, the solid leaves either side of the opening
	L.box(holder, "east_north", Vector3(X_MAX - 0.25, WALL_H * 0.5, -(DOOR_HALF + leaf_z * 0.5)), Vector3(0.5, WALL_H, leaf_z), m.wall)
	L.box(holder, "east_south", Vector3(X_MAX - 0.25, WALL_H * 0.5, DOOR_HALF + leaf_z * 0.5), Vector3(0.5, WALL_H, leaf_z), m.wall)
	L.box(holder, "east_lintel", Vector3(X_MAX - 0.25, (DOOR_H + WALL_H) * 0.5, 0.0), Vector3(0.5, WALL_H - DOOR_H, DOOR_HALF * 2.0), m.wall)
	# On the inner face of the lintel.
	_label(holder, Vector3(X_MAX - 0.52, DOOR_H + 0.7, 0.0), -PI * 0.5, "THE FLESHWORKS  •  WEST LUNG", BIOLUME, 38)

	# Roof.
	L.box(holder, "lung_roof", Vector3(cx, WALL_H + 0.25, cz), Vector3(xl, 0.5, zl), m.dark)

	# Ivory-and-brass ribbed arches across the vault.
	for z: float in [-12.0, -6.0, 0.0, 6.0, 12.0]:
		# Spring from the balcony rail, leaving the centre aisle open.
		if z != 0.0:
			L.vaulted_rib(holder, Vector3(-26.0, 7.3, z), 26.8, WALL_H - 7.3, m.ivory, m.brass)
		for side: float in [-1.0, 1.0]:
			if z == 0.0 and side > 0.0:
				continue
			L.cylinder(holder, "rib_post", Vector3(cx + side * (xl * 0.5 - 0.6), WALL_H * 0.5, z), 0.28, WALL_H, m.ivory)
			L.cylinder(holder, "rib_cap", Vector3(cx + side * (xl * 0.5 - 0.6), WALL_H - 0.25, z), 0.34, 0.22, m.brass, false, 12)

	# Green bioluminescence.
	rt.lamps = []
	for lz: float in [-11.0, 0.0, 11.0]:
		for lx: float in [-45.0, -28.0]:
			rt.lamps.append(_omni(holder, Vector3(lx, 5.5, lz), BIOLUME, 1.6, 11.0))
	rt.lamps.append(_omni(holder, Vector3(-20.0, 4.5, 0.0), BIOLUME, 2.0, 13.0))


static func _build_balcony(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The west top gallery (objective) and a mid recovery ledge that catches falls.
	L.slab(holder, "balcony", Rect2(-52.0, -14.0, 13.0, 28.0), BALCONY_Y, m.ivory, 0.45)
	L.slab(holder, "recovery_ledge", Rect2(-52.0, -12.0, 6.0, 24.0), MID_Y, m.ivory, 0.4)
	for x: float in [-51.0, -40.0]:
		L.cylinder(holder, "balcony_pier", Vector3(x, BALCONY_Y * 0.5, -12.0), 0.4, BALCONY_Y - 0.2, m.iron, true, 10)
		L.cylinder(holder, "balcony_pier", Vector3(x, BALCONY_Y * 0.5, 12.0), 0.4, BALCONY_Y - 0.2, m.iron, true, 10)
	# Leave landing gaps for the windway stairs, pistons and shortcut lift.
	for span in [Vector2(-12.5,-2),Vector2(2,6.3),Vector2(9.7,14)]:
		var mid: float = (span.x+span.y)*.5
		L.box(holder, "balcony_rail", Vector3(-39.4, BALCONY_Y + 0.55, mid), Vector3(0.18, 1.1, span.y-span.x), m.brass)
		L.box(holder, "balcony_rail_cap", Vector3(-39.4, BALCONY_Y + 1.12, mid), Vector3(0.24, 0.08, span.y-span.x), m.brass, false)
	L.slab(holder,"windway_landing",Rect2(-42,-15,3,1),BALCONY_Y,m.ivory,.45)

	# The breathlock: a brass valve on a plinth at the balcony's west edge.
	L.cylinder(holder, "breathlock_plinth", BREATHLOCK + Vector3.UP * 0.6, 0.7, 1.2, m.iron, true, 12)
	var bl := Node3D.new()
	bl.name = "BreathlockWheel"
	bl.position = BREATHLOCK + Vector3(0.76, 1.36, 0)
	L.cylinder(holder, "breathlock_spindle", BREATHLOCK + Vector3(0.36, 1.36, 0), 0.09, 0.85, m.iron).rotation.z = PI * 0.5
	L.cylinder(holder, "breathlock_neck", BREATHLOCK + Vector3.UP * 1.28, 0.14, 0.34, m.iron)
	bl.rotation.z = -PI * 0.5
	holder.add_child(bl)
	rt.breathlock_wheel = bl
	Rings._ring(bl, Vector3.ZERO, 0.7, m.brass, 0.06)
	for i in 4:
		var a := float(i) * PI * 0.5
		L.box(bl, "spoke", Vector3(cos(a) * 0.35, 0.0, sin(a) * 0.35), Vector3(0.7, 0.07, 0.09), m.brass, false).rotation.y = -a
	var plate := _label(holder, BREATHLOCK + Vector3(0.76, 0.39, 0), PI * 0.5, "BREATHLOCK", BIOLUME, 28)
	Signs.board(plate, PI * 0.5, m, {"mat": m.iron, "glow": true})

	# The optional secret: a glowing cache in a niche at the south-west corner.
	var secret := Node3D.new()
	secret.name = "LungSeedCache"
	secret.position = SECRET_POS
	holder.add_child(secret)
	rt.secret_node = secret
	L.box(secret, "cache_body", Vector3(0, 0.34, 0), Vector3(1.1, 0.68, 0.78), m.dark)
	L.box(secret, "cache_band", Vector3(0, 0.35, 0), Vector3(1.16, 0.12, 0.82), m.brass, false)
	rt.secret_light = _omni(holder, SECRET_POS + Vector3(0, 1.2, 0), BIOLUME, 2.6, 5.5)
	L.cylinder(holder, "secret_pillar", Vector3(-49.0, BALCONY_Y * 0.5, 12.0), 0.5, BALCONY_Y - 0.2, m.iron, true, 12)


static func _build_pistons(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	rt.pistons = []
	for i in 3:
		var body := AnimatableBody3D.new()
		body.name = "lung_piston_%d" % i
		body.set_meta(&"carries", true)
		body.position = Vector3(PISTON_X[i], PISTON_REST[i] - PISTON_DECK * 0.5, PISTON_Z)
		body.sync_to_physics = true
		body.collision_layer = L.LAYER_WORLD
		body.collision_mask = 0
		holder.add_child(body)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = PISTON_SIZE
		col.shape = shape
		body.add_child(col)
		L.box(body, "piston_head", Vector3.ZERO, PISTON_SIZE, m.flesh, false)
		L.box(body, "piston_top", Vector3(0, PISTON_DECK * 0.5 + 0.02, 0), Vector3(PISTON_SIZE.x - 0.3, 0.04, PISTON_SIZE.z - 0.3), m.brass, false)
		L.cylinder(body, "piston_shaft", Vector3(0, -0.6, 0), 0.45, 1.0, m.brass, false, 10)
		L.box(body, "piston_lamp", Vector3(0, 0.02, PISTON_SIZE.z * 0.5 - 0.1), Vector3(1.8, 0.1, 0.08), m.biolume, false)
		rt.pistons.append(body)
	# Brass guide rails flanking the shaft's east side (visual).
	for rx: float in [-30.5, -39.5]:
		L.cylinder(holder, "shaft_rail", Vector3(rx, 3.5, -2.4), 0.12, 7.0, m.brass, false, 8)
		L.cylinder(holder, "shaft_rail", Vector3(rx, 3.5, 2.4), 0.12, 7.0, m.brass, false, 8)


static func _build_windway(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The sealed windway stair on the north wall.
	L.staircase(holder, "windway_stair", STAIR_START, STAIR_END, 2.0, m.ivory, m.brass)
	# The gate guarding the stair's foot.
	var gate := L.box(holder, "windway_gate", GATE_POS, GATE_SIZE, m.wine)
	rt.gate = gate
	var sealed := _label(gate, Vector3(0.43, 0.45, 0), PI * 0.5, "WINDWAY  •  SEALED", BIOLUME, 30)
	Signs.board(sealed, PI * 0.5, m, {"mat": m.iron, "glow": true})
	rt.sealed = sealed
	# The windway valve on the north wall of the entry gallery.
	var valve := Node3D.new()
	valve.name = "WindwayValve"
	valve.position = VALVE_POS + Vector3(0, 0, 0.3)
	valve.rotation = Vector3(PI * 0.5, 0, 0)
	holder.add_child(valve)
	rt.valve_wheel = valve
	L.cylinder(holder, "valve_stem", VALVE_POS + Vector3(0, 0, -0.3), 0.07, 1.24, m.iron, false, 8).rotation.x = PI * 0.5
	Rings._ring(valve, Vector3.ZERO, 0.5, m.brass, 0.05)
	L.cylinder(valve, "valve_hub", Vector3.ZERO, 0.13, 0.14, m.iron, false, 10)
	for i in 3:
		L.box(valve, "valve_spoke", Vector3.ZERO, Vector3(0.96, 0.05, 0.07), m.brass, false).rotation.y = i * PI / 3.0
	rt.valve_light = _omni(holder, VALVE_POS + Vector3(0, 0, 1.0), BIOLUME, 1.1, 5.0)
	rt.valve_label = _label(holder, VALVE_POS + Vector3(0, 1.1, -0.83), 0.0, "WINDWAY", BIOLUME, 30)
	Signs.board(rt.valve_label, 0.0, m, {"mat": m.iron, "room": "WINDWAY  •  OPEN", "glow": true})


static func _build_bellows(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var b := Node3D.new()
	b.name = "GreatBellows"
	b.position = Vector3(-50.5, 4.2, 0.0)
	holder.add_child(b)
	rt.bellows = b
	L.box(b, "bellows_fixed", Vector3(0.2, -1.3, 0), Vector3(0.6, 1.0, 7.0), m.ivory, false)
	rt.bellows_bag = L.box(b, "bellows_bag", Vector3(0.0, 0.3, 0), Vector3(1.6, 1.7, 6.4), m.wine, false)
	rt.bellows_top = L.box(b, "bellows_top", Vector3(-0.55, 1.05, 0), Vector3(0.5, 0.5, 7.0), m.ivory, false)
	for i in 3:
		L.box(b, "bellows_rib", Vector3(0.0, 0.3, -3.0 + i * 3.0), Vector3(1.7, 0.12, 0.16), m.brass, false)
	var nozzle := L.cylinder(b, "bellows_nozzle", Vector3(1.1, 0.3, 0), 0.24, 1.5, m.brass, false, 10)
	nozzle.rotation = Vector3(0, 0, PI * 0.5)
	_omni(holder, Vector3(-49.5, 4.5, 0.0), BIOLUME, 2.4, 9.0)


static func _build_draft(holder: Node3D, rt: Dictionary) -> void:
	var flow := MeshInstance3D.new()
	flow.name = "LungDraft"
	var plane := PlaneMesh.new()
	plane.size = Vector2(DRAW.size.x, DRAW.size.z)
	flow.mesh = plane
	flow.position = Vector3(DRAW.get_center().x, 0.025, 0.0)
	flow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/lung_draft.gdshader")
	flow.material_override = mat
	holder.add_child(flow)
	flow.visible = false
	rt.flow = flow
	# The bellows and the two shaft guides fill with the same light.
	rt.seam = _mat(Color("27423a"), 0.1)
	for side in [-1.0, 1.0]:
		L.cylinder(holder, "sight_glass", Vector3(-30.5, 1.65, side * 2.4), 0.14, 2.4, rt.seam)
		L.box(rt.bellows_bag, "breath_seam", Vector3(0.72, side * 0.42, 0), Vector3(0.12, 0.09, 5.8), rt.seam, false)


static func _show_draft(game, rt: Dictionary, direction: float, t: float) -> void:
	var tint := BIOLUME if direction < 0.0 else Color("ffb75f")
	var rush := smoothstep(WARNING, WARNING + 0.18, t)
	var bright := smoothstep(0.0, 0.45, t) * (1.0 - smoothstep(WARNING + GUST - 0.25, WARNING + GUST, t))
	if game.settings.get("reduced_effects", false):
		bright *= 0.4
	var motion := 0.3 if game.settings.get("reduced_motion", false) else 1.0
	var mat: ShaderMaterial = rt.flow.material_override
	mat.set_shader_parameter("strength", bright * 2.0)
	mat.set_shader_parameter("direction", direction)
	mat.set_shader_parameter("stroke", (t * 2.0 + maxf(0.0, t - WARNING) * 5.0) * motion)
	mat.set_shader_parameter("rush", rush)
	mat.set_shader_parameter("tint", tint)
	rt.flow.visible = true
	rt.seam.emission = tint
	rt.seam.emission_energy_multiplier = 3.0 * bright


static func _build_lift(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var lift := AnimatableBody3D.new()
	lift.name = "shortcut_lift"
	lift.set_meta(&"carries", true)
	lift.position = LIFT_POS + Vector3(0, -0.22, 0)
	lift.sync_to_physics = true
	lift.collision_layer = L.LAYER_WORLD
	lift.collision_mask = 0
	holder.add_child(lift)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 0.44, 3.0)
	col.shape = shape
	lift.add_child(col)
	L.box(lift, "lift_deck", Vector3.ZERO, Vector3(3.0, 0.44, 3.0), m.flesh, false)
	L.box(lift, "lift_border", Vector3(0, 0.24, 0), Vector3(2.85, 0.04, 2.85), m.brass, false)
	L.cylinder(lift, "lift_ram", Vector3(0, -0.5, 0), 0.35, 0.8, m.copper, false, 12)
	L.box(lift, "lift_lamp", Vector3(0, 0.0, 1.45), Vector3(1.8, 0.12, 0.08), m.biolume, false)
	rt.lift = lift
	for lx: float in [-39.22, -35.62]:
		L.cylinder(holder, "lift_guide", Vector3(lx, 3.2, LIFT_POS.z), 0.14, 6.4, m.brass, false, 8)


static func _build_props(game, holder: Node3D, rt: Dictionary, st: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The attendant's notice near the entry, hinting both routes.
	L.box(holder, "log_crate", LOG_POS + Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.7), m.dark)
	L.box(holder, "log_folio", LOG_POS + Vector3(0, 0.95, 0), Vector3(0.44, 0.07, 0.32), m.brass, false)
	_omni(holder, LOG_POS + Vector3(0, 1.4, 0), BIOLUME, 1.2, 4.2)
	# A scattering of organ-pipe cradles along the walls.
	for i in 4:
		L.cylinder(holder, "vein_post", Vector3(-45.0, 0.5, -12.0 + i * 8.0), 0.35, 1.0, m.wine, true, 8)
	# Floor veins running to the shaft (walk-over, no collision).
	for i in 5:
		var a := -0.5 + i * 0.25
		var vein := L.cylinder(holder, "floor_vein", Vector3(-42.0 + i * 3.0, 0.06, a * 20.0), 0.12, 4.0, m.flesh)
		vein.rotation = Vector3(PI * 0.5, 0.3, 0)
	# Pickups for the road.
	game._pickup(Vector3(-16.0, 0.6, 8.0), "mana", "flesh_lung_mana_0")
	game._pickup(Vector3(-30.0, 0.6, 12.0), "green", "flesh_lung_green_0")
	game._torch(Vector3(-13.0, 2.2, 8.0))


static func _build_enemies(game, st: Dictionary, rt: Dictionary) -> void:
	# Don't repopulate an old save whose original pair was already cleared.
	if st.lung_guard == "":
		var cleared: bool = ENEMY_SPAWNS[0].id in st.dead and ENEMY_SPAWNS[1].id in st.dead
		st.lung_guard = "gone" if cleared or st.lung_done else "waiting"
	rt.guard = []
	for spec: Dictionary in ENEMY_SPAWNS:
		game._enemy(spec.pos, spec.armored, spec.id, false, spec.kind)
	if st.lung_guard == "gone":
		return
	for spec: Dictionary in SHAFT_GUARD:
		if spec.id in st.dead:
			continue
		game._enemy(spec.pos, spec.armored, spec.id, false, spec.kind)
		if st.lung_guard == "waiting":
			var enemy: CharacterBody3D = game.enemies.back()
			enemy.set_meta("dormant", true)
			rt.guard.append(enemy)


static func _wake_guard(st: Dictionary, rt: Dictionary, wake: bool) -> void:
	for enemy in rt.guard:
		if not is_instance_valid(enemy) or enemy.get_meta("hp") < enemy.get_meta("max_hp"):
			wake = true
	if wake and not rt.guard.is_empty():
		st.lung_guard = "awake"
		for enemy in rt.guard:
			if is_instance_valid(enemy):
				enemy.set_meta("dormant", false)
		rt.guard.clear()


static func _fighting(game) -> bool:
	for enemy in game.enemies:
		if str(enemy.get_meta("id")).begins_with("flesh_lung_"):
			return true
	return false


static func _step_draft(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var vented: bool = st.lung_windway or st.lung_done
	_wake_guard(st, rt, vented)
	var t := fmod(float(rt.pulse) * 8.0, 4.0)
	# If we arrive or reload partway through a stroke, wait for a full warning.
	if vented or not _inside(game.player.position) or t >= WARNING + GUST or not _fighting(game):
		if rt.armed:
			rt.armed = false
			rt.flow.visible = false
			rt.seam.emission_energy_multiplier = 0.0
		return
	if t <= 0.1 and not rt.armed:
		rt.armed = true
		rt.struck = []
		rt.released = false
	if not rt.armed:
		return
	var direction := -1.0 if float(rt.pulse) < 0.5 else 1.0
	_show_draft(game, rt, direction, t)
	if t < WARNING:
		return
	if not rt.released:
		rt.released = true
		_wake_guard(st, rt, true)
		game._sound_at("steam_ram", Vector3(-30.5, 1.0, 0.0), 0.8)
	var travel := smoothstep(WARNING, WARNING + GUST, t) - smoothstep(WARNING, WARNING + GUST, t - dt)
	_sweep(game, rt, game.player, direction * travel * 2.2)
	for enemy in game.enemies.duplicate():
		_sweep(game, rt, enemy, direction * travel * 4.2)


static func _sweep(game, rt: Dictionary, body: CharacterBody3D, distance: float) -> void:
	var p := body.position
	if not DRAW.has_point(p) or is_zero_approx(distance):
		return
	# A foot on the low deck is already riding. Leave it and all higher landings alone.
	if absf(p.z) <= PISTON_SIZE.z * 0.5 and p.x <= PISTON_X[0] + PISTON_SIZE.x * 0.5:
		return
	var hit := body.move_and_collide(Vector3.RIGHT * distance)
	if not hit or body == game.player or body in rt.struck:
		return
	if hit.get_collider() in rt.pistons and hit.get_normal().x * signf(distance) < -0.5:
		rt.struck.append(body)
		CombatSystems._stagger(body, 1.0)
		game._damage_enemy(body, 45, false)
		game._sound_at("iron_release", hit.get_position(), 0.7)
