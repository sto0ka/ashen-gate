extends SceneTree
## The comfort settings: field of view, text size, run and tread toggles, look inversion, camera shake.
const Save = preload("res://scripts/save_system.gd")
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Eye = preload("res://scripts/chapters/watch_eye.gd")
const Controls = preload("res://scripts/controls.gd")
const Steps = preload("res://scripts/depth/first_steps.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")

var game
var checks := 0
var failures := 0
var had_settings := false
var old_settings := ""


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("COMFORT TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	had_settings = FileAccess.file_exists(Save.SETTINGS_PATH)
	if had_settings:
		old_settings = FileAccess.get_file_as_string(Save.SETTINGS_PATH)
	_save_tests()
	Save.save_settings(Save.normalize_settings({}))
	root.size = Vector2i(1280, 720)
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	await _frames(3)
	TestAudio.install(game)
	game.pause_menu.close_menu()
	await _frames(2)
	game.set_physics_process(false)
	_fov_tests()
	await _text_size_tests()
	_above_the_subtitle()
	_toggle_tests()
	_look_tests()
	_shake_tests()
	await _comfort_menu_tests()
	if had_settings:
		var file := FileAccess.open(Save.SETTINGS_PATH, FileAccess.WRITE)
		file.store_string(old_settings)
		file.close()
	elif FileAccess.file_exists(Save.SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.SETTINGS_PATH))
	game.audio_3d.stop_all()
	game.free()
	await create_timer(.2).timeout
	print("comfort: ", checks, " checks, ", failures, " failures")
	if failures == 0:
		print("COMFORT PASS")
	quit(mini(failures, 1))


func _save_tests() -> void:
	var plain := Save.normalize_settings({})
	check(is_equal_approx(float(plain.fov), 82.0), "field of view defaults to 82")
	check(is_equal_approx(float(Save.normalize_settings({"fov": 200}).fov), 110.0), "fov clamps at 110")
	check(is_equal_approx(float(Save.normalize_settings({"fov": 10}).fov), 70.0), "fov clamps at 70")
	check(is_equal_approx(float(Save.normalize_settings({"fov": "wide"}).fov), 82.0), "broken fov falls back to 82")
	Save.save_settings({"fov": 104})
	check(is_equal_approx(float(Save.load_settings().fov), 104.0), "fov survives save and load")
	check(int(plain.text_size) == 100, "text size defaults to 100%")
	check(int(Save.normalize_settings({"text_size": 125}).text_size) == 125, "text size keeps 125%")
	check(int(Save.normalize_settings({"text_size": 150}).text_size) == 150, "text size keeps 150%")
	check(int(Save.normalize_settings({"text_size": 999}).text_size) == 150, "text size clamps high")
	check(int(Save.normalize_settings({"text_size": 0}).text_size) == 100, "text size clamps low")
	check(int(Save.normalize_settings({"text_size": 137}).text_size) == 125, "text size snaps to a choice")
	check(int(Save.normalize_settings({"text_size": "big"}).text_size) == 100, "broken text size falls back")
	Save.save_settings({"text_size": 150})
	check(int(Save.load_settings().text_size) == 150, "text size survives save and load")
	check(str(plain.run_mode) == "hold" and str(plain.tread_mode) == "hold", "run and tread default to hold")
	check(str(Save.normalize_settings({"run_mode": "toggle"}).run_mode) == "toggle", "run toggle is kept")
	check(str(Save.normalize_settings({"tread_mode": "toggle"}).tread_mode) == "toggle", "tread toggle is kept")
	check(str(Save.normalize_settings({"run_mode": "always", "tread_mode": 7}).run_mode) == "hold", "broken run mode falls back to hold")
	check(str(Save.normalize_settings({"run_mode": "always", "tread_mode": 7}).tread_mode) == "hold", "broken tread mode falls back to hold")
	Save.save_settings({"run_mode": "toggle", "tread_mode": "toggle"})
	var loaded_modes := Save.load_settings()
	check(str(loaded_modes.run_mode) == "toggle" and str(loaded_modes.tread_mode) == "toggle", "run and tread toggles survive save and load")
	check(plain.invert_mouse_y == false and plain.invert_stick_y == false, "look inversion defaults to off")
	check(Save.normalize_settings({"invert_mouse_y": true}).invert_mouse_y == true, "mouse inversion is kept")
	check(Save.normalize_settings({"invert_stick_y": true}).invert_stick_y == true, "stick inversion is kept")
	check(Save.normalize_settings({"invert_mouse_y": "yes", "invert_stick_y": 1}).invert_mouse_y == false, "broken mouse inversion falls back")
	check(Save.normalize_settings({"invert_mouse_y": "yes", "invert_stick_y": 1}).invert_stick_y == false, "broken stick inversion falls back")
	Save.save_settings({"invert_mouse_y": true, "invert_stick_y": true})
	var loaded_invert := Save.load_settings()
	check(loaded_invert.invert_mouse_y == true and loaded_invert.invert_stick_y == true, "look inversion survives save and load")
	check(is_equal_approx(float(plain.camera_shake), 100.0), "camera shake defaults to 100%")
	check(is_equal_approx(float(Save.normalize_settings({"camera_shake": 150}).camera_shake), 100.0), "camera shake clamps at 100")
	check(is_equal_approx(float(Save.normalize_settings({"camera_shake": -20}).camera_shake), 0.0), "camera shake clamps at 0")
	check(is_equal_approx(float(Save.normalize_settings({"camera_shake": "much"}).camera_shake), 100.0), "broken camera shake falls back")
	Save.save_settings({"camera_shake": 40})
	check(is_equal_approx(float(Save.load_settings().camera_shake), 40.0), "camera shake survives save and load")


