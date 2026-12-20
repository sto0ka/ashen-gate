extends SceneTree

## Standalone headless regression for Chapter XV — the east Curfew Arsenal
## (scripts/chapters/watch_arsenal.gd), a part of ch15_watch "The City That
## Watches".
##
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/watch_arsenal.gd
## The arsenal is mounted alone with a stub hub floor west of x 12 so the player
## has solid ground at the west entry. Both routes (DISABLE the boiler, SNEAK over
## the roof), the curfew sweep, the reactive patrols, the shortcut sally-port, the
## secret, combat and saves are exercised with a real capsule.

const L = preload("res://scripts/level_builder.gd")
const Arsenal = preload("res://scripts/chapters/watch_arsenal.gd")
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
	create_timer(240.0).timeout.connect(func() -> void:
		printerr("WATCH ARSENAL TEST TIMEOUT")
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


func _mount(state: Dictionary, core_choice: String = "") -> Dictionary:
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
	if core_choice != "":
		game.level_states["ch14_flesh"]["core_choice"] = core_choice
	# Stub hub floor west of x 12 so the west entry opens onto solid ground.
	L.slab(game.level_root, "stub_hub", Rect2(2.0, -8.0, 10.0, 16.0), 0.0, game.mats.basalt, 0.6)
	var st: Dictionary = game._state()
	Arsenal.build(game, game.level_root, st)
	_place(Vector3(11.0, 0.0, 0.0))
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		Arsenal.step(game, st, DT)
	await physics_frame


func _use(at: Vector3) -> String:
	_place(at)
	var prompt := Arsenal.interact(game, false)
	Arsenal.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 7.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -3.0, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _enemy_by_id(id: String) -> CharacterBody3D:
	for e: CharacterBody3D in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == id:
			return e
	return null


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


# Horizontal walk; slides up stairs/ramps via move_and_slide.
func _walk(to: Vector3, seconds: float) -> void:
	var body: CharacterBody3D = game.player
	for _i in int(seconds / DT):
		var d := Vector3(to.x - body.global_position.x, 0, to.z - body.global_position.z)
		if d.length() < 0.25:
			break
		var v := d.normalized() * 4.0
		body.velocity.x = v.x
		body.velocity.z = v.z
		body.velocity.y = body.velocity.y - GRAV * DT if not body.is_on_floor() else -0.5
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO


# Straight free-fall through the open skylight hatch.
func _drop(seconds: float) -> void:
	var body: CharacterBody3D = game.player
	for _i in int(seconds / DT):
		body.velocity.x = 0.0
		body.velocity.z = 0.0
		body.velocity.y -= GRAV * DT
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := Arsenal.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s'" % [stage, g.text])


func _bounds_ok() -> bool:
	var ok := true
	var holder: Node = (Arsenal.runtime(game) as Dictionary).holder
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
			if box.position.x < 11.85 or box.end.x > 54.15 or box.position.z < -16.15 or box.end.z > 16.15 or box.position.y < -2.0 or box.end.y > 12.5:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# 1. Build, footprint, shell, west opening, defaults.
	var st := await _mount({})
	_check(game.level_root.has_meta(Arsenal.META_KEY) and not Arsenal.runtime(game).is_empty(), "runtime missing from root meta")
	_check(not bool(st.arsenal_done) and not bool(st.arsenal_boiler) and not bool(st.arsenal_secret) and str(st.arsenal_method) == "" and not bool(st.arsenal_sneak), "defaults wrong")
	_check(_bounds_ok(), "geometry escapes x 12..54 z -16..16")
	_check(absf(_floor_y(20.0, 0.0)) < 0.05 and absf(_floor_y(20.0, -14.0)) < 0.05 and absf(_floor_y(20.0, 12.0)) < 0.05, "yard floor not at y 0")
	_check(absf(_floor_y(40.0, 0.0) - Arsenal.DEPOT_ROOF_Y) < 0.2, "depot roof missing")
	_check(absf(_floor_y(46.0, 0.0)) < 0.05, "skylight hatch should drop to the depot floor")
	# West opening z ±3.5 clear to y 5; wall solid elsewhere.
	_check(_ray(Vector3(11.0, 1.2, 0.0), Vector3(13.0, 1.2, 0.0)).is_empty(), "west opening blocked")
	_check(_ray(Vector3(11.0, 1.2, -3.0), Vector3(13.0, 1.2, -3.0)).is_empty() and _ray(Vector3(11.0, 1.2, 3.0), Vector3(13.0, 1.2, 3.0)).is_empty(), "west opening narrower than z ±3.5")
	_check(not _ray(Vector3(11.0, 1.2, 6.0), Vector3(13.0, 1.2, 6.0)).is_empty() and not _ray(Vector3(11.0, 1.2, -6.0), Vector3(13.0, 1.2, -6.0)).is_empty(), "west wall leaves missing")
	_check(not _ray(Vector3(11.0, 6.0, 0.0), Vector3(13.0, 6.0, 0.0)).is_empty(), "no west lintel")
	_check(not _ray(Vector3(52.0, 1.5, 0.0), Vector3(55.0, 1.5, 0.0)).is_empty(), "east wall missing")
	_guide_ok(st, "fresh")
	_check(str(Arsenal.guide(st).text).contains("ENTER"), "fresh guide should point into the arsenal")
	_place(Vector3(20.0, 0.0, 0.0))
	await _tick(st, 0.1)
	_check(bool(st.arsenal_seen), "entering the yard did not mark arsenal_seen")
	_guide_ok(st, "entered")
	_check(str(Arsenal.guide(st).text).contains("BOILER") or str(Arsenal.guide(st).text).contains("ABOVE"), "entered guide should offer both routes")
	# Enemies: the armoured golem and (blind default) two lantern patrols.
	var golem := _enemy_by_id("arsenal_enforcer")
	_check(golem != null and bool(golem.get_meta("armored")) and bool(golem.get_meta("has_shield")), "armoured enforcement golem missing or unarmoured")
	_check(_enemy_by_id("arsenal_patrol_0") != null and _enemy_by_id("arsenal_patrol_1") != null, "blind patrol should be two shriekers")
	for enemy in game.enemies.duplicate():
		game._damage_enemy(enemy, 10000, false)
	await _frames(2)
	_check(game.enemies.is_empty(), "enemies not cleared")

	# 2. Route A — DISABLE: vent the boiler, the golem powers down, walk to the seal.
	st = await _mount({})
	_check(not _ray(Vector3(33.0, 1.5, -7.0), Vector3(35.0, 1.5, -7.0)).is_empty(), "sally-port should block before the seal is taken")
	_check(str(_use(Arsenal.BOILER_USE)).contains("BOILER"), "no boiler valve prompt")
	_check(bool(st.arsenal_boiler), "boiler did not vent")
	golem = _enemy_by_id("arsenal_enforcer")
	_check(golem != null and bool(golem.get_meta("dormant")) and golem.collision_layer == 0, "golem did not power down")
	_place(Vector3(34.5, 0.0, 0.0))
	await _walk(Vector3(Arsenal.SEAL_USE.x, 0.0, Arsenal.SEAL_USE.z), 8.0)
	_check(_pos().x > Arsenal.SEAL_USE.x - 1.0, "could not walk to the seal after disabling (%s)" % str(_pos()))
	_check(str(_use(Arsenal.SEAL_USE)).contains("SEAL"), "no command seal prompt")
	_check(bool(st.arsenal_done) and str(st.arsenal_method) == "disable", "Route A did not take the seal by disable")
	_check(_journal("arsenal_taken").contains("vented"), "seal journal missing the disable telling")
	_check((Arsenal.runtime(game) as Dictionary).shortcut_gate.collision_layer == 0, "sally-port did not open after the seal")

	# 3. Saves: done state is JSON-safe and survives the save serialization.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	_check(bool(saved.arsenal_done) and str(saved.arsenal_method) == "disable", "done state not JSON safe")
	var serialized: Dictionary = Save.serialize_game(game)
	_check(serialized.get("level_states", {}).get(CH, {}).get("arsenal_done", false) == true, "save system did not serialize arsenal_done")

	# 4. Route B — SNEAK: climb the gantry, cross the roof, drop the skylight.
	st = await _mount({})
	golem = _enemy_by_id("arsenal_enforcer")
	_check(golem != null and not bool(golem.get_meta("dormant")), "golem should start active on a fresh mount")
	_place(Arsenal.GANTRY_START)
	await _walk(Vector3(Arsenal.GANTRY_END.x, 0.0, Arsenal.GANTRY_END.z), 16.0)
	_check(_pos().y > Arsenal.DEPOT_ROOF_Y - 0.4, "could not climb the north gantry (%s)" % str(_pos()))
	await _walk(Vector3(46.0, 0.0, 14.0), 10.0)
	await _tick(st, 0.1)
	_check(bool(st.arsenal_sneak), "rooftop did not mark the sneak approach")
	_check(golem != null and not bool(golem.get_meta("dormant")), "sneak route must not disable the golem")
	var hp_before: int = game.hp
	await _walk(Vector3(46.0, 0.0, 0.0), 6.0)
	await _drop(1.2)
	_check(_pos().y < 1.0 and _pos().y > -0.5, "did not drop through the skylight into the depot (%s)" % str(_pos()))
	_check(game.hp == hp_before, "skylight drop dealt fall damage")
	await _walk(Vector3(Arsenal.SEAL_USE.x, 0.0, Arsenal.SEAL_USE.z), 4.0)
	_use(Arsenal.SEAL_USE)
	_check(bool(st.arsenal_done) and str(st.arsenal_method) == "sneak", "Route B did not take the seal by sneak")
	_check(_journal("arsenal_taken").contains("skylight"), "seal journal missing the sneak telling")
	golem = _enemy_by_id("arsenal_enforcer")
	_check(golem == null or bool(golem.get_meta("dormant")), "golem should be dismissed after the seal is taken")

	# 5. Optional secret.
	st = await _mount({})
	_place(Arsenal.SECRET_POS)
	await _frames(2)
	var flasks_before: int = game.flasks
	_check(str(_use(Arsenal.SECRET_POS)).contains("LOCKER") or str(_use(Arsenal.SECRET_POS)).contains("PORTER"), "no secret locker prompt")
	_check(bool(st.arsenal_secret), "secret not claimed")
	_check(game.flasks == flasks_before + 1, "secret did not grant a flask")
	_check(_journal("arsenal_secret").contains("porter"), "secret journal missing")

	# 6. Curfew sweep — blind: the searchlight summons a patrol when it holds you.
	st = await _mount({})
	_place(Vector3(20.0, 0.0, 0.0))
	st.watch_phase = 0.5
	await _tick(st, 1.5)
	_check(_enemy_by_id("arsenal_sweep") == null, "sweep summoned outside the curfew sweep")
	st.watch_phase = 0.9
	await _tick(st, 1.5)
	_check(_enemy_by_id("arsenal_sweep") != null, "blind sweep did not summon a patrol when it held the player")

	# 7. Curfew sweep — key: the rented eyes slide off; the patrol is a listener.
	st = await _mount({}, "key")
	_check(_enemy_by_id("arsenal_listener") != null and _enemy_by_id("arsenal_patrol_0") == null, "key patrol should be a single stalker")
	_place(Vector3(20.0, 0.0, 0.0))
	st.watch_phase = 0.9
	await _tick(st, 1.5)
	_check(_enemy_by_id("arsenal_sweep") == null, "key sweep should not summon (rented eyes slide off)")

	# 8. Junk state is repaired to JSON-safe defaults.
	st = await _mount({"arsenal_method": "maybe", "arsenal_done": 1.0, "arsenal_boiler": 1, "arsenal_sneak": 2, "arsenal_secret": 3})
	_check(str(st.arsenal_method) == "disable" and bool(st.arsenal_done) and bool(st.arsenal_boiler) and bool(st.arsenal_sneak) and bool(st.arsenal_secret), "junk state not repaired")

	if failures.is_empty():
		print("WATCH ARSENAL PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("WATCH ARSENAL FAILED %d/%d" % [failures.size(), checks])
		quit(1)
