extends RefCounted

## One table for every gameplay key, mouse button and pad input. The player's
## choices live in settings["bindings"]; everything else asks this file.

const LT := 100
const RT := 101
const STICK_DEADZONE := 0.15
const TRIGGER_THRESHOLD := 0.5
const LIGHT_TOUCH := 0.45
const STICK_LOOK_RATE := 1300.0

## label is shown on the Controls page. Order is the page order.
const ACTIONS := [
	{"id": "forward", "label": "Move Forward", "default": KEY_W},
	{"id": "back", "label": "Move Back", "default": KEY_S},
	{"id": "left", "label": "Move Left", "default": KEY_A},
	{"id": "right", "label": "Move Right", "default": KEY_D},
	{"id": "jump", "label": "Jump", "default": KEY_SPACE},
	{"id": "sprint", "label": "Sprint", "default": KEY_SHIFT},
	{"id": "careful", "label": "Tread Carefully", "default": KEY_CTRL},
	{"id": "dash", "label": "Dash", "default": KEY_C},
	{"id": "dash_alt", "label": "Dash (Alt)", "default": KEY_ALT},
	{"id": "attack", "label": "Attack / Fire / Hurl", "default": -MOUSE_BUTTON_LEFT},
	{"id": "frost", "label": "Frost Bolt", "default": -MOUSE_BUTTON_RIGHT},
	{"id": "parry", "label": "Parry", "default": KEY_X},
	{"id": "parry_mouse", "label": "Parry (Mouse)", "default": -MOUSE_BUTTON_MIDDLE},
	{"id": "repulse", "label": "Repulse", "default": KEY_Q},
	{"id": "grasp", "label": "Grasp / Hurl", "default": KEY_G},
	{"id": "use", "label": "Use / Interact", "default": KEY_E},
	{"id": "knock", "label": "Knock", "default": KEY_K},
	{"id": "heal", "label": "Heal", "default": KEY_F},
	{"id": "weapon_1", "label": "Weapon 1", "default": KEY_1},
	{"id": "weapon_2", "label": "Weapon 2", "default": KEY_2},
	{"id": "weapon_3", "label": "Weapon 3", "default": KEY_3},
	{"id": "weapon_4", "label": "Weapon 4", "default": KEY_4},
	{"id": "word", "label": "Seal / Iron / Splice", "default": KEY_5},
	{"id": "turn_hour", "label": "Turn the Hour", "default": KEY_T},
	{"id": "map", "label": "Map", "default": KEY_TAB},
	{"id": "journal", "label": "Journal", "default": KEY_J},
	{"id": "journal_ledger", "label": "Decisions", "default": KEY_L},
	{"id": "page_prev", "label": "Previous Page", "default": KEY_LEFT},
	{"id": "page_next", "label": "Next Page", "default": KEY_RIGHT},
	{"id": "quicksave", "label": "Quicksave", "default": KEY_F5},
	{"id": "quickload", "label": "Quickload", "default": KEY_F9},
	{"id": "reload", "label": "Reload Checkpoint", "default": KEY_R},
	{"id": "debug_inspect", "label": "Debug: Combat", "default": KEY_F7, "hidden": true},
	{"id": "debug_depth", "label": "Debug: Quay Depth", "default": KEY_F8, "hidden": true},
]

## Tokens used in prompt text, mapped to their action.
const TOKEN_ACTIONS := {
	"W": "forward", "S": "back", "A": "left", "D": "right",
	"SPACE": "jump", "SHIFT": "sprint", "CTRL": "careful",
	"C": "dash", "ALT": "dash_alt",
	"LMB": "attack", "RMB": "frost", "MMB": "parry_mouse",
	"X": "parry", "Q": "repulse", "G": "grasp", "E": "use",
	"K": "knock", "F": "heal",
	"1": "weapon_1", "2": "weapon_2", "3": "weapon_3", "4": "weapon_4",
	"5": "word", "T": "turn_hour",
	"TAB": "map", "J": "journal", "L": "journal_ledger",
	"LEFT": "page_prev", "RIGHT": "page_next",
	"F5": "quicksave", "F9": "quickload", "R": "reload",
}

