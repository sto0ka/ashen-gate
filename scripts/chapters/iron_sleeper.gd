extends RefCounted
## The sleeper is a refuge between crossings. A forgotten receiver hears the line again.
const L = preload("res://scripts/level_builder.gd")
const Court = preload("res://scripts/chapters/house_court.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const Memory = preload("res://scripts/depth/remembrance.gd")
const Signs = preload("res://scripts/signs.gd")
const LOCKER := Vector3(-3.45,0,27)
const RADIO := Vector3(-5,0,26)
const STOVE := Vector3(3.6,0,16)


## On the last blanket, to be seen from the aisle: a box with two knobs, a dial and a
## wire, in thread, by a child. The thing itself stands behind the rack next to it.
static func _drawing(root: Node3D,m: Dictionary):
	var patch := Node3D.new()
	patch.name = "blanket_drawing"
	patch.position = Vector3(-3.65,.8,24.02)
	patch.rotation.y = PI/2+.07
	root.add_child(patch)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("b9ab8c")
	cloth.roughness = 1.0
	L.box(patch,"linen",Vector3.ZERO,Vector3(.82,.02,.66),cloth,false)
	# Across, away from the aisle, length, turn: every line a little off.
	for line: Array in [[0,.17,.56,.03],[.01,-.12,.54,-.04],[-.28,.03,.3,1.62],[.275,.02,.29,1.52],
			[-.13,-.02,.13,.1],[-.13,.1,.12,-.12],[-.19,.04,.12,1.5],[-.07,.04,.12,1.66],
			[.18,-.19,.16,1.1],[.24,-.26,.14,-.5]]:
		var thread := L.box(patch,"thread",Vector3(line[0],.016,line[1]),Vector3(line[2],.012,.022),m.dark,false)
		thread.rotation.y = line[3]
	for x in [.06,.18]:
		L.cylinder(patch,"knob",Vector3(x,.016,.05),.035,.012,m.dark,false,9)


static func build(game,root: Node3D,st: Dictionary):
	var rt := {"lights":[],"time":0.0}
	root.set_meta("sleeper",rt)
	var m: Dictionary = game.mats
	const Dressing = preload("res://scripts/chapters/iron_dressing.gd")
	var blue := Dressing.weave(1,Vector2.ONE,"22384f","131c2b")
	var wine := Dressing.weave(1,Vector2.ONE,"5e2625","2a1518")
	var velvet := Dressing.weave(0,Vector2(1.5,17),"5a1d20","161c30")
	var gold : Material = game._material(Color("ffb553"),true)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.36,.65,.91,.085)
	L.slab(root,"sleeper",Rect2(-6,0,12,34),0,m.timber)
	L.box(root,"rear",Vector3(0,3,33.88),Vector3(12,6,.24),m.dark)
	L.box(root,"skylight",Vector3(0,6,17),Vector3(12,.16,34),glass)
	L.box(root,"carpet",Vector3(0,.009,17),Vector3(3,.009,34),velvet,false)
	for side in [-1,1]:
		L.box(root,"lintel",Vector3(side*4.25,3,.15),Vector3(3.5,6,.3),m.timber)
		L.box(root,"runner",Vector3(side*1.4,.017,17),Vector3(.05,.008,34),m.brass,false)
		L.box(root,"sill",Vector3(side*5.88,.47,17),Vector3(.24,.94,34),m.timber)
		L.box(root,"panes",Vector3(side*5.88,3.44,17),Vector3(.1,5,34),glass)
		for y in [.95,3.95,5.9]:
			L.box(root,"stringer",Vector3(side*5.75,y,17),Vector3(.22,.1,34),m.brass,false)
		for z in range(1,34,4):
			L.box(root,"mullion",Vector3(side*5.71,3,z),Vector3(.28,6,.31),m.dark,false)
			L.box(root,"rib",Vector3(side*3,5.12,z),Vector3(6.16,.23,.28),m.timber,false).rotation.z = -side*.245
			L.box(root,"knee",Vector3(side*4.9,3.7,z),Vector3(.22,2.45,.27),m.brass,false).rotation.z = side*.64
			for y in [1.1,3.96,4.36]:
				L.box(root,"cap",Vector3(side*5.71,y,z),Vector3(.42,.14,.44),m.brass,false)
		for z in [6,11,20,24]:
			L.box(root,"bench",Vector3(side*4,.32,z),Vector3(3.44,.64,.95),m.timber)
			L.box(root,"quilt",Vector3(side*4,.7,z),Vector3(3.46,.16,.98),blue if z%2==0 else wine,false)
			L.box(root,"back",Vector3(side*4,1.03,z-.5),Vector3(3.45,1.35,.17),m.timber)
			for j in 6:
				L.box(root,"stitch",Vector3(side*(2.5+j*.54),.79,z),Vector3(.025,.015,.98),m.brass,false)
	_drawing(root,m)
	preload("res://scripts/chapters/iron_clocks.gd").hang(root,root,0,m)
	for z in range(3,33,6):
		L.cylinder(root,"stem",Vector3(0,4.95,z),.036,1.9,m.brass)
		S._ring(root,Vector3(0,4,z),.82,m.brass,.06)
		for i in 6:
			var d := Vector3.RIGHT.rotated(Vector3.UP,i*PI/3)*.82
			L.cylinder(root,"wick",Vector3(0,4.2,z)+d,.085,.41,gold)
		rt.lights.append(Court._lamp(root,Vector3(0,3.73,z),Color("ffb978"),9))
	S.sign_at(root,Vector3(0,3.55,.36),"II    •    BOILER",0,.008)
	L.box(root,"board",Vector3(0,3.55,.24),Vector3(4,.65,.12),m.dark,false)
	L.cylinder(root,"stove",STOVE+Vector3.UP*.63,.68,1.26,m.dark,true)
	L.cylinder(root,"flue",STOVE+Vector3.UP*3.61,.16,4.72,m.copper)
	for y in [.1,.98,1.25,2,4]:
		L.cylinder(root,"band",STOVE+Vector3.UP*y,.72 if y<1.5 else .22,.075,m.brass)
	rt.coals = L.box(root,"coals",STOVE+Vector3(-.66,.65,0),Vector3(.06,.39,.55),gold,false)
	rt.fire = Court._lamp(root,STOVE+Vector3(-1,1,0),Color("ff7a28"),6)
	# The radio is only visible from the blind side of the last luggage rack.
	L.box(root,"locker",LOCKER+Vector3.UP*1.25,Vector3(3,2.5,.63),m.timber)
	var family := Memory.fact(game,"tithe_name")
	rt.hooks = {}
	var paper: Material = game._material(Color("b9a47c"))
	for side: int in [-1,1]:
		var ida := side == (1 if family == "Hare" else -1)
		var owner := ("IDA " + family.to_upper()).strip_edges() if ida else "NED COLE"
		var id := "iron_ida" if ida else "iron_ned"
		var at := LOCKER + Vector3(side*.69,1.14,.47)
		var tag := S.sign_at(root,at+Vector3(0,.63,-.116),owner,0,.0034)
		tag.modulate = Color("2c1c14")
		Signs.board(tag,0,{"iron":paper},{"mat":paper,"hand":"hand"})
		L.cylinder(root,"peg",at+Vector3(0,.39,-.06),.037,.27,m.brass).rotation.x = PI/2
		var flask := preload("res://scripts/supplies.gd").build(root,"flask",m)
		flask.position = at
		flask.scale = Vector3.ONE*.68
		S._ring(flask,Vector3(0,.47,0),.17,m.copper if ida else m.brass,.024).rotation.x = PI/2
		flask.visible = not st.taken.has(id)
		rt.hooks[side] = {"id":id,"owner":owner,"flask":flask}
	L.box(root,"shelf",RADIO+Vector3.UP*.45,Vector3(1.34,.9,.85),m.dark)
	L.box(root,"receiver",RADIO+Vector3.UP*1.21,Vector3(1,.58,.53),m.copper,false)
	rt.dial = L.box(root,"dial",RADIO+Vector3(0,1.29,-.28),Vector3(.76,.095,.022),gold,false)
	for side in [-1,1]:
		L.cylinder(root,"tuner",RADIO+Vector3(.29*side,1.09,-.3),.08,.13,m.brass).rotation.x=PI/2
	# Round goggles, a pleated breathing canister and a cracked station clock.
	var mask := RADIO+Vector3(.2,1.73,0)
	L.cylinder(root,"rubber",mask,.245,.44,m.dark)
	for side in [-1,1]:
		S._ring(root,mask+Vector3(side*.105,.04,-.235),.088,m.brass,.015).rotation.x=PI/2
	for i in 6:
		L.cylinder(root,"filter",mask+Vector3(0,-.108,-.25-.027*i),.086,.03,m.copper if i%2 else m.dark).rotation.x=PI/2
	step(game,st,0)


