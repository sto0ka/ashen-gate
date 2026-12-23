extends SceneTree
## Echo brand: Hollis Brand's market stall (ch9) and watch docket (ch15) answer
## the Customs choice across filed / broke / unmade, connect through the settled
## bill, and pay once with capped supplies that survive reload and roll back on
## a chapter restart.

const Echoes = preload("res://scripts/echoes/echoes.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const SaveSystem = preload("res://scripts/save_system.gd")
const Market = preload("res://scripts/echoes/brand_market.gd")
const Docket = preload("res://scripts/echoes/brand_docket.gd")
const L = preload("res://scripts/level_builder.gd")

const MARKET_NEAR := [
	Vector3(0, 0, 46), Vector3(-24, 0, -56), Vector3(0, 0, 9), Vector3(-35, 0, 32),
	Vector3(35, 0, 32), Vector3(-35, 0, 22), Vector3(3.07, 0, 37.5), Vector3(0, 0, 42),
]
const WATCH_NEAR := [
	Vector3(2.42, 0, 17.9), Vector3(-6.6, 0, 25.3), Vector3(-11, -3.2, 16),
	Vector3(10, 4, 17), Vector3(-4.3, 0, -7.4), Vector3(0, 0, 36), Vector3(0, 0, 32),
]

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
	await _market()
	await _watch()
	await _reachability()
	_text_limits()
	if failed == 0:
		print("ECHO BRAND PASS: market and watch echo Brand across every Customs outcome")
	game.queue_free()
	await process_frame
	await process_frame
	quit(mini(failed, 1))


func _fresh() -> void:
	game.story_flags.clear()
	game.journal_entries.clear()
	game.mana = 50
	game.green_mana = 45
	game.flasks = 2
	game._refresh_hud_numbers()


func _set_trust(value: String) -> void:
	game.level_states["ch4_hollow"]["customs_way"] = value


func _set_stores(open: bool) -> void:
	game.level_states["ch4_hollow"]["story_world"]["bonded_solved"] = open


func _load(cid: String) -> void:
	game._load_chapter(cid, true, false)
	await physics_frame
	await physics_frame


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.08, pos.z)
	game.player.velocity = Vector3.ZERO


