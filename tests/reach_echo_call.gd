extends SceneTree

## Headless verification for Chapter VIII's optional stray-wire test
## ("Is that really our caller?", scripts/chapters/reach_echo_call.gd).
##
## Runs through the full assembled Chapter VIII (chapter_8_reach.gd) and tests:
##   1. Capsule walkability along the real Observation Room and north-road routes.
##   2. Zero prompt overlap with OPEN BAND / RECEIVER / SEALED BAND or each other.
##   3. Visible + audible rhythm (arms, lamps, paper strips) and early-tap proof:
##      living Relay operator breaks rhythm; caught Stray Line loop carries on.
##   4. Cutting the false line ("cut"): lasting benefit (Fold #10 quiet, 3 road
##      marker lanterns lit), commit-once, save/reload fidelity, main finale intact.
##   5. Mistakenly answering the loop ("answered"): fair warned consequence
##      (existing north-road stalker hears yard horn via noise_events, modest
##      weather advance, no roster change, Wenna and station_choice untouched).
##   6. Legacy save without caller_test, mute Caelen, Hesk privacy, no em dashes.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Save = preload("res://scripts/save_system.gd")
const Reach = preload("res://scripts/chapters/chapter_8_reach.gd")
const Station = preload("res://scripts/chapters/reach_station.gd")
const EchoCall = preload("res://scripts/chapters/reach_echo_call.gd")

const DT := 1.0 / 30.0
const CH := "ch8_reach"

