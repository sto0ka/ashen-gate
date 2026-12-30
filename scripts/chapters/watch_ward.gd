extends RefCounted

## CHAPTER XV — THE CITY THAT WATCHES: the west Lamplighters' Ward of ch15_watch.
##
## Above the Hollow the City is a dense gaslamp Gothic terrace under martial law.
## This module owns the west ward: x -54..-12, z -16..16, floor at y 0, its own
## enclosing walls and the east opening on x -12, z ±3.5, clear to y 5, opening
## onto the hub. The sky is open; there is no roof. The parent owns travel,
## checkpoints and the chapter frame. Nothing here draws outside the footprint.
##
## THE SIGHT LEASE, UPSTAIRS. The module reads ch14_flesh.core_choice:
##   BLIND — the City's rented eyes are shut. The Watch compensates with manual
##           lantern patrols: soldiers with lamps sweep the lane. Caelen and the
##           neighbours are visible to them, so the lane must be made dark.
##   KEY   — every lamp-post up here still rents an eye, and it will not see
##           Caelen, but it sees the witnesses he walks with. The lane must be
##           made dark for the neighbours, not for him.
## Either way the job is humane and social: get the lamplighters' families
## safely across the lane to the hub and secure their witness list before the
## Watch takes it. No one dies here. Failing a crossing only scatters the
## neighbours back to their cellar; the puzzle is always retryable.
##
## TWO ROUTES TO THE SAME DARK LANE.
##   LIGHTS (light + sight) — snuff every gaslamp along the lane, then turn the
##           Watch-Globe's gaze aside. A lane with no light and no gaze is a
##           lane the neighbours can cross.
##   ROOF   (elevated switchback) — climb the south terrace by the fire escape
##           switchback, cross the rooftops, and lower the old watch-awnings
##           over the lane so the neighbours cross beneath them.
## The optional st.ward_secret is a lamplighter's cache in a rooftop chimney.
## Completion sets st.ward_done and st.ward_method ("lights" | "roof").
##
## The parent drives st.watch_phase, 0..1 wrapping every 24 seconds; 0.75..1 is
## the curfew sweep. This module only reads it (and keeps its own 24 s phase as
## a fallback). State is JSON-safe, prefixed ward_, read with defaults; runtime
## node references live in root metadata (META_KEY).

const Signs = preload("res://scripts/signs.gd")
const L = preload("res://scripts/level_builder.gd")
const Rings = preload("res://scripts/chapters/cathedral_crossing.gd")
const Combat = preload("res://scripts/combat_systems.gd")
const GAS_REACH := 3.1

const CHAPTER := "ch15_watch"
const META_KEY := &"watch_ward"

# Strict footprint (all solids stay inside).
const X_MIN := -54.0
const X_MAX := -12.0
const Z_MIN := -16.0
const Z_MAX := 16.0
const FLOOR_Y := 0.0
const WALL_H := 7.0
const DOOR_HALF := 3.5
const DOOR_H := 5.0

# Vertical levels.
const ROOF_Y := 5.4
const MID_Y := 2.7

# Landmark & interaction positions.
const ENTRY := Vector3(-12.0, 0.0, 0.0)
const CELLAR_USE := Vector3(-52.0, 0.0, 0.0)
const GLOBE_TOP := Vector3(-32.0, 5.2, 0.0)
const GLOBE_USE := Vector3(-32.0, 0.0, 0.0)
const WINCH_POS := Vector3(-18.0, ROOF_Y, 7.0)
const SECRET_POS := Vector3(-46.0, ROOF_Y, 11.0)
const GUIDE_ROOF := Vector3(-42.0, 0.0, 2.2)

# The four gaslamps (each rents an eye in KEY mode) along the lane.
const LAMP_X := [-48.0, -40.0, -24.0, -16.0]
const LAMP_Z := 0.0

# Roof switchback (a fire-escape Z on the south terrace face).
const STAIR_LOW_A := Vector3(-50, 0, 1.7)
const STAIR_LOW_B := Vector3(-42, MID_Y, 1.7)
const STAIR_HIGH_A := Vector3(-42, MID_Y, 3.6)
const STAIR_HIGH_B := Vector3(-50, ROOF_Y, 3.6)
const FIRE_A := Vector3(-23, ROOF_Y, 2.9)
const FIRE_B := Vector3(-15, 0, 2.9)

const REACH := 1.4
const PATROL_SPAWNS := [
	{"id": "ward_watch_patrol_0", "pos": Vector3(-28.0, 0.05, 0.0)},
	{"id": "ward_watch_patrol_1", "pos": Vector3(-44.0, 0.05, -2.0)},
]