func _fov_tests() -> void:
	var plain := Save.normalize_settings({})
	game.settings = plain
	game._reset_arrival_motion()
	check(is_equal_approx(game.camera.fov, 82.0), "default fov leaves the view at 82")
	game.settings.fov = 110.0
	game._reset_arrival_motion()
	check(is_equal_approx(game.camera.fov, 110.0), "view starts at the chosen fov")
	game.dash_time = 1.0
	game.player.velocity = Vector3.ZERO
	for i in 180:
		game._update_gait(1.0 / 60.0, false, false)
	var dash_goal := 91.0 * 110.0 / 82.0
	check(absf(game.camera.fov - dash_goal) < 0.15, "dash widens the view by the same ratio (%.2f vs %.2f)" % [game.camera.fov, dash_goal])
	game.dash_time = 0.0
	game.player.velocity = Vector3(0, 0, -11.475)
	for i in 180:
		game._update_gait(1.0 / 60.0, false, true)
	var sprint_goal := 86.0 * 110.0 / 82.0
	check(absf(game.camera.fov - sprint_goal) < 0.15, "sprint widens the view by the same ratio (%.2f vs %.2f)" % [game.camera.fov, sprint_goal])
	game.player.velocity = Vector3.ZERO
	game.settings.fov = 70.0
	game._reset_arrival_motion()
	game.dash_time = 1.0
	for i in 180:
		game._update_gait(1.0 / 60.0, false, false)
	check(absf(game.camera.fov - 91.0 * 70.0 / 82.0) < 0.15, "dash at 70 keeps the same ratio")
	game.dash_time = 0.0
	game.settings.fov = 82.0
	game._reset_arrival_motion()
	game.dash_time = 1.0
	for i in 180:
		game._update_gait(1.0 / 60.0, false, false)
	check(absf(game.camera.fov - 91.0) < 0.15, "default dash is unchanged at 91")
	game.dash_time = 0.0
	check(is_equal_approx(Eye._fov_scale(game), 1.0), "street eye ratio is 1 at default")
	game.settings.fov = 110.0
	check(is_equal_approx(Eye._fov_scale(game), 110.0 / 82.0), "street eye follows the fov ratio")
	game.settings = plain


