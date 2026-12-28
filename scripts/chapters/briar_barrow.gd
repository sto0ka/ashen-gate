extends RefCounted

## CHAPTER XVII — THE CROWN OF BRIARS: the east Briar Barrow (part of ch17_briars).
##
## A windswept gothic burial ground and layered mausoleum complex. The parent
## chapter owns the adjoining hub, travel, checkpoints and music; this district
## owns everything inside x 14..60, z -22..22, ground floor at y 0, entered
## from the hub through the clear west passage at x 14, z ±3.5, y 0..5.
##
## THREE INTERCONNECTED LAYERS:
##   · Ground (y 0.0)       — Windswept Burial Ground (west, x 14..38) and the
##                            roofless Briar Mausoleum Sanctum (east, x 38..60).
##   · Raised (y 3.6)       — North Ridge & Ruined Cloister (x 31..59.5, z -21.5..-12)
##                            overlooking both the graves and the Sanctum bier.
##   · Subterranean (y -3.2)— The Sunken Root-Vault beneath the south yard
##                            (x 27..59.5, z 14.6..21.5), linked by two-way stairs.
##
## SYSTEMIC PUZZLE — TWO WAYS PAST THE BRIAR GATE TO THE SILVER THORN:
##   · PYRE & GALE ("pyre") — Kindle both Pitch-Cairns (north & south yard; by
##                            [E] or by Cinder Thurible fire) and align the
##                            Bronze Wind-Vane East on the North Ridge (in any
##                            order). The Barrow gale drives ember-fire through
##                            the inlaid stone wind-flues, withering the Grand
##                            Briar Gate and shattering the Briar-Knight's shield.
##   · ROOT-CRYPT ("crypt") — Descend the south burial stair into the Root-Vault,
##                            pull the Counterweight Chain-Winch to sever the
##                            Heart-Taproot and raise the Crypt Portcullis, then
##                            climb the inner crypt stair behind the Briar-Knight.
##
## SHORTCUT & SECRET:
##   · POSTERN SHORTCUT     — A barred iron gate at x 38, z -7.5 cannot open
##                            from the burial ground; unbarring its latch from
##                            inside the Sanctum opens a fast lane back west.
##   · HIDDEN CACHE         — The Gravedigger's Silver Reliquary (st.barrow_secret)
##                            tucked behind a collapsed arch at the east end of
##                            the Raised North Cloister.
##
## State is JSON-safe, every key and entity ID prefixed barrow_. Runtime node
## references live in level_root metadata under META_KEY.

const Signs = preload("res://scripts/signs.gd")
const L = preload("res://scripts/level_builder.gd")

const CHAPTER := "ch17_briars"
const META_KEY := &"barrow_runtime"

# Strict footprint (all geometry stays inside).
const X_MIN := 14.0
const X_MAX := 60.0
const Z_MIN := -22.0
const Z_MAX := 22.0
const FLOOR_Y := 0.0
const CLOISTER_Y := 3.6
const CRYPT_Y := -3.2
const WALL_H := 8.0
const DOOR_HALF := 3.5
const DOOR_H := 5.0

# Mausoleum partition at x 38.
const MAUS_X := 38.0
const MAUS_H := 7.4
const BRIAR_DOOR_HALF := 3.0
const BRIAR_DOOR_H := 4.6
const POSTERN_Z := -7.5
const POSTERN_HALF := 2.0
const POSTERN_H := 4.2

# Landmarks & interaction positions (every *_USE stands cleanly outside solid meshes).
const WEST_ENTRY := Vector3(14.0, 0.0, 0.0)
const LOG_POS := Vector3(17.8, 0.0, -5.6)
const LOG_USE := Vector3(17.8, 0.0, -4.4)
const PYRE_N := Vector3(25.0, 0.0, -8.5)
const PYRE_N_USE := Vector3(25.0, 0.0, -6.9)
const PYRE_S := Vector3(26.0, 0.0, 8.5)
const PYRE_S_USE := Vector3(26.0, 0.0, 6.9)
const VANE_POS := Vector3(35.0, CLOISTER_Y, -18.8)
const VANE_USE := Vector3(35.0, CLOISTER_Y, -17.0)
const BRIAR_GATE_OUT := Vector3(36.8, 0.0, 0.0)
const POSTERN_OUT := Vector3(36.8, 0.0, POSTERN_Z)
const POSTERN_IN := Vector3(39.4, 0.0, POSTERN_Z)
const WINCH_POS := Vector3(44.5, CRYPT_Y, 15.8)
const WINCH_USE := Vector3(44.5, CRYPT_Y, 17.5)
const CRYPT_GATE_X := 49.5
const THORN_POS := Vector3(54.2, 0.0, -1.5)
const THORN_USE := Vector3(52.1, 0.0, -1.5)
const SECRET_POS := Vector3(57.2, CLOISTER_Y, -19.2)
const SECRET_USE := Vector3(55.8, CLOISTER_Y, -18.2)

# Staircase endpoints (smooth ~20-degree two-way slopes).
const CLOISTER_STAIR_A := Vector3(21.0, 0.0, -17.0)
const CLOISTER_STAIR_B := Vector3(31.0, CLOISTER_Y, -17.0)
const CRYPT_STAIR_A := Vector3(19.0, 0.0, 16.5)
const CRYPT_STAIR_B := Vector3(28.0, CRYPT_Y, 16.5)
const CRYPT_EXIT_A := Vector3(54.5, CRYPT_Y, 14.8)
const CRYPT_EXIT_B := Vector3(54.5, 0.0, 6.0)

# Tactical enemy home positions.
const WARDEN_HOME := Vector3(46.5, 0.05, 0.0)
const HOUND_HOME := Vector3(27.0, 0.05, -5.5)
const CANTOR_HOME := Vector3(32.5, 0.05, 6.5)
const WATCH_HOME := Vector3(45.0, CLOISTER_Y + 0.05, -16.5)
const STALKER_HOME := Vector3(37.5, CRYPT_Y + 0.05, 17.8)

const REACH := 2.2
const GUST_PERIOD := 14.0

const WARDEN_ID := "barrow_warden"

# Palette: lichen slate, black-iron briars, aged bronze, pitch-ember, pale silver moonlight.
const SLATE := Color("555d63")
const MOSS := Color("3b4442")
const BRIAR := Color("22252a")
const BONE := Color("cfc8b8")
const BRONZE := Color("a28656")
const EMBER := Color("ff8c3c")
const SILVER := Color("cfe6ff")
const TORCH_C := Color("e89b4a")
const ROOT_SAP := Color("9a4c56")


