extends SceneTree

## Headless verification for Chapter VI — The Register (North District: The Walking Press).
## Runs via:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/register_press.gd
## Mounts the district standalone with a stub south approach at z = -32..-26.

const L = preload("res://scripts/level_builder.gd")
const Press = preload("res://scripts/chapters/register_press.gd")

const TICK := 1.0 / 60.0
const CID := "ch6_register"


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


func _initialize() -> void:
	create_timer(180.0).timeout.connect(func() -> void:
		printerr("REGISTER PRESS TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	game.level_states["ch5_orchard"] = {"heart_choice": "caelen"}

	# =========================================================================
	# PASS 1: sealed entrance, opening, galleries, platen bridge, wake, three
	#         chain-break methods, shortcuts, supplies, slugs, finale, lift.
	# =========================================================================
	var st := _mount({"dead": [], "taken": [], "broken": []})
	await _frames(2)
	_check(game.level_root.has_meta(Press.META_KEY), "Runtime refs should live in root metadata")
	var refs: Dictionary = game.level_root.get_meta(Press.META_KEY)
	_check_no_cycles(refs, game.level_root, game, st)
	_check_plain_state(st, "fresh")
	_check_guide(Press.guide(st), "sealed")
	for guide: Node3D in refs.guides:
		_check(not guide.get_node("feed_glow").visible, "Dormant chain guides should be dark")
	_check(str(Press.guide(st).text).contains("INDEXES"), "Before index_done the guide should point to the Red Indexes")

	# 1. South opening x = -4..4 is clear (the parent owns the outer gate).
	for x_off: float in [-2.6, 2.6]:
		var entered := await _walk(Vector3(x_off, 0.05, -29.0), Vector3(x_off, 0.05, -36.5))
		_check(entered.z < -36.0, "South opening should be clear at x=%.1f (stopped at %s)" % [x_off, entered])
	_check(not bool(st.get("press_awake", false)), "Press must not wake before index_done")
	_place(Vector3(2.6, 0.05, -45.0))
	Press.step(game, st, TICK)
	_check(not bool(st.get("press_awake", false)), "Press must stay dormant before index_done")
	st["index_done"] = true
	_place(Vector3(2.6, 0.05, -35.0))
	Press.step(game, st, TICK)
	_check(game.story_flags.has("register_press_enter"), "Entering the nave should log the entry story beat")
	_check(not bool(st.get("press_awake", false)), "Press should not wake at the threshold")

	# 2. Roll-call lectern (Seraphina's handwriting callback).
	_place(Press.LECTERN_POS + Vector3(1.2, 0.05, 0.0))
	_check(Press.interact(game, false).contains("ROLL"), "Lectern should offer the roll of the missing")
	Press.interact(game, true)
	_check(game.story_flags.has("register_press_roll"), "Reading the roll should record the story event")

	# 3. Galleries walkable; platen stamp sets the crossover bridge.
	var up_w := await _walk(Vector3(-12.5, 0.05, -38.6), Vector3(-21.6, Press.BALCONY_Y, -38.6))
	_check(up_w.x < -20.5 and absf(up_w.y - Press.BALCONY_Y) < 0.4, "West gallery stair should reach y=3.4 (stopped at %s)" % up_w)
	var up_e := await _walk(Vector3(12.5, 0.05, -38.6), Vector3(21.6, Press.BALCONY_Y, -38.6))
	_check(up_e.x > 20.5 and absf(up_e.y - Press.BALCONY_Y) < 0.4, "East gallery stair should reach y=3.4 (stopped at %s)" % up_e)
	Press.stamp(game, Vector3(0.0, 40.0, 10.0), Vector3.UP)
	_check(not bool(st.get("press_bridge", false)), "A stamp outside the district must do nothing")
	Press.stamp(game, Press.PLATEN_POS + Vector3(0.4, -0.3, -0.1), Vector3(0.0, 0.0, -1.0))
	_check(bool(st.get("press_bridge", false)), "Stamping the engraved platen should set the crossing")
	_run_steps(st, 0.6)
	var crossed := await _walk(Vector3(-21.5, Press.BALCONY_Y + 0.05, Press.BRIDGE_Z), Vector3(21.5, Press.BALCONY_Y, Press.BRIDGE_Z))
	_check(crossed.x > 20.5 and absf(crossed.y - Press.BALCONY_Y) < 0.4, "Stamped crossing should carry Caelen across the nave (stopped at %s)" % crossed)

	# 4. Slugs: one in plain view on the conveyor (standalone fallback store in st).
	st["charges"] = 2
	_place(Press.SLUGS["press_slug_nave"] + Vector3(0.9, -0.65, 0.0))
	Press.step(game, st, TICK)
	_check(int(st.get("charges", 0)) == 3, "Nave slug should load a third charge (got %s)" % st.get("charges", "?"))
	_check((st.get("word_slugs", []) as Array).has("press_slug_nave"), "Collected slug ID should persist in st")
	_place(Press.SLUGS["press_slug_east_gallery"] + Vector3(0.6, 0.05, 0.0))
	Press.step(game, st, TICK)
	_check(not (st.get("word_slugs", []) as Array).has("press_slug_east_gallery"), "Slugs must stay in place when The Last Word is full")
	st["charges"] = 1

	# 5. Wake: the nave stands up; first pack and ranged gallery shooters spawn.
	_place(Vector3(10.0, 0.05, -45.0))
	Press.step(game, st, TICK)
	_check(bool(st.get("press_awake", false)), "Press should wake once Caelen enters the nave")
	_check(_press_enemy_count() == 9, "First pack should be 6 rushers, 2 ranged, 1 anchor (got %d)" % _press_enemy_count())
	for e_v: Variant in game.enemies:
		_check(str((e_v as Node).get_meta("id")).begins_with("press_"), "Enemy ids should use the press_ prefix")
	_check(game.breakables.size() == 3, "All three feed-chain guides should be exposed as breakables")
	for guide: Node3D in refs.guides:
		var glow := guide.get_node_or_null("feed_glow") as OmniLight3D
		_check(glow != null and glow.visible and not glow.shadow_enabled and glow.omni_range <= 4.0 and glow.light_energy > 0.0, "Exposed guides need a small shadowless light")
	_check_guide(Press.guide(st), "awake")
	_run_steps(st, 2.6)

	# 6. Lure a punch onto the west feed guide (press tracks Caelen's z).
	game.hp = 100
	game.max_hp = 100
	game.hurt_cooldown = 0.0
	var lure := Vector3(-10.0, 0.05, -50.0)
	var broke_a := false
	var saw_tele := false
	for _i in 900:
		_place(lure)
		Press.step(game, st, TICK)
		if (refs.tele_markers[0] as Node3D).visible:
			saw_tele = true
		if (st.broken as Array).has("press_chain_a"):
			broke_a = true
			break
	_check(saw_tele, "Punch should be telegraphed with a floor lane marker")
	_check(broke_a, "A lured punch should tear the west feed chain loose (press_z=%.2f)" % float(refs.press_z))
	_check(game.hp < 100, "Standing in the telegraphed lane should hurt (hp=%d)" % game.hp)
	_check(_has_pickup("press_bin_0_flask") and _has_pickup("press_bin_0_mana") and _has_pickup("press_bin_0_green"), "Chain break should refill the marked bin")
	_check(refs.slugs.has("press_slug_spill_0"), "Chain break should drop a slug")
	_check(_has_enemy("press_w1_shr_0"), "Chain break should send chute reinforcements")
	_check(str(Press.guide(st).text).contains("1/3"), "Guide should count broken chains (got '%s')" % Press.guide(st).text)
	_run_steps(st, 1.0)
	game.hp = 100
	_freeze_press(refs, st)
	var ramp := await _walk(Vector3(-11.0, 0.05, Press.RAMP_Z), Vector3(-21.6, Press.BALCONY_Y, Press.RAMP_Z))
	_check(ramp.x < -20.5 and absf(ramp.y - Press.BALCONY_Y) < 0.4, "West shortcut ramp should climb to the gallery (stopped at %s)" % ramp)
	var drop := await _walk(Vector3(-21.6, Press.BALCONY_Y + 0.05, -58.6), Vector3(-17.0, 0.05, -58.6))
	drop = await _settle()
	_check(drop.x > -18.0 and drop.y < 0.4, "Gallery drop gap should be a second way down (stopped at %s)" % drop)

	# 7. Fire The Last Word at the east feed chain.
	Press.stamp(game, (Press.CHAIN_GUIDES[1] as Vector3) + Vector3(-0.8, 1.2, 0.0), Vector3(-1.0, 0.0, 0.0))
	_check((st.broken as Array).has("press_chain_b"), "Stamping the east guide should break its chain")
	_check(_has_enemy("press_w2_exe_1"), "Second break should drop the armoured reinforcement")

	# 8. Weapons/fork shatter the exposed north guide through game.breakables.
	var post: RigidBody3D = refs.guides[2]
	_check(game.breakables.has(post), "North guide should be breakable")
	game._smash_pot(post)
	Press.step(game, st, TICK)
	_check(bool(st.get("press_fallen", false)), "Third chain should make the press kneel")
	_check(str(Press.guide(st).text).contains("DOCK"), "Guide should point at the dock once the press kneels")
	_run_steps(st, 2.6)
	var through := await _walk(Vector3(-12.0, 0.05, -71.5), Vector3(-12.0, 0.05, -78.0))
	_check(through.z < -77.0, "North feed should open the west return gate to the sanctum (stopped at %s)" % through)

	# 9. Dock the head for the free finishing stroke.
	_place(Press.DOCK_POS + Vector3(0.0, 0.05, 1.2))
	_check(Press.interact(game, false).contains("DOCK"), "Dock should prompt for the final stroke")
	Press.interact(game, true)
	_check(Press.interact(game, false) == "", "Dock prompt should vanish while the stroke runs")
	_run_steps(st, 2.0)
	_check(bool(st.get("press_done", false)), "Final stroke should set press_done")
	_check(_press_enemy_count() == 0, "No last-enemy hunt: remaining press_ enemies should fall")
	_check(game.story_flags.has("register_press_void"), "VOID story event should be logged")
	_check(str((refs.warrant as Label3D).text).contains("VOID"), "Crown's warrant should read VOID")
	_check(Press.interact(game, false).contains("WARRANT"), "After the stroke the dock reads the warrant")
	_check(str(Press.guide(st).text).contains("LIFT"), "Guide should send Caelen to the garden lift")
	var hp_before := game.hp
	Press.stamp(game, (Press.CHAIN_GUIDES[0] as Vector3), Vector3.UP)
	_run_steps(st, 4.0)
	_check(game.hp == hp_before, "The press must be inert after press_done")

	# 10. Lift footprint stays clear and is reachable back past the wreck.
	_check(not _solid_at(Vector3(0.0, 1.2, -80.0), 2.6), "Garden lift footprint at (0,0,-80) must stay clear")
	var to_lift := await _walk(Vector3(6.4, 0.05, -50.0), Vector3(6.4, 0.05, -79.0))
	_check(to_lift.z < -78.0, "Return past the wreck toward the lift should be open (stopped at %s)" % to_lift)
	_check_plain_state(st, "done")

	# =========================================================================
	# PASS 2: reload a finished district — exact state restored, no enemies.
	# =========================================================================
	var saved := st.duplicate(true)
	var st2 := _mount(saved)
	await _frames(2)
	var refs2: Dictionary = game.level_root.get_meta(Press.META_KEY)
	_check(_press_enemy_count() == 0, "Finished district should spawn no press enemies on reload")
	_check(str((refs2.warrant as Label3D).text).contains("VOID"), "Reloaded warrant should stay VOID")
	_check(game.breakables.is_empty(), "Reloaded finished district should expose no guides")
	_check(game.level_root.find_children("feed_glow", "OmniLight3D", true, false).is_empty(), "Broken guides leave no lights behind")
	var ramp2 := await _walk(Vector3(11.0, 0.05, Press.RAMP_Z), Vector3(21.6, Press.BALCONY_Y, Press.RAMP_Z))
	_check(ramp2.x > 20.5, "East shortcut ramp should persist across reloads (stopped at %s)" % ramp2)
	var cross2 := await _walk(Vector3(21.5, Press.BALCONY_Y + 0.05, Press.BRIDGE_Z), Vector3(-21.5, Press.BALCONY_Y, Press.BRIDGE_Z))
	_check(cross2.x < -20.5, "Stamped crossing should persist across reloads (stopped at %s)" % cross2)
	_check(str(Press.guide(st2).text).contains("LIFT"), "Reloaded guide should point to the lift")

	# =========================================================================
	# PASS 3: freed bell breaks a chain on waking; mid-fight reload; stamping
	#         the press body staggers it and tears the nearest chain.
	# =========================================================================
	game.level_states["ch5_orchard"] = {"heart_choice": "ilse"}
	game.story_flags.clear()
	var st3 := _mount({"dead": [], "taken": [], "broken": [], "index_done": true, "bell_free": true})
	await _frames(2)
	var refs3: Dictionary = game.level_root.get_meta(Press.META_KEY)
	_place(Vector3(-10.0, 0.05, -45.0))
	Press.step(game, st3, TICK)
	_check((st3.broken as Array).has("press_chain_a"), "Freed bell should break the first chain at the start")
	_check(bool(st3.get("press_bell_used", false)), "Bell use should persist")
	_run_steps(st3, 2.6)
	Press.stamp(game, Vector3(0.0, 5.0, float(refs3.press_z) + 4.0), Vector3(0.0, 0.0, 1.0))
	_check(float(refs3.stagger_t) > 0.0, "Stamping the press should stagger it")
	_check((refs3.throat as Node3D).visible, "Stagger should expose the feed throat weak point")
	_check(Press._broken_count(st3) == 2, "Stamping the press should tear its nearest chain (got %d)" % Press._broken_count(st3))

	var mid := st3.duplicate(true)
	var st4 := _mount(mid)
	await _frames(2)
	_check(_has_enemy("press_w2_exe_1") and _has_enemy("press_w1_shr_0"), "Mid-fight reload should restore the reinforcement waves")
	_check(game.breakables.size() == 1, "Only the remaining guide should be breakable after reload (got %d)" % game.breakables.size())
	_check(game.level_root.find_children("feed_glow", "OmniLight3D", true, false).size() == 1, "Only the surviving guide lights on reload")
	_check(str(Press.guide(st4).text).contains("2/3"), "Reloaded guide should keep the chain count")
	_check_plain_state(st4, "mid")

	# =========================================================================
	# PASS 4: with The Last Word mounted after this part, slugs become its slugs.
	# =========================================================================
	var Word: GDScript = load("res://scripts/chapters/register_word.gd")
	var st5 := _mount({"dead": [], "taken": [], "broken": [], "index_done": true, "word_taken": true, "charges": 1})
	Word.build(game, game.level_root, st5)
	await _frames(2)
	Press.step(game, st5, TICK)
	var wrt: Dictionary = Word.runtime(game)
	_check(wrt.get("slugs", {}).has("press_slug_nave") and wrt.get("slugs", {}).has("press_slug_west_gallery"), "Press slugs should be handed to The Last Word")
	var refs5: Dictionary = game.level_root.get_meta(Press.META_KEY)
	_check(refs5.slugs.is_empty(), "No duplicate local slugs when The Last Word is mounted")

	if failures.is_empty():
		print("REGISTER PRESS TEST PASSED")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: " + f)
		printerr("REGISTER PRESS TEST FAILED (%d)" % failures.size())
		quit(1)


func _mount(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.level_root.free()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CID
	game.level_states[CID] = state.duplicate(true)
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.shootable_targets.clear()
	game.fonts.clear()
	game.inscriptions.clear()
	game.npc_nodes.clear()
	game.held_body = null
	game.hp = game.max_hp
	L.slab(game.level_root, "stub_south_approach", Rect2(-5.0, -32.0, 10.0, 6.0), 0.0, game.mats.stone, 0.9)
	var st: Dictionary = game._state()
	Press.build(game, game.level_root, st)
	_place(Vector3(0.0, 0.05, -29.0))
	return st


func _run_steps(st: Dictionary, seconds: float) -> void:
	for _i in int(seconds / TICK):
		Press.step(game, st, TICK)


func _freeze_press(refs: Dictionary, st: Dictionary) -> void:
	refs.punch_cd = 999.0


func _press_enemy_count() -> int:
	var n := 0
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v) and str((e_v as Node).get_meta("id", "")).begins_with("press_"):
			n += 1
	return n


func _has_enemy(id: String) -> bool:
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v) and str((e_v as Node).get_meta("id", "")) == id:
			return true
	return false


func _has_pickup(id: String) -> bool:
	for p: Dictionary in game.pickups:
		if str(p.get("id", "")) == id and is_instance_valid(p.get("node")):
			return true
	return false


func _solid_at(center: Vector3, radius: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = 2.0
	q.shape = s
	q.transform = Transform3D(Basis(), center)
	q.collision_mask = L.LAYER_WORLD
	return not game.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()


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


func _check_guide(g: Dictionary, tag: String) -> void:
	_check(g.has("text") and g.has("target"), "guide(%s) must include text and target" % tag)
	var txt := str(g.get("text", ""))
	_check(txt.length() > 0 and txt.length() <= 42, "guide(%s) text length must be 1..42 (got '%s')" % [tag, txt])
	_check(g.get("target") is Vector3, "guide(%s) target must be Vector3" % tag)


func _check_no_cycles(refs: Dictionary, root_node: Node3D, g: Node, st: Dictionary) -> void:
	for k: Variant in refs.keys():
		var v: Variant = refs[k]
		_check(not is_same(v, root_node) and not is_same(v, g) and not is_same(v, st), "refs[%s] must not reference root/game/st" % str(k))


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _walk(from_pos: Vector3, target: Vector3) -> Vector3:
	_place(from_pos)
	var player: CharacterBody3D = game.player
	for _tick in 520:
		await physics_frame
		var offset := target - player.global_position
		offset.y = 0.0
		if offset.length() < 0.2:
			break
		player.velocity = offset.normalized() * 5.2 + Vector3.UP * (-0.5 if player.is_on_floor() else player.velocity.y - 0.32)
		player.move_and_slide()
	return player.global_position


func _settle() -> Vector3:
	var player: CharacterBody3D = game.player
	player.velocity = Vector3.ZERO
	for _tick in 90:
		await physics_frame
		player.velocity = Vector3(0.0, player.velocity.y - 0.32, 0.0)
		player.move_and_slide()
	return player.global_position


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
