extends "res://tests/flesh.gd"
const Bead = preload("res://scripts/chapters/flesh_bead.gd")
const STAND := Vector3(-8.6,.08,24.5)


func _look(x: float, ticks := 22):
	game.camera.look_at(Bead.WIRE+Vector3.FORWARD*x)
	game.camera.force_update_transform()
	for i in ticks:
		game._update_puzzles(.1)


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	for choice in ["caelen","ilse"]:
		game.level_states.ch5_orchard = {"heart_choice":choice,"heart_done":true}
		game.level_states.erase("ch14_flesh")
		game._load_chapter("ch14_flesh",true,false)
		await physics_frame
		var old := Save.serialize_game(game)
		for key in Bead.default_state():
			old.level_states.ch14_flesh.erase(key)
		old.pos = [0,.08,24.5]
		game._restore_game(old,"")
		await physics_frame
		var st: Dictionary = game._state()
		var rt: Dictionary = game.level_root.get_meta("flesh_bead")
		var before: int = game.map_overlay._secret_count(st)
		check(Bead.interact(game,true)=="","clear of the arrival path")
		await _walk(STAND)
		_look(-Bead.SPAN)
		check("COVER" in F.interact(game) and not rt.cloth.visible and st.eye_pass==0,"looking alone does nothing on old saves")
		game._use()
		_look(Bead.SPAN)
		check(st.eye_pass==1 and rt.cloth.position.x>0 and rt.eyes[0].rotation.y>0,"near eye follows freely")
		_look(-Bead.SPAN,32)
		check(st.eye_pass==2 and rt.eyes[0].rotation.y<0,"left eye out")
		game._save_game()
		st.eye_pass = 0
		st.eye_bead = .3
		game._load_game()
		await physics_frame
		st = game._state()
		rt = game.level_root.get_meta("flesh_bead")
		check(st.eye_pass==2 and is_equal_approx(rt.bead.position.x,-Bead.SPAN),"saved at outer stop")
		game.player.position = STAND
		_look(0)
		check(st.eye_pass==3 and "SLIDE" in F.interact(game),"back to centre")
		game._save_game()
		st.eye_pass = 0
		st.eye_bead = .3
		game._load_game()
		await physics_frame
		st = game._state()
		rt = game.level_root.get_meta("flesh_bead")
		check(st.eye_pass==3 and rt.cloth.visible and not st.eyes_paired,"halfway quicksave")
		game.player.position = STAND
		game._use()
		game.player.position.x = -3
		_look(Bead.SPAN)
		check(st.eye_pass==4 and rt.cloth.position.x<0,"stepping away pauses the exercise")
		game.player.position = STAND
		_look(Bead.SPAN)
		check(st.eye_pass==5 and rt.eyes[1].rotation.y>0,"right eye out")
		_look(0)
		check(st.eye_pass==6 and "LIFT" in F.interact(game),"right eye back")
		game._use()
		check(st.eyes_paired and not rt.cloth.visible and F.interact(game)=="","uncovered once")
		check(not st.hand_set and not st.lung_done and not st.loom_done and not st.core_done,"no progress on the main way")
		check(game.map_overlay._secret_count(st)==before+1,"one discovery")
		game._save_game()
		st.eye_pass = 0
		st.eye_bead = .3
		game._load_game()
		await physics_frame
		game._load_chapter("ch13_iron",true,false)
		game._load_chapter("ch14_flesh",true,false)
		await physics_frame
		rt = game.level_root.get_meta("flesh_bead")
		check(game._state().eyes_paired and not rt.cloth.visible,"return with both eyes uncovered")
		_look(-Bead.SPAN,13)
		check(rt.eyes[0].rotation.y>0 and rt.eyes[1].rotation.y>0,"both track the bead, independent of the player")
		_look(Bead.SPAN,28)
		check(rt.eyes[0].rotation.y<0 and rt.eyes[1].rotation.y<0,"both return together")
	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if not failures:
		print("FLESH BEAD PASS")
	quit(failures)
