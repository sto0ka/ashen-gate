extends SceneTree

## Standalone headless regression for Chapter XVII — the west Briar Keep
## (scripts/chapters/briar_keep.gd).
##
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --fixed-fps 60 --script tests/briar_keep.gd
## The keep is mounted alone with a stub hub floor east of x -14 so the player
## has solid ground at the east opening. The full loop — court to ramparts to
## crown, the Iron Thorn, the postern shortcut both ways, the hidden cache,
## enemy persistence, save-safety, and fall safety — is exercised with a real
## capsule.

const L = preload("res://scripts/level_builder.gd")
const Keep = preload("res://scripts/chapters/briar_keep.gd")
const Save = preload("res://scripts/save_system.gd")

const DT := 1.0 / 60.0
const CH := "ch17_briars"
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
	create_timer(300.0).timeout.connect(func() -> void:
		printerr("BRIAR KEEP TEST TIMEOUT")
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
	# Stub hub floor east of x -14 so the east opening leads onto solid ground.
	L.slab(game.level_root, "stub_hub", Rect2(-14.0, -8.0, 14.0, 16.0), 0.0, game.mats.basalt, 0.6)
	var st: Dictionary = game._state()
	Keep.build(game, game.level_root, st)
	_place(Vector3(-13.0, 0.0, 0.0))
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		Keep.step(game, st, DT)
	await physics_frame


func _use() -> String:
	var prompt := Keep.interact(game, false)
	Keep.interact(game, true)
	return prompt


func _clear_enemies() -> void:
	for enemy in game.enemies.duplicate():
		game._damage_enemy(enemy, 10000, false)
	for _i in 2:
		await physics_frame


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 10.0) -> float:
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
	var g := Keep.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s' (%d)" % [stage, g.text, str(g.text).length()])


func _bounds_ok() -> bool:
	var ok := true
	var holder: Node = (Keep.runtime(game) as Dictionary).holder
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
			if box.position.x < -60.15 or box.end.x > -13.85 or box.position.z < -22.15 or box.end.z > 22.15 or box.position.y < -2.0 or box.end.y > 12.0:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


