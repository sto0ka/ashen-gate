extends SceneTree

## Standalone headless regression for Chapter XIII — the Iron Pilgrimage
## engine chapel (scripts/chapters/iron_engine.gd).
##
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/iron_engine.gd
## The chapel is mounted alone with a stub gangway floor south of z -32.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Iron = preload("res://scripts/chapters/iron_engine.gd")

const DT := 1.0 / 60.0
const CH := "ch13_iron"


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
		printerr("IRON ENGINE TEST TIMEOUT")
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


func _mount(state: Dictionary, house := "keep", heart := "", flags: Array = []) -> Dictionary:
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
	game.level_states["ch12_house"] = {"house_choice": house, "house_done": true}
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.camera_shake = 0.0
	L.slab(game.level_root, "stub_gangway", Rect2(-8.0, -32.0, 16.0, 8.0), 0.0, game.mats.stone, 0.6)
	var st: Dictionary = game._state()
	Iron.build(game, game.level_root, st)
	_place(Vector3(0, 0, -28))
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		Iron.step(game, st, DT)


func _use(at: Vector3) -> String:
	_place(at)
	preload("res://tests/smoke.gd").hear_out(game)
	var prompt := Iron.interact(game, false)
	Iron.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 6.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -3, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _speakers() -> Array:
	var out: Array = []
	for s: Array in Iron.runtime(game).said:
		out.append(str(s[0]))
	return out


func _said() -> String:
	var out := ""
	for s: Array in Iron.runtime(game).said:
		out += str(s[0]) + ": " + str(s[1]) + "\n"
	return out


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := Iron.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s'" % [stage, g.text])


