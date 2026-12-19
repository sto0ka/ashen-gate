extends SceneTree
## Stair fixes walked with the real capsule, gravity and no jump:
##  * the Mending House roof stair in the Glass Parish (top step met the roof lip)
##  * the Mother Tree root stair in the Orchard (was exactly 45 degrees), walked
##    all the way into the Register transition on foot.
## Also checks that a clinic ejection clears a fatal fall speed.
const Clinic = preload("res://scripts/chapters/glass_clinic.gd")
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
var game
var failures: Array[String] = []


func _initialize():
	create_timer(200).timeout.connect(func(): _finish("timeout"))
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		printerr("PARISH STAIRS CHECK FAILED: ", what)


func _finish(why := "") -> void:
	if why.is_empty() and failures.is_empty():
		print("PARISH STAIRS PASS: clinic roof stair and root stair walked without jumping; root stair reaches the Register on foot; clinic ejection clears fall speed")
		quit(0)
	else:
		printerr("PARISH STAIRS FAIL ", why, " ", failures)
		quit(1)


func _walk(target: Vector3, ticks := 600) -> String:
	var p: CharacterBody3D = game.player
	var still := 0
	var last := p.global_position
	for i in ticks:
		await physics_frame
		if game.story_director.is_transitioning():
			return "travel"
		var offset := target - p.global_position
		offset.y = 0
		if offset.length() < .2:
			return "arrived"
		var fall := -.5 if p.is_on_floor() else p.velocity.y - 9.8 / 60.
		p.velocity = offset.normalized() * 4.5 + Vector3.UP * fall
		p.move_and_slide()
		# main.gd drives the director from its own physics step, which the
		# test disables; drive it here so crossings are detected as in play.
		game.story_director.step_physics(1. / 60.)
		if p.global_position.distance_to(last) < .004:
			still += 1
			if still > 40:
				printerr("blocked at ", p.global_position, " toward ", target)
				return "blocked"
		else:
			still = 0
		last = p.global_position
	return "blocked"


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO
	game.player.reset_physics_interpolation()


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)

	# --- Mending House roof stair. ------------------------------------------
	game._load_chapter("ch9_glass", true, false)
	await physics_frame
	_place(Clinic.STAIR_FOOT + Vector3(0, .1, 1.2))
	for i in 10:
		await physics_frame
	var r: String = await _walk(Vector3(Clinic.STAIR_TOP.x, 0, Clinic.STAIR_TOP.z - 1.6))
	var p: Vector3 = game.player.global_position
	_check(r == "arrived" and p.y > Clinic.ROOF_Y - .1, "clinic roof stair: %s at %s" % [r, p])
	# And back down without catching.
	r = await _walk(Vector3(Clinic.STAIR_FOOT.x, 0, Clinic.STAIR_FOOT.z + 1.2))
	_check(r == "arrived" and game.player.global_position.y < .5, "clinic stair descent: %s at %s" % [r, game.player.global_position])

	# Caught while falling: the square landing must not carry the fall.
	var st: Dictionary = game._state()
	_place(Vector3(-46, 9, -14))
	game._fall_peak_speed = 30.
	game.player.velocity = Vector3.DOWN * 30.
	Clinic._caught(game, st, Clinic.runtime(game), "lens_0")
	_check(game._fall_peak_speed == 0. and game.player.velocity == Vector3.ZERO, "clinic ejection kept fall speed")
	_check(game.player.global_position.distance_to(Clinic.SQUARE_OUT) < .5, "clinic ejection landed wrong")

	# --- Mother Tree root stair, walked into the Register on foot. ----------
	game.level_states["ch5_orchard"] = {
		"heart_choice": "ilse", "heart_done": true, "heart_lead": true, "heart_echo": ""
	}
	game._load_chapter("ch5_orchard", true, false)
	await physics_frame
	_place(Heart.ROOT_STAIR + Vector3(-.2, .1, 1.0))
	for i in 30:
		await physics_frame
	var top: Vector3 = Heart.ROOT_STAIR + Heart.ROOT_STAIR_TOP
	var foot: Vector3 = Heart.ROOT_STAIR + Heart.ROOT_STAIR_FOOT
	var slope := rad_to_deg(atan2(top.y - foot.y, Vector2(top.x - foot.x, top.z - foot.z).length()))
	_check(slope < 40., "root stair still too steep: %.1f" % slope)
	r = await _walk(foot)
	_check(r == "arrived", "root stair foot: " + r)
	var past := top + (top - foot).normalized() * 1.5
	r = await _walk(past)
	_check(r == "travel", "root stair did not reach the Register on foot: %s at %s" % [r, game.player.global_position])
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	_finish()
