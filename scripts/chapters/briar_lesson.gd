extends RefCounted

## Chapter XVII, The Crown of Briars: the knight behind the hedge.
##
## Optional, wordless lesson wired through chapter_17_briars.gd's own callbacks.
## Before the duel the Rust-Crowned Knight waits behind the closed briar gate.
## Through a torn gap in the west leaf (briar_oath.GAP_*) the player can watch
## him: he repeats one useless gesture (a raised left hand to the empty road),
## and once one of the crown's thorns is carried he shows what that thorn took
## from one of his moves, using the duel's own windup poses and timings:
##   Iron Thorn  (keep, west)   -> SWEEP: the arm gives out, SWEEP_DRAG extra
##                                 recovery with the blade dragging (briar_duel._pose_drag)
##   Silver Thorn (barrow, east) -> SLAM: the follow-up shockwave is missing and
##                                 its reach falls short (slam_reach)
## After watching, the knight offers the same move as a harmless reach-through
## (no damage, no new enemy, no collision change). Answering it at the beat by
## parry, sidestep or shot proves mastery (st.lesson_answered) and opens the
## existing postern shortcut of whichever district still holds the second thorn:
##   the Barrow postern (st.barrow_shortcut) or the Keep postern (st.keep_postern).
## Failing costs nothing; the long way always works. With both thorns carried
## the open gate shows any unseen move before the player steps into the ring.
##
## State owned (merged into ch17_briars.default_state()):
##   lesson_seen: Array[String]  move ids ("sweep", "slam") watched to the end
##   lesson_answered: bool       the harmless reach-through was answered at the beat
##   thorn_moves: Array[String]  moves the carried thorns have changed
##   habit_answered: bool        the raised hand was answered once at the hedge
## The duel applies a thorn's effect only when its move is in BOTH lesson_seen
## and thorn_moves (briar_duel.lesson_active), so skipping this scene leaves
## the default duel exactly as it was.
##
## Runtime nodes and timers live in root metadata (META_KEY), never in st.

const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const Oath = preload("res://scripts/chapters/briar_oath.gd")
const Duel = preload("res://scripts/chapters/briar_duel.gd")
const Keep = preload("res://scripts/chapters/briar_keep.gd")
const Barrow = preload("res://scripts/chapters/briar_barrow.gd")
const Combat = preload("res://scripts/combat_systems.gd")

const CHAPTER := "ch17_briars"
const META_KEY := "briar_lesson"

const IRON_MOVE := "sweep"
const SILVER_MOVE := "slam"

# Standing spot in front of the gap (south of the gate) and the threshold.
const VIEW_STAND := Vector3(Oath.GAP_X, 0.0, -16.1)
const VIEW_R := 1.7
const ENGAGE_R := 3.6
const THRESHOLD_Z_MAX := -13.0
const THRESHOLD_X := 4.5
const OPEN_ENGAGE_Z_MIN := -18.0
const OPEN_ENGAGE_Z_MAX := -10.0
const OPEN_ENGAGE_X := 6.0

# He stands just behind the gate, square with the gap; his sword arm is at GAP_X.
const KNIGHT_POS := Vector3(Oath.GAP_X + 0.9, 0.0, -19.3)
# Once both thorns are taken he is back on his own ground. Asked from the
# threshold, he walks out this far, shows the move and walks back again.
const OPEN_POS := Vector3(0.0, 0.0, -29.0)
const WALK_SPEED := 6.0

# Harmless reach-through zones (the same move the duel uses, without its damage).
const SWEEP_ZONE_HALF := 1.35
const SWEEP_ZONE_DEPTH := 2.9
const SHOT_LEAD := 0.6
const SHOT_LAG := 0.25
const SHOT_RADIUS := 1.8
const REACH_FX := Vector3(Oath.GAP_X, 2.2, -17.1)

# Pacing.
const SETTLE := 0.18
const PAUSE_AFTER_DEMO := 0.8
const PAUSE_AFTER_REACH := 0.9
const REACH_LEAD := 0.55
const ANSWER_HOLD := 1.2
const HABIT_PERIOD := 5.5
const HABIT_RAISE := 0.8
const HABIT_HOLD_END := 2.2
const HABIT_LOWER_END := 3.0
const HABIT_ARM := 2.35
const HABIT_REPLY := 1.4