## BACK is the modifier: it does nothing on its own. What a fight needs is on a
## single button; a light touch on the left stick treads carefully.
const PAD_BINDS := {
	"jump": [JOY_BUTTON_A],
	"dash": [JOY_BUTTON_B],
	"use": [JOY_BUTTON_X],
	"repulse": [JOY_BUTTON_Y],
	"attack": [RT],
	"frost": [LT],
	"parry": [JOY_BUTTON_RIGHT_STICK],
	"grasp": [JOY_BUTTON_LEFT_SHOULDER],
	"word": [JOY_BUTTON_RIGHT_SHOULDER],
	"turn_hour": [JOY_BUTTON_RIGHT_SHOULDER],
	"sprint": [JOY_BUTTON_LEFT_STICK],
	"heal": [JOY_BUTTON_DPAD_UP],
	"map": [JOY_BUTTON_DPAD_DOWN],
	"weapon_prev": [JOY_BUTTON_DPAD_LEFT],
	"weapon_next": [JOY_BUTTON_DPAD_RIGHT],
	"journal": [JOY_BUTTON_BACK, JOY_BUTTON_X],
	"journal_ledger": [JOY_BUTTON_BACK, JOY_BUTTON_LEFT_SHOULDER],
	"knock": [JOY_BUTTON_BACK, JOY_BUTTON_RIGHT_SHOULDER],
	"quicksave": [JOY_BUTTON_BACK, JOY_BUTTON_Y],
	"quickload": [JOY_BUTTON_BACK, JOY_BUTTON_B],
}

const PAD_LABELS := {
	"forward": "LEFT STICK", "back": "LEFT STICK", "left": "LEFT STICK", "right": "LEFT STICK",
	"jump": "A", "dash": "B", "dash_alt": "B", "use": "X", "repulse": "Y",
	"attack": "RT", "frost": "LT", "parry": "R3", "parry_mouse": "R3",
	"grasp": "LB", "word": "RB", "turn_hour": "RB", "sprint": "L3",
	"weapon_1": "D-PAD LEFT/RIGHT", "weapon_2": "D-PAD LEFT/RIGHT", "weapon_3": "D-PAD LEFT/RIGHT", "weapon_4": "D-PAD LEFT/RIGHT",
	"heal": "D-PAD UP", "map": "D-PAD DOWN", "careful": "LEFT STICK, LIGHTLY",
	"page_prev": "D-PAD LEFT", "page_next": "D-PAD RIGHT",
	"journal": "BACK+X", "journal_ledger": "BACK+LB", "knock": "BACK+RB",
	"quicksave": "BACK+Y", "quickload": "BACK+B", "reload": "A",
}

const HUD_HELP_DEFAULT := "WASD • SPACE JUMP • SHIFT RUN • CTRL TREAD • C DASH • 1-4 WEAPONS • LMB STRIKE • RMB FROST • X/MMB PARRY • Q REPULSE • G GRASP/HURL • E USE • K KNOCK • F HEAL • TAB MAP • J JOURNAL • ESC MENU"
const REFERENCE_DEFAULT := [
	"WASD Move    •    Shift Run    •    C Dash    •    Space Jump    •    1–4 Weapons",
	"LMB Attack    •    RMB Frost    •    MMB / X Parry    •    Q Repulse    •    G Grasp / Hurl",
	"E Use    •    K Knock    •    F Heal    •    Tab Map    •    J Journal    •    F5 Save / F9 Load",
]

static var last_device := "key"
static var _pad_down: Dictionary = {}
static var _pad_axes: Dictionary = {JOY_AXIS_LEFT_X: 0.0, JOY_AXIS_LEFT_Y: 0.0, JOY_AXIS_RIGHT_X: 0.0, JOY_AXIS_RIGHT_Y: 0.0}
static var _pad_actions_ready := false
static var _custom_for := -1
static var _custom := false


## Godot leaves A and B out of the menu actions, so menus get them here.
static func ensure_pad_actions() -> void:
	if _pad_actions_ready:
		return
	_pad_actions_ready = true
	_add_joy_button("ui_accept", JOY_BUTTON_A)
	_add_joy_button("ui_cancel", JOY_BUTTON_B)


static func _add_joy_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		return
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.device = -1
	InputMap.action_add_event(action, event)


## Also when a pad is unplugged: nothing it held down is ever let go otherwise.
static func forget_input() -> void:
	last_device = "key"
	_pad_down.clear()
	_pad_axes = {JOY_AXIS_LEFT_X: 0.0, JOY_AXIS_LEFT_Y: 0.0, JOY_AXIS_RIGHT_X: 0.0, JOY_AXIS_RIGHT_Y: 0.0}


static func default_for(action: String) -> int:
	for entry: Dictionary in ACTIONS:
		if entry["id"] == action:
			return int(entry["default"])
	return 0


