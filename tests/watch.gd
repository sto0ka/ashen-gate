extends "res://tests/flesh.gd"
const Court = preload("res://scripts/chapters/watch_verdict.gd")
const City = preload("res://scripts/chapters/chapter_15_watch.gd")


func _street(x: float,z: float):
	await _walk(Vector3(x,0,z))
	game._update_puzzles(.05)


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	for choice in ["blind","key"]:
		game.level_states["ch14_flesh"] = ChaptersCity.default_state("ch14_flesh")
		game._load_chapter("ch14_flesh",true,false)
		check(not game.story_director.request_transition("to_watch"),"unfinished valve locks lift")
		game._state().merge({"lung_done":true,"loom_done":true,"core_done":true,"core_choice":choice},true)
		game.player.position = Vector3(0,.08,-48)
		var before := Save.serialize_game(game)
		before.level_states.erase("ch15_watch")
		game._restore_game(before,"")
		await physics_frame
		check(Nav.current(game).target==City.Lift.LOWER,"old saves find city")
		await _walk(Vector3(0,0,-50.8))
		if choice=="key":
			game._use()
		else:
			await _walk_through(Vector3.FORWARD)
		if not await _travel("ch15_watch"):
			quit(1)
			return
		game._update_puzzles(.1)
		check(Save.read_save(true).chapter_id=="ch15_watch","city checkpoint")
		check(game.player.position.distance_to(Vector3(0,0,32))<.3,"clear landing")
		var st: Dictionary = game._state()
		check(not st.crossed,"arrival outside cordon")
		check(st.verdict_arrived and st.verdict_core==choice,"Fleshworks consequence at arrival")
		if choice=="blind":
			await _street(0,29)
			await _street(-6.6,29)
			await _street(-6.6,26.6)
			game._use()
			check(st.watch_writ,"badge at tavern")
			await _street(-6.6,29.3)
			await _street(-10,29.3)
			await _street(-10,16)
			check(game.player.position.y< -3,"descended into drain")
			game._use()
			check(st.watch_gem,"porter's jewel")
			await _street(-10,1.9)
			check(st.toll_method=="drain" and game.player.position.y>-.25,"under checkpoint")
			await _street(-6,1.9)
			await _street(0,1.9)
			await _street(0,22)
		else:
			await _street(9,32)
			await _street(9,21.6)
			check(game.player.position.y>3.9,"roof landing")
			await _street(9,16.5)
			game._use()
			check(st.watch_code=="","wrong digit resets lock")
			for z in [17.8,16.5]:
				await _street(9,z)
				game._use()
			var saved := Save.serialize_game(game)
			game._restore_game(saved,"")
			await physics_frame
			st = game._state()
			check(st.watch_code=="04","partial code saved")
			for z in [13.9,15.2]:
				await _street(9,z)
				game._use()
			check(st.watch_specs,"optician's case")
			await _street(9,9.5)
			await _street(9,1.9)
			check(st.toll_method=="roof" and game.player.position.y<.3,"roof to pavement")
			await _street(0,1.9)
		check(game.map_overlay._secret_count(st)==1,"one discovery per run")
		var lead: Node3D = game.level_root.get_meta("watch_square").witnesses[0].body
		check(not lead.visible,"families stay hidden before rescue")
		check(game.level_root.get_meta("watch_square").north.collision_layer!=0,"tribunal locked")
		await _street(0,35.3)
		if choice=="blind":
			game._use()
		else:
			await _walk_through(Vector3.BACK)
		if not await _travel("ch14_flesh"):
			quit(1)
			return
		check(game._state().core_choice==choice,"retained valve choice")
		check(game.player.position.distance_to(Vector3(0,0,-47.5))<.3,"back by the first engine")
	for method in ["writ","flask"]:
		game.level_states["ch15_watch"] = ChaptersCity.default_state("ch15_watch")
		game._load_chapter("ch15_watch",true,false)
		await physics_frame
		var st: Dictionary = game._state()
		st.watch_writ = method=="writ"
		game.flasks = 2
		await _street(0,19.3)
		await _street(2.4,19.3)
		if method=="flask":
			game._use()
			check(game.flasks==2 and st.toll_method=="","offer is voluntary")
		game._use()
		check(st.toll_method==method,"guard accepts "+method)
		await _street(0,19)
		await _street(0,12)
		check(st.crossed and game.flasks==(1 if method=="flask" else 2),"guard crossing")
		await _street(0,-7.4)
		await _street(-3.15,-7.4)
		game._use()
		check(st.get("windows_armed",false),"cut gas at junction")
		st.watch_phase = .749
		for i in 20:
			game._update_puzzles(.1)
		check(game.level_root.get_meta("watch_square").dark,"lights go out at the sweep")
		var midway := Save.serialize_game(game)
		game._restore_game(midway,"")
		await physics_frame
		st = game._state()
		for i in 42:
			game._update_puzzles(.1)
		check(st.get("windows_safe",false) and not game.level_root.get_meta("watch_square").dark,"ferry after reload")
		await _street(0,-.68)
		for x in [-16,-24,-32,-40,-46.55]:
			await _street(x,-.68)
			game._use()
		await _street(-52,-.68)
		game._use()
		game._use()
		check(st.ward_done,"watch-globe, four lamps, witness list and escort")
		game._update_puzzles(.1)
		var lead: Node3D = game.level_root.get_meta("watch_square").witnesses[0].body
		check(lead.visible and lead.position.x> -52.55,"families leave the cellar")
		check(game.level_root.get_meta("watch_square").north.collision_layer!=0,"both items required")
		await _street(0,-.68)
		await _street(16.4,0)
		if method=="flask":
			await _street(16.4,14)
			await _street(22,14)
			await _street(46,14)
			check(st.arsenal_sneak,"crossed the gantry")
			await _street(46,0)
			for i in 48:
				await physics_frame
				game.player.velocity = Vector3.DOWN*maxf(0.,-game.player.velocity.y+.3)
				var speed: float = -game.player.velocity.y
				game.player.move_and_slide()
				if game.player.is_on_floor():
					game._play_landing(speed)
					check(speed<13. and game.player.position.y<.2,"safe skylight landing")
					break
		else:
			await _street(16.4,-14)
			await _street(17.5,-14)
			game._use()
			check(st.arsenal_boiler,"boiler vented")
			await _street(16.4,-14)
			await _street(16.4,0)
			await _street(21,1.5)
			await _street(30,1.5)
		await _street(49.9,0)
		game._use()
		check(st.arsenal_done and st.arsenal_method==("sneak" if method=="flask" else "disable"),"seal taken")
		await _street(30,1.5)
		await _street(21,1.5)
		await _street(0,0)
		game._update_puzzles(.1)
		check(game.level_root.get_meta("watch_square").north.collision_layer==0,"tribunal open")
		await _street(0,-8)
		await _street(0,-18)
		await _street(0,-32)
		await _walk(Court.DOCK_USE)
		st.watch_phase = .8
		game._use()
		check(not st.verdict_dock,"dock holds its tongue during sweep")
		st.watch_phase = .01
		game._use()
		check(st.verdict_dock,"hear the accused")
		await _street(0,-32)
		await _walk(Court.RUSK_USE)
		game._use()
		check(st.verdict_rusk,"hear Rusk")
		var outcome := "witness" if method=="writ" else "seal"
		if outcome=="seal":
			await _street(0,-32)
			await _walk(Court.PRESS_USE)
		else:
			await _walk(Court.WITNESS_USE)
		preload("res://tests/smoke.gd").hear_out(game)
		game._use()
		check(not st.verdict_done,"press twice")
		game._use()
		check(st.verdict_done and st.verdict_choice==outcome,"verdict "+outcome)
		game._load_game(true)
		await physics_frame
		check(game._state().verdict_choice==outcome,"checkpoint contains decision")
		game._state().watch_phase = .82
		game._update_puzzles(.1)
		check(game.level_root.get_meta("watch_square").sweep.visible==(outcome=="witness"),"curfew reflects verdict after reload")
		check(Nav.current(game).target==City.Road.CITY,"north road after judgement")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("WATCH PASS: both valves, lift, drain, roofs, guard, tributes, saves and gates")
	quit(failures)


const ChaptersCity = preload("res://scripts/chapters/chapter_registry.gd")
