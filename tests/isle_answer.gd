extends "res://tests/isle_brake.gd"
## Seraphina's question at the post-glass, and a blade lowered in front of the Witness.

const Answer = preload("res://scripts/chapters/isle_answer.gd")
const Witness = preload("res://scripts/chapters/isle_witness.gd")
const SPOTS := {"file": -.9, "join": 0.0, "away": .9}


func _stand(side: String) -> void:
	_at(Answer.GLASS + Vector3(SPOTS[side], 0, 1.1))


func _answer(st: Dictionary, side: String) -> void:
	_stand(side)
	check(_use().contains("READ THE GLASS"), side + ": no question")
	check(_lines().contains("whose name"), side + ": question not asked")
	check(_use().contains("HOLD E"), side + ": no hold prompt")
	game.unpick_held = true
	await _tick(st, .6)
	game.unpick_held = false
	await _tick(st, .1)
	check(st.answer_choice == "", side + ": letting go still answered")
	_use()
	game.unpick_held = true
	game.narrative.clear_dialogue()
	await _tick(st, 1.4)
	game.unpick_held = false
	check(st.answer_choice == side, "%s: not answered (%s)" % [side, st.answer_choice])


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await process_frame
	game.set_physics_process(false)
	game.set_process(false)

	# Clear until the blade is settled; reachable, and clear of the stone's own marks.
	var st := await _load({})
	_stand("join")
	check(Isle.interact(game, false).contains("CLEAR, FOR NOW"), "the glass speaks before the blade is settled")
	for leg: Array in [[Vector3(0, 0, -60), Vector3(-7.5, 0, -63)], [Vector3(-7.5, 0, -63), Answer.GLASS + Vector3(-.9, 0, 1.1)], [Vector3(-7.5, 0, -63), Answer.GLASS + Vector3(.9, 0, 1.1)]]:
		check(_can_walk(leg[0], leg[1]), "blocked between %s and %s" % leg)
	_choose(st, Story.MEND)
	_at(Story.MEND)
	check(Isle.interact(game, false).contains("MENDED"), "the glass took over the stone's prompt")

	# She told him in the Kiln, and he found the notch.
	game.story_flags.append_array(["kiln_confession", "lockyard_mercy_notch"])
	game.level_states["ch6_register"] = {"column_choice": "sign"}
	game.level_states["ch15_watch"] = {"account_choice": "file"}
	for side: String in SPOTS:
		game.story_flags.erase("isle_answer")
		st = await _load({"isle_choice": "mend", "isle_done": true})
		await _answer(st, side)
		var said := _lines()
		check(said.contains("Rusk has us both") and said.contains("your line from before"), side + ": she forgot what she knows: " + said)
		await _tick(st, 2.5)
		var rt := Answer.runtime(game)
		check(rt.page.visible and rt.words.text.contains("SERAPHINA") and not rt.stamp.visible, side + ": wrong page")
		check(rt.sword.visible == (side == "join") and rt.tied.visible == (side == "away"), side + ": wrong things on the ledge")
		st = await _mount(st)
		_stand(side)
		await _tick(st, .1)
		check(st.answer_choice == side and Answer.runtime(game).page.visible and Isle.interact(game, false).contains("LOOK AT THE PAGE"), side + ": answer lost on reload")

	# Asked and left alone.
	st = await _load({"isle_choice": "mend", "isle_done": true})
	_stand("file")
	_use()
	_at(Vector3(0, 0, -50))
	await _tick(st, .2)
	check(st.answer_choice == "" and not Answer.runtime(game).asked, "walking off should not answer")

	# She never told him; he shared the sword; he has no voice.
	for id in ["kiln_confession", "lockyard_mercy_notch", "isle_answer"]:
		game.story_flags.erase(id)
	game.level_states["ch6_register"] = {}
	game.level_states["ch15_watch"] = {}
	game.level_states["ch5_orchard"] = {"heart_choice": "caelen"}
	st = await _load({"isle_choice": "share", "isle_done": true})
	_stand("join")
	check(not _use().contains("BLADE") and not Isle.interact(game, false).contains("JOIN"), "there is no blade to show after sharing it")
	check(_lines().contains("This is the Register") and not _lines().contains("filings"), "she knows a notch nobody told her about")
	st = await _load({"isle_choice": "share", "isle_done": true})
	await _answer(st, "join")
	check(_lines().contains("stamped") and not _lines().contains("four others") and not _lines().contains("my name"), "an official answer confesses: " + _lines())
	check(Answer.runtime(game).stamp.visible and not Answer.runtime(game).sword.visible, "wrong official form")

	# The Witness: a blade lowered on purpose stops her; raising it starts her again.
	st = await _load({})
	st.witness_done = false
	st.witness_yielded = false
	st.witness_stance = 3
	st = await _mount(st)
	_at(Vector3(0, 0, -45.5))
	game.pitch = 0.0
	var boss: Node3D = Witness._boss(game)
	await _tick(st, 2.0)
	check(str(boss.get_meta("witness_state")) != "regard", "she stopped for somebody who had not lowered anything")
	game.pitch = -1.0
	var stopped := false
	for i in 400:
		game.hp = game.max_hp
		_at(boss.global_position + Vector3(0, 0, 4.0))
		Isle.step(game, st, DT)
		if str(boss.get_meta("witness_state")) == "regard":
			stopped = true
			break
	check(stopped, "she never noticed a lowered blade")
	var hp: int = game.hp
	for i in 150:
		Isle.step(game, st, DT)
	check(str(boss.get_meta("witness_state")) == "regard" and game.hp == hp and not st.witness_done, "she struck a lowered blade, or gave up on her own")
	game.pitch = 0.0
	Isle.step(game, st, DT)
	check(str(boss.get_meta("witness_state")) == "idle", "raising the blade should start her again")
	game.pitch = -1.0
	for i in 400:
		game.hp = game.max_hp
		_at(boss.global_position + Vector3(0, 0, 2.2))
		Isle.step(game, st, DT)
		if str(boss.get_meta("witness_state")) == "regard":
			break
	check(_use().contains("OFFER THE TWO HALVES") and st.witness_done, "the halves can't be offered while she waits")

	print("ISLE ANSWER %s" % ("PASS: file, join, away, walk off, reload, official form, lowered blade" if failures == 0 else "FAILED"))
	game.audio_3d.stop_all()
	game.free()
	await create_timer(.2).timeout
	quit(1 if failures else 0)
