extends RefCounted

## CHAPTER XVIII — THE ISLE OF TWO BLADES: the East Cliff Forge of the House of Ash
## (part of ch18_isle).
##
## A windswept mountain swordsmith shrine perched above a crimson maple gorge.
## The parent chapter owns the hub, travel, checkpoints, tributes, music, and
## drives st.gust (wrapping 0..1 every 12 seconds; gale when st.gust >= 0.65).
## This district owns everything strictly inside x 14..56, z -26..10, ground
## floor at y 0, entered from the hub through the clear west doorway at x 14,
## z -12..-4, y 0..5.
##
## SCENIC STAGGERED ASCENT & VERTICAL LAYERS:
##   · Ground (y 0.0)         — Entry Forecourt, Ash-Smith's Chronicle, and the
##                              misty Maple Gorge & Quench Brook (wet safe-fall
##                              basin directly beneath the suspended bridge).
##   · Tier 1 (y 2.4)         — South Maple Terrace holding the South Gale-Louver.
##   · Tier 2 (y 4.6)         — South-East Maple Overlook (with hidden cache),
##                              Suspended Timber & Rope Bridge across the gorge,
##                              and North Overlook holding the North Gale-Louver
##                              and the barred Cliff Shortcut Gate.
##   · Tier 3 (y 6.8 / 8.4)   — Black-Timber Forge Shrine of the House of Ash,
##                              Crucible Anvil clamping the Ashen Half-Blade,
##                              and the Shrine Rafter Gallery (y 8.4).
##
## WIND-POWERED FORGE PUZZLE — TWO PHYSICAL SOLUTIONS:
##   · GALE-BELLOWS ("wind")  — Open both Gale-Louvers (Tier 1 South & Tier 2
##                              North across the suspended bridge). When the
##                              12-second mountain gale hits (st.gust >= 0.65),
##                              twin wind-flues blast the hearth to white-heat,
##                              melting the Crucible Clamp open and shattering
##                              the Ash-Smith Warden's shield.
##   · DROP-HAMMER ("hammer") — Ascend straight to the Forge Shrine, confront
##                              or outmaneuver the Ash-Smith Warden, and release
##                              the poised black-iron Drop-Hammer (pull the
##                              Rafter Gallery winch, shoot the suspended
##                              Tension Pin, or detonate the alchemical cask)
##                              to crack the Crucible Clamp mechanically.
##
## SHORTCUT & SECRET:
##   · CLIFF SHORTCUT         — Barred torii gate atop the north stair (y 4.6);
##                              unbarring it from the east opens a direct two-way
##                              lane between the West Doorway and the Shrine.
##   · MASTER-SMITH'S CACHE   — Hidden lacquered sword-case (st.forge_secret)
##                              tucked behind a maple-draped timber screen on
##                              the South-East Overlook (y 4.6).
##
## State is JSON-safe, every key and entity ID prefixed forge_. Runtime node
## references live in level_root metadata under META_KEY.

const Cloth = preload("res://scripts/cloth.gd")
const Signs = preload("res://scripts/signs.gd")
const L = preload("res://scripts/level_builder.gd")
const Foliage = preload("res://scripts/foliage.gd")

const CHAPTER := "ch18_isle"
const META_KEY := &"isle_forge"

# Strict footprint (all solids & visuals stay inside).
const X_MIN := 14.0
const X_MAX := 56.0
const Z_MIN := -26.0
const Z_MAX := 10.0
const FLOOR_Y := 0.0
const WALL_H := 11.5
const DOOR_Z := -8.0
const DOOR_HALF := 4.0
const DOOR_H := 5.0

# Terrace elevations (safe stepped drops; wet quench brook below bridge).
const TIER1_Y := 2.4
const TIER2_Y := 4.6
const SHRINE_Y := 6.8
const RAFTER_Y := 8.4

# Shared wind-cycle timing (parent drives st.gust 0..1 every 12s; gale >= 0.65).
const GUST_PERIOD := 12.0
const GALE_THRESHOLD := 0.65

# Suspended bridge span (north-south across the Maple Gorge at y 4.6).
const BRIDGE_X := 39.6
const BRIDGE_HALF_W := 1.6
const BRIDGE_Z_SOUTH := 0.5
const BRIDGE_Z_NORTH := -10.5

# Shortcut gate partition at x 31.8 on Tier 2 North.
const SHORTCUT_X := 31.8
const SHORTCUT_Z := -18.5
const SHORTCUT_HALF := 1.7

# Landmarks & interaction positions (every *_USE stands cleanly outside solid meshes).
const WEST_ENTRY := Vector3(14.0, 0.0, DOOR_Z)
const LOG_POS := Vector3(17.8, 0.0, -3.0)
const LOG_USE := Vector3(17.8, 0.0, -4.6)
const LOUVER_S_POS := Vector3(32.0, TIER1_Y, 1.4)
const LOUVER_S_USE := Vector3(32.0, TIER1_Y, 3.0)
const LOUVER_N_POS := Vector3(34.8, TIER2_Y, -11.6)
const LOUVER_N_USE := Vector3(34.8, TIER2_Y, -13.2)
const SHORTCUT_OUT := Vector3(31.0, TIER2_Y, SHORTCUT_Z)
const SHORTCUT_IN := Vector3(33.2, TIER2_Y, SHORTCUT_Z)
const BLADE_POS := Vector3(52.0, SHRINE_Y, -17.8)
const BLADE_USE := Vector3(49.8, SHRINE_Y, -17.8)
const HAMMER_POS := Vector3(53.8, RAFTER_Y, -12.6)
const HAMMER_USE := Vector3(52.2, RAFTER_Y, -12.6)
const PIN_POS := Vector3(52.0, 9.5, -15.6)
const SECRET_POS := Vector3(53.6, TIER2_Y, 7.6)
const SECRET_USE := Vector3(52.2, TIER2_Y, 7.0)

# Guarded staircases (gentle 17..20 deg two-way slopes).
const STAIR_1_A := Vector3(19.0, FLOOR_Y, 6.4)
const STAIR_1_B := Vector3(26.5, TIER1_Y, 6.4)
const STAIR_2_A := Vector3(37.0, TIER1_Y, 7.0)
const STAIR_2_B := Vector3(43.5, TIER2_Y, 7.0)
const STAIR_3_A := Vector3(37.5, TIER2_Y, -21.8)
const STAIR_3_B := Vector3(43.8, SHRINE_Y, -21.8)
const STAIR_4_A := Vector3(45.5, SHRINE_Y, -12.3)
const STAIR_4_B := Vector3(50.3, RAFTER_Y, -12.3)
const SHORTCUT_STAIR_A := Vector3(17.5, FLOOR_Y, SHORTCUT_Z)
const SHORTCUT_STAIR_B := Vector3(30.5, TIER2_Y, SHORTCUT_Z)

# Tactical enemy home positions.
const SENTRY_HOME := Vector3(23.2, 0.05, 1.5)
const RAIDER_HOME := Vector3(31.5, TIER1_Y + 0.05, 5.4)
const ACOLYTE_HOME := Vector3(35.8, TIER1_Y + 0.05, 3.6)
const STALKER_HOME := Vector3(46.2, TIER2_Y + 0.05, 3.2)
const WATCH_HOME := Vector3(34.8, TIER2_Y + 0.05, -15.5)
const WARDEN_HOME := Vector3(48.0, SHRINE_Y + 0.05, -17.0)

const WARDEN_ID := "forge_warden"
const CASK_ID := "forge_shrine_cask"
const REACH := 2.2

# Palette: charred black cedar, ash-vermilion lacquer, slate, crimson maple, ember gold, damascus steel.
const TIMBER_C := Color("1f1b1d")
const LACQUER_C := Color("942621")
const SLATE_C := Color("343942")
const STONE_C := Color("494d54")
const MOSS_C := Color("364a38")
const MAPLE_A := Color("c42923")
const MAPLE_B := Color("de4e26")
const MAPLE_C := Color("7a191b")
const IRON_C := Color("2b2f36")
const BRONZE_C := Color("b48c4c")
const LANTERN_C := Color("ffcf80")
const EMBER_C := Color("ff8224")
const BLADE_C := Color("dce9f8")
const WATER_C := Color("274954")


