extends SceneTree
## Found by bots that played, broke and restarted the game: lost progress at launch,
## damaged saves, a bolt outliving its caster, and fall speed banked while wedged.
const Save = preload("res://scripts/save_system.gd")

var game
var failed := 0


func check(ok: bool, what: String):
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _initialize():
	create_timer(100).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _launch():
	if is_instance_valid(game):
		game.free()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame


func _frames(n: int):
	for i in n:
		await physics_frame


func _key(code: int):
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
		await process_frame


func _run():
	await _launch()
	check(not game.pause_menu.visible and not paused, "a first launch goes straight into the game")
	await _bolt_outlives_caster()
	await _wedged()
	await _pinned()
	await _under_the_rail()
	await _fork_up_close()
	await _killed_guards()
	await _screen_shapes()
	await _old_debris()
	await _patrol_deaths()
	await _hoist_floor()
	await _forge_checkpoint()
	await _flask_bonus()
	await _damaged_saves()
	await _come_back()
	paused = false
	if failed == 0:
		print("RETURNING PLAYER PASS: continue or new game, repaired saves, orphaned bolts, wedged falls")
	game.audio_3d.stop_all()
	game.free()
	await create_timer(.2).timeout
	quit(mini(failed, 1))


func _bolt_outlives_caster():
	for enemy in game.enemies.duplicate():
		enemy.queue_free()
	game.enemies.clear()
	game.hp = 100
	var caster := CharacterBody3D.new()
	game.level_root.add_child(caster)
	game.player.global_position = Vector3(0, .1, 40)
	caster.global_position = Vector3(0, .1, 35)
	game._enemy_cast(caster, false)
	caster.free()
	await _frames(90)
	check(game.enemy_bolts.is_empty(), "the bolt of a dead caster is used up")
	check(game.hp < 100, "the bolt of a dead caster still hurts")
	game.hp = 100


func _wedged():
	# Between the watch stove and the gatehouse corner.
	game.player.global_position = Vector3(7.1, 1.0, 30.9)
	game.player.velocity = Vector3.ZERO
	await _frames(150)
	check(game.player.velocity.y > -3.0, "no fall speed is banked while wedged: %.1f" % game.player.velocity.y)
	var stuck_at: float = game.player.global_position.y
	# Watch every physics step, also those that pass while the key is handled.
	var top := [stuck_at]
	var watch := func(): top[0] = maxf(top[0], game.player.global_position.y)
	physics_frame.connect(watch)
	await _key(KEY_SPACE)
	await _frames(20)
	physics_frame.disconnect(watch)
	check(top[0] > stuck_at + .4, "a jump frees the player: %.2f" % (top[0] - stuck_at))
	await _frames(60)
	game.player.global_position = Vector3(3, .3, 34)
	await _frames(40)
	check(game.hp == 100, "touching the floor after being wedged is not a fatal fall")


func _damaged_saves():
	game._load_chapter("ch9_glass", true, false)
	check(Save.write_save(game, false), "write a sound save")
	var sound: Dictionary = Save._read_json(Save.QUICKSAVE_PATH)
	var load_with := func(changes: Dictionary):
		var data: Dictionary = sound.duplicate(true)
		data.merge(changes, true)
		Save._write_json(Save.QUICKSAVE_PATH, data)
		game._load_game(false)
	load_with.call({"hp": 9999, "mana": -90, "green_mana": 900, "flasks": 5000, "mode": 3, "has_voltaic": false, "pos": [9000, 40, 9000]})
	check(game.hp == game.max_hp and game.mana == 0 and game.green_mana == game.max_mana, "vitals stay in range")
	check(game.flasks == game.MAX_FLASKS and game.mode == 0, "flasks and weapon are ones the player can have")
	check(game.map_bounds.has_point(Vector2(game.player.position.x, game.player.position.z)), "the player starts on the map")
	load_with.call({"mode": 2, "has_thurible": true, "flasks": 6, "pos": [1, .1, 40]})
	check(game.mode == 2 and game.flasks == 6 and game.player.position.x == 1.0, "a sound save is left alone")
	load_with.call({"journal_entries": [{}, {"title": 5, "body": "x"}, {"id": "a", "title": "A", "body": "B"}]})
	check(game.journal_entries.size() == 1, "journal entries that can't be shown are dropped")
	game._refresh_journal()
	var states: Dictionary = sound.level_states.duplicate(true)
	states["ch99_later"] = {}
	load_with.call({"chapter_id": "ch99_later", "level_states": states})
	check(game.chapter_id == "ch9_glass" and is_instance_valid(game.level_root), "a chapter from a newer build is refused")
	Save._write_json(Save.QUICKSAVE_PATH, sound)
	await physics_frame


