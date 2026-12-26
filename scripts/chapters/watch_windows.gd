extends RefCounted
## A lamplighter can black out the market for one patrol. No objective marker.
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const C = preload("res://scripts/chapters/house_court.gd")
const BOX := Vector3(-4.3,0,-7.4)


static func _walker(root: Node3D, m: Dictionary, coat: Material, scale: float, who: String) -> Dictionary:
	var body := Node3D.new()
	root.add_child(body)
	body.scale = Vector3.ONE*scale
	var cloak := CylinderMesh.new()
	cloak.top_radius = .22
	cloak.bottom_radius = .4
	cloak.height = 1.04
	cloak.radial_segments = 10
	var cloth := MeshInstance3D.new()
	body.add_child(cloth)
	cloth.mesh = cloak
	cloth.material_override = coat
	cloth.position.y = .95
	L.cylinder(body,"collar",Vector3(0,1.43,0),.29,.165,m.timber,false,10)
	L.cylinder(body,"hood",Vector3(0,1.65,0),.208,.35,coat,false,10)
	L.box(body,"shadow",Vector3(0,1.63,.17),Vector3(.235,.23,.093),m.dark,false)
	L.box(body,"parcel",Vector3(0,1.14,.4),Vector3(.48,.41,.38),m.timber,false)
	L.box(body,"twine",Vector3(0,1.14,.4),Vector3(.052,.43,.4),m.brass,false)
	var legs := []
	for side in [-1,1]:
		var hip := Node3D.new()
		body.add_child(hip)
		hip.position = Vector3(side*.13,.66,0)
		L.cylinder(hip,"boot",Vector3(0,-.31,0),.097,.62,m.dark,false,8)
		L.box(hip,"sole",Vector3(0,-.61,.036),Vector3(.19,.1,.31),m.iron,false)
		L.cylinder(body,"sleeve",Vector3(side*.25,1.21,.19),.095,.54,coat,false).rotation.x=-1.08
		legs.append(hip)
	preload("res://scripts/cast.gd").swap(body, who, 1.8)
	return {"body":body,"legs":legs}


static func build(game,root: Node3D,rt: Dictionary):
	var m: Dictionary = game.mats
	rt.manual = game.level_states.get("ch14_flesh",{}).get("core_choice","blind")!="key"
	# The witness families follow the unlit strip between the lamp posts
	# and the north-side crates. Their flight resumes from the checkpoint.
	rt.witnesses = []
	for colour in ["874c33","645578","47706a","977640"]:
		var witness := _walker(root,m,game._material(Color(colour)),.87 if rt.witnesses.size()==1 else 1.,["refugee_a","traveller_child","refugee_b","refugee_c"][rt.witnesses.size()])
		witness.body.visible = false
		rt.witnesses.append(witness)
	rt.walkers = []
	for i in 3:
		var walker := _walker(root,m,game._material([Color("8b4340"),Color("457070"),Color("cd9147")][i]),.76 if i==2 else 1.,["traveller_b","traveller_a","idris"][i])
		rt.walkers.append(walker)
	for side in [-1,1]:
		var door := Vector3(side*11.43,1.62,-7.4)
		L.box(root,"shelter",door,Vector3(.26,3.24,4.5),m.timber,false)
		for z in [-2.25,2.25]:
			L.box(root,"frame",door+Vector3(0,0,z),Vector3(.62,3.42,.3),m.copper,false)
		L.box(root,"awning",door+Vector3(-side*.75,1.97,0),Vector3(2,.26,5),m.dark,false)
		S.sign_at(root,door+Vector3(-side*1.79,1.97,0),"NIGHT FERRY" if side<0 else "BOOKBINDER",-side*PI/2,.005)
		C._lamp(root,door+Vector3(-side*1.3,.98,0),Color("ff934d"),5)
	L.box(root,"junction",BOX+Vector3.UP*.77,Vector3(1.08,1.54,.68),m.iron)
	S.sign_at(root,BOX+Vector3(0,1.24,.37),"GAS",0,.004)
	rt.handle = L.box(root,"handle",BOX+Vector3(0,.8,.42),Vector3(.12,.56,.13),m.brass,false)
	rt.hint = S.sign_at(root,BOX+Vector3.UP*2.15,"",0,.005)
	rt.sweep = C._lamp(root,Vector3(0,3,-7),Color("f83b28") if rt.manual else Color("76caff"),6)
	rt.sweep_ring = S._ring(root,Vector3(0,.045,-7),1.8,game._material(Color("fb5636") if rt.manual else Color("7bdeff"),true),.042)
	rt.dark = false