func _script_files() -> Array[String]:
	var found: Array[String] = []
	var folders := ["res://scripts"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			folders.append(folder + "/" + sub)
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				found.append(folder + "/" + file)
	return found


func _longest_string(pattern: String, min_length: int = 0) -> String:
	var rx := RegEx.create_from_string(pattern)
	var best := ""
	for path in _script_files():
		var text := FileAccess.get_file_as_string(path)
		for hit in rx.search_all(text):
			var found := hit.get_string(1)
			if found.length() >= min_length and found.length() > best.length():
				best = found
	return best


func _longest_subtitle() -> String:
	var said := _longest_string("_say\\(\"[^\"]*\",\\s*[0-9.]+,\\s*\"[^\"]*\",\\s*\"([^\"]*)\"")
	var lined := _longest_string("\"line\"\\s*:\\s*\"([^\"]*)\"")
	return said if said.length() >= lined.length() else lined


func _longest_prompt() -> String:
	return _longest_string("\"([^\"\\n]*\\[ E \\][^\"\\n]*)\"")


func _font_size(label: Label) -> int:
	return label.get_theme_font_size("font_size")


func _text_size_tests() -> void:
	var saved_entries: Array[Dictionary] = game.journal_entries.duplicate(true)
	var plain := Save.normalize_settings({})
	game.settings = plain
	game._apply_text_size()
	check(_font_size(game.labels.prompt) == 20 and _font_size(game.labels.message) == 21, "default prompt and message sizes are unchanged")
	check(_font_size(game.labels.goal) == 16 and _font_size(game.labels.reticle_hint) == 13, "default objective and reticle hint sizes are unchanged")
	check(_font_size(game.labels.journal_heading) == 34 and _font_size(game.labels.journal_title) == 30, "default journal heading and title sizes are unchanged")
	check(_font_size(game.labels.journal_count) == 19 and _font_size(game.labels.journal_keys) == 17, "default journal count and key sizes are unchanged")
	check(_font_size(game.narrative.sub_speaker_lbl) == 14 and _font_size(game.narrative.sub_text_lbl) == 17, "default subtitle sizes are unchanged")
	check(is_equal_approx(game.labels.prompt.offset_left, -350.0) and is_equal_approx(game.labels.prompt.offset_right, 350.0), "default prompt box is unchanged")
	check(is_equal_approx(game.labels.goal.offset_left, -520.0) and is_equal_approx(game.labels.goal.offset_right, -20.0), "default objective box is unchanged")

	game.settings.text_size = 150
	game._apply_text_size()
	check(_font_size(game.labels.reticle_hint) == 20 and _font_size(game.labels.journal_heading) == 51, "150% grows reticle hint and journal heading")
	check(_font_size(game.labels.journal_count) == 29 and _font_size(game.labels.journal_keys) == 26, "150% grows journal count and keys")
	game._message("SHORT", 1.0)
	check(_font_size(game.labels.message) == 32, "150% grows a short message")
	game.labels.goal.text = "OBJECTIVE: MEET SERAPHINA"
	game._fit_goal(game.labels.goal.text)
	check(_font_size(game.labels.goal) == 24, "150% grows a short objective")
	game.labels.prompt.text = "[ E ] USE"
	game._fit_prompt(game.labels.prompt.text)
	check(_font_size(game.labels.prompt) == 30, "150% grows a short prompt")
	var screen := Rect2(0, 0, 1280, 720)
	var crosshair: Rect2 = game.labels.crosshair.get_global_rect()
	check(screen.encloses(game.labels.prompt.get_global_rect()), "a short prompt stays on screen")

	game.narrative.set_gameplay_hud_visible(true)
	game.narrative.clear_chapter()
	game.narrative.say("TEST", "Short line.", 2.0)
	check(_font_size(game.narrative.sub_speaker_lbl) == 21 and _font_size(game.narrative.sub_text_lbl) == 26, "150% grows subtitle speaker and line")
	await process_frame
	check(screen.encloses(game.narrative.sub_panel.get_global_rect()) and game.narrative.sub_panel.get_global_rect().position.y > crosshair.position.y, "a short subtitle stays on screen below the reticle")

	var subtitle := _longest_subtitle()
	check(subtitle.length() >= 210, "found the longest subtitle (%d letters)" % subtitle.length())
	game.narrative.clear_chapter()
	game.narrative.chapter_timer = 0.0
	game.narrative.say("TEST", subtitle, 4.0)
	await process_frame
	var panel: Rect2 = game.narrative.sub_panel.get_global_rect()
	var sub_text: Label = game.narrative.sub_text_lbl
	var sub_lines := sub_text.get_line_count()
	var sub_need := sub_lines * sub_text.get_line_height() + maxi(0, sub_lines - 1) * sub_text.get_theme_constant("line_spacing")
	check(panel.position.x >= 0.0 and panel.end.x <= 1280.0, "the longest subtitle stays on screen sideways")
	check(panel.position.y >= 0.0 and panel.end.y <= 720.0, "the longest subtitle stays on screen downwards")
	check(panel.position.y > crosshair.position.y, "the longest subtitle does not cover the reticle")
	check(sub_need <= sub_text.size.y + 0.5, "the longest subtitle is not cut off (%d lines need %d px, have %d)" % [sub_lines, sub_need, sub_text.size.y])
	check(_font_size(sub_text) > 17 or sub_lines <= 4, "the longest subtitle keeps a readable fitted size")
	check(not game.narrative.sub_text_lbl.text.is_empty(), "subtitle text is shown")

	var prompt := _longest_prompt()
	check(prompt.length() >= 88, "found the longest prompt (%d letters)" % prompt.length())
	game.labels.prompt.text = prompt
	game._fit_prompt(prompt)
	await process_frame
	var prompt_rect: Rect2 = game.labels.prompt.get_global_rect()
	var prompt_font: Font = game.labels.prompt.get_theme_font("font")
	var prompt_size := _font_size(game.labels.prompt)
	var prompt_width := prompt_font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, prompt_size).x
	check(prompt_size > 20 and prompt_size <= 30, "the longest prompt grows but is fitted (%d px)" % prompt_size)
	check(prompt_width <= 1200.0, "the longest prompt fits the screen width (%.0f px)" % prompt_width)
	check(prompt_rect.position.x + (prompt_rect.size.x - prompt_width) * 0.5 >= 0.0 and prompt_rect.position.x + (prompt_rect.size.x + prompt_width) * 0.5 <= 1280.0, "the longest prompt stays inside 1280")
	check(prompt_rect.position.y > crosshair.position.y, "the prompt does not cover the reticle")

	game._message("THE TITHE ROLL\n" + Kiln.TITHE_ROLL_TEXT)
	await process_frame
	var msg: Label = game.labels.message
	var msg_lines := msg.get_line_count()
	var msg_need := msg_lines * msg.get_line_height() + maxi(0, msg_lines - 1) * msg.get_theme_constant("line_spacing")
	check(msg.position.y + msg_need < crosshair.position.y, "the longest message stays above the reticle")
	check(msg.get_global_rect().end.x <= 1280.0 and msg.position.x >= 0.0, "the longest message stays on screen")

	game.journal_entries.assign([
		{"id": "long", "title": "LONG", "body": "The bench, the dock and the neighbours. ".repeat(26)},
		{"id": "short", "title": "SHORT", "body": "Home."},
	])
	game.journal_panel.visible = true
	game.journal_ledger = false
	for i in 2:
		game.journal_index = i
		game._refresh_journal()
		await process_frame
		var page: Label = game.labels.journal_body
		var page_lines := page.get_line_count()
		var page_need := page_lines * page.get_line_height() + maxi(0, page_lines - 1) * page.get_theme_constant("line_spacing")
		check(page.position.y + page_need <= game.labels.journal_count.position.y, "journal page %d stays above its page number" % i)
		check(game.labels.journal_title.get_theme_font_size("font_size") > 30 and game.labels.journal_title.position.y + game.labels.journal_title.get_line_height() <= game.labels.journal_body.position.y + 2.0, "journal title grows and clears the page")
		check(game.labels.journal_title.get_global_rect().position.x >= 0.0 and game.labels.journal_title.position.x + game.labels.journal_title.get_theme_font("font").get_string_size(game.labels.journal_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, game.labels.journal_title.get_theme_font_size("font_size")).x <= 1280.0, "journal title stays on screen")
	check(_font_size(game.labels.journal_body) > 24, "a short page grows at 150%")
	check(_font_size(game.labels.journal_body) >= 16, "the longest page fits at or above the minimum size")
	game.journal_panel.visible = false

	var rt: Dictionary = game.level_root.get_meta(Steps.META) if game.level_root.has_meta(Steps.META) else {}
	check(not rt.is_empty(), "the chapter tutorial label exists")
	if not rt.is_empty():
		# With a subtitle up there is room for the prompt or for this line, not both.
		game.labels.prompt.text = ""
		Steps.step(game, game.level_root, game._state(), 1.0 / 60.0)
		var hint: Label = rt.label
		check(hint.visible and _font_size(hint) == 33, "the tutorial line grows at 150%")
		var hint_font: Font = hint.get_theme_font("font")
		check(hint_font.get_string_size(hint.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(hint)).x <= 1200.0, "the tutorial line fits the screen")

	game.settings.text_size = 100
	game._apply_text_size()
	game.journal_panel.visible = true
	game.journal_index = 1
	game._refresh_journal()
	check(_font_size(game.labels.journal_body) == 24, "a short page returns to 24 at 100%")
	game.journal_panel.visible = false
	if not rt.is_empty():
		Steps.step(game, game.level_root, game._state(), 1.0 / 60.0)
		check(_font_size(rt.label) == 22, "the tutorial line returns to 22 at 100%")
	game.labels.message.text = ""
	game.message_time = 0.0
	game.narrative.clear_chapter()
	game.journal_entries.assign(saved_entries)
	if game.journal_panel.visible:
		game._refresh_journal()
	game._apply_text_size()


