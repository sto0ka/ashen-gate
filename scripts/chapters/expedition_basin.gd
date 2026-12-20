extends RefCounted
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const C = preload("res://scripts/chapters/house_court.gd")


static func _tree(root: Node3D, p: Vector3, h: float, m: Dictionary, solid: bool):
	var tree := Node3D.new()
	root.add_child(tree)
	tree.position = p
	L.cylinder(tree,"jet",Vector3.UP*h*.36,.56,h*.72,m.basalt,solid,7)
	for i in 7:
		var fork := Node3D.new()
		tree.add_child(fork)
		fork.position.y = h*(.22+i*.075)
		fork.rotation.y = i*2.4+p.x
		var size := h*(.55-i*.035)
		var branch := L.cone(fork,"quartz",Vector3(size*.29,size*.38,0),size*.11,.02,size,m.glass if i%3 else m.rose,5)
		branch.rotation.z = -.65
		L.cone(fork,"bud",Vector3(size*.38,size*.69,0),size*.047,0,size*.57,m.pale,4)
	L.cone(tree,"needle",Vector3.UP*h*.84,.65,0,h*.51,m.glass,6)


static func build(game,root: Node3D,rt: Dictionary):
	var m: Dictionary = game.mats.duplicate()
	m.glass = game._material(Color("317b85"))
	m.glass.metallic = .65
	m.glass.roughness = .16
	m.rose = game._material(Color("a44c58"))
	m.pale = game._material(Color("63ddd1"),true)
	m.sun = game._material(Color("ff9c49"),true)
	rt.m = m
	rt.marl = ShaderMaterial.new()
	rt.marl.shader = preload("res://shaders/expedition_marl.gdshader")
	L.slab(root,"black_marl",Rect2(-30,-64,60,106),0,rt.marl)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1642
	for side in [-1,1]:
		L.box(root,"rim",Vector3(29.65*side,2,-11),Vector3(.7,5,106),m.stone)
		L.box(root,"end",Vector3(0,2,-11+52.65*side),Vector3(60,5,.7),m.basalt)
		for i in 27:
			var z := 41.-i*4
			L.cone(root,"basalt_spine",Vector3(side*34,1,z),6.,2.,rng.randf_range(9,26),m.basalt,6)
			_tree(root,Vector3(side*rng.randf_range(36,58),-3,z),rng.randf_range(13,36),m,false)
		for i in 10:
			var angle := i*.16
			var base := Vector3(side*(11+sin(angle)*76),-8,-58-cos(angle)*47)
			L.cone(root,"horizon",base,15,1,rng.randf_range(53,115),m.stone,5)
		for i in 9:
			var z := 32-i*6
			var x: float = side*(6+(i*7)%17)
			if abs(z-2)<5 or abs(z-20)<4 or (side<0 and z in [14,8]):
				x = side*26
			_tree(root,Vector3(x,0,z),rng.randf_range(7,16),m,true)
		# The black survey camp and the ribbed vault at the opposite end of the valley.
		L.box(root,"tent",Vector3(side*8,1.45,31),Vector3(6,2.9,5),m.timber)
		L.cone(root,"fly",Vector3(side*8,3.65,31),5.3,.1,2.2,m.rose,4).rotation.y=PI/4
		C._lamp(root,Vector3(side*4.7,2,31),Color("ffa552"),8)
		for i in 4:
			var p := Vector3(side*12,0,-31-i*9)
			L.cylinder(root,"buried_tower",p+Vector3.UP*7,2.4,14,m.stone,true,8)
			L.cone(root,"crown",p+Vector3.UP*17,3,.13,7,m.glass,8)
			for y in [2,10,13]:
				S._ring(root,p+Vector3.UP*y,2.46,m.pale,.11)
			L.box(root,"floating_arch",Vector3(side*7,14,-31-i*9),Vector3(12,1,1),m.brass,false).rotation.z=-side*.47
		for j in 4:
			L.box(root,"camp_frame",Vector3(side*5,1.39,29+j*1.3),Vector3(.18,2.78,.16),m.brass,false)
			L.box(root,"tent_window",Vector3(side*(6.45+j),1.6,33.54),Vector3(.55,.61,.07),m.sun,false)
		for i in 9:
			L.box(root,"causeway",Vector3(side*1.63,.016,36-i*1.45),Vector3(2.98,.032,1.33),m.timber,false)
		for i in 4:
			var x: float = side*(4+i*.8)
			var high := 4.+i*.75
			L.cylinder(root,"signal_rank",Vector3(x,high*.5,-54),.28,high,m.glass,true,8)
			S._ring(root,Vector3(x,high,-54),.32,m.sun,.04)
	_growth(root,m,rng)
	# Each lens sees a different part of the buried city.
	rt.orbits = []
	for i in 4:
		var orbit = S._ring(root,Vector3(0,22,-60),10+i*2,m.sun if i==1 else m.brass,.18)
		orbit.rotation.x = PI*.5
		rt.orbits.append(orbit)
	L.cone(root,"suspended_seed",Vector3(0,21,-60),4,0,13,m.pale,7)
	L.cone(root,"seed_tip",Vector3(0,11,-60),0,4,7,m.glass,7)
	# A sheltered survey platform with an observation slit.
	L.slab(root,"lookout",Rect2(-26,13,10,8),3.2,m.stone)
	L.staircase(root,"ascent",Vector3(-6,0,18),Vector3(-16,3.2,18),3,m.dark,m.copper)
	L.staircase(root,"descent",Vector3(-21,0,3),Vector3(-21,3.2,13),3,m.dark,m.copper)
	for x in [-25,-17]:
		L.box(root,"slit",Vector3(x,5.2,13.6),Vector3(1,4,1),m.stone)
	L.box(root,"lookout_roof",Vector3(-21,7.45,14),Vector3(10,.55,3),m.stone)
	# East return path, around a fallen tower.
	L.box(root,"shaft",Vector3(13,1.65,10),Vector3(14,3.3,3),m.stone)
	for x in [7,13,19]:
		S._ring(root,Vector3(x,1.65,10),2.32,m.brass,.13).rotation.z=PI*.5
	# The Listening Wall. Two leaves slide into the cliff.
	for side in [-1,1]:
		L.box(root,"wall",Vector3(side*17,5,-24),Vector3(26,10,2),m.stone)
		for x in [5,11,17,23,28]:
			L.box(root,"flute",Vector3(side*x,5,-22.8),Vector3(.5,11,.6),m.glass)
			L.cone(root,"pipe",Vector3(side*x,11,-22.8),.6,0,2,m.pale,6)
	rt.gates = []
	for side in [-1,1]:
		rt.gates.append(L.box(root,"ear",Vector3(side*2,4.9,-24),Vector3(4,10,1),m.glass))
	C._lamp(root,Vector3(0,5,-20),Color("4adeda"),12)


