extends "res://tests/iron.gd"

const Core = preload("res://scripts/chapters/flesh_core.gd")
const BAR := Vector3(.94, .05, -59.47)


class BeatAudio extends "res://tests/smoke.gd".TestAudio:
	var beats := 0

	func play_at(_parent: Node3D, cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		if cue == "heartbeat":
			beats += 1


func _prompt(at: Vector3) -> String:
	game.player.position = at
	game._update_prompt()
	return game.labels.prompt.text


func _hold(ticks: int):
	game.unpick_held = true
	game._use()
	for i in ticks:
		Chapel.step(game, game._state(), .05)
	game.unpick_held = false


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.audio_3d.stop_all()
	game.audio_3d.queue_free()
	game.audio_3d = BeatAudio.new()
	game.add_child(game.audio_3d)
	for route in ["ride", "burn", "skip"]:
		game._init_level_states()
		game.story_flags.clear()
		game.journal_entries.clear()
		var mute: bool = route == "burn"
		game.level_states.ch5_orchard.heart_choice = "caelen" if mute else "ilse"
		game._load_chapter("ch13_iron", true, false)
		game._state().merge({"engine_regulator":true, "freight_done":true}, true)
		var old := Save.serialize_game(game)
		old.level_states.ch13_iron.erase("heart_felt")
		game._restore_game(old, "")
		await physics_frame
		game.narrative.clear_chapter()
		check(_prompt(Chapel.RIDE_USE).contains("RIDE"), "punch stand")
		check(_prompt(Vector3(.56, .05, -59.4)).contains("BURN"), "ticket wins overlap")
		game.player.position = Vector3(.94, .08, -58.2)
		await _walk(BAR)
		check(Line.interact(game).contains("GRATE"), "walk up to brass on legacy save")
		if route != "skip":
			_hold(12)
			check(Chapel.runtime(game).palm.visible and not game._state().heart_felt, "half a hold")
			game._save_game()
			game._load_game(false)
			await physics_frame
			check(not Chapel.runtime(game).palm.visible and not game._state().heart_felt, "interrupted by reload")
			_prompt(BAR)
			_hold(10)
			Chapel.step(game, game._state(), .05)
			check(not Chapel.runtime(game).palm.visible, "release cancels")
			game.narrative.clear_chapter()
			game.hp = 44
			var beats: int = game.audio_3d.beats
			_hold(40)
			var said: Array = Chapel.runtime(game).said
			check(said.size() == 1 and said[0][0] == ("ILSE" if mute else "CAELEN"), "one line, right voice")
			check(game.hp == 44 and game.audio_3d.beats == beats + 1, "one beat, no healing")
			check(game._state().heart_felt and _prompt(BAR).is_empty(), "once only")
		game.narrative.clear_chapter()
		_prompt(Chapel.RIDE_USE if route == "ride" else Chapel.BURN_USE)
		game._use()
		check(not game._state().engine_done, "ticket still requires confirmation")
		game._use()
		check(game._state().engine_done, "choice available")
		var save := Save.serialize_game(game)
		if route == "skip":
			save.level_states.ch13_iron.erase("heart_felt")
		game._restore_game(save, "")
		await physics_frame
		check(_prompt(BAR).is_empty(), "spent or cold")
		game._load_chapter("ch14_flesh", true, false)
		await physics_frame
		game._state().merge({"lung_done":true, "loom_done":true}, true)
		_prompt(Core.TENDER_USE)
		game._use()
		game._use()
		var lines: Array = Core.runtime(game).said
		check(game._state().core_tender and str(lines).count("hand on the grate") == (0 if route == "skip" else 1), "Tender remembers only a completed touch")
		check(not mute or not str(lines).contains("CAELEN"), "silent at the Core")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	print("IRON HEART: ", failures, " failures")
	quit(1 if failures else 0)
