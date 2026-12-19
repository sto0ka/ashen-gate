extends SceneTree
## The Glass Parish ↔ Breach boundary, walked with the real capsule, gravity
## and the story director's own crossing detection (no request_transition for
## the IX side). Covers: the Night Lift no longer leaks into Chapter X, the
## Breach gate is sealed until the Crown is settled, an old save at the former
## arrival point, IX→X→IX after each Crown choice, the return landing clear of
## both triggers, and the lift to VIII still working afterwards.
const Glass = preload("res://scripts/chapters/chapter_9_glass.gd")
const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Save = preload("res://scripts/save_system.gd")
const OLD_ARRIVAL := Vector3(0, .08, 43)
var game
var failures: Array[String] = []


func _initialize():
	create_timer(300).timeout.connect(func(): _finish(false, "timeout"))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		printerr("PARISH BREACH CHECK FAILED: ", what)


func _finish(ok: bool, why := "") -> void:
	if ok and failures.is_empty():
		print("PARISH BREACH PASS: lift no longer leaks into X, gate sealed before the Crown, old lift-side save, IX→X→IX after remember/forgive/hold, safe return landing, lift to VIII kept")
		quit(0)
	else:
		printerr("PARISH BREACH FAIL ", why, " ", failures)
		quit(1)


func _director():
	return game.story_director


## Walk on foot toward target with gravity. Returns "arrived", "travel" (a
## route fired) or "blocked".
func _walk(target: Vector3, ticks := 1200) -> String:
	var p: CharacterBody3D = game.player
	var still := 0
	var last := p.global_position
	for i in ticks:
		await physics_frame
		if _director().is_transitioning():
			return "travel"
		var offset := target - p.global_position
		offset.y = 0
		if offset.length() < .2:
			return "arrived"
		var fall := -.5 if p.is_on_floor() else p.velocity.y - 9.8 / 60.
		p.velocity = offset.normalized() * 5. + Vector3.UP * fall
		p.move_and_slide()
		# main.gd drives the director from its own physics step, which the
		# test disables; drive it here so crossings are detected as in play.
		game.story_director.step_physics(1. / 60.)
		if p.global_position.distance_to(last) < .004:
			still += 1
			if still > 40:
				printerr("blocked at ", p.global_position, " toward ", target)
				return "blocked"
		else:
			still = 0
		last = p.global_position
	return "blocked"


func _route(points: Array) -> String:
	for q: Vector3 in points:
		var r: String = await _walk(q)
		if r != "arrived":
			return r
	return "arrived"


func _settle(frames := 30) -> void:
	for i in frames:
		await physics_frame
		if not _director().is_transitioning():
			_director().step_physics(1. / 60.)
		await process_frame


func _await_chapter(dest: String) -> bool:
	for i in 900:
		await process_frame
		if game.chapter_id == dest and not _director().is_transitioning():
			await physics_frame
			return true
	return false


func _place(pos: Vector3, yaw := 0.) -> void:
	game.player.global_position = pos
	game.player.rotation.y = yaw
	game.player.velocity = Vector3.ZERO
	game.player.reset_physics_interpolation()


func _prompt() -> String:
	game._update_prompt()
	return str(game.labels.prompt.text)


