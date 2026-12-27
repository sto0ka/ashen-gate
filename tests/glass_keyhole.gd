extends SceneTree

## The real IX prompt dispatcher, player, saves, guards and collision world.
const Glass = preload("res://scripts/chapters/chapter_9_glass.gd")
const Key = Glass.PARTS.keyhole
const King = preload("res://scripts/depth/king_voice.gd")
const Save = preload("res://scripts/save_system.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const CENTRE := Vector3(8, 4.05, 9)
const LEFT := CENTRE + Vector3.LEFT
const RIGHT := CENTRE + Vector3.RIGHT
var g
var failures := 0
var checks := 0


func _initialize():
	create_timer(150.).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _check(ok: bool, why: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", why)


func _rt() -> Dictionary:
	return g.level_root.get_meta(Key.META)


func _load(lock: String, heart: String, choice := ""):
	g.level_states.ch4_hollow.lk_choice = lock
	g.level_states.ch5_orchard.heart_choice = heart
	var st := Registry.default_state("ch9_glass")
	if choice != "":
		st.merge({"clinic_done": true, "rail_done": true, "crown_done": true,
			"crown_choice": choice, "clinic_filed": true, "rail_filed": true, "crown_filed": true}, true)
	g.level_states.ch9_glass = st
	g._load_chapter("ch9_glass", true, false)
	await physics_frame
	g.narrative.clear_chapter()
	g._capture_chapter_entry()


func _reload(stage: String):
	_check(Save.write_save(g), "save " + stage)
	g._load_game()
	await physics_frame
	_check(g._state().keyhole == stage, "reload " + stage)
	_check(not g.narrative.is_group_live(Key.META), "silent rebuild " + stage)
	_check(_rt().paper.visible == (stage != ""), "paper restored " + stage)
	_check(_rt().door.visible == (stage not in ["short", "open", "posted"]), "door restored " + stage)


func _place(at: Vector3):
	g.player.position = at
	g.player.velocity = Vector3.ZERO


func _prompt(at: Vector3, word: String, use := false):
	_place(at)
	g._update_prompt()
	_check(word in g.labels.prompt.text, "%s at %s, got %s" % [word, at, g.labels.prompt.text])
	if use:
		g._use()


## The way out waits until nobody is speaking.
func _hear_out():
	g.narrative.set_gameplay_hud_visible(true)
	for i in 900:
		if not g.narrative.is_speaking():
			return
		g.narrative.tick(.1)


func _line(words: String):
	g.narrative.tick(.016)
	var live: Dictionary = g.narrative.get_active_line()
	_check(live.get("speaker") == "A VOICE BEYOND THE GATE" and live.get("line") == words, "voice: " + str(live))
	for route in ["barge", "mark"]:
		for row in King.candidates("ch9_glass", route, true, false):
			_check(row[1] != words, "separate death lines")
	g.narrative.clear_dialogue()


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .4
	capsule.height = 1.7
	q.shape = capsule
	q.transform = Transform3D(Basis(), a + Vector3.UP * .92)
	q.motion = b - a
	q.collision_mask = Glass.L.LAYER_WORLD
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= .999


func _route(points: Array):
	for i in points.size() - 1:
		_check(_clear(points[i], points[i + 1]), "walk %s to %s" % [points[i], points[i + 1]])


func _walk(x: float, z: float):
	var player: CharacterBody3D = g.player
	for i in 550:
		var offset := Vector3(x, player.position.y, z) - player.position
		if offset.length() < .08:
			return
		player.velocity = offset.limit_length(.095) * 60. + Vector3.UP * (-.4 if player.is_on_floor() else player.velocity.y - .3)
		player.move_and_slide()
	_check(false, "blocked at %s toward (%s, %s)" % [player.position, x, z])


func _run():
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	g.story_flags.append("hesk_home")
	await _load("", "")
	var old := Save.serialize_game(g)
	old.level_states.ch9_glass.erase("keyhole")
	old.level_states.ch4_hollow.erase("lk_choice")
	_check(Save._write_json(Save.QUICKSAVE_PATH, old), "legacy save")
	g._load_game()
	await physics_frame
	_prompt(CENTRE, "LOCKED", true)
	_check(not _rt().light.visible and not _rt().paper.visible and not g.narrative.is_group_live(Key.META), "unknown lock stays ordinary")
	_check(g._state().keyhole == "", "legacy default")
	await _load("barge", "caelen")
	_prompt(Glass.CACHE, "TOLL BOX")
	_prompt(Vector3(-24, .08, -54.5), "SEALED")
	_route([Vector3(11,4,9), CENTRE, Glass.CACHE + Vector3.RIGHT * 1.4])
	_route([Vector3(-19,0,0), Vector3(19,0,0)])
	_route([Vector3(-24,0,-46), Vector3(-24,0,-54.5)])
	_place(CENTRE)
	g._update_puzzles(.05)
	_check(g._state().keyhole == "" and not g.narrative.is_group_live(Key.META), "walk past")
	_check(_rt().light.visible and not _clear(CENTRE, Vector3(8,4,6)), "warm and locked")
	_check(Key.interact(g) != "" and Glass.guide(g, g._state()).target != Key.DOOR, "optional")
	_place(Vector3(8, .08, 8))
	_check(Key.interact(g, true).is_empty(), "no use from under the bridge")
	_prompt(CENTRE, "WARM", true)
	_line(Key.OFFER)
	for i in 8:
		g._use()
	_check(g._state().keyhole == "offered" and _rt().paper.visible, "repeated use neither agrees nor refuses")
	g.narrative.tick(.016)
	_check(g.narrative.get_active_line().get("line") == Key.ORDER and g.narrative.queue.is_empty(), "one signed page")
	_check("Caelen" in Key.ORDER and "Palace" in Key.ORDER and "Vaelor" in Key.ORDER, "subject, payer, signature")
	await _reload("offered")
	_prompt(RIGHT, "LEAVE IT SHUT", true)
	_line(Key.REFUSAL)
	await _reload("shut")
	_check(not _rt().light.visible and not _rt().has("screen") and not _clear(CENTRE, Vector3(8,4,6)), "declined")
	_prompt(LEFT, "READ THE PALACE", true)
	_check(g._state().keyhole == "shut", "refusal holds")
	await _load("barge", "ilse")
	_place(Vector3(11, .05, 20))
	_walk(11, 9)
	_walk(8, 9)
	_check(g.player.position.y > 3.9, "climbed the existing stair")
	g._use()
	_line(Key.OFFER)
	_walk(7, 9)
	g._use()
	_check(g._state().keyhole == "open" and not g._state().rail_done and not g._state().clinic_done, "opened without seals")
	await physics_frame
	_walk(8, 9)
	_walk(8, -16)
	_check(g.player.position.y > 3.9, "walked over the guard post")
	await _reload("open")
	_check(g.player.position.y > 3.9 and _rt().screen.visible, "midspan save")
	_walk(8, -31)
	_walk(8, -32.5)
	_check(g.player.position.y < .3, "land on bank plaza")
	_prompt(Glass.PARTS.crown.BREAKER_USE, "BREAKER")
	_check(not _clear(Vector3(-24,0,-46), Vector3(-24,0,-54)), "direct lane occupied")
	for x in [-30, -18]:
		_route([Vector3(-24,0,-47), Vector3(x,0,-49), Vector3(x,0,-53), Vector3(-24,0,-54)])
	_place(Vector3(-24, .05, -53))
	g._update_puzzles(.05)
	_check(g._state().keyhole == "posted" and "ONE PORTRAIT" in g.labels.message.text, "one plate charged")
	_check(not _rt().screen.visible and "PALACE" in _rt().receipt.text, "receipt replaces shutter")
	await _reload("posted")
	_check(not _rt().screen.visible and not _rt().iris.visible, "posted on reload")
	_check(_clear(Vector3(-24,0,-46), Vector3(-24,0,-54)), "direct lane restored")
	g._message("test", 2)
	g._update_puzzles(.05)
	_check(g.labels.message.text == "test", "never charged twice")
	g._restart_chapter()
	await physics_frame
	_check(g._state().keyhole == "" and not _rt().has("screen") and _rt().door.visible, "restart rolls back")
	for choice in ["remember", "forgive", "hold"]:
		await _load("barge", "caelen", choice)
		_prompt(CENTRE, "WARM", true)
		_prompt(LEFT, "PORTRAIT", true)
		_hear_out()
		_prompt(Vector3(-24, .05, -54.5), "CITY WALL")
		g._update_puzzles(.05)
		_check(g._state().keyhole == "posted" and g._state().crown_choice == choice, "north gate after " + choice)
		_hear_out()
		_prompt(Vector3(-24, .05, -54.5), "CITY WALL")
	await _load("mark", "caelen")
	_prompt(CENTRE, "LOOSE BOLT", true)
	_line(Key.BLIND)
	_check(not _rt().light.visible and _rt().rattle > 0 and _rt().bolt.rotation.z != 0, "blind test visible")
	_check("Caelen" not in Key.BLIND and "lock-smith" not in Key.BLIND, "no recognition")
	await _reload("loose")
	_check(_rt().bolt.rotation.z != 0 and _rt().rattle == 0., "bolt stays loose without replay")
	_prompt(LEFT, "SHORT SPAN", true)
	await physics_frame
	var guard: CharacterBody3D = g.level_root.get_meta("parish").guards.back()
	var stop := Vector3(8,4,Key.SHORT_END)
	_check(guard.get_meta("sensed_target", null) == stop, "guard heard the far end")
	var before := guard.position
	for i in 30:
		g._update_enemies(1. / 60.)
	_check(guard.get_meta("tactical_mode", "") == "investigate" and guard.position.distance_to(stop) < before.distance_to(stop) - .5, "real guard investigates the landing")
	_check(not _rt().has("screen") and g._state().keyhole == "short", "no plate")
	await _reload("short")
	_check(not _rt().has("screen") and g.noise_events.is_empty(), "no second lure")
	_route([CENTRE, Vector3(8,4,-11)])
	_place(CENTRE)
	_walk(8,-16)
	_check(g.player.position.y < .3, "short span drops by the guards")
	await _load("mark", "ilse")
	g.settings.reduced_motion = true
	g.settings.reduced_effects = true
	_prompt(CENTRE, "LOOSE BOLT", true)
	_check(_rt().rattle == 0 and _rt().bolt.rotation.z != 0 and "RATTLES" in g.labels.message.text, "static and captioned")
	g.audio_3d.stop_all()
	g.free()
	await process_frame
	print("GLASS KEYHOLE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
