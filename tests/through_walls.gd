extends SceneTree
## Inscriptions and people are only prompted and used when in sight:
## the watch-bell cords and the notice in Chapter I, the two plaques in the
## Chapter II secret room, and Seraphina behind her cell bars.
## Also checks that a reload during the Ashen Key cooling keeps it too hot
## to take until the wait runs out (Chapter III).
const Nav = preload("res://scripts/navigation.gd")
var g
var failures := 0
var checks := 0

func _initialize() -> void:
	create_timer(85.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func prompt_at(p: Vector3) -> String:
	g.player.position = p
	g._update_prompt()
	return g.labels.prompt.text

func mount(cid: String, over: Dictionary = {}) -> void:
	var st: Dictionary = ChapterRegistry.default_state(cid)
	st.merge(over, true)
	g.level_states[cid] = st
	g.hp = g.max_hp
	g._load_chapter(cid, true, false)
	await physics_frame
	await physics_frame

func _run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	await process_frame
	await _chapter_one()
	await _chapter_two()
	await _chapter_three_key()
	g.audio_3d.stop_all()
	g.free()
	await process_frame
	print("through_walls: ", checks, " checks, ", failures, " failures")
	quit(int(failures > 0))

func _chapter_one() -> void:
	await mount("ch1_court")
	g.story_flags.clear()
	g.journal_entries.clear()
	# Tithe Notice: wall behind it (tithe_notice_wall), plaque faces south into the cloister.
	var behind := Vector3(-8.0, 0.05, 16.4)
	var front := Vector3(-8.0, 0.05, 13.4)
	check(not prompt_at(behind).contains("TITHE NOTICE"), "ch1 notice does not prompt from behind its wall")
	check(prompt_at(front).contains("TITHE NOTICE"), "ch1 notice prompts from the front")
	g.player.position = behind
	g._use_target()
	check(not g.story_flags.has("inscription_the_tithe_notice"), "ch1 notice cannot be used from behind its wall")
	prompt_at(front)
	g._use_target()
	check(g.story_flags.has("inscription_the_tithe_notice"), "ch1 notice can be read from the front")
	# Culvert watch-bell cord: behind the culvert grate / west cutoff wall.
	var cord_behind := Vector3(15.2, -0.65, 7.7)
	var cord_front := Vector3(17.9, -0.65, 7.0)
	check(not prompt_at(cord_behind).contains("WATCH-BELL CORD"), "ch1 culvert cord does not prompt from behind the grate")
	check(prompt_at(cord_front).contains("WATCH-BELL CORD"), "ch1 culvert cord prompts from the ossuary side")
	g.player.position = cord_behind
	g._use_target()
	check(not g.labels.message.text.contains("SIGNAL-BELL RINGS"), "ch1 culvert cord cannot be pulled from behind the grate")
	prompt_at(cord_front)
	g._use_target()
	check(g.labels.message.text.contains("SIGNAL-BELL RINGS"), "ch1 culvert cord rings from the ossuary side")
	# Ossuary watch-bell cord: from the ossuary floor and beside the stair rail.
	var ossuary_front := Vector3(17.9, 0.05, -2.6)
	check(prompt_at(ossuary_front).contains("WATCH-BELL CORD"), "ch1 ossuary cord prompts from the floor in front")
	# Seraphina behind the cell bars.
	var bars := Vector3(-3.3, 0.05, 32.4)
	check(prompt_at(bars) == "[ E ] SPEAK WITH ARCHIVIST SERAPHINA", "ch1 Seraphina prompts through the cell bars")
	var seraphina: Dictionary = {}
	for npc: Dictionary in g.npc_nodes:
		if str(npc.get("id", "")) == "seraphina_gatehouse":
			seraphina = npc
	g.player.position = bars
	g._use_target()
	check(not seraphina.is_empty() and bool(seraphina.get("spoken", false)), "ch1 Seraphina can be spoken to through the cell bars")

func _chapter_two() -> void:
	await mount("ch2_tower")
	g.story_flags.clear()
	g.journal_entries.clear()
	# The Moon-Clock, set into the west jamb of the secret room behind the barricade.
	var moon_behind := Vector3(-31.2, 0.05, 4.3)
	var moon_front := Vector3(-32.8, 0.05, 2.0)
	check(not prompt_at(moon_behind).contains("MOON-CLOCK"), "ch2 Moon-Clock does not prompt from inside the secret room")
	check(prompt_at(moon_front) == "[ E ] READ THE MOON-CLOCK", "ch2 Moon-Clock prompts from the gallery")
	g.player.position = moon_behind
	g._use_target()
	check(not g.story_flags.has("inscription_the_moon-clock"), "ch2 Moon-Clock cannot be read from inside the secret room")
	prompt_at(moon_front)
	g._use_target()
	check(g.story_flags.has("inscription_the_moon-clock"), "ch2 Moon-Clock can be read from the gallery")
	# Pell's Signet, behind the secret room's front wall.
	var signet_behind := Vector3(-31.5, 0.05, 6.7)
	var signet_front := Vector3(-32.2, 0.05, 4.2)
	check(not prompt_at(signet_behind).contains("SIGNET"), "ch2 Signet does not prompt from behind its wall")
	check(prompt_at(signet_front) == "[ E ] READ PELL’S SIGNET", "ch2 Signet prompts from inside the secret room")
	g.story_flags.erase("inscription_pell’s_signet")
	g.player.position = signet_behind
	g._use_target()
	check(not g.story_flags.has("inscription_pell’s_signet"), "ch2 Signet cannot be read from behind its wall")

func _chapter_three_key() -> void:
	# A reload ten seconds into the 22-second cooling wait keeps the key too hot.
	g.elapsed = 100.0
	var st: Dictionary = ChapterRegistry.default_state("ch3_kiln")
	st.merge({"trough_flooded": true, "dam_broken": true, "key_forged": true, "key_tempered_at": 90.0}, true)
	g.level_states["ch3_kiln"] = st
	g.hp = g.max_hp
	g.has_ashen_key = false
	g._load_chapter("ch3_kiln", true, false)
	await physics_frame
	await physics_frame
	check(g.level_root.has_meta("hot_key"), "ch3 reload during cooling restores the hot key")
	check(not _has_pickup("kiln_ashen_key"), "ch3 hot key is not yet a cold pickup")
	g._objective()
	check(g.labels.goal.text.contains("COOL THE KEY"), "ch3 objective asks to cool the key after reload")
	# Let the remaining twelve seconds pass; the drive cools it into the pickup.
	g.elapsed = 112.5
	for i in 2:
		for timer: Timer in g.level_root.find_children("*", "Timer", true, false):
			if not timer.one_shot and not timer.is_stopped():
				timer.timeout.emit()
		await physics_frame
	check(not g.level_root.has_meta("hot_key"), "ch3 restored hot key cools when its time is up")
	check(_has_pickup("kiln_ashen_key"), "ch3 cooled key becomes the pickup")
	check(Nav.current(g).text == "TAKE THE ASHEN KEY", "ch3 objective returns to taking the key")
	# A reload well after the wait is already cold.
	g.elapsed = 200.0
	var cold: Dictionary = ChapterRegistry.default_state("ch3_kiln")
	cold.merge({"trough_flooded": true, "dam_broken": true, "key_forged": true, "key_tempered_at": 150.0}, true)
	g.level_states["ch3_kiln"] = cold
	g._load_chapter("ch3_kiln", true, false)
	await physics_frame
	await physics_frame
	check(not g.level_root.has_meta("hot_key"), "ch3 old save stays cold")
	check(_has_pickup("kiln_ashen_key"), "ch3 old save has the cold pickup")

func _has_pickup(item_id: String) -> bool:
	for item: Dictionary in g.pickups:
		if str(item.get("id", "")) == item_id and is_instance_valid(item.get("node")):
			return true
	return false
