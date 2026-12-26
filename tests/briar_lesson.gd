extends SceneTree

## Chapter XVII, The Crown of Briars: the optional lesson behind the hedge.
## Runs the real assembled chapter through its own callbacks and the real
## player input path (walking, game._use, game._attack).
##
##  1. Skip path: taking both thorns without watching leaves the duel exactly
##     as it was (sweep recovery, rest pose, slam ring, shockwave, start ground).
##  2. Iron first: answer the habit once, watch the changed sweep through the
##     gap (interruptible, committed once), miss the harmless reach (costs
##     nothing), then answer it by sidestep: the Barrow postern opens and the
##     sweep drags in the duel; an unwatched slam stays default. Reload keeps it.
##     The chapter ending carries the small echo of the answered habit.
##  3. Silver first: watch the changed slam (short ring, no follow-up), answer
##     by parry: the Keep postern rises and the north stair walks to the crown.
##     In the duel the slam's reach is short and its shockwave is missing; the
##     unwatched sweep stays default.
##  4. Shot answer at the right beat opens the way; an early shot does not.
##     An old save without the lesson keys loads safely and plays default.

const Lesson = preload("res://scripts/chapters/briar_lesson.gd")
const Duel = preload("res://scripts/chapters/briar_duel.gd")
const Keep = preload("res://scripts/chapters/briar_keep.gd")
const Barrow = preload("res://scripts/chapters/briar_barrow.gd")
const B = preload("res://scripts/chapters/chapter_17_briars.gd")
const Save = preload("res://scripts/save_system.gd")
const L = preload("res://scripts/level_builder.gd")

const DT := 1.0 / 60.0
const CH := "ch17_briars"
const ECHO := "I raised my hand to the empty road before I left."

