extends RefCounted
## Eight cords on the watchroom hooks. The ninth is wound round a pair of sticks.
const L = preload("res://scripts/level_builder.gd")
const Cloth = preload("res://scripts/cloth.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const BENCH := Vector3(-55, 0, 3.6)
const FORK := Vector3(-56, 0, 15)
const PEG := Vector3(-38, 0, 15)
const GOLD := Color("ffda85")
# Old colours, seven winters on a wall.
const RED := Color("6e241c")
const STRAW := Color("a08554")


static func default_state() -> Dictionary:
	return {"kite_taken":false, "kite_tail":false, "kite_set":false, "kite_flown":false}


static func build(game, root: Node3D, st: Dictionary) -> void:
	st.merge(default_state())
	var m: Dictionary = game.mats
	var kite := Node3D.new()
	root.add_child(kite)
	kite.name = "watch_kite"
	var rt := {"kite":kite, "time":0., "lift":float(st.kite_flown)}
	root.set_meta("briar_kite",rt)
	# Cut from the same striped cloth as the scraps on the peg.
	for side: int in [-1,1]:
		var cloth := Cloth.hang(kite,"sail",Vector3(side*.25,0,0),Vector2(.5,1.7),
			RED if side<0 else STRAW,{"bands":2,"band":STRAW if side<0 else RED})
		var mesh := cloth.mesh as PlaneMesh
		var arrays := mesh.get_mesh_arrays()
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			var v := verts[i]
			var breadth := 1.-absf(v.y-.26)/(.59 if v.y>.26 else 1.11)
			v.x = (v.x+side*.25)*breadth*1.5-side*.25
			v.z = -.14*absf(v.x+side*.25)
			verts[i] = v
		arrays[Mesh.ARRAY_VERTEX] = verts
		cloth.mesh = ArrayMesh.new()
		cloth.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	L.cylinder(kite,"spine",Vector3(0,0,.015),.021,1.76,m.timber)
	L.cylinder(kite,"spar",Vector3(0,.26,.02),.018,1.5,m.timber).rotation.z = PI/2
	for i in 5:
		S._ring(kite,Vector3(0,-.41+i*.038,.015),.04,m.brass,.014)
	rt.tail = _ribbons(kite,Vector3(0,-.85,0))
	rt.scraps = _ribbons(root,PEG+Vector3.UP*1.38)
	rt.scraps.rotation.y = -PI/2
	# The spare fork props the sail up beside the bench.
	L.cylinder(root,"prop",BENCH+Vector3(-.36,.57,0),.052,1.14,m.timber)
	L.cylinder(root,"prop_bar",BENCH+Vector3(-.31,1.1,0),.04,.79,m.timber).rotation.x = PI/2
	var gold: Material = game._material(GOLD,true)
	for p: Vector3 in [FORK,PEG]:
		L.cylinder(root,"stake",p+Vector3.UP*.68,.075,1.36,m.timber)
		L.cylinder(root,"cleat",p+Vector3.UP*1.34,.05,.64,m.brass).rotation.x = PI/2
		for h in [.96,1.05,1.14]:
			L.cylinder(root,"binding",p+Vector3.UP*h,.08,.035,gold)
		game._light(p+Vector3.UP*1.65,GOLD,1.15,4.)
	rt.line = L.cylinder(root,"kite_line",Vector3.ZERO,.012,1.,gold,false,6)
	step(game,st,0.)


static func _ribbons(parent: Node3D, at: Vector3) -> Node3D:
	var tail := Node3D.new()
	parent.add_child(tail)
	tail.position = at
	for side: int in [-1,1]:
		var strip := Cloth.hang(tail,"strip",Vector3(side*.14,-.58,0),Vector2(.15,1.2),
			RED if side<0 else STRAW,{"bands":2,"wind":.17,"torn":.08})
		strip.rotation.z = side*.23
	return tail


static func _in_yard(p: Vector3) -> bool:
	return absf(p.z-FORK.z)<4.5 and absf(p.y)<1. and p.x> -59 and p.x<PEG.x+2.


static func step(game, st: Dictionary, delta: float) -> void:
	var rt: Dictionary = game.level_root.get_meta("briar_kite")
	var kite: Node3D = rt.kite
	rt.scraps.visible = not st.kite_tail
	kite.visible = not st.kite_taken or st.kite_set
	rt.tail.visible = st.kite_set
	rt.line.visible = st.kite_set
	if not st.kite_set:
		kite.position = BENCH+Vector3.UP*.866
		kite.rotation = Vector3(-.21,PI/2,0)
		return
	var p: Vector3 = game.player.position
	var tied: bool = st.kite_flown
	var pull := clampf((p.x-FORK.x-1.)/15.,0.,1.) if _in_yard(p) else 0.
	if tied:
		pull = 1.
	rt.lift = move_toward(rt.lift,pull,delta*.32)
	var h: float = rt.lift
	rt.time += delta
	var t: float = rt.time
	kite.position = FORK+Vector3(.2+2.*h,1.46+h*(12.+.56*sin(t*1.9)),h*1.2*sin(t))
	kite.rotation = Vector3(-.22+.74*h,PI/2,h*.24*sin(t*2.6))
	rt.tail.rotation.x = lerpf(1.45,.3,smoothstep(0.,.15,h))
	var hand := PEG+Vector3.UP*1.35 if tied else p+Vector3.UP*.96
	if not tied and not _in_yard(p):
		hand = FORK+Vector3.UP*1.35
	var d := kite.position-hand
	rt.line.position = hand+d*.5
	rt.line.scale.y = maxf(.01,d.length())
	rt.line.quaternion = Quaternion(Vector3.UP,d.normalized())


static func interact(game, use := false) -> String:
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.position
	if st.kite_flown:
		return ""
	var rt: Dictionary = game.level_root.get_meta("briar_kite")
	if not st.kite_taken and p.distance_to(BENCH)<2. and p.x>BENCH.x:
		if use:
			st.kite_taken = true
			game._sound_at("step_wood",BENCH,.86)
			game._message("SOUTH YARD  •  STRIPED TAIL ON THE EAST PEG" if not st.kite_tail else "SET IT ON THE WEST FORK IN THE SOUTH YARD")
		return "[ E ] TAKE THE WATCHMAN’S KITE"
	if not _in_yard(p):
		return ""
	if p.distance_to(PEG)<2. and not st.kite_tail:
		if use:
			st.kite_tail = true
			game._sound_at("page",PEG,.7)
			game._message("SET THE KITE ON THE WEST FORK" if st.kite_taken else "KITE BY THE BENCH UNDER THE WEST WALK")
		return "[ E ] UNWIND THE STRIPED TAIL"
	if not st.kite_set:
		if p.distance_to(FORK)>2.:
			return ""
		if not st.kite_taken or not st.kite_tail:
			return "KITE BY THE BENCH UNDER THE WEST WALK" if not st.kite_taken else "TAIL ON THE EAST PEG"
		if use:
			st.kite_set = true
			game._sound_at("key_turn",FORK)
		return "[ E ] KNOT THE TAIL AND SET THE KITE"
	if p.distance_to(PEG)>=2.:
		return "WALK BACK TO THE EAST PEG  •  PAY OUT THE LINE"
	if rt.lift<.95:
		return "THE WIND IS TAKING IT"
	if use:
		st.kite_flown = true
		game._sound_at("wind_gust",PEG,.9)
		game._message("THE LINE HOLDS")
	return "[ E ] MAKE THE LINE FAST"
