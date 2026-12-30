extends RefCounted
## The two faces of the Guild court share their footprint and masonry.
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Sign = preload("res://scripts/chapters/cathedral_crossing.gd")
const MAIL := Vector3(-6,0,7)
const MIRROR := Vector3(8,0,-13)
const RETURN := Vector3(0,0,41)
const GATE := Vector3(0,0,23)


static func _lamp(root: Node3D, pos: Vector3, tint: Color, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	root.add_child(light)
	light.position = pos
	light.light_color = tint
	light.omni_range = radius
	light.light_energy = 2.
	light.shadow_enabled = false
	return light


static func mirror(game, pos: Vector3, title: String, yaw: float) -> Node3D:
	var root := Node3D.new()
	game.level_root.add_child(root)
	root.position = pos
	root.rotation.y = yaw
	var m: Dictionary = game.mats
	var light: Material = game._material(Color("86ffdf"),true)
	L.box(root,"silver",Vector3(0,1.8,0),Vector3(2.9,3.6,.18),m.dark,false)
	for side in [-1,1]:
		L.cylinder(root,"mirror_post",Vector3(1.5*side,2,0),.14,4,m.brass,false)
		L.box(root,"seam",Vector3(1.33*side,1.8,.12),Vector3(.04,3.6,.03),light,false)
	for i in 3:
		Sign._ring(root,Vector3(0,1.85,.15),1.19-i*.24,light if i==1 else m.brass,.035).rotation.x = PI/2
	for i in 12:
		var a := TAU*i/12
		L.box(root,"minute",Vector3(sin(a),1.85+cos(a),.18),Vector3(.058,.22,.05),m.brass,false).rotation.z = -a
	L.box(root,"key",Vector3(0,1.7,.18),Vector3(.09,1.12,.045),light,false)
	Sign._ring(root,Vector3(0,2.46,.18),.21,light,.039).rotation.x = PI/2
	Sign.sign_at(root,Vector3(0,3.88,.2),title,0,.005)
	_lamp(root,Vector3(0,2,1),Color("58dfdc"),5)
	return root


static func build(game, rt: Dictionary):
	var root: Node3D = game.level_root
	var m: Dictionary = game.mats
	var gold: Material = game._material(Color("ffbf64"),true)
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color("6d4121")
	pane.emission_enabled = true
	pane.emission = Color("ffb953")
	pane.emission_energy_multiplier = 1.25
	var ember: Material = game._material(Color("fa6236"),true)
	var rose: Material = game._material(Color("b8423c"))
	L.slab(root,"court",Rect2(-14,-16,28,32),0,m.floor)
	L.slab(root,"drive",Rect2(-14,16,28,27),0,m.stone)
	L.box(root,"south_wall",Vector3(0,3,43),Vector3(28,6,.6),m.basalt)
	mirror(game,Vector3(0,0,42.58),"MERROW",PI)
	for key in ["past","ash"]:
		var group := Node3D.new()
		root.add_child(group)
		rt[key] = group
	for side: int in [-1,1]:
		# Fountain court and the two enamel guide lines, also visible in moonlight.
		for z in [-9.5,9.5]:
			L.box(root,"party_wall",Vector3(side*13.85,3,z),Vector3(.3,6,13),m.stone)
		L.box(root,"estate_wall",Vector3(13.75*side,1.5,29.5),Vector3(.5,3,27),m.basalt)
		L.box(root,"kerb",Vector3(3.2*side,.01,14),Vector3(.12,.02,56),m.brass,false)
		L.box(root,"runner",Vector3(8*side,.012,1.65),Vector3(11,.024,.1),m.copper,false)
		for z in [39,33,27,18,12,6,-6,-12]:
			var p := Vector3(10*side,0,z)
			L.cylinder(root,"plinth",p+Vector3.UP*.42,.83,.84,m.basalt,true,8)
			L.cylinder(root,"flute",p+Vector3.UP*2.5,.43,4.2,m.stone,true,12)
			for y in [.87,1.18,4.2,4.6]:
				L.cylinder(root,"collar",p+Vector3.UP*y,.53,.14,m.brass,false,12)
			L.cylinder(rt.past,"capital",p+Vector3.UP*5.3,.65,1.25,m.timber,false,8)
			L.cylinder(rt.past,"gaslight",p+Vector3.UP*6.2,.34,.64,gold,false,8)
			L.box(rt.past,"banner",p+Vector3(-side*1.04,3,0),Vector3(1.12,3.8,.05),m.copper,false)
			L.box(rt.past,"braid",p+Vector3(-side*1.04,1.4,.03),Vector3(1.13,.12,.03),m.brass,false)
			L.box(rt.ash,"char",p+Vector3.UP*4.8,Vector3(.6,1.35,.58),m.dark,false).rotation.z = side*.58
			L.cylinder(rt.ash,"coals",p+Vector3.UP*4.66,.48,.06,ember,false)
			if z in [33,12,-12]:
				_lamp(rt.past,p+Vector3(-2*side,4,0),Color("ffc075"),11)
				_lamp(rt.ash,p+Vector3(-2*side,3,0),Color("82bacf"),9)
		for z in [23,-15.6]:
			L.box(root,"screen",Vector3(8.515*side,2.99,z),Vector3(11,5.98,.62),m.stone)
			for j in 5:
				var x := side*(4.5+j*1.95)
				L.box(root,"recess",Vector3(x,3,z),Vector3(1.44,4.7,.66),m.dark,false)
				L.box(rt.past,"fanlight",Vector3(x,3,z),Vector3(.98,3.52,.68),pane,false)
				L.box(root,"mullion",Vector3(x,3,z),Vector3(.09,3.8,.78),m.iron,false)
				for y in [1.4,3.9,4.6]:
					L.box(root,"tracery",Vector3(x,y,z),Vector3(1.31,.09,.74),m.iron,false)
		L.archway(root,"wing",Vector3(13.2*side,0,0),7.1,5,1,m.basalt,m.brass,PI/2)
		var wing := Sign.sign_at(root,Vector3(12.43*side,5.58,0),"HOROLOGIST'S WORKSHOP" if side<0 else "CONSERVATORY",-side*PI/2,.006)
		Signs.board(wing,wing.rotation.y,m,{"mat":m.iron,"glow":true})
	for z in [23,-15.6]:
		L.archway(root,"passage",Vector3(0,0,z),7.1,6,1,m.basalt,m.brass)
		var gate := L.box(root,"iron_grille",Vector3(0,3,z),Vector3(6,6,.4),m.iron)
		gate.get_child(0).hide()
		for x in range(-6,7):
			L.box(gate,"bar",Vector3(x*.47,0,0),Vector3(.105,6,.13),m.iron,false)
			L.box(gate,"boss",Vector3(x*.47,0,0),Vector3(.26,.26,.22),m.brass,false).rotation.z = PI/4
		for y in [-2.8,0,2.8]:
			L.box(gate,"brace",Vector3(0,y,0),Vector3(6,.14,.16),m.brass,false)
		rt["entrance" if z>0 else "inner"] = gate
		_lamp(root,Vector3(0,4,z+2),Color("ffc474"),8)
	Signs.board(Sign.sign_at(root,Vector3(0,6.6,23.76),"THE HOUSE OF YESTERDAY"),0.,m,{"mat":m.iron,"glow":true})
	rt.board = Sign.sign_at(root,Vector3(0,6.55,-14.84),"",0,.0055)
	Signs.board(rt.board,0.,m,{"mat":m.iron,"glow":true,"room":"ESCAPEMENT  +  LIVING KEY"})
	# Suspended astronomical dial, high enough to frame the doorway.
	var dial := Vector3(0,11,23)
	for radius in [3.2,3.46,3.79]:
		Sign._ring(root,dial,radius,m.brass,.085).rotation.x = PI/2
	for i in 60:
		var a := TAU*i/60
		L.box(root,"tick",dial+Vector3(3.2*sin(a),3.2*cos(a),0),Vector3(.095,.73 if i%5==0 else .24,.14),gold if i%5==0 else m.brass,false).rotation.z = -a
	for key in ["hour","minute"]:
		var hand := Node3D.new()
		root.add_child(hand)
		hand.position = dial
		var length := 2.0 if key=="hour" else 3.15
		L.box(hand,"pointer",Vector3(0,length*.5,0),Vector3(.16,length,.16),gold,false)
		rt[key] = hand
	L.box(root,"post",MAIL+Vector3.UP*.55,Vector3(1,1.1,.84),m.timber)
	L.box(root,"post_slot",MAIL+Vector3.UP*1.17,Vector3(1.07,.16,.91),m.brass,false)
	Signs.board(Sign.sign_at(root,MAIL+Vector3(0,.72,.48),"LETTERS",0,.004),0.0,m,{"mat":m.iron})
	_lamp(root,MAIL+Vector3.UP*2,Color("ffd07e"),4)
	# The dial sits in an open bell frame. Its lower braces survive the fire.
	for side: int in [-1,1]:
		L.box(root,"clock_tower",Vector3(side*4.14,9.87,23),Vector3(.46,8.12,.71),m.copper,false)
		L.box(root,"brace",Vector3(side*5.94,8.45,23),Vector3(.33,5.83,.42),m.brass,false).rotation.z=side*.73
		L.box(rt.past,"gable",Vector3(side*2.42,14.43,23),Vector3(5.93,.41,1.28),m.timber,false).rotation.z=-side*.53
		L.box(rt.ash,"broken_cap",Vector3(side*4.2,14.08,23),Vector3(.72,.24,1.16),m.dark,false).rotation.z=side*.45
		for i in 3:
			var p := Vector3(side*(5.2+i*2),0,23)
			L.cylinder(root,"chimney",p+Vector3.UP*6.23,.22,1.05,m.brass,false,8)
			for z in [28,34]:
				var bed := Vector3(p.x,.17,z)
				L.box(root,"raised_bed",bed,Vector3(1.85,.34,4.7),m.basalt,true)
				for j in 5:
					L.cylinder(rt.past,"rose",bed+Vector3(.19*sin(i+j),.86,j-2),.13,.13,rose,false,7)
					L.box(rt.ash,"cinders",bed+Vector3(.2*cos(j),.21,j-2),Vector3(.64,.11,.3),m.dark,false).rotation.y=j
		for z in [-9,9,15,30,36]:
			var arch := L.vaulted_rib(rt.past,Vector3.ZERO,6,2.21,m.timber,m.brass)
			arch.rotation.y = PI/2
			arch.position=Vector3(10*side,4.6,z)
		for z in [-10,-6,6,10]:
			L.box(root,"arch_recess",Vector3(13.625*side,3,z),Vector3(.19,4.9,3.2),m.dark,false)
			for offset in [-.68,.68]:
				L.box(rt.past,"pane",Vector3(13.57*side,3,z+offset),Vector3(.1,3.61,1.04),pane,false)
				L.box(rt.ash,"shard",Vector3(13.57*side,1.58,z+offset),Vector3(.11,.73,.89),m.copper,false).rotation.x=offset*.6
			for y in [1.4,3.4,4.3]:
				L.box(root,"crossbar",Vector3(13.47*side,y,z),Vector3(.13,.13,3.2),m.iron,false)
	for r in [3.8,4.1,4.23]:
		Sign._ring(root,Vector3(0,.018,0),r,m.brass,.038)
	for i in 12:
		var a := TAU*i/12.
		L.box(root,"shadow_mark",Vector3(3.54*sin(a),.017,3.54*cos(a)),Vector3(.096,.034,.41),m.brass,false).rotation.y=a
