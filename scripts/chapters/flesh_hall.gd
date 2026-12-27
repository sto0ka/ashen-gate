extends RefCounted
## The thorax is open above. Only the brass crossing and ribs occupy its centre.
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const C = preload("res://scripts/chapters/house_court.gd")
const SEAT := Vector3(9,0,26)
const NORTH := Vector3(0,0,-15.7)


static func _tube(root: Node3D,a: Vector3,b: Vector3,r: float,mat: Material):
	var d := b-a
	var tube := L.cylinder(root,"vein",(a+b)*.5,r,d.length()+.04,mat,false,10)
	tube.quaternion = Quaternion(Vector3.UP,d.normalized())


static func _bulb(root: Node3D,p: Vector3,scale: Vector3,mat: Material) -> MeshInstance3D:
	var bulb := MeshInstance3D.new()
	bulb.mesh = SphereMesh.new()
	bulb.material_override = mat
	root.add_child(bulb)
	bulb.position = p
	bulb.scale = scale
	return bulb


static func build(game,root: Node3D,st: Dictionary):
	var m: Dictionary = game.mats
	var bone: Material = game._material(Color("d0bb92"))
	var vein := ShaderMaterial.new()
	vein.shader = preload("res://shaders/sinew.gdshader")
	var air: Material = game._material(Color("86ffba"),true)
	var nerve: Material = game._material(Color("71ddff"),true)
	var amber: Material = game._material(Color("ff9d45"),true)
	var rt := {"ribs":[],"lamps":[],"needle":null}
	root.set_meta("thorax",rt)
	L.slab(root,"thorax",Rect2(-12,-16,24,54),0,m.basalt)
	L.box(root,"south",Vector3(0,4,37.83),Vector3(24,8,.34),m.dark)
	rt.inlay = ShaderMaterial.new()
	rt.inlay.shader = preload("res://shaders/thorax_floor.gdshader")
	var skin := MeshInstance3D.new()
	skin.mesh = PlaneMesh.new()
	skin.mesh.size = Vector2(24,18)
	skin.position = Vector3(0,.009,-7)
	skin.material_override = rt.inlay
	root.add_child(skin)
	var glass := S._pane()
	# The loom shutter reveals the cavern through an observation lens.
	# Keep its pressure glass solid when the shutter retracts.
	L.box(root,"optic_window",Vector3(51.91,2.1,0),Vector3(.14,4.2,7.),glass)
	for z in [-3.36,-1.65,1.65,3.36]:
		L.box(root,"optic_mullion",Vector3(51.76,2.1,z),Vector3(.16,4.2,.085),m.brass,false)
	for y in [.24,3.92]:
		L.box(root,"optic_sill",Vector3(51.76,y,0),Vector3(.18,.21,7),m.copper,false)
	for side: int in [-1,1]:
		var tint := air if side<0 else nerve
		for z in [-9.75,9.75]:
			L.box(root,"side",Vector3(side*11.85,4,z),Vector3(.3,8,12.5),m.basalt)
		L.box(root,"lip",Vector3(side*11.82,.19,27),Vector3(.36,.38,22),m.copper)
		L.box(root,"gallery_glass",Vector3(side*11.82,2.40,27),Vector3(.15,4.04,22),glass)
		for z in [17,22,27,32,37]:
			L.box(root,"post",Vector3(side*11.82,2.40,z),Vector3(.28,4.04,.14),m.brass,false)
		L.box(root,"header",Vector3(side*11.82,4.46,27),Vector3(.28,.12,22),m.brass,false)
		L.box(root,"rim",Vector3(side*11.82,.41,27),Vector3(.32,.08,22),m.brass,false)
		L.box(root,"front",Vector3(side*7.75,4,-15.8),Vector3(8.5,8,.4),m.basalt)
		L.box(root,"track",Vector3(side*2.1,.013,10),Vector3(.12,.02,52),m.brass,false)
		for z in [-2.12,2.12]:
			L.box(root,"vein",Vector3(side*6,.02,z),Vector3(12,.02,.067),tint,false)
		var p := Vector3(side*11.42,0,0)
		S.sign_at(root,p+Vector3.UP*3.95,"I   •   LUNGS" if side<0 else "II   •   NERVE LOOM",-side*PI/2,.007)
		for z in [-3.75,3.75]:
			L.cylinder(root,"valve",p+Vector3(0,2.65,z),.44,5.3,m.copper,true)
			for h in [.4,2.35,4.74]:
				L.cylinder(root,"light",p+Vector3(0,h,z),.46,.09,tint)
		for z in [-11,-6,7,14,20,30,35]:
			var foot := Vector3(side*6.25,0,z)
			L.cylinder(root,"root",foot+Vector3.UP*.55,.81,1.1,m.dark,true,12)
			L.cylinder(root,"socket",foot+Vector3.UP*1.12,.82,.18,m.brass)
			var rib := Node3D.new()
			root.add_child(rib)
			rib.position = foot+Vector3.UP*1.18
			rt.ribs.append(rib)
			var a := Vector3.ZERO
			for j in range(1,11):
				var t := float(j)/10.
				var b := Vector3(side*(2.3*sin(t*PI)-4.8*t*t),10.0*t,1.25*t)
				_tube(rib,a,b,.49-.23*t,bone)
				var inset := Vector3(-side*.46,0,.18)
				_tube(rib,a+inset,b+inset,.125,vein)
				if j%2==0:
					_bulb(rib,b+inset,Vector3(.35,.19,.36),tint)
				a = b
			_bulb(rib,a,Vector3(.68,.44,.7),m.brass)
			if z in [-6,7,20,30]:
				var light := C._lamp(root,foot+Vector3(-side*1.35,3,0),Color("69efb2") if side<0 else Color("61caff"),9)
				rt.lamps.append(light)
		for z in range(-13,35,2):
			var p2 := Vector3(side*2.86,.035,z)
			L.box(root,"stitch",p2,Vector3(.8,.025,.07),m.copper,false).rotation.y=side*.6
		for i in 3:
			_tube(root,Vector3(side*(9+i*.5),5+i*.6,16),Vector3(side*(9+i*.5),5+i*.6,-15),.21,vein if i==1 else m.copper)
	# A watch face laid into the floor records both borrowed functions.
	for r in [2.9,3.15,3.47]:
		S._ring(root,Vector3.UP*.05,r,m.brass,.04)
	for i in 24:
		var a := i*PI/12.
		L.box(root,"tick",Vector3(sin(a)*3.29,.045,cos(a)*3.29),Vector3(.052,.04,.29),air if i<12 else nerve,false).rotation.y = a
	rt.needle = Node3D.new()
	root.add_child(rt.needle)
	L.box(rt.needle,"hand",Vector3(0,.075,1.5),Vector3(.09,.04,3),amber,false)
	L.cylinder(root,"pivot",Vector3.UP*.064,.31,.12,m.brass)
	rt.door = L.box(root,"diaphragm",NORTH+Vector3.UP*4,Vector3(7,8,.5),vein)
	# Two toothed halves interlock. Their visual motion stays clear of the walkable threshold.
	rt.jaws = []
	for side: int in [-1,1]:
		var jaw := Node3D.new()
		root.add_child(jaw)
		rt.jaws.append(jaw)
		jaw.position = Vector3(side*1.73,3.65,-15.36)
		L.box(jaw,"gate_leaf",Vector3.ZERO,Vector3(3.46,7.3,.12),vein,false)
		for i in 8:
			var y := -3.3+i*.93
			var bend := .35*sin(i*PI/7)
			_tube(jaw,Vector3(side*1.68,y,.08),Vector3(-side*(1.34+bend),y+.43,.2),.13,bone)
			_bulb(jaw,Vector3(-side*(1.34+bend),y+.43,.2),Vector3(.36,.24,.32),m.brass)
	rt.spread = 1.0 if st.lung_done and st.loom_done else 0.0
	for side in [-1,1]:
		var key := "lung_done" if side<0 else "loom_done"
		var pos := Vector3(side*4.34,3,-15.28)
		S._ring(root,pos,.73,m.brass,.104).rotation.x=PI/2
		rt[key] = _bulb(root,pos,Vector3(1.26,.63,.38),air if side<0 else nerve)
	S.sign_at(root,Vector3(0,5.1,-14.8),"THE FIRST ENGINE",0,.008)
	rt.board = S.sign_at(root,Vector3(0,2.18,-14.82),"",0,.005)
	C._lamp(root,Vector3(0,4,-11),Color("ff905f"),9)
	# A recessed operator station. A line of finger marks leads around the screen.
	L.box(root,"screen",Vector3(6.26,1.86,26),Vector3(.41,3.72,6),m.timber)
	L.box(root,"back",Vector3(9.1,1.86,28.76),Vector3(5.4,3.72,.38),m.timber)
	for i in 4:
		L.box(root,"mark",Vector3(6,1.45+.06*i,23.25+.13*i),Vector3(.025,.31,.04),bone,false).rotation.x=.42
	L.box(root,"cradle",SEAT+Vector3.UP*.41,Vector3(1.3,.82,1.26),vein)
	L.box(root,"spine",SEAT+Vector3(0,1.43,.59),Vector3(.48,2.62,.28),bone,false).rotation.x=.19
	for side in [-1,1]:
		for i in 6:
			_tube(root,SEAT+Vector3(0,1.1+i*.21,.55),SEAT+Vector3(side*(.56-i*.045),1+i*.21,.03),.058,bone)
	L.cylinder(root,"wrist",SEAT+Vector3(.62,1.14,-.23),.21,.76,m.brass).rotation.x=PI/2
	rt.fingers = []
	for i in 5:
		var digit := L.cylinder(root,"digit",SEAT+Vector3(.46+.078*i,1.2,-.74),.036,.29+.05*sin(i),bone)
		rt.fingers.append(digit)
	rt.eye = _bulb(root,SEAT+Vector3(0,2.4,.23),Vector3(.51,.25,.22),amber)
	C._lamp(root,SEAT+Vector3(0,2,-1),Color("ff965c"),4)
	step(game,st,0.)


