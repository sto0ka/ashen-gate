extends SceneTree

## The trial lock in Caelen's workshop: reaching and turning it, the guilty-looking
## tooth, evidence before and after the bench, the Kiln foil, the King's line, saves,
## privacy, and an untouched Lockyard for anyone who walks past.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Save = preload("res://scripts/save_system.gd")
const Lock = preload("res://scripts/chapters/hollow_lockyard.gd")
const Vigil = preload("res://scripts/hesk_vigil.gd")
const Foil = preload("res://scripts/chapters/kiln_impressions.gd")
const N = preload("res://scripts/chapters/hollow_notch.gd")
const PROMISE := "Your master promised me."

var game
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(150).timeout.connect(func() -> void:
		print("FAIL: timed out")
		quit(1))
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	await physics_frame
	TestAudio.install(game)
	await _reach()
	_handling()
	_saves()
	_before_and_after()
	_foil()
	_king()
	_untouched()
	_check(game.story_director.get_diagnostics().is_empty(), str(game.story_director.get_diagnostics()))
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if failures == 0:
		print("HOLLOW NOTCH PASS: approach, handling, false tooth, saves, both orders, foil, King, privacy, untouched route")
	quit(1 if failures else 0)


func _reach() -> void:
	_mount()
	await physics_frame
	await physics_frame
	# In through the workshop door and straight ahead, on foot.
	game.player.global_position = Vector3(-3, .05, -29.2)
	await _walk(Vector3(-13.9, 0, -29))
	_check(Lock.interact(game).contains("FEEL THE TOP TOOTH"), "the lock is straight ahead of the door")
	await _walk(Vector3(-13.9, 0, -29.8))
	_check(Lock.interact(game).contains("RIGHT"), "right side")
	await _walk(Vector3(-13.9, 0, -28.2))
	_check(Lock.interact(game).contains("LEFT"), "left side")
	var hit = game.player.move_and_collide(Vector3(-4, 0, 0))
	_check(hit != null and game.player.global_position.x > -14.8, "the plinth is solid")
	# Its neighbours keep their own ground.
	await _walk(Vector3(-13.2, 0, -31.6))
	_check(Lock.interact(game).contains("DRUM"), "drum still reachable")
	_at(Vector3(-13, 0, -25.6))
	_check(Lock.interact(game).contains("MASTER'S FILE"), "bench still reachable")
	_at(Vector3(-10, 0, -29))
	_check(Lock.interact(game).is_empty(), "no prompt from the doorway")


func _handling() -> void:
	_mount()
	var st: Dictionary = game._state()
	_stand(.8)
	game._update_prompt()
	_check(game.labels.prompt.text.contains("TURN THE WHEEL RIGHT") and N._tooth(game, st) == 0, "a prompt never acts")
	game._use()
	_check(N._tooth(game, st) == 7 and game.labels.message.text.contains("VIII"), "live use turns one tooth")
	_stand(-.8)
	for i in 3:
		Lock.interact(game, true)
	_check(N._tooth(game, st) == N.CHIPPED and game.labels.message.text.contains("HOLDS"), "the chipped tooth holds")
	_feel()
	_check(not N.found(game) and game.labels.message.text.contains("Chipped"), "looks are not evidence")
	_settle()
	_check(is_equal_approx(_rig().weight.position.y, N.WEIGHT_Y), "weight stays up")
	_check(_tooth_up(N.CHIPPED), "tooth III really stands on top")
	_stand(-.8)
	for i in 3:
		Lock.interact(game, true)
	_check(N._tooth(game, st) == N.NOTCHED and game.labels.message.text.contains("SLIPS"), "the sound one slips")
	_check(not N.found(game), "slipping alone accuses nobody")
	_settle()
	_check(_rig().weight.position.y < N.WEIGHT_Y - .4 and _tooth_up(N.NOTCHED), "the weight really drops")
	_feel()
	_check(N.found_first(game) and _journals("TOOTH SIX") == 1, "recognised by touch")
	_check(not st.get("lk_bench", false), "recognised before the bench")
	_check(not str(game.journal_entries).to_upper().contains("MERCY"), "the lock does not explain itself")
	_feel()
	_check(_journals("TOOTH SIX") == 1 and Lock.interact(game).is_empty(), "found once, then quiet")


func _saves() -> void:
	_mount()
	game._state()[N.KEY] = N.CHIPPED
	_check(Save.write_save(game), "save")
	game._load_game()
	_check(N._tooth(game, game._state()) == N.CHIPPED and _tooth_up(N.CHIPPED), "tooth survives JSON")
	_find()
	_check(Save.write_save(game), "save")
	game._load_game()
	_check(N.found_first(game) and _tooth_up(N.NOTCHED), "evidence survives reload")
	# Older or damaged saves fall back to the first tooth.
	for odd: Variant in [null, "six", -3.0, 900.0]:
		var at: int = N._tooth(_blank(), {N.KEY: odd})
		_check(at >= 0 and at < N.TEETH, "odd saved tooth %s" % odd)
	_mount()
	_check(not Registry.default_state("ch4_hollow").has(N.KEY) and N._tooth(game, game._state()) == 0, "old saves need no migration")


func _before_and_after() -> void:
	_mount()
	_find()
	_bench()
	_check(_body("lockyard_mercy_notch").begins_with("My thumb already knew."), "the bench answers the lock")
	_mount()
	_bench()
	_check(_body("lockyard_mercy_notch").begins_with("My bench."), "default bench")
	_find()
	_check(game.story_flags.has(N.LATE) and not N.found_first(game), "late flag")
	_check(_journals("TOOTH SIX, AGAIN") == 1 and _journals("TOOTH SIX") == 0, "late journal")
	# Still there once the yard is finished, whichever way it went.
	for choice: String in ["barge", "mark"]:
		_mount({"lk_bench": true, "lk_drum": true, "lk_king": true, "lk_choice": choice, "lockyard_done": true})
		_find()
		_check(game.story_flags.has(N.LATE) and game._state().lk_choice == choice, "found after " + choice)


