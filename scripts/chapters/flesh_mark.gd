extends RefCounted

## CHAPTER XIV — THE FLESHWORKS: the turnable plate on the Mother Valve.
##
## Optional beat beside the Mother Valve's key-plate. The valve's south flank
## carries a brass plate stamped with Varrow's Key-and-Fork. It turns on a
## central pin. On its hidden face is the same small cutting error Caelen made
## on the trial ward in the House of Yesterday, drawn with the shared
## house_trial_cut.error_mark(). Setting his fingers on the overshoot (the end
## of the slipped third stroke) and holding carries the valve through one
## missed breath: for one full beat the Mother Valve stays open through the
## inhale that should have shut it.
##
## Evidence kept distinct by ch12_house:
##   keep  — the hidden face is the ward cut itself; the existing delivery
##           note stays the supporting evidence in core_valve's journal.
##   burn  — the hidden face carries a charcoal rubbing (mirrored, because a
##           rubbing reverses) and the matching escapement socket; the
##           existing socket paragraph in core_valve's journal stays.
##   none  — no note, no socket, no rubbing. The shape stands alone.
## ch12_house.trial_cut makes the hold shorter and the fingers steadier, and
## Caelen (or Ilse for him) recognises the slip in one short line. Without it
## nothing refers to a cut the player never made.
##
## The Tender says nothing new until the mark is touched (st.mark_found), and
## then gives one plain line that settles nothing about Varrow.
##
## The plate stands 3.0 m south of the Core's valve station, so neither prompt
## hides the other. The existing valve read, the choice and the lung are
## untouched.
##
## Persistent state (flat on ch14_flesh, read defensively):
##   mark_found — the plate has been turned and the mark touched.
##   mark_held  — fingers were held on the slip; the valve missed one breath.
## Runtime nodes live under root metadata META_KEY, never in st.

const L = preload("res://scripts/level_builder.gd")
const TrialCut = preload("res://scripts/chapters/house_trial_cut.gd")
const Core = preload("res://scripts/chapters/flesh_core.gd")

const CHAPTER := "ch14_flesh"
const META_KEY := &"flesh_mark"

# The plate sits on the valve's west face, south of the central key-plate and
# clear of the south handwheel above it.
const PLATE_BASE := Vector3(12.95, 0.90, -36.0)
const PLATE_W := 1.0
const PLATE_H := 0.8
const PLATE_T := 0.06
const PLATE_USE := Vector3(11.95, 0.0, -36.0)
const REACH := 1.25
const LEAVE := 2.6
const GLYPH_SIZE := 0.84
const GLYPH_DROP := -0.075
const TELL_Y := 0.29
const TURN_TIME := 0.55
const FINGER_PLANTED := 0.024
const FINGER_HOVER := 0.09

# The hand that made the slip finds it sooner and does not tremble.
const HOLD_BASE := 2.4
const HOLD_KNOWING := 1.2

const PROMPT_TURN := "[ E ] TURN THE PLATE"
const PROMPT_HOLD := "[ HOLD E ] SET YOUR FINGERS TO THE SLIP"
const PROMPT_HOLDING := "HOLDING THE SLIP  •  LET GO TO STOP"
const PROMPT_HELD := "THE SLIP  •  THE VALVE MISSED A BREATH"
const PROMPT_KNOWN := "THE SLIP  •  THE VALVE KNOWS YOUR HAND"

const TENDER_COL := Color("f0b8a8")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")

const TENDER_LINE := "He always kept his thumb over that corner when I oiled it."

