extends RefCounted

## CHAPTER VI — THE REGISTER (NORTH DISTRICT: THE WALKING PRESS)
## x = -24..24, z = -86..-32, floor y = 0. The parent supplies the outer gate at the
## south opening (x = -4..4, z = -32) and the garden lift at (0, 0, -80).
##
## The nave stands up. Its arched windows are ribs and its bells are teeth. The
## Walking Press strides the nave (x = -7..7) between z = -70 and -44 and punches
## telegraphed lanes across the fixed side floors. Three feed chains run from
## stanchions on the side floors to its shoulders. Break each one by:
##   · luring a punch onto its stanchion (the press tracks Caelen's z),
##   · firing The Last Word at the stanchion, its chain or the press itself,
##   · hitting the exposed stanchion with weapons, bolts, casks or the fork,
##   · freeing the Index bell (st.bell_free), which breaks the first chain on waking.
## Every break opens a shortcut, refills marked supply bins, drops a slug and
## sends a visible reinforcement down a chute. With all three gone the press kneels.
## Dock the head in its platen for a free finishing stroke that stamps the Crown's
## warrant VOID (st.press_done = true). No last-enemy hunt.
##
## Persistent state lives in `st` (plain values only). Node references live in root
## metadata under META_KEY and are never saved.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Proof = preload("res://scripts/chapters/register_proof.gd")

const META_KEY := "register_press"

const X_MIN := -24.0
const X_MAX := 24.0
const Z_MIN := -86.0
const Z_MAX := -32.0
const OPENING_HALF := 4.0
const LIFT_POS := Vector3(0.0, 0.0, -80.0)
const LIFT_CLEAR := 3.6

const NAVE_HALF := 7.5
const LANE_OUTER := 19.5
const LANE_HALF_Z := 2.6
const PRESS_Z_MIN := -70.0
const PRESS_Z_MAX := -44.0
const PRESS_REST_Z := -60.0
const PRESS_HALF := Vector3(5.0, 4.6, 4.0)
const PRESS_SPEED := 1.9
const TELEGRAPH := 1.3
const PUNCH_DAMAGE := 26
const PUNCH_ENEMY_DAMAGE := 260

const BALCONY_Y := 3.4
const BALCONY_X := 20.0
const ENTRY_GUIDE := Vector3(0.0, 0.5, -35.0)
const LECTERN_POS := Vector3(-6.4, 0.0, -36.6)
const PLATEN_POS := Vector3(0.0, 5.6, -32.7)
const BRIDGE_Z := -34.6
const RAMP_Z := -54.6
const DOCK_POS := Vector3(0.0, 0.0, -54.4)
const STROKE_IMPACT := 1.5
const STROKE_DUR := 3.2

const CHAIN_IDS := ["press_chain_a", "press_chain_b", "press_chain_c"]
const CHAIN_GUIDES := [Vector3(-13.0, 0.0, -50.0), Vector3(13.0, 0.0, -60.0), Vector3(-13.0, 0.0, -66.0)]
const CHAIN_NAMES := ["WEST FEED", "EAST FEED", "NORTH FEED"]
## Slug resting points (the surface they sit on). Handed to The Last Word via
## register_word.gd slug(game, id, pos) when that part is mounted.
const SLUGS := {
	"press_slug_nave": Vector3(0.0, 0.7, -37.4),
	"press_slug_west_gallery": Vector3(-21.8, BALCONY_Y, -62.0),
	"press_slug_east_gallery": Vector3(21.8, BALCONY_Y, -46.0),
}
const SEAL_MAX := 3
const WORD_PATH := "res://scripts/chapters/register_word.gd"
const WORD_META := "register_word"

# Palette — brass, blue and green supplies read against furnace red.
const HELL := Color("ff4a1c")
const FURNACE := Color("ff7a2e")
const BRASS := Color("ffcf7a")
const MANA_BLUE := Color("4fd9ff")
const VOID_WHITE := Color("f3efe2")
const ILSE_COL := Color("8ff0d6")
const WHISPER := Color("c8b8ff")
const CROWN := Color("ffd34d")


# =============================================================================
# Public contract
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	for key: String in ["dead", "taken", "broken"]:
		if not st.get(key) is Array:
			st[key] = []
	var m: Dictionary = game.mats
	var broken := _broken_count(st)
	var done := bool(st.get("press_done", false))
	var fallen := done or broken >= 3
	if fallen and not bool(st.get("press_fallen", false)):
		st["press_fallen"] = true
	var awake := bool(st.get("press_awake", false)) or fallen

	var refs := {
		"time": 0.0,
		"entered": false,
		"press_z": PRESS_REST_Z if fallen else -56.0,
		"walk_phase": 0.0,
		"wake_t": 1.0 if awake else -1.0,
		"punch_cd": 2.4,
		"tele_t": -1.0,
		"tele_side": 0,
		"tele_z": 0.0,
		"stagger_t": 0.0,
		"collapse_t": 1.0 if fallen else -1.0,
		"stroke_t": -1.0,
		"bridge_t": 1.0 if bool(st.get("press_bridge", false)) else -1.0,
		"ramp_t": [-1.0, -1.0, -1.0],
		"chain_seen": [false, false, false],
		"chains": [],
		"guides": [],
		"slugs": {},
		"slug_queue": [],
		"slug_mode": "",
		"teeth": [],
		"gears": [],
		"rams": [],
		"legs": [],
		"furnace_lights": [],
		"shortcuts": [],
	}
	root.set_meta(META_KEY, refs)

	_build_shell(game, root, m, refs, st)
	_build_side_floors(game, root, m, refs, st)
	_build_machinery(game, root, m, refs)
	_build_press(game, root, m, refs, done)
	_build_chains(game, root, m, refs, st)
	_build_supplies(game, root, m, refs, st)
	_build_sanctum(game, root, m, refs, st)
	Proof.build(game, root, st)

	for i in 3:
		if _chain_broken(st, i):
			refs.chain_seen[i] = true
			_apply_chain_broken_visual(refs, i)
			_set_shortcut(refs, i, true)
	if awake and not done:
		_spawn_waves(game, st, true)
	if fallen:
		_place_press(refs, PRESS_REST_Z, 1.0)
	elif not awake:
		_place_press(refs, float(refs.press_z), 0.0)
	else:
		_place_press(refs, float(refs.press_z), 1.0)
		_expose_guides(game, refs, st)
	if done:
		_apply_done_visual(game, refs, m, st)


static func step(game, st: Dictionary, delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return
	if not game.level_root.has_meta(META_KEY) or not is_instance_valid(game.player):
		return
	if _ui_paused(game):
		return
	var refs: Dictionary = game.level_root.get_meta(META_KEY)
	var dt := clampf(delta, 0.0, 0.1)
	refs.time = float(refs.time) + dt

	_flush_slugs(game, st, refs)
	_step_animations(refs, dt)
	_step_ambient(refs, dt)
	if int(game.hp) <= 0:
		return
	_step_entry_beat(game, st, refs)
	_step_slugs(game, st, refs)
	Proof.step(game, st, dt)

	var done := bool(st.get("press_done", false))
	if done:
		return
	if bool(st.get("press_fallen", false)):
		_step_collapse(refs, dt)
		_step_stroke(game, st, refs, dt)
		_update_chain_visuals(refs)
		return

	var awake := bool(st.get("press_awake", false))
	if not awake:
		if bool(st.get("index_done", false)) and _player_inside(game) and float(game.player.global_position.z) < -38.0:
			_wake(game, st, refs)
		_update_chain_visuals(refs)
		return

	if float(refs.wake_t) < 1.0:
		refs.wake_t = minf(1.0, float(refs.wake_t) + dt / 2.4)
		_place_press(refs, float(refs.press_z), _smooth(float(refs.wake_t)))
		_update_chain_visuals(refs)
		return

	_check_chain_breaks(game, st, refs)
	if bool(st.get("press_fallen", false)):
		return
	_step_press(game, st, refs, dt)
	_update_chain_visuals(refs)


static func interact(game, use := false) -> String:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return ""
	if not game.level_root.has_meta(META_KEY) or not is_instance_valid(game.player):
		return ""
	var p: Vector3 = game.player.global_position
	if p.x < X_MIN - 0.5 or p.x > X_MAX + 0.5 or p.z < Z_MIN - 0.5 or p.z > Z_MAX + 1.5:
		return ""
	var st: Dictionary = game._state()
	var refs: Dictionary = game.level_root.get_meta(META_KEY)
	var done := bool(st.get("press_done", false))

	if _flat_dist(p, DOCK_POS) < 3.0 and bool(st.get("press_fallen", false)) and (done or float(refs.collapse_t) >= 1.0):
		if done:
			if use:
				_read_warrant(game, st)
			return "[ E ] READ THE CROWN'S WARRANT"
		if float(refs.stroke_t) >= 0.0:
			return ""
		if use:
			_start_stroke(game, st, refs)
		return "[ E ] DOCK THE LAST WORD  •  FINAL STROKE"

	if _flat_dist(p, LECTERN_POS) < 2.4:
		if use:
			_read_roll(game, st)
		return "[ E ] READ THE ROLL OF THE MISSING"

	var proof_prompt := Proof.interact(game, use)
	if proof_prompt != "":
		return proof_prompt

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("press_done", false)):
		return {"text": "RIDE THE GARDEN LIFT", "target": LIFT_POS + Vector3.UP * 0.5}
	if not bool(st.get("index_done", false)):
		return {"text": "OPEN THE RED INDEXES", "target": ENTRY_GUIDE}
	if bool(st.get("press_fallen", false)) or _broken_count(st) >= 3:
		return {"text": "DOCK THE LAST WORD IN THE PRESS", "target": DOCK_POS + Vector3.UP * 0.5}
	if not bool(st.get("press_awake", false)):
		return {"text": "ENTER THE NAVE", "target": Vector3(0.0, 0.5, -40.0)}
	for i in 3:
		if not _chain_broken(st, i):
			return {"text": "BREAK THE FEED CHAINS  %d/3" % _broken_count(st), "target": (CHAIN_GUIDES[i] as Vector3) + Vector3.UP * 1.5}
	return {"text": "DOCK THE LAST WORD IN THE PRESS", "target": DOCK_POS + Vector3.UP * 0.5}


