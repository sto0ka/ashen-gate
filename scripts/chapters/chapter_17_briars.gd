extends RefCounted

const Signs = preload("res://scripts/signs.gd")
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const C = preload("res://scripts/chapters/house_court.gd")
const Ferry = preload("res://scripts/chapters/isle_ferry.gd")
const Road = preload("res://scripts/chapters/briar_road.gd")
const Dressing = preload("res://scripts/chapters/briar_dressing.gd")
const PARTS := {
	"keep":preload("res://scripts/chapters/briar_keep.gd"),
	"kite":preload("res://scripts/chapters/briar_kite.gd"),
	"barrow":preload("res://scripts/chapters/briar_barrow.gd"),
	"duel":preload("res://scripts/chapters/briar_duel.gd"),
	"oath":preload("res://scripts/chapters/briar_oath.gd"),
	"vista":preload("res://scripts/chapters/briar_vista.gd"),
	"lesson":preload("res://scripts/chapters/briar_lesson.gd"),
}
const CAIRN := Vector3(5,0,15)
const EMBER := Vector3(-11,0,22)
const MESSAGE := Vector3(11,0,36)
const GATE := Vector3(0,0,-17.5)
const MILESTONES := {"keep_done":"Iron Thorn","barrow_done":"Silver Thorn","duel_done":"The fallen crown","briars_done":"The oath"}


static func default_state() -> Dictionary:
	var st := {"keep_done":false,"barrow_done":false,"duel_done":false,"briars_done":false,
		"briars_choice":"","rests":0,"briar_ember":false,"briar_message":false}
	for key in PARTS:
		if key!="vista":
			st.merge(PARTS[key].default_state())
	return st