static func default_bindings() -> Dictionary:
	var result := {}
	for entry: Dictionary in ACTIONS:
		result[entry["id"]] = int(entry["default"])
	return result


static func _clean_binding(value: Variant) -> int:
	if value == null or value is bool:
		return 0
	if value is float:
		if not is_finite(float(value)) or float(value) != floorf(float(value)):
			return 0
	if not (value is int or value is float):
		return 0
	var code := int(value)
	if code < 0:
		var button := -code
		return code if button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2] else 0
	if code == KEY_ESCAPE or code < 32 or code > 0x7FFFFFF:
		return 0
	if OS.get_keycode_string(code).is_empty():
		return 0
	return code


## Swap assignment keeps every action on a different input.
static func _assign_swap(bindings: Dictionary, action: String, code: int) -> void:
	var old: int = int(bindings.get(action, default_for(action)))
	if old == code:
		return
	for other: String in bindings:
		if other != action and int(bindings[other]) == code:
			bindings[other] = old
			break
	bindings[action] = code


static func normalize_bindings(raw: Variant, legacy_word: Variant = null) -> Dictionary:
	var result := default_bindings()
	if raw is Dictionary:
		for entry: Dictionary in ACTIONS:
			var id: String = entry["id"]
			if raw.has(id):
				var code := _clean_binding(raw[id])
				if code != 0:
					_assign_swap(result, id, code)
	if not raw is Dictionary or not raw.has("word"):
		var old_word := _clean_binding(legacy_word)
		if old_word != 0:
			_assign_swap(result, "word", old_word)
	return result


static func binding(settings: Dictionary, action: String) -> int:
	if action == "word":
		var word_default := default_for("word")
		var chosen := word_default
		var raw: Variant = settings.get("bindings")
		if raw is Dictionary:
			var saved := _clean_binding(raw.get("word"))
			if saved != 0:
				chosen = saved
		var legacy := _clean_binding(settings.get("last_word"))
		if legacy > 0 and (chosen == word_default or legacy == chosen):
			return legacy
		return chosen
	var table: Variant = settings.get("bindings")
	if table is Dictionary:
		var code := _clean_binding(table.get(action))
		if code != 0:
			return code
	return default_for(action)


static func sync_word(settings: Dictionary) -> void:
	var table: Dictionary = settings["bindings"]
	settings["last_word"] = int(table.get("word", KEY_5))


static func bind_action(settings: Dictionary, action: String, code: int) -> bool:
	var clean := _clean_binding(code)
	if clean == 0:
		return false
	var table := normalize_bindings(settings.get("bindings"), settings.get("last_word"))
	_assign_swap(table, action, clean)
	settings["bindings"] = table
	sync_word(settings)
	return true


static func reset_bindings(settings: Dictionary) -> void:
	settings["bindings"] = default_bindings()
	sync_word(settings)


## Asked for every prompt on every frame, so the answer is kept until the table changes.
static func has_custom_bindings(settings: Dictionary) -> bool:
	var table := hash([settings.get("bindings"), settings.get("last_word")])
	if table != _custom_for:
		_custom_for = table
		_custom = _differs_from_default(settings)
	return _custom


static func _differs_from_default(settings: Dictionary) -> bool:
	for entry: Dictionary in ACTIONS:
		var id: String = entry["id"]
		if binding(settings, id) != int(entry["default"]):
			return true
	return false


static func binding_label(code: int) -> String:
	if code == 0:
		return "UNBOUND"
	if code < 0:
		match -code:
			MOUSE_BUTTON_LEFT:
				return "LMB"
			MOUSE_BUTTON_RIGHT:
				return "RMB"
			MOUSE_BUTTON_MIDDLE:
				return "MMB"
			MOUSE_BUTTON_XBUTTON1:
				return "M4"
			MOUSE_BUTTON_XBUTTON2:
				return "M5"
			_:
				return "MOUSE"
	return OS.get_keycode_string(code).to_upper()


static func pad_label(action: String) -> String:
	return str(PAD_LABELS.get(action, ""))


static func key_label(settings: Dictionary, action: String) -> String:
	if last_device == "pad":
		var pad := pad_label(action)
		if not pad.is_empty():
			return pad
	return binding_label(binding(settings, action))


static func key_with_pad(settings: Dictionary, action: String) -> String:
	if last_device == "pad":
		return key_label(settings, action)
	var key := key_label(settings, action)
	var pad := pad_label(action)
	if pad.is_empty() or pad == key:
		return key
	return "%s / %s" % [key, pad]