# Palette.
const GAS := Color("ffc66b")
const EYE := Color("8fd4ff")
const BRICK := Color("5a423c")
const SLATE := Color("26222c")
const BRASS := Color("e6be82")
const IRON := Color("2c2f36")
const WATCH := Color("9fb4d8")
const AMBER := Color("ffcf80")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"ward_done": false,
		"ward_seen": false,
		"ward_method": "",
		"ward_secret": false,
		"ward_witness": false,
		"ward_globe": false,
		"ward_roof": false,
		"ward_lamps": [],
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
	holder.name = "WatchWard"
	root.add_child(holder)
	var mode := _mode(game)
	var rt := {
		"holder": holder, "time": 0.0, "phase": 0.0, "curfew": false,
		"mode": mode, "mats": _make_mats(game), "lamps": [], "patrols_recalled": _account_filed(st),
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_terraces(holder, rt)
	_build_lamps(holder, rt, mode)
	if mode == "blind" and not _account_filed(st):
		_build_pools(rt)
	_build_globe(holder, rt)
	_build_roof(holder, rt)
	_build_cellar(holder, rt)
	_build_props(game, holder, rt, st)
	_build_enemies(game, st, mode)
	_sync(st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	_read_phase(st, rt)
	if _account_filed(st) and not bool(rt.get("patrols_recalled", false)):
		rt["patrols_recalled"] = true
		_recall_patrols(game)
		_sync(st, rt)
	if not bool(st.ward_seen) and _inside(_player_pos(game)):
		_enter(game, st, rt)
	_animate(st, rt, dt)
	_step_pools(game, st, rt, dt)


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
	if _near(p, CELLAR_USE):
		return _cellar_prompt(game, st, rt, use)
	if not bool(st.ward_done):
		for i in LAMP_X.size():
			if not _snuffed(st, i) and _near(p, _lamp_pos(i), 2.0):
				return _lamp_prompt(game, st, rt, i, use)
		if not bool(st.ward_globe) and _near(p, GLOBE_USE, 2.4):
			if _account_filed(st):
				return "THE WATCH-GLOBE  •  DRAWN EAST TOWARD THE SQUARE"
			return _globe_prompt(game, st, rt, use)
	if not st.ward_roof and (not st.ward_done or not st.get("arsenal_done", false)) and _near(p, WINCH_POS, 2.4):
		return _winch_prompt(game, st, rt, use)
	if not bool(st.ward_secret) and _near(p, SECRET_POS, 2.4):
		return _secret_prompt(game, st, rt, use)
	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("ward_done", false)):
		return {"text": "NEIGHBOURS SAFE  •  RETURN EAST", "target": ENTRY}
	if not bool(st.get("ward_witness", false)):
		return {"text": "SECURE THE WITNESS LIST  •  WEST CELLAR", "target": CELLAR_USE}
	if _route_ready(st):
		return {"text": "SEND THE NEIGHBOURS ACROSS", "target": CELLAR_USE}
	if not _lamps_all(st):
		return {"text": "SNUFF THE LANE LAMPS  •  OR THE ROOFS", "target": _first_lamp(st)}
	if not bool(st.get("ward_globe", false)) and not _account_filed(st):
		return {"text": "TURN THE WATCH-GLOBE'S GAZE", "target": GLOBE_USE}
	return {"text": "LOWER THE ROOF SCREEN  •  EAST ROOFS", "target": WINCH_POS}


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
	for k: String in ["ward_done", "ward_seen", "ward_secret", "ward_witness", "ward_globe", "ward_roof"]:
		st[k] = bool(st[k])
	if not str(st.get("ward_method", "")) in ["roof", "lights"]:
		st["ward_method"] = ""
	var clean: Array = []
	var raw: Variant = st.get("ward_lamps")
	if raw is Array:
		for v: Variant in raw:
			var i := int(v)
			if i >= 0 and i < LAMP_X.size() and not clean.has(i):
				clean.append(i)
	st["ward_lamps"] = clean
	if bool(st.ward_done):
		st.ward_witness = true
		if str(st.ward_method).is_empty():
			st.ward_method = "roof" if bool(st.ward_roof) else "lights"
		if str(st.ward_method) == "roof":
			st.ward_roof = true


static func _snuffed(st: Dictionary, i: int) -> bool:
	return (st.get("ward_lamps") as Array).has(i)


static func _lamps_all(st: Dictionary) -> bool:
	return (st.get("ward_lamps") as Array).size() >= LAMP_X.size()


static func _account_filed(st: Dictionary) -> bool:
	return str(st.get("account_choice", "")) == "file"


static func _recall_patrols(game) -> void:
	if game == null or not (game.get("enemies") is Array):
		return
	for e: Variant in game.enemies:
		if is_instance_valid(e) and e is CharacterBody3D:
			var id := str((e as Node).get_meta("id", ""))
			if id.begins_with("ward_watch_patrol_"):
				(e as Node).set_meta("dormant", true)
				(e as Node3D).visible = false
				(e as CharacterBody3D).collision_layer = 0


static func _route_ready(st: Dictionary) -> bool:
	return bool(st.get("ward_roof", false)) or ((bool(st.get("ward_globe", false)) or _account_filed(st)) and _lamps_all(st))


static func _lamp_pos(i: int) -> Vector3:
	return Vector3(LAMP_X[i], 0.0, LAMP_Z)


static func _first_lamp(st: Dictionary) -> Vector3:
	for i in LAMP_X.size():
		if not _snuffed(st, i):
			return _lamp_pos(i)
	return GLOBE_USE


static func _read_phase(st: Dictionary, rt: Dictionary) -> void:
	var ph := -1.0
	var v: Variant = st.get("watch_phase")
	if v is float or v is int:
		ph = clampf(float(v), 0.0, 1.0)
	if ph < 0.0:
		ph = fmod(float(rt.time), 24.0) / 24.0
	rt.phase = ph
	rt.curfew = ph >= 0.75 and st.get("verdict_choice", "") != "seal"


static func _mode(game) -> String:
	var c := str(_level(game, "ch14_flesh").get("core_choice", ""))
	return c if c in ["blind", "key"] else "key"


static func _level(game, id: String) -> Dictionary:
	var states: Variant = game.get("level_states") if game != null else null
	if states is Dictionary and (states as Dictionary).get(id) is Dictionary:
		return (states as Dictionary)[id]
	return {}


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


static func _say(game, speaker: String, line: String, seconds: float, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


# =============================================================================
# Story beats
# =============================================================================

static func _enter(game, st: Dictionary, rt: Dictionary) -> void:
	st.ward_seen = true
	game._sound_at("valve_breath", GLOBE_TOP, 0.7)
	var blind := str(rt.mode) == "blind"
	var body := "Lamplighters' Lane, west ward. Coil Lane to anyone born on it. Two close terraces of sooty brick run the length of it, gable against gable, and between them the street is a channel of gaslight and fog. The City is under curfew. A watch-globe turns slowly on its pole at the lane's middle, sweeping its gaze one way and then the other."
	if blind:
		body += " Tonight the City is blind — I made it blind — so the Watch has put soldiers in the lane instead of eyes. Two of them walk it with lanterns, back and forth, and every twenty-four seconds the curfew sweep makes their light reach further. At the west end a cellar door is shut tight. Behind it, neighbours."
	else:
		body += " Tonight every lamp-post up here rents an eye, and every one of them slides off me like water. But it won't slide off them. In the cellar at the west end there are lamplighters and their families, and to the eyes they are as bright as the lamps. They cannot cross in the light."
	body += " There are two ways to make a dark lane: snuff the lamps and turn the globe aside, or go over the rooftops and lower the old watch-awnings. First, the list."
	game._story_event("ward_arrival", "LAMPLIGHTERS' LANE", body, "LAMPLIGHTERS' LANE  •  JOURNAL")


static func _cellar_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.ward_done):
		return "THE CELLAR DOOR  •  SHUT  •  THE LANE IS QUIET"
	if not bool(st.ward_witness):
		if use:
			_secure_witness(game, st, rt)
			return ""
		return "[ E ] SECURE THE WITNESS LIST"
	if _route_ready(st):
		if use:
			_send_neighbours(game, st, rt)
			return ""
		return "[ E ] SEND THE NEIGHBOURS ACROSS"
	return "[ E ] THE NEIGHBOURS ARE WAITING  •  OPEN A DARK WAY"


static func _secure_witness(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.ward_witness):
		return
	st.ward_witness = true
	game._sound_at("pickup", CELLAR_USE + Vector3.UP, 0.85)
	var body := "The eldest lamplighter handed me the witness list, wrapped in oilcloth. Forty-two names. One saw the ladder go up on Coil Lane. One heard a child cry through an open window. Someone had gone back over the page to dot every i."
	body += " I asked if they knew the Watch would keep the list. The old man turned it over. Forty-two signatures on the back."
	game._story_event("ward_witness", "THE WITNESS LIST", body, "THE WITNESS LIST  •  SECURED")
	if str(rt.mode) == "blind":
		_say(game, "THE ELDEST LAMPLIGHTER", "We kept it lit for thirty years. Now we'd like to leave in the dark, if it's all the same.", 4.4, AMBER)
	else:
		_say(game, "THE ELDEST LAMPLIGHTER", "The eyes will see us the second we step out. You walk unseen. We don't.", 4.4, AMBER)


static func _lamp_prompt(game, st: Dictionary, rt: Dictionary, i: int, use: bool) -> String:
	if use:
		_snuff_lamp(game, st, rt, i)
		return ""
	return "[ E ] SNUFF THE GASLAMP"


static func _snuff_lamp(game, st: Dictionary, rt: Dictionary, i: int) -> void:
	if _snuffed(st, i):
		return
	(st.ward_lamps as Array).append(i)
	_sync(st, rt)
	game._sound_at("quench_hiss", _lamp_pos(i) + Vector3(0, 3.4, 0), 0.8)
	var left: int = LAMP_X.size() - int((st.ward_lamps as Array).size())
	if left > 0:
		game._message("GASLAMP SNUFFED  •  %d TO GO" % left, 2.2)
	elif bool(st.ward_globe) or _account_filed(st):
		game._message("THE LANE IS DARK  •  RETURN TO THE CELLAR", 3.4)
	else:
		game._message("THE LANE IS DARK  •  TURN THE GLOBE ASIDE", 3.2)


static func _globe_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.ward_globe):
		return "THE WATCH-GLOBE  •  GAZE TURNED ASIDE"
	if use:
		_turn_globe(game, st, rt)
		return ""
	return "[ E ] TURN THE WATCH-GLOBE ASIDE"


