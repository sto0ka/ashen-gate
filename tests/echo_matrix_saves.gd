extends SceneTree
## Echo saves: with the last-value choice profile, echo claims and every fact
## must survive SaveSystem.serialize_game -> JSON -> _restore_game, a claim
## made after chapter entry must roll back on _restart_chapter, and every
## chapter in ChapterRegistry must load with a finite (or absent) guide target.
const Echoes = preload("res://scripts/echoes/echoes.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const WorldState = preload("res://scripts/depth/world_state.gd")
const NavigationGuide = preload("res://scripts/navigation.gd")
const SaveSystem = preload("res://scripts/save_system.gd")
const ChapterRegistry = preload("res://scripts/chapters/chapter_registry.gd")

const LAST_PICK := 1
const ROUNDTRIP_CHAPTER := "ch17_briars"
const RESTART_CHAPTER := "ch5_orchard"
const ECHO_IDS := ["matrix_roundtrip_a", "matrix_roundtrip_b"]

var game
var failed := 0


func check(ok: bool, what: String):
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _initialize():
	create_timer(150).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _apply_last_profile():
	game._init_level_states()
	game.chapter_entry = {}
	game.story_flags.clear()
	for key: String in Remembrance.FACTS:
		var spec: Array = Remembrance.FACTS[key]
		var values: Array = spec[2]
		game.level_states[spec[0]][spec[1]] = values[values.size() - 1]
	var hollow: Dictionary = game.level_states["ch4_hollow"]
	game.story_flags.append("menders_lockhouse")
	game.story_flags.append("hesk_home")
	WorldState.commit(hollow, {
		"brand_memory": "broke", "brand_trust": -1,
		"bonded_stage": 1, "bonded_method": "frost", "bonded_solved": false,
	})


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

	await _check_roundtrip()
	await _check_restart_rollback()
	await _check_all_chapters()

	if failed == 0:
		print("ECHO MATRIX SAVES PASS: round-trip facts and echo flags, restart rollback, %d chapters loaded" % ChapterRegistry.get_chapter_ids().size())
	game.queue_free()
	await process_frame
	await process_frame
	quit(mini(failed, 1))


func _check_roundtrip():
	_apply_last_profile()
	game._load_chapter(ROUNDTRIP_CHAPTER, true, false)
	await physics_frame
	var facts_before := {}
	for key: String in Remembrance.FACTS:
		facts_before[key] = Remembrance.fact(game, key)
		check(not str(facts_before[key]).is_empty(), "last profile fact %s is set" % key)
	for id: String in ECHO_IDS:
		check(Remembrance.claim(game, id), "claimed echo/" + id)
		check(Remembrance.claimed(game, id), "echo/" + id + " claimed before save")
	var flags_before := _echo_flags()
	check(flags_before.size() >= ECHO_IDS.size(), "echo flags present before save")

	var data: Dictionary = SaveSystem.serialize_game(game)
	check(not data.is_empty(), "serialize_game returned a save")
	check(str(data.get("chapter_id", "")) == ROUNDTRIP_CHAPTER, "serialize_game kept chapter")
	var encoded := JSON.stringify(data)
	var parsed: Variant = JSON.parse_string(encoded)
	check(parsed is Dictionary, "JSON parse returned a dictionary")
	if parsed is Dictionary:
		game._restore_game(parsed, "MATRIX ROUNDTRIP")
		await physics_frame
		check(game.chapter_id == ROUNDTRIP_CHAPTER, "restore loaded the saved chapter")
		var flags_after := _echo_flags()
		for flag: String in flags_before:
			check(flag in game.story_flags, "echo flag %s survived restore" % flag)
			var id := flag.trim_prefix(Remembrance.PREFIX)
			check(Remembrance.claimed(game, id), "echo claim %s survived restore" % id)
		check(flags_after.size() == flags_before.size(), "echo flag count survived restore %d -> %d" % [flags_before.size(), flags_after.size()])
		for key: String in Remembrance.FACTS:
			var value := Remembrance.fact(game, key)
			check(value == facts_before[key], "fact %s survived restore: %s -> %s" % [key, str(facts_before[key]), str(value)])


func _check_restart_rollback():
	_apply_last_profile()
	game._load_chapter(RESTART_CHAPTER, true, false)
	await physics_frame
	check(not game.chapter_entry.is_empty(), "chapter entry captured for restart")
	check(Remembrance.claim(game, "matrix_restart_probe"), "claim made after chapter entry")
	check(Remembrance.claimed(game, "matrix_restart_probe"), "echo claim present before restart")
	check(_echo_flags().size() == 1, "one echo flag before restart")
	game._restart_chapter()
	await physics_frame
	check(game.chapter_id == RESTART_CHAPTER, "restart kept chapter")
	check(not Remembrance.claimed(game, "matrix_restart_probe"), "restart rolled back echo claim")
	check(_echo_flags().is_empty(), "restart removed every echo flag")
	for key: String in Remembrance.FACTS:
		var spec: Array = Remembrance.FACTS[key]
		var values: Array = spec[2]
		check(Remembrance.fact(game, key) == values[values.size() - 1], "restart kept last-profile fact " + key)


func _check_all_chapters():
	_apply_last_profile()
	var ids := ChapterRegistry.get_chapter_ids()
	check(not ids.is_empty(), "chapter registry has chapters")
	for cid: String in ids:
		game._load_chapter(cid, true, false)
		await physics_frame
		check(game.chapter_id == cid, cid + " loaded")
		check(is_instance_valid(game.level_root), cid + " has a level root")
		if is_instance_valid(game.level_root):
			check(game.level_root.get_child_count() > 0, cid + " built level nodes")
		var guide: Variant = NavigationGuide.current(game)
		check(guide is Dictionary, cid + " guide is a dictionary")
		if guide is Dictionary:
			var target: Variant = guide.get("target")
			var ok := target == null
			if target is Vector3:
				var tv: Vector3 = target
				ok = is_finite(tv.x) and is_finite(tv.y) and is_finite(tv.z)
			check(ok, cid + " guide target finite or null: " + str(target))


func _echo_flags() -> Array[String]:
	var out: Array[String] = []
	for flag: String in game.story_flags:
		if flag.begins_with(Remembrance.PREFIX):
			out.append(flag)
	return out
