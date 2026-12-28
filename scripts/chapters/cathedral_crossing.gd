extends RefCounted
## The bell, the transparent causeway and the three-way crossing.
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const TUBES := [Vector3(-7,0,7), Vector3(7,0,7), Vector3(7,0,-7)]
const NOTES := ["DEEP", "MIDDLE", "HIGH"]
const ANSWER := [2, 0, 1]


static func sign_at(root: Node3D, pos: Vector3, text: String, yaw := 0.0, size := .008) -> Label3D:
	var plate := Label3D.new()
	plate.text = text
	plate.font_size = 48
	plate.pixel_size = size
	plate.modulate = Color("ffdea0")
	plate.outline_size = 8
	plate.double_sided = false
	root.add_child(plate)
	plate.position = pos
	plate.rotation.y = yaw
	return plate


static func _ring(parent: Node3D, center: Vector3, radius: float, mat: Material, width: float):
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - width
	mesh.outer_radius = radius + width
	mesh.rings = 36
	mesh.ring_segments = 7
	var hoop := MeshInstance3D.new()
	hoop.mesh = mesh
	hoop.material_override = mat
	parent.add_child(hoop)
	hoop.position = center
	return hoop


static func _pane() -> StandardMaterial3D:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.18, .67, .74, .11)
	glass.roughness = .19
	glass.cull_mode = BaseMaterial3D.CULL_BACK
	return glass


