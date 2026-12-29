extends "res://tests/gamepad_run.gd"


func _route():
	# Inventory brought across the first chapter boundary into Act II.
	g.has_arbalest = true
	g.has_voltaic = true
	_tap(LEFT)
	await _quay()
	await _orchard()
	await _register()
	await _relay()
	await _reach()
	await _glass()


## Two boards in the bonded stores are rewritten while the game runs.
func _boards():
	const Stores = preload("res://scripts/chapters/hollow_stores.gd")
	var room: Dictionary = Stores._room(g)
	var pan: Label3D = room.pan_label
	Pad.last_device = "pad"
	g._refresh_key_text()
	var cut: float = pan.get_meta("controls_size")
	_check("[LB]" in pan.text or "[ LB ]" in pan.text, pan.text)
	Stores._apply_stage(g, room, 1, "weight", "calm", false)
	await process_frame
	_check(is_equal_approx(pan.pixel_size, cut), "a rewritten board keeps the smaller letters")
	_check("X" in room.winch_label.text and not "[ E ]" in room.winch_label.text, room.winch_label.text)
	Stores._apply_stage(g, room, 0, "", "calm", false)
	await process_frame
	_check("LB" in pan.text, pan.text)


func _quay():
	const Yard = preload("res://scripts/chapters/hollow_shipyard.gd")
	const Lock = preload("res://scripts/chapters/hollow_lockyard.gd")
	await _chapter("ch4_hollow")
	await _boards()
	_at(Vector3.ZERO, "CARRY NAME")
	_check(st.carrying)
	_tap(X)
	_check(not st.carrying)
	_at(Vector3(-49, 0, 0), "SPEAK")
	for point in [Vector3(-44,0,8.3), Vector3(-48.2,0,-3.4), Vector3(-32.6,0,-4),
			Vector3(-46.6,0,-3.4), Vector3(-44,0,-8.3), Vector3(-45,0,-3.4)]:
		_at(point)
	_check(st.customs_done)
	_tap(LEFT)
	_check(g.mode == 1)
	for shackle in g.level_root.get_meta(Yard.META_KEY).shackles:
		g.player.position = shackle.global_position + Vector3.BACK * 2.5
		_aim(shackle.global_position)
		_fire()
	_advance(2)
	_check(st.shipyard_launched)
	_at(Yard.SLIP_BELL_POS, "RING THE SLIP-BELL")
	_advance(.1)
	_check(st.quay_open)
	_at(Lock.BENCH, "MASTER’S FILE")
	_at(Lock.DRUM, "DRUM")
	for i in 3:
		_at(Lock.TUMBLERS[i] + Vector3.BACK * 1.6, Lock.TUMBLER_NAMES[i])
		_check(st.lk_tumblers == i+1)
		_clear_wave()
	_at(Lock.KEY_BED, "GREAT LOCK")
	_listen()
	_at(Lock.BARGE_LINE, "DOUSE")
	_tap(X)
	_check(st.lockyard_done)
	_at(Vector3(-11.5,0,-62.4), "KNOCK")
	_check("orchard_knock" in g.story_flags)
	_leave(Vector3(-11.5,.08,-62))


func _orchard():
	const Hospital = preload("res://scripts/chapters/orchard_hospital.gd")
	const Heart = preload("res://scripts/chapters/orchard_heart.gd")
	await _chapter("ch5_orchard")
	for x in [-3, 3, -3]:
		_at(Vector3(x,3,4.1))
	_check("ilse_knock" in g.story_flags)
	_tap(RIGHT)
	var room: Dictionary = g.level_root.get_meta("orchard")
	_advance(16)
	for coil in room.coils:
		g.player.position = Vector3(22,.08,0)
		_aim(coil.node.global_position)
		_fire()
		if st.mill_caught and not st.get("mill_halted", false):
			_advance(6)
	_advance(2)
	_at(Vector3(56.6,0,0), "FREE THE HEART-TREE")
	_check(st.mill_done)
	_tap(LEFT)
	for bar in g.breakables:
		if is_instance_valid(bar) and bar.get_meta("id", "") == Hospital.BAR:
			g.player.position = Hospital.WINDOW
			_aim(bar.global_position)
			_fire()
			break
	_check(st.hosp_open)
	_at(Hospital.WAX, "SEAL EVERY GRAFT")
	_tap(X)
	_advance(2.5)
	_check(st.open_roots)
	g.player.position = Heart.HUSH_STONE
	_advance(.1)
	var tree: Dictionary = g.level_root.get_meta(Heart.META)
	for i in 3:
		_advance(22.1 - st.season)
		_check(tree.marked >= 0)
		_at(Heart.knot_pos(tree.marked) + Vector3.BACK * 1.2, "HUSH")
		_check(st.heart_knots == i+1)
		_clear_wave(Heart.ECHO_ID)
	g.player.position = Heart.HUSH_STONE
	_advance(22)
	_check(st.heart_echo == "heard")
	_at(Heart.HEART, "EAR TO THE HEART")
	_listen()
	_at(Heart.CAELEN_ROOT, "ROOT YOUR VOICE")
	_check(st.heart_done)
	_listen()
	_leave(Heart.ROOT_STAIR + Vector3.UP * .08)


