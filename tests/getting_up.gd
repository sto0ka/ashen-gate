extends SceneTree

## What a death costs. The player falls at the worst moment of each long scene
## and gets up again: the speech stays heard, the work stays done, and a new
## game never wakes up inside an old one.

const Save = preload("res://scripts/save_system.gd")
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
const Yard = preload("res://scripts/chapters/hollow_lockyard.gd")
const Press = preload("res://scripts/chapters/register_press.gd")
const Line = preload("res://scripts/chapters/relay_line.gd")
const Duel = preload("res://scripts/chapters/briar_duel.gd")
const Briars = preload("res://scripts/chapters/chapter_17_briars.gd")

var game
var failed := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _whose()
	await _supplies()
	await _prompt()
	await _speeches()
	await _third_bell()
	await _yard()
	await _heart()
	await _press()
	await _line()
	await _duel()
	await _arrival()
	await _slag()
	game.audio_3d.stop_all()
	print("GETTING UP: %d checks, %d failures" % [checks, failed])
	game.free()
	await process_frame
	quit(mini(failed, 1))


func _mount(cid: String, patch := {}, at: Variant = null) -> Dictionary:
	game._init_level_states()
	game.level_states[cid].merge(patch, true)
	game.hp = 100
	game.message_time = 0.0
	game._load_chapter(cid, true, false)
	await physics_frame
	if at is Vector3:
		game.player.position = at
	return game._state()


func _fall() -> Dictionary:
	game.hurt_cooldown = 0.0
	game._hurt(9999)
	check(game.hp == 0, "down")
	game._get_up()
	await physics_frame
	return game._state()


func _live(frames: int) -> void:
	game.set_physics_process(true)
	for i in frames:
		game.hp = game.max_hp
		await physics_frame
	game.set_physics_process(false)


func _whose() -> void:
	await _mount("ch5_orchard")
	game.run_id = "an older game"
	check(Save.write_save(game, true), "the older game is on disk")
	game.run_id = "this one"
	await _mount("ch1_court")
	game._capture_chapter_entry()
	await _fall()
	check(game.chapter_id == "ch1_court" and game.hp > 0, "a new game gets up in its own first chapter")
	check(game.run_id == "this one", "and is still itself")
	check(str(Save.read_save(true).get("run_id")) == "an older game", "the older checkpoint is left alone")
	game._on_checkpoint_reached("own", "Own")
	game._load_chapter("ch2_tower", true, false)
	await _fall()
	check(game.chapter_id == "ch1_court", "after its own checkpoint it goes back there")
	# A save from before the runs had names still loads after a death.
	var old := Save.read_save(true)
	old.erase("run_id")
	game._restore_game(old, "")
	Save._write_json(Save.CHECKPOINT_PATH, old)
	game._load_chapter("ch3_kiln", true, false)
	await _fall()
	check(game.chapter_id == "ch1_court", "an unnamed save still counts as its own")


func _supplies() -> void:
	await _mount("ch10_breach")
	game.hp = 5
	game.flasks = 0
	game.mana = 0
	game._on_checkpoint_reached("bare", "Bare")
	await _fall()
	check(game.hp == game.max_hp and game.flasks == 2 and game.mana == 60, "whole again, with enough to try again")
	await _fall()
	check(game.flasks == 3, "the same fight lost twice gives one more")
	for i in 3:
		await _fall()
	check(game.flasks == 4, "but not without end")
	game.flasks = 4
	game.mana = 80
	game._on_checkpoint_reached("full", "Full")
	await _fall()
	check(game.flasks == 4 and game.mana == 80, "and never more than was carried")
	game.flasks = 0
	game._save_game()
	game._load_game(false)
	check(game.falls_here > 0, "a quicksave is no new checkpoint")
	check(game.flasks == 0, "a quicksave stays exact")


func _prompt() -> void:
	await _mount("ch4_hollow")
	game.hurt_cooldown = 0.0
	game._hurt(9999)
	game._message("JUMP OVER THE SHOCKWAVE!", 1.4)
	check("LOAD CHECKPOINT" in game.labels.message.text and "SHOCKWAVE" in game.labels.message.text, "the blow is named under the way back: " + game.labels.message.text)
	for i in 5:
		await physics_frame
	game._message("SOMETHING ELSE", 2.0)
	check("LOAD CHECKPOINT" in game.labels.message.text and not "ELSE" in game.labels.message.text and game.message_time > 9000.0, "nothing covers it")
	game.hp = 100
	game._message("BACK", 2.0)
	check(game.labels.message.text == "BACK", "messages return with the living")


func _speeches() -> void:
	var st := await _mount("ch2_tower", {}, Vector3(0, 1.4, 17))
	st.malcor_balcony_done = true
	st.story_world.completed_sequences["ch2_tower/malcor_balcony"] = true
	game.story_director._commits["wake_nave"].call()
	st = await _fall()
	check(st.malcor_balcony_done and st.nave_woken, "II the speech from the rail stays heard")
	await _live(40)
	check(not game.story_director.is_sequence_running("ch2_tower/malcor_balcony"), "II and does not start again")
	check(game.enemies.any(func(e: Node3D) -> bool: return str(e.get_meta("id")) == "tower_nave_1"), "II the nave is awake")

	st = await _mount("ch2_tower", {"malcor_balcony_done": true, "nave_woken": true, "wards": ["ward_1"]}, Vector3(0, 6.1, -17.5))
	game.story_director._commits["finish_choir_departure"].call()
	st = await _fall()
	check(st.story_world.malcor_departed, "II he has gone up")
	await _live(40)
	check(not game.story_director.is_sequence_running("ch2_tower/choir_departure"), "II and does not say it all again")
	check(game.enemies.any(func(e: Node3D) -> bool: return str(e.get_meta("id")) == "tower_choir_exec"), "II his testers are there")


