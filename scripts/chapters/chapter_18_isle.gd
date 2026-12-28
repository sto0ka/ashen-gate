extends RefCounted

const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const C = preload("res://scripts/chapters/house_court.gd")
const Ferry = preload("res://scripts/chapters/isle_ferry.gd")
const Told = preload("res://scripts/chapters/told_things.gd")
const PARTS := {
	"village":preload("res://scripts/chapters/isle_village.gd"),
	"witness":preload("res://scripts/chapters/isle_witness.gd"),
	"forge":preload("res://scripts/chapters/isle_forge.gd"),
	"story":preload("res://scripts/chapters/isle_story.gd"),
	"brake":preload("res://scripts/chapters/isle_brake.gd"),
	"answer":preload("res://scripts/chapters/isle_answer.gd"),
	"vista":preload("res://scripts/chapters/isle_vista.gd"),
}
const VILLAGE := Vector3(-14,0,30)
const FORGE := Vector3(14,0,-8)
const PASS := Vector3(0,0,-31)
const FOX := Vector3(11,0,43)
const STRINGS := Vector3(-11,0,-19)
const MILESTONES := {"village_done":"House of Reed","forge_done":"House of Ash","witness_done":"The Last Witness","isle_done":"Two Blades"}


static func default_state() -> Dictionary:
	var st := {"gust":0.0,"isle_fox":false,"isle_strings":false,"isle_choice":""}
	for key in MILESTONES:
		st[key] = false
	for part in PARTS.values():
		if part.has_method("default_state"):
			st.merge(part.default_state())
	return st


static func build(game,st: Dictionary):
	var root: Node3D = game.level_root
	var m: Dictionary = game.mats
	var env: Environment = game.world_env
	env.fog_density = .004
	env.volumetric_fog_density = .002
	env.fog_light_color = Color("c1d7d5")
	env.volumetric_fog_albedo = Color("f5d8ad")
	env.ambient_light_color = Color("e3e2db")
	env.ambient_light_energy = .91
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("horizon",Color("ffda91"))
	sky.set_shader_parameter("zenith",Color("3775a3"))
	var rt := {"lacquer":preload("res://scripts/surfaces.gd").grain(game._material(Color("aa3320")), "timber"),"time":0.0}
	root.set_meta("isle",rt)
	L.slab(root,"causeway",Rect2(-14,-32,28,94),0,m.floor)
	# The south sea wall belongs to the landing hoist (isle_brake), which loads through it.
	for side in [-1,1]:
		var z := 30 if side<0 else -8
		for span in [Vector2(-32,z-4),Vector2(z+4,61.4)]:
			var mid: float = (span.x+span.y)*.5
			L.box(root,"sea_wall",Vector3(side*13.7,1.35,mid),Vector3(.6,2.7,span.y-span.x),m.stone)
			L.box(root,"coping",Vector3(side*13.7,2.74,mid),Vector3(.76,.12,span.y-span.x),m.dark,false)
		L.box(root,"north_wall",Vector3(side*8.7,2.5,-31.7),Vector3(9.4,5,.6),m.basalt)
		_arch(game,Vector3(side*13,0,z),-side*PI/2,"HOUSE OF REED" if side<0 else "HOUSE OF ASH")
	_arch(game,PASS,0,"THE LAST WITNESS")
	rt.gate = L.box(root,"wind_gate",PASS+Vector3.UP*2.5,Vector3(8,5,.34),m.timber)
	for i in range(-3,4):
		L.box(rt.gate,"reed",Vector3(i,0,.19),Vector3(.1,5,.1),m.brass,false)
	Ferry.build(game,true)
	_secrets(game,root,rt,st)
	rt.paper = game._material(Color("ffbd61"),true)
	_fields(root,rt,m)
	_groves(game,root,rt)
	for part in PARTS.values():
		part.build(game,root,st)
	preload("res://scripts/chapters/isle_dressing.gd").build(game,root)
	for key in MILESTONES:
		rt[key] = st[key]
	_sync(game,st)


static func _arch(game,p:Vector3,angle:float,title:String):
	var arch := Node3D.new()
	game.level_root.add_child(arch)
	arch.position = p
	arch.rotation.y = angle
	var m: Dictionary = game.mats
	var red = game.level_root.get_meta("isle").lacquer
	for side in [-1,1]:
		L.cylinder(arch,"pillar",Vector3(side*4.4,3,0),.37,6,red,true)
		L.cylinder(arch,"foot",Vector3(side*4.4,.47,0),.44,.94,m.basalt)
		L.box(arch,"eave",Vector3(side*5.7,6.46,0),Vector3(2,.32,1.15),m.dark,false).rotation.z = side*.24
		C._lamp(arch,Vector3(side*3.54,3,.24),Color("ffb355"),5)
	L.box(arch,"lintel",Vector3(0,5.45,0),Vector3(10,.84,.62),red)
	L.box(arch,"ridge",Vector3(0,6.22,0),Vector3(9.6,.32,1.15),m.dark,false)
	S.sign_at(arch,Vector3(0,5.45,.33),title,0,.009)


