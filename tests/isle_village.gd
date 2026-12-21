extends SceneTree

## Standalone headless regression for Chapter XVIII — the west fishing village
## on the Isle of Two Blades (scripts/chapters/isle_village.gd).
##
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --fixed-fps 60 --script tests/isle_village.gd
##
## The village is mounted alone with a stub hub floor east of x -14 so the east
## doorway leads onto solid ground. The full loop is exercised with a real
## capsule: footprint and opening, the gust phase, the reeds that hide the
## player during a gust, the signal-bell alarm with its rope, freeing the ferry
## crew, taking the Reed House blade-half, both solutions (stealth through the
## reeds vs loud combat, with and without cutting the alarm rope), the hidden
## cache, enemy persistence, save-safety and no-softlock fall safety.

const L = preload("res://scripts/level_builder.gd")
const Isle = preload("res://scripts/chapters/isle_village.gd")
const Save = preload("res://scripts/save_system.gd")

const DT := 1.0 / 60.0
const CH := "ch18_isle"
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
		printerr("ISLE VILLAGE TEST TIMEOUT")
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
	game.npc_nodes.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.camera_shake = 0.0
	game.level_states[CH] = state
	# Stub hub floor east of x -14 so the east doorway leads onto solid ground.
	L.slab(game.level_root, "stub_hub", Rect2(-14.0, 22.0, 14.0, 16.0), 0.0, game.mats.basalt, 0.6)
	var st: Dictionary = game._state()
	Isle.build(game, game.level_root, st)
	_place(Vector3(-13.0, 0.0, 30.0))
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		Isle.step(game, st, DT)
	await physics_frame


func _set_wind(st: Dictionary, windy: bool) -> void:
	st.gust = 0.75 if windy else 0.25
	Isle.step(game, st, DT)


func _use() -> String:
	var prompt := Isle.interact(game, false)
	Isle.interact(game, true)
	return prompt


func _guards() -> Array:
	var out := []
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")).begins_with("village_guard"):
			out.append(e)
	return out


func _all_dormant() -> bool:
	for g in _guards():
		if not bool(g.get_meta("dormant", true)):
			return false
	return true


func _fight_guards(st: Dictionary) -> void:
	for g in _guards().duplicate():
		if is_instance_valid(g):
			game._damage_enemy(g, 10000, false)
	for _i in 2:
		Isle.step(game, st, DT)
		await physics_frame


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 10.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -3.0, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _walk(to: Vector3, st: Dictionary, seconds: float) -> void:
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
		Isle.step(game, st, DT)
		await physics_frame
	body.velocity = Vector3.ZERO


func _sneak(to: Vector3, st: Dictionary, seconds: float) -> void:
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
		# Hold the shared gust phase so the player stays hidden in the reeds.
		st.gust = 0.75
		Isle.step(game, st, DT)
		_check(_all_dormant(), "guard woke during stealth at %s" % str(body.global_position))
		await physics_frame
	body.velocity = Vector3.ZERO


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := Isle.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s' (%d)" % [stage, g.text, str(g.text).length()])


func _bounds_ok() -> bool:
	var ok := true
	var holder: Node = (Isle.runtime(game) as Dictionary).holder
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
			if box.position.x < -56.15 or box.end.x > -13.85 or box.position.z < 11.85 or box.end.z > 48.15 or box.position.y < -2.0 or box.end.y > 12.0:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


# Sneak from the east gate, around the reeds, to the cage and then to the
# Reed House — all while a gust hides the player from every guard.
func _sneak_to_cage(st: Dictionary) -> void:
	await _sneak(Vector3(-16.0, 0.0, 30.0), st, 4)   # through the east door
	await _sneak(Vector3(-16.0, 0.0, 42.0), st, 6)   # south along the east band
	await _sneak(Vector3(-30.0, 0.0, 43.0), st, 6)   # west along the south band
	_check(_all_dormant(), "guard woke at the cage")