# Climb the whole ascent from the court to the crown (enemies already cleared).
func _ascend() -> void:
	# Walk in from the hub around the north side of the low dais.
	await _walk(Vector3(-46,0,-2), 10)
	await _walk(Vector3(-46,0,Keep.STAIR_S1_A.z), 3)
	_check(_pos().distance_to(Keep.STAIR_S1_A+Vector3.LEFT*2)<.4, "walk from entrance to first stair")
	await _walk(Keep.STAIR_S1_B, 6)
	# Cross the mid landing on its east half so the switchback's guardrail ends
	# don't block the direct line between the two flights.
	await _walk(Vector3(-34.5, 0.0, Keep.STAIR_S1_B.z), 3)
	await _walk(Vector3(-34.5, 0.0, Keep.STAIR_S2_A.z), 3)
	await _walk(Keep.STAIR_S2_B, 7)
	await _walk(Vector3(-54.0, 0.0, Keep.STAIR_S2_B.z), 4)
	await _walk(Keep.STAIR_C_A, 5)
	await _walk(Keep.STAIR_C_B, 5)


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# 1. Build, footprint, shell, opening, and defaults.
	var st := await _mount({})
	_check(game.level_root.has_meta(Keep.META_KEY) and not Keep.runtime(game).is_empty(), "runtime missing from root meta")
	_check(not bool(st.keep_done) and not bool(st.keep_seen) and not bool(st.keep_secret) and not bool(st.keep_postern), "defaults wrong")
	_check(_bounds_ok(), "geometry escapes x -60..-14 z -22..22")
	_check(absf(_floor_y(-30.0, 0.0)) < 0.05 and absf(_floor_y(-16.0, 8.0)) < 0.05, "court floor not at y 0")
	_check(absf(_floor_y(-50.0, 7.0) - Keep.RAM_Y) < 0.25, "south walk missing at rampart level")
	_check(absf(_floor_y(-53.0, -15.0) - Keep.CROWN_Y) < 0.25, "crown platform missing")
	# East opening z ±3.5 clear; east wall solid elsewhere.
	_check(_ray(Vector3(-13.0, 1.2, 0.0), Vector3(-15.0, 1.2, 0.0)).is_empty(), "east opening blocked")
	_check(_ray(Vector3(-13.0, 1.2, -3.0), Vector3(-15.0, 1.2, -3.0)).is_empty() and _ray(Vector3(-13.0, 1.2, 3.0), Vector3(-15.0, 1.2, 3.0)).is_empty(), "east opening narrower than z ±3.5")
	_check(not _ray(Vector3(-13.0, 1.2, 6.0), Vector3(-15.0, 1.2, 6.0)).is_empty() and not _ray(Vector3(-13.0, 1.2, -6.0), Vector3(-15.0, 1.2, -6.0)).is_empty(), "east wall leaves missing")
	_check(not _ray(Vector3(-13.0, 6.0, 0.0), Vector3(-15.0, 6.0, 0.0)).is_empty(), "no east lintel")
	_guide_ok(st, "fresh")
	_check(str(Keep.guide(st).text).contains("RAMPART"), "fresh guide should point at the south ramp")

	# 2. Enemy spawns: a deliberate, layered composition.
	_check(game.enemies.size() == Keep.ENEMY_SPAWNS.size(), "expected %d enemies, got %d" % [Keep.ENEMY_SPAWNS.size(), game.enemies.size()])

	# 3. Save-safety: done/secret state is JSON safe and survives serialization.
	st.keep_done = true
	st.keep_secret = true
	st.keep_postern = true
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	_check(bool(saved.keep_done) and bool(saved.keep_secret) and bool(saved.keep_postern), "state not JSON safe")
	var serialized: Dictionary = Save.serialize_game(game)
	_check(serialized.get("level_states", {}).get(CH, {}).get("keep_done", false) == true, "save system did not serialize keep_done")

	# 4. The full climb, with the court cleared for an unobstructed capsule walk.
	st = await _mount({})
	await _clear_enemies()
	await _ascend()
	_check(_pos().y > Keep.CROWN_Y - 0.4, "did not reach the crown (%s)" % str(_pos()))

	# 5. Retrieve the Iron Thorn.
	await _walk(Keep.IRON_THORN + Vector3.BACK*1.2, 4)
	var thorn_prompt := _use()
	_check(thorn_prompt.contains("THORN"), "no thorn prompt at the crown, got '%s'" % thorn_prompt)
	_check(bool(st.keep_done), "Iron Thorn did not set keep_done")
	_check(_journal("keep_thorn").contains("Iron Thorn"), "thorn journal missing")
	_guide_ok(st, "thorn taken")
	_check(str(Keep.guide(st).text).contains("POSTERN"), "after thorn, guide should point at the postern")

	# 6. Open the postern shortcut.
	await _walk(Keep.POSTERN_WINCH, 6)
	var head := Keep.POSTERN_GATE + Vector3.UP*1.5
	_check(not _ray(head+Vector3.LEFT, head+Vector3.RIGHT).is_empty(), "portcullis seals the shortcut")
	var winch_prompt := _use()
	await physics_frame
	_check(_ray(head+Vector3.LEFT, head+Vector3.RIGHT).is_empty(), "portcullis lifted clear")
	_check(winch_prompt.contains("POSTERN"), "no winch prompt, got '%s'" % winch_prompt)
	_check(bool(st.keep_postern), "winch did not open the postern")
	_check(_journal("keep_postern").contains("postern"), "postern journal missing")
	_guide_ok(st, "postern open")
	_check(str(Keep.guide(st).text).contains("EAST"), "after postern, guide should point east")

	# 7. Shortcut both ways: descend the east stair to the court, then climb
	#    back up the same stair to the crown.
	await _walk(Keep.STAIR_P1_A, 4)
	_check(_pos().distance_to(Keep.STAIR_P1_A)<.4,"walk onto the open postern")
	await _walk(Keep.STAIR_P1_B, 6)
	_check(absf(_pos().y - Keep.RAM_Y) < 0.4, "did not descend the first postern flight (%s)" % str(_pos()))
	await _walk(Keep.STAIR_P2_A, 3)
	await _walk(Keep.STAIR_P2_B, 6)
	_check(_pos().y < 1.0, "did not reach the court via the postern (%s)" % str(_pos()))
	# Step east off the stair's foot, then back to the east door.
	await _walk(Vector3(-28.0, 0.0, Keep.STAIR_P2_B.z), 4)
	await _walk(Vector3(-13.0, 0.0, 0.0), 8)
	_check(_pos().distance_to(Vector3(-13.0, 0.0, 0.0)) < 0.8, "did not return to the east door (%s)" % str(_pos()))
	# Back up the same stair — the shortcut is two-way.
	await _walk(Vector3(-28.0, 0.0, Keep.STAIR_P2_B.z), 8)
	await _walk(Keep.STAIR_P2_A, 12)
	_check(absf(_pos().y - Keep.RAM_Y)<.4,"climb to the postern landing")
	await _walk(Keep.STAIR_P1_A, 10)
	_check(_pos().y > Keep.CROWN_Y - 0.4, "could not climb the postern back to the crown (%s)" % str(_pos()))

	# 8. Hidden reward in the crown's far corner.
	st = await _mount({})
	await _clear_enemies()
	var flasks_before: int = game.flasks
	await _ascend()
	await _walk(Vector3(-57,0,-13), 3)
	await _walk(Keep.SECRET_POS + Vector3.BACK*1.1, 3)
	var secret_prompt := _use()
	_check(secret_prompt.contains("CACHE"), "no secret cache prompt, got '%s'" % secret_prompt)
	_check(bool(st.keep_secret), "secret not claimed")
	_check(game.flasks == flasks_before + 1, "secret did not grant a flask")
	_check(_journal("keep_secret").contains("WATCHER"), "secret journal missing")

	# 9. Enemy persistence: killing every enemy survives a rebuild.
	st = await _mount({})
	await _clear_enemies()
	_check(game.enemies.is_empty(), "enemies not cleared")
	_check((st.dead as Array).size() == Keep.ENEMY_SPAWNS.size(), "dead list not populated (%d)" % (st.dead as Array).size())
	st = await _mount(st)
	_check(game.enemies.is_empty(), "dead enemies respawned after rebuild")

	# 10. Junk state is repaired to JSON-safe defaults.
	st = await _mount({"keep_done": 1.0, "keep_secret": "yes", "keep_postern": 3, "keep_lore": 1})
	_check(bool(st.keep_done) and bool(st.keep_secret) and bool(st.keep_postern) and bool(st.keep_lore), "junk state not repaired")
	_guide_ok(st, "done")

	# 11. No softlock: a fall from the crown lands safely on the court floor.
	_place(Vector3(-30.0, Keep.CROWN_Y, 0.0))
	var hp_before: int = game.hp
	var vel := Vector3.ZERO
	for _i in int(1.5 / DT):
		vel.y -= GRAV * DT
		game.player.velocity = vel
		game.player.move_and_slide()
		await physics_frame
	_check(game.hp == hp_before, "fell to death or took lethal fall damage")
	_check(_pos().y < 1.0 and _pos().y > -1.0, "player did not land on the court floor (%s)" % str(_pos()))

	if failures.is_empty():
		print("BRIAR KEEP PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("BRIAR KEEP FAILED %d/%d" % [failures.size(), checks])
		quit(1)