func _third_bell() -> void:
	var st := await _mount("ch1_court", {}, Vector3(1.5, .08, 32))
	st.fractured = true
	for s: String in ["coldopen_arrival", "torin_hail", "gatehouse_meeting"]:
		st.story_world.completed_sequences["ch1_court/" + s] = true
	game._on_checkpoint_reached("court_third_bell", "The Third Bell")
	st = await _fall()
	check(not st.coldopen_done, "I the bar is still down")
	await _live(90)
	check(game.story_director.is_sequence_running("ch1_court/gatehouse_fracture"), "I the third bell rings again")
	check(not game.story_director.is_sequence_running("ch1_court/gatehouse_meeting"), "I without the talk before it")


func _yard() -> void:
	var st := await _mount("ch4_hollow", {"customs_done": true, "shipyard_done": true, "quay_open": true, "lk_bench": true}, Yard.TUMBLERS[0] + Vector3(0, .1, 1.6))
	Yard._set_tumbler(game, st, Yard._room(game), 0)
	st = await _fall()
	check(int(st.lk_tumblers) == 1 and game.player.position.distance_to(Yard.TUMBLERS[0]) < 4.0, "IV a set pin stays set, and he wakes in the yard")
	check(Yard._wave_alive(game, Yard._room(game)), "IV with its Hollowed about")


func _heart() -> void:
	var st := await _mount("ch5_orchard", {"mill_done": true, "hospital_done": true, "open_roots": true}, Heart.CENTER + Vector3(0, .1, 9))
	Heart._wake(game, st, Heart._room(game))
	st = await _fall()
	check(st.heart_woken and int(st.get("heart_knots", 0)) == 0, "V the Choir has already spoken")
	for n in 3:
		var room := Heart._room(game)
		for e in game.enemies.duplicate():
			if room.wave.has(str(e.get_meta("id", ""))) if room.get("wave") is Array else false:
				game._damage_enemy(e, 9999)
		room.phase = "calm"
		room.marked = Heart.FALSE_ORDER[n]
		var said := Heart._pin(game, st, room, room.marked)
		st = await _fall()
		check(int(st.heart_knots) == n + 1, "V root %d stays hushed: %s" % [n + 1, said])
	check(game.enemies.any(func(e: Node3D) -> bool: return str(e.get_meta("id")) == Heart.ECHO_ID), "V the Echo waits")


func _press() -> void:
	var st := await _mount("ch6_register", {"index_done": true, "opened_press": true}, Vector3(0, .1, -39.5))
	var refs: Dictionary = game.level_root.get_meta(Press.META_KEY)
	Press._wake(game, st, refs)
	st = await _fall()
	check(st.press_awake and game.player.position.z < -36, "VI he wakes at the press")
	for n in 3:
		refs = game.level_root.get_meta(Press.META_KEY)
		Press._break_chain(game, st, refs, n, "weapon")
		st = await _fall()
		check(st.broken.has(Press.CHAIN_IDS[n]), "VI chain %d stays broken" % (n + 1))
	check(st.press_fallen, "VI and the press stays down")
	check(st.get("press_wave") == 2, "VI with every wave it had sent")


func _line() -> void:
	var st := await _mount("ch7_relay", {"exchange_done": true, "shift_done": true}, Vector3((Line.X_MIN + Line.X_MAX) * .5, .1, (Line.Z_MIN + Line.Z_MAX) * .5))
	Line._check_entry(game, st)
	st = await _fall()
	check(st.line_entered, "VII the line stays entered")
	st.line_intro = Line.INTRO_TIMES.size()
	Line._lift(game, st, Line.runtime(game), Line.ORDER[0])
	var left := int(st.line_charges)
	st = await _fall()
	check(st.line_lifted == [Line.ORDER[0]] and int(st.line_charges) == left, "VII whoever was lifted stays up, and the breath stays spent")


func _duel() -> void:
	var st := await _mount("ch17_briars", {"keep_done": true, "barrow_done": true}, Vector3(0, .1, Duel.SOUTH_WALL_Z - 1.0))
	await _live(4)
	check(st.duel_active, "XVII he stands")
	st = await _fall()
	check(game.player.position.z < -15.0 and not st.duel_done and int(st.duel_hp) == Duel.BOSS_MAX_HP, "XVII a second try starts at the hedge")
	game.flasks = 0
	game.player.position = Briars.CAIRN
	Briars.interact(game, true)
	check(game.flasks == 3, "XVII a rest fills the flasks too")


func _arrival() -> void:
	await _mount("ch3_kiln", {})
	game.falls_here = 3
	check(game._mount_chapter_arrival("ch4_hollow", "from_kiln") and game.falls_here == 0, "a new chapter starts the count of falls again")
	game.falls_here = 3
	game._restart_chapter()
	check(game.falls_here == 0, "so does starting the chapter over")


func _slag() -> void:
	for won: bool in [false, true]:
		await _mount("ch3_kiln", {"colossus_dead": won})
		var zone: Dictionary = game.slag_zones[0]
		game.player.global_position = zone.pos
		game.player.global_position.y = .05
		game.hp = 6
		game.hurt_cooldown = 0.0
		game.hazard_timer = 0.0
		game._update_puzzles(.02)
		check(game.hp == (1 if won else 0), "III the slag kills before the win and not after it: %d" % game.hp)
