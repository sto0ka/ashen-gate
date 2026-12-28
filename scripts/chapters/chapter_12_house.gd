extends RefCounted
## Both hours occupy the same space. A shift never moves the player's camera.
const L = preload("res://scripts/level_builder.gd")
const Court = preload("res://scripts/chapters/house_court.gd")
const Keepsake = preload("res://scripts/chapters/house_keepsake.gd")
const TrialCut = preload("res://scripts/chapters/house_trial_cut.gd")
const IlseRoots = preload("res://scripts/depth/ilse_roots.gd")
const PARTS := {
	"vista":preload("res://scripts/chapters/house_vista.gd"),
	"workshop":preload("res://scripts/chapters/house_workshop.gd"),
	"garden":preload("res://scripts/chapters/house_garden.gd"),
	"testimony":preload("res://scripts/chapters/house_testimony.gd"),
}
const LABELS := {"workshop_done":"The brass escapement","garden_done":"The living key","house_done":"The House of Yesterday"}
const ARRIVAL := Vector3(0,.08,38)
const TRAIN := Vector3(7,0,42)
const NORTH := Vector3(0,0,-15.5)


static func default_state() -> Dictionary:
	return {"yesterday":false,"workshop_done":false,"garden_done":false,"house_done":false,
		"house_choice":"","house_keepsake":false,"house_arrived":false,
		"trial_cut":false,"trial_read":false,"ilse_heard":false,"ilse_knocked":false}


static func build(game, st: Dictionary):
	var root: Node3D = game.level_root
	var rt := {"cooldown":0.0,"elapsed":0.0}
	root.set_meta("house",rt)
	Court.build(game,rt)
	rt.train = Court.mirror(game,TRAIN+Vector3.BACK*.58,"IRON LINE",PI)
	var platform := Marker3D.new()
	root.add_child(platform)
	platform.position = Vector3(7,.08,38)
	game.story_director.register_arrival("from_iron",platform)
	var train := L.add_transition_zone(root,Transform3D(Basis(),TRAIN+Vector3.UP*1.6),Vector3(2.8,3.2,.45),"to_iron")
	game.story_director.register_transition(train,train.get_meta("aperture"),{
		"id":"to_iron","destination":"ch13_iron","label":"THE IRON PILGRIMAGE",
		"arrival_id":"from_house","safe_return_id":"from_iron","direction_local":Vector3.BACK,
		"hears_out":true,"is_open":func():return st.house_done})
	Keepsake.build(game,rt,st)
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = ARRIVAL
	game.story_director.register_arrival("from_cathedral",marker)
	var exit := L.add_transition_zone(root,Transform3D(Basis(),Vector3(0,1.6,42)),Vector3(2.8,3.2,.45),"to_merrow")
	game.story_director.register_transition(exit,exit.get_meta("aperture"),{
		"id":"to_merrow","destination":"ch11_cathedral","label":"THE DROWNED CATHEDRAL",
		"arrival_id":"from_house","safe_return_id":"from_cathedral","direction_local":Vector3.BACK})
	for part in PARTS.values():
		part.build(game,root,st)
	TrialCut.build(game,root,st)
	IlseRoots.build(game,root,st)
	preload("res://scripts/chapters/house_dressing.gd").build(game,root,rt.past,rt.ash)
	for flag in LABELS:
		rt[flag] = st[flag]
	_apply_hour(game,st,rt)
	_sync(game,st,rt)


static func _ready_gate(st: Dictionary) -> bool:
	return st.workshop_done and st.garden_done


static func _sync(game,st: Dictionary,rt: Dictionary):
	rt.train.visible = st.house_done
	var unlocked := _ready_gate(st)
	rt.inner.position.y = 10 if unlocked else 3
	rt.inner.collision_layer = 0 if unlocked else L.LAYER_WORLD
	rt.inner.visible = not unlocked
	rt.board.text = "THE MASTER'S ROOMS" if unlocked else ("NEEDS THE LIVING KEY" if st.workshop_done else ("NEEDS THE ESCAPEMENT" if st.garden_done else "ESCAPEMENT  +  LIVING KEY"))
	for flag in LABELS:
		if st[flag] and not rt[flag]:
			rt[flag] = true
			game._objective()
			game._on_checkpoint_reached(flag,LABELS[flag])


