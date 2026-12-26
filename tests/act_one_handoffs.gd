extends SceneTree
## Real input and HUD dispatch, including interactions that disappear on use.
const Save = preload("res://scripts/save_system.gd")
const Court = preload("res://scripts/chapters/chapter_1_court.gd")
const Bell = preload("res://scripts/chapters/tower_false_bell.gd")
const Notch = preload("res://scripts/chapters/hollow_notch.gd")
const Plates = preload("res://scripts/chapters/kiln_impressions.gd")

var game
var failures := 0

func _initialize():
	call_deferred("_run")

func check(ok: bool, message: String):
	if not ok:
		printerr("FAIL: ",message)
		failures += 1

func _press(pos: Vector3, hint: String):
	game.player.global_position = pos
	game._update_prompt()
	check(hint in game.labels.prompt.text, "Expected %s at %s, got %s" % [hint, pos, game.labels.prompt.text])
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_E
		key.pressed = down
		game._input(key)

func _advance(seconds: float):
	for i in roundi(seconds * 20):
		game.story_director.step_physics(.05)
		game.narrative.tick(.05)

func _check_watch():
	var ctx: Dictionary = game.level_root.get_meta("court_ctx")
	var ids := []
	for enemy in game.enemies:
		ids.append(enemy.get_meta("id"))
	check("court_ambush_shr1" not in ids and "court_ambush_shr2" in ids, "only the free watchman rises")
	check(ctx.watchman_seat_2.get_meta("corpse").visible and not ctx.watchman_seat_5.get_meta("corpse").visible, "the wedged guard stays seated")

func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame
	var st: Dictionary = game._state()
	game.player.position = Vector3(0,.1,33.6)
	check(game.story_director.start_sequence("ch1_court/gatehouse_fracture"), "fracture starts")
	_advance(9)
	_press(Vector3(-.8,.1,31.4), "BRACE")
	_advance(15)
	check(game._state().ware_outcome == "braced", "brace persists through collapse")
	check(game.story_director.start_sequence("ch1_court/gatehouse_aftermath"), "aftermath starts")
	_advance(21)
	check(Court.needs_camp(st), "camp is the first lead")
	check(game.story_director.start_sequence("ch1_court/torin_camp"), "camp sequence starts")
	for i in 115:
		game.story_director.step_physics(.05)
		game.narrative.tick(.05)
	check(not Court.needs_camp(st) and game.story_director.is_sequence_running("ch1_court/torin_camp"), "directions reach the compass while Torin is speaking")
	check(Save.write_save(game,false), "mid-promise save")
	game._load_game(false)
	check(not Court.needs_camp(game._state()), "camp directions survive a reload")
	_press(Vector3(19.8,-.7,-11), "WEDGE")
	_press(Vector3(19.8,-.7,-11), "PLUCK")
	check(not game.noise_events.is_empty(), "tension line makes noise")
	game.player.position = Vector3(22,-.7,-13.1)
	game._update_pickups(.05)
	_advance(3)
	_check_watch()
	check(Save.write_save(game,false), "save after blackout")
	game._load_game(false)
	await physics_frame
	_check_watch()
	game._load_chapter("ch2_tower",true,false)
	await physics_frame
	_press(Bell.BELLS[Bell.FALSE_BELL].pos + Vector3(0,.1,1), "WEDGE")
	check(Bell.wedge(game._state()) == Bell.FALSE_BELL,"E wedges the false clapper")
	game._load_chapter("ch3_kiln",true,false)
	await physics_frame
	var stand: Node3D = game.level_root.get_meta("kiln_impressions").stand
	for i in Plates.HANDS_MEET:
		_press(stand.to_global(Vector3(1,.1,1.5)), "SLIDE")
	_press(stand.to_global(Vector3(0,.1,1.5)), "PRESS FOIL")
	check(Plates.found(game), "E takes the aligned impression")
	check(Save.write_save(game,false), "save after the two investigations")
	game._load_game(false)
	check(Plates.found(game) and Bell.wedge(game.level_states["ch2_tower"]) == Bell.FALSE_BELL, "both investigations persist")
	# Skip the two district clears, but carry the actual Kiln impression forward.
	game.level_states.ch4_hollow.customs_done = true
	game.level_states.ch4_hollow.shipyard_done = true
	game._load_chapter("ch4_hollow", true, false)
	await physics_frame
	var lock: Node3D = game.level_root.get_meta(Notch.META).stand
	for turn in Notch.NOTCHED:
		_press(lock.to_global(Vector3(-.8,.1,1.5)), "TURN THE WHEEL LEFT")
	var centre := lock.to_global(Vector3(0,.1,1.5))
	_press(centre, "FEEL THE TOP TOOTH")
	_press(centre, "PRESS THE FOIL")
	check(game.story_flags.has(Notch.PRINTED), "the original Kiln foil fits the trial lock")
	check(Save.write_save(game,false), "save the matched impression")
	game._load_game(false)
	check(game.level_root.get_meta(Notch.META).foil.visible, "the matched foil stays on the lock")
	game.free()
	await process_frame
	if failures == 0:
		print("ACT ONE HANDOFFS PASS")
	quit(mini(failures,1))
