extends RefCounted

## CHAPTER XV — THE CITY THAT WATCHES: the east Curfew Arsenal (part of ch15_watch).
##
## A gaslit gothic police depot under martial law. The Watch stamps every curfew
## order with a single command seal, and tonight Caelen comes to steal it so the
## Watch's own papers can be forged against it. The parent (chapter_15_watch)
## owns the central square, the west Ward, travel and checkpoints; this part owns
## everything inside x 12..54, z -16..16, floor at y 0, entered from the square
## through the west opening at x 12, z ±3.5 (clear to y 5).
##
## THE PUZZLE. The seal sits on a desk at the far east end of the depot, behind
## an armoured enforcement golem (an executioner) that holds the only ground door
## in from the yard. Two routes reach the desk:
##   · DISABLE (physical) — turn the ARMOUR BOILER valve on the south yard wall.
##          The boiler vents and the golem powers down in its harness, leaving
##          the door open to walk straight through.
##   · SNEAK (high) — climb the south gantry to the depot roof and drop through
##          the skylight hatch behind the golem, never touching the boiler.
## The ward can also send for an inspection (watch_case). All three routes
## share arsenal_done and arsenal_method. The optional st.arsenal_secret
## is a night porter's cache in the depot's north-east corner; after the seal is
## taken a barred sally-port slides open as a shortcut back to the yard.
##
## A reactive encounter guards the yard, and it reads ch14_flesh.core_choice:
##   · BLIND — the City is blind, so the Watch makes up for it with soldiers and
##          manual patrols: two lantern shriekers walk the yard, and the curfew
##          sweep's searchlight can pick Caelen out of the dark and send a third
##          to investigate.
##   · KEY   — the rented eyes slide off him, but they can hear: the patrol is a
##          single stalker listening by noise, and the sweep's light finds nothing.
##
## The parent drives st.watch_phase (0..1 over 24 seconds; 0.75..1 is the curfew
## sweep). This part only reads it (and keeps its own 24-second phase if none is
## supplied, so it is playable standalone). No kill is required and nothing
## softlocks: the boiler and the high route both always work, and the golem can
## be disabled or bypassed — never forced into a death. State is JSON-safe,
## prefixed arsenal_, read with defaults; runtime node refs live in level_root
## metadata under META_KEY.

const Signs = preload("res://scripts/signs.gd")
const L = preload("res://scripts/level_builder.gd")

const CHAPTER := "ch15_watch"
const META_KEY := &"watch_arsenal"

# Strict footprint (all solids stay inside).
const X_MIN := 12.0
const X_MAX := 54.0
const Z_MIN := -16.0
const Z_MAX := 16.0
const FLOOR_Y := 0.0
const WALL_H := 8.0
const DOOR_HALF := 3.5
const DOOR_H := 5.0

# The depot block fills the east end; its roof is the walkable high route.
const DEPOT_X := 34.0
const DEPOT_ROOF_Y := 4.5
const DEPOT_DOOR_HALF := 3.0
const DEPOT_DOOR_H := 4.2

# Landmarks & interactions.
const WEST_ENTRY := Vector3(12.0, 0.0, 0.0)
const BOILER := Vector3(19.0, 0.0, -12.0)
const BOILER_USE := Vector3(18.0, 1.5, -14.2)
const ENFORCER_HOME := Vector3(37.0, 0.05, 0.0)
const SEAL := Vector3(51.0, 0.0, 0.0)
const SEAL_USE := Vector3(50.4, 0.0, 0.0)
const GANTRY_START := Vector3(22.0, 0.0, 14.0)
# The gantry clears the depot wall (top y 4.5) before stepping down onto the roof.
const GANTRY_END := Vector3(DEPOT_X, DEPOT_ROOF_Y + 0.7, 14.0)
const HATCH := Vector3(46.0, 0.0, 0.0)
const SECRET_POS := Vector3(52.0, 1.1, 11.0)
const LOG_POS := Vector3(15.0, 0.0, -8.0)
const SEARCH := Vector3(26.0, 7.4, 12.0)
const SWEEP_SPAWN := Vector3(20.0, 0.05, -6.0)
const GUIDE_BOILER := Vector3(18.0, 0.0, -13.0)

const REACH := 1.6
const SWEEP_MIN := 0.75
const SPOT_TIME := 1.0
const SWEEP_COOLDOWN := 4.0
const PERIOD := 24.0

const ENFORCER_ID := "arsenal_enforcer"
const SWEEP_ID := "arsenal_sweep"

