extends SceneTree

const Statue = preload("res://scripts/chapters/watch_statue.gd")
const Ward = Statue.Ward
const Account = preload("res://scripts/chapters/watch_account.gd")
const City = preload("res://scripts/chapters/chapter_15_watch.gd")
const Chapters = preload("res://scripts/chapters/chapter_registry.gd")
const Save = preload("res://scripts/save_system.gd")
const CH := "ch15_watch"
var g
var checks := 0
var failures := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, msg: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", msg)


func mount(core: String, account := "", played := "played", line := "all_nell") -> Dictionary:
	g.level_states.ch7_relay = {"line_choice": line}
	if played != "":
		g.level_states.ch7_relay.relay_game = played
	g.level_states.ch14_flesh = {"core_choice": core}
	var st := Chapters.default_state(CH)
	st.merge({"crossed": true, "verdict_arrived": true, "account_choice": account}, true)
	g.level_states[CH] = st
	g._load_chapter(CH, true, false)
	await physics_frame
	await physics_frame
	g.narrative.clear_chapter()
	return g._state()


func rt() -> Dictionary:
	return g.level_root.get_meta(Statue.META)


func at(p: Vector3):
	g.player.position = p + Vector3.UP * .07
	g.player.velocity = Vector3.ZERO


func tick(seconds := .05):
	for i in ceili(seconds * 20):
		g.narrative.tick(.05)
		g._update_puzzles(.05)


func again(call: String) -> Dictionary:
	var data: Dictionary = JSON.parse_string(JSON.stringify(Save.serialize_game(g)))
	g._restore_game(data, "")
	await physics_frame
	await physics_frame
	tick()
	check(g._state().roof_call == call, "restore " + call)
	check(not g.narrative.is_group_live("watch_statue"), "no replay " + call)
	return g._state()


func walk(to: Vector3):
	var p: CharacterBody3D = g.player
	for i in 500:
		var d := Vector3(to.x, p.position.y, to.z) - p.position
		if d.length() < .08:
			p.velocity = Vector3.ZERO
			return
		p.velocity = d.limit_length(.1) * 60 + Vector3.DOWN * .4
		p.move_and_slide()
	check(false, "blocked from %s to %s" % [p.position, to])