static func default_state() -> Dictionary:
	return {"lesson_seen": [], "lesson_answered": false, "thorn_moves": [], "habit_answered": false}


# =============================================================================
# Build / runtime
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(game) or not is_instance_valid(root):
		return
	_defaults(st)
	_reconcile(st)
	var rt := {
		"time": 0.0, "phase": "idle", "move": "", "t": 0.0, "pause_after": "",
		"changed": false, "reach": false, "fired": false, "shot_seen": false,
		"target": Vector3.ZERO, "held": false, "habit_t": 0.0, "habit_reply": 0.0,
		"prev_cooldown": 0.0,
	}
	root.set_meta(META_KEY, rt)
	var boss := _boss(game)
	if boss != null and not bool(st.get("duel_done", false)) and not bool(st.get("duel_active", false)):
		if not _gate_open(st) or not _unseen(st).is_empty():
			_hold(game, rt)


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	var rt: Variant = game.level_root.get_meta(META_KEY)
	return rt if rt is Dictionary else {}


static func _boss(game) -> CharacterBody3D:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return null
	if not game.level_root.has_meta("briar_duel_boss"):
		return null
	var ref: Variant = game.level_root.get_meta("briar_duel_boss")
	if not is_instance_valid(ref) or not (ref is CharacterBody3D):
		return null
	var boss := ref as CharacterBody3D
	if boss.is_queued_for_deletion():
		return null
	return boss


# =============================================================================
# State hygiene
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	for k: String in ["lesson_seen", "thorn_moves"]:
		if not st.get(k) is Array:
			st[k] = []
		else:
			var a: Array = st[k]
			var i := a.size() - 1
			while i >= 0:
				if not a[i] is String:
					a[i] = str(a[i])
				if a.find(a[i]) != i:
					a.remove_at(i)
				i -= 1
	for k: String in ["lesson_answered", "habit_answered"]:
		if not st.get(k) is bool:
			var v: Variant = st.get(k)
			st[k] = v == true or (v is int and v != 0) or (v is float and v != 0.0) or (v is String and v != "" and v != "false" and v != "0")


# Taking a thorn records the move it changes. Derived from the thorns carried,
# so an old save that predates these keys still fills in safely.
static func _reconcile(st: Dictionary) -> void:
	var seen: Variant = st.get("lesson_seen")
	if not seen is Array:
		st["lesson_seen"] = []
	var moves: Variant = st.get("thorn_moves")
	if not moves is Array:
		moves = []
		st["thorn_moves"] = moves
	var mv: Array = moves
	if bool(st.get("keep_done", false)) and not mv.has(IRON_MOVE):
		mv.append(IRON_MOVE)
	if bool(st.get("barrow_done", false)) and not mv.has(SILVER_MOVE):
		mv.append(SILVER_MOVE)
	if not st.get("lesson_answered") is bool:
		st["lesson_answered"] = bool(st.get("lesson_answered", false))
	if not st.get("habit_answered") is bool:
		st["habit_answered"] = bool(st.get("habit_answered", false))


static func _gate_open(st: Dictionary) -> bool:
	return bool(st.get("keep_done", false)) and bool(st.get("barrow_done", false))


static func _taken_move(st: Dictionary) -> String:
	if bool(st.get("keep_done", false)) and not bool(st.get("barrow_done", false)):
		return IRON_MOVE
	if bool(st.get("barrow_done", false)) and not bool(st.get("keep_done", false)):
		return SILVER_MOVE
	return ""


static func _unseen(st: Dictionary) -> Array:
	var out: Array = []
	var seen: Variant = st.get("lesson_seen", [])
	var moves: Variant = st.get("thorn_moves", [])
	if not (seen is Array) or not (moves is Array):
		return out
	for m: Variant in (moves as Array):
		var s := str(m)
		if s in [IRON_MOVE, SILVER_MOVE] and not (seen as Array).has(s) and not out.has(s):
			out.append(s)
	return out


static func _commit_seen(st: Dictionary, move: String) -> void:
	if move != IRON_MOVE and move != SILVER_MOVE:
		return
	var seen: Array = st.lesson_seen
	if not seen.has(move):
		seen.append(move)


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _fx_on(game) -> bool:
	var s: Variant = game.get("settings")
	if s is Dictionary:
		return not bool((s as Dictionary).get("reduced_effects", false))
	return true