# =============================================================================
# Public RefCounted API
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"barrow_done": false,
		"barrow_secret": false,
		"barrow_seen": false,
		"barrow_method": "",
		"barrow_pyre_n": false,
		"barrow_pyre_s": false,
		"barrow_vane": false,
		"barrow_gate_open": false,
		"barrow_crypt": false,
		"barrow_shortcut": false,
		"barrow_log_read": false,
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
	holder.name = "BriarBarrow"
	root.add_child(holder)
	var rt := {
		"holder": holder,
		"time": 0.0,
		"gust_timer": 4.0,
		"mats": _make_mats(game),
		"censers": [],
		"flames": [],
		"pyre_nodes": {},
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_graveyard(holder, rt)
	_build_cloister(holder, rt)
	_build_crypt(holder, rt)
	_build_mausoleum(holder, rt)
	_build_props(game, holder, rt)
	_build_enemies(game, st, rt)
	_sync(game, st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	var p := _player_pos(game)
	if not bool(st.barrow_seen) and _inside(p):
		_enter(game, st)
	_check_cinder_bolts(game, st, rt)
	if not bool(st.barrow_gate_open) and bool(st.barrow_pyre_n) and bool(st.barrow_pyre_s) and bool(st.barrow_vane):
		_open_briar_gate(game, st, rt)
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
	var p := _player_pos(game)
	if not _inside(p, 1.0):
		return ""

	# Primary relic on the Sanctum bier.
	if _near(p, THORN_USE, 2.3) or _near(p, THORN_POS, 2.4):
		return _thorn_prompt(game, st, rt, use)

	# Postern Shortcut Gate — barred from west, unbarred from east inside Sanctum.
	if not bool(st.barrow_shortcut):
		if p.x >= MAUS_X and _near(p, POSTERN_IN, 2.1):
			return _postern_in_prompt(game, st, rt, use)
		if p.x < MAUS_X and _near(p, POSTERN_OUT, 2.1):
			return _postern_out_prompt(game, use)

	# Route A — Pitch-Cairns & Bronze Wind-Vane.
	if not bool(st.barrow_pyre_n) and (_near(p, PYRE_N, 2.5) or _near(p, PYRE_N_USE, REACH)):
		return _pyre_prompt(game, st, rt, "n", use)
	if not bool(st.barrow_pyre_s) and (_near(p, PYRE_S, 2.5) or _near(p, PYRE_S_USE, REACH)):
		return _pyre_prompt(game, st, rt, "s", use)
	if not bool(st.barrow_vane) and (_near(p, VANE_POS, 2.5) or _near(p, VANE_USE, REACH)):
		return _vane_prompt(game, st, rt, use)

	# Sealed Briar Gate exterior inspect.
	if not bool(st.barrow_gate_open) and p.x < MAUS_X and _near(p, BRIAR_GATE_OUT, 2.2):
		if use:
			st.barrow_seen = true
			_sound(game, "timber_groan", BRIAR_GATE_OUT + Vector3.UP * 1.4, 0.85)
			_msg(game, "KINDLE CAIRNS + TURN VANE EAST  •  OR DESCEND CRYPT", 3.4)
		return "BRIAR GATE  •  WITHER BY PYRE OR GO BELOW"

	# Route B — Subterranean Counterweight Winch.
	if not bool(st.barrow_crypt) and (_near(p, WINCH_POS, 2.5) or _near(p, WINCH_USE, 2.4)):
		return _winch_prompt(game, st, rt, use)

	# Optional hidden cache on the east Raised Cloister.
	if not bool(st.barrow_secret) and (_near(p, SECRET_POS, 2.5) or _near(p, SECRET_USE, 2.4)):
		return _secret_prompt(game, st, rt, use)

	# Sexton's Ledger near entry (hints both routes).
	if _near(p, LOG_POS, 2.3) or _near(p, LOG_USE, 2.2):
		return _log_prompt(game, st, use)

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("barrow_done", false)):
		return {"text": "SILVER THORN WON  •  RETURN WEST", "target": WEST_ENTRY}
	var open_way := bool(st.get("barrow_gate_open", false)) or bool(st.get("barrow_crypt", false)) or bool(st.get("barrow_shortcut", false))
	if open_way:
		return {"text": "CLAIM THE SILVER THORN", "target": THORN_USE}
	var pn := bool(st.get("barrow_pyre_n", false))
	var ps := bool(st.get("barrow_pyre_s", false))
	var vane := bool(st.get("barrow_vane", false))
	if pn and ps and not vane:
		return {"text": "TURN RIDGE WIND-VANE EAST", "target": VANE_USE}
	if pn and not ps:
		return {"text": "KINDLE SOUTH CAIRN  •  OR CRYPT", "target": PYRE_S_USE}
	if ps and not pn:
		return {"text": "KINDLE NORTH CAIRN  •  OR CRYPT", "target": PYRE_N_USE}
	if vane and not (pn and ps):
		return {"text": "KINDLE BOTH PITCH-CAIRNS", "target": PYRE_N_USE}
	if not bool(st.get("barrow_seen", false)):
		return {"text": "ENTER THE BRIAR BARROW", "target": WEST_ENTRY}
	return {"text": "KINDLE CAIRNS  •  OR DESCEND CRYPT", "target": PYRE_N_USE}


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
# State hygiene & spatial helpers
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
		"barrow_done", "barrow_secret", "barrow_seen",
		"barrow_pyre_n", "barrow_pyre_s", "barrow_vane",
		"barrow_gate_open", "barrow_crypt", "barrow_shortcut", "barrow_log_read",
	]:
		st[k] = bool(st[k])
	if bool(st.barrow_pyre_n) and bool(st.barrow_pyre_s) and bool(st.barrow_vane):
		st.barrow_gate_open = true
	if not str(st.get("barrow_method", "")) in ["pyre", "crypt", "both", "postern"]:
		st["barrow_method"] = ""
	if bool(st.barrow_done) and str(st.barrow_method).is_empty():
		if bool(st.barrow_gate_open) and bool(st.barrow_crypt):
			st.barrow_method = "both"
		elif bool(st.barrow_crypt):
			st.barrow_method = "crypt"
		elif bool(st.barrow_gate_open) or not bool(st.barrow_shortcut):
			st.barrow_method = "pyre"
		else:
			st.barrow_method = "postern"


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
		and p.y >= CRYPT_Y - 1.5 and p.y <= WALL_H + 3.0
	)


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.2


# =============================================================================
# Interactions & systemic puzzle resolution
# =============================================================================

static func _enter(game, st: Dictionary) -> void:
	st.barrow_seen = true
	_sound(game, "wind_gust", Vector3(24.0, 2.0, 0.0), 0.92)
	_story(game, "barrow_enter", "THE BRIAR BARROW",
		"Beyond the west passage opens a wind-scoured burial ground where black-iron briars knit over leaning headstones. East across the flags stands the roofless Mausoleum, its arched gate woven shut with living thorns. On the north ridge a bronze wind-vane groans above two cold pitch-cairns; to the south, weathered stone steps sink beneath the graves into a dripping root-vault.",
		"THE BRIAR BARROW  •  SEEK THE SILVER THORN")


static func _log_prompt(game, st: Dictionary, use: bool) -> String:
	if use:
		st.barrow_log_read = true
		_sound(game, "pickup", LOG_POS + Vector3.UP, 0.85)
		_story(game, "barrow_log", "THE SEXTON'S LEDGER",
			"Carved in slate beside the gate lantern: 'No iron blade parts the Briar Gate while the wind feeds it. Two ways remain to the Silver Thorn: kindle both pitch-cairns and swing the north ridge wind-vane east so the gale drives flame along the stone flues — or descend the south stairs to the root-vault and drop the counterweight that anchors the thorn-roots below.'",
			"LEDGER  •  PYRE AND GALE, OR THE ROOT-VAULT BELOW")
		return ""
	return "[ E ] READ THE SEXTON'S LEDGER"


static func _pyre_prompt(game, st: Dictionary, rt: Dictionary, side: String, use: bool) -> String:
	var key := "barrow_pyre_" + side
	if bool(st.get(key, false)):
		return ""
	if use:
		_kindle_pyre(game, st, rt, side)
		return ""
	return "[ E ] KINDLE NORTH PITCH-CAIRN" if side == "n" else "[ E ] KINDLE SOUTH PITCH-CAIRN"


static func _kindle_pyre(game, st: Dictionary, rt: Dictionary, side: String) -> void:
	var key := "barrow_pyre_" + side
	if bool(st.get(key, false)):
		return
	st[key] = true
	var pos := PYRE_N if side == "n" else PYRE_S
	_sound(game, "slag_surge", pos + Vector3.UP * 1.2, 1.15)
	_sync(game, st, rt)
	if bool(st.barrow_pyre_n) and bool(st.barrow_pyre_s) and bool(st.barrow_vane):
		_open_briar_gate(game, st, rt)
	elif bool(st.barrow_pyre_n) and bool(st.barrow_pyre_s):
		_banner(game, "BOTH PITCH-CAIRNS BURN", EMBER)
		_msg(game, "BOTH CAIRNS LIT  •  TURN THE RIDGE WIND-VANE EAST", 3.6)
	else:
		var other := "SOUTH" if side == "n" else "NORTH"
		_msg(game, "PITCH-CAIRN KINDLED  •  LIGHT THE %s CAIRN" % other, 3.2)


static func _vane_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.barrow_vane):
		return ""
	if use:
		st.barrow_vane = true
		_sound(game, "gear_grind", VANE_POS + Vector3.UP * 1.5, 0.9)
		_sound(game, "wind_gust", VANE_POS + Vector3.UP * 2.5, 1.05)
		_sync(game, st, rt)
		if bool(st.barrow_pyre_n) and bool(st.barrow_pyre_s):
			_open_briar_gate(game, st, rt)
		else:
			_banner(game, "WIND-VANE ALIGNED EAST", BRONZE)
			_msg(game, "THE BARROW GALE DRIVES EAST  •  KINDLE BOTH CAIRNS", 3.6)
		return ""
	return "[ E ] TURN WIND-VANE EAST"


static func _open_briar_gate(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.barrow_gate_open):
		return
	st.barrow_gate_open = true
	_sync(game, st, rt)
	_sound(game, "slag_surge", Vector3(MAUS_X, 2.0, 0.0), 0.92)
	_sound(game, "gate_grind", Vector3(MAUS_X, 2.0, 0.0), 0.85)
	# Systemic combat payoff: the ember-gale breaks the Briar-Knight's thorn-shield.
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
	_banner(game, "THE BRIAR GATE WITHERS", EMBER)
	_story(game, "barrow_gate_wither", "THE PYRE GALE",
		"Caught by the ridge wind-vane, the burial gale roared down both stone flues and swept twin ribbons of pitch-fire straight into the Briar Gate. The iron thorns blackened, cracked, and fell away — and inside the sanctum, the flare sheared the briar-shield straight off the arm of the guard inside.",
		"THE BRIAR GATE BURNS OPEN  •  THE KNIGHT'S SHIELD SHATTERS")


static func _winch_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.barrow_crypt):
		return ""
	if use:
		st.barrow_crypt = true
		_sync(game, st, rt)
		_sound(game, "chain_snap", WINCH_POS + Vector3.UP * 1.4, 0.9)
		_sound(game, "gate_grind", Vector3(CRYPT_GATE_X, CRYPT_Y + 1.5, 17.8), 0.82)
		_banner(game, "HEART-TAPROOT SEVERED", BRONZE)
		_story(game, "barrow_crypt_winch", "THE ROOT-VAULT COUNTERWEIGHT",
			"The rusted brake gave way and the granite counterweight plunged into the pit, tearing the great iron-black taproot loose from the vault ceiling. Ahead in the catacomb, the crypt portcullis ground upward into the stone, exposing the narrow stair rising behind the mausoleum's guardian.",
			"CRYPT PORTCULLIS RAISED  •  ASCEND INTO THE SANCTUM")
		return ""
	return "[ E ] DROP THE COUNTERWEIGHT WINCH"


