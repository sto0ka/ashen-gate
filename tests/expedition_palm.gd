extends SceneTree

## Headless verification for Chapter XVI's optional palm-sight & long-route beat
## (scripts/chapters/expedition_palm.gd). Runs through the real assembled
## ch16_expedition chapter with real interactions, save/reload, capsule walk
## checks, old-save compatibility, and both routes ("long" and "palm").

const L = preload("res://scripts/level_builder.gd")
const E = preload("res://scripts/chapters/chapter_16_expedition.gd")
const Palm = preload("res://scripts/chapters/expedition_palm.gd")
const Save = preload("res://scripts/save_system.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const RelayMuster = preload("res://scripts/echoes/relay_muster.gd")
const MerrowBell = preload("res://scripts/echoes/merrow_bell.gd")

const TICK := 1.0 / 60.0
var game
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("EXPEDITION PALM TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _frames(2)

	# Mute Caelen continuity check: Caelen must never speak a line here.
	game.level_states["ch5_orchard"] = {"heart_choice": "caelen"}

	# =========================================================================
	# PASS 1: Real chapter progression -> partial hold -> break alignment ->
	#         reload -> walk west landmarks -> commit "long" -> walk choice -> camp.
	# =========================================================================
	_fresh_chapter()
	await _frames(2)
	var st: Dictionary = game._state()
	var rt: Dictionary = Palm.runtime(game)
	_check(not rt.is_empty(), "ExpeditionPalm runtime metadata should exist")
	_check(game.enemies.size() == 4 and game.enemies.all(func(e): return e.get_meta("id").begins_with("basin_hunter_")), "Only the two pairs of basin hunters (got %d)" % game.enemies.size())
	_check(is_equal_approx(float(st.get("palm_line", -1.0)), 0.0) and str(st.get("palm_route", "x")) == "", "Default palm state must start at 0.0 and empty")
	_check(not (rt.shelter as Node3D).visible, "Shelter must start hidden")
	_check(bool(rt.map_shelter_entry.departed), "Automap Shelter marker must start hidden")

	# Earn wall opening through real horn interactions (Rain -> Root -> Sun).
	_place(E.LOG + Vector3(1.0, 0.05, 0.0))
	_check(E.interact(game, false).contains("FIELD BOOK"), "Existing camp log prompt must stay intact")
	E.interact(game, true)
	for horn_idx: int in E.ORDER:
		_place(E.HORNS[horn_idx] + Vector3(0.0, 0.05, 1.4))
		E.interact(game, true)
	_check(int(st.notes) == 3, "Real horn sequence should open the Listening Wall")
	_step(st, 1.8)
	await _frames(2)

	# Before talking to Eda, instrument must direct player to Eda and stay inert.
	_place(Palm.INSTRUMENT + Vector3(-1.0, 0.05, 1.0))
	_check(E.interact(game, false).contains("SPEAK WITH EDA"), "Instrument must wait until Eda is met")
	E.interact(game, true)
	_check(not bool(rt.holding) and float(st.palm_line) == 0.0, "Instrument must not start holding before Eda is met")

	# Meet Eda at GUIDE (existing interaction untouched).
	_place(E.GUIDE + Vector3(0.0, 0.05, 1.5))
	_check(E.interact(game, false) == "[ E ] LISTEN TO EDA", "Existing Eda prompt must be unchanged")
	E.interact(game, true)
	_check(bool(st.rescued), "Listening to Eda sets rescued")
	var eda_page := func() -> String:
		for entry: Dictionary in game.journal_entries:
			if str(entry.id) == "survey_eda":
				return str(entry.body)
		return ""
	_check(not (eda_page.call() as String).contains("lullaby"), "No graft choice, no lullaby")
	for graft: Array in [["free", "I cut the grafts"], ["keep", "I sealed into a tree"]]:
		game.level_states["ch5_orchard"]["graft_choice"] = graft[0]
		st.rescued = false
		game.story_flags.erase("survey_eda")
		game.journal_entries = game.journal_entries.filter(func(entry: Dictionary) -> bool: return str(entry.id) != "survey_eda")
		E.interact(game, true)
		_check((eda_page.call() as String).contains("Orrin") and (eda_page.call() as String).contains(graft[1]), "Eda should carry Orrin's lullaby after '%s'" % graft[0])
	game.level_states["ch5_orchard"]["graft_choice"] = ""
	_check(E.interact(game, false) == "EDA  •  THE HORNS ARE YOURS", "Skipped palm beat keeps Eda's default post-rescue prompt")

	# Hold alignment partway (~1.6s of 4.0s -> ~0.40), verify shelter + map + wrist line advance.
	_place(Palm.INSTRUMENT + Vector3(-1.0, 0.05, 0.9))
	_check(E.interact(game, false).contains("ALIGN SIGHT"), "Instrument should offer palm alignment after Eda is met")
	game.unpick_held = true
	E.interact(game, true)
	_check(bool(rt.holding), "Pressing E should begin holding alignment")
	_step(st, 1.6)
	var held_line := float(st.palm_line)
	_check(held_line > 0.30 and held_line < 0.55, "Holding ~1.6s should advance palm_line partway (got %.3f)" % held_line)
	_check((rt.shelter as Node3D).visible, "Shelter should appear in the world while aligned")
	_check((rt.map_shelter as Node3D).visible, "Shelter glyph should appear on the slate map while aligned")
	_check(not bool(rt.map_shelter_entry.departed), "Automap Shelter marker should appear while aligned")
	_check(_visible_wrist_segs(rt) >= 3, "Dark line segments on Eda's wrist should advance while aligned")
	_check((rt.shelter_solids[0] as StaticBody3D).collision_layer == 0, "Uncommitted shelter must not lock collision")
	# Pressing E again while holding must not reset progress.
	E.interact(game, true)
	_check(is_equal_approx(float(st.palm_line), held_line), "Re-pressing E while holding must not reset palm_line")

	# Break alignment: line stops where it is (never retreats), shelter fades out.
	game.unpick_held = false
	_step(st, 1.2)
	_check(not bool(rt.holding), "Releasing E must break alignment")
	_check(is_equal_approx(float(st.palm_line), held_line), "Breaking alignment must not retreat palm_line (%.3f vs %.3f)" % [float(st.palm_line), held_line])
	_check(str(st.palm_route) == "", "Breaking alignment early must leave palm_route uncommitted")
	_check(not (rt.shelter as Node3D).visible, "Shelter must fade away after breaking alignment")
	_check(not (rt.map_shelter as Node3D).visible, "Slate shelter glyph must disappear after breaking alignment")
	_check(bool(rt.map_shelter_entry.departed), "Automap Shelter marker must disappear after breaking alignment")
	_check((rt.choice_line as Node3D).visible, "West choice plate should reflect partial wrist line")

	# Save & reload after breaking alignment: line length and faded shelter must rebuild cleanly.
	var mid_save := Save.serialize_game(game)
	game._restore_game(mid_save, "")
	await _frames(2)
	st = game._state()
	rt = Palm.runtime(game)
	_check(absf(float(st.palm_line) - held_line) < 0.002, "Reload must preserve exact partial palm_line")
	_check(str(st.palm_route) == "", "Reload must keep palm_route empty")
	_check(_visible_wrist_segs(rt) >= 3, "Reload must rebuild Eda's wrist line segments")
	_check(not (rt.shelter as Node3D).visible and bool(rt.map_shelter_entry.departed), "Reload must keep broken shelter faded")

	# Walk check along central road, open wall, west landmark trail, and camp before shelter solidifies.
	var long_walk := [
		Vector3(0.0, 1.0, -20.0),
		Vector3(0.0, 1.0, -26.5),
		Vector3(2.0, 1.0, -33.2),
		Vector3(4.5, 1.0, -29.8),
		Vector3(0.0, 1.0, -28.0),
		Vector3(-14.6, 1.0, -28.0),
		Vector3(-19.5, 1.0, -31.5),
		Vector3(-22.2, 1.0, -36.5),
		Vector3(-21.2, 1.0, -46.0),
		Vector3(-20.4, 1.0, -54.5),
		Vector3(-12.0, 1.0, -53.5),
		Vector3(-6.0, 1.0, -48.5),
		Vector3(6.0, 1.0, -48.5),
	]
	for i in long_walk.size() - 1:
		_check(_can_walk(long_walk[i], long_walk[i + 1]), "Walk blocked along long route: %s -> %s" % [long_walk[i], long_walk[i + 1]])

	# Commit the long route at the Old Lee Wall.
	_place(Palm.LONG_END + Vector3(0.8, 0.05, 0.8))
	_check(E.interact(game, false).contains("OLD LEE WALL"), "Old Lee Wall should offer marking prompt")
	E.interact(game, true)
	_check(str(st.palm_route) == "long", "Marking the Old Lee Wall must commit palm_route = 'long'")
	_check(absf(float(st.palm_line) - held_line) < 0.002, "Committing long route must never erase palm_line")
	_check((rt.lee_ember as Node3D).visible and (rt.lee_mark_stone as Node3D).visible, "Lee wall ember and marker stone should appear")
	_check((rt.choice_cairn as Node3D).visible, "East choice post should display the lee cairn")
	_check((rt.sight_shutter as Node3D).visible, "Instrument sight shutter should fold shut after long route")
	_check(not bool(rt.map_lee_entry.departed), "Automap Lee Wall marker should appear")

	# Ask Eda plainly once at GUIDE (and verify mute Caelen never speaks).
	_place(E.GUIDE + Vector3(0.0, 0.05, 1.5))
	_check(E.interact(game, false).contains("ASK EDA"), "Eda should let Caelen ask about her wrist once")
	E.interact(game, true)
	_check(game.story_flags.has(Palm.SPOKE_FLAG), "Eda's one-time wrist speech flag should record")
	_check(not E.interact(game, false).contains("ASK EDA"), "Eda must not repeat her wrist explanation once spoken")
	_check(not _has_caelen_line(), "Mute Caelen must never speak a narrative line")

	# Choose walking ("walk") at CHOICES[1] (existing signal_choice untouched).
	_place(E.CHOICES[1] + Vector3(0.0, 0.05, 1.5))
	E.interact(game, true)
	_check(not bool(st.expedition_done), "Confirm still required at choice post")
	preload("res://tests/smoke.gd").hear_out(game)
	E.interact(game, true)
	_check(bool(st.expedition_done) and str(st.signal_choice) == "walk", "Signal choice 'walk' must remain untouched")

	# Return to camp: Eda and the wrist rubbing show the remembered line length, clear of echoes.
	_place(Palm.CAMP_TABLE + Vector3(-1.3, 0.05, 0.0))
	_check((rt.camp_record as Node3D).visible and (rt.camp_line as Node3D).visible, "Camp wrist rubbing should be visible after expedition_done")
	_check((rt.camp_pebbles as Node3D).visible, "Camp record should show lee pebbles on walk/long route")
	_check(E.interact(game, false).contains("WRIST RUBBING"), "Camp rubbing should be inspectable without hiding other prompts")
	# Check echo prompts remain unobstructed.
	_place(RelayMuster.MUSTER + Vector3(0.0, 0.05, 1.2))
	_check(RelayMuster.interact(game, false) != "", "Relay muster echo prompt must stay clear")
	_place(MerrowBell.ANCHOR + Vector3(0.0, 0.05, 1.2))
	_check(MerrowBell.interact(game, false) != "", "Merrow bell echo prompt must stay clear")
	var camp_walk := [Vector3(0.0, 1.0, 37.0), Vector3(0.0, 1.0, 31.0), Vector3(2.4, 1.0, 31.0), Vector3(-2.4, 1.0, 31.0)]
	for i in camp_walk.size() - 1:
		_check(_can_walk(camp_walk[i], camp_walk[i + 1]), "Walk blocked in south camp: %s -> %s" % [camp_walk[i], camp_walk[i + 1]])

	# =========================================================================
	# PASS 2: Full hold to cuff -> commit "palm" -> shelter solid + walkable ->
	#         inspecting lee wall doesn't overwrite "palm" -> reload -> road ->
	#         ask Eda in camp -> old save normalization + reduced_motion/effects.
	# =========================================================================
	_fresh_chapter()
	await _frames(2)
	st = game._state()
	rt = Palm.runtime(game)
	for horn_idx: int in E.ORDER:
		_place(E.HORNS[horn_idx] + Vector3(0.0, 0.05, 1.4))
		E.interact(game, true)
	_step(st, 1.8)
	_place(E.GUIDE + Vector3(0.0, 0.05, 1.5))
	E.interact(game, true)

	_place(Palm.INSTRUMENT + Vector3(-1.0, 0.05, 0.9))
	game.unpick_held = true
	E.interact(game, true)
	_step(st, 4.6)
	game.unpick_held = false
	_check(is_equal_approx(float(st.palm_line), 1.0), "Full hold must stop cleanly at 1.0 (got %.3f)" % float(st.palm_line))
	_check(str(st.palm_route) == "palm", "Full hold must commit palm_route = 'palm'")
	_check(not bool(rt.holding), "Eda must stop alignment at her cuff even if E stays held")
	_check((rt.shelter as Node3D).visible and (rt.shelter_solids[0] as StaticBody3D).collision_layer == L.LAYER_WORLD, "Committed Palm Shelter must be visible and solid")
	_check(not bool(rt.map_shelter_entry.departed), "Automap Shelter marker must persist after commit")
	_check((rt.choice_crown as Node3D).visible, "West choice plate should show full crown mark")
	_check(_visible_wrist_segs(rt) == 10, "All 10 wrist segments should be visible at palm_line = 1.0")
	# Pressing E again cannot restart or double-trigger.
	var journal_count: int = game.journal_entries.size()
	E.interact(game, true)
	_check(not bool(rt.holding) and game.journal_entries.size() == journal_count, "Committed instrument must not restart or duplicate journal")

	# Walk from instrument through east tower archway into the solid Palm Shelter interior.
	await _frames(2)
	var palm_walk := [
		Vector3(4.5, 1.0, -30.0),
		Vector3(4.2, 1.0, -32.8),
		Vector3(8.5, 1.0, -33.6),
		Vector3(12.0, 1.0, -35.6),
		Vector3(16.5, 1.0, -39.5),
		Vector3(19.5, 1.0, -42.0),
		Vector3(20.0, 1.0, -42.8),
	]
	for i in palm_walk.size() - 1:
		_check(_can_walk(palm_walk[i], palm_walk[i + 1]), "Walk blocked into Palm Shelter: %s -> %s" % [palm_walk[i], palm_walk[i + 1]])
	_place(Palm.SHELTER_PLATE + Vector3(0.0, 0.05, 1.0))
	_check(E.interact(game, false).contains("SHELTER LINTEL"), "Shelter interior lintel should be readable")
	E.interact(game, true)

	# Visiting the Old Lee Wall after "palm" must not overwrite palm_route.
	_place(Palm.LONG_END + Vector3(0.8, 0.05, 0.8))
	E.interact(game, true)
	_check(str(st.palm_route) == "palm", "Inspecting Old Lee Wall must not overwrite 'palm'")

	# Reload after "palm": shelter stays visible & solid, automap marker stays active.
	var palm_save := Save.serialize_game(game)
	game._restore_game(palm_save, "")
	await _frames(2)
	st = game._state()
	rt = Palm.runtime(game)
	_check(str(st.palm_route) == "palm" and is_equal_approx(float(st.palm_line), 1.0), "Reload must keep committed palm route")
	_check((rt.shelter as Node3D).visible and (rt.shelter_solids[0] as StaticBody3D).collision_layer == L.LAYER_WORLD, "Reload must keep shelter solid")
	_check(not bool(rt.map_shelter_entry.departed), "Reload must keep automap Shelter marker")

	# Choose wagons ("road") at CHOICES[0] and ask Eda once in camp.
	_place(E.CHOICES[0] + Vector3(0.0, 0.05, 1.5))
	E.interact(game, true)
	preload("res://tests/smoke.gd").hear_out(game)
	E.interact(game, true)
	_check(bool(st.expedition_done) and str(st.signal_choice) == "road", "Signal choice 'road' must remain untouched")
	_check((rt.camp_weight as Node3D).visible, "Camp record should show City brass weight on road choice")
	_place(Palm.CAMP_EDA + Vector3(-1.0, 0.05, 0.0))
	_check(E.interact(game, false).contains("ASK EDA"), "Player should be able to ask Eda in camp if not asked earlier")
	E.interact(game, true)
	_check(game.story_flags.has(Palm.SPOKE_FLAG), "Asking Eda in camp records spoke flag")
	_check_plain_state(st, "palm_done")

	# Reduced motion / reduced effects toggle cleanly.
	game.settings["reduced_motion"] = true
	game.settings["reduced_effects"] = true
	_step(st, 0.2)

	# Old save missing palm_line and palm_route must load cleanly with defaults.
	var old_save := Save.serialize_game(game)
	old_save.level_states["ch16_expedition"].erase("palm_line")
	old_save.level_states["ch16_expedition"].erase("palm_route")
	old_save.level_states["ch16_expedition"]["expedition_done"] = false
	old_save.level_states["ch16_expedition"]["signal_choice"] = ""
	game._restore_game(old_save, "")
	await _frames(2)
	st = game._state()
	_check(is_equal_approx(float(st.get("palm_line", -1.0)), 0.0) and str(st.get("palm_route", "x")) == "", "Old save missing palm keys must default safely")

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("EXPEDITION PALM PASS: hold/break, wrist line, shelter + automap, west landmarks, lee wall, camp record, walk checks, reload, old save")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: " + f)
		printerr("EXPEDITION PALM FAILED (%d)" % failures.size())
		quit(1)


func _fresh_chapter() -> void:
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_states["ch16_expedition"] = Registry.default_state("ch16_expedition")
	game.unpick_held = false
	game._load_chapter("ch16_expedition", true, false)


func _step(st: Dictionary, seconds: float) -> void:
	var n := maxi(1, int(ceilf(seconds / TICK)))
	for _i in n:
		E.step(game, st, TICK)


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _visible_wrist_segs(rt: Dictionary) -> int:
	var n := 0
	for seg: Node3D in rt.wrist_segs:
		if seg.visible:
			n += 1
	return n


func _has_caelen_line() -> bool:
	for item: Dictionary in game.narrative.queue:
		if str(item.get("speaker", "")).to_upper().contains("CAELEN"):
			return true
	var active: Dictionary = game.narrative.get_active_line()
	if str(active.get("speaker", "")).to_upper().contains("CAELEN"):
		return true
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
	var space: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= 1.0


func _check_plain_state(st: Dictionary, tag: String) -> void:
	for k: Variant in st.keys():
		_check(_plain(st[k]), "st[%s] must hold only plain values (%s)" % [str(k), tag])


func _plain(v: Variant) -> bool:
	if v is Object:
		return false
	if v is Array:
		for x: Variant in v:
			if not _plain(x):
				return false
	if v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			if not _plain(x):
				return false
	return true


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