var game
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("BRIAR LESSON TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("BRIAR LESSON FAIL: ", msg)


func _boss() -> CharacterBody3D:
	if not game.level_root.has_meta("briar_duel_boss"):
		return null
	var ref: Variant = game.level_root.get_meta("briar_duel_boss")
	return ref as CharacterBody3D if is_instance_valid(ref) else null


func _fresh() -> Dictionary:
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.hp = game.max_hp
	game.hurt_cooldown = 0.0
	game._load_chapter(CH, true, false)
	await physics_frame
	await physics_frame
	game.player.velocity = Vector3.ZERO
	return game._state()


func _at(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.08 if pos.y < 0.5 else pos.y, pos.z)
	game.player.velocity = Vector3.ZERO


func _place_boss(boss_pos: Vector3, player_pos: Vector3) -> void:
	var boss := _boss()
	boss.global_position = boss_pos
	boss.rotation.y = PI
	boss.velocity = Vector3.ZERO
	game.player.global_position = player_pos
	game.player.velocity = Vector3.ZERO


func _step_secs(seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		game._update_puzzles(DT)


func _step_until(pred: Callable, max_secs: float) -> float:
	var frames := int(ceil(max_secs / DT)) + 1
	for i in frames:
		if bool(pred.call()):
			return float(i) * DT
		game._update_puzzles(DT)
	return -1.0 if not bool(pred.call()) else float(frames) * DT


func _walk(to: Vector3, max_secs := 4.0) -> bool:
	var body: CharacterBody3D = game.player
	for _i in int(max_secs / DT):
		var d := Vector3(to.x - body.global_position.x, 0.0, to.z - body.global_position.z)
		if d.length() < 0.22:
			body.velocity = Vector3.ZERO
			return true
		var v := d.normalized() * 7.0
		body.velocity.x = v.x
		body.velocity.z = v.z
		body.velocity.y = body.velocity.y - 18.0 * DT if not body.is_on_floor() else -0.5
		body.move_and_slide()
		game._update_puzzles(DT)
		await physics_frame
	body.velocity = Vector3.ZERO
	return false


func _can_walk(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.4
	s.height = 1.7
	q.shape = s
	q.transform = Transform3D(Basis(), from)
	q.motion = to - from
	q.collision_mask = L.LAYER_WORLD
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= 1.0


func _prompt() -> String:
	game._update_prompt()
	return str(game.labels.prompt.text)


func _take_thorn(pos: Vector3) -> void:
	_at(pos)
	game._update_prompt()
	game._use()
	game._update_puzzles(DT)


func _entry(id: String) -> String:
	for e in game.journal_entries:
		if str(e.get("id", "")) == id:
			return str(e.get("body", ""))
	return ""


func _waves() -> int:
	var n := 0
	for child in game.level_root.get_children():
		if String(child.name).contains("expanding_magic_wave"):
			n += 1
	return n


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.set_physics_process(false)

	await _skip_path()
	await _iron_path()
	await _silver_path()
	await _open_gate_demo()
	await _shot_and_old_save()

	game.audio_3d.stop_all()
	for _i in 4:
		await process_frame
	game.free()
	await process_frame
	if failures.is_empty():
		print("BRIAR LESSON PASS: skip default, habit once, gap demo, miss/sidestep/parry/shot mastery, both posterns, duel effects, reload, echo, old save")
		quit(0)
	else:
		printerr("BRIAR LESSON FAILED (%d)" % failures.size())
		quit(1)


# --------------------------------------------------------------------------
# 1. Skipping the lesson leaves the default run and duel exactly as they were.
# --------------------------------------------------------------------------
func _skip_path() -> void:
	var st := await _fresh()
	_check(st.get("lesson_seen") is Array and st.lesson_seen.is_empty(), "lesson_seen starts empty")
	_check(st.get("lesson_answered", null) == false, "lesson_answered starts false")
	_check(st.get("thorn_moves") is Array and st.thorn_moves.is_empty(), "thorn_moves starts empty")
	_check(st.get("habit_answered", null) == false, "habit_answered starts false")
	var boss := _boss()
	_check(boss != null, "the knight exists behind the hedge")
	_check(boss != null and boss.global_position.distance_to(Lesson.KNIGHT_POS) < 0.05, "he waits just behind the closed hedge")
	_check(boss != null and not game.enemies.has(boss), "the waiting knight is dormant and untouchable")

	# Real route to the gap and the gate stays solid.
	_check(_can_walk(Vector3(0.0, 1.0, -8.0), Vector3(-1.8, 1.0, -13.0)), "hub route toward the gap is clear")
	_check(_can_walk(Vector3(-1.8, 1.0, -13.0), Vector3(-1.8, 1.0, -15.9)), "standing spot in front of the gap is clear")
	_check(not _can_walk(Vector3(-1.8, 1.0, -15.5), Vector3(-1.8, 1.0, -18.5)), "the gapped leaf stays solid")
	_at(Vector3(0.0, 0.0, -15.0))
	_check(_prompt().contains("SOCKETS"), "existing gate status prompt still shows at the gate centre")

	# Take both thorns without watching anything.
	await _take_thorn(Keep.IRON_THORN + Vector3(0.0, 0.0, 1.5))
	_check(bool(st.keep_done), "iron thorn taken")
	await _take_thorn(Barrow.THORN_USE)
	_check(bool(st.barrow_done), "silver thorn taken")
	_step_secs(0.1)
	_check(st.thorn_moves.has("sweep") and st.thorn_moves.has("slam"), "carried thorns record their moves")
	_check(st.lesson_seen.is_empty(), "skipping leaves lesson_seen empty")
	_check(not st.lesson_answered and not bool(st.barrow_shortcut) and not bool(st.keep_postern), "no mastery and no shortcut while skipped")
	_check(not Duel.lesson_active(st, "sweep") and not Duel.lesson_active(st, "slam"), "no duel move is changed while skipped")

	# The hedge opens; walk from the hub through it and into the ring.
	_step_secs(5.0)  # The run back from the far thorn takes longer than his walk home.
	_at(Vector3(0.0, 0.0, -11.0))
	_check(await _walk(Vector3(0.0, 0.0, -19.5), 3.0), "walked through the opened hedge into the ring")
	_step_secs(0.1)
	boss = _boss()
	_check(boss != null and game.enemies.has(boss) and game.boss == boss, "the knight wakes in the ring")
	_check(boss != null and boss.global_position.distance_to(Duel.BOSS_HOME) < 0.05, "he wakes at his own ground, not the hedge")

	# Sweep: old recovery, old rest pose.
	_place_boss(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -42.0))
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.parry_active_timer = 0.0
	boss = _boss()
	boss.set_meta("stagger", 0.0)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "sweep")
	boss.set_meta("duel_timer", 0.01)
	game._update_puzzles(DT)
	_check(str(boss.get_meta("duel_state")) == "recover", "default sweep enters recovery")
	_check(absf(float(boss.get_meta("duel_timer")) - Duel.SWEEP_RECOVER) < 0.05, "default sweep recovery unchanged (%.2f)" % float(boss.get_meta("duel_timer")))
	var pivot: Node3D = boss.get_meta("sword_pivot")
	_step_secs(0.4)
	_check(pivot.rotation.x > -0.5, "default sweep rests, no drag pose (x %.2f)" % pivot.rotation.x)
	# Let him settle back to idle before the next probe.
	_step_secs(1.2)

	# Slam: full ring and shockwave follow-up.
	_place_boss(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -42.0))
	game.hp = 100
	game.hurt_cooldown = 0.0
	boss = _boss()
	boss.set_meta("stagger", 0.0)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "slam")
	boss.set_meta("duel_timer", 0.01)
	game._update_puzzles(DT)
	var ring: MeshInstance3D = boss.get_meta("duel_slam")
	_check(ring != null and ring.visible, "default slam shows its ring")
	_check(absf((ring.mesh as TorusMesh).outer_radius - (Duel.SLAM_REACH + 0.1)) < 0.01, "default slam ring keeps full reach")
	var waves0 := _waves()
	_step_secs(1.0)
	_check(_waves() > waves0, "default slam keeps its shockwave follow-up")
	_check(game.hp < 100, "default slam hits at full reach")


