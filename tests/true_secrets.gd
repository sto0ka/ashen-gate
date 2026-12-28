extends SceneTree
## A secret counts once, and nobody loses a find by coming to it in good health.
const Smoke = preload("res://tests/smoke.gd")
const Supplies = preload("res://scripts/supplies.gd")
const Works = preload("res://scripts/chapters/cathedral_works.gd")
const Watch = preload("res://scripts/chapters/watch_square.gd")
var game
var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	create_timer(100).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _count(state: Dictionary) -> int:
	return game.map_overlay._secret_count(state)


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	Smoke.TestAudio.install(game)
	await physics_frame
	game.set_physics_process(false)
	check(_count({"index_secret_open": true, "broken": ["index_secret_wedge"]}) == 1, "the vault in the Indexes counts once")
	check(_count({"works_secret": true, "broken": ["cathedral_secret_bar"]}) == 1, "the reliquary in the Works counts once")
	check(_count({"broken": ["hosp_linen_closet"]}) == 1, "the closet behind the ward counts")
	check(_count({"hosp_book": true, "hosp_sapling": true}) == 0, "an open book on a desk is not a secret")
	check(_count({"mark_found": true}) == 1, "the plate with a second face counts")

	game.max_hp = 135
	game.max_mana = 135
	game.hp = 50
	game.mana = 20
	game.green_mana = 20
	game.flasks = 2
	Supplies.restore(game, true, false)
	check(game.hp == 135 and game.mana == 20 and game.flasks == 2, "health where health is offered")
	Supplies.restore(game, false, true, true)
	check(game.mana == 135 and game.green_mana == 135 and game.flasks == 2, "both colours, to the brim")
	Supplies.restore(game, true, true)
	check(game.flasks == 3, "a whole man takes a flask away")
	game.flasks = 5
	Supplies.restore(game, true, true)
	check(game.flasks == 5, "but never a sixth")

	# The real places: the jewel in XV taken with full blue, and the boards before the reliquary.
	game._load_chapter("ch15_watch", true, false)
	game.flasks = 1
	game.player.position = Watch.GEM
	Watch.interact(game, true)
	check(game._state().watch_gem and game.flasks == 2, "the porter's jewel is not wasted")
	game._load_chapter("ch11_cathedral", true, false)
	var st: Dictionary = game._state()
	game.flasks = 1
	var at: Vector3 = Works.SECRET_POS + Vector3.UP * .1
	game.player.position = at
	var said: String = Works.interact(game, true)
	check(not st.get("works_secret", false) and said.contains("BOARDS"), "nobody walks round the boards: " + said)
	st.broken.append(Works.SECRET_BAR_ID)
	Works.interact(game, true)
	check(st.get("works_secret", false) == true, "broken open, the reliquary is his")
	print("TRUE SECRETS PASS" if failures == 0 else "TRUE SECRETS FAILED: %d" % failures)
	game.queue_free()
	await process_frame
	quit(mini(failures, 1))