static func _display_token(settings: Dictionary, action: String, original: String) -> String:
	if last_device == "pad":
		var pad := pad_label(action)
		return pad if not pad.is_empty() else original
	if binding(settings, action) == default_for(action):
		return original
	return binding_label(binding(settings, action))


static func _replace_bracket(inside: String, settings: Dictionary) -> String:
	var trimmed := inside.strip_edges()
	if trimmed.is_empty():
		return ""
	var lead_index := inside.find(trimmed)
	var lead := inside.substr(0, lead_index)
	var trail := inside.substr(lead_index + trimmed.length())
	var body := trimmed
	var hold := ""
	if body.to_upper().begins_with("HOLD "):
		hold = "HOLD "
		body = body.substr(5).strip_edges()
	var parts := body.split("/")
	if parts.is_empty():
		return ""
	var changed := false
	var tokens := PackedStringArray()
	for token: String in parts:
		var word := token.strip_edges()
		var key := word.to_upper()
		if not TOKEN_ACTIONS.has(key):
			return ""
		var new_word := _display_token(settings, str(TOKEN_ACTIONS[key]), word)
		if new_word != word:
			changed = true
		# One pad button can stand for two keys: name it once.
		if not new_word in tokens:
			tokens.append(new_word)
	if not changed:
		return ""
	return "[" + lead + hold + " / ".join(tokens) + trail + "]"


## Replaces bracketed key tokens only when a binding differs from the default
## or the last input was a pad. Default keyboard text is returned untouched.
## One kind of quotation mark and apostrophe on the screen, however a page was typed.
static func neat(text: String) -> String:
	if not text.contains("'") and not text.contains('"'):
		return text
	var out := ""
	for i in text.length():
		var mark := text[i]
		if mark != "'" and mark != '"':
			out += mark
			continue
		var before := text[i - 1] if i > 0 else " "
		var opens := before in " \n\t([“‘—•\"'" and i + 1 < text.length() and not text[i + 1] in " \n\t"
		if mark == '"':
			out += "“" if opens else "”"
		elif opens and _closes_later(text, i + 1):
			out += "‘"
		else:
			out += "’"
	return out


## A quotation ends with a mark that no letter follows. A dropped letter has none.
static func _closes_later(text: String, from: int) -> bool:
	for i in range(from, text.length()):
		if text[i] == "'" and text[i - 1] != " " and (i + 1 == text.length() or text[i + 1] in " \n\t.,;:?!)]”—…\""):
			return true
	return false


static func format_text(text: String, settings: Dictionary) -> String:
	text = neat(text)
	if text.is_empty() or not text.contains("["):
		return text
	if last_device != "pad" and not has_custom_bindings(settings):
		return text
	var out := ""
	var i := 0
	var n := text.length()
	while i < n:
		var open := text.find("[", i)
		if open < 0:
			out += text.substr(i)
			break
		var close := text.find("]", open + 1)
		if close < 0 or close - open > 60:
			out += text.substr(i, open + 1 - i)
			i = open + 1
			continue
		out += text.substr(i, open - i)
		var inside := text.substr(open + 1, close - open - 1)
		var replaced := _replace_bracket(inside, settings)
		out += replaced if not replaced.is_empty() else "[" + inside + "]"
		i = close + 1
	return out


static func matches_key(settings: Dictionary, action: String, keycode: int) -> bool:
	return binding(settings, action) == keycode


static func action_for_key(settings: Dictionary, keycode: int) -> String:
	if keycode == KEY_ESCAPE or keycode == 0:
		return ""
	for entry: Dictionary in ACTIONS:
		var id: String = entry["id"]
		if binding(settings, id) == keycode:
			return id
	return ""


static func action_for_mouse(settings: Dictionary, button: int) -> String:
	var code := -button
	for entry: Dictionary in ACTIONS:
		var id: String = entry["id"]
		if binding(settings, id) == code:
			return id
	return ""


static func mouse_binding(button: int) -> int:
	return _clean_binding(-button)