# =============================================================================
# Holding the knight behind the hedge (he is the chapter's own duel boss,
# dormant and untouchable while held; briar_duel.step returns him to his
# ground the instant the player enters the ring)
# =============================================================================

static func _hold(game, rt: Dictionary) -> bool:
	var boss := _boss(game)
	if boss == null:
		return false
	boss.set_meta("lesson_hold", true)
	boss.set_meta("lesson_away", true)
	# Behind the closed hedge he is simply there. With the gate open he must walk.
	if not _gate_open(game._state()):
		boss.global_position = KNIGHT_POS
	boss.velocity = Vector3.ZERO
	boss.rotation.y = PI
	Duel._telegraphs(boss, false, Vector3.ZERO)
	rt.held = true
	return true


## Walks him out to OPEN_POS. True once he is there.
static func _walk_out(game, rt: Dictionary, boss: CharacterBody3D, dt: float) -> bool:
	boss.velocity = Vector3.ZERO
	boss.rotation.y = PI
	boss.global_position = boss.global_position.move_toward(OPEN_POS, WALK_SPEED * dt)
	Footfalls.walk(game, rt, "lesson_knight", boss.global_position, dt)
	return boss.global_position.distance_to(OPEN_POS) < 0.02


static func _release(game, rt: Dictionary) -> void:
	var boss := _boss(game)
	if boss != null:
		boss.set_meta("lesson_hold", false)
		Duel._telegraphs(boss, false, Vector3.ZERO)
		_reset_limbs(boss)
	rt.held = false


static func _limbs(boss: CharacterBody3D) -> Dictionary:
	var out := {"arm": null, "head": null}
	if boss == null or not is_instance_valid(boss) or not boss.has_meta("rig"):
		return out
	var rig: Variant = boss.get_meta("rig")
	if not is_instance_valid(rig) or not (rig is Node3D):
		return out
	out["arm"] = (rig as Node3D).get_node_or_null("body_pivot/arm_l")
	out["head"] = (rig as Node3D).get_node_or_null("body_pivot/head_node")
	return out


static func _reset_limbs(boss: CharacterBody3D) -> void:
	if is_instance_valid(boss):
		Duel.Fighter.change(boss, 0)
	var limbs := _limbs(boss)
	for key: String in ["arm", "head"]:
		var n: Variant = limbs.get(key)
		if is_instance_valid(n):
			(n as Node3D).rotation.x = 0.0


static func _idle_limbs(boss: CharacterBody3D, dt: float) -> void:
	if is_instance_valid(boss):
		Duel.Fighter.change(boss, 0)
	var limbs := _limbs(boss)
	for key: String in ["arm", "head"]:
		var n: Variant = limbs.get(key)
		if is_instance_valid(n):
			(n as Node3D).rotation.x = lerpf((n as Node3D).rotation.x, 0.0, minf(1.0, dt * 10.0))


static func _rest_pose(boss: CharacterBody3D, dt: float) -> void:
	Duel._pose_rest(boss, dt)
	_idle_limbs(boss, dt)


# =============================================================================
# Step
# =============================================================================

static func step(game, st: Dictionary, delta: float) -> void:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.get("level_root")):
		return
	if str(game.chapter_id) != CHAPTER or not game.level_root.has_meta(META_KEY):
		return
	if _ui_paused(game):
		return
	var rt: Dictionary = game.level_root.get_meta(META_KEY)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	_reconcile(st)
	var boss := _boss(game)
	if bool(st.get("duel_done", false)) or boss == null:
		_clear_phase(rt)
		_release(game, rt)
		_store_cooldown(game, rt)
		return
	var p: Vector3 = game.player.global_position
	var inside := Duel._player_inside_arena(p)
	if bool(st.get("duel_active", false)) or inside or game.enemies.has(boss):
		# The duel has him: drop the lesson pose without touching his ground or
		# the duel's own telegraphs.
		_clear_phase(rt)
		if bool(rt.held):
			_release(game, rt)
		else:
			_reset_limbs(boss)
		_store_cooldown(game, rt)
		return
	var active := str(rt.phase) != "idle"
	var gate_open := _gate_open(st)
	var want_hold := not gate_open or active
	if want_hold:
		if not bool(rt.held):
			if not _hold(game, rt):
				_store_cooldown(game, rt)
				return
		if gate_open:
			if not _walk_out(game, rt, boss, dt):
				if not _engaged(st, p):
					_abort_phase(game, rt, boss)
				_rest_pose(boss, dt)
				_store_cooldown(game, rt)
				return
		else:
			boss.global_position = KNIGHT_POS
			boss.velocity = Vector3.ZERO
			boss.rotation.y = PI
		if str(rt.phase) == "idle":
			Duel._telegraphs(boss, false, Vector3.ZERO)
			_rest_pose(boss, dt)
			_habit(st, rt, dt, boss)
		else:
			_tick_phase(game, st, rt, dt, boss)
	else:
		if bool(rt.held):
			_clear_phase(rt)
			_release(game, rt)
		else:
			_idle_limbs(boss, dt)
			if boss.has_meta("lesson_away") and bool(boss.get_meta("lesson_away", false)):
				if boss.global_position.distance_to(Duel.BOSS_HOME) < 0.6:
					boss.set_meta("lesson_away", false)
	_store_cooldown(game, rt)


