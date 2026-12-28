extends SceneTree

const Combat = preload("res://scripts/combat_systems.gd")
const Save = preload("res://scripts/save_system.gd")
const Hospital = preload("res://scripts/chapters/orchard_hospital.gd")
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
const Orchard = preload("res://scripts/chapters/chapter_5_orchard.gd")
var game
var errors := 0


func _initialize():
	create_timer(180).timeout.connect(func(): quit(1))
	call_deferred("_run")


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.has_voltaic = true
	game.level_states.ch4_hollow.merge(
		{
			"shipyard_done": true,
			"customs_done": true,
			"quay_open": true,
			"lockyard_done": true,
			"lk_choice": "mark"
		},
		true
	)
	game._load_chapter("ch4_hollow", true, false)
	await physics_frame
	game.player.position = Vector3(-11.5, .08, -62)
	assert(not game.story_director.request_transition("enter_orchard"))
	_use("KNOCK")
	var old = Save.read_save(true)
	old.level_states.erase("ch5_orchard")
	assert(Save._write_json(Save.CHECKPOINT_PATH, old))
	game._load_game(true)
	await physics_frame
	game.story_director.step_physics(.85)
	_hear_out()
	_use("ENTER THE ORCHARD")
	await _travel("ch5_orchard")
	assert(Save.read_save(true).chapter_id == "ch5_orchard")
	assert(game.level_states.ch4_hollow.lk_choice == "mark")
	var st = game._state()
	var o = game.level_root.get_meta("orchard")
	assert(o.gate.visible and o.gate.collision_layer == 1)
	# Every tree has its own leaves, and only the thin copy of them throws a shadow.
	var leaves: Array[Node] = game.level_root.find_children("*foliage_clusters*", "MultiMeshInstance3D", true, false)
	var shades: Array[Node] = game.level_root.find_children("*crown_shade*", "MultiMeshInstance3D", true, false)
	assert(leaves.size() > 3 and leaves.size() == shades.size())
	for i in leaves.size():
		assert(leaves[i].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert(shades[i].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		assert(shades[i].multimesh.instance_count * 2 < leaves[i].multimesh.instance_count)
	_walk(0, 25)
	for tick in 260:
		Orchard.step(game, st, 1.0 / 60)
	assert("orchard_signal" in game.story_flags)
	_walk(0, 13)
	_walk(-11.8, 13)
	_walk(-11.8, 4.1)
	assert(game.player.position.y > 2.9)
	_walk(-3, 4.1)
	_use("ONCE")
	assert(st.chimes == 1)
	_walk(3, 4.1)
	_use("TWICE")
	assert(st.chimes == 2)
	assert(Save.write_save(game))
	game._load_game(false)
	await physics_frame
	st = game._state()
	o = game.level_root.get_meta("orchard")
	assert(st.chimes == 2)
	_walk(-3, 4.1)
	_use("ONCE")
	assert("ilse_knock" in game.story_flags)
	_walk(11.8, 4.1)
	_walk(11.8, 13)
	assert(game.player.position.y < .2)
	_walk(0, 13)
	_walk(0, 0)
	_walk(-18.5, 0)
	_walk(18.5, 0)
	_walk(0, 0)
	for t in [11.99, 14.99, 21.99]:
		st.season = t
		game._physics_process(.02)
		await physics_frame
		assert(Orchard.phase(st) == ("warning" if t < 12 else ("chorus" if t < 15 else "calm")))
	# Exercise real arc raycasts and both phase refusals. The captured note
	# must last through a save and a whole cycle.
	game.player.position = Vector3(22, .08, 0)
	st.season = 1
	_cast(o, 0)
	assert(not st.get("mill_caught", false))
	st.season = 16
	_cast(o, 0)
	assert(st.mill_caught)
	_cast(o, 1)
	assert(not st.get("mill_halted", false))
	assert(Save.write_save(game))
	game._load_game(false)
	await physics_frame
	st = game._state()
	o = game.level_root.get_meta("orchard")
	assert(st.mill_caught)
	st.season = 1
	_cast(o, 1)
	assert(st.mill_method == "answer")
	for tick in 96:
		game._update_puzzles(1.0 / 60)
	assert(game.level_root.get_meta("orchard_mill").sluice_gate.collision_layer == 0)
	game.player.position = Vector3(56.6, .08, 0)
	_use("FREE THE HEART-TREE")
	assert(st.mill_done)
	game.player.position = Vector3(0, .08, 0)
	game._update_puzzles(.01)
	assert(o.gate.visible)
	# Open the observation window and exercise the confirmation through E.
	for bar in game.breakables.duplicate():
		if is_instance_valid(bar) and bar.get_meta("id", "") == Hospital.BAR:
			game._smash_pot(bar)
	game._update_puzzles(.01)
	assert(st.hosp_open)
	game.player.position = Hospital.WAX + Vector3.UP * .08
	_use("SEAL EVERY GRAFT")
	assert(not st.hospital_done)
	_use("AGAIN TO CONFIRM")
	assert(st.hospital_done and st.graft_choice == "keep")
	game.player.position = Vector3(0, .08, 0)
	game._update_puzzles(.01)
	assert(st.open_roots and o.gate.visible)
	for tick in 125:
		Orchard.step(game, st, 1.0 / 60)
	assert(not o.gate.visible and not o.gate.collision_layer)
	_walk(0, -17.25)
	game.player.position = Heart.HUSH_STONE + Vector3.UP * .08
	game._update_puzzles(.02)
	assert(st.heart_woken)
	var room = game.level_root.get_meta(Heart.META)
	for i in 3:
		_cycle(st)
		var knot: int = room.marked
		assert(knot >= 0)
		game.player.position = Heart.knot_pos(knot) + Vector3.BACK * 1.2 + Vector3.UP * .08
		_use("HUSH")
		assert(st.heart_knots == i + 1)
		for e in game.enemies.duplicate():
			if (
				is_instance_valid(e)
				and room.wave.has(e.get_meta("id", ""))
				and e.get_meta("id", "") != Heart.ECHO_ID
			):
				e.set_meta("has_shield", false)
				e.set_meta("guard", 0.0)
				game._damage_enemy(e, 9999, false)
	game.player.position = Heart.HUSH_STONE + Vector3.UP * .08
	_cycle(st)
	assert(st.heart_echo == "heard")
	assert(not game.level_root.get_meta(Hospital.META).ilse.visible)
	game.player.position = Heart.HEART + Vector3.UP * .08
	_use("EAR TO THE HEART")
	_hear_out()
	game.player.position = Heart.CAELEN_ROOT + Vector3.UP * .08
	_use("ROOT YOUR VOICE")
	game._update_puzzles(.02)
	assert(st.heart_choice == "caelen" and st.heart_done)
	game._objective()
	assert("LISTEN" in game.labels.goal.text)
	_hear_out()
	game._objective()
	assert("ROOT STAIR" in game.labels.goal.text)
	game.player.position = Heart.ROOT_STAIR + Vector3.UP * .08
	game._update_puzzles(.02)
	_hear_out()
	game._update_puzzles(.02)
	assert(st.heart_lead and Save.read_save(true).level_states.ch5_orchard.heart_lead)
	game.player.position = Vector3(-10, -3, 26)
	game._update_puzzles(.01)
	assert(game.player.position.z == 12)
	_walk(0, 34)
	game.story_director.step_physics(.85)
	assert(game.player.move_and_collide(Vector3.BACK * 2.5) == null)
	game.story_director.step_physics(.05)
	await _travel("ch4_hollow")
	assert(game.level_states.ch5_orchard.chimes == 3)
	assert(game.player.position.distance_to(Vector3(-11.5, 0, -61)) < .2)
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if errors == 0:
		print(
			"ORCHARD PASS: legacy gate, return, two stairs, song, reload, coils, wax, Echo, final choice, Root Stair and recovery"
		)
	quit(errors)


func _cycle(st: Dictionary):
	for t in [12.0, 15.0, 21.99]:
		st.season = t
		game._update_puzzles(.02)


func _cast(o: Dictionary, i: int):
	var start: Vector3 = game.player.position + Vector3.UP * 1.6
	var ray: Vector3 = o.coils[i].node.global_position - start
	var hit := Combat.fire_voltaic_arc(game, start, ray)
	assert(hit.hit_type == "conduit")


func _travel(destination: String):
	var d = game.story_director
	assert(d.is_transitioning())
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


## Everyone finishes speaking.
func _hear_out() -> void:
	game.narrative.set_gameplay_hud_visible(true)
	for i in 4000:
		if not game.narrative.is_busy():
			return
		game.narrative.tick(.1)
