extends RefCounted

## Chapter IV optional dynamic porter: Noll, waiting at the west loading edge of
## the Bonded Stores' Tide Cellar. Once a crossing method is engaged
## (bonded_stage >= 1) he offers the first crossing:
##
##   help — give Noll the first turn. It costs a tide: he rides the next surge
##          across, then works the far winch on the following surge
##          (st.porter_choice == "help", st.porter_ready == true). While ready
##          the player can signal him to ring the far winch remotely.
##   self — the player crosses first instead; the crossing itself records
##          st.porter_choice == "self".
##
## Noll is a purely visual figure (no collision) and never seals or blocks the
## existing weight / frost / force routes. State lives on the flat ch4 state as
## st.porter_choice ("", "help", "self") and st.porter_ready (bool), both read
## with safe defaults so old saves hydrate silently. Wired internally through
## hollow_stores.gd; Neon owns everything outside the quay.

const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Skyline = preload("res://scripts/chapters/hollow_skyline.gd")

const META := "hollow_porter"

# West loading edge: on the West Quay floor, clear of the raft ramp and gangway.
const NOLL_POS := Vector3(-44.5, 0.0, 29.0)
# A pace clear of the East Bell Winch drum, where Noll stands ready to help.
const WINCH_ANCHOR := Vector3(-28.8, 0.0, 33.4)
# The west-side signal bell Noll leaves behind; ring it to have him work the winch.
const SIGNAL_POS := Vector3(-45.2, 0.0, 31.6)

const X_MIN := -60.0
const X_MAX := -20.0
const Z_MIN := 20.0
const Z_MAX := 38.0

const AMBER := Color("ffbd6a")
const TEAL := Color("6fe6dc")

# The bell tide rise lasts PERIOD(23) - 17 = 6 seconds; Noll rides it across.
const RISE_SECONDS := 6.0
const REACH := 2.6


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	var mats: Dictionary = game.get("mats") if game != null and game.get("mats") is Dictionary else {}
	var rt := {
		"noll": null,
		"signal": null,
		"phase": "absent",
		"cross_t": 0.0,
		"last_phase": "calm",
		"surges": 0,
	}
	rt.noll = _build_noll(game, root, mats)
	rt.signal = _build_signal(root, mats)
	# The freight sling follows the gangway line when the iron bridge is stowed.
	rt.sling = L.box(root, "noll_sling", Vector3.ZERO, Vector3(1.1, .12, 1.0), mats.timber, false)
	for side in [-1, 1]:
		L.cylinder(rt.sling, "hoist", Vector3(0, 1.05, side * .44), .025, 2.1, mats.brass, false, 6)
	L.box(rt.sling, "yoke", Vector3(0, 2.1, 0), Vector3(.09, .08, .96), mats.iron, false)
	root.set_meta(META, rt)
	rt.phase = _phase_from_state(st)
	rt.last_phase = "rise" if st.get("tide_time", 0.0) >= 17.0 else "calm"
	if rt.phase == "crossing" and st.get("porter_boarded", false):
		rt.surges = 1
		rt.cross_t = _progress(st)
	_sync(st, rt)


static func _progress(st: Dictionary) -> float:
	var t := float(st.get("tide_time", 0.0))
	return (t - 17.0) / RISE_SECONDS if t >= 17.0 else 1.0 + minf(t / 10.0, 1.0)


# Cross at the south opening, then use the balcony and its north stair.
const ROUTE := [
	NOLL_POS, Vector3(-44.5, 0, 33.4), Vector3(-43.5, 0, 33.4),
	Vector3(-31.8, 2.8, 33.4), Vector3(-30.4, 2.8, 33.4),
	Vector3(-30.4, 2.8, 24.2), Vector3(-29.1, 2.8, 24.2),
	Vector3(-24.2, 0, 24.2), Vector3(-24.2, 0, 31.7), Vector3(-28.8, 0, 31.7), WINCH_ANCHOR
]
const TIMES := [0.0, .23, .29, .93, 1.0, 1.30, 1.35, 1.55, 1.79, 1.94, 2.0]