## A long subtitle at the largest size leaves the prompt and the first hints readable.
func _above_the_subtitle() -> void:
	var before: int = game.settings.text_size
	for size: int in [100, 150]:
		game.settings.text_size = size
		game._apply_text_size()
		game.narrative.say("ARCHIVIST SERAPHINA", "I kept the list. I wrote all those people down and I never asked one of them. I've ruled a line, and I'd like to put you on it, Caelen, if you'll let me. May I ask you that much tonight?", 20.0, Color.WHITE)
		game.narrative.tick(.1)
		var top: float = game.narrative.subtitle_top()
		check(top < 720.0 and top >= 430.0, "subtitle on screen at %d%%: %.0f" % [size, top])
		game.labels.prompt.text = "[ E ] USE"
		game._lift_prompt()
		var label: Label = game.labels.prompt
		check(label.global_position.y + label.get_line_height() <= top, "prompt stands above it at %d%%" % size)
		check(label.global_position.y > 376.0, "and below the crosshair at %d%%" % size)
		game.narrative.clear_chapter()
		game._lift_prompt()
		check(is_equal_approx(label.offset_top, game._prompt_top), "and comes back down at %d%%" % size)
	game.labels.prompt.text = ""
	game.settings.text_size = before
	game._apply_text_size()


func _reset_controls() -> void:
	Controls.forget_input()