static func _turn_globe(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.ward_globe):
		return
	st.ward_globe = true
	_sync(st, rt)
	game._sound_at("key_turn", GLOBE_TOP, 1.0)
	if _lamps_all(st):
		game._message("THE LANE IS DARK  •  RETURN TO THE CELLAR", 3.4)
	else:
		game._message("THE GLOBE'S GAZE IS TURNED  •  SNUFF THE LAMPS", 3.2)


static func _winch_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.ward_roof):
		return "THE ROOF WINCH  •  THE AWNINGS ARE DOWN"
	if use:
		_lower_screen(game, st, rt)
		return ""
	return "[ E ] WINCH THE AWNINGS DOWN"


static func _lower_screen(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.ward_roof):
		return
	st.ward_roof = true
	_sync(st, rt)
	game._sound_at("iron_release", WINCH_POS + Vector3.UP * 0.6, 1.0)
	_banner(game, "THE WATCH-AWNINGS LOWER OVER THE LANE", BRASS)
	var body := "The winch on the roof was greased by somebody who expected to need it. The old watch-awnings came down over the lane in one long breath of canvas, the lamplighters' summer sail, stitched to keep the rain off the wares and the eyes off the walkers. From up here the lane went quiet and hidden, a tunnel of shadow between two brick rows."
	if not st.ward_done:
		body += " Below me the neighbours can walk under it all the way to the hub. I only need to tell them it's time."
	game._story_event("ward_roof", "THE WATCH-AWNINGS", body, "THE WATCH-AWNINGS  •  LOWERED")