static func _walk(noll: Node3D, t: float) -> Vector3:
	for i in range(1, ROUTE.size()):
		if t <= TIMES[i]:
			var start: Vector3 = ROUTE[i - 1]
			var end: Vector3 = ROUTE[i]
			noll.rotation.y = atan2(start.x - end.x, start.z - end.z)
			return start.lerp(end, inverse_lerp(TIMES[i - 1], TIMES[i], t))
	return WINCH_ANCHOR


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	if game == null or delta <= 0.0:
		return
	var root: Node3D = game.get("level_root")
	if not is_instance_valid(root) or not root.has_meta(META):
		return
	var rt: Dictionary = root.get_meta(META)
	var p_key := phase.strip_edges().to_lower()
	if not ["calm", "warning", "rise"].has(p_key):
		p_key = "calm"

	# "self" is recorded by the crossing itself: reaching the far room while
	# still undecided and a method is engaged.
	if _choice(st) == "" and _stage(st) == 1:
		var player := _player(game)
		if is_instance_valid(player):
			var p: Vector3 = player.global_position
			if p.x > -31.0 and p.x < X_MAX and p.z > Z_MIN and p.z < Z_MAX:
				st["porter_choice"] = "self"
				rt.phase = "gone"
				_msg(game, "YOU CROSSED FIRST  •  NOLL STAYS ON THE WEST QUAY", 3.2)

	var was_rise := str(rt.last_phase) == "rise"
	var is_rise := p_key == "rise"
	rt.last_phase = p_key

	if str(rt.phase) == "crossing":
		if is_rise and not was_rise:
			st.porter_boarded = true
			rt.surges = int(rt.surges) + 1
			# First surge: he boards. Second ("following") surge: he is helping.
			if int(rt.surges) >= 2:
				rt.cross_t = 1.0
				st["porter_ready"] = true
				rt.phase = "at_winch"
				_sound(game, "bell", WINCH_ANCHOR, 0.9)
				_msg(game, "NOLL REACHES THE FAR WINCH  •  HE WILL WORK IT ON YOUR SIGNAL", 4.0)
		if int(rt.surges) == 1:
			rt.cross_t = _progress(st)

	# Always refresh visibility/pose from persisted state (also re-syncs after
	# stage 0->1, stage 1->2 and reloads).
	_sync(st, rt)
	var noll: Variant = rt.get("noll")
	if noll is Node3D and is_instance_valid(noll):
		Footfalls.walk(game, rt, "noll", (noll as Node3D).global_position, delta if (noll as Node3D).visible else 0.0)


static func interact(game, use := false) -> String:
	if game == null:
		return ""
	var root: Node3D = game.get("level_root")
	if not is_instance_valid(root) or not root.has_meta(META):
		return ""
	var player := _player(game)
	if not is_instance_valid(player):
		return ""
	var p: Vector3 = player.global_position
	if p.x < X_MIN - 0.5 or p.x > X_MAX + 0.5 or p.z < Z_MIN - 0.5 or p.z > Z_MAX + 0.5:
		return ""
	var st := _state_of(game)
	var choice := _choice(st)
	var stage := _stage(st)

	if choice == "":
		if stage == 1 and _near(p, NOLL_POS, REACH):
			if use:
				_choose_help(game, st)
			return "[ E ] GIVE NOLL THE FIRST CROSSING"
		return ""

	if choice == "help":
		if not _porter_ready(st):
			return ""
		if stage < 2 and _near(p, SIGNAL_POS, REACH):
			if use:
				_ring_winch(game, st)
			return "[ E ] SIGNAL NOLL  •  RING THE FAR WINCH"
		return ""

	return ""


# =============================================================================
# Actions
# =============================================================================

static func _choose_help(game, st: Dictionary) -> void:
	if _choice(st) != "":
		return
	var root: Node3D = game.get("level_root")
	st["porter_choice"] = "help"
	st["porter_ready"] = false
	if is_instance_valid(root) and root.has_meta(META):
		var rt: Dictionary = root.get_meta(META)
		rt.phase = "crossing"
		rt.cross_t = 0.0
		rt.surges = 0
		st.porter_boarded = false
		rt.last_phase = "rise" if st.get("tide_time", 0.0) >= 17.0 else "calm"
	_sound(game, "lever", NOLL_POS, 0.7)
	if game.has_method("_story_event"):
		game._story_event(
			"porter_noll_help",
			"THE FIRST CROSSING",
			"Noll sets down the crate and walks to the loading edge. “You’ll want the dry road open,” he says. “Let me take the first turn. You lose a tide — but I’ll be at the far winch when the water lifts, and I’ll ring it on your word.”",
			"NOLL TAKES THE FIRST CROSSING  •  HE WILL WORK THE FAR WINCH"
		)
	if is_instance_valid(root) and root.has_meta(META):
		_sync(st, root.get_meta(META))


static func _ring_winch(game, st: Dictionary) -> void:
	_sound(game, "bell", SIGNAL_POS, 0.85)
	if game.has_method("_bonded_action") and bool(game._bonded_action("winch")):
		_sound(game, "bell", WINCH_ANCHOR, 0.95)
		_msg(game, "NOLL RINGS THE FAR WINCH  •  DRY PASSAGE OPEN", 4.0)
	else:
		_msg(game, "THE FAR WINCH IS ALREADY OPEN", 2.5)


# =============================================================================
# Build: visual-only figure (no collision) and signal bell
# =============================================================================