func _register():
	const Register = preload("res://scripts/chapters/chapter_6_register.gd")
	const Press = Register.PARTS.press
	await _chapter("ch6_register")
	_at(Register.Garden.TOP, "PULL THE PAGE")
	_advance(5)
	_check(st.page == 1)
	_at(Register.WEAPON, "TEAR FREE")
	g.player.position = Register.CHUTES[0]
	_advance(.2)
	_check(st.charges == 3)
	_at(Register.PARTS.indexes.GOVERNOR_POS + Vector3.LEFT * 1.5, "REVERSE")
	_advance(2)
	_check(st.index_done)
	g.player.position = Vector3(10,.05,-45)
	_advance(.15)
	_check(st.press_awake)
	for point in Press.CHAIN_GUIDES:
		g.player.position = point + Vector3.BACK * 4
		_aim(point + Vector3.BACK)
		_tap(RB)
		_check(not st.word_pending.is_empty())
		_advance(1.6)
	_advance(3)
	_check(st.get("press_fallen", false), str(st.broken))
	_at(Press.DOCK_POS + Vector3.BACK * 1.2, "DOCK")
	_advance(2)
	_check(st.press_done)
	_at(Register.LIFT, "GARDEN LIFT")
	_check("register_home" in g.story_flags)
	var pen := Vector3(-2.2,12.05,47)
	_use(pen, "HEAR WHAT")
	_hold(pen, 1.4)
	_check(st.column_choice == "sign")
	_leave(Register.MAIL)


func _relay():
	const Shift = preload("res://scripts/chapters/relay_shift.gd")
	const Exchange = preload("res://scripts/chapters/relay_exchange.gd")
	const Line = preload("res://scripts/chapters/relay_line.gd")
	await _chapter("ch7_relay")
	_at(Vector3(0,0,74), "RIDE TO JUNCTION")
	_advance(7)
	_check(st.on_shift)
	_at(Vector3(-3,0,50), "DRAWING")
	_at(Shift.CLOCK_USE, "PUNCH")
	_at(Shift.CART, "LONG BAR")
	for id in Shift.CARRIERS:
		if id != "magistrate":
			_at(Shift.HOPPER - Vector3.RIGHT, "TAKE")
		if id == "well":
			_at(Shift.WELL_RIM, "DROP")
		else:
			_at(Shift.BOARD[id].pos + Vector3.RIGHT, "SEND")
	_at(Shift.QUILL_DESK + Vector3.BACK * 1.4, "NOTICE")
	_use(Shift.WHEEL_USE, "WHEEL", 3)
	_advance(5)
	_check(st.cascade)
	_at(Shift.DUMP_USE, "DUMP")
	_at(Shift.WELL_RIM, "PRY")
	_at(Shift.CRANK_USE, "HOIST")
	g.player.position = Shift.NORTH_DOOR
	_advance(2)
	_check(st.shift_done and st.nell_saved)
	g.player.position = Exchange.CONDENSER_POS + Vector3(0,-1.38,3)
	_aim(Exchange.CONDENSER_POS)
	_fire(true)
	_check(st.exchange_frozen)
	_at(Exchange.DIVERTER_POS + Vector3.BACK * 1.3, "REDIRECT")
	_advance(2)
	_check(st.exchange_done)
	g.player.position = Vector3(35,.08,-22)
	_advance(12)
	_check(st.line_revealed)
	for i in 3:
		if i == 2:
			_at(Line.SIGNAL_DESK + Vector3.BACK, "FITTER")
			_at(Line.CROSS_FEED + Vector3.FORWARD, "CROSS-FEED")
		_at(Line.SELECTOR + Vector3.BACK, "ROUTE THE LUNG")
		_at(Line.LUNG_LEVER + Vector3.BACK, "LIFT")
		_advance(5)
	_listen()
	_at(Line.GATE_PANEL + Vector3.FORWARD, "SEAL THE RELAY")
	_tap(X)
	_advance(4)
	_check(st.line_done and st.line_lifted.size() == 3)
	_at(Vector3(53.3,0,39), "SEND")
	_at(Vector3(43,0,52), "RIDE TO JUNCTION")
	_advance(10)
	_check(st.relay_home)
	_at(Vector3(0,0,59), "RIDE TO REGISTER")
	_advance(7)
	_check(st.mail == 0)
	_leave(Vector3(3.15,.08,80))