func _foil() -> void:
	_mount()
	_find()
	_stand(0)
	_check(Lock.interact(game).is_empty(), "no hint of a foil the player never found")
	for found: String in [Foil.FIRST, Foil.LATE]:
		for shown: bool in [false, true]:
			for vigil: String in ["", Vigil.PUBLIC, Vigil.PRIVATE]:
				_mount()
				game.story_flags.append(found)
				if shown:
					game.story_flags.append(Foil.SHOWN)
				if not vigil.is_empty():
					game.story_flags.append(vigil)
				_stand(0)
				_check(not Lock.interact(game).contains("FOIL"), "not before the cut is found")
				_find()
				_check(Lock.interact(game).contains("PRESS THE FOIL"), "foil offer")
				_check(not _rig().foil.visible, "no scrap yet")
				Lock.interact(game, true)
				Lock.interact(game, true)
				var body := _body(N.PRINTED)
				_check(_journals("THE SAME SHEET") == 1 and body.contains("Ware"), "pressed once")
				_check(body.contains("Seraphina") == shown, "she is named only if she saw it")
				for name: String in ["HESK", "PIP", "ILSE", "MARA", "ANNA", "TOMAS"]:
					_check(not str(game.journal_entries).to_upper().contains(name), "no private name " + name)
				_check(Vigil.result(game) == vigil, "the vigil's choice stands")
	_check(Save.write_save(game), "save")
	game._load_game()
	_check(_rig().foil.visible and N._tooth(game, game._state()) == N.NOTCHED, "foil scrap survives reload")


func _king() -> void:
	for touched: bool in [false, true]:
		_mount({"lk_bench": true, "lk_tumblers": 3})
		for enemy: CharacterBody3D in game.enemies.duplicate():
			enemy.set_meta("has_shield", false)
			enemy.set_meta("guard", 0.0)
			game._damage_enemy(enemy, 9999, false)
		if touched:
			_find()
		game.narrative.clear_dialogue()
		_at(Lock.KEY_BED + Vector3(0, 0, .9))
		Lock.interact(game, true)
		_check(_queued().count(PROMISE) == 1 and _queued().back() == PROMISE, "the King ends on the promise: %s" % [_queued()])
		_check(_body("lockyard_kings_intent").contains("what that hand leaves") == touched, "only a player who felt it says so")
		_check(not game._state().get("lockyard_done", false), "still a choice to make")


func _untouched() -> void:
	_mount()
	var st: Dictionary = game._state()
	_check(Lock.guide(st).target == Lock.BENCH, "guide ignores the lock")
	_bench()
	_at(Vector3(-13.2, 0, -32.0))
	Lock.interact(game, true)
	_check(Lock.guide(st).target == Lock.TUMBLERS[0], "bench and drum lead straight on")
	var before := st.duplicate(true)
	_find()
	before[N.KEY] = N.NOTCHED
	_check(st.hash() == before.hash(), "evidence changes no Lockyard state but its own tooth")


# --- Helpers ------------------------------------------------------------------

func _mount(extra := {}) -> void:
	game.story_flags.clear()
	game.journal_entries.clear()
	var st := Registry.default_state("ch4_hollow")
	st.customs_done = true
	st.shipyard_done = true
	st.merge(extra, true)
	game.level_states["ch4_hollow"] = st
	game._load_chapter("ch4_hollow", false, false)


class Blank:
	var story_flags: Array[String] = []


func _blank() -> Blank:
	return Blank.new()


func _rig() -> Dictionary:
	return game.level_root.get_meta(N.META)


func _at(pos: Vector3) -> void:
	game.player.global_position = pos + Vector3.UP * .05


func _stand(x: float) -> void:
	game.player.global_position = (_rig().stand as Node3D).to_global(Vector3(x, .05, 1.2))


func _feel() -> void:
	_stand(0)
	Lock.interact(game, true)


func _find() -> void:
	_stand(.8)
	for i in N.TEETH:
		if N._tooth(game, game._state()) == N.NOTCHED:
			break
		Lock.interact(game, true)
	_feel()
	_check(N.found(game), "find")


func _bench() -> void:
	_at(Vector3(-13, 0, -25.6))
	Lock.interact(game, true)


func _settle() -> void:
	for i in 120:
		Lock.step(game, game._state(), .05, "calm")


func _tooth_up(i: int) -> bool:
	var arm: Node3D = _rig().wheel.get_node("tooth_%d" % i)
	return arm.global_basis.y.normalized().dot(Vector3.UP) > .999


func _queued() -> Array:
	var lines := []
	if not game.narrative._active.is_empty():
		lines.append(game.narrative._active.line)
	for item: Dictionary in game.narrative.queue:
		lines.append(item.line)
	return lines


func _journals(title: String) -> int:
	return game.journal_entries.filter(func(entry: Dictionary) -> bool: return entry.title == title).size()


func _body(id: String) -> String:
	for entry: Dictionary in game.journal_entries:
		if entry.get("id", "") == id:
			return entry.body
	return ""


func _walk(target: Vector3) -> void:
	var player: CharacterBody3D = game.player
	for tick in 300:
		await physics_frame
		var offset := target - player.global_position
		offset.y = 0
		if offset.length() < .12:
			return
		player.velocity = offset.normalized() * 5 + Vector3.DOWN * .5
		player.move_and_slide()
	_check(false, "blocked at %s going to %s" % [player.global_position, target])


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)
