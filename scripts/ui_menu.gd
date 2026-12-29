class_name PauseMenu
extends ColorRect

signal resume_requested
signal load_checkpoint_requested
signal restart_chapter_requested
signal settings_changed(settings: Dictionary)
signal quit_requested
signal continue_requested
## A control was reached or used. The number is how high it should sound.
signal touched(pitch: float)

const Saves = preload("res://scripts/save_system.gd")
const Controls = preload("res://scripts/controls.gd")
const INK := Color("d5cabc")
const GOLD := Color("e8c186")
const MUTED := Color("a9a096")
## The empty box is nearly black by default. Brighten it so it shows on the panel.
const BOX := Color(5.0, 4.4, 3.8)

@export var handle_escape := true

var _settings: Dictionary
var _heading_font: FontFile
var _heading: Label
var _premise: Label
var _reference: PanelContainer
var _starting := false
var _resume: Button
var _restart: Button
var _confirm_restart: VBoxContainer
var _cancel_restart: Button
var _load_checkpoint: Button
var _confirm_new: VBoxContainer
var _cancel_new: Button
var _start_new: Button
var _sensitivity: HSlider
var _sensitivity_value: Label
var _volumes: Dictionary[String, HSlider] = {}
var _volume_values: Dictionary[String, Label] = {}
var _fullscreen: CheckBox
var _difficulty: OptionButton
var _guidance: OptionButton
var _preset: OptionButton
var _graphics: Dictionary[String, CheckBox] = {}
var _owns_pause := false
var _previous_pause := false
var _previous_mouse_mode: Input.MouseMode
var _options: VBoxContainer
var _controls_page: VBoxContainer
var _comfort_page: VBoxContainer
var _comfort_button: Button
var _fov_slider: HSlider
var _fov_value: Label
var _shake_slider: HSlider
var _shake_value: Label
var _text_size_opt: OptionButton
var _run_mode_opt: OptionButton
var _tread_mode_opt: OptionButton
var _comfort_checks: Dictionary = {}
var _controls_rows: Dictionary = {}
var _controls_button: Button
var _capture_action := ""
var _reference_lines: Array[Label] = []
var _new_warning: Label
var _pad_sensitivity: HSlider
var _pad_sens_value: Label
const NEW_WARNING := "Start a new game? The first checkpoint will replace your old one. F5 replaces your quicksave."

func _init() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	color = Color(0.012, 0.009, 0.015, 0.79)

func setup(title_font: FontFile, initial_settings: Dictionary) -> void:
	Controls.ensure_pad_actions()
	_settings = Saves.normalize_settings(initial_settings)
	if _resume == null:
		_heading_font = title_font
		_build_menu()
	_sync_controls()

func open_menu(current_settings: Dictionary, can_restart: bool = true) -> void:
	if _resume == null:
		setup(null, current_settings)
	else:
		_settings = Saves.normalize_settings(current_settings)
		_sync_controls()
	_reset_pages()
	_load_checkpoint.disabled = not Saves.has_checkpoint()
	_confirm_restart.hide()
	_restart.show()
	_confirm_new.hide()
	_resume.show()
	_restart.disabled = not can_restart
	_restart.text = "Restart Chapter" if can_restart else "No Entry Snapshot"
	_restart.tooltip_text = "" if can_restart else "Older save. Load Last Checkpoint or enter another chapter to create a snapshot."
	if is_inside_tree() and not _owns_pause:
		_previous_pause = get_tree().paused
		_previous_mouse_mode = Input.mouse_mode
		_owns_pause = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	if is_inside_tree():
		_resume.grab_focus()

# Shown at launch when there is a save to come back to.
func open_start(current_settings: Dictionary, chapter_title: String) -> void:
	open_menu(current_settings)
	_starting = true
	_heading.text = "Ashen Gate"
	_load_checkpoint.text = "Continue  •  " + chapter_title
	_load_checkpoint.disabled = false
	_resume.text = "New Game"
	_restart.hide()
	if is_inside_tree():
		_load_checkpoint.grab_focus()

# Shown at the very first launch: who he is, and a chance to set the game up.
func open_first(current_settings: Dictionary) -> void:
	open_menu(current_settings)
	_heading.text = "Ashen Gate"
	_premise.show()
	_reference.hide() # Chapter I teaches these as they come up.
	_resume.text = "Begin"
	_load_checkpoint.hide()
	_restart.hide()