# =============================================================================
# Public RefCounted API
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"forge_done": false,
		"forge_secret": false,
		"forge_seen": false,
		"forge_method": "",
		"forge_louver_s": false,
		"forge_louver_n": false,
		"forge_gale_fired": false,
		"forge_hammer": false,
		"forge_unlocked": false,
		"forge_shortcut": false,
		"forge_log_read": false,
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
	holder.name = "IsleForge"
	root.add_child(holder)
	var rt := {
		"holder": holder,
		"time": 0.0,
		"gust": 0.0,
		"gale": false,
		"was_gale": false,
		"wheel_angle": 0.0,
		"mats": _make_mats(game),
		"banners": [],
		"chimes": [],
		"flames": [],
		"louver_nodes": {},
		"bridge_planks": [],
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_gorge_and_forecourt(game, holder, rt)
	_build_south_terraces(holder, rt)
	_build_suspended_bridge(holder, rt)
	_build_north_overlook(holder, rt)
	_build_forge_shrine(holder, rt)
	_build_props(game, holder, rt)
	_build_enemies(game, st, rt)
	_read_gust(st, rt)
	rt.was_gale = bool(rt.gale)
	_sync(game, st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	_read_gust(st, rt)

	var p := _player_pos(game)
	if not bool(st.forge_seen) and _inside(p):
		_enter(game, st)

	# Route A: once both Gale-Louvers are open, the next gale (>= 0.65) blasts the forge open.
	if not bool(st.forge_gale_fired) and bool(st.forge_louver_s) and bool(st.forge_louver_n) and bool(rt.gale):
		_fire_gale_bellows(game, st, rt)

	# Route B physical triggers: bolt hitting Tension Pin or alchemical cask detonation snaps the chain.
	if not bool(st.forge_hammer):
		_check_pin_bolts(game, st, rt)
		if (st.get("broken", []) as Array).has(CASK_ID):
			_drop_hammer(game, st, rt, "cask")

	_step_wind(game, rt, p, dt)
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
	_read_gust(st, rt)
	var p := _player_pos(game)
	if not _inside(p, 1.0):
		return ""

	# Primary objective: Crucible Anvil & Ashen Half-Blade.
	if _near(p, BLADE_USE, 2.4) or _near(p, BLADE_POS, 2.5):
		return _blade_prompt(game, st, rt, use)

	# Route B: Forging Drop-Hammer Release Winch on the Rafter Gallery.
	if not bool(st.forge_hammer) and (_near(p, HAMMER_USE, 2.3) or _near(p, HAMMER_POS, 2.4)):
		return _hammer_prompt(game, st, rt, use)

	# One-sided Cliff Shortcut Gate at x 31.8, z -18.5.
	if not bool(st.forge_shortcut):
		if p.x >= SHORTCUT_X and _near(p, SHORTCUT_IN, 2.2):
			return _shortcut_in_prompt(game, st, rt, use)
		if p.x < SHORTCUT_X and _near(p, SHORTCUT_OUT, 2.1):
			return _shortcut_out_prompt(game, use)

	# Route A: South and North Gale-Louvers.
	if not bool(st.forge_louver_s) and (_near(p, LOUVER_S_USE, REACH) or _near(p, LOUVER_S_POS, 2.5)):
		return _louver_prompt(game, st, rt, "s", use)
	if not bool(st.forge_louver_n) and (_near(p, LOUVER_N_USE, REACH) or _near(p, LOUVER_N_POS, 2.5)):
		return _louver_prompt(game, st, rt, "n", use)

	# Optional hidden Master-Smith's Cache on the South-East Overlook.
	if not bool(st.forge_secret) and (_near(p, SECRET_USE, 2.3) or _near(p, SECRET_POS, 2.4)):
		return _secret_prompt(game, st, rt, use)

	# Ash-Smith's Chronicle near the west entry.
	if _near(p, LOG_USE, 2.2) or _near(p, LOG_POS, 2.3):
		return _log_prompt(game, st, use)

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("forge_done", false)):
		return {"text": "ASHEN HALF-BLADE WON  •  RETURN WEST", "target": WEST_ENTRY}
	var unlocked := bool(st.get("forge_unlocked", false)) or bool(st.get("forge_gale_fired", false)) or bool(st.get("forge_hammer", false))
	if unlocked:
		return {"text": "CLAIM THE ASHEN HALF-BLADE", "target": BLADE_USE}
	var ls := bool(st.get("forge_louver_s", false))
	var ln := bool(st.get("forge_louver_n", false))
	if ls and ln:
		return {"text": "LOUVERS OPEN  •  WAIT FOR THE GALE", "target": BLADE_USE}
	if ls and not ln:
		return {"text": "OPEN NORTH LOUVER  •  OR DROP HAMMER", "target": LOUVER_N_USE}
	if ln and not ls:
		return {"text": "OPEN SOUTH LOUVER  •  OR DROP HAMMER", "target": LOUVER_S_USE}
	if not bool(st.get("forge_seen", false)):
		return {"text": "ENTER THE EAST CLIFF FORGE", "target": WEST_ENTRY}
	return {"text": "OPEN GALE-LOUVERS  •  OR DROP HAMMER", "target": LOUVER_S_USE}


static func status(st: Dictionary) -> String:
	if bool(st.get("forge_done", false)):
		return "ASHEN HALF-BLADE  •  TAKEN"
	if bool(st.get("forge_unlocked", false)):
		return "CRUCIBLE OPEN  •  CLAIM THE BLADE"
	var count := int(bool(st.get("forge_louver_s", false))) + int(bool(st.get("forge_louver_n", false)))
	if count > 0:
		return "GALE-LOUVERS  %d/2" % count
	return "EAST CLIFF FORGE  •  HOUSE OF ASH"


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
# State hygiene, wind reading & spatial helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k]
	for k: String in ["dead", "taken", "broken"]:
		if not st.get(k) is Array:
			st[k] = []
	for k: String in [
		"forge_done", "forge_secret", "forge_seen",
		"forge_louver_s", "forge_louver_n", "forge_gale_fired",
		"forge_hammer", "forge_unlocked", "forge_shortcut", "forge_log_read",
	]:
		st[k] = _flag(st[k])
	if bool(st.forge_gale_fired) or bool(st.forge_hammer) or bool(st.forge_done):
		st.forge_unlocked = true
	if not str(st.get("forge_method", "")) in ["wind", "hammer", "both"]:
		st["forge_method"] = ""
	if bool(st.forge_done) and str(st.forge_method).is_empty():
		if bool(st.forge_gale_fired) and bool(st.forge_hammer):
			st.forge_method = "both"
		elif bool(st.forge_hammer):
			st.forge_method = "hammer"
		else:
			st.forge_method = "wind"


static func _flag(v: Variant) -> bool:
	match typeof(v):
		TYPE_BOOL:
			return v
		TYPE_INT:
			return v != 0
		TYPE_FLOAT:
			return not is_zero_approx(float(v))
		TYPE_STRING:
			return v != "" and v != "false" and v != "0"
	return false


static func _read_gust(st: Dictionary, rt: Dictionary) -> void:
	var g := -1.0
	var v: Variant = st.get("gust")
	if v is float or v is int:
		g = fposmod(float(v), 1.0)
	if g < 0.0:
		g = fposmod(float(rt.time) / GUST_PERIOD, 1.0)
	rt.gust = g
	rt.gale = g >= GALE_THRESHOLD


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


static func _inside(p: Vector3, margin := 0.0) -> bool:
	return (
		p.x >= X_MIN - margin and p.x <= X_MAX + margin
		and p.z >= Z_MIN - margin and p.z <= Z_MAX + margin
		and p.y >= FLOOR_Y - 1.5 and p.y <= WALL_H + 3.0
	)


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.3


# =============================================================================
# Interactions & systemic puzzle resolution
# =============================================================================

static func _enter(game, st: Dictionary) -> void:
	st.forge_seen = true
	_sound(game, "wind_gust", Vector3(26.0, 3.0, -6.0), 0.92)
	_story(game, "forge_enter", "EAST CLIFF FORGE OF THE HOUSE OF ASH",
		"Through the charred cedar gate rises the cliff forge of the House of Ash. Crimson maples lean over a misty quench brook while a rope-hung timber bridge sways between terraced crags. High on the northeast bluff sits the black-timber swordsmith shrine, its iron gale-wheel waiting to catch the twelve-second mountain squall.",
		"EAST CLIFF FORGE  •  SEEK THE ASHEN HALF-BLADE")


static func _log_prompt(game, st: Dictionary, use: bool) -> String:
	if use:
		st.forge_log_read = true
		_sound(game, "pickup", LOG_POS + Vector3.UP, 0.88)
		_story(game, "forge_log", "THE ASH-SMITH'S CHRONICLE",
			"Cut into blackened cedar beside the threshold lantern: 'The Ash House half of the sundered blade rests locked in the Crucible Clamp atop the shrine. Two ways part its iron jaws: unpin both Gale-Louvers — south on the maple terrace and north beyond the rope bridge — so the mountain gale roars down the flues, or climb to the shrine rafters and drop the forging hammer straight onto the lock.'",
			"CHRONICLE  •  GALE-LOUVERS OR DROP-HAMMER")
		return ""
	return "[ E ] READ THE ASH-SMITH'S CHRONICLE"


static func _louver_prompt(game, st: Dictionary, rt: Dictionary, side: String, use: bool) -> String:
	var key := "forge_louver_" + side
	if bool(st.get(key, false)):
		return ""
	if use:
		_open_louver(game, st, rt, side)
		return ""
	return "[ E ] OPEN SOUTH GALE-LOUVER" if side == "s" else "[ E ] OPEN NORTH GALE-LOUVER"


static func _open_louver(game, st: Dictionary, rt: Dictionary, side: String) -> void:
	var key := "forge_louver_" + side
	if bool(st.get(key, false)):
		return
	st[key] = true
	var pos := LOUVER_S_POS if side == "s" else LOUVER_N_POS
	_sound(game, "gear_grind", pos + Vector3.UP * 1.4, 0.94)
	_sound(game, "wind_gust", pos + Vector3.UP * 2.0, 1.05)
	_sync(game, st, rt)
	if bool(st.forge_louver_s) and bool(st.forge_louver_n):
		if bool(rt.gale):
			_fire_gale_bellows(game, st, rt)
		else:
			_banner(game, "BOTH GALE-LOUVERS OPEN", BRONZE_C)
			_msg(game, "BOTH LOUVERS OPEN  •  THE NEXT GALE WILL FIRE THE FORGE", 3.6)
	else:
		var other := "NORTH" if side == "s" else "SOUTH"
		_msg(game, "GALE-LOUVER UNPINNED  •  OPEN THE %s LOUVER" % other, 3.2)
	game._on_checkpoint_reached("forge_louver_" + side, "The Cliff Forge")


static func _fire_gale_bellows(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.forge_gale_fired):
		return
	st.forge_gale_fired = true
	st.forge_unlocked = true
	_sync(game, st, rt)
	_sound(game, "wind_gust", BLADE_POS + Vector3.UP * 2.2, 0.85)
	_sound(game, "slag_surge", BLADE_POS + Vector3.UP * 1.2, 1.0)
	_sound(game, "iron_release", BLADE_POS + Vector3.UP * 1.0, 0.92)
	# Systemic combat payoff: white-hot bellows flare breaks the Warden's shield & burns them.
	var warden_ref: Variant = rt.get("warden")
	if is_instance_valid(warden_ref) and game.enemies.has(warden_ref):
		var warden := warden_ref as CharacterBody3D
		warden.set_meta("shield_hp", 0)
		warden.set_meta("has_shield", false)
		warden.set_meta("stagger", 2.0)
		warden.set_meta("hit_flash", 1.0)
		var elem: Variant = warden.get_meta("elemental", null)
		if is_instance_valid(elem) and (elem as Object).has_method("apply_burn"):
			(elem as Object).call("apply_burn", 4.0)
	_banner(game, "GALE-BELLOWS FIRED  •  CRUCIBLE OPEN", EMBER_C)
	_story(game, "forge_gale_fired", "THE GALE-BELLOWS",
		"When the mountain squall struck, both open louvers funnelled the gale down the copper flues straight into the hearth. The great gale-wheel roared, coals flared white-gold, and the heated crucible jaws sprang wide — shearing the iron shield straight off the guard who was waiting there.",
		"THE HEARTH ROARS WHITE-HOT  •  THE CRUCIBLE OPENS")


static func _hammer_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.forge_hammer):
		return ""
	if use:
		_drop_hammer(game, st, rt, "winch")
		return ""
	return "[ E ] RELEASE THE FORGING DROP-HAMMER"


static func _drop_hammer(game, st: Dictionary, rt: Dictionary, via: String) -> void:
	if bool(st.forge_hammer):
		return
	st.forge_hammer = true
	st.forge_unlocked = true
	_sync(game, st, rt)
	_sound(game, "chain_snap", PIN_POS, 0.95)
	_sound(game, "impact_deep", BLADE_POS + Vector3.UP * 0.8, 0.88)
	_sound(game, "quench_hiss", BLADE_POS + Vector3.UP * 0.6, 1.02)
	# Systemic combat payoff: the shockwave staggers and damages the Ash-Smith Warden.
	var warden_ref: Variant = rt.get("warden")
	if is_instance_valid(warden_ref) and game.enemies.has(warden_ref):
		var warden := warden_ref as CharacterBody3D
		warden.set_meta("stagger", 2.5)
		warden.set_meta("hit_flash", 1.0)
		if game.has_method("_damage_enemy"):
			game._damage_enemy(warden, 45, false)
	_banner(game, "DROP-HAMMER STRUCK  •  CRUCIBLE CRACKED", BRONZE_C)
	var lead := "The rafter winch pin snapped back"
	if via == "shot":
		lead = "A clean bolt sheared the suspended tension pin"
	elif via == "cask":
		lead = "The alchemical blast tore the rafter chain loose"
	_story(game, "forge_hammer_dropped", "THE FORGING DROP-HAMMER",
		"%s and the black-iron drop-hammer plunged straight onto the Crucible Clamp. The hardened slag-lock split with a bell-like ring, shaking dust from the cedar rafters and leaving the Ash House half-blade free on the anvil." % lead,
		"CRUCIBLE CLAMP SHATTERED  •  CLAIM THE HALF-BLADE")


static func _check_pin_bolts(game, st: Dictionary, rt: Dictionary) -> void:
	var bolts: Variant = game.get("bolts")
	if not (bolts is Array):
		return
	for bolt: Variant in bolts:
		if not (bolt is Dictionary):
			continue
		var node: Variant = (bolt as Dictionary).get("node")
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var bp := (node as Node3D).global_position
		if bp.distance_to(PIN_POS) < 2.2:
			_drop_hammer(game, st, rt, "shot")
			return


