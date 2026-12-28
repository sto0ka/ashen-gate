extends RefCounted
## Toll Street. Three ways across the cordon, each passable in both directions.
const Windows = preload("res://scripts/chapters/watch_windows.gd")
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const C = preload("res://scripts/chapters/house_court.gd")
const Rigs = preload("res://scripts/meshes_3d.gd")
const GUARD := Vector3(2.42,0,17.9)
const BAR := Vector3(-6.6,0,25.3)
const GEM := Vector3(-11,-3.2,16)
const SAFE := Vector3(10,4,17)
const NORTH := Vector3(0,0,-15.6)
const CODE := "0451"


static func default_state() -> Dictionary:
	return {"crossed":false,"toll_method":"","watch_writ":false,"watch_gem":false,
		"watch_specs":false,"watch_code":"","watch_bill":false,"toll_met":false}


static func build(game,root: Node3D,st: Dictionary):
	var m: Dictionary = game.mats
	var lit: Material = game._material(Color("ffb449"),true)
	var rt := {"gate_y":0.,"lamps":[],"mantles":[],"confirm":0.,"time":0.}
	root.set_meta("watch_square",rt)
	if not CODE.begins_with(str(st.watch_code)):
		st.watch_code = ""
	# Two open stairwells cut the pavement on the west side.
	L.slab(root,"street",Rect2(-8,-16,20,54),0,m.floor)
	for span in [Vector2(-16,5),Vector2(11,22),Vector2(28,38)]:
		L.slab(root,"west_paving",Rect2(-12,span.x,4,span.y-span.x),0,m.floor)
	L.slab(root,"storm_bed",Rect2(-12,5,4,23),-3.2,m.basalt)
	for x in [-11.85,-8.15]:
		L.box(root,"culvert_side",Vector3(x,-1.85,16.5),Vector3(.3,3.66,23),m.stone)
	for z in [5.1,27.9]:
		L.box(root,"end",Vector3(-10,-1.95,z),Vector3(4,3.5,.2),m.stone)
	L.staircase(root,"taproom_steps",Vector3(-10,0,27.9),Vector3(-10,-3.2,22),3.68,m.dark,m.copper)
	L.staircase(root,"drain_steps",Vector3(-10,-3.2,11),Vector3(-10,0,5.1),3.68,m.dark,m.copper)
	for z in [12,15,18,21]:
		L.cylinder(root,"sewer_main",Vector3(-11.32,-1.2,z),.34,3.,m.copper,false).rotation.x=PI/2
		S._ring(root,Vector3(-11.32,-1.2,z),.36,m.brass,.048).rotation.x=PI/2
	L.box(root,"runoff",Vector3(-9.1,-3.19,16.5),Vector3(.87,.018,11),m.copper,false)
	C._lamp(root,Vector3(-10,-1.45,15.9),Color("639bbb"),6)
	# A public arch, a raised adjoining roof walk and two continuous boundary walls.
	for side in [-1,1]:
		L.box(root,"terrace",Vector3(side*11.85,5,-9.75),Vector3(.3,10,12.5),m.basalt)
		L.box(root,"terrace",Vector3(side*11.85,4.6,20.75),Vector3(.3,9.2,34.5),m.basalt)
		L.box(root,"court",Vector3(side*7.73,6,-15.8),Vector3(8.5,12,.4),m.stone)
		L.box(root,"barricade",Vector3(side*7,1.88,15.5),Vector3(10,3.76,.55),m.stone)
		for z in [-13,-8,6,11,18,23,28,33,36]:
			var base := Vector3(side*11.6,0,z)
			L.cylinder(root,"downpipe",base+Vector3.UP*4.6,.13,9.2,m.copper,false)
			for y in [5.8,8.2]:
				var p := base+Vector3(-side*.1,y,1.05)
				L.box(root,"window",p,Vector3(.13,1.55,1.45),m.dark,false)
				for i in [-1,1]:
					L.box(root,"pane",p+Vector3(-side*.08,0,i*.33),Vector3(.06,1.28,.53),lit if (z+i*side)%3 else m.copper,false)
				L.box(root,"sill",p-Vector3.UP*.82,Vector3(.6,.12,1.88),m.stone,false)
		for z in [-11,6,21,31]:
			var foot := Vector3(side*4.25,0,z)
			L.cylinder(root,"standard",foot+Vector3.UP*1.75,.094,3.5,m.iron,true)
			for h in [.3,3.3,4.27]:
				L.cylinder(root,"lamp_crown",foot+Vector3.UP*h,.32,.21,m.brass,false,8)
			rt.mantles.append(L.cylinder(root,"gas",foot+Vector3.UP*3.78,.24,.82,lit,false,8))
			rt.lamps.append(C._lamp(root,foot+Vector3.UP*3.75,Color("ffbd78"),8))
		for z in range(-12,34,4):
			L.box(root,"tram_rail",Vector3(side*1.19,.013,z),Vector3(.087,.023,4),m.copper,false)
		for z in [-13,14]:
			L.cylinder(root,"column",Vector3(side*3.9,3,z),.36,6,m.dark,true,10)
			for h in [.25,5.8]:
				L.cylinder(root,"capital",Vector3(side*3.9,h,z),.58,.44,m.brass,false,10)
		var x: float = side*8.3
		L.box(root,"district",Vector3(x,4.3,0),Vector3(.24,1,7.4),m.dark,false)
		S.sign_at(root,Vector3(x-side*.14,4.3,0),"LAMPLIGHTERS" if side<0 else "CURFEW ARSENAL",-side*PI/2,.009)
		for z in [-3.35,3.35]:
			L.cylinder(root,"arch",Vector3(x,2,z),.16,4,m.copper,false)
	L.box(root,"south",Vector3(0,5,37.85),Vector3(23.96,10,.3),m.stone)
	L.box(root,"lintel",Vector3(0,6,14),Vector3(8.8,.52,1.15),m.iron,false)
	L.box(root,"lintel",Vector3(0,6,-13),Vector3(8.8,.52,1.15),m.iron,false)
	S.sign_at(root,Vector3(0,6,14.6),"TOLL STREET   •   CURFEW",0,.007)
	S.sign_at(root,Vector3(0,6,-12.4),"TRIBUNAL",0,.009)
	rt.north = L.box(root,"tribunal_gate",NORTH+Vector3.UP*3,Vector3(7,6,.44),m.timber)
	rt.notice = S.sign_at(root,Vector3(0,2.4,-15.33),"",0,.006)
	C._lamp(root,Vector3(0,3,-13),Color("e59b58"),7)
	rt.gate = L.box(root,"checkpoint",Vector3(0,1.86,15.5),Vector3(4,3.72,.3),m.iron)
	rt.notice_gate = S.sign_at(root,Vector3(0,2,15.69),"REPORT TO THE GUARD →",0,.006)
	rt.guard = Rigs.build_npc_rig("wounded_guard",m)
	root.add_child(rt.guard)
	rt.guard.position = GUARD
	L.box(root,"booth",GUARD+Vector3(1.32,1,0),Vector3(1,2,1.2),m.timber)
	# Roof route with accessible landings at both ends.
	L.staircase(root,"rooftop_south",Vector3(9,0,31),Vector3(9,4,22.13),3.25,m.dark,m.iron)
	L.slab(root,"roof",Rect2(6.5,10,5.5,12),4,m.basalt,.36)
	L.staircase(root,"rooftop_north",Vector3(9,4,9.87),Vector3(9,0,4.9),3.25,m.dark,m.iron)
	L.box(root,"roof_rail",Vector3(6.68,4.54,16),Vector3(.18,1.08,12),m.timber)
	L.box(root,"roof_hut",Vector3(10.83,5.5,19.9),Vector3(1.56,3,2),m.stone)
	C._lamp(root,Vector3(9,6,15),Color("78aaff"),7)
	# The Last Round. A bill, a borrowed uniform and an open cellar stair.
	L.box(root,"taproom_roof",Vector3(-8.4,4,26),Vector3(7.2,.4,12),m.timber)
	L.box(root,"bar",BAR+Vector3.UP*.5,Vector3(2.2,1,1),m.timber)
	for i in 5:
		L.cylinder(root,"cup",BAR+Vector3(-.8+i*.37,1.13,0),.1,.26,m.brass,false,10)
	L.box(root,"tap_sign",Vector3(-5,3.5,31.68),Vector3(3.85,.74,.25),m.timber,false)
	S.sign_at(root,Vector3(-5,3.5,31.84),"THE LAST ROUND",0,.006)
	C._lamp(root,Vector3(-7,2.8,26),Color("ff9550"),7)
	Windows.build(game,root,rt)
	_build_tributes(game,root,rt)
	step(game,st,0.)


