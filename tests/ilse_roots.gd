extends SceneTree

## Headless verification for Rooted Ilse (chapters XII, XIV, XVI).
## Covers all three heart routes ("ilse", "caelen", ""), real capsule walking
## and clearance sweeps, waiting over titles/dialogue/combat, XII ironwood
## gating, XIV live-world true facts & staleness invalidation, XVI 0/1/2 knock
## variants and persistent blooming buds, reload at every stage, old saves,
## float coercion, nearby prompts, reduced_motion/reduced_effects, and line rules.

const IlseRoots = preload("res://scripts/depth/ilse_roots.gd")
const House = preload("res://scripts/chapters/chapter_12_house.gd")
const Garden = preload("res://scripts/chapters/house_garden.gd")
const Flesh = preload("res://scripts/chapters/chapter_14_flesh.gd")
const Lung = preload("res://scripts/chapters/flesh_lung.gd")
const Exp = preload("res://scripts/chapters/chapter_16_expedition.gd")
const L = preload("res://scripts/level_builder.gd")
const Save = preload("res://scripts/save_system.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const AI = preload("res://scripts/enemy_ai.gd")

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
		printerr("FAIL ilse_roots timeout")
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


func _cues() -> Array[String]:
	return (game.audio_3d as TestAudio).cues


func _set_heart(choice: String) -> void:
	game.level_states["ch5_orchard"] = {"heart_choice": choice, "heart_done": not choice.is_empty()}


func _load_fresh(cid: String, heart := "ilse") -> Dictionary:
	_set_heart(heart)
	var st := Registry.default_state(cid)
	if cid == "ch12_house":
		st["house_arrived"] = true
	elif cid == "ch14_flesh":
		st["core_arrived"] = true
	game.level_states[cid] = st
	game._load_chapter(cid, true, false)
	await _frames(2)
	game.narrative.clear_chapter()
	game.narrative.chapter_timer = 0.0
	game.hurt_cooldown = 0.0
	_cues().clear()
	return game._state()


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.05, pos.z)
	game.player.velocity = Vector3.ZERO


func _step(seconds: float) -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game._update_puzzles(DT)
		game.narrative.tick(DT)


func _walk(to: Vector3, max_steps := 360) -> Vector3:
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


func _count_solids(node: Node) -> int:
	return node.find_children("*", "StaticBody3D", true, false).size()


func _sentences(text: String) -> int:
	var clean := text.strip_edges().trim_prefix("...").trim_suffix("...")
	var n := 0
	for ch in clean:
		if ch == "." or ch == "?" or ch == "!":
			n += 1
	return maxi(1, n)


func _has_word(text: String, word: String) -> bool:
	var rx := RegEx.new()
	rx.compile("\\b" + word + "\\b")
	return rx.search(text.to_lower()) != null


func _check_lines() -> void:
	var ilse_lines: Array[String] = [
		IlseRoots.XII_OPEN, IlseRoots.XII_REPLY,
		IlseRoots.XIV_REPLY, IlseRoots.XVI_OPEN,
	]
	for v in IlseRoots.XIV_OPEN.values():
		ilse_lines.append(str(v))
	for v in IlseRoots.XVI_REPLIES.values():
		ilse_lines.append(str(v))
	for line in ilse_lines:
		_check(line == line.to_lower(), "Ilse line must be lowercase: " + line)
		_check(line.begins_with("...") and line.ends_with("..."), "Ilse line needs trailing dots: " + line)
		_check(line.contains("love"), "Ilse line should say 'love': " + line)
		_check(not line.contains("—"), "No em dashes in Ilse line: " + line)
		_check(_sentences(line) <= 2, "Ilse line exceeds 2 sentences: " + line)
		for forbidden in ["hesk", "pip", "mara", "tomas"]:
			_check(not _has_word(line, forbidden), "Private/unknown name '%s' in Ilse line: %s" % [forbidden, line])
	for cline in [IlseRoots.XII_CAELEN, IlseRoots.XIV_CAELEN, IlseRoots.XVI_CAELEN]:
		_check(not cline.contains("—"), "No em dashes in Caelen line: " + cline)
		_check(cline.length() <= 60, "Caelen line should be short: " + cline)
	for cap in IlseRoots.KNOCK_CAPTIONS:
		_check(not str(cap).contains("—"), "No em dashes in caption: " + str(cap))


