extends RefCounted
## Outside the glass, a salvage diver offers the old three-note air signal.
## The diver swims along the windows and drops a spare bottle
## into the intake. No camera cuts, proximity lock or timed input required.
const L = preload("res://scripts/level_builder.gd")
const PITCH := [.59,.78,1.17]
const CALL := [2,0,1]


static func _oval(parent: Node3D, pos: Vector3, radii: Vector3, mat: Material):
	var part := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radial_segments = 14
	shape.rings = 8
	part.mesh = shape
	part.material_override = mat
	part.scale = radii*2.
	part.position = pos
	parent.add_child(part)


static func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	joint.position = pos
	return joint


static func build(game, root: Node3D):
	var suit := _pivot(root, Vector3(5.3,1.18,29))
	suit.name = "The Salvager"
	suit.rotation.y = -PI/2
	var canvas: Material = game._material(Color("a65b35"))
	var rubber: Material = game._material(Color("292334"))
	var lamp: Material = game._material(Color("ffc46e"),true)
	var m: Dictionary = game.mats
	_oval(suit,Vector3.ZERO,Vector3(.34,.49,.26),canvas)
	_oval(suit,Vector3(.0,.54,0),Vector3(.36,.36,.36),m.copper)
	L.cone(suit,"collar",Vector3(0,.30,0),.44,.31,.17,m.brass,16)
	L.cylinder(suit,"belt",Vector3(0,-.21,0),.337,.115,rubber,false,16)
	L.box(suit,"buckle",Vector3(0,-.21,.338),Vector3(.18,.1,.04),m.brass,false)
	L.cylinder(suit,"visor",Vector3(0,.56,.31),.25,.09,m.brass,false,16).rotation.x=PI/2
	L.cylinder(suit,"glass",Vector3(0,.56,.37),.205,.04,lamp,false,16).rotation.x=PI/2
	for i in [-1,0,1]:
		L.box(suit,"bar",Vector3(i*.094,.56,.401),Vector3(.021,.39,.016),m.iron,false)
	var legs := []
	var arms := []
	for side in [-1,1]:
		L.cylinder(suit,"tank",Vector3(.14*side,.06,-.3),.126,.71,m.brass)
		L.cylinder(suit,"tap",Vector3(.14*side,.45,-.3),.051,.14,m.iron)
		var hip := _pivot(suit,Vector3(.175*side,-.31,0))
		var knee := _pivot(hip,Vector3(0,-.39,0))
		legs.append([hip,knee])
		_oval(hip,Vector3(0,-.18,0),Vector3(.154,.31,.16),canvas)
		_oval(knee,Vector3(0,-.2,0),Vector3(.125,.266,.135),rubber)
		L.cylinder(knee,"weight",Vector3(0,-.31,0),.138,.095,m.brass)
		_oval(knee,Vector3(0,-.445,.064),Vector3(.14,.11,.225),rubber)
		var arm := _pivot(suit,Vector3(.35*side,.22,0))
		arms.append(arm)
		var elbow := _pivot(arm,Vector3(0,-.32,0))
		elbow.rotation.x = -.74
		_oval(arm,Vector3(0,-.13,0),Vector3(.132,.239,.14),canvas)
		_oval(elbow,Vector3(0,-.13,0),Vector3(.104,.216,.106),canvas)
		L.cylinder(elbow,"cuff",Vector3(0,-.245,0),.118,.079,m.brass)
		_oval(elbow,Vector3(0,-.34,0),Vector3(.097,.128,.11),rubber)
	var bottle := _pivot(root,Vector3(4.82,1,29.49))
	L.cylinder(bottle,"spare_air",Vector3.ZERO,.116,.48,m.brass)
	L.cylinder(bottle,"band",Vector3.ZERO,.119,.12,lamp)
	L.cylinder(bottle,"neck",Vector3.UP*.29,.052,.12,m.copper)
	var light: OmniLight3D = game._light(Vector3(4.75,1.85,29),Color("ffb661"),1.3,4.8)
	var bubbles := []
	for i in 12:
		var b := _pivot(root,Vector3(5.3,2,29))
		_oval(b,Vector3.ZERO,Vector3.ONE*(.019+i%3*.01),m.ice)
		bubbles.append(b)
	root.set_meta("salvager",{"suit":suit,"legs":legs,"arms":arms,"light":light,
		"bubbles":bubbles,"bottle":bottle,"time":0.,"pulse":0.})


static func step(game, st: Dictionary, delta: float):
	var p: Vector3 = game.player.position
	var rt: Dictionary = game.level_root.get_meta("salvager")
	var t: float = rt.time + delta
	rt.time = t
	if not st.get("diver_called",false) and p.z<38 and p.z>14:
		st.diver_called = true
		game.narrative.say("ON THE GLASS","Three taps, to the right. A diver is holding out a bottle.",4.,Color("94dedf"))
	var clock: float = st.get("diver_clock",0.)
	if st.get("diver_called",false) and clock < 7.0:
		for i in 3:
			var beat := .8+i*.94
			if clock < beat and clock+delta >= beat:
				game._sound_at("bell",rt.suit.position,PITCH[CALL[i]])
				rt.pulse = 1.
		clock = minf(clock+delta,7.)
		st.diver_clock = clock
	rt.pulse = maxf(0.,rt.pulse - 2.8*delta)
	var suit: Node3D = rt.suit
	suit.position = Vector3(5.18,1.28+.13*sin(t*1.6),29.-9.*smoothstep(3.,7.,clock))
	suit.rotation.y = -PI*.5 - 1.16*smoothstep(3.,4.,clock)*(1.-smoothstep(6.,7.,clock))
	suit.rotation.x = .21*sin(t*.77)+.45*sin(PI*smoothstep(3.,7.,clock))
	for i in 2:
		var stroke := sin(t*2.4 + PI*i)
		rt.legs[i][0].rotation.x = -.08+.3*stroke
		rt.legs[i][1].rotation.x = .5+.35*stroke
	rt.arms[0].rotation.x = -.5 if clock < 3. else -.32
	rt.arms[1].rotation.x = -.95-rt.pulse*.81 if clock<3. else -.62
	rt.bottle.position = suit.position + Vector3(-.46,-.26,.4) + Vector3.DOWN*4*smoothstep(5.8,7.,clock)
	rt.bottle.visible = clock<7.
	rt.light.position = suit.position + Vector3(-.48,.58,0)
	rt.light.light_energy = 1.5 + 3.6*rt.pulse
	for i in rt.bubbles.size():
		var age := fposmod(t*.48+i*.083333,1.)
		rt.bubbles[i].position = suit.position + Vector3(.2*sin(i+3*age),.83+age*4,.25*cos(i+age)+age*.42)
