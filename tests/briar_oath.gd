extends SceneTree
## Chapter XVII story layer, standalone: intro, witness, waystones, hedge gate,
## a walk through it, the confirmed and grounded crown choice, reload pose,
## Hesk privacy and guide length. Runs on a bare level root, without a parent
## chapter, so it only exercises briar_oath.gd.
const B = preload("res://scripts/chapters/briar_oath.gd")
const L = preload("res://scripts/level_builder.gd")
var game
var failed: Array[String] = []


func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	call_deferred("_run")


func check(ok: bool, what: String):
	if not ok:
		failed.append(what)
		printerr("BRIAR FAIL: ", what)


func _fresh(st: Dictionary) -> Dictionary:
	# A bare level root carrying only this module and a floor.
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.enemies.clear()
	game.pickups.clear()
	game.level_root = Node3D.new()
	game.add_child(game.level_root)
	game.chapter_id = "ch17_briars"
	game.level_states["ch17_briars"] = st
	L.slab(game.level_root, "test_floor", Rect2(-12, -62, 24, 98), 0, game.mats.stone)
	B.build(game, game.level_root, st)
	return game.level_root.get_meta("briar_oath")


func _at(p: Vector3):
	game.player.position = p + Vector3.UP * .05
	game.player.velocity = Vector3.ZERO