static func _store_cooldown(game, rt: Dictionary) -> void:
	var cd_v: Variant = game.get("cooldown")
	if cd_v != null:
		rt["prev_cooldown"] = float(cd_v)


static func _clear_phase(rt: Dictionary) -> void:
	rt.phase = "idle"
	rt.move = ""
	rt.t = 0.0
	rt.pause_after = ""
	rt.changed = false
	rt.reach = false
	rt.fired = false
	rt.shot_seen = false
	rt.target = Vector3.ZERO


static func _abort_phase(game, rt: Dictionary, boss: CharacterBody3D) -> void:
	_clear_phase(rt)
	if boss != null and is_instance_valid(boss):
		Duel._telegraphs(boss, false, Vector3.ZERO)
		_reset_limbs(boss)
		Duel._pose_rest(boss, 1.0)


static func _tick_phase(game, st: Dictionary, rt: Dictionary, dt: float, boss: CharacterBody3D) -> void:
	# Walking away from the hedge interrupts an uncommitted showing safely.
	if not _engaged(st, game.player.global_position):
		_abort_phase(game, rt, boss)
		return
	match str(rt.phase):
		"demo":
			if _tick_move(game, boss, st, rt, dt):
				var finished := str(rt.move)
				_commit_seen(st, finished)
				_rest_pose(boss, dt)
				var unseen := _unseen(st)
				if not unseen.is_empty():
					rt.phase = "pause"
					rt.pause_after = "demo"
					rt.t = PAUSE_AFTER_DEMO
				elif not _gate_open(st) and _taken_move(st) != "" and not bool(st.get("lesson_answered", false)):
					rt.phase = "pause"
					rt.pause_after = "reach"
					rt.t = PAUSE_AFTER_DEMO
				else:
					_clear_phase(rt)
		"pause":
			rt.t = float(rt.t) - dt
			_rest_pose(boss, dt)
			if float(rt.t) <= 0.0:
				var after := str(rt.pause_after)
				rt.pause_after = ""
				if after == "demo":
					var unseen := _unseen(st)
					if not unseen.is_empty():
						_begin_demo(game, st, rt, str(unseen[0]))
					else:
						_clear_phase(rt)
				elif after == "reach":
					var move := _taken_move(st)
					var seen: Variant = st.get("lesson_seen", [])
					if move != "" and not bool(st.get("lesson_answered", false)) and seen is Array and (seen as Array).has(move):
						rt.phase = "reach"
						_start_move(game, st, rt, move, true)
					else:
						_clear_phase(rt)
				else:
					_clear_phase(rt)
		"reach":
			var beat := _beat_time(str(rt.move))
			if float(rt.t) >= beat - SHOT_LEAD and float(rt.t) <= beat + SHOT_LAG and _shot_now(game, rt):
				rt.shot_seen = true
			if _tick_move(game, boss, st, rt, dt):
				if str(rt.phase) == "reach":
					rt.phase = "pause"
					rt.pause_after = "reach"
					rt.t = PAUSE_AFTER_REACH
					_rest_pose(boss, dt)
		"answered":
			rt.t = float(rt.t) - dt
			_rest_pose(boss, dt)
			if float(rt.t) <= 0.0:
				_clear_phase(rt)
		_:
			_clear_phase(rt)