func _pad_button(button: int, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	Controls.pad_event(ev)


func _toggle_tests() -> void:
	var plain := Save.normalize_settings({})
	game.settings = plain
	_reset_controls()
	game._reset_arrival_motion()
	game._press_action(&"sprint")
	check(not game.run_toggled, "pressing Run does nothing in hold mode")
	_pad_button(JOY_BUTTON_LEFT_STICK, true)
	var held: Dictionary = game._gait_modes(Vector2(0, -1))
	check(held.sprinting and not held.careful, "hold Run sprints as before")
	_pad_button(JOY_BUTTON_LEFT_STICK, false)
	_reset_controls()
	var still: Dictionary = game._gait_modes(Vector2.ZERO)
	check(not still.sprinting and not still.careful, "standing still in hold mode does nothing")

	game.settings.run_mode = "toggle"
	game._reset_arrival_motion()
	game._press_action(&"sprint")
	check(game.run_toggled, "toggle Run turns on when pressed")
	still = game._gait_modes(Vector2.ZERO)
	check(game.run_toggled and not still.sprinting, "toggle Run waits while standing")
	var walking: Dictionary = game._gait_modes(Vector2(0, -1))
	check(walking.sprinting and not walking.careful, "toggle Run sprints while moving")
	game._press_action(&"sprint")
	check(not game.run_toggled, "pressing Run again ends toggle Run")
	walking = game._gait_modes(Vector2(0, -1))
	check(not walking.sprinting, "ended toggle Run is back to a walk")
	game._press_action(&"sprint")
	game._gait_modes(Vector2(0, -1))
	game._gait_modes(Vector2.ZERO)
	check(not game.run_toggled, "toggle Run ends when the player stops")
	game._press_action(&"sprint")
	_reset_controls()
	Controls._pad_axes[JOY_AXIS_LEFT_Y] = 0.30
	var careful_touch: Dictionary = game._gait_modes(Vector2(0, -1))
	check(not game.run_toggled and careful_touch.careful and not careful_touch.sprinting, "toggle Run ends when treading carefully")
	_reset_controls()

	game.settings = Save.normalize_settings({"tread_mode": "toggle"})
	game._reset_arrival_motion()
	game._press_action(&"careful")
	check(game.tread_toggled, "toggle Tread turns on when pressed")
	still = game._gait_modes(Vector2.ZERO)
	check(game.tread_toggled, "toggle Tread waits while standing")
	walking = game._gait_modes(Vector2(0, -1))
	check(walking.careful and not walking.sprinting, "toggle Tread walks carefully")
	game._press_action(&"careful")
	check(not game.tread_toggled, "pressing Tread again ends toggle Tread")
	game._press_action(&"careful")
	game._gait_modes(Vector2(0, -1))
	game._gait_modes(Vector2.ZERO)
	check(not game.tread_toggled, "toggle Tread ends when the player stops")
	game._press_action(&"careful")
	game._gait_modes(Vector2(0, -1))
	_reset_controls()
	_pad_button(JOY_BUTTON_LEFT_STICK, true)
	walking = game._gait_modes(Vector2(0, -1))
	check(not game.tread_toggled and not walking.careful and walking.sprinting, "toggle Tread ends when the player runs (toggled=%s careful=%s sprinting=%s)" % [game.tread_toggled, walking.careful, walking.sprinting])
	_pad_button(JOY_BUTTON_LEFT_STICK, false)
	_reset_controls()

	game.settings = Save.normalize_settings({"run_mode": "toggle", "tread_mode": "toggle"})
	game._reset_arrival_motion()
	game._press_action(&"careful")
	game._press_action(&"sprint")
	check(game.run_toggled and not game.tread_toggled, "starting one toggle ends the other")
	game._reset_arrival_motion()
	check(not game.run_toggled and not game.tread_toggled and not game._run_engaged and not game._tread_engaged, "arrival resets both toggles")
	game.settings = plain
	game._reset_arrival_motion()


func _look_tests() -> void:
	game.settings = Save.normalize_settings({})
	game.hp = 100
	game.pause_menu.close_menu()
	game.map_overlay.visible = false
	game.journal_panel.visible = false
	game.head.rotation.x = 0.0
	game._apply_mouse_look(Vector2(0.0, 10.0), 1.0, false)
	check(game.pitch < 0.0, "mouse down looks down by default")
	game.pitch = 0.0
	game.head.rotation.x = 0.0
	game._apply_mouse_look(Vector2(10.0, 0.0), 1.0, false)
	var yaw_default: float = game.player.rotation.y
	check(absf(yaw_default) > 0.001, "mouse sideways turns the view")
	game.player.rotation.y = 0.0
	game.pitch = 0.0
	game.settings.invert_mouse_y = true
	game._apply_mouse_look(Vector2(0.0, 10.0), 1.0, false)
	check(game.pitch > 0.0, "inverted mouse up looks up")
	game.pitch = 0.0
	game.player.rotation.y = 0.0
	game._apply_mouse_look(Vector2(10.0, 0.0), 1.0, false)
	check(is_equal_approx(game.player.rotation.y, yaw_default), "mouse inversion leaves sideways turning alone")
	game.pitch = 0.0
	game._apply_mouse_look(Vector2(0.0, 10.0), 1.0, true)
	check(game.pitch < 0.0, "mouse inversion does not change the stick")
	game.pitch = 0.0
	game.settings.invert_mouse_y = false
	game.settings.invert_stick_y = true
	game._apply_mouse_look(Vector2(0.0, 10.0), 1.0, true)
	check(game.pitch > 0.0, "inverted stick up looks up")
	game.pitch = 0.0
	game._apply_mouse_look(Vector2(0.0, 10.0), 1.0, false)
	check(game.pitch < 0.0, "stick inversion does not change the mouse")
	game.pitch = 0.0
	_reset_controls()
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_RIGHT_Y
	motion.axis_value = 0.9
	Controls.note_event(motion)
	game._apply_pad_look(0.1)
	check(game.pitch > 0.0, "inverted right stick looks up through the pad path")
	game.pitch = 0.0
	game.settings.invert_stick_y = false
	game._apply_pad_look(0.1)
	check(game.pitch < 0.0, "default right stick looks down through the pad path")
	_reset_controls()
	game.pitch = 0.0
	game.head.rotation.x = 0.0
	game.player.rotation.y = 0.0
	game.settings = Save.normalize_settings({})


func _shake_tests() -> void:
	game.settings = Save.normalize_settings({})
	check(is_equal_approx(game._shake_scale(), 1.0), "camera shake scale is 1 at 100%")
	game.settings.camera_shake = 50.0
	check(is_equal_approx(game._shake_scale(), 0.5), "camera shake scale is 0.5 at 50%")
	game.settings.camera_shake = 0.0
	check(is_zero_approx(game._shake_scale()), "camera shake scale is 0 at 0%")

	game.settings.camera_shake = 100.0
	game.camera_shake = 0.4
	game.story_shake = 0.2
	game.rng.seed = 4242
	game._apply_camera_shake()
	var full: Vector3 = game.camera.position
	check(full.length() > 0.01, "camera_shake and story_shake move the camera")
	game.settings.camera_shake = 50.0
	game.rng.seed = 4242
	game._apply_camera_shake()
	var half: Vector3 = game.camera.position
	check((half - full * 0.5).length() < 0.0001, "50% halves the camera shake")
	game.settings.camera_shake = 0.0
	game.rng.seed = 4242
	game._apply_camera_shake()
	check(game.camera.position == Vector3.ZERO, "0% removes the camera shake")

	game.settings.camera_shake = 100.0
	game.camera_shake = 0.3
	game.story_shake = 0.0
	game.rng.seed = 4242
	game._apply_camera_shake()
	check(game.camera.position.length() > 0.01, "camera_shake alone moves the camera")
	game.camera_shake = 0.0
	game.story_shake = 0.0
	game.add_story_shake(0.1)
	check(game.story_shake > 0.0, "a story shake source lands on story_shake")
	game.rng.seed = 4242
	game._apply_camera_shake()
	check(game.camera.position.length() > 0.01, "story_shake alone moves the camera")

	# Defaults leave every source exactly as before; reduced_motion is not applied twice here.
	game.settings = Save.normalize_settings({"reduced_motion": true, "reduced_effects": true})
	game.camera_shake = 0.4
	game.story_shake = 0.2
	game.rng.seed = 4242
	game._apply_camera_shake()
	check((game.camera.position - full).length() < 0.0001, "reduced_motion does not change the central shake at 100%")
	game.camera_shake = 0.0
	game.story_shake = 0.0
	game.camera.position = Vector3.ZERO
	game.settings = Save.normalize_settings({})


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


func _push(ev: InputEvent) -> void:
	Input.parse_input_event(ev)


func _comfort_menu_tests() -> void:
	game.settings = Save.normalize_settings({})
	game._apply_text_size()
	var menu = game.pause_menu
	if menu.visible:
		menu.close_menu()
	menu.open_menu(game.settings)
	await _process_frames(2)
	check(menu.visible and paused, "pause menu opens for the comfort checks")
	check(menu._comfort_button != null and menu._comfort_button.text == "Comfort", "Comfort button exists")
	check(menu._comfort_button.get_parent() == menu._controls_button.get_parent(), "Comfort button shares the Controls column")
	check(menu._comfort_button.get_index() == menu._controls_button.get_index() + 1, "Comfort button sits directly under Controls")
	check(not menu.is_controls_page() and not menu.is_comfort_page(), "neither subpage shows at first")
	check(menu._comfort_page.get_child(0) is Label and (menu._comfort_page.get_child(0) as Label).text == "Comfort", "Comfort page title matches the other page titles")
	var rm: CheckBox = menu._graphics["reduced_motion"]
	var re: CheckBox = menu._graphics["reduced_effects"]
	check(menu._comfort_page.is_ancestor_of(rm), "Less seal shake is on the Comfort page")
	check(menu._comfort_page.is_ancestor_of(re), "Dim seal flash is on the Comfort page")
	check(not menu._options.is_ancestor_of(rm) and not menu._options.is_ancestor_of(re), "the two checkboxes left the Settings page")
	var card: PanelContainer = menu._options.get_parent().get_parent().get_parent()
	check(card.get_combined_minimum_size().y <= 684.0, "Settings page still fits 1280x720 (%.0f px)" % card.get_combined_minimum_size().y)
	check(menu._fov_slider.min_value == 70.0 and menu._fov_slider.max_value == 110.0, "Field of View slider spans 70 to 110")
	check(menu._shake_slider.min_value == 0.0 and menu._shake_slider.max_value == 100.0, "Camera Shake slider spans 0 to 100")

	# Mouse: click the button, though emitting pressed is what a click does.
	menu._comfort_button.pressed.emit()
	await _process_frames(2)
	check(menu.is_comfort_page() and menu.visible, "mouse opens the Comfort page")
	check(not menu._options.visible and not menu._reference.visible, "Settings rows and reference panel hide on Comfort")
	check(card.get_combined_minimum_size().y <= 684.0, "Comfort page fits 1280x720 (%.0f px)" % card.get_combined_minimum_size().y)
	check(menu._fov_slider.has_focus(), "Comfort page focuses Field of View")
	menu._fov_slider.value = 95.0
	check(is_equal_approx(float(game.settings.fov), 95.0) and menu._fov_value.text == "95°", "Field of View slider changes the setting")
	check(is_equal_approx(game.camera.fov, 95.0), "camera FOV follows the slider")
	check(is_equal_approx(float(Save.load_settings().fov), 95.0), "Field of View slider is saved")
	menu._shake_slider.value = 50.0
	check(is_equal_approx(float(game.settings.camera_shake), 50.0) and menu._shake_value.text == "50%", "Camera Shake slider changes the setting")
	check(is_equal_approx(game._shake_scale(), 0.5), "Camera Shake slider reaches the shake scale")
	check(is_equal_approx(float(Save.load_settings().camera_shake), 50.0), "Camera Shake slider is saved")
	menu._text_size_opt.item_selected.emit(2)
	check(int(game.settings.text_size) == 150 and int(Save.load_settings().text_size) == 150, "Text Size option sets 150% and saves")
	check(_font_size(game.labels.reticle_hint) == 20, "Text Size option reaches the HUD")
	menu._run_mode_opt.item_selected.emit(1)
	check(str(game.settings.run_mode) == "toggle" and str(Save.load_settings().run_mode) == "toggle", "Run option sets Toggle and saves")
	menu._tread_mode_opt.item_selected.emit(1)
	check(str(game.settings.tread_mode) == "toggle" and str(Save.load_settings().tread_mode) == "toggle", "Tread option sets Toggle and saves")
	menu._comfort_checks["invert_mouse_y"].button_pressed = true
	check(game.settings.invert_mouse_y and Save.load_settings().invert_mouse_y, "mouse inversion checkbox sets and saves")
	check(not game.settings.invert_stick_y, "mouse inversion leaves stick inversion off")
	menu._comfort_checks["invert_stick_y"].button_pressed = true
	check(game.settings.invert_stick_y and Save.load_settings().invert_stick_y, "stick inversion checkbox sets and saves")
	rm.button_pressed = true
	check(game.settings.reduced_motion and Save.load_settings().reduced_motion, "Less seal shake works from Comfort and saves")
	check(str(game.settings.graphics_preset) == "High", "Less seal shake does not change the graphics preset")
	re.button_pressed = true
	check(game.settings.reduced_effects and Save.load_settings().reduced_effects, "Dim seal flash works from Comfort and saves")

	# Keyboard: Esc goes back to Settings and restores focus.
	_push(_key(KEY_ESCAPE, true))
	await _process_frames(2)
	_push(_key(KEY_ESCAPE, false))
	await _process_frames(2)
	check(not menu.is_comfort_page() and menu.visible and menu._options.visible and menu._reference.visible, "Esc returns from Comfort to Settings")
	check(menu._comfort_button.has_focus(), "focus returns to the Comfort button")
	_push(_key(KEY_ENTER, true))
	await _process_frames(2)
	_push(_key(KEY_ENTER, false))
	await _process_frames(2)
	check(menu.is_comfort_page(), "Enter opens the Comfort page with the keyboard")
	var fov_before := float(game.settings.fov)
	_push(_key(KEY_RIGHT, true))
	await _process_frames(2)
	_push(_key(KEY_RIGHT, false))
	await _process_frames(2)
	check(float(game.settings.fov) > fov_before, "arrow keys move the Field of View slider")
	var focus_before = root.gui_get_focus_owner()
	_push(_key(KEY_DOWN, true))
	await _process_frames(2)
	_push(_key(KEY_DOWN, false))
	await _process_frames(2)
	check(root.gui_get_focus_owner() != focus_before and root.gui_get_focus_owner() != null, "arrow keys move focus between Comfort rows")
	menu._comfort_checks["invert_mouse_y"].grab_focus()
	await _process_frames(2)
	var invert_before: bool = game.settings.invert_mouse_y
	_push(_key(KEY_ENTER, true))
	await _process_frames(2)
	_push(_key(KEY_ENTER, false))
	await _process_frames(2)
	check(bool(game.settings.invert_mouse_y) != invert_before, "keyboard toggles a Comfort checkbox")
	var back := _find_button_in(menu._comfort_page, "Back")
	check(back != null, "Comfort page has a Back button")
	if back != null:
		back.pressed.emit()
		await _process_frames(2)
		check(not menu.is_comfort_page() and menu._options.visible, "Back button returns to Settings")

	# Pad: B back, A open, D-pad moves focus and changes the slider, B back again.
	menu._comfort_button.grab_focus()
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_A, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_A, false))
	await _process_frames(2)
	check(menu.is_comfort_page() and menu._fov_slider.has_focus(), "pad A opens the Comfort page")
	fov_before = float(game.settings.fov)
	_push(_pad(JOY_BUTTON_DPAD_RIGHT, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_DPAD_RIGHT, false))
	await _process_frames(2)
	check(float(game.settings.fov) > fov_before, "pad changes the focused slider")
	var pad_focus_before = root.gui_get_focus_owner()
	_push(_pad(JOY_BUTTON_DPAD_DOWN, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_DPAD_DOWN, false))
	await _process_frames(2)
	check(root.gui_get_focus_owner() != pad_focus_before and root.gui_get_focus_owner() != null, "pad moves focus between Comfort rows")
	var run_opt: OptionButton = menu._run_mode_opt
	var run_index_before := run_opt.selected
	run_opt.grab_focus()
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_A, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_A, false))
	await _process_frames(2)
	check(run_opt.get_popup().visible, "pad A opens the Run choices")
	_push(_pad(JOY_BUTTON_DPAD_UP, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_DPAD_UP, false))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_A, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_A, false))
	await _process_frames(2)
	check(not run_opt.get_popup().visible and run_opt.selected != run_index_before, "pad chooses another Run mode")
	check(str(game.settings.run_mode) == "hold" or str(game.settings.run_mode) == "toggle", "chosen Run mode reaches settings")
	check(str(Save.load_settings().run_mode) == str(game.settings.run_mode), "chosen Run mode is saved")
	menu._comfort_checks["invert_stick_y"].grab_focus()
	await _process_frames(2)
	var stick_invert_before: bool = game.settings.invert_stick_y
	_push(_pad(JOY_BUTTON_A, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_A, false))
	await _process_frames(2)
	check(bool(game.settings.invert_stick_y) != stick_invert_before, "pad A toggles a Comfort checkbox")
	_push(_pad(JOY_BUTTON_B, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_B, false))
	await _process_frames(2)
	check(not menu.is_comfort_page() and menu.visible and menu._options.visible, "pad B returns from Comfort to Settings")
	_push(_pad(JOY_BUTTON_B, true))
	await _process_frames(2)
	_push(_pad(JOY_BUTTON_B, false))
	await _process_frames(2)
	check(not menu.visible and not paused, "pad B closes the menu from Settings")

	game.settings = Save.normalize_settings({})
	game._apply_text_size()
	game._reset_arrival_motion()
	_reset_controls()
	Save.save_settings(game.settings)


func _find_button_in(parent: Node, caption: String) -> Button:
	for node: Node in parent.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.text == caption:
			return button
	return null
