extends SceneTree
## Grafting Hospital of the Orchard of Voices (Chapter V, west wing). Builds the
## district alone in a fresh level root, so the test does not depend on the hub,
## the wind mill or the finale.
const Hospital = preload("res://scripts/chapters/orchard_hospital.gd")
var game
var fails: Array[String] = []


func _initialize():
	create_timer(240).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
		printerr("HOSPITAL CHECK FAILED: ", what)


func _fresh(extra := {}) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.level_root = Node3D.new()
	game.add_child(game.level_root)
	for list in [game.enemies, game.pickups, game.breakables, game.inscriptions, game.torches, game.noise_events]:
		list.clear()
	game.chapter_id = "ch5_orchard"
	game.level_root.set_meta("chapter_id", game.chapter_id)
	var st := {"dead": [], "taken": [], "broken": [], "checkpoint_id": ""}
	if ChapterRegistry.CHAPTERS.has("ch5_orchard"):
		st = ChapterRegistry.default_state("ch5_orchard")
	st.merge(extra, true)
	game.level_states["ch5_orchard"] = st
	game.player.global_position = Vector3(-18.4, .05, 0)
	game.player.velocity = Vector3.ZERO
	Hospital.build(game, game.level_root, st)
	await physics_frame
	await physics_frame
	return game._state()


func _use_at(pos: Vector3) -> String:
	game.player.global_position = pos
	var prompt: String = Hospital.interact(game)
	Hospital.interact(game, true)
	return prompt