static func _growth(root: Node3D,m: Dictionary,rng: RandomNumberGenerator):
	# Fan-shaped beds stay low beside the trails. One draw per colour.
	for mat in [m.glass,m.rose,m.pale]:
		var reeds := MultiMeshInstance3D.new()
		var shard := CylinderMesh.new()
		shard.radial_segments = 4
		shard.rings = 0
		shard.top_radius = 0.
		shard.bottom_radius = .1
		shard.height = 1.
		shard.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = shard
		mm.instance_count = 336 if mat==m.pale else 1120
		var bed := Vector3.ZERO
		for i in mm.instance_count:
			if i%14==0:
				bed = Vector3(rng.randf_range(4,28)*(-1 if i%28 else 1),0,rng.randf_range(-60,38))
			var size := rng.randf_range(.2,.94) if mat!=m.pale else rng.randf_range(.1,.36)
			var basis := Basis(Vector3.UP,rng.randf_range(0,TAU))*Basis(Vector3.RIGHT,rng.randf_range(-1.,1.))
			var offset := Vector3(rng.randf_range(-1.6,1.6),0,rng.randf_range(-.85,.85))
			mm.set_instance_transform(i,Transform3D(basis.scaled_local(Vector3(1,size,1)),bed+offset+basis.y*size*.45))
		reeds.multimesh = mm
		root.add_child(reeds)