static func build(game,st: Dictionary):
	st.rests = clampi(int(st.get("rests",0)),0,1+int(st.keep_done)+int(st.barrow_done))
	var root: Node3D = game.level_root
	var m: Dictionary = game.mats
	var env: Environment = game.world_env
	env.fog_density = .007
	env.volumetric_fog_density = .004
	env.fog_light_color = Color("a27461")
	env.volumetric_fog_albedo = Color("ad837a")
	env.ambient_light_color = Color("c7bdd6")
	env.ambient_light_energy = .86
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("horizon",Color("ffad60"))
	sky.set_shader_parameter("zenith",Color("251a35"))
	var rt := {"time":0.,"lit":game._material(Color("ff983e"),true)}
	root.set_meta("briars",rt)
	L.slab(root,"pilgrim_road",Rect2(-14,-18,28,62),0,m.floor)
	L.box(root,"south_wall",Vector3(0,2,43.7),Vector3(28,4,.6),m.basalt)
	for side in [-1,1]:
		for span in [Vector2(-18,-3.5),Vector2(3.5,43.4)]:
			var mid: float = (span.x+span.y)*.5
			L.box(root,"rampart",Vector3(side*13.7,2,mid),Vector3(.6,4,span.y-span.x),m.basalt)
			for j in int((span.y-span.x)/2.):
				L.box(root,"merlon",Vector3(side*13.7,4.52,span.x+1+j*2),Vector3(.67,1.04,1.03),m.stone,false)
		L.box(root,"north_wall",Vector3(side*8.465,3,-17.65),Vector3(9.9,6,.7),m.stone)
		for z in [-16,-4.65,4.65,16,32]:
			var h := 7. if z==-16 else 4.5
			var p := Vector3(side*(4.25 if z==-16 else 8),0,z)
			L.cylinder(root,"buttress",p+Vector3.UP*h*.5,.72,h,m.stone,true,8)
			for y in [.3,h-.4]:
				L.cylinder(root,"band",p+Vector3.UP*y,.82,.25,m.brass)
			L.cone(root,"spire",p+Vector3.UP*(h+1.8),.94,.04,3.6,m.basalt,8)
			C._lamp(root,p+Vector3(-side,2,.5),Color("ffa861"),5.)
		var arch := L.vaulted_rib(root,Vector3(side*13,3,0),8,4,m.stone,m.brass)
		arch.rotation.y = PI/2
		S.sign_at(root,Vector3(side*12.9,5,0),"HILL KEEP" if side<0 else "WIND BARROWS",-side*PI/2,.009)
	L.vaulted_rib(root,Vector3(0,6,-16),8.5,4.5,m.stone,m.brass)
	# A screen conceals the ashes from the approach.
	L.staircase(root,"processional",Vector3(-10,0,35),Vector3(-10,3.4,27),4,m.stone,m.iron)
	L.slab(root,"wayside_roof",Rect2(-12,17,4,10),3.4,m.stone,.48)
	L.staircase(root,"return_steps",Vector3(-10,3.4,17),Vector3(-10,0,9),4,m.stone,m.iron)
	for z in [17.5,26.5]:
		L.box(root,"arch_foot",Vector3(-10,1.46,z),Vector3(4,2.92,.8),m.stone)
	L.box(root,"screen",Vector3(-8.35,1.46,23.55),Vector3(.6,2.92,6.1),m.stone)
	L.box(root,"false_end",Vector3(9,1.8,35),Vector3(.7,3.6,7),m.stone)
	L.box(root,"return_wall",Vector3(11.375,1.8,31.85),Vector3(4.05,3.6,.7),m.stone)
	preload("res://scripts/chapters/told_things.gd").helpful_stranger(root,MESSAGE,Vector3(11.2,1.35,32.21))
	preload("res://scripts/chapters/told_things.gd").ember_seat(root,EMBER+Vector3(0,0,1.45),m)
	L.cylinder(root,"ashes",EMBER+Vector3.UP*.17,.73,.34,m.dark)
	for i in 11:
		var p := EMBER+Vector3(.43,.34,0).rotated(Vector3.UP,i*TAU/11)
		L.cone(root,"coal",p,.15,.025,.3+.19*sin(2*i),rt.lit,6)
	var blade := Node3D.new()
	root.add_child(blade)
	blade.position = EMBER
	blade.rotation.z = -.28
	L.box(blade,"blade",Vector3(0,.9,0),Vector3(.16,1.32,.06),m.iron,false)
	L.box(blade,"guard",Vector3(0,1.5,0),Vector3(.65,.08,.12),m.brass,false)
	L.cylinder(blade,"grip",Vector3(0,1.77,0),.066,.49,m.timber)
	C._lamp(root,EMBER+Vector3.UP,Color("ff6426"),4)
	for i in 5:
		L.cylinder(root,"cairn",CAIRN+Vector3.UP*(.15+.3*i),.95-.13*i,.3,m.stone,true,7)
	rt.fire = C._lamp(root,CAIRN+Vector3.UP*2,Color("ffba52"),7)
	rt.halo = S._ring(root,CAIRN+Vector3.UP*1.99,.47,rt.lit,.047)
	rt.halo.rotation.x = PI/2
	Signs.board(S.sign_at(root,CAIRN+Vector3(0,2.85,-.75),"PILGRIM’S REST",0,.005),0,m,{"post":2.85,"glow":true})
	_verges(game,root)
	_battlements(game,root)
	Road.build(game,true)
	Ferry.build(game,false)
	for part in PARTS.values():
		part.build(game,root,st)
	Dressing.build(game,root)
	for key in MILESTONES:
		rt[key] = st[key]
	_sync(game,st)


static func _rests(st: Dictionary) -> int:
	return 1+int(st.keep_done)+int(st.barrow_done)-int(st.rests)


static func _sync(game,st: Dictionary):
	var rt: Dictionary = game.level_root.get_meta("briars")
	rt.halo.visible = _rests(st)>0
	rt.fire.visible = rt.halo.visible
	for key in MILESTONES:
		if st[key] and not rt[key]:
			rt[key] = true
			game._objective()
			game._on_checkpoint_reached("briar_"+key,MILESTONES[key])


static func step(game,st: Dictionary,delta: float):
	var rt: Dictionary = game.level_root.get_meta("briars")
	rt.time += delta
	rt.halo.rotation.y = rt.time*.6
	rt.fire.light_energy = 2.2+.24*sin(rt.time*6)
	for key in PARTS:
		PARTS[key].step(game,st,delta)
	_sync(game,st)


