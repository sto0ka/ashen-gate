extends SceneTree

## Standalone headless regression for Chapter XV — the west Lamplighters' Ward
## (scripts/chapters/watch_ward.gd).
##
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/watch_ward.gd
## The ward is mounted alone with a stub hub floor east of x -12 so the player
## has solid ground at the east opening. Both routes (lights and roof), the
## watch_phase curfew sweep, the secret, both core_choice modes, saves, and
## fall safety are exercised with a real capsule.

const L = preload("res://scripts/level_builder.gd")
const Ward = preload("res://scripts/chapters/watch_ward.gd")
const Save = preload("res://scripts/save_system.gd")

const DT := 1.0 / 60.0
const CH := "ch15_watch"
const GRAV := 18.0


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
		printerr("WATCH WARD TEST TIMEOUT")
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


func _mount(state: Dictionary, mode: String) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.enemies.clear()
	game.bosses.clear()
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.fonts.clear()
	game.torches.clear()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.camera_shake = 0.0
	game.level_states[CH] = state
	game.level_states["ch14_flesh"] = {"core_choice": mode}
	# Stub hub floor east of x -12 so the east opening leads onto solid ground.
	L.slab(game.level_root, "stub_hub", Rect2(-12.0, -8.0, 14.0, 16.0), 0.0, game.mats.basalt, 0.6)
	var st: Dictionary = game._state()
	Ward.build(game, game.level_root, st)
	_place(Vector3(-11.0, 0.0, 0.0))
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		Ward.step(game, st, DT)
	await physics_frame


func _use(at: Vector3) -> String:
	_place(at)
	var prompt := Ward.interact(game, false)
	Ward.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 7.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -3.0, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _walk(to: Vector3, seconds: float) -> void:
	var body: CharacterBody3D = game.player
	for _i in int(seconds / DT):
		var d := Vector3(to.x - body.global_position.x, 0, to.z - body.global_position.z)
		if d.length() < 0.25:
			break
		var v := d.normalized() * 4.0
		body.velocity.x = v.x
		body.velocity.z = v.z
		body.velocity.y = body.velocity.y - 18.0 * DT if not body.is_on_floor() else -0.5
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := Ward.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s'" % [stage, g.text])


