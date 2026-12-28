extends RefCounted

## CHAPTER XVII — THE CROWN OF BRIARS: the west ruined keep district of
## ch17_briars.
##
## Beyond the City's west wall the ground rises into a broken keep on a hill,
## grown over with thorned briar. This module owns the whole west district:
## x -60..-14, z -22..22, its own floor at y 0, its own enclosing walls, and the
## east opening at x -14, z ±3.5, clear to y 5, opening onto the hub. The sky is
## open; there is no roof. The parent owns travel, checkpoints, music and the
## chapter frame. Nothing here draws outside the footprint.
##
## The district is a layered, looping climb in the Souls manner:
##   COURT      (y 0)   — a ruined lower ward entered from the east, with a
##                        deliberate opening fight and a broken stele of lore.
##   SOUTH RAMP (switchback) — two guarded flights up to the wall-walk.
##   RAMPARTS   (y 5.4) — an L-shaped wall-walk (south + west) held by ranged
##                        acolytes, over the old watch room.
##   CROWN      (y 7.5) — the keep's top, where the Iron Thorn stands, guarded
##                        by an ash sentinel, with a watcher's cache behind it.
##
## The ascent is only half the walk. On the Crown a postern winch raises the
## north portcullis, opening a long north stair straight back down to the Court
## beside the east door — a genuine shortcut that, once open, is climbable both
## ways (down to escape, up to return). Retrieving the Iron Thorn sets
## st.keep_done; the optional cache sets st.keep_secret. Every other key and
## node id uses the keep_ prefix. State is JSON-safe, read with defaults, and
## runtime node references live in root metadata (META_KEY). No travel, no
## checkpoints, no music are touched here — those are the parent's.

const Signs = preload("res://scripts/signs.gd")
const L = preload("res://scripts/level_builder.gd")

const CHAPTER := "ch17_briars"
const META_KEY := &"briar_keep"

# Strict footprint (all solids stay inside).
const X_MIN := -60.0
const X_MAX := -14.0
const Z_MIN := -22.0
const Z_MAX := 22.0
const FLOOR_Y := 0.0
const WALL_H := 8.5
const DOOR_HALF := 3.5
const DOOR_H := 5.0

# Vertical tiers.
const MID_Y := 2.7
const RAM_Y := 5.4
const CROWN_Y := 7.5

# Landmark & interaction positions.
const ENTRY := Vector3(-14.0, 0.0, 0.0)
const IRON_THORN := Vector3(-54.0, CROWN_Y, -15.0)
const POSTERN_GATE := Vector3(-51.0, CROWN_Y, -16.0)
const POSTERN_WINCH := Vector3(-52.0, CROWN_Y, -13.0)
const SECRET_POS := Vector3(-57.0, CROWN_Y, -17.0)
const LORE := Vector3(-26.0, 0.0, 6.0)

# The south switchback (the main climb): up a short flight, across a landing,
# then a longer flight to the south wall-walk.
const STAIR_S1_A := Vector3(-44.0, FLOOR_Y, 4.0)
const STAIR_S1_B := Vector3(-36.0, MID_Y, 4.0)
const STAIR_S2_A := Vector3(-36.0, MID_Y, 7.0)
const STAIR_S2_B := Vector3(-46.0, RAM_Y, 7.0)

# The crown stair, from the west wall-walk up onto the Crown's south edge.
const STAIR_C_A := Vector3(-54.0, RAM_Y, -6.0)
const STAIR_C_B := Vector3(-54.0, CROWN_Y, -12.0)

# The postern shortcut: gate + two eastward flights back to the Court.
const STAIR_P1_A := Vector3(-51.0, CROWN_Y, -16.0)
const STAIR_P1_B := Vector3(-43.0, RAM_Y, -16.0)
const STAIR_P2_A := Vector3(-42.0, RAM_Y, -16.0)
const STAIR_P2_B := Vector3(-30.0, FLOOR_Y, -16.0)

const REACH := 1.6

const ENEMY_SPAWNS := [
	{"id": "keep_court_shrieker_0", "pos": Vector3(-24.0, 0.05, -4.0), "kind": "shrieker"},
	{"id": "keep_court_shrieker_1", "pos": Vector3(-28.0, 0.05, 8.0), "kind": "shrieker"},
	{"id": "keep_court_stalker", "pos": Vector3(-22.0, 0.05, 12.0), "kind": "stalker"},
	{"id": "keep_rampart_acolyte_0", "pos": Vector3(-54.0, RAM_Y + 0.05, 6.8), "kind": "acolyte"},
	{"id": "keep_rampart_acolyte_1", "pos": Vector3(-54.0, RAM_Y + 0.05, -2.0), "kind": "acolyte"},
	{"id": "keep_crown_sentinel", "pos": Vector3(-56.0, CROWN_Y + 0.05, -15.0), "kind": "ash_sentinel"},
]

