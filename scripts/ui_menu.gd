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
var _word_key: OptionButton
var _difficulty: OptionButton
var _guidance: OptionButton
var _preset: OptionButton
var _graphics: Dictionary[String, CheckBox] = {}
var _owns_pause := false
var _previous_pause := false
var _previous_mouse_mode: Input.MouseMode

func _init() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	color = Color(0.012, 0.009, 0.015, 0.79)

func setup(title_font: FontFile, initial_settings: Dictionary) -> void:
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
	if _resume != null and event is InputEventKey and event.pressed and not event.echo and (
			event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed)):
		get_viewport().set_input_as_handled()
		_fullscreen.button_pressed = not _fullscreen.button_pressed
		return
	if not handle_escape or _resume == null:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _starting:
			if _confirm_new.visible:
				_cancel_new_game()
			return
		if visible:
			_resume_game()
		else:
			open_menu(_settings)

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
	actions.add_theme_constant_override("separation", 12)
	columns.add_child(actions)
	_resume = _action_button(actions, "Resume Game", _on_resume_pressed, true)
	_confirm_new = VBoxContainer.new()
	actions.add_child(_confirm_new)
	_confirm_new.hide()
	var new_warning := _label("Start a new game? The first checkpoint will replace your old one. F5 replaces your quicksave.", 16, GOLD)
	new_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_new.add_child(new_warning)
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

	var options := VBoxContainer.new()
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

	var word_row := _settings_row(options, "Seal / Iron / Splice / Hour")
	_word_key = OptionButton.new()
	_word_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in Saves.WORD_KEYS:
		_word_key.add_item(OS.get_keycode_string(key) + "   /   RB")
	_word_key.item_selected.connect(func(index:int):
		_settings.last_word = Saves.WORD_KEYS[index]
		settings_changed.emit(_settings.duplicate())
	)
	word_row.add_child(_word_key)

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
		_sync_controls()
		settings_changed.emit(_settings.duplicate())
	)
	graphics_row.add_child(_preset)
	var graphics_grid := GridContainer.new()
	graphics_grid.columns = 2
	graphics_grid.add_theme_constant_override("h_separation", 18)
	options.add_child(graphics_grid)
	_add_graphics_checkbox(graphics_grid, "reduced_motion", "Less seal shake")
	_add_graphics_checkbox(graphics_grid, "reduced_effects", "Dim seal flash")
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

	var reference := PanelContainer.new()
	reference.add_theme_stylebox_override("panel", _panel_style(Color("1c171b"), Color("493629"), 14.0))
	body.add_child(reference)
	_reference = reference
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	reference.add_child(controls)
	controls.add_child(_label("Controls", 19, GOLD, _heading_font))
	controls.add_child(_label("WASD Move    •    Shift Run    •    C Dash    •    Space Jump    •    1–4 Weapons", 15, INK))
	controls.add_child(_label("LMB Attack    •    RMB Frost    •    MMB / X Parry    •    Q Repulse    •    G Grasp / Hurl", 15, INK))
	controls.add_child(_label("E Use    •    K Knock    •    F Heal    •    Tab Map    •    J Journal    •    F5 Save / F9 Load", 15, INK))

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

func _action_button(parent: VBoxContainer, caption: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 44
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
	for key: String in _volumes:
		_volumes[key].set_value_no_signal(_settings[key])
		_volume_values[key].text = "%d%%" % roundi(_settings[key] * 100)
	_fullscreen.set_pressed_no_signal(_settings.fullscreen)
	_word_key.select(Saves.WORD_KEYS.find(_settings.last_word))
	_guidance.select(Saves.GUIDANCE.find(_settings.guidance))
	_difficulty.select(Saves.DIFFICULTIES.find(_settings.difficulty))
	_preset.select(_preset.item_count - 1 if _settings.graphics_preset == "Custom" else Saves.GRAPHICS_PRESETS.keys().find(_settings.graphics_preset))
	for key: String in _graphics:
		_graphics[key].set_pressed_no_signal(_settings[key])

func _on_sensitivity_changed(value: float) -> void:
	_settings.mouse_sens = value
	_sensitivity_value.text = "%.2f×" % value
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
		_preset.select(_preset.item_count - 1)
	settings_changed.emit(_settings.duplicate())