func _market() -> void:
	# Trusted without the shortcut: a lit stall and a parcel, no flask.
	_fresh()
	_set_trust("filed")
	_set_stores(false)
	await _load("ch9_glass")
	var room: Dictionary = game.level_root.get_meta(Market.META)
	check(room.state == "trusted", "market filed builds a trusted scene")
	check(not room.stores, "market without stores_open has no bonded crate")
	_place(Market.USE)
	check(Echoes.interact(game) == "[ E ] TAKE THE SUPPLY PARCEL", "market trusted parcel prompt")
	_place(Market.STORES)
	check(Echoes.interact(game) == "", "market without stores_open: no flask prompt")

	# Trusted with the shortcut: the bonded-stores flask crate appears.
	_fresh()
	_set_trust("filed")
	_set_stores(true)
	await _load("ch9_glass")
	room = game.level_root.get_meta(Market.META)
	check(room.state == "trusted" and room.stores, "market trusted + stores_open has bonded crate")
	_place(Market.STORES)
	check(Echoes.interact(game) == "[ E ] OPEN THE BONDED-STORES CRATE", "market stores flask prompt")

	# Wronged: shuttered stall and the rain bill.
	_fresh()
	_set_trust("broke")
	await _load("ch9_glass")
	room = game.level_root.get_meta(Market.META)
	check(room.state == "wronged", "market broke builds a wronged scene")
	_place(Market.USE)
	check(Echoes.interact(game) == "[ E ] SETTLE THE BILL  •  10 BLUE", "market bill prompt")

	# Unmade: anonymous closed stall, no prompt.
	_fresh()
	_set_trust("")
	await _load("ch9_glass")
	room = game.level_root.get_meta(Market.META)
	check(room.state == "closed", "market unmade builds a closed scene")
	_place(Market.USE)
	check(Echoes.interact(game) == "", "market unmade has no prompt")

	# Parcel claim: pays once, clamps to the mana cap.
	_fresh()
	_set_trust("filed")
	_set_stores(true)
	await _load("ch9_glass")
	game.mana = game.max_mana - 10
	_place(Market.USE)
	check(Echoes.interact(game, true) != "", "parcel claim acts")
	check(game.mana == game.max_mana, "parcel clamps to the mana cap")
	check(Remembrance.claimed(game, "brand_market"), "parcel claimed")
	check(not game.level_root.get_meta(Market.META).brand_market.visible, "parcel leaves the counter at once")
	var before: int = game.mana
	Echoes.interact(game, true)
	check(game.mana == before, "parcel pays once")

	# Flask claim clamps to five.
	game.flasks = 5
	_place(Market.STORES)
	Echoes.interact(game, true)
	check(not Remembrance.claimed(game, "brand_stores"), "full flasks leave the crate for later")
	game.flasks = 4
	check(Echoes.interact(game, true) != "", "stores claim acts")
	check(game.flasks == 5, "flask clamps to cap 5")
	check(Remembrance.claimed(game, "brand_stores"), "stores claimed")

	# Bill: declined when short, then settled for green at a blue cost.
	_fresh()
	_set_trust("broke")
	await _load("ch9_glass")
	game.mana = 5
	_place(Market.USE)
	check(Echoes.interact(game, true) != "" and not Remembrance.claimed(game, "brand_bill"), "bill declined when short")
	game.mana = game.max_mana
	game.green_mana = game.max_mana - 10
	check(Echoes.interact(game, true) != "", "bill settles")
	check(game.mana == game.max_mana - 10, "bill costs blue")
	check(game.green_mana == game.max_mana, "bill grants green clamped")
	check(Remembrance.claimed(game, "brand_bill"), "bill claimed once")
	var green: int = game.green_mana
	Echoes.interact(game, true)
	check(game.green_mana == green, "bill pays once")

	# Save and reload keep the claim and never repay.
	_fresh()
	_set_trust("filed")
	await _load("ch9_glass")
	game.mana = 50
	_place(Market.USE)
	Echoes.interact(game, true)
	check(Remembrance.claimed(game, "brand_market"), "claimed before save")
	var snap: Dictionary = SaveSystem.serialize_game(game)
	game._restore_game(snap, "")
	await physics_frame
	await physics_frame
	check(Remembrance.claimed(game, "brand_market"), "claim survives reload")
	_place(Market.USE)
	check(Echoes.interact(game) == "", "no repay after reload")

	# A chapter restart rolls the claim back to the entry snapshot.
	_fresh()
	_set_trust("filed")
	await _load("ch9_glass")
	game.mana = 50
	_place(Market.USE)
	Echoes.interact(game, true)
	check(Remembrance.claimed(game, "brand_market"), "claimed before restart")
	game._restart_chapter()
	await physics_frame
	await physics_frame
	check(not Remembrance.claimed(game, "brand_market"), "restart rolls the claim back")