# Palette (briar greens over ruined stone).
const STONE := Color("6e635a")
const MOSS := Color("4f6b3a")
const BRIAR := Color("9fd45a")
const DARK := Color("2b2930")
const IRON := Color("2c2f36")
const BRASS := Color("c9a15a")
const TIMBER := Color("6b4f3a")
const THORN := Color("d7ff7a")
const EMBER := Color("ffcf80")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"keep_done": false,
		"keep_seen": false,
		"keep_secret": false,
		"keep_postern": false,
		"keep_ramparts": false,
		"keep_crown": false,
		"keep_lore": false,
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
	holder.name = "BriarKeep"
	root.add_child(holder)
	var rt := {
		"holder": holder, "time": 0.0, "mats": _make_mats(game),
		"thorn": null, "thorn_light": null, "thorn_label": null,
		"winch": null, "winch_label": null, "portcullis": null,
		"secret_node": null, "secret_light": null,
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_court(holder, rt)
	_build_ramparts(holder, rt)
	_build_crown(holder, rt)
	_build_postern(holder, rt)
	_build_secret(holder, rt)
	_build_props(game, holder, rt)
	preload("res://scripts/chapters/found_places.gd").keep(game, holder)
	_build_enemies(game)
	_sync(st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	var p := _player_pos(game)
	if _inside(p):
		if not bool(st.keep_seen):
			_enter(game, st, rt)
		var y := p.y
		if y >= RAM_Y - 0.6 and not bool(st.keep_ramparts):
			st.keep_ramparts = true
		if y >= CROWN_Y - 0.6 and not bool(st.keep_crown):
			st.keep_crown = true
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
	if not bool(st.keep_done) and _near(p, IRON_THORN, 2.4):
		return _thorn_prompt(game, st, rt, use)
	if not bool(st.keep_postern) and _near(p, POSTERN_WINCH, 2.4):
		return _winch_prompt(game, st, rt, use)
	if not bool(st.keep_lore) and _near(p, LORE, 2.2):
		return _lore_prompt(game, st, rt, use)
	if not bool(st.keep_secret) and _near(p, SECRET_POS, 2.4):
		return _secret_prompt(game, st, rt, use)
	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("keep_done", false)):
		if bool(st.get("keep_postern", false)):
			return {"text": "IRON THORN IN HAND  •  RETURN EAST", "target": ENTRY}
		return {"text": "OPEN THE POSTERN GATE TO DESCEND", "target": POSTERN_WINCH}
	if bool(st.get("keep_crown", false)):
		return {"text": "TAKE THE IRON THORN", "target": IRON_THORN}
	if bool(st.get("keep_postern", false)):
		return {"text": "CLIMB THE NORTH STAIR TO THE CROWN", "target": STAIR_P2_B}
	if bool(st.get("keep_ramparts", false)):
		return {"text": "FOLLOW THE RAMPARTS TO THE CROWN", "target": STAIR_C_A}
	return {"text": "SCALE THE SOUTH RAMPART TO THE CROWN", "target": STAIR_S1_A}


static func status(st: Dictionary) -> String:
	if bool(st.get("keep_done", false)):
		return "IRON THORN  •  TAKEN"
	if bool(st.get("keep_crown", false)):
		return "THE CROWN  •  THE IRON THORN"
	if bool(st.get("keep_ramparts", false)):
		return "THE RAMPARTS  •  ASCEND"
	return "THE BRIAR KEEP  •  WEST"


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
	for k: String in d:
		st[k] = _flag(st[k])


static func _flag(v) -> bool:
	match typeof(v):
		TYPE_BOOL: return v
		TYPE_INT: return v != 0
		TYPE_FLOAT: return v != 0.0
		TYPE_STRING: return v != "" and v != "false" and v != "0"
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


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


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
	st.keep_seen = true
	game._sound_at("valve_breath", IRON_THORN, 0.7)
	var body := "The Briar Keep. It was a fort once, before the City swallowed the west hill and let the briar do the rest. The stones are the same grey, but the thorn has grown between them like a second architecture, red and green and patient. The keep rises in three tiers — a sunken court, a wall-walk, and at the top a crown of stone where something still glints."
	body += " The Iron Thorn is up there. That is what I have come for."
	game._story_event("keep_arrival", "THE CROWN OF BRIARS", body, "THE BRIAR KEEP  •  JOURNAL")


static func _thorn_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.keep_done):
		return "THE PEDESTAL  •  THE IRON THORN IS GONE"
	if use:
		_take_thorn(game, st, rt)
		return ""
	return "[ E ] TAKE THE IRON THORN"


