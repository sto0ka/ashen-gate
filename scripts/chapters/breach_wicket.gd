extends RefCounted

## Chapter X — the side wicket on the city face of the Sable Gate.
##
## The first scene of the game from the other side. Once the portcullis has
## fallen and the gate yard is quiet (no enemy attacking or pursuing), a late
## knock comes through a small barred wicket in the north face of the gatehouse
## wall, east of the arch. It carries the Court's bar ratchet: the same chain
## strain, the same worn bright tooth, a crank instead of a winch.
##
## Three answers, all valid, nobody blamed:
##   * Hold the ratchet and release to cancel -> st.wicket_choice = "admit".
##     Three stragglers come through. The slate by the winch takes two names
##     and leaves one line empty; the one who left it empty walks on up the
##     wall and holds the capstone winch. From then on a missed capstone
##     re-hoists three times faster.
##   * Tap the pipe beside the wicket -> st.wicket_choice = "guide".
##     The lights beyond the grille slide away along the wall and turn up safe
##     at the south lift end of the yard, where the player later sees them.
## Either way one of them is a woman with a crescent pressed into her palm. She
## can be spoken to, and asks after her husband. Chapter XIII explains the mark.
##   * Silence -> the knocking tires and stops. Nothing changes; a later lull
##     can bring it back while nothing has been decided.
##
## Durable state is one flat string on ch10_breach:
##   st.wicket_choice = "" | "admit" | "guide"
## The chapter supplies the default; everything here reads it with .get().
## Runtime refs live in root metadata under META_KEY and are never saved.