func _watch() -> void:
	_fresh()
	_set_trust("filed")
	await _load("ch15_watch")
	var room: Dictionary = game.level_root.get_meta(Docket.META)
	check(room.state == "trusted", "watch filed builds a trusted scene")
	_place(Docket.DESK)
	check(Echoes.interact(game) == "[ E ] READ THE FILED DOCKET", "watch docket prompt")

	_fresh()
	_set_trust("broke")
	await _load("ch15_watch")
	room = game.level_root.get_meta(Docket.META)
	check(room.state == "wronged", "watch broke builds a wronged scene")
	_place(Docket.DESK)
	check(Echoes.interact(game) == "[ E ] READ BRAND'S TESTIMONY", "watch notice prompt without a settled bill")

	_fresh()
	_set_trust("")
	await _load("ch15_watch")
	room = game.level_root.get_meta(Docket.META)
	check(room.state == "none", "watch unmade builds nothing")
	_place(Docket.DESK)
	check(Echoes.interact(game) == "", "watch unmade has no prompt")

	# Docket claim: pays once and clamps.
	_fresh()
	_set_trust("filed")
	await _load("ch15_watch")
	game.mana = game.max_mana - 5
	_place(Docket.DESK)
	Echoes.interact(game, true)
	check(game.mana == game.max_mana and Remembrance.claimed(game, "brand_docket"), "watch docket claim + clamp")
	var before: int = game.mana
	Echoes.interact(game, true)
	check(game.mana == before, "watch docket pays once")

	# The two scenes connect: settle the market bill, then the watch notice
	# hides a flask behind it.
	_fresh()
	_set_trust("broke")
	await _load("ch9_glass")
	_place(Market.USE)
	Echoes.interact(game, true)
	check(Remembrance.claimed(game, "brand_bill"), "bill settled for the connection")
	check(not game.level_root.get_meta(Market.META).brand_bill.visible, "bill leaves the crate at once")
	await _load("ch15_watch")
	_place(Docket.DESK)
	check(Echoes.interact(game) == "[ E ] READ THE NOTICE  •  A FLASK BEHIND IT", "watch shows flask when bill settled")
	Echoes.interact(game, true)
	check(Remembrance.claimed(game, "brand_watch_left"), "watch left flask claimed")
	game.story_flags.erase("echo/brand_watch_left")
	game.flasks = 5
	check(Echoes.interact(game) == "BEHIND THE NOTICE  •  YOUR FLASKS ARE FULL", "full flasks are explained")


func _reachability() -> void:
	_fresh()
	_set_trust("filed")
	_set_stores(true)
	await _load("ch9_glass")
	for a in [Market.USE, Market.STORES]:
		check(_floor_ok(a.x, a.z), "market floor under %s" % str(a))
		check(_capsule_ok(a.x, a.z), "market capsule fits at %s" % str(a))
	_clearance(Market.USE, MARKET_NEAR, "market USE")
	_clearance(Market.STORES, MARKET_NEAR, "market STORES")
	_fresh()
	_set_trust("filed")
	await _load("ch15_watch")
	check(_floor_ok(Docket.DESK.x, Docket.DESK.z), "watch floor under the desk")
	check(_capsule_ok(Docket.DESK.x, Docket.DESK.z), "watch capsule fits at the desk")
	_clearance(Docket.DESK, WATCH_NEAR, "watch DESK")


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_ok(x: float, z: float) -> bool:
	var hit := _ray(Vector3(x, 7, z), Vector3(x, -3, z))
	return not hit.is_empty() and absf((hit.position as Vector3).y) < 0.6


func _capsule_ok(x: float, z: float) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var capsule: Shape3D = (game.player.get_child(0) as CollisionShape3D).shape
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = L.LAYER_WORLD
	q.shape = capsule
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, 1.0, z))
	return space.intersect_shape(q, 1).is_empty()


func _clearance(anchor: Vector3, points: Array, label: String) -> void:
	for pt: Vector3 in points:
		var d := Vector2(anchor.x - pt.x, anchor.z - pt.z).length()
		check(d > 3.5, "%s clear of %s (%.1f m)" % [label, str(pt), d])


func _text_limits() -> void:
	var bodies := [Market.PARCEL_BODY, Market.STORES_BODY, Market.BILL_BODY,
		Docket.DOCKET_BODY, Docket.NOTICE_BODY, Docket.LEFT_BODY]
	for b: String in bodies:
		check(b.length() <= 420, "journal body within 420 chars")
	var shorts := [Market.PARCEL_SHORT, Market.STORES_SHORT, Market.BILL_SHORT,
		Docket.DOCKET_SHORT, Docket.NOTICE_SHORT, Docket.LEFT_SHORT]
	for s: String in shorts:
		check(s.length() <= 80, "hud message within 80 chars")
	check(Market.BILL_LINE.length() <= 90, "subtitle within 90 chars")
