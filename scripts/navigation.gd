extends RefCounted

## The HUD and automap share a destination and its player-facing action.
const Court = preload("res://scripts/chapters/chapter_1_court.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")

static func current(game) -> Dictionary:
	var st: Dictionary = game._state()
	if game.chapter_id == "ch4_hollow" and preload("res://scripts/chapters/bonded_passage.gd").inside(game.player.position):
		return preload("res://scripts/chapters/chapter_4_hollow.gd").guide(game, st)
	# Preserve local guidance on moving lifts and trams. Once at a junction,
	# completed districts always lead forward, even on a long backtrack.
	if game.chapter_id == "ch18_isle":
		return preload("res://scripts/chapters/chapter_18_isle.gd").guide(game,st)
	if game.chapter_id == "ch17_briars":
		return preload("res://scripts/chapters/chapter_17_briars.gd").guide(game,st)
	if game.chapter_id == "ch16_expedition":
		return preload("res://scripts/chapters/chapter_16_expedition.gd").guide(game,st)
	if game.chapter_id == "ch15_watch":
		return preload("res://scripts/chapters/chapter_15_watch.gd").guide(game,st)
	if game.chapter_id == "ch14_flesh":
		return preload("res://scripts/chapters/chapter_14_flesh.gd").guide(game,st)
	if game.chapter_id == "ch13_iron":
		return preload("res://scripts/chapters/chapter_13_iron.gd").guide(game,st)
	if game.chapter_id == "ch12_house":
		return preload("res://scripts/chapters/chapter_12_house.gd").guide(game,st)
	if game.chapter_id == "ch11_cathedral":
		return preload("res://scripts/chapters/chapter_11_cathedral.gd").guide(game,st)
	if game.level_states.get("ch18_isle", {}).get("isle_done", false) and game.chapter_id != "bonaval":
		return {"text": "THE STORY IS TOLD  ·  WALK WHERE YOU LIKE", "target": null}
	match game.chapter_id:
		"ch4_hollow":
			if st.get("lockyard_done", false) and "orchard_knock" in game.story_flags:
				return _go("ENTER THE ORCHARD OF VOICES", preload("res://scripts/chapters/hollow_lockyard.gd").ORCHARD_DOOR)
		"ch5_orchard":
			if st.get("heart_lead", false):
				return _go("CLIMB TO THE REGISTER", preload("res://scripts/chapters/orchard_heart.gd").ROOT_STAIR)
		"ch6_register":
			if st.get("press_done", false) and game.level_states.get("ch7_relay", {}).get("relay_home", false) and st.travel == 0 and game.player.position.y > 10 and game.player.position.z > 30 and "register_home" in game.story_flags:
				return _go("USE THE GARDEN MAIL BOX", preload("res://scripts/chapters/chapter_6_register.gd").MAIL)
		"ch7_relay":
			if st.get("relay_home", false) and game.player.position.z > 62 and not st.mail_dir and not st.relief_dir:
				return _go("CLIMB TO THE GREY REACH", preload("res://scripts/chapters/chapter_7_relay.gd").SURFACE)
		"ch8_reach":
			if st.get("reach_home", false):
				return _go("RIDE THE NIGHT LIFT", preload("res://scripts/chapters/chapter_8_reach.gd").LIFT)
	match game.chapter_id:
		"ch10_breach":
			return preload("res://scripts/chapters/chapter_10_breach.gd").guide(game, st)
		"ch9_glass":
			return preload("res://scripts/chapters/chapter_9_glass.gd").guide(game, st)
		"ch8_reach":
			return preload("res://scripts/chapters/chapter_8_reach.gd").guide(game, st)
		"ch7_relay":
			return preload("res://scripts/chapters/chapter_7_relay.gd").guide(game, st)
		"ch6_register":
			return preload("res://scripts/chapters/chapter_6_register.gd").guide(game, st)
		"ch5_orchard":
			return preload("res://scripts/chapters/chapter_5_orchard.gd").guide(game, st)
		"ch4_hollow":
			return preload("res://scripts/chapters/chapter_4_hollow.gd").guide(game, st)
		"bonaval":
			return preload("res://scripts/chapters/monastery.gd").guide(st)
		"ch1_court":
			return _court(game, st)
		"ch2_tower":
			return _tower(game, st)
		"ch3_kiln":
			return _kiln(game, st)
	return {"text": "", "target": null}