func _run():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	await physics_frame
	g.story_flags.append("kiln_confession")
	g.level_states.ch5_orchard.heart_choice = "caelen"
	for prior in [["", "all_nell"], ["ready", "all_archive"], ["stopped", "left_clerks"], ["played", "left_runners"]]:
		var before := await mount("blind", "", prior[0], prior[1])
		at(Vector3(-28, 0, 1))
		tick()
		check(not g.level_root.has_meta(Statue.META) and before.roof_call.is_empty(), "old, skipped or below " + str(prior))
		check(Ward.runtime(g).sweep.spot_angle == 34, "unchanged globe")
	var st := await mount("blind", "", "played", "left_sorters")
	at(Vector3(-9, 0, .9))
	tick()
	check(st.roof_call.is_empty(), "square stays quiet")
	walk(Vector3(-15, 0, .9))
	st.watch_phase = .4
	tick()
	check(st.roof_call == "cold" and rt().lamps[0].panes[1].visible, "two panes when clear")
	st = await again("cold")
	var extra := CharacterBody3D.new()
	g.level_root.add_child(extra)
	extra.add_to_group("lane_patrol")
	extra.position = Vector3(-21, .1, 1)
	tick()
	check(st.roof_call == "warm", "other lane patrol")
	extra.position.x = -25
	extra.velocity = Vector3.RIGHT * 3
	tick()
	check(st.roof_call == "warm", "approaching patrol")
	extra.set_meta("dormant", true)
	tick()
	check(st.roof_call == "cold", "recalled patrol is quiet")
	extra.queue_free()
	at(Vector3(-23, 0, 1))
	tick()
	check(st.roof_call == "warm" and not rt().lamps[0].panes[1].visible, "live ward patrol")
	st = await again("warm")
	at(Vector3(-28, 0, 1.55))
	st.watch_phase = .145
	tick(.1)
	check(st.roof_call == "statue" and rt().band.position.x > -28, "warning before light crosses")
	check(rt().lamps[0].sign.text == "Statue." and not rt().lamps[0].panes[0].visible, "shutter and caption")
	check(g.narrative.get_active_line().get("italic", false), "whisper")
	st = await again("statue")
	var guard: CharacterBody3D = Statue._nearby(g, g.player.position)[0]
	guard.set_meta("pending", "melee")
	guard.set_meta("windup", .01)
	tick()
	var hp: int = g.hp
	for i in 60:
		g._update_enemies(1.0 / 60)
		g._update_puzzles(1.0 / 60)
	check(rt().covered and not rt().pool.visible and Ward.runtime(g).sweep.light_energy == 0, "standing still shutters real light")
	check(g.hp == hp and guard.get_meta("pending") == "", "patrol cannot hit a statue")
	g.player.velocity = Vector3.RIGHT * 4
	tick()
	check(not rt().covered and rt().pool.visible and Ward.runtime(g).sweep.light_energy > 0, "moving forfeits cover")
	tick(1)
	check(st.roof_call == "warm", "patrol still there once beam passes")
	at(Account.DESK_POS + Vector3(-.6, 0, 1.1))
	tick()
	check(st.roof_call == "" and not g.narrative.is_group_live("watch_statue"), "no calls outside")
	check("READ SERAPHINA" in City.interact(g, true), "account prompt survives")
	g.unpick_held = true
	City.interact(g, true)
	tick(1.4)
	g.unpick_held = false
	at(Vector3(-15, 0, .9))
	tick()
	check(st.account_choice == "file" and st.roof_call == "home" and not rt().band.visible, "filed and recalled")
	tick(2.4)
	check(st.roof_home and st.roof_call == "gone" and not rt().lamps[0].child.visible, "called home once")
	st = await again("gone")
	walk(Vector3(-14, 0, -.68))
	walk(Vector3(-52, 0, -.68))
	check("SECURE THE WITNESS" in City.interact(g, true) and st.ward_witness, "real lane and cellar prompt")
	g.level_states.ch5_orchard.heart_choice = "ilse"
	st = await mount("key", "withhold", "played", "left_clerks")
	at(Vector3(-15, 0, .9))
	st.watch_phase = .35
	tick()
	check(st.roof_call == "warm" and Statue._nearby(g, g.player.position).is_empty(), "eye watches neighbours")
	check("SNUFF THE GASLAMP" in City.interact(g, true), "lamp prompt")
	tick()
	check(st.roof_call == "cold", "snuffed eye no longer watches")
	st.watch_phase = .955
	tick()
	check(st.roof_call == "statue" and rt().covered, "globe coming back east")
	at(Vector3(-31, 0, .9))
	check("TURN THE WATCH-GLOBE" in City.interact(g, true), "globe prompt")
	tick()
	check(st.roof_call == "cold" and not rt().band.visible, "turned globe")
	st = await mount("key", "file")
	at(Vector3(-15, 0, .9))
	tick()
	check(st.roof_call == "warm" and not rt().band.visible, "filed but lamp eyes still see families")
	for x in Ward.LAMP_X:
		at(Vector3(x, 0, .9))
		City.interact(g, true)
		tick()
	check(st.roof_call == "home", "last eye dark, Bess calls home")
	st = await mount("blind", "withhold")
	at(Ward.WINCH_POS)
	check("WINCH" in City.interact(g, true), "roof option")
	tick()
	check(not rt().band.visible and st.roof_call == "", "awning shelters street, no calls on roof")
	at(Vector3(-28, 0, .9))
	tick()
	check(st.roof_call == "warm", "awning does not dismiss a soldier")
	print("watch statue: ", checks, " checks, ", failures, " failures")
	g.queue_free()
	await process_frame
	quit(int(failures > 0))
