extends "res://tests/breach_hand.gd"

const Ending = preload("res://scripts/ending.gd")
const BOARD_FRONT := Vector3(-1.25, .05, 44.35)
const NEAR := Vector3(8, .05, 23.5)


func _prompt(at: Vector3) -> String:
	_place(at)
	game._update_prompt()
	return game.labels.prompt.text


func _paper_in_book() -> bool:
	for page in Ending.book(game):
		if page.who == "closed_hand":
			return page.line.contains("child's drawing")
	return false


func _run():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _fresh()
	_place(EAST, 0, -.9)
	_step(85)
	_check(game._state().hand_here and _prompt(NEAR).is_empty(), "no offer without paper")
	_check(not _paper_in_book(), "original page when skipped")
	for voice in ["caelen", "ilse"]:
		await _fresh(voice)
		game._state().erase("notice_taken")
		game._state().erase("notice_given")
		await _reload()
		game.narrative.clear_chapter()
		_check(_prompt(Breach.RETURN_EXIT).contains("LIFT BACK"), "return route")
		_check(not _prompt(Vector3(-3, .05, 42)).contains("DRAWING"), "back of board")
		_check(_prompt(BOARD_FRONT).contains("TAKE THE DRAWING"), "old save at board")
		game._use()
		_check(game._state().notice_taken and not game.narrative.is_speaking(), "silent pickup")
		await _reload()
		_check(not game.level_root.get_node("lift_notices/family_drawing").visible, "empty board on load")
		_check(_prompt(BOARD_FRONT).is_empty() and not _paper_in_book(), "only taken")
		_place(EAST, 0, -.9)
		_step(85)
		await _reload()
		game.narrative.clear_chapter()
		_check(_prompt(Vector3(7.5, .05, 23.7)).contains("PORTCULLIS"), "lever wins at overlap")
		_check(_prompt(NEAR).contains("HOLD OUT THE DRAWING"), "offer after reload")
		game._use()
		_check(not game.narrative.is_speaking() and _prompt(NEAR).is_empty(), "silent and once")
		await _reload()
		var paper = game.level_root.get_node("looking_at_hand/family_drawing")
		_check(paper.visible and paper.position.x < 0 and paper.texture == Hand.DRAWING, "his right hand")
		_check(_paper_in_book(), "kept in passage book")
		_check(_prompt(NEAR).is_empty(), "no second offer after load")
		_place(Vector3(0, .05, 13))
		_step(1)
		_check(_prompt(NEAR).is_empty() and not game._state().hand_here, "departed")
	await _fresh()
	_place(BOARD_FRONT)
	game._use()
	game._damage_enemy(_man(), 9999)
	await _reload()
	_check(_prompt(NEAR).is_empty() and not _paper_in_book(), "no offer or comment after fall")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	print("BREACH DRAWING: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
