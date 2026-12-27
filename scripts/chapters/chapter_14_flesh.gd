extends RefCounted
## Both wings share the same eight-second breath, including across saves.
const Lift = preload("res://scripts/chapters/watch_lift.gd")
const Pipe = preload("res://scripts/chapters/flesh_pipe.gd")
const Hall = preload("res://scripts/chapters/flesh_hall.gd")
const Core = preload("res://scripts/chapters/flesh_core.gd")
const Mark = preload("res://scripts/chapters/flesh_mark.gd")
const IlseRoots = preload("res://scripts/depth/ilse_roots.gd")
const Dressing = preload("res://scripts/chapters/flesh_dressing.gd")
const PARTS := {
	"lung":preload("res://scripts/chapters/flesh_lung.gd"),
	"loom":preload("res://scripts/chapters/flesh_loom.gd"),
	"vista":preload("res://scripts/chapters/flesh_vista.gd"),
	"core":Core,
}
const CHECKS := {"lung_done":"The bellows","loom_done":"The nerve loom","core_done":"The first engine"}


static func default_state() -> Dictionary:
	var st := {"pulse":0.0,"hand_set":false,"hand_found":false,
		"lung_done":false,"loom_done":false,"core_done":false}
	st.merge(Mark.default_state())
	st.merge(IlseRoots.default_state())
	for part in PARTS.values():
		if part.has_method("default_state"):
			st.merge(part.default_state())
	return st


static func build(game,st: Dictionary):
	var root: Node3D = game.level_root
	st.pulse = wrapf(float(st.pulse),0.,1.)
	var rt := {}
	root.set_meta("flesh",rt)
	var env: Environment = game.world_env
	env.fog_density = .009
	env.fog_light_color = Color("372035")
	env.volumetric_fog_density = .004
	env.volumetric_fog_albedo = Color("805863")
	env.ambient_light_color = Color("d1a9b5")
	env.ambient_light_energy = .6
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("zenith",Color("140910"))
	sky.set_shader_parameter("horizon",Color("452539"))
	sky.set_shader_parameter("moon_strength",.0)
	Pipe.below(game)
	Lift.build(game,st,false)
	Hall.build(game,root,st)
	for part in PARTS.values():
		part.build(game,root,st)
	Mark.build(game,root,st)
	IlseRoots.build(game,root,st)
	Dressing.build(game,root)
	for key in CHECKS:
		rt[key] = st[key]


static func _sync(game,st: Dictionary):
	var rt: Dictionary = game.level_root.get_meta("flesh")
	for key in CHECKS:
		if st[key] and not rt[key]:
			rt[key] = true
			if key=="core_done":
				game.level_root.get_meta("optic_lamp").visible = true
			Hall.step(game,st,0.)
			if st.lung_done and st.loom_done and key!="core_done" and key!="lung_done":
				game._sound_at("iron_release",Hall.NORTH,1.)
			game._objective()
			game._on_checkpoint_reached(key,CHECKS[key])


static func step(game,st: Dictionary,delta: float):
	var intake: bool = st.pulse<.5
	st.pulse = fposmod(float(st.pulse)+delta/8.,1.)
	if intake != (st.pulse<.5) and absf(game.player.position.x)<12 and game.player.position.z> -16:
		var rib := Vector3(-6 if intake else 6,3,clampf(game.player.position.z,-11,30))
		game._sound_at("valve_breath",rib,.82 if intake else 1.1)
	if not st.core_arrived and not game.story_director.is_transitioning():
		Core.arrival(game,st)
	Hall.step(game,st,delta)
	Mark.step(game,st,delta)
	IlseRoots.step(game,st,delta)
	for part in PARTS.values():
		part.step(game,st,delta)
	_sync(game,st)


static func _part(p: Vector3) -> String:
	if p.z < -16:
		return "core"
	if p.x < -12:
		return "lung"
	if p.x > 12:
		return "loom"
	return ""


static func interact(game,use := false) -> String:
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.position
	var lift := Lift.interact(game,use,false)
	if not lift.is_empty():
		return lift
	if p.distance_to(Pipe.RETURN)<2.2:
		if use:
			game.story_director.request_transition("to_train")
		return "[ E ] ASCEND TO HOARFROST HALT"
	var wing := _part(p)
	if PARTS.has(wing):
		var hint: String = PARTS[wing].interact(game,use)
		if hint.is_empty() and wing=="core":
			hint = Mark.interact(game,use)
		if use:
			_sync(game,st)
		return hint
	var hall_hint := Hall.interact(game,st,use)
	if not hall_hint.is_empty():
		return hall_hint
	return IlseRoots.interact(game,use)


static func guide(game,st: Dictionary) -> Dictionary:
	var p: Vector3 = game.player.position
	var wing := _part(p)
	if wing in ["lung","loom"] and st[wing+"_done"]:
		return {"text":"RETURN TO THE BREATHING HALL","target":Vector3(signf(p.x)*11,0,0)}
	if st.core_done:
		if not game.level_states.get("ch15_watch",{}).get("verdict_done",false):
			return {"text":"NORTH OPTIC LIFT  •  THE CITY","target":Lift.LOWER}
		return {"text":"ASCEND THROUGH THE SOUTH PIPE","target":Pipe.RETURN}
	if PARTS.has(wing):
		return PARTS.lung.guide(st,p.y) if wing=="lung" else PARTS[wing].guide(st)
	if st.lung_done and st.loom_done:
		return {"text":"ENTER THE FIRST ENGINE","target":Hall.NORTH}
	if not st.loom_done and (p.x>3 or st.lung_done):
		return {"text":"SIGHT  •  EAST NERVE LOOM","target":Vector3(13,0,0)}
	return {"text":"BREATH  •  WEST LUNGS","target":Vector3(-13,0,0)}


static func status(st: Dictionary) -> String:
	return ("INHALE" if st.pulse<.5 else "EXHALE")+"   •   "+str(int(st.lung_done)+int(st.loom_done))+"/2"
