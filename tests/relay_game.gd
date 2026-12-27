extends SceneTree

const Chapter = preload("res://scripts/chapters/chapter_7_relay.gd")
const Game = preload("res://scripts/chapters/relay_game.gd")
const Line = Game.Line
const Chapters = preload("res://scripts/chapters/chapter_registry.gd")
const Save = preload("res://scripts/save_system.gd")
const CH := "ch7_relay"
var g
var failures := 0
var checks := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, message: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)


func mount(extra := {}) -> Dictionary:
	var st := Chapters.default_state(CH)
	st.merge({"shift_done": true, "exchange_done": true, "line_entered": true, "line_intro": 4,
		"line_revealed": true, "nell_saved": true}, true)
	st.merge(extra, true)
	g.level_states[CH] = st
	g._load_chapter(CH, true, false)
	await physics_frame
	await physics_frame
	g.narrative.clear_chapter()
	return g._state()


func load_again(stage: String) -> Dictionary:
	var data: Dictionary = JSON.parse_string(JSON.stringify(Save.serialize_game(g)))
	g._restore_game(data, "")
	await physics_frame
	await physics_frame
	check(g._state().relay_game == stage, "reload " + stage)
	check(not g.narrative.is_group_live("relay_game"), "no replay " + stage)
	return g._state()


func at(p: Vector3):
	g.player.position = p + Vector3.UP * .07
	g.player.velocity = Vector3.ZERO


func use(p: Vector3, word: String):
	at(p)
	g._update_prompt()
	check(word in g.labels.prompt.text, "%s at %s, got %s" % [word, p, g.labels.prompt.text])
	g._use()


func tick(seconds: float):
	for i in ceili(seconds * 20):
		g.narrative.tick(.05)
		g._update_puzzles(.05)


func walk(to: Vector3):
	var p: CharacterBody3D = g.player
	for i in 200:
		var d := Vector3(to.x, p.position.y, to.z) - p.position
		if d.length() < .085:
			p.velocity = Vector3.ZERO
			return
		p.velocity = d.limit_length(.1) * 60 + Vector3.DOWN * .4
		p.move_and_slide()
	check(false, "blocked from %s towards %s" % [p.position, to])


func rt() -> Dictionary:
	return g.level_root.get_meta(Game.META)


