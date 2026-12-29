extends "res://tests/gamepad_run.gd"
const Eye = preload("res://scripts/chapters/watch_eye.gd")


func _route():
	await _wall()
	await _cathedral()
	await _house()
	await _iron()
	await _flesh()
	await _watch()
	await _basin()
	await _briars()
	await _isle()


func _wall():
	const Wall = preload("res://scripts/chapters/chapter_10_breach.gd")
	await _chapter("ch10_breach")
	_use(Wall.GATE_LEVER)
	_advance(1)
	_check(st.gate_flooded and st.crush_kills > 0)
	_use(Wall.FOUNDRY_LEVER)
	_check(st.foundry_done)
	# Stage the enemy in the ring, then drop the stone with X.
	g.boss.position = Vector3(0,0,-36)
	_use(Wall.CAPSTONE_LEVER)
	_advance(1)
	_check(st.capstone_dropped and st.rampart_done)
	_leave(Vector3(0,0,-49))


func _cathedral():
	const W = preload("res://scripts/chapters/cathedral_works.gd")
	const Q = preload("res://scripts/chapters/cathedral_quarter.gd")
	const N = preload("res://scripts/chapters/cathedral_nave.gd")
	await _chapter("ch11_cathedral")
	_tap(X)
	_check(st.descent == 1)
	_use(W.VALVE_POS + Vector3.LEFT * 1.5)
	_advance(3)
	_use(W.SEAL_POS + Vector3.RIGHT * 1.35)
	_check(st.works_done)
	for pos in [Q.RHYME_USE, Q.GILLS[0] + Vector3.BACK * .6, Q.GILLS[2] + Vector3.BACK * .6,
			Q.BELL_USE, Q.FENN_USE, Q.FENN_USE, N.MOON_USE, N.CROWN_USE, N.SKULL_USE,
			N.DRUM_USE, N.NAME_USE]:
		_advance(.6)
		_listen()
		_use(pos)
	_check(st.quarter_done and st.cathedral_offer == "name")
	_advance(9)
	_listen()
	_use(N.KEEP_USE)
	_check(st.cathedral_choice == "name_keep")
	_leave(Vector3(8,0,-11.6))


func _shift(pos: Vector3):
	g.player.position = pos
	_advance(.5)
	var before: bool = st.yesterday
	_tap(RB)
	_check(st.yesterday != before, str(pos, g.labels.message.text))
	await physics_frame


func _house():
	const W = preload("res://scripts/chapters/house_workshop.gd")
	const G = preload("res://scripts/chapters/house_garden.gd")
	const N = preload("res://scripts/chapters/house_testimony.gd")
	await _chapter("ch12_house")
	await _shift(Vector3(0,0,26))
	_at(Vector3(-22,0,5))
	for i in [2,0]:
		_use(Vector3(W.REG_POS.x + W.PIN_OFFSETS[i].x,0,1.98), "", 2)
	_at(Vector3(-46,0,0))
	_check(st.workshop_wound and st.workshop_done)
	_use(G.SEED_POS)
	_use(G.PLANTER_POS)
	_check(st.garden_planted)
	await _shift(G.PLANTER_POS)
	await _shift(G.SE_LANDING_POS)
	_use(G.KEY_POS)
	_check(st.garden_done)
	_use(N.DOOR_USE)
	_use(N.CLOCK_USE)
	await _shift(N.BOX_USE)
	_use(N.BOX_USE)
	_check(st.house_door and st.house_clock and st.house_roll)
	await _shift(N.BOX_USE)
	_listen()
	_use(N.KEEP_USE, "", 2)
	_check(st.house_choice == "keep")
	_leave(Vector3(7,0,41))


func _iron():
	const C = preload("res://scripts/chapters/chapter_13_iron.gd").Chapel
	await _chapter("ch13_iron")
	_at(Vector3(-4.8,0,25))
	_at(Vector3(-4.35,0,-6))
	_at(Vector3(-1.5,0,-10.5))
	_use(Vector3(0,0,-10.5), "", 2)
	_check(st.iron_radio and st.freight_done)
	g.player.position = C.ENTRY
	_advance(.1)
	for point in [C.CONDUCTOR_USE, C.WITNESSES.widow.use, C.WITNESSES.cantor.use, C.REG_USE]:
		_use(point)
	_check(st.engine_regulator)
	_listen()
	_hold(Vector3(.94,.05,-59.47), 2)
	_check(st.heart_felt)
	_listen()
	_use(C.RIDE_USE, "", 2)
	_advance(9)
	_check(st.engine_choice == "ride" and st.engine_stopped)
	_leave(Vector3(4,0,-60.5))


func _flesh():
	const C = preload("res://scripts/chapters/flesh_core.gd")
	await _chapter("ch14_flesh")
	_advance(.1)
	_at(Vector3(-22,0,-13.5))
	_advance(2)
	_at(Vector3(-46,6.2,0))
	_at(Vector3(45.1,3,11.45))
	_advance(2)
	_check(st.lung_done and st.loom_done)
	g.player.position = Vector3(0,0,-18)
	_advance(.1)
	_use(C.TENDER_USE)
	_use(C.VALVE_USE)
	_use(C.ASSESSOR_USE)
	_check(st.core_tender and st.core_valve and st.core_assessor)
	_listen()
	_use(C.VALVE_USE, "", 2)
	_check(st.core_choice == "key")
	_leave(Vector3(0,0,-50.5))


