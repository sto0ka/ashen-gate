extends RefCounted
## Keep the train in the player frame. Only the world beyond the glass travels.
const L = preload("res://scripts/level_builder.gd")
const House = preload("res://scripts/chapters/house_court.gd")
const Signs = preload("res://scripts/chapters/cathedral_crossing.gd")
const Pipe = preload("res://scripts/chapters/flesh_pipe.gd")
const Freight = preload("res://scripts/chapters/iron_freight.gd")
const Chapel = preload("res://scripts/chapters/iron_engine.gd")
const Vista = preload("res://scripts/chapters/iron_vista.gd")
const Sleeper = preload("res://scripts/chapters/iron_sleeper.gd")
const Heat = preload("res://scripts/chapters/iron_heat.gd")
const Dressing = preload("res://scripts/chapters/iron_dressing.gd")
const RETURN := Vector3(0,0,33)
const ARRIVAL := Vector3(0,.08,29)
const CHECKS := {"freight_done":"Steam restored","engine_done":"The last ticket","engine_stopped":"Hoarfrost Halt"}


static func default_state() -> Dictionary:
	var st := {"pipe_primed":false,"iron_speed":1.0,"iron_seen":false,"iron_radio":false}
	st.merge(Freight.default_state())
	st.merge(Chapel.default_state())
	st.merge(Heat.default_state())
	return st


static func build(game,st: Dictionary):
	var root: Node3D = game.level_root
	var rt := {}
	root.set_meta("iron",rt)
	var env: Environment = game.world_env
	env.fog_density = .006
	env.fog_light_color = Color("728ebd")
	env.volumetric_fog_density = .002
	env.ambient_light_color = Color("bed5ff")
	env.ambient_light_energy = .68
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("zenith",Color("080e30"))
	sky.set_shader_parameter("horizon",Color("778db8"))
	st.iron_speed = st.engine_speed
	Vista.build(game,root,st)
	Sleeper.build(game,root,st)
	Freight.build(game,root,st)
	Chapel.build(game,root,st)
	Heat.build(game,root,st)
	Pipe.train(game,st,rt)
	var shield := StandardMaterial3D.new()
	shield.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield.albedo_color = Color(.52,.71,.91,.06)
	for z in [-2,-30]:
		L.slab(root,"coupling",Rect2(-2.5,z-2,5,4),0,game.mats.dark)
		for side in [-1,1]:
			L.box(root,"windbreak",Vector3(side*2.42,.72,z),Vector3(.16,1.44,4.8),game.mats.timber)
			L.box(root,"storm_glass",Vector3(side*2.42,2.47,z),Vector3(.1,2.06,4.8),shield)
			L.box(root,"top_trim",Vector3(side*2.42,3.5,z),Vector3(.12,.06,4),game.mats.brass,false)
			L.box(root,"handrail",Vector3(side*2.42,1.46,z),Vector3(.2,.07,4),game.mats.brass,false)
			for end in [-1,1]:
				L.cylinder(root,"coupler_lamp",Vector3(side*2.42,1.77,z+end*1.8),.12,.53,game._material(Color("ffbc65"),true))
	rt.door = L.box(root,"steam_lock",Vector3(0,2.1,-31.75),Vector3(5,4.2,.28),game.mats.copper)
	Dressing.build(game,root,rt.door)
	rt.sign = Signs.sign_at(root,Vector3(0,2.13,-31.33),"NO PRESSURE  •  CHECK THE BOILER",0,.0046)
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = ARRIVAL
	game.story_director.register_arrival("from_house",marker)
	House.mirror(game,RETURN+Vector3.BACK*.56,"THE HOUSE OF YESTERDAY",PI)
	var zone := L.add_transition_zone(root,Transform3D(Basis(),RETURN+Vector3.UP*1.6),Vector3(2.8,3.2,.46),"to_estate")
	game.story_director.register_transition(zone,zone.get_meta("aperture"),{
		"id":"to_estate","destination":"ch12_house","label":"THE HOUSE OF YESTERDAY",
		"arrival_id":"from_iron","safe_return_id":"from_house","direction_local":Vector3.BACK})
	for key in CHECKS:
		rt[key] = st[key]
	_sync(game,st,rt)


static func _sync(game,st: Dictionary,rt: Dictionary):
	rt.pipe.visible = st.engine_stopped
	rt.door.visible = not st.freight_done
	rt.door.collision_layer = 0 if st.freight_done else L.LAYER_WORLD
	rt.sign.visible = not st.freight_done
	for key in CHECKS:
		if st[key] and not rt[key]:
			rt[key] = true
			game._objective()
			game._on_checkpoint_reached(key,CHECKS[key])


static func step(game,st: Dictionary,delta: float):
	if not st.iron_seen and not game.story_director.is_transitioning():
		st.iron_seen = true
		game._sound_at("iron_whistle",Vector3(0,3,13),.89)
		game._story_event("iron_board","THE NIGHT MAIL","The punch in Varrow’s ticket fits the mirror. By the time I put my foot down we were already moving. Someone had stitched names into the blankets. On the last one, in a child’s hand, a drawing of a wireless set.","THE IRON PILGRIMAGE")
	Freight.step(game,st,delta)
	Chapel.step(game,st,delta)
	st.iron_speed = st.engine_speed
	Vista.step(game,st,delta)
	Sleeper.step(game,st,delta)
	Heat.step(game,st,delta)
	_sync(game,st,game.level_root.get_meta("iron"))


static func interact(game,use := false) -> String:
	var p: Vector3 = game.player.position
	if p.distance_to(RETURN)<2.3:
		if use:
			game.story_director.request_transition("to_estate")
		return "[ E ] RETURN TO THE ESTATE"
	var pipe_hint := Pipe.use_train(game,game._state(),use)
	if not pipe_hint.is_empty():
		return pipe_hint
	if p.z>=0:
		var sleeper_hint := Sleeper.interact(game,use)
		if not sleeper_hint.is_empty():
			return sleeper_hint
		return Heat.interact(game,use)
	var hint := Chapel.interact(game,use) if p.z < -30 else Freight.interact(game,use)
	if hint.is_empty():
		hint = Heat.interact(game,use)
	if use:
		_sync(game,game._state(),game.level_root.get_meta("iron"))
	return hint


static func guide(game,st: Dictionary) -> Dictionary:
	if st.engine_stopped:
		if not game.level_states.get("ch14_flesh",{}).get("core_done",false):
			var cold: bool = st.engine_choice!="ride" and not st.pipe_primed
			return {"text":"PRIME THE COLD FEED PIPE" if cold else "DESCEND THROUGH THE FEED PIPE","target":Pipe.HATCH}
		return {"text":"RETURN THROUGH THE REAR MIRROR","target":RETURN}
	if st.freight_done:
		return Chapel.guide(st)
	if game.player.position.z > 0:
		return {"text":"REACH THE BOILER  •  FORWARD","target":Vector3(0,0,-5)}
	return Freight.guide(st)


static func status(st: Dictionary) -> String:
	if st.engine_stopped:
		return "HOARFROST HALT"
	if st.engine_done:
		return "BRAKING"
	return "STEAM UP" if st.freight_done else "LOW PRESSURE"