static func _go(text: String, target: Vector3) -> Dictionary:
	return {"text": text, "target": target}


static func _court(game, st: Dictionary) -> Dictionary:
	if st.gate_open or not st.coldopen_done or Court.needs_camp(st):
		return _go(Court.objective_text(st), Court.objective_target(st))
	if st.siege_stage > 0:
		# The gate only rises while both plates are down, whoever is at the gearbox.
		for plate: Dictionary in game.pressure_plates:
			if not plate.pressed:
				if plate.pos.x < 0:
					return _go("THE GATE HAS STOPPED  ·  WEIGH THE WEST PLATE", plate.pos)
				var loose: bool = game.water_channels.any(func(ch: Dictionary) -> bool: return ch.frozen_timer <= 0.0 and Vector2(ch.pos.x - plate.pos.x, ch.pos.z - plate.pos.z).length() < 6.0)
				return _go("EAST WEIGHT SLIPPED  ·  FREEZE THE CURRENT [RMB]" if loose else "PUSH THE EAST WEIGHT BACK ON ITS PLATE", plate.pos)
		return _go("HOLD THE COURT — KEEP THEM OFF TORIN AT THE GEARBOX", game.switch_node.global_position)
	if not game.has_arbalest and not st.cistern_raised:
		return _go("WEST CISTERN  ·  FIND THE ARBALEST", Vector3(-17.8, .95, -1.2))
	if not st.cistern_raised:
		return _go("WEST CISTERN  ·  RAISE THE SLUICE", game.cistern_sluice_lever.global_position)
	if not st.has_lever:
		return _go("EAST OSSUARY  ·  FIND THE CRANK", Court.objective_target(st))
	if not st.lever_inserted:
		return _go("FIT THE CRANK AT THE NORTH GEARBOX", game.switch_node.global_position)
	if not st.cage_dropped and not game.has_arbalest:
		return _go("WEST CISTERN  ·  FIND THE ARBALEST", Vector3(-17.8, .95, -1.2))
	if not st.cage_dropped:
		return _go("COURT  ·  FREE THE HANGING WEIGHT", Vector3(3.8, 7.2, -9.5))
	var empty: Array = game.pressure_plates.filter(func(plate: Dictionary) -> bool: return not plate.pressed)
	if not empty.is_empty():
		return _go("WEIGH DOWN THE SEAL PLATES  ·  %d/2" % (2 - empty.size()), empty[0].pos)
	return _go("BOTH PLATES SET  ·  WATCH THE GEARBOX", game.switch_node.global_position)