## Called by the parent's Last Word weapon on every impact. The parent owns
## charges and the crowd crush; this reacts with the district's machinery only.
static func stamp(game, point: Vector3, normal: Vector3) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return
	if not game.level_root.has_meta(META_KEY):
		return
	if point.x < X_MIN - 1.0 or point.x > X_MAX + 1.0 or point.z < Z_MIN - 1.0 or point.z > Z_MAX + 1.5:
		return
	var st: Dictionary = game._state()
	if bool(st.get("press_done", false)):
		return
	var refs: Dictionary = game.level_root.get_meta(META_KEY)

	if not bool(st.get("press_bridge", false)) and point.distance_to(PLATEN_POS) < 3.4:
		_drop_bridge(game, st, refs)
		return

	if not bool(st.get("press_awake", false)) or bool(st.get("press_fallen", false)):
		return

	var hit_chain := -1
	for i in 3:
		if _chain_broken(st, i):
			continue
		var g: Vector3 = (CHAIN_GUIDES[i] as Vector3) + Vector3.UP * 1.6
		var anchor := _press_anchor(refs, i)
		if point.distance_to(g) < 3.6 or _segment_dist(point, g + Vector3.UP * 1.6, anchor) < 1.8:
			hit_chain = i
			break
	if hit_chain >= 0:
		_break_chain(game, st, refs, hit_chain, "seal")
		return

	var pz := float(refs.press_z)
	if absf(point.x) < PRESS_HALF.x + 1.6 and absf(point.z - pz) < PRESS_HALF.z + 1.6 and point.y < PRESS_HALF.y * 2.0 + 2.5:
		refs.stagger_t = 3.6
		refs.tele_t = -1.0
		_set_telegraph(refs, false)
		_set_weak_point(refs, true)
		game._sound_at("bell_crack", Vector3(0.0, 6.0, pz), 0.7)
		_banner(game, "THE PRESS REELS  •  FEED THROAT EXPOSED", VOID_WHITE)
		var nearest := -1
		var best := INF
		for i in 3:
			if _chain_broken(st, i):
				continue
			var d := absf((CHAIN_GUIDES[i] as Vector3).z - pz)
			if d < best:
				best = d
				nearest = i
		if nearest >= 0:
			_break_chain(game, st, refs, nearest, "throat")


# =============================================================================
# Architecture
# =============================================================================

