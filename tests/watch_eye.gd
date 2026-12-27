extends SceneTree

## Headless verification for Chapter XV — Through a rented eye (watch_eye.gd).
## Covers:
##   - Real assembled ch15_watch on both core choices ("key" and "blind") and
##     both heart choices ("caelen" and "ilse");
##   - Real capsule walks and clearance sweeps at both eyepieces (Square + Arsenal);
##   - Hold E / release E, weighted mouse steering within cone (±60° yaw, down to
##     his own empty spot), single active Camera3D, zero extra SubViewports;
##   - Every interrupt while looking: hit (_hurt), fatal hit (dying), map (Tab),
##     journal (J), pause menu, checkpoint load, chapter travel, and hammered E —
##     confirming game.camera.current, weapon_holder.visible, and mouse look work
##     immediately afterwards;
##   - Ledger tags: unmet people stay unnamed, named once met, zero Pip/Mara/Hesk
##     on private Hesk route, Arsenal listener live state + boiler/gantry visible,
##     post-verdict people who have left carry no tags, nothing tagged at Caelen's
##     spot, Ilse tagged "UNLISTED  •  ALONE" + one line only on heart="caelen";
##   - Reload before & after first-use journal entry (never duplicates), old save
##     missing keys + JSON floats, reduced_motion / reduced_effects;
##   - Nearby existing features still answer (watch_bet, watch_account,
##     watch_count, watch_statue, watch_arsenal).

const WatchCity = preload("res://scripts/chapters/chapter_15_watch.gd")
const Eye = preload("res://scripts/chapters/watch_eye.gd")
const Bet = preload("res://scripts/chapters/watch_bet.gd")
const Account = preload("res://scripts/chapters/watch_account.gd")
const Count = preload("res://scripts/chapters/watch_count.gd")
const Statue = preload("res://scripts/chapters/watch_statue.gd")
const Arsenal = preload("res://scripts/chapters/watch_arsenal.gd")
const L = preload("res://scripts/level_builder.gd")
const Save = preload("res://scripts/save_system.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")

const DT := 1.0 / 60.0