static func build(game, root: Node3D, height: float, opened: bool) -> Dictionary:
	var m: Dictionary = game.mats
	var sea := _pane()
	var paving: StandardMaterial3D = m.floor.duplicate()
	var caustics := ShaderMaterial.new()
	caustics.shader = preload("res://shaders/sounding_glass.gdshader")
	paving.next_pass = caustics
	var gold: Material = game._material(Color("ffad58"), true)
	var pearl: Material = game._material(Color("5ce6d6"), true)
	var cabin := Node3D.new()
	root.add_child(cabin)
	cabin.name = "The Plumb Bob"
	cabin.position = Vector3(0,height,45)
	L.slab(cabin, "bell_deck", Rect2(-4,-4,8,8), 0, m.iron)
	L.box(cabin,"bell_cap",Vector3(0,5,0),Vector3(8.4,.35,8.4),m.dark)
	L.box(cabin,"bell_aft",Vector3(0,2.5,4),Vector3(8,5,.23),m.iron)
	sign_at(cabin,Vector3(0,2.35,3.85),"ASCEND   •   THE BREACH",PI)
	L.box(cabin,"return_key",Vector3(0,1.3,3.75),Vector3(.38,.54,.18),gold,false)
	for r in [2.6,2.8,3.0]:
		_ring(cabin, Vector3(0,.014,0), r, m.brass,.031)
	for side in [-1,1]:
		L.box(cabin,"bell_glass",Vector3(4*side,2.5,0),Vector3(.16,5,8),sea)
		for z in [-3.94,0,3.94]:
			L.cylinder(cabin,"stanchion",Vector3(3.88*side,2.5,z),.17,5,m.brass)
		for y in [.3,4.44]:
			L.box(cabin,"flange",Vector3(3.9*side,y,0),Vector3(.26,.23,8),m.brass,false)
		L.cylinder(cabin,"pilot_lamp",Vector3(3.73*side,2,-3.83),.13,1.6,pearl)
		L.hanging_chain(cabin, Vector3(2.9*side,35,0),Vector3(2.9*side,5,0),.16,m.iron)
	var door := L.box(cabin,"bell_hatch",Vector3(0,2.5,-4),Vector3(8,5,.17),sea)
	L.box(door,"seal",Vector3(0,-2.24,0),Vector3(8,.4,.3),m.brass,false)
	# A fixed shutter seals the empty shaft while the bell is still moving.
	var lock := L.box(root,"dock_seal",Vector3(0,2.5,41),Vector3(8,5,.12),m.dark)
	if height <= 0:
		open_dock(door,lock)

	L.slab(root,"glass_walk",Rect2(-4,14,8,27),0,paving)
	L.box(root,"causeway_glass",Vector3(0,5.1,27.5),Vector3(8.35,.16,27),sea)
	for side in [-1,1]:
		L.box(root,"observation_glass",Vector3(side*4.06,2.5,27.5),Vector3(.16,5.1,27),sea)
		L.box(root,"ballast_pipe",Vector3(side*3.93,.31,27.5),Vector3(.32,.52,27),m.copper,false)
		L.box(root,"path_light",Vector3(side*3.7,.02,27.5),Vector3(.075,.04,27),pearl,false)
	for z in [14.2,18.6,23,27.4,31.8,36.2,40.6]:
		L.vaulted_rib(root,Vector3(0,2.35,z),7.85,2.55,m.iron,m.brass)
		for side in [-1,1]:
			L.cylinder(root,"pressure_rib",Vector3(side*3.92,1.18,z),.2,2.36,m.iron)
			L.cylinder(root,"safety_strip",Vector3(side*3.92,1.86,z),.22,.16,gold)
	for z in [17,28,39]:
		game._light(Vector3(0,3.7,z),Color("68dad9"),1.9,8)
	sign_at(root,Vector3(0,3.63,40.27),"DIVING BELL",PI)
	sign_at(root,Vector3(0,3.74,14.4),"THE CROSSING")
	for side in [-1,1]:
		for z in [20.8,29.6,38.4]:
			# Depth gauges set into each side of the tunnel
			var x: float = side * 3.89
			L.box(root,"gauge",Vector3(x,1.43,z),Vector3(.11,2.04,.22),m.copper,false)
			for tick in 11:
				L.box(root,"fathom",Vector3(x-side*.065,.54+.168*tick,z),Vector3(.025,.025,.22 if tick%5==0 else .11),gold,false)
	L.slab(root,"crossing",Rect2(-14,-14,28,28),0,paving)
	L.slab(root,"north_threshold",Rect2(-3.5,-17,7,3),0,m.iron)
	L.box(root,"glass_dome",Vector3(0,13,0),Vector3(28.3,.2,28.3),sea)
	L.box(root,"north_lintel",Vector3(0,5,-15.5),Vector3(7,.3,3),m.dark)
	for side in [-1,1]:
		L.slab(root,"side_threshold",Rect2(-17 if side<0 else 14,-3.5,3,7),0,m.iron)
		L.box(root,"side_lintel",Vector3(15.5*side,5,0),Vector3(3,.32,7),m.dark)
		for edge in [-1,1]:
			L.box(root,"side_jamb",Vector3(15.5*side,2.5,edge*3.62),Vector3(3,5,.24),m.brass)
			L.box(root,"side_light",Vector3(side*14,6.5,edge*8.75),Vector3(.25,13,10.5),sea)
			L.box(root,"side_sill",Vector3(side*14,.52,edge*8.75),Vector3(.58,1.04,10.5),m.dark)
			L.box(root,"south_glass",Vector3(edge*9,6.5,side*14),Vector3(10,13,.25),sea)
			L.cylinder(root,"dome_pier",Vector3(12.9*side,6.5,edge*12.9),.76,13,m.stone,true)
		L.box(root,"north_jamb",Vector3(side*3.74,2.5,-15.5),Vector3(.5,5,3),m.brass)
		L.box(root,"north_post",Vector3(side*3.75,6.5,-14),Vector3(.46,13,.46),m.brass)
		L.box(root,"window_head",Vector3(14*side,9,0),Vector3(.42,8,7),m.dark)
		L.box(root,"high_light",Vector3(0,9,14*side),Vector3(8,8,.4),m.dark)
		for z in [-10,-6,6,10]:
			L.cylinder(root,"lancet",Vector3(side*14,6.5,z),.13,13,m.brass)
			L.cylinder(root,"lancet",Vector3(z,6.5,14*side),.13,13,m.brass)
		for a in [0,PI/2]:
			var rib := L.vaulted_rib(root,Vector3.ZERO,26,6.6,m.dark,m.brass)
			rib.rotation.y = a
			rib.position = Vector3(side*12.95,6.4,0) if a else Vector3(0,6.4,side*12.95)
		var west: bool = side < 0
		sign_at(root, Vector3(13.73*side,5.72,0),"PRESSURE WORKS" if west else "GILLWRIGHTS", -side*PI*.5)
		var route_mat: Material = gold if west else pearl
		L.box(root,"pilot_line",Vector3(side*10,.02,0),Vector3(14,.035,.08),route_mat,false)
		game._light(Vector3(10*side,3,0),Color("f5a04e") if west else Color("67ded8"),2.6,10)
	for y in [6.1,6.44,9.5]:
		_ring(root, Vector3(0,y,0), 4.75,m.brass,.15)
	for i in 16:
		var v := Vector3(cos(i*PI/8),0,sin(i*PI/8))
		L.cylinder(root,"organ_pipe",v*4.75+Vector3.UP*7.8,.21,3.4+1.7*cos(i*PI/4),m.copper)
		L.cylinder(root,"resonator",v*4.75+Vector3.UP*6.27,.11,.21,pearl)
		L.hanging_chain(root,v*4.75+Vector3.UP*13,v*4.75+Vector3.UP*9.5,.08,m.iron)
		L.box(root,"compass",v*2.6+Vector3.UP*.026,Vector3(.075,.04,1.65 if i%4==0 else .63),m.brass,false).rotation.y = -i*PI/8
	_ring(root,Vector3.UP*.025,3.07,pearl,.038)
	game._light(Vector3(0,5,0),Color("86dce0"),3,12)
	var bulkhead := L.box(root,"nave_gate",Vector3(0,2.45,-15.45),Vector3(7,5,.45),m.iron)
	for x in [-2,0,2]:
		L.box(bulkhead,"strap",Vector3(x,0,.26),Vector3(.23,5,.07),m.brass,false)
	var board := sign_at(root,Vector3(0,5.76,-13.74),"CATHEDRAL")
	sign_at(root,Vector3(0,3.78,13.7),"DIVING BELL",PI)
	# A diver left a fourth pipe unanswered. Its metal is split, with the
	# rescue code stamped into the bell's collar in place of a mouthpiece.
	var broken := Vector3(-7,0,-7)
	L.cylinder(root,"silent_pipe",broken+Vector3.UP*.4,.53,.8,m.iron,true)
	L.cylinder(root,"blind_flange",broken+Vector3.UP*.83,.58,.08,m.brass)
	var rhyme := sign_at(root,broken+Vector3(.035,1.36,.035),"AIR TO SPARE\nHIGH   DEEP   MIDDLE",PI*.25,.004)
	L.cylinder(root,"plate_stem",broken+Vector3.UP*1.12,.05,.56,m.brass,false)
	Signs.board(rhyme, PI*.25, m, {"mat": m.iron, "glow": true})
	game._light(broken+Vector3.UP*2.2,Color("ffa34d"),1.3,5.)
	var lamps := []
	for i in TUBES.size():
		var p: Vector3 = TUBES[i]
		_ring(root,p+Vector3.UP*.024,1.35,m.brass,.05)
		for j in 3:
			var organ := p + p.normalized()*(.68+.26*j)
			var length := 4.0-i*.75+j*.22
			L.cylinder(root,"speaking_tube",organ+Vector3.UP*length*.5,.114,length,m.copper)
			L.cylinder(root,"lip",organ+Vector3.UP*length,.15,.095,gold)
		game._light(p+Vector3.UP*2.4, Color("72d7c9"),1.4,5)
		L.cylinder(root,"sounder",p+Vector3.UP*.68,.47,1.36,m.copper,true)
		L.cylinder(root,"mouth",p+Vector3.UP*1.4,.57,.15,m.brass)
		lamps.append(L.cylinder(root,"note",p+Vector3.UP*1.5,.32,.07,pearl))
		var to_center := Vector3(-p.x, 0, -p.z).normalized()
		var plate_yaw := atan2(to_center.x, to_center.z)
		var nameplate := sign_at(root, p + Vector3.UP * 0.92 + to_center * 0.52, NOTES[i], plate_yaw, .0042)
		Signs.board(nameplate, plate_yaw, m, {"mat": m.iron})
	var rt := {"bell":cabin,"hatch":door,"lock":lock,"gate":bulkhead,"board":board,
		"open":opened,"lamps":lamps,"gold":gold,"pearl":pearl}
	return rt


static func open_dock(door: Node3D, lock: Node3D):
	for body in [door,lock]:
		body.hide()
		body.collision_layer = 0