# Wind around the Reed House (west of it, then along its north face) and step
# through the door to the blade-half. The reeds make the loop passable; the
# house walls block the short cut, which is what keeps it a real approach.
func _route_to_blade(st: Dictionary, sneak: bool) -> void:
	for wp: Vector3 in [Vector3(-52.0, 0.0, 42.0), Vector3(-52.0, 0.0, 13.0), Vector3(-46.0, 0.0, 13.0), Vector3(-46.0, 0.0, 18.5)]:
		if sneak:
			await _sneak(wp, st, 8)
		else:
			await _walk(wp, st, 8)


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# 1. Build, footprint, shell, opening, and defaults.
	var st := await _mount({})
	_check(game.level_root.has_meta(Isle.META_KEY) and not Isle.runtime(game).is_empty(), "runtime missing from root meta")
	_check(not bool(st.village_done) and not bool(st.village_seen) and not bool(st.village_crew) and not bool(st.village_rope) and not bool(st.village_alarm) and not bool(st.village_secret), "defaults wrong")
	_check(st.has("gust"), "shared gust phase missing from state")
	_check(_bounds_ok(), "geometry escapes x -56..-14 z 12..48")
	_check(absf(_floor_y(-16.0, 20.0)) < 0.05 and absf(_floor_y(-25.0, 30.0)) < 0.05 and absf(_floor_y(-46.0, 30.0)) < 0.05, "village floor not at y 0")
	# East doorway x=-14 z 26..34 clear to y 5; east wall solid elsewhere.
	_check(_ray(Vector3(-13.0, 1.2, 28.0), Vector3(-15.0, 1.2, 28.0)).is_empty() and _ray(Vector3(-13.0, 1.2, 32.0), Vector3(-15.0, 1.2, 32.0)).is_empty(), "east opening blocked")
	_check(not _ray(Vector3(-13.0, 1.2, 20.0), Vector3(-15.0, 1.2, 20.0)).is_empty() and not _ray(Vector3(-13.0, 1.2, 38.0), Vector3(-15.0, 1.2, 38.0)).is_empty(), "east wall leaves missing")
	_check(not _ray(Vector3(-13.0, 5.5, 30.0), Vector3(-15.0, 5.5, 30.0)).is_empty(), "no east lintel")
	_guide_ok(st, "fresh")
	_check(str(Isle.guide(st).text).contains("CREW"), "fresh guide should point at the ferry crew")

	# 2. Gust phase wraps and reaches the windy stretch.
	_set_wind(st, true)
	_check(float(st.gust) >= Isle.WINDY_AT, "windy phase did not set gust >= %.2f" % Isle.WINDY_AT)
	_set_wind(st, false)
	_check(float(st.gust) < Isle.WINDY_AT, "calm phase did not lower gust")

	# 3. Enemy spawns: the watch is a deliberate, layered composition.
	_check(game.enemies.size() == Isle.GUARD_SPAWNS.size(), "expected %d guards, got %d" % [Isle.GUARD_SPAWNS.size(), game.enemies.size()])
	var vrt: Dictionary = Isle.runtime(game)
	_check(not (vrt.villagers as Array).is_empty() and not (vrt.crew as Array).is_empty(), "no villagers or crew present")

	# 4. Save-safety: done/secret state is JSON safe and survives serialization.
	st.village_done = true
	st.village_crew = true
	st.village_rope = true
	st.village_alarm = true
	st.village_secret = true
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	_check(bool(saved.village_done) and bool(saved.village_crew) and bool(saved.village_secret) and bool(saved.village_alarm), "state not JSON safe")
	var serialized: Dictionary = Save.serialize_game(game)
	_check(serialized.get("level_states", {}).get(CH, {}).get("village_done", false) == true, "save system did not serialize village_done")

	# 5. Stealth solution: free the crew and take the blade entirely hidden.
	st = await _mount({})
	_set_wind(st, true)
	await _sneak_to_cage(st)
	var cage_prompt := _use()
	_check(cage_prompt.contains("CREW"), "no crew prompt at the cage, got '%s'" % cage_prompt)
	_check(bool(st.village_crew), "freeing did not set village_crew")
	_check(_journal("village_crew").contains("crew"), "crew journal missing")
	# Door unbarred; wind around the Reed House and take the blade-half.
	await _route_to_blade(st, true)
	_guide_ok(st, "crew freed")
	_check(str(Isle.guide(st).text).contains("BLADE"), "after crew, guide should point at the blade-half")
	var blade_prompt := _use()
	_check(blade_prompt.contains("BLADE"), "no blade prompt, got '%s'" % blade_prompt)
	_check(bool(st.village_done), "blade-half did not set village_done")
	_check(_journal("village_blade").contains("blade-half"), "blade journal missing")
	_check(not bool(st.village_alarm), "alarm rang during a clean stealth run")
	_check(_all_dormant(), "guards woke during a clean stealth run")
	_guide_ok(st, "done")
	_check(str(Isle.guide(st).text).contains("EAST"), "after blade, guide should point east")

	# 6. Loud combat, smart path: cut the alarm rope first, then fight the base
	#    watch — the bell must not ring and no reinforcements may appear.
	st = await _mount({})
	_set_wind(st, true)
	await _sneak(Vector3(-16.0, 0.0, 30.0), st, 4)   # through the east door
	await _sneak(Vector3(-16.0, 0.0, 42.0), st, 6)   # south along the east band
	await _sneak(Vector3(-34.0, 0.0, 42.0), st, 6)   # west along the south band
	var rope_prompt := _use()
	_check(rope_prompt.contains("ROPE"), "no rope prompt, got '%s'" % rope_prompt)
	_check(bool(st.village_rope), "rope did not cut")
	_check(_journal("village_rope").contains("rope"), "rope journal missing")
	_set_wind(st, false)
	await _walk(Vector3(-27.0, 0.0, 31.0), st, 4)   # expose beside guard b
	await _tick(st, 3.0)
	_check(not _all_dormant(), "guard did not wake when the player was exposed")
	_check(not bool(st.village_alarm), "bell rang despite a cut rope")
	_check(game.enemies.size() == Isle.GUARD_SPAWNS.size(), "reinforcements appeared despite a cut rope")
	await _fight_guards(st)
	_check(game.enemies.is_empty(), "base watch not defeated")
	await _walk(Vector3(-30.0, 0.0, 43.0), st, 6)
	_use()
	await _route_to_blade(st, false)
	_use()
	_check(bool(st.village_crew) and bool(st.village_done), "combat (cut rope) path did not complete")

	# 7. Loud combat, blunt path: fight without cutting the rope — the bell
	#    rings only after the spot delay, then summons two reinforcements.
	st = await _mount({})
	_set_wind(st, false)
	_place(Vector3(-26.0, 0.0, 31.0))
	await _tick(st, 1.0)
	_check(not bool(st.village_alarm), "alarm rang instantly, before the spot delay")
	await _tick(st, 1.5)
	_check(bool(st.village_alarm), "bell did not ring after the spot delay")
	_check(game.enemies.size() == Isle.GUARD_SPAWNS.size() + Isle.REINFORCEMENT_SPAWNS.size(), "reinforcements did not arrive (%d)" % game.enemies.size())
	_check(not _all_dormant(), "alarm left guards asleep")
	await _fight_guards(st)
	_check(game.enemies.is_empty(), "watch + reinforcements not defeated")
	await _walk(Vector3(-30.0, 0.0, 43.0), st, 6)
	_use()
	await _route_to_blade(st, false)
	_use()
	_check(bool(st.village_crew) and bool(st.village_done), "combat (alarm) path did not complete")

	# 8. Hidden reward in the bamboo.
	st = await _mount({})
	_place(Vector3(-50.0, 0.0, 40.0))
	await _walk(Vector3(-52.0, 0.0, 44.0), st, 4)
	var flasks_before: int = game.flasks
	var secret_prompt := _use()
	_check(secret_prompt.contains("CACHE"), "no secret cache prompt, got '%s'" % secret_prompt)
	_check(bool(st.village_secret), "secret not claimed")
	_check(game.flasks == flasks_before + 1, "secret did not grant a flask")
	_check(_journal("village_secret").contains("flask"), "secret journal missing")

	# 9. Enemy persistence: killing the watch survives a rebuild.
	st = await _mount({})
	_set_wind(st, false)
	await _walk(Vector3(-27.0, 0.0, 31.0), st, 4)
	await _tick(st, 3.0)
	await _fight_guards(st)
	_check(game.enemies.is_empty(), "watch not cleared")
	var dead_count: int = (st.dead as Array).size()
	_check(dead_count == Isle.GUARD_SPAWNS.size() + Isle.REINFORCEMENT_SPAWNS.size(), "dead list size %d" % dead_count)
	st = await _mount(st)
	_check(game.enemies.is_empty(), "dead guards respawned after rebuild")

	# 10. Junk state is repaired to JSON-safe defaults.
	st = await _mount({"village_done": 1.0, "village_crew": "yes", "village_rope": 3, "village_secret": 1, "gust": "x"})
	_check(bool(st.village_done) and bool(st.village_crew) and bool(st.village_rope) and bool(st.village_secret), "junk state not repaired")
	_check(st.gust is float or st.gust is int, "junk gust not repaired")
	_guide_ok(st, "done")

	# 11. No softlock: the player can always reach the cage and blade (already
	#     shown above), and a fall from a roof lands safely on the floor.
	_place(Vector3(-46.0, 4.6, 18.0))
	var hp_before: int = game.hp
	var vel := Vector3.ZERO
	for _i in int(1.5 / DT):
		vel.y -= GRAV * DT
		game.player.velocity = vel
		game.player.move_and_slide()
		await physics_frame
	_check(game.hp == hp_before, "fell to death or took lethal fall damage")
	_check(_pos().y < 1.0 and _pos().y > -1.0, "player did not land on the floor (%s)" % str(_pos()))

	if failures.is_empty():
		print("ISLE VILLAGE PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("ISLE VILLAGE FAILED %d/%d" % [failures.size(), checks])
		quit(1)
