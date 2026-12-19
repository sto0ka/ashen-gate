extends SceneTree
## Customs House of the Hollow (Chapter IV). Builds the district alone in a
## fresh level root, so the test does not depend on the other Hollow districts.
const Customs = preload("res://scripts/chapters/hollow_customs.gd")
var game
var fails: Array[String] = []


func _initialize():
	create_timer(150).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
		printerr("CUSTOMS CHECK FAILED: ", what)


func _fresh(extra := {}) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.level_root = Node3D.new()
	game.add_child(game.level_root)
	for list in [game.enemies, game.pickups, game.breakables, game.inscriptions, game.torches]:
		list.clear()
	game.chapter_id = "ch4_hollow"
	game.level_root.set_meta("chapter_id", game.chapter_id)
	var st := {"dead": [], "taken": [], "broken": [], "customs_done": false}
	if ChapterRegistry.CHAPTERS.has("ch4_hollow"):
		st = ChapterRegistry.default_state("ch4_hollow")
	st.merge(extra, true)
	game.level_states["ch4_hollow"] = st
	Customs.build(game, game.level_root, st)
	await physics_frame
	await physics_frame
	return game._state()


func _use_at(pos: Vector3) -> String:
	game.player.global_position = pos
	var prompt: String = Customs.interact(game)
	Customs.interact(game, true)
	return prompt


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch1_court", true, false)
	await physics_frame
	game.story_flags.append("hesk_recorded")
	var st: Dictionary = await _fresh()
	var room: Dictionary = game.level_root.get_meta(Customs.META)
	_check(room.gate.collision_layer != 0, "cage starts shut")
	_check(Customs.guide(st).target == Customs.QUARTERMASTER, "guide starts at the cage")
	# The east doorway from the bridge at x -22 is open, and so are both offices and the loft.
	game.player.global_position = Vector3(-21.6, .05, 0)
	for p in [Vector3(-30, 0, 2.6), Vector3(-30, 0, -2.6), Vector3(-36, 0, 0), Vector3(-41, 0, -3),
			Vector3(-41, 0, -7.5), Vector3(-36.6, 0, -9.5), Vector3(-36.6, 0, -12.3), Vector3(-47.5, 3, -12.3),
			Vector3(-56, 3, -13), Vector3(-47.5, 3, -12.3), Vector3(-36.6, 0, -12.3), Vector3(-36.6, 0, -9.5), Vector3(-41, 0, -7.5), Vector3(-41, 0, 7.5),
			Vector3(-52, 0, 10), Vector3(-41, 0, 7.5), Vector3(-41, 0, 3), Vector3(-45, 0, 0)]:
		await _walk(p)
	_check(game.player.global_position.x > -50, "cage blocks the west end")
	_check(_use_at(Vector3(-49, .05, 0)).contains("SPEAK"), "quartermaster prompt")
	_check(st.get("customs_met", false), "met Brand")
	_check(Customs.guide(st).target == Customs.DOCKETS.raft_tally[0], "guide points at raft tally")
	# Wrong drawer keeps the docket in hand; right drawer files it.
	_check(_use_at(Vector3(-44, .05, 8.3)).contains("TAKE"), "raft tally prompt")
	_check(st.customs_carry == "raft_tally" and not room.dockets.raft_tally.visible, "carrying raft tally")
	_check(_use_at(Vector3(-46.6, .05, -3.4)).contains("FILE"), "file prompt")
	_check(st.customs_carry == "raft_tally" and str(st.get("customs_crown", "")) == "", "crown refuses moon evidence")
	_use_at(Vector3(-48.2, .05, -3.4))
	_check(st.customs_moon == "raft_tally" and st.customs_carry == "", "moon filed")
	# Strongbox needs picking; the Hesk pass carries the Act I choice.
	_check(_use_at(Vector3(-56.4, .05, 11.6)).contains("PICK"), "strongbox pick prompt")
	_check(_use_at(Vector3(-56.4, .05, 11.6)).contains("TAKE"), "portcullis order take")
	_check(_use_at(Vector3(-44, .05, -8.3)).contains("HANDS FULL"), "one docket at a time")
	_use_at(Vector3(-46.6, .05, -3.4))
	_check(st.customs_crown == "portcullis_order", "crown filed")
	_check(_use_at(Vector3(-32.6, .05, -4)).contains("DRAWER FULL"), "alternative ledger is read-only once crown filed")
	_use_at(Vector3(-44, .05, -8.3))
	_check(Customs._docket_text(game, "hesk_pass").contains("PIP"), "Hesk callback, public record")
	_use_at(Vector3(-45, .05, -3.4))
	await physics_frame
	_check(st.customs_done and st.customs_way == "filed", "customs done by filing")
	_check(room.gate.collision_layer == 0, "cage open")
	_check(game.pickups.any(func(e): return e.id == "customs_quartermaster_flask"), "Brand's gift")
	_check(game.story_flags.has("customs_filed"), "journal entry")
	_check(Customs.guide(st).target == Customs.ROUTE, "guide to the stair")
	for i in 60:
		await physics_frame
	await _walk(Vector3(-48, 0, 0))
	await _walk(Vector3(-56.5, 0, 0))
	_check(Customs.interact(game, true).contains("WEST HIGH WHARF") and st.get("customs_route", false), "route taken")
	# Phases spawn the queue and lower the sea.
	var before: int = game.enemies.size()
	Customs.step(game, st, .1, "calm")
	Customs.step(game, st, .1, "warning")
	_check(game.enemies.size() == before + 2, "warning wave")
	for i in 30:
		Customs.step(game, st, .5, "rise")
	_check(game.enemies.size() == before + 5, "rise wave once")
	_check(room.sky.position.y < -3, "sky sea lowers")
	# Reload a finished house.
	st = await _fresh({"customs_done": true, "customs_way": "filed", "customs_met": true,
		"customs_moon": "raft_tally", "customs_crown": "crown_ledger", "customs_skull": "ilse_slip"})
	room = game.level_root.get_meta(Customs.META)
	_check(room.gate.collision_layer == 0 and is_equal_approx(room.gate.position.y, 5.6), "reload keeps cage open")
	_check(room.drawers.skull.folder.visible and not room.dockets.ilse_slip.visible, "reload keeps drawers")
	# Alternatives: the counter ledger and the struck entry, then the rough way.
	game.story_flags.erase("hesk_recorded")
	st = await _fresh({"customs_met": true})
	room = game.level_root.get_meta(Customs.META)
	_check(Customs._docket_text(game, "hesk_pass").contains("UNNAMED"), "Hesk callback, no choice")
	_use_at(Vector3(-32.6, .05, -4))
	_use_at(Vector3(-46.6, .05, -3.4))
	_use_at(Vector3(-56.6, .05, -8.4))
	_use_at(Vector3(-45, .05, -3.4))
	_check(st.customs_crown == "crown_ledger" and st.customs_skull == "ilse_slip", "alternative dockets file")
	_check(not st.customs_done, "two of three is not done")
	var slats: RigidBody3D = null
	for b in game.breakables:
		if is_instance_valid(b) and b.get_meta("id", "") == Customs.BAR:
			slats = b
	_check(slats != null, "rotten slats exist")
	game._smash_pot(slats)
	Customs.step(game, st, .1, "calm")
	_check(st.customs_done and st.customs_way == "broke", "rough way finishes customs")
	_check(not room.quartermaster.visible and room.gate.collision_layer != 0, "Brand flees, gate stays locked")
	_check(not game.pickups.any(func(e): return e.id == "customs_quartermaster_flask"), "no gift the rough way")
	for i in 3:
		await physics_frame
	game.player.global_position = Vector3(-47, .05, 3.6)
	await _walk(Vector3(-55, 0, 3.0))
	_check(Customs.guide(st).target == Customs.ROUTE, "rough guide to the stair")
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if not fails.is_empty():
		printerr("CUSTOMS FAIL: ", fails)
		quit(1)
		return
	print("CUSTOMS PASS: east door, offices, loft, wrong-drawer refusal, filing route, Hesk callbacks, phases, reload, alternative dockets and rough way")
	quit()


func _walk(target: Vector3):
	var player: CharacterBody3D = game.player
	for tick in 400:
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
	if flat.length() >= .45:
		fails.append("Blocked at %s going to %s" % [player.global_position, target])