# --------------------------------------------------------------------------
# 2. Iron first: habit, sweep through the gap, miss, sidestep, Barrow postern.
# --------------------------------------------------------------------------
func _iron_path() -> void:
	var st := await _fresh()
	# Walk to the gap and answer the habit once.
	_at(Vector3(0.0, 0.0, -10.0))
	_check(await _walk(Lesson.VIEW_STAND, 3.0), "walked to the gap")
	_check(_prompt() == "[ E ] RAISE YOUR HAND", "habit prompt at the gap: " + _prompt())
	game._use()
	_check(bool(st.habit_answered), "answering the raised hand sets habit_answered")
	_step_secs(0.2)
	var after_habit := _prompt()
	_check(not after_habit.contains("RAISE"), "habit is offered only once")
	_check(after_habit.contains("SOCKETS"), "gate status returns after the habit: " + after_habit)
	game._use()
	_check(bool(st.habit_answered) and not bool(st.lesson_answered) and st.lesson_seen.is_empty(), "a second press changes nothing")

	# Take the Iron Thorn and return to the gap.
	await _take_thorn(Keep.IRON_THORN + Vector3(0.0, 0.0, 1.5))
	_check(bool(st.keep_done), "iron thorn taken")
	_check(st.thorn_moves.has("sweep"), "iron thorn records sweep")
	_check(st.lesson_seen.is_empty(), "nothing watched yet")
	_at(Vector3(-1.8, 0.0, -12.5))
	_check(await _walk(Lesson.VIEW_STAND, 3.0), "walked back to the gap with the thorn")
	_check(_prompt() == "[ E ] WATCH THE KNIGHT", "watch prompt with the iron thorn: " + _prompt())

	# Watch the demonstration. A second press must not restart it.
	game._use()
	var rt: Dictionary = Lesson.runtime(game)
	_check(str(rt.phase) == "demo" and str(rt.move) == "sweep", "sweep demo starts")
	var boss := _boss()
	_check(boss != null and boss.global_position.distance_to(Lesson.KNIGHT_POS) < 0.05, "the knight stands at the gap")
	var pivot: Node3D = boss.get_meta("sword_pivot")
	_step_secs(0.35)
	_check(pivot.rotation.x < -0.4, "sweep windup uses the duel's raise pose (x %.2f)" % pivot.rotation.x)
	var mid_t := float(rt.t)
	_check(not _prompt().begins_with("[ E ] WATCH"), "no watch prompt while he plays out the move")
	game._use()
	_check(str(rt.phase) == "demo" and float(rt.t) >= mid_t, "pressing E again does not restart the move")
	_check(st.lesson_seen.is_empty(), "the demonstration commits only when it finishes")
	var watched_rest := await _step_until(func() -> bool: return st.lesson_seen.has("sweep"), 5.0)
	_check(watched_rest >= 0.0, "sweep demonstration completes")
	var watched_total := 0.35 + watched_rest
	var sweep_total: float = Duel.SWEEP_WINDUP + Duel.sweep_recover(true, 0) + Lesson.SETTLE
	_check(absf(watched_total - sweep_total) < 0.25, "sweep demo runs the duel's changed timing with drag recovery (%.2f vs %.2f)" % [watched_total, sweep_total])
	_check(st.lesson_seen == ["sweep"], "only the watched sweep is recorded")
	_check(not st.lesson_answered and not bool(st.barrow_shortcut), "watching alone opens nothing")

	# First reach: stand in the lane, do nothing. It is harmless and commits nothing.
	var reached := await _step_until(func() -> bool: return str(rt.phase) == "reach", 3.0)
	_check(reached >= 0.0 and str(rt.move) == "sweep", "a harmless sweep reach follows the demo")
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.parry_active_timer = 0.0
	var missed := await _step_until(func() -> bool: return str(rt.phase) == "pause", 5.0)
	_check(missed >= 0.0, "an unanswered reach plays out and resets")
	_check(game.hp == 100, "the reach-through never hurts")
	_check(not bool(st.lesson_answered) and st.lesson_seen == ["sweep"], "a miss costs nothing")
	_check(not bool(st.barrow_shortcut) and not bool(st.keep_postern), "no shortcut on a miss")

	# Second reach: sidestep out of the lane before the beat.
	reached = await _step_until(func() -> bool: return str(rt.phase) == "reach", 2.5)
	_check(reached >= 0.0, "a second reach is offered")
	await _walk(Vector3(-3.4, 0.0, -16.1), 1.0)
	_check(absf(game.player.global_position.x - Lesson.VIEW_STAND.x) > Lesson.SWEEP_ZONE_HALF, "stepped out of the sweep lane")
	var answered := await _step_until(func() -> bool: return str(rt.phase) == "answered", 2.0)
	_check(answered >= 0.0, "sidestep answers the sweep at the beat")
	_check(bool(st.lesson_answered), "mastery is committed")
	_check(bool(st.barrow_shortcut), "the Barrow postern opens as the shorter second fetch")
	_check(not bool(st.keep_postern), "the Keep postern is not touched")
	var br: Dictionary = Barrow.runtime(game)
	var sgate: StaticBody3D = br.get("shortcut_gate")
	_check(sgate != null and sgate.collision_layer == 0 and not sgate.visible, "the Barrow postern stands open")
	_check(is_instance_valid(br.get("shortcut_label")) and str((br.get("shortcut_label") as Label3D).text).contains("OPEN"), "the Barrow postern label reads open")
	_check(_can_walk(Vector3(36.6, 1.0, -7.5), Vector3(39.6, 1.0, -7.5)), "the opened Barrow postern can be walked through")
	_check(str(Barrow.guide(st).text).contains("SILVER THORN"), "the barrow guide now points straight at the Silver Thorn")
	_check(not bool(st.barrow_gate_open) and not bool(st.barrow_crypt), "existing barrow routes and state are untouched")
	_check(st.lesson_seen == ["sweep"], "lesson_seen is not duplicated by answering")

	# Reload at the gap: committed state and opened postern come back, no replay.
	_check(Save.write_save(game, true), "checkpoint written at the gap")
	game._load_game(true)
	await physics_frame
	await physics_frame
	var st2: Dictionary = game._state()
	_check(st2.lesson_seen == ["sweep"] and bool(st2.lesson_answered) and bool(st2.habit_answered), "lesson state survives the checkpoint")
	_check(bool(st2.barrow_shortcut) and (Barrow.runtime(game).shortcut_gate as StaticBody3D).collision_layer == 0, "the opened postern is rebuilt from the save")
	_at(Lesson.VIEW_STAND)
	_check(not _prompt().contains("WATCH") and not _prompt().contains("REACH"), "a reloaded answered lesson offers no replay")
	_check(_prompt().contains("IRON SET"), "gate status shows the iron socket set: " + _prompt())
	var json: Dictionary = JSON.parse_string(JSON.stringify(st2))
	_check(json.get("lesson_seen") is Array and json.get("thorn_moves") is Array and json.get("lesson_answered") is bool and json.get("habit_answered") is bool, "lesson state is JSON-safe")

	# Take the Silver Thorn but skip the open-gate slam demo: sweep changed, slam default.
	await _take_thorn(Barrow.THORN_USE)
	_check(bool(st2.barrow_done), "silver thorn taken")
	_check(str(st2.barrow_method) == "postern", "entering by the open postern records the postern telling (got '%s')" % str(st2.barrow_method))
	_check(_entry("barrow_thorn_taken").contains("postern") and not _entry("barrow_thorn_taken").contains("wind-vane"), "the Silver Thorn journal matches the way actually taken")
	_check(st2.thorn_moves.has("sweep") and st2.thorn_moves.has("slam"), "both thorn moves recorded")
	_check(st2.lesson_seen == ["sweep"], "slam was not watched")
	_step_secs(5.0)  # The run back from the far thorn takes longer than his walk home.
	_at(Vector3(0.0, 0.0, -11.0))
	_check(await _walk(Vector3(0.0, 0.0, -19.5), 3.0), "walked through the open hedge")
	_step_secs(0.1)
	boss = _boss()
	_check(boss != null and game.enemies.has(boss), "the knight wakes")
	_check(boss != null and boss.global_position.distance_to(Duel.BOSS_HOME) < 0.05, "the knight wakes at his own ground")
	_check(Duel.lesson_active(st2, "sweep") and not Duel.lesson_active(st2, "slam"), "only the watched sweep is changed")

	# Changed sweep: longer recovery with the dragging blade.
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.parry_active_timer = 0.0
	_place_boss(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -42.0))
	boss = _boss()
	boss.set_meta("stagger", 0.0)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "sweep")
	boss.set_meta("duel_timer", 0.01)
	game._update_puzzles(DT)
	_check(str(boss.get_meta("duel_state")) == "recover", "changed sweep enters recovery")
	_check(absf(float(boss.get_meta("duel_timer")) - Duel.sweep_recover(true, 0)) < 0.05, "changed sweep recovery is longer (%.2f)" % float(boss.get_meta("duel_timer")))
	pivot = boss.get_meta("sword_pivot")
	_step_secs(0.5)
	_check(pivot.rotation.x < -1.5, "changed sweep drags the blade low (x %.2f)" % pivot.rotation.x)
	_step_secs(1.0)
	_check(str(boss.get_meta("duel_state")) == "recover", "changed sweep is still open 1.5 s after the beat")
	_step_secs(1.0)
	_check(str(boss.get_meta("duel_state")) != "recover" or str(boss.get_meta("duel_attack")) != "sweep" or float(boss.get_meta("duel_timer")) < 0.1, "changed sweep eventually recovers")

	# Unwatched slam stays default.
	game.hp = 100
	game.hurt_cooldown = 0.0
	_place_boss(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -42.0))
	boss = _boss()
	boss.set_meta("stagger", 0.0)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "slam")
	boss.set_meta("duel_timer", 0.01)
	game._update_puzzles(DT)
	var ring: MeshInstance3D = boss.get_meta("duel_slam")
	_check(absf((ring.mesh as TorusMesh).outer_radius - (Duel.SLAM_REACH + 0.1)) < 0.01, "unwatched slam keeps its full ring")
	var waves0 := _waves()
	_step_secs(1.0)
	_check(_waves() > waves0, "unwatched slam keeps its shockwave follow-up")

	# The answered habit echoes once at the end of the chapter.
	game.hp = 100
	game.hurt_cooldown = 0.0
	game._damage_enemy(boss, 9999)
	_step_secs(0.15)
	_check(bool(st2.duel_done), "duel ends")
	_at(B.PARTS.oath.PLANT)
	game._update_prompt()
	game._use()
	_check(not bool(st2.briars_done), "first press only arms the choice")
	game._use()
	_check(bool(st2.briars_done) and str(st2.briars_choice) == "plant", "crown planted")
	_check(_entry("briars_end").contains(ECHO), "ending echoes the answered raised hand")


