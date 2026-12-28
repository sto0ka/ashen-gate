extends RefCounted

const Controls = preload("res://scripts/controls.gd")
const Saves = preload("res://scripts/save_system.gd")

## The controls, one at a time, in Chapter I: each is shown when it is first
## needed and never again once used. `taught` in the chapter state holds the bits.

const WALK := 1
const STRIKE := 2
const GUARD := 4
const DRINK := 8
const FROST := 16
const JUMP := 32
const ALL := 63
const TEXT := {
	WALK: "W A S D   WALK      MOUSE   LOOK      SHIFT   RUN",
	STRIKE: "LEFT MOUSE   SWING THE AXE",
	GUARD: "C   DASH ASIDE      X   PARRY",
	DRINK: "F   DRINK FROM THE FLASK",
	FROST: "RIGHT MOUSE   FREEZE THEM WHERE THEY STAND",
	JUMP: "SPACE   JUMP",
}
## These help but nobody has to use them, so they give up after a while.
const PATIENCE := 8.0
## Frost is needed further on, so that hint only rests for a while.
const FROST_REST := 45.0
const META := "first_steps"


static func default_state() -> Dictionary:
	return {"taught": 0}


static func build(game, root: Node3D, st: Dictionary) -> void:
	# A save from before this existed, or a chapter already well under way.
	if st.coldopen_done and not int(st.taught) & WALK:
		st.taught = ALL
	if int(st.taught) == ALL:
		return
	var label := Label.new()
	root.add_child(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", game.title_font)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color("ffe8b8"))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, .85))
	label.add_theme_constant_override("outline_size", 8)
	label.hide()
	root.set_meta(META, {"label": label, "start": Vector3.INF, "wait": 0.0, "shown": {}, "hp": game.hp})


static func step(game, root: Node3D, st: Dictionary, delta: float) -> void:
	if not root.has_meta(META):
		return
	var rt: Dictionary = root.get_meta(META)
	var label: Label = rt.label
	label.hide()
	if game.hp <= 0 or game.pause_menu.visible or game.journal_panel.visible or game.map_overlay.visible \
			or game.story_director.is_transitioning():
		return
	_learn(game, rt, st)
	rt.frost_rest = maxf(0.0, float(rt.get("frost_rest", 0.0)) - delta)
	var hint := _wanted(game, rt, st)
	if hint == 0:
		return
	rt.shown[hint] = float(rt.shown.get(hint, 0.0)) + delta
	if hint == FROST and rt.shown[hint] > PATIENCE:
		rt.shown[hint] = 0.0
		rt.frost_rest = FROST_REST
		return
	if hint in [GUARD, JUMP] and rt.shown[hint] > PATIENCE:
		st.taught = int(st.taught) | hint
		return
	var view: Vector2 = game.get_viewport().get_visible_rect().size
	label.position = Vector2(0, view.y * .5 + 76)
	label.size.x = view.x
	var shown := Controls.tutorial_text(hint, game.settings, TEXT)
	var scale := Saves.text_scale(game.settings)
	if shown != str(rt.get("text", "")) or not is_equal_approx(scale, float(rt.get("scale", -1.0))):
		rt["text"] = shown
		rt["scale"] = scale
		label.text = shown
		_fit_hint(label, shown, scale, view.x)
	var room: float = game.narrative.subtitle_top() - label.get_line_height() - 6.0
	if room < label.position.y:
		# Above the subtitle there is space for one of the two, and the prompt is about now.
		if not game.labels.prompt.text.is_empty():
			return
		label.position.y = room
	label.show()


static func _fit_hint(label: Label, text: String, scale: float, view_width: float) -> void:
	var size := roundi(22.0 * scale)
	if scale > 1.0:
		var font := label.get_theme_font("font")
		var room := maxf(240.0, view_width - 80.0)
		while size > 22 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
			size -= 1
	label.add_theme_font_size_override("font_size", size)


## Whatever the player does unprompted, they already know.
static func _learn(game, rt: Dictionary, st: Dictionary) -> void:
	var known := int(st.taught)
	# The click on "Begin" also swings the axe, so a swing before the first step doesn't count.
	if game.swing_time > 0.0 and known & WALK:
		known |= STRIKE
	if game.dash_time > 0.0 or game.parry_active_timer > 0.0:
		known |= GUARD
	if game.heal_anim_time > 0.0:
		known |= DRINK
	if game.offhand_cooldown > 0.0:
		known |= FROST
	if known & WALK and game.jump_buffer > 0.0:
		known |= JUMP
	var p: Vector3 = game.player.global_position
	if rt.start == Vector3.INF:
		rt.start = p
	elif Vector2(p.x - rt.start.x, p.z - rt.start.z).length() > 4.0:
		known |= WALK
	st.taught = known


static func _wanted(game, rt: Dictionary, st: Dictionary) -> int:
	var known := int(st.taught)
	if not known & DRINK and game.flasks > 0 and game.hp <= game.max_hp * .55:
		return DRINK
	if st.fractured:
		var near := _nearest(game)
		if near < 7.0 and not known & STRIKE:
			return STRIKE
		if near < 7.0 and not known & GUARD and game.hp < rt.hp:
			return GUARD
		if near > 4.0 and near < 14.0 and known & STRIKE and not known & FROST and game.mana >= 10 and float(rt.get("frost_rest", 0.0)) <= 0.0:
			return FROST
	if not known & WALK:
		return WALK
	return JUMP if not known & JUMP and not st.fractured else 0


## Distance to the closest thing that can be seen and wants to hurt him.
static func _nearest(game) -> float:
	var best := INF
	var eye: Vector3 = game.camera.global_position
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for enemy in game.enemies:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_visible_in_tree() \
				or int(enemy.get_meta("hp", 0)) <= 0:
			continue
		var chest: Vector3 = enemy.global_position + Vector3.UP
		var distance := eye.distance_to(chest)
		if distance >= minf(best, 14.0):
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, chest, 1, [game.player.get_rid(), enemy.get_rid()])
		if space.intersect_ray(ray).is_empty():
			best = distance
	return best