static func _shortcut_out_prompt(game, use: bool) -> String:
	if use:
		_sound(game, "chain_strain", SHORTCUT_OUT + Vector3.UP * 1.2, 0.95)
		_msg(game, "BARRED FROM THE UPPER OVERLOOK SIDE", 2.8)
	return "CLIFF SHORTCUT GATE  •  BARRED FROM ABOVE"


static func _shortcut_in_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.forge_shortcut):
		return ""
	if use:
		st.forge_shortcut = true
		_sync(game, st, rt)
		_sound(game, "iron_release", SHORTCUT_IN + Vector3.UP * 1.2, 1.0)
		_banner(game, "SHORTCUT UNLOCKED  •  CLIFF STAIR", LANTERN_C)
		_story(game, "forge_shortcut_open", "THE CLIFFSIDE SHORTCUT",
			"I lifted the charred cedar bar on the overlook side and swung the torii gate clear. The long north stair now drops straight down to the west doorway without crossing the lower terraces or rope bridge.",
			"CLIFF SHORTCUT UNBARRED")
		return ""
	return "[ E ] UNBAR THE CLIFF SHORTCUT"


static func _secret_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.forge_secret):
		return ""
	if int(game.flasks) >= 5:
		return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
	if use:
		st.forge_secret = true
		_sync(game, st, rt)
		game.mana = mini(int(game.max_mana), int(game.mana) + 40)
		game.green_mana = mini(int(game.max_mana), int(game.green_mana) + 25)
		game.flasks = mini(5, int(game.flasks) + 1)
		if game.has_method("_refresh_hud_numbers"):
			game._refresh_hud_numbers()
		_sound(game, "pickup", SECRET_POS + Vector3.UP * 0.6, 1.05)
		_banner(game, "MASTER-SMITH'S CACHE  •  +1 FLASK", MAPLE_B)
		_story(game, "forge_secret_found", "THE MASTER-SMITH'S CACHE",
			"Behind the maple-draped cedar screen rests a lacquered sword-case bound in brass cord. Inside lie an unbroken quenching flask, green tempering salts, and a folded smith's mark from the last master of the House of Ash: 'Two halves temper differently — ash remembers heat, tide remembers weight.'",
			"SECRET CACHE  •  +1 FLASK AND MANA")
		return ""
	return "[ E ] OPEN THE MASTER-SMITH'S CACHE"


static func _blade_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.forge_done):
		return "THE CRUCIBLE ANVIL  •  HALF-BLADE TAKEN"
	if not bool(st.forge_unlocked):
		if use:
			_sound(game, "chain_strain", BLADE_POS + Vector3.UP * 1.1, 0.88)
			if bool(st.forge_louver_s) and bool(st.forge_louver_n):
				_msg(game, "BOTH LOUVERS OPEN  •  WAIT FOR THE GALE", 3.0)
			else:
				_msg(game, "CLAMPED FAST  •  OPEN GALE-LOUVERS OR DROP HAMMER", 3.4)
		return "CRUCIBLE CLAMP  •  FIRE BY GALE OR DROP HAMMER"
	if use:
		_take_blade(game, st, rt)
		return ""
	return "[ E ] CLAIM THE ASHEN HALF-BLADE"


static func _take_blade(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.forge_done):
		return
	st.forge_done = true
	if bool(st.forge_gale_fired) and bool(st.forge_hammer):
		st.forge_method = "both"
	elif bool(st.forge_hammer):
		st.forge_method = "hammer"
	else:
		st.forge_method = "wind"
	_sync(game, st, rt)
	_sound(game, "pickup", BLADE_POS + Vector3.UP * 1.2, 1.0)
	_sound(game, "resonance_wave", BLADE_POS + Vector3.UP * 1.2, 1.08)
	_banner(game, "ASHEN HALF-BLADE RECOVERED", BLADE_C)
	var body := ""
	if str(st.forge_method) == "both":
		body = "I drove the mountain gale down both flues and dropped the forging hammer on the clamp, stripping the House of Ash crucible of every seal before lifting the Ashen Half-Blade from the anvil. Warm as banking coals, its broken edge hums toward the western cliffs."
	elif str(st.forge_method) == "hammer":
		body = "Leaving the wind-louvers pinned shut, I brought the forging drop-hammer straight down on the crucible lock and drew the Ashen Half-Blade out of the cracked iron jaws. Heavy, dark-folded steel — the House of Ash half of the sundered blade is mine."
	else:
		body = "Riding the twelve-second mountain squall, both open louvers drove white-gold fire through the shrine hearth until the crucible clamp gave way. I lifted the Ashen Half-Blade from the glowing anvil — tempered in ash and wind, humming for its twin."
	_story(game, "forge_blade_taken", "THE ASHEN HALF-BLADE", body, "ASHEN HALF-BLADE TAKEN  •  RETURN WEST")


# =============================================================================
# Runtime wind, bridge gust physics, animation & visual sync
# =============================================================================

static func _step_wind(game, rt: Dictionary, p: Vector3, dt: float) -> void:
	var gale := bool(rt.gale)
	var was_gale := bool(rt.was_gale)
	if gale and not was_gale and _inside(p):
		_sound(game, "wind_gust", Vector3(clampf(p.x + 3.0, X_MIN + 2.0, X_MAX - 2.0), p.y + 3.0, p.z), 0.96)
	rt.was_gale = gale

	# Tactile crosswind push on the open Suspended Bridge during a gale (safe within side cables).
	if gale and _on_bridge(p):
		var pl: Variant = game.get("player")
		if pl is CharacterBody3D and is_instance_valid(pl):
			var body := pl as CharacterBody3D
			if body.is_on_floor():
				body.velocity.x -= 2.4 * dt


static func _on_bridge(p: Vector3) -> bool:
	return (
		p.x >= BRIDGE_X - BRIDGE_HALF_W and p.x <= BRIDGE_X + BRIDGE_HALF_W
		and p.z >= BRIDGE_Z_NORTH + 0.4 and p.z <= BRIDGE_Z_SOUTH - 0.4
		and absf(p.y - TIER2_Y) < 1.2
	)


static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var t := float(rt.time)
	var gust := float(rt.gust)
	var gale := bool(rt.gale)
	var wind_strength := 1.0 if gale else (0.28 + 0.35 * sin(gust * PI))

	# Spinning Gale-Wheel on the Shrine gable accelerates strongly during gales.
	var wheel: Node3D = rt.get("gale_wheel")
	if is_instance_valid(wheel):
		var spin := 4.4 if gale else 0.9
		if bool(st.get("forge_louver_s", false)) and bool(st.get("forge_louver_n", false)):
			spin *= 1.5
		rt.wheel_angle = fposmod(float(rt.wheel_angle) + spin * dt, TAU)
		wheel.rotation.x = float(rt.wheel_angle)

	# Crimson shrine banners whip sideways in the gale.
	var banners: Array = rt.get("banners", [])
	for i in banners.size():
		var b: Variant = banners[i]
		if is_instance_valid(b):
			var base_tilt := 0.58 if gale else 0.14
			var flutter := sin(t * (7.5 if gale else 2.2) + float(i) * 1.3) * (0.18 if gale else 0.06)
			(b as Node3D).rotation.z = -(base_tilt + flutter)

	# Hanging bronze wind-chimes sway with the squall.
	var chimes: Array = rt.get("chimes", [])
	for i in chimes.size():
		var c: Variant = chimes[i]
		if is_instance_valid(c):
			var phase := t * (3.2 if gale else 1.5) + float(i) * 1.15
			var amp := 0.24 * wind_strength
			(c as Node3D).rotation.z = sin(phase) * amp
			(c as Node3D).rotation.x = cos(phase * 0.8) * (amp * 0.45)

	# Subtle visual sway on bridge planks (collision stays rock-steady!).
	var planks: Array = rt.get("bridge_planks", [])
	for i in planks.size():
		var pk: Variant = planks[i]
		if is_instance_valid(pk):
			var u := float(i + 1) / float(planks.size() + 1)
			var arch := sin(u * PI)
			var roll := sin(t * (3.8 if gale else 1.4) + u * 2.5) * (0.045 if gale else 0.012) * arch
			(pk as Node3D).rotation.z = roll

	# Maple leaf wind sheet surges during gales.
	var leaves: GPUParticles3D = rt.get("leaf_particles")
	if is_instance_valid(leaves) and leaves.process_material is ParticleProcessMaterial:
		var pm := leaves.process_material as ParticleProcessMaterial
		pm.direction = Vector3(-1.0, -0.14, 0.18) if gale else Vector3(-0.45, -0.35, 0.25)
		pm.initial_velocity_min = 5.4 if gale else 1.4
		pm.initial_velocity_max = 8.2 if gale else 2.8

	# Ashen Half-Blade gentle shimmer & hover once unlocked.
	var blade: Node3D = rt.get("blade_node")
	if is_instance_valid(blade) and blade.visible:
		var unlocked := bool(st.get("forge_unlocked", false))
		blade.position.y = (1.58 + sin(t * 2.4) * 0.09) if unlocked else 1.24
		blade.rotation.y = t * 0.85 if unlocked else 0.0

	# Flame flicker on hearth & lanterns.
	var flames: Array = rt.get("flames", [])
	for i in flames.size():
		var fl: Variant = flames[i]
		if is_instance_valid(fl) and (fl as Node3D).visible:
			var sc := 0.9 + 0.16 * sin(t * 9.0 + float(i) * 1.9)
			(fl as Node3D).scale = Vector3(1.0, sc, 1.0)