func _watch():
	const Court = preload("res://scripts/chapters/watch_verdict.gd")
	await _chapter("ch15_watch")
	_at(Vector3(-6.6,0,26.6))
	_at(Vector3(2.4,0,19.3))
	_check(st.toll_method == "writ")
	g.player.position = Vector3(0,.06,12)
	_advance(.1)
	g.player.position = Eye.SITES.square.stand
	_button(X, true)
	_advance(.25)
	_check(Eye.active(g))
	_check("LEFT STICK" in Eye.runtime(g).footer_lbl.text)
	_axis(JOY_AXIS_LEFT_X, .7)
	g._apply_pad_look(.2)
	_axis(JOY_AXIS_LEFT_X, 0)
	_check(Eye.runtime(g).target_yaw < 0)
	_button(X, false)
	_check(not Eye.active(g))
	for x in [-16,-24,-32,-40,-46.55,-52,-52]:
		_at(Vector3(x,0,-.68))
	_check(st.ward_done)
	_at(Vector3(17.5,0,-14))
	_at(Vector3(49.9,0,0))
	_check(st.arsenal_done)
	g.player.position = Vector3(0,0,-32)
	_advance(.1)
	_use(Court.DOCK_USE)
	_use(Court.RUSK_USE)
	_listen()
	_use(Court.WITNESS_USE, "", 2)
	_check(st.verdict_choice == "witness")
	_leave(Vector3(8,0,-13))


func _basin():
	const E = preload("res://scripts/chapters/chapter_16_expedition.gd")
	await _chapter("ch16_expedition")
	_at(Vector3(0,0,27))
	for i in [1,0,2]:
		_at(E.HORNS[i] + Vector3.BACK * 1.4)
	_check(st.notes == 3)
	_advance(1.6)
	_at(E.GUIDE + Vector3.BACK * 1.5)
	_check(st.rescued)
	g.player.position = E.Palm.INSTRUMENT + Vector3(-1,.05,.9)
	_button(X, true)
	_advance(1.6)
	g._update_prompt()
	_check("RELEASE X" in g.labels.prompt.text)
	_button(X, false)
	_advance(.2)
	_check(st.palm_line > .3 and st.palm_line < .5)
	_button(X, true)
	_advance(3)
	_button(X, false)
	_check(st.palm_route == "palm")
	_listen()
	_use(E.CHOICES[0] + Vector3.BACK * 1.5)
	_listen()
	_tap(X)
	_check(st.signal_choice == "road")
	_leave(Vector3(0,0,-59))


func _briars():
	const B = preload("res://scripts/chapters/chapter_17_briars.gd")
	await _chapter("ch17_briars")
	_at(Vector3(11,0,36.5))
	_at(Vector3(-10,0,22))
	_at(Vector3(3.3,0,15))
	_at(B.PARTS.keep.IRON_THORN + Vector3.BACK * 1.5)
	_use(B.PARTS.barrow.THORN_USE)
	_check(st.keep_done and st.barrow_done)
	g.player.position = Vector3(0,.08,-21)
	_advance(.8)
	_check(is_instance_valid(g.boss))
	_clear_wave()
	await physics_frame
	g.player.position = B.PARTS.oath.PLANT
	_advance(.1)
	_listen()
	_tap(X)
	_check(not st.briars_done)
	_tap(X)
	_check(st.briars_choice == "plant")
	_leave(Vector3(0,0,-62))


func _isle():
	const Village = preload("res://scripts/chapters/isle_village.gd")
	const Forge = preload("res://scripts/chapters/isle_forge.gd")
	const Story = preload("res://scripts/chapters/isle_story.gd")
	await _chapter("ch18_isle")
	_at(Vector3(11,0,43))
	_at(Vector3(-11,0,-19))
	for point in [Village.CAGE + Vector3(.9,.08,0), Vector3(Village.BLADE.x,.08,Village.BLADE.z-1),
			Forge.LOUVER_S_USE, Forge.LOUVER_N_USE]:
		g.player.position = point
		_advance(.05)
		_tap(X)
	_advance(8)
	_use(Forge.BLADE_USE)
	_check(st.village_done and st.forge_done)
	g.player.position = Vector3(0,0,-48)
	_advance(.2)
	_at(g.player.position, "OFFER THE TWO HALVES")
	_check(st.witness_yielded)
	_use(Story.SHARE, "SHARE THE BLADE", 2)
	_check(st.isle_choice == "share")
	const Answer = preload("res://scripts/chapters/isle_answer.gd")
	const Brake = preload("res://scripts/chapters/isle_brake.gd")
	_listen()
	var glass := Answer.GLASS + Vector3(-.9,0,1.1)
	_at(glass, "READ THE GLASS")
	_hold(glass, 1.5)
	_check(st.answer_choice == "file")
	_at(Brake.NOD, "GIVE THEM THE NOD")
	_advance(13)
	_at(Vector3(-7.5,0,63.6), "GIVE HER YOUR ARM")
	_advance(6)
	g.player.position = Brake.NOD
	_advance(.2)
	_check(st.brake_done)
	_listen()
	_at(Vector3(0,0,58), "TAKE THE FERRY HOME")
	_check(paused)
	for layer in g.get_children():
		if layer.has_method("finished"):
			for i in layer.pages.size() + 1:
				layer.advance(.6)
				_tap(JOY_BUTTON_A)
			layer.advance(2)
	_check(not paused and st.passage_book and g.story_director.is_transitioning())