static func _build_noll(game, root: Node3D, mats: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "noll_porter"
	n.position = NOLL_POS
	n.rotation.y = -PI * 0.5
	root.add_child(n)
	var coat: Material = mats.get("dark")
	var cloth: Material = mats.get("timber")
	var iron: Material = mats.get("iron")
	var skin: Material = mats.get("clay")
	var boot: Material = mats.get("basalt")
	for sx in [-0.16, 0.16]:
		L.cylinder(n, "noll_leg", Vector3(sx, 0.42, 0.0), 0.09, 0.84, boot, false, 8)
	L.box(n, "noll_coat", Vector3(0.0, 1.18, 0.0), Vector3(0.6, 0.9, 0.32), cloth, false)
	for sx in [-0.38, 0.38]:
		L.box(n, "noll_arm", Vector3(sx, 1.14, 0.0), Vector3(0.14, 0.7, 0.15), coat, false)
	L.cylinder(n, "noll_head", Vector3(0.0, 1.78, 0.0), 0.14, 0.26, skin, false, 10)
	L.cylinder(n, "noll_cap", Vector3(0.0, 1.96, 0.0), 0.17, 0.1, boot, false, 10)
	L.cylinder(n, "noll_cap_brim", Vector3(0.0, 1.9, 0.0), 0.23, 0.04, boot, false, 10)
	# A bonded crate he has just set down, clear of the z 29 walking line.
	L.box(n, "noll_crate", Vector3(0.0, 0.05, 0.38), Vector3(0.5, 0.42, 0.42), cloth, false)
	L.box(n, "noll_crate_band", Vector3(0.0, 0.05, 0.38), Vector3(0.55, 0.08, 0.47), iron, false)
	preload("res://scripts/cast.gd").swap(n, "noll", 1.96, ["noll_crate"])
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 1.9, 0.0)
	light.light_color = AMBER
	light.light_energy = 1.6
	light.omni_range = 5.0
	n.add_child(light)
	n.visible = false
	return n


static func _build_signal(root: Node3D, mats: Dictionary) -> Node3D:
	var s := Node3D.new()
	s.name = "noll_signal_bell"
	s.position = SIGNAL_POS
	root.add_child(s)
	var iron: Material = mats.get("iron")
	var brass: Material = mats.get("brass")
	L.cylinder(s, "signal_post", Vector3(0.0, 0.55, 0.0), 0.06, 1.1, iron, false, 8)
	L.cone(s, "signal_bell", Vector3(0.0, 1.18, 0.0), 0.18, 0.1, 0.3, brass, 12)
	L.cylinder(s, "signal_clapper", Vector3(0.0, 1.0, 0.0), 0.04, 0.2, iron, false, 6)
	var plate := Skyline.sign(s, Vector3(0, .74, -.12), "SIGNAL NOLL")
	plate.pixel_size = .0033
	Signs.board(plate, PI, mats, {"mat": iron})
	s.visible = false
	return s


# =============================================================================
# State / helpers
# =============================================================================

static func _phase_from_state(st: Dictionary) -> String:
	if _choice(st) == "self":
		return "gone"
	if _choice(st) == "help":
		return "at_winch" if _porter_ready(st) else "crossing"
	return "offering" if _stage(st) == 1 else "absent"


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	if not rt is Dictionary or rt.is_empty():
		return
	var noll: Node3D = rt.get("noll")
	var signal_bell: Node3D = rt.get("signal")
	var choice := _choice(st)
	var stage := _stage(st)
	var ready := _porter_ready(st)
	var show_noll := false
	var show_signal := false
	var noll_pos := NOLL_POS
	if stage == 1 and choice == "":
		show_noll = true
	elif choice == "help":
		if ready:
			show_noll = true
			noll_pos = WINCH_ANCHOR
			show_signal = stage < 2
		else:
			show_noll = true
			noll_pos = _walk(noll, rt.cross_t)
	rt.sling.visible = show_noll and not ready and rt.cross_t >= .29 and rt.cross_t <= .93 and _world(st).get("bonded_method") != "force"
	if rt.sling.visible:
		rt.sling.position = noll_pos - Vector3.UP * .06
	# choice == "self" hides both.
	if is_instance_valid(noll):
		noll.visible = show_noll
		noll.global_position = noll_pos
	if is_instance_valid(signal_bell):
		signal_bell.visible = show_signal


static func _world(st: Dictionary) -> Dictionary:
	var w: Variant = st.get("story_world")
	return w if w is Dictionary else {}


static func _stage(st: Dictionary) -> int:
	return clampi(int(_world(st).get("bonded_stage", 0)), 0, 2)


static func _choice(st: Dictionary) -> String:
	var c: Variant = st.get("porter_choice", "")
	return c if c is String and c in ["help", "self"] else ""


static func _porter_ready(st: Dictionary) -> bool:
	return bool(st.get("porter_ready", false))


static func _state_of(game) -> Dictionary:
	if game != null and game.has_method("_state"):
		var s: Variant = game._state()
		if s is Dictionary:
			return s
	return {}


static func _player(game) -> Node3D:
	if game == null:
		return null
	var p: Variant = game.get("player")
	return p as Node3D if p is Node3D and is_instance_valid(p) else null


static func _near(p: Vector3, target: Vector3, reach: float) -> bool:
	return Vector2(p.x - target.x, p.z - target.z).length() < reach and absf(p.y - target.y) < 1.8


static func _sound(game, sname: String, pos: Vector3, pitch := 1.0) -> void:
	if game == null:
		return
	if game.has_method("_sound_at"):
		game._sound_at(sname, pos, pitch)
	elif game.has_method("_sound"):
		game._sound(sname, pitch)


static func _msg(game, text: String, seconds := 3.2) -> void:
	if game != null and game.has_method("_message"):
		game._message(text, seconds)