static func _begin_demo(game, st: Dictionary, rt: Dictionary, move: String) -> void:
	if not bool(rt.held) and not _hold(game, rt):
		return
	rt.phase = "demo"
	_start_move(game, st, rt, move, false)


static func _start_move(game, st: Dictionary, rt: Dictionary, move: String, reach: bool) -> void:
	rt.move = move
	rt.reach = reach
	rt.changed = Duel.thorn_taken(st, move)
	rt.t = 0.0
	rt.fired = false
	rt.shot_seen = false
	rt.target = Vector3.ZERO
	var boss := _boss(game)
	if boss != null and move == SILVER_MOVE:
		Duel._set_slam_radius(boss, Duel.slam_reach(bool(rt.changed)))


static func _beat_time(move: String) -> float:
	if move == SILVER_MOVE:
		return Duel.SLAM_WINDUP + Duel.SLAM_HOLD
	return Duel.SWEEP_WINDUP


# Drives exactly the duel's own windup poses, timings and recovery. Returns
# true when the move has played out (release, recovery and a short settle).
static func _tick_move(game, boss: CharacterBody3D, st: Dictionary, rt: Dictionary, dt: float) -> bool:
	rt.t = float(rt.t) + dt
	var t := float(rt.t)
	var changed := bool(rt.changed)
	if str(rt.move) == IRON_MOVE:
		var w: float = Duel.SWEEP_WINDUP
		if t < w:
			Duel._telegraphs(boss, true, Vector3.ZERO)
			Duel._pose_raise(boss, dt)
			return false
		if not bool(rt.fired):
			rt.fired = true
			Duel._telegraphs(boss, false, Vector3.ZERO)
			Duel._pose_sweep(boss)
			Duel._slash_visual(game, boss)
			if game.has_method("_sound_at"):
				game._sound_at("axe", boss.global_position + Vector3.UP * 1.8, 0.8)
			if bool(rt.reach):
				_resolve_beat(game, st, rt)
				if str(rt.phase) != "reach":
					return false
		var rec: float = Duel.sweep_recover(changed, 0)
		if t < w + rec:
			if changed:
				Duel._pose_drag(boss, dt)
			else:
				Duel._pose_rest(boss, dt)
			return false
		Duel._pose_rest(boss, dt)
		return t >= w + rec + SETTLE
	# Slam: raise, hold with the ground ring, impact, recovery.
	var sw: float = Duel.SLAM_WINDUP
	var hold: float = Duel.SLAM_HOLD
	if t < sw:
		rt.target = boss.global_position + Duel._flat_dir(boss.global_position, game.player.global_position) * 3.0
		Duel._set_slam_radius(boss, Duel.slam_reach(changed))
		Duel._telegraphs(boss, true, rt.target)
		Duel._pose_raise(boss, dt)
		return false
	if t < sw + hold:
		Duel._telegraphs(boss, true, rt.target)
		Duel._pose_hold(boss, dt)
		return false
	if not bool(rt.fired):
		rt.fired = true
		Duel._telegraphs(boss, false, Vector3.ZERO)
		Duel._pose_slam(boss, 1.0)
		if game.has_method("_sound_at"):
			game._sound_at("maul", rt.target, 0.9)
		if not changed and game.has_method("_shockwave"):
			game._shockwave(rt.target + Vector3.UP * 0.15, Duel.PHASE2_TINT, 3.2)
		if game.has_method("_spell_impact"):
			game._spell_impact(rt.target + Vector3.UP * 0.15, Duel.PHASE2_TINT)
		if bool(rt.reach):
			_resolve_beat(game, st, rt)
			if str(rt.phase) != "reach":
				return false
	var slam_end: float = sw + hold + 0.1
	var rec: float = Duel.SLAM_RECOVER * Duel.phase_scale(0)
	if t < slam_end:
		Duel._pose_slam(boss, dt)
		return false
	if t < slam_end + rec:
		Duel._pose_rest(boss, dt)
		return false
	Duel._pose_rest(boss, dt)
	return t >= slam_end + rec + SETTLE


# =============================================================================
# Answering the harmless reach-through
# =============================================================================