var game
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("REACH ECHO CALL TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.08, pos.z)
	game.player.velocity = Vector3.ZERO


func _step_chapter(seconds: float) -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game.elapsed += DT
		Reach.step(game, game._state(), DT)


## The call reads its next line only when the last has been heard, then the keys
## wait for the end of it.
func _hear_call() -> void:
	game.narrative.set_gameplay_hud_visible(true)
	for _i in int(ceil(90.0 / DT)):
		if Station.call_ready(game._state()) and not game.narrative.is_speaking():
			return
		_step_chapter(DT)
		game.narrative.tick(DT)


func _solid_at(center: Vector3, radius: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = 1.6
	q.shape = s
	q.transform = Transform3D(Basis(), center)
	q.collision_mask = L.LAYER_WORLD
	return not game.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()


func _can_walk(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.4
	s.height = 1.7
	q.shape = s
	q.transform = Transform3D(Basis(), from)
	q.motion = to - from
	q.collision_mask = L.LAYER_WORLD
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= 1.0


func _check_plain(v: Variant, tag: String) -> void:
	if v is Object:
		_check(false, "Object leaked into state (%s)" % tag)
	elif v is Array:
		for x in v:
			_check_plain(x, tag)
	elif v is Dictionary:
		for k in (v as Dictionary).keys():
			_check_plain((v as Dictionary)[k], "%s.%s" % [tag, str(k)])


func _load_reach(ch8_state: Dictionary, relay: Dictionary = {}, heart := "", flags: Array = []) -> Dictionary:
	game.story_flags.clear()
	for f: String in flags:
		game.story_flags.append(f)
	game.journal_entries.clear()
	game.noise_events.clear()
	game.level_states["ch7_relay"] = relay.duplicate(true)
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.level_states[CH] = ch8_state.duplicate(true)
	game._load_chapter(CH, true, false)
	await _frames(3)
	return game._state()


func _speakers(rt: Dictionary) -> Array:
	var out: Array = []
	for pair: Array in rt.said:
		out.append(str(pair[0]))
	return out


func _all_echo_text(rt: Dictionary) -> String:
	var out := ""
	for pair: Array in rt.said:
		out += str(pair[0]) + ": " + str(pair[1]) + "\n"
	for j: Dictionary in game.journal_entries:
		if str(j.id).begins_with("reach_echo"):
			out += str(j.title) + ": " + str(j.body) + "\n"
	return out


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _frames(2)

	# =========================================================================
	# PASS 1: Legacy save (missing caller_test), walkability, prompt isolation,
	#         visual rhythm, early-tap comparison, cut line + lasting benefit.
	# =========================================================================
	var legacy := {
		"weather": 10.0,
		"coil_done": true,
		"reed_done": true,
		"station_coil": true,
		"station_reed": true,
		"station_done": false,
		"reach_home": false,
		"quiet": [],
	}
	var st := await _load_reach(legacy, {"nell_saved": true}, "caelen", [Hesk.PRIVATE])
	_check(st.has("caller_test") and str(st.caller_test) == "", "Legacy save should default caller_test to empty string")
	var rt := EchoCall.runtime(game)
	var r: Dictionary = game.level_root.get_meta("reach")
	_check(not rt.is_empty(), "EchoCall runtime missing")

	# Solid props and real capsule walkability along the route.
	_check(_solid_at(EchoCall.BENCH_POS + Vector3(0.0, 0.5, 0.0), 0.3), "Wire-test bench should be solid")
	_check(_solid_at(EchoCall.CUT_BOX_POS + Vector3(0.0, 0.6, 0.0), 0.12), "Line-cut box should be solid")
	var y_walk := EchoCall.DECK_Y + 0.95
	var room_route := [
		Vector3(7.5, y_walk, -53.0),
		Vector3(7.5, y_walk, -43.0),
		Vector3(0.0, y_walk, -43.0),
		Vector3(0.0, y_walk, -45.5),
		Vector3(0.0, y_walk, -51.3),
		Vector3(3.4, y_walk, -51.3),
		Vector3(3.9, y_walk, -48.35),
		Vector3(3.9, y_walk, -46.55),
		Vector3(3.9, y_walk, -44.95),
		Vector3(2.45, y_walk, -44.95),
		Vector3(0.0, y_walk, -45.5),
		Vector3(-3.4, y_walk, -51.3),
	]
	for i in room_route.size() - 1:
		_check(_can_walk(room_route[i], room_route[i + 1]), "Walk blocked from %s to %s" % [room_route[i], room_route[i + 1]])
	# North road walk check past the safe-path marker posts.
	var road_route := [
		Vector3(0.0, 0.95, -39.0),
		Vector3(0.0, 0.95, -33.0),
		Vector3(0.0, 0.95, -24.5),
		Vector3(0.0, 0.95, -16.0),
		Vector3(0.0, 0.95, -8.0),
	]
	for i in road_route.size() - 1:
		_check(_can_walk(road_route[i], road_route[i + 1]), "Road walk blocked from %s to %s" % [road_route[i], road_route[i + 1]])

	# Prompt isolation: existing station prompts and all 4 new prompts stay clean.
	_place(Station.RECEIVER_USE)
	_check(Reach.interact(game, false).contains("LISTEN AT THE RECEIVER"), "Main receiver prompt was hidden")
	_place(Station.OPEN_USE)
	_check(Reach.interact(game, false).contains("OPEN BAND"), "Open key prompt was hidden")
	_place(Station.PRIVATE_USE)
	_check(Reach.interact(game, false).contains("SEALED BAND"), "Sealed key prompt was hidden")
	_place(EchoCall.RELAY_USE)
	var p_relay := Reach.interact(game, false)
	_check(p_relay.contains("RELAY KEY"), "Relay prompt wrong: %s" % p_relay)
	_place(EchoCall.ECHO_USE)
	var p_echo := Reach.interact(game, false)
	_check(p_echo.contains("STRAY KEY"), "Stray prompt wrong: %s" % p_echo)
	_place(EchoCall.CUT_USE)
	var p_cut := Reach.interact(game, false)
	_check(p_cut.contains("CUT THE STRAY LINE"), "Cut prompt wrong: %s" % p_cut)
	_place(EchoCall.ANSWER_USE)
	var p_ans := Reach.interact(game, false)
	_check(p_ans.contains("ANSWER THE STRAY CALL"), "Answer prompt wrong: %s" % p_ans)

	# Stepping inside the Observation Room triggers the caught distress call and animates arms + lamps.
	_place(EchoCall.ECHO_USE)
	var saw_r_arm := false
	var saw_e_arm := false
	var saw_r_light := false
	var saw_e_light := false
	for _i in 140:
		_step_chapter(DT)
		if (rt.relay_arm as Node3D).rotation.z < -0.1:
			saw_r_arm = true
		if (rt.echo_arm as Node3D).rotation.z < -0.1:
			saw_e_arm = true
		if (rt.relay_light as OmniLight3D).light_energy > 1.0:
			saw_r_light = true
		if (rt.echo_light as OmniLight3D).light_energy > 1.0:
			saw_e_light = true
	_check(bool(rt.heard_intro) and _speakers(rt).has("STRAY WIRE"), "Distress call should play when entering Observation Room")
	_check(saw_r_arm and saw_e_arm, "Both sounder arms must visibly swing on beats")
	_check(saw_r_light and saw_e_light, "Both signal lamps must visibly flash on beats")

	# Early-tap on RELAY TRUNK: living operator breaks rhythm, pauses, double-taps back.
	rt.relay_clock = EchoCall.RELAY_EARLY_START + 0.4
	_place(EchoCall.RELAY_USE)
	Reach.interact(game, true)
	_check(float(rt.relay_react_t) > 2.5, "Relay Trunk should break rhythm on an early tap")
	_check(int((rt.relay_marks as Array)[0]) == 2, "Early tap should print player mark on Relay tape")
	_check(_speakers(rt).has("NELL, RELAY TRUNK"), "Saved Nell should answer on Relay Trunk")
	_step_chapter(2.2)
	_check(int(rt.relay_reply_done) == 2, "Living Relay operator should double-tap back")
	_check((rt.relay_marks as Array).has(3), "Relay reply double-tap marks should appear on paper tape")

	# Mid-count tap on STRAY LINE: does not commit tested, retryable immediately.
	rt.echo_clock = 0.5
	_place(EchoCall.ECHO_USE)
	Reach.interact(game, true)
	_check(str(st.caller_test) == "", "Mid-count tap should not falsely commit tested")

	# Early-tap on STRAY LINE: loop does NOT break rhythm, sets caller_test = "tested".
	rt.echo_clock = EchoCall.ECHO_EARLY_START + 0.5
	var clk_before := float(rt.echo_clock)
	_place(EchoCall.ECHO_USE)
	Reach.interact(game, true)
	_check(str(st.caller_test) == "tested", "Early tap on stray line should set caller_test to tested")
	_check(is_equal_approx(float(rt.echo_clock), clk_before), "Loop must NOT reset or break rhythm on early tap")
	_check(int((rt.echo_marks as Array)[0]) == 2, "Early tap mark should print in the stray paper gap")
	_step_chapter(0.3)
	_check(float(rt.echo_clock) > clk_before, "Loop clock must march straight onward after early tap")
	# Mute Caelen check: Ilse speaks for him, never Caelen.
	_check(_speakers(rt).has("ILSE") and not _speakers(rt).has("CAELEN"), "Mute Caelen must not speak; Ilse speaks for him")

	# Cut the false line -> lasting benefit: Fold #10 quiet + 3 north-road safe-path lamps lit!
	_check((r.bells[EchoCall.FOLD_INDEX].node as Node3D).visible, "Fold #10 should be active before cutting the false line")
	_place(EchoCall.CUT_USE)
	_check(Reach.interact(game, false).contains("CUT THE FALSE LINE"), "Tested cut prompt should name the false line")
	Reach.interact(game, true)
	_check(str(st.caller_test) == "cut", "Pulling switch should commit caller_test = cut")
	_step_chapter(0.2)
	_check(not (r.bells[EchoCall.FOLD_INDEX].node as Node3D).visible, "Cutting the false line should quiet Fold #10 on the north road")
	_check((rt.cut_wire as Node3D).visible and not (rt.live_wire as Node3D).visible, "Cut wire visual should replace live wire")
	_check(float((rt.cut_lever as Node3D).rotation.x) < -0.5, "Knife switch lever should swing open")
	for l: OmniLight3D in rt.safe_lights:
		_check(l.visible and l.light_energy > 2.0, "All three north-road safe-path lanterns should light up")
	# Cannot double-trigger or overwrite with answer after cut.
	_place(EchoCall.ANSWER_USE)
	Reach.interact(game, true)
	_check(str(st.caller_test) == "cut", "Answering after cut must not overwrite cut")

	# Check Hesk privacy and no em dashes in all new lines.
	var text_cut := _all_echo_text(rt)
	_check(not text_cut.contains("Pip") and not text_cut.contains("Hesk") and not text_cut.contains("Mara"), "Hesk privacy violated in new lines")
	_check(not text_cut.contains("—"), "No em dashes allowed in new player-facing lines")
	_check_plain(st, "cut")

	# Save & reload fidelity at "cut".
	Save.write_save(game, false)
	game._load_game(false)
	await _frames(3)
	st = game._state()
	rt = EchoCall.runtime(game)
	r = game.level_root.get_meta("reach")
	_check(str(st.caller_test) == "cut", "Reload lost caller_test = cut")
	_check(not (r.bells[EchoCall.FOLD_INDEX].node as Node3D).visible, "Reloaded cut state must keep Fold #10 quiet")
	for l: OmniLight3D in rt.safe_lights:
		_check(l.visible and l.light_energy > 2.0, "Reloaded cut state must keep safe-path lanterns lit")
	_check((rt.said as Array).is_empty(), "Reload at cut must not replay dialogue")

	# Verify main finale (Wenna + station_choice) works identically after cut.
	_place(Station.RECEIVER_USE)
	Reach.interact(game, true)
	_hear_call()
	_check(Station.call_ready(st), "Main Relay call must still complete after cut")
	var st_said := ""
	for pair: Array in Station.runtime(game).said:
		st_said += str(pair[0]) + ": " + str(pair[1]) + "\n"
	_check(st_said.contains("WENNA"), "Wenna must never be silenced after cut")
	_place(Station.OPEN_USE)
	Reach.interact(game, true)
	Reach.interact(game, true)
	_check(bool(st.station_done) and str(st.station_choice) == "open", "Open band choice must work normally after cut")
	_place(EchoCall.ECHO_USE)
	_check(Reach.interact(game, false) == "", "Echo bench prompts should stay quiet after station_done")

	# =========================================================================
	# PASS 2: Mistaken reply ("answered") -> fair warned consequence outside
	#         (existing hunter hears yard horn, modest storm advance, no new
	#         enemies, Wenna and station_choice untouched).
	# =========================================================================
	var before_st := {
		"weather": 18.0,
		"coil_done": true,
		"reed_done": true,
		"station_coil": true,
		"station_reed": true,
		"station_done": false,
		"reach_home": false,
		"caller_test": "",
		"quiet": [],
	}
	st = await _load_reach(before_st, {"nell_saved": false, "line_lost": "sorters"}, "ilse", [])
	rt = EchoCall.runtime(game)
	var enemy_count_before: int = game.enemies.size()
	var pitch_enemy: CharacterBody3D = null
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == "reach_pitch":
			pitch_enemy = e
	_check(pitch_enemy != null, "Expected existing north-road stalker reach_pitch")

	# Answer the stray call without testing it.
	var weather_before := float(st.weather)
	_place(EchoCall.ANSWER_USE)
	Reach.interact(game, true)
	_check(str(st.caller_test) == "answered", "Answering stray call should commit caller_test = answered")
	_check(game.enemies.size() == enemy_count_before, "Answering must never alter the enemy roster")
	_check(not game.noise_events.is_empty(), "Answering the loop must emit a yard noise event")
	_check(float(st.weather) > weather_before and float(st.weather) < Reach.WARNING, "Weather should advance modestly without snapping straight into storm")
	# Rooted Ilse check: Caelen speaks, never absent Ilse.
	_check(_speakers(rt).has("CAELEN") and not _speakers(rt).has("ILSE"), "With Ilse rooted, Caelen speaks and absent Ilse must not talk")
	var text_ans := _all_echo_text(rt)
	_check(text_ans.contains(EchoCall.DISTRESS_LINE), "Answering the loop should replay the exact caught line")
	_check(not text_ans.contains("—"), "No em dashes allowed in answered lines")

	# Verify reach_pitch hears the yard horn noise through real enemy AI!
	game.set_physics_process(true)
	await _frames(18)
	game.set_physics_process(false)
	_check(float(pitch_enemy.get_meta("search_time", 0.0)) > 0.0, "Existing north-road hunter reach_pitch should hear the yard horn")

	# Cannot overwrite "answered" by cutting afterward.
	_place(EchoCall.CUT_USE)
	Reach.interact(game, true)
	_check(str(st.caller_test) == "answered", "Cutting after answered must not overwrite answered")

	# Reload at "answered": no duplicate noise burst or weather jump.
	var w_saved := float(st.weather)
	Save.write_save(game, false)
	game._load_game(false)
	await _frames(3)
	st = game._state()
	_check(str(st.caller_test) == "answered", "Reload lost caller_test = answered")
	_check(game.noise_events.is_empty(), "Reload at answered must not replay the noise burst")
	_check(absf(float(st.weather) - w_saved) < 1.0, "Reload at answered must not advance weather again")

	# Verify Wenna and SEALED BAND choice remain completely intact after "answered".
	_place(Station.RECEIVER_USE)
	Reach.interact(game, true)
	_hear_call()
	_check(Station.call_ready(st), "Main Relay call must still work after answered")
	var st_said2 := ""
	for pair: Array in Station.runtime(game).said:
		st_said2 += str(pair[0]) + ": " + str(pair[1]) + "\n"
	_check(st_said2.contains("WENNA"), "Wenna must never be silenced after answered")
	_place(Station.PRIVATE_USE)
	Reach.interact(game, true)
	Reach.interact(game, true)
	_check(bool(st.station_done) and str(st.station_choice) == "private", "Sealed band choice must remain untouched after answered")

	game.audio_3d.stop_all()
	game.free()
	await process_frame

	if failures.is_empty():
		print("REACH ECHO CALL TEST PASSED (%d checks)" % checks)
		quit(0)
	else:
		printerr("REACH ECHO CALL TEST FAILED (%d)" % failures.size())
		quit(1)