static func step(game,st: Dictionary,dt: float):
	var rt: Dictionary = game.level_root.get_meta("sleeper")
	rt.time += dt
	rt.dial.visible = st.iron_radio
	# Something behind the last rack still draws breath, until he has been round to look.
	if dt > 0 and not st.iron_radio and rt.time > rt.get("breath",4.0):
		rt.breath = rt.time+7.0
		if game.player.position.distance_to(RADIO) < 11.0:
			game._sound_at("valve_breath",RADIO+Vector3.UP*1.7,.8,-17.0)
	rt.fire.visible = st.freight_done
	rt.coals.visible = st.freight_done
	for i in rt.lights.size():
		rt.lights[i].light_energy = (2.6 if st.freight_done else 1.55)+.08*st.iron_speed*sin(rt.time*10+i)


static func interact(game,use: bool) -> String:
	var p: Vector3 = game.player.position
	var st: Dictionary = game._state()
	var local := p-LOCKER
	if local.z>.3 and local.z<2.45 and absf(local.x)<1.42 and absf(local.y)<1.2:
		var hook: Dictionary = game.level_root.get_meta("sleeper").hooks[-1 if local.x<0 else 1]
		if hook.flask.visible:
			if not Memory.room_for(game,"flask"):
				return "YOUR FLASKS ARE FULL"
			if use:
				st.taken.append(hook.id)
				hook.flask.hide()
				Memory.give(game,"flask",1)
				game._sound("pickup")
			return "[ E ] TAKE %s’S FLASK" % hook.owner
	if p.distance_to(STOVE)<2.1:
		if not st.freight_done:
			return "COLD  •  RESTORE STEAM IN THE NEXT CAR"
		if use:
			game.hp = game.max_hp
			game._sound("quench_hiss",.6)
			game._message("WARM AGAIN",1.5)
		return "[ E ] WARM YOUR HANDS"
	if p.distance_to(RADIO)<1.55 and p.z<26.4 and not st.iron_radio:
		if use:
			st.iron_radio = true
			game._sound_at("field_radio",RADIO,1.0)
			game._story_event("iron_radio","A VOICE UNDER THE SNOW","A pair of round lenses, six minutes left on the filter dial. I wound the little receiver until a guitar came through. A man was teaching someone the same four chords, very patiently, at the bottom of the world.","SECRET  •  THE LAST FREQUENCY")
		return "[ E ] WIND THE FIELD RECEIVER"
	return ""