func close_menu() -> void:
	_capture_action = ""
	if (_controls_page != null and _controls_page.visible) or (_comfort_page != null and _comfort_page.visible):
		_controls_page.hide()
		_comfort_page.hide()
		_options.show()
		if _reference != null and not _premise.visible:
			_reference.show()
	hide()
	if _premise.visible:
		_premise.hide()
		_reference.show()
		_heading.text = "Paused"
		_resume.text = "Resume Game"
		_load_checkpoint.show()
	if _starting:
		_starting = false
		_heading.text = "Paused"
		_load_checkpoint.text = "Load Last Checkpoint"
		_resume.text = "Resume Game"
	if _owns_pause:
		_owns_pause = false
		get_tree().paused = _previous_pause
		Input.mouse_mode = _previous_mouse_mode

func _exit_tree() -> void:
	if _owns_pause:
		close_menu()

func _input(event: InputEvent) -> void:
	# In play, main must see the device change first to refresh the signs.
	if visible:
		var previous := Controls.last_device
		Controls.note_event(event)
		if previous != Controls.last_device and _resume != null:
			_sync_reference()
	# The world hears nothing while it stands still: a trigger let go in here is let go.
	if get_tree().paused:
		Controls.pad_event(event)
	if _resume == null:
		return
	if _capture_action != "":
		if event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			if event.keycode == KEY_ESCAPE:
				_cancel_capture()
			else:
				_finish_capture(event.keycode)
			return
		if event is InputEventMouseButton and event.pressed:
			var code := Controls.mouse_binding(event.button_index)
			get_viewport().set_input_as_handled()
			if code != 0:
				_finish_capture(code)
			return
		if event is InputEventJoypadButton and event.pressed:
			get_viewport().set_input_as_handled()
			if event.button_index == JOY_BUTTON_B:
				_cancel_capture()
			return
		return
	if event is InputEventKey and event.pressed and not event.echo and (
			event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed)):
		get_viewport().set_input_as_handled()
		_fullscreen.button_pressed = not _fullscreen.button_pressed
		return
	if not handle_escape or _resume == null:
		return
	var cancel_escape: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
	var cancel_pad: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B
	var start_pad: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START
	if cancel_escape or cancel_pad or start_pad:
		if _popup_open():
			return
		get_viewport().set_input_as_handled()
		if _starting:
			if _confirm_new.visible:
				_cancel_new_game()
			return
		if visible:
			if is_controls_page():
				_show_settings_page()
			elif is_comfort_page():
				_show_settings_page(_comfort_button)
			else:
				_resume_game()
		else:
			open_menu(_settings)


func is_capturing() -> bool:
	return _capture_action != ""


func is_controls_page() -> bool:
	return _controls_page != null and _controls_page.visible


func is_comfort_page() -> bool:
	return _comfort_page != null and _comfort_page.visible


func _popup_open() -> bool:
	for option: OptionButton in [_difficulty, _guidance, _preset, _text_size_opt, _run_mode_opt, _tread_mode_opt]:
		if option != null and option.get_popup().visible:
			return true
	return false


func _reset_pages() -> void:
	_capture_action = ""
	if _options != null:
		_options.show()
	if _controls_page != null:
		_controls_page.hide()
	if _comfort_page != null:
		_comfort_page.hide()
	if _reference != null and not _premise.visible:
		_reference.show()


func _show_controls_page() -> void:
	_capture_action = ""
	_options.hide()
	_comfort_page.hide()
	_controls_page.show()
	_reference.hide()
	_sync_controls()
	if _controls_rows.has("forward"):
		_controls_rows["forward"].grab_focus()


func _show_comfort_page() -> void:
	_capture_action = ""
	_options.hide()
	_controls_page.hide()
	_comfort_page.show()
	_reference.hide()
	_sync_controls()
	if _fov_slider != null:
		_fov_slider.grab_focus()


func _show_settings_page(focus_button: Button = null) -> void:
	_capture_action = ""
	_controls_page.hide()
	_comfort_page.hide()
	_options.show()
	_reference.visible = not _premise.visible
	_sync_controls()
	var target: Button = focus_button if focus_button != null else _controls_button
	if target != null:
		target.grab_focus()