# Palette: gaslight amber over soot, iron and brass; a cold Watch blue for the seal.
const GAS := Color("ffb45a")
const SOOT := Color("2e2a30")
const STONE := Color("6b6f74")
const IRON := Color("3a3f47")
const BRASS_C := Color("d8a95e")
const WATCH := Color("8fb0d8")
const SEAL_C := Color("e8dcc0")


# =============================================================================
# Public contract (mirrors the parent's part API and flesh_lung)
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"arsenal_done": false,
		"arsenal_method": "",
		"arsenal_seen": false,
		"arsenal_boiler": false,
		"arsenal_sneak": false,
		"arsenal_secret": false,
		"arsenal_log_read": false,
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
	holder.name = "WatchArsenal"
	root.add_child(holder)
	var rt := {
		"holder": holder, "time": 0.0, "phase": 0.0, "sweeping": false,
		"spot": 0.0, "cooldown": 0.0, "sweep_angle": 0.0,
		"mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_depot(holder, rt)
	_build_gantry(holder, rt)
	_build_boiler(holder, rt)
	_build_search(holder, rt)
	_build_props(game, holder, rt, st)
	_build_enemies(game, st, rt)
	_sync(game, st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	_read_phase(st, rt)
	if not bool(st.arsenal_seen) and _inside(_player_pos(game)):
		_enter(game, st, rt)
	if not bool(st.arsenal_done) and not bool(st.arsenal_sneak) and _on_roof(game):
		st.arsenal_sneak = true
		_msg(game, "YOU ARE ABOVE THE WATCH  •  A SKYLIGHT GAPES EAST", 3.6)
	_sweep(game, st, rt, dt)
	_animate(st, rt, dt)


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
	if _near(p, SEAL_USE):
		return _seal_prompt(game, st, rt, use)
	if not bool(st.arsenal_done):
		if not bool(st.arsenal_boiler) and _near(p, BOILER_USE, 2.2):
			return _boiler_prompt(game, st, rt, use)
		if _near(p, LOG_POS, 2.4):
			return _log_prompt(game, st, rt, use)
	if not bool(st.arsenal_secret) and _near(p, SECRET_POS, 2.4):
		return _secret_prompt(game, st, rt, use)
	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("arsenal_done", false)):
		return {"text": "THE SEAL IS YOURS  •  RETURN WEST", "target": WEST_ENTRY}
	if not bool(st.get("arsenal_seen", false)):
		return {"text": "ENTER THE CURFEW ARSENAL", "target": WEST_ENTRY}
	if bool(st.get("arsenal_boiler", false)):
		return {"text": "TAKE THE COMMAND SEAL", "target": SEAL_USE}
	return {"text": "VENT THE BOILER  •  OR GO ABOVE", "target": GUIDE_BOILER}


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
	for k: String in ["arsenal_done", "arsenal_seen", "arsenal_boiler", "arsenal_sneak", "arsenal_secret", "arsenal_log_read"]:
		st[k] = bool(st[k])
	if not str(st.get("arsenal_method", "")) in ["disable", "sneak", "direct", "case"]:
		st["arsenal_method"] = ""
	if bool(st.arsenal_done) and str(st.arsenal_method).is_empty():
		st.arsenal_method = "disable"


static func _core_choice(game) -> String:
	var states: Variant = game.get("level_states")
	if states is Dictionary:
		var s: Variant = (states as Dictionary).get("ch14_flesh", {})
		if s is Dictionary:
			var c := str((s as Dictionary).get("core_choice", ""))
			if c == "key":
				return "key"
			if c == "blind":
				return "blind"
	return "blind"


static func _read_phase(st: Dictionary, rt: Dictionary) -> void:
	var phase := -1.0
	var v: Variant = st.get("watch_phase")
	if v is float or v is int:
		phase = fposmod(float(v), 1.0)
	if phase < 0.0:
		phase = fmod(float(rt.time), PERIOD) / PERIOD
	rt.phase = phase
	rt.sweeping = phase >= SWEEP_MIN and st.get("verdict_choice", "") != "seal"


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


static func _on_roof(game) -> bool:
	var p := _player_pos(game)
	return p.x > DEPOT_X + 0.5 and p.y > DEPOT_ROOF_Y - 0.3


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.4


static func _los(game, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	return game.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# =============================================================================
# Story beats
# =============================================================================

static func _enter(game, st: Dictionary, rt: Dictionary) -> void:
	st.arsenal_seen = true
	_sound(game, "iron_whistle", SEARCH + Vector3.UP, 0.7)
	var body := "The Curfew Arsenal. A police depot under martial law: soot-black brick, gaslight hissing in iron cages, and an open yard where the Watch parks its lanterns and its armour. At the far end the depot proper, and in its doorway something armoured stands and does not breathe."
	if str(_core_choice(game)) == "key":
		body += " The rented eyes in every lamp miss me, but the Watch keeps ears: somewhere in this yard a listener is walking my footsteps."
	else:
		body += " The City is blind tonight, so the Watch walks it by hand: soldiers, and lantern patrols, and a searchlight that sweeps the yard when the curfew bell rings."
	body += " A boiler chuffs against the north wall, feeding the armour. A gantry climbs the south wall to the roof."
	_story(game, "arsenal_enter", "THE CURFEW ARSENAL", body, "EAST  •  THE COMMAND SEAL")


static func _seal_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.arsenal_done):
		if st.arsenal_method == "case":
			return "EMPTY  •  YOU TOOK THE SEAL AT THE INSPECTION"
		return "THE COMMAND SEAL  •  TAKEN"
	if rt.get("case_out", false):
		return "SEAL OUT FOR INSPECTION  •  COIL LANE"
	if use:
		_take_seal(game, st, rt)
		return ""
	return "[ E ] STEAL THE COMMAND SEAL"


static func _take_seal(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.arsenal_done) or rt.get("case_out", false):
		return
	st.arsenal_done = true
	st.arsenal_method = "disable" if bool(st.arsenal_boiler) else ("sneak" if st.arsenal_sneak else "direct")
	_sync(game, st, rt)
	_sound(game, "pickup", SEAL + Vector3.UP * 1.4, 1.0)
	_banner(game, "THE COMMAND SEAL IS YOURS", WATCH)
	var body := ""
	if str(st.arsenal_method) == "disable":
		body = "I vented the armour and walked past it in its harness, and I lifted the seal off the desk as if it had been left out for me. The Watch's own orders will bear my stamp now, and every curfew it writes tonight will open a door for me instead of shutting one."
	elif st.arsenal_method == "direct":
		body = "I went straight through the armoury door. The seal was on the desk, beside a stack of blank orders. I could put any name on one now."
	else:
		body = "I came over the roof and down through the skylight, past the armour without ever turning it off, and I took the seal while the golem still faced the wrong door. Nothing saw me. Nothing needed to."
	body += " A barred sally-port slides open behind me — the Watch's own back way out."
	_story(game, "arsenal_taken", "THE COMMAND SEAL", body, "THE COMMAND SEAL  •  JOURNAL")
	_msg(game, "THE SEAL IS YOURS  •  RETURN WEST", 4.0)


static func _boiler_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.arsenal_boiler):
		return "ARMOUR BOILER  •  VENTED"
	if use:
		_vent_boiler(game, st, rt)
		return ""
	return "[ E ] VENT THE ARMOUR BOILER"


