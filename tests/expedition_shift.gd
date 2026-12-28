extends "res://tests/cathedral.gd"
## Exercise the paid shift through the assembled chapter and real hunter AI.
const E = preload("res://scripts/chapters/chapter_16_expedition.gd")
const Shift = preload("res://scripts/chapters/expedition_shift.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Smoke = preload("res://tests/smoke.gd")
const CH := "ch16_expedition"
const DT := 1.0/60.0


func _mount(line: String, posted := false) -> void:
	game.story_flags.clear()
	game.journal_entries.clear()
	game.hp = game.max_hp
	game.level_states.ch7_relay = {"line_choice":line,"relay_game":"played" if posted else ""}
	game.level_states[CH] = Registry.default_state(CH)
	game._load_chapter(CH,true,false)
	await physics_frame
	game._capture_chapter_entry()


func _job() -> Dictionary:
	return game.level_root.get_meta("expedition").shift


func _place(p: Vector3) -> void:
	game.player.position = p+Vector3.UP*.08
	game.player.velocity = Vector3.ZERO


func _stand(crew: String) -> void:
	var crews: Array = _job().crews
	_place(Shift.DESK+Vector3(Shift.card_x(crews.find(crew),crews.size()),0,1.5))
	game._update_prompt()


func _hire(crew: String) -> void:
	_stand(crew)
	check(game.labels.prompt.text.contains("CALL "+crew.to_upper()),"offer "+crew)
	game._use()
	check(game._state().shift_crew == "" and _job().token.visible,"first press unpaid")
	check(E.interact(game).contains("PAY "+crew.to_upper()),"confirm "+crew)
	game._use()
	check(game._state().shift_crew == crew and _job().token == null,"one hire "+crew)
	var paid := Save.read_save(true)
	check(paid.level_states[CH].shift_crew == crew and paid.story_flags.has("relay_wage"),"hire checkpoint")
	Smoke.hear_out(game)


func _horn(i: int) -> void:
	_place(E.HORNS[i]+Vector3.BACK*1.35)
	game._use()


func _finish(crew: String) -> void:
	var st: Dictionary = game._state()
	while st.notes < 3:
		var before: int = st.notes
		_horn(E.ORDER[before])
		check(st.notes == before+1,"next note "+crew)
		if st.notes != before+1:
			return
	for i in 20:
		game._update_puzzles(.08)
	var rt: Dictionary = game.level_root.get_meta("expedition")
	check(rt.gates[0].collision_layer == 0,"wall opens "+crew)
	check(not _job().staff.visible and not _job().get("tackle",_job().staff).visible,"shift over "+crew)
	_place(Shift.DESK+Vector3.BACK*1.4)
	game._use()
	check(st.shift_crew == crew and _job().armed == "","closed desk "+crew)
	if crew == "runners" and not crew in _job().crews:
		check(game.labels.message.text.contains("CITY POST"),"boot returned by post")
	elif crew != "":
		check(game.labels.message.text == Shift.RECEIPTS[crew],"receipt "+crew)
	_place(E.GUIDE+Vector3.BACK)
	game._use()
	_place(E.CHOICES[1]+Vector3.BACK)
	game._use()
	Smoke.hear_out(game)
	game._use()
	check(st.expedition_done and st.signal_choice == "walk","expedition ends "+crew)


func _eligibility() -> void:
	for line in ["","bogus","all_nell","all_archive","left_sorters","left_runners","left_clerks"]:
		game.level_states.ch7_relay = {"line_choice":line}
		var expected := [] if line in ["","bogus"] else Shift.CREWS.duplicate()
		expected.erase(line.trim_prefix("left_"))
		check(Shift.available(game) == expected,"roster "+line)
		game.level_states.ch7_relay.relay_game = "played"
		expected.erase("runners")
		check(Shift.available(game) == expected,"post roster "+line)
	await _mount("")
	_place(Shift.DESK+Vector3.BACK*1.5)
	check(E.interact(game,true).contains("DEAD LINE") and _job().token == null,"unknown line")
	check(_job().cards.is_empty() and game._state().shift_crew == "","empty phone")
	await _mount("left_sorters",true)
	check(_job().cards.keys() == ["clerks"],"only clerks have a card")
	_stand("clerks")
	check(Save.write_save(game,true),"save before call")
	game._use()
	check(Save.write_save(game),"save between presses")
	game._load_game(false)
	await physics_frame
	check(_job().armed == "" and E.interact(game).contains("CALL"),"reload forgets pending offer")
	game._use()
	game.hp = 0
	game._use()
	check(game._state().shift_crew == "" and _job().token.visible,"death cannot spend")
	game._load_game(true)
	await physics_frame
	_hire("clerks")
	game.hp = 0
	game._load_game(true)
	await physics_frame
	game._use()
	game._use()
	check(game._state().shift_crew == "clerks" and _job().token == null,"dead after hire")
	check(game.story_flags.count("relay_wage") == 1,"entry once")


func _old_saves() -> void:
	await _mount("all_nell")
	var data := Save.serialize_game(game)
	for key in ["shift_crew","boot_x","boot_to"]:
		data.level_states[CH].erase(key)
	for n in [1,2,3]:
		data.level_states[CH].notes = n
		game._restore_game(data.duplicate(true),"")
		await physics_frame
		var st: Dictionary = game._state()
		check(st.notes == n and st.shift_crew == "","legacy horn progress %s" % n)
		check((_job().token != null) == (n<3),"legacy wage %s" % n)
		if n == 3:
			_stand("sorters")
			game._use()
			game._use()
			check(st.shift_crew == "" and game.level_root.get_meta("expedition").gates[0].collision_layer == 0,"old open wall")
		else:
			_horn(E.ORDER[n])
			check(st.notes == n+1,"legacy next horn")


func _hunt(frames: int) -> void:
	for i in frames:
		await physics_frame
		game.elapsed += DT
		E.step(game,game._state(),DT)
		game._update_enemies(DT)
		E.FieldSound.tick_noises(game.noise_events,DT)


func _sorters() -> void:
	await _mount("all_nell")
	await _walk(Shift.DESK+Vector3(0,0,1.6))
	_stand("clerks")
	game._use()
	_hire("sorters")
	_stand("runners")
	game._use()
	game._use()
	check(game._state().shift_crew == "sorters" and game.story_flags.count("relay_wage")==1,"cannot buy twice")
	_place(Shift.CORD+Vector3.BACK)
	game._use()
	check(game.noise_events.is_empty() and game._state().notes==0,"cord needs Rain")
	_horn(1)
	_place(E.HORNS[0]+E.HORNS[0].direction_to(Shift.CORD)*2.3)
	check(E.interact(game).contains("SOUND ROOT"),"pull cannot steal the Root prompt")
	_place(Shift.CORD+Vector3.BACK)
	game._use()
	check(game._state().notes == 1 and game.noise_events.back().pos == E.HORNS[1],"remote Rain")
	_place(Vector3(-18,0,-5))
	await _hunt(105)
	for hunter in game.enemies:
		if hunter.get_meta("id") == "basin_hunter_1":
			check(hunter.position.distance_to(E.HORNS[1]) < 3.0,"east hunter closes on Rain")
	await _hunt(249)
	for hunter in game.enemies:
		print("Return line ",hunter.get_meta("id")," -> ",hunter.position)
		check(hunter.position.x > 12,"crossed to Rain from "+str(hunter.get_meta("id")))
	_finish("sorters")


func _runners() -> void:
	await _mount("left_clerks")
	_hire("runners")
	_place(E.HORNS[1]+E.HORNS[1].direction_to(Shift.REELS[1])*2.3)
	check(E.interact(game).contains("SOUND RAIN"),"reel cannot steal the Rain prompt")
	_place(Shift.REELS[1]+Vector3.BACK)
	game._use()
	_place(Vector3(0,0,18))
	await _hunt(475)
	for hunter in game.enemies:
		print("West reel ",hunter.get_meta("id")," -> ",hunter.position)
		check(hunter.position.x < -12,"hunter reached stairs")
	_place(Shift.REELS[1]+Vector3.BACK)
	game._use()
	_place(Vector3(0,0,18))
	await _hunt(475)
	for hunter in game.enemies:
		print("East reel ",hunter.get_meta("id")," -> ",hunter.position)
		check(hunter.position.x > 12,"hunter reached east path")
	_place(Shift.REELS[0]+Vector3.BACK)
	game._use()
	E.step(game,game._state(),1.5)
	var x: float = game._state().boot_x
	check(x>0 and x<Shift.LIMIT,"mid-pull")
	# Finish the optional game on a return trip to VII. They left the rig.
	game.level_states.ch7_relay.relay_game = "played"
	check(Save.write_save(game),"mid-pull quicksave")
	game._load_game(false)
	await physics_frame
	var st: Dictionary = game._state()
	check(st.shift_crew == "runners" and _job().token == null,"later City post cannot refund a wage")
	check(not _job().staff.visible and not _job().cards.has("runners"),"posted children are gone")
	check(is_equal_approx(x,_job().boot.position.x),"reload boot position")
	E.step(game,st,.2)
	check(st.boot_x < x and game.noise_events.back().pos.x < x,"boot still moving west")
	_finish("runners")
	var stopped: float = st.boot_x
	var count: int = game.noise_events.size()
	_place(Shift.REELS[0]+Vector3.BACK)
	game._use()
	E.step(game,st,1.)
	check(st.boot_x == stopped and count == game.noise_events.size(),"no work after shift")


func _discord(crew: String) -> void:
	await _mount("all_archive")
	game.level_states.ch5_orchard.heart_choice = "caelen"
	if crew != "":
		_hire(crew)
		check(game.journal_entries.back().body.contains("clean sheet"),"fresh correction")
	var st: Dictionary = game._state()
	_horn(1)
	_horn(2)
	check(st.notes == (0 if crew=="" else 1),"discord progress "+crew)
	check(st.alarm and game.enemies.size()==6,"alarm brings help "+crew)
	_horn(2)
	check(game.enemies.size()==6 and st.notes == (0 if crew=="" else 1),"no duplicate reinforcements")
	check(Save.write_save(game),"save alarm")
	game._load_game(false)
	await physics_frame
	check(game._state().alarm and game.enemies.size()==6,"restore alarm")
	_finish(crew)


func _glass() -> void:
	await _mount("")
	check(game.enemies.size()==4,"two pairs waiting")
	_horn(1)
	var rt: Dictionary = game.level_root.get_meta("expedition")
	check(not rt.bed.visible,"first sound is safe")
	_horn(1)
	check(rt.bed.visible and rt.bed.position==E.HORNS[1],"Rain warns at the pipe")
	E.step(game,game._state(),1.)
	check(Save.write_save(game,true),"save with glass rising")
	game.hurt_cooldown = 0.
	game._hurt(9999)
	game._get_up()
	await physics_frame
	var st: Dictionary = game._state()
	rt = game.level_root.get_meta("expedition")
	check(game.hp>0 and rt.bed.visible and st.notes==1,"get up with a full warning")
	var hunter = game.enemies[0]
	hunter.position = E.HORNS[1]+Vector3.LEFT*2
	game.hp = 3
	game.settings.reduced_motion = true
	game.settings.reduced_effects = true
	for i in 22:
		E.step(game,st,.1)
	check(game.hp==3 and hunter.get_meta("hp")==110,"nothing before the return")
	game.hurt_cooldown = 0.
	E.step(game,st,.15)
	check(game.hp==1 and game.flash<=.25 and game.camera_shake<=.05,"nonlethal, dim and still")
	check(hunter.get_meta("hp")==55 and hunter.get_meta("stagger")>1.,"glass catches the hunter")
	E.step(game,st,.2)
	check(hunter.get_meta("hp")==55 and st.glass_call=="","one strike per call")
	_horn(0)
	_horn(0)
	check(rt.bed.position==E.HORNS[0] and st.notes==2,"Root moves the trap without losing Rain")
	var old := Save.serialize_game(game)
	var legacy: Dictionary = old.level_states[CH]
	legacy.erase("glass_call")
	legacy.erase("far_pair")
	legacy.dead = ["basin_hunter_1","basin_hunter_-1"]
	game._restore_game(old,"")
	await physics_frame
	check(game.enemies.is_empty(),"legacy cleared basin")
	_horn(2)
	check(game._state().notes==3,"Sun still opens an empty basin")


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	Smoke.TestAudio.install(game)
	await _eligibility()
	await _old_saves()
	await _sorters()
	await _runners()
	await _discord("clerks")
	await _discord("")
	await _glass()
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("EXPEDITION SHIFT PASS: crews, checkpoints, legacy saves, hunter paths, discord, signals")
	quit(failures)
