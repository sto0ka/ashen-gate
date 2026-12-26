extends "res://tests/relay_line.gd"

## The crews of the Last Line as people: overheard arguments, answers, the muster
## and Dot's capsule. Optional throughout, so the first run ignores all of it.

const Voices = preload("res://scripts/chapters/relay_voices.gd")

var heard: Array[String] = []


func _start(extra := {}, orchard := "", flags: Array = []) -> Dictionary:
	var state := {"exchange_done": true, "line_entered": true, "line_revealed": true, "line_intro": 4}
	state.merge(extra, true)
	var st := await _mount(state, orchard, flags)
	game.narrative.clear_dialogue()
	heard.clear()
	return st


## Where to stand at a horn: -1 left of it, 0 square on, 1 right.
func _horn(id: String, side: float) -> Vector3:
	var pk: Dictionary = Relay.POCKETS[id]
	var yaw: float = pk.rot
	return (pk.tube as Vector3) + Vector3(sin(yaw), 0, cos(yaw)) * 0.9 + Voices._right(yaw) * side


## Presses use, and returns the prompt that was showing. `heard` gets the lines.
func _press(st: Dictionary, at: Vector3) -> String:
	game.narrative.clear_dialogue()
	var prompt := _use(st, at)
	heard.clear()
	var n: Node = game.narrative
	if not n.get_active_line().is_empty():
		heard.append("%s: %s" % [n._active.speaker, n._active.line])
	for l: Dictionary in n.queue:
		heard.append("%s: %s" % [l.speaker, l.line])
	return prompt


func _answer(st: Dictionary, id: String, side: float) -> void:
	_press(st, _horn(id, 0))
	_check(st.line_voices[id] == "spoken", id + ": first word should only be a first word")
	_press(st, _horn(id, 0))
	_check(st.line_voices[id] == "asked" and heard.size() == 2, "%s: should overhear two people (%s)" % [id, heard])
	_check(heard.size() == 2 and heard[0].get_slice(" ", 0) != heard[1].get_slice(" ", 0), id + ": same person arguing with themself")
	var plates: Array = Relay.runtime(game).plates[id]
	_tick(st, DT)
	_check(plates[0].visible and plates[1].visible, id + ": answers are not posted by the horn")
	_check(_press(st, _horn(id, 0)).contains("LISTEN AGAIN") and st.line_voices[id] == "asked", id + ": standing square must not answer")
	var want: String = Voices.ANSWERS[id][1 if side > 0 else 0]
	# The words on the player's right really are on the right-hand answer.
	var plate: Label3D = plates[1 if side > 0 else 0]
	_check((plate.position - _horn(id, 0)).dot(Voices._right(Relay.POCKETS[id].rot)) * side > 0 and plate.text == Voices.PLATES[want], id + ": plate on the wrong side")
	_check(_press(st, _horn(id, side)).contains(Voices.PLATES[want]), id + ": prompt does not name the answer")
	_check(st.line_voices[id] == want and heard.size() == 2, "%s: answer not taken (%s)" % [id, st.line_voices])
	_tick(st, DT)
	_check(not plates[0].visible, id + ": answers still posted")
	_press(st, _horn(id, -side))
	_check(st.line_voices[id] == want and heard.size() == 1, id + ": answered twice")


func _figure(id: String, i: int) -> Dictionary:
	for f: Dictionary in Relay.runtime(game).figures:
		if f.id == id and f.i == i:
			return f
	return {}


func _finish(st: Dictionary, crews: Array) -> void:
	for id: String in crews:
		_lift(st, id)
	_use(st, Relay.GATE_PANEL)
	_check(st.line_done, "line did not settle")
	_tick(st, 26.0)
	for f: Dictionary in Relay.runtime(game).figures:
		_check(Voices.arrived(f), "%s %d never reached the muster" % [f.id, f.i])
		_check(absf(angle_difference(f.node.rotation.y, f.yaw)) < 0.05, "%s %d faces the wrong way" % [f.id, f.i])