static func step(game,st: Dictionary,dt: float):
	var rt: Dictionary = game.level_root.get_meta("thorax")
	var a: float = TAU*st.pulse
	var expansion := .5-.5*cos(a)
	rt.inlay.set_shader_parameter("pulse",float(st.pulse))
	rt.inlay.set_shader_parameter("restored",Vector2(int(st.lung_done),int(st.loom_done)))
	rt.needle.rotation.y = a
	for rib in rt.ribs:
		rib.rotation.z = signf(rib.position.x)*(.04-.087*expansion)
	for lamp in rt.lamps:
		lamp.light_energy = 1.3+1.4*expansion
	for key in ["lung_done","loom_done"]:
		rt[key].visible = st[key]
	var open: bool = st.lung_done and st.loom_done
	rt.spread = move_toward(rt.spread,1. if open else 0.,dt*1.65)
	for jaw in rt.jaws:
		jaw.position.x = signf(jaw.position.x)*(1.73+3.75*smoothstep(0.,1.,rt.spread))
	rt.door.visible = not open
	rt.door.collision_layer = 0 if open else L.LAYER_WORLD
	rt.board.text = "" if open else ("NEEDS BREATH" if st.loom_done else ("NEEDS SIGHT" if st.lung_done else "BREATH   +   SIGHT"))
	for finger in rt.fingers:
		finger.rotation.x = -1.32 if st.hand_found else -.2-expansion*.57
	rt.eye.visible = not st.hand_found and (st.hand_set or st.pulse<.5)


static func interact(game,st: Dictionary,use: bool) -> String:
	if game.player.position.distance_to(SEAT)>2.1 or st.hand_found:
		return ""
	if not st.hand_set:
		if use:
			st.hand_set = true
			game._sound("key_turn",.7)
			game._message("IT BORROWS YOUR GRIP  •  RELEASE ON THE OUTBREATH",3.)
		return "[ E ] FIT YOUR WRIST INTO THE BRASS HAND"
	if st.pulse<.5:
		return "WAIT FOR THE OUTBREATH"
	if use:
		st.hand_found = true
		game._sound("iron_release",.84)
		game._story_event("flesh_hand","THE SIXTH FINGER","A chair for a worker who never had to stand. The brass hand had five fingers. The sixth was mine. I turned my wrist and a thousand tiny locks answered from the dark.","SECRET  •  THE SIXTH FINGER")
		if game.flasks<5:
			game.flasks += 1
		else:
			game.hp = game.max_hp
	return "[ E ] RELEASE THE GRIP"
