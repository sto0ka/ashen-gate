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


func _quay():
	const Yard = preload("res://scripts/chapters/hollow_shipyard.gd")
	const Lock = preload("res://scripts/chapters/hollow_lockyard.gd")
	await _chapter("ch4_hollow")
	_at(Vector3.ZERO, "CARRY NAME")
	assert(st.carrying)
	_tap(X)
	assert(not st.carrying)
	_at(Vector3(-49, 0, 0), "SPEAK")
	for point in [Vector3(-44,0,8.3), Vector3(-48.2,0,-3.4), Vector3(-32.6,0,-4),
			Vector3(-46.6,0,-3.4), Vector3(-44,0,-8.3), Vector3(-45,0,-3.4)]:
		_at(point)
	assert(st.customs_done)
	_tap(LEFT)
	assert(g.mode == 1)
	for shackle in g.level_root.get_meta(Yard.META_KEY).shackles:
		g.player.position = shackle.global_position + Vector3.BACK * 2.5
		_aim(shackle.global_position)
		_fire()
	_advance(2)
	assert(st.shipyard_launched)
	_at(Yard.SLIP_BELL_POS, "RING THE SLIP-BELL")
	_advance(.1)
	assert(st.quay_open)
	_at(Lock.BENCH, "MASTER’S FILE")
	_at(Lock.DRUM, "DRUM")
	for i in 3:
		_at(Lock.TUMBLERS[i] + Vector3.BACK * 1.6, Lock.TUMBLER_NAMES[i])
		assert(st.lk_tumblers == i+1)
		_clear_wave()
	_at(Lock.KEY_BED, "GREAT LOCK")
	_listen()
	_at(Lock.BARGE_LINE, "DOUSE")
	_tap(X)
	assert(st.lockyard_done)
	_at(Vector3(-11.5,0,-62.4), "KNOCK")
	assert("orchard_knock" in g.story_flags)


func _orchard():
	const Hospital = preload("res://scripts/chapters/orchard_hospital.gd")
	const Heart = preload("res://scripts/chapters/orchard_heart.gd")
	await _chapter("ch5_orchard")
	for x in [-3, 3, -3]:
		_at(Vector3(x,3,4.1))
	assert("ilse_knock" in g.story_flags)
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
	assert(st.mill_done)
	_tap(LEFT)
	for bar in g.breakables:
		if is_instance_valid(bar) and bar.get_meta("id", "") == Hospital.BAR:
			g.player.position = Hospital.WINDOW
			_aim(bar.global_position)
			_fire()
			break
	assert(st.hosp_open)
	_at(Hospital.WAX, "SEAL EVERY GRAFT")
	_tap(X)
	_advance(2.5)
	assert(st.open_roots)
	g.player.position = Heart.HUSH_STONE
	_advance(.1)
	var tree: Dictionary = g.level_root.get_meta(Heart.META)
	for i in 3:
		_advance(22.1 - st.season)
		assert(tree.marked >= 0)
		_at(Heart.knot_pos(tree.marked) + Vector3.BACK * 1.2, "HUSH")
		assert(st.heart_knots == i+1)
		_clear_wave(Heart.ECHO_ID)
	g.player.position = Heart.HUSH_STONE
	_advance(22)
	assert(st.heart_echo == "heard")
	_at(Heart.HEART, "EAR TO THE HEART")
	_listen()
	_at(Heart.CAELEN_ROOT, "ROOT YOUR VOICE")
	assert(st.heart_done)