static func _in_reach_zone(rt: Dictionary, p: Vector3) -> bool:
	if str(rt.move) == IRON_MOVE:
		return absf(p.x - Oath.GAP_X) <= SWEEP_ZONE_HALF \
			and p.z >= Oath.GATE.z + 0.4 and p.z <= Oath.GATE.z + SWEEP_ZONE_DEPTH
	var target: Vector3 = rt.target
	return Vector2(p.x - target.x, p.z - target.z).length() <= Duel.slam_reach(bool(rt.changed))


static func _shot_now(game, rt: Dictionary) -> bool:
	var cd_v: Variant = game.get("cooldown")
	var cd := float(cd_v) if cd_v != null else 0.0
	var mode_v: Variant = game.get("mode")
	var mode := int(mode_v) if mode_v != null else 0
	if mode != 0 and cd > float(rt.get("prev_cooldown", 0.0)) + 0.08:
		return true
	var bolts: Variant = game.get("bolts")
	if bolts is Array:
		for bolt: Variant in (bolts as Array):
			if not (bolt is Dictionary):
				continue
			var node: Variant = (bolt as Dictionary).get("node")
			if node is Node3D and is_instance_valid(node):
				if (node as Node3D).global_position.distance_to(REACH_FX) <= SHOT_RADIUS:
					return true
	return false


static func _resolve_beat(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("lesson_answered", false)):
		return
	var p: Vector3 = game.player.global_position
	var parry_v: Variant = game.get("parry_active_timer")
	var parry := float(parry_v) if parry_v != null else 0.0
	var answer := ""
	if parry > 0.0:
		answer = "parry"
	elif bool(rt.shot_seen):
		answer = "shot"
	elif not _in_reach_zone(rt, p):
		answer = "sidestep"
	if answer != "":
		_commit_answer(game, st, rt, answer)


static func _commit_answer(game, st: Dictionary, rt: Dictionary, answer: String) -> void:
	rt.phase = "answered"
	rt.t = ANSWER_HOLD
	rt.fired = true
	if bool(st.get("lesson_answered", false)):
		return
	# Commit mastery and the opened way before any effect or collision change.
	st["lesson_answered"] = true
	_open_shortcut(game, st)
	var boss := _boss(game)
	if boss != null:
		Duel._telegraphs(boss, false, Vector3.ZERO)
	match answer:
		"parry":
			Combat.evaluate_parry(game, null, 0)
		"shot":
			if game.has_method("_sound_at"):
				game._sound_at("hit", REACH_FX, 1.1)
			if _fx_on(game) and game.has_method("_spell_impact"):
				game._spell_impact(REACH_FX, Color("ffd875"))
		"sidestep":
			if _fx_on(game) and game.has_method("_spell_impact"):
				game._spell_impact(REACH_FX + Vector3(0.9, 0.0, 0.0), Color("ffd875"))


# Opens the existing postern shortcut of the district still holding the second
# thorn. No new geometry, no new state key beyond theirs.
static func _open_shortcut(game, st: Dictionary) -> bool:
	if bool(st.get("keep_done", false)) and not bool(st.get("barrow_done", false)):
		if bool(st.get("barrow_shortcut", false)):
			return false
		st["barrow_shortcut"] = true
		var rtb := Barrow.runtime(game)
		if not rtb.is_empty():
			Barrow._sync(game, st, rtb)
		if game.has_method("_objective"):
			game._objective()
		if game.has_method("_sound_at"):
			game._sound_at("iron_release", Barrow.POSTERN_OUT + Vector3.UP * 1.2, 0.85)
		if game.has_method("_message"):
			game._message("THE BARROW POSTERN STANDS OPEN", 3.0)
		return true
	if bool(st.get("barrow_done", false)) and not bool(st.get("keep_done", false)):
		if bool(st.get("keep_postern", false)):
			return false
		st["keep_postern"] = true
		var rtk := Keep.runtime(game)
		if not rtk.is_empty():
			Keep._sync(st, rtk)
		if game.has_method("_objective"):
			game._objective()
		if game.has_method("_sound_at"):
			game._sound_at("iron_release", Keep.POSTERN_GATE + Vector3.UP * 0.6, 0.85)
		if game.has_method("_message"):
			game._message("THE KEEP POSTERN GATE RISES", 3.0)
		return true
	return false


# =============================================================================
# The habit: a raised left hand to the empty road, repeated. Answer once.
# =============================================================================