static func interact(game,use := false) -> String:
	var st: Dictionary = game._state()
	var ferry := Ferry.interact(game,use,false)
	if ferry!="":
		return ferry
	var road := Road.interact(game,use,true)
	if road!="":
		return road
	var p: Vector3 = game.player.position
	if p.distance_to(CAIRN)<2.35:
		if _rests(st)<=0:
			if use:
				game._sound("wind_gust", 0.8)
			return "CAIRN COLD  •  EACH THORN KINDLES A REST" if not (st.keep_done and st.barrow_done) else "THE CAIRN IS COLD"
		if use:
			st.rests += 1
			game.hp = game.max_hp
			game.mana = game.max_mana
			game.green_mana = game.max_mana
			game.flasks = maxi(game.flasks, 3)
			game._sound("vo_chime_echo")
			_sync(game,st)
			game._on_checkpoint_reached("briar_rest_"+str(st.rests),"Pilgrim’s Rest")
		return "[ E ] REST AND SAVE  •  %d LEFT" % _rests(st)
	if p.distance_to(EMBER)<1.8 and not st.briar_ember:
		if use:
			st.briar_ember = true
			game._story_event("briar_ember","THE LAST COAL","A blade planted point down in a bed of ash. Somebody sat by it long enough to wear two hollows in the stone. I warmed my hands in their place.","A LITTLE WARMTH REMAINS")
			game.hp = mini(game.max_hp, game.hp + 20)
			game._refresh_hud_numbers()
			game._sound("iron_release")
		return "[ E ] WARM YOUR HANDS"
	if p.distance_to(MESSAGE)<1.7 and not st.briar_message:
		if use:
			st.briar_message = true
			game._story_event("briar_message","A HELPFUL STRANGER","The orange cuts in the paving say ‘A door, if struck.’ The wall above them is perfectly smooth. Except for the dents.","A DOOR, IF STRUCK")
			game._sound("vo_chime_echo")
		return "[ E ] TRACE THE ORANGE CUTS"
	var lesson: String = PARTS.lesson.interact(game,false)
	if lesson!="":
		if use:
			PARTS.lesson.interact(game,true)
			_sync(game,st)
		return lesson
	for key in ["oath","duel","keep","kite","barrow"]:
		var hint: String = PARTS[key].interact(game,false)
		if hint!="":
			if use:
				PARTS[key].interact(game,true)
				_sync(game,st)
			return hint
	return ""


static func guide(game,st: Dictionary) -> Dictionary:
	if game.level_states.get("ch18_isle",{}).get("passage_book",false):
		return {"text":"THE STORY IS TOLD  ·  WALK WHERE YOU LIKE","target":null}
	if st.briars_done:
		return {"text":"TAKE THE NORTH FERRY","target":Ferry.PIER}
	if st.duel_done:
		return PARTS.oath.guide(st)
	var p: Vector3 = game.player.position
	if p.z >= -22 and p.x < -14 and (p.y>2 or not st.keep_done):
		return PARTS.keep.guide(st)
	if p.z >= -22 and p.x > 14:
		return PARTS.barrow.guide(st)
	if st.keep_done and st.barrow_done:
		if p.z >= -18:
			return {"text":"CROSS THE HEDGE GATE","target":GATE}
		return PARTS.duel.guide(st)
	if st.keep_done or (p.x>10 and not st.barrow_done):
		return PARTS.barrow.guide(st)
	return {"text":"IRON THORN  •  ENTER THE WEST KEEP","target":PARTS.keep.ENTRY}


static func status(st: Dictionary) -> String:
	if st.briars_done:
		return PARTS.oath.status(st)
	return "THORNS  %d/2    RESTS  %d" % [int(st.keep_done)+int(st.barrow_done),_rests(st)]


