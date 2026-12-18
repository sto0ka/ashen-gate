extends SceneTree

const Post = preload("res://scripts/chapters/blind_post.gd")
const Save = preload("res://scripts/save_system.gd")
const TestAudio = preload("res://tests/smoke.gd").TestAudio
var game

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(35).timeout.connect(func() -> void: quit(1))
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	await physics_frame
	TestAudio.install(game)
	game._load_chapter("ch3_kiln", true, false)
	var room: Dictionary = game.level_root.get_meta("blind_post")
	assert(not room.row.board.visible)
	game.player.global_position = Vector3(Post.FIRST, .1, 31)
	game._use()
	assert(not game._state().has("post_pulls"))
	room.block.global_position = Post.LOT
	room.block.linear_velocity = Vector3.ZERO
	Post.step(game, .4)
	assert(room.row.board.visible and room.gate.collision_layer == 0)
	assert(room.row.sign.text.contains("2 / 5"))
	assert(not game.story_flags.has("stillhouse_relay"))
	assert(Save.write_save(game, true))

	_press(1)
	assert(room.row.tags[0].text.contains("LOW") and room.row.tags[1].text.contains("HIGH"))
	assert(room.row.tags[2].text.contains("HIGH"))
	assert(Save.write_save(game))
	game._load_game()
	room = game.level_root.get_meta("blind_post")
	assert(game._state().post_pulls == 1 and is_equal_approx(room.row.bolts[1].position.y, 1.12))
	_press(1)
	assert(game._state().post_pulls == 0)
	_press(2)
	game.player.global_position = Vector3(-20.57, .1, 31.4)
	game._update_prompt()
	assert(game.labels.prompt.text.contains("RESET BOLTS"))
	game._use()
	assert(game._state().post_pulls == 0)

	game.player.global_position = Post.CHALK + Vector3.FORWARD
	game._use()
	assert(game.story_flags.has("post_drawing") and not game.story_flags.has(Post.SIGNED))
	for i in [1, 3, 5]:
		_press(i)
	assert(game.story_flags.has(Post.REPAIRED) and _chair_flasks() == 1)
	game._use()
	assert(_chair_flasks() == 1)
	assert(Save.write_save(game))
	game._load_game()
	room = game.level_root.get_meta("blind_post")
	assert(room.row.sign.text == "WITHIN REACH" and _chair_flasks() == 1)
	for bolt: Node3D in room.row.bolts:
		assert(is_equal_approx(bolt.position.y, .51))
	game.player.global_position = Post.CHAIR + Vector3.FORWARD
	var flasks: int = game.flasks
	game._update_pickups(.02)
	assert(game.flasks == flasks + 1 and _chair_flasks() == 0)
	assert(Save.write_save(game))
	game._load_game()
	assert(_chair_flasks() == 0 and not game.story_flags.has(Post.SIGNED))

	game._load_game(true)
	assert(not game.story_flags.has(Post.REPAIRED))
	for i in [4, 2, 3]:
		_press(i)
	assert(game.story_flags.has(Post.REPAIRED) and not game.story_flags.has("post_drawing"))
	game.player.global_position = Post.DESK + Vector3.FORWARD * 1.4
	game._use()
	assert(game.story_flags.has(Post.SIGNED))
	game.player.global_position = Post.CHALK + Vector3.FORWARD
	game._use()
	assert(game.story_flags.has("post_drawing") and _chair_flasks() == 1)
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	print("LOW BOLTS PASS — both solutions, reset, saved moves, optional clue, one flask, independent signature")
	quit()


func _press(number: int) -> void:
	game.player.global_position = Vector3(Post.FIRST - (number - 1) * Post.SPACING, .1, 31.3)
	game._update_prompt()
	assert(game.labels.prompt.text.contains("PULL %d" % number))
	game._use()


func _chair_flasks() -> int:
	return game.pickups.filter(func(item: Dictionary) -> bool: return item.id == "post_chair_flask").size()
