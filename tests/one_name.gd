extends "res://tests/cathedral.gd"

const K = preload("res://scripts/chapters/kiln_impressions.gd")
const Sleeper = preload("res://scripts/chapters/iron_sleeper.gd")
const Memory = preload("res://scripts/depth/remembrance.gd")
var spoken: Array[String] = []


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.narrative.line_started.connect(func(id: String): spoken.append(id))
	for family: String in ["Hart", "Hare", ""]:
		await _read(family)
		await _hooks(family)
	var old := Save.serialize_game(game)
	old.level_states.ch3_kiln.erase("tithe_name")
	old.level_states.ch13_iron.taken.clear()
	game._restore_game(old, "")
	await physics_frame
	check(Memory.fact(game, "tithe_name") == "", "old save has no reading")
	await _hooks("")
	game.audio_3d.stop_all()
	if not failures:
		print("ONE NAME PASS — both readings, unmarked, legacy, silent, equal supplies, saves")
	quit(1 if failures else 0)


func _read(family: String):
	game._init_level_states()
	game.story_flags.clear()
	game.story_flags.append("hesk_home")
	game.journal_entries.clear()
	game._load_chapter("ch3_kiln", true, false)
	await physics_frame
	game.player.position = K.LECTERN + Vector3(0, 0, 1.3)
	game._use()
	K.step(game, 0)
	var plate: Label3D = game.level_root.get_meta("kiln_impressions").plate
	check(plate.visible and game._state().read_tithe_roll, "read the Roll first")
	var strokes := plate.find_children("*", "Label3D", true, false)
	check(strokes.size() == 1 and strokes.front().is_visible_in_tree(), "both strokes on the plate")
	game.player.position = K.LECTERN.move_toward(game.aqueduct_valve.position + Vector3.UP, 2.05)
	game._update_prompt()
	check("PUMP UNPOWERED" in game.labels.prompt.text, "the valve keeps its reach")
	for side: int in [-1, 1]:
		game.player.position = K.LECTERN + Vector3(.65 * side, 0, 1.3)
		game._update_prompt()
		check(("WRITE IDA HART" if side < 0 else "WRITE IDA HARE") in game.labels.prompt.text, "preview either side")
	check(Memory.fact(game, "tithe_name") == "", "preview changes nothing")
	if family != "":
		game.player.position.x = K.LECTERN.x + (-.65 if family == "Hart" else .65)
		game._use()
		game.player.position.x = 2 * K.LECTERN.x - game.player.position.x
		check(K.interact(game).is_empty(), "cannot overwrite")
		check(Memory.ledger(game) == PackedStringArray(["I wrote down Ida %s." % family]), "only the chosen name")
	else:
		check(Memory.ledger(game).is_empty(), "nothing written")
	game.player.position = K.LECTERN + Vector3.BACK * 3
	K.step(game, 0)
	check(not plate.visible, "put the plate down")
	game.level_states.ch5_orchard.heart_choice = "ilse" if family == "Hare" else "caelen"
	check(Save.write_save(game), "save before the train")
	game._init_level_states()
	game._load_game()
	check(Memory.fact(game, "tithe_name") == family and Memory.hesk(game) == "hesk_home", "reading and privacy survive")
	check(Memory.mute(game) == (family != "Hare"), "voice survives")
	game._load_chapter("ch13_iron", true, false)
	await physics_frame


func _hooks(family: String):
	var ida := 1 if family == "Hare" else -1
	var hooks: Dictionary = game.level_root.get_meta("sleeper").hooks
	spoken.clear()
	game.player.position = Sleeper.LOCKER + Vector3(0, 0, -.7)
	check(Sleeper.interact(game, false).is_empty(), "not through the locker")
	for side: int in [ida, -ida]:
		var owner := ("IDA " + family.to_upper()).strip_edges() if side == ida else "NED COLE"
		var tag := false
		for label: Label3D in game.level_root.find_children("*", "Label3D", true, false):
			if label.text == owner and label.global_position.distance_to(hooks[side].flask.global_position) < .8:
				tag = true
		check(tag and (hooks[side].flask.position.x - Sleeper.LOCKER.x) * side > 0, "label and flask on the same side for " + owner)
		game.player.position = Sleeper.LOCKER + Vector3(side * .69, 0, 1.6)
		game.flasks = 5
		game._use()
		check(hooks[side].flask.visible, "full pack leaves the flask")
		game.flasks = 2
		game._update_prompt()
		check(owner in game.labels.prompt.text, "right belongings for " + owner)
		game._use()
		game._use()
		check(not hooks[side].flask.visible and game.flasks == 3, "one flask per hook")
	check(spoken.is_empty(), "nobody speaks")
	check(Save.write_save(game), "save after collecting")
	game._load_game()
	await physics_frame
	for hook in game.level_root.get_meta("sleeper").hooks.values():
		check(not hook.flask.visible, "nothing paid twice")