static func _send_neighbours(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.ward_done):
		return
	st.ward_done = true
	st.ward_method = "roof" if bool(st.ward_roof) else "lights"
	_sync(st, rt)
	var blind := str(rt.mode) == "blind"
	var roof := str(st.ward_method) == "roof"
	var body := ""
	if roof:
		body = "I came down by the fire escape and knocked twice on the cellar door. They came out in a line, the eldest lamplighter first, and crossed the lane under the awnings, and no one ran and no one was left behind. The witness list rode under my coat. At the hub they turned once to look back at the dark lane, and then they were through, and the ward was only brick and gaslight again."
	else:
		body = "One by one I put the lamps out, and last of all I turned the watch-globe so its gaze lay on the blank north wall. The lane filled with shadow the way a basin fills with water. Then I knocked on the cellar door and they came out in a line, the eldest lamplighter first, and crossed in the dark without a sound, and the witness list rode under my coat. No eye saw them. No lantern found them."
	if blind:
		body += " The two soldiers were at the far end of the lane when it happened, their lanterns swinging, looking for a light that never came. By the time they turned, the door was shut on an empty cellar and the list was gone."
	else:
		body += " Every rented eye in the lane watched an empty street, and never knew why. That is the kind of blindness I can live with."
	body += " Humane, my master would have called it. No one died tonight. The names stay names, and the people keep walking."
	game._story_event("ward_send", "THE LANE EMPTIES", body, "THE NEIGHBOURS ARE ACROSS  •  THE LIST IS SECURED")
	_banner(game, "THE NEIGHBOURS ARE SAFELY ACROSS", AMBER)
	game._message("THE WITNESS LIST IS SECURED  •  RETURN EAST", 4.5)


static func _secret_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if int(game.flasks) >= 5:
		return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
	if use:
		_claim_secret(game, st, rt)
	return "[ E ] OPEN THE LAMPLIGHTER'S CACHE"


static func _claim_secret(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.ward_secret):
		return
	st.ward_secret = true
	_sync(st, rt)
	game.mana = mini(int(game.max_mana), int(game.mana) + 40)
	game.flasks = mini(5, int(game.flasks) + 1)
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	game._sound_at("pickup", SECRET_POS + Vector3.UP * 0.4, 1.0)
	_banner(game, "A LAMPLIGHTER'S CACHE  •  +1 FLASK", GAS)
	game._story_event("ward_secret", "A LAMPLIGHTER'S CACHE", "Behind a loose brick in the rooftop chimney: a flask and a twist of spare wick, and a tin of matches dry as a prayer. A lamplighter's go-bag, left against the night the lane went dark. That night has come, and someone left it for whoever would carry the light out.", "SECRET  •  A LAMPLIGHTER'S CACHE")


# =============================================================================
# Runtime visuals
# =============================================================================

# The patrol opens the gas twice during the six-second sweep. The lamps
# mark their own reach. A snuffed lamp leaves a hole all the way across.
static func _build_pools(rt: Dictionary) -> void:
	var pools := Node3D.new()
	rt.holder.add_child(pools)
	rt.pools = pools
	rt.warned = 0.0
	pools.visible = false
	var shaft := _mat(GAS, .85, .085)
	for lamp in rt.lamps:
		var foot := _lamp_pos(lamp.idx)
		var pool := Node3D.new()
		pools.add_child(pool)
		pool.position = foot
		lamp.pool = pool
		Rings._ring(pool, Vector3.UP * .07, GAS_REACH, rt.mats.gas, .045)
		lamp.shutter = Rings._ring(pool, Vector3.UP * .09, GAS_REACH, rt.mats.eye, .055)
		lamp.shaft = L.cone(pool, "gas_light", Vector3.UP * 1.82, GAS_REACH, .18, 3.55, shaft, 32)
		lamp.glare = _omni(pool, Vector3.UP * 1.6, GAS, 2., 5.)


