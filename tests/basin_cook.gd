extends "res://tests/expedition.gd"

const NEAR := Vector3(6.5,.05,24.94)
const Smoke = preload("res://tests/smoke.gd")


func _prompt(at: Vector3) -> String:
	game.player.position = at
	game._update_prompt()
	return game.labels.prompt.text


func _camp() -> Dictionary:
	return game.level_root.get_meta("expedition")


func _hold(ticks: int):
	game.unpick_held = true
	game._use()
	for i in ticks:
		game._update_puzzles(.05)
	game.unpick_held = false


func _page() -> String:
	for page in game.journal_entries:
		if page.id=="signal_end":
			return page.body
	return ""


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	Smoke.TestAudio.install(game)
	for i in 2:
		game._init_level_states()
		game.story_flags.clear()
		game.journal_entries.clear()
		game.level_states.ch5_orchard.heart_choice = "caelen" if i==0 else "ilse"
		game._load_chapter("ch16_expedition",true,false)
		await physics_frame
		check(not _camp().has("cook") and _prompt(NEAR).is_empty(),"camp empty at arrival")
		game._state().merge({"notes":3,"rescued":true,"palm_route":"long"},true)
		_prompt(E.CHOICES[i])
		game._use()
		check(not _camp().has("cook"),"first press changes nothing")
		Smoke.hear_out(game)
		game._use()
		check(_camp().has("cook") and _camp().cook.visible,"survivors after either signal")
		var ending := _page()
		check(ending.contains("wagons came" if i==0 else "bad leg") and not ending.contains("splint"),"original ending")
		game._load_game(true)
		await physics_frame
		check(_prompt(E.Palm.CAMP_EDA).contains("EDA"),"Eda remains reachable")
		check(_prompt(E.Palm.CAMP_TABLE + Vector3(-.5,0,1.22)).contains("RUBBING"),"crate remains reachable")
		check(_prompt(E.LOG).contains("FIELD BOOK"),"captain's book")
		check(not _prompt(Vector3(6.5,.05,28.6)).contains("SPLINT"),"no prompt through canvas")
		game.player.position = Vector3(4,.05,25)
		await _walk(NEAR)
		check(_prompt(NEAR).contains("SPLINT"),"reachable from path")
		_hold(10)
		check(not _camp().knot.visible and _camp().strip.scale.y<1.,"taking up slack")
		game._save_game()
		game._load_game(false)
		await physics_frame
		check(_camp().strip.scale.y==1. and not _camp().knot.visible and _page()==ending,"unfinished knot on reload")
		_prompt(NEAR)
		_hold(8)
		game._update_puzzles(.05)
		check(_camp().strip.scale.y==1.,"release lets go")
		game.narrative.clear_chapter()
		_hold(22)
		var heard := str(game.narrative._active)+str(game.narrative.queue)
		check(heard.count("THE COOK")==1 and not heard.contains("CAELEN"),"only the cook speaks")
		check(_camp().knot.visible and game._state().cook_splinted,"knot tied")
		game._save_game()
		game._load_game(false)
		await physics_frame
		check(_camp().knot.visible and _prompt(NEAR).is_empty(),"finished once on load")
		check(_page().begins_with(ending) and _page().count("splint")==1,"ending still true")
		var old := Save.serialize_game(game)
		old.level_states.ch16_expedition.erase("cook_splinted")
		old.level_states.ch16_expedition.erase("signal_choice")
		old.journal_entries = []
		game._restore_game(old,"")
		await physics_frame
		check(_prompt(NEAR).contains("SPLINT") and not _camp().knot.visible,"old completion without signal")
		_hold(22)
		check(_camp().knot.visible and game._state().signal_choice=="","does not invent a route")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	print("BASIN COOK: ",failures," failures")
	quit(1 if failures else 0)