static func _sync(game, st: Dictionary, rt: Dictionary) -> void:
	var ls := bool(st.get("forge_louver_s", false))
	var ln := bool(st.get("forge_louver_n", false))
	var gale_fired := bool(st.get("forge_gale_fired", false))
	var hammer := bool(st.get("forge_hammer", false))
	var unlocked := bool(st.get("forge_unlocked", false)) or gale_fired or hammer
	var shortcut := bool(st.get("forge_shortcut", false))
	var secret := bool(st.get("forge_secret", false))
	var done := bool(st.get("forge_done", false))

	# Gale-Louvers visual slat tilt, lights & copper wind-flue conduits.
	var louver_nodes: Dictionary = rt.get("louver_nodes", {})
	for side: String in ["s", "n"]:
		var open := ls if side == "s" else ln
		var pack: Dictionary = louver_nodes.get(side, {})
		var slats: Array = pack.get("slats", [])
		for sl: Variant in slats:
			if is_instance_valid(sl):
				(sl as Node3D).rotation.x = 0.92 if open else 0.0
		if is_instance_valid(pack.get("light")):
			(pack.light as OmniLight3D).light_energy = 2.6 if open else 0.9
		if is_instance_valid(pack.get("conduit")):
			L.set_floor_conduit_powered(pack.conduit, open)
		if is_instance_valid(pack.get("label")):
			var name_txt := "SOUTH GALE-LOUVER" if side == "s" else "NORTH GALE-LOUVER"
			(pack.label as Label3D).text = name_txt + ("  •  OPEN" if open else "")

	# Forge Hearth surge & Crucible Clamp jaws.
	var hflame: Node3D = rt.get("hearth_flame")
	if is_instance_valid(hflame):
		hflame.visible = gale_fired
	var hlight: OmniLight3D = rt.get("hearth_light")
	if is_instance_valid(hlight):
		hlight.light_energy = 3.8 if gale_fired else 1.8
	var hembers: GPUParticles3D = rt.get("hearth_embers")
	if is_instance_valid(hembers):
		hembers.emitting = gale_fired or unlocked
	var clamp_node: Node3D = rt.get("clamp_node")
	if is_instance_valid(clamp_node):
		clamp_node.visible = not unlocked

	# Forging Drop-Hammer & Tension Pin (Route B).
	var hammer_head: Node3D = rt.get("hammer_head")
	if is_instance_valid(hammer_head):
		hammer_head.position.y = SHRINE_Y + (1.25 if hammer else 3.1)
	var pin_node: Node3D = rt.get("pin_node")
	if is_instance_valid(pin_node):
		pin_node.visible = not hammer
	var hlabel: Label3D = rt.get("hammer_label")
	if is_instance_valid(hlabel):
		hlabel.text = "DROP-HAMMER  •  RELEASED" if hammer else "DROP-HAMMER WINCH"

	# Cliff Shortcut Gate.
	var sgate: StaticBody3D = rt.get("shortcut_gate")
	if is_instance_valid(sgate):
		sgate.collision_layer = 0 if shortcut else L.LAYER_WORLD
		sgate.visible = not shortcut
	var slabel: Label3D = rt.get("shortcut_label")
	if is_instance_valid(slabel):
		slabel.text = "CLIFF SHORTCUT  •  OPEN" if shortcut else "CLIFF SHORTCUT  •  BARRED"

	# Ashen Half-Blade relic & hidden Master-Smith's Cache.
	var blade: Node3D = rt.get("blade_node")
	if is_instance_valid(blade):
		blade.visible = not done
	var blight: OmniLight3D = rt.get("blade_light")
	if is_instance_valid(blight):
		blight.light_energy = 0.35 if done else (3.2 if unlocked else 1.8)
	var blabel: Label3D = rt.get("blade_label")
	if is_instance_valid(blabel):
		blabel.text = "ASHEN HALF-BLADE  •  TAKEN" if done else ("ASHEN HALF-BLADE  •  FREE" if unlocked else "CRUCIBLE CLAMP")
	var sec: Node3D = rt.get("secret_node")
	if is_instance_valid(sec):
		sec.visible = not secret
	var slight: OmniLight3D = rt.get("secret_light")
	if is_instance_valid(slight):
		slight.light_energy = 0.0 if secret else 2.2

	# Keep Ash-Smith Warden shield consistent on save reload if Gale-Bellows already fired.
	var warden_ref: Variant = rt.get("warden")
	if gale_fired and is_instance_valid(warden_ref) and game.enemies.has(warden_ref):
		var warden := warden_ref as CharacterBody3D
		warden.set_meta("shield_hp", 0)
		warden.set_meta("has_shield", false)


# =============================================================================
# Materials & small decorative helpers
# =============================================================================

