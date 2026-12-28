extends SceneTree

const City = preload("res://scripts/chapters/chapter_15_watch.gd")
const Ward = preload("res://scripts/chapters/watch_ward.gd")
const Arsenal = preload("res://scripts/chapters/watch_arsenal.gd")
const Case = preload("res://scripts/chapters/watch_case.gd")
const Court = preload("res://scripts/chapters/watch_verdict.gd")
const Save = preload("res://scripts/save_system.gd")
const Smoke = preload("res://tests/smoke.gd")
const EDGE := Vector3(-21.75, Ward.ROOF_Y, 4.86)
var g
var checks := 0
var failures := 0


func _initialize():
	create_timer(150.).timeout.connect(func(): quit(1))
	call_deferred("_run")


func check(ok: bool, why: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", why)


func city(core: String, account := ""):
	g.level_states.ch14_flesh.core_choice = core
	var st := City.default_state()
	st.merge({"crossed": true, "verdict_arrived": true, "account_choice": account}, true)
	g.level_states.ch15_watch = st
	g.story_flags.clear()
	g.journal_entries.clear()
	g._load_chapter("ch15_watch", true, false)
	await physics_frame
	await physics_frame


func use(at: Vector3) -> String:
	g.player.position = at
	g.player.velocity = Vector3.ZERO
	Smoke.hear_out(g)
	return City.interact(g, true)


func trip() -> Dictionary:
	return g.level_root.get_meta(Case.META)


func tick(seconds: float):
	Case.step(g, g._state(), seconds)


func at_desk() -> bool:
	return Arsenal.runtime(g).seal_node.visible and not trip().box.visible and not trip().clerk.visible


func _run():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	Smoke.TestAudio.install(g)
	await physics_frame
	await city("blind", "file")
	check(at_desk(), "starts on desk")
	var maren: Dictionary = City.PARTS.account.runtime(g)
	check(maren.said.is_empty(), "no advice from across the square")
	use(City.PARTS.account.WITNESS_USE)
	check("gutter" in str(maren.said), "Maren points out the bracket in person")
	check("LOWER" in use(Case.FLAG) and at_desk(), "no inspection before the canvas drops")
	check("WINCH" in use(Ward.WINCH_POS) and g._state().ward_roof, "lower canvas")
	check("RAISE" in use(Case.FLAG), "filed account still allows inspection")
	City.step(g, g._state(), .1)
	check(trip().clerk.position.x > Arsenal.DEPOT_X and trip().box.visible, "clerk leaves the depot carrying the case")
	check(not Arsenal.runtime(g).seal_node.visible and "OUT FOR INSPECTION" in use(Arsenal.SEAL_USE), "no second seal at the desk")
	use(Arsenal.BOILER_USE)
	check(not Arsenal.runtime(g).seal_node.visible and not g._state().arsenal_done, "venting the boiler cannot restore a second seal")
	tick(Case.WALK * .7)
	check(absf(trip().clerk.position.x) < 12, "walk through the square")
	check("WAIT" in use(EDGE) and not g._state().arsenal_done, "too early")
	tick(Case.COUNT - trip().time + .1)
	check(trip().box.position.is_equal_approx(Case.BRACKET) and trip().clerk.rotation.z > .2, "sets down the case and leans out")
	check(use(Case.STOP).is_empty() and not g._state().arsenal_done, "cannot take it on the stairs")
	tick(Case.LIFT - trip().time + .1)
	check("SEAL BACK" in use(EDGE) and not g._state().arsenal_done, "missed the count")
	tick(Case.ARRIVE + 2)
	check(at_desk() and trip().plate.visible, "the unopened case goes back")
	check("RAISE" in use(Case.FLAG), "call again")
	tick(Case.COUNT + .1)
	g._save_game()
	check(at_desk(), "quicksave recalls the case")
	use(Case.FLAG)
	tick(3.)
	g._load_game(false)
	await physics_frame
	check(at_desk() and g._state().ward_roof and not g._state().arsenal_done, "reload during the trip")
	var old := Save.read_save(false)
	old.level_states.ch15_watch.erase("arsenal_method")
	old.level_states.ch15_watch.erase("ward_roof")
	g._restore_game(old, "")
	await physics_frame
	check(at_desk() and "LOWER" in use(Case.FLAG), "old save with no method or awnings")
	use(Ward.WINCH_POS)
	use(Case.FLAG)
	tick(Case.COUNT)
	g._load_chapter("ch14_flesh", true, false)
	g._load_chapter("ch15_watch", true, false)
	await physics_frame
	check(at_desk(), "leaving the city recalls the case")
	g._on_checkpoint_reached("ward_return", "Coil Lane")
	use(Case.FLAG)
	tick(Case.COUNT)
	g.hp = 0
	g._get_up()
	await physics_frame
	check(at_desk() and "RAISE" in use(Case.FLAG), "death leaves another chance")
	tick(Case.LEAVE + Case.ARRIVE)
	use(Arsenal.BOILER_USE)
	use(Arsenal.SEAL_USE)
	check(g._state().arsenal_method == "disable" and "TAKEN AT THE DESK" in use(Case.FLAG), "desk first explains the empty bracket")
	tick(25.)
	check(not trip().box.visible and not trip().clerk.visible, "no dispatch after theft at desk")
	await city("key")
	use(Ward.CELLAR_USE)
	for x in Ward.LAMP_X:
		use(Vector3(x, 0, .7))
	use(Ward.GLOBE_USE)
	use(Ward.CELLAR_USE)
	check(g._state().ward_method == "lights", "neighbours already across")
	use(Ward.WINCH_POS)
	check("RAISE" in use(Case.FLAG) and g._state().ward_method == "lights", "can still use the flag after the lamps")
	for outcome in ["witness", "seal"]:
		await city("key" if outcome == "witness" else "blind", "" if outcome == "witness" else "file")
		var st: Dictionary = g._state()
		use(Ward.CELLAR_USE)
		use(Ward.WINCH_POS)
		use(Case.FLAG)
		for i in ceili((Case.COUNT + .2) * 10):
			City.step(g, st, .1)
		check("UNHOOK" not in City.interact(g), "reach the bracket from the gutter")
		g.player.position = EDGE
		g._update_prompt()
		check("UNHOOK" in g.labels.prompt.text, "the case prompt reaches the HUD")
		check("UNHOOK" in use(EDGE) and st.arsenal_done and st.arsenal_method == "case", "take it from above")
		check(not trip().plate.visible and trip().box.visible, "leave the shell")
		check("UNHOOK" not in use(EDGE) and not Arsenal.runtime(g).shortcut_gate.visible, "one theft also opens the usual shortcut")
		check(Save.read_save(true).level_states.ch15_watch.arsenal_method == "case", "theft checkpoint")
		check("INSPECTION" in use(Arsenal.SEAL_USE) and st.arsenal_method == "case", "desk explains the loss")
		tick(Case.LEAVE + Case.ARRIVE)
		check(not Arsenal.runtime(g).seal_node.visible and not trip().box.visible, "empty shell returns without seal")
		check(g.level_root.get_meta("watch_square").north.visible, "still need neighbours")
		use(Ward.CELLAR_USE)
		check(st.ward_done and not g.level_root.get_meta("watch_square").north.visible, "court opens after crossing")
		g._load_game(true)
		await physics_frame
		st = g._state()
		check(st.arsenal_method == "case" and not Arsenal.runtime(g).seal_node.visible and "INSPECTION" in use(Arsenal.SEAL_USE), "theft survives reload")
		st.watch_phase = .1
		use(Court.DOCK_USE)
		use(Court.RUSK_USE)
		var target := Court.WITNESS_USE if outcome == "witness" else Court.PRESS_USE
		use(target)
		check(not st.verdict_done, "confirmation still required")
		use(target)
		check(st.verdict_done and st.verdict_choice == outcome, "verdict " + outcome)
	print("WATCH CASE: ", checks, " checks, ", failures, " failures")
	g.audio_3d.stop_all()
	g.queue_free()
	await process_frame
	quit(int(failures > 0))