static func _take_thorn(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.keep_done):
		return
	st.keep_done = true
	_sync(st, rt)
	game._sound_at("key_turn", IRON_THORN + Vector3.UP, 1.0)
	_banner(game, "THE IRON THORN", THORN)
	var body := "The Iron Thorn lifts free of the stone without resistance, as if the keep had only been holding it for whoever came up the hill. It is cold and heavier than it looks, a spine of black iron the length of a forearm, and the briar around the pedestal has grown toward it — not around it, toward it — for what looks like a hundred years."
	if bool(st.get("keep_postern", false)):
		body += " The north postern already stands open beside the crown. I can walk straight down instead of circling the wall-walk."
	else:
		body += " A north postern gate is shut beside the crown. I could open it and walk straight down instead of the long way."
	game._story_event("keep_thorn", "THE IRON THORN", body, "THE IRON THORN  •  TAKEN")
	_say(game, "THE KEEP", "Nothing here was guarding it. It was waiting.", 4.0, BRIAR)


static func _winch_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.keep_postern):
		return "THE POSTERN WINCH  •  GATE OPEN"
	if use:
		_open_postern(game, st, rt)
		return ""
	return "[ E ] RAISE THE POSTERN GATE"


static func _open_postern(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.keep_postern):
		return
	st.keep_postern = true
	_sync(st, rt)
	game._sound_at("iron_release", POSTERN_WINCH + Vector3.UP * 0.6, 1.0)
	game._sound_at("gate_grind", POSTERN_GATE + Vector3.UP * 2.0, 0.85)
	_banner(game, "THE POSTERN GATE RISES", BRASS)
	var body := "The winch turns and the postern comes up out of the dark, rattling like a chain of bells. Beyond it a long stair drops straight down the north face of the keep to the sunken court beside the east door. No more circling the wall-walk. From here I can come and go as I please."
	game._story_event("keep_postern", "THE POSTERN GATE", body, "POSTERN  •  THE NORTH STAIR OPENS")


static func _lore_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if use:
		_read_lore(game, st, rt)
		return ""
	return "[ E ] READ THE BROKEN STELE"


static func _read_lore(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.keep_lore):
		return
	st.keep_lore = true
	game._sound_at("pickup", LORE + Vector3.UP, 0.8)
	var body := "A stele in the sunken court, split down the middle and half eaten by briar. The surviving half reads: AND THE HILL WAS CROWNED, AND THE CROWN WAS LEFT TO THE THORN. Below, in a different hand, smaller: the shortcut is on the north face, if you can reach the top."
	game._story_event("keep_lore", "THE BROKEN STELE", body, "THE BROKEN STELE  •  NORTH FACE")


static func _secret_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if int(game.flasks) >= 5:
		return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
	if use:
		_claim_secret(game, st, rt)
		return ""
	return "[ E ] OPEN THE WATCHER'S CACHE"


static func _claim_secret(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.keep_secret):
		return
	st.keep_secret = true
	_sync(st, rt)
	game.mana = mini(int(game.max_mana), int(game.mana) + 40)
	game.flasks = mini(5, int(game.flasks) + 1)
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	game._sound_at("pickup", SECRET_POS + Vector3.UP * 0.4, 1.0)
	_banner(game, "A WATCHER'S CACHE  •  +1 FLASK", BRIAR)
	game._story_event("keep_secret", "A WATCHER'S CACHE", "A little box marked WATCHER held a flask, a coil of grey cord and a spyglass wrapped in oilcloth. Whoever kept this watched the road for years and never came back for their things. The briar has them now, and I have the flask.", "SECRET  •  A WATCHER'S CACHE")


# =============================================================================
# Runtime visuals
# =============================================================================

