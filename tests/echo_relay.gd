extends SceneTree

## Chapter VII's hardest choice, echoed in Chapters XIII and XVI.
## The sleeper rack and the camp muster build a distinct scene for every value
## of the Relay line, pay once, cap their supplies, survive a reload, roll back
## on a chapter restart, stay reachable and clear of the chapter's own prompts.

const Bunks = preload("res://scripts/echoes/relay_bunks.gd")
const Muster = preload("res://scripts/echoes/relay_muster.gd")
const Echoes = preload("res://scripts/echoes/echoes.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const Save = preload("res://scripts/save_system.gd")
const Iron = preload("res://scripts/chapters/chapter_13_iron.gd")
const Exp = preload("res://scripts/chapters/chapter_16_expedition.gd")

const VALUES := ["all_nell", "all_archive", "left_sorters", "left_runners", "left_clerks", ""]

var game
var failures := 0
var clearance := PhysicsShapeQueryParameters3D.new()


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		printerr("ECHO RELAY TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", msg)


var played := false


func _set_line(value: String) -> void:
	game.level_states["ch7_relay"] = {"line_choice": value}
	if played:
		game.level_states["ch7_relay"]["relay_game"] = "played"


func _mount(chapter: String, value: String) -> void:
	_set_line(value)
	game._load_chapter(chapter, true, false)
	await physics_frame
	await physics_frame


func _pos(v: Vector3) -> void:
	game.player.position = v
	game.player.velocity = Vector3.ZERO


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))


func _capsule_fits(feet: Vector3) -> bool:
	clearance.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * 1.01)
	return game.get_world_3d().direct_space_state.intersect_shape(clearance, 1).is_empty()


func _reachable(anchor: Vector3, approach: Vector3, label: String) -> void:
	var down := _ray(approach + Vector3.UP * 2.5, approach + Vector3.DOWN * 2.0)
	check(not down.is_empty() and absf((down.position as Vector3).y) < 0.1, label + " floor not under the approach")
	check(_capsule_fits(approach), label + " player capsule does not fit at the approach")
	_pos(approach)
	check(not Echoes.interact(game).is_empty(), label + " prompt not reachable")