static func note_event(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed:
			last_device = "key"
	elif event is InputEventMouseButton:
		if event.pressed:
			last_device = "key"
	elif event is InputEventMouseMotion:
		if event.relative.length_squared() > 0.01 or event.screen_relative.length_squared() > 0.01:
			last_device = "key"
	elif event is InputEventJoypadButton:
		if event.pressed:
			last_device = "pad"
	elif event is InputEventJoypadMotion:
		if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
			_pad_axes[event.axis] = event.axis_value
			if absf(event.axis_value) > STICK_DEADZONE:
				last_device = "pad"
		elif event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			if absf(event.axis_value) > TRIGGER_THRESHOLD:
				last_device = "pad"


static func _resolve_pad_action(pressed: int) -> String:
	var best := ""
	var best_size := 0
	for action: String in PAD_BINDS:
		var chord: Array = PAD_BINDS[action]
		if not pressed in chord or chord.size() <= best_size:
			continue
		var all_down := true
		for token: int in chord:
			if not bool(_pad_down.get(token, false)):
				all_down = false
				break
		if all_down:
			best = action
			best_size = chord.size()
	return best


## Updates pad button/trigger state. Returns {changed, pressed, action}.
static func pad_event(event: InputEvent) -> Dictionary:
	if event is InputEventJoypadButton:
		var button_event := event as InputEventJoypadButton
		var button: int = button_event.button_index
		_pad_down[button] = button_event.pressed
		return {"changed": true, "pressed": button_event.pressed, "action": _resolve_pad_action(button) if button_event.pressed else ""}
	if event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		var motion := event as InputEventJoypadMotion
		var token: int = LT if motion.axis == JOY_AXIS_TRIGGER_LEFT else RT
		var down: bool = motion.axis_value > TRIGGER_THRESHOLD
		var was: bool = bool(_pad_down.get(token, false))
		_pad_down[token] = down
		if down == was:
			return {"changed": false, "pressed": down, "action": ""}
		return {"changed": true, "pressed": down, "action": _resolve_pad_action(token) if down else ""}
	return {"changed": false, "pressed": false, "action": ""}


static func pad_button_is(action: String, event: InputEvent) -> bool:
	if not event is InputEventJoypadButton:
		return false
	var chord: Variant = PAD_BINDS.get(action)
	if not chord is Array or chord.size() != 1:
		return false
	if bool(_pad_down.get(JOY_BUTTON_BACK, false)):
		return false
	return int(chord[0]) == (event as InputEventJoypadButton).button_index


static func is_trigger_motion(event: InputEvent) -> bool:
	return event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]


static func pad_held(action: String) -> bool:
	if not PAD_BINDS.has(action):
		return false
	for token: int in PAD_BINDS[action]:
		if not bool(_pad_down.get(token, false)):
			return false
	return true


static func is_held(settings: Dictionary, action: String) -> bool:
	var code := binding(settings, action)
	if code < 0:
		if Input.is_mouse_button_pressed(-code):
			return true
	elif code > 0:
		if Input.is_key_pressed(code):
			return true
	return pad_held(action)


static func _deadzone(vector: Vector2) -> Vector2:
	var length := vector.length()
	if length <= STICK_DEADZONE:
		return Vector2.ZERO
	return vector / length * minf(1.0, (length - STICK_DEADZONE) / (1.0 - STICK_DEADZONE))


static func move_input(settings: Dictionary) -> Vector2:
	var move := Vector2.ZERO
	if is_held(settings, "left"):
		move.x -= 1.0
	if is_held(settings, "right"):
		move.x += 1.0
	if is_held(settings, "forward"):
		move.y -= 1.0
	if is_held(settings, "back"):
		move.y += 1.0
	var stick := left_stick()
	# Below the light-touch limit the careful pace is already slow: walk it in full.
	if move == Vector2.ZERO and _light(stick):
		return stick.normalized()
	return (move + stick).limit_length(1.0)


static func treads_lightly(settings: Dictionary) -> bool:
	return is_held(settings, "careful") or _light(left_stick())


static func light_touch() -> bool:
	return _light(left_stick())


static func _light(stick: Vector2) -> bool:
	return stick != Vector2.ZERO and stick.length() < LIGHT_TOUCH


static func left_stick() -> Vector2:
	return _deadzone(Vector2(float(_pad_axes.get(JOY_AXIS_LEFT_X, 0.0)), float(_pad_axes.get(JOY_AXIS_LEFT_Y, 0.0))))


static func look_input(at_eye := false) -> Vector2:
	var stick := _deadzone(Vector2(float(_pad_axes.get(JOY_AXIS_RIGHT_X, 0.0)), float(_pad_axes.get(JOY_AXIS_RIGHT_Y, 0.0))))
	# At an eyepiece the player stands still and the right thumb holds X.
	return left_stick() if at_eye and stick == Vector2.ZERO else stick