static func _build_shell(game, root: Node3D, m: Dictionary, refs: Dictionary, st: Dictionary) -> void:
	L.slab(root, "press_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, Z_MAX - Z_MIN), 0.0, m.floor, 0.9)
	# Nave press-lane markings and brass rails along the stride.
	L.box(root, "nave_bed", Vector3(0.0, 0.02, -58.0), Vector3(12.0, 0.04, 32.0), m.basalt, false)
	for side: float in [-1.0, 1.0]:
		L.box(root, "nave_rail", Vector3(side * NAVE_HALF, 0.05, -57.0), Vector3(0.22, 0.1, 30.0), m.brass, false)
		for z in range(-70, -42, 4):
			var tick := L.box(root, "lane_hazard", Vector3(side * (NAVE_HALF + 0.9), 0.04, float(z)), Vector3(1.4, 0.03, 0.42), m.warning, false)
			tick.rotation.y = side * 0.5

	# Perimeter walls, 15 m tall; the south wall keeps x = -4..4 open to the floor.
	var h := 15.0
	L.box(root, "press_wall_west", Vector3(X_MIN - 0.5, h * 0.5, -59.0), Vector3(1.0, h, 54.0), m.basalt)
	L.box(root, "press_wall_east", Vector3(X_MAX + 0.5, h * 0.5, -59.0), Vector3(1.0, h, 54.0), m.basalt)
	L.box(root, "press_wall_north", Vector3(0.0, h * 0.5, Z_MIN - 0.5), Vector3(50.0, h, 1.0), m.basalt)
	for side: float in [-1.0, 1.0]:
		var cx := side * (OPENING_HALF + (X_MAX - OPENING_HALF) * 0.5)
		L.box(root, "press_wall_south", Vector3(cx, h * 0.5, Z_MAX - 0.5), Vector3(X_MAX - OPENING_HALF, h, 1.0), m.basalt)
		L.box(root, "south_jamb", Vector3(side * (OPENING_HALF + 0.285), 3.2, Z_MAX - 1.05), Vector3(0.6, 6.4, 0.3), m.brass, false)
	L.box(root, "south_lintel", Vector3(0.0, 10.7, Z_MAX - 0.5), Vector3(OPENING_HALF * 2.0, 8.6, 1.0), m.basalt)
	_sign(root, Vector3(0.0, 7.3, Z_MAX - 1.05), PI, "THE REGISTER  ·  NAVE OF THE PRESS", BRASS, m)

	# Window ribs — the arched windows of the nave are the press's ribcage.
	for z in range(-80, -34, 8):
		var rib := L.vaulted_rib(root, Vector3(0.0, 12.5, float(z)), 46.0, 3.4, m.dark, m.brass)
		rib.name = "window_rib"
		for side: float in [-1.0, 1.0]:
			var win := L.box(root, "furnace_window", Vector3(side * (X_MAX - 0.02), 8.6, float(z) + 4.0), Vector3(0.06, 4.6, 2.2), m.cinder, false)
			win.name = "furnace_window"

	# Engraved platen above the opening: a Last Word shot stamps a bridge into place.
	var platen := L.box(root, "engraved_platen", PLATEN_POS, Vector3(5.2, 2.6, 0.3), m.brass, false)
	for i in 5:
		L.box(platen, "platen_groove", Vector3(-2.0 + float(i), 0.0, -0.18), Vector3(0.12, 2.2, 0.08), m.dark, false)
	var pl := _sign(root, PLATEN_POS + Vector3(0.0, -1.62, -0.2), PI, "ENGRAVED PLATEN  ·  STRIKE TO SET THE CROSSING", BRASS, m)
	refs["platen_sign"] = pl
	if bool(st.get("press_bridge", false)):
		pl.text = "CROSSING SET"

	# Roll-call lectern near the entrance — Seraphina's handwriting.
	var lec := Node3D.new()
	lec.name = "roll_lectern"
	lec.position = LECTERN_POS
	root.add_child(lec)
	L.box(lec, "lectern_post", Vector3(0.0, 0.6, 0.0), Vector3(0.5, 1.2, 0.5), m.dark)
	var desk := L.box(lec, "lectern_desk", Vector3(0.0, 1.32, 0.0), Vector3(1.4, 0.12, 0.9), m.timber, false)
	desk.rotation.x = 0.35
	L.box(lec, "roll_sheet", Vector3(0.0, 1.4, 0.0), Vector3(1.0, 0.02, 0.7), m.stone, false).rotation.x = 0.35
	L.cylinder(lec, "pen", Vector3(0.38, 1.48, -0.1), 0.025, 0.5, m.iron, false, 6).rotation.z = 1.2
	game._light(LECTERN_POS + Vector3(0.0, 2.6, 0.0), BRASS, 1.6, 6.0)


static func _build_side_floors(game, root: Node3D, m: Dictionary, refs: Dictionary, st: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var tag := "west" if side < 0.0 else "east"
		# Proofreaders' galleries along both walls (x = 20..23.5, y = 3.4).
		var bx := side * (BALCONY_X + 1.75)
		L.slab(root, "proof_gallery_" + tag, Rect2(minf(side * BALCONY_X, side * 23.5), -72.0, 3.5, 38.8), BALCONY_Y, m.timber, 0.36)
		for z in [-71.0, -62.0, -53.0, -44.0, -36.0]:
			L.cylinder(root, "gallery_post", Vector3(side * (BALCONY_X + 0.3), BALCONY_Y * 0.5 - 0.18, z), 0.2, BALCONY_Y - 0.36, m.iron, true, 8)
		# Rails leave a drop gap at z = -60..-57 (second way down onto a catch grate)
		# and a landing gap at z = -57..-52 for the shortcut ramp.
		_rail(root, Vector3(side * BALCONY_X, BALCONY_Y, -72.0), Vector3(side * BALCONY_X, BALCONY_Y, -60.0), m)
		_rail(root, Vector3(side * BALCONY_X, BALCONY_Y, -52.0), Vector3(side * BALCONY_X, BALCONY_Y, -41.0), m)
		L.iron_grate_floor(root, Vector3(side * 18.6, 0.0, -58.6), Vector2(2.6, 2.6), m.iron)
		# Main stair up from the side floor at the south end, running toward the wall.
		L.staircase(root, "gallery_stair_" + tag, Vector3(side * 14.0, 0.0, -38.6), Vector3(side * BALCONY_X, BALCONY_Y, -38.6), 2.3, m.timber, m.iron)
		_sign(root, Vector3(bx, BALCONY_Y + 2.6, -71.4), 0.0, "PROOFREADERS' GALLERY", BRASS, m)

		# Shortcut ramp (dropped by a chain break) from side floor up to the gallery.
		var idx := 0 if side < 0.0 else 1
		var ramp := Node3D.new()
		ramp.name = "chain_ramp_" + tag
		root.add_child(ramp)
		L.staircase(ramp, "spill_ramp", Vector3(side * 12.0, 0.0, RAMP_Z), Vector3(side * BALCONY_X, BALCONY_Y, RAMP_Z), 2.2, m.iron, m.brass)
		refs.shortcuts.append(ramp)
		if not _chain_broken(st, idx):
			ramp.position.y = 7.0
			L.set_assembly_active(ramp, false, false)
		else:
			refs.ramp_t[idx] = 1.0

		# Reinforcement chutes (visible) high in the side walls.
		var chute := Vector3(side * 23.0, 4.8, -46.0 if side < 0.0 else -56.0)
		L.box(root, "collector_chute", chute, Vector3(1.6, 2.4, 3.0), m.iron, false)
		L.box(root, "chute_mouth", chute + Vector3(-side * 0.82, -0.6, 0.0), Vector3(0.06, 1.4, 2.4), m.cinder, false)
		L.box(root, "chute_lip", Vector3(side * 21.5, BALCONY_Y + 0.02, chute.z), Vector3(1.2, 0.08, 2.6), m.brass, false)

	# Crossover bridge, stamped into place via the engraved platen.
	var bridge := Node3D.new()
	bridge.name = "stamped_crossing"
	root.add_child(bridge)
	L.slab(bridge, "crossing_deck", Rect2(-BALCONY_X - 0.2, BRIDGE_Z - 1.0, BALCONY_X * 2.0 + 0.4, 2.0), BALCONY_Y, m.iron, 0.34)
	L.box(bridge, "crossing_trim", Vector3(0.0, BALCONY_Y + 0.02, BRIDGE_Z), Vector3(BALCONY_X * 2.0, 0.04, 0.3), m.brass, false)
	_rail(bridge, Vector3(-BALCONY_X, BALCONY_Y, BRIDGE_Z - 1.0), Vector3(BALCONY_X, BALCONY_Y, BRIDGE_Z - 1.0), m)
	refs["bridge"] = bridge
	if not bool(st.get("press_bridge", false)):
		bridge.position.y = 9.0
		L.set_assembly_active(bridge, false, false)

	# The north feed opens the west return gate into the lift sanctum.
	L.box(root, "sanctum_wall_east", Vector3(15.75, 3.0, -74.6), Vector3(15.5, 6.0, 0.8), m.basalt)
	var shutter := L.box(root, "north_return_shutter", Vector3(-12.0, 2.6, -74.1), Vector3(5.0, 5.2, 0.3), m.iron)
	for i in 5:
		L.box(shutter, "shutter_slat", Vector3(0.0, -2.0 + float(i), 0.18), Vector3(4.9, 0.12, 0.08), m.brass, false)
	refs.shortcuts.append(shutter)
	if _chain_broken(st, 2):
		refs.ramp_t[2] = 1.0
		shutter.position.y = 8.0
		L.set_assembly_active(shutter, false, false)
	# West sanctum wall with a doorway behind the shutter.
	L.box(root, "sanctum_wall_west_outer", Vector3(-19.25, 3.0, -74.6), Vector3(8.5, 6.0, 0.8), m.basalt)
	L.box(root, "sanctum_wall_west_inner", Vector3(-8.75, 3.0, -74.6), Vector3(1.5, 6.0, 0.8), m.basalt)
	L.box(root, "sanctum_lintel_west", Vector3(-12.0, 5.6, -74.6), Vector3(5.0, 0.8, 0.8), m.basalt)
	_sign(root, Vector3(-12.0, 5.6, -75.08), PI, "RETURN GATE  ·  NORTH FEED", BRASS, m)


static func _build_machinery(game, root: Node3D, m: Dictionary, refs: Dictionary) -> void:
	# Furnace ranks along both walls, red-hot type racks and chained cathedral bells.
	for side: float in [-1.0, 1.0]:
		for z: float in [-43.0, -67.0]:
			var f := Vector3(side * 22.6, 1.4, z)
			L.box(root, "furnace_body", f, Vector3(2.2, 2.8, 3.2), m.dark)
			L.box(root, "furnace_mouth", f + Vector3(-side * 1.12, -0.2, 0.0), Vector3(0.05, 1.4, 2.0), m.cinder, false)
			L.furnace_plume(root, f + Vector3(-side * 0.4, 1.8, 0.0), 14, 1.6, Vector2(1.2, 2.4), 0.5, Color(1.0, 0.45, 0.1, 0.8), Color(0.2, 0.05, 0.02, 0.0), true)
			refs.furnace_lights.append(game._light(f + Vector3(-side * 2.0, 0.6, 0.0), FURNACE, 2.6, 9.0))
		# Red-hot type racks between the furnaces.
		for z: float in [-48.0, -52.0, -64.0]:
			var rack := Vector3(side * 23.2, 0.0, z)
			L.box(root, "type_rack", rack + Vector3(0.0, 1.2, 0.0), Vector3(0.9, 2.4, 2.6), m.iron)
			for r in 3:
				L.box(root, "hot_type", rack + Vector3(-side * 0.48, 0.5 + float(r) * 0.7, 0.0), Vector3(0.08, 0.42, 2.3), m.ember, false)

	# Chained cathedral bells hanging over the sanctum, silent.
	for bxz: Vector2 in [Vector2(-8.0, -80.0), Vector2(8.0, -80.0)]:
		var top := Vector3(bxz.x, 14.0, bxz.y)
		L.hanging_chain(root, top, top + Vector3.DOWN * 4.0, 0.08, m.iron)
		L.cone(root, "sanctum_bell", top + Vector3.DOWN * 5.0, 1.3, 0.5, 2.0, m.brass, 14)

	# Great drive gears on the north wall that turn while the press walks.
	for gx: float in [-16.0, 16.0]:
		var gear := _build_gear(root, Vector3(gx, 10.0, Z_MIN + 0.4), 2.6, m)
		refs.gears.append(gear)

	# Overhead hell-light.
	game._light(Vector3(0.0, 13.0, -40.0), HELL, 3.0, 26.0)
	game._light(Vector3(0.0, 13.0, -64.0), HELL, 3.2, 26.0)
	L.hanging_chain_lamp(game, root, Vector3(-13.0, 9.0, -58.0), 3.0, BRASS, 2.0, 10.0)
	L.hanging_chain_lamp(game, root, Vector3(13.0, 9.0, -58.0), 3.0, BRASS, 2.0, 10.0)

	# Shared telegraph markers (one per side + nave stomp).
	var tele := []
	for i in 3:
		var marker := L.box(root, "punch_lane", Vector3.ZERO, Vector3(12.0, 0.05, LANE_HALF_Z * 2.0), m.warning, false)
		if i == 2:
			(marker.get_child(0) as MeshInstance3D).mesh.size = Vector3(NAVE_HALF * 2.0, 0.05, 5.0)
		marker.visible = false
		tele.append(marker)
	refs["tele_markers"] = tele
	# Raised teeth along each side floor edge — they rise to telegraph a lane.
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var tooth := L.cone(root, "press_tooth", Vector3(side * (NAVE_HALF + 0.6), -0.4, 0.0), 0.28, 0.02, 0.8, m.iron, 4)
			tooth.set_meta("side", side)
			tooth.set_meta("slot", i)
			refs.teeth.append(tooth)


static func _build_press(game, root: Node3D, m: Dictionary, refs: Dictionary, done: bool) -> void:
	var body := AnimatableBody3D.new()
	body.name = "walking_press"
	body.sync_to_physics = true
	body.collision_layer = L.LAYER_WORLD
	body.collision_mask = 0
	root.add_child(body)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = PRESS_HALF * 2.0
	col.shape = shape
	col.position.y = PRESS_HALF.y
	body.add_child(col)
	refs["press"] = body
	refs["press_shape"] = col

	var hull := Node3D.new()
	hull.name = "press_hull"
	body.add_child(hull)
	refs["hull"] = hull
	# Body: a cathedral chancel on legs.
	L.box(hull, "press_crown", Vector3(0.0, 6.6, 0.0), Vector3(10.0, 4.0, 8.0), m.dark, false)
	L.box(hull, "press_trim", Vector3(0.0, 8.7, 0.0), Vector3(10.4, 0.25, 8.4), m.brass, false)
	L.cone(hull, "press_spire", Vector3(0.0, 10.4, 0.0), 2.4, 0.2, 3.4, m.basalt, 4)
	L.box(hull, "press_platen", Vector3(0.0, 3.6, 0.0), Vector3(8.4, 1.6, 6.6), m.iron, false)
	L.box(hull, "platen_type", Vector3(0.0, 2.75, 0.0), Vector3(7.6, 0.12, 5.8), m.ember, false)
	# Window ribs down both flanks.
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var rz := -3.0 + float(i) * 2.0
			L.box(hull, "flank_rib", Vector3(side * 5.08, 6.6, rz), Vector3(0.22, 3.8, 0.34), m.brass, false)
			L.box(hull, "flank_window", Vector3(side * 5.04, 6.8, rz + 1.0), Vector3(0.06, 2.6, 1.2), m.cinder, false)
	# Bell teeth along the front lip.
	for i in 5:
		var bx := -3.6 + float(i) * 1.8
		L.cone(hull, "bell_tooth", Vector3(bx, 4.1, 4.15), 0.62, 0.22, 1.1, m.brass, 10)
	# Furnace maw and the warrant plate.
	var maw := L.box(hull, "press_maw", Vector3(0.0, 6.4, 4.02), Vector3(3.0, 1.8, 0.06), m.cinder, false)
	refs["maw"] = maw
	# A mobile pipe organ. The brass fins break up the glare of the firebox,
	# leaving the centre clear for the blue weak-point signal.
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var x := side * (1.95 + i * .65)
			var height := 3.8 + .65 * i
			L.cylinder(hull, "organ", Vector3(x, 4.6 + height * .5, 4.12), .25, height, m.brass, false, 12)
			L.cylinder(hull, "mouth", Vector3(x, 4.6 + height, 4.12), .29, .16, m.iron, false, 12)
			L.box(hull, "wind_slit", Vector3(x, 5.6 + i * .34, 4.37), Vector3(.19, .78, .04), m.ember, false)
			L.cone(hull, "spire", Vector3(x, 5.48 + height, 4.12), .27, .01, 1.6, m.dark, 8)
		L.vaulted_rib(hull, Vector3(side * 3.3, 8.6, 4.44), 2.85, 2.1, m.iron, m.brass)
		for j in 3:
			var tine := L.box(hull, "jaw", Vector3(side * (1.0 + j * .23), 6.4, 4.12), Vector3(.09, 1.94, .18), m.iron, false)
			tine.rotation.z = side * .14
	var firelight := OmniLight3D.new()
	firelight.light_color = Color("ff7238")
	firelight.light_energy = 6
	firelight.omni_range = 9
	firelight.position = Vector3(0,5.2,6)
	hull.add_child(firelight)
	var warrant := Label3D.new()
	warrant.name = "crown_warrant"
	warrant.text = "BY WARRANT OF THE CROWN\nDEPARTED" if not done else "WARRANT  ·  VOID"
	warrant.font_size = 36
	warrant.pixel_size = 0.006
	warrant.position = Vector3(0.0, 8.0, 4.12)
	warrant.modulate = CROWN if not done else VOID_WHITE
	warrant.outline_size = 8
	warrant.outline_modulate = Color("160606")
	warrant.shaded = false
	hull.add_child(warrant)
	refs["warrant"] = warrant
	# Weak point: the feed throat, lit when stamped.
	var throat := L.cylinder(hull, "feed_throat", Vector3(0.0, 6.4, 4.1), 0.9, 0.2, m.ice, false, 12)
	throat.rotation.x = PI * 0.5
	throat.visible = false
	refs["throat"] = throat
	# Dock socket for the head.
	var dock := L.box(hull, "head_dock", Vector3(0.0, 2.2, 4.2), Vector3(1.8, 1.2, 0.5), m.brass, false)
	refs["dock"] = dock
	refs["dock_light"] = game._light(Vector3(0.0, 2.4, PRESS_REST_Z + 5.0), BRASS, 0.0, 7.0)

	# Four piston legs and two side rams.
	for side: float in [-1.0, 1.0]:
		for fz: float in [-3.0, 3.0]:
			var leg := Node3D.new()
			leg.name = "press_leg"
			leg.position = Vector3(side * 4.2, 0.0, fz)
			hull.add_child(leg)
			L.cylinder(leg, "leg_piston", Vector3(0.0, 1.5, 0.0), 0.5, 3.0, m.iron, false, 10)
			L.cylinder(leg, "leg_foot", Vector3(0.0, 0.15, 0.0), 0.9, 0.3, m.brass, false, 10)
			refs.legs.append(leg)
		var ram := Node3D.new()
		ram.name = "side_ram"
		ram.set_meta("side", side)
		body.add_child(ram)
		L.box(ram, "ram_arm", Vector3(side * 3.0, 0.0, 0.0), Vector3(6.0, 0.7, 1.0), m.iron, false)
		L.box(ram, "ram_head", Vector3(side * 6.4, -0.6, 0.0), Vector3(5.0, 1.0, 4.6), m.dark, false)
		L.box(ram, "ram_type", Vector3(side * 6.4, -1.12, 0.0), Vector3(4.6, 0.08, 4.2), m.ember, false)
		refs.rams.append(ram)
	_set_rams(refs, 0.0, 0)


static func _build_chains(game, root: Node3D, m: Dictionary, refs: Dictionary, st: Dictionary) -> void:
	for i in 3:
		var gp: Vector3 = CHAIN_GUIDES[i]
		var side := signf(gp.x)
		# Stanchion: a breakable sprocket post. Joins game.breakables once the press is up.
		var post := RigidBody3D.new()
		post.name = "feed_guide_%d" % i
		post.position = gp + Vector3.UP * 1.6
		post.freeze = true
		post.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		post.mass = 400.0
		post.collision_layer = L.LAYER_PUSHABLE
		post.collision_mask = 0
		post.set_meta("breakable", true)
		post.set_meta("id", CHAIN_IDS[i])
		post.set_meta("loot", "none")
		post.set_meta("interact_hint", "%s CHAIN GUIDE  •  BREAK IT" % CHAIN_NAMES[i])
		root.add_child(post)
		var pc := CollisionShape3D.new()
		var ps := BoxShape3D.new()
		ps.size = Vector3(1.4, 3.2, 1.4)
		pc.shape = ps
		post.add_child(pc)
		L.box(post, "guide_post", Vector3.ZERO, Vector3(1.2, 3.2, 1.2), m.iron, false)
		L.box(post, "guide_band", Vector3(0.0, 0.4, 0.0), Vector3(1.3, 0.3, 1.3), m.cinder, false)
		var sprocket := _build_gear(post, Vector3(0.0, 1.7, 0.0), 0.8, m)
		sprocket.rotation.y = PI * 0.5
		refs.gears.append(sprocket)
		refs.guides.append(post)
		_sign(post, Vector3(-side * .645, 1.15, 0), -side * PI * .5, CHAIN_NAMES[i] + " CHAIN", HELL, m)
		# The hot band lights the working face until the guide breaks.
		var glow := OmniLight3D.new()
		glow.name = "feed_glow"
		glow.light_color = BRASS
		glow.light_energy = 2.0
		glow.omni_range = 4.0
		glow.position = Vector3(-side * 1.65, .4, .45)
		glow.hide()
		post.add_child(glow)
		# Stanchion footing stays after the break.
		L.box(root, "guide_footing", gp + Vector3.UP * 0.12, Vector3(2.0, 0.24, 2.0), m.dark, false)
		# The chain itself: a single stretched link mesh updated each frame.
		var link := MeshInstance3D.new()
		link.name = "feed_chain_%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16
		cm.bottom_radius = 0.16
		cm.height = 1.0
		cm.radial_segments = 6
		link.mesh = cm
		link.material_override = m.iron
		root.add_child(link)
		refs.chains.append(link)
		if _chain_broken(st, i):
			post.queue_free()


static func _build_supplies(game, root: Node3D, m: Dictionary, refs: Dictionary, st: Dictionary) -> void:
	# Opening budget: three flasks and six mana split between the west and east routes.
	game._pickup(Vector3(-16.0, 0.65, -41.5), "flask", "press_w_flask")
	game._pickup(Vector3(-18.0, 0.65, -44.0), "mana", "press_w_mana_1")
	game._pickup(Vector3(-10.5, 0.65, -55.0), "green", "press_w_green_1")
	game._pickup(Vector3(16.0, 0.65, -41.5), "flask", "press_e_flask")
	game._pickup(Vector3(18.0, 0.65, -44.0), "mana", "press_e_mana_1")
	game._pickup(Vector3(10.5, 0.65, -55.0), "green", "press_e_green_1")
	# Gallery supply pockets (stair up, drop gap down).
	game._pickup(Vector3(-21.8, BALCONY_Y + 0.65, -50.0), "mana", "press_w_gal_mana")
	game._pickup(Vector3(-21.8, BALCONY_Y + 0.65, -66.0), "flask", "press_w_gal_flask")
	game._pickup(Vector3(21.8, BALCONY_Y + 0.65, -66.0), "green", "press_e_gal_green")
	game._pickup(Vector3(21.8, BALCONY_Y + 0.65, -52.0), "mana", "press_e_gal_mana")
	# Marked refill bins beside each stanchion (filled on its break).
	for i in 3:
		var gp: Vector3 = CHAIN_GUIDES[i]
		var bin := gp + Vector3(signf(gp.x) * 3.2, 0.0, 0.0)
		L.box(root, "supply_bin", bin + Vector3.UP * 0.3, Vector3(2.4, 0.6, 1.4), m.brass, false)
		L.box(root, "bin_mark_blue", bin + Vector3(-0.6, 0.62, 0.0), Vector3(0.7, 0.04, 1.0), m.mana, false)
		L.box(root, "bin_mark_green", bin + Vector3(0.6, 0.62, 0.0), Vector3(0.7, 0.04, 1.0), m.acid, false)
		if _chain_broken(st, i):
			_spill(game, i)
	# Slugs for The Last Word: one in plain view behind the first pack, two in the galleries.
	for id: String in SLUGS.keys():
		refs.slug_queue.append([id, SLUGS[id]])
	for i in 3:
		if _chain_broken(st, i):
			refs.slug_queue.append(["press_slug_spill_%d" % i, _spill_slug_pos(i)])
	# A loaded conveyor delivers the nave slug in plain sight.
	L.box(root, "slug_conveyor", Vector3(0.0, 0.35, -37.4), Vector3(1.6, 0.7, 3.6), m.iron)
	for i in 4:
		L.cylinder(root, "conveyor_roller", Vector3(0.0, 0.72, -38.8 + float(i) * 0.9), 0.09, 1.5, m.brass, false, 8).rotation.z = PI * 0.5


static func _build_sanctum(game, root: Node3D, m: Dictionary, refs: Dictionary, st: Dictionary) -> void:
	# North sanctum (z = -86..-75). The lift footprint at (0, 0, -80) stays clear.
	L.box(root, "sanctum_floor_ring", Vector3(0.0, 0.03, -80.0), Vector3(LIFT_CLEAR * 2.0, 0.04, LIFT_CLEAR * 2.0), m.brass, false)
	L.add_alchemical_font(game, Vector3(-17.0, 0.0, -82.0))
	game._pickup(Vector3(-8.0, 0.65, -78.0), "flask", "press_sanctum_flask")
	game._pickup(Vector3(8.0, 0.65, -78.0), "mana", "press_sanctum_mana")
	game._pickup(Vector3(14.0, 0.65, -82.0), "green", "press_sanctum_green")
	game._light(Vector3(0.0, 6.0, -80.0), MANA_BLUE, 1.6, 10.0)
	_sign(root, Vector3(0.0, 7.2, Z_MIN + 0.08), 0.0, "GARDEN LIFT  ·  UP TO THE ORCHARD", ILSE_COL, m)


## The Last Word is built after this part, so slugs wait for the first step.
## With it mounted they become its slugs; standalone, this part draws and grants them.
static func _flush_slugs(game, st: Dictionary, refs: Dictionary) -> void:
	if (refs.slug_queue as Array).is_empty():
		return
	if str(refs.slug_mode).is_empty():
		refs.slug_mode = "word" if game.level_root.has_meta(WORD_META) and ResourceLoader.exists(WORD_PATH) else "local"
	var queue: Array = refs.slug_queue
	refs.slug_queue = []
	if str(refs.slug_mode) == "word":
		var word: Variant = load(WORD_PATH)
		for entry: Array in queue:
			word.slug(game, str(entry[0]), entry[1])
		return
	for entry: Array in queue:
		_build_slug(game.level_root, game.mats, refs, st, str(entry[0]), (entry[1] as Vector3) + Vector3.UP * 0.5)


static func _build_slug(root: Node3D, m: Dictionary, refs: Dictionary, st: Dictionary, id: String, pos: Vector3) -> void:
	if _slug_ids(st).has(id) or refs.slugs.has(id):
		return
	var slug := Node3D.new()
	slug.name = "type_slug"
	slug.position = pos
	root.add_child(slug)
	L.box(slug, "slug_body", Vector3.ZERO, Vector3(0.5, 0.7, 0.5), m.brass, false)
	L.box(slug, "slug_face", Vector3(0.0, 0.36, 0.0), Vector3(0.42, 0.04, 0.42), m.cinder, false)
	var lbl := Label3D.new()
	lbl.text = "SLUG"
	lbl.font_size = 28
	lbl.pixel_size = 0.005
	lbl.position = Vector3(0.0, 0.75, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = BRASS
	lbl.shaded = false
	slug.add_child(lbl)
	slug.set_meta("base_y", pos.y)
	refs.slugs[id] = slug


# =============================================================================
# Runtime
# =============================================================================

static func _step_animations(refs: Dictionary, dt: float) -> void:
	var b: Node3D = refs.get("bridge")
	if float(refs.bridge_t) >= 0.0 and float(refs.bridge_t) < 1.0 and is_instance_valid(b):
		refs.bridge_t = minf(1.0, float(refs.bridge_t) + dt / 0.35)
		var u := float(refs.bridge_t)
		b.position.y = lerpf(9.0, 0.0, u * u)
		if u >= 1.0:
			L.set_assembly_active(b, true, false)
	for i in 3:
		var t := float(refs.ramp_t[i])
		if t < 0.0 or t >= 1.0:
			continue
		t = minf(1.0, t + dt / 0.7)
		refs.ramp_t[i] = t
		var node: Node3D = refs.shortcuts[i]
		if not is_instance_valid(node):
			continue
		if i < 2:
			node.position.y = lerpf(7.0, 0.0, t * t)
		else:
			node.position.y = lerpf(2.6, 8.0, _smooth(t))
		if t >= 1.0:
			L.set_assembly_active(node, i < 2, false)


static func _step_ambient(refs: Dictionary, dt: float) -> void:
	var t := float(refs.time)
	for g_v: Variant in refs.gears:
		if is_instance_valid(g_v):
			(g_v as Node3D).rotation.z += dt * 0.6
	for i in refs.furnace_lights.size():
		var l: Variant = refs.furnace_lights[i]
		if is_instance_valid(l):
			(l as OmniLight3D).light_energy = 2.4 + sin(t * 7.0 + float(i) * 1.7) * 0.35 + sin(t * 13.0 + float(i)) * 0.2
	for id: String in refs.slugs.keys():
		var s: Variant = refs.slugs[id]
		if is_instance_valid(s):
			var n := s as Node3D
			n.rotation.y += dt * 1.6
			n.position.y = float(n.get_meta("base_y")) + sin(t * 2.4) * 0.08


static func _step_entry_beat(game, st: Dictionary, refs: Dictionary) -> void:
	if bool(refs.entered) or not _player_inside(game):
		return
	if float(game.player.global_position.z) > -34.0:
		return
	refs.entered = true
	var choice := _voice(game)
	var body := "The nave is a page standing on its edge. Every pew is a line of type. The windows are ribs and the bells are teeth. Somewhere above, a pen is still scratching names into the roll faster than anyone could answer them."
	if choice == "caelen":
		body += " Ilse took my arm and read the first name aloud for me."
	elif choice == "ilse":
		body += " Ilse's voice came up through the floor, humming under the stamping."
	game._story_event("register_press_enter", "THE NAVE OF THE PRESS", body, "THE NAVE OF THE PRESS")


static func _step_slugs(game, st: Dictionary, refs: Dictionary) -> void:
	var p: Vector3 = game.player.global_position
	for id: String in refs.slugs.keys():
		var s: Variant = refs.slugs[id]
		if not is_instance_valid(s):
			refs.slugs.erase(id)
			continue
		var n := s as Node3D
		if p.distance_to(n.position) > 1.6:
			continue
		if not _grant_slug(game, st, id):
			continue
		refs.slugs.erase(id)
		n.queue_free()
		game._sound_at("pickup", n.position, 0.8)
		game._message("TYPE SLUG LOADED  •  THE LAST WORD", 1.8)


static func _wake(game, st: Dictionary, refs: Dictionary) -> void:
	st["press_awake"] = true
	refs.wake_t = 0.0
	refs.punch_cd = 3.6
	game._sound_at("bell_crack", Vector3(0.0, 6.0, float(refs.press_z)), 0.55)
	game._sound_at("gear_grind", Vector3(0.0, 4.0, float(refs.press_z)), 0.7)
	game.camera_shake = maxf(float(game.camera_shake), 0.3)
	_banner(game, "THE NAVE STANDS UP", HELL)
	var choice := _voice(game)
	if choice == "caelen":
		_say(game, "ILSE", "It's walking. Caelen, the whole church is walking. Break its chains, and get out of the lane when it rears. I'll call the names.", 5.8, ILSE_COL)
	elif choice == "ilse":
		_say(game, "THE GARDEN — ILSE'S VOICE", "...three chains feed it. i can feel them pulling the roots. cut them. when it rears, get out of its lane...", 5.8, ILSE_COL)
	else:
		_say(game, "CAELEN", "Three feed chains. Cut them and it starves. When it rears, get out of its lane.", 4.8, BRASS)
	_spawn_waves(game, st)
	_expose_guides(game, refs, st)
	if bool(st.get("bell_free", false)) and not bool(st.get("press_bell_used", false)):
		st["press_bell_used"] = true
		for i in 3:
			if not _chain_broken(st, i):
				game._sound_at("bell", CHAIN_GUIDES[i], 0.5)
				_say(game, "THE FREED BELL", "...DONG...", 2.0, BRASS)
				_break_chain(game, st, refs, i, "bell")
				break
	if not bool(st.get("press_fallen", false)):
		game._on_checkpoint_reached("press_awake", "The Walking Press")


static func _step_press(game, st: Dictionary, refs: Dictionary, dt: float) -> void:
	var p: Vector3 = game.player.global_position
	var pz := float(refs.press_z)
	if float(refs.stagger_t) > 0.0:
		refs.stagger_t = maxf(0.0, float(refs.stagger_t) - dt)
		var hull: Node3D = refs.get("hull")
		if is_instance_valid(hull):
			hull.rotation.z = sin(float(refs.time) * 18.0) * 0.03 * float(refs.stagger_t)
		if float(refs.stagger_t) <= 0.0:
			_set_weak_point(refs, false)
			if is_instance_valid(hull):
				hull.rotation.z = 0.0
		return

	if float(refs.tele_t) >= 0.0:
		refs.tele_t = float(refs.tele_t) - dt
		var u := 1.0 - clampf(float(refs.tele_t) / TELEGRAPH, 0.0, 1.0)
		_set_rams(refs, u, int(refs.tele_side))
		_raise_teeth(refs, int(refs.tele_side), float(refs.tele_z), u)
		if float(refs.tele_t) <= 0.0:
			refs.tele_t = -1.0
			_punch_impact(game, st, refs)
		return

	# Walk toward Caelen's z (clamped), so a punch can be lured onto a stanchion.
	var target := clampf(p.z, PRESS_Z_MIN, PRESS_Z_MAX) if _player_inside(game) else pz
	var step_len := clampf(target - pz, -PRESS_SPEED * dt, PRESS_SPEED * dt)
	if absf(step_len) > 0.0005:
		refs.walk_phase = float(refs.walk_phase) + absf(step_len) * 1.6
	pz += step_len
	refs.press_z = pz
	_place_press(refs, pz, 1.0)
	_set_rams(refs, 0.0, 0)

	refs.punch_cd = float(refs.punch_cd) - dt
	if float(refs.punch_cd) <= 0.0 and _player_inside(game) and p.z < -36.0:
		var side := 0
		if absf(p.x) >= NAVE_HALF:
			side = 1 if p.x > 0.0 else -1
		refs.tele_side = side
		refs.tele_z = pz if side != 0 else pz + PRESS_HALF.z + 2.6
		refs.tele_t = TELEGRAPH
		refs.punch_cd = 3.6 - 0.45 * float(_broken_count(st))
		_set_telegraph(refs, true)
		game._sound_at("chain_strain", Vector3(float(side) * 10.0, 3.0, pz), 0.85)


static func _punch_impact(game, st: Dictionary, refs: Dictionary) -> void:
	var side := int(refs.tele_side)
	var lz := float(refs.tele_z)
	_set_telegraph(refs, false)
	_set_rams(refs, 1.0, side)
	var center := Vector3(float(side) * (NAVE_HALF + LANE_OUTER) * 0.5, 0.2, lz)
	game._sound_at("maul", center, 0.55)
	game._sound_at("bell_crack", center, 0.8)
	game.camera_shake = maxf(float(game.camera_shake), 0.32)
	if game.has_method("_shockwave"):
		game._shockwave(center, HELL, 4.5)
	var p: Vector3 = game.player.global_position
	if _in_lane(p, side, lz) and p.y < 2.6:
		game._hurt(PUNCH_DAMAGE, center + Vector3.UP, HELL)
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v):
			continue
		var e := e_v as CharacterBody3D
		if _in_lane(e.global_position, side, lz) and e.global_position.y < 2.6:
			game._damage_enemy(e, PUNCH_ENEMY_DAMAGE, true)
	for i in 3:
		if _chain_broken(st, i):
			continue
		var g: Vector3 = CHAIN_GUIDES[i]
		if _in_lane(g, side, lz):
			_break_chain(game, st, refs, i, "punch")


static func _check_chain_breaks(game, st: Dictionary, refs: Dictionary) -> void:
	# Weapons, bolts, casks and the fork break exposed stanchions through game.breakables.
	for i in 3:
		if _chain_broken(st, i) and not bool(refs.chain_seen[i]):
			_break_chain(game, st, refs, i, "weapon")


static func _break_chain(game, st: Dictionary, refs: Dictionary, i: int, how: String) -> void:
	if bool(refs.chain_seen[i]):
		return
	refs.chain_seen[i] = true
	var broken: Array = st.broken
	if not broken.has(CHAIN_IDS[i]):
		broken.append(CHAIN_IDS[i])
	var post: Variant = refs.guides[i]
	if is_instance_valid(post):
		game.breakables.erase(post)
		(post as RigidBody3D).collision_layer = 0
		(post as Node).queue_free()
	var gp: Vector3 = CHAIN_GUIDES[i]
	_apply_chain_broken_visual(refs, i)
	game._sound_at("chain_snap", gp + Vector3.UP * 2.0, 0.8)
	game._sound_at("iron_release", gp, 0.9)
	game.camera_shake = maxf(float(game.camera_shake), 0.24)
	if game.has_method("_debris_piece"):
		for k in 6:
			game._debris_piece(gp + Vector3(0.0, 1.0 + float(k) * 0.4, 0.0), Vector3(0.3, 0.2, 0.5), game.mats.iron, Vector3(float(k - 3), 4.0, float(3 - k)))
	# Shortcut, refills, a slug, and a visible reinforcement.
	refs.ramp_t[i] = 0.0
	_spill(game, i)
	refs.slug_queue.append(["press_slug_spill_%d" % i, _spill_slug_pos(i)])
	_flush_slugs(game, st, refs)
	_spawn_waves(game, st)
	var n := _broken_count(st)
	var how_text := {"seal": "STAMPED THROUGH", "punch": "TORN BY ITS OWN FIST", "bell": "THE FREED BELL FALLS", "throat": "FEED THROAT RIPPED", "weapon": "GUIDE SHATTERED"}
	_banner(game, "%s CHAIN BROKEN  •  %s  •  %d/3" % [CHAIN_NAMES[i], str(how_text.get(how, "BROKEN")), n], BRASS)
	_chain_line(game, n)
	if n >= 3:
		st["press_fallen"] = true
		refs.collapse_t = 0.0
		refs.tele_t = -1.0
		_set_telegraph(refs, false)
		_set_weak_point(refs, true)
		game._sound_at("timber_groan", Vector3(0.0, 4.0, float(refs.press_z)), 0.6)
		_banner(game, "THE PRESS KNEELS  •  DOCK THE LAST WORD", VOID_WHITE)
		game._story_event("register_press_kneels", "THE PRESS KNEELS",
			"With its last chain gone the press knelt in the nave like a man at a rail. Its platen opened where the head of my seal fits. One more stroke. The press will supply the power.")
	game._on_checkpoint_reached("press_chain_%d" % n, "The Walking Press")


static func _step_collapse(refs: Dictionary, dt: float) -> void:
	if float(refs.collapse_t) < 0.0 or float(refs.collapse_t) >= 1.0:
		return
	refs.collapse_t = minf(1.0, float(refs.collapse_t) + dt / 2.2)
	var u := _smooth(float(refs.collapse_t))
	var z := lerpf(float(refs.press_z), PRESS_REST_Z, u)
	_place_press(refs, z, 1.0 - u * 0.35)
	if float(refs.collapse_t) >= 1.0:
		refs.press_z = PRESS_REST_Z
		var dl: Variant = refs.get("dock_light")
		if is_instance_valid(dl):
			(dl as OmniLight3D).light_energy = 3.0


static func _start_stroke(game, st: Dictionary, refs: Dictionary) -> void:
	st["press_docked"] = true
	refs.stroke_t = 0.0
	game._sound_at("lever", DOCK_POS + Vector3.UP, 0.7)
	game._sound_at("gear_grind", DOCK_POS + Vector3.UP * 4.0, 0.5)
	_banner(game, "THE LAST WORD DOCKED", BRASS)


static func _step_stroke(game, st: Dictionary, refs: Dictionary, dt: float) -> void:
	if float(refs.stroke_t) < 0.0:
		if bool(st.get("press_docked", false)) and float(refs.collapse_t) >= 1.0:
			refs.stroke_t = 0.0
		return
	var before := float(refs.stroke_t)
	refs.stroke_t = before + dt
	var t := float(refs.stroke_t)
	var hull: Node3D = refs.get("hull")
	if is_instance_valid(hull) and t < STROKE_IMPACT:
		hull.position.y = lerpf(hull.position.y, 2.2, minf(1.0, dt * 2.0))
	if before < STROKE_IMPACT and t >= STROKE_IMPACT:
		_finish(game, st, refs)


static func _finish(game, st: Dictionary, refs: Dictionary) -> void:
	st["press_done"] = true
	st["press_docked"] = true
	game.camera_shake = maxf(float(game.camera_shake), 0.45)
	game._sound_at("maul", DOCK_POS + Vector3.UP * 2.0, 0.4)
	game._sound_at("bell", DOCK_POS + Vector3.UP * 6.0, 0.45)
	if game.has_method("_shockwave"):
		game._shockwave(DOCK_POS + Vector3.UP * 0.2, VOID_WHITE, 9.0)
	for e_v: Variant in game.enemies.duplicate():
		if is_instance_valid(e_v) and str((e_v as Node).get_meta("id", "")).begins_with("press_"):
			game._damage_enemy(e_v, 99999, false)
	_apply_done_visual(game, refs, game.mats, st)
	_banner(game, "VOID", VOID_WHITE)

	var choice := _voice(game)
	var hesk := Hesk.result(game)
	var body := ""
	if choice == "caelen":
		_say(game, "ILSE", "Ansel Brask.", 2.0, ILSE_COL)
		_say(game, "— THE PRESS —", "PRESENT.", 1.8, VOID_WHITE)
		_say(game, "ILSE", "...all of them. I'm reading all of them. Keep stamping, Caelen.", 4.2, ILSE_COL)
		body = "Ilse read the roll, one gallery at a time, and I stamped PRESENT beside every name with the press's own platen. I couldn't say any of them. I didn't need to. Then the last stroke came down on the Crown's warrant and the word on it was VOID."
	elif choice == "ilse":
		_say(game, "CAELEN", "Ansel Brask.", 2.0, BRASS)
		_say(game, "THE GARDEN — ILSE'S VOICE", "...here...", 2.0, ILSE_COL)
		_say(game, "THE GARDEN — ILSE'S VOICE", "...here. here. here. i've got roots in every press now. they won't print another one...", 4.6, ILSE_COL)
		body = "I read the names and the garden answered in Ilse's voice. Her roots came up through the type beds and split the presses one by one. The last stroke came down on the Crown's warrant and the word on it was VOID."
	else:
		_say(game, "CAELEN", "Present. All of them. Present.", 3.4, BRASS)
		body = "I read the roll until my voice went. The last stroke came down on the Crown's warrant and the word on it was VOID."
	if hesk == Hesk.PUBLIC:
		_say(game, "— WHISPER —", "...pip hesk. present...", 3.0, WHISPER)
		body += " Pip Hesk is on it, in the narrow cut I used to use for the King. Present."
	elif hesk == Hesk.PRIVATE:
		_say(game, "— WHISPER —", "...present...", 2.6, WHISPER)
		body += " One line has no name on it. Somebody answered it anyway, very quietly. I left it blank."
	body += " Three thousand and eleven entries from the Kiln and every one Seraphina answered for. Tonight nobody has to answer for anyone else."
	game._story_event("register_press_void", "VOID", body, "THE WARRANT IS VOID  •  THE GARDEN LIFT IS OPEN")


static func _apply_done_visual(game, refs: Dictionary, m: Dictionary, st: Dictionary) -> void:
	var w: Variant = refs.get("warrant")
	if is_instance_valid(w):
		(w as Label3D).text = "WARRANT  ·  VOID"
		(w as Label3D).modulate = VOID_WHITE
	var hull: Node3D = refs.get("hull")
	if is_instance_valid(hull):
		hull.position.y = -1.6
		hull.rotation.x = 0.12
	_set_weak_point(refs, false)
	_set_telegraph(refs, false)
	# The wreck: a low hull you walk back over; nothing near the lift.
	var shape: Variant = refs.get("press_shape")
	if is_instance_valid(shape):
		var cs := shape as CollisionShape3D
		cs.shape = (cs.shape as BoxShape3D).duplicate()
		(cs.shape as BoxShape3D).size = Vector3(PRESS_HALF.x * 2.0, 0.5, PRESS_HALF.z * 2.0)
		cs.position.y = 0.25
	if _voice(game) == "ilse" and is_instance_valid(hull):
		for i in 6:
			var a := float(i) * TAU / 6.0
			var r := L.cylinder(hull, "ilse_root", Vector3(cos(a) * 4.0, 5.0, sin(a) * 3.0), 0.22, 6.0, m.timber, false, 6)
			r.rotation = Vector3(sin(a) * 0.8, a, cos(a) * 0.8)
	var dl: Variant = refs.get("dock_light")
	if is_instance_valid(dl):
		(dl as OmniLight3D).light_color = VOID_WHITE
		(dl as OmniLight3D).light_energy = 2.4
	for c_v: Variant in refs.chains:
		if is_instance_valid(c_v):
			(c_v as Node3D).visible = false


# =============================================================================
# Story
# =============================================================================

static func _read_roll(game, st: Dictionary) -> void:
	game._sound_at("key_turn", LECTERN_POS + Vector3.UP, 1.0)
	var lead := "The roll of the missing. 3,011 entries carried up from the Kiln, every one answered PRESENT in the same small slanted hand. Seraphina's. She has answered for them every night since the Tithe so the press would have nothing to print. Tonight the press learned her handwriting, and every line she wrote has stood up as a collector."
	var hesk := Hesk.result(game)
	if hesk == Hesk.PUBLIC:
		lead += " Near the bottom: Pip Hesk, in brass-cut letters that aren't Seraphina's. Mine."
	elif hesk == Hesk.PRIVATE:
		lead += " Near the bottom, one line is blank. She answered it anyway."
	game._story_event("register_press_roll", "THE ROLL OF THE MISSING", lead, "SERAPHINA'S HAND ON EVERY LINE")
	game._message("THE ROLL OF THE MISSING\n3,011 entries. Every one answered in Seraphina's hand.", 4.5)


static func _read_warrant(game, st: Dictionary) -> void:
	game._sound_at("bell", DOCK_POS + Vector3.UP * 3.0, 0.9)
	game._message("BY WARRANT OF THE CROWN — VOID\nThe pen above the garden has stopped.", 4.0)


static func _chain_line(game, n: int) -> void:
	var choice := _voice(game)
	if choice == "caelen":
		var lines := ["That's one. Its whole left side sagged.", "Two! It's limping. One more!", "It's down. Caelen, it's on its knees."]
		_say(game, "ILSE", lines[clampi(n - 1, 0, 2)], 3.2, ILSE_COL)
	elif choice == "ilse":
		var lines := ["...one. i felt that in my roots...", "...two. it's bleeding ink...", "...it's kneeling. finish it, love..."]
		_say(game, "THE GARDEN — ILSE'S VOICE", lines[clampi(n - 1, 0, 2)], 3.2, ILSE_COL)


static func _voice(game) -> String:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get("ch5_orchard") is Dictionary:
		return str(((states as Dictionary)["ch5_orchard"] as Dictionary).get("heart_choice", ""))
	return ""


static func _say(game, speaker: String, line: String, seconds: float, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


# =============================================================================
# Waves, supplies, slugs
# =============================================================================

## Live waves are re-created on every build (dead IDs are skipped by game._enemy);
## during play only the newly earned wave is added.
static func _spawn_waves(game, st: Dictionary, rebuild := false) -> void:
	var n := _broken_count(st)
	var wave := -1 if rebuild else int(st.get("press_wave", -1))
	var target := mini(n, 2)
	if wave < 0:
		# Six rushers, two ranged on the galleries, one armoured anchor.
		game._enemy(Vector3(-10.0, 0.0, -42.0), false, "press_w0_shr_1", false, "shrieker")
		game._enemy(Vector3(10.0, 0.0, -42.0), false, "press_w0_shr_2", false, "shrieker")
		game._enemy(Vector3(-14.0, 0.0, -47.0), false, "press_w0_shr_3", false, "shrieker")
		game._enemy(Vector3(14.0, 0.0, -47.0), false, "press_w0_shr_4", false, "shrieker")
		game._enemy(Vector3(-11.0, 0.0, -60.0), false, "press_w0_stk_1", false, "stalker")
		game._enemy(Vector3(11.0, 0.0, -64.0), false, "press_w0_stk_2", false, "stalker")
		game._enemy(Vector3(-21.8, BALCONY_Y, -54.0), false, "press_w0_aco_1", false, "acolyte")
		game._enemy(Vector3(21.8, BALCONY_Y, -60.0), false, "press_w0_aco_2", false, "acolyte")
		game._enemy(Vector3(0.0, 0.0, -45.0), true, "press_w0_exe_1", false, "executioner")
		wave = 0
	# Reinforcements drop from the visible chutes (wave 1 west, wave 2 east).
	if target >= 1 and wave < 1:
		for k in 3:
			game._enemy(Vector3(-21.5, BALCONY_Y, -46.0 + float(k) * 1.4), false, "press_w1_shr_%d" % k, false, "shrieker")
		game._enemy(Vector3(-17.0, 0.0, -45.0), false, "press_w1_stk_1", false, "stalker")
		wave = 1
	if target >= 2 and wave < 2:
		game._enemy(Vector3(21.5, BALCONY_Y, -56.0), false, "press_w2_aco_1", false, "acolyte")
		game._enemy(Vector3(17.0, 0.0, -55.0), false, "press_w2_stk_1", false, "stalker")
		game._enemy(Vector3(17.0, 0.0, -58.0), false, "press_w2_stk_2", false, "stalker")
		game._enemy(Vector3(15.0, 0.0, -52.0), true, "press_w2_exe_1", false, "executioner")
		wave = 2
	st["press_wave"] = wave


static func _spill(game, i: int) -> void:
	var gp: Vector3 = CHAIN_GUIDES[i]
	var bin := gp + Vector3(signf(gp.x) * 3.2, 0.0, 0.0)
	game._pickup(bin + Vector3(-0.6, 1.1, 0.0), "mana", "press_bin_%d_mana" % i)
	game._pickup(bin + Vector3(0.6, 1.1, 0.0), "green", "press_bin_%d_green" % i)
	game._pickup(bin + Vector3(0.0, 1.1, 0.9), "flask", "press_bin_%d_flask" % i)


static func _spill_slug_pos(i: int) -> Vector3:
	var gp: Vector3 = CHAIN_GUIDES[i]
	return gp + Vector3(signf(gp.x) * 3.2, 0.0, -1.5)


static func _slug_ids(st: Dictionary) -> Array:
	var v: Variant = st.get("word_slugs", [])
	return v if v is Array else []


## Standalone fallback only (The Last Word not mounted): same keys as
## register_word.gd — st.charges (cap 3) and st.word_slugs.
static func _grant_slug(game, st: Dictionary, id: String) -> bool:
	var charges := int(st.get("charges", 0))
	if charges >= SEAL_MAX:
		return false
	st["charges"] = charges + 1
	var ids := _slug_ids(st)
	if not ids.has(id):
		ids.append(id)
	st["word_slugs"] = ids
	return true


static func _expose_guides(game, refs: Dictionary, st: Dictionary) -> void:
	for i in 3:
		var post: Variant = refs.guides[i]
		if _chain_broken(st, i) or not is_instance_valid(post):
			continue
		if not game.breakables.has(post):
			game.breakables.append(post)
			post.get_node("feed_glow").show()


static func _drop_bridge(game, st: Dictionary, refs: Dictionary) -> void:
	st["press_bridge"] = true
	refs.bridge_t = 0.0
	var b: Node3D = refs.get("bridge")
	if is_instance_valid(b):
		b.visible = true
	var s: Variant = refs.get("platen_sign")
	if is_instance_valid(s):
		(s as Label3D).text = "CROSSING SET"
	game._sound_at("maul", Vector3(0.0, BALCONY_Y, BRIDGE_Z), 0.7)
	_banner(game, "CROSSING STAMPED INTO PLACE", BRASS)


# =============================================================================
# Helpers
# =============================================================================

static func _place_press(refs: Dictionary, z: float, stand: float) -> void:
	var body: AnimatableBody3D = refs.get("press")
	if not is_instance_valid(body):
		return
	body.position = Vector3(0.0, 0.0, z)
	var hull: Node3D = refs.get("hull")
	if is_instance_valid(hull):
		hull.position.y = lerpf(-3.2, 0.0, stand) + sin(float(refs.walk_phase) * 2.0) * 0.12 * stand
		hull.rotation.x = lerpf(0.22, 0.0, stand)
	var phase := float(refs.walk_phase)
	for i in refs.legs.size():
		var leg: Variant = refs.legs[i]
		if is_instance_valid(leg):
			var lift := maxf(0.0, sin(phase * 2.0 + float(i) * PI * 0.5)) * 0.5 * stand
			(leg as Node3D).position.y = lift - hull.position.y if is_instance_valid(hull) else lift


static func _set_rams(refs: Dictionary, u: float, side: int) -> void:
	for r_v: Variant in refs.rams:
		if not is_instance_valid(r_v):
			continue
		var ram := r_v as Node3D
		var s := float(ram.get_meta("side"))
		if side != 0 and int(s) == side:
			if u < 1.0:
				ram.position = Vector3(s * lerpf(0.0, 6.0, _smooth(u)), lerpf(6.0, 8.6, _smooth(u)), 0.0)
			else:
				ram.position = Vector3(s * 6.0, 1.25, 0.0)
		else:
			ram.position = ram.position.lerp(Vector3(0.0, 6.0, 0.0), 0.2)


static func _set_telegraph(refs: Dictionary, on: bool) -> void:
	var markers: Array = refs.get("tele_markers", [])
	for i in markers.size():
		var mk: Variant = markers[i]
		if not is_instance_valid(mk):
			continue
		var node := mk as Node3D
		var side := int(refs.tele_side)
		var want := on and ((i == 0 and side == -1) or (i == 1 and side == 1) or (i == 2 and side == 0))
		node.visible = want
		if want:
			if side == 0:
				node.position = Vector3(0.0, 0.05, float(refs.tele_z))
			else:
				node.position = Vector3(float(side) * (NAVE_HALF + LANE_OUTER) * 0.5, 0.05, float(refs.tele_z))
	if not on:
		_raise_teeth(refs, 99, 0.0, 0.0)


static func _raise_teeth(refs: Dictionary, side: int, z: float, u: float) -> void:
	for t_v: Variant in refs.teeth:
		if not is_instance_valid(t_v):
			continue
		var tooth := t_v as Node3D
		var s := int(float(tooth.get_meta("side")))
		var slot := int(tooth.get_meta("slot"))
		if s == side or (side == 0 and u > 0.0):
			tooth.position = Vector3(float(s) * (NAVE_HALF + 0.6), lerpf(-0.4, 0.4, u), z - LANE_HALF_Z + float(slot) * LANE_HALF_Z * 0.4)
		else:
			tooth.position.y = -0.4


static func _set_weak_point(refs: Dictionary, on: bool) -> void:
	var t: Variant = refs.get("throat")
	if is_instance_valid(t):
		(t as Node3D).visible = on


static func _apply_chain_broken_visual(refs: Dictionary, i: int) -> void:
	var c: Variant = refs.chains[i]
	if is_instance_valid(c):
		(c as Node3D).visible = false


static func _update_chain_visuals(refs: Dictionary) -> void:
	for i in 3:
		var c: Variant = refs.chains[i]
		if not is_instance_valid(c) or not (c as Node3D).visible:
			continue
		var a: Vector3 = (CHAIN_GUIDES[i] as Vector3) + Vector3.UP * 3.3
		var b := _press_anchor(refs, i)
		_orient(c as Node3D, a, b)


static func _press_anchor(refs: Dictionary, i: int) -> Vector3:
	var side := signf((CHAIN_GUIDES[i] as Vector3).x)
	var y := 8.4
	var hull: Node3D = refs.get("hull")
	if is_instance_valid(hull):
		y += hull.position.y
	return Vector3(side * 4.6, y, float(refs.press_z) + (-2.0 if i == 2 else 1.5))


static func _orient(node: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.05:
		return
	var up := d / length
	var right := up.cross(Vector3.UP if absf(up.y) < 0.99 else Vector3.RIGHT).normalized()
	var fwd := right.cross(up).normalized()
	node.transform = Transform3D(Basis(right, up * length, fwd), (a + b) * 0.5)


static func _in_lane(p: Vector3, side: int, z: float) -> bool:
	if side == 0:
		return absf(p.x) < NAVE_HALF and absf(p.z - z) < 2.5
	var sx := p.x * float(side)
	return sx >= NAVE_HALF and sx <= LANE_OUTER and absf(p.z - z) <= LANE_HALF_Z


static func _segment_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _chain_broken(st: Dictionary, i: int) -> bool:
	var b: Variant = st.get("broken", [])
	return b is Array and (b as Array).has(CHAIN_IDS[i])


static func _broken_count(st: Dictionary) -> int:
	var n := 0
	for i in 3:
		if _chain_broken(st, i):
			n += 1
	return n


static func _set_shortcut(refs: Dictionary, i: int, open: bool) -> void:
	refs.ramp_t[i] = 1.0 if open else -1.0


static func _player_inside(game) -> bool:
	if not is_instance_valid(game.player):
		return false
	var p: Vector3 = game.player.global_position
	return p.x >= X_MIN and p.x <= X_MAX and p.z >= Z_MIN and p.z <= Z_MAX


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _smooth(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _sign(parent: Node3D, pos: Vector3, yaw: float, value: String, tint: Color, m: Dictionary) -> Label3D:
	var board := L.box(parent, "enamel_plate", pos, Vector3(maxf(3.1, value.length() * 0.105), 0.52, 0.09), m.iron, false)
	board.rotation.y = yaw
	board.add_to_group(&"hung_plates")
	var text := Label3D.new()
	text.text = value
	text.font_size = 36
	text.pixel_size = 0.0048
	text.position.z = 0.055
	text.modulate = tint
	text.outline_size = 7
	text.outline_modulate = Color("110d14")
	text.shaded = false
	board.add_child(text)
	return text


static func _rail(root: Node3D, a: Vector3, b: Vector3, m: Dictionary) -> void:
	var span := b - a
	var length := span.length()
	if length < 0.05:
		return
	var rail := L.box(root, "gallery_handrail", (a + b) * 0.5 + Vector3.UP * 0.98, Vector3(0.11, 0.13, length), m.brass)
	rail.rotation.y = atan2(span.x, span.z)
	var posts := maxi(1, ceili(length / 2.4))
	for i in range(posts + 1):
		L.box(root, "gallery_baluster", a.lerp(b, float(i) / float(posts)) + Vector3.UP * 0.49, Vector3(0.1, 0.98, 0.1), m.iron, false)


static func _build_gear(parent: Node3D, center: Vector3, radius: float, m: Dictionary) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = "press_gear"
	wheel.position = center
	parent.add_child(wheel)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.outer_radius = radius
	torus.inner_radius = radius * 0.78
	rim.mesh = torus
	rim.material_override = m.copper
	rim.rotation.x = PI * 0.5
	wheel.add_child(rim)
	for i in 4:
		L.box(wheel, "gear_spoke", Vector3.ZERO, Vector3(radius * 1.82, 0.14, 0.16), m.iron, false).rotation.z = float(i) * PI / 4.0
	for i in 10:
		var a := float(i) * TAU / 10.0
		var cog := L.box(wheel, "gear_cog", Vector3(cos(a) * (radius + 0.1), sin(a) * (radius + 0.1), 0.0), Vector3(0.26, 0.18, 0.22), m.brass, false)
		cog.rotation.z = a
	return wheel


static func _banner(game, text: String, color: Color) -> void:
	var narrative: Variant = game.get("narrative")
	if narrative is Object and is_instance_valid(narrative) and (narrative as Object).has_method("show_style_banner"):
		(narrative as Object).call("show_style_banner", text, color)
