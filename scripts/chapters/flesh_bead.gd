extends RefCounted
## Between watches. Two spare eyes in their wine cups and a bead on a wire.
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const Core = preload("res://scripts/chapters/flesh_core.gd")
const Cloth = preload("res://scripts/cloth.gd")
const BASE := Vector3(-11.02,0,24.5)
const WIRE := Vector3(-10.22,1.23,24.5)
const SPAN := 1.48
# Draw the bead out and back with each eye in turn. The cloth stays where it was left.
const STOPS := {1:-SPAN, 2:0., 4:SPAN, 5:0.}


static func default_state() -> Dictionary:
	return {"eye_pass":0,"eye_bead":0.,"eyes_paired":false}


static func build(game, root: Node3D, st: Dictionary) -> void:
	st.merge(default_state())
	st.eye_pass = clampi(int(st.eye_pass),0,6)
	var m: Dictionary = Core.runtime(game).mats
	var rt := {"eyes":[], "time":0., "held":0.}
	root.set_meta("flesh_bead",rt)
	var bench := Node3D.new()
	bench.name = "rinsing_stand"
	root.add_child(bench)
	bench.position = BASE
	bench.rotation.y = PI/2
	L.box(bench,"washstand",Vector3(0,.77,.1),Vector3(3.65,.16,1.32),m.wood)
	for side: int in [-1,1]:
		var x := side*1.69
		L.box(bench,"foot",Vector3(x,.35,.1),Vector3(.18,.7,1.1),m.iron)
		L.cylinder(bench,"standard",Vector3(x,1.59,.46),.058,1.5,m.brass)
		L.cylinder(bench,"arm",Vector3(x,1.23,.63),.04,.39,m.brass).rotation.x = PI/2
		Core._sphere(bench,"finial",Vector3(x,2.35,.46),.09,m.lamp)
		var cup := Vector3(side*.64,0,0)
		L.cone(bench,"bowl",cup+Vector3.UP*1.02,.22,.49,.34,m.copper,20)
		L.cylinder(bench,"wine",cup+Vector3.UP*1.2,.46,.027,m.artery,false,24)
		S._ring(bench,cup+Vector3.UP*1.2,.48,m.brass,.033)
		var eye := Node3D.new()
		bench.add_child(eye)
		eye.position = cup+Vector3.UP*1.44
		var wet := ShaderMaterial.new()
		wet.shader = preload("res://shaders/spare_eye.gdshader")
		wet.set_shader_parameter("iris",Color("3f7470") if side<0 else Color("6b5a30"))
		wet.set_shader_parameter("seed",4.+side*1.7)
		var ball := Core._sphere(eye,"ball",Vector3.ZERO,.33,wet)
		(ball.mesh as SphereMesh).radial_segments = 48
		(ball.mesh as SphereMesh).rings = 24
		# The nerve it was lifted out by, trailing into the wine.
		var nerve := L.cylinder(eye,"nerve",Vector3(0,-.17,-.33),.045,.3,m.artery)
		nerve.rotation.x = .75
		rt.eyes.append(eye)
	L.cylinder(bench,"rod",Vector3(0,2.27,.46),.043,3.52,m.brass).rotation.z = PI/2
	rt.cloth = Cloth.hang(bench,"shade",Vector3(.64,1.68,.62),Vector2(1.09,1.2),
		Color("632135"),{"band":Color("e8ce7c"),"bands":2})
	for i in 3:
		S._ring(rt.cloth,Vector3((i-1)*.4,.6,-.08),.108,m.brass,.018).rotation.z = PI/2
	L.cylinder(bench,"wire",Vector3(0,1.23,.8),.018,3.42,m.brass).rotation.z = PI/2
	for x in [-SPAN,0.,SPAN]:
		S._ring(bench,Vector3(x,1.23,.8),.136,m.brass,.018).rotation.z = PI/2
		L.cylinder(bench,"pin",Vector3(x,.969,.74),.023,.254,m.brass)
	rt.bead = Core._sphere(bench,"bead",Vector3(0,1.23,.8),.103,game._material(Color("ff873b"),true))
	rt.bead.position.x = clampf(float(st.eye_bead),-SPAN,SPAN)
	rt.stop = S._ring(bench,Vector3(0,1.23,.8),.18,m.iris,.029)
	rt.stop.rotation.x = PI/2
	game._light(BASE+Vector3(1.65,2.6,0),Color("ffad77"),1.6,4.5)
	step(game,st,0.)


static func _near(p: Vector3) -> bool:
	return p.x>WIRE.x and p.x<WIRE.x+2.65 and absf(p.z-WIRE.z)<1.85 and absf(p.y)<1.


static func _slide(game, st: Dictionary, rt: Dictionary, delta: float) -> void:
	# Intersect the sightline with the vertical plane through the wire.
	var eye: Vector3 = game.camera.global_position
	var way: Vector3 = -game.camera.global_basis.z
	if not _near(game.player.position) or way.x>-.12:
		rt.held = 0.
		return
	var hit := eye+way*((WIRE.x-eye.x)/way.x)
	if absf(hit.y-WIRE.y)>.85:
		rt.held = 0.
		return
	var aim := clampf(WIRE.z-hit.z,-SPAN,SPAN)
	rt.bead.position.x = move_toward(rt.bead.position.x,aim,delta*1.25)
	var stop: float = STOPS[st.eye_pass]
	rt.held = rt.held+delta if absf(rt.bead.position.x-stop)<.19 else 0.
	if rt.held>=.55:
		rt.bead.position.x = stop
		st.eye_pass += 1
		rt.held = 0.
		game._sound_at("knock_glass",rt.bead.global_position,1.16)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt: Dictionary = game.level_root.get_meta("flesh_bead")
	if st.eyes_paired:
		rt.time += delta
		rt.bead.position.x = SPAN*sin(rt.time*1.14)
	elif STOPS.has(st.eye_pass) and delta>0.:
		_slide(game,st,rt,delta)
		st.eye_bead = rt.bead.position.x
	rt.stop.visible = not st.eyes_paired and STOPS.has(st.eye_pass)
	rt.stop.position.x = STOPS.get(st.eye_pass,0.)
	rt.cloth.visible = not st.eyes_paired and st.eye_pass>0
	rt.cloth.position.x = .64 if st.eye_pass<=3 else -.64
	for eye: Node3D in rt.eyes:
		var side := signf(eye.position.x)
		var follow: bool = st.eyes_paired or (rt.cloth.visible and side*rt.cloth.position.x<0.)
		eye.rotation.y = atan2(rt.bead.position.x-eye.position.x,1.05) if follow else side*.47
		eye.rotation.x = .24 if follow else -.1


static func interact(game, use := false) -> String:
	var st: Dictionary = game._state()
	if st.eyes_paired or not _near(game.player.position):
		return ""
	if STOPS.has(st.eye_pass):
		return "LOOK ALONG THE WIRE  •  REST THE BEAD IN THE BLUE RING"
	var prompt := "[ E ] COVER THE RIGHT EYE"
	if st.eye_pass==3:
		prompt = "[ E ] SLIDE THE CLOTH TO THE OTHER EYE"
	elif st.eye_pass==6:
		prompt = "[ E ] LIFT THE CLOTH AND LET GO"
	if use:
		if st.eye_pass==6:
			st.eyes_paired = true
			game._sound_at("iron_release",WIRE,1.25)
		else:
			st.eye_pass += 1
			game._sound_at("page",WIRE,.8)
		step(game,st,0.)
	return prompt