# Street path from the south market to the Breach gate, round the plinth's west side.
const TO_GATE := [Vector3(0, 0, 30), Vector3(0, 0, -27), Vector3(-24, 0, -28), Vector3(-24, 0, -54.5)]


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	_check(str(Registry.CHAPTERS.ch9_glass.next_chapter) == "ch10_breach", "registry next_chapter not set")

	# --- Before the Crown: the Night Lift approach never leaks into X. -------
	game._load_chapter("ch9_glass", true, false)
	var st: Dictionary = game._state()
	await _settle()
	_check(not _director().request_transition("to_breach"), "Breach open before the Crown")
	_place(OLD_ARRIVAL)
	await _settle(10)
	_check(await _walk(Vector3(0, 0, 45.2)) == "arrived", "could not reach the lift prompt")
	_check(_prompt().contains("NIGHT LIFT"), "lift prompt missing")
	_check(await _walk(Vector3(0, 0, 30)) == "arrived" and game.chapter_id == "ch9_glass", "lift approach and turn back left the Parish")
	var r := await _route(TO_GATE)
	_check(r == "arrived", "path to the Breach gate: " + r)
	_check(_prompt().contains("SEALED"), "sealed gate prompt missing: " + _prompt())
	_check(Glass.guide(game, st).target != Glass.BREACH_EXIT, "guide sends to the Breach before the Crown")
	r = await _walk(Glass.BREACH_EXIT + Vector3(0, 0, -1.4))
	await _settle(10)
	_check(game.chapter_id == "ch9_glass" and not _director().is_transitioning(), "walked through the sealed gate: " + r)

	# --- After each Crown choice. --------------------------------------------
	for choice in ["remember", "forgive", "hold"]:
		game.level_states.ch9_glass.merge(
			{"clinic_done": true, "rail_done": true, "crown_done": true, "crown_choice": choice, "crown_filed": true},
			true
		)
		game.level_states.erase("ch10_breach")
		# An old save standing at the former arrival point by the lift.
		game._load_chapter("ch9_glass", true, false)
		_place(OLD_ARRIVAL)
		Save.write_save(game, true)
		game._load_game(true)
		await _settle()
		st = game._state()
		_check(game.chapter_id == "ch9_glass" and game.player.global_position.distance_to(OLD_ARRIVAL) < .5, "%s: old save did not load at the lift" % choice)
		_check(Glass.guide(game, st).target == Glass.BREACH_EXIT, "%s: guide does not lead to the Breach gate" % choice)
		_check(await _walk(Vector3(0, 0, 45.2)) == "arrived", "%s: lift approach blocked" % choice)
		_check(await _walk(Vector3(0, 0, 36)) == "arrived" and game.chapter_id == "ch9_glass", "%s: turning back from the lift left the Parish" % choice)
		r = await _route(TO_GATE)
		_check(r == "arrived", "%s: path to the gate: %s" % [choice, r])
		_check(_prompt().contains("CITY WALL"), "%s: open gate prompt: %s" % [choice, _prompt()])
		r = await _walk(Glass.BREACH_EXIT + Vector3(0, 0, -1.4))
		_check(r == "travel", "%s: walking into the open gate did not travel (%s)" % [choice, r])
		_check(await _await_chapter("ch10_breach"), "%s: never arrived in the Breach" % choice)
		_check(game.player.global_position.distance_to(Breach.ARRIVAL) < 1., "%s: wrong Breach arrival %s" % [choice, game.player.global_position])
		await _settle(20)
		_check(game.chapter_id == "ch10_breach" and not _director().is_transitioning(), "%s: bounced out of the Breach" % choice)
		# Back to the Parish (X's own return is Neon's; trigger it directly).
		_check(_director().request_transition("to_parish"), "%s: return route refused" % choice)
		_check(await _await_chapter("ch9_glass"), "%s: never returned to the Parish" % choice)
		var land: Vector3 = game.player.global_position
		_check(Vector2(land.x, land.z).distance_to(Vector2(0, 42)) < .3, "%s: return landed at %s" % [choice, land])
		_check(not _prompt().contains("NIGHT LIFT") and not _prompt().contains("BREACH"), "%s: return landed inside a prompt" % choice)
		# Mill about the landing: north, back toward the lift, and north again.
		for q in [Vector3(0, 0, 39), Vector3(1.5, 0, 44), Vector3(0, 0, 38)]:
			r = await _walk(q)
			_check(r == "arrived", "%s: landing walk %s gave %s" % [choice, q, r])
		await _settle(20)
		_check(game.chapter_id == "ch9_glass" and not _director().is_transitioning(), "%s: return landing looped" % choice)

	# --- The lift to VIII still works after the Breach. ------------------------
	r = await _walk(Vector3(0, 0, 47.3))
	_check(r == "travel", "lift walk-through did not travel: " + r)
	_check(await _await_chapter("ch8_reach"), "lift did not reach the Grey Reach")
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	_finish(true)