static func _sync(game,st):
	var rt: Dictionary = game.level_root.get_meta("isle")
	rt.gate.visible = not (st.village_done and st.forge_done)
	rt.gate.collision_layer = L.LAYER_WORLD if rt.gate.visible else 0
	for key in MILESTONES:
		if st[key] and not rt[key]:
			rt[key] = true
			game._objective()
			game._on_checkpoint_reached("isle_"+key,MILESTONES[key])


static func step(game,st,delta:float):
	var calm: bool = st.gust<.65
	st.gust = fposmod(float(st.gust)+delta/12.,1.)
	if calm and st.gust>=.65 and absf(game.player.position.x)<14 and game.player.position.z> -32:
		game._sound_at("wind_gust",game.player.position+Vector3.UP*4,.91)
	_breeze(game,st,delta)
	Ferry.step(game)
	for part in PARTS.values():
		part.step(game,st,delta)
	_sync(game,st)


static func interact(game,use:=false) -> String:
	var secret := _discover(game,use)
	if secret!="":
		return secret
	var s := Ferry.interact(game,use,true)
	if s!="":
		return s
	var st: Dictionary = game._state()
	for key in PARTS:
		if key=="vista":
			continue
		var hint: String = PARTS[key].interact(game,false)
		if hint!="":
			if use:
				PARTS[key].interact(game,true)
				_sync(game,st)
			return hint
	if game.player.position.distance_to(PASS)<2.6 and not (st.village_done and st.forge_done):
		return "THE PASS NEEDS BOTH HALVES"
	return ""


static func guide(game,st:Dictionary) -> Dictionary:
	var p: Vector3 = game.player.position
	if st.get("passage_book",false):
		return {"text":"THE STORY IS TOLD  ·  WALK WHERE YOU LIKE","target":null}
	if st.isle_done:
		return {"text":"TAKE THE FERRY HOME" if Ferry.Ending.due(game) else "SAIL BACK TO THE BRIARS","target":Ferry.SHORE}
	if st.witness_done:
		return PARTS.story.guide(st)
	if st.village_done and st.forge_done:
		if p.z <= -32:
			return PARTS.witness.guide(st)
		return {"text":"CROSS THE NORTH PASS","target":PASS}
	if not st.forge_done and (st.village_done or p.x>12 or (p.z<4 and p.x>=-14)):
		if p.x>14:
			return PARTS.forge.guide(st)
		return {"text":"ENTER THE CLIFF FORGE","target":FORGE}
	if p.x < -14:
		return PARTS.village.guide(st)
	return {"text":"FIND THE FISHING CREW","target":VILLAGE}


static func status(st: Dictionary) -> String:
	return "BLADES %d/2   •   %s" % [int(st.village_done)+int(st.forge_done),"GALE" if st.gust>=.65 else "WIND IN %ds" % ceili((.65-st.gust)*12)]


