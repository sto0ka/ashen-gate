extends SceneTree

const Knock = preload("res://scripts/depth/knock.gd")
const Monastery = preload("res://scripts/chapters/monastery.gd")
const Save = preload("res://scripts/save_system.gd")
var game
var errors := 0


func _initialize():
	create_timer(100).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch2_tower", true, false)
	await physics_frame
	game.level_states.ch2_tower.bonaval_past = true
	await _cross(Vector3(23, .08, 33), "bonaval")
	for i in 20:
		game._physics_process(1.0 / 60)
	_walk(0, 17)
	_walk(-6.18, 17)
	_walk(-6.18, 12.36)
	for j in 193:
		var a: float = mini(j, 192 - j) * .17
		_walk(-6.18 - sin(a), 11.36 + cos(a))
		if j == 96:
			print("Turret landing ", game.player.position)
			assert(game.player.position.y > 11)
	_walk(-6.18, 17)
	_walk(0, 17)
	_walk(0, 0)
	_walk(-9, 0)
	_use("LAY SISTER")
	_walk(-27, 0)
	_walk(0, 0)
	_walk(9, 0)
	_walk(7.2, 0)
	_walk(7.2, 6.5)
	_walk(0, 6.5)
	_walk(0, -12)
	_walk(7, -12)
	_use("SACRISTAN")
	_walk(0, -12)
	_walk(0, 0)
	_walk(-17, 0)
	_walk(-17, -6)
	_walk(-12, -6)
	_walk(-12, -11.65)
	_walk(-14.1, -11.65)
	_walk(-14.1, -15.2)
	_use("WELL KEEPER")
	_walk(-14.1, -11.65)
	_walk(-6, -11.65)
	_walk(-6, -20.2)
	_walk(-1.65, -20.45)
	_knock(Monastery.FOURTH)
	assert(not game._state().answered and game._state().verse == 0)
	_walk(.6, -20.2)
	_walk(.6, -16.6)
	_use("WATER")
	assert(game._state().verse == 0)
	_walk(.6, -20.2)
	_use("BREAD")
	_use("BREAD") # Out of turn keeps the place.
	assert(game._state().verse == 1)
	assert(Save.write_save(game))
	game._load_game(false)
	await physics_frame
	assert(game.chapter_id == "bonaval" and game._state().verse == 1)
	_walk(.6, -23.8)
	_use("SALT")
	_walk(.6, -16.6)
	_use("WATER")
	assert(game._state().verse == 3 and not game._state().answered)
	assert(not "fourth_bowl" in game.story_flags and _gifts() == 0)
	assert(Monastery.guide(game._state()).target == Monastery.FOURTH)
	assert(Save.write_save(game))
	game._load_game(false)
	await physics_frame
	assert(game._state().verse == 3 and game.level_root.get_meta("fourth_bowl").material_override == game.mats.mana)
	_walk(.6, -20.2)
	_walk(-1.65, -20.45)
	assert("[ K ]" in Monastery.interact(game))
	game._use()
	_knock(Vector3(-1.65, 0, -20.9))
	Monastery.step(game, game._state(), 60)
	assert(game._state().verse == 3 and not game._state().answered and _gifts() == 0)
	_knock(Monastery.FOURTH)
	assert(game._state().answered and "fourth_bowl" in game.story_flags)
	_knock(Monastery.FOURTH)
	assert(game.story_flags.count("fourth_bowl") == 1 and _gifts() == 1)
	_walk(.6, -20.2)
	_walk(-6, -20.2)
	_walk(-6, -11.65)
	_walk(-12, -11.65)
	_walk(-12, -6)
	_walk(-17, -6)
	_walk(-17, 0)
	_walk(0, 0)
	_walk(0, 27)
	await _cross(Vector3(0, .08, 28), "ch2_tower")
	assert(game._state().bonaval_past and game.level_states.bonaval.answered)
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if not errors:
		print(
			"MONASTERY PASS: both gates, nave, west portal, sacristy, cloister, well, chapter house, bells, table knock and reload"
		)
	quit(errors)


func _cross(start: Vector3, destination: String):
	var d = game.story_director
	game.player.position = start - Vector3.BACK * .6
	d.step_physics(.85)
	var hit = game.player.move_and_collide(Vector3.BACK * 1.85)
	assert(hit == null)
	d.step_physics(.05)
	if not d.is_transitioning():
		push_error("Did not trigger gate")
		quit(1)
		await process_frame
	d._process(.21)
	await process_frame
	d._process(.06)
	d._process(.21)
	await physics_frame
	assert(game.chapter_id == destination and not d.is_transitioning())


func _walk(x: float, z: float):
	var p: CharacterBody3D = game.player
	for i in 420:
		var delta := Vector3(x, p.position.y, z) - p.position
		if delta.length() < .085:
			return
		p.velocity = delta.limit_length(.10) * 60 + Vector3.DOWN * .4
		p.move_and_slide()
	if errors == 0 and p.get_slide_collision_count():
		print(p.get_slide_collision(0).get_normal(), p.get_slide_collision(0).get_collider())
	push_error("Blocked at %s on way to %s" % [p.position, Vector2(x, z)])
	errors += 1
	if errors >= 2:
		quit(1)
	p.position = Vector3(x, .075, z)


func _use(word: String):
	game._update_prompt()
	if not word in game.labels.prompt.text:
		push_error("Missing %s at %s" % [word, game.player.position])
		errors += 1
	game._use()


func _gifts() -> int:
	return game.pickups.filter(func(e): return e.id == "monastery_fourth").size()


func _knock(target: Vector3) -> void:
	game.camera.look_at(target)
	var key := InputEventKey.new()
	key.keycode = KEY_K
	key.pressed = true
	game._input(key)
	Knock.step(game, 1.1)
	game.camera.rotation = Vector3.ZERO