static func _postern_out_prompt(game, use: bool) -> String:
	if use:
		_sound(game, "chain_strain", POSTERN_OUT + Vector3.UP * 1.2, 0.95)
		_msg(game, "BARRED FROM THE SANCTUM SIDE", 2.8)
	return "POSTERN GATE  •  BARRED FROM INSIDE"


static func _postern_in_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.barrow_shortcut):
		return ""
	if use:
		st.barrow_shortcut = true
		_sync(game, st, rt)
		_sound(game, "iron_release", POSTERN_IN + Vector3.UP * 1.2, 1.0)
		_banner(game, "SHORTCUT UNLOCKED  •  POSTERN GATE", SILVER)
		_story(game, "barrow_shortcut_open", "THE POSTERN SHORTCUT",
			"I lifted the heavy iron bar from the sanctum side and swung the postern grille clear. The burial ground and the west passage back to the hub now lie straight ahead, no longer walled behind the thorns.",
			"POSTERN SHORTCUT UNBARRED")
		return ""
	return "[ E ] UNBAR THE POSTERN SHORTCUT"


static func _secret_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.barrow_secret):
		return ""
	if int(game.flasks) >= 5:
		return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
	if use:
		st.barrow_secret = true
		_sync(game, st, rt)
		game.mana = mini(int(game.max_mana), int(game.mana) + 40)
		game.green_mana = mini(int(game.max_mana), int(game.green_mana) + 25)
		game.flasks = mini(5, int(game.flasks) + 1)
		if game.has_method("_refresh_hud_numbers"):
			game._refresh_hud_numbers()
		_sound(game, "pickup", SECRET_POS + Vector3.UP * 0.6, 1.05)
		_banner(game, "GRAVEDIGGER'S RELIQUARY  •  +1 FLASK", SILVER)
		_story(game, "barrow_secret_found", "THE GRAVEDIGGER'S RELIQUARY",
			"Behind the fallen cloister arch sits a silver-bound casket wedged beside a worn iron spade. Inside rest a sealed flask, pale mana-salts, and a strip of vellum signed only by the last sexton: 'When the crown grew thorns, we buried its bearers beneath stone and kept the east cloister dark so the wind would forget this cache.'",
			"SECRET CACHE  •  +1 FLASK AND MANA")
		return ""
	return "[ E ] OPEN THE GRAVEDIGGER'S RELIQUARY"


static func _thorn_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.barrow_done):
		return "THE SILVER THORN  •  CLAIMED"
	if use:
		_take_thorn(game, st, rt)
		return ""
	return "[ E ] CLAIM THE SILVER THORN"


static func _take_thorn(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.barrow_done):
		return
	st.barrow_done = true
	if bool(st.barrow_gate_open) and bool(st.barrow_crypt):
		st.barrow_method = "both"
	elif bool(st.barrow_crypt):
		st.barrow_method = "crypt"
	elif bool(st.barrow_gate_open) or not bool(st.barrow_shortcut):
		st.barrow_method = "pyre"
	else:
		st.barrow_method = "postern"
	_sync(game, st, rt)
	_sound(game, "pickup", THORN_POS + Vector3.UP * 1.3, 1.0)
	_sound(game, "resonance_wave", THORN_POS + Vector3.UP * 1.3, 1.1)
	_banner(game, "THE SILVER THORN IS YOURS", SILVER)
	var body := ""
	if str(st.barrow_method) == "both":
		body = "I burned the Briar Gate out of the wind and severed its taproot beneath the crypt alike, leaving the mausoleum stripped of every ward before I lifted the Silver Thorn from its basalt bier. Cold as hoarfrost, light as a needle, it hums against my palm."
	elif str(st.barrow_method) == "crypt":
		body = "While the Briar Gate still clung shut to the front arch, I came up through the weeping root-vault behind the guardian and lifted the Silver Thorn from its bier. The living thorns never felt the hand that bypassed them from below."
	elif str(st.barrow_method) == "postern":
		body = "The postern stood open when I reached the mausoleum wall, and I walked in through the side gate without breaking the Briar Gate or going down into the root-vault. On the basalt bier the Silver Thorn lay cold and pale as hoarfrost, humming against my palm."
	else:
		body = "Driven east by the ridge wind-vane, the pitch-cairn flame turned the Briar Gate to ash and cracked its guardian's shield. I walked the moonlit nave and lifted the Silver Thorn from the basalt bier — sharp, pale, and humming with old frost."
	_story(game, "barrow_thorn_taken", "THE SILVER THORN", body, "THE SILVER THORN IS YOURS  •  RETURN WEST")


static func _check_cinder_bolts(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.barrow_pyre_n) and bool(st.barrow_pyre_s):
		return
	var bolts: Variant = game.get("bolts")
	if not (bolts is Array):
		return
	for bolt: Variant in bolts:
		if not (bolt is Dictionary):
			continue
		if str((bolt as Dictionary).get("kind", "")) != "cinder":
			continue
		var node: Variant = (bolt as Dictionary).get("node")
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var bp := (node as Node3D).global_position
		if not bool(st.barrow_pyre_n) and bp.distance_to(PYRE_N + Vector3.UP * 1.1) < 2.6:
			_kindle_pyre(game, st, rt, "n")
		if not bool(st.barrow_pyre_s) and bp.distance_to(PYRE_S + Vector3.UP * 1.1) < 2.6:
			_kindle_pyre(game, st, rt, "s")


# =============================================================================
# Runtime wind, animation & visual sync
# =============================================================================

static func _step_wind(game, rt: Dictionary, p: Vector3, dt: float) -> void:
	rt.gust_timer = float(rt.gust_timer) - dt
	if float(rt.gust_timer) <= 0.0:
		rt.gust_timer = GUST_PERIOD
		if _inside(p) and p.y > -1.0:
			_sound(game, "wind_gust", Vector3(clampf(p.x + 4.0, X_MIN + 2.0, X_MAX - 2.0), p.y + 3.0, p.z), 0.94)


static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var t := float(rt.time)
	var gust := 0.5 + 0.5 * sin(t * (TAU / GUST_PERIOD))
	# Hanging iron wind-censers sway with the Barrow gale.
	var censers: Array = rt.get("censers", [])
	for i in censers.size():
		var c: Variant = censers[i]
		if is_instance_valid(c):
			var phase := t * 1.85 + float(i) * 1.1
			var amp := 0.14 + gust * 0.16
			(c as Node3D).rotation.z = sin(phase) * amp
			(c as Node3D).rotation.x = cos(phase * 0.7) * (amp * 0.5)

	# Bronze wind-vane rotates smoothly toward East (+X) when aligned, else trembles NW.
	var vane_head: Node3D = rt.get("vane_head")
	if is_instance_valid(vane_head):
		var target_yaw := 0.0 if bool(st.get("barrow_vane", false)) else (-PI * 0.65 + sin(t * 1.3) * 0.14)
		vane_head.rotation.y = lerp_angle(vane_head.rotation.y, target_yaw, minf(1.0, dt * 4.5))

	# Gentle hover and rotation for the Silver Thorn relic.
	var thorn: Node3D = rt.get("thorn_node")
	if is_instance_valid(thorn) and thorn.visible:
		thorn.position.y = 1.48 + sin(t * 2.2) * 0.11
		thorn.rotation.y = t * 0.9

	# Subtle warm flicker on active flames.
	var flames: Array = rt.get("flames", [])
	for i in flames.size():
		var fl: Variant = flames[i]
		if is_instance_valid(fl) and (fl as Node3D).visible:
			var sc := 0.92 + 0.14 * sin(t * 8.5 + float(i) * 2.1)
			(fl as Node3D).scale = Vector3(1.0, sc, 1.0)


