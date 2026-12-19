extends SceneTree

## Verifies realistic capsule walking through Chapter X:
## - Three Chapter IX Crown outcome openings (forgive / remember / hold)
## - Physical walk-through and [E] return via recessed to_parish alcove -> ch9_glass (0, 0.1, 42)
## - Full-width checkpoints along flanking lanes
## - Solid Sable Gate chokepoint + walkable central breach after portcullis settles
## - Sustain font, Grasp props, mana pickups, and player hazard damage

const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Glass = preload("res://scripts/chapters/chapter_9_glass.gd")

var game
var failures := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: %s" % msg)
	assert(ok, msg)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _walk_to(target_xz: Vector2, max_frames: int = 360, speed: float = 8.5, step_director: bool = false) -> bool:
	var p: CharacterBody3D = game.player
	for i in max_frames:
		await physics_frame
		var delta := Vector3(target_xz.x - p.position.x, 0.0, target_xz.y - p.position.z)
		if delta.length() < 0.18:
			return true
		p.velocity = delta.limit_length(speed / 60.0) * 60.0 + Vector3.DOWN * 0.4
		p.move_and_slide()
		if step_director:
			game.story_director.step_physics(1.0 / 60.0)
			if game.story_director.is_transitioning():
				return true
		game._update_puzzles(1.0 / 60.0)
	return false


