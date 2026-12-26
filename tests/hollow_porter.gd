extends SceneTree

## Isolated regression for the optional dynamic porter Noll in Chapter IV's
## Bonded Stores. Covers: absence before a method, the first-crossing offer once
## a method is engaged, the "help" tide cost and far-winch remote operation, the
## "self" record-on-crossing, and save/reload persistence of the flat ch4 state
## (st.porter_choice / st.porter_ready). No combat, no transitions, no seals.

const Porter = preload("res://scripts/chapters/hollow_porter.gd")
const Save = preload("res://scripts/save_system.gd")

var game
var errors := 0


func _initialize():
	create_timer(180).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch4_hollow", true, false)
	await physics_frame
	await physics_frame
	var st: Dictionary = game._state()
	var rt: Dictionary = game.level_root.get_meta(Porter.META)

	# --- defaults and absence before a method is chosen ---------------------
	_check(st.get("porter_choice", "") == "", "porter_choice defaults empty")
	_check(st.get("porter_ready", false) == false, "porter_ready defaults false")
	_check(not rt.noll.visible, "Noll hidden before a method")
	_check(not rt.signal.visible, "signal bell hidden before a method")
	_check(
		rt.noll is Node3D and not (rt.noll is StaticBody3D) and not (rt.noll is RigidBody3D),
		"Noll is a collisionless visual"
	)
	_prompt_at(Porter.NOLL_POS)
	_check(not "NOLL" in game.labels.prompt.text, "no offer before a method")

	# --- engage a crossing method (frost) ------------------------------------
	_check(game._bonded_action("frost"), "frost route accepted")
	game._update_puzzles(0.1)
	_check(st.story_world.bonded_stage == 1, "stage 1 after frost")
	_check(rt.noll.visible, "Noll visible once method chosen")
	_prompt_at(Porter.NOLL_POS)
	_check("GIVE NOLL" in game.labels.prompt.text, "first crossing offer present")

	# --- give Noll the first turn (help) --------------------------------------
	_use("GIVE NOLL")
	_check(st.get("porter_choice", "") == "help", "porter_choice == help")
	_check(st.get("porter_ready", false) == false, "not ready immediately")
	_check(not st.story_world.bonded_solved, "help does not seal the route")

	# --- costs a tide: two surges, then ready at the far winch ----------------
	_advance_tide(16.9, 0.2)  # surge 1: he boards
	_check(st.get("porter_ready", false) == false, "not ready after one surge")
	_advance_tide(19.9, 0.1)
	var midway: Vector3 = rt.noll.global_position
	_check(rt.sling.visible and absf(midway.z - 33.4) < .01, "Noll rides the south sling above the sump")
	_check(Save.write_save(game, false), "save during boarding")
	game._load_game(false)
	await physics_frame
	st = game._state()
	rt = game.level_root.get_meta(Porter.META)
	_check(rt.noll.global_position.distance_to(midway) < .05, "reload preserves the crossing")
	_advance_tide(0.0, 0.2)   # calm
	_check(rt.noll.position.y > 2.7 and not rt.sling.visible, "Noll steps onto the upper balcony")
	_advance_tide(10.0, .1)
	_check(rt.noll.position.is_equal_approx(Porter.WINCH_ANCHOR), "Noll takes the stair to the bell")
	_advance_tide(16.9, 0.2)  # surge 2: following surge
	_check(st.get("porter_ready", false) == true, "ready after the following surge")
	_check(
		rt.noll.visible and rt.noll.global_position.distance_to(Porter.WINCH_ANCHOR) < 0.1,
		"Noll stands at the far winch"
	)
	_check(rt.signal.visible, "signal bell visible once ready")

	# --- mechanical benefit: remote winch --------------------------------------
	_prompt_at(Porter.SIGNAL_POS)
	_check("SIGNAL NOLL" in game.labels.prompt.text, "remote signal prompt present")
	_use("SIGNAL NOLL")
	game._update_puzzles(0.1)
	_check(st.story_world.bonded_solved, "remote winch opens the dry passage")
	_check(not rt.signal.visible, "signal bell hidden after solve")

	# --- persistence across save / reload --------------------------------------
	_check(Save.write_save(game, true), "checkpoint written")
	game._load_game(true)
	await physics_frame
	await physics_frame
	st = game._state()
	rt = game.level_root.get_meta(Porter.META)
	_check(st.get("porter_choice", "") == "help", "help survives reload")
	_check(st.get("porter_ready", false) == true, "ready survives reload")
	_check(st.story_world.bonded_solved, "solved survives reload")
	_check(
		rt.noll.visible and rt.noll.global_position.distance_to(Porter.WINCH_ANCHOR) < 0.1,
		"Noll at the far winch after reload"
	)

	# --- reset and test the "self" path -----------------------------------------
	st["porter_choice"] = ""
	st["porter_ready"] = false
	st.story_world.bonded_stage = 1
	st.story_world.bonded_method = "frost"
	st.story_world.bonded_solved = false
	game._load_chapter("ch4_hollow", true, false)
	await physics_frame
	await physics_frame
	st = game._state()
	rt = game.level_root.get_meta(Porter.META)
	_check(rt.noll.visible, "Noll visible again before self")
	game.player.position = Vector3(0, .08, 29)
	game._update_puzzles(.1)
	_check(st.porter_choice == "", "outside the cellar does not count as a crossing")
	game.player.position = Vector3(-28.0, 0.08, 29.0)
	game._update_puzzles(0.1)
	_check(st.get("porter_choice", "") == "self", "crossing records self")
	_check(not rt.noll.visible, "Noll gone after self")
	_check(not rt.signal.visible, "no signal after self")
	_prompt_at(Porter.NOLL_POS)
	_check(not "GIVE NOLL" in game.labels.prompt.text, "no help offer after self")

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if errors == 0:
		print("HOLLOW PORTER PASS: absence, offer, help tide cost, remote winch, self, persistence")
	quit(errors)


func _check(ok: bool, what: String) -> void:
	if not ok:
		push_error("PORTER: %s" % what)
		errors += 1


func _prompt_at(pos: Vector3) -> void:
	game.player.position = pos + Vector3.UP * 0.08
	game._update_prompt()


func _use(word: String) -> void:
	game._update_prompt()
	if not word in game.labels.prompt.text:
		push_error("PORTER: missing prompt '%s' (got '%s')" % [word, game.labels.prompt.text])
		errors += 1
	game._use()


func _advance_tide(tide_time: float, delta: float) -> void:
	game._state().tide_time = tide_time
	game._update_puzzles(delta)