const JOURNAL_TITLE := "THE HIDDEN FACE"


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {"mark_found": false, "mark_held": false}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	_defaults(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
	var holder := Node3D.new()
	holder.name = "FleshMark"
	root.add_child(holder)
	var flipped := bool(st.get("mark_found", false))
	var mirrored := _mirrored(game)
	var rt := {
		"holder": holder, "clock": 0.0,
		"turn": 1.0 if flipped else 0.0,
		"arm": false, "hold": 0.0, "said": [],
		"mirrored": mirrored,
		"mats": _make_mats(game),
	}
	rt.tip = TrialCut.overshoot_tip(mirrored, GLYPH_SIZE)
	root.set_meta(META_KEY, rt)
	_build_plate(holder, rt, game, mirrored)
	_sync(game, st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	if game == null or not is_instance_valid(game.player):
		return
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.clock = float(rt.clock) + dt
	if bool(rt.arm) and not bool(st.get("mark_held", false)):
		var p: Vector3 = game.player.global_position
		var holding: bool = game.hp > 0 and bool(game.unpick_held) \
			and _flat_dist(p, PLATE_USE) <= LEAVE
		if not holding:
			rt.arm = false
			rt.hold = 0.0
		else:
			rt.hold = minf(1.0, float(rt.hold) + dt / _hold_time(game))
			if float(rt.hold) >= 1.0:
				_commit_held(game, st, rt)
	if bool(st.get("mark_found", false)) and float(rt.turn) < 1.0:
		rt.turn = minf(1.0, float(rt.turn) + dt / TURN_TIME)
	_sync(game, st, rt)


static func interact(game, use := false) -> String:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return ""
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return ""
	if not _near(game.player.global_position):
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	# She has not spoken to him yet; the plate is only part of the valve.
	if not bool(st.get("core_tender", false)):
		return ""
	if bool(st.get("mark_held", false)):
		return PROMPT_KNOWN if _trial_cut(game) else PROMPT_HELD
	if not bool(st.get("mark_found", false)):
		if use:
			_commit_found(game, st, rt)
			return "TURNING THE PLATE"
		return PROMPT_TURN
	# This press only starts the hold. step() has to see it kept down.
	if bool(rt.arm):
		return PROMPT_HOLDING
	if use:
		rt.arm = true
		rt.hold = 0.0
		game._sound_at("step", PLATE_BASE + Vector3(-0.5, 0.2, 0.0), 1.45)
		return PROMPT_HOLDING
	return PROMPT_HOLD


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	var rt: Variant = game.level_root.get_meta(META_KEY)
	if rt is Dictionary and is_instance_valid((rt as Dictionary).get("holder")):
		return rt
	return {}


static func hold_time(game) -> float:
	return _hold_time(game)


static func mirrored_for(game) -> bool:
	return _mirrored(game)


# =============================================================================
# State and chapter XII facts
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	if not st.has("mark_found"):
		st["mark_found"] = false
	if not st.has("mark_held"):
		st["mark_held"] = false
	st["mark_found"] = bool(st["mark_found"])
	st["mark_held"] = bool(st["mark_held"])
	if bool(st["mark_held"]):
		st["mark_found"] = true


static func _ch12(game) -> Dictionary:
	var states: Variant = game.get("level_states") if game != null else null
	if states is Dictionary and (states as Dictionary).get("ch12_house") is Dictionary:
		return (states as Dictionary)["ch12_house"]
	return {}


static func _house(game) -> String:
	var h := str(_ch12(game).get("house_choice", ""))
	return h if h in ["keep", "burn"] else ""


static func _trial_cut(game) -> bool:
	return bool(_ch12(game).get("trial_cut", false))


static func _trial_read(game) -> bool:
	return bool(_ch12(game).get("trial_read", false))


## A rubbing reverses the cut, so the burned house leaves the mirrored shape.
static func _mirrored(game) -> bool:
	return _house(game) == "burn"


static func _hold_time(game) -> float:
	return HOLD_KNOWING if _trial_cut(game) else HOLD_BASE


static func _mute(game) -> bool:
	var states: Variant = game.get("level_states") if game != null else null
	if states is Dictionary and (states as Dictionary).get("ch5_orchard") is Dictionary:
		return str(((states as Dictionary)["ch5_orchard"] as Dictionary).get("heart_choice", "")) == "caelen"
	return false


static func _near(p: Vector3) -> bool:
	return _flat_dist(p, PLATE_USE) <= REACH and absf(p.y - PLATE_USE.y) < 2.2


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# =============================================================================
# Actions
# =============================================================================

static func _commit_found(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("mark_found", false)):
		return
	# Commit before the turn and the Tender's word.
	st["mark_found"] = true
	rt.turn = 0.0
	game._sound_at("key_turn", PLATE_BASE + Vector3(-0.35, 0.1, 0.0), 1.12)
	_say(game, rt, "THE TENDER", TENDER_LINE, 4.4, TENDER_COL)
	_sync(game, st, rt)


static func _commit_held(game, st: Dictionary, rt: Dictionary) -> void:
	rt.arm = false
	rt.hold = 0.0
	if bool(st.get("mark_held", false)):
		return
	if not bool(st.get("mark_found", false)):
		return
	# Commit once before sounds, text and the missed breath.
	st["mark_held"] = true
	game._sound_at("valve_breath", Core.VALVE_USE + Vector3(0.0, 1.6, 0.0), 0.72)
	game._sound_at("chime", PLATE_BASE + Vector3(-0.3, 0.4, 0.0), 0.72)
	_story_event(game, "flesh_mark_held", JOURNAL_TITLE, _journal_body(game), "THE HIDDEN FACE  •  JOURNAL")
	_caelen(game, rt, _held_line(game, false), _held_line(game, true), 4.2)
	if game.has_method("_on_checkpoint_reached"):
		game._on_checkpoint_reached("flesh_mark_held", "The Hidden Face")
	_sync(game, st, rt)


static func _held_line(game, for_him: bool) -> String:
	if _trial_cut(game):
		return "His slip, from the study bench. ...It knows his hand." if for_him \
			else "My slip, from the study bench. ...It knows my hand."
	return "The valve missed a breath. It let him hold it open." if for_him \
		else "The valve missed a breath. It let me hold it open."


static func _journal_body(game) -> String:
	var body := "I turned the plate on the Mother Valve. On its hidden face is a mark in three strokes: across the top, down the spine, along the bottom, with the last running past its corner and hooking back. I set my fingers on the slipped end and held. The valve should have shut on the inhale. It stayed open through the whole breath, then went on beating as before."
	if _trial_cut(game):
		body += " I know that slip. My hand made it on the study bench."
	elif _trial_read(game):
		body += " I saw its print burnt into the bench in the master's study, the last stroke running past its line."
	match _house(game):
		"keep":
			body += " The delivery note is still pinned behind the plate. Twenty to seven. ONE APPRENTICE, TO FOLLOW."
		"burn":
			body += " It isn't cut here. It's a charcoal rubbing, so it comes out turned over. The socket for the watch movement sits empty beside it."
	return body


# =============================================================================
# Voices and story
# =============================================================================

static func _say(game, rt: Dictionary, speaker: String, line: String, seconds: float, color: Color) -> void:
	if rt.has("said"):
		(rt.said as Array).append([speaker, line])
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


static func _caelen(game, rt: Dictionary, line: String, for_him: String, seconds := 4.2) -> void:
	if _mute(game):
		_say(game, rt, "ILSE", for_him, seconds, ILSE_COL)
	else:
		_say(game, rt, "CAELEN", line, seconds, CAELEN_COL)


static func _story_event(game, id: String, title: String, body: String, short := "") -> void:
	if game.has_method("_story_event"):
		game._story_event(id, title, body, short)


# =============================================================================
# Build
# =============================================================================

static func _mat(color: Color, metal := 0.0, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	return m


static func _make_mats(_game) -> Dictionary:
	# All matte and dark: the valve's own lamp is close and warm, so nothing
	# here emits and nothing goes white.
	return {
		"frame": _mat(Color("382b25"), 0.15, 0.86),
		"brass": _mat(Color("7d6236"), 0.5, 0.52),
		"plate": _mat(Color("6a5431"), 0.42, 0.58),
		"cut": _mat(Color("17110c"), 0.0, 0.95),
		"charcoal": _mat(Color("1b1511"), 0.0, 1.0),
		"paper": _mat(Color("8a8072"), 0.0, 1.0),
		"hole": _mat(Color("0d0a08"), 0.0, 1.0),
		"slot": _mat(Color("0b0807"), 0.0, 1.0),
		"leaf": _mat(Color("876a37"), 0.42, 0.56),
		"skin": _mat(Color("7a5a46"), 0.0, 0.95),
		"sleeve": _mat(Color("2b2622"), 0.0, 1.0),
	}


static func _build_plate(holder: Node3D, rt: Dictionary, game, mirrored: bool) -> void:
	var m: Dictionary = rt.mats
	var base := Node3D.new()
	base.name = "MotherValvePlate"
	base.position = PLATE_BASE
	base.rotation.y = -PI * 0.5
	holder.add_child(base)
	rt.base = base

	# Fixed backing frame bolted to the valve body.
	L.box(base, "mark_backing", Vector3(0, 0, -0.035), Vector3(PLATE_W + 0.14, PLATE_H + 0.14, 0.07), m.frame, false)
	var bx := PLATE_W * 0.5 + 0.085
	var by := PLATE_H * 0.5 + 0.085
	for sy: float in [-1.0, 1.0]:
		L.box(base, "mark_trim_h", Vector3(0, sy * by, 0.004), Vector3(PLATE_W + 0.22, 0.03, 0.03), m.brass, false)
	for sx: float in [-1.0, 1.0]:
		L.box(base, "mark_trim_v", Vector3(sx * bx, 0, 0.004), Vector3(0.03, PLATE_H + 0.18, 0.03), m.brass, false)
		for sy: float in [-1.0, 1.0]:
			L.box(base, "mark_stud", Vector3(sx * bx, sy * by, 0.018), Vector3(0.055, 0.055, 0.03), m.brass, false)

	# The plate turns on a brass pin at its centre.
	var plate := Node3D.new()
	plate.name = "TurnablePlate"
	plate.position = Vector3(0, 0, 0.03)
	base.add_child(plate)
	rt.plate = plate
	L.box(plate, "mark_plate", Vector3.ZERO, Vector3(PLATE_W, PLATE_H, PLATE_T), m.plate, false)
	L.cylinder(base, "mark_hub", Vector3(0, 0, 0.085), 0.05, 0.05, m.brass, false, 12).rotation.x = PI * 0.5

	# Varrow's Key-and-Fork on the face the player sees first.
	var front := Node3D.new()
	front.name = "VarrowFace"
	front.position = Vector3(0, 0, PLATE_T * 0.5 + 0.001)
	plate.add_child(front)
	rt.varrow = front
	_key_and_fork(front, Vector3.ZERO, m.cut, 0.42)

	# The hidden face looks outward from the back of the plate.
	var hidden := Node3D.new()
	hidden.name = "HiddenFace"
	hidden.position = Vector3(0, 0, -(PLATE_T * 0.5 + 0.001))
	hidden.rotation.y = PI
	plate.add_child(hidden)
	rt.hidden = hidden

	# The cutting error from the House of Yesterday. Burned house: a charcoal
	# rubbing on the opposite face, so its slip reverses.
	var mark_mat: Material = m.charcoal if mirrored else m.cut
	var mark := TrialCut.error_mark(hidden, Vector3(0, GLYPH_DROP, 0), mirrored, mark_mat, GLYPH_SIZE)
	rt.mark = mark

	if _house(game) == "burn":
		# A rubbing on the opposite face, on pale paper.
		L.box(hidden, "mark_rubbing", Vector3(0, GLYPH_DROP, 0.004), Vector3(0.66, 0.58, 0.006), m.paper, false)
		# The matching socket for the escapement, empty.
		var socket := Node3D.new()
		socket.name = "mark_socket"
		socket.position = Vector3(0.34, 0.27, 0.0)
		hidden.add_child(socket)
		L.cylinder(socket, "socket_rim", Vector3(0, 0, 0.008), 0.08, 0.014, m.brass, false, 14).rotation.x = PI * 0.5
		L.cylinder(socket, "socket_hole", Vector3(0, 0, 0.011), 0.055, 0.016, m.hole, false, 14).rotation.x = PI * 0.5
		rt.socket = socket

	# A small two-leaf tell-tale on the mark face: it breathes with the Mother
	# Valve, and holds open through the one missed breath.
	L.box(hidden, "mark_slot", Vector3(0, TELL_Y, 0.006), Vector3(0.27, 0.145, 0.008), m.slot, false)
	var leaves: Array = []
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "tell_%s" % ("l" if side < 0.0 else "r")
		pivot.position = Vector3(side * 0.065, TELL_Y + 0.0725, 0.016)
		hidden.add_child(pivot)
		L.box(pivot, "tell_leaf", Vector3(0, -0.07, 0), Vector3(0.12, 0.14, 0.012), m.leaf, false)
		leaves.append(pivot)
	rt.tell_leaves = leaves

	# Fingers wait on the overshoot of the slipped stroke.
	var tip: Vector2 = rt.tip
	var finger := Node3D.new()
	finger.name = "FingersOnSlip"
	finger.position = Vector3(tip.x, tip.y, FINGER_HOVER)
	finger.visible = false
	mark.add_child(finger)
	rt.finger = finger
	_build_hand(finger, -signf(tip.x), m)

	# A low warm light so the plate reads from where the player stands.
	var light := OmniLight3D.new()
	light.name = "mark_light"
	light.position = Vector3(11.85, 1.65, -36.0)
	light.light_color = Color("ffe0b6")
	light.light_energy = 0.8
	light.omni_range = 3.2
	light.shadow_enabled = false
	holder.add_child(light)
	rt.light = light


## His hand, reaching in from where he stands: the first finger on the slip, the
## others beside it, the thumb folded under, then the back of the hand and a cuff.
## `side` is the direction from the slip towards the middle of the plate.
static func _build_hand(finger: Node3D, side: float, m: Dictionary) -> void:
	var hand := Node3D.new()
	hand.name = "hand"
	hand.rotation = Vector3(-0.62, side * -0.22, 0.0)
	hand.scale = Vector3.ONE * 1.45
	finger.add_child(hand)
	_capsule(hand, "finger_index", Vector3(0.0, 0.0, 0.052), 0.0115, 0.105, m.skin)
	_capsule(hand, "finger_middle", Vector3(side * 0.025, 0.002, 0.056), 0.012, 0.112, m.skin)
	_capsule(hand, "finger_ring", Vector3(side * 0.050, -0.001, 0.062), 0.0115, 0.1, m.skin)
	_capsule(hand, "finger_little", Vector3(side * 0.073, -0.006, 0.074), 0.0095, 0.08, m.skin)
	var thumb := _capsule(hand, "thumb", Vector3(side * -0.018, -0.022, 0.108), 0.013, 0.09, m.skin)
	thumb.rotation.y = side * 0.5
	var back := _capsule(hand, "back_of_hand", Vector3(side * 0.035, -0.004, 0.142), 0.044, 0.125, m.skin)
	back.scale = Vector3(1.0, 1.0, 0.5)
	_capsule(hand, "wrist", Vector3(side * 0.035, -0.004, 0.205), 0.027, 0.11, m.skin)
	L.cylinder(hand, "cuff", Vector3(side * 0.035, -0.004, 0.25), 0.036, 0.025, m.brass, false, 14).rotation.x = PI * 0.5
	L.cylinder(hand, "sleeve", Vector3(side * 0.035, -0.004, 0.36), 0.04, 0.22, m.sleeve, false, 14).rotation.x = PI * 0.5


## His fingers stay through the missed breath, if he does. Then they let go.
static func _still_touching(game, st: Dictionary) -> bool:
	if not bool(st.get("mark_held", false)) or not is_instance_valid(game.player):
		return false
	if _flat_dist(game.player.global_position, PLATE_USE) > REACH:
		return false
	var crt: Dictionary = Core.runtime(game)
	return not crt.is_empty() and (float(crt.get("missed", 0.0)) > 0.0 or not bool(crt.get("mark_seen", false)))


## Varrow's Key-and-Fork, the master's mark (same shape as the XII docket).
static func _key_and_fork(parent: Node3D, pos: Vector3, mat: Material, size: float) -> Node3D:
	var mark := Node3D.new()
	mark.name = "varrow_key_and_fork"
	mark.position = pos
	parent.add_child(mark)
	var s := float(size)
	L.cylinder(mark, "key_bow", Vector3(-0.16 * s, 0.30 * s, 0.0), 0.16 * s, 0.03 * s, mat, false, 12).rotation.x = PI * 0.5
	L.box(mark, "key_shaft", Vector3(-0.16 * s, -0.18 * s, 0.0), Vector3(0.08 * s, 0.82 * s, 0.03 * s), mat, false)
	L.box(mark, "key_bit", Vector3(-0.05 * s, -0.52 * s, 0.0), Vector3(0.24 * s, 0.1 * s, 0.03 * s), mat, false)
	var fork := Node3D.new()
	fork.name = "fork"
	fork.position = Vector3(0.13 * s, -0.02 * s, 0.0)
	fork.rotation.z = -0.5
	mark.add_child(fork)
	L.box(fork, "fork_shaft", Vector3(0.0, -0.36 * s, 0.0), Vector3(0.08 * s, 0.7 * s, 0.03 * s), mat, false)
	L.box(fork, "fork_back", Vector3(0.0, -0.02 * s, 0.0), Vector3(0.42 * s, 0.08 * s, 0.03 * s), mat, false)
	for side: float in [-1.0, 1.0]:
		L.box(fork, "fork_tine", Vector3(side * 0.17 * s, 0.36 * s, 0.0), Vector3(0.08 * s, 0.7 * s, 0.03 * s), mat, false)
	return mark


static func _capsule(parent: Node3D, n: String, pos: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	cm.radial_segments = 10
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.x = PI * 0.5
	parent.add_child(mi)
	return mi


# =============================================================================
# Runtime visuals
# =============================================================================

static func _sync(game, st: Dictionary, rt: Dictionary) -> void:
	if rt.is_empty():
		return
	var found := bool(st.get("mark_found", false))
	var held := bool(st.get("mark_held", false))
	var plate: Node3D = rt.get("plate")
	if is_instance_valid(plate):
		plate.rotation.y = PI * smoothstep(0.0, 1.0, float(rt.get("turn", 0.0)))
	var finger: Node3D = rt.get("finger")
	if is_instance_valid(finger):
		finger.visible = _still_touching(game, st) if held else (found and bool(rt.get("arm", false)))
		var tip: Vector2 = rt.get("tip", Vector2.ZERO)
		if held:
			finger.position = Vector3(tip.x, tip.y, FINGER_PLANTED)
		elif bool(rt.get("arm", false)):
			var h := float(rt.get("hold", 0.0))
			var press := smoothstep(0.0, 0.6, h)
			var jx := 0.0
			var jy := 0.0
			var settings: Variant = game.get("settings") if game != null else null
			var calm: bool = settings is Dictionary and bool((settings as Dictionary).get("reduced_motion", false))
			# The hand that never cut this ward is not quite steady.
			if not _trial_cut(game) and not calm:
				jx = 0.007 * sin(float(rt.get("clock", 0.0)) * 27.0) * (1.0 - 0.5 * h)
				jy = 0.005 * cos(float(rt.get("clock", 0.0)) * 21.0) * (1.0 - 0.5 * h)
			finger.position = Vector3(tip.x + jx, tip.y + jy, lerpf(FINGER_HOVER, FINGER_PLANTED, press))
	var crt: Dictionary = Core.runtime(game)
	var open: bool = not crt.is_empty() and Core.valve_open(st, crt)
	var leaves: Array = rt.get("tell_leaves", [])
	if leaves.size() == 2:
		(leaves[0] as Node3D).rotation.z = -0.85 if open else 0.0
		(leaves[1] as Node3D).rotation.z = 0.85 if open else 0.0
	var light: OmniLight3D = rt.get("light")
	if is_instance_valid(light):
		light.light_energy = 1.0 if found else 0.7
