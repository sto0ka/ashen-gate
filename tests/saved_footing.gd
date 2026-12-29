extends SceneTree

## A save on a moving lift stands the player where they got on, and pushed blocks
## stay where they were pushed.

const Save = preload("res://scripts/save_system.gd")
const Lung = preload("res://scripts/chapters/flesh_lung.gd")

var game
var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(240.0).timeout.connect(func() -> void: quit(1))
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _rides()
	await _blocks()
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	if failed == 0:
		print("SAVED FOOTING PASS: lifts in motion and pushed blocks")
	quit(mini(failed, 1))


func _mount(cid: String, patch: Dictionary = {}) -> Dictionary:
	game._init_level_states()
	game.level_states[cid].merge(patch, true)
	game.hp = 100
	game._load_chapter(cid, true, false)
	await physics_frame
	return game._state()


func _reload(checkpoint: bool = false) -> Dictionary:
	if not checkpoint:
		game._save_game()
	game._load_game(checkpoint)
	await physics_frame
	return game._state()


## Real frames of the whole game, so floors and lifts behave as in play.
func _live(frames: int) -> void:
	game.set_physics_process(true)
	for i in frames:
		game.hp = game.max_hp
		await physics_frame
	game.set_physics_process(false)


func _floor_below() -> float:
	var from: Vector3 = game.player.global_position + Vector3.UP * 0.5
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0, 1)
	ray.exclude = [game.player.get_rid()]
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	return INF if hit.is_empty() else from.y - 0.5 - (hit.position as Vector3).y


func _rides() -> void:
	# XIV: board at the bottom, save on the way up.
	var st := await _mount("ch14_flesh", {"lung_done": true, "heart_done": false})
	game.enemies.clear()
	game.player.position = Lung.LIFT_POS + Vector3(0, 0.05, 2.4)
	game._reset_arrival_motion()
	await _live(12)
	var ground: Vector3 = game.player.position
	game.player.position = Lung.LIFT_POS + Vector3(0, 0.1, 0)
	await _live(200)
	check(game.player.position.y > 2.0, "XIV the lift carries: %.2f" % game.player.position.y)
	st = await _reload()
	check(game.player.position.distance_to(ground) < 0.3 and _floor_below() < 0.3, "XIV a load stands you where you got on")

	# II: the counterweight lift keeps its own height, so the rider is saved on it.
	st = await _mount("ch2_tower", {"lift_powered": true, "lift_unjammed": true})
	game.enemies.clear()
	game.player.position = Vector3(0, 0.1, -1.6)
	game._reset_arrival_motion()
	await _live(12)
	game.player.position = Vector3(0, 0.12, -6.57)
	game.moving_lift.active = true
	await _live(150)
	check(game.player.position.y > 1.0, "II the lift carries: %.2f" % game.player.position.y)
	var kept: Array = Save.serialize_game(game).pos
	check(absf(float(kept[1]) - game.moving_lift.body.global_position.y) < 0.6, "II mid-ride saves you on the lift: %s" % [kept])
	await _live(400)
	check(st.lift_completed, "II the lift arrives")
	kept = Save.serialize_game(game).pos
	check(float(kept[1]) > 5.0, "II at the top you stay at the top")


func _block(id: String) -> RigidBody3D:
	for b: RigidBody3D in game.pushable_blocks:
		if is_instance_valid(b) and str(b.name) == "weighted_block_" + id:
			return b
	return null


func _blocks() -> void:
	var st := await _mount("ch1_court", {"cage_dropped": true, "fractured": true, "coldopen_done": true, "gatehouse_open": true})
	var plates: Array = game.pressure_plates
	check(plates.size() == 2, "I has two plates")
	var ids := ["plinth_west", "counterweight_east"]
	for i in 2:
		_block(ids[i]).position = plates[i].pos + Vector3.UP * 0.65
	await _live(20)
	check(plates[0].pressed and plates[1].pressed, "I both plates are down")
	st = await _reload()
	await _live(20)
	check(game.pressure_plates[0].pressed and game.pressure_plates[1].pressed, "I and stay down after a load")
	check(not st.has("blocks"), "I nothing left over in the live state")
	var home := Vector3(-3.8, 0.65, -0.4)
	game._load_chapter("ch1_court", true, false)
	check(_block("plinth_west").position.distance_to(home) < 0.1, "I coming back later sets them where they began")
	_block("plinth_west").position = Vector3(0, -40, 0)
	st = await _reload()
	check(_block("plinth_west").position.distance_to(home) < 0.3, "I a block lost below comes home")