class TestAudio extends "res://scripts/audio_3d.gd":
	var cues: Array[String] = []

	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass

	func play_2d(cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_at(_parent: Node3D, cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass


class TestGame extends "res://scripts/main.gd":
	func _setup_audio() -> void:
		audio_3d = TestAudio.new()
		add_child(audio_3d)


var game: TestGame
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	create_timer(160.0).timeout.connect(func() -> void:
		printerr("FAIL watch_eye timeout")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = pressed
	ev.echo = false
	game._input(ev)


func _mouse(dx: float, dy: float) -> void:
	game._apply_mouse_look(Vector2(dx, dy))


func _place(pos: Vector3, yaw := 0.0) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.05, pos.z)
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = yaw
	game.pitch = 0.0
	game.head.rotation.x = 0.0


func _step(seconds: float) -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game._update_puzzles(DT)
		game.narrative.tick(DT)


func _walk(to: Vector3, max_steps := 320) -> Vector3:
	for _i in max_steps:
		await physics_frame
		game._update_puzzles(DT)
		game.narrative.tick(DT)
		var pos := game.player.global_position
		var flat := Vector3(to.x - pos.x, 0.0, to.z - pos.z)
		if flat.length() < 0.35:
			break
		var dir := flat.normalized()
		var vy := -0.45 if game.player.is_on_floor() else game.player.velocity.y - 18.0 * DT
		game.player.velocity = Vector3(dir.x * 6.2, vy, dir.z * 6.2)
		game.player.move_and_slide()
	game.player.velocity = Vector3.ZERO
	return game.player.global_position


func _can_walk(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.4
	s.height = 1.7
	q.shape = s
	q.transform = Transform3D(Basis(), from + Vector3.UP * 1.05)
	q.motion = to - from
	q.collision_mask = L.LAYER_WORLD
	var space := game.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= 1.0


func _setup_world(core: String, heart: String, extra_watch := {}) -> Dictionary:
	game.level_states["ch5_orchard"] = {"heart_choice": heart, "heart_done": true}
	game.level_states["ch14_flesh"] = {"core_choice": core, "core_done": true}
	game.level_states["ch7_relay"] = {"line_choice": "all_nell", "relay_game": "played"}
	var heads_row := ""
	for h in Count.Count.HEADS:
		heads_row += str(h)
	game.level_states["ch9_glass"] = {"winter_sheet": "marked", "winter_heads": heads_row}
	game.story_flags.erase(Eye.JOURNAL_ID)
	if not game.story_flags.has("kiln_confession"):
		game.story_flags.append("kiln_confession")
	game.journal_entries = game.journal_entries.filter(func(e): return str(e.get("id", "")) != Eye.JOURNAL_ID)
	var st := Registry.default_state("ch15_watch")
	st["verdict_arrived"] = true
	st["crossed"] = true
	st["toll_method"] = "writ"
	st.merge(extra_watch, true)
	game.level_states["ch15_watch"] = st
	game.hp = 100
	game.hurt_cooldown = 0.0
	game.pause_menu.visible = false
	game.map_overlay.visible = false
	game.journal_panel.visible = false
	game._load_chapter("ch15_watch", true, false)
	await _frames(3)
	game.narrative.clear_chapter()
	game.narrative.chapter_timer = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return game._state()


func _verify_restored(label: String) -> void:
	_check(not Eye.active(game), "%s: Eye.active must be false" % label)
	_check(game.camera.current, "%s: player camera must be current" % label)
	_check(game.weapon_holder.visible, "%s: player weapon viewmodel must be visible" % label)
	var rt := Eye.runtime(game)
	if not rt.is_empty():
		_check(not (rt.eye_layer as CanvasLayer).visible, "%s: eye overlay must be hidden" % label)
		for s: Dictionary in (rt.sites as Dictionary).values():
			_check(not (s.cam as Camera3D).current, "%s: eye cam %s must not be current" % [label, str(s.id)])
			_check(not (s.ilse_node as Node3D).visible, "%s: Ilse proxy hidden after exit" % label)
	# Confirm player mouse look still turns Caelen's own yaw/pitch cleanly afterwards.
	if game.hp > 0 and not game.map_overlay.visible and not game.journal_panel.visible and not game.pause_menu.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var yaw0 := game.player.rotation.y
		var pitch0 := game.pitch
		_mouse(40.0, -25.0)
		_check(not is_equal_approx(game.player.rotation.y, yaw0), "%s: mouse yaw works after exit" % label)
		_check(not is_equal_approx(game.pitch, pitch0), "%s: mouse pitch works after exit" % label)


func _active_cam_count() -> int:
	var n := 0
	for c in root.find_children("*", "Camera3D", true, false):
		if (c as Camera3D).current:
			n += 1
	return n


func _tag_texts(rt: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in rt.visible_tags:
		out.append(str(t.text))
	return out


func _has_tag_containing(rt: Dictionary, sub: String) -> bool:
	for s in _tag_texts(rt):
		if s.contains(sub):
			return true
	return false


func _journal_count(id: String) -> int:
	var n := 0
	for e in game.journal_entries:
		if str(e.get("id", "")) == id:
			n += 1
	return n


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await _frames(3)

	# =========================================================================
	# 1. KEY ROUTE + HEART "caelen" (mute Caelen, Ilse visible beside him):
	#    real walks, clearance, single camera / zero SubViewports, cone steering,
	#    tags (unmet -> met, Hesk privacy, Ilse tag + line, no tag at Caelen),
	#    first-use journal + reload before/after, Arsenal listener & roof detail.
	# =========================================================================
	var st := await _setup_world("key", "caelen")
	var rt := Eye.runtime(game)
	_check(not rt.is_empty() and bool(rt.key_mode), "WatchEye builds in key mode")
	_check(rt.holder.find_children("*", "SubViewport", true, false).is_empty(), "Zero SubViewports added (cheap on Intel GPU)")

	# Route clearance checks (never narrow street or Arsenal doorway).
	_check(_can_walk(Vector3(0.0, 0.0, 14.0), Vector3(0.0, 0.0, 0.0)), "Main Toll Street centerline unobstructed")
	_check(_can_walk(Vector3(1.5, 0.0, 6.0), Vector3(3.4, 0.0, 5.0)), "Walk from Toll Street to Square eyepiece clear")
	_check(_can_walk(Vector3(11.0, 0.0, 0.0), Vector3(17.0, 0.0, 0.0)), "Curfew Arsenal west doorway completely clear")
	_check(_can_walk(Vector3(16.4, 0.0, 0.0), Vector3(16.4, 0.0, 14.0)), "Curfew Arsenal south gantry walk corridor clear")
	_check(_can_walk(Vector3(13.5, 0.0, 1.0), Vector3(18.95, 0.0, 3.7)), "Walk from Arsenal doorway to yard eyepiece clear")

	# Reload BEFORE first use: eye_seen remains false, zero journal entries.
	var snap_before := Save.serialize_game(game)
	game._restore_game(snap_before, "")
	await _frames(2)
	game.narrative.clear_chapter()
	game.narrative.chapter_timer = 0.0
	st = game._state()
	rt = Eye.runtime(game)
	_check(not bool(st.eye_seen) and _journal_count(Eye.JOURNAL_ID) == 0, "Reload before first use keeps eye_seen=false")

	# Walk a real player capsule to the Square eyepiece.
	_place(Vector3(0.5, 0.0, 9.0))
	await _walk(Eye.SITES.square.stand, 260)
	_check(WatchCity.interact(game, false) == Eye.PROMPT_KEY, "Exact prompt at Square eyepiece")

	# Hold E to look through Square eye.
	var p_yaw_before := game.player.rotation.y
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_key(KEY_E, true)
	_step(0.25)
	_check(Eye.active(game), "Holding E activates Square eye")
	_check((rt.sites.square.cam as Camera3D).current and not game.camera.current, "Eye camera current while looking")
	_check(_active_cam_count() == 1, "Exactly one Camera3D current at a time")
	_check(not game.weapon_holder.visible, "Player weapon viewmodel hidden while looking")
	_check((rt.eye_layer as CanvasLayer).visible, "Cold rounded lens overlay visible while looking")
	_check(bool(st.eye_seen) and _journal_count(Eye.JOURNAL_ID) == 1, "First use records exactly one journal entry")
	_check((rt.sites.square.ilse_node as Node3D).visible, "Ilse visible on heart='caelen'")
	_check(bool(st.eye_ilse_spoke), "Ilse speaks her one short line on heart='caelen'")
	var active_line: Dictionary = game.narrative.get_active_line()
	_check(str(active_line.get("speaker", "")) == "ILSE" and str(active_line.get("line", "")) == Eye.ILSE_LINE,
		"Ilse's teasing line queued on heart='caelen'")

	# Unmet people in Square must NOT be named yet (no DOBBIN, PIKE, MAREN, BOOKBINDER, PIP, MARA, HESK).
	_mouse(180.0, -240.0) # Pan right and up across the square toward Dobbin, Pike & Bookbinder
	_step(1.0)
	_check(is_equal_approx(game.player.rotation.y, p_yaw_before), "Mouse motion turns eye, not Caelen's body")
	var tags_unmet := _tag_texts(rt)
	_check(not tags_unmet.is_empty(), "Square eye tags visible people in square (got %s)" % str(tags_unmet))
	for t in tags_unmet:
		for forbidden in ["DOBBIN", "PIKE", "MAREN", "BOOKBINDER", "PIP", "MARA", "HESK", "CAELEN"]:
			_check(not t.contains(forbidden), "Unmet/private/Caelen name '%s' leaked in tag: %s" % [forbidden, t])
	_check(_has_tag_containing(rt, "WATCHMAN") or _has_tag_containing(rt, "PATROLMAN"),
		"Unmet break guards tagged generically (got %s)" % str(tags_unmet))

	# Cone clamping & straight-down look at his own empty spot (with Ilse tagged UNLISTED • ALONE).
	_mouse(99999.0, 99999.0)
	_step(1.2)
	_check(is_equal_approx(float(rt.target_yaw), -Eye.YAW_LIMIT), "Right yaw clamped to -60 deg")
	_check(is_equal_approx(float(rt.target_pitch), Eye.PITCH_MIN), "Down pitch clamped to straight-down limit")
	_mouse(-99999.0, -99999.0)
	_step(1.2)
	_check(is_equal_approx(float(rt.target_yaw), Eye.YAW_LIMIT), "Left yaw clamped to +60 deg")
	_check(is_equal_approx(float(rt.target_pitch), Eye.PITCH_MAX), "Up pitch clamped cleanly")

	# Tilt straight down at the post: Ilse tagged "UNLISTED  •  ALONE", NOTHING tagged at Caelen's spot!
	rt.target_yaw = 0.0
	rt.target_pitch = Eye.PITCH_MIN
	rt.cur_yaw = 0.0
	rt.cur_pitch = Eye.PITCH_MIN
	_step(0.05)
	_check(_has_tag_containing(rt, Eye.ILSE_TAG), "Ilse tagged 'UNLISTED  •  ALONE' beside his empty spot (got %s)" % str(_tag_texts(rt)))
	var caelen_pos := game.player.global_position
	for entry: Dictionary in rt.visible_tags:
		var wp: Vector3 = entry.world
		_check(Vector2(wp.x - caelen_pos.x, wp.z - caelen_pos.z).length() > 0.55,
			"Nothing may be tagged at Caelen's own standing spot (tag '%s' at %s vs player %s)" % [entry.text, str(wp), str(caelen_pos)])

	# Square roof detail (Night Ferry awning kit + chalk) hidden from ground behind parapet, visible from eye!
	var roof_world := Eye.ROOF_DETAIL_POS + Vector3(-0.96, 0.17, -0.05)
	var space := game.get_world_3d().direct_space_state
	var eye_cam_pos := (rt.sites.square.cam as Camera3D).global_position
	var q_eye := PhysicsRayQueryParameters3D.create(eye_cam_pos, roof_world + Vector3(0.15, 0.0, 0.0), L.LAYER_WORLD)
	_check(space.intersect_ray(q_eye).is_empty(), "Square eye has clear LOS to hidden Night Ferry roof chalk")
	# Geometric parapet occlusion check: from street eye height (1.65 m) across Toll Street & Arsenal door,
	# the awning front coping (x = -9.69, top y = 3.84) strictly blocks the roof perch (top y <= 3.99 at x = -11.51),
	# whereas the Square eye (y = 5.28) looks down over the coping to y = 3.65 < awning roof deck (3.72).
	var parapet_x := Eye.ROOF_DETAIL_POS.x + 0.86
	var parapet_top := Eye.ROOF_DETAIL_POS.y + 0.12
	for street_x: float in [0.0, 11.5, 14.85]:
		var street_sight_y := parapet_top + (parapet_top - 1.65) * ((parapet_x - roof_world.x) / (street_x - parapet_x))
		_check(street_sight_y > roof_world.y + 0.10, "Night Ferry roof perch occluded from street x=%.1f (sight=%.2f > top=%.2f)" % [street_x, street_sight_y, roof_world.y + 0.10])
	var eye_sight_y := parapet_top - (eye_cam_pos.y - parapet_top) * ((parapet_x - roof_world.x) / (eye_cam_pos.x - parapet_x))
	_check(eye_sight_y < Eye.ROOF_DETAIL_POS.y, "Square eye clears coping to see entire roof deck (sight=%.2f < deck=%.2f)" % [eye_sight_y, Eye.ROOF_DETAIL_POS.y])

	# Reduced motion & reduced effects honoured cleanly.
	game.settings["reduced_effects"] = true
	game.settings["reduced_motion"] = true
	_step(0.05)
	var lmat: ShaderMaterial = rt.lens_mat
	_check(is_zero_approx(float(lmat.get_shader_parameter("warp_amount"))), "reduced_effects disables lens warp")
	_mouse(180.0, 0.0)
	_step(DT)
	_check(is_equal_approx(float(rt.cur_yaw), float(rt.target_yaw)), "reduced_motion snaps gimbal turn cleanly")
	game.settings["reduced_effects"] = false
	game.settings["reduced_motion"] = false

	# Both hands on the brass: nothing else answers until he steps back.
	var held_mode: int = game.mode
	for code: Key in [KEY_C, KEY_X, KEY_Q, KEY_G, KEY_1, KEY_2, KEY_SPACE]:
		_key(code, true)
	_check(Eye.active(game) and game.dash_time <= 0.0 and game.mode == held_mode and game.jump_buffer <= 0.0,
		"No dash, jump or weapon change while looking")

	# Release E -> instant clean restoration.
	_key(KEY_E, false)
	_verify_restored("Release E")

	# Hammer E repeatedly -> no errors, no duplicate journal, clean exit on release.
	for _k in 6:
		_key(KEY_E, true)
		_step(0.04)
		_key(KEY_E, false)
	_verify_restored("Hammered E")
	_check(_journal_count(Eye.JOURNAL_ID) == 1, "Hammering E never duplicates journal entry")

	# =========================================================================
	# 2. EVERY INTERRUPT WHILE LOOKING (must restore camera, weapon & mouse look):
	#    map (Tab), journal (J), pause menu, hit (_hurt), dying, checkpoint load,
	#    chapter travel.
	# =========================================================================
	# 2a. Map (Tab) while looking
	_key(KEY_E, true)
	_step(0.1)
	_check(Eye.active(game), "Re-entered Square eye for Map test")
	_key(KEY_TAB, true)
	_check(game.map_overlay.visible, "Map opened")
	_verify_restored("Map opened while looking")
	_key(KEY_TAB, true)
	_key(KEY_E, false)

	# 2b. Journal (J) while looking
	_key(KEY_E, true)
	_step(0.1)
	_key(KEY_J, true)
	_check(game.journal_panel.visible, "Journal opened")
	_verify_restored("Journal opened while looking")
	_key(KEY_J, true)
	_key(KEY_E, false)

	# 2c. Pause menu while looking
	_key(KEY_E, true)
	_step(0.1)
	game.pause_menu.open_menu(game.settings, true)
	_verify_restored("Pause opened while looking")
	game.pause_menu.close_menu()
	_key(KEY_E, false)

	# 2d. Hit while looking (_hurt)
	_key(KEY_E, true)
	_step(0.1)
	game.hurt_cooldown = 0.0
	game._hurt(15, Eye.SITES.square.post)
	_check(game.hp < 100 and game.hp > 0, "Player took non-fatal damage")
	_verify_restored("Hit while looking")
	_key(KEY_E, false)
	game.hp = 100
	game.hurt_cooldown = 0.0

	# 2e. Dying while looking
	_place(Eye.SITES.square.stand)
	_key(KEY_E, true)
	_step(0.1)
	game._hurt(500, Eye.SITES.square.post)
	_check(game.hp <= 0, "Player died")
	_verify_restored("Dying while looking")
	_key(KEY_E, false)
	game.hp = 100
	game.hurt_cooldown = 0.0

	# 2f. Reload AFTER journal entry (also tests checkpoint load while looking!)
	_place(Eye.SITES.square.stand)
	Save.write_save(game, true)
	_key(KEY_E, true)
	_step(0.1)
	_check(Eye.active(game), "Looking before checkpoint load")
	game._load_game(true)
	await _frames(2)
	_verify_restored("Checkpoint load while looking")
	_key(KEY_E, false)
	st = game._state()
	rt = Eye.runtime(game)
	_check(bool(st.eye_seen) and bool(st.eye_ilse_spoke), "Reload after first use preserves eye_seen & eye_ilse_spoke")
	# Look again after reload -> journal does NOT duplicate and Ilse does NOT repeat line.
	game.narrative.clear_chapter()
	game.narrative.chapter_timer = 0.0
	_place(Eye.SITES.square.stand)
	_key(KEY_E, true)
	_step(0.2)
	_check(_journal_count(Eye.JOURNAL_ID) == 1, "Reloaded look does not duplicate journal entry")
	_check(not game.narrative.is_group_live(Eye.GROUP), "Reloaded look does not repeat Ilse line")
	_key(KEY_E, false)

	# 2g. Met names appear once met (including Maren Holme), zero tag overlap, post-verdict clears tags!
	# First check Maren unmet tag while panning slightly left toward north-west corner.
	_key(KEY_E, true)
	rt.target_yaw = 0.20
	rt.target_pitch = -0.22
	rt.cur_yaw = 0.20
	rt.cur_pitch = -0.22
	_step(0.1)
	_check(_has_tag_containing(rt, "NEIGHBOUR  •  CURFEW"), "Unmet Maren tagged generically (got %s)" % str(_tag_texts(rt)))
	st["bet"] = "heard"
	st["early_witness"] = true
	st["windows_seen"] = true
	_step(0.1)
	_check(_has_tag_containing(rt, "MAREN HOLME  •  CURFEW"), "Maren Holme named once spoken to (got %s)" % str(_tag_texts(rt)))
	rt.target_yaw = -0.35
	rt.target_pitch = -0.22
	rt.cur_yaw = -0.35
	rt.cur_pitch = -0.22
	_step(0.1)
	_check(_has_tag_containing(rt, "DOBBIN  •  ON BREAK"), "Dobbin named once met (got %s)" % str(_tag_texts(rt)))
	_check(_has_tag_containing(rt, "PIKE  •  ON BREAK"), "Pike named once met (got %s)" % str(_tag_texts(rt)))
	_check(_has_tag_containing(rt, "BOOKBINDER"), "Bookbinder named once seen (got %s)" % str(_tag_texts(rt)))
	# Verify zero overlapping paper ledger tags!
	var active_cards: Array[Control] = []
	for card: Control in rt.tag_pool:
		if is_instance_valid(card) and card.visible:
			active_cards.append(card)
	_check(active_cards.size() >= 4, "Multiple simultaneous ledger tags visible (%d)" % active_cards.size())
	var any_overlap := false
	for a in active_cards.size():
		var ra := Rect2(active_cards[a].position, active_cards[a].get_combined_minimum_size())
		for b in range(a + 1, active_cards.size()):
			var rb := Rect2(active_cards[b].position, active_cards[b].get_combined_minimum_size())
			if ra.intersects(rb):
				any_overlap = true
	_check(not any_overlap, "Visible Watch ledger tags never overlap each other")
	# Post-verdict & ferry gone -> Dobbin, Pike, Maren, Bookbinder all gone -> NO stale tags!
	st["verdict_done"] = true
	st["verdict_choice"] = "witness"
	st["windows_safe"] = true
	_step(0.15)
	_check(not _has_tag_containing(rt, "DOBBIN") and not _has_tag_containing(rt, "PIKE")
		and not _has_tag_containing(rt, "MAREN") and not _has_tag_containing(rt, "BOOKBINDER"),
		"Post-verdict / post-ferry tags clear cleanly (got %s)" % str(_tag_texts(rt)))
	_key(KEY_E, false)

	# =========================================================================
	# 3. ARSENAL EYE (key route) + NEARBY EXISTING PROMPTS + CHAPTER TRAVEL:
	#    Listener tracked with live state tag, boiler & gantry visible,
	#    nearby watch_bet / watch_account / watch_count / watch_statue work.
	# =========================================================================
	st = await _setup_world("key", "ilse")
	rt = Eye.runtime(game)
	_place(Vector3(12.5, 0.0, 0.5))
	await _walk(Eye.SITES.arsenal.stand, 240)
	_check(WatchCity.interact(game, false) == Eye.PROMPT_KEY, "Exact prompt at Arsenal eyepiece")
	_key(KEY_E, true)
	rt.target_yaw = 0.0
	rt.target_pitch = -0.22
	rt.cur_yaw = 0.0
	rt.cur_pitch = -0.22
	_step(0.15)
	_check(Eye.active(game) and str(rt.active_id) == "arsenal", "Arsenal eye active")
	_check(not (rt.sites.arsenal.ilse_node as Node3D).visible, "No Ilse proxy on heart='ilse'")
	_check(not bool(st.eye_ilse_spoke) and not game.narrative.is_group_live(Eye.GROUP), "No Ilse speech on heart='ilse'")
	_check(_has_tag_containing(rt, "LISTENER"), "Arsenal eye sees and tags live listener (got %s)" % str(_tag_texts(rt)))
	# Change listener state -> tag updates live without altering enemy AI.
	var listener: CharacterBody3D = null
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == "arsenal_listener":
			listener = e
			break
	_check(listener != null, "Arsenal listener exists on key route")
	if listener != null:
		listener.set_meta("search_time", 2.0)
		_step(0.05)
		_check(_has_tag_containing(rt, "LISTENER  •  SEARCHING"), "Listener tag reflects live searching state")
		listener.set_meta("sensed_time", 2.0)
		_step(0.05)
		_check(_has_tag_containing(rt, "LISTENER  •  TRACKING"), "Listener tag reflects live tracking state")
	# Confirm clear LOS from Arsenal eye to north boiler and south gantry stair.
	var acam_pos := (rt.sites.arsenal.cam as Camera3D).global_position
	var sp15 := game.get_world_3d().direct_space_state
	_check(sp15.intersect_ray(PhysicsRayQueryParameters3D.create(acam_pos, Arsenal.BOILER + Vector3(0.0, 1.4, 1.0), L.LAYER_WORLD)).is_empty(),
		"Arsenal eye sees north armour boiler")
	_check(sp15.intersect_ray(PhysicsRayQueryParameters3D.create(acam_pos, Vector3(27.0, 3.2, 13.6), L.LAYER_WORLD)).is_empty(),
		"Arsenal eye sees south gantry stair to roof")

	# Chapter travel while looking -> camera & weapon restored cleanly!
	game._load_chapter("ch14_flesh", true, false)
	await _frames(2)
	_verify_restored("Chapter travel while looking")
	_key(KEY_E, false)

	# =========================================================================
	# 4. NEARBY EXISTING CHAPTER XV PROMPTS INTACT (bet, account, count, statue)
	#    + OLD SAVE (missing keys & JSON floats).
	# =========================================================================
	st = await _setup_world("key", "caelen", {"bet": "heard"})
	_place(Bet.STAND)
	_check(WatchCity.interact(game, false).contains("STAND UNDER"), "watch_bet prompt still answers")
	_place(Account.WITNESS_USE)
	_check(WatchCity.interact(game, false).contains("MAREN"), "watch_account witness prompt still answers")
	_place(Account.DESK_POS + Vector3(0.0, 0.0, 1.1))
	_check(WatchCity.interact(game, false).contains("SERAPHINA"), "watch_account desk prompt still answers")
	_place(Count.door(0) + Vector3(0.0, 0.0, -1.0))
	_check(not WatchCity.interact(game, false).is_empty(), "watch_count billet prompt still answers")
	_check(game.level_root.has_meta(Statue.META), "watch_statue still builds cleanly alongside watch_eye")

	# Old save missing eye_seen / eye_ilse_spoke & float coercion.
	var old_snap := Save.serialize_game(game)
	old_snap.level_states.ch15_watch.erase("eye_seen")
	old_snap.level_states.ch15_watch.erase("eye_ilse_spoke")
	game._restore_game(old_snap, "")
	await _frames(2)
	var st_old := game._state()
	_check(st_old.get("eye_seen") == false and st_old.get("eye_ilse_spoke") == false, "Old save missing eye keys defaults to false")
	st_old["eye_seen"] = 1.0
	st_old["eye_ilse_spoke"] = 0.0
	Eye.normalize(st_old)
	_check(st_old["eye_seen"] == true and st_old["eye_ilse_spoke"] == false, "Float 1.0 / 0.0 coerced cleanly")

	# =========================================================================
	# 5. BLIND ROUTE (core_choice == "blind"):
	#    tin cap over eyepiece, dry message, never switches camera, no journal.
	# =========================================================================
	st = await _setup_world("blind", "caelen")
	rt = Eye.runtime(game)
	_check(not rt.is_empty() and not bool(rt.key_mode), "WatchEye builds in blind mode")
	for sid: String in ["square", "arsenal"]:
		var cup: Node3D = rt.sites[sid].cup
		_check(cup.find_child("eyepiece_tin_cap", true, false) != null, "Blind route mounts tin cap on %s eyepiece" % sid)
	_place(Eye.SITES.square.stand)
	_check(WatchCity.interact(game, false) == Eye.PROMPT_BLIND, "Blind route offers tin-cap prompt")
	_key(KEY_E, true)
	_step(0.15)
	_check(not Eye.active(game) and game.camera.current and game.weapon_holder.visible, "Blind route never switches camera")
	_check(str(game.labels.message.text) == Eye.MSG_BLIND, "Blind route shows one dry tin-cap message")
	_check(not bool(st.eye_seen) and _journal_count(Eye.JOURNAL_ID) == 0, "Blind route writes no journal entry")
	_key(KEY_E, false)

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("WATCH EYE PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("WATCH EYE FAILED %d/%d" % [failures.size(), checks])
		quit(1)