func _reach():
	const Reach = preload("res://scripts/chapters/chapter_8_reach.gd")
	const Station = Reach.PARTS.station
	const Pump = Reach.PARTS.pump
	await _chapter("ch8_reach")
	_at(Vector3(-1.5,0,40), "NOTE")
	g.player.position = Vector3(-32,.08,9)
	_aim(g.camera.global_position + Vector3.FORWARD)
	_tap(RB)
	_advance(.45)
	_check(st.quiet[0] > 9)
	_at(Reach.Field.COIL + Vector3.RIGHT * 1.5, "COIL")
	_advance(.3)
	g.player.position = Pump.ANOMALY_POS + Vector3(0,.05,7)
	_tap(RB)
	_advance(1.2)
	_check(Pump.runtime(g).anomaly_state == "cooldown")
	_at(Pump.BRAKE_USE_POS, "PRY")
	_advance(1)
	_at(Pump.REED_POS + Vector3.RIGHT * 1.4, "TAKE TUNING")
	_check(st.coil_done and st.reed_done)
	_at(Station.COIL_USE, "INDUCTION")
	_at(Station.REED_USE, "BRASS")
	_at(Station.RECEIVER_USE, "LISTEN")
	for i in 40:
		if Station.call_ready(st):
			break
		_advance(1)
		_listen()
	_at(Station.PRIVATE_USE, "SEALED BAND")
	_tap(X)
	_check(st.station_choice == "private")
	_advance(2)
	_listen()
	_at(Reach.FIRE + Vector3.RIGHT * 1.5, "SIGN")
	_check(st.reach_home)
	_leave(Reach.LIFT + Vector3.LEFT * 1.6)


func _splice(target: Vector3, offset: Vector3):
	g.player.position = Vector3(target.x, .08, target.z) + offset
	_aim(target)
	_tap(RB)
	_advance(4.3)


func _glass():
	const Glass = preload("res://scripts/chapters/chapter_9_glass.gd")
	const Rail = Glass.PARTS.rail
	const Crown = Glass.PARTS.crown
	const Clinic = Glass.PARTS.clinic
	await _chapter("ch9_glass")
	_splice(Rail.SPLICE_SHUNT_W, Vector3.LEFT * 3)
	_splice(Rail.SPLICE_SHUNT_E, Vector3.RIGHT * 2.3)
	_at(Rail.SEAL_POS + Vector3.BACK * 1.8, "CLAIM")
	_check(st.rail_done)
	for pause in [.72, .22, .72, 2.]:
		_at(Vector3(-53,0,4.3), "KNOCK")
		_advance(pause)
	_check(st.clinic_mirror_open)
	_at(Vector3(-54.77,0,-4), "DRAWER")
	_at(Vector3(-55,0,-15.2), "PAINTED PANEL")
	_advance(.75)
	_use(Clinic.LATHE_USE, "COPY", 2)
	_check(st.clinic_done)
	for key in ["west", "east"]:
		_at(Crown.JUNCTIONS[key].use, "SPLICE")
	_splice(Crown.JUNCTIONS.north.at, Vector3.FORWARD * 3)
	_check(st.crown_splices.size() == 3)
	_at(Crown.BREAKER_USE, "THROW")
	_at(Crown.RELIQ_USE, "SET THE IDENTITY")
	_advance(1)
	_listen()
	_at(Crown.REMEMBER_USE, "[ X ]")
	_check(st.crown_choice == "remember")
	_leave(Glass.BREACH_EXIT + Vector3.BACK)
