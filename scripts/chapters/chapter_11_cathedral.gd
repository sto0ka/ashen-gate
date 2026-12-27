extends RefCounted

const Estate = preload("res://scripts/chapters/house_court.gd")
const L = preload("res://scripts/level_builder.gd")
const Crossing = preload("res://scripts/chapters/cathedral_crossing.gd")
const Diver = preload("res://scripts/chapters/cathedral_diver.gd")
const Whale = preload("res://scripts/chapters/cathedral_whale.gd")
const Slit = preload("res://scripts/chapters/cathedral_slit.gd")
const PARTS := {
	"works":preload("res://scripts/chapters/cathedral_works.gd"),
	"quarter":preload("res://scripts/chapters/cathedral_quarter.gd"),
	"nave":preload("res://scripts/chapters/cathedral_nave.gd"),
	"vista":preload("res://scripts/chapters/cathedral_vista.gd"),
}
const HEIGHT := 14.0
const DURATION := 12.0
## Seconds into the descent when the bell below starts its three notes.
const CODE_AT := [2.6,6.0,9.4]
const PITCHES := [.59,.78,1.17]
const BELL := Vector3(0,0,48)
const GATE := Vector3(0,0,-15)
const BOARD := Vector3(0,0,-50)
const LABELS := {"works_done":"Pressure restored", "quarter_done":"The Gillwrights", "cathedral_offer":"The empty pin", "cathedral_done":"The Drowned Cathedral"}


static func default_state() -> Dictionary:
	return {"descent":0.0, "works_done":false, "quarter_done":false, "cathedral_done":false,
		"soundings":0, "divers_cache":false, "wing_first":"", "slit_heard":false}


static func _height(st: Dictionary) -> float:
	return HEIGHT * (1.0 - smoothstep(0,1,st.descent))


static func _ready_gate(st: Dictionary) -> bool:
	return st.works_done and st.quarter_done


static func build(game, st: Dictionary):
	var root: Node3D = game.level_root
	st.descent = clampf(st.descent,0,1)
	st.soundings = 3 if st.divers_cache else clampi(st.soundings,0,2)
	var env: Environment = game.world_env
	env.fog_light_color = Color("0e5665")
	env.fog_density = .016
	env.ambient_light_color = Color("96caca")
	env.ambient_light_energy = .75
	env.volumetric_fog_albedo = Color("248195")
	env.volumetric_fog_density = .007
	env.tonemap_exposure = 1.26
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("zenith",Color("0f7885"))
	sky.set_shader_parameter("horizon",Color("021723"))
	sky.set_shader_parameter("moon_strength",0.)
	var rt := Crossing.build(game,root,_height(st),_ready_gate(st))
	root.set_meta("cathedral",rt)
	Diver.build(game,root)
	var arrival := Marker3D.new()
	rt.bell.add_child(arrival)
	arrival.position = Vector3.UP*.08
	game.story_director.register_arrival("from_breach",arrival)
	var exit := L.add_transition_zone(root,Transform3D(Basis(),BELL+Vector3(0,1.5,1.4)),Vector3(3,3,.5),"to_wall")
	game.story_director.register_transition(exit,exit.get_meta("aperture"),{
		"id":"to_wall","destination":"ch10_breach","label":"THE BREACH",
		"arrival_id":"from_cathedral","safe_return_id":"from_breach",
		"direction_local":Vector3.BACK,"is_open":func():return st.descent >= 1.0})
	rt.mirror = Estate.mirror(game,Estate.MIRROR,"THE HOUSE OF YESTERDAY",0)
	var back := Marker3D.new()
	root.add_child(back)
	back.position = Vector3(4.8,.1,-9.5)
	back.rotation.y = PI
	game.story_director.register_arrival("from_house",back)
	var door := L.add_transition_zone(root,Transform3D(Basis(),Estate.MIRROR+Vector3(0,1.6,.35)),Vector3(2.75,3.2,.42),"to_house")
	game.story_director.register_transition(door,door.get_meta("aperture"),{
		"id":"to_house","destination":"ch12_house","label":"THE HOUSE OF YESTERDAY",
		"arrival_id":"from_cathedral","safe_return_id":"from_house",
		"direction_local":Vector3.FORWARD,"hears_out":true,"is_open":func():return st.cathedral_done})
	for part in PARTS.values():
		part.build(game,root,st)
	Slit.build(game,root,st)
	Whale.build(game,root)
	preload("res://scripts/chapters/cathedral_dressing.gd").build(game,root)
	for flag in LABELS:
		rt[flag] = st.get(flag,false)
	_sync_gate(st,rt)
	_lamps(st,rt)