static func _sync(game, st: Dictionary, rt: Dictionary) -> void:
	var pn := bool(st.get("barrow_pyre_n", false))
	var ps := bool(st.get("barrow_pyre_s", false))
	var vane := bool(st.get("barrow_vane", false))
	var gate_open := bool(st.get("barrow_gate_open", false))
	var crypt_open := bool(st.get("barrow_crypt", false))
	var shortcut := bool(st.get("barrow_shortcut", false))
	var secret := bool(st.get("barrow_secret", false))
	var done := bool(st.get("barrow_done", false))

	# Pitch-Cairn flames, lights, particles & wind-flue conduits.
	var pyre_nodes: Dictionary = rt.get("pyre_nodes", {})
	for side: String in ["n", "s"]:
		var lit := pn if side == "n" else ps
		var pack: Dictionary = pyre_nodes.get(side, {})
		if is_instance_valid(pack.get("flame")):
			(pack.flame as Node3D).visible = lit
		if is_instance_valid(pack.get("light")):
			(pack.light as OmniLight3D).light_energy = 3.2 if lit else 0.0
		if is_instance_valid(pack.get("embers")):
			(pack.embers as GPUParticles3D).emitting = lit
		if is_instance_valid(pack.get("conduit")):
			L.set_floor_conduit_powered(pack.conduit, lit)
		if is_instance_valid(pack.get("label")):
			(pack.label as Label3D).text = ("NORTH CAIRN  •  LIT" if side == "n" else "SOUTH CAIRN  •  LIT") if lit else ("NORTH PITCH-CAIRN" if side == "n" else "SOUTH PITCH-CAIRN")

	# Wind-vane indicator & wind-ash drift direction.
	var vlabel: Label3D = rt.get("vane_label")
	if is_instance_valid(vlabel):
		vlabel.text = "WIND-VANE  •  EAST" if vane else "BRONZE WIND-VANE"
	var vlight: OmniLight3D = rt.get("vane_light")
	if is_instance_valid(vlight):
		vlight.light_energy = 2.6 if vane else 1.2
	var wind_p: GPUParticles3D = rt.get("wind_particles")
	if is_instance_valid(wind_p) and wind_p.process_material is ParticleProcessMaterial:
		var pm := wind_p.process_material as ParticleProcessMaterial
		pm.direction = Vector3(1.0, -0.18, 0.0) if vane else Vector3(0.45, -0.35, 0.55)
		pm.initial_velocity_min = 3.2 if vane else 1.4
		pm.initial_velocity_max = 5.2 if vane else 2.6

	# Briar Gate (Route A).
	var bgate: StaticBody3D = rt.get("briar_gate")
	if is_instance_valid(bgate):
		bgate.collision_layer = 0 if gate_open else L.LAYER_WORLD
		bgate.visible = not gate_open
	var blabel: Label3D = rt.get("briar_label")
	if is_instance_valid(blabel):
		blabel.text = "BRIAR MAUSOLEUM  •  OPEN" if gate_open else "THE BRIAR GATE"

	# Crypt Counterweight, Heart-Taproot & Portcullis (Route B).
	var cgate: StaticBody3D = rt.get("crypt_gate")
	if is_instance_valid(cgate):
		cgate.collision_layer = 0 if crypt_open else L.LAYER_WORLD
		cgate.visible = not crypt_open
	var taproot: Node3D = rt.get("taproot_node")
	if is_instance_valid(taproot):
		taproot.visible = not crypt_open
	var cweight: Node3D = rt.get("counterweight_node")
	if is_instance_valid(cweight):
		cweight.position.y = CRYPT_Y + (0.45 if crypt_open else 1.85)
	var wlabel: Label3D = rt.get("winch_label")
	if is_instance_valid(wlabel):
		wlabel.text = "COUNTERWEIGHT  •  DROPPED" if crypt_open else "COUNTERWEIGHT WINCH"

	# Postern Shortcut Gate.
	var sgate: StaticBody3D = rt.get("shortcut_gate")
	if is_instance_valid(sgate):
		sgate.collision_layer = 0 if shortcut else L.LAYER_WORLD
		sgate.visible = not shortcut
	var slabel: Label3D = rt.get("shortcut_label")
	if is_instance_valid(slabel):
		slabel.text = "POSTERN  •  OPEN" if shortcut else "POSTERN  •  BARRED"

	# Silver Thorn relic & hidden Gravedigger's Reliquary.
	var thorn: Node3D = rt.get("thorn_node")
	if is_instance_valid(thorn):
		thorn.visible = not done
	var tlight: OmniLight3D = rt.get("thorn_light")
	if is_instance_valid(tlight):
		tlight.light_energy = 0.25 if done else 3.0
	var sec: Node3D = rt.get("secret_node")
	if is_instance_valid(sec):
		sec.visible = not secret
	var slight: OmniLight3D = rt.get("secret_light")
	if is_instance_valid(slight):
		slight.light_energy = 0.0 if secret else 2.2

	# Keep Briar-Knight shield state consistent on save reload if gate was already burned open.
	var warden_ref: Variant = rt.get("warden")
	if gate_open and is_instance_valid(warden_ref) and game.enemies.has(warden_ref):
		var warden := warden_ref as CharacterBody3D
		warden.set_meta("shield_hp", 0)
		warden.set_meta("has_shield", false)


# =============================================================================
# Materials & small helper builders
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
	var gm: Dictionary = game.mats if game != null and game.get("mats") is Dictionary else {}
	return {
		"floor": gm.get("floor", _mat(Color("4d5358"), 0.0, 1.0, 0.0, 0.88)),
		"wall": gm.get("basalt", _mat(Color("2e3238"), 0.0, 1.0, 0.0, 0.86)),
		"stone": gm.get("stone", _mat(SLATE)),
		"moss": preload("res://scripts/surfaces.gd").grain(_mat(MOSS, 0.0, 1.0, 0.0, 0.92), "stone"),
		"dark": gm.get("dark", _mat(Color("23262b"))),
		"briar": _mat(BRIAR, 0.0, 1.0, 0.35, 0.62),
		"bone": gm.get("bone", _mat(BONE, 0.0, 1.0, 0.0, 0.72)),
		"iron": gm.get("iron", _mat(Color("343940"), 0.0, 1.0, 0.78, 0.45)),
		"bronze": gm.get("brass", _mat(BRONZE, 0.0, 1.0, 0.72, 0.38)),
		"timber": gm.get("timber", _mat(Color("5d4635"))),
		"ember": _mat(EMBER, 2.2),
		"ember_dim": _mat(Color("5a3826"), 0.15),
		"silver": _mat(SILVER, 1.9, 1.0, 0.6, 0.2),
		"torch": _mat(TORCH_C, 1.8),
		"sap": _mat(ROOT_SAP, 0.7),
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


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 34) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.font_size = size
	lb.pixel_size = 0.006
	lb.modulate = color
	lb.outline_size = 8
	parent.add_child(lb)
	lb.rotation = Vector3(0.0, rot_y, 0.0)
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


static func _brazier_sconce(parent: Node3D, rt: Dictionary, pos: Vector3, color := TORCH_C, reach := 9.0) -> void:
	var m: Dictionary = rt.mats
	L.cylinder(parent, "sconce_post", pos + Vector3(0.0, 0.65, 0.0), 0.14, 1.3, m.iron, false, 8)
	L.cone(parent, "sconce_bowl", pos + Vector3(0.0, 1.38, 0.0), 0.16, 0.34, 0.24, m.bronze, 8)
	var fl := L.cone(parent, "sconce_flame", pos + Vector3(0.0, 1.66, 0.0), 0.18, 0.02, 0.42, m.torch, 6)
	(rt.flames as Array).append(fl)
	_omni(parent, pos + Vector3(0.0, 1.95, 0.0), color, 2.2, reach)