static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var t := float(rt.time)
	var pulse := 0.5 - 0.5 * cos(TAU * 0.6 * t)
	var thorn_light: OmniLight3D = rt.get("thorn_light")
	if is_instance_valid(thorn_light):
		thorn_light.light_energy = (0.0 if bool(st.get("keep_done", false)) else 2.0 + 0.8 * pulse)
	var thorn: MeshInstance3D = rt.get("thorn")
	if is_instance_valid(thorn):
		thorn.visible = not bool(st.get("keep_done", false))


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var portcullis: Node3D = rt.get("portcullis")
	if is_instance_valid(portcullis):
		var open := bool(st.get("keep_postern", false))
		portcullis.position.y = 12.0 if open else POSTERN_GATE.y + 1.5
		portcullis.collision_layer = 0 if open else L.LAYER_WORLD
		portcullis.collision_mask = 0
	var winch: Node3D = rt.get("winch")
	if is_instance_valid(winch):
		winch.rotation.x = 1.4 if bool(st.get("keep_postern", false)) else 0.0
	var wlabel: Label3D = rt.get("winch_label")
	if is_instance_valid(wlabel):
		wlabel.text = "POSTERN  •  OPEN" if bool(st.get("keep_postern", false)) else "POSTERN WINCH"
	var tlabel: Label3D = rt.get("thorn_label")
	if is_instance_valid(tlabel):
		tlabel.text = "THE IRON THORN  •  GONE" if bool(st.get("keep_done", false)) else "THE IRON THORN"
	var secret: Node3D = rt.get("secret_node")
	if is_instance_valid(secret):
		secret.visible = not bool(st.get("keep_secret", false))
	var slight: OmniLight3D = rt.get("secret_light")
	if is_instance_valid(slight):
		slight.light_energy = 0.0 if bool(st.get("keep_secret", false)) else 2.4


# =============================================================================
# Materials & small builders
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
		"stone": gm.get("stone", _mat(STONE)),
		"dark": gm.get("dark", _mat(DARK)),
		"moss": gm.get("moss", _mat(MOSS, 0.0, 1.0, 0.0, 0.85)),
		"briar": _mat(BRIAR, 1.4),
		"cane": _mat(Color("4a2a26"), 0.0, 1.0, 0.0, 0.8),
		"thorn": _mat(THORN, 1.8),
		"brass": gm.get("brass", _mat(BRASS, 0.0, 1.0, 0.8, 0.3)),
		"iron": gm.get("iron", _mat(IRON, 0.0, 1.0, 0.8, 0.45)),
		"timber": gm.get("timber", _mat(TIMBER)),
		"ember": gm.get("ember", _mat(EMBER, 1.2)),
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
	lb.rotation.y = rot_y
	lb.font_size = size
	lb.pixel_size = 0.006
	lb.modulate = color
	lb.outline_size = 8
	parent.add_child(lb)
	return lb


# =============================================================================
# Builders — shell, court, ramparts, crown, postern, secret, props, enemies
# =============================================================================