static func _sync_gate(st: Dictionary, rt: Dictionary):
	rt.mirror.visible = st.cathedral_done
	rt.open = _ready_gate(st)
	rt.gate.position.y = 7.65 if rt.open else 2.45
	rt.board.text = "CATHEDRAL  •  OPEN" if rt.open else ("AWAIT CONSENT" if st.works_done else ("NO PRESSURE" if st.quarter_done else "PRESSURE + CONSENT"))


static func _descend(game, st: Dictionary, rt: Dictionary, amount: float):
	var before := _height(st)
	if st.descent == 0:
		game._sound("gate_grind",.67)
		game._story_event("cathedral_diver","THE SOUNDING LINE",
			"Someone below rang the salvage bell. I know the code. High, deep, middle. It means a diver has air to spare. We stopped teaching it the winter the last boat came up empty.",
			"THE SOUNDING LINE  •  HIGH, DEEP, MIDDLE")
	var was: float = st.descent*DURATION
	st.descent = minf(1.,st.descent + amount)
	# The salvage bell keeps ringing its code from below, nearer each time.
	if amount < 1.:
		for k in CODE_AT.size():
			for i in 3:
				var at: float = CODE_AT[k]+i*.75
				if was<at and st.descent*DURATION>=at:
					game._sound_at("bell",rt.bell.global_position+Vector3.DOWN*(16.-k*5.),PITCHES[Crossing.ANSWER[i]])
	var height := _height(st)
	rt.bell.position.y = height
	# Move the whole cabin and passenger together, preserving walking and jumps.
	game.player.position.y += height - before
	if amount >= 1.:
		game.player.reset_physics_interpolation()
		rt.bell.reset_physics_interpolation()
	if st.descent >= 1.:
		Crossing.open_dock(rt.hatch,rt.lock)
		game._sound("iron_release",.74)
		game._objective()
		game._on_checkpoint_reached("bell_landed","The glass walk")


static func _sync_progress(game,st: Dictionary,rt: Dictionary):
	Slit.ensure_state(st)
	if not rt.open and _ready_gate(st):
		_sync_gate(st,rt)
		game._sound_at("gate_grind",GATE,.8)
	for flag in LABELS:
		if st.get(flag,false) and not rt[flag]:
			rt[flag] = true
			_sync_gate(st,rt)
			game._objective()
			game._on_checkpoint_reached(flag,LABELS[flag])


static func step(game,st: Dictionary,delta: float):
	Diver.step(game,st,delta)
	var rt: Dictionary = game.level_root.get_meta("cathedral")
	if st.descent < 1.:
		_descend(game,st,rt,delta/DURATION)
		PARTS.vista.step(game,st,delta)
		return
	Whale.step(game,st,delta,PARTS.vista)
	for part in PARTS.values():
		part.step(game,st,delta)
	Slit.step(game,st,delta)
	_sync_progress(game,st,rt)


static func _lamps(st: Dictionary, rt: Dictionary):
	for i in Crossing.ANSWER.size():
		rt.lamps[Crossing.ANSWER[i]].get_child(0).material_override = rt.gold if i < st.soundings else rt.pearl