static func _vent_boiler(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.arsenal_boiler):
		return
	st.arsenal_boiler = true
	_sync(game, st, rt)
	_sound(game, "steam_ram", BOILER_USE + Vector3.UP, 1.0)
	_banner(game, "THE ARMOUR BOILER VENTS", GAS)
	_story(game, "arsenal_boiler", "THE ARMOUR BOILER",
		"The valve turned with both hands and the boiler let go in a rush of steam. The golem in the depot doorway sagged in its harness, its charge bleeding out into the night. The City's armour runs on this boiler, and tonight it runs on nothing.",
		"THE ENFORCEMENT STANDS DOWN")
	_msg(game, "THE GOLEM POWERS DOWN  •  THE DOOR IS OPEN", 3.6)


static func _log_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if use:
		_read_log(game, st)
	return "[ E ] READ THE WATCHMAN'S NOTICE"


static func _read_log(game, st: Dictionary) -> void:
	st.arsenal_log_read = true
	_sound(game, "pickup", LOG_POS + Vector3.UP, 0.85)
	_story(game, "arsenal_log", "WATCHMAN'S NOTICE",
		"A card pinned by the yard gate, in the Watch's block print: 'Curfew holds from the seventh bell. The armour draws from the north boiler — vent it and the golem stands down. Keep off the roof; the skylight over the seal room is not watched, and we do not speak of that.'",
		"NOTICE  •  VENT THE BOILER OR TAKE THE ROOF")


static func _secret_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if int(game.flasks) >= 5:
		return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
	if use:
		_claim_secret(game, st, rt)
	return "[ E ] OPEN THE NIGHT PORTER'S LOCKER"


