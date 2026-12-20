extends SceneTree

## Standalone headless regression for Chapter XIV — the west breathing-pump
## gallery (scripts/chapters/flesh_lung.gd).
##
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/flesh_lung.gd
## The gallery is mounted alone with a stub hub floor east of x -12 so the
## player has solid ground at the entry. Both solutions, the breath cycle, the
## secret, the shortcut lift, combat, saves and fall safety are exercised with a
## real capsule.

const L = preload("res://scripts/level_builder.gd")
const Lung = preload("res://scripts/chapters/flesh_lung.gd")
const Save = preload("res://scripts/save_system.gd")

const DT := 1.0 / 60.0
const CH := "ch14_flesh"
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
		printerr("FLESH LUNG TEST TIMEOUT")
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


func _mount(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	# Clear stale runtime references to freed nodes.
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
	# Stub hub floor east of x -12 so the entry opening leads onto solid ground.
	L.slab(game.level_root, "stub_hub", Rect2(-12.0, -8.0, 14.0, 16.0), 0.0, game.mats.basalt, 0.6)
	var st: Dictionary = game._state()
	Lung.build(game, game.level_root, st)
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
		Lung.step(game, st, DT)
	await physics_frame


func _use(at: Vector3) -> String:
	_place(at)
	var prompt := Lung.interact(game, false)
	Lung.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 7.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -3.0, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _piston_deck(i: int) -> float:
	var rt: Dictionary = Lung.runtime(game)
	return (rt.pistons[i] as Node3D).position.y + Lung.PISTON_DECK * 0.5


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
		body.velocity.y = body.velocity.y - 18.0 * DT if not body.is_on_floor() else -0.5
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO


# Jump-capable traversal for the 0.9 m piston risers (nearly adjacent decks).
func _hop_to(target: Vector3, seconds: float) -> void:
	var body: CharacterBody3D = game.player
	for _i in int(seconds / DT):
		var d := Vector3(target.x - body.global_position.x, 0, target.z - body.global_position.z)
		if d.length() < 0.4 and body.is_on_floor():
			break
		var v := d.normalized() * 2.4
		body.velocity.x = v.x
		body.velocity.z = v.z
		if body.is_on_floor():
			body.velocity.y = 6.3
		else:
			body.velocity.y -= GRAV * DT
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := Lung.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s'" % [stage, g.text])


func _bounds_ok() -> bool:
	var ok := true
	var holder: Node = (Lung.runtime(game) as Dictionary).holder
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
			if box.position.x < -52.15 or box.end.x > -11.85 or box.position.z < -16.15 or box.end.z > 16.15 or box.position.y < -2.0 or box.end.y > 12.5:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# 1. Build, footprint, shell, opening, defaults.
	var st := await _mount({})
	_check(game.level_root.has_meta(Lung.META_KEY) and not Lung.runtime(game).is_empty(), "runtime missing from root meta")
	_check(not bool(st.lung_done) and not bool(st.lung_secret) and not bool(st.lung_windway) and str(st.lung_route) == "", "defaults wrong")
	_check(_bounds_ok(), "geometry escapes x -52..-12 z -16..16")
	_check(absf(_floor_y(-20.0, 0.0)) < 0.05 and absf(_floor_y(-20.0, -14.0)) < 0.05 and absf(_floor_y(-30.0, 12.0)) < 0.05, "floor not at y 0")
	_check(absf(_floor_y(-45.0, 0.0) - Lung.BALCONY_Y) < 0.2, "balcony missing")
	# East opening z ±3.5 clear; east wall solid elsewhere.
	_check(_ray(Vector3(-11.0, 1.2, 0.0), Vector3(-13.0, 1.2, 0.0)).is_empty(), "east opening blocked")
	_check(_ray(Vector3(-11.0, 1.2, -3.0), Vector3(-13.0, 1.2, -3.0)).is_empty() and _ray(Vector3(-11.0, 1.2, 3.0), Vector3(-13.0, 1.2, 3.0)).is_empty(), "east opening narrower than z ±3.5")
	_check(not _ray(Vector3(-11.0, 1.2, 6.0), Vector3(-13.0, 1.2, 6.0)).is_empty() and not _ray(Vector3(-11.0, 1.2, -6.0), Vector3(-13.0, 1.2, -6.0)).is_empty(), "east wall leaves missing")
	_check(not _ray(Vector3(-11.0, 6.0, 0.0), Vector3(-13.0, 6.0, 0.0)).is_empty(), "no east lintel")
	_check(not _ray(Vector3(-50.0, 1.5, 0.0), Vector3(-53.0, 1.5, 0.0)).is_empty(), "west wall missing")
	_guide_ok(st, "fresh")
	_check(str(Lung.guide(st).text).contains("RIDE") or str(Lung.guide(st).text).contains("DIVERT"), "fresh guide should offer both routes")
	# Modest combat present and clearable.
	_check(game.enemies.size() >= 2, "expected two enemies, got %d" % game.enemies.size())
	for enemy in game.enemies.duplicate():
		game._damage_enemy(enemy, 10000, false)
	await _frames(2)
	_check(game.enemies.is_empty(), "enemies not cleared")

	# 2. The breath drives the pistons (pulse -> deck height).
	st.pulse = 0.4
	await _tick(st, 0.1)
	_check(absf(_piston_deck(0) - Lung.PISTON_REST[0]) < 0.05 and absf(_piston_deck(2) - Lung.PISTON_REST[2]) < 0.05, "pistons not at rest mid-inhale")
	st.pulse = 1.0
	await _tick(st, 0.1)
	_check(absf(_piston_deck(0) - Lung.PISTON_APEX[0]) < 0.05 and absf(_piston_deck(2) - Lung.PISTON_APEX[2]) < 0.05, "pistons not at apex on exhale")
	st.pulse = 0.5
	await _tick(st, 0.1)
	_check(absf(_piston_deck(0) - Lung.PISTON_REST[0]) < 0.05, "pistons not at rest at end of inhale")

	# 3. Solution A — RIDE the exhale: static staircase at apex is traversable.
	st.pulse = 1.0
	await _tick(st, 0.2)
	_place(Vector3(Lung.PISTON_X[0], Lung.PISTON_APEX[0] + 0.35, 0.0))
	await _frames(2)
	await _hop_to(Vector3(Lung.PISTON_X[1], Lung.PISTON_APEX[1] + 0.3, 0.0), 3.0)
	_check(_pos().y > Lung.PISTON_APEX[1] - 0.2, "could not climb piston 1 -> 2 (%s)" % str(_pos()))
	await _hop_to(Vector3(Lung.PISTON_X[2], Lung.PISTON_APEX[2] + 0.3, 0.0), 3.0)
	_check(_pos().y > Lung.PISTON_APEX[2] - 0.2, "could not climb piston 2 -> 3 (%s)" % str(_pos()))
	await _hop_to(Vector3(-40.0, Lung.BALCONY_Y + 0.3, 0.0), 3.0)
	_check(_pos().y > Lung.BALCONY_Y - 0.2 and _pos().x < -38.5, "could not reach the balcony via the pistons (%s)" % str(_pos()))
	await _walk(Vector3(Lung.BREATHLOCK_USE.x, 0.0, Lung.BREATHLOCK_USE.z), 4.0)
	_check(str(_use(Lung.BREATHLOCK_USE)).contains("TURN"), "no breathlock prompt")
	_check(bool(st.lung_done) and str(st.lung_route) == "ride", "Solution A did not open the lung")
	_check(_journal("flesh_lung_open").contains("lung let go"), "breathlock journal missing")

	# 4. Saves: done state is JSON safe and survives the save serialization.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	_check(bool(saved.lung_done) and str(saved.lung_route) == "ride", "done state not JSON safe")
	var serialized: Dictionary = Save.serialize_game(game)
	_check(serialized.get("level_states", {}).get(CH, {}).get("lung_done", false) == true, "save system did not serialize lung_done")

	# 5. Solution B — DIVERT: windway valve reveals the stair.
	st = await _mount({})
	_check(not _ray(Vector3(-27.5, 1.5, -14.0), Vector3(-29.5, 1.5, -14.0)).is_empty(), "windway gate should block before the valve")
	_check(str(_use(Vector3(-22.0, 0.0, -13.0))).contains("WINDWAY"), "no windway valve prompt")
	_check(bool(st.lung_windway), "windway valve did not open")
	var gate: StaticBody3D = (Lung.runtime(game) as Dictionary).gate
	_check(gate.collision_layer == 0, "gate collision not cleared after valve")
	_check(_ray(Vector3(-27.5, 1.5, -14.0), Vector3(-29.5, 1.5, -14.0)).is_empty(), "windway gate still blocks after the valve")
	_place(Vector3(-27.0, 0.0, -14.0))
	await _walk(Vector3(-42.0, 0.0, -14.0), 9.0)
	_check(_pos().y > Lung.BALCONY_Y - 0.2, "could not climb the windway stair (%s)" % str(_pos()))
	await _walk(Vector3(Lung.BREATHLOCK_USE.x, 0.0, Lung.BREATHLOCK_USE.z), 4.0)
	_use(Lung.BREATHLOCK_USE)
	_check(bool(st.lung_done) and str(st.lung_route) == "windway", "Solution B did not open the lung")

	# 6. Shortcut lift cycles once the lung is open.
	var lift: AnimatableBody3D = (Lung.runtime(game) as Dictionary).lift
	var y0: float = lift.position.y
	await _tick(st, 2.0)
	_check(lift.position.y != y0, "shortcut lift did not move after lung_done")
	_check(lift.position.y >= -0.25, "shortcut lift below the floor")

	# 7. Optional secret.
	_place(Vector3(Lung.SECRET_POS.x, Lung.SECRET_POS.y, Lung.SECRET_POS.z))
	await _frames(2)
	var flasks_before: int = game.flasks
	_check(str(_use(Lung.SECRET_POS)).contains("CACHE"), "no secret cache prompt")
	_check(bool(st.lung_secret), "secret not claimed")
	_check(game.flasks == flasks_before + 1, "secret did not grant a flask")
	_check(_journal("flesh_lung_secret").contains("Tender"), "secret journal missing")

	# 8. No instant death: the shaft has a solid floor and a survivable fall.
	st = await _mount({})
	_check(_floor_y(-40.0, 4.0) > -0.1, "shaft floor missing under the pistons")
	_place(Vector3(-35.0, 2.5, 4.0))
	var hp_before: int = game.hp
	var vel := Vector3.ZERO
	for _i in int(1.5 / DT):
		vel.y -= GRAV * DT
		game.player.velocity = vel
		game.player.move_and_slide()
		await physics_frame
	_check(game.hp == hp_before, "fell to death or took fall damage")
	_check(_pos().y < 1.0 and _pos().y > -1.0, "player did not land on the shaft floor (%s)" % str(_pos()))

	# 9. Junk state is repaired to JSON-safe defaults.
	st = await _mount({"lung_route": "maybe", "lung_done": 1.0, "lung_windway": 1, "lung_secret": 3})
	_check(str(st.lung_route) == "ride" and bool(st.lung_done) and bool(st.lung_windway) and bool(st.lung_secret), "junk state not repaired")

	if failures.is_empty():
		print("FLESH LUNG PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("FLESH LUNG FAILED %d/%d" % [failures.size(), checks])
		quit(1)
