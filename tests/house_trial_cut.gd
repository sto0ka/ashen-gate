extends SceneTree

## Chapter XII, the trial ward on the study bench (house_trial_cut.gd), through
## the real assembled chapter with real key events:
##   - the mark shape, its overshoot and its mirror;
##   - cutting yesterday by holding E, interrupts, reload, one commit;
##   - today's scorched negative, the comparison and the early strongbox route;
##   - the clock, the master's line, the choice, and the normal order beside it;
##   - walks and capsule sweeps over the real route, prompts kept separate.
##
##   TEST_TIMEOUT=170s ./run-tests.sh tests/house_trial_cut.gd

const L = preload("res://scripts/level_builder.gd")
const H = preload("res://scripts/chapters/chapter_12_house.gd")
const North = preload("res://scripts/chapters/house_testimony.gd")
const Trial = preload("res://scripts/chapters/house_trial_cut.gd")

const DT := 1.0 / 60.0
const CH := "ch12_house"
const HOLD_TICKS := 114

var game
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		printerr("HOUSE TRIAL CUT TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures.append(what)
		printerr("FAIL: ", what)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _st() -> Dictionary:
	return game._state()


func _rt() -> Dictionary:
	return Trial.runtime(game)


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = down
	game._input(ev)


func _ticks(n: int = 1) -> void:
	for _i in n:
		game._update_puzzles(DT)


func _tap_e() -> void:
	_key(KEY_E, true)
	_key(KEY_E, false)
	_ticks(1)


func _tap_t() -> void:
	_key(KEY_T, true)
	_key(KEY_T, false)
	_ticks(25)


func _prompt_at(at: Vector3) -> String:
	game.player.global_position = Vector3(at.x, 0.08, at.z)
	game.player.velocity = Vector3.ZERO
	_ticks(1)
	game._update_prompt()
	return str(game.labels.prompt.text)


func _walk(to: Vector3) -> bool:
	var body: CharacterBody3D = game.player
	for _i in 600:
		var d := Vector3(to.x - body.global_position.x, 0, to.z - body.global_position.z)
		if d.length() < 0.22:
			body.velocity = Vector3.ZERO
			return true
		body.velocity = d.normalized() * 8.5 + Vector3.UP * maxf(-8.0, body.velocity.y - 0.3)
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO
	_check(false, "walk to %s stopped at %s" % [str(to), str(body.global_position)])
	return false


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.get("id", "")) == id:
			return str(j.get("body", ""))
	return ""


func _said(rt: Dictionary) -> Array:
	var out: Array = []
	for s: Array in rt.get("said", []):
		out.append(str(s[0]) + ": " + str(s[1]))
	return out


func _said_text(rt: Dictionary) -> String:
	return "\n".join(_said(rt))


func _visible_strokes(mark: Node) -> Array:
	var shown: Array = []
	for n: String in ["stroke_1", "stroke_2", "stroke_3", "stroke_3_hook"]:
		var node: Node3D = mark.get_node_or_null(n) as Node3D
		if is_instance_valid(node) and node.visible:
			shown.append(n)
	return shown