static func _step_pools(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	if not rt.has("pools"):
		return
	# A reload late in the warning skips that stroke. Never give the
	# lamps a reason to find someone the foot patrol hasn't seen.
	# The city bell at 16.8 seconds announces the first stroke at 18.
	var seconds := float(rt.phase) * 24.
	var beat := seconds - (22.2 if seconds >= 21. else 18.)
	var patrol: Array = []
	if beat >= -1.2 and beat <= .65 and _inside(game.player.position) and st.get("verdict_choice", "") != "seal":
		for enemy in game.enemies:
			if str(enemy.get_meta("id")).begins_with("ward_watch_patrol_") and enemy.get_meta("sensed_time", 0.) > 0.:
				patrol.append(enemy)
	if patrol.is_empty() or st.ward_globe or st.ward_roof or st.ward_done or _account_filed(st) or _lamps_all(st):
		rt.pools.visible = false
		rt.warned = 0.
		return
	var flare := beat >= 0.
	if not rt.pools.visible:
		if beat > -1.:
			return
		game._sound_at("valve_breath", GLOBE_USE + Vector3.UP, 1.3)
		game._message("CURFEW  •  TREAD SOFTLY OR LEAVE THE LIGHT", 1.5)
		rt.pools.visible = true
	var strike: bool = flare and rt.warned >= .95
	if not flare:
		rt.warned += dt
	elif rt.warned > 0.:
		rt.warned = 0.
		game._sound_at("quench_hiss", GLOBE_USE + Vector3.UP, .75)
	for lamp in rt.lamps:
		lamp.pool.visible = not _snuffed(st, lamp.idx)
		if not lamp.pool.visible:
			continue
		lamp.shutter.position.y = .09 + 2.9 * smoothstep(0., .65, beat)
		lamp.shutter.scale = Vector3.ONE * clampf(absf(beat) / 1.2, .06, 1.)
		lamp.shaft.visible = flare
		lamp.glare.light_energy = 6. if flare and not game.settings.get("reduced_effects", false) else 1.6
		if not strike:
			continue
		var at := _lamp_pos(lamp.idx)
		if not game._careful_now and game.player.position.distance_to(at) <= GAS_REACH:
			game._hurt(10, at, GAS, null, 1)
		for guard in patrol:
			if guard.position.distance_to(at) <= GAS_REACH:
				Combat._stagger(guard, 1.5)
				game._damage_enemy(guard, 45, false)


static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var phase := float(rt.phase)
	var curfew := bool(rt.curfew)
	var filed := _account_filed(st)
	var turned := bool(st.get("ward_globe", false)) or filed

	# The Watch-Globe sweeps its gaze across the lane once every cycle; the
	# curfew sweep makes it glare. Turned, it holds its gaze on the blank wall;
	# when the authors' account is filed, it swings east toward the square.
	var globe: Node3D = rt.get("globe")
	if is_instance_valid(globe):
		var a := -1.25 + 2.5 * phase
		globe.rotation.y = PI * 1.02 if bool(st.get("ward_globe", false)) else (-PI * 0.5 if filed else a)
	var sweep: SpotLight3D = rt.get("sweep")
	if is_instance_valid(sweep):
		sweep.light_energy = 0.0 if turned else (2.6 if curfew else 0.7)
	var glight: OmniLight3D = rt.get("globe_light")
	if is_instance_valid(glight):
		glight.light_energy = 0.0 if bool(st.get("ward_globe", false)) else (0.35 if filed else (2.6 if curfew else 1.3))

	# Gaslamps breathe faintly with the sweep; snuffed ones stay dark (in _sync).
	var flick := 0.5 - 0.5 * cos(TAU * phase)
	for lam: Variant in rt.get("lamps", []):
		if lam is Dictionary and not _snuffed(st, int(lam.get("idx", 0))):
			var light: OmniLight3D = lam.get("light")
			if is_instance_valid(light):
				light.light_energy = 1.3 + 0.5 * flick


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	for lam: Variant in rt.get("lamps", []):
		if not lam is Dictionary:
			continue
		var idx := int(lam.get("idx", 0))
		var snuffed := _snuffed(st, idx)
		var light: OmniLight3D = lam.get("light")
		if is_instance_valid(light):
			light.light_energy = 0.0 if snuffed else 1.6
		var flame: MeshInstance3D = lam.get("flame")
		if is_instance_valid(flame):
			flame.material_override = m.snuff if snuffed else (lam.get("lit_mat") as Material)
		var label: Label3D = lam.get("label")
		if is_instance_valid(label):
			label.text = "LAMP  •  DARK" if snuffed else "LAMP"
	var glabel: Label3D = rt.get("globe_label")
	if is_instance_valid(glabel):
		glabel.text = "WATCH-GLOBE  •  TURNED" if bool(st.get("ward_globe", false)) else ("WATCH-GLOBE  •  DRAWN EAST" if _account_filed(st) else "THE WATCH-GLOBE")
	var winch: Node3D = rt.get("winch")
	if is_instance_valid(winch):
		winch.rotation = Vector3(winch.rotation.x, winch.rotation.y, 1.4 if bool(st.get("ward_roof", false)) else 0.0)
	var wlabel: Label3D = rt.get("winch_label")
	if is_instance_valid(wlabel):
		wlabel.text = "AWNINGS  •  DOWN" if bool(st.get("ward_roof", false)) else "ROOF WINCH"
	var screen: Node3D = rt.get("screen")
	if is_instance_valid(screen):
		screen.visible = bool(st.get("ward_roof", false))
	var secret: Node3D = rt.get("secret_node")
	if is_instance_valid(secret):
		secret.visible = not bool(st.get("ward_secret", false))
	var slight: OmniLight3D = rt.get("secret_light")
	if is_instance_valid(slight):
		slight.light_energy = 0.0 if bool(st.get("ward_secret", false)) else 2.4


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
		"floor": gm.get("floor", _mat(Color("6b5a55"))),
		"wall": gm.get("basalt", _mat(Color("3a3236"))),
		"brick": _mat(BRICK, 0.0, 1.0, 0.0, 0.9),
		"slate": _mat(SLATE, 0.0, 1.0, 0.0, 0.8),
		"soot": gm.get("dark", _mat(Color("2e2a2e"))),
		"brass": gm.get("brass", _mat(BRASS, 0.0, 1.0, 0.8, 0.3)),
		"iron": gm.get("iron", _mat(IRON, 0.0, 1.0, 0.8, 0.45)),
		"timber": gm.get("timber", _mat(Color("7a5c44"))),
		"gas": _mat(GAS, 1.8),
		"eye": _mat(EYE, 1.6),
		"snuff": _mat(Color("3a3438"), 0.0, 1.0, 0.0, 0.9),
		"watch": _mat(WATCH, 0.6),
		"awning": _mat(Color("4a3a30"), 0.0, 1.0, 0.0, 0.85),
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


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 40) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.rotation.y = rot_y
	lb.font_size = size
	lb.pixel_size = 0.006
	lb.modulate = color
	lb.outline_size = 8
	parent.add_child(lb)
	return lb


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