func _begin_capture(action: String) -> void:
	if _capture_action != "":
		_cancel_capture()
	_capture_action = action
	if _controls_rows.has(action):
		_controls_rows[action].text = "PRESS A KEY..."
	touched.emit(1.2)


func _cancel_capture() -> void:
	var action := _capture_action
	_capture_action = ""
	_sync_controls()
	if _controls_rows.has(action):
		_controls_rows[action].grab_focus()


func _finish_capture(code: int) -> void:
	var action := _capture_action
	_capture_action = ""
	var accepted := Controls.bind_action(_settings, action, code)
	_sync_controls()
	if accepted:
		settings_changed.emit(_settings.duplicate())
		touched.emit(1.1)
	if _controls_rows.has(action):
		_controls_rows[action].grab_focus()


func _reset_controls() -> void:
	Controls.reset_bindings(_settings)
	_sync_controls()
	settings_changed.emit(_settings.duplicate())
	touched.emit(.9)


func _resume_game() -> void:
	close_menu()
	resume_requested.emit()

func _on_resume_pressed() -> void:
	if _starting:
		_resume.hide()
		_confirm_new.show()
		_cancel_new.grab_focus()
	else:
		_resume_game()

func _cancel_new_game() -> void:
	_confirm_new.hide()
	_resume.show()
	_resume.grab_focus()