func _solid_at(center: Vector3, radius: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = 0.8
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


func _load(state: Dictionary, heart := "") -> void:
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.level_states[CH] = state.duplicate(true)
	game.journal_entries.clear()
	game.story_flags.clear()
	game._load_chapter(CH, true, false)
	await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.hp = game.max_hp
	_ticks(1)


func _place(at: Vector3) -> void:
	game.player.global_position = Vector3(at.x, 0.08, at.z)
	game.player.velocity = Vector3.ZERO


# =============================================================================
# The shared mark
# =============================================================================

func _test_mark() -> void:
	var parent := Node3D.new()
	root.add_child(parent)
	var mat := StandardMaterial3D.new()
	var mark := Trial.error_mark(parent, Vector3(1.0, 2.0, 0.5), false, mat)
	_check(mark is Node3D and mark.position.is_equal_approx(Vector3(1.0, 2.0, 0.5)), "error_mark node or position wrong")
	_check(mark.get_meta("mirrored", true) == false, "error_mark should record unmirrored")
	var groups: Array[String] = ["stroke_1", "stroke_2", "stroke_3", "stroke_3_hook"]
	for g: String in groups:
		var node := mark.get_node_or_null(g)
		_check(node is Node3D, "error_mark missing group " + g)
		if node is Node3D:
			var meshes := node.find_children("*", "MeshInstance3D", true, false)
			_check(meshes.size() == 1, "error_mark group %s needs one straight cut" % g)
	# Three straight strokes plus the hook-back, readable at 2 m: big and bold.
	var bounds := AABB()
	var first := true
	for mi: MeshInstance3D in mark.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mark.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb()
		if first:
			bounds = box
			first = false
		else:
			bounds = bounds.merge(box)
		var sz: Vector3 = (mi.mesh as BoxMesh).size
		_check(minf(sz.x, sz.y) >= 0.065, "stroke too thin to read from 2 m: %s" % str(sz))
	_check(bounds.size.x >= 0.55 and bounds.size.y >= 0.55, "mark too small to read at 2 m: %s" % str(bounds.size))
	_check(absf(bounds.get_center().x) < 0.03 and absf(bounds.get_center().y) < 0.03, "mark should sit centred on its face")
	_check(Trial.overshoot_tip(false).x > 0.2 and Trial.overshoot_tip(true).x < -0.2, "overshoot should reverse when mirrored")
	# The mirrored mark is the exact mirror image of the first.
	var mirror := Trial.error_mark(parent, Vector3.ZERO, true, mat, 1.0)
	var mb := AABB()
	var mfirst := true
	for mi: MeshInstance3D in mirror.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mirror.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb()
		if mfirst:
			mb = box
			mfirst = false
		else:
			mb = mb.merge(box)
	_check(absf(mb.get_center().x + bounds.get_center().x) < 0.02, "mirrored mark bounds are not mirrored")
	_check(absf(mb.size.x - bounds.size.x) < 0.02 and absf(mb.size.y - bounds.size.y) < 0.02, "mirrored mark size differs")
	_check(mirror.get_meta("mirrored", false) == true, "mirrored mark should record mirrored")
	parent.free()


# =============================================================================
# Main route
# =============================================================================

func _run() -> void:
	# Four times real time at the game's own 1/60 step, so the real walks stay quick.
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 32
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _frames(4)
	game.set_physics_process(false)
	game.set_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)

	_test_mark()

	# Flat defaults on ch12_house; old saves gain them.
	var def: Dictionary = H.default_state()
	_check(def.has("trial_cut") and def.trial_cut is bool and def.trial_cut == false, "default trial_cut missing")
	_check(def.has("trial_read") and def.trial_read is bool and def.trial_read == false, "default trial_read missing")
	_check(str(def.get("house_choice", "x")) == "", "house_choice default changed")

	# =========================================================================
	# PASS 1: arrive today, shift yesterday, walk the real route, cut early,
	#         read the negative, take the box before the clock, then wind it.
	# =========================================================================
	await _load({"workshop_done": true, "garden_done": true})
	_check(_st().get("trial_cut") == false and _st().get("trial_read") == false, "trial flags should start false")
	_check(game.player.global_position.distance_to(H.ARRIVAL) < 0.6, "arrival spawn moved")
	var rt := _rt()
	_check(not rt.is_empty(), "trial runtime missing")
	var mark_y: Node3D = rt.mark_y
	var mark_t: Node3D = rt.mark_t
	_check(is_instance_valid(mark_y) and is_instance_valid(mark_t), "plate and negative marks missing")
	_check(mark_y.get_meta("mirrored", true) == false, "yesterday plate must not be mirrored")
	_check(mark_t.get_meta("mirrored", false) == true, "today's negative must be mirrored")
	_check(_visible_strokes(mark_y).is_empty(), "blank plate should start with no cut")
	_check(_visible_strokes(mark_t).size() == 4, "the scorched negative should always show the whole mark")

	_model_geometry_checks(rt)
	await _walk(Vector3(0, 0, 26))
	_tap_t()
	_check(bool(_st().yesterday), "could not turn back the hour at the drive")
	await _walk(Vector3(0, 0, 0))
	_check(game.player.position.z < 0.5, "could not walk through the open gate into the court")
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "", "nothing should be prompted in the court")
	await _walk(North.DOOR_USE)
	_check(game.player.position.z < -30.0, "could not walk into the north wing")
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("CUT A KEY"), "study door prompt missing")
	_tap_e()
	_check(bool(_st().house_door), "study door did not open")
	await _frames(2)
	_check(_can_walk(Vector3(0, 0.95, -34), Vector3(0, 0.95, -40)), "cannot walk through the opened study door")
	_check(_can_walk(Vector3(0, 0.95, -41), Vector3(-5.7, 0.95, -45.5)), "cannot walk from the study door to the trial bench")
	_check(_can_walk(Vector3(-5.7, 0.95, -45.5), Vector3(-8.2, 0.95, -45.55)), "cannot walk from the bench toward the tapestry wall")
	_check(_can_walk(Vector3(-9, 0.95, -45.6), Vector3(-5, 0.95, -45.1)), "cannot walk from the strongbox across the study")
	_check(_can_walk(Vector3(-5, 0.95, -45.1), Vector3(0, 0.95, -45)), "cannot walk to the clock")
	_check(_can_walk(Vector3(0, 0.95, -45), Vector3(-2.8, 0.95, -45.2)), "cannot walk from the clock to the KEEP tablet")
	_check(_can_walk(Vector3(-2.8, 0.95, -45.2), Vector3(-5.7, 0.95, -45.5)), "cannot walk from the KEEP tablet to the bench")
	_check(_solid_at(Trial.BENCH_POS + Vector3.UP * 0.45, 0.3), "the trial bench should be solid yesterday")
	_check(not _solid_at(Trial.BENCH_USE + Vector3.UP * 0.95, 0.35), "the bench stance should be clear")
	_check(Vector2(Trial.BENCH_USE.x - North.KEEP_USE.x, Trial.BENCH_USE.z - North.KEEP_USE.z).length() > Trial.REACH + North.REACH, "bench prompt overlaps the KEEP prompt")
	_check(Vector2(Trial.BENCH_USE.x - North.BOX_USE.x, Trial.BENCH_USE.z - North.BOX_USE.z).length() > Trial.REACH + North.REACH, "bench prompt overlaps the strongbox prompt")

	await _walk(Vector3(0, 0, -41))
	await _walk(Trial.BENCH_USE)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ HOLD E ] CUT THE TRIAL WARD", "bench prompt yesterday: " + str(game.labels.prompt.text))
	# Existing prompts near the bench are intact.
	_check(_prompt_at(North.BOX_USE).contains("TAPESTRY"), "tapestry prompt hidden by the bench")
	_check(_prompt_at(North.KEEP_USE).contains("CLOCK IS STOPPED"), "KEEP prompt hidden by the bench")
	_check(_prompt_at(Trial.BENCH_USE).contains("CUT THE TRIAL WARD"), "bench prompt lost near KEEP")
	await _walk(Trial.BENCH_USE)

	# Interrupts: a tap and a short hold cut nothing and take the strokes back.
	_key(KEY_E, true)
	_ticks(16)
	_key(KEY_E, false)
	_ticks(2)
	_check(not bool(_st().trial_cut) and not bool(_rt().arm) and float(_rt().hold) == 0.0, "tap committed the cut")
	_check(_visible_strokes(mark_y).is_empty(), "tap left strokes behind")
	_check(_journal("house_trial_ward") == "", "tap journaled the cut")
	_key(KEY_E, true)
	_ticks(40)
	_check(not bool(_st().trial_cut), "cut committed before the hold finished")
	_check(_visible_strokes(mark_y).size() == 2, "half a hold should show two strokes, got %s" % str(_visible_strokes(mark_y)))
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("CUTTING") and str(game.labels.prompt.text).contains("LET GO"), "cutting prompt missing")
	_key(KEY_E, false)
	_ticks(2)
	_check(_visible_strokes(mark_y).is_empty(), "letting go should take the strokes back")
	# Walking away cancels.
	_key(KEY_E, true)
	_ticks(20)
	_place(North.KEEP_USE + Vector3(0, 0, -0.7))
	_ticks(2)
	_check(not bool(_rt().arm) and not bool(_st().trial_cut), "walking away mid-cut should cancel")
	_key(KEY_E, false)
	# A pause (E released under the hood) cancels.
	_place(Trial.BENCH_USE)
	_key(KEY_E, true)
	_ticks(20)
	game.unpick_held = false
	_ticks(3)
	_check(not bool(_rt().arm) and not bool(_st().trial_cut), "an interruption mid-cut should cancel")
	_key(KEY_E, false)
	# Shifting hour mid-cut cancels and changes nothing.
	_key(KEY_E, true)
	_ticks(30)
	_check(bool(_rt().arm), "cut should be in progress before shifting")
	_tap_t()
	_check(not bool(_st().yesterday), "shift mid-cut was refused")
	_check(not bool(_rt().arm) and not bool(_st().trial_cut), "shift mid-cut should cancel without cutting")
	_key(KEY_E, false)
	_check(not (rt.yest as Node3D).visible and (rt.today as Node3D).visible, "era visuals did not follow the shift")
	_tap_t()
	_check(bool(_st().yesterday), "could not shift back to yesterday")
	# A save in mid-stroke loads uncut.
	_key(KEY_E, true)
	_ticks(50)
	game._save_game()
	game._load_game(false)
	await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	_ticks(120)
	_check(not bool(_st().trial_cut) and _st().get("trial_cut") == false, "mid-stroke save must load uncut")
	_check(_visible_strokes(_rt().mark_y).is_empty(), "mid-stroke reload left strokes")
	_key(KEY_E, false)
	_place(Trial.BENCH_USE)
	_ticks(2)

	# The real cut: hold E through three strokes.
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ HOLD E ] CUT THE TRIAL WARD", "bench prompt after reload: " + str(game.labels.prompt.text))
	_key(KEY_E, true)
	_ticks(HOLD_TICKS)
	_check(bool(_st().trial_cut), "holding E at the bench should cut the trial ward")
	_check(typeof(_st().trial_cut) == TYPE_BOOL, "trial_cut must be a flat bool")
	_check(not bool(_rt().arm) and float(_rt().hold) == 0.0, "arm should clear on commit")
	mark_y = _rt().mark_y
	_check(_visible_strokes(mark_y).size() == 4, "committed plate should show the full error mark")
	var tip: Node3D = _rt().tip
	_check(not tip.visible, "graver tip should rest after the cut")
	var ward := _journal("house_trial_ward")
	_check(ward.contains("hooked back") and ward.contains("cleanest trial hand") and ward.contains("VARROW, MASTER") and ward.contains("His mark, not mine"), "trial ward journal missing the cut, the praise or the docket")
	_check("house_trial_ward" in game.story_flags, "trial ward story flag missing")
	_check(_said_text(_rt()).contains("last stroke ran past its line"), "Caelen should speak after the cut")
	_check(not ward.contains("—") and not ward.contains("–"), "ward journal has a dash")
	# Extra presses and a second hold do nothing at all.
	var jc: int = game.journal_entries.size()
	var fc: int = game.story_flags.size()
	_key(KEY_E, false)
	_ticks(2)
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("SENT OUT UNDER VARROW'S MARK"), "cut plate prompt wrong: " + str(game.labels.prompt.text))
	_key(KEY_E, true)
	_ticks(15)
	_key(KEY_E, false)
	_ticks(2)
	_check(game.journal_entries.size() == jc and game.story_flags.size() == fc, "presses after the cut repeated text")
	_check(bool(_st().trial_cut) and not bool(_st().house_roll), "cut plate should not touch the strongbox")
	_check(_visible_strokes(mark_y).size() == 4, "extra hold hid the mark")

	# Shift to today at the bench: the burnt bench holds the mirrored negative.
	_place(Trial.BENCH_USE)
	_tap_t()
	await _frames(2)
	_check(not bool(_st().yesterday), "could not shift to today at the bench")
	_check((_rt().today as Node3D).visible and not (_rt().yest as Node3D).visible, "today visuals missing")
	_check(_solid_at(Trial.BENCH_POS + Vector3.UP * 0.45, 0.3), "the trial bench should stay solid today")
	_check(_can_walk(Vector3(-5.7, 0.95, -45.5), Vector3(-9.0, 0.95, -45.6)), "cannot walk from the bench to the strongbox today")
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] EXAMINE THE SCORCHED NEGATIVE", "negative prompt missing: " + str(game.labels.prompt.text))
	_check(_visible_strokes(_rt().mark_t).size() == 4, "the negative should show all three strokes and the slip")
	_check(_journal("house_trial_negative") == "" and not bool(_st().trial_read), "negative read before examining")
	_tap_e()
	_check(bool(_st().trial_read) and typeof(_st().trial_read) == TYPE_BOOL, "examining today's bench should set trial_read")
	var neg := _journal("house_trial_negative")
	_check(neg.contains("turned over") and neg.contains("hooks toward the wall where the tapestry hung"), "negative journal missing the reversed slip")
	_check("house_trial_negative" in game.story_flags, "negative story flag missing")
	_check(_said_text(_rt()).contains("That's my cut"), "Caelen should recognise his own cut in the negative")
	_check(not neg.contains("—") and not neg.contains("–"), "negative journal has a dash")
	var jc2: int = game.journal_entries.size()
	_tap_e()
	_check(game.journal_entries.size() == jc2, "examining the negative again repeated the journal")
	_check(str(H.guide(game, _st()).text).contains("CLOCK"), "guide should still send to the clock before it is wound: " + str(H.guide(game, _st()).text))

	# Walk to the strongbox today and open it BEFORE the clock is wound.
	await _walk(Vector3(-9.0, 0, -45.6))
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] OPEN THE STRONGBOX", "strongbox prompt in today's study: " + str(game.labels.prompt.text))
	_check(_prompt_at(North.KEEP_USE).contains("ASH TODAY"), "choice prompt today should still say only ash")
	_check(_prompt_at(Trial.BENCH_USE).contains("SCORCHED NEGATIVE"), "negative prompt hidden near the strongbox")
	_place(Vector3(-9.0, 0, -45.6))
	_tap_e()
	_check(bool(_st().house_roll), "strongbox did not open early")
	_check(not bool(_st().house_clock) and not bool(_st().house_done), "early strongbox must not wind the clock or settle the house")
	_check(_journal("house_roll").contains("He wrote himself over me"), "roll page journal missing")
	_check(str(H.guide(game, _st()).text).contains("CLOCK"), "early-box guide should still point at the clock: " + str(H.guide(game, _st()).text))
	_check(_prompt_at(North.BOX_USE).contains("READ THE ROLL PAGE AGAIN"), "opened strongbox prompt wrong")
	# Reload with the box open and the clock still stopped.
	_place(Vector3(-9.0, 0, -45.6))
	game._save_game()
	game._load_game(false)
	await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	_ticks(2)
	_check(bool(_st().house_roll) and not bool(_st().house_clock), "early-box reload lost order or wound the clock")
	_check(bool(_st().trial_cut) and bool(_st().trial_read), "trial flags lost on reload")
	_check(bool(_st().house_door) and bool(_st().house_seen), "door/seen should be repaired from roll")
	_check(_prompt_at(North.BOX_USE).contains("READ THE ROLL PAGE AGAIN"), "reloaded box prompt wrong")
	_check(_prompt_at(North.KEEP_USE).contains("ASH TODAY"), "reloaded choice prompt today wrong")
	_check(str(H.guide(game, _st()).text).contains("CLOCK"), "reloaded early-box guide wrong")
	_place(Vector3(-9.0, 0, -45.6))
	# Shift back to yesterday at the strongbox spot: the tapestry hides it there.
	_tap_t()
	_check(bool(_st().yesterday), "could not shift back to yesterday")
	_check(_prompt_at(North.BOX_USE).contains("TAPESTRY"), "yesterday strongbox spot should still be the tapestry")
	_check(_prompt_at(Trial.BENCH_USE).contains("SENT OUT"), "yesterday bench prompt lost")
	await _walk(Vector3(-5.0, 0, -45.0))
	await _walk(North.CLOCK_USE)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] FIT THE ESCAPEMENT  •  WIND THE CLOCK", "clock prompt after early box: " + str(game.labels.prompt.text))
	_tap_e()
	_check(bool(_st().house_clock), "clock did not wind after the early box")
	_check(_journal("house_clock") != "", "clock journal missing")
	var master_said := _said_text(North.runtime(game))
	_check(master_said.contains("You're late"), "master did not wake")
	_check(master_said.contains("saved me the trouble") and master_said.contains("wall behind the tapestry"), "early-box master line missing: " + master_said)
	_check(not master_said.contains("Look in it today"), "master still tells the player to open an already open strongbox")
	_check(str(H.guide(game, _st()).text).contains("KEEP THE HOUSE"), "guide after clock wrong: " + str(H.guide(game, _st()).text))
	await _walk(North.KEEP_USE)
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("KEEP THE HOUSE"), "choice prompt missing after early route")
	_tap_e()
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("CONFIRM"), "choice should need confirmation")
	_tap_e()
	_check(bool(_st().house_done) and str(_st().house_choice) == "keep", "keep did not commit after the early route")
	_check(_journal("house_keep").contains("clock running"), "keep ending missing")
	# The state stays flat JSON-safe.
	var jj: Dictionary = JSON.parse_string(JSON.stringify(_st()))
	_check(jj.get("trial_cut") == true and jj.get("trial_read") == true, "trial flags not JSON safe")
	_check(not (jj.get("story_world", {}) as Dictionary).has("trial_cut"), "trial_cut must be flat, not in story_world")

	# =========================================================================
	# PASS 2: the normal order beside it, negative read before cutting,
	#         muted Caelen (Ilse speaks), old save without the new keys.
	# =========================================================================
	await _load({"workshop_done": true, "garden_done": true, "yesterday": true, "house_door": true})
	_check(not (Trial.runtime(game) as Dictionary).is_empty(), "runtime missing on remount")
	# Old save without the keys still works.
	_st().erase("trial_cut")
	_st().erase("trial_read")
	_ticks(1)
	_check(not bool(_st().get("trial_cut", false)) and not bool(_st().get("trial_read", false)), "missing keys should read as false")
	_place(Trial.BENCH_USE)
	_check(_prompt_at(Trial.BENCH_USE).contains("CUT THE TRIAL WARD"), "missing keys broke the bench prompt")
	_st()["trial_cut"] = false
	_st()["trial_read"] = false
	# Normal order: wind the clock first; the master points to the box.
	_place(North.CLOCK_USE)
	_tap_e()
	_check(bool(_st().house_clock) and not bool(_st().house_roll), "normal clock wind failed")
	master_said = _said_text(North.runtime(game))
	_check(master_said.contains("Look in it today"), "normal order should keep the master's box line")
	_check(not master_said.contains("saved me the trouble"), "normal order should not use the early-box line")
	_check(str(H.guide(game, _st()).text).contains("SHIFT TO TODAY"), "normal guide after clock: " + str(H.guide(game, _st()).text))
	# Shift at the tapestry wall and open the box; the trial cut is untouched.
	_place(North.BOX_USE)
	_tap_t()
	_check(not bool(_st().yesterday), "normal shift at the tapestry failed")
	_tap_e()
	_check(bool(_st().house_roll), "normal strongbox route failed")
	_check(not bool(_st().trial_cut) and not bool(_st().trial_read), "normal route must not set trial flags")
	_check(_journal("house_trial_ward") == "" and _journal("house_trial_negative") == "", "normal route fired trial journals")
	# Read the negative first (no cut): no compare journal, no talk of a cut.
	_place(Trial.BENCH_USE)
	_ticks(1)
	_tap_e()
	_check(bool(_st().trial_read) and not bool(_st().trial_cut), "negative read should set only trial_read")
	_check(_journal("house_trial_negative") == "", "negative read without a cut should not journal a comparison")
	var before_said := _said_text(_rt())
	_check(before_said.contains("burnt into the bench") and not before_said.contains("That's my cut"), "uncut negative observation wrong: " + before_said)
	_check(str(H.guide(game, _st()).text).contains("SHIFT TO YESTERDAY"), "guide after normal box today wrong")
	_place(North.BOX_USE)
	_tap_t()
	_check(_st().yesterday, "shift back failed in pass 2")
	# Now cut it in yesterday with muted Caelen: Ilse speaks, and the comparison lands.
	await _load({"workshop_done": true, "garden_done": true, "yesterday": true, "house_door": true}, "caelen")
	_place(Trial.BENCH_USE)
	_ticks(1)
	_key(KEY_E, true)
	_ticks(HOLD_TICKS)
	_key(KEY_E, false)
	_ticks(1)
	_check(bool(_st().trial_cut), "muted route cut failed")
	var mute_said := _said_text(_rt())
	_check(not mute_said.contains("CAELEN:") and mute_said.contains("ILSE:"), "mute Caelen must not speak: " + mute_said)
	_check(mute_said.contains("His last stroke ran past its line"), "Ilse line missing after muted cut: " + mute_said)
	_check(_journal("house_trial_negative") == "", "compare journal should wait for the negative")
	# Read the negative today: compare fires once with Ilse speaking for him.
	_tap_t()
	_check(not _st().yesterday, "pass 2b shift today failed")
	_tap_e()
	_check(bool(_st().trial_read), "pass 2b trial_read missing")
	_check(_journal("house_trial_negative").contains("turned over"), "pass 2b compare journal missing")
	var mute_said2 := _said_text(_rt())
	_check(mute_said2.contains("ILSE: That's his cut") and not mute_said2.contains("CAELEN:"), "Ilse should speak for Caelen at the negative: " + mute_said2)
	# Pass 2c: negative read before cutting, then cut -> comparison fires at the plate.
	await _load({"workshop_done": true, "garden_done": true, "yesterday": false, "house_door": true})
	_place(Trial.BENCH_USE)
	_ticks(1)
	_tap_e()
	_check(bool(_st().trial_read) and not bool(_st().trial_cut), "pass 2c read failed")
	var jc3: int = game.journal_entries.size()
	_place(Trial.BENCH_USE)
	_tap_t()
	_check(_st().yesterday, "pass 2c shift failed")
	_place(Trial.BENCH_USE)
	_ticks(1)
	_key(KEY_E, true)
	_ticks(HOLD_TICKS)
	_key(KEY_E, false)
	_ticks(1)
	_check(bool(_st().trial_cut) and bool(_st().trial_read), "pass 2c cut failed")
	_check(_journal("house_trial_negative").contains("hooks toward the wall where the tapestry hung"), "reading the negative first should still record the comparison at the cut")
	_check(game.journal_entries.size() == jc3 + 2, "pass 2c should add exactly the ward and negative journals")
	_check(_said_text(_rt()).contains("I've seen it before"), "pass 2c recognition line missing")

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("HOUSE TRIAL CUT PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("HOUSE TRIAL CUT FAILED (%d)" % failures.size())
		quit(1)


## Position and readability checks on the assembled bench, both eras.
func _model_geometry_checks(rt: Dictionary) -> void:
	var holder: Node3D = rt.holder
	for group_name: String in ["TrialYesterday", "TrialToday"]:
		var group := holder.get_node_or_null(group_name) as Node3D
		_check(is_instance_valid(group), "missing bench group " + group_name)
		if not is_instance_valid(group):
			continue
		for mi: MeshInstance3D in group.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			_check(box.position.x > -13.42 and box.end.x < 13.42 and box.position.z > -47.42 and box.end.z < -16.0 and box.position.y > -0.1 and box.end.y < 6.8,
				"%s bench mesh escapes the study: %s %s" % [group_name, mi.get_parent().name, str(box)])
	var yest_light: OmniLight3D = holder.find_child("trial_light_yesterday", true, false) as OmniLight3D
	var today_light: OmniLight3D = holder.find_child("trial_light_today", true, false) as OmniLight3D
	_check(is_instance_valid(yest_light) and yest_light.light_energy >= 0.7, "yesterday bench has no clear local light")
	_check(is_instance_valid(today_light) and today_light.light_energy >= 0.7, "today bench has no clear local light")
	var board_note := holder.find_children("*", "Label3D", true, false)
	var saw_note := false
	var saw_docket := false
	for n: Node in board_note:
		var lb := n as Label3D
		if lb.text.contains("BETTER THAN MINE") and lb.text.contains("SEND IT OUT"):
			saw_note = true
		if lb.text.contains("VARROW, MASTER"):
			saw_docket = true
		_check(not lb.text.contains("—") and not lb.text.contains("–"), "player-facing label has a dash: " + lb.text)
	_check(saw_note, "Varrow's note praising the cut is missing from the bench")
	_check(saw_docket, "the dispatch docket with Varrow's mark is missing")
	# Readable at 2 m: the glyph is at least half a metre across on the slope.
	var mark: Node3D = rt.mark_t
	var bounds := AABB()
	var first := true
	for mi: MeshInstance3D in mark.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mark.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb()
		if first:
			bounds = box
			first = false
		else:
			bounds = bounds.merge(box)
	_check(bounds.size.x >= 0.5 and bounds.size.y >= 0.5, "assembled negative mark is too small: " + str(bounds.size))