func _register():
	const Register = preload("res://scripts/chapters/chapter_6_register.gd")
	const Press = Register.PARTS.press
	await _chapter("ch6_register")
	_at(Register.Garden.TOP, "PULL THE PAGE")
	_advance(5)
	assert(st.page == 1)
	_at(Register.WEAPON, "TEAR FREE")
	g.player.position = Register.CHUTES[0]
	_advance(.2)
	assert(st.charges == 3)
	_at(Register.PARTS.indexes.GOVERNOR_POS + Vector3.LEFT * 1.5, "REVERSE")
	_advance(2)
	assert(st.index_done)
	g.player.position = Vector3(10,.05,-45)
	_advance(.15)
	assert(st.press_awake)
	for point in Press.CHAIN_GUIDES:
		g.player.position = point + Vector3.BACK * 4
		_aim(point + Vector3.BACK)
		_tap(RB)
		assert(not st.word_pending.is_empty())
		_advance(1.6)
	_advance(3)
	assert(st.get("press_fallen", false), str(st.broken))
	_at(Press.DOCK_POS + Vector3.BACK * 1.2, "DOCK")
	_advance(2)
	assert(st.press_done)
	_at(Register.LIFT, "GARDEN LIFT")
	assert("register_home" in g.story_flags)


func _relay():
	const Shift = preload("res://scripts/chapters/relay_shift.gd")
	const Exchange = preload("res://scripts/chapters/relay_exchange.gd")
	const Line = preload("res://scripts/chapters/relay_line.gd")
	await _chapter("ch7_relay")
	_at(Vector3(0,0,74), "RIDE TO JUNCTION")
	_advance(7)
	assert(st.on_shift)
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
	assert(st.cascade)
	_at(Shift.DUMP_USE, "DUMP")
	_at(Shift.WELL_RIM, "PRY")
	_at(Shift.CRANK_USE, "HOIST")
	g.player.position = Shift.NORTH_DOOR
	_advance(2)
	assert(st.shift_done and st.nell_saved)
	g.player.position = Exchange.CONDENSER_POS + Vector3(0,-1.38,3)
	_aim(Exchange.CONDENSER_POS)
	_fire(true)
	assert(st.exchange_frozen)
	_at(Exchange.DIVERTER_POS + Vector3.BACK * 1.3, "REDIRECT")
	_advance(2)
	assert(st.exchange_done)
	g.player.position = Vector3(35,.08,-22)
	_advance(12)
	assert(st.line_revealed)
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
	assert(st.line_done and st.line_lifted.size() == 3)
	_at(Vector3(53.3,0,39), "SEND")
	_at(Vector3(43,0,52), "RIDE TO JUNCTION")
	_advance(10)
	assert(st.relay_home)
	_at(Vector3(0,0,59), "RIDE TO REGISTER")
	_advance(7)
	assert(st.mail == 0)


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
	assert(st.quiet[0] > 9)
	_at(Reach.Field.COIL + Vector3.RIGHT * 1.5, "COIL")
	_advance(.3)
	g.player.position = Pump.ANOMALY_POS + Vector3(0,.05,7)
	_tap(RB)
	_advance(1.2)
	assert(Pump.runtime(g).anomaly_state == "cooldown")
	_at(Pump.BRAKE_USE_POS, "PRY")
	_advance(1)
	_at(Pump.REED_POS + Vector3.RIGHT * 1.4, "TAKE TUNING")
	assert(st.coil_done and st.reed_done)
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
	assert(st.station_choice == "private")
	_advance(2)
	_listen()
	_at(Reach.FIRE + Vector3.RIGHT * 1.5, "SIGN")
	assert(st.reach_home)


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
	assert(st.rail_done)
	for pause in [.72, .22, .72, 2.]:
		_at(Vector3(-53,0,4.3), "KNOCK")
		_advance(pause)
	assert(st.clinic_mirror_open)
	_at(Vector3(-54.77,0,-4), "DRAWER")
	_at(Vector3(-55,0,-15.2), "PAINTED PANEL")
	_advance(.75)
	_use(Clinic.LATHE_USE, "COPY", 2)
	assert(st.clinic_done)
	for key in ["west", "east"]:
		_at(Crown.JUNCTIONS[key].use, "SPLICE")
	_splice(Crown.JUNCTIONS.north.at, Vector3.FORWARD * 3)
	assert(st.crown_splices.size() == 3)
	_at(Crown.BREAKER_USE, "THROW")
	_at(Crown.RELIQ_USE, "SET THE IDENTITY")
	_advance(1)
	_listen()
	_at(Crown.REMEMBER_USE, "[ X ]")
	assert(st.crown_choice == "remember")
