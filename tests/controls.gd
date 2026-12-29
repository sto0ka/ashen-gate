extends SceneTree

## Rebinding, swapping, saving, prompt text, pad walking, looking, using and
## navigating the menus with made-up input events.
const Controls = preload("res://scripts/controls.gd")
const Save = preload("res://scripts/save_system.gd")
const Steps = preload("res://scripts/depth/first_steps.gd")
const TestAudio = preload("res://tests/smoke.gd").TestAudio

var game
var failures := 0
var checks := 0
var had_settings := false
var old_settings := ""


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("CONTROLS TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _process_frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: int, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = pressed
	ev.echo = echo
	return ev


func _pad(button: int, pressed: bool = true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	return ev


func _axis(axis: int, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev


func _mouse(button: int, pressed: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	return ev


func _push(ev: InputEvent) -> void:
	Input.parse_input_event(ev)


func _all_unique(bindings: Dictionary) -> bool:
	var seen := {}
	for action: String in bindings:
		var code := int(bindings[action])
		if seen.has(code):
			return false
		seen[code] = true
	return true


func _run() -> void:
	had_settings = FileAccess.file_exists(Save.SETTINGS_PATH)
	if had_settings:
		old_settings = FileAccess.get_file_as_string(Save.SETTINGS_PATH)
	_pure_tests()
	await _game_tests()
	if had_settings:
		var file := FileAccess.open(Save.SETTINGS_PATH, FileAccess.WRITE)
		file.store_string(old_settings)
		file.close()
	elif FileAccess.file_exists(Save.SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.SETTINGS_PATH))
	print("controls: ", checks, " checks, ", failures, " failures")
	if failures == 0:
		print("CONTROLS PASS")
	quit(mini(failures, 1))


func _pure_tests() -> void:
	var plain := Save.normalize_settings({})
	var defaults := Controls.default_bindings()
	for entry: Dictionary in Controls.ACTIONS:
		var id: String = entry["id"]
		check(Controls.binding(plain, id) == int(entry["default"]), "default binding for " + id)
	check(Controls.binding_label(Controls.binding(plain, "use")) == "E", "default Use is E")
	check(Controls.binding_label(Controls.binding(plain, "attack")) == "LMB", "default Attack is LMB")
	check(Controls.binding_label(Controls.binding(plain, "frost")) == "RMB", "default Frost is RMB")
	check(Controls.binding_label(Controls.binding(plain, "parry_mouse")) == "MMB", "default parry mouse is MMB")
	check(is_equal_approx(plain.pad_sens, 1.0), "pad sensitivity default")

	# A key already in use swaps with the old binding.
	var swap := Save.normalize_settings({})
	check(Controls.bind_action(swap, "use", KEY_K), "rebind Use to K")
	check(Controls.binding(swap, "use") == KEY_K, "Use takes K")
	check(Controls.binding(swap, "knock") == KEY_E, "Knock receives Use's old E")
	check(_all_unique(swap.bindings), "swapped bindings stay unique")
	check(Controls.bind_action(swap, "attack", KEY_Q), "rebind Attack to Q")
	check(Controls.binding(swap, "attack") == KEY_Q, "Attack takes Q")
	check(Controls.binding(swap, "repulse") == -MOUSE_BUTTON_LEFT, "Repulse receives old LMB")
	var swapped_back := Save.normalize_settings({"bindings": swap.bindings})
	check(Controls.binding(swapped_back, "attack") == KEY_Q and Controls.binding(swapped_back, "repulse") == -MOUSE_BUTTON_LEFT, "swapped bindings normalize unchanged")

	# Prompt tokens stay exact by default and follow changed keys.
	var samples := [
		"[ E ] READ THE WALL",
		"[ HOLD E ] UNPICK LOCK  [ • • ○ ]",
		"[G] CATCH SPELL",
		"ASHEN KEY TOO HOT TO HANDLE  •  COOL IT WITH FROST [RMB]",
		"WARDING CRYSTAL — SHATTER [1 / 2 / 3 / 4]",
		"[ E ] SPEAK WITH SERAPHINA",
	]
	Controls.last_device = "key"
	for sample: String in samples:
		check(Controls.format_text(sample, plain) == sample, "default prompt unchanged: " + sample)
	check(Controls.format_text("[ HOLD E ] UNPICK", swap) == "[ HOLD K ] UNPICK", "Use prompt follows rebind")
	check(Controls.format_text("[G] CATCH SPELL", swap) == "[G] CATCH SPELL", "untouched Grasp token stays G")
	check(Controls.format_text("[RMB] FROST", swap) == "[RMB] FROST", "unchanged mouse prompt stays")
	var swapped_grasp := Save.normalize_settings({})
	Controls.bind_action(swapped_grasp, "grasp", KEY_R)
	check(Controls.format_text("[G] CATCH SPELL", swapped_grasp) == "[R] CATCH SPELL", "grasp prompt follows rebind")
	Controls.bind_action(swapped_grasp, "frost", -MOUSE_BUTTON_MIDDLE)
	check(Controls.format_text("[RMB] FROST", swapped_grasp) == "[MMB] FROST", "mouse prompt follows rebind")
	var multi := Save.normalize_settings({})
	Controls.bind_action(multi, "weapon_2", KEY_F)
	check(Controls.format_text("SHATTER [1 / 2 / 3 / 4]", multi) == "SHATTER [1 / F / 3 / 4]", "slash list replaces only rebound token")
	check(Controls.format_text("[ E ] ROTATE", Save.normalize_settings({"bindings": {"use": KEY_ESCAPE}})) == "[ E ] ROTATE", "Esc cannot be bound; Use stays E")

	# Old settings files load; broken values fall back to the default.
	Save._write_json(Save.SETTINGS_PATH, {"volume": 0.5, "last_word": KEY_V})
	var legacy := Save.load_settings()
	check(is_equal_approx(legacy.volume, 0.5), "old settings file still loads")
	check(Controls.binding(legacy, "word") == KEY_V, "old last_word becomes the word binding")
	check(Controls.binding(legacy, "use") == KEY_E, "old file gets default controls")
	Save._write_json(Save.SETTINGS_PATH, {
		"bindings": {"use": "banana", "jump": KEY_ESCAPE, "heal": 999999999, "grasp": 12.5, "knock": -4, "frost": -2},
		"pad_sens": "fast",
		"last_word": "x",
	})
	var broken := Save.load_settings()
	check(Controls.binding(broken, "use") == KEY_E and Controls.binding(broken, "jump") == KEY_SPACE, "broken text and Esc fall back")
	check(Controls.binding(broken, "heal") == KEY_F and Controls.binding(broken, "grasp") == KEY_G, "broken numbers fall back")
	check(Controls.binding(broken, "knock") == KEY_K, "wheel binding rejected and falls back")
	check(is_equal_approx(broken.pad_sens, 1.0), "broken stick sensitivity falls back")
	check(Controls.binding(broken, "frost") == -MOUSE_BUTTON_RIGHT, "valid mouse binding in broken file survives")

	# Saving and loading a player's choices.
	Controls.reset_bindings(plain)
	Controls.bind_action(plain, "use", KEY_U)
	Controls.bind_action(plain, "jump", KEY_G)
	plain.pad_sens = 1.75
	Save.save_settings(plain)
	var loaded := Save.load_settings()
	check(Controls.binding(loaded, "use") == KEY_U and Controls.binding(loaded, "jump") == KEY_G, "custom bindings survive save and load")
	check(Controls.binding(loaded, "grasp") == KEY_SPACE, "swap partner survives save and load")
	check(is_equal_approx(loaded.pad_sens, 1.75), "stick sensitivity survives save and load")

	# Tutorial lines stay exact by default and use pad names after a pad input.
	Controls.forget_input()
	Controls.last_device = "key"
	check(Controls.tutorial_text(Steps.WALK, plain, Steps.TEXT) == Steps.TEXT[Steps.WALK], "tutorial walk unchanged by default")
	check(Controls.tutorial_text(Steps.STRIKE, plain, Steps.TEXT) == Steps.TEXT[Steps.STRIKE], "tutorial strike unchanged by default")
	var custom := Save.normalize_settings({})
	Controls.bind_action(custom, "heal", KEY_H)
	check(Controls.tutorial_text(Steps.DRINK, custom, Steps.TEXT) == "H   DRINK FROM THE FLASK", "tutorial follows rebound Heal")
	Controls.last_device = "pad"
	check(Controls.tutorial_text(Steps.STRIKE, plain, Steps.TEXT) == "RT   SWING THE AXE", "tutorial shows pad names")
	Controls.forget_input()


func _closed_menu() -> void:
	if game.pause_menu.visible:
		if game.pause_menu.is_capturing():
			game.pause_menu._cancel_capture()
		game.pause_menu.close_menu()
	paused = false


func _game_tests() -> void:
	Save.save_settings(Save.normalize_settings({}))
	Controls.forget_input()
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	await _frames(3)
	TestAudio.install(game)
	_closed_menu()
	await _frames(2)
	_keyboard_rebind_runtime()
	await _keyboard_move_rebind()
	await _pad_walk_and_look()
	_pad_actions()
	await _menu_tests()
	game.audio_3d.stop_all()
	await _frames(4)
	game.free()
	await process_frame
	await create_timer(.2).timeout


func _keyboard_rebind_runtime() -> void:
	Controls.reset_bindings(game.settings)
	Controls.last_device = "key"
	game.hp = 50
	game.flasks = 2
	game.heal_anim_time = 0.0
	game._input(_key(KEY_H, true))
	check(game.flasks == 2, "unbound H does not heal")
	Controls.bind_action(game.settings, "heal", KEY_H)
	game._input(_key(KEY_F, true))
	check(game.flasks == 2, "old Heal key F no longer heals")
	game._input(_key(KEY_H, true))
	check(game.flasks == 1 and game.hp == 95, "rebound Heal key H heals")

	game.dash_cooldown = 0.0
	game.dash_time = 0.0
	Controls.bind_action(game.settings, "dash", KEY_V)
	game._input(_key(KEY_C, true))
	check(game.dash_time <= 0.0, "old Dash key C no longer dashes")
	game._input(_key(KEY_V, true))
	check(game.dash_time > 0.0, "rebound Dash key V dashes")
	game.dash_time = 0.0
	game.dash_cooldown = 0.0

	# Clicking a key already in use swaps the two actions.
	Controls.bind_action(game.settings, "heal", KEY_K)
	check(Controls.binding(game.settings, "knock") == KEY_H, "rebinding swaps the key in use")

	# Prompt texts on screen follow the binding.
	game._message("[ E ] OPEN THE DOOR", 1.0)
	check(game.labels.message.text == "[ E ] OPEN THE DOOR", "default prompt text on screen")
	Controls.bind_action(game.settings, "use", KEY_U)
	game._message("[ HOLD E ] MYSTERY", 1.0)
	check(game.labels.message.text == "[ HOLD U ] MYSTERY", "rebound Use key reaches the HUD message")
	game._refresh_key_text()
	check(game.labels.help.text.contains("U USE"), "HUD help follows the binding")
	check(Controls.key_label(game.settings, "map") == "TAB", "default Map name stays TAB")
	Controls.reset_bindings(game.settings)
	game._refresh_key_text()
	check(game.labels.help.text == Controls.HUD_HELP_DEFAULT, "HUD help returns to default")
	game._message("[ E ] OPEN THE DOOR", 1.0)
	check(game.labels.message.text == "[ E ] OPEN THE DOOR", "default prompt returns after reset")

	# Word and chapter status names come from the same table.
	game.settings.last_word = KEY_V
	Controls.last_device = "key"
	check(Controls.key_with_pad(game.settings, "word") == "V / RB", "word status uses existing last_word")
	Controls.bind_action(game.settings, "word", KEY_5)
	Controls.last_device = "pad"
	check(Controls.key_with_pad(game.settings, "word") == "RB", "word status shows pad name after pad input")
	Controls.last_device = "key"
	Controls.reset_bindings(game.settings)
	check(game.labels.journal_keys.text == "J CLOSE    •    LEFT / RIGHT TURN PAGE    •    UP / DOWN CHAPTER    •    L DECISIONS", "journal keys unchanged by default")
	Controls.bind_action(game.settings, "journal", KEY_B)
	game._refresh_key_text()
	check(game.labels.journal_keys.text.begins_with("B CLOSE"), "journal keys follow rebind")
	Controls.reset_bindings(game.settings)
	game._refresh_key_text()


func _keyboard_move_rebind() -> void:
	Controls.forget_input()
	Controls.reset_bindings(game.settings)
	_closed_menu()
	game.hp = 100
	game.player.velocity = Vector3.ZERO
	var before: Vector3 = game.player.global_position
	Controls.bind_action(game.settings, "forward", KEY_I)
	_push(_key(KEY_W, true))
	await _frames(10)
	_push(_key(KEY_W, false))
	await _frames(2)
	check(Vector2(game.player.global_position.x - before.x, game.player.global_position.z - before.z).length() < 0.05 and Vector2(game.player.velocity.x, game.player.velocity.z).length() < 0.05, "old Move Forward key W stops moving after rebind")
	before = game.player.global_position
	_push(_key(KEY_I, true))
	await _frames(12)
	_push(_key(KEY_I, false))
	await _frames(2)
	check(Vector2(game.player.global_position.x - before.x, game.player.global_position.z - before.z).length() > 0.05, "rebound Move Forward key I moves the player")
	Controls.reset_bindings(game.settings)


func _pad_walk_and_look() -> void:
	Controls.forget_input()
	Controls.reset_bindings(game.settings)
	_closed_menu()
	game.hp = 100
	game.hp = 100
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = 0.0
	game.pitch = 0.0
	game.head.rotation.x = 0.0
	await _frames(2)
	# Below the 0.15 dead zone: no movement at all.
	game._input(_axis(JOY_AXIS_LEFT_X, 0.10))
	check(Controls.move_input(game.settings) == Vector2.ZERO, "left stick dead zone ignores 0.10")
	var start: Vector3 = game.player.global_position
	await _frames(6)
	check(Vector2(game.player.velocity.x, game.player.velocity.z).length() < 0.05, "no walk below dead zone")
	# A light touch is the careful pace, walked in full.
	game._input(_axis(JOY_AXIS_LEFT_X, 0.40))
	check(Controls.treads_lightly(game.settings) and Controls.move_input(game.settings) == Vector2.RIGHT, "a light touch treads carefully")
	await _frames(24)
	check(absf(Vector2(game.player.velocity.x, game.player.velocity.z).length() - 3.4) < 0.4, "at the careful pace")
	game.player.global_position = start
	# Analogue: half tilt is slower than full speed.
	game._input(_axis(JOY_AXIS_LEFT_X, 0.60))
	check(Controls.last_device == "pad", "stick marks last input as pad")
	var expected := (0.60 - Controls.STICK_DEADZONE) / (1.0 - Controls.STICK_DEADZONE)
	var moved := Controls.move_input(game.settings)
	check(is_equal_approx(moved.x, expected) and is_zero_approx(moved.y), "left stick is analogue with a 0.15 dead zone")
	await _frames(24)
	var speed := Vector2(game.player.velocity.x, game.player.velocity.z).length()
	check(speed > 0.4 and speed < 8.5 * 0.9, "half stick walks slower than full speed (%.2f)" % speed)
	check(game.player.global_position.distance_to(start) > 0.05, "left stick walks the player")
	game._input(_axis(JOY_AXIS_LEFT_X, 0.0))
	await _frames(10)
	# Right stick look with dead zone and sensitivity.
	game.player.rotation.y = 0.0
	game.pitch = 0.0
	game.head.rotation.x = 0.0
	game.settings.pad_sens = 1.0
	game._input(_axis(JOY_AXIS_RIGHT_X, 0.10))
	check(Controls.look_input() == Vector2.ZERO, "right stick dead zone ignores 0.10")
	await _frames(6)
	check(absf(game.player.rotation.y) < 0.0001, "no look below dead zone")
	game._input(_axis(JOY_AXIS_RIGHT_X, 0.8))
	await _frames(12)
	var slow_turn: float = absf(game.player.rotation.y)
	check(slow_turn > 0.02, "right stick turns the view")
	game._input(_axis(JOY_AXIS_RIGHT_X, 0.0))
	await _frames(2)
	game.player.rotation.y = 0.0
	game.settings.pad_sens = 2.0
	game._input(_axis(JOY_AXIS_RIGHT_X, 0.8))
	await _frames(12)
	var fast_turn: float = absf(game.player.rotation.y)
	game._input(_axis(JOY_AXIS_RIGHT_X, 0.0))
	await _frames(2)
	check(fast_turn > slow_turn * 1.5, "stick sensitivity doubles the turn (%.3f vs %.3f)" % [fast_turn, slow_turn])
	game.settings.pad_sens = 1.0
	Controls.forget_input()


func _pad_actions() -> void:
	Controls.forget_input()
	Controls.reset_bindings(game.settings)
	_closed_menu()
	game.hp = 100
	game.flasks = 2
	game.heal_anim_time = 0.0
	game.unpick_held = false
	game._input(_pad(JOY_BUTTON_X, true))
	check(game.unpick_held, "pad X presses Use")
	check(Controls.last_device == "pad", "pad button marks last input as pad")
	game._message("[ E ] HOLD", 1.0)
	check(game.labels.message.text == "[ X ] HOLD", "pad prompts show pad names")
	game._message("[G] CATCH SPELL", 1.0)
	check(game.labels.message.text == "[LB] CATCH SPELL", "pad prompt shows LB for Grasp")
	game._input(_pad(JOY_BUTTON_X, false))
	check(not game.unpick_held, "pad X release ends Use hold")

	game.hp = 50
	game._input(_pad(JOY_BUTTON_DPAD_UP, true))
	check(game.hp == 95 and game.flasks == 1, "pad up drinks a flask")
	game._input(_pad(JOY_BUTTON_DPAD_UP, false))
	game.has_voltaic = true
	game.mode = 0
	_tap_pad(JOY_BUTTON_DPAD_RIGHT)
	check(game.mode == 3, "pad right steps past weapons not found yet: %d" % game.mode)
	_tap_pad(JOY_BUTTON_DPAD_RIGHT)
	check(game.mode == 0, "and round to the axe")
	game.has_voltaic = false
	_tap_pad(JOY_BUTTON_DPAD_DOWN)
	check(game.map_overlay.visible, "pad down opens the map")
	_tap_pad(JOY_BUTTON_B)
	check(not game.map_overlay.visible, "pad B closes it")
	game._input(_pad(JOY_BUTTON_BACK, true))
	_tap_pad(JOY_BUTTON_X)
	check(game.journal_panel.visible, "BACK+X opens the journal")
	game._input(_pad(JOY_BUTTON_BACK, false))
	_tap_pad(JOY_BUTTON_B)
	check(not game.journal_panel.visible, "pad B closes the journal")
	# Any action can sit on a spare mouse button.
	Controls.bind_action(game.settings, "use", -MOUSE_BUTTON_XBUTTON1)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	game._input(_mouse(MOUSE_BUTTON_XBUTTON1, true))
	check(game.unpick_held, "Use works on a mouse button")
	game._input(_mouse(MOUSE_BUTTON_XBUTTON1, false))
	check(not game.unpick_held, "and lets go")
	Controls.reset_bindings(game.settings)
	game.dash_cooldown = 0.0
	game.dash_time = 0.0
	game._input(_pad(JOY_BUTTON_B, true))
	check(game.dash_time > 0.0, "pad B dashes")
	game._input(_pad(JOY_BUTTON_B, false))
	game.dash_time = 0.0
	game.dash_cooldown = 0.0
	# Trigger RT attacks.
	game.cooldown = 0.0
	game.swing_time = 0.0
	game._input(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	check(game.swing_time > 0.0 or game.cooldown > 0.0, "pad RT attacks")
	game._input(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	# Any keyboard press switches prompts back, and follows a rebind.
	Controls.bind_action(game.settings, "use", KEY_U)
	game._input(_key(KEY_U, true))
	check(Controls.last_device == "key", "keyboard input switches prompts back")
	game._message("[ E ] HOLD", 1.0)
	check(game.labels.message.text == "[ U ] HOLD", "keyboard prompt follows rebind again")
	game._input(_key(KEY_U, false))
	Controls.reset_bindings(game.settings)
	Controls.forget_input()


func _tap_pad(button: int) -> void:
	game._input(_pad(button, true))
	game._input(_pad(button, false))


func _find_button(parent: Node, caption: String) -> Button:
	for node: Node in parent.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.text == caption:
			return button
	return null


func _menu_tests() -> void:
	Controls.forget_input()
	Controls.reset_bindings(game.settings)
	_closed_menu()
	game.pause_menu.open_menu(game.settings)
	await process_frame
	var menu = game.pause_menu
	check(menu.visible and paused, "pause menu opens")
	check(not menu.is_controls_page(), "settings page shows first")
	check(menu._controls_rows.size() == 32, "one row for every visible action")
	check(not menu._controls_rows.has("debug_inspect"), "debug keys stay off the page")
	check(menu._controls_rows["use"].text == "E" and menu._controls_rows["attack"].text == "LMB", "rows show default keys")
	check(menu._controls_rows["frost"].text == "RMB" and menu._controls_rows["jump"].text == "SPACE", "rows show mouse and named keys")
	check(Controls.format_text(menu._reference_lines[0].text, game.settings) == menu._reference_lines[0].text, "reference panel is plain by default")

	# What was held when the menu opened and let go inside it is not held afterwards.
	Controls.pad_event(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	Controls.pad_event(_pad(JOY_BUTTON_LEFT_STICK, true))
	check(Controls.pad_held("attack") and Controls.pad_held("sprint"), "both held as the menu opens")
	_push(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_push(_pad(JOY_BUTTON_LEFT_STICK, false))
	await process_frame
	check(not Controls.pad_held("attack") and not Controls.pad_held("sprint"), "let go in the menu is let go")

	# Activate Controls with the pad: D-pad moves focus, A activates.
	menu._resume.grab_focus()
	await process_frame
	var first_focus = root.gui_get_focus_owner()
	_push(_pad(JOY_BUTTON_DPAD_DOWN, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_DPAD_DOWN, false))
	await _process_frames(2)
	var second_focus = root.gui_get_focus_owner()
	check(second_focus != null and second_focus != first_focus, "D-pad moves focus in the menu")
	menu._controls_button.grab_focus()
	await process_frame
	_push(_pad(JOY_BUTTON_A, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_A, false))
	await _process_frames(2)
	check(menu.is_controls_page(), "pad A opens the Controls page")
	check(menu._controls_rows["forward"].has_focus(), "Controls page focuses its first row")

	# Click a row, press a key already in use: the actions swap.
	menu._controls_rows["use"].pressed.emit()
	await process_frame
	check(menu.is_capturing() and menu._controls_rows["use"].text == "PRESS A KEY...", "clicking a row waits for a key")
	_push(_key(KEY_K, true))
	await _process_frames(2)
	_push(_key(KEY_K, false))
	await _process_frames(2)
	check(not menu.is_capturing(), "key press ends capture")
	check(Controls.binding(game.settings, "use") == KEY_K and Controls.binding(game.settings, "knock") == KEY_E, "menu rebind swaps the key in use")
	check(menu._controls_rows["use"].text == "K" and menu._controls_rows["knock"].text == "E", "rows show the swapped keys")
	check(Controls.format_text("[ E ] READ", game.settings) == "[ K ] READ", "prompts follow the menu rebind")
	check(game.settings.bindings.use == KEY_K, "main settings receive the rebind")
	check(Save.load_settings().bindings.get("use") == KEY_K, "rebound key is saved")

	# Esc cancels capture without closing the menu.
	menu._controls_rows["heal"].pressed.emit()
	await process_frame
	_push(_key(KEY_ESCAPE, true))
	await _process_frames(2)
	_push(_key(KEY_ESCAPE, false))
	await _process_frames(2)
	check(not menu.is_capturing() and menu.visible, "Esc cancels capture and keeps the menu")
	check(Controls.binding(game.settings, "heal") == KEY_F and menu._controls_rows["heal"].text == "F", "cancelled capture keeps the old key")

	# Esc leaves the Controls page, then closes the menu.
	_push(_key(KEY_ESCAPE, true))
	await _process_frames(2)
	_push(_key(KEY_ESCAPE, false))
	await _process_frames(2)
	check(not menu.is_controls_page() and menu.visible, "Esc returns to the settings page")
	check(menu._reference.visible, "the reference panel comes back")
	_push(_key(KEY_ESCAPE, true))
	await _process_frames(2)
	_push(_key(KEY_ESCAPE, false))
	await _process_frames(2)
	check(not menu.visible and not paused, "Esc closes the menu from settings")

	# Keyboard alone: arrows, Enter, type a new key, reset.
	menu.open_menu(game.settings)
	await process_frame
	menu._controls_button.grab_focus()
	await process_frame
	_push(_key(KEY_ENTER, true))
	await _process_frames(2)
	_push(_key(KEY_ENTER, false))
	await _process_frames(2)
	check(menu.is_controls_page(), "Enter opens the Controls page with the keyboard")
	var focus_before = root.gui_get_focus_owner()
	_push(_key(KEY_DOWN, true))
	await _process_frames(2)
	_push(_key(KEY_DOWN, false))
	await _process_frames(2)
	check(root.gui_get_focus_owner() != focus_before, "arrow keys move focus between action rows")
	menu._controls_rows["forward"].grab_focus()
	await process_frame
	_push(_key(KEY_ENTER, true))
	await _process_frames(2)
	_push(_key(KEY_ENTER, false))
	await _process_frames(2)
	check(menu.is_capturing(), "Enter starts capture with the keyboard")
	_push(_key(KEY_U, true))
	await _process_frames(2)
	_push(_key(KEY_U, false))
	await _process_frames(2)
	check(Controls.binding(game.settings, "forward") == KEY_U and menu._controls_rows["forward"].text == "U", "keyboard rebind of Move Forward")
	var reset_button := _find_button(menu._controls_page, "Reset to Default")
	check(reset_button != null, "Reset to Default button exists")
	if reset_button != null:
		reset_button.pressed.emit()
		await _process_frames(2)
	check(Controls.binding(game.settings, "forward") == KEY_W and Controls.binding(game.settings, "use") == KEY_E, "Reset to Default restores every key")
	check(menu._controls_rows["forward"].text == "W" and menu._controls_rows["use"].text == "E", "rows return to default text")

	# Pad B goes back from the Controls page, then closes the menu.
	_push(_pad(JOY_BUTTON_B, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_B, false))
	await _process_frames(2)
	check(not menu.is_controls_page() and menu.visible, "pad B returns to the settings page")
	_push(_pad(JOY_BUTTON_B, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_B, false))
	await _process_frames(2)
	check(not menu.visible and not paused, "pad B closes the menu from settings")
	Controls.forget_input()
	Controls.reset_bindings(game.settings)