func _build_menu() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	margin.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color("161218"), Color("8a694a"), 28.0))
	card.custom_minimum_size.x = 880
	center.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	card.add_child(body)
	_heading = _label("Paused", 37, GOLD, _heading_font)
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_heading)
	_premise = _label("You are Caelen. You cut the locks of this city, and seven years ago it put you out.\nThree days ago a letter came. The great bell is ringing flat.", 18, INK)
	_premise.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_premise.hide()
	body.add_child(_premise)
	var rule := HSeparator.new()
	var rule_style := StyleBoxLine.new()
	rule_style.color = Color("70523c")
	rule.add_theme_stylebox_override("separator", rule_style)
	body.add_child(rule)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	body.add_child(columns)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 238
	actions.add_theme_constant_override("separation", 8)
	columns.add_child(actions)
	_resume = _action_button(actions, "Resume Game", _on_resume_pressed, true)
	_confirm_new = VBoxContainer.new()
	actions.add_child(_confirm_new)
	_confirm_new.hide()
	_new_warning = _label(Controls.format_text(NEW_WARNING, _settings), 16, GOLD)
	_new_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_new.add_child(_new_warning)
	_cancel_new = _action_button(_confirm_new, "Cancel", _cancel_new_game)
	_start_new = _action_button(_confirm_new, "Start New Game", _resume_game)
	_load_checkpoint = _action_button(actions, "Load Last Checkpoint", func() -> void:
		(continue_requested if _starting else load_checkpoint_requested).emit()
	)
	_restart = _action_button(actions, "Restart Chapter", func() -> void:
		_restart.hide()
		_confirm_restart.show()
		_cancel_restart.grab_focus()
	)
	_confirm_restart = VBoxContainer.new()
	actions.add_child(_confirm_restart)
	_confirm_restart.hide()
	var warning := _label("Undo all progress since entering this chapter? This replaces your checkpoint.", 16, GOLD)
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_restart.add_child(warning)
	_cancel_restart = _action_button(_confirm_restart, "Cancel", func() -> void:
		_confirm_restart.hide()
		_restart.show()
		_restart.grab_focus()
	)
	_action_button(_confirm_restart, "Restore Entry", func() -> void: restart_chapter_requested.emit())
	_action_button(actions, "Quit Game", func() -> void: quit_requested.emit())
	_add_volume(actions, "volume", "Volume")
	_add_volume(actions, "music", "Music")
	_fullscreen = CheckBox.new()
	_fullscreen.text = "Fullscreen (F11)"
	_fullscreen.add_theme_color_override("font_color", INK)
	_fullscreen.add_theme_color_override("checkbox_unchecked_color", BOX)
	_fullscreen.toggled.connect(_on_graphics_toggled.bind("fullscreen"))
	actions.add_child(_fullscreen)
	_controls_button = _action_button(actions, "Controls", _show_controls_page)
	_comfort_button = _action_button(actions, "Comfort", _show_comfort_page)

	var options := VBoxContainer.new()
	_options = options
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_theme_constant_override("separation", 12)
	columns.add_child(options)
	options.add_child(_label("Settings", 24, GOLD, _heading_font))

	var sensitivity_row := _settings_row(options, "Mouse Sensitivity")
	_sensitivity = HSlider.new()
	_sensitivity.min_value = 0.4
	_sensitivity.max_value = 2.4
	_sensitivity.step = 0.01
	_sensitivity.custom_minimum_size.x = 150
	_sensitivity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sensitivity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sensitivity_row.add_child(_sensitivity)
	_sensitivity_value = _label("", 16, GOLD)
	_sensitivity_value.custom_minimum_size.x = 45
	_sensitivity_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sensitivity_row.add_child(_sensitivity_value)
	_sensitivity.value_changed.connect(_on_sensitivity_changed)

	var pad_row := _settings_row(options, "Stick Sensitivity")
	_pad_sensitivity = HSlider.new()
	_pad_sensitivity.min_value = 0.4
	_pad_sensitivity.max_value = 2.4
	_pad_sensitivity.step = 0.01
	_pad_sensitivity.custom_minimum_size.x = 150
	_pad_sensitivity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pad_sensitivity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pad_row.add_child(_pad_sensitivity)
	_pad_sens_value = _label("", 16, GOLD)
	_pad_sens_value.custom_minimum_size.x = 45
	_pad_sens_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pad_row.add_child(_pad_sens_value)
	_pad_sensitivity.value_changed.connect(_on_pad_sensitivity_changed)

	var difficulty_row := _settings_row(options, "Difficulty")
	_difficulty = OptionButton.new()
	_difficulty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_difficulty.tooltip_text = "Enemy damage: Story ×0.65, Cinder-Breaker ×1.0, Torment ×1.45"
	for difficulty: String in Saves.DIFFICULTIES:
		_difficulty.add_item(difficulty)
	_difficulty.item_selected.connect(_on_difficulty_selected)
	difficulty_row.add_child(_difficulty)

	var guidance_row := _settings_row(options, "Guidance")
	_guidance = OptionButton.new()
	_guidance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guidance.tooltip_text = "Landmarks hides the arrow and distance. Objectives and your own map pins stay."
	for mode: String in Saves.GUIDANCE:
		_guidance.add_item(mode)
	_guidance.item_selected.connect(func(index: int) -> void:
		_settings.guidance = Saves.GUIDANCE[index]
		settings_changed.emit(_settings.duplicate())
	)
	guidance_row.add_child(_guidance)

	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	var graphics_row := HBoxContainer.new()
	options.add_child(graphics_row)
	var graphics_title := _label("Graphics", 19, GOLD, _heading_font)
	graphics_title.custom_minimum_size.x = 160
	graphics_row.add_child(graphics_title)
	_preset = OptionButton.new()
	_preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for preset: String in Saves.GRAPHICS_PRESETS:
		_preset.add_item(preset)
	_preset.add_item("Custom")
	_preset.set_item_disabled(_preset.item_count - 1, true)
	_preset.item_selected.connect(func(index: int) -> void:
		Saves.set_graphics_preset(_settings, _preset.get_item_text(index))
		_settings.graphics_auto = false
		_sync_controls()
		settings_changed.emit(_settings.duplicate())
	)
	graphics_row.add_child(_preset)
	var graphics_grid := GridContainer.new()
	graphics_grid.columns = 2
	graphics_grid.add_theme_constant_override("h_separation", 18)
	options.add_child(graphics_grid)
	_add_graphics_checkbox(graphics_grid, "volumetric_fog", "Volumetric Fog")
	_add_graphics_checkbox(graphics_grid, "ssr", "SSR Reflections")
	_add_graphics_checkbox(graphics_grid, "ssao", "SSAO")
	_add_graphics_checkbox(graphics_grid, "msaa", "4× MSAA")
	_add_graphics_checkbox(graphics_grid, "ssil", "Indirect Lighting")
	_add_graphics_checkbox(graphics_grid, "upscale", "Upscaling (FSR)" if forward_plus else "Upscaling")
	if not forward_plus:
		for key in ["volumetric_fog", "ssr", "ssao", "ssil"]:
			_graphics[key].disabled = true
			_graphics[key].tooltip_text = "Requires Forward+"

	_controls_page = VBoxContainer.new()
	_controls_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_page.add_theme_constant_override("separation", 8)
	_controls_page.hide()
	columns.add_child(_controls_page)
	_controls_page.add_child(_label("Controls", 24, GOLD, _heading_font))
	_controls_page.add_child(_label("Select an action, then press a key or mouse button. Esc cancels.", 12, MUTED))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 1)
	_controls_page.add_child(grid)
	for entry: Dictionary in Controls.ACTIONS:
		if bool(entry.get("hidden", false)):
			continue
		var action_id: String = entry["id"]
		var action_label := _label(str(entry["label"]).to_upper(), 12, INK)
		action_label.custom_minimum_size.x = 132
		action_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		action_label.mouse_filter = Control.MOUSE_FILTER_STOP
		action_label.gui_input.connect(_on_action_label_input.bind(action_id))
		grid.add_child(action_label)
		var key_button := _key_button(action_id)
		grid.add_child(key_button)
		_controls_rows[action_id] = key_button
	var page_actions := HBoxContainer.new()
	page_actions.add_theme_constant_override("separation", 10)
	_controls_page.add_child(page_actions)
	_action_button(page_actions, "Back", _show_settings_page)
	_action_button(page_actions, "Reset to Default", _reset_controls)

	_build_comfort_page(columns)

	var reference := PanelContainer.new()
	reference.add_theme_stylebox_override("panel", _panel_style(Color("1c171b"), Color("493629"), 14.0))
	body.add_child(reference)
	_reference = reference
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	reference.add_child(controls)
	controls.add_child(_label("Controls", 19, GOLD, _heading_font))
	_reference_lines.clear()
	for line_text: String in Controls.reference_lines(_settings):
		var line_label := _label(line_text, 15, INK)
		_reference_lines.append(line_label)
		controls.add_child(line_label)

