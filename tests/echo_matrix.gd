extends SceneTree
## Echo matrix: every module in Echoes.MODULES is treated as a black box and
## checked across three profiles of the campaign's earlier choices (unmade,
## first allowed value everywhere, last allowed value everywhere). For every
## profile and chapter the chapter is loaded, ticked 60 frames, and Echoes.build
## is run a second time on a scratch root to prove echoes change none of:
## enemy IDs/count, the objective guide, the chapter's own state, or registered
## transitions. Frame 10 to frame 60 must not grow the level's node count and
## all transforms under level_root must stay finite.
const Echoes = preload("res://scripts/echoes/echoes.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const WorldState = preload("res://scripts/depth/world_state.gd")
const NavigationGuide = preload("res://scripts/navigation.gd")

const PROFILES := [-1, 0, 1]
const PROFILE_NAMES := {-1: "unmade", 0: "first", 1: "last"}
const STEP_FRAMES := 60
const COUNT_AT := 10

var game
var failed := 0


func check(ok: bool, what: String):
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _initialize():
	create_timer(150).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _apply_profile(pick: int):
	game._init_level_states()
	game.chapter_entry = {}
	game.story_flags.clear()
	for key: String in Remembrance.FACTS:
		var spec: Array = Remembrance.FACTS[key]
		var values: Array = spec[2]
		var value := ""
		if pick == 0:
			value = values[0]
		elif pick == 1:
			value = values[values.size() - 1]
		game.level_states[spec[0]][spec[1]] = value
	var hollow: Dictionary = game.level_states["ch4_hollow"]
	var tag := "profile " + str(PROFILE_NAMES[pick])
	if pick == 0:
		game.story_flags.append("menders_infirmary")
		game.story_flags.append("hesk_recorded")
		check(WorldState.commit(hollow, {
			"brand_memory": "filed", "brand_trust": 1,
			"bonded_stage": 2, "bonded_method": "weight", "bonded_solved": true,
		}), tag + " brand world commit")
	elif pick == 1:
		game.story_flags.append("menders_lockhouse")
		game.story_flags.append("hesk_home")
		check(WorldState.commit(hollow, {
			"brand_memory": "broke", "brand_trust": -1,
			"bonded_stage": 1, "bonded_method": "frost", "bonded_solved": false,
		}), tag + " brand world commit")
	for key: String in Remembrance.FACTS:
		var spec: Array = Remembrance.FACTS[key]
		var values: Array = spec[2]
		var expected := ""
		if pick == 0:
			expected = values[0]
		elif pick == 1:
			expected = values[values.size() - 1]
		check(Remembrance.fact(game, key) == expected, "%s fact %s" % [tag, key])
	check(Remembrance.menders(game) == (["", "infirmary", "lockhouse"][pick + 1]), tag + " menders")
	check(Remembrance.hesk(game) == (["", "hesk_recorded", "hesk_home"][pick + 1]), tag + " hesk")
	check(Remembrance.stores_open(game) == (pick == 0), tag + " stores_open")
	check(Remembrance.brand_trust(game) == ([0, 1, -1][pick + 1]), tag + " brand_trust")


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame
	game.set_process(false)
	if not game.has_method("_load_chapter"):
		printerr("FAIL: main script did not compile; an echo module has a parse error")
		quit(1)
		return

	for pick: int in PROFILES:
		_apply_profile(pick)
		for cid: String in Echoes.MODULES:
			await _check_chapter(cid, pick)

	if failed == 0:
		print("ECHO MATRIX PASS: %d profiles x %d chapters, build invariants, 60-frame stability" % [PROFILES.size(), Echoes.MODULES.size()])
	game.queue_free()
	await process_frame
	await process_frame
	quit(mini(failed, 1))


func _check_chapter(cid: String, pick: int):
	game._load_chapter(cid, true, false)
	await physics_frame
	var tag := "%s/%s" % [PROFILE_NAMES[pick], cid]
	check(game.chapter_id == cid, tag + " loaded")
	check(is_instance_valid(game.level_root) and game.level_root.get_child_count() > 0, tag + " has a level")

	var count_at := -1
	var peak := 0
	for frame in range(1, STEP_FRAMES + 1):
		Echoes.step(game, 1.0 / float(STEP_FRAMES))
		if frame >= COUNT_AT:
			var nodes := _node_count(game.level_root)
			if frame == COUNT_AT:
				count_at = nodes
			else:
				peak = maxi(peak, nodes)
			if frame == COUNT_AT or frame == STEP_FRAMES:
				var bad := _bad_transforms(game.level_root)
				check(bad.is_empty(), "%s frame %d non-finite transform: %s" % [tag, frame, ", ".join(bad)])
	check(count_at >= 0, tag + " counted level nodes")
	check(peak <= count_at, "%s node count grew %d -> %d between frame %d and %d" % [tag, count_at, peak, COUNT_AT, STEP_FRAMES])

	# The chapter is built with echoes. Run Echoes.build a second time on a
	# scratch root and prove it leaves the observables untouched.
	var before := _snapshot()
	var saved_enemies: Array = game.enemies.duplicate()
	var saved_flags: Array = game.story_flags.duplicate()
	var real_root: Node3D = game.level_root
	var scratch := Node3D.new()
	scratch.name = "echo_scratch_root"
	for key: StringName in real_root.get_meta_list():
		if not scratch.has_meta(key):
			scratch.set_meta(key, real_root.get_meta(key))
	game.add_child(scratch)
	game.level_root = scratch
	Echoes.build(game)
	game.level_root = real_root
	var after := _snapshot()
	game.remove_child(scratch)
	scratch.free()
	game.enemies.clear()
	for enemy: Variant in saved_enemies:
		if is_instance_valid(enemy):
			game.enemies.append(enemy)
	game.story_flags.clear()
	for flag: Variant in saved_flags:
		game.story_flags.append(str(flag))

	check(_deep_equal(before.enemy_ids, after.enemy_ids), tag + " echo changed enemy IDs")
	check(before.enemy_count == after.enemy_count, tag + " echo changed enemy count %d -> %d" % [before.enemy_count, after.enemy_count])
	check(before.guide_text == after.guide_text, tag + " echo changed guide text %s -> %s" % [before.guide_text, after.guide_text])
	check(_deep_equal(before.guide_target, after.guide_target), tag + " echo changed guide target %s -> %s" % [str(before.guide_target), str(after.guide_target)])
	check(_deep_equal(before.state, after.state), tag + " echo changed chapter state")
	check(_deep_equal(before.exits, after.exits), tag + " echo changed registered transitions")
	check(after.diagnostics <= before.diagnostics, tag + " echo added story_director diagnostics: %s" % str(game.story_director.get_diagnostics()))


func _snapshot() -> Dictionary:
	var ids: Array = []
	for enemy: Variant in game.enemies:
		if is_instance_valid(enemy):
			ids.append(str(enemy.get_meta("id", enemy.name)))
		else:
			ids.append("<freed>")
	var guide: Dictionary = NavigationGuide.current(game)
	var exits: Array = []
	for exit_info: Dictionary in game.story_director.get_exits():
		var pos: Variant = exit_info.get("position")
		exits.append({
			"id": str(exit_info.get("id", "")),
			"label": str(exit_info.get("label", "")),
			"kind": str(exit_info.get("kind", "")),
			"destination": str(exit_info.get("destination", "")),
			"position": [pos.x, pos.y, pos.z] if pos is Vector3 else null,
			"active": bool(exit_info.get("active", false)),
		})
	exits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.id) < str(b.id))
	return {
		"enemy_count": ids.size(),
		"enemy_ids": ids,
		"guide_text": str(guide.get("text", "")),
		"guide_target": guide.get("target", null),
		"state": game._state().duplicate(true),
		"exits": exits,
		"diagnostics": game.story_director.get_diagnostics().size(),
	}


func _node_count(node: Node) -> int:
	var total := 0
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		total += 1
		for child: Node in cur.get_children():
			stack.append(child)
	return total


func _bad_transforms(root_node: Node) -> Array[String]:
	var bad: Array[String] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D:
			var node3 := cur as Node3D
			var xform := node3.transform
			var ok := _finite(xform.origin) and _finite(xform.basis.x) and _finite(xform.basis.y) and _finite(xform.basis.z)
			if not ok and bad.size() < 8:
				bad.append("%s(%s)" % [str(node3.name), str(xform.origin)])
		for child: Node in cur.get_children():
			stack.append(child)
	return bad


func _finite(v: Vector3) -> bool:
	return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)


func _deep_equal(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for key: Variant in a:
			if not b.has(key) or not _deep_equal(a[key], b[key]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _deep_equal(a[i], b[i]):
				return false
		return true
	if (a is int or a is float) and (b is int or b is float):
		return float(a) == float(b)
	if typeof(a) != typeof(b):
		return false
	return a == b