func _come_back():
	game._load_chapter("ch9_glass", true, false)
	Save.write_save(game, true)
	DirAccess.remove_absolute(Save.QUICKSAVE_PATH)
	await _launch()
	var menu = game.pause_menu
	check(menu.visible and paused and game.chapter_id == "ch1_court", "a later launch asks first")
	check(menu._load_checkpoint.text.contains("The Glass Parish") and menu._load_checkpoint.has_focus(), "it names the chapter to go back to")
	check(menu._resume.text == "New Game" and not menu._restart.visible, "and offers a new game")
	await _key(KEY_ESCAPE)
	check(menu.visible and Save.has_checkpoint(), "Escape does not start a new game by accident")
	menu._load_checkpoint.pressed.emit()
	await physics_frame
	check(game.chapter_id == "ch9_glass" and not menu.visible and not paused, "Continue goes back to the chapter")
	menu.open_menu(game.settings)
	check(menu._resume.text == "Resume Game" and menu._load_checkpoint.text == "Load Last Checkpoint" and menu._restart.visible, "the pause menu is itself again")
	menu.close_menu()
	# The quicksave wins when it is the newer of the two.
	game._load_chapter("ch10_breach", true, false)
	await create_timer(1.1).timeout
	Save.write_save(game, false)
	check(Save.latest_save().chapter_id == "ch10_breach", "continue from the later quicksave")
	await _launch()
	menu = game.pause_menu
	menu._resume.pressed.emit()
	await physics_frame
	check(menu.visible and paused and Save.has_checkpoint(), "New Game asks before starting")
	check(menu._confirm_new.visible and not menu._resume.visible, "and shows a confirmation with a cancel")
	menu._cancel_new.pressed.emit()
	await physics_frame
	check(menu.visible and not menu._confirm_new.visible and menu._resume.visible, "cancel returns to the start menu")
	check(Save.has_checkpoint(), "without hiding the checkpoint")
	menu._resume.pressed.emit()
	await physics_frame
	menu._start_new.pressed.emit()
	await physics_frame
	check(game.chapter_id == "ch1_court" and not paused, "New Game starts over")
	check(Save.read_save(true).chapter_id == "ch9_glass", "starting alone keeps the old checkpoint")
	check(Save.read_save(false).chapter_id == "ch10_breach", "starting alone keeps the newer quicksave")
	await _launch()
	check(game.pause_menu.visible and Save.latest_save().chapter_id == "ch10_breach", "early quit keeps Continue")
	game.pause_menu._load_checkpoint.pressed.emit()
	await physics_frame
	check(game.chapter_id == "ch10_breach", "Continue restores the newer quicksave")
	DirAccess.remove_absolute(Save.QUICKSAVE_PATH)
	DirAccess.rename_absolute(Save.CHECKPOINT_PATH, Save.PREVIOUS_PATH)
	await _launch()
	check(game.pause_menu.visible, "a checkpoint set aside by older builds is offered")
	game.pause_menu._load_checkpoint.pressed.emit()
	await physics_frame
	check(game.chapter_id == "ch9_glass", "Continue recovers the previous checkpoint")


func _pinned():
	# An executioner that leans on the player at the end of the Parish's side rail.
	game._load_chapter("ch9_glass", true, false)
	for enemy in game.enemies.duplicate():
		enemy.queue_free()
	game.enemies.clear()
	await _frames(2)
	game._enemy(Vector3(-20.69, 0, -29.98), true, "leaning", false, "executioner")
	game.enemies.back().set_meta("dormant", true)
	game.player.global_position = Vector3(-21.3522, .00094, -30.60798)
	game.player.rotation = Vector3.ZERO
	game.player.velocity = Vector3.ZERO
	var from: Vector3 = game.player.global_position
	_hold(KEY_S, true)
	await _frames(45)
	_hold(KEY_S, false)
	check(game.player.global_position.distance_to(from) > 1.0, "a player pinned against scenery can back away: %.2f" % game.player.global_position.distance_to(from))