## Everything outside "Vista" stays in the footprint; Vista stays ahead of it
## and has no collision.
func _bounds_ok() -> bool:
	var ok := true
	var holder: Node = Iron.runtime(game).holder
	var vista: Node = Iron.runtime(game).vista
	var stack: Array = [holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var in_vista := n == vista or vista.is_ancestor_of(n)
		if in_vista and n is CollisionObject3D:
			printerr("vista collides: ", n.name)
			ok = false
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			if in_vista:
				if box.end.z > -63.9:
					printerr("vista behind the glass: ", mi.get_parent().name, " ", box)
					ok = false
			elif box.position.x < -6.05 or box.end.x > 6.05 or box.position.z < -64.05 or box.end.z > -31.95 or box.position.y < -1.0:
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


func _play_to_choice(house := "keep", heart := "", flags: Array = []) -> Dictionary:
	var st := await _mount({"freight_done": true}, house, heart, flags)
	_place(Iron.ENTRY + Vector3(0, 0, -1.0))
	_tick(st, 0.1)
	_use(Iron.CONDUCTOR_USE)
	_use(Iron.WITNESSES.stoker.use)
	_use(Iron.WITNESSES.widow.use)
	_use(Iron.WITNESSES.cantor.use)
	_use(Iron.REG_USE)
	return st


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# 1. Build, footprint, shell, opening, glass.
	var st := await _mount({})
	_check(st.has("engine_done") and not bool(st.engine_done) and str(st.engine_choice) == "" and float(st.engine_speed) == 1.0, "defaults wrong")
	_check(game.level_root.has_meta(Iron.META_KEY) and not Iron.runtime(game).is_empty(), "runtime missing from root meta")
	_check(_bounds_ok(), "geometry escapes x -6..6 z -64..-32 (or vista misplaced)")
	_check(absf(_floor_y(0, -33)) < 0.05 and absf(_floor_y(-5, -62)) < 0.05 and absf(_floor_y(5, -40)) < 0.05, "floor not at y 0")
	_check(_ray(Vector3(0, 1.2, -30), Vector3(0, 1.2, -35)).is_empty(), "south opening blocked")
	_check(_ray(Vector3(2.2, 1.2, -30), Vector3(2.2, 1.2, -35)).is_empty() and _ray(Vector3(-2.2, 1.2, -30), Vector3(-2.2, 1.2, -35)).is_empty(), "south opening narrower than ±2.5")
	_check(not _ray(Vector3(3.5, 1.2, -30), Vector3(3.5, 1.2, -35)).is_empty() and not _ray(Vector3(-4.5, 1.2, -30), Vector3(-4.5, 1.2, -35)).is_empty(), "south wall missing")
	_check(not _ray(Vector3(0, 5.5, -30), Vector3(0, 5.5, -35)).is_empty(), "no lintel")
	_check(not _ray(Vector3(4, 0.6, -45), Vector3(8, 0.6, -45)).is_empty() and not _ray(Vector3(-4, 3.0, -45), Vector3(-8, 3.0, -45)).is_empty(), "side walls / glass not solid")
	_check(not _ray(Vector3(3, 3.0, -62), Vector3(3, 3.0, -67)).is_empty(), "front glass not solid")
	_check(not _ray(Vector3(4, 6.0, -45), Vector3(4, 9.0, -45)).is_empty() and not _ray(Vector3(0, 6.0, -45), Vector3(0, 9.0, -45)).is_empty(), "roof missing")
	_guide_ok(st, "fresh")
	_check(str(Iron.guide(st).text).contains("FREIGHT"), "guide should ask for the freight car first")

	# 2. Entry is gated on freight_done; entering registers once.
	_place(Vector3(0, 0, -40))
	_tick(st, 0.1)
	_check(not bool(st.engine_seen), "entered before the freight car")
	st.freight_done = true
	_guide_ok(st, "gate open")
	_tick(st, 0.1)
	_check(bool(st.engine_seen) and _journal("engine_chapel").contains("twenty to seven"), "keep-house entry missing")
	_check(_speakers().has("CAELEN"), "Caelen should speak by default")
	_place(Vector3(0, 0, -33.5))
	await _frames(2)
	await _walk(Vector3(0, 0, -57.5), 8.0)
	_check(_pos().z < -57.0, "could not walk the aisle to the firebox (%s)" % str(_pos()))

	# 3. Gates before the ticket.
	_check(_use(Iron.WITNESSES.stoker.use).contains("WAIT") and (st.engine_heard as Array).is_empty(), "witness talked before the ticket")
	_check(_use(Iron.REG_USE).contains("CONDUCTOR FIRST") and not bool(st.engine_regulator), "regulator before the ticket")
	_check(_use(Iron.BURN_USE).contains("NOT HUNGRY") and not bool(st.engine_done), "choice before the ticket")
	_guide_ok(st, "ticket")
	_check(str(Iron.guide(st).text).contains("TICKET"), "guide should send to the conductor")
	_check(_use(Iron.CONDUCTOR_USE).contains("TICKET") and bool(st.engine_ticket), "ticket not presented")
	_check(_journal("engine_ticket").contains("ANSEL VARROW") and _said().contains("We held his seat"), "conductor scene missing")

	# 4. Witnesses and the regulator gate.
	_check(_use(Iron.WITNESSES.stoker.use).contains("STOKER") and (st.engine_heard as Array).has("stoker"), "stoker not heard")
	_check(_journal("engine_stoker").contains("burns tickets"), "stoker testimony missing")
	_use(Iron.WITNESSES.stoker.use)
	_check((st.engine_heard as Array).size() == 1, "repeat testimony double counted")
	_guide_ok(st, "witness 1")
	_check(str(Iron.guide(st).text).contains("1 OF 2"), "guide witness count wrong")
	_check(_use(Iron.REG_USE).contains("PASSENGERS") and not bool(st.engine_regulator), "regulator before the witnesses")
	_check(_use(Iron.WITNESSES.cantor.use).contains("CANTOR") and _journal("engine_cantor").contains("Fleshworks"), "cantor testimony missing")
	_guide_ok(st, "regulator")
	_check(str(Iron.guide(st).text).contains("EVENING"), "keep guide should set the regulator to his evening")
	_check(_use(Iron.RIDE_USE).contains("REGULATOR") and not bool(st.engine_done), "choice before the regulator")
	_check(_use(Iron.REG_USE).contains("HIS EVENING") and bool(st.engine_regulator), "regulator not set")
	_check(_journal("engine_regulator").contains("THE FLESHWORKS") and str(Iron.runtime(game).leaf.text).contains("FLESHWORKS"), "timetable not turned")
	_guide_ok(st, "choice")

	# 5. Reload mid-chapter: JSON round trip keeps progress.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	st = await _mount(saved)
	_check(bool(st.engine_regulator) and (st.engine_heard as Array).size() == 2 and not bool(st.engine_done), "reload lost progress")

	# 6. RIDE: first press arms, second commits; train slows and stops.
	_check(_use(Iron.RIDE_USE).contains("RIDE") and not bool(st.engine_done), "first press committed")
	_check(Iron.interact(game, false).contains("CONFIRM"), "confirm prompt missing")
	_place(Iron.BURN_USE)
	Iron.interact(game, true)
	_check(not bool(st.engine_done), "arming ride let burn commit")
	_use(Iron.RIDE_USE)
	_tick(st, Iron.CONFIRM_TIME + 0.5)
	Iron.interact(game, true)
	_check(not bool(st.engine_done), "stale confirm committed")
	Iron.interact(game, true)
	_check(bool(st.engine_done) and str(st.engine_choice) == "ride", "ride did not commit")
	_check(_journal("engine_ride").contains("APPRENTICE") and _journal("engine_ride").contains("Hoarfrost Halt"), "ride ending missing")
	_check(_journal("engine_fleshworks").contains("living machinery") and _journal("engine_fleshworks").contains("open the door"), "ride Fleshworks seed missing")
	_check(Iron.runtime(game).conductor.visible and Iron.runtime(game).ticket.visible, "ride should keep the conductor and the punched ticket")
	_guide_ok(st, "slowing")
	_check(str(Iron.guide(st).text).contains("SLOWING"), "slowing guide missing")
	var z0: float = Iron.runtime(game).scroll[0].position.z
	_tick(st, 1.0)
	_check(float(st.engine_speed) < 1.0 and float(st.engine_speed) > 0.0 and not bool(st.engine_stopped), "train not slowing")
	_tick(st, Iron.STOP_TIME)
	_check(bool(st.engine_stopped) and float(st.engine_speed) == 0.0, "train did not stop")
	var z1: float = Iron.runtime(game).scroll[0].position.z
	_tick(st, 1.0)
	_check(Iron.runtime(game).scroll[0].position.z == z1 and z1 != z0, "scenery should scroll then stop")
	_guide_ok(st, "stopped")
	_check(str(Iron.guide(st).text).contains("MIRROR") and Iron.guide(st).target.z > -34.0, "stopped guide should send to the rear")
	_check(_use(Iron.BURN_USE) == "" and str(st.engine_choice) == "ride", "choice changed after completion")
	var jj: Dictionary = JSON.parse_string(JSON.stringify(st))
	_check(bool(jj.engine_done) and str(jj.engine_choice) == "ride" and bool(jj.engine_stopped), "done state not JSON safe")

	# 7. BURN with burned house, mute Caelen, public Hesk.
	st = await _play_to_choice("burn", "caelen", [Hesk.PUBLIC])
	_check(bool(st.engine_regulator) and (st.engine_heard as Array).size() == 3, "playthrough helper failed")
	_check(_journal("engine_chapel").contains("ticks at it") and _journal("engine_regulator").contains("escapement"), "burned house not reflected")
	_check(_said().contains("MARA HESK") and _journal("engine_widow").contains("Hesk"), "public Hesk not named")
	_check(not _speakers().has("CAELEN") and _speakers().has("ILSE"), "mute Caelen should not speak")
	_use(Iron.BURN_USE)
	Iron.interact(game, true)
	_check(str(st.engine_choice) == "burn" and bool(st.engine_done), "burn did not commit")
	_check(_journal("engine_burn").contains("choked") and _journal("engine_burn").contains("blank card"), "burn ending missing")
	_check(_journal("engine_fleshworks").contains("going cold"), "burn Fleshworks seed missing")
	_check(not Iron.runtime(game).conductor.visible and not Iron.runtime(game).ticket.visible, "burn should clear conductor and ticket")
	_check(Iron.runtime(game).fire_light.light_energy < 1.0, "firebox should die after burn")

	# 8. Private Hesk stays unnamed.
	st = await _play_to_choice("keep", "", [Hesk.PRIVATE])
	_check(not _said().contains("HESK") and _said().contains("only Merrow reads"), "private Hesk leaked")

	# 9. Defaults repair junk.
	st = await _mount({"engine_choice": "maybe", "engine_done": 1.0, "engine_heard": ["stoker", "x", "stoker"], "engine_speed": 7.0})
	_check(str(st.engine_choice) == "ride" and bool(st.engine_done) and (st.engine_heard as Array) == ["stoker"] and float(st.engine_speed) == 1.0, "junk state not repaired")
	st = await _mount({"engine_stopped": true})
	_check(not bool(st.engine_stopped) and not bool(st.engine_done), "stopped without done not repaired")

	if failures.is_empty():
		print("IRON ENGINE PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("IRON ENGINE FAILED %d/%d" % [failures.size(), checks])
		quit(1)