func _bounds_ok() -> bool:
	var ok := true
	var holder: Node = (Ward.runtime(game) as Dictionary).holder
	var stack: Array = [holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			if box.position.x < -54.15 or box.end.x > -11.85 or box.position.z < -16.15 or box.end.z > 16.15 or box.position.y < -2.0 or box.end.y > 9.0:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _sweep(st: Dictionary, start: float, frames: int) -> void:
	for i in frames:
		st.watch_phase = (start + i * DT) / 24.
		Ward.step(game, st, DT)


func _gaslight() -> void:
	var st := await _mount({}, "blind")
	var rt := Ward.runtime(game)
	var at := Ward._lamp_pos(2)
	_place(at + Vector3.BACK * 1.5)
	var guard = game.enemies[0]
	guard.position = at + Vector3.LEFT
	game.hp = 4
	game.hurt_cooldown = 0.
	_sweep(st, 16.8, 80)
	_check(not rt.pools.visible and game.hp == 4, "a sweep cannot expose a quiet crossing")
	guard.set_meta("sensed_time", 4.)
	_sweep(st, 21., 65)
	_check(rt.pools.visible and not rt.lamps[2].shaft.visible and game.hp == 4, "light before the second stroke")
	_sweep(st, 22.1, 22)
	_check(rt.lamps[2].shaft.visible and game.hp == 1, "the stroke spares one health")
	_check(guard.get_meta("hp") == 65 and guard.get_meta("stagger") >= 1., "patrol caught once under its own lamp")
	_sweep(st, 23., 2)
	_check(not rt.pools.visible, "light clears before the patrol turns")
	game.hp = 100
	game.hurt_cooldown = 0.
	game._careful_now = true
	_sweep(st, 16.8, 80)
	_check(game.hp == 100 and guard.get_meta("hp") == 20, "careful tread slips through the first stroke")
	game._careful_now = false
	_sweep(st, 20., 2)
	_sweep(st, 21., 45)
	_use(at)
	_sweep(st, 21.75, 44)
	_check(not rt.lamps[2].pool.visible and game.hp == 100 and guard.get_meta("hp") == 20, "snuffing during warning shelters both")
	var saved := Save.serialize_game(game)
	st = await _mount(saved.level_states[CH], "blind")
	rt = Ward.runtime(game)
	_place(Ward._lamp_pos(1) + Vector3.RIGHT)
	game.enemies[0].set_meta("sensed_time", 4.)
	_sweep(st, 22.15, 9)
	_check(not rt.pools.visible and game.hp == 100, "no unwarned hit on a late load")
	_sweep(st, 16.8, 45)
	_check(rt.pools.visible and not rt.lamps[2].pool.visible, "next sweep remembers the dark lamp")
	st.account_choice = "file"
	_sweep(st, 17.55, 38)
	_check(not rt.pools.visible and not game.enemies[0].visible and game.hp == 100, "recall stops a live sweep")
	st = await _mount({"dead":["ward_watch_patrol_0","ward_watch_patrol_1"]}, "blind")
	_place(at)
	_sweep(st, 16.8, 80)
	_check(game.enemies.is_empty() and not Ward.runtime(game).pools.visible, "a cleared lane stays quiet")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)
	game.pause_menu.close_menu()

	# 1. Build, footprint, shell, opening, defaults, and the KEY-mode threat.
	var st := await _mount({}, "key")
	_check(game.level_root.has_meta(Ward.META_KEY) and not Ward.runtime(game).is_empty(), "runtime missing from root meta")
	_check(not bool(st.ward_done) and not bool(st.ward_witness) and not bool(st.ward_globe) and not bool(st.ward_roof) and str(st.ward_method) == "", "defaults wrong")
	_check(_bounds_ok(), "geometry escapes x -54..-12 z -16..16")
	_check(absf(_floor_y(-30.0, 0.0)) < 0.05 and absf(_floor_y(-30.0, -1.5)) < 0.05 and absf(_floor_y(-30.0, 1.5)) < 0.05, "lane floor not at y 0")
	_check(absf(_floor_y(-30.0, 8.0) - Ward.ROOF_Y) < 0.2, "roof walkway missing")
	# East opening z ±3.5 clear; east wall solid elsewhere.
	_check(_ray(Vector3(-11.0, 1.2, 0.0), Vector3(-13.0, 1.2, 0.0)).is_empty(), "east opening blocked")
	_check(_ray(Vector3(-11.0, 1.2, -3.0), Vector3(-13.0, 1.2, -3.0)).is_empty() and _ray(Vector3(-11.0, 1.2, 3.0), Vector3(-13.0, 1.2, 3.0)).is_empty(), "east opening narrower than z ±3.5")
	_check(not _ray(Vector3(-11.0, 1.2, 6.0), Vector3(-13.0, 1.2, 6.0)).is_empty() and not _ray(Vector3(-11.0, 1.2, -6.0), Vector3(-13.0, 1.2, -6.0)).is_empty(), "east wall leaves missing")
	_check(not _ray(Vector3(-11.0, 6.0, 0.0), Vector3(-13.0, 6.0, 0.0)).is_empty(), "no east lintel")
	_check(not _ray(Vector3(-50.0, 1.5, 0.0), Vector3(-55.0, 1.5, 0.0)).is_empty(), "west wall missing")
	_guide_ok(st, "fresh")
	_check(str(Ward.guide(st).text).contains("WITNESS"), "fresh guide should point at the witness list")
	# KEY mode: no soldiers — the rented eyes do the watching.
	_check(game.enemies.is_empty(), "KEY mode should have no patrol soldiers, got %d" % game.enemies.size())

	# 2. The parent-driven watch_phase drives the curfew sweep.
	st.watch_phase = 0.8
	await _tick(st, 0.1)
	var rt: Dictionary = Ward.runtime(game)
	_check(bool(rt.curfew), "watch_phase 0.8 should be curfew")
	_check((rt.sweep as SpotLight3D).light_energy > 1.5, "sweep not bright during curfew")
	st.watch_phase = 0.2
	await _tick(st, 0.1)
	_check(not bool(rt.curfew), "watch_phase 0.2 should not be curfew")

	# 3. Route A — LIGHTS: snuff the four gaslamps, turn the globe, secure the
	#    witness list, then send the neighbours across in the dark.
	for i in Ward.LAMP_X.size():
		var at: Vector3 = Ward._lamp_pos(i)
		var prompt := _use(at)
		_check(prompt.contains("SNUFF") or _snuffed(st, i), "no snuff prompt at lamp %d" % i)
		_check(_snuffed(st, i), "lamp %d did not snuff" % i)
	_check((st.ward_lamps as Array).size() == Ward.LAMP_X.size(), "not all lamps snuffed")
	_check(str(_use(Ward.GLOBE_USE)).contains("GLOBE"), "no globe prompt")
	_check(bool(st.ward_globe), "globe did not turn")
	_check(str(_use(Ward.CELLAR_USE)).contains("WITNESS"), "no witness-list prompt at the cellar")
	_check(bool(st.ward_witness), "witness list not secured")
	_check(_journal("ward_witness").contains("witness list"), "witness-list journal missing")
	_check(str(_use(Ward.CELLAR_USE)).contains("NEIGHBOURS"), "no send prompt after the lane went dark")
	_check(bool(st.ward_done) and str(st.ward_method) == "lights", "LIGHTS route did not complete")
	_check(_journal("ward_send").contains("No eye saw them"), "send journal missing")

	# 4. Saves: done state is JSON safe and survives serialization.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	_check(bool(saved.ward_done) and str(saved.ward_method) == "lights" and (saved.ward_lamps as Array).size() == Ward.LAMP_X.size(), "done state not JSON safe")
	var serialized: Dictionary = Save.serialize_game(game)
	_check(serialized.get("level_states", {}).get(CH, {}).get("ward_done", false) == true, "save system did not serialize ward_done")

	# 5. BLIND mode spawns manual Watch lantern patrols.
	st = await _mount({}, "blind")
	_check(game.enemies.size() >= 1, "BLIND mode should spawn patrol soldiers, got %d" % game.enemies.size())
	for enemy in game.enemies.duplicate():
		game._damage_enemy(enemy, 10000, false)
	await _frames(2)
	_check(game.enemies.is_empty(), "patrols not cleared")

	# 6. Route B — ROOF: climb the switchback, cross the rooftops, lower the
	#    awnings, come down the fire escape, then send the neighbours.
	_place(Vector3(-51, 0, 1.7))
	await _walk(Vector3(-40.8,0,1.7), 5)
	_check(_pos().y>2.5, "first ramp %s" % _pos())
	await _walk(Vector3(-40.8,0,3.6), 2)
	await _walk(Vector3(-51,0,3.6), 6)
	_check(_pos().y>5, "second ramp %s" % _pos())
	await _walk(Vector3(-51,0,7), 3)
	await _walk(Ward.WINCH_POS, 12)
	_check(_pos().distance_to(Ward.WINCH_POS)<.5, "winch %s" % _pos())
	_check(str(Ward.interact(game, false)).contains("WINCH"), "no winch prompt")
	Ward.interact(game, true)
	_check(bool(st.ward_roof), "winch did not lower the awnings")
	_check((Ward.runtime(game).screen as Node3D).visible, "awnings not visible after lowering")
	_check(_journal("ward_roof").contains("awnings"), "roof journal missing")
	# Descend the fire escape (a second, safe way down — no softlock from the roof).
	await _walk(Vector3(-24,0,7), 4)
	await _walk(Vector3(-24,0,2.9), 3)
	await _walk(Vector3(-14.5,0,2.9), 5)
	_check(_pos().y < 1.0, "could not descend the fire escape (%s)" % str(_pos()))
	_check(str(_use(Ward.CELLAR_USE)).contains("WITNESS"), "no witness prompt in roof route")
	_check(str(_use(Ward.CELLAR_USE)).contains("NEIGHBOURS"), "no send prompt in roof route")
	_check(bool(st.ward_done) and str(st.ward_method) == "roof", "ROOF route did not complete")

	# 7. Optional secret on the roof grants a flask.
	st = await _mount({}, "key")
	var flasks_before: int = game.flasks
	_check(str(_use(Ward.SECRET_POS)).contains("CACHE"), "no secret cache prompt")
	_check(bool(st.ward_secret), "secret not claimed")
	_check(game.flasks == flasks_before + 1, "secret did not grant a flask")
	_check(_journal("ward_secret").contains("lamplighter"), "secret journal missing")

	# 8. No softlock: a fall from the roof lands on the lane floor, unhurt.
	_place(Vector3(-34.0, Ward.ROOF_Y, 2.0))
	var hp_before: int = game.hp
	var vel := Vector3.ZERO
	for _i in int(1.5 / DT):
		vel.y -= GRAV * DT
		game.player.velocity = vel
		game.player.move_and_slide()
		await physics_frame
	_check(game.hp == hp_before, "fell to death or took fall damage")
	_check(_pos().y < 1.0 and _pos().y > -1.0, "player did not land on the lane floor (%s)" % str(_pos()))

	# 9. Junk state is repaired to JSON-safe defaults.
	st = await _mount({"ward_method": "maybe", "ward_done": 1.0, "ward_witness": 3, "ward_lamps": [0, 0, 9, -1]}, "key")
	_check(str(st.ward_method) == "lights" and bool(st.ward_done) and bool(st.ward_witness), "junk state not repaired")
	_check((st.ward_lamps as Array).size() == 1 and (st.ward_lamps as Array).has(0), "junk lamp indices not sanitized")
	_guide_ok(st, "done")

	await _gaslight()
	if failures.is_empty():
		print("WATCH WARD PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("WATCH WARD FAILED %d/%d" % [failures.size(), checks])
		quit(1)


func _snuffed(st: Dictionary, i: int) -> bool:
	return (st.get("ward_lamps") as Array).has(i)