func _entry(id: String) -> String:
	for e in game.journal_entries:
		if e.id == id:
			return e.body
	return ""


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch16_expedition", true, false)
	await physics_frame
	game.set_process(false)
	game.level_states["ch16_expedition"]["signal_choice"] = "walk"
	game.story_flags.append("hesk_home")
	var st := B.default_state()
	st.merge({"keep_done": false, "barrow_done": false, "duel_done": false})
	var rt := _fresh(st)
	var inputs_before: bool = game.player.is_physics_processing()

	# Intro and guide.
	_at(Vector3(0, 0, 34))
	B.step(game, st, .016)
	check(_entry("briars_intro").contains("Eda's people went south"), "intro follows the walk ending")
	check(_entry("briars_intro").contains("missing two"), "intro names the missing thorns")
	check(B.guide(st).text.contains("IRON"), "guide starts west")

	# The witness: an area line, then an optional sit.
	_at(B.WITNESS + Vector3(3, 0, 0))
	B.step(game, st, .016)
	check(rt.heard.has("mender_first"), "road-mender speaks on approach")
	_at(B.WITNESS + Vector3(1.6, 0, 0))
	check(B.interact(game).contains("SIT WITH"), "witness prompt")
	B.interact(game, true)
	check(st.briars_witness, "witness flag")
	var w := _entry("briars_witness")
	check(w.contains("You walked") and w.contains("without a word"), "witness honours walk and private Hesk")
	check(not w.contains("PIP") and not w.contains("Pip"), "private Hesk stays unnamed")

	# Waystones.
	_at(B.IRON_MARK + Vector3(0, 0, 1.4))
	check(B.interact(game).contains("WEST WAYSTONE"), "west stone prompt")
	B.interact(game, true)
	_at(B.SILVER_MARK + Vector3(0, 0, 1.4))
	B.interact(game, true)
	check(st.briars_iron_read and st.briars_silver_read, "both stones read")
	check(_entry("briars_hold").contains("who for?") and _entry("briars_remember").contains("everything?"), "stone journals")

	# The gate holds until both thorns are home.
	var leaf: StaticBody3D = rt.leaves[0]
	check(leaf.collision_layer != 0, "gate shut at start")
	_at(B.GATE + Vector3(0, 0, 2))
	check(B.interact(game).contains("BOTH EMPTY"), "gate reports empty sockets")
	st.keep_done = true
	B.step(game, st, .016)
	check(rt.gate_iron.visible and not rt.gate_silver.visible, "iron thorn set")
	check(leaf.collision_layer != 0, "one thorn is not enough")
	check(B.guide(st).text.contains("SILVER"), "guide turns east")
	check(rt.iron_socket.visible, "west waystone takes its thorn")
	st.barrow_done = true
	for i in 120:
		B.step(game, st, 1. / 60.)
	check(leaf.collision_layer == 0 and leaf.position.y < -4., "gate sinks and stops colliding")
	check(game.story_flags.has("briars_gate"), "gate journal")
	check(B.guide(st).target == B.ARENA, "guide points to the arena")

	# Walk through the opened gate on the real floor.
	_at(Vector3(0, 0, -12))
	var player: CharacterBody3D = game.player
	for tick in 200:
		await physics_frame
		player.velocity = Vector3.FORWARD * 5 + Vector3.DOWN * .5
		player.move_and_slide()
		if player.position.z < -22:
			break
	check(player.position.z < -22, "walked through the gate: %s" % player.position)

	# The site is bare, and refuses a choice, until the duel is won.
	_at(B.WEAR)
	check(B.interact(game).contains("BARE"), "bare stone before duel")
	B.interact(game, true)
	B.interact(game, true)
	check(not st.briars_done and not rt.crown.visible, "no choice before duel")
	st.duel_done = true
	_at(B.SITE + Vector3(0, 0, 5))
	B.step(game, st, .016)
	check(rt.crown.visible and game.story_flags.has("briars_fallen"), "crown appears after duel")

	# Grounded and confirmed.
	_at(B.WEAR + Vector3.UP * 3)
	check(B.interact(game).contains("STAND ON THE GROUND"), "airborne refuses")
	B.interact(game, true)
	B.interact(game, true)
	check(not st.briars_done, "no choice from the air")
	_at(B.WEAR)
	check(B.interact(game).contains("WEAR THE CROWN"), "wear prompt")
	B.interact(game, true)
	check(not st.briars_done and B.interact(game).contains("CONFIRM"), "first press arms")
	for i in 300:
		B.step(game, st, 1. / 60.)
	check(not B.interact(game).contains("CONFIRM"), "arming times out")
	B.interact(game, true)
	B.interact(game, true)
	check(st.briars_done and st.briars_choice == "wear", "wear confirmed")
	check(not rt.crown.visible, "crown worn")
	var end := _entry("briars_end")
	check(end.contains("Eda's people") and end.contains("nobody's business"), "ending honours walk and private Hesk")
	check(not end.contains("Pip"), "ending keeps Hesk private")
	check(_entry("briars_salt").contains("island"), "Chapter XVIII seeded")
	check(B.guide(st).text.contains("SETTLED"), "settled guide")

	# A reload keeps the worn pose; a planted crown flowers.
	rt = _fresh(st)
	check(not rt.crown.visible and not rt.bush.visible and rt.leaves[0].collision_layer == 0, "reload wear pose")
	var st2 := B.default_state()
	st2.merge({"keep_done": true, "barrow_done": true, "duel_done": true})
	rt = _fresh(st2)
	_at(B.PLANT)
	B.interact(game, true)
	B.interact(game, true)
	for i in 240:
		B.step(game, st2, 1. / 60.)
	check(st2.briars_choice == "plant" and rt.bush.visible and rt.bloom >= 1., "plant flowers")
	rt = _fresh(st2)
	check(rt.bush.visible and is_equal_approx(rt.bloom, 1.), "reload plant pose")

	# Every guide line fits.
	for flags in [[false, false, false, false], [true, false, false, false], [false, true, false, false],
			[true, true, false, false], [true, true, true, false], [true, true, true, true]]:
		var g := B.guide({"keep_done": flags[0], "barrow_done": flags[1], "duel_done": flags[2], "briars_done": flags[3]})
		check(g.text.length() <= B.MAX_GUIDE and g.target is Vector3, "guide fits: " + g.text)
	check(game.player.is_physics_processing() == inputs_before, "no input lock")
	game.story_flags.erase("hesk_home")
	game.story_flags.append("hesk_recorded")
	check(B._witness_text(game).contains("PIP HESK") and B._hesk_line(game, st, "plant").contains("Pip Hesk"), "public Hesk named")

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if not failed.is_empty():
		quit(1)
		return
	print("BRIAR PASS: intro, witness, stones, two-thorn gate, walk-through, grounded confirmed choice, reloads, private Hesk, guide")
	quit()