static func _build_shell(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var cx := (X_MIN + X_MAX) * 0.5
	var cz := (Z_MIN + Z_MAX) * 0.5
	var xl := X_MAX - X_MIN
	var zl := Z_MAX - Z_MIN

	L.slab(holder, "keep_floor", Rect2(X_MIN, Z_MIN, xl, zl), FLOOR_Y, m.floor, 0.6)

	# Enclosing walls; the east wall carries the opening to the hub (open sky
	# above; the keep has no roof).
	L.box(holder, "keep_west_wall", Vector3(X_MIN + 0.25, WALL_H * 0.5, cz), Vector3(0.5, WALL_H, zl), m.wall)
	L.box(holder, "keep_north_wall", Vector3(cx, WALL_H * 0.5, Z_MIN + 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	L.box(holder, "keep_south_wall", Vector3(cx, WALL_H * 0.5, Z_MAX - 0.25), Vector3(xl, WALL_H, 0.5), m.wall)
	var leaf_z := (Z_MAX - DOOR_HALF)
	L.box(holder, "keep_east_north", Vector3(X_MAX - 0.25, WALL_H * 0.5, -(DOOR_HALF + leaf_z * 0.5)), Vector3(0.5, WALL_H, leaf_z), m.wall)
	L.box(holder, "keep_east_south", Vector3(X_MAX - 0.25, WALL_H * 0.5, DOOR_HALF + leaf_z * 0.5), Vector3(0.5, WALL_H, leaf_z), m.wall)
	L.box(holder, "keep_east_lintel", Vector3(X_MAX - 0.25, (DOOR_H + WALL_H) * 0.5, 0.0), Vector3(0.5, WALL_H - DOOR_H, DOOR_HALF * 2.0), m.wall)
	_label(holder, Vector3(X_MAX - 0.55, DOOR_H + 0.7, 0.0), -PI * 0.5, "THE CROWN OF BRIARS  •  WEST", BRIAR, 32)


static func _build_court(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Low broken walls and a half-buried dais — all well inside the footprint.
	for i in 4:
		L.box(holder, "keep_ruin_wall", Vector3(-24.0 - i * 7.0, 0.9, -9.0), Vector3(2.6, 1.8, 0.6), m.stone)
	L.box(holder, "keep_dais", Vector3(-34.0, 0.35, 2.0), Vector3(6.0, 0.7, 4.0), m.stone)
	# The broken stele (lore).
	var stele := Node3D.new()
	stele.name = "keep_stele"
	stele.position = LORE
	holder.add_child(stele)
	L.box(stele, "keep_stele_half", Vector3(0, 0.75, 0), Vector3(0.5, 1.5, 0.2), m.dark)
	L.box(stele, "keep_stele_tilt", Vector3(0.55, 0.4, 0.05), Vector3(0.7, 0.8, 0.2), m.dark, false)
	_label(holder, LORE + Vector3(0, 2.0, 0), PI * 0.5, "THE BROKEN STELE", BRASS, 26)
	_omni(holder, LORE + Vector3(0, 1.6, 0), EMBER, 1.2, 5.0)


static func _build_ramparts(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# South switchback: two flights around a mid landing.
	L.staircase(holder, "keep_stair_s1", STAIR_S1_A, STAIR_S1_B, 2.0, m.iron, m.iron)
	L.slab(holder, "keep_mid_landing", Rect2(-36.0, 3.0, 2.0, 5.0), MID_Y, m.timber, 0.4)
	L.staircase(holder, "keep_stair_s2", STAIR_S2_A, STAIR_S2_B, 2.0, m.iron, m.iron)

	# The wall-walk: an L of south and west walks around the crown.
	L.slab(holder, "keep_south_walk", Rect2(-55.0, 6.0, 9.0, 2.0), RAM_Y, m.stone, 0.4)
	L.slab(holder, "keep_west_walk", Rect2(-55.0, -6.0, 2.0, 12.0), RAM_Y, m.stone, 0.4)

	# The crown stair, up from the west walk onto the crown's south edge.
	L.staircase(holder, "keep_stair_crown", STAIR_C_A, STAIR_C_B, 2.0, m.iron, m.iron)

	# Crenellation merlons along the outer edge of the wall-walk.
	for x in range(-53, -47, 3):
		L.box(holder, "keep_merlon_s", Vector3(x, RAM_Y + 0.8, 7.95), Vector3(1.0, 1.6, 0.8), m.dark, false)
	for z in range(-9, 5, 4):
		L.box(holder, "keep_merlon_w", Vector3(-54.94, RAM_Y + 0.8, z), Vector3(0.8, 1.6, 1.0), m.dark, false)


static func _build_crown(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# The crown platform, raised on four briar-wrapped pillars (open beneath;
	# any fall lands safely on the court floor).
	L.slab(holder, "keep_crown_platform", Rect2(-58.0, -18.0, 7.0, 6.0), CROWN_Y, m.stone, 0.5)
	for cx: float in [-56.0, -53.0]:
		for cz: float in [-16.0, -14.0]:
			L.cylinder(holder, "keep_crown_pillar", Vector3(cx, CROWN_Y * 0.5 - 0.02, cz), 0.4, CROWN_Y - 0.04, m.moss, false, 10)

	# The Iron Thorn pedestal.
	L.cylinder(holder, "keep_thorn_pedestal", IRON_THORN + Vector3(0, 0.35, 0), 0.55, 0.7, m.dark, true, 12)
	var thorn := MeshInstance3D.new()
	thorn.name = "keep_iron_thorn"
	var tm := CylinderMesh.new()
	tm.top_radius = 0.02
	tm.bottom_radius = 0.16
	tm.height = 1.5
	tm.radial_segments = 8
	thorn.mesh = tm
	thorn.material_override = m.thorn
	thorn.position = IRON_THORN + Vector3(0, 1.5, 0)
	holder.add_child(thorn)
	rt.thorn = thorn
	rt.thorn_light = _omni(holder, IRON_THORN + Vector3(0, 1.8, 0), THORN, 2.4, 7.0)
	rt.thorn_label = _label(holder, IRON_THORN + Vector3(0, 2.65, -0.6), 0.0, "THE IRON THORN", THORN, 26)
	Signs.board(rt.thorn_label, 0.0, m, {"post": 2.65, "glow": true, "room": "THE IRON THORN  •  GONE"})


static func _build_postern(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Two eastward flights down from the crown's east edge to the court; the
	# crown-side mouth is gated. Descending east means the player boards the
	# stair from its top end (along the axis), so the guardrails never block.
	L.staircase(holder, "keep_stair_p1", STAIR_P1_A, STAIR_P1_B, 2.0, m.iron, m.iron)
	L.slab(holder, "keep_postern_landing", Rect2(-43.8, -16.98, 1.8, 1.96), RAM_Y, m.timber, 0.4)
	L.staircase(holder, "keep_stair_p2", STAIR_P2_A, STAIR_P2_B, 2.0, m.iron, m.iron)

	# The portcullis across the crown-side mouth of the postern.
	var gate := L.box(holder, "keep_postern_gate", POSTERN_GATE + Vector3.UP * 1.5, Vector3(0.5, 3.0, 3.0), m.iron)
	rt.portcullis = gate

	# The winch on the crown that raises it.
	var winch := Node3D.new()
	winch.name = "keep_postern_winch"
	winch.position = POSTERN_WINCH + Vector3.UP * 0.5
	holder.add_child(winch)
	rt.winch = winch
	L.cylinder(winch, "keep_winch_drum", Vector3.ZERO, 0.34, 0.8, m.brass, false, 12).rotation.z = PI * 0.5
	L.cylinder(winch, "keep_winch_axle", Vector3(0.44, 0, 0), 0.06, 0.16, m.iron, false, 8).rotation.z = PI * 0.5
	L.cylinder(winch, "keep_winch_crank", Vector3(0.48, 0.2, 0), 0.05, 0.5, m.iron, false, 8)
	for sx: float in [-0.4, 0.4]:
		L.box(holder, "keep_winch_post", POSTERN_WINCH + Vector3(sx, 0.5, 0), Vector3(0.12, 1.0, 0.12), m.iron, false)
	rt.winch_label = _label(holder, POSTERN_WINCH + Vector3(0, 1.08, 0), 0.0, "POSTERN WINCH", BRASS, 22)
	Signs.board(rt.winch_label, 0.0, m, {"glow": true, "room": "POSTERN  •  OPEN"})


static func _build_secret(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var secret := Node3D.new()
	secret.name = "keep_watcher_cache"
	secret.position = SECRET_POS
	holder.add_child(secret)
	rt.secret_node = secret
	L.box(secret, "keep_cache_body", Vector3(0, 0.25, 0), Vector3(0.9, 0.5, 0.7), m.dark)
	L.box(secret, "keep_cache_lid", Vector3(0, 0.52, 0), Vector3(0.96, 0.1, 0.76), m.brass, false)
	rt.secret_light = _omni(holder, SECRET_POS + Vector3(0, 1.0, 0), BRIAR, 2.4, 5.0)


static func _build_props(game, holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	for i in 3:
		L.box(holder, "keep_court_crate", Vector3(-22.0 - i * 2.0, 0.45, 8.0), Vector3(0.9, 0.9, 0.9), m.timber)
		L.cylinder(holder, "keep_court_barrel", Vector3(-24.0 - i * 2.0, 0.55, 10.0), 0.4, 1.1, m.dark, true, 8)
	# Briar tufts for the theme.
	for p: Vector3 in [Vector3(-16.0, 0.0, -6.0), Vector3(-38.0, 0.0, -8.0), Vector3(-50.0, RAM_Y, 6.0)]:
		var tuft := MeshInstance3D.new()
		tuft.name = "keep_briar"
		tuft.mesh = L.Vessels.bramble(0.95, int(p.x))
		tuft.material_override = m.cane
		tuft.position = p
		holder.add_child(tuft)
	# Pickups and a torch along the road.
	game._pickup(Vector3(-16.0, 0.6, 2.0), "mana", "keep_mana_0")
	game._pickup(Vector3(-26.0, 0.6, -14.0), "green", "keep_green_0")
	game._torch(Vector3(-16.0, 2.2, 5.0))


static func _build_enemies(game) -> void:
	for spec: Dictionary in ENEMY_SPAWNS:
		game._enemy(spec.pos, spec.kind == "ash_sentinel", str(spec.id), false, str(spec.kind))