static func _habit(st: Dictionary, rt: Dictionary, dt: float, boss: CharacterBody3D) -> void:
	rt.habit_t = float(rt.habit_t) + dt
	var t := fmod(float(rt.habit_t), HABIT_PERIOD)
	var k := 0.0
	if t < HABIT_RAISE:
		k = smoothstep(0.0, HABIT_RAISE, t)
	elif t < HABIT_HOLD_END:
		k = 1.0
	elif t < HABIT_LOWER_END:
		k = 1.0 - smoothstep(HABIT_HOLD_END, HABIT_LOWER_END, t)
	var replying := false
	if float(rt.habit_reply) > 0.0:
		rt.habit_reply = maxf(0.0, float(rt.habit_reply) - dt)
		k = 1.0
		replying = true
	Duel.Fighter.change(boss, 1 if k > .5 else 0)
	var limbs := _limbs(boss)
	var arm: Variant = limbs.get("arm")
	if is_instance_valid(arm):
		(arm as Node3D).rotation.x = lerpf((arm as Node3D).rotation.x, HABIT_ARM * k, minf(1.0, dt * 10.0))
	var head: Variant = limbs.get("head")
	if is_instance_valid(head):
		(head as Node3D).rotation.x = lerpf((head as Node3D).rotation.x, 0.16 if replying else 0.0, minf(1.0, dt * 8.0))


static func _answer_habit(st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("habit_answered", false)):
		return
	st["habit_answered"] = true
	rt.habit_reply = HABIT_REPLY


# =============================================================================
# Interaction
# =============================================================================

static func _context(p: Vector3, st: Dictionary) -> bool:
	if _gate_open(st):
		return p.z > OPEN_ENGAGE_Z_MIN and p.z < THRESHOLD_Z_MAX and absf(p.x) <= THRESHOLD_X
	return Vector2(p.x - VIEW_STAND.x, p.z - VIEW_STAND.z).length() <= VIEW_R and p.z > Oath.GATE.z - 0.4


static func _engaged(st: Dictionary, p: Vector3) -> bool:
	if _gate_open(st):
		return p.z > OPEN_ENGAGE_Z_MIN and p.z < OPEN_ENGAGE_Z_MAX and absf(p.x) <= OPEN_ENGAGE_X
	return Vector2(p.x - VIEW_STAND.x, p.z - VIEW_STAND.z).length() <= ENGAGE_R and p.z > Oath.GATE.z - 0.4


static func interact(game, use := false) -> String:
	if game == null or not is_instance_valid(game) or str(game.chapter_id) != CHAPTER:
		return ""
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var pl: Variant = game.get("player")
	if not (pl is Node3D) or not is_instance_valid(pl):
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	_reconcile(st)
	if bool(st.get("duel_done", false)) or bool(st.get("duel_active", false)):
		return ""
	var p: Vector3 = (pl as Node3D).global_position
	if Duel._player_inside_arena(p):
		return ""
	if not _context(p, st):
		return ""
	if _boss(game) == null:
		return ""
	if str(rt.phase) != "idle":
		# Something is already playing out; pressing E must not restart it.
		return ""
	var prompt := ""
	var action := ""
	var gate_open := _gate_open(st)
	if not gate_open:
		var move := _taken_move(st)
		var seen: Variant = st.get("lesson_seen", [])
		if move != "" and not (seen is Array and (seen as Array).has(move)):
			prompt = "[ E ] WATCH THE KNIGHT"
			action = "watch"
		elif move != "" and not bool(st.get("lesson_answered", false)):
			prompt = "[ E ] FACE THE KNIGHT'S REACH"
			action = "reach"
	else:
		var unseen := _unseen(st)
		if not unseen.is_empty():
			prompt = "[ E ] WATCH THE KNIGHT"
			action = "watch"
	if prompt == "" and bool(rt.held) and not bool(st.get("habit_answered", false)):
		prompt = "[ E ] RAISE YOUR HAND"
		action = "habit"
	if prompt == "":
		return ""
	if use:
		match action:
			"watch":
				var unseen := _unseen(st)
				if not unseen.is_empty():
					_begin_demo(game, st, rt, str(unseen[0]))
			"reach":
				rt.phase = "pause"
				rt.pause_after = "reach"
				rt.t = REACH_LEAD
			"habit":
				_answer_habit(st, rt)
		return ""
	return prompt