const More := preload("res://scripts/chapters/more_to_say.gd")
const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const L = preload("res://scripts/level_builder.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const META_KEY := "breach_wicket"

const ADMIT := "admit"
const GUIDE := "guide"
const CHOICES := ["", "admit", "guide"]

# Wall face is z = 17.0 (north face of the east gate baffle). The city side is
# the courtyard north of it, so everything sits just proud of the wall at z <= 17.
const WICKET_C := Vector3(6.40, 1.25, 16.90)
const WICKET_SOUND := Vector3(6.40, 1.45, 16.72)
const RATCHET := Vector3(7.70, 1.18, 16.88)
const RATCHET_SOUND := Vector3(7.70, 1.18, 16.80)
const PIPE_SOUND := Vector3(5.20, 1.42, 16.86)

const PIPE_X_MIN := 4.1
const PIPE_X_MAX := 6.45
const RATCHET_X_MAX := 8.25
const SLATE_X_MAX := 9.7

# Capstone retry loop: the admitted arrival holds the capstone winch.
const HELPER_POS := Vector3(3.95, 0.0, -29.55)
const HELPER_WHEEL := Vector3(4.50, 1.26, -29.30)
const HOIST_MULT := 3.0
const CAPSTONE_READY_Y := 15.85
const CAPSTONE_LAND_Y := 1.5

# Admitted stragglers at the wicket, and the one who walks on up the wall.
const ADMIT_SPOTS := [Vector3(5.55, 0.0, 16.10), Vector3(6.30, 0.0, 15.75)]
const ARRIVAL_WALK := [Vector3(6.95, 0.0, 16.55), Vector3(6.95, 0.0, 12.0), Vector3(6.95, 0.0, 7.0)]
# Guided stragglers arrive safe at the south end of the yard, by the lift lamps.
const GUIDED_SPOT := Vector3(3.35, 0.0, 48.0)
const GUIDED_OFFSETS := [Vector3(-0.80, 0.0, -0.50), Vector3(0.0, 0.0, 0.10), Vector3(0.80, 0.0, -0.50)]

# The woman among them, wherever they ended up.
const MOTHER_REACH := 1.15
const MOTHER_FLAG := "breach_dented_palm"
const MOTHER_COL := Color("ffd9a8")

const HOLD_TIME := 1.25
const KNOCKS := 5
const KNOCK_FIRST := 0.4
const KNOCK_GAP := 1.45
const KNOCK_TAIL := 1.1
const WAIT_KNOCKS := 4          # they keep trying a little longer for somebody at the wicket
const QUIET := 30.0             # seconds before a tired knock may return; doubles each time
const KNOCK_ANIM := 0.42
const LULL_HOLD := 0.7
const EARSHOT := 26.0
const LEAVE_DIST := 11.0
const OPEN_TIME := 0.75
const WALK_TIME := 2.6
const TAPS := 3
const TAP_GAP := 0.20
const GUIDE_MOVE_START := 0.55
const GUIDE_MOVE_TIME := 1.55
const GUIDE_TOTAL := 2.10

const TOOTH := Color("ffd9a0")
const CHALK := Color("f3efe2")
const LANTERN := Color("ffb05a")


# =============================================================================
# Public API
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(game) or not is_instance_valid(root):
		return
	var done := _ensure_choice(st)
	if root.has_meta(META_KEY):
		var prev: Variant = root.get_meta(META_KEY)
		if prev is Dictionary and prev.get("root") is Node3D and is_instance_valid(prev.root):
			(prev.root as Node3D).queue_free()
	var m: Dictionary = game.mats
	var refs := {
		"root": null,
		"choice": done,
		"phase": "idle",
		"arm": false,
		"hold": 0.0,
		"lull_t": 0.0,
		"tired": false,
		"knock_t": 0.0,
		"knocks": 0,
		"next_knock": KNOCK_FIRST,
		"knock_anim": 0.0,
		"open_t": 1.0 if done == ADMIT else 0.0,
		"walk_t": -1.0,
		"guide_t": GUIDE_TOTAL if done == GUIDE else 0.0,
		"taps": TAPS if done == GUIDE else 0,
		"tap_flash": 0.0,
		"clock": 0.0,
		"strokes": [],
	}
	root.set_meta(META_KEY, refs)
	_build_wicket(game, root, m, refs)
	_build_stragglers(game, root, m, refs)
	_build_guided(game, root, m, refs)
	_build_helper(game, root, m, refs)
	_sync(game, st, refs)


static func step(game, st: Dictionary, delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return
	if not game.level_root.has_meta(META_KEY):
		return
	var refs: Dictionary = game.level_root.get_meta(META_KEY)
	var dt := clampf(float(delta), 0.0, 0.1)
	refs.clock = float(refs.clock) + dt
	refs.knock_anim = maxf(0.0, float(refs.knock_anim) - dt)
	refs.tap_flash = maxf(0.0, float(refs.tap_flash) - dt)
	var done := choice(st)
	var p: Vector3 = game.player.global_position
	var lull := _lull(game)

	# Admitted: the grille swings open and the arrivals step in; one walks on.
	if done == ADMIT:
		if float(refs.open_t) < 1.0:
			refs.open_t = minf(1.0, float(refs.open_t) + dt / OPEN_TIME)
			if float(refs.walk_t) < 0.0 and float(refs.open_t) >= 0.25:
				refs.walk_t = 0.0
		if float(refs.walk_t) >= 0.0 and float(refs.walk_t) < WALK_TIME:
			refs.walk_t = minf(WALK_TIME, float(refs.walk_t) + dt)

	# Guided: three taps down the pipe, then the lights go away along the wall.
	if done == GUIDE and float(refs.guide_t) < GUIDE_TOTAL:
		_advance_guide(game, refs, dt)

	if done == "":
		var in_ear := _inside_gate_side(p) and _flat_dist(p, WICKET_C) <= EARSHOT
		if str(refs.phase) == "knocking":
			if not lull or not in_ear:
				# The lull ended or the player walked off: nobody was decided.
				refs.arm = false
				refs.hold = 0.0
				refs.phase = "idle"
				refs.knocks = 0
				refs.knock_t = 0.0
				refs.next_knock = KNOCK_FIRST
				refs.lull_t = 0.0
				refs.tired = false
			else:
				_advance_knocking(game, refs, p, dt)
				_advance_hold(game, st, refs, p, dt)
		else:
			# A tired knock can come back in a later lull if nobody decided.
			refs.quiet = maxf(0.0, float(refs.get("quiet", 0.0)) - dt)
			if bool(refs.tired) and float(refs.quiet) <= 0.0 and (_flat_dist(p, WICKET_C) > LEAVE_DIST or not lull):
				refs.tired = false
			var ready: bool = in_ear and lull and not bool(refs.tired) and _fallen(st) \
				and not bool(st.get("lord_dead", false)) and float(game.hp) > 0.0
			if ready:
				refs.lull_t = float(refs.lull_t) + dt
				if float(refs.lull_t) >= LULL_HOLD:
					_start_knocking(game, refs)
			else:
				refs.lull_t = 0.0

	# The helper turns the capstone winch while a missed stone is hoisted.
	var helper_root: Node3D = refs.get("helper_root")
	if is_instance_valid(helper_root) and helper_root.visible:
		var wheel: Node3D = refs.get("helper_wheel")
		var cap: Node3D = game.level_root.get_meta("breach_capstone", null)
		if is_instance_valid(wheel) and is_instance_valid(cap):
			var rising := not bool(st.get("lord_dead", false)) and not bool(st.get("capstone_dropped", false)) \
				and cap.position.y > CAPSTONE_LAND_Y + 0.05 and cap.position.y < CAPSTONE_READY_Y
			if rising:
				wheel.rotation.x += dt * 7.0

	_sync(game, st, refs)
	var walker: Node3D = refs.get("walker")
	if is_instance_valid(walker):
		Footfalls.walk(game, refs, "wicket_walker", walker.global_position, dt if walker.visible else 0.0)


static func interact(game, use: bool = false) -> String:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return ""
	if not game.level_root.has_meta(META_KEY):
		return ""
	var refs: Dictionary = game.level_root.get_meta(META_KEY)
	var st: Dictionary = game._state()
	var done := choice(st)
	var p: Vector3 = game.player.global_position
	if _near_mother(refs, done, p):
		if game.story_flags.has(MOTHER_FLAG):
			if use:
				More.say(game, st, "mother", "THE WOMAN WITH THE LANTERN", MOTHER_COL, [
					"I'll keep the lantern up. He always said he could pick out my light in any street.",
					"They come in, and they all look at my face first. Then at the hand.",
				])
			return "[ E ] SPEAK TO HER AGAIN"
		if use:
			_meet_mother(game)
		return "[ E ] SPEAK TO THE WOMAN WITH THE LANTERN"
	if not _at_wall(p):
		return ""
	if p.x > RATCHET_X_MAX:
		if use:
			game._sound("page", 1.0, -17.0)
			if done == ADMIT:
				game._message("TWO NAMES ARE CHALKED. ONE LINE IS LEFT EMPTY", 3.2)
			else:
				game._message("THE WATCH SLATE IS BLANK", 2.4)
		return "[ E ] READ THE WATCH SLATE"
	if done != "" or str(refs.get("phase", "")) != "knocking":
		return ""
	if p.x < PIPE_X_MAX:
		if use:
			_commit_guide(game, st, refs)
		return "[ E ] TAP THE SAFE ROUTE ON THE PIPE"
	if use and not bool(refs.get("arm", false)):
		refs.arm = true
		refs.hold = 0.0
		game._sound_at("key_turn", RATCHET_SOUND, 0.7)
	if bool(refs.get("arm", false)):
		return "WORKING THE WICKET RATCHET  •  LET GO TO STOP"
	return "[ HOLD E ] WORK THE WICKET RATCHET"


## She stands by the wicket when they were let in, or by the lift when guided.
static func _near_mother(refs: Dictionary, done: String, p: Vector3) -> bool:
	if absf(p.y) > 1.6:
		return false
	if done == ADMIT:
		return float(refs.open_t) >= 1.0 and _flat_dist(p, ADMIT_SPOTS[1]) < MOTHER_REACH
	if done == GUIDE:
		return float(refs.guide_t) >= GUIDE_TOTAL and _flat_dist(p, GUIDED_SPOT + GUIDED_OFFSETS[1]) < MOTHER_REACH
	return false


## Her husband is named only if the family was recorded in public.
static func _meet_mother(game) -> void:
	var named: bool = Remembrance.hesk(game) == Hesk.PUBLIC
	game._sound_at("pickup", game.player.global_position + Vector3.UP, 0.7)
	game.narrative.say("THE WOMAN WITH THE LANTERN",
		"Has a Tomas come through? He had hold of this hand." if named else "Has my husband come through? He had hold of this hand.",
		4.4, MOTHER_COL)
	if Remembrance.fact(game, "hand") == "spared":
		if Remembrance.mute(game):
			game.narrative.say("ILSE", "One man stopped for us. See how Caelen's holding his left hand? Just like that.", 5.0, Color("e6d5ff"))
		else:
			game.narrative.say("CAELEN", "One man stopped when I lowered my blade. He held his left hand like this.", 4.8, Color("c8dcff"))
		game.narrative.say("THE WOMAN WITH THE LANTERN", "He always left room for my thumb.", 3.4, MOTHER_COL)
		game._story_event(MOTHER_FLAG, "THE HAND SHE KEPT CLOSED",
			"She asked after %s. She opened her right hand. A little crescent in the palm, too clean for a scar. I had seen that curve before, on the edge of something. I showed her how the man held his left hand. She fitted her thumb into mine." % ("a Tomas" if named else "her husband"),
			"THE HAND SHE KEPT CLOSED  •  JOURNAL")
		return
	if Remembrance.mute(game):
		game.narrative.say("ILSE", "He's shaking his head. He keeps looking at your palm.", 3.8, Color("e6d5ff"))
	else:
		game.narrative.say("CAELEN", "Not that I saw. I'll ask along the wall.", 3.6, Color("c8dcff"))
	game._story_event("breach_dented_palm", "THE HAND SHE KEPT CLOSED",
		"One of them kept her right hand shut the whole time. She opened it to show me where her husband had been holding on. There is a small crescent pressed into the palm, too clean for a scar. I have seen that curve before, on the edge of something. I asked along the wall. Nobody had seen %s." % ("a Tomas" if named else "him"),
		"THE HAND SHE KEPT CLOSED  •  JOURNAL")


## Read by chapter_10_breach._update_capstone: the admitted arrival holds the winch.
static func hoist_multiplier(st: Dictionary) -> float:
	return HOIST_MULT if choice(st) == ADMIT else 1.0


static func choice(st: Dictionary) -> String:
	var v := str(st.get("wicket_choice", ""))
	return v if v in [ADMIT, GUIDE] else ""


static func runtime(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	var refs: Variant = game.level_root.get_meta(META_KEY)
	return refs if refs is Dictionary else {}


# =============================================================================
# State machine
# =============================================================================

static func _ensure_choice(st: Dictionary) -> String:
	var v := str(st.get("wicket_choice", ""))
	if not CHOICES.has(v):
		v = ""
	st["wicket_choice"] = v
	return v


static func _fallen(st: Dictionary) -> bool:
	return bool(st.get("gate_flooded", false)) and bool(st.get("portcullis_settled", false))


## No enemy attacking or pursuing: nothing winding up, nothing chasing a memory,
## nothing awake within reach on this level.
static func _lull(game) -> bool:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.player):
		return false
	if float(game.get("hp")) <= 0.0:
		return false
	var p: Vector3 = game.player.global_position
	for e_v: Variant in game.enemies:
		if not is_instance_valid(e_v):
			continue
		var e: CharacterBody3D = e_v
		if e.is_queued_for_deletion():
			continue
		if bool(e.get_meta("dormant", false)) or float(e.get_meta("emerge_timer", 0.0)) > 0.0:
			continue
		if float(e.get_meta("windup", 0.0)) > 0.0 or str(e.get_meta("pending", "")) != "" or float(e.get_meta("rush_timer", 0.0)) > 0.0:
			return false
		if str(e.get_meta("tactical_mode", "")) == "investigate" and float(e.get_meta("sensed_time", 0.0)) > 0.0:
			return false
		var ep: Vector3 = e.global_position
		var flat := Vector2(ep.x - p.x, ep.z - p.z).length()
		if flat < EARSHOT and absf(ep.y - p.y) < 5.0:
			return false
	return true


static func _start_knocking(game, refs: Dictionary) -> void:
	refs.phase = "knocking"
	refs.knocks = 0
	refs.knock_t = 0.0
	refs.next_knock = KNOCK_FIRST
	refs.knock_anim = 0.0
	refs.arm = false
	refs.hold = 0.0
	refs.lull_t = 0.0


static func _advance_knocking(game, refs: Dictionary, p: Vector3, dt: float) -> void:
	refs.knock_t = float(refs.knock_t) + dt
	var knocks := int(refs.knocks)
	var limit := KNOCKS + (WAIT_KNOCKS if _at_wall(p) else 0)
	if knocks < limit and float(refs.knock_t) >= float(refs.next_knock):
		_knock(game, refs, knocks)
		refs.knocks = knocks + 1
		refs.next_knock = float(refs.next_knock) + KNOCK_GAP
		if knocks == 0:
			game._message("KNOCKING AT THE SIDE WICKET  •  EAST OF THE GATE", 3.2)
	elif knocks >= limit and not bool(refs.arm) and float(refs.knock_t) >= float(refs.next_knock) + KNOCK_TAIL:
		# The knocking tires and stops. Nobody is blamed.
		refs.phase = "idle"
		refs.tired = true
		refs.rounds = int(refs.get("rounds", 0)) + 1
		refs.quiet = QUIET * pow(2.0, float(int(refs.rounds) - 1))
		refs.knocks = 0
		refs.knock_t = 0.0
		refs.next_knock = KNOCK_FIRST
		refs.arm = false
		refs.hold = 0.0
		game._message("THE KNOCKING STOPS", 2.0)


static func _knock(game, refs: Dictionary, index: int) -> void:
	refs.knock_anim = KNOCK_ANIM
	# The Court's two bangs on the bar, with the ratchet taking the strain.
	var pitch := 0.70 if index % 2 == 0 else 0.62
	game._sound_at("hit", WICKET_SOUND, pitch)
	game._sound_at("chain_strain", WICKET_SOUND, 0.95)


static func _advance_hold(game, st: Dictionary, refs: Dictionary, p: Vector3, dt: float) -> void:
	if not bool(refs.arm):
		refs.hold = 0.0
		return
	var still_there := _in_ratchet(p)
	if bool(game.unpick_held) and float(game.get("hp")) > 0.0 and still_there:
		refs.hold = minf(1.0, float(refs.hold) + dt / HOLD_TIME)
		if float(refs.hold) >= 1.0:
			_commit_admit(game, st, refs)
	else:
		refs.arm = false
		refs.hold = 0.0
		if still_there and not bool(game.unpick_held):
			game._message("THE RATCHET EASES BACK", 1.8)
			game._sound_at("key_turn", RATCHET_SOUND, 0.55)


static func _commit_admit(game, st: Dictionary, refs: Dictionary) -> void:
	if choice(st) != "":
		return
	# Commit the result once, before any movement or effect.
	st["wicket_choice"] = ADMIT
	refs.choice = ADMIT
	refs.phase = "idle"
	refs.arm = false
	refs.hold = 0.0
	refs.open_t = 0.0
	refs.walk_t = -1.0
	refs.knocks = 0
	refs.knock_anim = 0.0
	refs.tired = false
	game._sound_at("iron_release", WICKET_SOUND, 0.95)
	game._sound_at("chain_strain", RATCHET_SOUND, 1.05)
	game._story_event(
		"breach_wicket_admit",
		"THE SIDE WICKET",
		"The side wicket by the gate has a ratchet like the one in the Court. Three of them came in out of the dark. Two wrote their names on the watch slate by the winch. The third left his line empty and walked on up the wall.",
		"THE SIDE WICKET OPENS"
	)
	game._on_checkpoint_reached("breach_wicket", "The Side Wicket")


static func _commit_guide(game, st: Dictionary, refs: Dictionary) -> void:
	if choice(st) != "":
		return
	# Commit the result once, before any movement or effect.
	st["wicket_choice"] = GUIDE
	refs.choice = GUIDE
	refs.phase = "idle"
	refs.arm = false
	refs.hold = 0.0
	refs.guide_t = 0.0
	refs.taps = 0
	refs.tap_flash = 0.0
	refs.knocks = 0
	refs.knock_anim = 0.0
	refs.tired = false
	game._story_event(
		"breach_wicket_guide",
		"THE SAFE ROUTE",
		"I kept the wicket barred and tapped the pipe beside it. The lights beyond the grille turned and went away along the wall.",
		"THE PIPE KNOCKS THREE TIMES"
	)
	game._on_checkpoint_reached("breach_wicket", "The Side Wicket")


static func _advance_guide(game, refs: Dictionary, dt: float) -> void:
	refs.guide_t = minf(GUIDE_TOTAL, float(refs.guide_t) + dt)
	var taps := int(refs.taps)
	for i in TAPS:
		if taps == i and float(refs.guide_t) >= TAP_GAP * float(i):
			refs.taps = i + 1
			refs.tap_flash = 0.30
			game._sound_at("hit", PIPE_SOUND, 1.32 + 0.06 * float(i))


# =============================================================================
# Zones
# =============================================================================

static func _at_wall(p: Vector3) -> bool:
	return p.z >= 15.4 and p.z <= 17.2 and absf(p.y) < 1.6 and p.x >= PIPE_X_MIN and p.x <= SLATE_X_MAX


static func _in_ratchet(p: Vector3) -> bool:
	return p.z >= 15.4 and p.z <= 17.2 and absf(p.y) < 1.6 and p.x >= PIPE_X_MAX and p.x <= RATCHET_X_MAX


static func _in_pipe(p: Vector3) -> bool:
	return p.z >= 15.4 and p.z <= 17.2 and absf(p.y) < 1.6 and p.x >= PIPE_X_MIN and p.x < PIPE_X_MAX


static func _inside_gate_side(p: Vector3) -> bool:
	return p.z < 16.75 and absf(p.x) < 14.2 and p.y > -1.0 and p.y < 3.0


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# =============================================================================
# Build
# =============================================================================

static func _build_wicket(game, root: Node3D, m: Dictionary, refs: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "breach_wicket"
	root.add_child(holder)
	refs["root"] = holder

	# Dark doorway recess, set 13 mm proud of the wall face so it never z-fights.
	L.box(holder, "wicket_recess", Vector3(6.40, 1.25, 16.981), Vector3(0.86, 2.02, 0.012), m.dark, false)
	# Frame on the wall face.
	L.box(holder, "wicket_jamb_w", Vector3(5.86, 1.24, 16.93), Vector3(0.14, 2.32, 0.14), m.stone, false)
	L.box(holder, "wicket_jamb_e", Vector3(6.94, 1.24, 16.93), Vector3(0.14, 2.32, 0.14), m.stone, false)
	L.box(holder, "wicket_lintel", Vector3(6.40, 2.47, 16.93), Vector3(1.36, 0.14, 0.14), m.stone, false)

	# Hinged grille leaf on the east jamb; swings out into the yard when admitted.
	var grille := Node3D.new()
	grille.name = "wicket_grille"
	grille.position = WICKET_C + Vector3(0.50, 0.0, 0.0)
	holder.add_child(grille)
	refs["grille"] = grille
	refs["grille_base"] = grille.position
	for i in 5:
		L.cylinder(grille, "grille_bar_%d" % i, Vector3(-0.14 - 0.18 * i, 0.0, 0.0), 0.026, 1.92, m.iron, false, 8)
	for dy: float in [-0.62, 0.62]:
		var tie := L.cylinder(grille, "grille_tie", Vector3(-0.50, dy, -0.035), 0.022, 0.82, m.brass, false, 8)
		tie.rotation.z = PI * 0.5

	# Lights beyond the grille: small warm lantern glows in the recess.
	var glow_mat: StandardMaterial3D = game._material(LANTERN, true)
	glow_mat.emission_energy_multiplier = 2.2
	var orbs: Array = []
	var orb_base: Array = []
	for i in 3:
		var orb := MeshInstance3D.new()
		orb.name = "wicket_knock_glow_%d" % i
		var sphere := SphereMesh.new()
		sphere.radius = 0.05
		sphere.height = 0.10
		orb.mesh = sphere
		orb.material_override = glow_mat
		var at := Vector3(6.13 + 0.18 * i, 1.38 + 0.10 * float(i % 2), 16.948)
		orb.position = at
		orb.scale = Vector3(1.0, 1.0, 0.45)
		holder.add_child(orb)
		orbs.append(orb)
		orb_base.append(at)
	refs["knock_orbs"] = orbs
	refs["orb_base"] = orb_base
	refs["knock_light"] = game._light(Vector3(6.40, 1.45, 16.93), LANTERN, 0.0, 5.2)

	# Wicket ratchet winch on the wall beside the grille (same worn bright tooth).
	var tooth_mat := _tooth_material()
	refs["tooth_mat"] = tooth_mat
	var plate := L.cylinder(holder, "winch_plate", Vector3(7.70, 1.18, 16.945), 0.28, 0.10, m.iron, false, 12)
	plate.rotation.x = PI * 0.5
	var gear := L.cylinder(holder, "winch_gear", Vector3(7.70, 1.18, 16.87), 0.17, 0.06, m.brass, false, 12)
	gear.rotation.x = PI * 0.5
	for i in 5:
		var a := PI * 0.5 + float(i - 2) * 0.36
		var tooth := L.cylinder(
			holder, "ratchet_tooth_%d" % i,
			Vector3(7.70 + 0.19 * cos(a), 1.18 + 0.19 * sin(a), 16.85),
			0.032, 0.07, tooth_mat if i == 2 else m.iron, false, 8
		)
		tooth.rotation.x = PI * 0.5
	var crank := Node3D.new()
	crank.name = "winch_crank"
	crank.position = Vector3(7.70, 1.18, 16.82)
	holder.add_child(crank)
	refs["crank"] = crank
	L.cylinder(crank, "crank_arm", Vector3(0.0, 0.17, 0.0), 0.028, 0.34, m.iron, false, 8)
	L.cylinder(crank, "crank_hub", Vector3(0.0, 0.0, 0.02), 0.05, 0.08, m.brass, false, 8).rotation.x = PI * 0.5
	L.cylinder(crank, "crank_grip", Vector3(0.0, 0.34, 0.04), 0.045, 0.14, m.brass, false, 8).rotation.x = PI * 0.5

	# Pipe beside the wicket, rising from the floor and running into the wall.
	var pipe := L.cylinder(holder, "wicket_pipe", Vector3(5.20, 1.42, 16.90), 0.055, 1.06, m.copper, false, 10)
	pipe.rotation.z = PI * 0.5
	refs["pipe"] = pipe
	refs["pipe_base"] = pipe.position
	L.cylinder(holder, "wicket_pipe_drop", Vector3(4.72, 0.71, 16.90), 0.055, 1.42, m.copper, false, 10)
	var sleeve := L.cylinder(holder, "wicket_pipe_sleeve", Vector3(5.70, 1.42, 16.90), 0.085, 0.10, m.brass, false, 10)
	sleeve.rotation.z = PI * 0.5
	for bx: float in [4.98, 5.46]:
		var collar := L.cylinder(holder, "wicket_pipe_collar", Vector3(bx, 1.42, 16.90), 0.072, 0.05, m.brass, false, 10)
		collar.rotation.z = PI * 0.5
	var valve := Node3D.new()
	valve.name = "wicket_pipe_valve"
	valve.position = Vector3(5.20, 1.57, 16.87)
	holder.add_child(valve)
	refs["tap_valve"] = valve
	L.cylinder(valve, "valve_stem", Vector3(0.0, -0.08, 0.0), 0.022, 0.16, m.iron, false, 8)
	var wheel := L.cylinder(valve, "valve_wheel", Vector3(0.0, 0.02, 0.0), 0.085, 0.05, m.brass, false, 10)
	wheel.rotation.x = PI * 0.5
	var spoke := L.cylinder(valve, "valve_spoke", Vector3(0.0, 0.02, 0.0), 0.018, 0.17, m.iron, false, 6)
	spoke.rotation.z = PI * 0.5

	# Watch slate by the winch: pale chalk, the only cold light on this wall.
	var chalk_mat: StandardMaterial3D = game._material(CHALK, true)
	chalk_mat.emission_energy_multiplier = 1.0
	L.box(holder, "wicket_slate", Vector3(8.72, 1.52, 16.95), Vector3(0.56, 0.42, 0.05), m.dark, false)
	L.box(holder, "wicket_slate_top", Vector3(8.72, 1.755, 16.945), Vector3(0.60, 0.05, 0.07), m.timber, false)
	L.box(holder, "wicket_slate_bottom", Vector3(8.72, 1.285, 16.945), Vector3(0.60, 0.05, 0.07), m.timber, false)
	L.box(holder, "wicket_slate_left", Vector3(8.395, 1.52, 16.945), Vector3(0.05, 0.42, 0.07), m.timber, false)
	L.box(holder, "wicket_slate_right", Vector3(9.045, 1.52, 16.945), Vector3(0.05, 0.42, 0.07), m.timber, false)
	L.cylinder(holder, "wicket_slate_cord", Vector3(8.72, 1.87, 16.95), 0.012, 0.18, m.iron, false, 6)
	var chalk_stick := L.cylinder(holder, "wicket_chalk", Vector3(8.30, 1.31, 16.90), 0.02, 0.10, chalk_mat, false, 6)
	chalk_stick.rotation.z = 0.6
	# One ruled line below the two name rows, kept empty for the one who takes the winch.
	var rule_mat: StandardMaterial3D = game._material(Color("8a8478"))
	L.box(holder, "wicket_slate_rule", Vector3(8.72, 1.375, 16.919), Vector3(0.42, 0.012, 0.008), rule_mat, false)
	# Two name rows; the third row stays empty for the one who takes the winch.
	var strokes: Array = []
	var rows := [
		[Vector3(8.56, 1.62, 16.919), Vector3(8.71, 1.62, 16.919), Vector3(8.86, 1.62, 16.919)],
		[Vector3(8.58, 1.50, 16.919), Vector3(8.73, 1.50, 16.919), Vector3(8.88, 1.50, 16.919)],
	]
	for row: Array in rows:
		for at: Vector3 in row:
			var dash := L.box(holder, "slate_name_stroke", at, Vector3(0.11, 0.03, 0.008), chalk_mat, false)
			strokes.append(dash)
	refs["strokes"] = strokes

	# A little fill on the wall so the slate and ratchet read from the arch.
	game._light(Vector3(7.35, 2.20, 15.75), Color("ffdcb4"), 0.85, 5.5)


static func _build_stragglers(game, root: Node3D, m: Dictionary, refs: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "breach_wicket_admitted"
	holder.set_meta("wicket_skin", game._material(Color("a9826a")))
	root.add_child(holder)
	var cloth_a: StandardMaterial3D = game._material(Color("6b4a3a"))
	var cloth_b: StandardMaterial3D = game._material(Color("4a5668"))
	var cloth_c: StandardMaterial3D = game._material(Color("5a4550"))
	var glow: StandardMaterial3D = game._material(LANTERN, true)
	glow.emission_energy_multiplier = 2.0

	var admitted: Array = []
	var fig_a := _add_figure(holder, "straggler_a", ADMIT_SPOTS[0], m, cloth_a, glow, false)
	admitted.append(fig_a)
	var fig_b := _add_figure(holder, "straggler_b", ADMIT_SPOTS[1], m, cloth_b, glow, false)
	admitted.append(fig_b)
	refs["admitted"] = admitted
	refs["admit_spots"] = ADMIT_SPOTS
	refs["admit_light"] = game._light(ADMIT_SPOTS[0] + Vector3(0.42, 1.05, -0.34), LANTERN, 1.15, 4.6)

	var walker := _add_figure(holder, "straggler_c", ARRIVAL_WALK[0], m, cloth_c, glow, false)
	walker.visible = false
	refs["walker"] = walker


static func _build_guided(game, root: Node3D, m: Dictionary, refs: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "breach_wicket_guided"
	holder.set_meta("wicket_skin", game._material(Color("a9826a")))
	holder.position = GUIDED_SPOT
	root.add_child(holder)
	var cloth_a: StandardMaterial3D = game._material(Color("6b4a3a"))
	var cloth_b: StandardMaterial3D = game._material(Color("4a5668"))
	var cloth_c: StandardMaterial3D = game._material(Color("5a4550"))
	var glow: StandardMaterial3D = game._material(LANTERN, true)
	glow.emission_energy_multiplier = 2.2
	_add_figure(holder, "guided_a", GUIDED_OFFSETS[0], m, cloth_a, glow, false)
	_add_figure(holder, "guided_b", GUIDED_OFFSETS[1], m, cloth_b, glow, false)
	_add_figure(holder, "guided_c", GUIDED_OFFSETS[2], m, cloth_c, glow, false)
	var light := OmniLight3D.new()
	light.name = "guided_lantern_light"
	light.light_color = LANTERN
	light.light_energy = 1.25
	light.omni_range = 5.6
	light.position = Vector3(0.1, 1.15, 0.35)
	holder.add_child(light)
	refs["guided_root"] = holder


static func _build_helper(game, root: Node3D, m: Dictionary, refs: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "breach_wicket_helper"
	holder.set_meta("wicket_skin", game._material(Color("a9826a")))
	holder.position = HELPER_POS
	holder.rotation.y = -PI * 0.5
	root.add_child(holder)
	var cloth: StandardMaterial3D = game._material(Color("5a4550"))
	var glow: StandardMaterial3D = game._material(LANTERN, true)
	glow.emission_energy_multiplier = 2.0
	_add_figure(holder, "helper_figure", Vector3.ZERO, m, cloth, glow, false)
	holder.visible = false
	refs["helper_root"] = holder
	refs["helper_light"] = game._light(HELPER_POS + Vector3(0.15, 1.05, 0.30), Color("ffcf96"), 0.9, 3.6)

	# Hand winch bolted to the west cheek of the capstone lever pedestal.
	var wheel := Node3D.new()
	wheel.name = "capstone_hand_winch"
	wheel.position = HELPER_WHEEL
	root.add_child(wheel)
	refs["helper_wheel"] = wheel
	var disc := L.cylinder(wheel, "hand_winch_disc", Vector3.ZERO, 0.21, 0.06, m.brass, false, 12)
	disc.rotation.z = PI * 0.5
	L.cylinder(wheel, "hand_winch_arm_v", Vector3.ZERO, 0.024, 0.40, m.iron, false, 6)
	var arm_h := L.cylinder(wheel, "hand_winch_arm_h", Vector3.ZERO, 0.024, 0.40, m.iron, false, 6)
	arm_h.rotation.x = PI * 0.5


static func _add_figure(parent: Node3D, prefix: String, pos: Vector3, m: Dictionary, cloth: Material, glow: Material, with_light: bool) -> Node3D:
	var fig := Node3D.new()
	fig.name = prefix
	fig.position = pos
	parent.add_child(fig)
	var skin: StandardMaterial3D = parent.get_meta("wicket_skin")
	L.cone(fig, prefix + "_cloak", Vector3(0.0, 0.50, 0.0), 0.30, 0.20, 0.84, cloth, 8)
	L.cylinder(fig, prefix + "_chest", Vector3(0.0, 1.10, 0.0), 0.20, 0.44, cloth, false, 8)
	L.cone(fig, prefix + "_shoulders", Vector3(0.0, 1.28, 0.0), 0.29, 0.13, 0.20, cloth, 8)
	L.cylinder(fig, prefix + "_belt", Vector3(0.0, 0.89, 0.0), 0.225, 0.06, m.iron, false, 8)
	L.cylinder(fig, prefix + "_face", Vector3(0.0, 1.46, -0.04), 0.105, 0.22, skin, false, 8)
	L.cone(fig, prefix + "_hood", Vector3(0.0, 1.54, 0.03), 0.18, 0.04, 0.36, cloth, 7)
	for side: float in [-1.0, 1.0]:
		L.box(fig, prefix + "_boot", Vector3(side * 0.12, 0.05, -0.06), Vector3(0.13, 0.10, 0.28), m.iron, false)
	# The left arm hangs under the cloak. The right one holds the lantern out.
	var arm_l := L.cylinder(fig, prefix + "_arm_l", Vector3(-0.27, 1.02, -0.02), 0.06, 0.50, cloth, false, 6)
	arm_l.rotation.z = -0.16
	L.box(fig, prefix + "_hand_l", Vector3(-0.31, 0.74, -0.02), Vector3(0.08, 0.10, 0.08), skin, false)
	var arm := L.cylinder(fig, prefix + "_arm", Vector3(0.34, 1.10, -0.12), 0.06, 0.42, cloth, false, 6)
	arm.rotation = Vector3(0.45, 0.0, 0.80)
	L.box(fig, prefix + "_hand", Vector3(0.47, 0.98, -0.20), Vector3(0.08, 0.08, 0.08), skin, false)
	L.cylinder(fig, prefix + "_lantern", Vector3(0.46, 0.86, -0.22), 0.065, 0.16, glow, false, 8)
	if with_light:
		var l: OmniLight3D = OmniLight3D.new()
		l.light_color = LANTERN
		l.light_energy = 0.9
		l.omni_range = 3.2
		l.position = Vector3(0.46, 0.95, -0.22)
		fig.add_child(l)
	preload("res://scripts/cast.gd").swap(fig, "straggler_" + ("c" if prefix.begins_with("helper") else prefix.right(1)), 1.78)
	return fig


static func _tooth_material() -> StandardMaterial3D:
	var tm := StandardMaterial3D.new()
	tm.albedo_color = TOOTH
	tm.metallic = 0.85
	tm.roughness = 0.35
	tm.emission_enabled = true
	tm.emission = TOOTH
	tm.emission_energy_multiplier = 0.55
	return tm


# =============================================================================
# Sync
# =============================================================================

static func _sync(game, st: Dictionary, refs: Dictionary) -> void:
	var done := choice(st)
	var knocking := done == "" and str(refs.get("phase", "")) == "knocking"
	var reduced_fx := false
	var reduced_mo := false
	if game.settings is Dictionary:
		reduced_fx = bool((game.settings as Dictionary).get("reduced_effects", false))
		reduced_mo = bool((game.settings as Dictionary).get("reduced_motion", false))

	# Worn tooth: steady, brighter and pulsing while somebody is at the wicket.
	var tooth: StandardMaterial3D = refs.get("tooth_mat")
	if tooth != null:
		if knocking:
			var pulse := 0.0 if reduced_fx else 0.5 + 0.5 * sin(float(refs.clock) * 4.2)
			tooth.emission_energy_multiplier = 1.35 + 0.65 * pulse
		else:
			tooth.emission_energy_multiplier = 0.55

	# Grille: jolts with each knock, swings out into the yard when admitted.
	var grille: Node3D = refs.get("grille")
	if is_instance_valid(grille):
		var base: Vector3 = refs.get("grille_base", grille.position)
		var open := 0.0
		if done == ADMIT:
			open = smoothstep(0.0, 1.0, clampf(float(refs.open_t), 0.0, 1.0))
		var kick := 0.0
		var anim := float(refs.knock_anim)
		if knocking and anim > 0.0:
			kick = absf(sin(anim / KNOCK_ANIM * TAU)) * (anim / KNOCK_ANIM)
			if reduced_mo:
				kick *= 0.35
		grille.position = base + Vector3(0.0, 0.0, -0.035 * kick)
		grille.rotation.y = -1.72 * open

	# Lantern light behind the grille.
	var knock_light: OmniLight3D = refs.get("knock_light")
	if is_instance_valid(knock_light):
		var energy := 0.0
		if knocking:
			var flick := 0.0 if reduced_fx else 0.3 * sin(float(refs.clock) * 5.0)
			energy = 1.85 + flick
		knock_light.light_energy = maxf(0.0, energy)

	# Lights beyond the grille: wait while knocking; slide east along the wall
	# and fade when the pipe is tapped.
	var orbs: Array = refs.get("knock_orbs", [])
	var orb_base: Array = refs.get("orb_base", [])
	var slide := 0.0
	if done == GUIDE:
		var raw := clampf((float(refs.guide_t) - GUIDE_MOVE_START) / GUIDE_MOVE_TIME, 0.0, 1.0)
		slide = smoothstep(0.0, 1.0, raw)
	var anim2 := float(refs.knock_anim)
	var kick2 := 0.0
	if knocking and anim2 > 0.0:
		kick2 = absf(sin(anim2 / KNOCK_ANIM * TAU)) * (anim2 / KNOCK_ANIM)
		if reduced_mo:
			kick2 *= 0.35
	for i in orbs.size():
		var orb: MeshInstance3D = orbs[i]
		if not is_instance_valid(orb):
			continue
		var show := knocking or (done == GUIDE and float(refs.guide_t) < GUIDE_TOTAL)
		orb.visible = show
		if not show:
			continue
		var at: Vector3 = orb_base[i]
		var bob := 0.0 if reduced_fx else 0.03 * sin(float(refs.clock) * 6.0 + float(i))
		if done == GUIDE:
			orb.position = Vector3(at.x + slide * 1.15, at.y + bob, at.z)
			orb.scale = Vector3(1.0 - 0.65 * slide, 1.0 - 0.65 * slide, 0.45)
		else:
			orb.position = Vector3(at.x + 0.04 * kick2, at.y + bob, at.z)
			orb.scale = Vector3(1.0, 1.0, 0.45)

	# Crank and pipe valve.
	var crank: Node3D = refs.get("crank")
	if is_instance_valid(crank):
		var turn := 0.0
		if done == ADMIT:
			turn = 1.0
		elif knocking and bool(refs.arm):
			turn = float(refs.hold)
		crank.rotation.z = -TAU * 0.75 * turn
	var valve: Node3D = refs.get("tap_valve")
	if is_instance_valid(valve):
		valve.rotation.z = 1.1 if done == GUIDE else 0.0
	var pipe: Node3D = refs.get("pipe")
	if is_instance_valid(pipe):
		var flash := float(refs.tap_flash)
		var off := 0.0
		if not reduced_mo:
			off = -0.014 * sin(flash * 55.0) * clampf(flash / 0.30, 0.0, 1.0)
		var pipe_base: Vector3 = refs.get("pipe_base", pipe.position)
		pipe.position = pipe_base + Vector3(0.0, 0.0, off)

	# Slate strokes fill in as the admitted arrivals write their names.
	var strokes: Array = refs.get("strokes", [])
	var shown := 0
	if done == ADMIT:
		var write_t := clampf((float(refs.open_t) - 0.35) / 0.55, 0.0, 1.0)
		shown = roundi(write_t * float(strokes.size()))
	for i in strokes.size():
		var s: Node3D = strokes[i]
		if is_instance_valid(s):
			s.visible = done == ADMIT and i < shown

	# Admitted arrivals at the wicket.
	var admitted: Array = refs.get("admitted", [])
	var spots: Array = refs.get("admit_spots", [])
	var open_e := smoothstep(0.0, 1.0, clampf((float(refs.open_t) - 0.2) / 0.8, 0.0, 1.0))
	for i in admitted.size():
		var fig: Node3D = admitted[i]
		if not is_instance_valid(fig):
			continue
		fig.visible = done == ADMIT
		if done == ADMIT:
			var side := 1.0 if i == 0 else -1.0
			var door := Vector3(6.40 + 0.22 * side, 0.0, 16.58)
			var spot: Vector3 = spots[i]
			fig.position = door.lerp(spot, open_e)
	var admit_light: OmniLight3D = refs.get("admit_light")
	if is_instance_valid(admit_light):
		admit_light.visible = done == ADMIT

	# The unnamed arrival walks on up the wall (live admit only).
	var walker: Node3D = refs.get("walker")
	if is_instance_valid(walker):
		var wt := float(refs.walk_t)
		var walking := done == ADMIT and wt >= 0.0 and wt < WALK_TIME
		walker.visible = walking
		if walking:
			walker.position = _polyline(ARRIVAL_WALK, wt / WALK_TIME)

	# The helper at the capstone winch, rebuilt from state after the walk ends.
	var helper_root: Node3D = refs.get("helper_root")
	if is_instance_valid(helper_root):
		var arrived := done == ADMIT and (float(refs.walk_t) < 0.0 or float(refs.walk_t) >= WALK_TIME)
		helper_root.visible = arrived
	var helper_light: OmniLight3D = refs.get("helper_light")
	if is_instance_valid(helper_light):
		var helper_shown := done == ADMIT and (float(refs.walk_t) < 0.0 or float(refs.walk_t) >= WALK_TIME)
		helper_light.visible = helper_shown

	# Guided arrivals safe at the south end, visible once the lights have gone.
	var guided: Node3D = refs.get("guided_root")
	if is_instance_valid(guided):
		guided.visible = done == GUIDE and float(refs.guide_t) >= GUIDE_TOTAL


static func _polyline(points: Array, t: float) -> Vector3:
	var u := clampf(t, 0.0, 1.0)
	var total := 0.0
	for i in range(1, points.size()):
		var p0: Vector3 = points[i - 1]
		var p1: Vector3 = points[i]
		total += p0.distance_to(p1)
	if total <= 0.0:
		var first: Vector3 = points[0]
		return first
	var want := u * total
	for i in range(1, points.size()):
		var a: Vector3 = points[i - 1]
		var b: Vector3 = points[i]
		var seg := a.distance_to(b)
		if want <= seg or i == points.size() - 1:
			return a.lerp(b, clampf(want / maxf(seg, 0.001), 0.0, 1.0))
		want -= seg
	var last: Vector3 = points.back()
	return last