static func _secrets(game,root,rt,st):
	var m: Dictionary = game.mats
	var pale = game._material(Color("ffebba"))
	var amber = game._material(Color("d97328"))
	# A low shrine behind a split screen of woven reeds.
	L.box(root,"screen",FOX+Vector3(-3,1,-1.6),Vector3(.25,2,6.4),m.timber)
	L.box(root,"offering",FOX+Vector3(0,.35,-1),Vector3(1.6,.7,.85),m.stone)
	for x in [-.6,.6]:
		L.box(root,"post",FOX+Vector3(x,1.4,-1.2),Vector3(.09,1.4,.09),rt.lacquer)
	L.box(root,"cap",FOX+Vector3(0,2.13,-1.2),Vector3(1.88,.17,.74),m.dark)
	rt.fox = Node3D.new()
	root.add_child(rt.fox)
	rt.fox.position = FOX+Vector3(0,.7,-1) if st.isle_fox else Vector3(3,0,47)
	var f = rt.fox
	L.box(f,"body",Vector3(0,.33,0),Vector3(.32,.36,.6),amber,false)
	for sign_x in [-1,1]:
		for z in [-.2,.2]:
			L.box(f,"paw",Vector3(sign_x*.1,.11,z),Vector3(.09,.22,.1),m.dark,false)
		L.cone(f,"ear",Vector3(sign_x*.14,.84,.22),.116,.0,.28,amber,4)
		L.box(f,"eye",Vector3(sign_x*.115,.64,.394),Vector3(.052,.038,.04),m.dark,false)
	L.box(f,"head",Vector3(0,.6,.22),Vector3(.4,.31,.34),amber,false)
	L.box(f,"muzzle",Vector3(0,.53,.44),Vector3(.21,.13,.16),pale,false)
	L.box(f,"nose",Vector3(0,.55,.54),Vector3(.085,.07,.06),m.dark,false)
	rt.tail = Node3D.new()
	f.add_child(rt.tail)
	rt.tail.position = Vector3(0,.25,-.22)
	rt.tail.rotation.x = -.96
	L.cone(rt.tail,"brush",Vector3.UP*.33,.055,.155,.66,amber,7)
	L.cone(rt.tail,"snow",Vector3.UP*.8,.155,.0,.29,pale,7)
	rt.follow = st.isle_fox
	rt.gift = Told.fox_gift(root,FOX+Vector3(0,.7,-1),m,st.isle_fox)
	rt.notes = 0
	# Shelter, with the lute on the seaward face of the partition.
	L.box(root,"pavilion_roof",STRINGS+Vector3(1,3.55,0),Vector3(6,.45,7),m.dark)
	for x in [-1.4,3.4]:
		for z in [-2.8,2.8]:
			L.cylinder(root,"post",STRINGS+Vector3(x,1.7,z),.18,3.4,rt.lacquer,true)
	L.box(root,"reed_mat",STRINGS+Vector3(2.7,1.25,-1.9),Vector3(.18,2.5,3.2),m.timber)
	var lute := Node3D.new()
	root.add_child(lute)
	lute.position = STRINGS+Vector3(-1.1,.1,0)
	lute.rotation = Vector3(-.18,PI/2,.12)
	L.box(lute,"resonator",Vector3(0,.39,0),Vector3(.74,.74,.24),m.timber,false)
	L.box(lute,"skin",Vector3(0,.39,.125),Vector3(.66,.66,.02),pale,false)
	L.box(lute,"neck",Vector3(0,1.4,0),Vector3(.135,1.7,.15),m.dark,false)
	Told.lute_mountain(lute)
	for i in 3:
		L.box(lute,"peg",Vector3(0,1.88+i*.14,0),Vector3(.39,.07,.07),m.brass,false)
		L.box(lute,"string",Vector3((i-1)*.044,1.17,.152),Vector3(.012,2,.01),m.copper,false)


static func _breeze(game,st,delta:float):
	var rt: Dictionary = game.level_root.get_meta("isle")
	rt.time += delta
	# When nothing is asked of him any more, the grass leans to the water.
	var asked: Variant = guide(game,st).target
	var target: Vector3 = asked if asked != null else Ferry.SHORE
	rt.reeds.set_shader_parameter("goal",Vector2(target.x,target.z))
	rt.reeds.set_shader_parameter("clock",rt.time)
	rt.reeds.set_shader_parameter("gale",smoothstep(.55,.68,st.gust)*(1.-smoothstep(.94,1.,st.gust)))
	rt.tail.rotation.z = .23*sin(4*rt.time)
	if game.player.position.distance_to(rt.fox.position)<4.8:
		rt.follow = true
	if rt.follow:
		var end := FOX+Vector3(0,.7,-1)
		var dest := Vector3(10,0,46) if rt.fox.position.x<9.95 else end
		rt.fox.position = rt.fox.position.move_toward(dest,delta*3.6)
		rt.fox.rotation.y = PI/2 if dest!=end else (PI if rt.fox.position!=end else 0.)
	if rt.notes>0 and rt.time>=rt.next:
		game._sound_at("isle_pluck",STRINGS,[1.4983,1.7818,1.4983,1.1892,1.][5-rt.notes])
		rt.next = rt.time+.32
		rt.notes -= 1


static func _discover(game,use:bool) -> String:
	var st: Dictionary = game._state()
	var rt: Dictionary = game.level_root.get_meta("isle")
	if game.player.position.distance_to(FOX)<1.85 and not st.isle_fox:
		if use:
			rt.follow = true
			st.isle_fox = true
			rt.gift.visible = true
			game._sound("vo_chime_echo")
			game._story_event("isle_fox","THE LITTLE GUIDE","I left a copper for the keeper of the shrine. When I turned back there were four muddy prints and a small, very clean fish.","AN OFFERING ACCEPTED")
		return "[ E ] LEAVE A COPPER"
	if game.player.position.distance_to(STRINGS)<1.85 and rt.notes==0:
		if use:
			rt.notes = 5
			rt.next = rt.time
			if not st.isle_strings:
				st.isle_strings = true
				game._story_event("isle_strings","A SONG FOR THREE STRINGS","A traveller left her instrument under the eaves. A mountain was scratched into its skin. I picked out five notes and the wind took the last one.","FIVE NOTES ON THE WIND")
		return "[ E ] PLUCK THE TRAVELLER’S STRINGS"
	return ""


