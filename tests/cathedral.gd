extends SceneTree
## Campaign handoff, cabin motion, save restoration and free exploration.
const C = preload("res://scripts/chapters/chapter_11_cathedral.gd")
const Nav = preload("res://scripts/navigation.gd")
const Save = preload("res://scripts/save_system.gd")
var game
var failures := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, msg: String):
	if not ok:
		printerr("FAIL: ",msg)
		failures += 1


func _travel(id: String) -> bool:
	for i in 900:
		await process_frame
		if game.chapter_id == id and not game.story_director.is_transitioning():
			await physics_frame
			return true
	check(false,"travel to "+id)
	return false


func _walk(target: Vector3):
	for i in 500:
		await physics_frame
		var p: CharacterBody3D = game.player
		var to := target - p.position
		to.y = 0
		if to.length() < .22:
			return
		p.velocity = to.normalized()*7 + Vector3.UP*maxf(-8,p.velocity.y-.3)
		p.move_and_slide()
	check(false,"walk to %s stopped at %s" % [target,game.player.position])


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch10_breach",true,false)
	await physics_frame
	game.player.position = C.BOARD
	game._use()
	check(not game.story_director.is_transitioning(),"bell locked while Gate-Lord lives")
	check(not game.story_director.request_transition("to_cathedral"),"director enforces gate")
	game._state().rampart_done = true
	game._state().lord_dead = true
	# A pre-Cathedral checkpoint on the rampart contains no XI dictionary.
	var legacy := Save.serialize_game(game)
	legacy.level_states.erase("ch11_cathedral")
	legacy.pos = [4.1,.08,-30.]
	game._restore_game(legacy,"")
	await physics_frame
	check(game.level_states.ch11_cathedral.descent==0 and Nav.current(game).target==C.BOARD,"legacy Breach route")
	await _walk(Vector3(4.1,0,-45))
	await _walk(C.BOARD)
	game._use()
	if not await _travel("ch11_cathedral"):
		quit(1)
		return
	check(game.player.position.y>13.8,"arrive in raised bell")
	for i in 60:
		game._update_puzzles(.1)
	check(absf(game.player.position.y-7)<.15,"passenger moves with bell")
	game._save_game()
	game._load_game(false)
	await physics_frame
	var rt: Dictionary = game.level_root.get_meta("cathedral")
	check(absf(rt.bell.position.y-7)<.1 and absf(game.player.position.y-7)<.15,"reload mid-descent")
	check(not game.story_director.request_transition("to_wall"),"cannot ascend mid-descent")
	game._use()
	await physics_frame
	check(rt.hatch.collision_layer==0 and game._state().descent==1,"dock after skip")
	check(Save.read_save(true).chapter_id=="ch11_cathedral","dock checkpoint")
	await _walk(Vector3(0,0,37))
	await _walk(Vector3.ZERO)
	check(rt.gate.position.y < 3,"initially locked")
	game.hp = 55
	for n in [0,2,0,1]:
		game.player.position = C.Crossing.TUBES[n].move_toward(Vector3.ZERO,1.5)
		game._use()
	check(game._state().divers_cache and game.hp==game.max_hp,"diver's call")
	game.hp = 70
	game._use()
	check(game.hp==70,"one ration")
	# Individual wing tests exercise their puzzles. Here check the shared gate
	# and autosaves rather than injecting a false completion through the UI.
	game.player.position = Vector3.ZERO
	game._state().quarter_done = true
	game._update_puzzles(.05)
	check(rt.gate.position.y<3 and Nav.current(game).target.x<0,"one seal leaves west route")
	game._state().works_done = true
	game._update_puzzles(.05)
	check(rt.gate.position.y>7 and Nav.current(game).target==C.GATE,"both release nave")
	check(Save.read_save(true).level_states.ch11_cathedral.works_done,"second reward saved")
	await _walk(Vector3(0,0,-18))
	await _walk(Vector3.ZERO)
	await _walk(Vector3(0,0,47))
	check(game.player.position.distance_to(C.BELL)<2.6,"return hatch reachable on foot at %s" % game.player.position)
	game._use()
	if await _travel("ch10_breach"):
		check(game.player.position.distance_to(C.BOARD)>3,"safe return from bell")
		game.player.position = C.BOARD
		game._use()
		if await _travel("ch11_cathedral"):
			check(game.player.position.y<.2 and game._state().divers_cache,"revisit dock without replay")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("CATHEDRAL PASS: gate, diving bell, saves, walk, sounding line, nave, return")
	quit(failures)
