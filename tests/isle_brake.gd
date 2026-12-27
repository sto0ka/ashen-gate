extends SceneTree
## The landing hoist in the assembled chapter: both ways of holding it, letting
## go, reloading halfway, walking past it, and who the bar is allowed to touch.

const Isle = preload("res://scripts/chapters/chapter_18_isle.gd")
const Brake = preload("res://scripts/chapters/isle_brake.gd")
const Story = preload("res://scripts/chapters/isle_story.gd")
const Save = preload("res://scripts/save_system.gd")
const DT := 1.0 / 30.0

var game
var failures := 0


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		printerr("FAIL: isle brake timed out")
		quit(1))
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)


func _load(extra: Dictionary, forget := true) -> Dictionary:
	if forget:
		for id in ["isle_seed", "isle_brake", "isle_end"]:
			game.story_flags.erase(id)
			game.journal_entries = game.journal_entries.filter(func(e): return e.id != id)
	var st := Isle.default_state()
	st.merge({"village_done": true, "forge_done": true, "witness_done": true, "village_crew": true}, true)
	st.merge(extra, true)
	return await _mount(st)


func _mount(st: Dictionary) -> Dictionary:
	game.level_states["ch18_isle"] = JSON.parse_string(JSON.stringify(st))
	game.unpick_held = false
	game._load_chapter("ch18_isle", true, false)
	await physics_frame
	await physics_frame
	game.narrative.clear_dialogue()
	return game._state()


func _at(p: Vector3) -> void:
	game.player.global_position = Vector3(p.x, .08, p.z)
	game.player.velocity = Vector3.ZERO


func _tick(st: Dictionary, seconds: float) -> void:
	for i in ceili(seconds / DT):
		game.hp = game.max_hp
		Isle.step(game, st, DT)
		if i % 6 == 0:
			await physics_frame


func _use() -> String:
	var prompt: String = Isle.interact(game, false)
	Isle.interact(game, true)
	return prompt


func _lines() -> String:
	var said := str(game.narrative._active.get("line", ""))
	for item: Dictionary in game.narrative.queue:
		said += " / " + str(item.line)
	return said


func _entry(id: String) -> String:
	for e: Dictionary in game.journal_entries:
		if e.id == id:
			return e.body
	return ""