# --------------------------------------------------------------------------
# 3. Silver first: slam demo, parry mastery, Keep postern and north stair.
# --------------------------------------------------------------------------
func _silver_path() -> void:
	var st := await _fresh()
	await _take_thorn(Barrow.THORN_USE)
	_check(bool(st.barrow_done), "silver thorn taken first")
	_check(st.thorn_moves.has("slam") and not st.thorn_moves.has("sweep"), "silver thorn records slam only")
	_at(Vector3(-1.8, 0.0, -12.5))
	_check(await _walk(Lesson.VIEW_STAND, 3.0), "walked to the gap with the silver thorn")
	_check(_prompt() == "[ E ] WATCH THE KNIGHT", "watch prompt with the silver thorn: " + _prompt())
	game._use()
	var rt: Dictionary = Lesson.runtime(game)
	_check(str(rt.phase) == "demo" and str(rt.move) == "slam", "slam demo starts")
	_step_secs(0.3)
	var boss := _boss()
	var ring: MeshInstance3D = boss.get_meta("duel_slam")
	_check(ring != null and ring.visible, "slam demo shows the ground ring")
	_check(absf((ring.mesh as TorusMesh).outer_radius - (Duel.SLAM_REACH_THORN + 0.1)) < 0.01, "slam demo shows the short reach ring")
	_check(Vector2(rt.target.x - Lesson.KNIGHT_POS.x, rt.target.z - Lesson.KNIGHT_POS.z).length() > 2.9, "slam target is out in front of the knight")
	var seen_rest := await _step_until(func() -> bool: return st.lesson_seen.has("slam"), 5.0)
	_check(seen_rest >= 0.0, "slam demo completes")
	var slam_total: float = Duel.SLAM_WINDUP + Duel.SLAM_HOLD + 0.1 + Duel.SLAM_RECOVER + Lesson.SETTLE
	_check(absf((0.3 + seen_rest) - slam_total) < 0.3, "slam demo runs the duel's real timing (%.2f vs %.2f)" % [0.3 + seen_rest, slam_total])
	_check(_waves() == 0, "the thorn-changed slam shows no shockwave follow-up")
	_check(st.lesson_seen == ["slam"], "slam recorded once")

	# Reach: parry at the beat.
	var reached := await _step_until(func() -> bool: return str(rt.phase) == "reach", 3.0)
	_check(reached >= 0.0 and str(rt.move) == "slam", "slam reach-through follows the demo")
	game.hp = 100
	game.hurt_cooldown = 0.0
	var beat: float = Duel.SLAM_WINDUP + Duel.SLAM_HOLD
	var pre := await _step_until(func() -> bool: return float(rt.t) >= beat - 0.12, 3.0)
	_check(pre >= 0.0, "slam windup and hold before the beat")
	game.parry_cooldown = 0.0
	game.parry_active_timer = 0.0
	game._start_parry()
	_check(game.parry_active_timer > 0.0, "parry stance raised before the beat")
	var answered := await _step_until(func() -> bool: return str(rt.phase) == "answered", 1.0)
	_check(answered >= 0.0, "parry answers the slam reach at the beat")
	_check(bool(st.lesson_answered) and bool(st.keep_postern), "parry mastery opens the Keep postern")
	_check(not bool(st.barrow_shortcut), "the Barrow postern is not touched")
	_check(game.hp == 100, "parrying the reach-through costs no health")
	var kr: Dictionary = Keep.runtime(game)
	var gate: StaticBody3D = kr.get("portcullis")
	_check(gate != null and gate.collision_layer == 0 and gate.position.y > 11.0, "the Keep portcullis stands raised")
	_check(Keep.guide(st).target == Keep.STAIR_P2_B and str(Keep.guide(st).text).contains("NORTH"), "Keep guide points at the north stair")
	_check(str(Keep.guide(st).text).length() <= 42, "Keep guide line fits")

	# Walk the north stair from the court to the crown through the raised gate.
	_at(Vector3(-28.5, 0.0, -16.0))
	_check(await _walk(Vector3(-52.0, 0.0, -16.0), 7.0), "north stair walkable through the raised portcullis")
	var pos: Vector3 = game.player.global_position
	_check(absf(pos.y - Keep.CROWN_Y) < 0.6 and pos.x < -50.5, "reached the crown by the north stair (%s)" % str(pos))
	_at(Keep.IRON_THORN + Vector3(0.0, 0.0, 1.5))
	game._update_prompt()
	game._use()
	_check(bool(st.keep_done), "iron thorn taken at the crown")
	_check(_entry("keep_thorn").contains("already stands open") and not _entry("keep_thorn").contains("is shut"), "the Iron Thorn journal knows the postern was already open")
	_check(st.lesson_seen == ["slam"], "sweep still unwatched")

	# Skip the open-gate sweep demo: enter the ring; only slam is changed.
	_step_secs(0.2)
	_at(Vector3(0.0, 0.0, -11.0))
	_step_secs(5.0)
	_check(await _walk(Vector3(0.0, 0.0, -19.5), 3.0), "walked through the open hedge")
	_step_secs(0.1)
	boss = _boss()
	_check(boss != null and game.enemies.has(boss), "the knight wakes")
	_check(boss != null and boss.global_position.distance_to(Duel.BOSS_HOME) < 0.05, "the knight wakes at home ground")
	_check(Duel.lesson_active(st, "slam") and not Duel.lesson_active(st, "sweep"), "only the watched slam is changed")

	# Changed slam: short reach ring, no shockwave, misses a player at the old edge.
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.parry_active_timer = 0.0
	_place_boss(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -40.4))
	boss = _boss()
	boss.set_meta("stagger", 0.0)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "slam")
	boss.set_meta("duel_timer", 0.01)
	game._update_puzzles(DT)
	ring = boss.get_meta("duel_slam")
	_check(ring != null and ring.visible, "changed slam shows its ring")
	_check(absf((ring.mesh as TorusMesh).outer_radius - (Duel.SLAM_REACH_THORN + 0.1)) < 0.01, "changed slam ring is short in the duel")
	var waves0 := _waves()
	_step_secs(1.0)
	_check(_waves() == waves0, "changed slam does not send the shockwave follow-up")
	_check(game.hp == 100, "changed slam falls short at 2.6 m from its target")
	# Inside the short reach it still lands.
	game.hp = 100
	game.hurt_cooldown = 0.0
	_place_boss(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -42.0))
	boss = _boss()
	boss.set_meta("stagger", 0.0)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "slam")
	boss.set_meta("duel_timer", 0.01)
	game._update_puzzles(DT)
	_step_secs(1.0)
	_check(game.hp < 100, "changed slam still lands inside its short reach")

	# Unwatched sweep stays default.
	game.hp = 100
	game.hurt_cooldown = 0.0
	_place_boss(Vector3(0.0, 0.0, -46.0), Vector3(0.0, 0.0, -42.0))
	boss = _boss()
	boss.set_meta("stagger", 0.0)
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", "sweep")
	boss.set_meta("duel_timer", 0.01)
	game._update_puzzles(DT)
	_check(absf(float(boss.get_meta("duel_timer")) - Duel.SWEEP_RECOVER) < 0.05, "unwatched sweep keeps its old recovery")