func _complete_travel(expected_chapter: String) -> void:
	var d = game.story_director
	_check(d.is_transitioning(), "Expected StoryDirector to be transitioning to %s" % expected_chapter)
	d._process(0.21)
	await process_frame
	d._process(0.06)
	d._process(0.21)
	await physics_frame
	_check(game.chapter_id == expected_chapter and not d.is_transitioning(), "Expected arrival in %s, got %s" % [expected_chapter, game.chapter_id])


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)

	# 1. All three Crown outcomes produce distinct Breach opening journal & Sera dialogue
	var journals := {}
	var lines := {}
	for choice: String in ["forgive", "remember", "hold"]:
		game._init_level_states()
		game.story_flags.clear()
		game.journal_entries.clear()
		game.level_states["ch9_glass"]["crown_done"] = true
		game.level_states["ch9_glass"]["crown_choice"] = choice
		game._load_chapter("ch10_breach", true, false)
		await physics_frame
		var found_body := ""
		for entry: Dictionary in game.journal_entries:
			if str(entry.get("id", "")) == "breach_arrival":
				found_body = str(entry.get("body", ""))
		_check(not found_body.is_empty(), "Expected breach_arrival journal for choice=%s" % choice)
		journals[choice] = found_body
		lines[choice] = str(Breach._crown_opening(game).sera)
	_check(journals["forgive"] != journals["remember"], "forgive and remember journals must differ")
	_check(journals["forgive"] != journals["hold"], "forgive and hold journals must differ")
	_check(journals["remember"] != journals["hold"], "remember and hold journals must differ")
	_check(lines["forgive"] != lines["remember"] and lines["remember"] != lines["hold"], "Sera opening lines must reflect all three Crown choices")

	# 2. Physical walk-through return from X -> IX at safe south arrival (0, 0.1, 42)
	game.story_director.step_physics(0.85)
	var walked_to_return := await _walk_to(Vector2(0.0, 54.0), 240, 8.5, true)
	_check(walked_to_return and game.story_director.is_transitioning(), "Expected walking south across recessed return alcove to trigger to_parish")
	await _complete_travel("ch9_glass")
	_check(game.player.global_position.distance_to(Vector3(0.0, 0.1, 42.0)) < 0.25, "Expected safe south arrival near (0,0.1,42), got %s" % game.player.global_position)

	# 3. [E] return from X -> IX also works
	game._load_chapter("ch10_breach", true, false)
	await physics_frame
	game.story_director.step_physics(0.85)
	_check(await _walk_to(Vector2(0.0, 50.5), 180, 8.5, false), "Expected clear walk to return alcove threshold")
	var ret_prompt: String = Breach.interact(game, true)
	_check(ret_prompt.contains("GLASS PARISH"), "Expected return lift [E] prompt, got: %s" % ret_prompt)
	await _complete_travel("ch9_glass")
	_check(game.player.global_position.distance_to(Vector3(0.0, 0.1, 42.0)) < 0.25, "Expected [E] return to land at safe south arrival")

	# 4. Walkable course: flanking checkpoints, Sable Gate chokepoint, settled breach passage
	game._init_level_states()
	game.story_flags.clear()
	game._load_chapter("ch10_breach", true, false)
	await physics_frame
	var st: Dictionary = game._state()
	# Remove enemies for pure navigation/geometry walk verification
	for e in game.enemies.duplicate():
		e.queue_free()
	game.enemies.clear()
	game.boss = null
	await physics_frame

	# Walk along far-east flank (x = 10) across z = 30 -> full-width breach_gate checkpoint fires
	_check(await _walk_to(Vector2(10.0, 40.0)), "Expected clear walk to east lane")
	_check(await _walk_to(Vector2(10.0, 22.0)), "Expected clear walk north along east lane")
	_check(str(st.get("checkpoint_id", "")) == "breach_gate", "Expected full-width breach_gate checkpoint at x=10, got '%s'" % st.get("checkpoint_id", ""))

	# Attempting to walk straight north at x = 10 must be blocked by gate_baffle_e
	var flanked := await _walk_to(Vector2(10.0, 14.0), 120, 8.5, false)
	_check(not flanked and game.player.position.z > 18.8, "Expected Sable Gate baffle to block flanking at x=10, got z=%.2f" % game.player.position.z)

	# Walk to GATE_LEVER, drop portcullis, wait for it to settle
	_check(await _walk_to(Vector2(5.2, 26.0)), "Expected clear walk to gate lever")
	game._use()
	_check(st.gate_flooded, "Expected gate lever activation via game._use()")
	for i in 70:
		await physics_frame
		game._update_puzzles(1.0 / 60.0)

	# Side wing of settled portcullis must be solid
	_check(await _walk_to(Vector2(2.4, 20.5)), "Expected walk in front of portcullis wing")
	var through_wing := await _walk_to(Vector2(2.4, 15.5), 90, 8.5, false)
	_check(not through_wing and game.player.position.z > 17.8, "Expected solid portcullis wing to block at x=2.4, got z=%.2f" % game.player.position.z)

	# Center sheared breach (x = 0) must be cleanly walkable!
	_check(await _walk_to(Vector2(0.0, 20.5)), "Expected alignment with center breach")
	_check(await _walk_to(Vector2(0.0, 12.0)), "Expected clean walk through center portcullis breach")

	# Verify alchemical font, pickups, and Grasp blocks exist
	_check(game.fonts.size() >= 1, "Expected alchemical font in Breach")
	_check(game.pushable_blocks.size() >= 2, "Expected pushable/Grasp props in Breach")
	_check(game.pickups.size() >= 2, "Expected mana pickups in Breach")

	# Walk far-west flank (x = -10) across z = 2 -> full-width breach_foundry checkpoint fires
	_check(await _walk_to(Vector2(-10.0, 12.0)), "Expected walk to west courtyard near font")
	_check(await _walk_to(Vector2(-10.0, -4.0)), "Expected walk north across foundry threshold at x=-10")
	_check(str(st.get("checkpoint_id", "")) == "breach_foundry", "Expected full-width breach_foundry checkpoint at x=-10, got '%s'" % st.get("checkpoint_id", ""))

	# 5. Player hazard feedback on wall spikes and forge vents
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.player.position = Vector3(-13.3, 0.1, 26.0)
	await physics_frame
	game._update_puzzles(1.0 / 60.0)
	_check(game.hp < 100, "Expected wall spikes to damage player on contact")

	game.hp = 100
	game.hurt_cooldown = 0.0
	game.player.position = Vector3(-11.0, 0.1, -14.0)
	await physics_frame
	game._update_puzzles(1.0 / 60.0)
	_check(game.hp < 100, "Expected forge vent to damage player on contact")

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if failures == 0:
		print("BREACH WALK & RETURN PASS: 3 Crown openings, walk+E return to IX (0,0.1,42), full-width checkpoints, chokepoint, breach passage, hazards")
	quit(failures)
