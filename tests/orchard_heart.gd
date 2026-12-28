extends SceneTree
## Standalone walk through the Chapter V finale (the Mother Tree), mounted on a
## bare level root so it does not depend on the chapter registry.
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
var game
var failures: Array[String] = []


func _initialize():
	create_timer(180).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		printerr("HEART CHECK FAILED: ", what)


func _base(extra: Dictionary = {}) -> Dictionary:
	var st := {"dead": [], "taken": [], "broken": [], "checkpoint_id": ""}
	st.merge(Heart.default_state())
	st.merge(extra, true)
	return st


func _mount(st: Dictionary, ch4: Dictionary = {}) -> Dictionary:
	game.narrative.clear_chapter()
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.queue_free()
	game.enemies.clear()
	game.level_root = Node3D.new()
	game.add_child(game.level_root)
	game.chapter_id = "ch5_orchard"
	game.level_states["ch4_hollow"] = ch4
	game.level_states["ch5_orchard"] = st
	Heart.build(game, game.level_root, st)
	await physics_frame
	await physics_frame
	return game.level_root.get_meta(Heart.META)


func _guide_ok(st: Dictionary) -> void:
	var g: Dictionary = Heart.guide(st)
	_check(str(g.text).length() <= 42, "guide too long: " + str(g.text))
	_check(g.target is Vector3, "guide target")
	var a: Dictionary = Heart.active_guide(game, st)
	_check(str(a.text).length() <= 42, "active guide too long: " + str(a.text))


