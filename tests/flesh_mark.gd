extends SceneTree

## Chapter XIV, the turnable plate on the Mother Valve (flesh_mark.gd), through
## the real assembled chapter with real key events:
##   - the shared error mark on the hidden face, its overshoot and the fingers;
##   - prompt separation from the Core's valve station, walks and capsule sweeps;
##   - turning the plate, the Tender's one line, the hold and its interrupts;
##   - the one missed breath (valve leaflets and the plate's tell-tale);
##   - save and reload at found and held, old saves, no repeated text;
##   - house_choice keep / burn / unknown, trial_cut on / off, trial_read, mute.
##
##   TEST_TIMEOUT=170s nice -n 10 ./run-tests.sh tests/flesh_mark.gd

const L = preload("res://scripts/level_builder.gd")
const F = preload("res://scripts/chapters/chapter_14_flesh.gd")
const Core = preload("res://scripts/chapters/flesh_core.gd")
const Mark = preload("res://scripts/chapters/flesh_mark.gd")
const Trial = preload("res://scripts/chapters/house_trial_cut.gd")

const DT := 1.0 / 60.0
const CH := "ch14_flesh"

var game
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		printerr("FLESH MARK TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures.append(what)
		printerr("FAIL: ", what)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _st() -> Dictionary:
	return game._state()


func _rt() -> Dictionary:
	return Mark.runtime(game)


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = down
	game._input(ev)


func _ticks(n: int = 1) -> void:
	for _i in n:
		game._update_puzzles(DT)


func _tap_e() -> void:
	_key(KEY_E, true)
	_key(KEY_E, false)
	_ticks(1)


func _prompt_at(at: Vector3) -> String:
	_place(at)
	_ticks(1)
	game._update_prompt()
	return str(game.labels.prompt.text)


func _place(at: Vector3) -> void:
	game.player.global_position = Vector3(at.x, 0.08, at.z)
	game.player.velocity = Vector3.ZERO


func _walk(to: Vector3) -> bool:
	var body: CharacterBody3D = game.player
	for _i in 700:
		var d := Vector3(to.x - body.global_position.x, 0, to.z - body.global_position.z)
		if d.length() < 0.2:
			body.velocity = Vector3.ZERO
			return true
		body.velocity = d.normalized() * 8.5 + Vector3.UP * maxf(-8.0, body.velocity.y - 0.3)
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO
	_check(false, "walk to %s stopped at %s" % [str(to), str(body.global_position)])
	return false


func _can_walk(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.4
	s.height = 1.7
	q.shape = s
	q.transform = Transform3D(Basis(), from)
	q.motion = to - from
	q.collision_mask = L.LAYER_WORLD
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= 1.0


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.get("id", "")) == id:
			return str(j.get("body", ""))
	return ""


func _said(rt: Dictionary) -> Array:
	var out: Array = []
	for s: Array in rt.get("said", []):
		out.append(str(s[0]) + ": " + str(s[1]))
	return out


func _said_text(rt: Dictionary) -> String:
	return "\n".join(_said(rt))


func _said_count(rt: Dictionary, who: String, needle: String) -> int:
	var n := 0
	for s: Array in rt.get("said", []):
		if str(s[0]) == who and str(s[1]).contains(needle):
			n += 1
	return n


func _visible_strokes(mark: Node) -> Array:
	var shown: Array = []
	for n: String in ["stroke_1", "stroke_2", "stroke_3", "stroke_3_hook"]:
		var node: Node3D = mark.get_node_or_null(n) as Node3D
		if is_instance_valid(node) and node.visible:
			shown.append(n)
	return shown


func _has_solid(center: Vector3, radius: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = 0.8
	q.shape = s
	q.transform = Transform3D(Basis(), center)
	q.collision_mask = L.LAYER_WORLD
	return not game.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()


func _load(ch12: Dictionary, ch14: Dictionary = {}, heart := "") -> void:
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.level_states["ch12_house"] = ch12.duplicate(true)
	game.level_states["ch13_iron"] = {"engine_choice": "ride", "engine_done": true}
	var st14 := {"lung_done": true, "loom_done": true}
	st14.merge(ch14.duplicate(true), true)
	game.level_states[CH] = st14
	game.journal_entries.clear()
	game.story_flags.clear()
	game._load_chapter(CH, true, false)
	await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.hp = game.max_hp
	_ticks(1)


# =============================================================================
# Plate, mark and readability
# =============================================================================

func _geometry_checks(expected_mirror: bool, tag: String) -> void:
	var rt := _rt()
	_check(not rt.is_empty(), "%s: mark runtime missing" % tag)
	if rt.is_empty():
		return
	var mark: Node3D = rt.mark
	_check(is_instance_valid(mark), "%s: error mark missing" % tag)
	_check(mark.get_meta("mirrored", not expected_mirror) == expected_mirror, "%s: mark mirroring wrong" % tag)
	_check(_visible_strokes(mark).size() == 4, "%s: mark should show all four strokes" % tag)
	var bounds := AABB()
	var first := true
	for group: String in ["stroke_1", "stroke_2", "stroke_3", "stroke_3_hook"]:
		var g := mark.get_node_or_null(group) as Node3D
		_check(is_instance_valid(g), "%s: error mark missing group %s" % [tag, group])
		if not is_instance_valid(g):
			continue
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = mark.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb()
			if first:
				bounds = box
				first = false
			else:
				bounds = bounds.merge(box)
	_check(bounds.size.x >= 0.5 and bounds.size.y >= 0.45, "%s: mark too small to read: %s" % [tag, str(bounds.size)])
	_check(absf(bounds.get_center().x) < 0.04, "%s: mark not centred on the plate face" % tag)
	var tip: Vector2 = rt.tip
	_check(tip.is_equal_approx(Trial.overshoot_tip(expected_mirror, Mark.GLYPH_SIZE)), "%s: finger target is not the overshoot tip" % tag)
	_check(tip.x > 0.2 if not expected_mirror else tip.x < -0.2, "%s: overshoot side wrong" % tag)
	# Fingers sit on the overshoot in the mark's own plane.
	var finger: Node3D = rt.finger
	_check(is_instance_valid(finger) and finger.get_parent() == mark, "%s: fingers missing from the mark" % tag)
	_check(finger.find_children("*", "MeshInstance3D", true, false).size() >= 2, "%s: fingers need fingers, not one stump" % tag)
	_check(absf(finger.position.x - tip.x) < 0.001 and absf(finger.position.y - tip.y) < 0.001, "%s: fingers not at the overshoot" % tag)
	# Nothing of ours emits or burns out; all sits on the valve flank.
	var holder: Node3D = rt.holder
	for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		var mat: Variant = mi.material_override
		if mat is StandardMaterial3D:
			_check(not (mat as StandardMaterial3D).emission_enabled, "%s: %s emits light" % [tag, str(mi.name)])
		if finger.is_ancestor_of(mi):
			# His own arm reaches in from the room. It is hidden until he does.
			_check(not mi.is_visible_in_tree(), "%s: his arm shows before he reaches" % tag)
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		_check(box.position.x > 12.4 and box.end.x < 13.3 and box.position.y > 0.3 and box.end.y < 1.6 and box.position.z > -36.9 and box.end.z < -35.0,
			"%s: %s escapes the valve flank: %s" % [tag, str(mi.get_parent().name), str(box)])
	_check(Vector2(Mark.PLATE_USE.x - Core.VALVE_USE.x, Mark.PLATE_USE.z - Core.VALVE_USE.z).length() > Mark.REACH + Core.REACH,
		"plate prompt overlaps the valve prompt")
	_check(not _has_solid(Mark.PLATE_USE + Vector3.UP * 0.9, 0.35), "%s: no room to stand at the plate" % tag)


func _check_plate_facing(turned: bool, tag: String) -> void:
	var rt := _rt()
	var plate: Node3D = rt.plate
	var want := PI if turned else 0.0
	_check(absf(float(plate.rotation.y) - want) < 0.02, "%s: plate should be at %.2f, got %.2f" % [tag, want, float(plate.rotation.y)])
	var mark: Node3D = rt.mark
	var face_x: float = mark.global_transform.basis.z.x
	_check(face_x < -0.95 if turned else face_x > 0.95, "%s: mark faces the wrong way (%.2f)" % [tag, face_x])


func _check_finger_at_tip(tag: String) -> void:
	var rt := _rt()
	var mark: Node3D = rt.mark
	var finger: Node3D = rt.finger
	var tip: Vector2 = rt.tip
	var local: Vector3 = mark.global_transform.affine_inverse() * finger.global_position
	_check(absf(local.x - tip.x) < 0.01 and absf(local.y - tip.y) < 0.01, "%s: fingers not on the overshoot tip (%s vs %s)" % [tag, str(local), str(tip)])


# =============================================================================
# Main route
# =============================================================================

func _run() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 32
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _frames(4)
	game.set_physics_process(false)
	game.set_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)

	# Flat defaults on ch14_flesh; old saves gain them.
	var def: Dictionary = F.default_state()
	_check(def.has("mark_found") and def.mark_found is bool and def.mark_found == false, "default mark_found missing")
	_check(def.has("mark_held") and def.mark_held is bool and def.mark_held == false, "default mark_held missing")

	# =========================================================================
	# PASS 1: keep + trial_cut + trial_read. Walk the real Core, read the valve,
	#         turn the plate, hold through interrupts, miss one breath, reload.
	# =========================================================================
	await _load({"house_choice": "keep", "trial_cut": true, "trial_read": true})
	_check(_st().get("mark_found") == false and _st().get("mark_held") == false, "mark flags should start false")
	var rt := _rt()
	_check(not rt.is_empty(), "mark runtime missing from root meta")
	_check(Mark.hold_time(game) == Mark.HOLD_KNOWING, "a knowing hand should have the shorter hold")
	_geometry_checks(false, "keep")
	_check_plate_facing(false, "keep closed")
	_check(_prompt_at(Mark.PLATE_USE) == "", "plate should stay silent before the Tender")
	_check(not (rt.finger as Node3D).visible, "fingers should rest before the plate is turned")

	# Walk the real route: entry to the plate, plate to the valve station.
	_place(Core.ENTRY)
	await _frames(2)
	_check(_can_walk(Vector3(0, 0.95, -18.0), Vector3(9.5, 0.95, -35.2)), "route from the Core entry toward the plate is blocked")
	_check(_can_walk(Vector3(9.5, 0.95, -35.2), Mark.PLATE_USE + Vector3(0, 0.95, 0)), "route to the plate stance is blocked")
	_check(_can_walk(Mark.PLATE_USE + Vector3(0, 0.95, 0), Core.VALVE_USE + Vector3(0, 0.95, 0)), "route from the plate to the valve is blocked")
	_check(await _walk(Mark.PLATE_USE), "could not walk from the Core entry to the plate")
	_check(Vector2(game.player.position.x - Mark.PLATE_USE.x, game.player.position.z - Mark.PLATE_USE.z).length() < 0.4, "did not arrive at the plate")
	_check(await _walk(Core.VALVE_USE), "could not walk from the plate to the valve station")
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "THE MOTHER VALVE  •  THE TENDER FIRST", "valve prompt hidden near the plate: " + str(game.labels.prompt.text))

	# Meet the Tender: she says nothing about the mark yet.
	_check(await _walk(Core.TENDER_USE), "could not walk to the Tender")
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] SPEAK WITH THE TENDER", "Tender prompt missing")
	_tap_e()
	_check(bool(_st().core_tender), "Tender not met")
	_check(_said_text(Core.runtime(game)).contains("Varrow's apprentice"), "existing Tender lines missing")
	_check(_said_count(rt, "THE TENDER", "thumb") == 0, "Tender spoke of the mark before it was touched")

	# The existing valve read still works on the outbreath.
	_place(Core.VALVE_USE)
	_st().pulse = 0.75
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("READ THE MOTHER VALVE"), "valve read prompt missing: " + str(game.labels.prompt.text))
	_tap_e()
	_check(bool(_st().core_valve), "existing valve read failed")
	_check(_journal("core_valve").contains("Twenty to seven") and _journal("core_valve").contains("ONE APPRENTICE, TO FOLLOW"), "keep route delivery note lost")
	_check(not bool(_st().mark_found) and not bool(_st().mark_held), "reading the valve touched the mark")
	# Off the beat the valve is shut; between the two stations neither prompts.
	_st().pulse = 0.25
	Core.runtime(game).beat_t = -100.0
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("HEAR THE ASSESSOR"), "valve prompt lost after reading: " + str(game.labels.prompt.text))
	_check(_prompt_at(Vector3(11.8, 0, -37.45)) == "", "a prompt leaked between the valve and the plate")
	_place(Core.VALVE_USE)
	_st().pulse = 0.6
	Core.runtime(game).beat_t = Core.runtime(game).time
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("HEAR THE ASSESSOR"), "valve follow-up prompt replaced: " + str(game.labels.prompt.text))

	# Walk to the plate and turn it.
	_check(await _walk(Mark.PLATE_USE), "could not walk back to the plate")
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] TURN THE PLATE", "plate prompt missing: " + str(game.labels.prompt.text))
	_check(_prompt_at(Core.VALVE_USE).contains("HEAR THE ASSESSOR"), "valve prompt hidden while at the valve")
	_check(await _walk(Mark.PLATE_USE), "could not return to the plate")
	_tap_e()
	_check(bool(_st().mark_found) and typeof(_st().mark_found) == TYPE_BOOL, "turning the plate should set mark_found")
	_check(_said_count(rt, "THE TENDER", "thumb") == 1, "Tender should answer the touched mark once")
	_check(_journal("flesh_mark_held") == "" and not ("flesh_mark_held" in game.story_flags), "journal named the mark before it was held")
	_ticks(40)
	_check_plate_facing(true, "keep turned")
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ HOLD E ] SET YOUR FINGERS TO THE SLIP", "hold prompt missing: " + str(game.labels.prompt.text))
	# Repeat presses change nothing and do not repeat her line.
	var jc0: int = game.journal_entries.size()
	_tap_e()
	_tap_e()
	_check(_said_count(rt, "THE TENDER", "thumb") == 1, "Tender repeated her line")
	_check(game.journal_entries.size() == jc0, "extra presses wrote journals")
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ HOLD E ] SET YOUR FINGERS TO THE SLIP", "hold prompt lost after extra presses: " + str(game.labels.prompt.text))

	# Interrupts: a tap, releasing, leaving and dying cancel; the breath does not.
	_key(KEY_E, true)
	_ticks(2)
	_key(KEY_E, false)
	_ticks(2)
	_check(not bool(_st().mark_held) and not bool(_rt().arm) and float(_rt().hold) == 0.0, "a tap held the slip")
	_key(KEY_E, true)
	_ticks(40)
	_check(not bool(_st().mark_held) and bool(_rt().arm), "the slip committed before the hold finished")
	_check((_rt().finger as Node3D).visible, "fingers should show while holding")
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("HOLDING") and str(game.labels.prompt.text).contains("LET GO"), "holding prompt missing: " + str(game.labels.prompt.text))
	_key(KEY_E, false)
	_ticks(2)
	_check(not bool(_st().mark_held) and not bool(_rt().arm) and float(_rt().hold) == 0.0, "releasing should cancel the hold")
	_check(not (_rt().finger as Node3D).visible, "fingers should leave when the hold is let go")
	# The breath turning over mid-hold is not an interruption.
	_key(KEY_E, true)
	_st().pulse = 0.3
	Core.runtime(game).beat_t = -100.0
	_ticks(30)
	_st().pulse = 0.75
	Core.runtime(game).beat_t = Core.runtime(game).time
	_ticks(30)
	_check(bool(_rt().arm) and float(_rt().hold) > 0.5 and not bool(_st().mark_held), "the breath cancelled the hold")
	# Leaving cancels.
	_place(Mark.PLATE_USE + Vector3(0, 0, 3.0))
	_ticks(2)
	_check(not bool(_rt().arm) and float(_rt().hold) == 0.0 and not bool(_st().mark_held), "leaving should cancel the hold")
	_key(KEY_E, false)
	# Dying cancels.
	_place(Mark.PLATE_USE)
	_key(KEY_E, true)
	_ticks(30)
	game.hp = 0
	_ticks(2)
	_check(not bool(_rt().arm) and float(_rt().hold) == 0.0 and not bool(_st().mark_held), "dying should cancel the hold")
	_key(KEY_E, false)
	game.hp = game.max_hp
	_place(Mark.PLATE_USE)
	_ticks(2)

	# Save mid-way (found, not held): the plate stays turned and no line repeats.
	game._save_game()
	game._load_game(false)
	await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.hp = game.max_hp
	rt = _rt()
	_check(bool(_st().mark_found) and not bool(_st().mark_held), "reload lost mark_found")
	_check(not rt.is_empty() and _said(rt).is_empty(), "reload repeated the Tender's line")
	_check_plate_facing(true, "reload found")
	_check(absf(float((_rt().plate as Node3D).rotation.y) - PI) < 0.02, "reloaded plate did not stay turned")
	_place(Mark.PLATE_USE)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ HOLD E ] SET YOUR FINGERS TO THE SLIP", "hold prompt lost after reload: " + str(game.labels.prompt.text))

	# The real hold: a knowing hand holds a shorter time.
	var jc: int = game.journal_entries.size()
	_key(KEY_E, true)
	_ticks(60)
	_check(not bool(_st().mark_held), "the knowing hand should still need its full short hold")
	_ticks(16)
	_check(bool(_st().mark_held) and typeof(_st().mark_held) == TYPE_BOOL, "holding E on the slip should set mark_held")
	_key(KEY_E, false)
	_ticks(1)
	_check(not bool(_rt().arm) and float(_rt().hold) == 0.0, "hold should clear on commit")
	_check((_rt().finger as Node3D).visible, "fingers should stay planted after the hold")
	_check_finger_at_tip("keep held")
	# He can take his hand away early; the valve still finishes the breath.
	_place(Mark.PLATE_USE + Vector3(-2.0, 0.0, 0.0))
	_ticks(1)
	_check(not (_rt().finger as Node3D).visible, "his hand stayed on the plate after he walked off")
	_check(float(Core.runtime(game).missed) > 0.0, "walking off cut the missed breath short")
	_place(Mark.PLATE_USE)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "THE SLIP  •  THE VALVE KNOWS YOUR HAND", "held prompt wrong: " + str(game.labels.prompt.text))
	var body := _journal("flesh_mark_held")
	_check(body.contains("hidden face") and body.contains("My hand made it on the study bench"), "keep journal missing the slip or the knowing hand")
	_check(body.contains("delivery note") and body.contains("ONE APPRENTICE, TO FOLLOW"), "keep journal lost the delivery note")
	_check(not body.contains("rubbing") and not body.contains("socket"), "keep journal must not add burn evidence")
	_check(not body.contains("—") and not body.contains("–"), "mark journal has a dash")
	_check(game.journal_entries.size() == jc + 1, "mark hold should add exactly one journal")
	_check(_said_text(_rt()).contains("CAELEN: My slip, from the study bench"), "Caelen should recognise his own slip")
	_check(_said_count(_rt(), "THE TENDER", "thumb") == 0, "Tender should not repeat after reload or the hold")

	# One missed breath: tell-tale and valve stay open through the inhale, then close.
	var crt: Dictionary = Core.runtime(game)
	_check(float(crt.get("missed", 0.0)) > 7.0, "missed breath did not start")
	_st().pulse = 0.3
	crt.beat_t = -100.0
	_ticks(1)
	var leaves: Array = _rt().tell_leaves
	_check(absf(float((leaves[0] as Node3D).rotation.z)) > 0.6, "plate tell-tale should hold open through the missed breath")
	_check(absf(float((Core.runtime(game).leaflets[0] as Node3D).rotation.z)) > 0.6, "Mother Valve should hold open through the missed breath")
	_check(Core.valve_open(_st(), Core.runtime(game)), "the held valve should read open through the missed breath")
	for _i in 250:
		_st().pulse = 0.3
		Core.runtime(game).beat_t = -100.0
		game._update_puzzles(DT)
	_check(float(Core.runtime(game).missed) > 0.0, "missed breath ended too early")
	_place(Mark.PLATE_USE)
	for _i in 261:
		_st().pulse = 0.3
		Core.runtime(game).beat_t = -100.0
		game._update_puzzles(DT)
	_check(float(Core.runtime(game).missed) == 0.0, "missed breath should last one breath only")
	_ticks(1)
	_check(not (_rt().finger as Node3D).visible, "his hand should let go once the breath is over")
	_st().pulse = 0.3
	Core.runtime(game).beat_t = -100.0
	_ticks(1)
	_check(absf(float((_rt().tell_leaves[0] as Node3D).rotation.z)) < 0.01, "plate tell-tale should close after the missed breath")
	_check(absf(float((Core.runtime(game).leaflets[0] as Node3D).rotation.z)) < 0.01, "Mother Valve should shut again after the missed breath")

	# Extra presses after the hold do nothing.
	var jc2: int = game.journal_entries.size()
	var fc2: int = game.story_flags.size()
	var said2: int = (_rt().said as Array).size()
	_tap_e()
	_tap_e()
	_check(game.journal_entries.size() == jc2 and game.story_flags.size() == fc2 and (_rt().said as Array).size() == said2, "presses after the hold repeated text")
	var jj: Dictionary = JSON.parse_string(JSON.stringify(_st()))
	_check(jj.get("mark_found") == true and jj.get("mark_held") == true, "mark state not JSON safe")
	_check(not (jj.get("story_world", {}) as Dictionary).has("mark_held"), "mark_held must stay flat")

	# Reload at held: same picture, no repeated text, no second missed breath.
	game._save_game()
	game._load_game(false)
	await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.hp = game.max_hp
	rt = _rt()
	_check(bool(_st().mark_found) and bool(_st().mark_held), "reload lost the held state")
	_check(not rt.is_empty() and _said(rt).is_empty(), "reload repeated the held line")
	_check_plate_facing(true, "reload held")
	_check(not (rt.finger as Node3D).visible, "a reload should not leave his hand on the plate")
	_check(float(Core.runtime(game).missed) == 0.0, "reload replayed the missed breath")
	_check(_journal("flesh_mark_held").contains("My hand made it on the study bench"), "reload lost the mark journal")
	_place(Mark.PLATE_USE)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "THE SLIP  •  THE VALVE KNOWS YOUR HAND", "reloaded held prompt wrong")
	_check("flesh_mark_held" in game.story_flags, "reload lost the story flag")
	_check(_prompt_at(Core.VALVE_USE).contains("HEAR THE ASSESSOR") or _prompt_at(Core.VALVE_USE).contains("THE MOTHER VALVE"), "valve prompt lost after the mark beat")

	# =========================================================================
	# PASS 2: burn + no trial cut. Mirrored rubbing and socket, longer hold,
	#         neutral line, existing socket text preserved, shape alone for none.
	# =========================================================================
	await _load({"house_choice": "burn", "trial_cut": false, "trial_read": false})
	rt = _rt()
	_check(Mark.mirrored_for(game), "burned house should mirror the rubbing")
	_check(Mark.hold_time(game) == Mark.HOLD_BASE, "an unknowing hand should need the longer hold")
	_geometry_checks(true, "burn")
	_place(Mark.PLATE_USE)
	_st().pulse = 0.75
	_ticks(1)
	_check(str(_prompt_at(Mark.PLATE_USE)) == "", "plate active before the Tender in the burn pass")
	_place(Core.TENDER_USE)
	_tap_e()
	_check(bool(_st().core_tender), "burn pass Tender not met")
	_place(Core.VALVE_USE)
	_st().pulse = 0.75
	_ticks(1)
	_tap_e()
	_check(bool(_st().core_valve) and _journal("core_valve").contains("socket in the plate"), "burn route socket text lost")
	_place(Mark.PLATE_USE)
	_ticks(1)
	var socket: Variant = rt.get("socket")
	_check(socket is Node3D and is_instance_valid(socket), "burn hidden face should show the matching socket")
	_check(rt.holder.find_child("mark_rubbing", true, false) is Node3D, "burn hidden face should show the rubbing")
	_tap_e()
	_check(bool(_st().mark_found), "burn plate did not turn")
	_ticks(40)
	_check_plate_facing(true, "burn turned")
	# The longer hold: 60 ticks is not enough, 150 is.
	_key(KEY_E, true)
	_ticks(60)
	_check(not bool(_st().mark_held), "burn hold committed too soon")
	_ticks(100)
	_check(bool(_st().mark_held), "burn hold did not commit")
	_key(KEY_E, false)
	_ticks(1)
	_check_finger_at_tip("burn held")
	var bbody := _journal("flesh_mark_held")
	_check(bbody.contains("charcoal rubbing") and bbody.contains("socket for the watch movement"), "burn journal missing rubbing or socket")
	_check(not bbody.contains("delivery note") and not bbody.contains("My hand made it") and not bbody.contains("study bench"), "burn journal must not invent a keeping or a cut")
	_check(not bbody.contains("—") and not bbody.contains("–"), "burn journal has a dash")
	var bsaid := _said_text(_rt())
	_check(bsaid.contains("CAELEN: The valve missed a breath") and not bsaid.contains("My slip"), "burn line should not claim a cut: " + bsaid)

	# Neither known (old save without house_choice or trial flags): shape stands alone.
	await _load({})
	rt = _rt()
	_check(not Mark.mirrored_for(game) and Mark.hold_time(game) == Mark.HOLD_BASE, "unknown house should be unmirrored with the longer hold")
	_geometry_checks(false, "unknown")
	_check(rt.get("socket") == null and rt.holder.find_child("mark_rubbing", true, false) == null, "unknown route should add no socket or rubbing")
	_place(Core.TENDER_USE)
	_tap_e()
	_place(Mark.PLATE_USE)
	_ticks(1)
	_tap_e()
	_ticks(40)
	_key(KEY_E, true)
	_ticks(150)
	_key(KEY_E, false)
	_ticks(1)
	_check(bool(_st().mark_held), "unknown route hold failed")
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "THE SLIP  •  THE VALVE MISSED A BREATH", "the prompt claims a hand he never put to it: " + str(game.labels.prompt.text))
	var ubody := _journal("flesh_mark_held")
	_check(ubody.contains("hidden face") and not ubody.contains("delivery note") and not ubody.contains("rubbing") and not ubody.contains("socket"), "unknown journal should stand alone")
	_check(not ubody.contains("study bench") and not ubody.contains("saw its print"), "unknown journal references a cut or print never seen")

	# =========================================================================
	# PASS 3: minted silence? trial_read without trial_cut, mute Caelen, and an
	#         old save missing the mark keys entirely.
	# =========================================================================
	await _load({"house_choice": "keep", "trial_cut": false, "trial_read": true}, {}, "caelen")
	_st().erase("mark_found")
	_st().erase("mark_held")
	_ticks(1)
	_check(_st().get("mark_found") == false and _st().get("mark_held") == false, "missing mark keys should read false")
	_place(Core.TENDER_USE)
	_tap_e()
	_place(Mark.PLATE_USE)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] TURN THE PLATE", "old save lost the plate prompt: " + str(game.labels.prompt.text))
	_tap_e()
	_ticks(40)
	_key(KEY_E, true)
	_ticks(150)
	_key(KEY_E, false)
	_ticks(1)
	_check(bool(_st().mark_held), "old-save route hold failed")
	var msaid := _said_text(_rt())
	_check(not msaid.contains("CAELEN:") and msaid.contains("ILSE: The valve missed a breath"), "mute Caelen should not speak: " + msaid)
	_check(msaid.contains("ILSE: His slip") == false, "trial_read alone must not claim he cut it: " + msaid)
	var mbody := _journal("flesh_mark_held")
	_check(mbody.contains("I saw its print burnt into the bench in the master's study") and not mbody.contains("My hand made it"), "trial_read journal wrong")
	_check(mbody.contains("delivery note"), "keep journal should keep the delivery note on the old-save route")

	# The normal valve route still works untouched when the plate is skipped.
	_st().mark_found = false
	_st().mark_held = false
	_place(Core.VALVE_USE)
	_st().pulse = 0.75
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("READ THE MOTHER VALVE"), "skipping the plate broke the valve read")
	_tap_e()
	_check(bool(_st().core_valve) and str(_st().core_choice) == "", "valve read or choice state disturbed by skipping")
	_check(not bool(_st().mark_found) and not bool(_st().mark_held), "skipping the plate set mark flags")

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("FLESH MARK PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("FLESH MARK FAILED %d/%d" % [failures.size(), checks])
		quit(1)