# --------------------------------------------------------------------------
# 4. Taking both thorns without a closed-gate lesson: the open gate shows both
#    moves before the ring, and they are changed once watched.
# --------------------------------------------------------------------------
func _open_gate_demo() -> void:
	var st := await _fresh()
	await _take_thorn(Keep.IRON_THORN + Vector3(0.0, 0.0, 1.5))
	await _take_thorn(Barrow.THORN_USE)
	_check(bool(st.keep_done) and bool(st.barrow_done), "both thorns taken without watching")
	_check(st.lesson_seen.is_empty() and st.thorn_moves.has("sweep") and st.thorn_moves.has("slam"), "both moves carried, none seen")
	_step_secs(5.0)
	_check(_boss().global_position.distance_to(Duel.BOSS_HOME) < 0.05, "he is on his own ground when the gate stands open")
	_at(Vector3(0.0, 0.0, -16.2))
	_check(_prompt() == "[ E ] WATCH THE KNIGHT", "open gate offers the unseen moves: " + _prompt())
	game._use()
	var rt: Dictionary = Lesson.runtime(game)
	_check(str(rt.phase) == "demo" and str(rt.move) == "sweep", "open gate shows sweep first")
	var boss := _boss()
	# He walks out: no frame moves him further than a stride.
	var stride := 0.0
	for _i in 240:
		var before := boss.global_position
		game._update_puzzles(DT)
		stride = maxf(stride, before.distance_to(boss.global_position))
	_check(stride > 0.05 and stride < 0.15, "he walks to the showing place and never jumps (largest step %.2f)" % stride)
	_check(boss.global_position.distance_to(Lesson.OPEN_POS) < 0.05, "he stops short of the gate to show the move")
	var first := await _step_until(func() -> bool: return st.lesson_seen.has("sweep"), 5.0)
	_check(first >= 0.0, "sweep finishes at the open gate")
	_check(not st.lesson_seen.has("slam"), "second move waits its turn")
	_check(not _prompt().begins_with("[ E ]"), "no prompt while the open-gate chain runs")
	var second := await _step_until(func() -> bool: return st.lesson_seen.has("slam"), 6.0)
	_check(second >= 0.0, "slam follows the sweep at the open gate")
	_check(st.lesson_seen == ["sweep", "slam"], "both moves seen once each")
	_step_secs(0.1)
	_check(not bool(rt.held), "the knight is released once nothing is left to show")
	# He withdraws into the ring; entering early still wakes him at his own ground.
	boss = _boss()
	_check(boss != null and game.enemies.has(boss) == false, "he is still dormant while the player stays south of the ring")
	_at(Vector3(0.0, 0.0, -14.5))
	var left_at: Vector3 = boss.global_position
	_check(await _walk(Vector3(0.0, 0.0, -19.5), 3.0), "walked into the ring after watching both")
	_step_secs(0.1)
	boss = _boss()
	_check(boss != null and game.enemies.has(boss) and game.boss == boss, "the knight wakes after the open-gate demos")
	_check(boss != null and boss.global_position.distance_to(left_at) < 8.0 and boss.global_position.z < -26.0, "going in early starts the duel where he stands, with no jump home")
	_check(Duel.lesson_active(st, "sweep") and Duel.lesson_active(st, "slam"), "both watched moves are changed in the duel")