func _phase(st: Dictionary, phase: String, frames := 4, delta := .016) -> void:
	for i in frames:
		Heart.step(game, st, delta, phase)


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch1_court", true, false)
	await physics_frame
	game.hp = game.max_hp

	# Sealed until the Mill and the Hospital are both done.
	var st := _base()
	var room: Dictionary = await _mount(st, {"barge_dark": true})
	_check(Heart.guide(st).text.contains("SEALED") and Heart.guide(st).target == Heart.ENTRANCE, "sealed guide")
	game.player.position = Heart.ILSE_ENTRY + Vector3(0, .05, 1)
	_check(Heart.interact(game, true).is_empty() and not st.get("heart_met", false), "sealed: no interaction")
	_guide_ok(st)

	# Open: graft 'keep', barge dark, home light lit, Pip recorded.
	game.story_flags.append("home_light")
	game.story_flags.append("hesk_recorded")
	st = _base({"mill_done": true, "hospital_done": true, "graft_choice": "keep"})
	room = await _mount(st, {"barge_dark": true})
	_check(room.home_lamp.visible, "home light callback on the north tier")
	_check(room.ilse_lamp.visible and not room.reflections[0].visible, "barge dark: Ilse carries the lamp, pool is black")
	var keep_fruits: int = room.fruits.size()
	_check(keep_fruits > 25, "keep: rooted voices hang in the tree")
	_check(room.patients.is_empty(), "keep: gallery seats empty")
	_check(room.curtain.visible, "root stair sealed")
	_check(Heart.guide(st).target == Heart.ILSE_ENTRY, "guide to Ilse")
	_guide_ok(st)

	# Walk in through the south entrance to Ilse.
	game.player.position = Vector3(0, .05, -18.4)
	await _walk(Vector3(0, 0, -24))
	await _walk(Vector3(2.0, 0, -27.3))
	_check(Heart.interact(game).contains("ILSE"), "Ilse prompt")
	Heart.interact(game, true)
	_check(st.get("heart_met", false) and game.story_flags.has("heart_ilse"), "met Ilse")
	await _walk(Vector3(-5, 0, -31.6))
	_check(Heart.interact(game).contains("POOL"), "pool prompt")
	Heart.interact(game, true)
	_check(game.story_flags.has("heart_pool"), "pool callback")
	_phase(st, "calm")
	_check(not st.get("heart_woken", false), "outside the stage stays quiet")

	# The stage wakes the Choir.
	await _walk(Vector3(-2, 0, -37))
	_phase(st, "calm")
	_check(st.get("heart_woken", false) and game.story_flags.has("heart_voice"), "Choir speaks in Caelen's voice")
	_guide_ok(st)
	_phase(st, "calm", 120, .05)
	_check(room.ilse.position.distance_to(Heart.ILSE_STAGE) < .3, "Ilse walks to the stage")

	# No root sounds like him before the first chorus.
	await _walk(Vector3(-5, 0, -42))
	await _walk(Vector3(-8.4, 0, -48))
	await _walk(Vector3(-7.3, 0, -51.2))
	_check(Heart.interact(game).contains("ORRIN"), "ORRIN root prompt")
	Heart.interact(game, true)
	_check(int(st.get("heart_knots", 0)) == 0 and int(st.get("heart_wrong", 0)) == 0, "nothing to hush before the chorus")

	# Chorus: standing still is safe, moving is not, once Ilse has said so.
	_hear_out()
	_phase(st, "warning")
	game.hurt_cooldown = 0.0
	var hp_before: int = game.hp
	_phase(st, "chorus", 80)
	_check(game.hp == hp_before, "stillness is safe during the chorus")
	_check(room.marked == Heart.FALSE_ORDER[0], "first chorus marks MARLOW")
	Heart.interact(game, true)
	_check(int(st.get("heart_knots", 0)) == 0, "no hushing mid-chorus")
	for i in 60:
		game.hurt_cooldown = 0.0
		game.player.position.x += .05 * (1 if i % 2 == 0 else -1)
		Heart.step(game, st, .016, "chorus")
	_check(game.hp < hp_before, "moving during the chorus hurts")
	_check(Heart.active_guide(game, st).text.contains("STILL"), "chorus guide says stand still")
	_phase(st, "calm")
	_check(room.marked == 1 and room.linger > 9.0, "keep: rooted voices hold the mark longer")

	# The wrong root is somebody else's voice.
	Heart.interact(game, true)
	_check(int(st.get("heart_wrong", 0)) == 1 and int(st.get("heart_knots", 0)) == 0, "wrong root refused with a penalty")
	_check(game.enemies.any(func(e): return e.get_meta("id") == "heart_wrong_0"), "penalty Hollowed climbs out")
	_kill(["heart_wrong_0"])
	_check(Heart.active_guide(game, st).text.contains("MARLOW"), "active guide names the warm root")
	await _walk(Heart.knot_pos(1) + Vector3(-1.2, 0, 1.0))
	_check(Heart.interact(game).contains("MARLOW"), "MARLOW prompt")
	Heart.interact(game, true)
	_check(int(st.heart_knots) == 1, "MARLOW hushed")
	_check(room.knots[1].tag.text.ends_with("HUSHED"), "hushed root visual")
	_check(Heart.active_guide(game, st).text.contains("HOLLOWED"), "guide to the wave")

	# Second root: wave blocks until cleared.
	_phase(st, "warning")
	_phase(st, "chorus")
	_phase(st, "calm")
	_check(room.marked == Heart.FALSE_ORDER[1], "second chorus marks DUNMORE")
	await _walk(Vector3(-2, 0, -57.6))
	await _walk(Vector3(3.5, 0, -57.4))
	await _walk(Heart.knot_pos(4) + Vector3(1.0, 0, -1.2))
	Heart.interact(game, true)
	_check(int(st.heart_knots) == 1, "wave blocks the next root")
	_kill(room.wave)
	Heart.interact(game, true)
	_check(int(st.heart_knots) == 2, "DUNMORE hushed")
	_kill(room.wave)

	# Third root: the mark fades if he waits too long.
	_phase(st, "warning")
	_phase(st, "chorus")
	_phase(st, "calm")
	_check(room.marked == 0, "third chorus marks ORRIN")
	_phase(st, "calm", 20, 1.0)
	_check(room.marked == -1, "the mark fades")
	_phase(st, "warning")
	_phase(st, "chorus")
	_phase(st, "calm")
	await _walk(Vector3(6.5, 0, -45))
	await _walk(Vector3(-3, 0, -43))
	await _walk(Vector3(-8.4, 0, -48))
	await _walk(Vector3(-7.3, 0, -51.2))
	Heart.interact(game, true)
	_check(int(st.heart_knots) == 3, "ORRIN hushed")
	_check(game.enemies.any(func(e): return e.get_meta("id") == Heart.ECHO_ID), "the Echo steps out")
	_check(Heart.guide(st).text.contains("ECHO"), "guide to the Echo")
	_guide_ok(st)
	var before_echo := st.duplicate(true)

	# Coming to the stone late still counts, once he has held still long enough.
	room = await _mount(before_echo.duplicate(true), {"barge_dark": true})
	st = game.level_states["ch5_orchard"]
	game.player.position = Heart.HUSH_STONE + Vector3(3, .05, 0)
	_phase(st, "warning")
	_check(Heart.active_guide(game, st).text.contains("STONE"), "the guide sends him to the stone in time")
	_phase(st, "chorus", 30)
	game.player.position = Heart.HUSH_STONE + Vector3(0, .05, 0)
	_phase(st, "chorus", 60)
	_check(not room.hush, "a second on the stone is not the whole sentence")
	_phase(st, "chorus", 120)
	_phase(st, "calm")
	_check(st.get("heart_echo", "") == "heard", "late to the stone, but he stayed to the end")
	room = await _mount(before_echo.duplicate(true), {"barge_dark": true})
	st = game.level_states["ch5_orchard"]

	# Bypass: let it finish its sentence on the prompter's stone.
	await _walk(Vector3(-5, 0, -42))
	await _walk(Heart.HUSH_STONE)
	_phase(st, "warning")
	_phase(st, "chorus", 30)
	_phase(st, "calm")
	_check(st.get("heart_echo", "") == "heard", "Echo heard out on the stone")
	_check(not game.enemies.any(func(e): return is_instance_valid(e) and e.get_meta("id") == Heart.ECHO_ID), "Echo gone")
	_check(game.story_flags.has("heart_echo_heard"), "heard journal")
	_check(Heart.guide(st).target == Heart.HEART, "guide to the heart")

	# The heart's offer, then the choice.
	await _walk(Vector3(0, 0, -45.0))
	_check(Heart.interact(game).contains("HEART"), "heart prompt")
	Heart.interact(game, true)
	_check(st.get("heart_heard", false) and game.story_flags.has("heart_offer"), "the offer is made")
	_check(not st.get("heart_done", false), "the offer alone does not finish")
	_hear_out()
	var before_choice := st.duplicate(true)
	await _walk(Vector3(-3.0, 0, -45.6))
	await _walk(Heart.CAELEN_ROOT + Vector3(0, 0, .4))
	_check(Heart.interact(game).contains("ROOT YOUR VOICE"), "root prompt")
	Heart.interact(game, true)
	_check(st.heart_done and st.heart_choice == "caelen", "Caelen roots his voice")
	_check(not room.curtain.visible and room.curtain.collision_layer == 0, "root stair opens")
	_check(room.socket_mark.text.contains("ROOTED"), "socket shows the rooted voice")
	_check(game.story_flags.has("heart_caelen"), "choice journal")
	_guide_ok(st)
	game.player.position = Heart.ILSE_PLACE + Vector3(0, .05, .4)
	_check(not Heart.interact(game).contains("CANNOT"), "choice is irreversible")
	game.hurt_cooldown = 0.0
	hp_before = game.hp
	game.player.position = Vector3(0, .05, -42)
	for i in 40:
		game.player.position.x += .05 * (1 if i % 2 == 0 else -1)
		Heart.step(game, st, .016, "chorus")
	_check(game.hp == hp_before, "the orchard no longer listens after the end")

	# The lead to Chapter VI, through the north-east aisle.
	_hear_out()
	game.player.position = Vector3(0, .05, -42)
	await _walk(Vector3(6.5, 0, -45))
	await _walk(Vector3(8.0, 0, -51))
	await _walk(Vector3(5.9, 0, -55.6))
	await _walk(Vector3(8.8, 0, -58.2))
	await _walk(Vector3(11.0, 0, -60.2))
	_check(Heart.interact(game).contains("ROOT STAIR"), "root stair prompt")
	Heart.interact(game, true)
	_check(st.get("heart_lead", false) and game.story_flags.has("heart_lead"), "Chapter VI lead")
	_check(Heart.guide(st).text.contains("CHAPTER V COMPLETE"), "final guide")
	_guide_ok(st)

	# Reload keeps the outcome.
	room = await _mount(st, {"barge_dark": true})
	_check(not room.curtain.visible and room.socket_mark.text.contains("ROOTED"), "caelen outcome persists")
	_check(room.ilse.position.distance_to(Heart.ILSE_STAIR) < .1, "Ilse waits at the stair")
	_check(game.enemies.is_empty(), "no Hollowed after the end")

	# A hit always sticks. Only a blow from the stone in chorus gets an answer.
	var combat := before_echo.duplicate(true)
	room = await _mount(combat)
	game.player.position = Heart.HUSH_STONE + Vector3.RIGHT * 2
	var hp := int(room.echo.get_meta("hp"))
	game._damage_enemy(room.echo, 10, false)
	_phase(combat, "calm")
	_phase(combat, "warning")
	_check(room.echo.get_meta("hp") == hp - 10 and room.heart_glow.light_color == Heart.ILSE_COL, "warning preserves a hit in calm")
	_phase(combat, "chorus")
	game._damage_enemy(room.echo, 10, false)
	_phase(combat, "chorus", 20)
	_check(room.echo.get_meta("hp") == hp - 20 and room.echo.get_meta("has_shield"), "a hit off the stone lands once")
	game.player.position = Heart.HUSH_STONE
	game._damage_enemy(room.echo, 15, false)
	_phase(combat, "chorus", 5)
	_check(room.echo.get_meta("hp") == hp - 35 and combat.echo_blow == 15, "the answer waits a beat")
	combat = combat.duplicate(true)
	room = await _mount(combat)
	_check(room.echo.get_meta("hp") == hp - 35, "reload keeps all three blows")
	_phase(combat, "chorus", 15)
	_check(room.echo.get_meta("hp") == hp - 50 and not room.echo.get_meta("has_shield"), "the Choir repeats the last blow and takes the shield")
	game._damage_enemy(room.echo, 5, false)
	_phase(combat, "chorus", 20)
	_check(room.echo.get_meta("hp") == hp - 55, "one answer per chorus")
	room = await _mount(combat.duplicate(true))
	_check(not room.echo.get_meta("has_shield") and room.echo.get_meta("hp") == hp - 55, "the shield stays off after a reload")

	# Branch: put the Echo down instead.
	var alt := before_echo.duplicate(true)
	room = await _mount(alt, {"barge_dark": true})
	_check(game.enemies.any(func(e): return e.get_meta("id") == Heart.ECHO_ID), "Echo returns on reload")
	_kill([Heart.ECHO_ID])
	_phase(alt, "calm")
	_check(alt.get("heart_echo", "") == "silenced" and game.story_flags.has("heart_echo_silenced"), "Echo put down")

	# Branch: Ilse takes the voice, with the patients free and the barge lit.
	var alt2 := before_choice.duplicate(true)
	alt2.graft_choice = "free"
	room = await _mount(alt2, {"barge_dark": false})
	_check(room.patients.size() == 6 and room.fruits.size() == keep_fruits - 10, "free: patients on the tiers")
	_check(room.reflections[0].visible and not room.ilse_lamp.visible, "barge lit: reflections in the pool")
	game.player.position = Heart.HESK_ROW + Vector3(.8, .05, 0)
	await physics_frame
	_check(Heart.interact(game).contains("RESERVED"), "Hesk row prompt")
	Heart.interact(game, true)
	_check(game.story_flags.has("heart_hesk_row"), "Hesk row callback")
	game.player.position = Heart.GALLERY + Vector3(-.8, .05, 0)
	await physics_frame
	Heart.interact(game, true)
	_check(game.story_flags.has("heart_gallery"), "gallery callback")
	game.player.position = Heart.ILSE_PLACE + Vector3(0, .05, .4)
	await physics_frame
	_check(Heart.interact(game).contains("LET ILSE"), "Ilse choice prompt")
	Heart.interact(game, true)
	_check(alt2.heart_done and alt2.heart_choice == "ilse", "Ilse becomes the voice")
	_check(not room.ilse.visible and room.ilse_shade.visible, "Ilse is in the heart")
	_check(room.heart_label.text.contains("ILSE"), "tree carries her name")
	room = await _mount(alt2, {"barge_dark": false})
	_check(not room.ilse.visible and room.heart_label.text.contains("ILSE"), "ilse outcome persists")

	# Free graft softens the chorus.
	var alt3 := before_echo.duplicate(true)
	alt3.graft_choice = "free"
	alt3.heart_knots = 2
	alt3.erase("heart_echo")
	room = await _mount(alt3, {})
	_kill(room.wave)
	game.player.position = Vector3(0, .05, -42)
	_phase(alt3, "calm")
	game.hurt_cooldown = 0.0
	game.hp = game.max_hp
	for i in 40:
		game.hurt_cooldown = 0.0 if i == 39 else game.hurt_cooldown
		game.player.position.x += .05 * (1 if i % 2 == 0 else -1)
		Heart.step(game, alt3, .016, "chorus")
	_check(game.hp < game.max_hp and game.hp >= game.max_hp - 8, "free: the patients' hum softens the drain (%d)" % game.hp)

	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	await _not_told()
	game.free()
	await process_frame
	if not failures.is_empty():
		printerr("HEART FAIL: ", failures)
		quit(1)
		return
	print("HEART PASS (standalone): seal, entrance, Ilse, pool/Hesk/home/barge callbacks, wake, chorus stillness, marked roots, wrong-root penalty, waves, fading mark, Echo bypass and kill, offer, both choices, irreversibility, root-stair lead, reload")
	quit()


