extends SceneTree
## Volume, music and fullscreen settings, and quenching the Ashen Key with frost.
const Save = preload("res://scripts/save_system.gd")
const Audio3D = preload("res://scripts/audio_3d.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
const Navigation = preload("res://scripts/navigation.gd")
var game
var failures := 0


func check(ok: bool, what: String):
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _initialize():
	create_timer(150).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	await _frames(3)
	# Saving the shader cache in the background hangs the engine when a new player quits early.
	check(float(ProjectSettings.get_setting("rendering/rendering_device/pipeline_cache/save_chunk_size_mb")) >= 1024.0, "the shader cache is only saved on exit")
	_settings()
	await _menu()
	await _frost_the_key(true)
	await _frost_the_key(false)
	await _reload_with_key()
	game.free()
	# The audio thread needs a moment to let go of the last sounds.
	await create_timer(.3).timeout
	if failures == 0:
		print("SETTINGS AND KEY PASS")
	quit(mini(failures, 1))


func _frames(n: int):
	for i in n:
		await physics_frame


func _settings():
	var plain := Save.normalize_settings({})
	check(plain.volume == 1.0 and plain.music == 1.0 and plain.fullscreen == false, "full volume in a window by default")
	var odd := Save.normalize_settings({"volume": 7, "music": -3, "fullscreen": "yes"})
	check(odd.volume == 1.0 and odd.music == 0.0 and odd.fullscreen == false, "odd values are put right")
	Audio3D.set_volumes(1.0, 1.0)
	check(is_zero_approx(AudioServer.get_bus_volume_db(0)), "full volume changes nothing")
	Audio3D.set_volumes(0.5, 0.0)
	var music := AudioServer.get_bus_index("Music")
	check(music > 0 and AudioServer.get_bus_send(music) == &"Master", "the score has its own bus")
	check(AudioServer.get_bus_volume_db(0) < -10.0 and not AudioServer.is_bus_mute(0) and AudioServer.is_bus_mute(music), "half volume, no music")
	Audio3D.set_volumes(1.0, 1.0)
	check(not AudioServer.is_bus_mute(music), "music comes back")
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	var scaled := Save.normalize_settings({"upscale": true, "volumetric_fog": true, "ssr": true, "ssao": true, "ssil": true})
	game.Visuals.apply_graphics_settings(game.world_env, root, scaled)
	var expected_mode := Viewport.SCALING_3D_MODE_FSR if forward_plus else Viewport.SCALING_3D_MODE_BILINEAR
	check(root.scaling_3d_mode == expected_mode and is_equal_approx(root.scaling_3d_scale, 0.75), "upscale uses FSR on Forward+ and 75% bilinear on compatibility")
	check(game.world_env.volumetric_fog_enabled == forward_plus and game.world_env.ssr_enabled == forward_plus and game.world_env.ssao_enabled == forward_plus and game.world_env.ssil_enabled == forward_plus, "Forward+ environment effects stay gated on compatibility")
	game.Visuals.apply_graphics_settings(game.world_env, root, Save.normalize_settings({"upscale": false}))
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and is_equal_approx(root.scaling_3d_scale, 1.0), "disabling upscale restores native bilinear")
	game.Visuals.apply_graphics_settings(game.world_env, root, game.settings)
	for deck in game.audio_3d._decks:
		check(deck.player.bus == &"Music", "the score plays on the music bus")
		if not Audio3D._can_play_audio():
			check(not deck.player.playing, "headless does not start unused deck playback")