func _run():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	await physics_frame
	g.level_states.ch5_orchard.heart_choice = "caelen"
	# Two real lifts, the third from Nell. The gate opens before Bess arrives.
	var st := await mount()
	for i in 3:
		if i == 2:
			use(Line.SIGNAL_DESK + Vector3.BACK, "FITTER")
			use(Line.CROSS_FEED + Vector3.FORWARD, "CROSS-FEED")
		use(Line.SELECTOR + Vector3.BACK, "ROUTE THE LUNG")
		use(Line.LUNG_LEVER + Vector3.BACK, "LIFT")
		tick(4.25)
	# The tubes finish first. Only the voices move on, so the last cage is still rising.
	g.narrative.set_gameplay_hud_visible(true)
	for i in 1200:
		if not g.narrative.is_speaking():
			break
		g.narrative.tick(.1)
	use(Line.GATE_PANEL + Vector3.FORWARD, "SEAL THE RELAY")
	tick(.1)
	check(st.line_choice == "all_nell" and rt().children.is_empty(), "no call from a moving cage")
	at(Game.CIRCLE)
	check(Chapter.interact(g) == "", "wait for all three")
	tick(16)
	check(rt().children.size() == 3 and rt().sign.visible, "Bess has arrived")
	check(Game.Memory.fact(g, "relay_game") == "", "walking by teaches nothing")
	var sealed := st.duplicate(true)
	st = await load_again("ready")
	at(Line.GATE_PANEL)
	check("OUTFALL IS OPEN" in Chapter.interact(g), "gate priority")
	at(Game.Voices.DISPATCH)
	check("DISPATCH" in Chapter.interact(g), "Dispatch priority")
	at(rt().children[2].target)
	check("TALK TO" in Chapter.interact(g), "existing muster talk")
	use(Game.CIRCLE, "HIDE-AND-SEEK")
	Chapter.interact(g, true)
	check(st.relay_game == "hide" and not rt().sign.visible, "single start")
	tick(1)
	st = await load_again("hide")
	walk(Vector3(41.5, 0, -1.25))
	walk(Vector3(41.5, 0, -3))
	tick(6.2)
	check("STATUE" in Chapter.interact(g), "freeze call")
	st = await load_again("statue")
	tick(2)
	check("lost a whole man" in g.narrative.get_active_line().get("line", ""), "mail bin really conceals")
	st = await load_again("turn")
	tick(4.7)
	check(st.relay_game == "seek" and int(st.relay_bin) == 1, "second hiding place across the room")
	st = await load_again("seek")
	tick(4.6)
	check(st.relay_call == "Cold!", "cold from the wrong bin")
	walk(Vector3(41.5, 0, -9))
	tick(.2)
	check(st.relay_call == "Warm!", "warm beside Jory")
	at(Vector3(43.8, 0, -9))
	check("FOUND" not in Chapter.interact(g), "cannot tag through timber")
	walk(Vector3(44, 0, -7.15))
	walk(Vector3(41.4, 0, -7.15))
	walk(Vector3(41.4, 0, -8))
	check("FOUND" in Chapter.interact(g), "go around the bin to tag")
	g._use()
	g._use()
	check(Game.Memory.fact(g, "relay_game") == "played" and rt().carrier != null, "one game, one mail collection")
	tick(4)
	var previous: Vector3 = rt().carrier.position
	st = await load_again("played")
	check(previous.is_equal_approx(rt().carrier.position), "mail on its way")
	tick(5)
	check(rt().children[2].node.position.z > 10 and rt().carrier.position.z == 12, "they leave together")
	at(Vector3(50, 0, -.25))
	walk(Vector3(50, 0, 14))
	st = await load_again("played")
	check(rt().carrier.position.z == 12 and rt().children.size() == 3, "no duplicate trip")
	g.level_states.ch5_orchard.heart_choice = "ilse"
	for route in ["left_sorters", "left_clerks", "all_archive"]:
		var copy := sealed.duplicate(true)
		copy.line_choice = route
		copy.line_lost = route.trim_prefix("left_") if route.begins_with("left_") else ""
		copy.line_lifted.erase(copy.line_lost)
		copy.nell_saved = false
		st = await mount(copy)
		use(Game.CIRCLE, "HIDE-AND-SEEK")
		if route == "left_sorters":
			g._emit_noise(Game.CIRCLE, 16, 1.1)
			tick(9.25)
			check(st.relay_heard and "heard him" in g.narrative.get_active_line().get("line", ""), "Jory cheats")
		elif route == "left_clerks":
			at(Game.POLE + Vector3.BACK)
			tick(9.25)
			check("wardrobe" in g.narrative.get_active_line().get("line", ""), "work light gives you away")
			tick(5)
		else:
			tick(7.7)
			at(Game.POLE)
			tick(1.6)
			check(st.relay_moved and "statue" in g.narrative.get_active_line().get("line", ""), "statue moved")
		at(Vector3(51, 0, 4))
		tick(.1)
		check(st.relay_game == "stopped" and not g.narrative.is_group_live("relay_game"), "quiet exit " + route)
		check(Game.Memory.fact(g, "relay_game").is_empty(), "no fact on a partial game")
		at(rt().children[1].target)
		check("TALK TO" in Chapter.interact(g), "muster restored " + route)
	st = await load_again("stopped")
	check(not rt().sign.visible and rt().bins == null, "no nag on return")
	sealed.line_choice = "left_runners"
	sealed.line_lost = "runners"
	sealed.line_lifted.erase("runners")
	st = await mount(sealed)
	at(Game.CIRCLE + Vector3.RIGHT * 2)
	walk(Game.CIRCLE)
	tick(10)
	check(st.relay_game == "chalk" and rt().children.is_empty() and Chapter.interact(g) == "", "the circle stays empty")
	st = await load_again("chalk")
	check(rt().circle.find_children("*", "Label3D", false, false)[0].text.ends_with("Seven"), "rhyme stops at seven")
	for k in Game.default_state():
		sealed.erase(k)
	await mount(sealed)
	tick(.2)
	check(not g.level_root.has_meta(Game.META), "old sealed hall unchanged")
	print("relay game: ", checks, " checks, ", failures, " failures")
	g.queue_free()
	await process_frame
	quit(int(failures > 0))