static func _apply_hour(game, st: Dictionary, rt: Dictionary):
	var past: bool = st.yesterday
	rt.past.visible = past
	rt.ash.visible = not past
	rt.entrance.collision_layer = 0 if past else L.LAYER_WORLD
	rt.entrance.visible = not past
	rt.hour.rotation.z = -2.15 if past else -3.52
	rt.minute.rotation.z = -.3 if past else 1.2
	Keepsake.pose(rt,st,0)
	var env: Environment = game.world_env
	env.fog_light_color = Color("d98059") if past else Color("435777")
	env.fog_density = .007 if past else .009
	env.volumetric_fog_albedo = Color("e9a068") if past else Color("446081")
	env.volumetric_fog_density = .0035
	env.ambient_light_color = Color("ffddac") if past else Color("a9cdec")
	env.ambient_light_energy = .69 if past else .70
	var sun: DirectionalLight3D = game.get_node("Moonlight")
	sun.light_color = Color("ffc187") if past else Color("93bbff")
	sun.light_energy = 1.12 if past else .63
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("zenith",Color("553556") if past else Color("0c193a"))
	sky.set_shader_parameter("horizon",Color("ffac68") if past else Color("545781"))
	sky.set_shader_parameter("moon_strength",.08 if past else 1.1)


static func shift(game) -> bool:
	if game.chapter_id!="ch12_house" or game.hp<=0 or game.story_director.is_transitioning():
		return false
	var st: Dictionary = game._state()
	var rt: Dictionary = game.level_root.get_meta("house")
	if rt.cooldown>0:
		return false
	if is_instance_valid(game.held_body) or is_instance_valid(game.grasp.charge):
		game._message("SET YOUR BURDEN DOWN BEFORE TURNING THE HOUR",1.6)
		return false
	var p: Vector3 = game.player.position
	if st.yesterday and absf(p.z-Court.GATE.z)<.95 and absf(p.x)<3.6:
		game._message("STEP CLEAR OF THE GRILLE",1.5)
		return false
	# The outgoing surface must not vanish under a passenger. The two
	# permanent landings are the safe points to change the bridge.
	if (st.yesterday and p.y>3.65 and p.x>44 and absf(p.z)<3.2) or (
			not st.yesterday and p.y>.5 and 32<p.x and p.x<44.1 and absf(p.z-7.6)<1.85):
		game._message("REACH THE STONE LANDING BEFORE SHIFTING",1.6)
		return false
	for part in PARTS.values():
		if part.has_method("can_shift") and not part.can_shift(game,st):
			game._message("NO FOOTHOLD IN THE OTHER HOUR  •  STEP CLEAR",1.6)
			return false
	st.yesterday = not st.yesterday
	rt.cooldown = .36
	_apply_hour(game,st,rt)
	for part in PARTS.values():
		if part.has_method("set_era"):
			part.set_era(game,st)
	TrialCut.set_era(game,st)
	IlseRoots.set_era(game,st)
	game._sound("key_turn",.88)
	game._sound_at("bell",p+Vector3.UP*2,1.3 if st.yesterday else .72)
	game._message("YESTERDAY  •  BEFORE THE FIRE" if st.yesterday else "TODAY  •  AFTER THE FIRE",1.65)
	game._objective()
	return true


static func step(game,st: Dictionary,delta: float):
	var rt: Dictionary = game.level_root.get_meta("house")
	rt.cooldown = maxf(0,rt.cooldown-delta)
	rt.elapsed += delta
	if not st.house_arrived and not game.story_director.is_transitioning():
		PARTS.testimony.arrival(game,st)
	if st.yesterday:
		rt.minute.rotation.z = -.3-floorf(rt.elapsed)*TAU/60.
		rt.hour.rotation.z = -2.15-rt.elapsed*TAU/720.
	Keepsake.step(game,rt,st,delta)
	for part in PARTS.values():
		part.step(game,st,delta)
	TrialCut.step(game,st,delta)
	IlseRoots.step(game,st,delta)
	_sync(game,st,rt)