func _talk(st: Dictionary, id: String, i := 0) -> String:
	var f := _figure(id, i)
	_check(_press(st, f.target).contains("TALK TO"), "%s cannot be spoken to at the muster" % id)
	return heard[0] if heard.size() == 1 else ""


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# 1. Nobody spoken to, Dot never trained: the old route, untouched.
	var st := await _start()
	_finish(st, ["sorters", "runners"])
	_check(st.line_choice == "left_clerks" and st.line_voices.values().filter(func(v): return v != "").is_empty(), "silence was recorded as an answer")
	_check(_journal("line_left_clerks").contains("The clerks had asked for it. That doesn't make it lighter. The last"), "original clerk entry changed")
	var rt: Dictionary = Relay.runtime(game)
	_check(rt.gap.visible and rt.gap.position.is_equal_approx(Relay.MUSTER + Vector3(4, 0, 0)), "no lamp where the clerks would stand")
	_check(not _figure("runners", 1).lamp.visible, "Jory should have put his lamp down")
	_check(_figure("sorters", 0).yaw != 0.0 and _figure("sorters", 0).lamp_mode == "low", "the others should turn to the well")
	_check(not rt.capsule.visible, "Dot was never asked")
	_check(_press(st, Voices.DISPATCH).contains("RING DISPATCH") and heard.is_empty() and not st.line_blankets, "nobody should answer at Dispatch")
	_check(_press(st, _horn("clerks", 0)).contains("SEALED") and heard.is_empty(), "a sealed well spoke")

	# 2. Every answer on both sides, voiced; no answer moves the machinery.
	for side: float in [-1.0, 1.0]:
		st = await _start()
		for id: String in Relay.ORDER:
			_answer(st, id, side)
			_check(heard[0].contains("DOWN THE TUBE"), "tube speaker label missing")
		_check(st.line_charges == 2 and st.line_lifted.is_empty() and st.line_route == "" and not st.line_done, "talking changed the line")
		st = await _mount(_json(st))
		_check(Voices.answer(st, "runners") == Voices.ANSWERS.runners[1 if side > 0 else 0], "answer lost on reload")

	# 3. "You're next", and then they weren't. Dot was trained but didn't stay.
	st = await _start({"drill_taught": true})
	_answer(st, "runners", -1)
	_answer(st, "clerks", -1)
	_finish(st, ["sorters", "clerks"])
	_check(_journal("line_left_runners").contains("I had told them they were next."), "broken promise missing from the journal")
	_check(_talk(st, "clerks").contains("You told them they were next"), "Lisk should have heard the promise")
	_check(_talk(st, "sorters").begins_with("MARRIT"), "Marrit silent")
	_check(not _figure("sorters", 1).lamp.visible, "Osk should keep the runners' place")
	_check(not Relay.runtime(game).capsule.visible, "training alone should not send the capsule")
	_press(st, Voices.DISPATCH)
	_check(heard.size() == 1 and heard[0].contains("I still left it to you") and not st.line_blankets, "trained Dot reply wrong: %s" % str(heard))

	# 4. Dot handled it, everyone up: Bess goes to Marrit, clerks step forward.
	st = await _start({"drill_taught": true, "drill_helped": true, "nell_saved": true})
	_answer(st, "sorters", 1)
	_answer(st, "clerks", 1)
	_lift(st, "clerks")
	_tick(st, 12.0)
	var back: float = _figure("clerks", 0).node.position.z
	_check(_figure("clerks", 1).target.x - _figure("clerks", 0).target.x > 2.0, "Lisk should stand apart from Crewe")
	_check(_talk(st, "clerks").contains("keep to the back"), "waiting line missing")
	_check(not Relay.runtime(game).capsule.visible, "capsule came before the line settled")
	_lift(st, "runners")
	_use(st, Relay.SIGNAL_DESK)
	_use(st, Relay.CROSS_FEED)
	_finish(st, ["sorters"])
	_check(st.line_choice == "all_nell", "Nell's route changed")
	rt = Relay.runtime(game)
	_check(_figure("clerks", 0).node.position.z > back + 1.0, "clerks should step forward")
	_check(_figure("runners", 2).node.position.distance_to(_figure("sorters", 0).node.position) < 1.4, "Bess should go to Marrit")
	_check(not rt.gap.visible, "nobody is missing")
	_check(rt.capsule.visible, "Dot's capsule did not arrive")
	_check(_press(st, Voices.DISPATCH).contains("OPEN THE CAPSULE") and st.line_blankets and heard.size() == 2, "capsule did not open")
	_check(rt.figures.size() == 12 and rt.figures.all(func(f): return f.shawl.visible), "blankets not worn")
	st = await _mount(_json(st))
	rt = Relay.runtime(game)
	_check(not rt.capsule.visible and rt.figures.all(func(f): return f.shawl.visible), "blankets lost on reload")
	_check(_figure("runners", 2).node.position.is_equal_approx(_figure("runners", 2).target), "muster not restored")

	# 5. Dot's capsule waits through a reload; the spare blankets have a place.
	st = await _start({"drill_helped": true})
	_finish(st, ["runners", "clerks"])
	st = await _mount(_json(st))
	rt = Relay.runtime(game)
	_check(rt.capsule.visible and rt.gap.visible and not rt.folded.visible, "capsule or gap not restored")
	_press(st, Voices.DISPATCH)
	_check(rt.folded.visible and rt.folded.get_child_count() == 5, "five blankets should be left for the sorters")

	# 6. Caelen without a voice knocks; Ilse says the rest; he never speaks.
	st = await _start({}, "caelen")
	for id: String in Relay.ORDER:
		_press(st, _horn(id, 0))
		_press(st, _horn(id, 0))
		_check(_press(st, _horn(id, 1)).begins_with("[ E ] KNOCK"), "mute prompt speaks")
		_check(heard[0].begins_with("ILSE:"), "Ilse should speak for him")
		_check(not heard.any(func(l): return l.begins_with("CAELEN:")), "mute Caelen spoke")

	# 7. A private Hesk stays private whatever is asked, and so do the new lines.
	st = await _start({"drill_helped": true}, "", [Hesk.PRIVATE])
	var all_lines := ""
	for id: String in Relay.ORDER:
		_press(st, _horn(id, 0))
		all_lines += str(heard)
		_press(st, _horn(id, 0))
		all_lines += str(heard)
		_press(st, _horn(id, 1))
		all_lines += str(heard)
	_lift(st, "sorters")
	_lift(st, "runners")
	_use(st, Relay.REGISTER_MAIN)
	_finish(st, ["clerks"])
	for id: String in Relay.ORDER:
		all_lines += _talk(st, id)
	for j: Dictionary in game.journal_entries:
		all_lines += str(j.body)
	_check(st.line_choice == "all_archive", "archive route changed")
	_check(not all_lines.contains("Pip"), "private Hesk leaked")

	# 8. Truth when there is a lift for everyone is a different truth.
	st = await _start({"line_lifted": ["sorters", "clerks"], "line_charges": 1, "line_nell_feed": true})
	_answer(st, "runners", -1)
	st = await _start({"line_lifted": ["sorters", "clerks"], "line_charges": 1, "line_nell_feed": true, "line_voices": {"runners": "asked"}})
	_press(st, _horn("runners", 1))
	_check(heard[0].contains("a lift for every well"), "told them there weren't enough when there were")

	# 9. Old saves, finished or damaged, still mount.
	for old: Dictionary in [
		{"line_done": true, "line_choice": "left_runners", "line_lost": "runners", "line_lifted": ["sorters", "clerks"], "line_charges": 0},
		{"line_done": true, "line_choice": "all_nell", "line_lifted": ["sorters", "runners", "clerks"], "line_charges": 0},
		{"line_voices": "nonsense", "line_heard": ["sorters", "runners", "clerks"]},
		{"line_voices": {"clerks": 7, "sorters": "promise"}},
	]:
		st = await _start(_json(old))
		_tick(st, 0.5)
		_check(st.line_voices is Dictionary and Voices.answer(st, "sorters") == "", "old save not repaired")
		for id: String in Relay.ORDER:
			_place(_horn(id, 0))
			_check(Relay.interact(game, false) != "", "no prompt at the %s' tube on an old save" % id)
		if st.line_done:
			_check(_talk(st, "sorters") != "", "old save muster silent")
			_check(_press(st, Voices.DISPATCH).contains("RING"), "old save invented a capsule")

	if failures.is_empty():
		print("RELAY VOICES TEST PASSED")
		quit(0)
	else:
		printerr("RELAY VOICES TEST FAILED: %d" % failures.size())
		quit(1)
