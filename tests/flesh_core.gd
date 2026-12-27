extends SceneTree

## Standalone headless regression for Chapter XIV — the Fleshworks Core
## (scripts/chapters/flesh_core.gd).
##
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/flesh_core.gd
## The Core is mounted alone with a stub floor south of z -16 standing in for
## the parent's approach from the bellows and the loom.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Core = preload("res://scripts/chapters/flesh_core.gd")

const DT := 1.0 / 60.0
const CH := "ch14_flesh"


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
	create_timer(180.0).timeout.connect(func() -> void:
		printerr("FLESH CORE TEST TIMEOUT")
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


func _mount(state: Dictionary, engine := "ride", house := "keep", heart := "", flags: Array = []) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.story_flags.clear()
	for f: String in flags:
		game.story_flags.append(f)
	game.journal_entries.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.level_states[CH] = state
	game.level_states["ch13_iron"] = {"engine_choice": engine, "engine_done": engine != ""}
	game.level_states["ch12_house"] = {"house_choice": house, "house_done": true}
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.camera_shake = 0.0
	L.slab(game.level_root, "stub_approach", Rect2(-8.0, -16.0, 16.0, 8.0), 0.0, game.mats.stone, 0.6)
	var st: Dictionary = game._state()
	Core.build(game, game.level_root, st)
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
		Core.step(game, st, DT)


func _use(at: Vector3) -> String:
	_place(at)
	preload("res://tests/smoke.gd").hear_out(game)
	var prompt := Core.interact(game, false)
	Core.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 7.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -3, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _speakers() -> Array:
	var out: Array = []
	for s: Array in Core.runtime(game).said:
		out.append(str(s[0]))
	return out


func _said() -> String:
	var out := ""
	for s: Array in Core.runtime(game).said:
		out += str(s[0]) + ": " + str(s[1]) + "\n"
	return out


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := Core.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s'" % [stage, g.text])


func _bounds_ok() -> bool:
	var ok := true
	var stack: Array = [Core.runtime(game).holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			if box.position.x < -16.05 or box.end.x > 16.05 or box.position.z < -54.05 or box.end.z > -15.95 or box.position.y < -1.0 or box.end.y > 9.6:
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


func _beat(st: Dictionary, on: bool) -> void:
	st.pulse = 0.75 if on else 0.2
	_tick(st, 0.1 if on else Core.BEAT_GRACE + 0.5)


func _play_to_choice(engine := "ride", house := "keep", heart := "", flags: Array = []) -> Dictionary:
	var st := await _mount({"lung_done": true, "loom_done": true}, engine, house, heart, flags)
	Core.arrival(game, st)
	_place(Core.ENTRY + Vector3(0, 0, -1.0))
	_tick(st, 0.1)
	_use(Core.TENDER_USE)
	_beat(st, true)
	_use(Core.VALVE_USE)
	_use(Core.ASSESSOR_USE)
	return st


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# 1. Build, footprint, shell, opening.
	var st := await _mount({})
	_check(st.has("core_done") and not bool(st.core_done) and str(st.core_choice) == "" and str(st.core_engine) == "ride", "defaults wrong")
	_check(game.level_root.has_meta(Core.META_KEY) and not Core.runtime(game).is_empty(), "runtime missing from root meta")
	_check(_bounds_ok(), "geometry escapes x -16..16 z -54..-16")
	_check(absf(_floor_y(0, -17)) < 0.05 and absf(_floor_y(-15, -53)) < 0.05 and absf(_floor_y(15, -20)) < 0.05 and absf(_floor_y(0, -30)) < 0.05, "floor not at y 0")
	_check(_ray(Vector3(0, 1.2, -13), Vector3(0, 1.2, -19)).is_empty(), "south opening blocked")
	_check(_ray(Vector3(3.2, 1.2, -13), Vector3(3.2, 1.2, -19)).is_empty() and _ray(Vector3(-3.2, 1.2, -13), Vector3(-3.2, 1.2, -19)).is_empty(), "south opening narrower than ±3.5")
	_check(not _ray(Vector3(4.2, 1.2, -13), Vector3(4.2, 1.2, -19)).is_empty() and not _ray(Vector3(-12, 1.2, -13), Vector3(-12, 1.2, -19)).is_empty(), "south wall missing")
	_check(not _ray(Vector3(0, 6.5, -13), Vector3(0, 6.5, -19)).is_empty(), "no lintel")
	_check(not _ray(Vector3(12, 1.5, -25), Vector3(18, 1.5, -25)).is_empty() and not _ray(Vector3(-12, 1.5, -25), Vector3(-18, 1.5, -25)).is_empty(), "side walls missing")
	_check(not _ray(Vector3(5, 1.5, -50), Vector3(5, 1.5, -57)).is_empty(), "north wall missing")
	_check(not _ray(Vector3(5, 6.0, -30), Vector3(5, 11.0, -30)).is_empty(), "roof missing")
	_check(not _ray(Vector3(0, 1.0, -36), Vector3(0, 1.0, -40.5)).is_empty(), "core plinth not solid")
	_guide_ok(st, "fresh")
	_check(str(Core.guide(st).text).contains("BELLOWS"), "guide should ask for the bellows first")

	# 2. Arrival from the feed pipe: once, ride branch.
	Core.arrival(game, st)
	_check(bool(st.core_arrived) and _journal("core_arrival").contains("swallowed") and _journal("core_arrival").contains("twenty to seven"), "ride/keep arrival missing")
	_check(_speakers().has("CAELEN") and _speakers().has("A VOICE IN THE PIPES"), "arrival dialogue missing")
	var said_n: int = Core.runtime(game).said.size()
	Core.arrival(game, st)
	_check(Core.runtime(game).said.size() == said_n, "arrival repeated")

	# 3. Gated on lung and loom.
	_place(Vector3(0, 0, -24))
	_tick(st, 0.1)
	_check(not bool(st.core_seen), "entered before the bellows and loom")
	_check(_use(Core.TENDER_USE).contains("BELLOWS") and not bool(st.core_tender), "tender talked before the gates")
	st.lung_done = true
	_guide_ok(st, "lung")
	_check(str(Core.guide(st).text).contains("LOOM"), "guide should ask for the loom")
	_tick(st, 0.1)
	_check(not bool(st.core_seen), "entered with only the bellows")
	st.loom_done = true
	_guide_ok(st, "gates open")
	_place(Vector3(0, 0, -24))
	_tick(st, 0.1)
	_check(bool(st.core_seen) and _journal("core_chamber").contains("APPRENTICE"), "core entry missing")
	_check(Core.runtime(game).mark_tender.visible, "tender marker should show")

	# 4. Walkable: entry to each station.
	for target: Vector3 in [Core.TENDER_USE, Core.VALVE_USE, Core.BLIND_USE, Core.ASSESSOR_USE]:
		_place(Core.ENTRY)
		await _frames(2)
		await _walk(target, 10.0)
		_check(_flat(_pos(), target) < 0.6, "could not walk to %s (at %s)" % [str(target), str(_pos())])
	_place(Core.ENTRY)
	await _frames(2)
	await _walk(Vector3(6, 0, -46), 12.0)
	await _walk(Vector3(0, 0, -51.5), 6.0)
	_check(_pos().z < -48.0, "could not walk round the core (%s)" % str(_pos()))

	# 5. Gates before the Tender.
	_check(_use(Core.VALVE_USE).contains("TENDER FIRST") and not bool(st.core_valve), "valve before the tender")
	_check(_use(Core.ASSESSOR_USE).contains("TENDER FIRST") and not bool(st.core_assessor), "assessor before the tender")
	_check(_use(Core.BLIND_USE).contains("TENDER FIRST") and not bool(st.core_done), "choice before the tender")
	_check(str(Core.guide(st).text).contains("TENDER"), "guide should send to the tender")
	_check(_use(Core.TENDER_USE).contains("TENDER") and bool(st.core_tender), "tender not met")
	_check(_said().contains("Varrow's apprentice") and _journal("core_tender").contains("expect me"), "ride tender scene missing")
	_check(not Core.runtime(game).mark_tender.visible and Core.runtime(game).mark_valve.visible, "markers not updated")
	_guide_ok(st, "valve")

	# 6. The Mother Valve opens only on the beat; grace holds after the peak.
	_beat(st, false)
	_check(_use(Core.VALVE_USE).contains("WAIT FOR THE OUTBREATH") and not bool(st.core_valve), "valve read off the beat")
	_check(_use(Core.BLIND_USE).contains("READ THE VALVE") and not bool(st.core_done), "choice before the valve")
	st.pulse = 0.9
	_tick(st, 0.1)
	st.pulse = 0.1
	_tick(st, 1.0)
	_place(Core.VALVE_USE)
	_check(Core.interact(game, false).contains("READ THE MOTHER VALVE"), "beat grace not honoured")
	Core.interact(game, true)
	_check(bool(st.core_valve), "valve not read")
	var v := _journal("core_valve")
	_check(v.contains("fourteen") and v.contains("ANSEL VARROW") and v.contains("Twenty to seven"), "discovery missing or keep note missing")
	_check(str(Core.runtime(game).plate_label.text).contains("VARROW"), "plate label not updated")
	_check(_use(Core.VALVE_USE).contains("HEAR THE ASSESSOR") and not bool(st.core_done), "key before the assessor")

	# 7. The Assessor, once.
	_check(_use(Core.ASSESSOR_USE).contains("ASSESSOR") and bool(st.core_assessor), "assessor not heard")
	_check(_journal("core_assessor").contains("City That Watches") and _said().contains("martial law"), "sight lease missing")
	var flags_n := game.story_flags.size()
	_check(_use(Core.ASSESSOR_USE).contains("AGAIN") and game.story_flags.size() == flags_n, "repeat assessor re-logged")
	_guide_ok(st, "choice")
	_check(str(Core.guide(st).text).contains("BLIND") and str(Core.guide(st).text).contains("KEY"), "choice guide missing")

	# 8. Reload mid-chapter: JSON round trip keeps progress.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	st = await _mount(saved)
	_check(bool(st.core_valve) and bool(st.core_assessor) and bool(st.core_arrived) and not bool(st.core_done), "reload lost progress")
	Core.arrival(game, st)
	_check(Core.runtime(game).said.is_empty(), "arrival replayed after reload")

	# 9. KEY: first press arms, second commits; cross-arming and stale presses don't.
	_check(_use(Core.VALVE_USE).contains("KEY") and not bool(st.core_done), "first press committed")
	_check(Core.interact(game, false).contains("CONFIRM"), "confirm prompt missing")
	_place(Core.BLIND_USE)
	Core.interact(game, true)
	_check(not bool(st.core_done), "arming key let blind commit")
	_use(Core.VALVE_USE)
	_tick(st, Core.CONFIRM_TIME + 0.5)
	Core.interact(game, true)
	_check(not bool(st.core_done), "stale confirm committed")
	Core.interact(game, true)
	_check(bool(st.core_done) and str(st.core_choice) == "key", "key did not commit")
	_check(_journal("core_key").contains("KEY-AND-FORK") and _journal("core_key").contains("It keeps my time"), "key ending missing")
	_check(_journal("core_city").contains("slide off me"), "key XV setup missing")
	_check(str(Core.runtime(game).plate_label.text).contains("CAELEN") and Core.runtime(game).assessor.visible, "key visuals wrong")
	_guide_ok(st, "done")
	var g := Core.guide(st)
	_check(str(g.text).contains("FEED PIPE") and is_equal_approx((g.target as Vector3).z, 36.0), "return guide should point to the feed pipe at z 36")
	_check(_use(Core.BLIND_USE).contains("NOT YOU") and str(st.core_choice) == "key", "choice changed after completion")
	var jj: Dictionary = JSON.parse_string(JSON.stringify(st))
	_check(bool(jj.core_done) and str(jj.core_choice) == "key", "done state not JSON safe")

	# 10. BLIND with burned engine, burned house, mute Caelen, public Hesk.
	st = await _play_to_choice("burn", "burn", "caelen", [Hesk.PUBLIC])
	_check(bool(st.core_valve) and bool(st.core_assessor), "playthrough helper failed")
	_check(_journal("core_arrival").contains("going cold") and _journal("core_chamber").contains("empty cradle"), "burned engine arrival missing")
	_check(_said().contains("cold pipe") and _journal("core_valve").contains("escapement"), "burn branches not reflected")
	_check(not _speakers().has("CAELEN") and _speakers().has("ILSE"), "mute Caelen should not speak")
	_check(_said().contains("Mara Hesk") and _journal("core_assessor").contains("HESK, MARA"), "public Hesk not named")
	_use(Core.BLIND_USE)
	Core.interact(game, true)
	_check(str(st.core_choice) == "blind" and bool(st.core_done), "blind did not commit")
	_check(_journal("core_blind").contains("notch") and _journal("core_blind").contains("dead in the snow"), "blind ending missing")
	_check(_journal("core_city").contains("blind") and _journal("core_city").contains("Mara Hesk"), "blind XV setup missing")
	_check(Core.runtime(game).eyes[0].material_override == Core.runtime(game).mats.lid, "eyes should close")
	_check(not Core.runtime(game).assessor.visible and not Core.runtime(game).guard.visible, "assessor should leave")

	# 11. KEY after a burned engine grows a new heart; private Hesk stays unnamed.
	st = await _play_to_choice("burn", "keep", "", [Hesk.PRIVATE])
	_check(not _said().contains("HESK") and not _said().contains("Hesk") and _journal("core_assessor").contains("UNKNOWN"), "private Hesk leaked")
	_use(Core.VALVE_USE)
	Core.interact(game, true)
	_check(str(st.core_choice) == "key" and _journal("core_key").contains("new heart"), "burned-engine key ending missing")
	_check(Core.runtime(game).cradle_heart.visible, "new heart should show in the cradle")

	# 12. Without a parent pulse the Core keeps its own beat.
	st = await _mount({"lung_done": true, "loom_done": true, "core_tender": true})
	_tick(st, 0.05)
	var p0 := Core.pulse(game)
	_tick(st, 4.0)
	var p1 := Core.pulse(game)
	_check(p0 < 0.1 and p1 > 0.9, "fallback beat wrong (%f, %f)" % [p0, p1])
	_tick(st, 4.0)
	_check(Core.pulse(game) < 0.1, "fallback beat should repeat every 8 s")
	st.pulse = 0.5
	_tick(st, 0.05)
	_check(Core.pulse(game) > 0.99, "parent phase 0.5 should be the beat")

	# 13. Defaults repair junk.
	st = await _mount({"core_choice": "maybe", "core_done": 1.0, "core_engine": 4, "core_house": "x"}, "")
	_check(str(st.core_choice) == "key" and bool(st.core_done) and bool(st.core_valve) and bool(st.core_seen) and str(st.core_engine) == "" and str(st.core_house) == "keep", "junk state not repaired")
	st = await _mount({"core_choice": "blind"})
	_check(bool(st.core_done) and bool(st.core_tender) and bool(st.core_arrived), "choice implies done and earlier steps")

	if failures.is_empty():
		print("FLESH CORE PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("FLESH CORE FAILED %d/%d" % [failures.size(), checks])
		quit(1)