static func _wing(p: Vector3) -> String:
	if p.z < -16 and absf(p.x)<=14:
		return "testimony"
	if absf(p.z)<=16 and absf(p.x)>14:
		return "garden" if p.x>0 else "workshop"
	return ""


static func interact(game, use := false) -> String:
	var p: Vector3 = game.player.position
	var st: Dictionary = game._state()
	if st.house_done and p.distance_to(TRAIN)<2.35:
		if game.story_director.must_wait("to_iron"):
			return "THE IRON LINE  •  LET THEM FINISH"
		if use:
			game.story_director.request_transition("to_iron")
		return "[ E ] BOARD THE IRON LINE"
	if p.distance_to(Court.RETURN)<2.35:
		if use:
			game.story_director.request_transition("to_merrow")
		return "[ E ] RETURN TO MERROW"
	if absf(p.z-23)<2.7 and absf(p.x)<3.4 and not st.yesterday:
		if use:
			shift(game)
		return "[ E ] TURN BACK THE HOUR  •  [ T ] ANYWHERE"
	if not _ready_gate(st) and p.distance_to(NORTH)<2.75:
		return game.level_root.get_meta("house").board.text
	var hint := Keepsake.interact(game,st,use)
	if not hint.is_empty():
		return hint
	var wing := _wing(p)
	if PARTS.has(wing):
		var prompt: String = PARTS[wing].interact(game,use)
		if use:
			_sync(game,st,game.level_root.get_meta("house"))
		if not prompt.is_empty():
			return prompt
	var root_hint := IlseRoots.interact(game,use)
	if not root_hint.is_empty():
		return root_hint
	return TrialCut.interact(game,use)


static func guide(game,st: Dictionary) -> Dictionary:
	var p: Vector3 = game.player.position
	var wing := _wing(p)
	if st.house_done:
		if p.z < -38. and not st.yesterday:
			return {"text":"[ T ] CLEAR THE STUDY DOOR","target":Vector3(0,0,-40)}
		if p.z< -16:
			return {"text":"RETURN THROUGH THE COURT","target":NORTH}
		if p.z<23 and not st.yesterday:
			return {"text":"[ T ] OPEN THE DRIVE IN YESTERDAY","target":Court.GATE}
		if not game.level_states.get("ch13_iron",{}).get("engine_done",false):
			return {"text":"BOARD THE IRON LINE  •  SOUTH DRIVE","target":TRAIN}
		return {"text":"RETURN TO MERROW  •  SOUTH MIRROR","target":Court.RETURN}
	if p.z>23:
		return {"text":"CROSS THE DRIVE" if st.yesterday else "[ T ] ENTER YESTERDAY","target":Court.GATE}
	if wing=="garden" and st.get("garden_planted",false):
		var garden = PARTS.garden
		if st.garden_done and p.y>3.9 and p.z < -3 and not st.garden_shortcut:
			return {"text":"UNBAR THE RETURN STAIR","target":garden.SHORTCUT_POS}
		if not st.garden_done:
			if p.y<3.9 and st.yesterday:
				return {"text":"[ T ] FIND THE GROWN IRONWOOD","target":garden.TREE_BASE_POS}
			if p.y>=3.9 and p.x>=44.1 and not st.yesterday:
				return {"text":"[ T ] RESTORE THE GALLERY BRIDGE","target":garden.SE_LANDING_POS}
	if wing in ["workshop","garden"] and st[wing+"_done"]:
		return {"text":"RETURN TO THE CLOCK COURT","target":Vector3(signf(p.x)*13,0,0)}
	if PARTS.has(wing):
		return PARTS[wing].guide(st)
	if _ready_gate(st):
		return {"text":"ENTER THE MASTER'S ROOMS","target":NORTH}
	if st.workshop_done or (p.x>3 and not st.garden_done):
		return {"text":"LIVING KEY  •  EAST CONSERVATORY","target":Vector3(15,0,0)}
	return {"text":"ESCAPEMENT  •  WEST WORKSHOP","target":Vector3(-15,0,0)}


static func status(st: Dictionary) -> String:
	return ("YESTERDAY" if st.yesterday else "TODAY")+"   [ T ]   •   "+str(int(st.garden_done)+int(st.workshop_done))+"/2"