static func _add_ember_particles(parent: Node3D, pos: Vector3, col: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "barrow_embers"
	p.position = pos
	p.amount = 24
	p.lifetime = 1.6
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.42
	pm.direction = Vector3(0.35, 1.0, 0.0)
	pm.spread = 22.0
	pm.gravity = Vector3(0.4, 0.6, 0.0)
	pm.initial_velocity_min = 1.1
	pm.initial_velocity_max = 2.4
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
	mat.emission_energy_multiplier = 2.0
	quad.material = mat
	p.draw_pass_1 = quad
	parent.add_child(p)
	return p


# =============================================================================
# Geometry builders — shell, burial ground, raised cloister, root-vault, mausoleum
# =============================================================================

static func _build_shell(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var cx := (X_MIN + X_MAX) * 0.5
	var xl := X_MAX - X_MIN
	var zl := Z_MAX - Z_MIN

	# Exact ground-floor (y 0.0) tiling with clean cutouts ONLY for the two crypt stairwells:
	#   Hole A (SW entry stair): x 19..28, z 14.8..18.2
	#   Hole B (SE inner stair): x 52.8..56.2, z 6.0..14.8
	L.slab(holder, "barrow_floor_north", Rect2(14.0, -22.0, 46.0, 28.0), FLOOR_Y, m.floor, 0.5)
	L.slab(holder, "barrow_floor_sw", Rect2(14.0, 6.0, 5.0, 16.0), FLOOR_Y, m.floor, 0.5)
	L.slab(holder, "barrow_floor_mid_top", Rect2(19.0, 6.0, 33.8, 8.8), FLOOR_Y, m.floor, 0.5)
	L.slab(holder, "barrow_floor_mid_bot", Rect2(19.0, 18.2, 9.0, 3.8), FLOOR_Y, m.floor, 0.5)
	L.slab(holder, "barrow_floor_se_cap", Rect2(28.0, 14.8, 32.0, 7.2), FLOOR_Y, m.floor, 0.5)
	L.slab(holder, "barrow_floor_east_strip", Rect2(56.2, 6.0, 3.8, 8.8), FLOOR_Y, m.floor, 0.5)

	# West perimeter wall (x 14..14.5) with clear west passage at z ±3.5, y 0..5.
	var wx := X_MIN + 0.25
	var leaf := Z_MAX - DOOR_HALF  # 18.5
	var full_h := WALL_H + 4.0     # y -4.0..8.0 seals subterranean sightlines cleanly
	L.box(holder, "west_wall_north", Vector3(wx, 2.0, -(DOOR_HALF + leaf * 0.5)), Vector3(0.5, full_h, leaf), m.wall)
	L.box(holder, "west_wall_south", Vector3(wx, 2.0, DOOR_HALF + leaf * 0.5), Vector3(0.5, full_h, leaf), m.wall)
	L.box(holder, "west_lintel", Vector3(wx, (DOOR_H + WALL_H) * 0.5, 0.0), Vector3(0.5, WALL_H - DOOR_H, DOOR_HALF * 2.0), m.wall)
	# Sub-floor foundation beneath the west opening (y -4..-0.5) so subterranean rays never leak.
	L.box(holder, "west_sill_deep", Vector3(wx, -2.25, 0.0), Vector3(0.5, 3.5, DOOR_HALF * 2.0), m.wall)

	# North, south, and east perimeter enclosure walls (open sky overhead).
	L.box(holder, "north_wall", Vector3(cx, WALL_H * 0.5, Z_MIN + 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	L.box(holder, "south_wall", Vector3(cx, 2.0, Z_MAX - 0.25), Vector3(xl, full_h, 0.5), m.wall)
	L.box(holder, "east_wall", Vector3(X_MAX - 0.25, 2.0, 0.0), Vector3(0.5, full_h, zl), m.wall)

	# West Barrow Gate piers, iron-thorn crown lintel, and title inscription.
	for side: float in [-1.0, 1.0]:
		var pier := Vector3(X_MIN + 0.65, 2.5, side * 3.85)
		L.box(holder, "gate_pier", pier, Vector3(0.8, 5.0, 0.7), m.stone, false)
		L.box(holder, "gate_cap", pier + Vector3(0.0, 2.65, 0.0), Vector3(0.95, 0.3, 0.85), m.bronze, false)
		_brazier_sconce(holder, rt, Vector3(X_MIN + 1.3, 0.0, side * 4.4), TORCH_C, 9.5)
	_label(holder, Vector3(X_MIN + 0.6, DOOR_H + 0.85, 0.0), PI * 0.5, "THE BRIAR BARROW", SILVER, 38)

	# Windswept ash & briar-blossom particle sheet across the open burial ground.
	var wp := GPUParticles3D.new()
	wp.name = "barrow_wind_ash"
	wp.position = Vector3(32.0, 3.8, 0.0)
	wp.amount = 110
	wp.lifetime = 4.6
	wp.preprocess = 2.0
	wp.visibility_aabb = AABB(Vector3(-18.0, -4.0, -20.0), Vector3(36.0, 8.0, 40.0))
	wp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14.0, 3.2, 18.0)
	pm.direction = Vector3(0.45, -0.35, 0.55)
	pm.spread = 18.0
	pm.gravity = Vector3(0.0, -0.25, 0.0)
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 2.6
	pm.color = Color(0.82, 0.88, 0.94, 0.55)
	pm.scale_min = 0.08
	pm.scale_max = 0.22
	wp.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.07)
	var qmat := StandardMaterial3D.new()
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.albedo_color = Color(0.82, 0.88, 0.94, 0.55)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = qmat
	wp.draw_pass_1 = quad
	holder.add_child(wp)
	rt.wind_particles = wp


static func _build_graveyard(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Processional flagstone path running east from the west gate to the Briar Gate.
	for i in 7:
		var fx := 16.5 + float(i) * 3.1
		L.box(holder, "path_flag_%d" % i, Vector3(fx, 0.02, 0.0), Vector3(2.4, 0.04, 4.4), m.stone, false)
	for side: float in [-1.0, 1.0]:
		L.box(holder, "path_curb", Vector3(26.0, 0.08, side * 2.55), Vector3(21.0, 0.16, 0.22), m.moss, false)

	# Weathered headstones, burial cairns & tactical cover across the burial yard.
	var graves: Array[Dictionary] = [
		{"pos": Vector3(20.5, 0.0, -7.2), "size": Vector3(0.45, 1.45, 1.05), "yaw": 0.12, "tilt": 0.08},
		{"pos": Vector3(22.0, 0.0, -4.8), "size": Vector3(0.42, 1.15, 0.85), "yaw": -0.18, "tilt": -0.06},
		{"pos": Vector3(28.5, 0.0, -10.2), "size": Vector3(0.52, 1.7, 1.25), "yaw": 0.08, "tilt": 0.05},
		{"pos": Vector3(31.2, 0.0, -4.8), "size": Vector3(0.5, 1.55, 1.1), "yaw": -0.1, "tilt": 0.07},
		{"pos": Vector3(20.5, 0.0, 6.2), "size": Vector3(0.48, 1.5, 1.1), "yaw": -0.14, "tilt": -0.07},
		{"pos": Vector3(23.5, 0.0, 11.2), "size": Vector3(0.55, 1.75, 1.2), "yaw": 0.15, "tilt": 0.05},
		{"pos": Vector3(29.8, 0.0, 4.6), "size": Vector3(0.54, 1.6, 1.15), "yaw": 0.09, "tilt": -0.06},
		{"pos": Vector3(33.5, 0.0, 11.5), "size": Vector3(0.58, 1.85, 1.3), "yaw": -0.12, "tilt": 0.04},
	]
	for i in graves.size():
		var g: Dictionary = graves[i]
		var sz: Vector3 = g.size
		var stn := L.box(holder, "headstone_%d" % i, g.pos + Vector3(0.0, sz.y * 0.5, 0.0), sz, m.stone, true)
		stn.rotation = Vector3(0.0, float(g.yaw), float(g.tilt))
		L.box(holder, "headstone_base_%d" % i, g.pos + Vector3(0.0, 0.14, 0.0), Vector3(sz.x + 0.35, 0.28, sz.z + 0.35), m.moss, false)

	# Swaying iron wind-censers suspended from crooked iron gibbets along the burial lane.
	for x_pos: float in [21.0, 29.5]:
		for side: float in [-1.0, 1.0]:
			var base := Vector3(x_pos, 0.0, side * 3.4)
			L.cylinder(holder, "gibbet_post", base + Vector3(0.0, 2.2, 0.0), 0.09, 4.4, m.iron, false, 8)
			L.box(holder, "gibbet_arm", base + Vector3(0.0, 4.35, -side * 0.45), Vector3(0.12, 0.12, 1.0), m.iron, false)
			var censer := Node3D.new()
			censer.name = "wind_censer"
			censer.position = base + Vector3(0.0, 4.3, -side * 0.85)
			holder.add_child(censer)
			L.hanging_chain(censer, Vector3.ZERO, Vector3(0.0, -1.35, 0.0), 0.055, m.iron)
			L.cone(censer, "censer_bell", Vector3(0.0, -1.55, 0.0), 0.12, 0.24, 0.32, m.bronze, 8)
			L.cylinder(censer, "censer_glow", Vector3(0.0, -1.45, 0.0), 0.14, 0.18, m.silver, false, 8)
			(rt.censers as Array).append(censer)

	# Two Pitch-Cairns (Route A) connected to the Briar Gate by inlaid stone wind-flues.
	var pyre_specs := [
		{"side": "n", "pos": PYRE_N, "flue": PackedVector3Array([
			Vector3(PYRE_N.x, 0.03, PYRE_N.z),
			Vector3(31.5, 0.03, -5.5),
			Vector3(37.4, 0.03, -1.2),
		])},
		{"side": "s", "pos": PYRE_S, "flue": PackedVector3Array([
			Vector3(PYRE_S.x, 0.03, PYRE_S.z),
			Vector3(32.0, 0.03, 5.5),
			Vector3(37.4, 0.03, 1.2),
		])},
	]
	for spec: Dictionary in pyre_specs:
		var side: String = spec.side
		var pos: Vector3 = spec.pos
		L.box(holder, "pyre_plinth_" + side, pos + Vector3(0.0, 0.3, 0.0), Vector3(1.8, 0.6, 1.8), m.stone, true)
		L.cylinder(holder, "pyre_bowl_" + side, pos + Vector3(0.0, 0.85, 0.0), 0.68, 0.5, m.iron, true, 10)
		L.cylinder(holder, "pyre_pitch_" + side, pos + Vector3(0.0, 1.05, 0.0), 0.52, 0.18, m.briar, false, 10)
		var flame := L.cone(holder, "pyre_flame_" + side, pos + Vector3(0.0, 1.65, 0.0), 0.44, 0.05, 1.15, m.ember, 8)
		flame.visible = false
		(rt.flames as Array).append(flame)
		var light := _omni(holder, pos + Vector3(0.0, 2.2, 0.0), EMBER, 0.0, 11.0)
		var embers := _add_ember_particles(holder, pos + Vector3(0.0, 1.35, 0.0), EMBER)
		var conduit := L.add_floor_conduit(holder, spec.flue, m.ember_dim, m.ember, 0.28)
		var lbl := _label(holder, pos + Vector3(0.0, 2.55, -0.8 if side == "n" else 0.8), 0.0 if side == "n" else PI,
			"NORTH PITCH-CAIRN" if side == "n" else "SOUTH PITCH-CAIRN", EMBER, 28)
		Signs.board(lbl, lbl.rotation.y, m, {"post": 2.55, "glow": true})
		rt.pyre_nodes[side] = {
			"flame": flame, "light": light, "embers": embers,
			"conduit": conduit, "label": lbl,
		}

	# Ambient moonlit fill over the open burial ground.
	_omni(holder, Vector3(25.0, 6.8, 0.0), SILVER, 1.5, 22.0)


static func _build_cloister(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Smooth guarded stone stair from north burial ground (y 0) to Raised Cloister (y 3.6).
	L.staircase(holder, "barrow_cloister_stair", CLOISTER_STAIR_A, CLOISTER_STAIR_B, 2.8, m.stone, m.moss)
	var ridge_sign := _label(holder, Vector3(20.5, 1.65, -14.6), 0.0, "TO NORTH RIDGE", BRONZE, 26)
	Signs.board(ridge_sign, ridge_sign.rotation.y, m, {"post": 1.65, "glow": true})

	# Raised North Ridge & Ruined Cloister deck (x 31..59.5, z -21.5..-12.0, top y 3.6).
	L.slab(holder, "cloister_deck", Rect2(31.0, -21.5, 28.5, 9.5), CLOISTER_Y, m.stone, 0.5)

	# Open under-cloister colonnade west of x 38 (y 0..3.1) for exploration & pickup.
	for px: float in [31.5, 34.8]:
		L.box(holder, "undercroft_pier", Vector3(px, 1.55, -12.3), Vector3(0.7, 3.1, 0.7), m.stone, true)
	# Solid foundation beneath the east cloister (x 38..59.5) seals it from the Sanctum side.
	L.box(holder, "undercroft_seal_w", Vector3(MAUS_X, 1.55, -16.75), Vector3(0.6, 3.1, 9.5), m.wall, true)

	# Parapets framing the west edge of the raised deck around the stair landing (z -18.5..-15.5 clear).
	L.box(holder, "cloister_parapet_wn", Vector3(31.2, CLOISTER_Y + 0.6, -20.0), Vector3(0.4, 1.2, 3.0), m.stone, true)
	L.box(holder, "cloister_parapet_ws", Vector3(31.2, CLOISTER_Y + 0.6, -13.75), Vector3(0.4, 1.2, 3.5), m.stone, true)

	# South cloister gothic balustrade (y 3.6..4.75) with open lancet viewports over yard & Sanctum!
	L.box(holder, "cloister_balustrade", Vector3(45.25, CLOISTER_Y + 0.58, -12.2), Vector3(28.5, 1.16, 0.4), m.stone, true)
	for px: float in [31.5, 36.0, 40.5, 45.0, 49.5, 54.0, 58.5]:
		L.box(holder, "cloister_colonnette", Vector3(px, CLOISTER_Y + 2.1, -12.2), Vector3(0.55, 3.2, 0.55), m.stone, false)
	L.box(holder, "cloister_cornice", Vector3(45.25, CLOISTER_Y + 3.8, -12.2), Vector3(28.5, 0.42, 0.65), m.moss, false)

	# Bronze Wind-Vane on the North Ridge Overlook (Route A).
	L.cylinder(holder, "vane_dais", VANE_POS + Vector3(0.0, 0.2, 0.0), 1.35, 0.4, m.moss, false, 10)
	L.cylinder(holder, "vane_mast", VANE_POS + Vector3(0.0, 1.8, 0.0), 0.16, 3.6, m.iron, true, 10)
	L.cylinder(holder, "vane_axle", VANE_POS + Vector3(0.0, 1.15, 0.2), 0.08, 0.4, m.iron).rotation.x = PI * 0.5
	L.cylinder(holder, "vane_wheel", VANE_POS + Vector3(0.0, 1.15, 0.35), 0.42, 0.09, m.bronze, false, 14).rotation.x = PI * 0.5
	var vhead := Node3D.new()
	vhead.name = "WindVaneHead"
	vhead.position = VANE_POS + Vector3(0.0, 3.5, 0.0)
	holder.add_child(vhead)
	rt.vane_head = vhead
	# Arrow shaft points along local +X (East when rotation.y == 0).
	L.box(vhead, "vane_shaft", Vector3(0.0, 0.0, 0.0), Vector3(2.2, 0.12, 0.12), m.bronze, false)
	L.box(vhead, "vane_sail", Vector3(-0.75, 0.32, 0.0), Vector3(0.85, 0.72, 0.08), m.bronze, false)
	var tip := L.cone(vhead, "vane_tip", Vector3(1.15, 0.0, 0.0), 0.24, 0.02, 0.48, m.ember, 6)
	tip.rotation.z = -PI * 0.5
	rt.vane_label = _label(holder, VANE_POS + Vector3(0.0, 2.15, 0.21), 0.0, "BRONZE WIND-VANE", BRONZE, 26)
	Signs.board(rt.vane_label, 0.0, m, {"glow": true, "room": "WIND-VANE  •  EAST"})
	rt.vane_light = _omni(holder, VANE_POS + Vector3(0.0, 2.6, 0.0), BRONZE, 1.4, 8.0)

	# Collapsed cloister arch screen obscuring the hidden east cache (passable on south side z -14.8..-12.4).
	L.box(holder, "cloister_screen", Vector3(52.0, CLOISTER_Y + 1.8, -18.2), Vector3(0.65, 3.6, 6.4), m.wall, true)
	L.box(holder, "cloister_rubble", Vector3(51.4, CLOISTER_Y + 0.45, -16.8), Vector3(1.1, 0.9, 1.6), m.stone, false)

	# Optional hidden cache: The Gravedigger's Silver Reliquary (st.barrow_secret).
	var sec := Node3D.new()
	sec.name = "GravediggerReliquary"
	sec.position = SECRET_POS
	holder.add_child(sec)
	rt.secret_node = sec
	L.box(sec, "reliquary_bench", Vector3(0.0, 0.35, 0.0), Vector3(1.3, 0.7, 0.9), m.stone, true)
	L.box(sec, "reliquary_chest", Vector3(0.0, 0.95, 0.0), Vector3(0.82, 0.5, 0.56), m.silver, false)
	L.box(sec, "reliquary_band", Vector3(0.0, 0.96, 0.0), Vector3(0.86, 0.14, 0.6), m.bronze, false)
	rt.secret_light = _omni(holder, SECRET_POS + Vector3(0.0, 1.6, 0.0), SILVER, 2.2, 6.0)
	var reliquary_sign := _label(holder, SECRET_POS + Vector3(0.7, 2.0, 0.0), -PI * 0.5, "SILVER RELIQUARY", SILVER, 24)
	Signs.board(reliquary_sign, reliquary_sign.rotation.y, m, {"post": 2.0, "glow": true})


static func _build_crypt(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Guarded SW Crypt Entry Stair descending east from y 0 to y -3.2 through Hole A (x 19..28, z 14.8..18.2).
	L.staircase(holder, "barrow_crypt_entry_stair", CRYPT_STAIR_A, CRYPT_STAIR_B, 2.6, m.stone, m.moss)
	var vault_sign := _label(holder, Vector3(18.5, 1.65, 14.3), PI, "TO THE ROOT-VAULT", TORCH_C, 26)
	Signs.board(vault_sign, vault_sign.rotation.y, m, {"post": 1.65, "glow": true})
	_brazier_sconce(holder, rt, Vector3(16.6, 0.0, 14.3), TORCH_C, 8.5)

	# Hole A stairwell walls (below ground y -3.5..0 AND above-ground safety parapets y 0..1.1).
	L.box(holder, "hole_a_wall_n", Vector3(23.5, -1.2, 14.55), Vector3(9.4, 4.6, 0.5), m.wall, true)
	L.box(holder, "hole_a_wall_s", Vector3(23.5, -1.2, 18.45), Vector3(9.4, 4.6, 0.5), m.wall, true)
	L.box(holder, "hole_a_parapet_e", Vector3(28.25, 0.54, 16.5), Vector3(0.5, 1.08, 4.36), m.stone, true)
	L.box(holder, "hole_a_seal_w", Vector3(18.75, -2.0, 16.5), Vector3(0.5, 3.0, 4.4), m.wall, true)
	# Seal dead space south of Hole A below ground (x 27.75, z 18.2..21.8, y -3.5..0).
	L.box(holder, "crypt_west_wing", Vector3(27.75, -1.76, 20.0), Vector3(0.5, 3.48, 3.6), m.wall, true)

	# Subterranean Root-Vault floor (x 27.0..59.5, z 14.6..21.5, top at y -3.2).
	L.slab(holder, "crypt_floor", Rect2(27.0, 14.6, 32.5, 6.9), CRYPT_Y, m.dark, 0.6)

	# North subterranean crypt wall along z 14.55 (leaving x 52.8..56.2 open for SE Inner Crypt Stair).
	L.box(holder, "crypt_north_w", Vector3(40.4, -1.76, 14.55), Vector3(24.8, 3.48, 0.5), m.wall, true)
	L.box(holder, "crypt_north_e", Vector3(58.0, -1.76, 14.55), Vector3(3.6, 3.48, 0.5), m.wall, true)

	# Guarded SE Inner Crypt Stair climbing north from y -3.2 to y 0 through Hole B (x 52.8..56.2, z 6..14.8).
	L.staircase(holder, "barrow_crypt_exit_stair", CRYPT_EXIT_A, CRYPT_EXIT_B, 2.6, m.stone, m.moss)

	# Hole B stairwell walls:
	#   North half (z 6..11, inside Sanctum): y -3.5..1.1 (subterranean chute + sanctum parapets).
	#   South half (z 11..15, through South Mausoleum wall): y -3.5..7.4 (cannot enter from south yard!).
	L.box(holder, "hole_b_sanctum_w", Vector3(52.55, -1.2, 8.5), Vector3(0.5, 4.6, 5.0), m.stone, true)
	L.box(holder, "hole_b_sanctum_e", Vector3(56.45, -1.2, 8.5), Vector3(0.5, 4.6, 5.0), m.stone, true)
	L.box(holder, "hole_b_seal_n", Vector3(54.5, -2.0, 5.75), Vector3(4.4, 3.0, 0.5), m.wall, true)
	L.box(holder, "hole_b_turret_w", Vector3(52.55, 1.95, 13.0), Vector3(0.5, 10.9, 4.0), m.wall, true)
	L.box(holder, "hole_b_turret_e", Vector3(56.45, 1.95, 13.0), Vector3(0.5, 10.9, 4.0), m.wall, true)
	# South turret face starts at y 0.0 (above crypt ceiling) so the subterranean entry stays wide open.
	L.box(holder, "hole_b_turret_s", Vector3(54.5, 3.7, 15.05), Vector3(4.4, MAUS_H, 0.5), m.wall, true)

	# Crypt atmosphere: flanking stone piers (central aisle clear!), ossuary niches, grates & sconces.
	for px: float in [33.0, 40.5]:
		for pz: float in [15.4, 20.4]:
			L.box(holder, "crypt_pillar", Vector3(px, CRYPT_Y + 1.35, pz), Vector3(0.75, 2.7, 0.75), m.stone, true)
	for nx: float in [31.0, 38.0, 46.0]:
		L.ossuary_niche(holder, Vector3(nx, CRYPT_Y + 0.65, 14.82), 0.0, m.dark, m.bone)
		L.ossuary_niche(holder, Vector3(nx, CRYPT_Y + 0.65, 21.45), PI, m.dark, m.bone)
		L.iron_grate_floor(holder, Vector3(nx, CRYPT_Y + 0.01, 17.8), Vector2(1.8, 1.8), m.iron)
		_omni(holder, Vector3(nx, CRYPT_Y + 2.2, 17.8), TORCH_C, 1.8, 10.0)
	_omni(holder, Vector3(54.5, CRYPT_Y + 2.2, 17.5), SILVER, 1.6, 9.5)

	# Heart-Taproot & Counterweight Winch (Route B) — tucked cleanly along north/south sides of nave.
	var tap := Node3D.new()
	tap.name = "HeartTaproot"
	tap.position = Vector3(46.8, CRYPT_Y, 16.0)
	holder.add_child(tap)
	rt.taproot_node = tap
	L.cylinder(tap, "taproot_core", Vector3(0.0, 1.35, 0.0), 0.42, 2.7, m.briar, false, 10)
	for i in 4:
		var ang := float(i) * PI * 0.5 + 0.3
		var tendril := L.cylinder(tap, "taproot_tendril_%d" % i, Vector3(cos(ang) * 0.36, 1.35, sin(ang) * 0.36), 0.14, 2.75, m.sap, false, 7)
		tendril.rotation.z = cos(ang) * 0.12
		tendril.rotation.x = sin(ang) * 0.12

	# Counterweight chain & granite block (visibly drops when winch is pulled).
	L.hanging_chain(holder, Vector3(45.2, -0.5, 20.1), Vector3(45.2, CRYPT_Y + 0.6, 20.1), 0.08, m.iron)
	rt.counterweight_node = L.box(holder, "crypt_counterweight", Vector3(45.2, CRYPT_Y + 1.85, 20.1), Vector3(0.9, 0.9, 0.9), m.stone, false)

	# Bronze Winch drum & lever at WINCH_POS (along north wall, player interacts from WINCH_USE in the nave).
	L.box(holder, "winch_stand", WINCH_POS + Vector3(0.0, 0.45, 0.0), Vector3(1.1, 0.9, 0.7), m.iron, true)
	L.cylinder(holder, "winch_drum", WINCH_POS + Vector3(0.0, 1.05, 0.0), 0.28, 0.9, m.bronze, false, 10).rotation.z = PI * 0.5
	rt.winch_label = _label(holder, WINCH_POS + Vector3(0.0, 1.85, -0.36), 0.0, "COUNTERWEIGHT WINCH", BRONZE, 22)
	Signs.board(rt.winch_label, 0.0, m, {"post": 1.85, "glow": true, "room": "COUNTERWEIGHT  •  DROPPED"})

	# Crypt Portcullis blocking x 49.5 until Counterweight Winch is pulled.
	var cgate := StaticBody3D.new()
	cgate.name = "crypt_portcullis"
	cgate.position = Vector3(CRYPT_GATE_X, CRYPT_Y + 1.6, 18.15)
	cgate.collision_layer = L.LAYER_WORLD
	cgate.collision_mask = 0
	holder.add_child(cgate)
	for i in range(-5, 6):
		L.box(cgate, "bar_%d" % i, Vector3(0.0, 0.0, float(i) * 0.58), Vector3(0.16, 3.2, 0.14), m.iron, false)
	for y_off: float in [-0.9, 0.0, 0.9]:
		L.box(cgate, "brace", Vector3(0.0, y_off, 0.0), Vector3(0.24, 0.18, 6.6), m.bronze, false)
	var ccol := CollisionShape3D.new()
	var cshape := BoxShape3D.new()
	cshape.size = Vector3(0.5, 3.2, 6.8)
	ccol.shape = cshape
	cgate.add_child(ccol)
	rt.crypt_gate = cgate


static func _build_mausoleum(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# West Mausoleum wall (x 38.0, z -12..+11, y 0..7.4) with two distinct gates:
	#   1. Grand Briar Gate at z -3..+3 (y 0..4.6)
	#   2. Postern Shortcut Gate at z -9.5..-5.5 (y 0..4.2)
	L.box(holder, "maus_west_n", Vector3(MAUS_X, MAUS_H * 0.5, -10.75), Vector3(0.6, MAUS_H, 2.5), m.wall, true)
	L.box(holder, "maus_west_mid", Vector3(MAUS_X, MAUS_H * 0.5, -4.25), Vector3(0.6, MAUS_H, 2.5), m.wall, true)
	L.box(holder, "maus_west_s", Vector3(MAUS_X, MAUS_H * 0.5, 7.0), Vector3(0.6, MAUS_H, 8.0), m.wall, true)
	L.box(holder, "maus_briar_lintel", Vector3(MAUS_X, (BRIAR_DOOR_H + MAUS_H) * 0.5, 0.0), Vector3(0.6, MAUS_H - BRIAR_DOOR_H, BRIAR_DOOR_HALF * 2.0), m.wall, true)
	L.box(holder, "maus_postern_lintel", Vector3(MAUS_X, (POSTERN_H + MAUS_H) * 0.5, POSTERN_Z), Vector3(0.6, MAUS_H - POSTERN_H, POSTERN_HALF * 2.0), m.wall, true)

	# North Mausoleum lower wall (z -12.2, x 38..59.5, y 0..3.6) beneath the Raised Cloister.
	L.box(holder, "maus_north_lower", Vector3(48.75, CLOISTER_Y * 0.5, -12.2), Vector3(21.5, CLOISTER_Y, 0.5), m.wall, true)
	# South Mausoleum wall (z 11.0, x 38..52.5 and x 56.5..59.5, y 0..7.4) separating Sanctum from South Yard.
	L.box(holder, "maus_south_w", Vector3(45.25, MAUS_H * 0.5, 11.0), Vector3(14.5, MAUS_H, 0.6), m.wall, true)
	L.box(holder, "maus_south_e", Vector3(58.0, MAUS_H * 0.5, 11.0), Vector3(3.0, MAUS_H, 0.6), m.wall, true)

	# Gothic flying buttresses flanking the Grand Briar Gate (local +Z rotated to -X into the yard).
	for side: float in [-1.0, 1.0]:
		var b := L.gothic_buttress(holder, Vector3(MAUS_X - 0.3, 0.0, side * 3.85), 6.2, 2.8, m.stone, m.bronze)
		b.rotation.y = -PI * 0.5
		_brazier_sconce(holder, rt, Vector3(MAUS_X - 1.2, 0.0, side * 3.85), SILVER, 8.5)
	rt.briar_label = _label(holder, Vector3(MAUS_X - 0.42, BRIAR_DOOR_H + 0.65, 0.0), -PI * 0.5, "THE BRIAR GATE", SILVER, 32)

	# Grand Briar Gate collider & woven iron-thorn lattice (opens via Route A).
	var bgate := StaticBody3D.new()
	bgate.name = "briar_gate"
	bgate.position = Vector3(MAUS_X, BRIAR_DOOR_H * 0.5, 0.0)
	bgate.collision_layer = L.LAYER_WORLD
	bgate.collision_mask = 0
	holder.add_child(bgate)
	for i in range(-4, 5):
		var z_off := float(i) * 0.68
		var vine := L.box(bgate, "briar_strand_%d" % i, Vector3(0.0, 0.0, z_off), Vector3(0.28, BRIAR_DOOR_H, 0.22), m.briar, false)
		vine.rotation.x = 0.24 if i % 2 == 0 else -0.24
	for y_off: float in [-1.3, 0.0, 1.3]:
		L.box(bgate, "briar_cross", Vector3(0.0, y_off, 0.0), Vector3(0.32, 0.24, BRIAR_DOOR_HALF * 1.95), m.briar, false)
		L.box(bgate, "briar_bloom", Vector3(-0.18, y_off, y_off * 0.8), Vector3(0.14, 0.14, 0.14), m.sap, false)
	var bcol := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(0.6, BRIAR_DOOR_H, BRIAR_DOOR_HALF * 2.0)
	bcol.shape = bshape
	bgate.add_child(bcol)
	rt.briar_gate = bgate

	# Barred Postern Shortcut Gate at z -7.5 (unbarred from inside Sanctum).
	var sgate := StaticBody3D.new()
	sgate.name = "postern_shortcut_gate"
	sgate.position = Vector3(MAUS_X, POSTERN_H * 0.5, POSTERN_Z)
	sgate.collision_layer = L.LAYER_WORLD
	sgate.collision_mask = 0
	holder.add_child(sgate)
	for i in range(-3, 4):
		L.box(sgate, "pbar_%d" % i, Vector3(0.0, 0.0, float(i) * 0.55), Vector3(0.16, POSTERN_H, 0.14), m.iron, false)
	L.box(sgate, "inside_bar", Vector3(0.24, -0.35, 0.0), Vector3(0.14, 0.24, POSTERN_HALF * 1.9), m.bronze, false)
	var scol := CollisionShape3D.new()
	var sshape := BoxShape3D.new()
	sshape.size = Vector3(0.5, POSTERN_H, POSTERN_HALF * 2.0)
	scol.shape = sshape
	sgate.add_child(scol)
	rt.shortcut_gate = sgate
	rt.shortcut_label = _label(holder, Vector3(MAUS_X - 0.42, POSTERN_H + 0.5, POSTERN_Z), -PI * 0.5, "POSTERN  •  BARRED", BRONZE, 24)
	_omni(holder, Vector3(MAUS_X + 1.1, 2.2, POSTERN_Z), BRONZE, 1.5, 6.5)

	# Roofless ruined gothic vaults spanning the Mausoleum Sanctum (x 39..59).
	for rz: float in [-8.0, -1.5, 5.0]:
		L.vaulted_rib(holder, Vector3(49.0, 0.0, rz), 19.6, 7.6, m.stone, m.bronze)

	# Four tactical colonnade piers inside the Sanctum for dueling & cover around the Briar-Knight.
	for px: float in [43.2, 50.0]:
		for pz: float in [-5.8, 4.4]:
			L.box(holder, "sanctum_pier", Vector3(px, 3.6, pz), Vector3(1.15, 7.2, 1.15), m.stone, true)
			L.box(holder, "sanctum_plinth", Vector3(px, 0.25, pz), Vector3(1.5, 0.5, 1.5), m.moss, false)

	# Moonlit funerary bier & the Silver Thorn relic at the east apse.
	L.box(holder, "bier_step", THORN_POS + Vector3(0.0, 0.12, 0.0), Vector3(3.0, 0.24, 3.8), m.moss, false)
	L.box(holder, "bier_altar", THORN_POS + Vector3(0.0, 0.55, 0.0), Vector3(1.75, 0.86, 2.4), m.dark, true)
	L.box(holder, "bier_trim", THORN_POS + Vector3(0.0, 1.0, 0.0), Vector3(1.85, 0.1, 2.5), m.bronze, false)

	var thorn := Node3D.new()
	thorn.name = "SilverThornRelic"
	thorn.position = THORN_POS + Vector3(0.0, 1.48, 0.0)
	holder.add_child(thorn)
	rt.thorn_node = thorn
	# Sculpted pale-silver briar-thorn spire + circlet crown.
	L.cone(thorn, "thorn_spire_up", Vector3(0.0, 0.28, 0.0), 0.16, 0.015, 0.68, m.silver, 6)
	L.cone(thorn, "thorn_spire_dn", Vector3(0.0, -0.22, 0.0), 0.015, 0.16, 0.36, m.silver, 6)
	for i in 4:
		var ang := float(i) * PI * 0.5
		var barb := L.cone(thorn, "thorn_barb_%d" % i, Vector3(cos(ang) * 0.22, 0.06, sin(ang) * 0.22), 0.06, 0.01, 0.34, m.silver, 5)
		barb.rotation = Vector3(sin(ang) * 0.65, 0.0, -cos(ang) * 0.65)
	rt.thorn_light = _omni(holder, THORN_POS + Vector3(0.0, 2.1, 0.0), SILVER, 3.0, 10.5)
	L.focus_light(holder, THORN_POS + Vector3(-2.5, 7.2, 0.0), THORN_POS + Vector3(0.0, 1.0, 0.0), SILVER, 4.2, 26.0, 0.22)
	var relic_sign := _label(holder, THORN_POS + Vector3(1.2, 2.65, 0.0), -PI * 0.5, "THE SILVER THORN", SILVER, 30)
	Signs.board(relic_sign, relic_sign.rotation.y, m, {"post": 2.65, "glow": true})
	_omni(holder, Vector3(45.5, 5.5, 0.0), SILVER, 1.4, 16.0)


static func _build_props(game, holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Sexton's Ledger slate pedestal near the west gate.
	L.box(holder, "sexton_pedestal", LOG_POS + Vector3(0.0, 0.5, 0.0), Vector3(0.85, 1.0, 0.7), m.stone, true)
	L.box(holder, "sexton_tablet", LOG_POS + Vector3(0.0, 1.06, 0.0), Vector3(0.54, 0.09, 0.42), m.bronze, false)
	_omni(holder, LOG_POS + Vector3(0.0, 1.55, 0.0), TORCH_C, 1.3, 5.5)
	var ledger_sign := _label(holder, LOG_POS + Vector3(0.0, 1.75, -0.35), 0.0, "SEXTON'S LEDGER", BRONZE, 24)
	Signs.board(ledger_sign, ledger_sign.rotation.y, m, {"post": 1.75, "glow": true})

	# Generous pickups & systemic explosive cask (all barrow_ prefixed).
	if is_instance_valid(game.level_root) and not game.level_root.has_meta("chapter_id"):
		game.level_root.set_meta("chapter_id", CHAPTER)
	game._pickup(Vector3(34.0, 0.6, -16.5), "mana", "barrow_mana_0")
	game._pickup(Vector3(24.0, 0.6, 12.2), "green", "barrow_green_0")
	game._pickup(Vector3(31.5, CRYPT_Y + 0.6, 19.6), "green", "barrow_green_1")
	game._pickup(Vector3(57.5, 0.6, -7.5), "flask", "barrow_flask_0")
	L.add_explosive_cask(game, Vector3(34.8, CRYPT_Y, 19.8), "barrow_crypt_cask")


static func _build_enemies(game, st: Dictionary, rt: Dictionary) -> void:
	# 1. Outer burial ground: fast grave-hound near North Cairn & ranged cantor by South Cairn.
	game._enemy(HOUND_HOME, false, "barrow_hound_0", false, "shrieker")
	game._enemy(CANTOR_HOME, false, "barrow_cantor_0", false, "acolyte")
	# 2. Raised North Cloister: lookout guarding the approach to the hidden reliquary.
	game._enemy(WATCH_HOME, false, "barrow_watch_0", false, "shrieker")
	# 3. Subterranean Root-Vault: quiet crypt stalker prowling between pillars & explosive cask.
	game._enemy(STALKER_HOME, false, "barrow_crypt_stalker", false, "stalker")
	# 4. Mausoleum Sanctum: armoured Briar-Bound Knight guarding the Silver Thorn bier.
	game._enemy(WARDEN_HOME, true, WARDEN_ID, false, "executioner")

	for e: CharacterBody3D in game.enemies:
		if not is_instance_valid(e):
			continue
		var eid := str(e.get_meta("id", ""))
		if eid == WARDEN_ID:
			rt.warden = e
			e.set_meta("home_pos", WARDEN_HOME)
			if bool(st.get("barrow_gate_open", false)):
				e.set_meta("shield_hp", 0)
				e.set_meta("has_shield", false)
		elif eid == "barrow_hound_0":
			e.set_meta("home_pos", HOUND_HOME)
		elif eid == "barrow_cantor_0":
			e.set_meta("home_pos", CANTOR_HOME)
		elif eid == "barrow_watch_0":
			e.set_meta("home_pos", WATCH_HOME)
		elif eid == "barrow_crypt_stalker":
			e.set_meta("home_pos", STALKER_HOME)