## A body the size of the player, swept along the floor between two points.
func _can_walk(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = .38
	body.height = 1.7
	query.shape = body
	query.transform = Transform3D(Basis(), Vector3(from.x, 1.0, from.z))
	query.motion = Vector3(to.x - from.x, 0, to.z - from.z)
	query.collision_mask = 1
	query.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.cast_motion(query)[0] >= .999


func _choose(st: Dictionary, spot: Vector3) -> void:
	_at(spot)
	_use()
	_use()
	check(st.isle_done, "the blade was not settled at the stone")


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await process_frame
	game.set_physics_process(false)
	game.set_process(false)

	# Before the blade: bar down, nobody there, no way out over the sea.
	var st := await _load({})
	var rt := Brake.runtime(game)
	check(not rt.cradle.visible and not rt.walkers[0].node.visible and rt.bar == Brake.SHUT, "the hoist is up too early")
	check(not _can_walk(Vector3(-7.5, 0, 60), Vector3(-7.5, 0, 63)), "the shut bar lets the player out over the sea")
	_at(Brake.NOD)
	check(Isle.interact(game, false).contains("BAR DOWN"), "no word on the shut hoist")

	# MEND, from the real stone. The letter waits.
	_choose(st, Story.MEND)
	check("isle_seed" not in game.story_flags, "the mainland letter came before the hoist")
	await _tick(st, 1.0)
	check(rt.cradle.visible and is_equal_approx(rt.bar, Brake.SAG), "the brake should be slipping")
	check(not _can_walk(Vector3(-7.5, 0, 60), Vector3(-7.5, 0, 63)), "a sagging bar should stop the player")
	for leg: Array in [[Vector3(0, 0, 55), Vector3(-6, 0, 58.6)], [Vector3(-6, 0, 58.6), Brake.HOLD], [Vector3(-6, 0, 58.6), Brake.NOD], [Vector3(0, 0, 55), Story.FERRY]]:
		check(_can_walk(leg[0], leg[1]), "blocked between %s and %s" % leg)
	_at(Brake.HOLD)
	await _tick(st, .3)
	check(_lines().contains("lamp"), "nobody calls from the hoist")
	check(_use().contains("HOLD E") and rt.holding, "the wheel does not take the blade")
	game.unpick_held = true
	await _tick(st, 7.0)
	check(st.brake_crossed >= 2 and st.brake_crossed < 5 and rt.blade.visible, "people should cross on the bell (%s)" % st.brake_crossed)
	# Chain first, bell after, every time.
	var strained := -1.0
	for i in 120:
		var beat: float = rt.beat
		game.hp = game.max_hp
		Isle.step(game, st, DT)
		if rt.beat < beat:
			strained = 0.0
		elif strained >= 0.0:
			strained += DT
			if rt.swing > .98:
				check(absf(strained - Brake.TOLL) < .1, "the bell lost its interval (%.2f)" % strained)
				strained = -1.0
	var across: int = st.brake_crossed
	game.unpick_held = false
	var sagged_on := false
	for i in 90:
		Isle.step(game, st, DT)
		for w: Dictionary in rt.walkers:
			if w.stage == "walking" and absf(w.node.position.z - Brake.GATE.z) < .5 and rt.bar < 2.0:
				sagged_on = true
	check(not sagged_on, "the bar came down on somebody")
	check(rt.bar < 1.0 and not rt.holding, "the bar should sag once he lets go")
	across = st.brake_crossed
	st = await _mount(st)
	rt = Brake.runtime(game)
	check(st.brake_crossed == across and rt.walkers[across - 1].stage == "across" and rt.walkers[across].stage == "aboard", "wrong people across after a reload")
	_at(Brake.HOLD)
	await _tick(st, .2)
	check(not _lines().contains("five of us"), "the first call repeats after a reload")
	_use()
	game.unpick_held = true
	await _tick(st, 15.0)
	game.unpick_held = false
	check(st.brake_done and st.brake_crossed == 5, "the hoist was never emptied (%s)" % st.brake_crossed)
	check(_entry("isle_brake").contains("leaned") and _entry("isle_seed").contains("off the hoist"), "wrong journal after holding alone")
	check(not rt.tamsin.visible and rt.pins[0].visible and rt.bar == Brake.OPEN, "wrong hoist after holding alone")
	st = await _mount(st)
	rt = Brake.runtime(game)
	check(rt.bar == Brake.OPEN and rt.walkers[4].stage == "across", "the finished hoist did not reload")
	_at(Brake.HOLD)
	check(Isle.interact(game, false).contains("PINNED OPEN"), "a finished hoist still asks for him")

	# SHARE, from the real stone: they hold, he crosses.
	game.level_states["ch10_breach"] = {"wicket_choice": "guide"}
	game.level_states["ch1_court"] = {"ware_outcome": "passed"}
	st = await _load({})
	_choose(st, Story.SHARE)
	rt = Brake.runtime(game)
	await _tick(st, .5)
	check(rt.tamsin.visible and rt.smith.visible and rt.witness.visible and rt.knives[1].visible, "the houses should be at the wheels")
	_at(Brake.NOD)
	check(_use().contains("NOD") and st.brake_nod, "nobody waits for his word")
	await _tick(st, 13.0)
	check(st.brake_crossed == 4 and rt.walkers[4].stage == "aboard", "four should cross alone (%s)" % st.brake_crossed)
	check(rt.witness.position.distance_to(Brake.EAST) < 1.0 and rt.smith.position.distance_to(Brake.EAST) > 1.5, "the Witness should have the east wheel")
	check(rt.bar == Brake.OPEN, "the bar moved while the wheel changed hands")
	st = await _mount(st)
	rt = Brake.runtime(game)
	check(st.brake_nod and rt.bar == Brake.OPEN and rt.witness.position.distance_to(Brake.EAST) < 1.0, "the shared hoist did not reload")
	check(_can_walk(Brake.NOD, Vector3(-7.5, 0, 63.8)), "he can't reach the last one aboard")
	_at(Vector3(-7.5, 0, 63.6))
	check(_use().contains("GIVE HER YOUR ARM") and rt.arm, "she can't be offered an arm")
	# Saved out on the cradle, he must still be able to get back.
	var out := Save.serialize_game(game)
	game._restore_game(out, "")
	await physics_frame
	st = game._state()
	rt = Brake.runtime(game)
	await _tick(st, .3)
	await physics_frame
	check(rt.bar == Brake.OPEN and _can_walk(Vector3(-7.5, 0, 63.6), Vector3(-7.5, 0, 59.6)), "a save on the cradle traps him")
	_at(Vector3(-7.5, 0, 63.6))
	_use()
	await _tick(st, 5.5)
	check(st.brake_crossed == 5 and not st.brake_done, "it should not be over while he is still out there")
	_at(Vector3(-7.5, 0, 61.8))
	await _tick(st, .1)
	check(rt.heard.has("under"), "nobody answers the chain while he is under the bar")
	_at(Brake.NOD)
	await _tick(st, .2)
	check(st.brake_done, "he came back and it was not over")
	check(_entry("isle_brake").contains("didn't look round") and _entry("isle_brake").contains("pushed a lamp"), "wrong journal after sharing the hold")
	check(_entry("isle_seed").contains("Four chairs"), "wrong letter after sharing the hold")

	# Straight home: the ferry stays open and the letter still comes.
	st = await _load({"isle_choice": "mend", "isle_done": true})
	_at(Vector3(0, 0, 54))
	await _tick(st, .2)
	check("isle_seed" not in game.story_flags, "the letter came too early")
	_at(Story.FERRY + Vector3(0, 0, -1.2))
	await _tick(st, .1)
	check(Isle.interact(game, false).contains("LET THEM FINISH"), "the ferry cut the hoist off")
	game.narrative.clear_chapter()
	check(Isle.interact(game, false).contains("FERRY HOME") and _entry("isle_seed").contains("ferry-keeper"), "leaving without the hoist lost the letter")
	check(not st.brake_done, "leaving should not empty the hoist")

	# Old and odd saves.
	st = await _load({"isle_choice": "share", "isle_done": true, "brake_crossed": 9, "brake_nod": null})
	check(st.brake_crossed == 4 and not st.brake_done, "odd counts were not repaired")

	print("ISLE BRAKE %s" % ("PASS: alone, together, let go, reload, on the cradle, straight home" if failures == 0 else "FAILED"))
	game.audio_3d.stop_all()
	game.free()
	await create_timer(.2).timeout
	quit(1 if failures else 0)