static func _build_tributes(game,root: Node3D,rt: Dictionary):
	var m: Dictionary = game.mats
	for i in 4:
		S._ring(root,GEM+Vector3(.1,.05+i*.055,.6),.32+i*.016,m.timber,.038)
	var green := game._material(Color("71d38b"),true) as Material
	# A faceted light meter and three moss-tipped arrows behind the drain pipe.
	rt.jewel = green
	rt.gem = Node3D.new()
	root.add_child(rt.gem)
	rt.gem.position = GEM+Vector3.UP*1.13
	S._ring(rt.gem,Vector3.ZERO,.36,m.brass,.04).rotation.z = PI/2
	for y in [-1,1]:
		var cut := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.radial_segments = 6
		cone.top_radius = 0
		cone.bottom_radius = .18
		cone.height = .32
		cut.mesh = cone
		cut.material_override = green
		cut.rotation.x = PI/2*y
		cut.position.z = .16*y
		rt.gem.add_child(cut)
	for i in 3:
		var p := GEM+Vector3(.03,.61,.58+i*.15)
		L.cylinder(root,"shaft",p,.018,1.21,m.timber,false).rotation.x=.2
		L.cylinder(root,"moss",p+Vector3(0,.61,.12),.085,.12,green,false)
	# Rooftop optician's case. Dial individual figures with four brass keys.
	L.box(root,"case",SAFE+Vector3.UP*.53,Vector3(1.48,1.06,1.1),m.timber)
	rt.lid = L.box(root,"lid",SAFE+Vector3.UP*1.32,Vector3(1.48,.52,1.1),m.iron,false)
	rt.digits = S.sign_at(root,SAFE+Vector3(-.78,1.34,0),"",-PI/2,.005)
	for i in 4:
		var p := Vector3(11.28,5.1,17.8-i*1.3)
		L.box(root,"digit",p,Vector3(.72,2.2,1.1),m.iron)
		var lp := p+Vector3.LEFT*.39
		if i == 1:
			lp.z = 16.15  # clear of the case lid standing in front of this plate
		S.sign_at(root,lp,"0415"[i],-PI/2,.012)
	for side in [-1,1]:
		var at := SAFE+Vector3(0,1.21,.18*side)
		L.cylinder(root,"lens",at,.148,.035,m.dark,false,16).rotation.z=PI/2
		S._ring(root,at,.155,m.brass,.018).rotation.z=PI/2
		L.box(root,"arm",at+Vector3(.22,0,.14*side),Vector3(.46,.025,.025),m.brass,false)
	L.box(root,"bridge",SAFE+Vector3.UP*1.21,Vector3(.03,.03,.12),m.brass,false)


