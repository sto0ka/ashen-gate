extends SceneTree
## Echo host for the two memento modules: the Brannoc wall (Chapter X) and the
## Merrow bell (Chapter XVI). Every choice value plus "" builds a distinct scene,
## claims pay once and never exceed caps, save/reload/restart keep or roll the
## claim back, and each prop is reachable without hiding a chapter prompt.

const Echoes = preload("res://scripts/echoes/echoes.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const Save = preload("res://scripts/save_system.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Wall = preload("res://scripts/echoes/brannoc_wall.gd")
const Bell = preload("res://scripts/echoes/merrow_bell.gd")
const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Expedition = preload("res://scripts/chapters/chapter_16_expedition.gd")

var game
var failed := 0


func _initialize():
	create_timer(150).timeout.connect(func(): quit(1))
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

	await _wall_tests()
	await _bell_tests()

	game.queue_free()
	await process_frame
	await process_frame
	if failed == 0:
		print("ECHO WALL/BELL PASS: scenes, claims, caps, saves, reachability, prompts")
	quit(mini(failed, 1))


# ---------------------------------------------------------------------------
# Shared helpers.
# ---------------------------------------------------------------------------

func _clear_echo(id: String):
	game.story_flags.erase("echo/" + id)


func _set_fact(chapter: String, key: String, value: String):
	if not game.level_states.has(chapter) or not game.level_states[chapter] is Dictionary:
		game.level_states[chapter] = Registry.default_state(chapter)
	game.level_states[chapter][key] = value


func _load(id: String):
	game._load_chapter(id, true, false)
	await physics_frame


func _floor_under(p: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 0.4)
	q.collision_mask = 1
	return not space.intersect_ray(q).is_empty()


func _capsule_fits(p: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis(), p + Vector3.UP * 1.0)
	params.collision_mask = 1
	return space.intersect_shape(params, 1).is_empty()


func _reach(anchor: Vector3) -> bool:
	game.player.position = anchor + Vector3(0, 0.08, -0.7)
	return game.player.position.distance_to(anchor) <= 2.2


# ---------------------------------------------------------------------------
# Chapter X: the Brannoc wall.
# ---------------------------------------------------------------------------

func _wall_tests():
	for value: String in ["", "copy", "lend"]:
		_clear_echo(Wall.CLAIM_ID)
		_set_fact("ch9_glass", "clinic_choice", value)
		await _load("ch10_breach")
		var meta: Dictionary = game.level_root.get_meta(Wall.META_KEY, {})
		check(meta.get("choice", "") == value, "wall builds for clinic=" + value)
		check(Echoes.interact(game) == "", "wall clear of spawn for clinic=" + value)
		if value == "":
			check(not meta.has("holder"), "wall neutral shows nothing")
			continue
		var holder: Node3D = meta.get("holder")
		check(is_instance_valid(holder), "wall " + value + " has a holder")
		check(_floor_under(Wall.ANCHOR), "wall " + value + " floor under anchor")
		check(_capsule_fits(Wall.ANCHOR), "wall " + value + " capsule fits at anchor")
		check(_reach(Wall.ANCHOR), "wall " + value + " prompt in reach")
		var prompt := Echoes.interact(game, false)
		check(not prompt.is_empty() and prompt.length() <= 80, "wall " + value + " prompt text")
		check(Breach.interact(game, false) == "", "wall " + value + " hides no breach prompt")

	# copy: one struck-out plate among the two.
	_clear_echo(Wall.CLAIM_ID)
	_set_fact("ch9_glass", "clinic_choice", "copy")
	await _load("ch10_breach")
	var holder: Node3D = game.level_root.get_meta(Wall.META_KEY).holder
	check(holder.get_node_or_null("struck_plate") != null, "copy shows a struck-out plate")
	check(holder.get_node_or_null("kit_cage") != null, "copy holds the kit in a cage")

	# lend: a brazier and a parcel, no lens.
	_clear_echo(Wall.CLAIM_ID)
	_set_fact("ch9_glass", "clinic_choice", "lend")
	await _load("ch10_breach")
	holder = game.level_root.get_meta(Wall.META_KEY).holder
	check(holder.get_node_or_null("brazier_bowl") != null, "lend shows a brazier")
	check(holder.get_node_or_null("parcel") != null, "lend leaves a parcel")
	check(holder.get_node_or_null("lens_post") == null, "lend has no lens")

	# copy claim: thin green, pays once, respects the cap.
	_clear_echo(Wall.CLAIM_ID)
	_set_fact("ch9_glass", "clinic_choice", "copy")
	await _load("ch10_breach")
	game.green_mana = 30
	check(_reach(Wall.ANCHOR), "wall copy reach for claim")
	Echoes.interact(game, true)
	check(Remembrance.claimed(game, Wall.CLAIM_ID), "wall copy claim set")
	check(game.green_mana == 45, "wall copy gives thin green")
	var post: Node3D = game.level_root.get_meta(Wall.META_KEY).holder
	check(not post.get_node("face_plate_1").visible and post.get_node("face_plate_-1").visible, "withdrawing leaves one face")
	check(game.journal_entries[-1].body.length() <= 420, "wall copy journal under limit")
	var before: int = game.green_mana
	Echoes.interact(game, true)
	check(game.green_mana == before, "wall copy pays once")

	# cap: a full green pool takes nothing.
	_clear_echo(Wall.CLAIM_ID)
	_set_fact("ch9_glass", "clinic_choice", "copy")
	await _load("ch10_breach")
	game.green_mana = game.max_mana
	check(_reach(Wall.ANCHOR), "wall copy reach for cap")
	Echoes.interact(game, true)
	check(game.green_mana == game.max_mana, "wall copy respects green cap")

	# lend claim: a flask, clamped to 5.
	_clear_echo(Wall.CLAIM_ID)
	_set_fact("ch9_glass", "clinic_choice", "lend")
	await _load("ch10_breach")
	game.flasks = 5
	check(_reach(Wall.ANCHOR), "wall lend reach for cap")
	Echoes.interact(game, true)
	check(game.flasks == 5, "wall lend respects flask cap")
	check(not Remembrance.claimed(game, Wall.CLAIM_ID), "a full player leaves the parcel for later")

	# save/reload keeps the claim and the reward; restart rolls it back.
	_clear_echo(Wall.CLAIM_ID)
	_set_fact("ch9_glass", "clinic_choice", "copy")
	await _load("ch10_breach")
	game.green_mana = 30
	check(_reach(Wall.ANCHOR), "wall reach for save test")
	Echoes.interact(game, true)
	check(Remembrance.claimed(game, Wall.CLAIM_ID) and game.green_mana == 45, "wall claimed before save")
	var saved := Save.serialize_game(game)
	game._restore_game(saved, "")
	await physics_frame
	check(Remembrance.claimed(game, Wall.CLAIM_ID), "wall claim survives reload")
	check(game.green_mana == 45, "wall reward survives reload")
	check(_reach(Wall.ANCHOR), "wall reach after reload")
	Echoes.interact(game, true)
	check(game.green_mana == 45, "wall does not pay again after reload")

	_clear_echo(Wall.CLAIM_ID)
	_set_fact("ch9_glass", "clinic_choice", "lend")
	await _load("ch10_breach")
	game.flasks = 2
	check(_reach(Wall.ANCHOR), "wall reach before restart")
	Echoes.interact(game, true)
	check(Remembrance.claimed(game, Wall.CLAIM_ID), "wall claimed before restart")
	game._restart_chapter()
	await physics_frame
	check(not Remembrance.claimed(game, Wall.CLAIM_ID), "wall restart rolls the claim back")


# ---------------------------------------------------------------------------
# Chapter XVI: the Merrow bell.
# ---------------------------------------------------------------------------

func _bell_tests():
	for quarter: String in ["", "spoken", "written"]:
		for tide: String in ["", "keep", "rise"]:
			_clear_echo(Bell.CLAIM_ID)
			_set_fact("ch11_cathedral", "quarter_choice", quarter)
			_set_fact("ch11_cathedral", "cathedral_tide", tide)
			await _load("ch16_expedition")
			var meta: Dictionary = game.level_root.get_meta(Bell.META_KEY, {})
			check(meta.get("quarter", "") == quarter and meta.get("tide", "") == tide,
				"bell builds for quarter=%s tide=%s" % [quarter, tide])
			check(Echoes.interact(game) == "", "bell clear of spawn for %s/%s" % [quarter, tide])
			var holder: Node3D = meta.get("holder")
			check(is_instance_valid(holder), "bell has a holder for %s/%s" % [quarter, tide])
			check(_floor_under(Bell.ANCHOR), "bell floor under anchor for %s/%s" % [quarter, tide])
			check(_capsule_fits(Bell.ANCHOR), "bell capsule fits for %s/%s" % [quarter, tide])
			check(_reach(Bell.ANCHOR), "bell prompt in reach for %s/%s" % [quarter, tide])
			var prompt := Echoes.interact(game, false)
			check(not prompt.is_empty() and prompt.length() <= 80, "bell prompt text for %s/%s" % [quarter, tide])
			check(Expedition.interact(game, false) == "", "bell hides no expedition prompt for %s/%s" % [quarter, tide])
			check(holder.get_node_or_null("name_band") != null == (quarter == "spoken"), "bell name cut only when spoken")
			check(holder.get_node_or_null("slate") != null == (quarter == "written"), "bell slate only when written")
			check(holder.get_node_or_null("basin") != null == (tide == "keep"), "bell basin only when keep")
			check(holder.get_node_or_null("green_shoot") != null == (tide == "rise"), "bell shoot only when rise")

	# Hum: the spoken bell hums once as the player draws near, not every frame.
	_clear_echo(Bell.CLAIM_ID)
	_set_fact("ch11_cathedral", "quarter_choice", "spoken")
	_set_fact("ch11_cathedral", "cathedral_tide", "keep")
	await _load("ch16_expedition")
	var meta: Dictionary = game.level_root.get_meta(Bell.META_KEY)
	game.player.position = Bell.ANCHOR + Vector3(0, 0.08, 2.0)
	Echoes.step(game, 0.016)
	check(meta.hummed, "spoken bell hums on approach")
	game.player.position = Bell.ANCHOR + Vector3(0, 0.08, 8.0)
	Echoes.step(game, 0.016)
	check(not meta.hummed, "hum resets after leaving")

	# keep gives blue mana; rise gives green; "" gives a little green. Pays once.
	_clear_echo(Bell.CLAIM_ID)
	_set_fact("ch11_cathedral", "quarter_choice", "spoken")
	_set_fact("ch11_cathedral", "cathedral_tide", "keep")
	await _load("ch16_expedition")
	game.mana = 40
	check(_reach(Bell.ANCHOR), "bell keep reach for claim")
	Echoes.interact(game, true)
	check(Remembrance.claimed(game, Bell.CLAIM_ID), "bell keep claim set")
	check(game.mana == 65, "bell keep gives blue mana")
	check(game.journal_entries[-1].body.length() <= 420, "bell journal under limit")
	var m0: int = game.mana
	Echoes.interact(game, true)
	check(game.mana == m0, "bell pays once")

	_clear_echo(Bell.CLAIM_ID)
	_set_fact("ch11_cathedral", "quarter_choice", "written")
	_set_fact("ch11_cathedral", "cathedral_tide", "rise")
	await _load("ch16_expedition")
	game.green_mana = 10
	check(_reach(Bell.ANCHOR), "bell rise reach for claim")
	Echoes.interact(game, true)
	check(game.green_mana == 35, "bell rise gives green mana")

	# cap: full mana pool takes nothing on keep.
	_clear_echo(Bell.CLAIM_ID)
	_set_fact("ch11_cathedral", "quarter_choice", "spoken")
	_set_fact("ch11_cathedral", "cathedral_tide", "keep")
	await _load("ch16_expedition")
	game.mana = game.max_mana
	check(_reach(Bell.ANCHOR), "bell keep reach for cap")
	Echoes.interact(game, true)
	check(game.mana == game.max_mana, "bell keep respects mana cap")
	check(not Remembrance.claimed(game, Bell.CLAIM_ID), "a full player leaves the bell for later")

	# save/reload keeps the bell claim and reward.
	_clear_echo(Bell.CLAIM_ID)
	_set_fact("ch11_cathedral", "quarter_choice", "spoken")
	_set_fact("ch11_cathedral", "cathedral_tide", "keep")
	await _load("ch16_expedition")
	game.mana = 40
	check(_reach(Bell.ANCHOR), "bell reach for save test")
	Echoes.interact(game, true)
	var saved := Save.serialize_game(game)
	game._restore_game(saved, "")
	await physics_frame
	check(Remembrance.claimed(game, Bell.CLAIM_ID), "bell claim survives reload")
	check(game.mana == 65, "bell reward survives reload")
	check(_reach(Bell.ANCHOR), "bell reach after reload")
	Echoes.interact(game, true)
	check(game.mana == 65, "bell does not pay again after reload")