func _tick(st: Dictionary, phase: String, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		Hospital.step(game, st, .1, phase)
		PhysicsSandbox.tick_noises(game.noise_events, .1)
		t += .1


func _guide_ok(st: Dictionary, what: String) -> void:
	var g: Dictionary = Hospital.guide(st)
	_check(str(g.text).length() <= 42 and g.target is Vector3, "guide text fits (%s): %s" % [what, g.text])


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch1_court", true, false)
	await physics_frame
	game.story_flags.append("hesk_recorded")
	var st: Dictionary = await _fresh()
	var room: Dictionary = game.level_root.get_meta(Hospital.META)
	_check(room.knot.collision_layer != 0, "knot starts shut")
	_check(Hospital.guide(st).target == Hospital.BEDS[1][1], "guide starts at Ilse")
	_guide_ok(st, "start")

	# The east doorway is clear of colliders for the parent's bridge.
	var query := PhysicsShapeQueryParameters3D.new()
	var probe := BoxShape3D.new()
	probe.size = Vector3(2.4, 4.4, 5.9)
	query.shape = probe
	query.transform = Transform3D(Basis(), Vector3(-19.2, 2.45, 0))
	query.exclude = [game.player.get_rid()]
	var hits: Array = game.player.get_world_3d().direct_space_state.intersect_shape(query, 16)
	var names: Array = hits.map(func(h): return str(h.collider.name))
	_check(hits.is_empty(), "east doorway x -18..-20.4 z -3..3 clear, found %s" % [names])

	# Walk in, see Ilse at work, and walk the whole gallery loop.
	for edge: float in [-2.6, 2.6]:
		game.player.global_position = Vector3(-18.3, .05, edge)
		await _walk(Vector3(-22, 0, edge))
	await _walk(Vector3(-26, 0, 0))
	await _walk(Vector3(-30, 0, 0))
	_tick(st, "calm", .2)
	_check(room.witnessed.has("ward"), "ward scene starts as you walk in")
	_tick(st, "calm", 12)
	_check(room.queue.is_empty(), "Ilse's song plays out while you keep control")
	for p in [Vector3(-26, 0, -1), Vector3(-26, 0, -13.6), Vector3(-37, 3.2, -13.6), Vector3(-46.4, 3.2, -13.6),
			Vector3(-46.4, 3.2, 0)]:
		await _walk(p)
	_tick(st, "calm", .2)
	_check(st.get("hosp_window", false) or game.story_flags.has("hosp_window"), "observation window witnessed")
	for p in [Vector3(-46.4, 3.2, 13.6), Vector3(-37, 3.2, 13.6), Vector3(-26.8, 0, 13.6), Vector3(-26.8, 0, 2)]:
		await _walk(p)
	_check(game.player.global_position.y < .5, "loop returns to the ward floor")
	# The gallery is also an escape route if the player comes up from the south.
	for p in [Vector3(-26.8, 0, 13.6), Vector3(-37, 3.2, 13.6), Vector3(-46.4, 3.2, 13.6),
			Vector3(-46.4, 3.2, -13.6), Vector3(-37, 3.2, -13.6), Vector3(-26, 0, -13.6),
			Vector3(-26, 0, -1)]:
		await _walk(p)
	_check(game.player.global_position.y < .5, "reverse loop returns to the ward floor")
	# Gallery secrets.
	_check(_use_at(Hospital.BOOK + Vector3(0, .05, .6)).contains("CASE BOOK"), "case book prompt")
	_check(game.story_flags.has("hosp_case_book"), "case book read")
	_check(_use_at(Hospital.SAPLING + Vector3(0, .05, -.6)).contains("SAPLING"), "sapling prompt")
	_check(Hospital._sapling_text(game, st).contains("PIP"), "Hesk callback, public record")
	# The knot holds without the puzzle.
	game.player.global_position = Vector3(-46.5, .05, 0)
	await _walk(Vector3(-50, 0, 0), false)
	_check(game.player.global_position.x > -47.6, "root knot blocks the theatre")

	# Meet Ilse, read charts, turn dials. Wrong beds do nothing.
	_check(_use_at(Hospital.BEDS[1][1] + Vector3(-.3, .05, -.9)).contains("ILSE"), "Ilse prompt")
	_check(st.get("hosp_met", false) and game.story_flags.has("hosp_ilse"), "met Ilse")
	_guide_ok(st, "charts")
	for bed in [1, 2, 3]:
		var cot: Vector3 = Hospital.BEDS[bed][0]
		_check(_use_at(cot + Vector3(0, .05, -signf(cot.z) * 1.7)).contains("CHART"), "chart %d prompt" % bed)
	_check(st.hosp_chart_1 and st.hosp_chart_2 and st.hosp_chart_3, "charts read")
	_check(room.ilse_spot == Hospital.BEDS[3][1], "Ilse goes to sit with the last patient read about")
	_guide_ok(st, "dials")
	var dial_a: Vector3 = Hospital.TREES.a[1] + Vector3(0, .05, .35)
	_check(_use_at(dial_a).contains("GRAFT DIAL"), "dial prompt")
	_check(st.hosp_dial_a == 1 and not st.get("hosp_open", false), "wrong bed keeps knot shut")
	_check(room.trees.a.sap.visible, "sap line follows the dial")
	_use_at(dial_a)
	_use_at(dial_a)
	_check(Hospital._matched(st, "a") and Hospital._match_count(st) == 1, "tree a to bed III")
	_check(room.patients[3].chest.visible, "Marlow stirs")
	_use_at(dial_a)
	_check(not Hospital._matched(st, "a") and st.hosp_dial_a == 1, "dial wraps round")
	_use_at(dial_a)
	_use_at(dial_a)
	_use_at(Hospital.TREES.b[1] + Vector3(0, .05, -.35))
	_use_at(Hospital.TREES.b[1] + Vector3(0, .05, -.35))
	for i in 1:
		_use_at(Hospital.TREES.c[1] + Vector3(0, .05, .35))
	await physics_frame
	_check(st.get("hosp_open", false) and st.hosp_way == "matched", "matched way opens the theatre")
	_check(room.knot.collision_layer == 0, "knot gives way")
	_guide_ok(st, "theatre")
	for i in 40:
		await physics_frame
	game.player.global_position = Vector3(-46, .05, 0)
	await _walk(Vector3(-51.5, 0, 0))
	_tick(st, "calm", .2)
	_check(st.get("hosp_heard", false), "Ilse lays out the choice in the theatre")
	_tick(st, "calm", 30)
	_check(game.level_root.get_meta(Hospital.META).ilse.position.distance_to(Hospital.ILSE_THEATRE) < .3, "Ilse walks to the Witness Tree herself")
	# The choice needs a deliberate second press.
	_check(_use_at(Hospital.KNIFE + Vector3(.6, .05, 0)).contains("CUT"), "knife prompt")
	_check(_choice(st).is_empty() and Hospital.interact(game).contains("CONFIRM"), "knife arms first")
	_check(_use_at(Hospital.WAX + Vector3(.6, .05, 0)).contains("SEAL"), "switching instruments re-arms")
	_check(_choice(st).is_empty(), "still undecided")
	_use_at(Hospital.KNIFE + Vector3(.6, .05, 0))
	_use_at(Hospital.KNIFE + Vector3(.6, .05, 0))
	_check(st.graft_choice == "free" and st.hospital_done, "free chosen")
	_check(game.story_flags.has("hosp_choice_free"), "free journal")
	_check(Hospital.interact(game) == "" or not Hospital.interact(game).contains("SEAL"), "choice cannot be retaken")
	_use_at(Hospital.WAX + Vector3(.6, .05, 0))
	_use_at(Hospital.WAX + Vector3(.6, .05, 0))
	_check(st.graft_choice == "free", "choice is durable")
	_check(Hospital.guide(st).target == Hospital.EXIT, "guide back east")
	_guide_ok(st, "done")
	# Freed trees no longer answer the chorus.
	_tick(st, "warning", .3)
	_tick(st, "chorus", .2)
	game.noise_events.append({"pos": Vector3(-38, 1, 0), "radius": 20.0, "strength": 2.4, "ttl": 3.5})
	_tick(st, "chorus", 2)
	_check(room.heard.is_empty(), "freed trees stay silent")

	# Reload: the free outcome persists.
	st = await _fresh({"hosp_met": true, "hosp_open": true, "hosp_way": "matched", "hosp_dial_a": 3,
		"hosp_dial_b": 2, "hosp_dial_c": 1, "graft_choice": "free", "hospital_done": true})
	room = game.level_root.get_meta(Hospital.META)
	_check(room.knot.collision_layer == 0 and not room.knot.visible, "reload keeps the knot open")
	_check(not room.trees.a.whisper.visible and not room.ilse_graft.visible, "reload keeps the trees silent")
	_check(room.ilse.position.distance_to(Hospital.ILSE_DOOR) < .1, "Ilse waits at the east door")

	# The echo way: the bell does nothing in calm, but the chorus throws it back.
	game.story_flags.erase("hesk_recorded")
	st = await _fresh({"hosp_met": true})
	room = game.level_root.get_meta(Hospital.META)
	_check(Hospital._sapling_text(game, st).contains("INFANT"), "Hesk callback, no choice")
	game.player.global_position = Hospital.BELL + Vector3(1.0, .05, 0)
	_tick(st, "calm", .2)
	_check(Hospital.interact(game, true).contains("QUIET-BELL"), "bell prompt")
	_tick(st, "calm", 3)
	_check(not st.get("hosp_open", false), "bell in calm is only a bell")
	var before: int = game.enemies.size()
	_tick(st, "warning", 2.5)
	_check(game.enemies.size() == before + 2, "warning wave")
	_check(game.enemies.all(func(e): return not is_instance_valid(e) or e.global_position.distance_to(game.player.global_position) > 7.5), "orderlies never spawn on the player")
	Hospital.interact(game, true)
	_tick(st, "warning", .4)
	_tick(st, "chorus", 2.0)
	_check(st.get("hosp_open", false) and st.hosp_way == "echo", "bell rung at the last moment of warning still counts")
	_check(room.heard.size() >= 3, "the trees repeat the bell")
	_check(game.noise_events.any(func(n): return n.get("hosp_echo", false)), "echoes are heard by the orderlies")
	_check(game.enemies.size() == before + 3, "chorus wave once")
	_tick(st, "chorus", 4.0)
	_check(game.enemies.size() == before + 3, "no extra waves")
	# Any loud sound by the knot in the chorus works too.
	st = await _fresh({"hosp_met": true})
	room = game.level_root.get_meta(Hospital.META)
	game.player.global_position = Vector3(-44, .05, -1)
	_tick(st, "chorus", .2)
	game.noise_events.append({"pos": Vector3(-46, .5, -1.5), "radius": 22.0, "strength": 2.2, "ttl": 3.5})
	_tick(st, "chorus", 2.0)
	_check(st.get("hosp_open", false) and st.hosp_way == "echo", "a smashed pot in the chorus splits the knot")
	# Keep: the patients live, the trees go on singing, Ilse takes her own graft anyway.
	game.player.global_position = Vector3(-46, .05, 0)
	for i in 40:
		await physics_frame
	await _walk(Vector3(-52, 0, 3.5))
	_use_at(Hospital.WAX + Vector3(.6, .05, 0))
	_use_at(Hospital.WAX + Vector3(.6, .05, 0))
	_check(st.graft_choice == "keep" and st.hospital_done, "keep chosen")
	_check(room.patients[1].chest.visible and room.patients[2].chest.visible, "patients breathe")
	_check(not room.ilse_graft.visible and room.ilse_tag.text.contains("OWN HAND"), "Ilse cuts her own graft")
	room.heard.clear()
	_tick(st, "calm", .2)
	game.player.global_position = Vector3(-38, .05, 0)
	_tick(st, "chorus", .2)
	game.noise_events.append({"pos": Vector3(-38, 1, 0), "radius": 20.0, "strength": 2.4, "ttl": 3.5})
	_tick(st, "chorus", 2)
	_check(not room.heard.is_empty(), "kept trees still repeat the chorus")

	# The rough way: smash the root heart. No meeting needed, and the trees scream.
	st = await _fresh()
	room = game.level_root.get_meta(Hospital.META)
	var heart: RigidBody3D = null
	for b in game.breakables:
		if is_instance_valid(b) and b.get_meta("id", "") == Hospital.BAR:
			heart = b
	_check(heart != null, "root heart exists")
	before = game.enemies.size()
	game.player.global_position = Vector3(-46.4, 3.25, 0)
	game._smash_pot(heart)
	_tick(st, "calm", .2)
	_check(st.get("hosp_open", false) and st.hosp_way == "cut", "rough way opens the theatre")
	_check(game.enemies.size() == before + 3, "the trees scream up orderlies")
	_check(not room.bars[0].visible, "window bars gone")
	# The linen closet secret.
	game.player.global_position = Vector3(-21.3, .05, 8.4)
	await _walk(Vector3(-21.3, 0, 12), false)
	_check(game.player.global_position.z < 10, "closet panel blocks")
	var panel: RigidBody3D = null
	for b in game.breakables:
		if is_instance_valid(b) and b.get_meta("id", "") == Hospital.CLOSET:
			panel = b
	game._smash_pot(panel)
	for i in 3:
		await physics_frame
	await _walk(Vector3(-21.3, 0, 12.5))
	_check(game.inscriptions.any(func(e): return e.title == "A LETTER, NEVER SENT"), "Seraphina's letter")

	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if not fails.is_empty():
		printerr("HOSPITAL FAIL: ", fails)
		quit(1)
		return
	print("HOSPITAL PASS: east door clear, gallery loop, witnessed scenes, Ilse, charts and dials, echo and rough ways, durable free and keep, chorus echoes, secrets, Hesk callbacks")
	quit()


func _choice(st: Dictionary) -> String:
	return str(st.get("graft_choice", ""))


func _walk(target: Vector3, expect := true):
	var player: CharacterBody3D = game.player
	for tick in 500:
		await physics_frame
		var offset := target - player.global_position
		offset.y = 0
		if offset.length() < .15:
			break
		player.velocity = (
			offset.normalized() * 5 + Vector3.UP * (-.5 if player.is_on_floor() else player.velocity.y - .32)
		)
		player.move_and_slide()
	var flat := player.global_position - target
	flat.y = 0
	if expect and flat.length() >= .45:
		fails.append("Blocked at %s going to %s" % [player.global_position, target])