# --------------------------------------------------------------------------
# 5. Shot answer at the beat, early shot ignored, old save without keys.
# --------------------------------------------------------------------------
func _shot_and_old_save() -> void:
	var st := await _fresh()
	# An old save carrying none of the lesson keys restores safely to defaults.
	var legacy := Save.serialize_game(game)
	for key in ["lesson_seen", "lesson_answered", "thorn_moves", "habit_answered"]:
		(legacy.level_states[CH] as Dictionary).erase(key)
	game._restore_game(legacy, "")
	await physics_frame
	await physics_frame
	st = game._state()
	_check(st.get("lesson_seen") is Array and st.lesson_seen.is_empty(), "old save fills lesson_seen")
	_check(st.get("lesson_answered", null) == false and st.get("habit_answered", null) == false, "old save fills answered flags")
	_check(st.get("thorn_moves") is Array and st.thorn_moves.is_empty(), "old save fills thorn_moves")

	# Take the Iron Thorn, watch the sweep for real.
	await _take_thorn(Keep.IRON_THORN + Vector3(0.0, 0.0, 1.5))
	_at(Vector3(-1.8, 0.0, -12.5))
	_check(await _walk(Lesson.VIEW_STAND, 3.0), "walked to the gap")
	game._use()
	_check(await _step_until(func() -> bool: return st.lesson_seen.has("sweep"), 5.0) >= 0.0, "sweep watched")
	var rt: Dictionary = Lesson.runtime(game)

	# First reach: fire far too early (outside the beat window). Not an answer.
	var reached := await _step_until(func() -> bool: return str(rt.phase) == "reach", 3.0)
	_check(reached >= 0.0, "reach offered for the shot test")
	_step_secs(DT)
	game.mode = 1
	game.green_mana = 60
	game.cooldown = 0.0
	game._attack()
	_check(game.bolts.size() > 0, "an arbalest bolt was loosed")
	game.bolts.clear()
	game.cooldown = 0.0
	var beat: float = Duel.SWEEP_WINDUP
	await _step_until(func() -> bool: return float(rt.t) > beat + 0.05, 2.0)
	_check(not bool(st.lesson_answered), "a shot long before the beat does not answer the reach")
	var missed := await _step_until(func() -> bool: return str(rt.phase) == "pause", 4.0)
	_check(missed >= 0.0, "early shot cycle plays out")

	# Second reach: shoot inside the beat window.
	reached = await _step_until(func() -> bool: return str(rt.phase) == "reach", 2.5)
	_check(reached >= 0.0, "second reach offered")
	await _step_until(func() -> bool: return float(rt.t) >= beat - 0.30, 2.0)
	game.mode = 1
	game.green_mana = 60
	game.cooldown = 0.0
	_step_secs(DT)
	game._attack()
	_check(game.bolts.size() > 0, "shot loosed in the beat window")
	var answered := await _step_until(func() -> bool: return str(rt.phase) == "answered", 1.2)
	_check(answered >= 0.0, "a shot at the right beat answers the reach")
	_check(bool(st.lesson_answered) and bool(st.barrow_shortcut), "shot mastery opens the shorter way")
	game.bolts.clear()
	game.mode = 0
	# Answered once: the lesson prompts are gone; only the un-answered habit remains once.
	_step_secs(1.5)
	_at(Lesson.VIEW_STAND)
	var final_prompt := _prompt()
	_check(not final_prompt.contains("WATCH") and not final_prompt.contains("REACH"), "no watch or reach prompt remains after mastery: " + final_prompt)
	_check(final_prompt == "[ E ] RAISE YOUR HAND", "the habit is still offered once at the gap: " + final_prompt)
	game._use()
	_check(bool(st.habit_answered), "the habit is answered once")
	game._update_prompt()
	_check(not str(game.labels.prompt.text).begins_with("[ E ]"), "no lesson prompt remains after the habit: " + str(game.labels.prompt.text))
	game._use()
	_check(bool(st.lesson_answered) and st.lesson_seen == ["sweep"], "state is unchanged by further presses")