func _in_open(at: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at
	q.collision_mask = 1
	return game.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()


func _signature(came_up: Array, burned: bool) -> String:
	return str(came_up) + "|" + str(burned)


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame
	game.set_process(false)
	var capsule: CollisionShape3D = game.player.get_child(0) as CollisionShape3D
	clearance.collision_mask = 1
	clearance.shape = capsule.shape

	# ---------------------------------------------------------------------
	# Sleeper rack: every value builds a distinct, reachable scene.
	# ---------------------------------------------------------------------
	var seen := {}
	for value: String in VALUES:
		await _mount("ch13_iron", value)
		var rt: Dictionary = game.level_root.get_meta("relay_bunks")
		check(not rt.is_empty(), "relay_bunks runtime missing for %s" % value)
		var came_up: Array = rt.came_up
		var burned: bool = rt.burned
		var lit := 0
		for lamp: Dictionary in rt.lamps:
			if bool(lamp.lit):
				lit += 1
		check(lit == came_up.size(), "bunks lamp count wrong for %s (%d vs %d)" % [value, lit, came_up.size()])
		var sig := _signature(came_up, burned)
		check(not seen.has(sig), "bunks scene not distinct for %s (dup %s)" % [value, seen.get(sig, "?")])
		seen[sig] = value
	check(seen.size() == VALUES.size(), "bunks did not produce %d distinct scenes" % VALUES.size())

	# Reachability and prompt isolation on the sleeper.
	await _mount("ch13_iron", "left_sorters")
	_reachable(Bunks.RACK, Bunks.RACK + Vector3(0, 0.1, -1.8), "bunks")
	_pos(Bunks.RACK + Vector3(0, 0.1, -1.8))
	check(Iron.interact(game, false) == "", "bunks prompt hides a chapter prompt")
	# The centre aisle stays clear beside the rack.
	check(_capsule_fits(Vector3(0, 0.1, 32.0)), "sleeper centre aisle blocked")
	check(_capsule_fits(Vector3(1.5, 0.1, 31.0)), "sleeper aisle east side blocked")
	# The stove keeps its own prompt.
	_pos(Vector3(3.6, 0.1, 16.0))
	check(Echoes.interact(game) == "", "bunks prompt leaks onto the stove")

	# ---------------------------------------------------------------------
	# Sleeper claim: pays once, caps supplies, reload keeps, restart rolls back.
	# ---------------------------------------------------------------------
	game.story_flags.erase("echo/relay_bunks")
	await _mount("ch13_iron", "left_sorters")
	game.flasks = 4
	_pos(Bunks.RACK + Vector3(0, 0.1, -1.8))
	check(Echoes.interact(game, false) == "[ E ] TAKE WHAT THEY LEFT YOU", "bunks prompt text")
	Echoes.interact(game, true)
	check(game.flasks == 5, "bunks flask not capped at 5")
	Echoes.interact(game, true)
	check(game.flasks == 5 and Remembrance.claimed(game, Bunks.CLAIM_ID), "bunks claim paid twice")
	check(Echoes.interact(game, false) == "THE RELAY RACK  •  THE REST IS THEIRS", "bunks taken prompt")
	var saved := Save.serialize_game(game)
	game._restore_game(saved, "")
	await physics_frame
	await physics_frame
	check(Remembrance.claimed(game, Bunks.CLAIM_ID), "bunks claim lost on reload")
	check(not game.level_root.get_meta("relay_bunks").gift.visible, "bunks gift came back on reload")
	var rt: Dictionary = game.level_root.get_meta("relay_bunks")
	for n: Variant in rt.contents:
		check((n as Node3D).visible, "survivors keep their belongings")

	game.story_flags.erase("echo/relay_bunks")
	await _mount("ch13_iron", "left_sorters")
	game.flasks = 2
	_pos(Bunks.RACK + Vector3(0, 0.1, -1.8))
	Echoes.interact(game, true)
	check(game.flasks == 3, "bunks flask gain wrong")
	game._restart_chapter()
	await physics_frame
	await physics_frame
	check(not Remembrance.claimed(game, Bunks.CLAIM_ID), "bunks claim not rolled back by restart")
	rt = game.level_root.get_meta("relay_bunks")
	check(rt.gift.visible, "bunks gift not restored by restart")

	# Caps for the other reward kinds.
	game.story_flags.erase("echo/relay_bunks")
	await _mount("ch13_iron", "all_nell")
	game.green_mana = game.max_mana - 10
	_pos(Bunks.RACK + Vector3(0, 0.1, -1.8))
	Echoes.interact(game, true)
	check(game.green_mana == game.max_mana, "all_nell green mana not clamped")
	game.story_flags.erase("echo/relay_bunks")
	await _mount("ch13_iron", "all_archive")
	game.mana = game.max_mana - 10
	_pos(Bunks.RACK + Vector3(0, 0.1, -1.8))
	Echoes.interact(game, true)
	check(game.mana == game.max_mana, "all_archive mana not clamped")

	# ---------------------------------------------------------------------
	# Camp muster: distinct scenes, true hint, claim once.
	# ---------------------------------------------------------------------
	seen = {}
	for value: String in VALUES:
		await _mount("ch16_expedition", value)
		var mrt: Dictionary = game.level_root.get_meta("relay_muster")
		check(not mrt.is_empty(), "relay_muster runtime missing for %s" % value)
		for g: String in Muster.GROUPS:
			var stood := 0
			for part: Node in game.level_root.get_children():
				if str(part.name).trim_suffix("2") in {"sorters": ["muster_pole"], "runners": ["muster_staff"], "clerks": ["muster_stamp"]}[g]:
					stood += 1
					check(_in_open((part as Node3D).global_position), "%s tool is buried in a solid for %s" % [g, value])
			check(stood == (1 if mrt.came_up.has(g) else 0), "%s tool count wrong for %s" % [g, value])
		var sig := _signature(mrt.came_up, mrt.burned)
		check(not seen.has(sig), "muster scene not distinct for %s (dup %s)" % [value, seen.get(sig, "?")])
		seen[sig] = value
	check(seen.size() == VALUES.size(), "muster did not produce %d distinct scenes" % VALUES.size())

	await _mount("ch16_expedition", "left_sorters")
	_reachable(Muster.MUSTER, Muster.MUSTER + Vector3(0, 0.1, 1.8), "muster")
	_pos(Muster.MUSTER + Vector3(0, 0.1, 1.8))
	check(Exp.interact(game, false) == "", "muster prompt hides a chapter prompt")

	game.story_flags.erase("echo/relay_muster")
	await _mount("ch16_expedition", "left_sorters")
	_pos(Muster.MUSTER + Vector3(0, 0.1, 1.8))
	check(Echoes.interact(game, false) == "[ E ] READ THE MUSTER TALLY", "muster prompt text")
	Echoes.interact(game, true)
	check(Remembrance.claimed(game, Muster.CLAIM_ID), "muster claim failed")
	Echoes.interact(game, true)
	check(Remembrance.claimed(game, Muster.CLAIM_ID), "muster claim paid twice")
	check(Echoes.interact(game, false) == "THE MUSTER  •  READ", "muster read prompt")
	var mrt: Dictionary = game.level_root.get_meta("relay_muster")
	check((mrt.hint as Label3D).visible, "muster hint not revealed")

	# Runners who left with the City post in VII send a letter instead of standing here.
	for value: String in ["left_clerks", "all_nell", "all_archive", "left_sorters", "left_runners"]:
		played = true
		await _mount("ch16_expedition", value)
		var names := {}
		for part: Node in game.level_root.get_children():
			names[str(part.name)] = true
		check(names.has("muster_letter") == (value != "left_runners"), "letter for %s" % value)
		check(not names.has("muster_staff"), "the runners cannot be in the camp too, %s" % value)
		var page: String = Muster._journal(value, true)
		check(page.contains("Statue") == (value in ["left_clerks", "all_nell"]), "their one word, %s" % value)
	played = false

	# Text limits on the journal bodies and prompts written above.
	for entry: Variant in game.journal_entries:
		var e := entry as Dictionary
		if str(e.id).begins_with("echo_bunks") or str(e.id).begins_with("echo_muster"):
			check(str(e.body).length() <= 420, "journal body too long: %s" % e.id)
			check(str(e.title).length() <= 90, "title too long: %s" % e.id)

	if failures == 0:
		print("ECHO RELAY PASS: sleeper rack and camp muster for all six Relay lines")
	quit(mini(failures, 1))