static func step(game,st: Dictionary,delta: float):
	var rt: Dictionary = game.level_root.get_meta("watch_square")
	rt.time += delta
	rt.confirm = maxf(0,rt.confirm-delta)
	Rigs.animate_npc_rig(rt.guard,rt.time,rt.confirm>0)
	var p: Vector3 = game.player.position
	if delta>0. and not st.crossed and p.z<14.4:
		st.crossed = true
		if st.toll_method=="":
			st.toll_method = "drain" if p.x< -7.8 else "roof"
			game._story_event("watch_pass","THE BACK WAY","I came under the cordon with the rainwater." if p.x< -7.8 else "On the roof I could see the guard's ledger. Someone had drawn a line through tomorrow.","CORDON PASSED")
		game._objective()
	var clear: bool = st.crossed or st.toll_method!=""
	rt.gate.visible = not clear
	rt.gate.collision_layer = 0 if clear else L.LAYER_WORLD
	rt.notice_gate.visible = not clear
	var open: bool = st.ward_done and st.arsenal_done
	rt.north.visible = not open
	rt.north.collision_layer = 0 if open else L.LAYER_WORLD
	rt.notice.text = "" if open else ("BRING THE WITNESS LIST" if st.arsenal_done else ("BRING THE COMMAND SEAL" if st.ward_done else "WITNESSES + COMMAND SEAL"))
	rt.jewel.emission_energy_multiplier = .08 if st.watch_phase>=.75 else 1.8
	rt.gem.visible = not st.watch_gem
	rt.gem.rotation.y = sin(rt.time)*.4
	rt.lid.visible = not st.watch_specs
	rt.digits.text = "" if st.watch_specs else str(st.watch_code).rpad(4,"–")
	Windows.step(game,st,rt,delta)
	for glass in rt.mantles:
		glass.visible = not rt.dark or glass.position.z>10
	for lamp in rt.lamps:
		lamp.visible = not rt.dark or lamp.position.z>10
		lamp.light_energy = 2.1 if st.watch_phase<.75 or st.get("verdict_choice","")=="seal" else 3.35+.35*sin(rt.time*6)