func _build_comfort_page(parent: Container) -> void:
	var page := VBoxContainer.new()
	_comfort_page = page
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	page.hide()
	parent.add_child(page)
	page.add_child(_label("Comfort", 24, GOLD, _heading_font))

	var fov_row := _settings_row(page, "Field of View")
	_fov_slider = HSlider.new()
	_fov_slider.min_value = 70.0
	_fov_slider.max_value = 110.0
	_fov_slider.step = 1.0
	_fov_slider.custom_minimum_size.x = 150
	_fov_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fov_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fov_row.add_child(_fov_slider)
	_fov_value = _label("", 16, GOLD)
	_fov_value.custom_minimum_size.x = 45
	_fov_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fov_row.add_child(_fov_value)
	_fov_slider.value_changed.connect(func(value: float) -> void:
		_settings.fov = value
		_fov_value.text = "%d°" % roundi(value)
		settings_changed.emit(_settings.duplicate())
	)

	var shake_row := _settings_row(page, "Camera Shake")
	_shake_slider = HSlider.new()
	_shake_slider.min_value = 0.0
	_shake_slider.max_value = 100.0
	_shake_slider.step = 5.0
	_shake_slider.custom_minimum_size.x = 150
	_shake_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shake_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shake_row.add_child(_shake_slider)
	_shake_value = _label("", 16, GOLD)
	_shake_value.custom_minimum_size.x = 45
	_shake_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	shake_row.add_child(_shake_value)
	_shake_slider.value_changed.connect(func(value: float) -> void:
		_settings.camera_shake = value
		_shake_value.text = "%d%%" % roundi(value)
		settings_changed.emit(_settings.duplicate())
	)

	var text_row := _settings_row(page, "Text Size")
	_text_size_opt = OptionButton.new()
	_text_size_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_size_opt.tooltip_text = "Subtitles, prompts, messages, objectives, tutorials and journal pages"
	for size: int in Saves.TEXT_SIZES:
		_text_size_opt.add_item("%d%%" % size)
	_text_size_opt.item_selected.connect(func(index: int) -> void:
		touched.emit(1.0)
		_settings.text_size = Saves.TEXT_SIZES[index]
		settings_changed.emit(_settings.duplicate())
	)
	text_row.add_child(_text_size_opt)

	var run_row := _settings_row(page, "Run")
	_run_mode_opt = OptionButton.new()
	_run_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_run_mode_opt.tooltip_text = "Toggle Run ends when you stop, tread carefully, or press again"
	for mode_caption in ["Hold", "Toggle"]:
		_run_mode_opt.add_item(mode_caption)
	_run_mode_opt.item_selected.connect(func(index: int) -> void:
		touched.emit(1.0)
		_settings.run_mode = Saves.TOGGLE_MODES[index]
		settings_changed.emit(_settings.duplicate())
	)
	run_row.add_child(_run_mode_opt)

	var tread_row := _settings_row(page, "Tread Carefully")
	_tread_mode_opt = OptionButton.new()
	_tread_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tread_mode_opt.tooltip_text = "Toggle Tread ends when you stop, run, or press again"
	for mode_caption in ["Hold", "Toggle"]:
		_tread_mode_opt.add_item(mode_caption)
	_tread_mode_opt.item_selected.connect(func(index: int) -> void:
		touched.emit(1.0)
		_settings.tread_mode = Saves.TOGGLE_MODES[index]
		settings_changed.emit(_settings.duplicate())
	)
	tread_row.add_child(_tread_mode_opt)

	_add_comfort_checkbox(page, "invert_mouse_y", "Invert Look Up/Down (Mouse)")
	_add_comfort_checkbox(page, "invert_stick_y", "Invert Look Up/Down (Stick)")

	var motion_grid := GridContainer.new()
	motion_grid.columns = 2
	motion_grid.add_theme_constant_override("h_separation", 18)
	page.add_child(motion_grid)
	_add_graphics_checkbox(motion_grid, "reduced_motion", "Less seal shake")
	_add_graphics_checkbox(motion_grid, "reduced_effects", "Dim seal flash")

	var page_actions := HBoxContainer.new()
	page_actions.add_theme_constant_override("separation", 10)
	page.add_child(page_actions)
	_action_button(page_actions, "Back", func() -> void: _show_settings_page(_comfort_button))


