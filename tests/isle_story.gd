extends SceneTree
## Chapter XVIII story layer, standalone: arrival intro after a worn crown,
## the optional ferry-keeper, mute Caelen, the two-halves gate journal, the
## yield, the grounded and confirmed MEND / SHARE choice at the cliff stone,
## noncolliding props, reloads, old saves, Hesk privacy, the XIX seed and
## guide length. Runs on a bare level root without a parent chapter, so it
## only exercises isle_story.gd.
const I = preload("res://scripts/chapters/isle_story.gd")
const L = preload("res://scripts/level_builder.gd")
var game
var failed: Array[String] = []


func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	call_deferred("_run")


func check(ok: bool, what: String):
	if not ok:
		failed.append(what)
		printerr("ISLE FAIL: ", what)


func _fresh(st: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.enemies.clear()
	game.pickups.clear()
	game.level_root = Node3D.new()
	game.add_child(game.level_root)
	game.chapter_id = "ch18_isle"
	game.level_states["ch18_isle"] = st
	L.slab(game.level_root, "test_floor", Rect2(-14, -74, 28, 140), 0, game.mats.stone)
	I.build(game, game.level_root, st)
	return game.level_root.get_meta(I.META_KEY)


func _at(p: Vector3):
	game.player.position = p + Vector3.UP * .05
	game.player.velocity = Vector3.ZERO


func _entry(id: String) -> String:
	for e in game.journal_entries:
		if e.id == id:
			return e.body
	return ""


func _forget(ids: Array):
	for id in ids:
		game.story_flags.erase(id)
	var keep := []
	for e in game.journal_entries:
		if e.id not in ids:
			keep.append(e)
	game.journal_entries.clear()
	game.journal_entries.append_array(keep)


func _solid_under(n: Node) -> bool:
	if n is CollisionObject3D:
		return true
	for c in n.get_children():
		if _solid_under(c):
			return true
	return false


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch17_briars", true, false)
	await physics_frame
	game.set_process(false)
	game.level_states["ch17_briars"]["briars_choice"] = "wear"
	game.level_states["ch17_briars"]["briars_witness"] = true
	if not game.level_states.has("ch5_orchard"):
		game.level_states["ch5_orchard"] = {}
	game.level_states["ch5_orchard"]["heart_choice"] = "ilse"
	game.story_flags.erase("hesk_recorded")
	game.story_flags.append("hesk_home")
	var st := I.default_state()
	st.merge({"village_done": false, "forge_done": false, "witness_done": false})
	var rt := _fresh(st)
	var inputs_before: bool = game.player.is_physics_processing()

	# Nothing the story layer builds may collide.
	check(not _solid_under(rt.root.get_node("isle_cliff_stone")), "cliff props do not collide")
	check(not _solid_under(rt.root.get_node("isle_ferry_keeper")), "ferry props do not collide")

	# Arrival.
	_at(Vector3(0, 0, 56))
	I.step(game, st, .016)
	var intro := _entry("isle_intro")
	check(intro.contains("rusted crown") and intro.contains("broken blade"), "intro follows the worn crown and the salt seed")
	check(intro.contains("Reed House") and intro.contains("Ash House"), "intro names both houses")
	check(I.guide(st).text.contains("REED"), "guide starts west")

	# The ferry-keeper: an area line, then an optional sit.
	_at(I.KEEPER + Vector3(0, 0, 4))
	I.step(game, st, .016)
	check(rt.heard.has("keeper_first"), "ferry-keeper speaks on approach")
	check(rt.knots[0].visible, "crew knots hang while the crew is missing")
	_at(I.KEEPER + Vector3(0, 0, 1.6))
	check(I.interact(game).contains("SIT WITH THE FERRY-KEEPER"), "ferry prompt")
	I.interact(game, true)
	check(st.isle_ferry and rt.keeper_tag.text != "", "ferry flag and tag")
	var f := _entry("isle_ferry")
	check(f.contains("grandmother") and f.contains("nearly say"), "ferry honours worn crown and private Hesk")
	check(not f.contains("Pip"), "private Hesk unnamed at the ferry")
	check(not f.contains("can't answer"), "speaking Caelen not treated as mute")

	# The cliff is bare and refuses a choice before the yield.
	_at(I.MEND)
	check(I.interact(game).contains("WIND WON'T SETTLE"), "bare cliff before the duel")
	I.interact(game, true)
	I.interact(game, true)
	check(not st.isle_done and not rt.halves.visible, "no choice before the yield")

	# Two halves open the parent's gate; the story journals it.
	st.village_done = true
	I.step(game, st, .016)
	check(not rt.knots[0].visible, "crew knots gone after Reed House")
	check(I.guide(st).text.contains("ASH") and I.guide(st).target == I.FORGE, "guide turns east")
	_at(I.GATE + Vector3(0, 0, 5))
	I.step(game, st, .016)
	check(not game.story_flags.has("isle_gate"), "one half is not enough")
	st.forge_done = true
	I.step(game, st, .016)
	check(game.story_flags.has("isle_gate") and I.gate_open(st), "gate journal on both halves")
	check(I.guide(st).target == I.ARENA, "guide points north")

	# The Witness yields and waits at the cliff.
	st.witness_done = true
	_at(I.SITE + Vector3(0, 0, 5))
	I.step(game, st, .016)
	check(_entry("isle_yield").contains("He wore it lower"), "yield honours the worn crown")
	check(rt.heard.has("witness_site") and rt.witness.visible and rt.halves.visible, "witness and halves at the cliff")
	check(I.guide(st).target == I.SITE and I.guide(st).text.contains("MEND OR SHARE"), "aftermath guide")
	_at(I.WITNESS_SEAT + Vector3(0, 0, .8))
	check(I.interact(game).contains("SIT WITH THE LAST WITNESS"), "witness prompt")
	I.interact(game, true)
	check(st.isle_heard and _entry("isle_heard").contains("two hands"), "witness journal")

	# Grounded and confirmed.
	_at(I.MEND + Vector3.UP * 3)
	check(I.interact(game).contains("STAND ON THE GROUND"), "airborne refuses")
	I.interact(game, true)
	I.interact(game, true)
	check(not st.isle_done, "no choice from the air")
	_at(I.MEND)
	check(I.interact(game).contains("MEND THE BLADE"), "mend prompt")
	I.interact(game, true)
	check(not st.isle_done and I.interact(game).contains("CONFIRM"), "first press arms")
	for i in 300:
		I.step(game, st, 1. / 60.)
	check(not I.interact(game).contains("CONFIRM"), "arming times out")
	_at(I.SHARE)
	I.interact(game, true)
	_at(I.MEND)
	check(not I.interact(game).contains("CONFIRM"), "arming one mark does not arm the other")
	I.interact(game, true)
	I.interact(game, true)
	check(st.isle_done and st.isle_choice == "mend", "mend confirmed")
	check(not rt.halves.visible and rt.weld.visible and rt.witness.visible, "mend pose")
	var end := _entry("isle_end")
	check(end.contains("loneliest") and end.contains("nobody's business"), "mend ending honours private Hesk")
	check(not end.contains("Pip") and not end.contains("could not thank"), "private Hesk and a speaking Caelen")
	check(not game.story_flags.has("isle_seed"), "the mainland letter waits for the landing")
	I.letter(game, st, false)
	check(_entry("isle_seed").contains("companies") and _entry("isle_seed").contains("ferry-keeper"), "Chapter XIX seeded")
	check(I.guide(st).target == I.FERRY and I.guide(st).text.contains("FERRY"), "return guide")
	check(I.status(st).contains("MENDED"), "status")

	# Reload keeps the mend.
	rt = _fresh(st)
	check(st.isle_done and rt.weld.visible and not rt.halves.visible, "reload mend pose")

	# A planted crown, mute Caelen, public Hesk, and the shared ending.
	_forget(["isle_intro", "isle_yield", "isle_end", "isle_seed", "isle_heard"])
	game.level_states["ch17_briars"]["briars_choice"] = "plant"
	game.level_states["ch5_orchard"]["heart_choice"] = "caelen"
	game.story_flags.erase("hesk_home")
	game.story_flags.append("hesk_recorded")
	var st2 := I.default_state()
	st2.merge({"village_done": true, "forge_done": true, "witness_done": true})
	rt = _fresh(st2)
	_at(I.SITE + Vector3(0, 0, 3))
	I.step(game, st2, .016)
	check(_entry("isle_intro").contains("white bloom"), "intro follows the planted crown")
	check(_entry("isle_yield").contains("no voice"), "yield honours mute Caelen")
	_at(I.SHARE)
	I.interact(game, true)
	I.interact(game, true)
	for i in 60:
		I.step(game, st2, 1. / 60.)
	check(st2.isle_choice == "share" and rt.ribbons[0].visible and not rt.witness.visible, "share pose")
	check(rt.hesk_crown.visible, "public Hesk crown on the stone")
	var end2 := _entry("isle_end")
	check(end2.contains("Tamsin") and end2.contains("answering for me"), "share ending honours mute Caelen")
	check(end2.contains("Pip Hesk") and end2.contains("behind her ear"), "share ending honours public Hesk and the bloom")
	I.letter(game, st2, true)
	check(_entry("isle_seed").contains("Four chairs") and _entry("isle_seed").contains("off the hoist"), "share seed")
	rt = _fresh(st2)
	check(rt.ribbons[0].visible and not rt.halves.visible and not rt.witness.visible, "reload share pose")
	_at(I.WITNESS_SEAT + Vector3(0, 0, .8))
	check(I.interact(game) == "", "witness gone after share")

	# Old and odd saves.
	var old := {"village_done": true, "forge_done": true, "witness_done": true}
	_fresh(old)
	check(old.isle_choice == "" and not old.isle_done and not old.isle_ferry, "old save fills defaults")
	var odd := {"isle_choice": "burn", "isle_done": true, "witness_done": true}
	_fresh(odd)
	check(odd.isle_choice == "" and not odd.isle_done, "unknown choice reset")
	var bare := {}
	_fresh(bare)
	check(I.guide(bare).target == I.VILLAGE, "bare save guide")

	# Every guide line fits.
	for flags in [[false, false, false, false], [true, false, false, false], [false, true, false, false],
			[true, true, false, false], [true, true, true, false], [true, true, true, true]]:
		var g := I.guide({"village_done": flags[0], "forge_done": flags[1], "witness_done": flags[2], "isle_done": flags[3], "isle_choice": "mend" if flags[3] else ""})
		check(g.text.length() <= I.MAX_GUIDE and g.target is Vector3, "guide fits: " + g.text)
	check(game.player.is_physics_processing() == inputs_before, "no input lock")
	game.story_flags.erase("hesk_recorded")

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if not failed.is_empty():
		quit(1)
		return
	print("ISLE PASS: landfall, ferry-keeper, gate journal, yield, grounded confirmed mend and share, reloads, old saves, mute, Hesk, XIX seed, guide")
	quit()