func _verify_absent_on_other_routes(cid: String, st: Dictionary) -> void:
	for heart in ["caelen", ""]:
		game.narrative.clear_chapter()
		_set_heart(heart)
		st["ilse_heard"] = false
		st["ilse_knocked"] = false
		IlseRoots.build(game, game.level_root, st)
		_check(IlseRoots.runtime(game).is_empty(), "No root should exist on route '%s' in %s" % [heart, cid])
		_place(IlseRoots.SITES[cid].pos + Vector3(0.0, 0.0, 0.8))
		_step(0.3)
		_check(not bool(st.ilse_heard) and not bool(st.ilse_knocked), "No state mutation on route '%s' in %s" % [heart, cid])
		_check(IlseRoots.interact(game, false) == "", "No prompt on route '%s' in %s" % [heart, cid])
		_check(not game.narrative.is_group_live(IlseRoots.GROUP), "No IlseRoots speech on route '%s' in %s" % [heart, cid])
	_set_heart("ilse")
	st["ilse_heard"] = false
	st["ilse_knocked"] = false
	IlseRoots.build(game, game.level_root, st)


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await _frames(3)
	# With an older save the game opens on its menu; the roots wait behind it.
	paused = false
	game.pause_menu.hide()

	_check_lines()

	# =========================================================================
	# 1. Full chapter build check on route "caelen" (real _load_chapter): NOTHING added.
	# =========================================================================
	var st_caelen := await _load_fresh("ch16_expedition", "caelen")
	_check(IlseRoots.runtime(game).is_empty(), "Full chapter build on 'caelen' adds nothing")
	_place(IlseRoots.SITES.ch16_expedition.pos + Vector3(0.0, 0.0, 0.8))
	_step(0.4)
	_check(not bool(st_caelen.ilse_heard) and not game.narrative.is_group_live(IlseRoots.GROUP), "Silent on 'caelen' route")

	# =========================================================================
	# 2. Chapter XII (House garden): gated on planted + today, waiting, knock,
	#    reload at each stage, walk-past, capsule clearance, other routes.
	# =========================================================================
	var st12 := await _load_fresh("ch12_house", "ilse")
	var rt12 := IlseRoots.runtime(game)
	_check(not rt12.is_empty(), "XII root should build on heart='ilse'")
	_check(_count_solids(rt12.holder) == 0, "XII root must add zero solid colliders")
	_check(not (rt12.holder as Node3D).visible, "XII root must hide before ironwood is planted")
	_place(IlseRoots.SITES.ch12_house.pos + Vector3(-0.8, 0.0, 0.0))
	_step(0.3)
	_check(not bool(st12.ilse_heard), "XII root must stay silent before ironwood stands")

	# Earn garden_planted through the real assembled chapter (take cutting, plant, shift to Today).
	_place(Vector3(18.0, 0.0, 0.0))
	_check(House.shift(game), "Shift to Yesterday in conservatory vestibule")
	_place(Garden.SEED_POS)
	_check(House.interact(game, false).contains("TAKE"), "Existing cutting prompt intact")
	House.interact(game, true)
	_check(bool(st12.garden_has_seed), "Cutting taken")
	_place(Garden.PLANTER_POS)
	_check(House.interact(game, false).contains("PLANT"), "Existing planter prompt intact")
	House.interact(game, true)
	_check(bool(st12.garden_planted), "Ironwood planted in Yesterday")
	_step(0.45)  # Also clears House shift cooldown (0.36 s).
	_check(not (rt12.holder as Node3D).visible and not bool(st12.ilse_heard), "XII root stays hidden in Yesterday after planting")

	# Shift to Today right at PLANTER_POS — wait during chapter title and busy dialogue first!
	game.narrative.chapter_timer = 2.0
	_check(House.shift(game), "Shift to Today at PLANTER_POS")
	_check(not bool(st12.yesterday), "Now in Today")
	_check((rt12.holder as Node3D).visible, "XII root appears in Today once ironwood stands")
	_step(0.25)
	_check(not bool(st12.ilse_heard), "Must wait during chapter title")
	game.narrative.chapter_timer = 0.0
	game.narrative.say("OTHER", "Hold on.", 5.0)
	_step(0.25)
	_check(not bool(st12.ilse_heard), "Must not speak over another line")

	# Walk away while busy -> gives up quietly; return when quiet -> speaks!
	await _walk(Vector3(24.0, 0.0, 6.0), 220)
	game.narrative.clear_chapter()
	_step(0.25)
	_check(not bool(st12.ilse_heard), "Gives up quietly if Caelen walks on while waiting")

	# Walk a real player capsule back from the main route to the ironwood foot & ramp.
	_check(_can_walk(Vector3(31.2, 0.0, 10.6), Vector3(32.2, 0.0, 9.2)), "Route past XII root must stay unobstructed")
	_check(_can_walk(Vector3(32.2, 0.0, 9.2), Vector3(32.8, 0.0, 7.6)), "Route from XII root to ironwood bough unobstructed")
	await _walk(Vector3(31.8, 0.0, 10.35), 280)
	_step(0.15)
	_check(bool(st12.ilse_heard), "XII root speaks once Caelen walks within 3 m in quiet Today")
	_check(rt12.said.size() == 1, "XII recorded 1 opening line (got %d)" % rt12.said.size())
	if rt12.said.size() >= 1:
		_check(rt12.said[0][0] == "THE GARDEN — ILSE'S VOICE", "XII speaker label matches house style")
		_check(rt12.said[0][1] == IlseRoots.XII_OPEN, "XII opening line matches")
	_check(House.interact(game, false) == IlseRoots.PROMPT, "Exact prompt [ E ] KNOCK BACK offered after hearing")
	_check(game.narrative.get_active_line().get("speaker") == "THE GARDEN — ILSE'S VOICE", "XII opening line active in subtitle lane")

	# Walked past it: player can climb the ironwood bough to SE Landing without ever knocking.
	var climb := await _walk(Vector3(32.8, 0.0, 7.6), 160)
	climb = await _walk(Vector3(46.2, 4.2, 7.6), 360)
	_check(climb.x > 45.0 and climb.y >= 4.0, "Can walk past XII root and climb ironwood bough (ended at %s)" % str(climb))

	# Reload at stage 1 (heard, not knocked): no repeat line, prompt still available.
	var snap12_s1 := Save.serialize_game(game)
	game._restore_game(snap12_s1, "")
	await _frames(2)
	game.narrative.clear_chapter()
	game.narrative.chapter_timer = 0.0
	st12 = game._state()
	rt12 = IlseRoots.runtime(game)
	_place(Vector3(31.9, 0.0, 10.35))
	_step(0.3)
	_check(bool(st12.ilse_heard) and not bool(st12.ilse_knocked), "XII stage 1 preserved on reload")
	_check(rt12.said.is_empty() and not game.narrative.is_busy(), "XII reload at stage 1 must not repeat opening line")
	_check(House.interact(game, false) == IlseRoots.PROMPT, "XII stage 1 reload still offers [ E ] KNOCK BACK")

	# Knock back: check rhythm, caption, pulse, no double-trigger, Caelen + Ilse reply.
	_cues().clear()
	game._use()
	_check(bool(st12.ilse_knocked), "Knocking commits ilse_knocked immediately")
	_check(House.interact(game, false) == "", "Prompt hides immediately after knocking")
	_check(str(game.labels.message.text).contains("KNOCK"), "Knock shows immediate caption")
	# Hammer E during knock animation — must NOT double-trigger!
	for _k in 5:
		game._use()
	_check((rt12.pulse_rings[0] as Node3D).visible and not (rt12.pulse_rings[rt12.pulse_rings.size() - 1] as Node3D).visible,
		"Outward pulse starts at opening before reaching outer runner tips")
	_step(0.60)
	_check(_cues().count("lever") == 2, "Second tap fires at 0.55 s (got %d)" % _cues().count("lever"))
	_step(0.25)
	_check(_cues().count("lever") == 3, "Third tap fires at 0.78 s (got %d)" % _cues().count("lever"))
	_check((rt12.waves as Array).size() > 0, "Visible pulse wave travelling outward along the runners")
	_step(0.60)
	_check(_cues().count("lever") == 4, "Fourth tap fires at 1.33 s (once, twice, once; got %d)" % _cues().count("lever"))
	_check(str(game.labels.message.text).contains("ONCE, TWICE, ONCE"), "Final knock caption displays rhythm")
	_step(0.95)
	_check(rt12.said.size() == 2, "Knock delivers Caelen line + Ilse answer (got %d)" % rt12.said.size())
	if rt12.said.size() >= 2:
		_check(rt12.said[0][0] == "CAELEN" and rt12.said[0][1] == IlseRoots.XII_CAELEN, "Caelen tells her he planted it")
		_check(rt12.said[1][0] == "THE GARDEN — ILSE'S VOICE" and rt12.said[1][1] == IlseRoots.XII_REPLY, "Ilse answers warmly")
	_check(not bool(rt12.knocking), "Knock sequence finishes cleanly")

	# Reload at stage 2 (knocked): silent, no prompt, state intact.
	var snap12_s2 := Save.serialize_game(game)
	game._restore_game(snap12_s2, "")
	await _frames(2)
	game.narrative.clear_chapter()
	game.narrative.chapter_timer = 0.0
	st12 = game._state()
	rt12 = IlseRoots.runtime(game)
	_place(Vector3(31.9, 0.0, 10.35))
	_step(0.3)
	_check(bool(st12.ilse_heard) and bool(st12.ilse_knocked), "XII stage 2 preserved on reload")
	_check(rt12.said.is_empty() and House.interact(game, false) == "", "XII stage 2 reload repeats nothing")
	_verify_absent_on_other_routes("ch12_house", st12)
	# Restore XII knocked state for XVI counting tests.
	st12["ilse_heard"] = true
	st12["ilse_knocked"] = true

	# =========================================================================
	# 3. Chapter XIV (Fleshworks drain): live true fact, invalidation when false,
	#    in-fight gating, real capsule walk, nearby prompts intact, other routes.
	# =========================================================================
	game.level_states["ch13_iron"] = {"engine_choice": "burn", "engine_done": true}
	var st14 := await _load_fresh("ch14_flesh", "ilse")
	var rt14 := IlseRoots.runtime(game)
	_check(not rt14.is_empty(), "XIV drain root builds on heart='ilse'")
	_check(_count_solids(rt14.holder) == 0, "XIV drain adds zero solid colliders")
	_check(_can_walk(Vector3(0.0, 0.0, 20.0), Vector3(0.0, 0.0, 4.0)), "Main Breathing Hall corridor unobstructed")
	_check(_can_walk(Vector3(0.0, 0.0, 14.0), Vector3(-2.8, 0.0, 12.0)), "Walk to XIV drain unobstructed")

	# Verify the primary fact is ACTUALLY TRUE in the assembled chapter right now!
	var aco := IlseRoots._find_live_enemy(game, "flesh_lung_aco_0")
	_check(aco != null and aco.global_position.x < -12.0 and aco.global_position.z > 0.0,
		"Assembled XIV really has live flesh_lung_aco_0 behind left wall of west room")
	_check(IlseRoots.xiv_fact(game, st14) == "lung_ambush", "Primary XIV fact is lung_ambush")

	# In a fight -> she waits quietly.
	_place(Vector3(-2.3, 0.0, 12.0))
	game.hurt_cooldown = 1.0
	_step(0.25)
	_check(not bool(st14.ilse_heard), "XIV root waits during combat/damage")
	game.hurt_cooldown = 0.0

	# Walk from main hall corridor past the drain while quiet -> she warns about the blind-corner enemy!
	await _walk(Vector3(0.0, 0.0, 18.0), 180)
	await _walk(Vector3(-1.6, 0.0, 12.0), 220)
	_step(0.15)
	_check(bool(st14.ilse_heard), "XIV drain speaks when walking past on main route")
	if rt14.said.size() >= 1:
		_check(rt14.said[0][0] == "THE DRAIN — ILSE'S VOICE", "XIV speaker label correct")
		_check(rt14.said[0][1] == IlseRoots.XIV_OPEN.lung_ambush, "XIV warns of live blind-corner enemy")
	_check(Flesh.interact(game, false) == IlseRoots.PROMPT, "XIV offers [ E ] KNOCK BACK")

	# Knock back in XIV.
	game._use()
	_step(2.2)
	_check(bool(st14.ilse_knocked), "XIV knock committed")
	_check(rt14.said.size() == 3, "XIV recorded open + Caelen + Ilse reply (got %d)" % rt14.said.size())
	if rt14.said.size() >= 3:
		_check(rt14.said[1][1] == IlseRoots.XIV_CAELEN and rt14.said[2][1] == IlseRoots.XIV_REPLY, "XIV Caelen + Ilse reply delivered")

	# Nearby existing prompts in Breathing Hall still work untouched!
	_place(Flesh.Hall.SEAT + Vector3(-1.0, 0.0, 0.0))
	_check(Flesh.interact(game, false).contains("BRASS HAND"), "Existing Breathing Hall seat prompt untouched")

	# Fact invalidation on the SAME live assembled chapter:
	# Kill flesh_lung_aco_0 -> must NOT say lung_ambush; switches to lung_windway (verified real).
	if aco != null:
		game._damage_enemy(aco, 99999, false)
	await _frames(2)
	st14.ilse_heard = false
	st14.ilse_knocked = false
	rt14.said.clear()
	game.narrative.clear_chapter()
	var lung_rt := Lung.runtime(game)
	# His cry woke the neighbours: she waits until they have let it go.
	_place(Vector3(-2.0, 0.0, 12.0))
	_step(0.15)
	_check(rt14.said.is_empty(), "XIV root waits while the neighbours look for him")
	_place(Vector3(0.0, 0.0, 90.0))
	var calm := 0.0
	while calm < 30.0 and game.enemies.any(func(e: CharacterBody3D) -> bool: return float(e.get_meta("sensed_time", 0.0)) > 0.0):
		calm += DT
		for e: CharacterBody3D in game.enemies.duplicate():
			AI._update_enemy(game, e, game.player, DT, game.elapsed + calm)
	_check(calm > 1.0 and calm < 12.0, "the neighbours let it go (%.1f s)" % calm)
	_check((lung_rt.gate as StaticBody3D).collision_layer != 0, "Windway gate is genuinely shut when she mentions the wheel")
	_check(IlseRoots.xiv_fact(game, st14) == "lung_windway", "Once acolyte is dead, XIV switches to lung_windway")
	_place(Vector3(-2.0, 0.0, 12.0))
	_step(0.15)
	_check(rt14.said.size() == 1 and rt14.said[0][1] == IlseRoots.XIV_OPEN.lung_windway, "XIV gives windway fact when ambush is gone")

	# Open windway -> switches to loom_warden (burn route), then core_valve, then fallback.
	st14.lung_windway = true
	_check(IlseRoots.xiv_fact(game, st14) == "loom_warden", "Switches to loom_warden when west facts spent on burn route")
	st14.lung_done = true
	st14.loom_done = true
	_check(IlseRoots.xiv_fact(game, st14) == "core_valve", "Switches to core_valve once both wings done")
	st14.core_done = true
	_check(IlseRoots.xiv_fact(game, st14) == "fallback", "Uses fallback once all rooms cleared")
	_verify_absent_on_other_routes("ch14_flesh", st14)

	# =========================================================================
	# 4. Chapter XVI (Road out of the city): 0, 1, and 2 knocks, buds opening &
	#    staying open after reload, real capsule walk, nearby LOG prompt intact,
	#    old saves + float coercion, reduced_motion & reduced_effects.
	# =========================================================================
	game.level_states["ch12_house"] = {"ilse_knocked": false}
	game.level_states["ch14_flesh"] = {"ilse_knocked": false}
	var st16 := await _load_fresh("ch16_expedition", "ilse")
	_check(_can_walk(Vector3(0.0, 0.0, 35.0), Vector3(0.0, 0.0, 27.0)), "Path to LOG unobstructed")
	_check(_can_walk(Vector3(0.0, 0.0, 27.0), Vector3(-1.8, 0.0, 22.4)), "Path from LOG to XVI crack unobstructed")
	_place(Vector3(0.0, 0.0, 27.0))
	_check(Exp.interact(game, false).contains("FIELD BOOK"), "Existing Captain's Field Book prompt untouched")

	for prev_knocks in [0, 1, 2]:
		game.level_states["ch12_house"] = {"ilse_knocked": prev_knocks >= 1}
		game.level_states["ch14_flesh"] = {"ilse_knocked": prev_knocks >= 2}
		_check(IlseRoots.knocks_before_xvi(game) == prev_knocks, "knocks_before_xvi reads %d" % prev_knocks)
		st16.ilse_heard = false
		st16.ilse_knocked = false
		game.narrative.clear_chapter()
		game.narrative.chapter_timer = 0.0
		IlseRoots.build(game, game.level_root, st16)
		var rt16 := IlseRoots.runtime(game)
		_check(not rt16.is_empty() and _count_solids(rt16.holder) == 0, "XVI crack root builds with zero colliders")
		_check(is_zero_approx(float(rt16.bloom)) and not (rt16.buds[0].flower as Node3D).visible, "XVI buds start closed before knock")
		if prev_knocks == 0:
			await _walk(Vector3(-1.8, 0.0, 22.4), 240)
		else:
			_place(Vector3(-1.8, 0.0, 22.4))
		_step(0.15)
		_check(bool(st16.ilse_heard), "XVI speaks on arrival at crack (%d prev knocks)" % prev_knocks)
		if rt16.said.size() >= 1:
			_check(rt16.said[0][0] == "THE ROAD — ILSE'S VOICE" and rt16.said[0][1] == IlseRoots.XVI_OPEN, "XVI opening line correct")
		_check(Exp.interact(game, false) == IlseRoots.PROMPT, "XVI offers [ E ] KNOCK BACK")
		game._use()
		_step(2.4)
		_check(bool(st16.ilse_knocked), "XVI knock committed (%d)" % prev_knocks)
		_check(rt16.said.size() == 3, "XVI recorded 3 lines (%d)" % prev_knocks)
		if rt16.said.size() >= 3:
			_check(rt16.said[1][1] == IlseRoots.XVI_CAELEN, "XVI Caelen line matches (%d)" % prev_knocks)
			_check(rt16.said[2][1] == IlseRoots.XVI_REPLIES[prev_knocks], "XVI reply matches %d earlier knocks" % prev_knocks)
		_check(float(rt16.bloom) >= 0.95 and (rt16.buds[0].flower as Node3D).visible, "XVI buds open after knock (%d)" % prev_knocks)

	# Reload XVI after knocking -> buds stay open, no repeated line, no prompt.
	var snap16 := Save.serialize_game(game)
	game._restore_game(snap16, "")
	await _frames(2)
	game.narrative.clear_chapter()
	game.narrative.chapter_timer = 0.0
	var rt16_re := IlseRoots.runtime(game)
	_place(Vector3(-1.8, 0.0, 22.4))
	_step(0.3)
	_check(is_equal_approx(float(rt16_re.bloom), 1.0) and (rt16_re.buds[0].flower as Node3D).visible, "XVI buds stay open after reload")
	_check(rt16_re.said.is_empty() and Exp.interact(game, false) == "", "XVI reload repeats nothing")

	# =========================================================================
	# 5. Old saves (missing keys & JSON floats), reduced_motion / reduced_effects.
	# =========================================================================
	var old_snap := Save.serialize_game(game)
	old_snap.level_states.ch16_expedition.erase("ilse_heard")
	old_snap.level_states.ch16_expedition.erase("ilse_knocked")
	old_snap.level_states.ch12_house["ilse_knocked"] = 1.0
	old_snap.level_states.ch14_flesh["ilse_knocked"] = 0.0
	game._restore_game(old_snap, "")
	await _frames(2)
	var st_old: Dictionary = game._state()
	_check(st_old.get("ilse_heard") == false and st_old.get("ilse_knocked") == false, "Old save missing keys default cleanly to false")
	_check(IlseRoots.knocks_before_xvi(game) == 1, "Float 1.0 / 0.0 from JSON save coerced cleanly")

	# Reduced motion & reduced effects honoured live.
	var rt_acc := IlseRoots.runtime(game)
	_place(Vector3(-1.8, 0.0, 22.4))
	game.narrative.clear_chapter()
	game.narrative.chapter_timer = 0.0
	game.settings["reduced_motion"] = false
	game.settings["reduced_effects"] = false
	_step(0.2)
	game._use()
	_step(0.05)
	var normal_light := (rt_acc.light as OmniLight3D).light_energy
	var normal_bark := (rt_acc.bark_mat as StandardMaterial3D).emission_energy_multiplier
	game.settings["reduced_motion"] = true
	game.settings["reduced_effects"] = true
	_step(0.05)
	_check((rt_acc.root_rig as Node3D).rotation == Vector3.ZERO, "reduced_motion suppresses root sway")
	_check(is_equal_approx(float(rt_acc.bloom), 1.0), "reduced_motion opens XVI buds immediately without animation")
	_check((rt_acc.light as OmniLight3D).light_energy < normal_light, "reduced_effects softens root light (%.2f vs %.2f)" % [(rt_acc.light as OmniLight3D).light_energy, normal_light])
	_check((rt_acc.bark_mat as StandardMaterial3D).emission_energy_multiplier < normal_bark, "reduced_effects softens bark glow")

	# Chapter restart rolls back ilse_heard and ilse_knocked.
	var fresh_def := Registry.default_state("ch16_expedition")
	_check(fresh_def.get("ilse_heard") == false and fresh_def.get("ilse_knocked") == false, "Chapter restart default_state rolls back flags")

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("ILSE ROOTS PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("ILSE ROOTS FAILED %d/%d" % [failures.size(), checks])
		quit(1)