static func step(game,st: Dictionary,rt: Dictionary,dt: float):
	if st.ward_done:
		var elapsed := minf(15., float(st.get("ward_flight",0.))+dt)
		st.ward_flight = elapsed
		for i in rt.witnesses.size():
			var w: Dictionary = rt.witnesses[i]
			var travel: float = elapsed-i*.65
			w.body.visible = travel>=0 and travel<13.
			if w.body.visible:
				w.body.position = Vector3(-52.55+travel*3.2,0,-.68)
				w.body.rotation.y = PI*.5
				for j in 2:
					w.legs[j].rotation.x = sin(travel*9+j*PI)*.52
	var t: float = st.watch_phase
	var p: Vector3 = game.player.position
	var nearby := p.distance_to(Vector3(0,0,-7))<15
	if dt>0 and nearby and not st.get("windows_seen",false) and p.z< -2:
		st.windows_seen = true
		game._story_event("watch_bindery","THE NIGHT FERRY","Three people under the bookbinder's awning. Their last boat leaves on the curfew bell. If I cut the gas at the west junction, they could cross while the street is dark.","BOOKBINDER  •  One dark street. That's all we need.")
	var filed := str(st.get("account_choice",""))=="file"
	if st.get("windows_armed",false) and not st.get("windows_safe",false) and dt>0:
		if not st.get("windows_crossing",false) and (filed or (t>=.75 and t<.78) or st.get("verdict_choice","")=="seal"):
			st.windows_crossing = true
			game._sound_at("quench_hiss",BOX,1.)
		if st.get("windows_crossing",false):
			st.windows_time = minf(5.7,float(st.get("windows_time",0.))+dt)
			if st.windows_time>=5.7:
				st.windows_safe = true
				game._story_event("watch_crossing","THREE PARCELS","The bookbinder carried three parcels across the road. On the ferry each opened a book, and each book held a house key where the pages should have been. They still mean to come back.","THE LAST FERRY  •  THREE ABOARD")
	rt.dark = st.get("windows_crossing",false) and not st.get("windows_safe",false)
	rt.handle.rotation.z = PI*.5 if st.get("windows_armed",false) else 0.
	rt.hint.text = "" if not nearby or st.get("windows_safe",false) else ("GAS OFF" if rt.dark else ("SET FOR THE BELL" if st.get("windows_armed",false) else ("SWEEP DRAWN NORTH" if filed else "CUT AT CURFEW")))
	var on: bool = t>=.75 and not rt.dark and st.get("verdict_choice","")!="seal"
	rt.sweep.visible = on
	rt.sweep_ring.visible = on
	if filed:
		rt.sweep.position = Vector3(-6.4,3,-13.4)
		rt.sweep_ring.position = Vector3(-6.4,.045,-13.4)
	else:
		rt.sweep.position = Vector3(9*cos((t-.75)*TAU*4.),3,-7)
		rt.sweep_ring.position = Vector3(rt.sweep.position.x,.045,-7)
	for i in 3:
		var w: Dictionary = rt.walkers[i]
		var progress := clampf((float(st.get("windows_time",0.))-i*.48)/4.7,0.,1.)
		w.body.visible = progress<1.
		w.body.position = Vector3(10.55-21.1*progress,0,-6.3-i*1.09)
		w.body.rotation.y = -PI/2
		for j in 2:
			w.legs[j].rotation.x = sin(progress*TAU*15+j*PI)*.52


static func use_box(game,st: Dictionary,use: bool) -> String:
	if game.player.position.distance_to(BOX)>2.24:
		return ""
	if st.get("windows_safe",false):
		return "THE FERRY HAS GONE"
	if st.get("windows_armed",false):
		return "THE STREET IS DARK" if st.get("windows_crossing",false) else "GAS SET TO CUT AT THE NEXT BELL"
	if use:
		st.windows_armed = true
		game._sound("lever")
		game._message("THE LAMPS WILL GO OUT FOR ONE CROSSING",3.)
	return "[ E ] CUT GAS FOR THE BOOKBINDER"