func _menu():
	var menu = game.pause_menu
	menu.open_menu(game.settings)
	await process_frame
	menu._volumes.volume.value = 0.4
	menu._volumes.music.value = 0.0
	check(is_equal_approx(game.settings.volume, 0.4) and menu._volume_values.volume.text == "40%", "the slider sets the volume")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music slider at zero is silent")
	var key := InputEventKey.new()
	key.keycode = KEY_F11
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	check(game.settings.fullscreen, "F11 turns fullscreen on, even while paused")
	var kept := Save.load_settings()
	check(is_equal_approx(kept.volume, 0.4) and kept.music == 0.0 and kept.fullscreen, "settings are remembered")
	menu.close_menu()
	menu._volumes.volume.value = 1.0
	menu._volumes.music.value = 1.0
	menu._fullscreen.button_pressed = false


func _pour():
	game.level_states["ch3_kiln"] = game.ChapterRegistry.default_state("ch3_kiln")
	game.has_ashen_key = false
	game._load_chapter("ch3_kiln", false, false)
	var st: Dictionary = game._state()
	for flag in ["trough_flooded", "aqueduct_powered", "dam_broken"]:
		st[flag] = true
	game.hp = 100
	for enemy in game.enemies.duplicate():
		enemy.free()
	game.enemies.clear()
	game.player.global_position = game.hoist_lever.global_position + Vector3(0, .1, 1.2)
	check(Kiln.pull_hoist_lever(game).is_empty(), "the pour starts")
	for i in 420:
		await physics_frame
		if game.level_root.has_meta("hot_key"):
			break
	check(game.level_root.has_meta("hot_key"), "the hot key is in the trough")


func _frost_the_key(listen: bool):
	await _pour()
	var hot: Node3D = game.level_root.get_meta("hot_key")
	var at := hot.global_position
	check(Navigation.current(game).text.contains("FROST"), "the objective mentions frost")
	var stand := Vector3(at.x, .1, at.z + 2.2)
	for cast in 3:
		game.player.global_position = stand
		game.player.velocity = Vector3.ZERO
		await _frames(2)
		var to: Vector3 = at - game.camera.global_position
		game.player.rotation.y = atan2(-to.x, -to.z)
		game.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		game.head.rotation.x = game.pitch
		await _frames(3)
		game.mana = 100
		game.offhand_cooldown = 0.0
		game._frost_cast()
		await _frames(25)
	check(not game.level_root.has_meta("hot_key"), "three frost bolts cool the key")
	for i in 60:
		await physics_frame
		if game.has_ashen_key:
			break
	check(game.has_ashen_key, "and it can be taken")
	var st: Dictionary = game._state()
	check(not st.gauntlet_triggered and st.meltdown_waits, "the Ladle waits while Seraphina speaks")
	check(Navigation.current(game).text.contains("HEAR HER OUT"), "the objective says so")
	check(game.pickups.filter(func(i): return i.id == "kiln_ashen_key").is_empty(), "one key only")
	if listen:
		for i in 60 * 45:
			game.player.global_position = stand
			await physics_frame
			if st.gauntlet_triggered:
				break
		check("kiln_confession" in game.story_flags, "she finishes first")
	else:
		game.player.global_position = Vector3(0, .1, -17)
		await _frames(20)
	check(st.gauntlet_triggered and not st.meltdown_waits and is_instance_valid(game.boss), "then the Ladle wakes")
	await _frames(30)
	check(game.pickups.filter(func(i): return i.id == "kiln_ashen_key").is_empty(), "the late cooling cue does not drop a second key")


func _reload_with_key():
	await _pour()
	game.level_root.set_meta("key_frosted", true)
	game.has_ashen_key = true
	game._state().taken.append("kiln_ashen_key")
	check(Kiln.hold_meltdown(game), "waiting with the key in hand")
	check(Save.write_save(game, false), "save while waiting")
	game._load_game(false)
	game.hp = 100
	await _frames(20)
	check(game.has_ashen_key and game._state().meltdown_waits and not game._state().gauntlet_triggered, "a save made while waiting loads without a fight on top of the player")
	game.player.global_position = Vector3(0, .1, -17)
	await _frames(20)
	check(game._state().gauntlet_triggered and is_instance_valid(game.boss), "a save made while waiting still wakes the Ladle")
