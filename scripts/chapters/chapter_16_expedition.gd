extends RefCounted
const Mile = preload("res://scripts/chapters/briar_road.gd")
const Road = preload("res://scripts/chapters/expedition_road.gd")
const Basin = preload("res://scripts/chapters/expedition_basin.gd")
const Shift = preload("res://scripts/chapters/expedition_shift.gd")
const Palm = preload("res://scripts/chapters/expedition_palm.gd")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const C = preload("res://scripts/chapters/house_court.gd")
const Cast = preload("res://scripts/cast.gd")
const Rig = preload("res://scripts/meshes_3d.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const IlseRoots = preload("res://scripts/depth/ilse_roots.gd")
const FieldSound = preload("res://scripts/physics_sandbox.gd")
const COOK := Vector3(6.5,0,26.4)
const LOG := Vector3(-2,0,27)
const LENS := Vector3(-22,3.2,16)
const HORNS := [Vector3(-16,0,1),Vector3(20,0,1),Vector3(0,0,-16)]
const NAMES := ["ROOT","RAIN","SUN"]
const ORDER := [1,0,2]
const GUIDE := Vector3(2,0,-35)
const CHOICES := [Vector3(-6,0,-50),Vector3(6,0,-50)]
const SECRET := Vector3(-23,0,17)


static func default_state() -> Dictionary:
	return {"glass_call":"","decoded":false,"notes":0,"alarm":false,"rescued":false,
		"expedition_done":false,"cook_splinted":false,"signal_choice":"","campfire":false,"cycle":0.0,
		"shift_crew":"","boot_x":18.0,"boot_to":18.0,
		"palm_line":0.0,"palm_route":"","ilse_heard":false,"ilse_knocked":false}


static func _post(root: Node3D,p: Vector3,m: Dictionary,title: String):
	L.cylinder(root,"pedestal",p+Vector3.UP*.58,.49,1.16,m.stone,true,8)
	S._ring(root,p+Vector3.UP*1.12,.51,m.brass,.067)
	Signs.board(S.sign_at(root,p+Vector3(0,2.67,-.53),title,0,.005),0,m,{"mat":m.iron,"post":2.67,"glow":true})
	C._lamp(root,p+Vector3.UP*1.88,Color("eda158"),5)


static func build(game,st: Dictionary):
	var root: Node3D = game.level_root
	var rt := {"time":0.,"strings":-1.,"previous_radius":-1.,"exposed":false,"armed":-1,"timeout":0.,"heads":[],"labels":[],
		"gates_rising":false,"gates_stopped":false}
	root.set_meta("expedition",rt)
	st.notes = clampi(int(st.notes),0,3)
	st.cycle = fposmod(float(st.cycle),12.)
	if st.expedition_done or st.rescued:
		st.notes = 3
	if st.expedition_done:
		st.rescued = true
	var env: Environment = game.world_env
	env.fog_density = .009
	env.volumetric_fog_density = .005
	env.fog_light_color = Color("615376")
	env.volumetric_fog_albedo = Color("945868")
	env.ambient_light_color = Color("c3afda")
	env.ambient_light_energy = .85
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("horizon",Color("ffa568"))
	sky.set_shader_parameter("zenith",Color("231638"))
	if not st.expedition_done:
		game._story_event("expedition_arrival","BLACK GROUND","Past the last gate the snow stops. The ground is black and warm, and the trees grow like glass. The second column's camp still stands, with the field book on its post. Nobody came out to ask who I was.")
	Basin.build(game,root,rt)
	Mile.build(game,false)
	for side in [-1,1]:
		C._lamp(root,Mile.MILE+Vector3(side*2,3.8,.48),Color("ffae52"),4.5)
	Road.build(game,true)
	var m: Dictionary = rt.m
	_post(root,LOG,m,"COLUMN II")
	L.box(root,"camp_book",LOG+Vector3.UP*1.21,Vector3(.72,.09,.58),m.timber,false)
	_post(root,LENS,m,"SURVEY LENS")
	S._ring(root,LENS+Vector3.UP*1.75,.55,m.pale,.07).rotation.x=PI/2
	for i in 3:
		var p: Vector3 = HORNS[i]
		L.cylinder(root,"pedestal",p+Vector3.UP*.58,.49,1.16,m.stone,true,8)
		S._ring(root,p+Vector3.UP*1.12,.51,m.brass,.067)
		Signs.board(S.sign_at(root,p+Vector3(0,0.72,0.55),NAMES[i],0,.0045),0.0,m,{"mat":m.iron})
		C._lamp(root,p+Vector3.UP*1.88,Color("eda158"),5)
		var head := L.cone(root,"resonator",p+Vector3.UP*1.58,.18,.68,.84,m.brass,12)
		rt.heads.append(head)
		var status_lbl := S.sign_at(root,p+Vector3(0,2.95,-0.58),"",0,.007)
		Signs.board(status_lbl,0.0,m,{"mat":m.iron,"post":2.95,"room":"SINGING"})
		rt.labels.append(status_lbl)
		for j in i+1:
			L.cylinder(root,"reed",p+Vector3(.28*j-.3,2.2+.15*j,-.9),.095,4.4+.3*j,m.pale,false)
	rt.front = S._ring(root,Vector3(0,.13,1),1.,m.sun,.005)
	rt.scout = Rig.build_npc_rig("first_surveyor",game.mats)
	root.add_child(rt.scout)
	rt.scout.position = GUIDE
	_post(root,CHOICES[0],m,"ROAD HOME")
	_post(root,CHOICES[1],m,"BURN THE MAP")
	for i in 2:
		S._ring(root,CHOICES[i]+Vector3.UP*1.72,.52,m.sun if i else m.pale,.08).rotation.x=PI/2
	# An abandoned traveller's instrument, tucked beneath the stairs.
	L.cylinder(root,"skin",SECRET+Vector3.UP*.15,.41,.3,m.timber,false,16)
	S._ring(root,SECRET+Vector3.UP*.31,.38,m.brass,.04)
	L.box(root,"neck",SECRET+Vector3(.85,.26,0),Vector3(1.22,.12,.18),m.dark,false)
	for j in 5:
		L.box(root,"wire",SECRET+Vector3(.7,.33,.024*j-.05),Vector3(1.41,.01,.007),m.brass,false)
	preload("res://scripts/chapters/told_things.gd").last_camp(root,SECRET,m)
	C._lamp(root,SECRET+Vector3(0,.9,.8),Color("a9c0d6"),3)
	for side in [-1,1]:
		game._pickup(Vector3(side*4,.6,24),"mana" if side==1 else "flask","column_supply_"+str(side))
		game._enemy(Vector3(side*13,.1,6),false,"basin_hunter_"+str(side),false,"stalker")
	Basin.build_bed(game,st,rt,HORNS)
	if st.alarm:
		_reinforce(game)
	_pose(st,rt,0.)
	if st.notes==3:
		rt.gates_rising = true
		rt.gates_stopped = true
	Shift.build(game,st,rt,HORNS[1])
	Palm.build(game,root,st)
	IlseRoots.build(game,root,st)


static func _reinforce(game):
	for side in [-1,1]:
		game._enemy(Vector3(side*11,.1,-18),false,"glass_echo_"+str(side),false,"shrieker")


static func _pose(st: Dictionary,rt: Dictionary,delta: float):
	for i in 2:
		var gate: StaticBody3D = rt.gates[i]
		gate.position.y = move_toward(gate.position.y,15. if st.notes==3 else 4.9,delta*8 if delta>0 else 20.)
		gate.collision_layer = 0 if gate.position.y>9. else L.LAYER_WORLD
	for i in 4:
		rt.orbits[i].rotation.y = sin(rt.time*.24+i*.8)*(.8 if not st.expedition_done else .15)
	for i in 3:
		var lit := ORDER.find(i)<int(st.notes)
		var now: bool = st.decoded and st.notes<3 and ORDER[st.notes]==i
		rt.heads[i].position.y = 1.6+(.36 if lit else .05*sin(rt.time*3))
		rt.labels[i].text = "SINGING" if lit else ("ANSWER" if now else "")
		rt.labels[i].visible = lit or now
	rt.front.visible = st.notes<3 and st.cycle>=8.
	rt.marl.set_shader_parameter("radius",float(st.cycle-8.)*7 if rt.front.visible else -10.)
	rt.marl.set_shader_parameter("answer",1. if st.signal_choice=="road" else 0.)
	for orbit in rt.orbits:
		orbit.visible = st.signal_choice!="walk"
	rt.front.scale = Vector3.ONE*(.4+7.*(maxf(8.,st.cycle)-8.))
	rt.scout.visible = st.notes==3
	Rig.animate_npc_rig(rt.scout,rt.time,rt.timeout>0)
	if st.expedition_done and not rt.has("cook"):
		_camp(rt,st)


static func _camp(rt: Dictionary,st: Dictionary):
	var root: Node3D = rt.scout.get_parent()
	var m: Dictionary = rt.m
	Cast.paint(root,"traveller_a",1.81).position = Vector3(9.75,0,26.46)
	Cast.paint(root,"straggler_b",1.65).position = Vector3(8.55,0,25.96)
	C._lamp(root,Vector3(8.16,.86,25.74),Color("ffbf76"),4).light_energy = .85
	var pot := L.cone(root,"cookpot",COOK+Vector3(1,.16,-.32),.21,.28,.32,m.iron,16)
	S._ring(pot,Vector3.UP*.17,.28,m.brass,.016)
	var broth := StandardMaterial3D.new()
	broth.albedo_color = Color("33231a")
	broth.roughness = .25
	L.cylinder(pot,"broth",Vector3.UP*.163,.263,.01,broth,false,16)
	L.cylinder(pot,"ladle",Vector3(.13,.33,0),.018,.45,m.timber).rotation.z = -.45
	var cook := Node3D.new()
	cook.name = "column_cook"
	root.add_child(cook)
	cook.position = COOK
	Cast.paint(cook,"patient_a",1.73)
	rt.cook = cook
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("6f604f")
	for x in [-.17,-.06]:
		L.box(cook,"splint",Vector3(x,.265,.068),Vector3(.033,.41,.035),m.timber,false)
	for y in [.15,.37]:
		L.box(cook,"band",Vector3(-.115,y,.093),Vector3(.16,.044,.012),cloth,false)
	rt.strip = L.box(cook,"strip",Vector3(-.18,.37,.11),Vector3(.04,.33,.012),cloth,false)
	rt.knot = L.box(cook,"knot",Vector3(-.11,.37,.112),Vector3(.054,.06,.038),cloth,false)
	rt.tying = -1.
	_wrap(rt,1. if st.get("cook_splinted",false) else 0.)


static func _wrap(rt: Dictionary,t: float):
	rt.strip.scale.y = 1.-.74*t
	rt.strip.rotation.z = lerpf(-.28,.8,t)
	rt.strip.position = Vector3(-.18+.07*t,.37,.11) - rt.strip.basis.y*.165
	rt.knot.visible = t>=1.


static func step(game,st: Dictionary,delta: float):
	var rt: Dictionary = game.level_root.get_meta("expedition")
	rt.time += delta
	rt.timeout = maxf(0.,rt.timeout-delta)
	# Leave the last two parts of the campfire chord hanging in the air.
	if rt.strings>=0:
		var before: float = rt.strings
		rt.strings += delta
		if before<.32 and rt.strings>=.32:
			game._sound_at("vo_chime_echo",SECRET,1.25)
		if rt.strings>=.72:
			game._sound_at("vo_chime_echo",SECRET,1.5)
			rt.strings = -1.
	var old := float(st.cycle)
	st.cycle = fposmod(old+delta,12.)
	if st.notes<3 and old<8 and st.cycle>=8:
		game._sound_at("resonance_wave",Vector3(0,1,1),.65)
	# The returning sound gives away moving characters on the basin floor.
	var p: Vector3 = game.player.position
	var radius := Vector2(p.x,p.z-1).length()
	var offset: float = radius-(st.cycle-8.)*7
	if old>st.cycle:
		rt.exposed = false
	if st.notes<3 and p.y<1.5 and absf(p.z)<21 and st.cycle>=8 and not rt.exposed:
		if (rt.previous_radius>=0 or old<8. or rt.time==delta) and offset<=0 and Vector2(game.player.velocity.x,game.player.velocity.z).length()>2:
			FieldSound.emit_noise(game.noise_events,p,28.,2.6)
			rt.exposed = true
			game._message("THE GLASS REPEATS YOUR FOOTSTEPS",1.8)
	rt.previous_radius = offset
	_pose(st,rt,delta)
	var gate: StaticBody3D = rt.gates[0]
	if st.notes==3 and not bool(rt.gates_rising) and gate.position.y>4.9:
		rt.gates_rising = true
		game._sound_at("gate_grind",Vector3(0,5.,-24.),.9)
	if bool(rt.gates_rising) and not bool(rt.gates_stopped) and gate.position.y>=14.9:
		rt.gates_stopped = true
		game._sound_at("iron_release",Vector3(0,15.,-24.),.75)
	Basin.step_bed(game,st,rt,delta)
	Shift.step(game,st,rt,delta)
	Palm.step(game,st,delta)
	IlseRoots.step(game,st,delta)
	if st.expedition_done:
		var way := p-COOK
		rt.cook.rotation.y = atan2(way.x,way.z)
		if rt.tying>=0:
			if not game.unpick_held or game.hp<=0 or way.length()>=1.8:
				rt.tying = -1.
				_wrap(rt,0.)
				return
			rt.tying = minf(1.,rt.tying+delta)
			_wrap(rt,rt.tying)
			if rt.tying>=1.:
				rt.tying = -1.
				st.cook_splinted = true
				game.narrative.say("THE COOK","That'll hold. How many am I feeding?",3.4,Color("ffda98"))
				for page in game.journal_entries:
					if page.id=="signal_end":
						page.body += " I tied the cook's splint with a strip of his apron."


static func _save(game,id: String,title: String):
	game._objective()
	game._on_checkpoint_reached(id,title)


static func interact(game,use := false) -> String:
	var mile := Mile.interact(game,use,false)
	if mile != "":
		return mile
	var road := Road.interact(game,use,true)
	if road!="":
		return road
	var palm := Palm.interact(game,use)
	if palm!="":
		return palm
	var st: Dictionary = game._state()
	var rt: Dictionary = game.level_root.get_meta("expedition")
	var p: Vector3 = game.player.position
	var shift := Shift.interact(game,st,rt,use)
	if shift!="":
		return shift
	if p.distance_to(LOG)<2.3:
		if use:
			var torn: bool = game.level_states.get("ch15_watch",{}).get("verdict_choice","")=="seal"
			var entry := "My order lies here in two halves. The captain took volunteers north." if torn else "The prison cart is empty. Forty-two neighbours spoke for Orla. Nobody spoke for the men in these chains."
			game._sound("page", 1.0, -17.0)
			game._story_event("column_log","WARM SNOW",entry+" The first column marked three horns. A second tap draws the hunters. Clear the ring before the glass comes up. Their last note reads: What falls from the sky feeds what sleeps underfoot. Then dawn. The lens above the west stair can read their marks.","WHEN THE RING REACHES YOU, STAND STILL")
			game._message("RAIN FEEDS THE ROOT BEFORE SUNRISE",5.)
		return "[ E ] READ THE CAPTAIN'S FIELD BOOK"
	if p.distance_to(SECRET)<1.65:
		if use:
			st.campfire = true
			rt.strings = 0.
			game._sound_at("vo_chime_echo",SECRET,1.)
			game._story_event("last_camper","TWENTY-TWO MINUTES","Five strings beside a cold fire. A little dial counts down from twenty-two. Someone has carved a different sky into the wood every time it runs out.","SECRET  •  THE LAST CAMPER")
		return "[ E ] PLUCK THE TRAVELLER'S STRINGS"
	if p.distance_to(LENS)<2.1:
		if use:
			st.decoded = true
			game._message("RAIN  •  ROOT  •  SUN     FOLLOW THE ANSWERING HORN",5.)
			game._sound("key_turn")
		return "[ E ] FOCUS THE SURVEY LENS"
	for i in 3:
		if p.distance_to(HORNS[i])>2.35:
			continue
		if st.notes==3:
			return "THE CITY IS LISTENING"
		# A solved pipe can lure hunters while the player slips past.
		if ORDER.find(i)<int(st.notes):
			if use:
				game._sound_at("bell",HORNS[i],.65+i*.2)
				Basin.decoy(game,st,rt,HORNS[i],NAMES[i])
			return "[ E ] RING "+NAMES[i]+" AS A DECOY"
		if use:
			if i==ORDER[st.notes]:
				st.notes += 1
				game._sound_at("bell",HORNS[i],.65+i*.2)
				if st.notes==3:
					Shift.finish(st,rt)
					rt.gates_rising = true
					game._sound_at("gate_grind",Vector3(0,5.,-24.),.9)
					game._story_event("first_column","THE FOURTH INTERVAL","A fourth voice comes through the stone. It takes a breath before each note. A woman on the other side has been answering us all this time.","THE LISTENING WALL OPENS")
					_save(game,"wall_open","The Listening Wall")
			else:
				var held: bool = st.shift_crew=="clerks" and st.notes>0
				if not held:
					st.notes = 0
				if not st.alarm:
					st.alarm = true
					_reinforce(game)
				game._sound_at("bell",HORNS[i],.5)
				if held:
					game._refuse("DISCORD  •  THE CLERKS HOLD RAIN  •  THE HUNTERS HEARD",3.)
				else:
					game._refuse("DISCORD  •  NOW ANSWER "+NAMES[ORDER[st.notes]] if st.decoded else "DISCORD  •  TRY THE WEST LENS",3.)
			game._objective()
		return "[ E ] SOUND "+NAMES[i]
	var root_hint := IlseRoots.interact(game,use)
	if not root_hint.is_empty():
		return root_hint
	if st.notes!=3:
		return ""
	var palm_moved: bool = st.expedition_done and (float(st.get("palm_line",0.0))>0.001 or str(st.get("palm_route",""))!="")
	if not palm_moved and p.distance_to(GUIDE)<2.4:
		if use and not st.rescued:
			st.rescued = true
			var tune: String = {"free": " She hums while she talks. It is the lullaby Orrin finished the night I cut the grafts. I had thought it ended with her.",
				"keep": " She hums while she talks. It is Orrin's lullaby, the one I sealed into a tree. Up here somebody can still get to the end of it."}.get(Remembrance.fact(game,"graft"),"")
			game._story_event("survey_eda","THE FIRST COLUMN","Eda, signal hand, first column. She holds out her palm. There is a street plan growing under her skin. The builders left no bones because they became the roads. The City wants to cut a road through Eda and the other survivors. The west horn can call the wagons and get them home tonight. The east can burn the map. Then they must walk."+tune,"EDA  •  Ask us before you make us into a road.")
		return "EDA  •  THE HORNS ARE YOURS" if st.rescued else "[ E ] LISTEN TO EDA"
	for i in 2:
		if p.distance_to(CHOICES[i])>2.35:
			continue
		if st.expedition_done:
			return "THE SIGNAL HAS GONE"
		if not st.rescued:
			return "HEAR THE SIGNAL HAND FIRST"
		var confirm: bool = rt.armed==i and rt.timeout>0
		var choice := "CALL THE WAGONS" if i==0 else "BURN THE MAP"
		# The second press counts from the end of her answer.
		if confirm and game.narrative.is_speaking():
			rt.timeout = 4.
			return "EDA IS SPEAKING  •  "+choice
		if use:
			if confirm:
				st.signal_choice = "road" if i==0 else "walk"
				st.expedition_done = true
				_pose(st,rt,0.)
				Palm.step(game,st,0.)
				var ending := "The wagons came at dusk. We brought everyone back. By morning the survey office had copied the lines from Eda's hands. Orders for a fort went out at noon." if i==0 else "I burned the bearings. Eda made me carry the cook's bad leg on my shoulder for the first mile. She laughed when I gestured at the fork. South, she said. Just south."
				ending += Palm.ending_note(st,i)
				game._story_event("signal_end","THE LONG WAY",ending+" At the last mile marker a knight in a rusted crown was waiting. Grass grew through the links of his mail.","THE LAST MILE  •  NORTH ROAD OPEN")
				game._sound("iron_release")
				_save(game,"signal_end","The long way")
			else:
				rt.armed = i
				rt.timeout = 4.
				Palm.on_choice_armed(game,st,i)
		return "[ E ] "+("CONFIRM  •  " if confirm else "")+choice
	if st.expedition_done and not st.get("cook_splinted",false) and p.distance_to(COOK)<1.8:
		if use:
			rt.tying = 0.
		return "[ HOLD E ] TIE THE COOK'S SPLINT"
	return ""


static func guide(game,st: Dictionary) -> Dictionary:
	if st.expedition_done:
		return {"text":"CROSS THE LAST MILE  •  NORTH","target":Mile.MILE}
	if st.notes==3:
		if not st.rescued:
			return {"text":"FIND THE FIRST COLUMN","target":GUIDE}
		return {"text":"TWO SIGNAL POSTS  •  CHOOSE ONE","target":Vector3(0,0,-50)}
	if st.decoded:
		return {"text":"ANSWER "+NAMES[ORDER[st.notes]],"target":HORNS[ORDER[st.notes]]}
	if not "column_log" in game.story_flags and st.notes==0:
		return {"text":"READ THE SECOND COLUMN'S LOG","target":LOG}
	return {"text":"SURVEY LENS  •  LEARN THE HORN ORDER","target":LENS}


static func status(st: Dictionary) -> String:
	if st.notes==3:
		return "THE WALL  •  OPEN"
	return "HORNS  "+str(st.notes)+"/3  •  "+("STAND STILL  %d" % ceili(12.-st.cycle) if st.cycle>=8 else "LISTEN  %d" % ceili(8.-st.cycle))
