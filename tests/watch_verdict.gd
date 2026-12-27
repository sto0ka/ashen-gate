extends SceneTree

## Standalone headless regression for Chapter XV — the Verdict Hall
## (scripts/chapters/watch_verdict.gd).
##
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/watch_verdict.gd
## The hall is mounted alone with a stub floor south of z -16 standing in for
## the parent's approach between the Lamplighters' Ward and the Curfew Arsenal.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Saves = preload("res://scripts/save_system.gd")
const V = preload("res://scripts/chapters/watch_verdict.gd")

const DT := 1.0 / 60.0
const CH := "ch15_watch"


class TestAudio extends "res://scripts/audio_3d.gd":
	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass

	func play_2d(_cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		pass

	func play_at(_parent: Node3D, _cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		pass

	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass


class TestGame extends "res://scripts/main.gd":
	func _setup_audio() -> void:
		audio_3d = TestAudio.new()
		add_child(audio_3d)


var game: TestGame
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		printerr("WATCH VERDICT TEST TIMEOUT")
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


func _mount(state: Dictionary, core := "key", house := "keep", heart := "", flags: Array = [], keep_flags := false) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	if not keep_flags:
		game.story_flags.clear()
		game.journal_entries.clear()
		for f: String in flags:
			game.story_flags.append(f)
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.level_states[CH] = state
	game.level_states["ch14_flesh"] = {"core_choice": core, "core_done": core != ""}
	game.level_states["ch12_house"] = {"house_choice": house, "house_done": true}
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.camera_shake = 0.0
	L.slab(game.level_root, "stub_approach", Rect2(-8.0, -16.0, 16.0, 8.0), 0.0, game.mats.stone, 0.6)
	var st: Dictionary = game._state()
	V.build(game, game.level_root, st)
	_place(Vector3(0, 0, -12))
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		V.step(game, st, DT)


func _use(at: Vector3) -> String:
	_place(at)
	preload("res://tests/smoke.gd").hear_out(game)
	var prompt := V.interact(game, false)
	V.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 9.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -3, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _speakers() -> Array:
	var out: Array = []
	for s: Array in V.runtime(game).said:
		out.append(str(s[0]))
	return out


func _said() -> String:
	var out := ""
	for s: Array in V.runtime(game).said:
		out += str(s[0]) + ": " + str(s[1]) + "\n"
	return out


func _all_text() -> String:
	var out := _said()
	for j: Dictionary in game.journal_entries:
		out += str(j.body) + "\n"
	return out


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := V.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s'" % [stage, g.text])


func _bounds_ok() -> bool:
	var ok := true
	var stack: Array = [V.runtime(game).holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			if box.position.x < -16.05 or box.end.x > 16.05 or box.position.z < -54.05 or box.end.z > -15.95 or box.position.y < -1.0 or box.end.y > 10.5:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _walk(to: Vector3, seconds: float) -> void:
	var body: CharacterBody3D = game.player
	for _i in int(seconds / DT):
		var d := Vector3(to.x - body.global_position.x, 0, to.z - body.global_position.z)
		if d.length() < 0.2:
			break
		var v := d.normalized() * 4.0
		body.velocity.x = v.x
		body.velocity.z = v.z
		body.velocity.y = body.velocity.y - 18.0 * DT if not body.is_on_floor() else -0.5
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _calm(st: Dictionary) -> void:
	st.watch_phase = 0.2
	_tick(st, 0.05)


func _play_to_choice(core := "key", house := "keep", heart := "", flags: Array = []) -> Dictionary:
	var st := await _mount({"ward_done": true, "arsenal_done": true, "watch_phase": 0.1}, core, house, heart, flags)
	V.arrival(game, st)
	_place(V.ENTRY + Vector3(0, 0, -1.0))
	_tick(st, 0.1)
	_use(V.DOCK_USE)
	_use(V.RUSK_USE)
	return st


func _save_and_reload(st: Dictionary, at: Vector3) -> Dictionary:
	_place(at)
	await _frames(1)
	game.level_states[CH] = st
	_check(Saves.write_save(game, false), "quicksave write failed")
	_check(FileAccess.file_exists(Saves.QUICKSAVE_PATH), "quicksave file missing")
	var data := Saves.read_save(false)
	_check(not data.is_empty() and str(data.chapter_id) == CH, "quicksave unreadable or wrong chapter")
	var pos: Array = data.get("pos", [0, 0, 0])
	_check(_flat(Vector3(float(pos[0]), 0, float(pos[2])), at) < 0.2, "quicksave lost the position")
	game.story_flags.clear()
	for f: Variant in data.story_flags:
		game.story_flags.append(str(f))
	game.journal_entries.clear()
	for j: Variant in data.journal_entries:
		game.journal_entries.append(j)
	var core := str((data.level_states as Dictionary).get("ch14_flesh", {}).get("core_choice", ""))
	var saved: Dictionary = (data.level_states as Dictionary)[CH]
	return await _mount(saved.duplicate(true), core, "keep", "", [], true)


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)
	_check(OS.get_environment("XDG_DATA_HOME") != "" and not OS.get_user_data_dir().contains("/.local/share/"), "XDG_DATA_HOME not isolated: " + OS.get_user_data_dir())

	# 1. Build, footprint, shell, doorway.
	var st := await _mount({})
	_check(st.has("verdict_done") and not bool(st.verdict_done) and str(st.verdict_choice) == "" and str(st.verdict_core) == "key", "defaults wrong")
	for k: String in V.default_state():
		_check(k.begins_with("verdict_"), "unprefixed state key " + k)
	_check(not st.has("watch_phase"), "module must not own watch_phase")
	_check(game.level_root.has_meta(V.META_KEY) and not V.runtime(game).is_empty(), "runtime missing from root meta")
	_check(_bounds_ok(), "geometry escapes x -16..16 z -54..-16")
	_check(absf(_floor_y(0, -17)) < 0.05 and absf(_floor_y(-14, -53)) < 0.05 and absf(_floor_y(14, -20)) < 0.05 and absf(_floor_y(0, -32)) < 0.05, "floor not at y 0")
	_check(absf(_floor_y(0, -50) - 1.4) < 0.05, "dais not solid at y 1.4")
	_check(_ray(Vector3(0, 1.2, -13), Vector3(0, 1.2, -19)).is_empty(), "doorway blocked")
	_check(_ray(Vector3(3.2, 1.2, -13), Vector3(3.2, 1.2, -19)).is_empty() and _ray(Vector3(-3.2, 4.7, -13), Vector3(-3.2, 4.7, -19)).is_empty(), "doorway narrower than ±3.5 or lower than y 5")
	_check(not _ray(Vector3(3.9, 1.2, -13), Vector3(3.9, 1.2, -19)).is_empty() and not _ray(Vector3(-12, 1.2, -13), Vector3(-12, 1.2, -19)).is_empty(), "south wall missing")
	_check(not _ray(Vector3(0, 5.6, -13), Vector3(0, 5.6, -19)).is_empty(), "no lintel above y 5")
	_check(not _ray(Vector3(12, 1.5, -25), Vector3(18, 1.5, -25)).is_empty() and not _ray(Vector3(-12, 1.5, -45), Vector3(-18, 1.5, -45)).is_empty(), "side walls missing")
	_check(not _ray(Vector3(12, 2.0, -50), Vector3(12, 2.0, -57)).is_empty(), "north wall missing")
	_check(not _ray(Vector3(5, 6.0, -30), Vector3(5, 12.0, -30)).is_empty(), "roof missing")
	_check(not _ray(Vector3(-7, 1.0, -32), Vector3(-12, 1.0, -32)).is_empty(), "dock cage not solid")
	_check(not _ray(Vector3(8, 1.0, -32.5), Vector3(12, 1.0, -32.5)).is_empty(), "sealing press not solid")
	_guide_ok(st, "fresh")
	_check(str(V.guide(st).text).contains("LAMPLIGHTERS"), "guide should send to the ward first")

	# 2. Arrival via the optic lift: once, key branch.
	V.arrival(game, st)
	_check(bool(st.verdict_arrived) and _journal("verdict_arrival").contains("column of light") and _journal("verdict_arrival").contains("twenty to seven"), "key/keep arrival missing")
	_check(not _journal("verdict_arrival").contains("NOTCHER"), "key arrival should not have the wanted poster")
	_check(_speakers().has("CAELEN") and _speakers().has("A WATCH CRIER"), "arrival dialogue missing")
	var said_n: int = V.runtime(game).said.size()
	V.arrival(game, st)
	_check(V.runtime(game).said.size() == said_n, "arrival repeated")
	_check(not V.runtime(game).wanted.visible and V.runtime(game).eyes[0].visible and not V.runtime(game).shutters[0].visible, "key visuals wrong (eyes/shutters/poster)")

	# 3. Gated on the ward and the arsenal.
	_place(Vector3(0, 0, -24))
	_tick(st, 0.1)
	_check(not bool(st.verdict_seen), "entered before the ward and arsenal")
	_check(_use(V.DOCK_USE).contains("WARD AND THE ARSENAL") and not bool(st.verdict_dock), "dock heard before the gates")
	st.ward_done = true
	_guide_ok(st, "ward")
	_check(str(V.guide(st).text).contains("ARSENAL"), "guide should send to the arsenal")
	_tick(st, 0.1)
	_check(not bool(st.verdict_seen), "entered with only the ward")
	st.arsenal_done = true
	_guide_ok(st, "gates open")
	_check(str(V.guide(st).text).contains("ENTER"), "guide should say enter")
	_place(Vector3(0, 0, -24))
	_calm(st)
	_check(bool(st.verdict_seen) and _journal("verdict_hall").contains("defender's chair") and _journal("verdict_hall").contains("every eye is on the dock"), "hall entry missing")
	_check(V.runtime(game).mark_dock.visible and V.runtime(game).mark_rusk.visible, "markers should show")

	# 4. Physical traversal: from the approach, through the doorway, to every station.
	for target: Vector3 in [V.DOCK_USE, V.RUSK_USE, V.WITNESS_USE, V.PRESS_USE]:
		_place(Vector3(0, 0, -12))
		await _frames(2)
		await _walk(V.ENTRY, 4.0)
		await _walk(V.AISLE, 6.0)
		await _walk(target, 8.0)
		_check(_flat(_pos(), target) < 0.6, "could not walk to %s (at %s)" % [str(target), str(_pos())])
	_place(V.AISLE)
	await _frames(2)
	await _walk(Vector3(12.5, 0, -40), 8.0)
	await _walk(Vector3(12.5, 0, -52.5), 6.0)
	_check(_pos().z < -51.0, "could not walk round the bench (%s)" % str(_pos()))
	await _walk(Vector3(12.5, 0, -30), 8.0)
	await _walk(V.AISLE, 6.0)
	await _walk(Vector3(0, 0, -20), 8.0)
	await _walk(Vector3(0, 0, -12), 4.0)
	_check(_pos().z > -13.0, "could not walk back out of the doorway (%s)" % str(_pos()))
	_place(Vector3(0, 0, -10))
	_check(V.interact(game, false) == "", "prompts leaked outside the hall")

	# 5. Order: the stations wait for the dock and the Magistrate.
	_calm(st)
	_check(_use(V.WITNESS_USE).contains("HEAR THE DOCK FIRST") and not bool(st.verdict_done), "witness before the dock")
	_check(_use(V.PRESS_USE).contains("HEAR THE DOCK FIRST") and not bool(st.verdict_done), "seal before the dock")

	# 6. The sweep silences the dock; the guide says wait; the calm lets it speak.
	st.watch_phase = 0.8
	_tick(st, 0.05)
	_check(V.sweeping(game) and V.runtime(game).patrol.visible and V.runtime(game).cone.visible, "sweep visuals missing")
	_check(_use(V.DOCK_USE).contains("SWEEP") and not bool(st.verdict_dock), "dock spoke during the sweep")
	_guide_ok(st, "sweep")
	_check(str(V.guide(st).text).contains("SWEEP"), "guide should say wait out the sweep")
	_calm(st)
	_check(not V.sweeping(game) and not V.runtime(game).patrol.visible, "calm visuals wrong")
	_check(str(V.guide(st).text).contains("DOCK"), "guide should send to the dock")
	_check(_use(V.DOCK_USE).contains("DOCK") and bool(st.verdict_dock), "dock not heard")
	var d := _journal("verdict_dock")
	_check(d.contains("BLINDING THE WATCH") and d.contains("fourteen") and d.contains("BLACK EXPEDITION"), "key dock scene missing")
	_check(_speakers().has("ORLA DACE") and _speakers().has("JOSS") and not _said().contains("Hesk"), "dock voices wrong")
	_check(_use(V.WITNESS_USE).contains("MAGISTRATE FIRST") and not bool(st.verdict_done), "witness before the magistrate")
	_guide_ok(st, "magistrate")

	# 7. The Magistrate, once.
	_check(_use(V.RUSK_USE).contains("MAGISTRATE") and bool(st.verdict_rusk), "magistrate not heard")
	_check(_journal("verdict_rusk").contains("glass") and _journal("verdict_rusk").contains("signal fire") and _said().contains("ninety"), "key magistrate scene or expedition seed missing")
	var flags_n := game.story_flags.size()
	_check(_use(V.RUSK_USE).contains("AGAIN") and game.story_flags.size() == flags_n, "repeat magistrate re-logged")
	_check(not V.runtime(game).mark_dock.visible and not V.runtime(game).mark_rusk.visible, "markers not cleared")
	_guide_ok(st, "choice")
	_check(str(V.guide(st).text).contains("WITNESS") and str(V.guide(st).text).contains("SEAL"), "choice guide missing")

	# 8. Real quicksave and reload mid-chapter keeps progress, not the arrival.
	st = await _save_and_reload(st, Vector3(0, 0, -30))
	_check(bool(st.verdict_dock) and bool(st.verdict_rusk) and bool(st.verdict_arrived) and not bool(st.verdict_done) and str(st.verdict_core) == "key", "reload lost progress")
	_check(bool(st.ward_done) and bool(st.arsenal_done), "reload lost the parent gates")
	V.arrival(game, st)
	_check(V.runtime(game).said.is_empty(), "arrival replayed after reload")
	_check(_journal("verdict_dock") != "", "journal lost across save")

	# 9. WITNESS: first press arms, cross-arming and stale presses don't commit.
	_calm(st)
	_check(_use(V.WITNESS_USE).contains("WITNESS") and not bool(st.verdict_done), "first press committed")
	_check(V.interact(game, false).contains("CONFIRM"), "confirm prompt missing")
	_place(V.PRESS_USE)
	V.interact(game, true)
	_check(not bool(st.verdict_done), "arming witness let seal commit")
	_use(V.WITNESS_USE)
	_tick(st, V.CONFIRM_TIME + 0.5)
	V.interact(game, true)
	_check(not bool(st.verdict_done), "stale confirm committed")
	V.interact(game, true)
	_check(bool(st.verdict_done) and str(st.verdict_choice) == "witness", "witness did not commit")
	var w := _journal("verdict_witness")
	_check(w.contains("Forty-two names") and w.contains("eyes will know") and w.contains("twenty to seven"), "key witness ending missing")
	_check(_journal("verdict_north").contains("still marches") and _journal("verdict_north").contains("dead cities"), "XVI seed missing")
	_check(V.runtime(game).scroll.visible and V.runtime(game).bench_seal.visible and not V.runtime(game).order.visible, "witness visuals wrong")
	_check(not V.runtime(game).orla.visible and V.runtime(game).orla_free.visible, "Orla should be freed")
	_guide_ok(st, "done")
	var g := V.guide(st)
	_check(str(g.text).contains("OPTIC LIFT") and is_equal_approx((g.target as Vector3).z, 36.0), "return guide should point to the optic lift at z 36")
	_check(_use(V.PRESS_USE).contains("SEAL RETURNED") and str(st.verdict_choice) == "witness", "choice changed after completion")
	_use(V.PRESS_USE)
	_check(str(st.verdict_choice) == "witness", "second press after completion changed the choice")
	# Saved after the verdict: still done after a reload.
	st = await _save_and_reload(st, Vector3(0, 0, -20))
	_check(bool(st.verdict_done) and str(st.verdict_choice) == "witness" and V.runtime(game).orla_free.visible, "done state lost across save")

	# 10. SEAL with a blind City, mute Caelen and a public Hesk.
	st = await _play_to_choice("blind", "burn", "caelen", [Hesk.PUBLIC])
	_check(bool(st.verdict_dock) and bool(st.verdict_rusk), "playthrough helper failed")
	_check(_journal("verdict_arrival").contains("NOTCHER") and _journal("verdict_arrival").contains("escapement"), "blind/burn arrival missing")
	_check(_journal("verdict_hall").contains("shuttered in tin"), "blind hall missing")
	_check(_journal("verdict_dock").contains("LIGHTING AFTER CURFEW") and _journal("verdict_dock").contains("I did that"), "blind dock missing")
	_check(_said().contains("Notcher") and _said().contains("Nine dead tonight") and not _said().contains("fortnight"), "blind magistrate should count tonight, the first blind night")
	_check(not _speakers().has("CAELEN") and _speakers().has("ILSE") and _said().contains("Doesn't talk"), "mute Caelen should not speak")
	_check(_speakers().has("MARA HESK") and _journal("verdict_rusk").contains("HESK, MARA"), "public Hesk not named")
	_check(V.runtime(game).wanted.visible and not V.runtime(game).eyes[0].visible and V.runtime(game).shutters[0].visible, "blind visuals wrong")
	_use(V.PRESS_USE)
	_check(V.interact(game, false).contains("CONFIRM") and not bool(st.verdict_done), "seal did not ask to confirm")
	V.interact(game, true)
	_check(str(st.verdict_choice) == "seal" and bool(st.verdict_done), "seal did not commit")
	var s := _journal("verdict_seal")
	_check(s.contains("Stand-Down") and s.contains("Signing what isn't yours") and s.contains("nobody to call it a signal"), "blind seal ending missing")
	_check(s.contains("Mara Hesk") and s.contains("escapement"), "seal hesk/house lines missing")
	_check(s.contains("her daughter"), "Mara is searching for the girl Anna named in the Kiln")
	_check(_journal("verdict_north").contains("tore it"), "seal XVI seed missing")
	_check(V.runtime(game).order.visible and not V.runtime(game).scroll.visible and V.runtime(game).ash_light.visible, "seal visuals wrong")
	_check(V.runtime(game).dock_gate.rotation.y < -1.0, "dock gate should stand open")
	_check(not _speakers().has("CAELEN"), "mute Caelen spoke at the verdict")
	# After a seal, the sweep has been stood down: no red light.
	st.watch_phase = 0.9
	_tick(st, 0.05)
	_check(not V.runtime(game).patrol.visible, "sweep should be stood down after the seal")

	# 11. Private Hesk is never named, in either ending.
	st = await _play_to_choice("key", "keep", "", [Hesk.PRIVATE])
	_check(_journal("verdict_dock").contains("UNKNOWN") and _journal("verdict_rusk").contains("UNKNOWN"), "private Hesk line missing")
	_use(V.PRESS_USE)
	V.interact(game, true)
	_check(str(st.verdict_choice) == "seal" and _journal("verdict_seal").contains("woman with no name") and _journal("verdict_seal").contains("nobody at the other end"), "key seal ending missing")
	_check(not _all_text().contains("Hesk") and not _all_text().contains("HESK"), "private Hesk leaked")
	st = await _play_to_choice("blind", "", "", [Hesk.PRIVATE])
	_use(V.WITNESS_USE)
	V.interact(game, true)
	_check(str(st.verdict_choice) == "witness" and _journal("verdict_witness").contains("informers") and _journal("verdict_witness").contains("nobody wrote her down"), "blind witness ending missing")
	_check(not _all_text().contains("Hesk") and not _all_text().contains("HESK"), "private Hesk leaked (witness)")

	# 12. Without a parent phase the hall keeps its own 24 s curfew.
	st = await _mount({"ward_done": true, "arsenal_done": true, "verdict_seen": true})
	_tick(st, 1.0)
	_check(not V.sweeping(game), "fallback sweep too early")
	_tick(st, 17.5)
	_check(V.sweeping(game), "fallback sweep missing in the last quarter")
	_tick(st, 6.0)
	_check(not V.sweeping(game), "fallback sweep should end with the cycle")
	st.watch_phase = 1.8
	_tick(st, 0.05)
	_check(V.sweeping(game), "phase should wrap into 0..1")

	# 13. Defaults repair junk; later steps imply earlier ones.
	st = await _mount({"verdict_choice": "maybe", "verdict_done": 1.0, "verdict_core": 4, "verdict_house": "x", "verdict_dock": "yes"}, "")
	_check(str(st.verdict_choice) == "witness" and bool(st.verdict_done) and bool(st.verdict_rusk) and bool(st.verdict_seen) and str(st.verdict_core) == "" and str(st.verdict_house) == "keep", "junk state not repaired")
	st = await _mount({"verdict_choice": "seal"})
	_check(bool(st.verdict_done) and bool(st.verdict_dock) and bool(st.verdict_arrived), "choice implies done and earlier steps")
	_check(str(V.guide(st).text).contains("OPTIC LIFT"), "done guide wrong")

	if failures.is_empty():
		print("WATCH VERDICT PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("WATCH VERDICT FAILED %d/%d" % [failures.size(), checks])
		quit(1)