func _kill(ids: Array) -> void:
	for pass_i in 40:
		var alive: Array = game.enemies.filter(func(e): return is_instance_valid(e) and ids.has(str(e.get_meta("id", ""))))
		if alive.is_empty():
			return
		for e in alive:
			e.set_meta("has_shield", false)
			e.set_meta("guard", 0.0)
			game._damage_enemy(e, 9999, false)
	failures.append("enemies would not die")


func _walk(target: Vector3):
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
	if flat.length() >= .45 or absf(player.global_position.y - target.y) > 1.0:
		failures.append("Blocked at %s going to %s" % [player.global_position, target])
		printerr("HEART BLOCKED at %s going to %s" % [player.global_position, target])


# Without the rooted voices nobody names the root, until he has missed it twice.
func _not_told() -> void:
	var st := _base({"mill_done": true, "hospital_done": true, "graft_choice": "free", "heart_met": true, "heart_woken": true})
	var room: Dictionary = await _mount(st)
	game.player.position = Heart.WATCH + Vector3.UP * .05
	_phase(st, "calm")
	_check(Heart.active_guide(game, st).target == Heart.WATCH, "guide to where the roots can be seen")
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for i in Heart.KNOT_NAMES.size():
		var ray := PhysicsRayQueryParameters3D.create(Heart.WATCH + Vector3.UP * 1.6, Heart.knot_pos(i) + Vector3.UP * 1.9, 1, [game.player.get_rid()])
		_check(space.intersect_ray(ray).is_empty(), Heart.KNOT_NAMES[i] + " root in sight from there")
	var named := func() -> bool:
		return Heart.KNOT_NAMES.any(func(n): return Heart.active_guide(game, st).text.contains(n))
	_phase(st, "chorus")
	_check(room.knots[1].tag.modulate == Heart.AMBER, "his root goes warm while it sings")
	_check(not named.call(), "the song does not spell the root out")
	_phase(st, "calm")
	_check(room.marked == 1 and not named.call(), "nor does the guide afterwards")
	_check(room.knots[1].tag.modulate != Heart.AMBER, "the root goes quiet with the others")
	_guide_ok(st)
	_phase(st, "calm", 10, 1.0)
	_phase(st, "chorus")
	_phase(st, "calm", 11, 1.0)
	_check(room.misses == 2, "two songs missed")
	_phase(st, "chorus")
	_phase(st, "calm")
	_check(Heart.active_guide(game, st).text.contains("MARLOW") and Heart.active_guide(game, st).target == Heart.knot_pos(1), "then Ilse names it")
	game.player.position = Heart.knot_pos(1) + Vector3(-1.2, .05, 1.0)
	Heart.interact(game, true)
	_check(int(st.heart_knots) == 1 and room.misses == 0, "and the next root starts afresh")


## Everyone finishes speaking.
func _hear_out() -> void:
	game.narrative.set_gameplay_hud_visible(true)
	for i in 4000:
		if not game.narrative.is_busy():
			return
		game.narrative.tick(.1)