static func _claim_secret(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.arsenal_secret):
		return
	st.arsenal_secret = true
	_sync(game, st, rt)
	game.mana = mini(int(game.max_mana), int(game.mana) + 40)
	game.flasks = mini(5, int(game.flasks) + 1)
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	_sound(game, "pickup", SECRET_POS + Vector3.UP * 0.4, 1.0)
	_banner(game, "THE NIGHT PORTER  •  +1 FLASK", GAS)
	_story(game, "arsenal_secret", "THE NIGHT PORTER",
		"A locker nobody checks, keyed to no register. Inside: a flask, a coil of rope, and a map of every lit street in the City with a black line drawn through the light. The porter walked the curfew for years and never once crossed a lantern.",
		"SECRET  •  THE NIGHT PORTER")


# =============================================================================
# The reactive encounter: the curfew sweep and the two patrols
# =============================================================================

static func _sweep(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	rt.cooldown = maxf(0.0, float(rt.cooldown) - dt)
	if not bool(rt.sweeping):
		rt.spot = 0.0
		return
	# The rented eyes slide off a man carrying the Key-and-Fork.
	if str(_core_choice(game)) != "blind" or bool(st.arsenal_done):
		rt.spot = 0.0
		return
	var p := _player_pos(game)
	var in_yard := p.x > X_MIN + 1.0 and p.x < DEPOT_X - 1.0 and p.z > Z_MIN + 1.0 and p.z < Z_MAX - 1.0
	if not in_yard or not _los(game, SEARCH, Vector3(p.x, p.y + 0.6, p.z)):
		rt.spot = 0.0
		return
	rt.spot = float(rt.spot) + dt
	if float(rt.spot) >= SPOT_TIME and float(rt.cooldown) <= 0.0:
		rt.spot = 0.0
		rt.cooldown = SWEEP_COOLDOWN
		_summon_sweep(game, p)


static func _summon_sweep(game, p: Vector3) -> void:
	for e: CharacterBody3D in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == SWEEP_ID:
			return
	game._enemy(SWEEP_SPAWN, false, SWEEP_ID, false, "shrieker")
	_sound(game, "stalker", p, 1.0)
	_banner(game, "THE SWEEP HAS SEEN YOU", WATCH)
	_msg(game, "THE SEARCHLIGHT HOLDS YOU  •  BREAK LINE OF SIGHT", 3.2)


# =============================================================================
# Runtime visuals
# =============================================================================

static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	# The searchlight sweeps the yard, brightening when the curfew sweep is out.
	rt.sweep_angle = float(rt.sweep_angle) + dt
	var hub: Node3D = rt.get("search_hub")
	if is_instance_valid(hub):
		hub.rotation.y = sin(float(rt.sweep_angle) * 0.6) * 1.1
	var beam: SpotLight3D = rt.get("search_light")
	if is_instance_valid(beam):
		beam.light_energy = 9.0 if bool(rt.sweeping) else 1.6
	# The boiler's steam jet runs only while vented.
	var steam: GPUParticles3D = rt.get("steam")
	if is_instance_valid(steam):
		steam.emitting = bool(st.get("arsenal_boiler", false))


static func _sync(game, st: Dictionary, rt: Dictionary) -> void:
	var done := bool(st.get("arsenal_done", false))
	var boiler := bool(st.get("arsenal_boiler", false))
	# Disable the golem when the boiler vents, and dismiss it once the seal is
	# taken so the return west is never blocked.
	# It may be dead already, and its freed body stays in the table.
	var enforcer: Variant = rt.get("enforcer")
	if is_instance_valid(enforcer):
		var off := boiler or done
		enforcer.set_meta("dormant", off)
		enforcer.visible = not off
		enforcer.collision_layer = 0 if off else L.LAYER_ENEMY
	var wheel: Node3D = rt.get("boiler_wheel")
	if is_instance_valid(wheel):
		wheel.rotation = Vector3(wheel.rotation.x, wheel.rotation.y, 1.3 if boiler else 0.0)
	var blabel: Label3D = rt.get("boiler_label")
	if is_instance_valid(blabel):
		blabel.text = "ARMOUR BOILER  •  VENTED" if boiler else "ARMOUR BOILER"
	var gate: StaticBody3D = rt.get("shortcut_gate")
	if is_instance_valid(gate):
		gate.collision_layer = 0 if done else L.LAYER_WORLD
		gate.visible = not done
	var away: bool = rt.get("case_out", false)
	var seal: Node3D = rt.get("seal_node")
	if is_instance_valid(seal):
		seal.visible = not done and not away
	var seal_light: OmniLight3D = rt.get("seal_light")
	if is_instance_valid(seal_light):
		seal_light.light_energy = 0.0 if done or away else 2.2
	rt.seal_title.text = "COMMAND SEAL"
	if done and st.arsenal_method == "case":
		rt.seal_title.text = "MISSING  •  COIL LANE"
	elif away:
		rt.seal_title.text = "OUT ON INSPECTION"
	var sec: Node3D = rt.get("secret_node")
	if is_instance_valid(sec):
		sec.visible = not bool(st.get("arsenal_secret", false))
	var slight: OmniLight3D = rt.get("secret_light")
	if is_instance_valid(slight):
		slight.light_energy = 0.0 if bool(st.get("arsenal_secret", false)) else 2.4


# =============================================================================
# Materials & small helpers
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
		"floor": gm.get("floor", _mat(Color("5e6368"))),
		"wall": gm.get("basalt", _mat(SOOT)),
		"stone": gm.get("stone", _mat(STONE)),
		"dark": gm.get("dark", _mat(Color("2a2c31"))),
		"iron": gm.get("iron", _mat(IRON, 0.0, 1.0, 0.8, 0.45)),
		"brass": gm.get("brass", _mat(BRASS_C, 0.0, 1.0, 0.8, 0.3)),
		"copper": gm.get("copper", _mat(Color("529e8a"))),
		"timber": gm.get("timber", _mat(Color("7a5c44"))),
		"gas": _mat(GAS, 1.8),
		"watch": _mat(WATCH, 1.6),
		"seal": _mat(SEAL_C, 0.6, 1.0, 0.1, 0.35),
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


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 38) -> Label3D:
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