static func _tower(game, st: Dictionary) -> Dictionary:
	if game.moving_lift.get("jammed", false):
		return _go("LIFT JAMMED  ·  SHOOT THE BLUE PAWL", Vector3(.8, 4.65, -9.72))
	# He is talking to Caelen. Nothing else is urgent until he has finished.
	var at: Vector3 = game.player.global_position
	if not st.malcor_balcony_done and not st.story_world.get("malcor_spoken", false) and not st.boss_dead and st.wards.is_empty() \
			and absf(at.x) < 15.4:
		if at.z > 19.3:
			return _go("INTO THE NAVE", Vector3(0, 0, 16))
		return _go("HEAR THE WARDEN OUT", Vector3(-6.5, 6, -10.65))
	# The fork is also needed after the drop. A return via the Archive Stair
	# must point back to the gallery if the player left it behind.
	if not game.has_voltaic and not st.taken.has("tower_voltaic"):
		return _go("WEST GALLERY  ·  TAKE THE TUNING FORK", Vector3(-22.5, 1.17, -7.2))
	if st.boss_dead:
		if not st.story_world.belfry_shaft_open:
			return _go("LISTEN TO MALCOR", Vector3(0, 9.5, -38))
		return _go("DESCEND THE BELFRY SHAFT", Vector3(0, 7, -42))
	if not st.wards.has("ward_1"):
		if not st.gear_frozen:
			return _go("WEST GALLERY  ·  FREEZE THE BIG CLOCK [RMB]", Vector3(-28, 2.2, .5))
		return _go("BREAK THE WARD BEHIND THE CLOCK", Vector3(-31.1, 0, .5))
	if not st.wards.has("ward_2") and is_instance_valid(game.tower_pendulum):
		return _go("EAST FOUNDRY  ·  PUSH THE BELL CLAPPER [Q]", game.tower_pendulum.global_position)
	if not st.wards.has("ward_3"):
		var p: Vector3 = game.player.global_position
		var on_stairs := absf(absf(p.x) - 11.05) < 2.4 and p.z < 8 and p.y > .2
		if p.y < 4.8 and not on_stairs and not game.moving_lift.get("active", false):
			var side := -1.0 if game.player.global_position.x < 0 else 1.0
			return _go("CLIMB THE NAVE STAIRS TO THE CHOIR", Vector3(11.05 * side, 0, 7.8))
		for bell in game.shootable_targets:
			if is_instance_valid(bell) and bell.get_meta("bell_idx", -1) == game.bell_sequence_step:
				return _go("CHOIR LOFT  ·  TITHE CHIMES  %d/3" % game.bell_sequence_step, bell.global_position)
		return _go("CHOIR LOFT  ·  FIND THE CHIMES", Vector3(-10.2, 8.5, -20))
	if is_instance_valid(game.boss):
		return _go("DEFEAT LORD MALCOR", game.boss.global_position)
	return _go("ASCEND TO THE BELFRY", Vector3(0, 9.5, -33))


static func _kiln(game, st: Dictionary) -> Dictionary:
	if st.act_complete:
		return _go("CROSS THE GREAT GATE  ·  THE HOLLOW BEYOND", Vector3(0, 0, -41.55))
	if st.great_gate_open:
		return _go("THE GREAT GATE IS OPENING  ·  WAIT", Kiln.MARKS.S5_edge.pos)
	if game.has_ashen_key:
		if st.get("meltdown_waits", false):
			return _go("HEAR HER OUT  ·  OR HEAD FOR THE GATE" if game.story_director.is_sequence_running(Kiln.SEQ_TEMPER) else "HEAD FOR THE GREAT GATE", Kiln.GATE_APPROACH)
		if not st.colossus_dead:
			return _go("DEFEAT THE CRUCIBLE COLOSSUS", game.boss.global_position if is_instance_valid(game.boss) else Kiln.COLOSSUS_SPAWN)
		return _go("TURN THE ASHEN KEY  ·  %d/3" % st.gate_turns, Kiln.GATE_APPROACH)
	if st.key_forged:
		var hot: bool = game.level_root.has_meta("hot_key")
		return _go("COOL THE KEY WITH FROST  ·  OR WAIT" if hot else "TAKE THE ASHEN KEY", Kiln.KEY_PICKUP)
	if not st.trough_flooded:
		if not st.vessels_seen and not st.aqueduct_powered and game.player.global_position.y > 5:
			return _go("SERAPHINA  ·  COME TO THE RAIL", Vector3(0, 6.0, 15.2))
		if not st.aqueduct_powered:
			if not game.has_voltaic:
				return _go("ARCHIVE STAIR  ·  RETURN FOR THE FORK", Vector3(7.4, 7.8, 31.9))
			return _go("WEST AQUEDUCT  ·  POWER THE PUMP [4]", Vector3(-19.05, 1.25, 7.25))
		return _go("FREEZE THE FALLS  ·  JUMP UP TO THE VALVE", game.aqueduct_valve.global_position)
	if not st.dam_broken:
		return _go("EAST SMELTERY  ·  DRIVE THE ORE CART", game.ore_cart.global_position)
	if game.level_root.has_meta("tempering") or game.story_director.is_sequence_running(Kiln.SEQ_TEMPER):
		return _go("WATCH THE POUR", Kiln.KEY_PICKUP)
	var blocker := Kiln.pour_blocker(game)
	if blocker != null:
		return _go("CLEAR THE CRUCIBLE FLOOR", blocker.global_position)
	return _go("LOWER THE MOULD AT THE HOIST", game.hoist_lever.global_position)