func _under_the_rail():
	# A foe can shove the player under the leaning end of a stair rail.
	for spot in [["ch18_isle", Vector3(37.0, 4.6, -19.75)], ["ch18_isle", Vector3(37.05, 4.6, -19.85)], ["ch6_register", Vector3(72.58, 0, 2.3)]]:
		game._load_chapter(spot[0], true, false)
		await _frames(3)
		for enemy in game.enemies.duplicate():
			enemy.free()
		game.enemies.clear()
		var free_ways := 0
		for turn in 4:
			game.player.global_position = spot[1]
			game.player.velocity = Vector3.ZERO
			game.player.rotation.y = turn * PI * .5
			_hold(KEY_W, true)
			await _frames(30)
			_hold(KEY_W, false)
			if game.player.global_position.distance_to(spot[1]) > 1.0:
				free_ways += 1
		check(free_ways >= 2, "%s: the player can walk out from under the rail (%d of 4 ways)" % [spot[0], free_ways])


func _fork_up_close():
	# The compass leads right up to the pump, which isn't solid.
	for step in [Vector3.ZERO, Vector3(.5, 0, 0), Vector3(0, 0, .9), Vector3(-1.6, 0, 0)]:
		game._load_chapter("ch3_kiln", true, false)
		await _frames(3)
		for enemy in game.enemies.duplicate():
			enemy.free()
		game.enemies.clear()
		var pump: Node3D = game.voltaic_conduits.filter(func(c): return c.get_meta("id") == "conduit_aqueduct")[0]
		game.player.global_position = Vector3(pump.global_position.x, .05, pump.global_position.z) + step
		game.player.velocity = Vector3.ZERO
		await _frames(2)
		var to: Vector3 = pump.global_position - game.camera.global_position
		if step != Vector3.ZERO:
			game.player.rotation.y = atan2(-to.x, -to.z)
		await _frames(2)
		game.has_voltaic = true
		game.mode = 3
		game.mana = 100
		game.cooldown = 0.0
		game._attack()
		check(game._state().get("aqueduct_powered", false), "the fork powers the pump from %.1f m" % step.length())


