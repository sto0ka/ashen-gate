extends RefCounted
const Road = preload("res://scripts/chapters/expedition_road.gd")
const Lift = preload("res://scripts/chapters/watch_lift.gd")
const Dressing = preload("res://scripts/chapters/watch_dressing.gd")
const Square = preload("res://scripts/chapters/watch_square.gd")
const Eye = preload("res://scripts/chapters/watch_eye.gd")
const PARTS := {
	"vista":preload("res://scripts/chapters/watch_vista.gd"),
	"arsenal":preload("res://scripts/chapters/watch_arsenal.gd"),
	"ward":preload("res://scripts/chapters/watch_ward.gd"),
	"inspection":preload("res://scripts/chapters/watch_case.gd"),
	"verdict":preload("res://scripts/chapters/watch_verdict.gd"),
	"square":Square,
	"account":preload("res://scripts/chapters/watch_account.gd"),
	"count":preload("res://scripts/chapters/watch_count.gd"),
	"statue":preload("res://scripts/chapters/watch_statue.gd"),
	"plate":preload("res://scripts/chapters/watch_plate.gd"),
	"bet":preload("res://scripts/chapters/watch_bet.gd"),
	"eye":Eye,
}
const CHECKS := {"ward_done":"The witness list","arsenal_done":"The command seal","verdict_done":"The City That Watches"}


static func default_state() -> Dictionary:
	var st := {"watch_phase":0.0,"ward_done":false,"arsenal_done":false,"verdict_done":false}
	for part in PARTS.values():
		if part.has_method("default_state"):
			st.merge(part.default_state())
	return st


static func build(game,st: Dictionary):
	var root: Node3D = game.level_root
	st.watch_phase = fposmod(float(st.watch_phase),1.)
	var env: Environment = game.world_env
	env.fog_density = .0075
	env.fog_light_color = Color("445778")
	env.volumetric_fog_density = .003
	env.volumetric_fog_albedo = Color("7993ae")
	env.ambient_light_color = Color("bacfe9")
	env.ambient_light_energy = .72
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("zenith",Color("0c152a"))
	sky.set_shader_parameter("horizon",Color("a8725b"))
	Lift.build(game,st,true)
	Road.build(game,false)
	for part in PARTS.values():
		part.build(game,root,st)
	Dressing.build(game,root)
	var checked := {}
	for key in CHECKS:
		checked[key] = st[key]
	root.set_meta("watch_checks",checked)


static func _sync(game,st: Dictionary):
	var checked: Dictionary = game.level_root.get_meta("watch_checks")
	for key in CHECKS:
		if st[key] and not checked[key]:
			checked[key] = true
			Square.step(game,st,0.)
			game._objective()
			game._on_checkpoint_reached(key,CHECKS[key])


static func step(game,st: Dictionary,delta: float):
	var old: float = st.watch_phase
	st.watch_phase = fposmod(old+delta/24.,1.)
	if not st.get("verdict_arrived",false) and not game.story_director.is_transitioning():
		PARTS.verdict.arrival(game,st)
	if st.get("verdict_choice","")!="seal" and old<.70 and st.watch_phase>=.70:
		game._sound_at("bell",Vector3(0,10,14),.78)
	for part in PARTS.values():
		part.step(game,st,delta)
	_sync(game,st)


static func _district(p: Vector3) -> String:
	if p.z < -16:
		return "verdict"
	if p.x < -12:
		return "ward"
	if p.x > 12:
		return "arsenal"
	return "square"


static func interact(game,use := false) -> String:
	var road := Road.interact(game,use,false)
	if road!="":
		return road
	var lift := Lift.interact(game,use,true)
	if not lift.is_empty():
		return lift
	var key := _district(game.player.position)
	# Some interactions consume their own prompt. Keep the hint so the same
	# keypress cannot also activate a generic pickup behind the device.
	var hint: String = PARTS[key].interact(game,false)
	if hint.is_empty() and key == "ward":
		hint = PARTS.inspection.interact(game,use)
		if use and not hint.is_empty():
			_sync(game,game._state())
		return hint
	if hint.is_empty() and key == "square":
		hint = PARTS.account.interact(game,false)
		if use and not hint.is_empty():
			PARTS.account.interact(game,true)
			_sync(game,game._state())
		if hint.is_empty():
			hint = PARTS.count.interact(game,use)
		if hint.is_empty():
			hint = PARTS.bet.interact(game,use)
		return Eye.interact(game,use) if hint.is_empty() else hint
	if hint.is_empty() and key == "arsenal":
		return Eye.interact(game,use)
	if use and not hint.is_empty():
		PARTS[key].interact(game,true)
		_sync(game,game._state())
	return hint


static func guide(game,st: Dictionary) -> Dictionary:
	var p: Vector3 = game.player.position
	var key := _district(p)
	if key in ["ward","arsenal"] and st[key+"_done"]:
		return {"text":"RETURN TO THE SQUARE","target":Vector3(signf(p.x)*11,0,0)}
	if st.verdict_done:
		return {"text":"NORTH ROAD  •  BLACK EXPEDITION","target":Road.CITY}
	if key!="square":
		return PARTS[key].guide(st)
	if p.z>16 and not st.get("crossed",false):
		return Square.guide(st)
	if st.ward_done and st.arsenal_done:
		return {"text":"ENTER THE TRIBUNAL","target":Vector3(0,0,-16)}
	if not st.arsenal_done and (p.x>3 or st.ward_done):
		return {"text":"COMMAND SEAL  •  EAST ARSENAL","target":Vector3(14,0,0)}
	return {"text":"WITNESS LIST  •  WEST WARD","target":Vector3(-14,0,0)}


static func status(st: Dictionary) -> String:
	if st.verdict_done:
		if st.get("verdict_choice","")=="seal":
			return "THE WATCH  •  CURFEW LIFTED"
		return "VERDICT FILED  •  SWEEP" if st.watch_phase>=.75 else "VERDICT FILED  •  CURFEW STANDS"
	var sweep: bool = st.watch_phase>=.75
	var remaining := ceili(((1. if sweep else .75)-float(st.watch_phase))*24.)
	return ("SWEEP  " if sweep else "CURFEW IN  ")+str(remaining)+"s  •  "+str(int(st.ward_done)+int(st.arsenal_done))+"/2"
