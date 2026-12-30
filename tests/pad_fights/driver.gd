extends RefCounted
## A short fight, starting at the door. Only the harness knows who's still alive.
## All decisions use copies of what was on screen a quarter of a second ago.
const Pad = preload("res://scripts/controls.gd")
const HZ := 60
const SAMPLE := 3
const DELAY := 15
const RATE := .0022 * Pad.STICK_LOOK_RATE
const FAST := 3.5

var g
var rng := RandomNumberGenerator.new()
var frames := 0
var history: Array[Dictionary] = []
var error := Vector2.ZERO
var sweep := 1.0
var left_free := 0
var right_free := 0
var next_press := 0
var next_spell := 0
var last_warning := ""
var warned_at := 0
var searching := 0
var turning := 0
var presses := {}
## A beginner: half a second behind, shakier, half as many presses, most parries missed.
var clumsy := false


func _init(game, trial: int, fast: bool) -> void:
	g = game
	rng.seed = trial
	# Both paths use the real input handler. Only the comparison has extra
	# travel per tick, equivalent to a fast mouse swipe (~574 degrees/s).
	g.settings.pad_sens = FAST if fast else 1.0
	sweep = -1.0 if rng.randf() < .5 else 1.0


func _axis(axis: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	g.get_viewport().push_input(event, true)


func _sticks(walk: Vector2, look: Vector2) -> void:
	_axis(JOY_AXIS_LEFT_X, walk.x)
	_axis(JOY_AXIS_LEFT_Y, walk.y)
	_axis(JOY_AXIS_RIGHT_X, look.x)
	_axis(JOY_AXIS_RIGHT_Y, look.y)


func release() -> void:
	_sticks(Vector2.ZERO, Vector2.ZERO)
	g.settings.pad_sens = 1.0


func _tap(button: int) -> void:
	presses[button] = presses.get(button, 0) + 1
	next_press = frames + (24 if clumsy else 9)
	for down: bool in [true, false]:
		if button in [Pad.RT, Pad.LT]:
			_axis(JOY_AXIS_TRIGGER_RIGHT if button == Pad.RT else JOY_AXIS_TRIGGER_LEFT, float(down))
		else:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			event.pressed = down
			g.get_viewport().push_input(event, true)


func _seen(point: Vector3, enemy: CharacterBody3D) -> bool:
	if not g.camera.is_position_in_frustum(point):
		return false
	var query := PhysicsRayQueryParameters3D.create(g.camera.global_position, point,
		g.LAYER_WORLD | g.LAYER_PUSHABLE | g.LAYER_ENEMY | g.LAYER_TARGET)
	var hit: Dictionary = g.player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == enemy


func _observe() -> Dictionary:
	var view := {"hp": g.hp, "mana": g.mana, "flasks": g.flasks, "near": 0}
	if not OS.has_environment("BLIND"):
		view.struck = g.hurt_sides.blows.map(func(blow: Dictionary) -> float: return g.hurt_sides.side(blow.from))
	var nearest := 24.0
	for e: CharacterBody3D in g.enemies:
		if not e.is_visible_in_tree():
			continue
		var point := e.global_position + Vector3.UP * (1.7 if e.get_meta("boss") else 1.1)
		var distance: float = g.camera.global_position.distance_to(point)
		if distance > 24.0 or not _seen(point, e):
			continue
		if distance < 5.0:
			view.near += 1
		if distance >= nearest:
			continue
		nearest = distance
		view.point = point
		view.kind = e.get_meta("kind")
		view.lord = e.get_meta("env_only", false)
		view.cue = ""
		for key: String in ["warning", "duel_warn", "witness_warn"]:
			if e.has_meta(key) and e.get_meta(key).is_visible_in_tree():
				view.cue = str(e.get_instance_id())
				break
	return view


func step() -> void:
	frames += 1
	if frames % SAMPLE != 1:
		return
	history.append(_observe())
	if frames <= (DELAY * 2 if clumsy else DELAY):
		return
	if frames % 24 == DELAY + 1:
		error = Vector2.from_angle(rng.randf_range(-PI, PI)) * deg_to_rad(rng.randf_range(2, 4) * (2.0 if clumsy else 1.0))
	_respond(history.pop_front())


func _respond(view: Dictionary) -> void:
	var walk := Vector2.ZERO
	var turn := Vector2(sweep * deg_to_rad(220) * SAMPLE / HZ, g.pitch * .25)
	var action := -1
	# The red mark says somebody is behind: turn there first, unless one is in reach ahead.
	var behind: Array = view.get("struck", [])
	if not behind.is_empty() and (not view.has("point") or view.point.distance_to(g.camera.global_position) > 4.5):
		view.erase("point")
		sweep = signf(behind.back())
	if view.has("point"):
		var to: Vector3 = view.point - g.camera.global_position
		var yaw := angle_difference(atan2(-to.x, -to.z), g.player.rotation.y)
		var pitch: float = g.pitch - asin(to.normalized().y)
		turn = Vector2(yaw, pitch) + error
		var distance := Vector2(to.x, to.z).length()
		if absf(yaw) > .35:
			sweep = signf(yaw)
		if absf(yaw) < .8 and distance > 2.65 and not view.lord:
			walk.y = -1.0 if distance > 5 else -.5
		if view.cue != last_warning:
			last_warning = view.cue
			warned_at = frames
		if frames >= next_press:
			action = _choose(view, distance, turn.length())
		if action == JOY_BUTTON_B:
			walk = Vector2.RIGHT
	else:
		last_warning = ""
		searching += SAMPLE
	if frames >= next_press and view.hp <= 55 and view.flasks > 0 and action == -1:
		action = JOY_BUTTON_DPAD_UP
	# Take the thumb off its stick to tap a face button or the D-pad.
	if action in [JOY_BUTTON_Y, JOY_BUTTON_B]:
		right_free = frames + 9
	if action in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		left_free = frames + 9
	var travel: float = RATE * g.settings.pad_sens * SAMPLE / HZ
	var look := Vector2.ZERO
	if frames >= right_free and turn.length() > .012:
		var strength := minf(1.0, turn.length() / travel)
		look = turn.normalized() * lerpf(Pad.STICK_DEADZONE, 1.0, strength)
		if strength == 1.0:
			turning += SAMPLE
	_sticks(walk if frames >= left_free else Vector2.ZERO, look)
	if action != -1:
		_tap(action)


func _choose(view: Dictionary, distance: float, angle: float) -> int:
	var warning: bool = view.cue != ""
	if view.lord:
		return JOY_BUTTON_B if warning and g.dash_cooldown <= 0 else -1
	var witness: bool = view.kind == "isle_witness"
	if warning and distance < 5 and g.parry_cooldown <= 0:
		# Give the long wind-ups an extra beat. No reading attack timers.
		var wait_ticks := 6 if witness or view.kind in ["executioner", "briar_knight", "colossus"] else 0
		if frames - warned_at >= wait_ticks:
			if not clumsy or rng.randf() < .06:  # asked several times during one warning
				return JOY_BUTTON_RIGHT_STICK
	if witness:
		return -1
	if view.hp <= 55 and view.flasks > 0:
		return JOY_BUTTON_DPAD_UP
	if angle > .6:
		return -1
	if view.near >= 2 and view.mana >= 15 and frames >= next_spell:
		next_spell = frames + 90
		return JOY_BUTTON_Y
	if g.mode == 3:
		if distance < 4 or view.mana < 12:
			return JOY_BUTTON_DPAD_RIGHT
		if angle < .14 and g.cooldown <= 0:
			return Pad.RT
	elif distance < 3.9 and g.cooldown <= 0:
		return Pad.RT
	elif angle < .14 and distance < 18 and view.mana >= 10:
		if g.has_voltaic and distance > 6 and view.mana >= 12:
			return JOY_BUTTON_DPAD_LEFT
		if frames >= next_spell:
			next_spell = frames + 45
			return Pad.LT
	return -1