func _hold(code: int, pressed: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _killed_guards():
	# Finishing a wing after killing its guard must still update the wing.
	var Arsenal = load("res://scripts/chapters/watch_arsenal.gd")
	game._load_chapter("ch15_watch", true, false)
	await _frames(2)
	var rt: Dictionary = game.level_root.get_meta("watch_arsenal") if game.level_root.has_meta("watch_arsenal") else {}
	check(is_instance_valid(rt.get("enforcer")), "the arsenal has its golem")
	rt.enforcer.free()
	game.enemies = game.enemies.filter(func(e): return is_instance_valid(e))
	game._state().arsenal_done = true
	Arsenal._sync(game, game._state(), rt)
	check(not rt.shortcut_gate.visible and rt.shortcut_gate.collision_layer == 0, "the way back opens after the golem is killed")


func _screen_shapes():
	# Ultrawide, 16:10 and 4:3 fill the screen, and the HUD stays with its edges.
	check(root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND, "no black bars on other screen shapes")
	var labels: Dictionary = game.labels
	var hud: Control = labels.hp.get_parent()
	var was := root.size
	for shape: Vector2i in [Vector2i(1280, 720), Vector2i(1720, 720), Vector2i(1152, 720), Vector2i(960, 720)]:
		root.size = shape
		await _frames(3)
		var full := hud.size
		check(is_equal_approx(full.x / full.y, float(shape.x) / shape.y), "the HUD covers %s" % shape)
		check(is_equal_approx(full.y - labels.hp.position.y, 62.0) and labels.hp.position.x == 24.0, "health sits in its bar at %s" % shape)
		check(is_equal_approx(full.x - labels.weapon.get_rect().end.x, 25.0), "the weapon sits right at %s" % shape)
		check((labels.crosshair.position + Vector2(20, 18)).distance_to(full * 0.5) < 1.0, "the crosshair stays central at %s" % shape)
		check((game.map_overlay.get_rect().get_center() - full * 0.5).length() < 3.0, "the map stays central at %s" % shape)
	root.size = was


func _old_debris():
	# Rubble that has already faded must not stop newer rubble from being cleared.
	var director = game.story_director
	for i in director.MAX_DEBRIS:
		var gone := Node3D.new()
		game.level_root.add_child(gone)
		director._track_debris(gone, 60.0)
		gone.free()
	var fresh := Node3D.new()
	game.level_root.add_child(fresh)
	director._track_debris(fresh, 0.05)
	await _frames(20)
	check(not is_instance_valid(fresh), "new rubble still fades after old rubble is gone")
	director._targets["gone"] = director._debris[0]
	check(director._resolve_node("gone") == null, "a story target that was destroyed resolves to nothing")
	director._targets.erase("gone")


func _patrol_deaths():
	# Killing one patrol must not stop the rest from being updated.
	for spec in [["ch4_hollow", load("res://scripts/chapters/hollow_patrols.gd").META_KEY, "units"], ["ch5_orchard", load("res://scripts/chapters/orchard_echo.gd").META_KEY, "hunters"]]:
		game._load_chapter(spec[0], true, false)
		await _frames(5)
		var group: Array = game.level_root.get_meta(spec[1])[spec[2]]
		var count := group.size()
		check(count > 1, "%s has patrols" % spec[0])
		# Killed after the physics step, the body is gone before the next one.
		await process_frame
		game._damage_enemy(group.back(), 99999)
		await _frames(5)
		check(group.size() == count - 1 and group.all(func(unit): return is_instance_valid(unit)), "%s forgets the dead patrol and keeps the rest" % spec[0])


func _hoist_floor():
	# Only enemies on the crucible floor may hold up the pour, and the compass finds them.
	var Kiln = load("res://scripts/chapters/chapter_3_kiln.gd")
	game._load_chapter("ch3_kiln", true, false)
	await _frames(2)
	for enemy in game.enemies.duplicate():
		enemy.free()
	game.enemies.clear()
	game._state().trough_flooded = true
	game._state().dam_broken = true
	for spot in [Vector3(7, 6.5, -7), Vector3(-13, 0, -4)]:
		game._enemy(spot, false, "bystander_%d" % spot.x, false, "acolyte")
	check(Kiln.pour_blocker(game) == null, "nobody above or behind the walls blocks the hoist")
	game._enemy(Vector3(-5, 0, -9), false, "on_floor", false, "shrieker")
	var goal: Dictionary = load("res://scripts/navigation.gd").current(game)
	check(goal.target.distance_to(Vector3(-5, 0, -9)) < 1.0, "the compass finds who is left: %s" % goal)
	check(Kiln.pull_hoist_lever(game).contains("CLEAR THE CRUCIBLE FLOOR"), "and the hoist waits for them")
	game.enemies.back().free()
	game.enemies.pop_back()
	check(Kiln.pull_hoist_lever(game) == "", "then the pour begins")


func _forge_checkpoint():
	# Dying in the Cliff Forge must not cost a louver that was already open.
	var Forge = load("res://scripts/chapters/isle_forge.gd")
	game._load_chapter("ch18_isle", true, false)
	await _frames(2)
	game.hp = 100
	Forge._open_louver(game, game._state(), game.level_root.get_meta(Forge.META_KEY), "s")
	game._load_game(true)
	await _frames(2)
	check(game.chapter_id == "ch18_isle" and game._state().forge_louver_s, "an opened louver stays open after a reload")


func _flask_bonus():
	# Five carried, plus the pump and rail stashes' +1 each, is seven flasks.
	# A save and reload must not clamp the seven back down to six.
	game._load_chapter("ch8_reach", true, false)
	await _frames(2)
	game.flasks = 5
	var Pump = load("res://scripts/chapters/reach_pump.gd")
	Pump._claim_stash(game, game._state(), game.level_root.get_meta(Pump.META_KEY))
	check(game.flasks == 6, "the pump stash hands over a flask on top of five")
	game._load_chapter("ch9_glass", true, false)
	await _frames(2)
	var Rail = load("res://scripts/chapters/glass_rail.gd")
	Rail._claim_stash(game, game._state(), game.level_root.get_meta(Rail.META_KEY))
	check(game.flasks == 7, "the rail stash makes seven flasks")
	Save.write_save(game, false)
	game.flasks = 0
	game._load_game(false)
	check(game.flasks == 7, "seven flasks survive a reload")
