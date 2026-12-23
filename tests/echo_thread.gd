extends SceneTree
## Thread echo host: two knot cords (orchard 2, Merrow 3) and the briar-road
## shelter that opens to 2 then 3. Distinct interiors per Remembrance.menders,
## a one-time reward within caps, save/reload and restart rollback, reachable
## props, and no chapter prompt hidden.

const Echoes = preload("res://scripts/echoes/echoes.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const OrchardCord = preload("res://scripts/echoes/thread_orchard.gd")
const MerrowCord = preload("res://scripts/echoes/thread_merrow.gd")
const Shelter = preload("res://scripts/echoes/thread_shelter.gd")
const Save = preload("res://scripts/save_system.gd")
const Orchard = preload("res://scripts/chapters/chapter_5_orchard.gd")
const Cathedral = preload("res://scripts/chapters/chapter_11_cathedral.gd")
const Briars = preload("res://scripts/chapters/chapter_17_briars.gd")

var game
var failed := 0


func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	call_deferred("_run")


func check(ok: bool, what: String):
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame
	game.set_process(false)

	game._load_chapter("ch5_orchard", true, false)
	await physics_frame
	_check_cord(OrchardCord, 2, Orchard, "orchard")

	game._load_chapter("ch11_cathedral", true, false)
	await physics_frame
	game._state().descent = 1.0
	_check_cord(MerrowCord, 3, Cathedral, "merrow")

	await _check_shelter_scenes()
	await _check_shelter_logic()

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	await process_frame
	if failed == 0:
		print("ECHO THREAD PASS: two knots, three knots, three shelter interiors, one opening")
	quit(mini(failed, 1))


func _check_cord(mod, knots: int, chapter, label: String):
	var root: Node3D = game.level_root
	var count := 0
	for child in root.get_children():
		if child.name.begins_with("cord_knot"):
			count += 1
	check(count == knots, label + " shows %d physical knots (found %d)" % [knots, count])
	check(_floor_below(mod.CENTER), label + " cord stands on floor")
	check(_fits(mod.CENTER), label + " cord interaction point clears a capsule")
	check(chapter.interact(game) == "", label + " cord hides no chapter prompt")
	game.player.position = mod.CENTER
	game._update_prompt()
	check(game.labels.prompt.text.contains("READ"), label + " prompt offers to read the cord")
	game._use()
	check(game.story_flags.has(mod.CORD_ID), label + " journal entry written")
	var body := ""
	for entry in game.journal_entries:
		if entry.id == mod.CORD_ID:
			body = entry.body
	check(body.length() <= 420 and body.length() > 0, label + " journal body within limit")
	check(not str(knots) in body, label + " journal body does not state the count")
	check(mod.SHORT.length() <= 80, label + " short message within limit")


func _check_shelter_scenes():
	for who in ["", "infirmary", "lockhouse"]:
		await _load_briars(who)
		var root: Node3D = game.level_root
		check(_interior_kind(root) == who, "distinct interior for %s" % who)
		check(root.has_meta("thread_shelter"), "shelter runtime present for %s" % who)
		var rt: Dictionary = root.get_meta("thread_shelter")
		check(rt.door.collision_layer != 0, "shelter starts closed (%s)" % who)
		for i in 2:
			var stand: Vector3 = Shelter.TOGGLES[i] + Vector3(-0.8, 0.0, 0.0)
			check(_floor_below(stand), "toggle %d stand on floor (%s)" % [i, who])
			check(_fits(stand), "toggle %d stand clears a capsule (%s)" % [i, who])
		check(Briars.interact(game) == "", "shelter toggles hide no chapter prompt (%s)" % who)
		# Closed door blocks the walk in before the puzzle is solved.
		game.player.position = Vector3(7.0, 0.0, 20.0)
		check(game.player.test_move(game.player.global_transform, Vector3(1, 0, 0) * 3.0), "closed door blocks entry (%s)" % who)


func _check_shelter_logic():
	await _load_briars("infirmary")
	var root: Node3D = game.level_root
	game.flasks = 4
	game.mana = 50
	game._capture_chapter_entry()
	var rt: Dictionary = root.get_meta("thread_shelter")
	# Patient trial: advance each toggle until the counts match, in route order.
	game.player.position = Shelter.TOGGLES[0]
	_set_to(0, Shelter.ORCHARD_KNOTS)
	game.player.position = Shelter.TOGGLES[1]
	_set_to(1, Shelter.MERROW_KNOTS)
	check(rt.door.collision_layer == 0, "door opens to 2 then 3")
	check(Remembrance.claimed(game, "menders_shelter"), "claim recorded")
	check(game.flasks == 4 and game.mana == 50, "opening the door pays nothing yet")
	check(Shelter.interact(game) == "", "no toggle prompt once open")
	game.player.position = Shelter.GIFT
	check(_fits(Shelter.GIFT), "the bundle can be reached on foot")
	game.flasks = 5
	game.mana = game.max_mana
	game._use()
	check(not Remembrance.claimed(game, "menders_gift"), "a full player leaves the bundle")
	game.flasks = 4
	game.mana = 50
	game._use()
	check(game.flasks == 5, "flask added within cap (4 to 5)")
	check(game.mana == game.max_mana, "blue mana filled to cap")
	check(Shelter.interact(game) == "", "no prompt once the bundle is taken")
	check(not Remembrance.claim(game, "menders_shelter"), "claim pays once")

	# Physics: the road stays clear and the player can walk in and back out.
	check(_floor_below(Vector3(0.0, 0.0, 20.0)), "road floor under the shelter line")
	check(_fits(Vector3(0.0, 0.0, 20.0)), "road centre clears a capsule")
	game.player.position = Vector3(7.0, 0.0, 20.0)
	check(not game.player.test_move(game.player.global_transform, Vector3(1, 0, 0) * 3.0), "walk east into the open shelter")
	game.player.position = Vector3(10.0, 0.0, 20.0)
	check(not game.player.test_move(game.player.global_transform, Vector3(-1, 0, 0) * 3.0), "walk west back out of the shelter")

	# A chapter restart rolls the claim and its reward back to entry.
	game._restart_chapter()
	await physics_frame
	check(not Remembrance.claimed(game, "menders_shelter"), "restart rolls the claim back")
	check(game.level_root.get_meta("thread_shelter").door.collision_layer != 0, "door closed after restart")
	check(game.flasks == 4 and game.mana == 50, "reward rolled back with the claim")

	# Re-open, then a save and reload keeps the claim and the open door.
	game.player.position = Shelter.TOGGLES[0]
	_set_to(0, Shelter.ORCHARD_KNOTS)
	game.player.position = Shelter.TOGGLES[1]
	_set_to(1, Shelter.MERROW_KNOTS)
	check(Remembrance.claimed(game, "menders_shelter"), "re-opens after restart")
	game.player.position = Shelter.GIFT
	game._use()
	var saved := Save.serialize_game(game)
	game._restore_game(saved, "")
	await physics_frame
	check(Remembrance.claimed(game, "menders_shelter"), "reload keeps the claim")
	check(game.level_root.get_meta("thread_shelter").door.collision_layer == 0, "door open after reload")
	check(game.flasks == 5, "reward persists through reload")
	check(not game.level_root.get_meta("thread_shelter").gift.visible, "bundle stays taken after reload")


func _load_briars(who: String):
	game.story_flags.erase("menders_infirmary")
	game.story_flags.erase("menders_lockhouse")
	if who == "infirmary":
		game.story_flags.append("menders_infirmary")
	elif who == "lockhouse":
		game.story_flags.append("menders_lockhouse")
	game._load_chapter("ch17_briars", true, false)
	await physics_frame


func _set_to(i: int, value: int):
	var rt: Dictionary = game.level_root.get_meta("thread_shelter")
	var guard := 0
	while rt.toggles[i] != value and guard < 8:
		game._use()
		guard += 1
	check(rt.toggles[i] == value, "toggle %d reaches %d" % [i, value])


func _interior_kind(root: Node3D) -> String:
	var holder: Node3D = root.get_node_or_null("menders_shelter")
	if holder == null:
		return "MISSING"
	if holder.get_node_or_null("sickbed") != null:
		return "infirmary"
	if holder.get_node_or_null("tool_shelf") != null:
		return "lockhouse"
	if holder.get_node_or_null("bedroll") != null:
		return ""
	return "MISSING"


func _floor_below(pos: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 3.0, pos + Vector3.DOWN * 3.0, game.LAYER_WORLD)
	var hit: Dictionary = space.intersect_ray(q)
	return not hit.is_empty() and (hit.position as Vector3).y > -1.0


func _fits(pos: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = (game.player.get_child(0) as CollisionShape3D).shape
	params.collision_mask = game.LAYER_WORLD
	params.transform = Transform3D(Basis.IDENTITY, pos + Vector3.UP * 1.01)
	return space.intersect_shape(params, 1).is_empty()