# =============================================================================
# Builders — shell, terraces, lamps, globe, roof, cellar, props, enemies
# =============================================================================

static func _build_shell(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var cx := (X_MIN + X_MAX) * 0.5
	var cz := (Z_MIN + Z_MAX) * 0.5
	var xl := X_MAX - X_MIN
	var zl := Z_MAX - Z_MIN

	L.slab(holder, "ward_floor", Rect2(X_MIN, Z_MIN, xl, zl), FLOOR_Y, m.floor, 0.6)

	# Enclosing walls. The east wall carries the opening to the hub (open sky
	# above; the ward has no roof).
	L.box(holder, "west_wall", Vector3(X_MIN + 0.25, WALL_H * 0.5, cz), Vector3(0.5, WALL_H, zl), m.wall)
	L.box(holder, "north_wall", Vector3(cx, WALL_H * 0.5, Z_MIN + 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	L.box(holder, "south_wall", Vector3(cx, WALL_H * 0.5, Z_MAX - 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	var leaf_z := (Z_MAX - DOOR_HALF)  # 12.5, the solid leaves either side of the opening
	L.box(holder, "east_north", Vector3(X_MAX - 0.25, WALL_H * 0.5, -(DOOR_HALF + leaf_z * 0.5)), Vector3(0.5, WALL_H, leaf_z), m.wall)
	L.box(holder, "east_south", Vector3(X_MAX - 0.25, WALL_H * 0.5, DOOR_HALF + leaf_z * 0.5), Vector3(0.5, WALL_H, leaf_z), m.wall)
	L.box(holder, "east_lintel", Vector3(X_MAX - 0.25, (DOOR_H + WALL_H) * 0.5, 0.0), Vector3(0.5, WALL_H - DOOR_H, DOOR_HALF * 2.0), m.wall)
	_label(holder, Vector3(X_MAX - 0.55, DOOR_H + 0.7, 0.0), -PI * 0.5, "THE CITY THAT WATCHES  •  WEST WARD", WATCH, 34)


static func _build_terraces(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Two dense rows of gabled tenements frame the lane (z -3..3 open between;
	# the south terrace leaves a 1.5 m gap at z 3..4.5 for the fire escape).
	L.box(holder, "north_terrace", Vector3(-33.0, 2.6, -9.765), Vector3(42.0, 5.2, 12.5), m.brick)
	L.box(holder, "south_terrace", Vector3(-33.0, 2.68, 10.25), Vector3(42.0, 5.36, 11.5), m.brick)

	# Occupied windows are shuttered along the Watch's line of sight.
	for side: float in [-1.0, 1.0]:
		var z := 4.5 if side > 0 else -3.5
		for y: float in [2.55, 5.1]:
			L.box(holder, "eaves", Vector3(-33,y,z), Vector3(41.5,.18,.42), m.timber, false)
		for i in 10:
			var x := -51.0 + i * 4.0
			L.box(holder, "upright", Vector3(x-1.85,2.55,z), Vector3(.17,5.1,.24), m.timber, false)
			L.box(holder, "door", Vector3(x-.68,1.13,z), Vector3(1.48,2.26,.18), m.soot, false)
			L.box(holder, "letter_slot", Vector3(x-.68,1.2,z-side*.12), Vector3(.56,.12,.09), m.brass, false)
			var window := Vector3(x,3.78,z-side*.08)
			L.box(holder, "frame", window, Vector3(2.1,1.9,.18), m.soot, false)
			for pane in [-1,1]:
				var mat: Material = m.gas if (i+pane*side)>0 and i%3 else m.timber
				L.box(holder, "shutter", window+Vector3(.48*pane,0,-side*.12), Vector3(.82,1.56,.09), mat, false)
			L.box(holder, "transom", window+Vector3(0,.25,-side*.2), Vector3(2.12,.1,.12), m.timber, false)
			if i%3 == 1:
				_omni(holder, window-Vector3(0,.3,side*.65), AMBER, .95, 5.0)

	# Gabled rooflines: a row of slate peaks over each terrace, facing the lane.
	for side: float in [-1.0, 1.0]:
		var gz := 5.0 if side > 0.0 else -4.0
		var top := 5.4 if side > 0.0 else 5.2
		for x: float in [-47.0, -38.0, -29.0, -20.0]:
			var peak := L.cone(holder, "terrace_gable", Vector3(x, top + 1.0, gz), 2.2, 0.05, 2.0, m.slate, 4)
			peak.rotation.y = PI * 0.25

	# A couple of non-colliding flying buttresses on the lane-side facades for
	# the Gothic silhouette.
	for side: float in [-1.0, 1.0]:
		for x: float in [-41.5, -21.5]:
			var butt := L.gothic_buttress(holder, Vector3(x, 0.0, side * 4.6), 5.6, 1.4, m.brick, m.soot)
			butt.rotation.y = side * PI * 0.5


static func _build_lamps(holder: Node3D, rt: Dictionary, mode: String) -> void:
	var m: Dictionary = rt.mats
	rt.lamps = []
	var lit_mat: Material = m.eye if mode == "key" else m.gas
	for i in LAMP_X.size():
		var x: float = LAMP_X[i]
		L.cylinder(holder, "gaslamp_post_%d" % i, Vector3(x, 1.7, LAMP_Z), 0.12, 3.4, m.iron, true, 8)
		var head := Node3D.new()
		head.name = "gaslamp_head_%d" % i
		head.position = Vector3(x, 3.5, LAMP_Z)
		holder.add_child(head)
		L.box(head, "lamp_case", Vector3(0, 0, 0), Vector3(0.5, 0.6, 0.5), m.brass, false)
		var flame := L.cylinder(head, "lamp_flame", Vector3(0, 0.42, 0), 0.16, 0.3, lit_mat, false, 10)
		var light := _omni(holder, Vector3(x, 3.6, LAMP_Z), EYE if mode == "key" else AMBER, 1.6, 6.0)
		var label := _label(holder, Vector3(x, 2.2, LAMP_Z + 0.42), 0.0, "LAMP", BRASS, 24)
		rt.lamps.append({
			"idx": i, "x": x, "z": LAMP_Z, "light": light, "flame": flame.get_child(0),
			"lit_mat": lit_mat, "label": label,
		})


static func _build_globe(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	L.cylinder(holder, "globe_pole", Vector3(GLOBE_USE.x, 2.6, GLOBE_USE.z), 0.22, 5.2, m.iron, true, 10)
	var globe := Node3D.new()
	globe.name = "WatchGlobe"
	globe.position = GLOBE_TOP
	holder.add_child(globe)
	rt.globe = globe
	_sphere(globe, "globe_eye", Vector3.ZERO, 0.7, m.eye)
	for i in 4:
		var a := float(i) * PI * 0.5
		L.box(globe, "globe_vane", Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62), Vector3(0.9, 0.1, 0.06), m.brass, false)
	var sweep := SpotLight3D.new()
	sweep.position = Vector3(0, -0.35, 0)
	sweep.light_color = EYE
	sweep.light_energy = 0.7
	sweep.spot_angle = 34.0
	sweep.spot_range = 26.0
	sweep.shadow_enabled = false
	globe.add_child(sweep)
	rt.sweep = sweep
	# Sits above the sweep spotlight so the two lights don't stack in one spot.
	rt.globe_light = _omni(holder, GLOBE_TOP + Vector3(0, 0.6, 0), EYE, 1.3, 8.0)
	rt.globe_label = _label(holder, Vector3(GLOBE_USE.x, 4.0, GLOBE_USE.z + 0.6), 0.0, "THE WATCH-GLOBE", WATCH, 30)


static func _build_roof(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The switchback: two fire-escape stairs with a landing, then the rooftops.
	L.staircase(holder, "stair_low", STAIR_LOW_A, STAIR_LOW_B, 1.65, m.iron, m.iron)
	L.slab(holder, "mid_landing", Rect2(-42, .88, 1.9, 3.53), MID_Y, m.timber, 0.32)
	L.staircase(holder, "stair_high", STAIR_HIGH_A, STAIR_HIGH_B, 1.65, m.iron, m.iron)
	L.slab(holder, "top_landing", Rect2(-52, 2.7, 2, 1.8), ROOF_Y, m.timber, .32)
	L.slab(holder, "roof_walk", Rect2(-52, 4.52, 36, 7.48), ROOF_Y, m.timber, .32)
	L.slab(holder, "escape_landing", Rect2(-25, 2, 2, 2.5), ROOF_Y, m.timber, .32)
	L.staircase(holder, "fire_escape", FIRE_A, FIRE_B, 1.7, m.iron, m.iron)

	# The winch that lowers the watch-awnings.
	var winch := Node3D.new()
	winch.name = "roof_winch"
	winch.position = WINCH_POS
	holder.add_child(winch)
	rt.winch = winch
	L.cylinder(winch, "winch_drum", Vector3(0, 0.22, 0), 0.36, 0.5, m.brass, false, 12)
	L.cylinder(winch, "winch_crank", Vector3(0.52, 0.3, 0), 0.05, 0.7, m.iron, false, 8)
	for sx: float in [-0.4, 0.4]:
		L.box(winch, "winch_post", Vector3(sx, 0.5, 0), Vector3(0.12, 1.0, 0.12), m.iron, false)
	rt.winch_label = _label(holder, WINCH_POS + Vector3(0, 1.1, 0), 0.0, "ROOF WINCH", BRASS, 26)
	Signs.board(rt.winch_label, -PI * .5, m, {"room": "AWNINGS  •  DOWN", "post": 1.1, "glow": true})
	# The watch-awnings, hidden until lowered.
	var screen := Node3D.new()
	screen.name = "watch_awning"
	screen.visible = false
	holder.add_child(screen)
	rt.screen = screen
	for sx: float in [-42.0, -30.0, -18.0]:
		L.box(screen, "awning_panel", Vector3(sx, 4.3, 0.0), Vector3(11.0, 0.14, 6.0), m.awning, false)

	# The lamplighter's cache in a rooftop chimney.
	var secret := Node3D.new()
	secret.name = "LamplighterCache"
	secret.position = SECRET_POS
	holder.add_child(secret)
	rt.secret_node = secret
	L.box(secret, "cache_body", Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.7), m.soot)
	L.box(secret, "cache_lid", Vector3(0, 0.62, 0), Vector3(0.96, 0.1, 0.76), m.brass, false)
	rt.secret_light = _omni(holder, SECRET_POS + Vector3(0, 1.0, 0), GAS, 2.4, 5.0)


static func _build_cellar(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# A recessed cellar door on the west wall, under the lamplighters' sign.
	L.box(holder, "cellar_recess", Vector3(X_MIN + 0.7, 1.3, 0.0), Vector3(0.52, 2.6, 2.2), m.soot, false)
	L.box(holder, "cellar_door", Vector3(X_MIN + 0.9, 1.15, 0.0), Vector3(0.3, 2.2, 1.6), m.timber, false)
	L.cylinder(holder, "cellar_lamp", Vector3(X_MIN + 1.10, 2.43, 0.0), 0.16, 0.3, m.gas, false, 10)
	_omni(holder, Vector3(X_MIN + 1.95, 2.4, 0.0), AMBER, 1.65, 5.0)
	var sign := _label(holder, Vector3(X_MIN + 0.56, 3.1, 0.0), PI * 0.5, "LAMPLIGHTERS' CELLAR", AMBER, 28)
	Signs.board(sign, PI * 0.5, m, {"glow": true})


static func _build_props(game, holder: Node3D, rt: Dictionary, st: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# A few crates and barrels along the lane for cover and scale.
	for i in 3:
		L.box(holder, "lane_crate", Vector3(-44.0 + i * 6.0, 0.45, -1.6), Vector3(0.9, 0.9, 0.9), m.timber)
		L.cylinder(holder, "lane_barrel", Vector3(-46.0 + i * 7.0, 0.55, -1.8), 0.4, 1.1, m.soot, true, 8)
	# Pickups for the road.
	game._pickup(Vector3(-14.0, 0.6, 1.9), "mana", "ward_mana_0")
	game._pickup(Vector3(-37.0, 0.6, -2.45), "green", "ward_green_0")
	game._torch(Vector3(-14.0, 2.2, 4.1))


static func _build_enemies(game, st: Dictionary, mode: String) -> void:
	if mode != "blind" or _account_filed(st):
		return
	for spec: Dictionary in PATROL_SPAWNS:
		game._enemy(spec.pos, false, str(spec.id), false, "stalker")