static func _note(game,st: Dictionary,rt: Dictionary,i: int):
	game._sound_at("bell",Crossing.TUBES[i],PITCHES[i])
	if st.divers_cache:
		return
	if Crossing.ANSWER[st.soundings] != i:
		st.soundings = 1 if i == Crossing.ANSWER[0] else 0
		game._message("DIVER'S CALL  •  HIGH, DEEP, MIDDLE",3)
	else:
		st.soundings += 1
		game._message("THE SOUNDING LINE  •  %d / 3" % st.soundings,2.)
	_lamps(st,rt)
	if st.soundings == 3:
		st.divers_cache = true
		game.hp = game.max_hp
		game.mana = game.max_mana
		game._refresh_hud_numbers()
		game._story_event("divers_cache","AIR TO SPARE",
			"A valve opened in the floor. The first breath tasted of mint. Somewhere beneath the crossing a diver spent part of their own ration to fill my lungs. I put my ear to the pipe. A child was laughing.",
			"DIVER'S CALL  •  HEALTH AND BLUE MANA RESTORED")


static func interact(game,use := false) -> String:
	var st: Dictionary = game._state()
	var rt: Dictionary = game.level_root.get_meta("cathedral")
	var p: Vector3 = game.player.position
	if st.descent < 1.:
		if use:
			_descend(game,st,rt,1.)
		return "[ E ] SKIP THE DESCENT"
	if st.cathedral_done and p.distance_to(Estate.MIRROR)<2.45:
		if game.story_director.must_wait("to_house"):
			return "THE EAST MIRROR  •  LET THEM FINISH"
		if use:
			game.story_director.request_transition("to_house")
		return "[ E ] STEP THROUGH TO YESTERDAY"
	if p.distance_to(BELL) < 2.6:
		if use:
			game.story_director.request_transition("to_wall")
		return "[ E ] ASCEND TO THE BREACH"
	if not _ready_gate(st) and p.distance_to(GATE)<3.1:
		return rt.board.text + "  •  " + guide(game,st).text
	for i in Crossing.TUBES.size():
		if p.distance_to(Crossing.TUBES[i]) < 2.25:
			if use:
				_note(game,st,rt,i)
			return "[ E ] SOUND THE " + Crossing.NOTES[i] + " PIPE"
	var district := "nave" if p.z < -17 and absf(p.x) <= 17 and rt.open else ("works" if p.x < -16 else ("quarter" if p.x > 16 else ""))
	if PARTS.has(district):
		var prompt: String = PARTS[district].interact(game,use)
		if use:
			_sync_progress(game,st,rt)
		return prompt
	return ""


static func status(game) -> String:
	var st: Dictionary = game._state()
	if st.descent < 1.:
		return "DIVING BELL   •   %d FATHOMS" % roundi((HEIGHT-_height(st))/1.8288)
	if st.cathedral_done:
		return "THE DROWNED CATHEDRAL"
	return "PRESSURE  %s     •     CONSENT  %s" % ["✓" if st.works_done else "—","✓" if st.quarter_done else "—"]


static func guide(game,st: Dictionary) -> Dictionary:
	var p: Vector3 = game.player.position
	if st.descent < 1.:
		return {"text":"DESCEND IN THE DIVING BELL","target":Vector3(0,0,40)}
	if (p.x < -17 and st.works_done) or (p.x > 17 and st.quarter_done):
		return {"text":"RETURN TO THE CROSSING","target":Vector3(signf(p.x)*16,0,0)}
	if st.cathedral_done:
		if not game.level_states.get("ch12_house",{}).get("house_done",false):
			if p.z < -17:
				return {"text":"RETURN TO THE CROSSING","target":GATE}
			return {"text":"HOUSE OF YESTERDAY  •  EAST MIRROR","target":Estate.MIRROR}
		return {"text":"DIVING BELL  •  RETURN TO THE WALL","target":BELL}
	if _ready_gate(st):
		if p.z < -16:
			return PARTS.nave.guide(st)
		return {"text":"ENTER THE CATHEDRAL  •  NORTH","target":GATE}
	if not st.quarter_done and (st.works_done or p.x>12):
		if p.x>16:
			return PARTS.quarter.guide(st)
		return {"text":"SEEK THE GILLWRIGHTS  •  EAST","target":Vector3(18,0,0)}
	if p.x < -16:
		return PARTS.works.guide(st)
	return {"text":"PRESSURE WORKS WEST  •  GILLWRIGHTS EAST" if not st.quarter_done else "RESTORE PRESSURE  •  WEST","target":Vector3(-18,0,0)}
