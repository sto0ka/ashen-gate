extends SceneTree

const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Save = preload("res://scripts/save_system.gd")

var game
var failures := 0


## The fire goes lane by lane, warns first, and burns whoever stands in it.
func _walk_the_fire(st: Dictionary) -> void:
	var root3: Node3D = game.level_root
	var seen := []
	var ashes := int(st.ash_kills)
	var warned := true
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.player.position = Vector3(3.0, 0.05, -12.0)
	for i in int(ceil(Breach.FOUNDRY_PURGE_DURATION * 60.0)) + 2:
		var fire: Dictionary = Breach.foundry_fire(root3)
		if not fire.is_empty() and (seen.is_empty() or seen.back() != [fire.i, fire.z, fire.burning]):
			warned = warned and (not fire.burning or seen.back() == [fire.i, fire.z, false])
			seen.append([fire.i, fire.z, fire.burning])
		Breach._update_foundry_purge(game, st, 1.0 / 60.0)
		if i % 30 == 0:
			await physics_frame
	_check(seen.size() == 2 * Breach.FOUNDRY_WALK.size() and warned, "Every lane glows before it burns, got %s" % [seen])
	_check(game.hp == 100, "Between two lanes nobody is burnt")
	_check(int(st.ash_kills) >= ashes + 2, "Expected the fire to take those who stand in it, got %d" % int(st.ash_kills))
	_check(Breach.foundry_fire(root3).is_empty(), "The fire goes out")
	for beam: Node3D in root3.get_meta("foundry_purge_beams"):
		_check(not beam.visible, "No flame stays behind")
	root3.set_meta("foundry_purge_timer", Breach.FOUNDRY_PURGE_DURATION)
	game.player.position = Vector3(3.0, 0.05, -18.0)
	Breach._update_foundry_purge(game, st, Breach.FOUNDRY_GLOW * .5)
	_check(game.hp == 100, "The glow only warns")
	Breach._update_foundry_purge(game, st, Breach.FOUNDRY_GLOW)
	_check(game.hp == 90, "Standing in the fire costs ten, HP %d" % game.hp)
	root3.set_meta("foundry_purge_timer", 0.0)
	Breach._update_foundry_purge(game, st, 0.0)
	game.hp = 100
	game.player.position = Breach.FOUNDRY_LEVER


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: %s" % msg)
	assert(ok, msg)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _step_frames(count: int) -> void:
	for i in count:
		await physics_frame
		game._update_puzzles(1.0 / 60.0)


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)

	game.call("_load_chapter", "ch10_breach", true, false)
	await physics_frame
	_check(game.chapter_id == "ch10_breach", "Expected ch10_breach to be loaded")
	_check(game.story_director.get_diagnostics().is_empty(), "Expected no StoryDirector diagnostics in ch10_breach")

	var st: Dictionary = game._state()
	_check(game.enemies.size() == 10, "Expected 6 crowd + 3 breakers + 1 boss = 10 enemies")
	_check(is_instance_valid(game.boss), "Expected Gate-Lord boss to be spawned")
	_check(Breach.status(game).contains("CRUSH"), "Expected Breach.status() to include CRUSH count")

	# 0. Grounded levers + authored lighting + zero coplanar floor/wall overlaps
	var space: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	for lever_pos: Vector3 in [Breach.GATE_LEVER, Breach.FOUNDRY_LEVER, Breach.CAPSTONE_LEVER]:
		_check(is_equal_approx(lever_pos.y, 0.0), "Expected lever at %s to be grounded at y=0" % lever_pos)
		var q := PhysicsRayQueryParameters3D.create(lever_pos + Vector3.UP, lever_pos + Vector3.DOWN * 6.0, 1)
		var hit: Dictionary = space.intersect_ray(q)
		_check(not hit.is_empty() and hit.position.y >= -0.05, "Expected solid floor under lever %s" % lever_pos)
	var authored_lights := 0
	for l in game.level_root.find_children("*", "Light3D", true, false):
		if l.get_parent() != null and not str(l.get_parent().name).begins_with("far_"):
			authored_lights += 1
	_check(authored_lights >= 12, "Expected rich lighting across Breach wall, got %d lights" % authored_lights)

	# 0b. Locked levers explain prerequisites instead of silently failing
	game.player.position = Breach.FOUNDRY_LEVER + Vector3(1.2, 0.05, 0.0)
	var locked_foundry: String = Breach.interact(game, true)
	_check(locked_foundry.contains("SABLE GATE"), "Expected locked foundry prompt, got: %s" % locked_foundry)
	_check(not st.foundry_done, "Foundry lever must stay locked before Sable Gate")
	game.player.position = Breach.CAPSTONE_LEVER + Vector3(0.0, 0.05, 1.0)
	var locked_cap: String = Breach.interact(game, true)
	_check(locked_cap.contains("SABLE GATE"), "Expected locked capstone prompt, got: %s" % locked_cap)
	_check(not st.capstone_dropped, "Capstone lever must stay locked before prerequisites")

	# 1. Portcullis drop crushes gate-mouth mob, settles, clears pedestal hint, and opens breach
	game.player.position = Breach.GATE_LEVER
	var gate_prompt: String = Breach.interact(game, true)
	_check(not gate_prompt.is_empty(), "Expected gate lever prompt")
	_check(st.gate_flooded == true, "Expected gate_flooded to be true after pulling gate lever")
	var gate_lever: Node3D = game.level_root.get_meta("gate_lever")
	_check(str(gate_lever.get_meta("interact_hint", "")) == "", "Expected gate lever hint cleared")
	_check(str(gate_lever.get_node("lever_pedestal").get_meta("interact_hint", "")) == "", "Expected gate lever pedestal hint cleared")
	var port: Node3D = game.level_root.get_meta("breach_portcullis")
	_check(is_instance_valid(port), "Expected breach_portcullis node in level_root meta")
	var port_start_y: float = port.position.y
	await _step_frames(60)
	_check(port.position.y < port_start_y and port.position.y <= 1.6, "Expected portcullis position.y to drop toward 1.5")
	_check(port.get_meta("settled", false) == true, "Expected portcullis to mark settled")
	_check(int(st.crush_kills) >= 2, "Expected portcullis to crush enemies at gate mouth, got %d" % int(st.crush_kills))
	_check(port.get_meta("center_breached").visible == true, "Expected sheared central breach visible when settled")

	# 2. Foundry lever visibly purges vent lanes and clears both lever + pedestal hints
	var enemies_before_purge: int = game.enemies.size()
	game.player.position = Breach.FOUNDRY_LEVER
	var foundry_prompt: String = Breach.interact(game, true)
	_check(not foundry_prompt.is_empty(), "Expected foundry lever prompt")
	_check(st.foundry_done == true, "Expected foundry_done to be true after pulling foundry lever")
	_check(float(game.level_root.get_meta("foundry_purge_timer", 0.0)) > 0.0, "Expected active foundry purge timer")
	_check(game.enemies.size() == enemies_before_purge, "The winch itself kills nobody")
	await _walk_the_fire(st)
	var foundry_lever: Node3D = game.level_root.get_meta("foundry_lever")
	_check(is_instance_valid(foundry_lever) and str(foundry_lever.get_meta("interact_hint", "")) == "", "Expected foundry lever hint cleared after use")
	_check(str(foundry_lever.get_node("lever_pedestal").get_meta("interact_hint", "")) == "", "Expected foundry lever pedestal hint cleared")

	# 3. Spike kill
	var spike_victim: CharacterBody3D = game.enemies[0]
	_check(is_instance_valid(spike_victim) and not spike_victim.get_meta("boss", false), "Expected non-boss enemy for spike kill")
	var spike_id: String = str(spike_victim.get_meta("id"))
	spike_victim.position = Vector3(-13.4, 0.5, 20.0)
	await _step_frames(5)
	_check(st.dead.has(spike_id), "Expected spike victim id %s in st.dead" % spike_id)
	_check(int(st.spike_kills) >= 1, "Expected st.spike_kills >= 1")

	# 4. Drop kill
	var drop_victim: CharacterBody3D = game.enemies[0]
	_check(is_instance_valid(drop_victim) and not drop_victim.get_meta("boss", false), "Expected non-boss enemy for drop kill")
	var drop_id: String = str(drop_victim.get_meta("id"))
	drop_victim.position = Vector3(0.0, -12.0, -36.0)
	await _step_frames(5)
	_check(st.dead.has(drop_id), "Expected drop victim id %s in st.dead" % drop_id)
	_check(int(st.drop_kills) >= 1, "Expected st.drop_kills >= 1")

	# 5. Capstone boss kill + checkpoint ending persistence
	var boss: CharacterBody3D = game.boss
	_check(is_instance_valid(boss), "Expected valid boss before capstone drop")
	var boss_id: String = str(boss.get_meta("id"))
	st.gate_flooded = true
	st.foundry_done = true
	boss.position = Vector3(0.0, 0.0, -44.0)
	_check((Breach.guide(game, st).target as Vector3).distance_to(Vector3(0.0, 0.0, -36.0)) < 0.1, "Expected the compass to point at the ring while he is outside it")
	boss.position = Vector3(0.0, 0.0, -36.0)
	_check((Breach.guide(game, st).target as Vector3).is_equal_approx(Breach.CAPSTONE_LEVER), "Expected the compass to point at the lever once he is in the ring")
	game.player.position = Breach.CAPSTONE_LEVER
	var cap_prompt: String = Breach.interact(game, true)
	_check(not cap_prompt.is_empty(), "Expected capstone lever prompt")
	_check(st.capstone_dropped == true, "Expected capstone_dropped to be true")
	await _step_frames(120)
	_check(st.lord_dead == true, "Expected lord_dead to be true after capstone falls")
	_check(st.rampart_done == true, "Expected rampart_done to be true after capstone falls")
	_check(st.dead.has(boss_id), "Expected boss id %s in st.dead" % boss_id)
	_check(game.story_flags.has("breach_held"), "Expected breach_held in live story_flags")
	var saved_cp := Save.read_save(true)
	_check(saved_cp.get("story_flags", []).has("breach_held"), "Expected breach_held saved in completion checkpoint")
	var cap_lever: Node3D = game.level_root.get_meta("capstone_lever")
	_check(str(cap_lever.get_node("lever_pedestal").get_meta("interact_hint", "")) == "", "Expected capstone pedestal hint cleared post-victory")

	# 6. Guide text after completion
	var guide_info: Dictionary = Breach.guide(game, st)
	var guide_text: String = str(guide_info.get("text", ""))
	_check(guide_text.contains("HELD"), "Expected guide text to contain HELD, got: %s" % guide_text)
	_check(Breach.status(game).contains("HELD"), "Expected status text to contain HELD")

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if failures == 0:
		print("BREACH PASS: grounded levers, locked prompts, portcullis crush, foundry purge, spike/drop/capstone kills, checkpoint ending, guide")
	quit(failures)