static func hud_help(settings: Dictionary) -> String:
	if last_device != "pad" and not has_custom_bindings(settings):
		return HUD_HELP_DEFAULT
	if last_device == "pad":
		return "LEFT STICK MOVE • A JUMP • L3 RUN • B DASH • D-PAD WEAPONS / HEAL / MAP • RT STRIKE • LT FROST • R3 PARRY • Y REPULSE • LB GRASP/HURL • X USE • BACK+RB KNOCK • BACK+X JOURNAL • START MENU"
	var l := func(action: String) -> String:
		return binding_label(binding(settings, action))
	return "%s%s%s%s • %s JUMP • %s RUN • %s TREAD • %s DASH • 1-4 WEAPONS • %s STRIKE • %s FROST • %s/%s PARRY • %s REPULSE • %s GRASP/HURL • %s USE • %s KNOCK • %s HEAL • %s MAP • %s JOURNAL • ESC MENU" % [
		l.call("forward"), l.call("left"), l.call("back"), l.call("right"),
		l.call("jump"), l.call("sprint"), l.call("careful"), l.call("dash"),
		l.call("attack"), l.call("frost"), l.call("parry"), l.call("parry_mouse"),
		l.call("repulse"), l.call("grasp"), l.call("use"), l.call("knock"),
		l.call("heal"), l.call("map"), l.call("journal"),
	]


static func reference_lines(settings: Dictionary) -> Array[String]:
	if last_device != "pad" and not has_custom_bindings(settings):
		var plain: Array[String] = []
		for line: String in REFERENCE_DEFAULT:
			plain.append(line)
		return plain
	if last_device == "pad":
		return [
			"LEFT STICK Move    •    L3 Run    •    B Dash    •    A Jump    •    D-PAD LEFT / RIGHT Weapons",
			"RT Attack    •    LT Frost    •    R3 Parry    •    Y Repulse    •    LB Grasp / Hurl    •    D-PAD UP Heal",
			"X Use    •    BACK+RB Knock    •    D-PAD DOWN Map    •    BACK+X Journal    •    BACK+Y Save / BACK+B Load",
		]
	var key := func(action: String) -> String:
		return binding_label(binding(settings, action))
	return [
		"%s%s%s%s Move    •    %s Run    •    %s Dash    •    %s Jump    •    1–4 Weapons" % [
			key.call("forward"), key.call("left"), key.call("back"), key.call("right"),
			key.call("sprint"), key.call("dash"), key.call("jump")],
		"%s Attack    •    %s Frost    •    %s / %s Parry    •    %s Repulse    •    %s Grasp / Hurl" % [
			key.call("attack"), key.call("frost"), key.call("parry_mouse"), key.call("parry"),
			key.call("repulse"), key.call("grasp")],
		"%s Use    •    %s Knock    •    %s Heal    •    %s Map    •    %s Journal    •    %s Save / %s Load" % [
			key.call("use"), key.call("knock"), key.call("heal"), key.call("map"),
			key.call("journal"), key.call("quicksave"), key.call("quickload")],
	]


static func tutorial_text(hint: int, settings: Dictionary, first_steps_text: Dictionary) -> String:
	if last_device != "pad" and not has_custom_bindings(settings):
		return str(first_steps_text[hint])
	var human := func(action: String) -> String:
		if last_device == "pad":
			return pad_label(action)
		var code := binding(settings, action)
		if code == -MOUSE_BUTTON_LEFT:
			return "LEFT MOUSE"
		if code == -MOUSE_BUTTON_RIGHT:
			return "RIGHT MOUSE"
		if code == -MOUSE_BUTTON_MIDDLE:
			return "MIDDLE MOUSE"
		return binding_label(code)
	if hint == 1:
		if last_device == "pad":
			return "LEFT STICK   WALK      RIGHT STICK   LOOK      %s   RUN" % pad_label("sprint")
		return "%s %s %s %s   WALK      MOUSE   LOOK      %s   RUN" % [
			human.call("forward"), human.call("left"), human.call("back"), human.call("right"), human.call("sprint")]
	if hint == 2:
		return "%s   SWING THE AXE" % human.call("attack")
	if hint == 4:
		return "%s   DASH ASIDE      %s   PARRY" % [human.call("dash"), human.call("parry")]
	if hint == 8:
		return "%s   DRINK FROM THE FLASK" % human.call("heal")
	if hint == 16:
		return "%s   FREEZE THEM WHERE THEY STAND" % human.call("frost")
	if hint == 32:
		return "%s   JUMP" % human.call("jump")
	return str(first_steps_text.get(hint, ""))