static func interact(game,use := false) -> String:
	var st: Dictionary = game._state()
	var rt: Dictionary = game.level_root.get_meta("watch_square")
	var p: Vector3 = game.player.position
	var gas := Windows.use_box(game,st,use)
	if not gas.is_empty():
		return gas
	if p.distance_to(GUARD)<2.15 and not st.crossed and st.toll_method=="":
		if st.watch_writ:
			if use:
				st.toll_method = "writ"
				game._sound("key_turn", 0.9)
				game._story_event("watch_writ","UNDER NEW MANAGEMENT","He glanced at my borrowed badge. Then he pushed two empty bottles towards me for collection.","DELIVERY ADMITTED")
				step(game,st,0.)
			return "[ E ] SHOW THE TAVERN BADGE"
		if rt.confirm>0 and game.flasks>0:
			if use:
				game.flasks -= 1
				st.toll_method = "flask"
				game._story_event("watch_flask","A GUARD'S PRICE","He poured the flask into a basin and soaked the bandages on his knee. He kept the cork for a boy across the street.","THE GUARD WAVES YOU THROUGH")
				step(game,st,0.)
			return "[ E ] GIVE ONE HEALING FLASK"
		if use:
			st.toll_met = true
			rt.confirm = 6.
			game._message("GUARD  •  Just deliveries. Unless you can spare a flask for my knee.",5.)
		return "[ E ] ASK TO PASS"
	if p.distance_to(GUARD)<2.15 and st.crossed and str(st.get("account_choice",""))=="file":
		if use:
			rt.confirm = 4.
			game._message("GUARD  •  Your name's on the new sheet, lockman. The culvert's barred. Walk where we can see you.",5.)
		return "[ E ] SPEAK TO THE GUARD"
	if p.distance_to(BAR)<2.25:
		if use:
			if st.watch_writ:
				game._sound("page", 1.0, -17.0)
			else:
				game._sound("pickup", 1.2)
			st.watch_writ = true
			st.watch_bill = true
			game._story_event("watch_bill","THE LAST ROUND","A delivery badge under the till. The optician upstairs pays in kind. His locker combination is his bar bill in order. No ales, four pies, five pickled eggs and one bitter.","BORROWED THE DELIVERY BADGE")
			game._message("OPTICIAN'S TAB  •  NO ALES, FOUR PIES, FIVE EGGS, ONE BITTER",5.)
		return "[ E ] READ THE BILL" if st.watch_writ else "[ E ] TAKE THE DELIVERY BADGE"
	if p.distance_to(GEM)<1.75 and not st.watch_gem:
		if use:
			st.watch_gem = true
			game._sound("pickup")
			game._story_event("watch_gem","THE NIGHT PORTER","A moss arrow, a coil of rope and a jewel that goes black in the shade. The porter knew a way through every lit street without ever crossing the light.","SECRET  •  THE NIGHT PORTER")
			preload("res://scripts/supplies.gd").restore(game, false, true)
			step(game,st,0.)
		return "[ E ] CUP THE JEWEL IN YOUR HAND"
	if p.y>3.65 and p.x>8.45 and not st.watch_specs:
		var index := roundi((17.8-p.z)/1.3)
		if index in range(4):
			var digit := "0415"[index]
			if use:
				st.watch_code += digit
				if not CODE.begins_with(st.watch_code):
					st.watch_code = ""
					game._sound("lever",.62)
				elif st.watch_code==CODE:
					st.watch_specs = true
					game._sound("iron_release")
					game._story_event("watch_specs","AFTER DARK","Two smoked lenses with brass temples. The optician worked the night shift. His bill says he never once took them off.","SECRET  •  AFTER DARK")
					preload("res://scripts/supplies.gd").restore(game, false, false, true)
				else:
					game._sound("key_turn")
				step(game,st,0.)
			return "[ E ] OPTICIAN'S LOCK  •  "+digit+"    "+str(st.watch_code).rpad(4,"–")
	if p.distance_to(Vector3(0,0,16.6))<1.8 and not st.crossed and st.toll_method=="":
		return "SPEAK TO THE GUARD ON THE RIGHT"
	return ""


static func guide(st: Dictionary) -> Dictionary:
	if st.toll_method!="":
		return {"text":"PASS THROUGH THE CORDON","target":Vector3(0,0,14)}
	return {"text":"TOLL GUARD  •  TALK, OR GO ROUND","target":GUARD}