static func _fields(root:Node3D,rt:Dictionary,m:Dictionary):
	var rng := RandomNumberGenerator.new()
	rng.seed = 1818
	var stems: Array[Transform3D] = []
	for i in 7200:
		var z := rng.randf_range(-29.,56.)
		var x := rng.randf_range(-13.,13.)
		if absf(x)<1.8+.5*sin(z*.55) or (x<0 and absf(z-30)<3) or (x>0 and absf(z+8)<3):
			continue
		if x < -2.5 and z > 55.5:
			continue
		if (x < -6 and absf(z+19)<4) or (x > 7 and absf(z-44)<3) or Vector2(x+4,z-48).length()<2:
			continue
		var rot := Basis(Vector3.UP,rng.randf()*PI)
		var h := rng.randf_range(.68,1.28)+.2*sin(z*.72+x*.41)
		stems.append(Transform3D(rot.scaled_local(Vector3(.13,h,1)),Vector3(x,h*.5,z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = stems.size()
	for i in stems.size():
		mm.set_instance_transform(i,stems[i])
	var fields := MultiMeshInstance3D.new()
	fields.multimesh = mm
	fields.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rt.reeds = ShaderMaterial.new()
	rt.reeds.shader = preload("res://shaders/isle_reeds.gdshader")
	fields.material_override = rt.reeds
	root.add_child(fields)
	for side in [-1,1]:
		for z in [-26,-13,0,12,24,37,51]:
			var base := Vector3(side*2.7,0,z)
			L.cylinder(root,"waylight",base+Vector3.UP*.55,.16,1.1,m.basalt,false,6)
			L.box(root,"lamp",base+Vector3.UP*1.28,Vector3(.37,.47,.37),rt.paper,false)
			L.cone(root,"hat",base+Vector3.UP*1.64,.55,.11,.3,m.dark,4)
	for i in 82:
		L.box(root,"path",Vector3(sin(i*.56)*.38,.01,53-i),Vector3(rng.randf_range(1.6,2.7),.018,.87),m.stone,false).rotation.y = rng.randf_range(-.08,.08)


static func _groves(game,root,rt):
	var rng := RandomNumberGenerator.new()
	rng.seed = 18181
	var leaves: Array = [[],[],[]]
	var bark = game._material(Color("35242a"))
	var colors := [Color("a12612"),Color("dd4813"),Color("f68e22")]
	for pos in [Vector2(-8,51),Vector2(9,36),Vector2(-8,24),Vector2(8,13),Vector2(-8,3),Vector2(9,-19),Vector2(-8,-26)]:
		# The main boughs turn inland, away from the salt wind.
		var foot := Vector3(pos.x,0,pos.y)
		var sign_x := signf(pos.x)
		var fork := foot + Vector3(-sign_x*1.1,3.2,.45)
		_branch(root,foot,fork,.43,bark,true)
		for i in 6:
			var angle := TAU*i/6
			var elbow := fork+Vector3(cos(angle)*1.3-sign_x*.64,rng.randf_range(.3,2.3),sin(angle)*1.1)
			var tip := elbow+Vector3(cos(angle)*1.68,.85,sin(angle)*1.68)
			_branch(root,fork,elbow,.19,bark,false)
			_branch(root,elbow,tip,.115,bark,false)
			for j in 40:
				var offset := Vector3(rng.randfn()*.92,rng.randfn()*.38,rng.randfn()*.86)
				var basis := Basis(Vector3.UP,rng.randf()*TAU)*Basis(Vector3.RIGHT,rng.randf_range(-.35,.35))
				var scale := rng.randf_range(.36,1.27)
				var tint := clampi(roundi(1+offset.y*2+rng.randfn()*.55),0,2)
				if j%5==0:
					var spread := .72+scale*.52
					leaves[tint].append(Transform3D(basis.scaled_local(Vector3(spread,.52*spread,spread)),tip+offset))
	const Foliage = preload("res://scripts/foliage.gd")
	for i in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Foliage.crown(26)
		mm.instance_count = leaves[i].size()
		for j in leaves[i].size():
			mm.set_instance_transform(j,leaves[i][j])
		var layer := MultiMeshInstance3D.new()
		layer.multimesh = mm
		layer.material_override = Foliage.material(colors[i],colors[i].darkened(.62),.06)
		root.add_child(layer)
	rt.paper.emission_energy_multiplier = .37


static func _branch(root,a:Vector3,b:Vector3,r:float,mat,solid:bool):
	var trunk := L.cylinder(root,"maple",(a+b)*.5,r,a.distance_to(b),mat,solid,7)
	trunk.quaternion = Quaternion(Vector3.UP,a.direction_to(b))