static func _mat(color: Color, glow := 0.0, alpha := 1.0, metal := 0.0, rough := 0.78) -> StandardMaterial3D:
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
	const Dressing = preload("res://scripts/chapters/isle_dressing.gd")
	var gm: Dictionary = game.mats if game != null and game.get("mats") is Dictionary else {}
	return {
		"floor": gm.get("floor", _mat(Color("454950"), 0.0, 1.0, 0.0, 0.88)),
		"wall": gm.get("dark", _mat(Color("2c2f36"), 0.0, 1.0, 0.0, 0.88)),
		"stone": gm.get("stone", _mat(STONE_C, 0.0, 1.0, 0.0, 0.86)),
		"moss": _mat(MOSS_C, 0.0, 1.0, 0.0, 0.92),
		"timber": Dressing.tinted(gm.timber, Color("8a7468")) if gm.has("timber") else _mat(TIMBER_C, 0.0, 1.0, 0.05, 0.76),
		"lacquer": preload("res://scripts/surfaces.gd").grain(_mat(LACQUER_C, 0.0, 1.0, 0.12, 0.42), "timber"),
		"slate": Dressing.tinted(gm.basalt, Color("a3b0bd")) if gm.has("basalt") else _mat(SLATE_C, 0.0, 1.0, 0.14, 0.72),
		"maple_a": Foliage.material(MAPLE_A.lightened(.12), MAPLE_A.darkened(.55), .07),
		"maple_b": Foliage.material(MAPLE_B.lightened(.12), MAPLE_B.darkened(.55), .07),
		"maple_c": Foliage.material(MAPLE_C.lightened(.12), MAPLE_C.darkened(.55), .07),
		"iron": gm.get("iron", _mat(IRON_C, 0.0, 1.0, 0.82, 0.40)),
		"bronze": gm.get("brass", _mat(BRONZE_C, 0.0, 1.0, 0.78, 0.36)),
		"lantern": _mat(LANTERN_C, 1.9),
		"ember": _mat(EMBER_C, 2.5),
		"ember_dim": _mat(Color("4b2d21"), 0.15),
		"blade": _mat(BLADE_C, 1.5, 1.0, 0.82, 0.22),
		"water": _mat(WATER_C, 0.05, 0.74, 0.25, 0.18),
		"mist": _mat(Color("a8c6d4"), 0.25, 0.45, 0.0, 0.4),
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


static func _label(parent: Node3D, m: Dictionary, pos: Vector3, rot_y: float, text: String, color: Color, size: int, opts := {}) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.font_size = size
	lb.pixel_size = 0.006
	lb.modulate = color
	lb.outline_size = 8
	parent.add_child(lb)
	opts.glow = true
	Signs.board(lb, rot_y, m, opts)
	return lb


static func _story(game, id: String, title: String, body: String, short: String) -> void:
	if game.has_method("_story_event"):
		game._story_event(id, title, body, short)
	elif game.has_method("_message") and not short.is_empty():
		game._message(short, 4.0)


static func _sound(game, sname: String, pos: Vector3, pitch := 1.0) -> void:
	if game.has_method("_sound_at"):
		game._sound_at(sname, pos, pitch)


static func _msg(game, text: String, secs := 3.2) -> void:
	if game.has_method("_message"):
		game._message(text, secs)


static func _banner(game, text: String, col: Color) -> void:
	var nar: Variant = game.get("narrative")
	if is_instance_valid(nar) and (nar as Object).has_method("show_style_banner"):
		(nar as Object).call("show_style_banner", text, col)


static func _stone_lantern(parent: Node3D, rt: Dictionary, pos: Vector3, energy := 2.0, reach := 9.0) -> void:
	var m: Dictionary = rt.mats
	L.box(parent, "toro_base", pos + Vector3(0.0, 0.14, 0.0), Vector3(0.72, 0.28, 0.72), m.stone, false)
	L.cylinder(parent, "toro_post", pos + Vector3(0.0, 0.72, 0.0), 0.16, 0.9, m.stone, false, 8)
	L.box(parent, "toro_box", pos + Vector3(0.0, 1.35, 0.0), Vector3(0.46, 0.42, 0.46), m.lantern, false)
	for side: float in [-1.0, 1.0]:
		L.box(parent, "toro_rib", pos + Vector3(side * 0.23, 1.35, 0.0), Vector3(0.05, 0.44, 0.5), m.timber, false)
	L.cone(parent, "toro_roof", pos + Vector3(0.0, 1.72, 0.0), 0.54, 0.06, 0.36, m.slate, 4)
	_omni(parent, pos + Vector3(0.0, 1.48, 0.0), LANTERN_C, energy, reach)


static func _maple_tree(parent: Node3D, rt: Dictionary, base: Vector3, scale_h := 1.0, seed_val := 1) -> void:
	var m: Dictionary = rt.mats
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var h := 3.2 * scale_h
	var trunk := L.cylinder(parent, "maple_trunk_%d" % seed_val, base + Vector3(0.0, h * 0.48, 0.0), 0.22 * scale_h, h, m.timber, true, 8)
	trunk.rotation = Vector3(rng.randf_range(-0.08, 0.08), 0.0, rng.randf_range(-0.1, 0.1))
	var canopy_mats: Array[Material] = [m.maple_a, m.maple_b, m.maple_c]
	for i in 4:
		var ang := float(i) * PI * 0.5 + rng.randf_range(-0.3, 0.3)
		var reach := 1.05 * scale_h
		var bx := clampf(base.x + cos(ang) * reach, X_MIN + 1.4, X_MAX - 1.4)
		var bz := clampf(base.z + sin(ang) * reach, Z_MIN + 1.4, Z_MAX - 1.4)
		var by := base.y + h * rng.randf_range(0.76, 1.02)
		var limb := L.box(parent, "maple_limb_%d_%d" % [seed_val, i], Vector3((base.x + bx) * 0.5, by - 0.25, (base.z + bz) * 0.5), Vector3(reach * 0.9, 0.14 * scale_h, 0.14 * scale_h), m.timber, false)
		limb.rotation.y = -ang
		for k in 2:
			var cx := clampf(bx + rng.randf_range(-0.45, 0.45), X_MIN + 1.4, X_MAX - 1.4)
			var cz := clampf(bz + rng.randf_range(-0.45, 0.45), Z_MIN + 1.4, Z_MAX - 1.4)
			var cy := by + float(k) * 0.35 * scale_h
			var cw := rng.randf_range(1.25, 1.75) * scale_h
			var cd := rng.randf_range(1.15, 1.65) * scale_h
			_leaf_crown(parent, "maple_leaf_%d_%d_%d" % [seed_val, i, k], Vector3(cx, cy, cz), Vector3(cw * .72, .62 * scale_h, cd * .72), rng.randf() * TAU, canopy_mats[(i + k) % 3])
	_leaf_crown(parent, "maple_crown_%d" % seed_val, Vector3(clampf(base.x, X_MIN + 1.6, X_MAX - 1.6), base.y + h + 0.42 * scale_h, clampf(base.z, Z_MIN + 1.6, Z_MAX - 1.6)), Vector3(1.25, .72, 1.15) * scale_h, rng.randf() * PI, m.maple_a)


static func _leaf_crown(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, yaw: float, leaf: Material) -> void:
	var crown := MeshInstance3D.new()
	crown.name = node_name
	crown.mesh = Foliage.crown(40)
	crown.material_override = leaf
	crown.scale = size
	crown.rotation.y = yaw
	crown.position = pos
	parent.add_child(crown)


static func _wind_banner(parent: Node3D, rt: Dictionary, pos: Vector3, height := 1.4) -> void:
	var m: Dictionary = rt.mats
	var piv := Node3D.new()
	piv.name = "ash_banner"
	piv.position = pos
	parent.add_child(piv)
	Cloth.hang(piv, "banner_cloth", Vector3(0.09, -height * 0.5, 0.0), Vector2(0.46, height), Color("8c1f1a"), {"wind": .07, "torn": .06, "band": Color("d2a35a"), "bands": 3}).rotation.y = PI * 0.5
	(rt.banners as Array).append(piv)


static func _wind_chime(parent: Node3D, rt: Dictionary, pos: Vector3) -> void:
	var m: Dictionary = rt.mats
	var piv := Node3D.new()
	piv.name = "forge_chime"
	piv.position = pos
	parent.add_child(piv)
	L.cylinder(piv, "chime_cord", Vector3(0.0, -0.35, 0.0), 0.025, 0.7, m.iron, false, 6)
	L.cone(piv, "chime_bell", Vector3(0.0, -0.78, 0.0), 0.12, 0.07, 0.24, m.bronze, 8)
	L.box(piv, "chime_strip", Vector3(0.0, -1.16, 0.0), Vector3(0.02, 0.44, 0.11), m.lacquer, false)
	(rt.chimes as Array).append(piv)


static func _add_ember_particles(parent: Node3D, pos: Vector3, col: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "forge_embers"
	p.position = pos
	p.amount = 28
	p.lifetime = 1.8
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.55
	pm.direction = Vector3(-0.3, 1.0, 0.0)
	pm.spread = 24.0
	pm.gravity = Vector3(-0.4, 0.7, 0.0)
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 2.8
	pm.color = col
	pm.scale_min = 0.08
	pm.scale_max = 0.18
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.14, 0.18)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.2
	quad.material = mat
	p.draw_pass_1 = quad
	parent.add_child(p)
	return p


# =============================================================================
# Geometry builders — shell, gorge, south terraces, bridge, north overlook, shrine
# =============================================================================

static func _build_shell(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var cx := (X_MIN + X_MAX) * 0.5
	var cz := (Z_MIN + Z_MAX) * 0.5
	var xl := X_MAX - X_MIN
	var zl := Z_MAX - Z_MIN

	# Continuous solid ground floor at y 0.0 across the entire footprint (zero void edges, safe falls).
	L.slab(holder, "forge_ground", Rect2(X_MIN, Z_MIN, xl, zl), FLOOR_Y, m.floor, 0.6)

	# West perimeter wall (x 14..14.5) with open doorway at z -12..-4, clear y 0..5.
	var wx := X_MIN + 0.25
	var n_len := (DOOR_Z - DOOR_HALF) - Z_MIN  # -12 - (-26) = 14.0
	var s_len := Z_MAX - (DOOR_Z + DOOR_HALF)  # 10 - (-4) = 14.0
	L.box(holder, "west_wall_north", Vector3(wx, WALL_H * 0.5, Z_MIN + n_len * 0.5), Vector3(0.5, WALL_H, n_len), m.wall)
	L.box(holder, "west_wall_south", Vector3(wx, WALL_H * 0.5, Z_MAX - s_len * 0.5), Vector3(0.5, WALL_H, s_len), m.wall)
	L.box(holder, "west_lintel", Vector3(wx, (DOOR_H + WALL_H) * 0.5, DOOR_Z), Vector3(0.5, WALL_H - DOOR_H, DOOR_HALF * 2.0), m.wall)

	# North, south, and east perimeter cliff-enclosure walls (open mountain sky overhead).
	L.box(holder, "north_wall", Vector3(cx, WALL_H * 0.5, Z_MIN + 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	L.box(holder, "south_wall", Vector3(cx, WALL_H * 0.5, Z_MAX - 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	L.box(holder, "east_wall", Vector3(X_MAX - 0.25, WALL_H * 0.5, cz), Vector3(0.5, WALL_H, zl), m.wall)

	# Charred cedar torii mountain gate framing the west doorway (kept strictly outside z -12..-4, y 0..5).
	for side: float in [-1.0, 1.0]:
		var pz := DOOR_Z + side * (DOOR_HALF + 0.45)
		L.cylinder(holder, "gate_pillar", Vector3(X_MIN + 0.9, 3.1, pz), 0.3, 6.2, m.timber, false, 10)
		L.cylinder(holder, "gate_plinth", Vector3(X_MIN + 0.9, 0.35, pz), 0.42, 0.7, m.stone, false, 8)
		_stone_lantern(holder, rt, Vector3(X_MIN + 1.7, 0.0, DOOR_Z + side * 4.8), 2.1, 9.5)
	L.box(holder, "gate_tiebeam", Vector3(X_MIN + 0.9, 5.42, DOOR_Z), Vector3(0.32, 0.28, DOOR_HALF * 2.0 + 1.8), m.lacquer, false)
	L.box(holder, "gate_topbeam", Vector3(X_MIN + 0.9, 6.28, DOOR_Z), Vector3(0.52, 0.38, DOOR_HALF * 2.0 + 2.8), m.timber, false)
	L.box(holder, "gate_cap", Vector3(X_MIN + 0.9, 6.56, DOOR_Z), Vector3(0.68, 0.18, DOOR_HALF * 2.0 + 3.0), m.slate, false)
	_label(holder, m, Vector3(X_MIN + 1.22, 6.26, DOOR_Z), PI * 0.5, "HOUSE OF ASH  •  CLIFF FORGE", LANTERN_C, 34)

	# Crimson maple leaf wind-sheet sweeping across the entire cliff forge.
	var lp := GPUParticles3D.new()
	lp.name = "forge_maple_leaves"
	lp.position = Vector3(36.0, 5.5, -8.0)
	lp.amount = 110
	lp.lifetime = 4.8
	lp.preprocess = 2.0
	lp.visibility_aabb = AABB(Vector3(-20.0, -5.5, -17.0), Vector3(40.0, 11.0, 34.0))
	lp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(17.0, 3.6, 14.0)
	pm.direction = Vector3(-0.45, -0.35, 0.25)
	pm.spread = 18.0
	pm.gravity = Vector3(0.0, -0.28, 0.0)
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 2.8
	pm.color = Color(0.86, 0.24, 0.18, 0.85)
	pm.scale_min = 0.09
	pm.scale_max = 0.22
	lp.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.10)
	var qmat := StandardMaterial3D.new()
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.albedo_color = Color(0.92, 0.28, 0.20, 0.88)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = qmat
	lp.draw_pass_1 = quad
	holder.add_child(lp)
	rt.leaf_particles = lp


static func _build_gorge_and_forecourt(game, holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Flagstone path leading from the west gate toward Stair 1 and the North Shortcut Stair.
	for i in 5:
		L.box(holder, "entry_flag_%d" % i, Vector3(16.2 + float(i) * 2.2, 0.02, DOOR_Z), Vector3(1.8, 0.04, 3.4), m.stone, false)
	for i in 4:
		L.box(holder, "south_flag_%d" % i, Vector3(17.8, 0.02, -4.5 + float(i) * 3.1), Vector3(2.4, 0.04, 2.2), m.stone, false)
	for i in 3:
		L.box(holder, "north_flag_%d" % i, Vector3(16.6, 0.02, -12.0 - float(i) * 2.6), Vector3(2.2, 0.04, 1.9), m.stone, false)

	# Sword-smithing training posts & timber rack in the forecourt for silhouette and cover.
	L.box(holder, "court_rack_l", Vector3(21.5, 0.7, -12.2), Vector3(0.18, 1.4, 0.18), m.timber, true)
	L.box(holder, "court_rack_r", Vector3(24.0, 0.7, -12.2), Vector3(0.18, 1.4, 0.18), m.timber, true)
	L.box(holder, "court_rack_bar", Vector3(22.75, 1.15, -12.2), Vector3(2.8, 0.14, 0.16), m.lacquer, false)
	for i in 3:
		L.box(holder, "rack_blade_%d" % i, Vector3(22.1 + float(i) * 0.65, 0.85, -12.1), Vector3(0.08, 1.15, 0.04), m.iron, false)

	# Shallow Mountain Quench Brook along the Maple Gorge floor (y 0.03) + wet safe-fall zone beneath bridge!
	L.box(holder, "quench_brook", Vector3(41.0, 0.03, -5.0), Vector3(26.8, 0.06, 9.2), m.water, false)
	L.add_wet_zone(game, Vector3(41.0, 0.0, -5.0), Vector2(13.2, 4.5))
	# Stepping stones crossing the shallow brook.
	for sx: float in [29.5, 33.5, 37.5, 42.0, 46.2, 50.2]:
		var sz := -5.0 + sin(sx * 0.7) * 1.4
		L.cylinder(holder, "brook_stone", Vector3(sx, 0.05, sz), 0.78, 0.1, m.stone, false, 8)
	# Cascading cliff mist-fall on the east gorge wall (x 54.9, z -5.0).
	L.box(holder, "gorge_mistfall", Vector3(54.85, 3.4, -5.0), Vector3(0.28, 6.8, 3.6), m.mist, false)
	L.box(holder, "gorge_mist_foam", Vector3(54.2, 0.12, -5.0), Vector3(1.4, 0.22, 4.2), m.mist, false)
	_omni(holder, Vector3(52.5, 2.2, -5.0), Color("8cd8ea"), 1.6, 10.5)

	# Red Maple trees framing the Forecourt and Gorge banks.
	_maple_tree(holder, rt, Vector3(17.2, 0.0, 1.4), 0.95, 1801)
	_maple_tree(holder, rt, Vector3(31.2, 0.0, -8.8), 1.08, 1802)
	_maple_tree(holder, rt, Vector3(51.8, 0.0, -1.6), 1.0, 1803)
	_stone_lantern(holder, rt, Vector3(28.5, 0.0, -2.0), 1.8, 9.0)
	_stone_lantern(holder, rt, Vector3(44.5, 0.0, -8.4), 1.8, 9.0)
	_omni(holder, Vector3(24.0, 6.5, -6.0), LANTERN_C, 1.3, 20.0)


static func _build_south_terraces(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Stair 1: Forecourt (y 0.0) -> Tier 1 South Maple Terrace (y 2.4).
	L.staircase(holder, "forge_stair_1", STAIR_1_A, STAIR_1_B, 2.6, m.stone, m.timber)
	_label(holder, m, Vector3(19.0, 1.7, 3.8), PI, "TO MAPLE TERRACE", LANTERN_C, 24, {"post": 1.7, "both": true})

	# Tier 1 — South Maple Terrace (x 26.5..37.0, z 0.5..9.5, top y 2.4, solid down to y 0.0).
	L.slab(holder, "tier1_terrace", Rect2(26.5, 0.5, 10.5, 9.0), TIER1_Y, m.stone, TIER1_Y)
	# Timber trim & low safety parapets leaving Stair 1 landing (z 4.8..8.0) and Stair 2 entry (z 5.4..9.0) open.
	L.box(holder, "tier1_parapet_n", Vector3(31.75, TIER1_Y + 0.5, 0.72), Vector3(10.5, 1.0, 0.36), m.timber, true)
	L.box(holder, "tier1_parapet_wn", Vector3(26.7, TIER1_Y + 0.5, 2.65), Vector3(0.36, 1.0, 4.3), m.timber, true)
	L.box(holder, "tier1_parapet_ws", Vector3(26.7, TIER1_Y + 0.5, 8.75), Vector3(0.36, 1.0, 1.5), m.timber, true)
	L.box(holder, "tier1_parapet_en", Vector3(36.8, TIER1_Y + 0.5, 2.95), Vector3(0.36, 1.0, 4.9), m.timber, true)
	L.box(holder, "tier1_cap_n", Vector3(31.75, TIER1_Y + 1.04, 0.72), Vector3(10.6, 0.1, 0.44), m.lacquer, false)

	# South Gale-Louver (Route A Part 1) at LOUVER_S_POS overlooking the gorge.
	_build_louver(holder, rt, "s", LOUVER_S_POS, 0.0, PackedVector3Array([
		Vector3(LOUVER_S_POS.x, TIER1_Y + 0.03, LOUVER_S_POS.z),
		Vector3(35.8, TIER1_Y + 0.03, 1.4),
		Vector3(38.8, TIER2_Y + 0.03, 1.4),
	]))
	_maple_tree(holder, rt, Vector3(28.8, TIER1_Y, 2.0), 0.92, 1804)
	_stone_lantern(holder, rt, Vector3(35.6, TIER1_Y, 8.4), 1.9, 9.0)

	# Solid retaining shoulder beneath Stair 2 (x 37.0..43.5, z 4.8..9.5, top y 2.4).
	L.slab(holder, "stair2_shoulder", Rect2(37.0, 4.8, 6.5, 4.7), TIER1_Y, m.wall, TIER1_Y)

	# Stair 2: Tier 1 (y 2.4) -> Tier 2 South-East Overlook (y 4.6).
	L.staircase(holder, "forge_stair_2", STAIR_2_A, STAIR_2_B, 2.6, m.stone, m.timber)

	# Tier 2 South-East Maple Overlook (x 43.5..55.5, z 0.5..9.5, top y 4.6, solid down to y 0.0).
	L.slab(holder, "tier2_se_deck", Rect2(43.5, 0.5, 12.0, 9.0), TIER2_Y, m.stone, TIER2_Y)
	# Tier 2 South Bridgehead Deck (x 37.0..43.5, z 0.5..4.8, top y 4.6, solid down to y 0.0).
	L.slab(holder, "tier2_bridgehead_s", Rect2(37.0, 0.5, 6.5, 4.3), TIER2_Y, m.stone, TIER2_Y)

	# Parapets around Tier 2 South-East & Bridgehead (leaving bridge entry x 38.0..41.2 & Stair 2 landing z 5.4..8.6 open).
	L.box(holder, "t2s_parapet_w", Vector3(37.2, TIER2_Y + 0.5, 2.65), Vector3(0.36, 1.0, 4.3), m.timber, true)
	L.box(holder, "t2s_parapet_s", Vector3(40.25, TIER2_Y + 0.5, 4.62), Vector3(6.5, 1.0, 0.36), m.timber, true)
	L.box(holder, "t2s_parapet_nw", Vector3(37.5, TIER2_Y + 0.5, 0.72), Vector3(1.0, 1.0, 0.36), m.timber, true)
	L.box(holder, "t2s_parapet_ne", Vector3(48.35, TIER2_Y + 0.5, 0.72), Vector3(14.3, 1.0, 0.36), m.timber, true)
	L.box(holder, "t2s_cap_ne", Vector3(48.35, TIER2_Y + 1.04, 0.72), Vector3(14.4, 0.1, 0.44), m.lacquer, false)
	L.box(holder, "t2s_parapet_sw", Vector3(43.7, TIER2_Y + 0.5, 9.05), Vector3(0.36, 1.0, 0.9), m.timber, true)

	# Maple-draped black-timber screen concealing the hidden Master-Smith's Cache (passable north z 0.9..3.3).
	L.box(holder, "secret_screen", Vector3(50.2, TIER2_Y + 1.75, 6.4), Vector3(0.45, 3.5, 6.0), m.timber, true)
	L.box(holder, "secret_screen_trim", Vector3(50.2, TIER2_Y + 3.55, 6.4), Vector3(0.95, 0.24, 6.4), m.slate, false)
	_maple_tree(holder, rt, Vector3(53.4, TIER2_Y, 2.2), 0.9, 1805)
	_stone_lantern(holder, rt, Vector3(43.8, TIER2_Y, 2.0), 1.9, 9.0)

	# Hidden Master-Smith's Cache (st.forge_secret) behind the timber screen.
	var sec := Node3D.new()
	sec.name = "MasterSmithCache"
	sec.position = SECRET_POS
	holder.add_child(sec)
	rt.secret_node = sec
	L.box(sec, "cache_stand", Vector3(0.0, 0.32, 0.0), Vector3(1.25, 0.64, 0.85), m.timber, true)
	L.box(sec, "cache_box", Vector3(0.0, 0.84, 0.0), Vector3(0.92, 0.38, 0.52), m.lacquer, false)
	L.box(sec, "cache_cord", Vector3(0.0, 0.86, 0.0), Vector3(0.96, 0.1, 0.56), m.bronze, false)
	rt.secret_light = _omni(holder, SECRET_POS + Vector3(0.0, 1.45, 0.0), LANTERN_C, 2.2, 6.5)
	_label(sec, m, Vector3(0.55, 1.75, 0.0), -PI * 0.5, "MASTER-SMITH'S CACHE", LANTERN_C, 20, {"post": 1.75})


static func _build_suspended_bridge(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var span := BRIDGE_Z_SOUTH - BRIDGE_Z_NORTH  # 11.0
	var mid_z := (BRIDGE_Z_SOUTH + BRIDGE_Z_NORTH) * 0.5  # -5.0

	# Rock-steady collision deck flush at y 4.6 (visual planks sway subtly above).
	var deck := StaticBody3D.new()
	deck.name = "forge_suspended_bridge_deck"
	deck.position = Vector3(BRIDGE_X, TIER2_Y - 0.14, mid_z)
	deck.collision_layer = L.LAYER_WORLD
	deck.collision_mask = 0
	holder.add_child(deck)
	var dcol := CollisionShape3D.new()
	var dshape := BoxShape3D.new()
	dshape.size = Vector3(BRIDGE_HALF_W * 2.0, 0.28, span + 0.3)
	dcol.shape = dshape
	deck.add_child(dcol)

	# Visual weathered cedar deck planks with subtle catenary profile.
	var plank_count := 22
	for i in plank_count:
		var u := (float(i) + 0.5) / float(plank_count)
		var pz := lerpf(BRIDGE_Z_NORTH, BRIDGE_Z_SOUTH, u)
		var dip := sin(u * PI) * 0.07
		var pk := L.box(holder, "bridge_plank_%d" % i, Vector3(BRIDGE_X, TIER2_Y - 0.05 - dip, pz), Vector3(BRIDGE_HALF_W * 1.95, 0.1, 0.42), m.timber, false)
		(rt.bridge_planks as Array).append(pk)

	# Rope & iron side safety rails (keeps wind-push safe while preserving open gorge views).
	for side: float in [-1.0, 1.0]:
		var rx := BRIDGE_X + side * (BRIDGE_HALF_W + 0.08)
		var rail_body := StaticBody3D.new()
		rail_body.name = "bridge_rail_%s" % ("e" if side > 0 else "w")
		rail_body.position = Vector3(rx, TIER2_Y + 0.52, mid_z)
		rail_body.collision_layer = L.LAYER_WORLD
		rail_body.collision_mask = 0
		holder.add_child(rail_body)
		var rcol := CollisionShape3D.new()
		var rshape := BoxShape3D.new()
		rshape.size = Vector3(0.18, 1.04, span)
		rcol.shape = rshape
		rail_body.add_child(rcol)
		# Visual hemp/iron handrail + lower cable.
		L.box(holder, "bridge_handrail", Vector3(rx, TIER2_Y + 0.96, mid_z), Vector3(0.09, 0.09, span), m.bronze, false)
		L.box(holder, "bridge_midcable", Vector3(rx, TIER2_Y + 0.48, mid_z), Vector3(0.06, 0.06, span), m.iron, false)
		# Catenary upper suspension cable & vertical suspenders.
		for seg in 10:
			var u0 := float(seg) / 10.0
			var u1 := float(seg + 1) / 10.0
			var um := (u0 + u1) * 0.5
			var z0 := lerpf(BRIDGE_Z_NORTH, BRIDGE_Z_SOUTH, u0)
			var z1 := lerpf(BRIDGE_Z_NORTH, BRIDGE_Z_SOUTH, u1)
			var y0 := TIER2_Y + 3.4 - sin(u0 * PI) * 2.15
			var y1 := TIER2_Y + 3.4 - sin(u1 * PI) * 2.15
			var seg_len := Vector2(z1 - z0, y1 - y0).length()
			var cable := L.box(holder, "bridge_cable", Vector3(rx, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(0.08, 0.08, seg_len + 0.05), m.iron, false)
			cable.rotation.x = -atan2(y1 - y0, z1 - z0)
			if seg > 0 and seg % 2 == 0:
				var top_y := TIER2_Y + 3.4 - sin(um * PI) * 2.15
				var drop_h := top_y - TIER2_Y
				L.cylinder(holder, "bridge_suspender", Vector3(rx, TIER2_Y + drop_h * 0.5, (z0 + z1) * 0.5), 0.03, drop_h, m.iron, false, 6)
				_wind_banner(holder, rt, Vector3(rx, TIER2_Y + 0.92, (z0 + z1) * 0.5), 1.15)

	# Four black-timber & vermilion bridgehead towers at south & north ends.
	for ez: float in [BRIDGE_Z_SOUTH + 0.15, BRIDGE_Z_NORTH - 0.15]:
		for side: float in [-1.0, 1.0]:
			var tx := BRIDGE_X + side * (BRIDGE_HALF_W + 0.25)
			L.cylinder(holder, "bridge_tower", Vector3(tx, TIER2_Y + 1.9, ez), 0.22, 3.8, m.timber, true, 8)
			L.cone(holder, "bridge_tower_cap", Vector3(tx, TIER2_Y + 4.05, ez), 0.44, 0.06, 0.48, m.slate, 4)
		L.box(holder, "bridge_arch_beam", Vector3(BRIDGE_X, TIER2_Y + 3.45, ez), Vector3(BRIDGE_HALF_W * 2.0 + 1.1, 0.24, 0.28), m.lacquer, false)
		L.box(holder, "bridge_arch_eave", Vector3(BRIDGE_X, TIER2_Y + 3.82, ez), Vector3(BRIDGE_HALF_W * 2.0 + 1.8, 0.22, 0.65), m.slate, false)
		_wind_chime(holder, rt, Vector3(BRIDGE_X, TIER2_Y + 3.35, ez))
	_omni(holder, Vector3(BRIDGE_X, TIER2_Y + 2.6, mid_z), LANTERN_C, 1.8, 13.0)


static func _build_north_overlook(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Tier 2 North Overlook (x 30.5..43.8, z -25.5..-10.5, top y 4.6, solid down to y 0.0).
	L.slab(holder, "tier2_north_deck", Rect2(30.5, -25.5, 13.3, 15.0), TIER2_Y, m.stone, TIER2_Y)

	# Long North Cliff Shortcut Stair descending west to the Forecourt (y 0.0 -> 4.6).
	L.staircase(holder, "forge_shortcut_stair", SHORTCUT_STAIR_A, SHORTCUT_STAIR_B, 2.6, m.stone, m.timber)
	_label(holder, m, Vector3(17.2, 1.75, -16.0), 0.0, "NORTH CLIFF STAIR", LANTERN_C, 24, {"post": 1.75})

	# Barred Cliff Shortcut Gate enclosure at x 31.8 (1.3m landing east of stair top so stair never collides!).
	var gate_h := 4.0
	L.box(holder, "shortcut_wall_n", Vector3(SHORTCUT_X, TIER2_Y + gate_h * 0.5, -22.85), Vector3(0.5, gate_h, 5.3), m.timber, true)
	L.box(holder, "shortcut_wall_s", Vector3(SHORTCUT_X, TIER2_Y + gate_h * 0.5, -13.65), Vector3(0.5, gate_h, 6.3), m.timber, true)
	L.box(holder, "shortcut_lintel", Vector3(SHORTCUT_X, TIER2_Y + gate_h - 0.36, SHORTCUT_Z), Vector3(0.65, 0.68, SHORTCUT_HALF * 2.0 + 0.6), m.lacquer, true)
	# Side jamb walls along x 30.5..31.8 seal the landing so player cannot slip around the closed gate.
	L.box(holder, "shortcut_jamb_n", Vector3(31.15, TIER2_Y + gate_h * 0.5, SHORTCUT_Z - SHORTCUT_HALF - 0.2), Vector3(1.5, gate_h, 0.4), m.timber, true)
	L.box(holder, "shortcut_jamb_s", Vector3(31.15, TIER2_Y + gate_h * 0.5, SHORTCUT_Z + SHORTCUT_HALF + 0.2), Vector3(1.5, gate_h, 0.4), m.timber, true)
	# Outer west parapets on the narrow strip x 30.5..31.8 outside the gate landing.
	L.box(holder, "t2n_parapet_wn", Vector3(30.7, TIER2_Y + 0.5, -22.9), Vector3(0.36, 1.0, 5.2), m.timber, true)
	L.box(holder, "t2n_parapet_ws", Vector3(30.7, TIER2_Y + 0.5, -13.6), Vector3(0.36, 1.0, 6.2), m.timber, true)

	# Barred Torii Shortcut Gate collider (unbarred from east side).
	var sgate := StaticBody3D.new()
	sgate.name = "forge_shortcut_gate"
	sgate.position = Vector3(SHORTCUT_X, TIER2_Y + 1.65, SHORTCUT_Z)
	sgate.collision_layer = L.LAYER_WORLD
	sgate.collision_mask = 0
	holder.add_child(sgate)
	for i in range(-2, 3):
		L.box(sgate, "sbar_%d" % i, Vector3(0.0, 0.0, float(i) * 0.62), Vector3(0.18, 3.3, 0.16), m.timber, false)
	L.box(sgate, "sbar_latch", Vector3(0.24, -0.2, 0.0), Vector3(0.16, 0.24, SHORTCUT_HALF * 1.9), m.bronze, false)
	var scol := CollisionShape3D.new()
	var sshape := BoxShape3D.new()
	sshape.size = Vector3(0.45, 3.3, SHORTCUT_HALF * 2.0)
	scol.shape = sshape
	sgate.add_child(scol)
	rt.shortcut_gate = sgate
	rt.shortcut_label = _label(holder, m, Vector3(SHORTCUT_X - 0.38, TIER2_Y + 3.64, SHORTCUT_Z), -PI * 0.5, "CLIFF SHORTCUT  •  BARRED", LANTERN_C, 24)
	_omni(holder, Vector3(SHORTCUT_X + 1.2, TIER2_Y + 2.2, SHORTCUT_Z), LANTERN_C, 1.6, 7.5)

	# South cliff parapets framing the Suspended Bridge north landing (x 38.0..41.2 open).
	L.box(holder, "t2n_parapet_sw", Vector3(34.25, TIER2_Y + 0.5, -10.72), Vector3(7.5, 1.0, 0.36), m.timber, true)
	L.box(holder, "t2n_parapet_se", Vector3(42.5, TIER2_Y + 0.5, -10.72), Vector3(2.6, 1.0, 0.36), m.timber, true)
	L.box(holder, "t2n_cap_sw", Vector3(34.25, TIER2_Y + 1.04, -10.72), Vector3(7.6, 0.1, 0.40), m.lacquer, false)

	# North Gale-Louver (Route A Part 2) facing south across the gorge.
	_build_louver(holder, rt, "n", LOUVER_N_POS, PI, PackedVector3Array([
		Vector3(LOUVER_N_POS.x, TIER2_Y + 0.03, LOUVER_N_POS.z),
		Vector3(41.8, TIER2_Y + 0.03, -15.5),
		Vector3(43.6, TIER2_Y + 0.03, -17.8),
	]))
	_maple_tree(holder, rt, Vector3(33.8, TIER2_Y, -23.6), 0.95, 1806)
	_stone_lantern(holder, rt, Vector3(36.2, TIER2_Y, -19.2), 1.9, 9.0)


static func _build_louver(holder: Node3D, rt: Dictionary, side: String, pos: Vector3, rot_y: float, flue_pts: PackedVector3Array) -> void:
	var m: Dictionary = rt.mats
	var frame := Node3D.new()
	frame.name = "gale_louver_" + side
	frame.position = pos
	frame.rotation.y = rot_y
	holder.add_child(frame)
	# Heavy black-timber wind-scoop housing & bronze lever wheel.
	L.box(frame, "louver_base", Vector3(0.0, 0.35, 0.0), Vector3(2.4, 0.7, 1.1), m.stone, true)
	L.box(frame, "louver_post_l", Vector3(-1.1, 1.55, 0.0), Vector3(0.24, 2.4, 0.9), m.timber, true)
	L.box(frame, "louver_post_r", Vector3(1.1, 1.55, 0.0), Vector3(0.24, 2.4, 0.9), m.timber, true)
	L.box(frame, "louver_lintel", Vector3(0.0, 2.82, 0.0), Vector3(2.7, 0.28, 1.15), m.lacquer, false)
	L.box(frame, "louver_eave", Vector3(0.0, 3.08, 0.0), Vector3(3.0, 0.2, 1.45), m.slate, false)
	var slats: Array = []
	for i in 4:
		var sl := L.box(frame, "louver_slat_%d" % i, Vector3(0.0, 0.98 + float(i) * 0.46, 0.0), Vector3(1.9, 0.36, 0.09), m.bronze, false)
		slats.append(sl)
	var wheel := L.cylinder(frame, "louver_wheel", Vector3(1.26, 1.25, 0.25), 0.36, 0.08, m.bronze, false, 12)
	wheel.rotation.z = PI * 0.5
	var light := _omni(holder, pos + Vector3(0.0, 2.1, 0.0), EMBER_C, 0.9, 8.5)
	var conduit := L.add_floor_conduit(holder, flue_pts, m.ember_dim, m.ember, 0.26)
	var lbl := _label(holder, m, pos + Vector3(0.0, 2.81, 0.635 * cos(rot_y)), rot_y, "SOUTH GALE-LOUVER" if side == "s" else "NORTH GALE-LOUVER", LANTERN_C, 22, {"room": "NORTH GALE-LOUVER  •  OPEN"})
	rt.louver_nodes[side] = {
		"slats": slats, "light": light, "conduit": conduit, "label": lbl,
	}


static func _build_forge_shrine(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Stair 3: Tier 2 North (y 4.6) -> Tier 3 Upper Forge Shrine (y 6.8).
	L.staircase(holder, "forge_stair_3", STAIR_3_A, STAIR_3_B, 2.8, m.stone, m.timber)

	# Tier 3 — Upper Forge Shrine Cliff Deck (x 43.8..55.5, z -25.5..-10.5, top y 6.8, solid down to y 0.0).
	L.slab(holder, "shrine_deck", Rect2(43.8, -25.5, 11.7, 15.0), SHRINE_Y, m.stone, SHRINE_Y)

	# West & south shrine veranda balustrades (leaving Stair 3 top z -23.6..-20.0 wide open!).
	L.box(holder, "shrine_rail_wn", Vector3(44.0, SHRINE_Y + 0.5, -24.65), Vector3(0.36, 1.0, 1.7), m.timber, true)
	L.box(holder, "shrine_rail_ws", Vector3(44.0, SHRINE_Y + 0.5, -15.15), Vector3(0.36, 1.0, 9.3), m.timber, true)
	L.box(holder, "shrine_rail_s", Vector3(49.65, SHRINE_Y + 0.55, -10.72), Vector3(11.5, 1.1, 0.36), m.timber, true)
	L.box(holder, "shrine_rail_cap", Vector3(49.65, SHRINE_Y + 1.14, -10.72), Vector3(11.6, 0.1, 0.40), m.lacquer, false)

	# Towering Black-Timber Swordsmith Mountain Shrine Pavilion (visual roof eaves non-solid for clean headroom).
	var col_xs := [44.6, 54.6]
	var col_zs := [-24.6, -19.2, -14.8, -11.2]
	for cx: float in col_xs:
		for cz: float in col_zs:
			L.cylinder(holder, "shrine_pillar", Vector3(cx, SHRINE_Y + 2.2, cz), 0.24, 4.4, m.timber, true, 10)
			L.box(holder, "shrine_bracket", Vector3(cx, SHRINE_Y + 4.1, cz), Vector3(0.75, 0.26, 0.75), m.lacquer, false)
	# Perimeter tie-beams & double-tiered dark-slate mountain eaves (strictly inside x 43.8..55.4, z -25.4..-10.6).
	L.box(holder, "shrine_beam_w", Vector3(44.6, SHRINE_Y + 4.35, -17.9), Vector3(0.32, 0.36, 13.8), m.timber, false)
	L.box(holder, "shrine_beam_e", Vector3(54.6, SHRINE_Y + 4.35, -17.9), Vector3(0.32, 0.36, 13.8), m.timber, false)
	L.box(holder, "shrine_beam_n", Vector3(49.6, SHRINE_Y + 4.35, -24.6), Vector3(10.4, 0.36, 0.32), m.timber, false)
	L.box(holder, "shrine_beam_s", Vector3(49.6, SHRINE_Y + 4.35, -11.2), Vector3(10.4, 0.36, 0.32), m.timber, false)

	# Tiered dark-slate gabled eaves (two-step upward silhouette with vermilion fascia & bronze ridge).
	L.box(holder, "shrine_eave_low_w", Vector3(46.8, SHRINE_Y + 4.78, -17.9), Vector3(5.6, 0.22, 14.4), m.slate, false).rotation.z = 0.24
	L.box(holder, "shrine_eave_low_e", Vector3(52.4, SHRINE_Y + 4.78, -17.9), Vector3(5.6, 0.22, 14.4), m.slate, false).rotation.z = -0.24
	L.box(holder, "shrine_eave_hi_w", Vector3(47.9, SHRINE_Y + 5.75, -17.9), Vector3(3.6, 0.2, 13.6), m.slate, false).rotation.z = 0.32
	L.box(holder, "shrine_eave_hi_e", Vector3(51.3, SHRINE_Y + 5.75, -17.9), Vector3(3.6, 0.2, 13.6), m.slate, false).rotation.z = -0.32
	L.box(holder, "shrine_ridge", Vector3(49.6, SHRINE_Y + 6.38, -17.9), Vector3(0.42, 0.36, 14.0), m.timber, false)
	L.box(holder, "shrine_ridge_trim", Vector3(49.6, SHRINE_Y + 6.62, -17.9), Vector3(0.24, 0.18, 14.2), m.bronze, false)
	for fz: float in [-24.9, -10.9]:
		L.cone(holder, "shrine_finial", Vector3(49.6, SHRINE_Y + 6.95, fz), 0.22, 0.04, 0.65, m.bronze, 6)
	# Hanging bronze wind-chimes & crimson banners beneath the west shrine eaves.
	for cz: float in [-23.0, -17.8, -12.6]:
		_wind_chime(holder, rt, Vector3(44.3, SHRINE_Y + 4.2, cz))
	_wind_banner(holder, rt, Vector3(44.2, SHRINE_Y + 4.1, -20.8), 1.55)
	_wind_banner(holder, rt, Vector3(44.2, SHRINE_Y + 4.1, -15.2), 1.55)

	# Giant rotating Iron & Timber Gale-Wheel mounted on the west shrine gable (x 44.3, y 9.6, z -17.8).
	var wheel := Node3D.new()
	wheel.name = "ForgeGaleWheel"
	wheel.position = Vector3(44.25, SHRINE_Y + 2.85, -17.8)
	holder.add_child(wheel)
	rt.gale_wheel = wheel
	L.cylinder(wheel, "wheel_hub", Vector3.ZERO, 0.34, 0.5, m.bronze, false, 10).rotation.z = PI * 0.5
	for i in 8:
		var ang := float(i) * TAU / 8.0
		var spoke := L.box(wheel, "wheel_spoke_%d" % i, Vector3(0.0, cos(ang) * 0.95, sin(ang) * 0.95), Vector3(0.14, 1.9, 0.14), m.iron, false)
		spoke.rotation.x = ang
		var blade := L.box(wheel, "wheel_vane_%d" % i, Vector3(0.0, cos(ang) * 1.65, sin(ang) * 1.65), Vector3(0.52, 0.56, 0.08), m.lacquer, false)
		blade.rotation.x = ang + 0.35

	# Forge Hearth Pit, Crucible Anvil, Iron Clamp & Ashen Half-Blade at BLADE_POS.
	L.box(holder, "hearth_curb", BLADE_POS + Vector3(0.0, 0.18, 0.0), Vector3(3.4, 0.36, 4.2), m.stone, false)
	L.box(holder, "hearth_coals", BLADE_POS + Vector3(0.0, 0.37, 0.0), Vector3(2.8, 0.08, 3.6), m.ember, false)
	L.box(holder, "crucible_anvil", BLADE_POS + Vector3(0.0, 0.65, 0.0), Vector3(1.5, 0.9, 2.0), m.iron, true)
	L.box(holder, "anvil_trim", BLADE_POS + Vector3(0.0, 1.12, 0.0), Vector3(1.62, 0.1, 2.12), m.bronze, false)

	# Iron Crucible Clamp jaws holding the blade until unlocked by Gale-Bellows or Drop-Hammer.
	var clamp_n := Node3D.new()
	clamp_n.name = "CrucibleClamp"
	clamp_n.position = BLADE_POS + Vector3(0.0, 1.38, 0.0)
	holder.add_child(clamp_n)
	rt.clamp_node = clamp_n
	for side: float in [-1.0, 1.0]:
		L.box(clamp_n, "clamp_jaw", Vector3(0.0, 0.0, side * 0.38), Vector3(0.86, 0.44, 0.24), m.iron, false)
	L.box(clamp_n, "clamp_seal", Vector3(0.0, 0.16, 0.0), Vector3(0.92, 0.18, 0.96), m.bronze, false)

	# White-hot Gale-Bellows flame & ember plume (ignites on Route A).
	var hflame := L.cone(holder, "hearth_gale_flame", BLADE_POS + Vector3(0.0, 1.45, 0.0), 0.72, 0.08, 1.9, m.ember, 8)
	hflame.visible = false
	rt.hearth_flame = hflame
	(rt.flames as Array).append(hflame)
	rt.hearth_light = _omni(holder, BLADE_POS + Vector3(0.0, 2.3, 0.0), EMBER_C, 1.8, 13.0)
	rt.hearth_embers = _add_ember_particles(holder, BLADE_POS + Vector3(0.0, 1.1, 0.0), EMBER_C)

	# Sculpted Ashen Half-Blade (broken sword half: hilt, iron tsuba, fractured damascus steel blade).
	var blade := Node3D.new()
	blade.name = "AshenHalfBlade"
	blade.position = BLADE_POS + Vector3(0.0, 1.24, 0.0)
	holder.add_child(blade)
	rt.blade_node = blade
	L.cylinder(blade, "blade_grip", Vector3(0.0, -0.26, 0.0), 0.055, 0.42, m.lacquer, false, 8)
	L.cylinder(blade, "blade_tsuba", Vector3(0.0, -0.02, 0.0), 0.18, 0.06, m.bronze, false, 10)
	L.box(blade, "blade_steel", Vector3(0.0, 0.42, 0.0), Vector3(0.045, 0.84, 0.16), m.blade, false)
	var fracture := L.box(blade, "blade_fracture", Vector3(0.0, 0.84, 0.02), Vector3(0.05, 0.14, 0.14), m.ember, false)
	fracture.rotation.x = 0.48
	# Slightly west of the hearth glow so the two lights don't stack.
	rt.blade_light = _omni(holder, BLADE_POS + Vector3(-0.6, 2.0, 0.0), BLADE_C, 1.8, 10.0)
	# Under the gable eaves, clear of the slate, falling on the anvil.
	L.focus_light(holder, BLADE_POS + Vector3(-2.6, 5.0, 0.0), BLADE_POS + Vector3(0.0, 1.1, 0.0), LANTERN_C, 3.8, 28.0, 0.22)
	# Between the clamp and the hanging hammer head.
	rt.blade_label = _label(holder, m, BLADE_POS + Vector3(-0.74, 2.4, 0.0), -PI * 0.5, "CRUCIBLE CLAMP", BLADE_C, 24, {"chain": 2.7, "room": "ASHEN HALF-BLADE  •  TAKEN"})

	# Route B: Forging Drop-Hammer suspended over the Crucible, Rafter Gallery Stair 4, Winch & Shootable Tension Pin.
	L.hanging_chain(holder, BLADE_POS + Vector3(0.0, 4.3, -0.45), BLADE_POS + Vector3(0.0, 2.9, -0.45), 0.07, m.iron)
	L.hanging_chain(holder, BLADE_POS + Vector3(0.0, 4.3, 0.45), BLADE_POS + Vector3(0.0, 2.9, 0.45), 0.07, m.iron)
	var hhead := Node3D.new()
	hhead.name = "ForgingDropHammer"
	hhead.position = Vector3(BLADE_POS.x, SHRINE_Y + 3.1, BLADE_POS.z)
	holder.add_child(hhead)
	rt.hammer_head = hhead
	L.box(hhead, "hammer_block", Vector3.ZERO, Vector3(1.15, 0.85, 1.55), m.iron, false)
	L.box(hhead, "hammer_band", Vector3(0.0, 0.0, 0.0), Vector3(1.22, 0.18, 1.62), m.bronze, false)

	# Shootable Tension Pin target hanging cleanly between the Rafter Gallery and Crucible (PIN_POS).
	var pin := Node3D.new()
	pin.name = "DropHammerTensionPin"
	pin.position = PIN_POS
	holder.add_child(pin)
	rt.pin_node = pin
	L.hanging_chain(pin, Vector3(0.0, 1.4, 0.0), Vector3.ZERO, 0.06, m.iron)
	L.cylinder(pin, "pin_core", Vector3.ZERO, 0.26, 0.52, m.ember, false, 10)
	L.box(pin, "pin_ring", Vector3.ZERO, Vector3(0.62, 0.16, 0.62), m.bronze, false)
	_label(pin, m, Vector3(-0.09, 0.65, 0.0), -PI * 0.5, "TENSION PIN", EMBER_C, 20)

	# Stair 4 (y 6.8 -> 8.4) climbing east to the Rafter Gallery along the Shrine's south bay.
	L.staircase(holder, "forge_stair_4", STAIR_4_A, STAIR_4_B, 2.0, m.timber, m.lacquer)
	L.slab(holder, "rafter_gallery", Rect2(50.3, -14.8, 5.2, 4.3), RAFTER_Y, m.timber, RAFTER_Y - SHRINE_Y)
	L.box(holder, "rafter_rail_n", Vector3(52.9, RAFTER_Y + 0.5, -14.62), Vector3(5.2, 1.0, 0.32), m.timber, true)
	L.box(holder, "rafter_rail_s", Vector3(52.9, RAFTER_Y + 0.5, -10.7), Vector3(5.2, 1.0, 0.32), m.timber, true)
	L.box(holder, "rafter_rail_w", Vector3(50.48, RAFTER_Y + 0.5, -14.1), Vector3(0.32, 1.0, 1.4), m.timber, true)

	# Drop-Hammer Release Winch on the Rafter Gallery (HAMMER_POS).
	L.box(holder, "hammer_winch_stand", HAMMER_POS + Vector3(0.0, 0.45, 0.0), Vector3(0.95, 0.9, 0.8), m.iron, true)
	L.cylinder(holder, "hammer_winch_drum", HAMMER_POS + Vector3(0.0, 1.02, 0.0), 0.26, 0.85, m.bronze, false, 10).rotation.x = PI * 0.5
	rt.hammer_label = _label(holder, m, HAMMER_POS + Vector3(0.46, 1.85, 0.0), -PI * 0.5, "DROP-HAMMER WINCH", LANTERN_C, 22, {"post": 1.85, "room": "DROP-HAMMER  •  RELEASED"})
	_omni(holder, HAMMER_POS + Vector3(-0.6, 1.8, 0.0), EMBER_C, 1.6, 7.5)
	_omni(holder, Vector3(47.2, SHRINE_Y + 3.4, -18.5), LANTERN_C, 1.6, 15.0)


static func _build_props(game, holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Ash-Smith's Chronicle cedar lectern near the west doorway.
	L.box(holder, "chronicle_base", LOG_POS + Vector3(0.0, 0.5, 0.0), Vector3(0.85, 1.0, 0.72), m.timber, true)
	L.box(holder, "chronicle_board", LOG_POS + Vector3(0.0, 1.08, 0.0), Vector3(0.62, 0.12, 0.46), m.lacquer, false)
	_omni(holder, LOG_POS + Vector3(0.0, 1.65, 0.0), LANTERN_C, 1.4, 6.0)
	_label(holder, m, LOG_POS + Vector3(0.0, 1.85, 0.3), PI, "ASH-SMITH'S CHRONICLE", LANTERN_C, 22, {"post": 1.85})

	# Pickups & systemic alchemical cask (all forge_ prefixed).
	if is_instance_valid(game.level_root) and not game.level_root.has_meta("chapter_id"):
		game.level_root.set_meta("chapter_id", CHAPTER)
	game._pickup(Vector3(29.2, TIER1_Y + 0.6, 3.8), "mana", "forge_mana_0")
	game._pickup(Vector3(51.8, 0.6, -5.5), "green", "forge_green_0")
	game._pickup(Vector3(34.2, TIER2_Y + 0.6, -22.2), "green", "forge_green_1")
	game._pickup(Vector3(53.0, SHRINE_Y + 0.6, -23.4), "flask", "forge_flask_0")
	L.add_explosive_cask(game, Vector3(49.5, SHRINE_Y, -15.4), CASK_ID)


static func _build_enemies(game, st: Dictionary, rt: Dictionary) -> void:
	game._enemy(SENTRY_HOME, false, "forge_sentry_0", false, "shrieker")
	game._enemy(RAIDER_HOME, false, "forge_raider_0", false, "shrieker")
	game._enemy(ACOLYTE_HOME, false, "forge_acolyte_0", false, "acolyte")
	game._enemy(STALKER_HOME, false, "forge_stalker_0", false, "stalker")
	game._enemy(WATCH_HOME, false, "forge_watch_0", false, "acolyte")
	game._enemy(WARDEN_HOME, true, WARDEN_ID, false, "executioner")

	var homes := {
		"forge_sentry_0": SENTRY_HOME,
		"forge_raider_0": RAIDER_HOME,
		"forge_acolyte_0": ACOLYTE_HOME,
		"forge_stalker_0": STALKER_HOME,
		"forge_watch_0": WATCH_HOME,
		WARDEN_ID: WARDEN_HOME,
	}
	for e: CharacterBody3D in game.enemies:
		if not is_instance_valid(e):
			continue
		var eid := str(e.get_meta("id", ""))
		if homes.has(eid):
			e.set_meta("home_pos", homes[eid])
		if eid == WARDEN_ID:
			rt.warden = e
			if bool(st.get("forge_gale_fired", false)):
				e.set_meta("shield_hp", 0)
				e.set_meta("has_shield", false)