# =============================================================================
# Builders — shell, depot, gantry, boiler, searchlight, props, enemies
# =============================================================================

static func _build_shell(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var cx := (X_MIN + X_MAX) * 0.5
	var xl := X_MAX - X_MIN
	var zl := Z_MAX - Z_MIN
	L.slab(holder, "arsenal_floor", Rect2(X_MIN, Z_MIN, xl, zl), FLOOR_Y, m.floor, 0.6)
	# West wall with the opening onto the square (z ±3.5, clear to y 5).
	var wx := X_MIN + 0.25
	var leaf := Z_MAX - DOOR_HALF  # 12.5
	L.box(holder, "west_south", Vector3(wx, WALL_H * 0.5, -(DOOR_HALF + leaf * 0.5)), Vector3(0.5, WALL_H, leaf), m.wall)
	L.box(holder, "west_north", Vector3(wx, WALL_H * 0.5, DOOR_HALF + leaf * 0.5), Vector3(0.5, WALL_H, leaf), m.wall)
	L.box(holder, "west_lintel", Vector3(wx, (DOOR_H + WALL_H) * 0.5, 0.0), Vector3(0.5, WALL_H - DOOR_H, DOOR_HALF * 2.0), m.wall)
	# North, south and east walls, and the outer roof.
	L.box(holder, "north_wall", Vector3(cx, WALL_H * 0.5, Z_MAX - 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	L.box(holder, "south_wall", Vector3(cx, WALL_H * 0.5, Z_MIN + 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	L.box(holder, "east_wall", Vector3(X_MAX - 0.25, WALL_H * 0.5, 0.0), Vector3(0.5, WALL_H, zl), m.wall)
	L.slab(holder, "arsenal_roof", Rect2(X_MIN + 0.02, Z_MIN + 0.02, xl - 0.04, zl - 0.04), WALL_H, m.dark, 0.4)
	_label(holder, Vector3(wx + 0.3, DOOR_H + 0.8, 0.0), PI * 0.5, "THE CURFEW ARSENAL", WATCH, 40)
	# Gothic ribs across the vault and gaslight sconces.
	# None in the middle, where it would stand in the doorway.
	for z: float in [-12.0, -6.0, 6.0, 12.0]:
		# The ribs must clear a standing player on the depot roof.
		L.vaulted_rib(holder, Vector3(cx, DEPOT_ROOF_Y, z), xl, WALL_H - DEPOT_ROOF_Y, m.stone, m.brass)
		for side: float in [-1.0, 1.0]:
			L.cylinder(holder, "rib_post", Vector3(cx + side * (xl * 0.5 - 0.6), WALL_H * 0.5, z), 0.26, WALL_H, m.stone)
	for lz: float in [-11.0, 0.0, 11.0]:
		for lx: float in [16.0, 40.0]:
			_omni(holder, Vector3(lx, 5.6, lz), GAS, 3.0, 14.0)


static func _build_depot(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var wx := DEPOT_X
	# The depot west wall (y 0..4.5) partitions the yard from the depot. It holds
	# the guarded main door (z -3..3) and a barred sally-port (z -9..-5) that
	# opens as a shortcut once the seal is taken.
	L.box(holder, "depot_south", Vector3(wx, DEPOT_ROOF_Y * 0.5, -12.5), Vector3(0.5, DEPOT_ROOF_Y, 7.0), m.wall)
	L.box(holder, "depot_mid", Vector3(wx, DEPOT_ROOF_Y * 0.5, -4.0), Vector3(0.5, DEPOT_ROOF_Y, 2.0), m.wall)
	L.box(holder, "depot_north", Vector3(wx, DEPOT_ROOF_Y * 0.5, 9.5), Vector3(0.5, DEPOT_ROOF_Y, 13.0), m.wall)
	L.box(holder, "depot_main_lintel", Vector3(wx, (DEPOT_DOOR_H + DEPOT_ROOF_Y) * 0.5, 0.0), Vector3(0.5, DEPOT_ROOF_Y - DEPOT_DOOR_H, DEPOT_DOOR_HALF * 2.0), m.wall)
	L.box(holder, "depot_sally_lintel", Vector3(wx, (DEPOT_DOOR_H + DEPOT_ROOF_Y) * 0.5, -7.0), Vector3(0.5, DEPOT_ROOF_Y - DEPOT_DOOR_H, 4.0), m.wall)
	rt.shortcut_gate = L.box(holder, "sally_port", Vector3(wx, DEPOT_DOOR_H * 0.5, -7.0), Vector3(0.5, DEPOT_DOOR_H, 4.0), m.iron)
	# Gaslit guard posts frame the way in. The black grille to the left
	# stays unlit until the stolen seal opens it from inside.
	for side: float in [-1.0, 1.0]:
		var post := Vector3(wx-.5, 2.0, side*3.75)
		L.box(holder,"guard_post",post,Vector3(.56,4,.72),m.stone,false)
		for height: float in [-1.7, .4, 1.7]:
			L.box(holder,"band",post+Vector3.UP*height,Vector3(.64,.19,.84),m.brass,false)
		L.box(holder,"lantern",post+Vector3(-.39,1,0),Vector3(.26,.9,.36),m.gas,false)
		_omni(holder,post+Vector3(-1,1,0),GAS,2.8,8)
		L.box(holder,"floor_inlay",Vector3(24,.01,side*2.6),Vector3(19,.02,.09),m.brass,false)
	_label(holder, Vector3(wx-.31, DEPOT_DOOR_H+.35,0), -PI*.5,"COMMAND   •   SEALS",GAS,32)
	# The depot roof: a walkable high route with a skylight hatch over the seal room.
	L.slab(holder, "roof_west", Rect2(34.0, -16.0, 10.0, 32.0), DEPOT_ROOF_Y, m.dark, 0.4)
	L.slab(holder, "roof_east", Rect2(48.0, -16.0, 6.0, 32.0), DEPOT_ROOF_Y, m.dark, 0.4)
	L.slab(holder, "roof_nstrip", Rect2(44.0, 2.0, 4.0, 14.0), DEPOT_ROOF_Y, m.dark, 0.4)
	L.slab(holder, "roof_sstrip", Rect2(44.0, -16.0, 4.0, 14.0), DEPOT_ROOF_Y, m.dark, 0.4)
	# Brass skylight rim (visual only, the hatch stays open).
	for edge: Dictionary in [
		{"pos": Vector3(46.0, DEPOT_ROOF_Y + 0.05, -2.0), "size": Vector3(4.0, 0.1, 0.2)},
		{"pos": Vector3(46.0, DEPOT_ROOF_Y + 0.05, 2.0), "size": Vector3(4.0, 0.1, 0.2)},
		{"pos": Vector3(44.0, DEPOT_ROOF_Y + 0.05, 0.0), "size": Vector3(0.2, 0.1, 4.0)},
		{"pos": Vector3(48.0, DEPOT_ROOF_Y + 0.05, 0.0), "size": Vector3(0.2, 0.1, 4.0)},
	]:
		L.box(holder, "hatch_rim", edge.pos, edge.size, m.brass, false)
	var hatch := _label(holder, Vector3(46.0, DEPOT_ROOF_Y + 0.9, -2.1), 0.0, "SKYLIGHT  •  OPEN", WATCH, 26)
	Signs.board(hatch, 0.0, m, {"post": 0.9, "glow": true})
	# The command desk and the seal itself, at the far east end of the seal room.
	L.box(holder, "seal_desk", SEAL + Vector3(0.0, 0.45, 0.0), Vector3(1.7, 0.9, 0.9), m.timber)
	L.box(holder, "seal_ledger", SEAL + Vector3(0.28, 0.92, -0.1), Vector3(0.42, 0.05, 0.3), m.seal, false)
	var seal := Node3D.new()
	seal.name = "CommandSeal"
	seal.position = SEAL + Vector3(-0.3, 0.98, 0.0)
	holder.add_child(seal)
	rt.seal_node = seal
	L.cylinder(seal, "seal_handle", Vector3(0, 0.18, 0), 0.06, 0.34, m.brass, false, 10)
	L.cylinder(seal, "seal_face", Vector3(0, -0.06, 0), 0.18, 0.12, m.seal, false, 20)
	rt.seal_light = _omni(holder, SEAL + Vector3(0, 1.6, 0), WATCH, 2.2, 5.0)
	var title := _label(holder, SEAL + Vector3(0.55, 1.75, 0), -PI * 0.5, "COMMAND SEAL", WATCH, 30)
	rt.seal_title = title
	Signs.board(title, -PI * 0.5, m, {"post": 1.75, "glow": true, "room": "MISSING  •  COIL LANE"})
	# The optional secret: a night porter's locker in the north-east corner.
	var secret := Node3D.new()
	secret.name = "NightPorterLocker"
	secret.position = Vector3(SECRET_POS.x, 0, SECRET_POS.z)
	holder.add_child(secret)
	rt.secret_node = secret
	L.box(secret, "locker_body", Vector3(0, 0.5, -0.4), Vector3(1.0, 1.0, 0.6), m.dark)
	L.box(secret, "locker_door", Vector3(0, 0.5, -0.1), Vector3(0.9, 0.9, 0.05), m.copper, false)
	L.box(secret, "locker_handle", Vector3(0.25, 0.5, -0.06), Vector3(0.06, 0.16, 0.03), m.brass, false)
	rt.secret_light = _omni(holder, SECRET_POS + Vector3(0, 1.4, -0.2), GAS, 2.4, 4.5)
	var plate := _label(secret, Vector3(0, 0.72, -0.015), 0.0, "NIGHT PORTER", GAS, 22)
	plate.pixel_size = 0.0045
	Signs.board(plate, 0.0, m, {"mat": m.iron, "glow": true})


static func _build_gantry(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The south gantry: a guarded stair from the yard up to the depot roof.
	L.staircase(holder, "arsenal_gantry", GANTRY_START, GANTRY_END, 2.2, m.dark, m.iron)
	var sign := _label(holder, Vector3(21.95, 1.55, 12.45), -PI * 0.5, "TO THE ROOF", WATCH, 26)
	Signs.board(sign, -PI * 0.5, m, {"mat": m.iron, "post": 1.55, "glow": true})
	# Roof walkway rails so the high route reads as a deliberate path.
	for z: float in [-14.0, 14.0]:
		L.box(holder, "roof_rail", Vector3(41.0, DEPOT_ROOF_Y + 0.85, z), Vector3(14.0, 0.1, 0.14), m.brass, false)
	L.box(holder, "roof_hut", Vector3(40.0, DEPOT_ROOF_Y + 1.5, 8.0), Vector3(2.0, 3.0, 2.0), m.stone)


static func _build_boiler(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The armour boiler against the north wall, feeding the golem's harness.
	L.cylinder(holder, "boiler_body", BOILER + Vector3(0, 1.1, 0), 0.8, 2.2, m.iron, true, 12)
	for y: float in [0.4, 1.1, 1.8]:
		L.cylinder(holder, "boiler_band", BOILER + Vector3(0, y, 0), 0.85, 0.12, m.brass, false, 12)
	L.cylinder(holder, "boiler_flue", BOILER + Vector3(0, 2.4, 0), 0.22, 1.2, m.dark, true, 8)
	rt.steam = L.add_steam_jet(holder, BOILER + Vector3(0.5, 2.6, 0.2), Vector3.UP, Color(0.75, 0.92, 1.0, 0.5))
	(rt.steam as GPUParticles3D).emitting = false
	# The valve on the south wall.
	var valve := Node3D.new()
	valve.name = "BoilerValve"
	valve.position = BOILER_USE + Vector3(0, 0, 0.35)
	valve.rotation = Vector3(PI * 0.5, 0, 0)
	holder.add_child(valve)
	rt.boiler_wheel = valve
	L.cylinder(holder, "valve_stem", BOILER_USE + Vector3(0, 0, -0.48), 0.085, 1.7, m.iron).rotation.x = PI * 0.5
	L.cylinder(valve, "wheel", Vector3.ZERO, 0.5, 0.1, m.brass, false, 18)
	for i in 4:
		var a := float(i) * PI * 0.5
		L.box(valve, "spoke", Vector3(cos(a) * 0.28, 0.06, sin(a) * 0.28), Vector3(0.45, 0.06, 0.08), m.brass, false).rotation.y = -a
	rt.boiler_label = _label(holder, BOILER_USE + Vector3(0, 1.1, -1.24), 0.0, "ARMOUR BOILER", GAS, 26)
	Signs.board(rt.boiler_label, 0.0, m, {"mat": m.iron, "room": "ARMOUR BOILER  •  VENTED", "glow": true})
	_omni(holder, BOILER + Vector3(0, 1.6, 1.2), GAS, 1.4, 6.0)


static func _build_search(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# A watchtower searchlight over the yard's north-east corner. The mast is
	# decorative (non-solid) so the sweep's line-of-sight ray is never self-blocked.
	L.cylinder(holder, "search_mast", Vector3(SEARCH.x, 4.0, SEARCH.z), 0.22, 8.0, m.iron, false, 8)
	var hub := Node3D.new()
	hub.name = "Searchlight"
	hub.position = SEARCH
	holder.add_child(hub)
	rt.search_hub = hub
	L.cylinder(hub, "barrel", Vector3(0, 0, 0.4), 0.3, 0.8, m.brass, false, 12)
	var beam := SpotLight3D.new()
	beam.position = Vector3(0, -0.2, 0.6)
	beam.rotation = Vector3(PI * 0.5 - 0.55, 0, 0)
	beam.light_color = WATCH
	beam.light_energy = 1.6
	beam.spot_angle = 34.0
	beam.spot_range = 30.0
	beam.shadow_enabled = false
	hub.add_child(beam)
	rt.search_light = beam
	_omni(holder, SEARCH + Vector3(0, -0.4, 0), WATCH, 1.0, 6.0)


static func _build_props(game, holder: Node3D, rt: Dictionary, st: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The watchman's notice near the entry, hinting both routes.
	L.box(holder, "log_crate", LOG_POS + Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.7), m.dark)
	L.box(holder, "log_folio", LOG_POS + Vector3(0, 0.95, 0), Vector3(0.44, 0.07, 0.32), m.brass, false)
	_omni(holder, LOG_POS + Vector3(0, 1.4, 0), GAS, 1.1, 4.0)
	# Crated munitions and a lamppost or two in the yard.
	for i in 3:
		var crate := L.add_pushable_block(game, Vector3(24.0 + i * 2.2, 0.45, -8.0), "arsenal_crate_%d" % i, Vector3(1.2, 0.9, 1.2), m.timber)
		crate.set_meta("interact_hint", "MUNITIONS CRATE — PUSH OR GRASP [G]")
	L.cylinder(holder, "lamppost", Vector3(20.0, 2.0, 8.0), 0.1, 4.0, m.iron, true, 8)
	L.cylinder(holder, "lamp_glass", Vector3(20.0, 4.1, 8.0), 0.28, 0.5, m.gas, false, 8)
	# Pickups for the road.
	game._pickup(Vector3(20.0, 0.6, 10.0), "mana", "arsenal_mana_0")
	game._pickup(Vector3(48.0, 0.6, -12.0), "green", "arsenal_green_0")
	game._torch(Vector3(14.0, 2.2, 12.0))


static func _build_enemies(game, st: Dictionary, rt: Dictionary) -> void:
	# The armoured enforcement golem guarding the depot door (the physical system).
	if not bool(st.get("arsenal_done", false)):
		game._enemy(ENFORCER_HOME, true, ENFORCER_ID, false, "executioner")
		for e: CharacterBody3D in game.enemies:
			if is_instance_valid(e) and str(e.get_meta("id", "")) == ENFORCER_ID:
				rt.enforcer = e
				e.set_meta("home_pos", ENFORCER_HOME)
				break
	# The yard patrol reacts to ch14_flesh.core_choice.
	if str(_core_choice(game)) == "key":
		game._enemy(Vector3(25.0, 0.05, 0.0), false, "arsenal_listener", false, "stalker")
		for e: CharacterBody3D in game.enemies:
			if is_instance_valid(e) and str(e.get_meta("id", "")) == "arsenal_listener":
				e.set_meta("home_pos", Vector3(25.0, 0.05, 0.0))
				break
	else:
		game._enemy(Vector3(22.0, 0.05, -4.0), false, "arsenal_patrol_0", false, "shrieker")
		game._enemy(Vector3(28.0, 0.05, 6.0), false, "arsenal_patrol_1", false, "shrieker")