func _add_comfort_checkbox(parent: VBoxContainer, key: String, caption: String) -> void:
	var checkbox := CheckBox.new()
	checkbox.text = caption
	checkbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	checkbox.add_theme_color_override("font_color", INK)
	checkbox.add_theme_color_override("checkbox_unchecked_color", BOX)
	checkbox.toggled.connect(func(enabled: bool) -> void:
		touched.emit(1.2 if enabled else .9)
		_settings[key] = enabled
		settings_changed.emit(_settings.duplicate())
	)
	parent.add_child(checkbox)
	_comfort_checks[key] = checkbox


func _add_volume(parent: VBoxContainer, key: String, caption: String) -> void:
	var row := _settings_row(parent, caption, 64)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var amount := _label("", 16, GOLD)
	amount.custom_minimum_size.x = 45
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(amount)
	slider.value_changed.connect(func(value: float) -> void:
		_settings[key] = value
		amount.text = "%d%%" % roundi(value * 100)
		settings_changed.emit(_settings.duplicate())
	)
	_volumes[key] = slider
	_volume_values[key] = amount

func _settings_row(parent: VBoxContainer, caption: String, caption_width := 154.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var label := _label(caption, 16, INK)
	label.custom_minimum_size.x = caption_width
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	return row

func _add_graphics_checkbox(parent: GridContainer, key: String, caption: String) -> void:
	var checkbox := CheckBox.new()
	checkbox.text = caption
	checkbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	checkbox.add_theme_color_override("font_color", INK)
	checkbox.add_theme_color_override("checkbox_unchecked_color", BOX)
	checkbox.toggled.connect(_on_graphics_toggled.bind(key))
	parent.add_child(checkbox)
	_graphics[key] = checkbox

func _on_action_label_input(event: InputEvent, action_id: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_begin_capture(action_id)


func _key_button(action_id: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(116, 22)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_stylebox_override("normal", _panel_style(Color("241d22"), Color("6f5641"), 2.0))
	button.add_theme_stylebox_override("hover", _panel_style(Color("3a2a22"), GOLD, 2.0))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("231814"), GOLD, 2.0))
	button.add_theme_stylebox_override("focus", _panel_style(Color.TRANSPARENT, GOLD, 2.0))
	button.pressed.connect(_begin_capture.bind(action_id))
	button.focus_entered.connect(func() -> void: touched.emit(1.4))
	return button


func _action_button(parent: Node, caption: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 40
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", GOLD if primary else INK)
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(0.28))
	button.add_theme_stylebox_override("normal", _panel_style(Color("35251d") if primary else Color("241d22"), Color("8a694a"), 7.0))
	button.add_theme_stylebox_override("hover", _panel_style(Color("463127"), GOLD, 7.0))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("231814"), GOLD, 7.0))
	button.add_theme_stylebox_override("disabled", _panel_style(Color("1c171b"), Color("403438"), 7.0))
	var focus := _panel_style(Color.TRANSPARENT, GOLD, 7.0)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(func() -> void: touched.emit(1.0))
	button.pressed.connect(action)
	button.focus_entered.connect(func() -> void: touched.emit(1.4))
	parent.add_child(button)
	return button