# Roadside memorials. Leave bare paving along the old wheel tracks, the
# crossing and the paths to the two side arches.
static func _verges(game,root: Node3D):
	var rng := RandomNumberGenerator.new()
	rng.seed = 1742
	var stone: Material = game.mats.basalt
	var grass: Array[Transform3D] = []
	var petals: Array[Transform3D] = []
	var markers: Array[Transform3D] = []
	var cords: Array[Transform3D] = []
	for side in [-1,1]:
		for j in 1000:
			var z := rng.randf_range(-15.7,38.)
			var x: float = side*rng.randf_range(2.3+sin(z*.6)*.7,7.2)
			if absf(z)<3 or absf(z-6)<2 or Vector2(absf(x)-5,z-15).length()<2.5:
				continue
			var p := Vector3(x,0,z)
			var h := rng.randf_range(.12,.49)
			for i in 4:
				var turn := Basis(Vector3.UP,rng.randf()*TAU)*Basis(Vector3.RIGHT,rng.randf_range(.09,.74))
				grass.append(Transform3D(turn.scaled_local(Vector3(.035,h,.019)),p+turn.y*h*.42))
			if j%6==0:
				petals.append(Transform3D(Basis(Vector3(1,.3,0).normalized(),.3).rotated(Vector3.UP,float(j)).scaled_local(Vector3.ONE*(.13+.05*(j%3))),p+Vector3.UP*h))
		for i in 15:
			var z := rng.randf_range(-13.,32.)
			if absf(z)<6 or absf(z-15)<3 or (side<0 and absf(z-28)<2):
				continue
			var h := rng.randf_range(.5,1.3)
			var lean := Basis(Vector3.FORWARD,rng.randf_range(-.38,.38))
			var p := Vector3(side*rng.randf_range(5.4,7.1),0,z)
			markers.append(Transform3D(lean.scaled_local(Vector3(.62,h,.2)),p+lean.y*h*.42))
		for z in [-12,-6,6,12,20,28,40]:
			L.box(root,"buttress",Vector3(side*13,2.35,z),Vector3(.84,4.7,1.12),stone,false)
			L.box(root,"cap",Vector3(side*13,4.72,z),Vector3(1.03,.16,1.34),game.mats.stone,false)
			L.cone(root,"finial",Vector3(side*13,5.8,z),.56,.06,2.,stone,4)
		for z in [24]:
			# Long, swept curtains of thorn hanging between towers.
			for i in 70:
				var u := i/69.
				var p := Vector3(side*8,5.4-1.47*sin(PI*u),z-8+16*u)
				var b := Basis(Vector3.RIGHT,.29*cos(PI*u))
				cords.append(Transform3D(b.scaled_local(Vector3(.09,.09,.29)),p))
				var length := rng.randf_range(.03,1.8)
				for j in int(length*8):
					var leaf := Basis(Vector3.FORWARD,.7 if j%2 else -.7)
					grass.append(Transform3D(leaf.scaled_local(Vector3(.084,.21,.071)),p+Vector3.DOWN*.125*j))
	_batch(root,grass,game._material(Color("534326")),"dried_grass")
	_batch(root,petals,Dressing.blossom_paint(),"asphodel",Dressing.blossom())
	var slate: StandardMaterial3D = game.mats.stone.duplicate()
	slate.vertex_color_use_as_albedo = true
	_batch(root,markers,slate,"grave_stones",Dressing.headstone())
	_batch(root,cords,game.mats.timber,"thorn_cords")


static func _batch(root: Node3D,poses: Array[Transform3D],mat: Material,title: String,mesh: Mesh=null):
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh if mesh else BoxMesh.new()
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = batch
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


# Fragments of the old curtain still stand above the keep's outer wall.
static func _battlements(game,root: Node3D):
	var m: Dictionary = game.mats
	var trim: Array[Transform3D] = []
	var stone: Array[Transform3D] = []
	var slits: Array[Transform3D] = []
	for side in [-1,0,1]:
		var facing := Basis(Vector3.UP,PI/2 if side==0 else PI if side==1 else 0.)
		var origin := Vector3(-59.5,0,0) if side==0 else Vector3(-37,0,side*21.5)
		var wall := Transform3D(facing,origin)
		for j in 7:
			var x := (j-3)*6.
			var y := 11.+sin(j*2.3+side)*2.
			var tower := origin + facing.x*x
			L.cylinder(root,"watch_spur",tower+Vector3.UP*(y+8)*.5,1.4,y-8,m.basalt,false,8)
			for k in 8:
				var face := Transform3D(Basis(Vector3.UP,PI*k/4.),tower)
				trim.append(face*Transform3D(Basis().scaled(Vector3(1.14,.16,.19)),Vector3(0,y,1.31)))
				stone.append(face*Transform3D(Basis().scaled(Vector3(.63,.76,.42)),Vector3(0,y+.44,1.24)))
			if j%3==0:
				L.cone(root,"slate",tower+Vector3.UP*(y+3.),1.77,.07,6.,m.dark,8)
			stone.append(wall*Transform3D(Basis().scaled(Vector3(.85,8,.27)),Vector3(x,4,.08)))
			if j==6:
				continue
			var rib := L.vaulted_rib(root,wall*Vector3(x+3,4,.14),5.5,3.45,m.stone,m.brass)
			rib.basis = facing
			for k in 3:
				slits.append(wall*Transform3D(Basis().scaled(Vector3(.15,2.5-absf(k-1)*.9,.06)),Vector3(x+2.4+.6*k,4.5,.04)))
			for k in 4:
				stone.append(wall*Transform3D(Basis().scaled(Vector3(.69,.75,.49)),Vector3(x+.75+1.5*k,8.375,-.24)))
	_batch(root,stone,m.stone,"merlons")
	_batch(root,trim,m.brass,"string_course")
	_batch(root,slits,game._material(Color("ff9537"),true),"lancets")