func _label(caption: String, font_size: int, tint: Color, font: FontFile = null) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	if font != null:
		label.add_theme_font_override("font", font)
	return label

func _panel_style(fill: Color, border: Color, padding: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style

func _sync_controls() -> void:
	_sensitivity.set_value_no_signal(_settings.mouse_sens)
	_sensitivity_value.text = "%.2f×" % _sensitivity.value
	_pad_sensitivity.set_value_no_signal(_settings.pad_sens)
	_pad_sens_value.text = "%.2f×" % _pad_sensitivity.value
	for key: String in _volumes:
		_volumes[key].set_value_no_signal(_settings[key])
		_volume_values[key].text = "%d%%" % roundi(_settings[key] * 100)
	_fullscreen.set_pressed_no_signal(_settings.fullscreen)
	_guidance.select(Saves.GUIDANCE.find(_settings.guidance))
	_difficulty.select(Saves.DIFFICULTIES.find(_settings.difficulty))
	_preset.select(_preset.item_count - 1 if _settings.graphics_preset == "Custom" else Saves.GRAPHICS_PRESETS.keys().find(_settings.graphics_preset))
	for key: String in _graphics:
		_graphics[key].set_pressed_no_signal(_settings[key])
	for key: String in _comfort_checks:
		_comfort_checks[key].set_pressed_no_signal(bool(_settings.get(key, false)))
	_fov_slider.set_value_no_signal(float(_settings.fov))
	_fov_value.text = "%d°" % roundi(_fov_slider.value)
	_shake_slider.set_value_no_signal(float(_settings.camera_shake))
	_shake_value.text = "%d%%" % roundi(_shake_slider.value)
	_text_size_opt.select(Saves.TEXT_SIZES.find(int(_settings.text_size)))
	_run_mode_opt.select(Saves.TOGGLE_MODES.find(str(_settings.run_mode)))
	_tread_mode_opt.select(Saves.TOGGLE_MODES.find(str(_settings.tread_mode)))
	for action_id: String in _controls_rows:
		var button: Button = _controls_rows[action_id]
		button.text = "PRESS A KEY..." if action_id == _capture_action else Controls.binding_label(Controls.binding(_settings, action_id))
	_sync_reference()

func _sync_reference() -> void:
	var ref_lines := Controls.reference_lines(_settings)
	for i in mini(_reference_lines.size(), ref_lines.size()):
		_reference_lines[i].text = ref_lines[i]
	_new_warning.text = NEW_WARNING.replace("F5", Controls.key_label(_settings, "quicksave"))

func _on_sensitivity_changed(value: float) -> void:
	_settings.mouse_sens = value
	_sensitivity_value.text = "%.2f×" % value
	settings_changed.emit(_settings.duplicate())

func _on_pad_sensitivity_changed(value: float) -> void:
	_settings.pad_sens = value
	_pad_sens_value.text = "%.2f×" % value
	settings_changed.emit(_settings.duplicate())


func _on_difficulty_selected(index: int) -> void:
	touched.emit(1.0)
	_settings.difficulty = Saves.DIFFICULTIES[index]
	settings_changed.emit(_settings.duplicate())

func _on_graphics_toggled(enabled: bool, key: String) -> void:
	touched.emit(1.2 if enabled else .9)
	_settings[key] = enabled
	if Saves.GRAPHICS_PRESETS.High.has(key):
		_settings.graphics_preset = "Custom"
		_settings.graphics_auto = false
		_preset.select(_preset.item_count - 1)
	settings_changed.emit(_settings.duplicate())
