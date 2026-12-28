extends RefCounted

## Chapter XVII, The Crown of Briars: story layer.
## A knight in a rusted crown stood at the last mile marker of Chapter XVI with
## grass through his mail. Here he has walked north into a field of briars and
## shut a hedge behind him. Two thorns are missing from his crown; whoever holds
## them can open his gate. This file owns the intro, the optional roadside
## witness, two waystones, the hedge gate at z -17 and the final choice at the
## field's end. Nothing here locks input: every line comes from walking near
## something, and every story beat lands in the journal.
##
## State it reads (others own): keep_done (Iron Thorn), barrow_done (Silver
## Thorn), duel_done (Rust-Crowned Knight). State it owns: see default_state().
const More := preload("res://scripts/chapters/more_to_say.gd")
const Signs = preload("res://scripts/signs.gd")
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")

const WITNESS := Vector3(-4,0,28)
const IRON_MARK := Vector3(-6,0,6)
const SILVER_MARK := Vector3(6,0,6)
const GATE := Vector3(0,0,-17)
# A torn viewing gap in the west leaf of the hedge, at the height of a standing
# person. The leaf stays solid; the lesson (briar_lesson.gd) watches through it.
const GAP_X := -1.8
const GAP_HALF_W := 0.65
const GAP_Y0 := 1.05
const GAP_Y1 := 4.05
const ARENA := Vector3(0,0,-32)
const SITE := Vector3(0,0,-54)
const WEAR := SITE + Vector3(-1.8,0,0)
const PLANT := SITE + Vector3(1.8,0,0)
const LEAN := Vector3(0,0,16)
const GATE_HALF := 3.0
const ROAD_GOLD := Color("ffd486")
const MENDER := Color("c9b48f")
const VOICE := "THE ROAD-MENDER"
const CONFIRM_TIME := 4.0
const MAX_GUIDE := 42


static func default_state() -> Dictionary:
	return {"briars_done":false,"briars_choice":"","briars_witness":false,
		"briars_iron_read":false,"briars_silver_read":false}


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

static func build(game,root: Node3D,st: Dictionary):
	for key in default_state():
		if not st.has(key):
			st[key] = default_state()[key]
	if st.briars_choice not in ["","wear","plant"]:
		st.briars_choice = ""
	st.briars_done = st.briars_choice!=""
	var m: Dictionary = game.mats.duplicate()
	m.rust = game._material(Color("8a4a2a"))
	m.rust.metallic = .55
	m.rust.roughness = .9
	m.briar = preload("res://scripts/surfaces.gd").grain(game._material(Color("3a2620")), "timber")
	m.leaf = game._material(Color("40593a"))
	m.cloth = game._material(Color("6e6658"))
	m.skin = game._material(Color("b49a82"))
	m.iron_thorn = game._material(Color("6f7c88"),true)
	m.iron_thorn.emission_energy_multiplier = .9
	m.silver_thorn = game._material(Color("dfe8f0"),true)
	m.silver_thorn.emission_energy_multiplier = 1.4
	m.bloom = game._material(Color("f3efe2"),true)
	m.bloom.emission_energy_multiplier = .7
	var rt := {"time":0.,"m":m,"heard":{},"armed":-1,"timeout":0.,"gate_open":-1.,
		"bloom":1. if st.briars_choice=="plant" else 0.,"root":root}
	var holder: Node3D = game.level_root if is_instance_valid(game.level_root) else root
	holder.set_meta("briar_oath",rt)
	if holder!=root:
		root.set_meta("briar_oath",rt)
	_build_witness(game,root,m,rt)
	rt.iron_socket = _build_waystone(game,root,m,IRON_MARK,"HOLD","WEST  •  THE KEEP",m.iron_thorn)
	rt.silver_socket = _build_waystone(game,root,m,SILVER_MARK,"REMEMBER","EAST  •  THE BARROWS",m.silver_thorn)
	_build_gate(game,root,m,rt)
	_build_site(game,root,m,rt)
	_pose(game,st,rt,0.)


static func _thorn(parent: Node3D,p: Vector3,size: float,mat: Material,tilt: Vector3) -> Node3D:
	var t := L.cone(parent,"thorn",p,size*.32,0,size,mat,4)
	t.rotation = tilt
	return t


static func _briar_coil(parent: Node3D,center: Vector3,radius: float,m: Dictionary,thorns: int,seed_value: int) -> Node3D:
	var coil: Node3D = S._ring(parent,center,radius,m.briar,.045)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Near-level belts keep the carved words and the hand beneath them clear.
	coil.rotation = Vector3(rng.randf_range(-.05,.05),rng.randf_range(0,TAU),rng.randf_range(-.05,.05))
	for i in thorns:
		var a := TAU*i/thorns+rng.randf_range(-.2,.2)
		var out := Vector3(cos(a),0,sin(a))
		var t := _thorn(coil,out*radius,.16,m.briar,Vector3.ZERO)
		t.rotation = Vector3(PI*.5,-a+PI*.5,0)
		if i%3==0:
			L.box(coil,"leaf",out*radius+Vector3.UP*.05,Vector3(.12,.02,.07),m.leaf,false).rotation.y=-a
	return coil


static func _small_crown(parent: Node3D,p: Vector3,m: Dictionary,mat: Material,points: int) -> Node3D:
	var crown := Node3D.new()
	parent.add_child(crown)
	crown.position = p
	S._ring(crown,Vector3.ZERO,.11,mat,.018)
	for i in points:
		var a := TAU*i/points
		L.cone(crown,"point",Vector3(cos(a)*.11,.05,sin(a)*.11),.022,0,.1,mat,4)
	return crown


static func _build_witness(game,root: Node3D,m: Dictionary,rt: Dictionary):
	# An old road-mender on her knees at the verge, setting stones into a road
	# that ends in a hedge. She faces the road (east), back to the dark.
	var fig := Node3D.new()
	fig.name = "road_mender"
	root.add_child(fig)
	fig.position = WITNESS
	fig.rotation.y = PI*.5
	L.cone(fig,"skirts",Vector3(0,.3,0),.46,.26,.6,m.cloth,9)
	var body := Node3D.new()
	fig.add_child(body)
	body.position = Vector3(0,.6,-.05)
	body.rotation.x = .38
	L.cylinder(body,"torso",Vector3(0,.3,0),.2,.62,m.cloth,false,8)
	L.cylinder(body,"face",Vector3(0,.74,.04),.12,.24,m.skin,false,8)
	L.cone(body,"hood",Vector3(0,.8,-.02),.21,.02,.48,m.cloth,7)
	L.cone(body,"shawl",Vector3(0,.56,0),.3,.16,.18,m.leaf,8)
	var arm := Node3D.new()
	arm.name = "mallet_arm"
	body.add_child(arm)
	arm.position = Vector3(.2,.5,.06)
	L.box(arm,"sleeve",Vector3(0,-.12,.18),Vector3(.09,.09,.42),m.cloth,false)
	L.box(arm,"haft",Vector3(0,-.12,.46),Vector3(.035,.035,.3),m.timber,false)
	L.box(arm,"mallet",Vector3(0,-.18,.6),Vector3(.13,.13,.2),m.timber,false)
	L.box(body,"other_hand",Vector3(-.17,.05,.32),Vector3(.08,.08,.36),m.cloth,false)
	preload("res://scripts/cast.gd").swap(fig, "stone_layer", 1.36)
	rt.mallet = arm
	# The road she is laying: a few finished stones, a gap, one in her hand.
	for i in 5:
		L.box(fig,"set_stone",Vector3(-.35+.36*(i%3),.04,.62+.34*floorf(i/3.)),Vector3(.32,.08,.3),m.stone,false)
	L.box(fig,"loose_stone",Vector3(.25,.07,1.25),Vector3(.3,.14,.28),m.stone,false).rotation.y=.4
	L.cylinder(fig,"basket",Vector3(-.55,.18,.25),.2,.36,m.timber,false,9)
	for i in 3:
		L.box(fig,"basket_stone",Vector3(-.58+.08*i,.39,.22+.05*i),Vector3(.12,.07,.11),m.stone,false)
	# Little briar crowns on milestones behind her, one for each traveller let by.
	for i in 9:
		var p := Vector3(-.9+.32*(i%3),.0,-.55-.34*floorf(i/3.))
		var h := .22+.06*(i%2)
		L.box(fig,"milestone",p+Vector3.UP*h*.5,Vector3(.2,h,.16),m.stone,false)
		_small_crown(fig,p+Vector3.UP*(h+.02),m,m.briar,5)
	# The one she keeps apart: unclaimed, or claimed in brass wire.
	rt.apart = _small_crown(fig,Vector3(.6,.32,-.7),m,m.brass if Hesk.result(game)==Hesk.PUBLIC else m.briar,6)
	L.box(fig,"apart_stone",Vector3(.6,.15,-.7),Vector3(.22,.3,.18),m.stone,false)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffb56a")
	lamp.light_energy = 1.6
	lamp.omni_range = 5.
	lamp.position = Vector3(-.5,.55,.25)
	fig.add_child(lamp)
	L.cylinder(fig,"lamp",Vector3(-.6,.09,-.05),.07,.18,m.ember,false,6)
	var tag := S.sign_at(root,WITNESS+Vector3(0,2.05,0),"",PI*.5,.005)
	tag.modulate = MENDER
	rt.witness_tag = tag


static func _build_waystone(game,root: Node3D,m: Dictionary,p: Vector3,word: String,way: String,thorn_mat: Material) -> Node3D:
	var stone := Node3D.new()
	stone.name = "waystone_"+word.to_lower()
	root.add_child(stone)
	stone.position = p
	L.box(stone,"plinth",Vector3(0,.12,0),Vector3(1.1,.24,.7),m.dark,true)
	L.box(stone,"stone",Vector3(0,1.04,0),Vector3(.7,1.6,.4),m.stone,true)
	L.cone(stone,"cap",Vector3(0,1.98,0),.48,.06,.3,m.stone,4).rotation.y=PI*.25
	var carved := S.sign_at(stone,Vector3(0,1.32,.205),word,0,.0042)
	carved.modulate = Color("d8c7a8")
	var hand := S.sign_at(stone,Vector3(0,.93,.205),"who for?" if word=="HOLD" else "everything?",0,.0026)
	hand.modulate = Color("9c8c78")
	var dir := S.sign_at(stone,Vector3(0,1.69,.26),way,0,.004)
	dir.modulate = ROAD_GOLD
	Signs.board(dir,0,m,{"mat":m.briar,"glow":true})
	for i in 4:
		_briar_coil(stone,Vector3(0,.4+.38*i,0),.46-.02*i,m,7,int(p.x*13)+i*31)
	# The socket on top takes on its thorn when the matching oath is carried home.
	S._ring(stone,Vector3(0,2.18,0),.1,m.brass,.02)
	var socket := L.cone(stone,"socket_thorn",Vector3(0,2.36,0),.07,0,.36,thorn_mat,5)
	return socket


static func _build_gate(game,root: Node3D,m: Dictionary,rt: Dictionary):
	# A gate woven out of the hedge itself. Two leaves sink into the ground
	# once both thorns are home; the posts stay standing.
	var gate := Node3D.new()
	gate.name = "briar_gate"
	root.add_child(gate)
	gate.position = GATE
	for side in [-1,1]:
		var post := Vector3(side*(GATE_HALF+.25),0,-.2)
		L.box(gate,"gate_post",post+Vector3.UP*2.6,Vector3(.5,5.2,.9),m.dark,true)
		L.cone(gate,"post_cap",post+Vector3.UP*5.45,.4,.08,.5,m.dark,4).rotation.y=PI*.25
		for i in 5:
			_briar_coil(gate,post+Vector3.UP*(.5+i*.95),.36,m,6,side*100+i)
		S._ring(gate,post+Vector3(0,3.5,.47),.14,m.brass,.03).rotation.x=PI*.5
	rt.gate_iron = L.cone(gate,"iron_set",Vector3(-(GATE_HALF+.25),3.5,.36),.06,0,.34,m.iron_thorn,5)
	rt.gate_iron.rotation.x = PI*.5
	rt.gate_silver = L.cone(gate,"silver_set",Vector3(GATE_HALF+.25,3.5,.36),.06,0,.34,m.silver_thorn,5)
	rt.gate_silver.rotation.x = PI*.5
	L.box(gate,"lintel",Vector3(0,5.05,0),Vector3(GATE_HALF*2+1.,.4,.7),m.briar,false)
	for i in 9:
		_thorn(gate,Vector3(-GATE_HALF-.4+i*.85,4.8,.2),.5,m.briar,Vector3(PI,0,(i%3-1)*.4))
	rt.leaves = []
	for side in [-1,1]:
		var gapped: bool = int(side) < 0
		var leaf := _build_leaf(gate, int(side), m, gapped) as StaticBody3D
		for row in 6:
			for col in 4:
				var lp := Vector3(-GATE_HALF*.5+.35+col*.75,-1.9+row*.78,0)
				var back := lp+Vector3(.35,.4,-.22)
				if not (gapped and _in_gap(back, leaf)):
					_thorn(leaf,back,.22,m.briar,Vector3(-PI*.5,0,0))
				if gapped and _in_gap(lp, leaf):
					continue
				_thorn(leaf,lp+Vector3(0,0,.22),.26,m.briar,Vector3(PI*.5,0,0))
				if (row+col)%3==0:
					L.box(leaf,"leaf",lp+Vector3(.2,.2,.23),Vector3(.18,.03,.1),m.leaf,false).rotation.z=.5
		rt.leaves.append(leaf)
	var title := S.sign_at(gate,Vector3(0,5.05,.41),"THE BRIAR GATE",0,.005)
	title.modulate = ROAD_GOLD
	Signs.board(title,0,m,{"mat":m.briar,"glow":true})


# One hedge leaf: a full-size solid box whose face is laid as panels so the west
# leaf keeps a ragged open gap. The gap is visual only; the leaf collider is
# whole, and briar strands cross the opening so it reads as woven briar.
static func _build_leaf(parent: Node3D, side: int, m: Dictionary, gapped: bool) -> Node3D:
	var leaf := StaticBody3D.new()
	leaf.name = "gate_leaf"
	leaf.position = Vector3(side*GATE_HALF*.5, 2.2, 0.0)
	leaf.collision_layer = L.LAYER_WORLD
	leaf.collision_mask = 0
	parent.add_child(leaf)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(GATE_HALF, 4.4, 0.4)
	col.shape = shape
	leaf.add_child(col)
	var half := GATE_HALF * 0.5
	var hh := 2.2
	var prefix := "leaf_w_" if side < 0 else "leaf_e_"
	if not gapped:
		L.box(leaf, prefix + "face", Vector3.ZERO, Vector3(GATE_HALF, 4.4, 0.4), m.briar, false)
		return leaf
	var x0 := GAP_X - GAP_HALF_W - leaf.position.x
	var x1 := GAP_X + GAP_HALF_W - leaf.position.x
	var y0 := GAP_Y0 - leaf.position.y
	var y1 := GAP_Y1 - leaf.position.y
	L.box(leaf, prefix + "west", Vector3((-half + x0) * 0.5, 0.0, 0.0), Vector3(x0 + half, 4.4, 0.4), m.briar, false)
	L.box(leaf, prefix + "east", Vector3((x1 + half) * 0.5, 0.0, 0.0), Vector3(half - x1, 4.4, 0.4), m.briar, false)
	L.box(leaf, prefix + "sill", Vector3((x0 + x1) * 0.5, (-hh + y0) * 0.5, 0.0), Vector3(x1 - x0, y0 + hh, 0.4), m.briar, false)
	L.box(leaf, prefix + "head", Vector3((x0 + x1) * 0.5, (y1 + hh) * 0.5, 0.0), Vector3(x1 - x0, hh - y1, 0.4), m.briar, false)
	# Torn strands curled away from the middle of the opening.
	_gap_strand(leaf, prefix + "strand_a", Vector3(x0 + 0.16, y1 - 0.16, 0.16), Vector3(x0 + 0.62, y1 - 0.74, 0.16), m.briar)
	_gap_strand(leaf, prefix + "strand_b", Vector3(x1 - 0.16, y0 + 0.16, 0.16), Vector3(x1 - 0.56, y0 + 0.62, 0.16), m.briar)
	_gap_strand(leaf, prefix + "strand_c", Vector3(x0 + 0.1, y0 + (y1 - y0) * 0.62, -0.16), Vector3(x0 + 0.48, y0 + (y1 - y0) * 0.42, -0.16), m.briar)
	# Ragged clumps break up the straight edges without blocking the view.
	for i in 14:
		var side_edge := i < 8
		var k := (float(i % 4) + 0.5) / 4.0 if side_edge else (float((i - 8) % 3) + 0.5) / 3.0
		var at := Vector3(x0 if i < 4 else x1, lerpf(y0, y1, k), 0.0) if side_edge else Vector3(lerpf(x0, x1, k), y0 if i < 11 else y1, 0.0)
		var clump := L.box(leaf, prefix + "rag", at, Vector3(0.2 + 0.05 * float(i % 3), 0.42 + 0.09 * float(i % 4), 0.36) if side_edge else Vector3(0.4, 0.17 + 0.05 * float(i % 3), 0.36), m.briar, false)
		clump.rotation.z = 0.5 * sin(float(i) * 2.4)
	for i in 5:
		var rim_x := x0 - 0.02 if i % 2 == 0 else x1 + 0.02
		var rim_y := y0 + (y1 - y0) * (0.18 + 0.17 * float(i))
		_thorn(leaf, Vector3(rim_x, rim_y, 0.2), 0.24, m.briar, Vector3(PI * 0.5, 0.0, (0.5 if i % 2 == 0 else -0.5) + 0.1 * sin(float(i))))
	return leaf


static func _gap_strand(parent: Node3D, node_name: String, a: Vector3, b: Vector3, mat: Material) -> void:
	var mid := (a + b) * 0.5
	var d := b - a
	var bar := L.box(parent, node_name, mid, Vector3(d.length(), 0.06, 0.07), mat, false)
	bar.rotation.z = atan2(d.y, d.x)


static func _in_gap(lp: Vector3, leaf: Node3D) -> bool:
	var x0 := GAP_X - GAP_HALF_W - leaf.position.x
	var x1 := GAP_X + GAP_HALF_W - leaf.position.x
	var y0 := GAP_Y0 - leaf.position.y
	var y1 := GAP_Y1 - leaf.position.y
	return lp.x > x0 - 0.12 and lp.x < x1 + 0.12 and lp.y > y0 - 0.12 and lp.y < y1 + 0.12


static func _build_site(game,root: Node3D,m: Dictionary,rt: Dictionary):
	# The field's end. A low ring of stones, an old flat stone, and later the
	# crown. Nothing here collides.
	var site := Node3D.new()
	site.name = "crown_site"
	root.add_child(site)
	site.position = SITE
	for i in 11:
		var a := TAU*i/11
		L.box(site,"ring_stone",Vector3(cos(a)*3.1,.14,sin(a)*3.1),Vector3(.5,.28,.38),m.stone,false).rotation.y=-a
	L.cylinder(site,"altar_stone",Vector3(0,.22,0),.7,.44,m.stone,false,7)
	for i in 3:
		_briar_coil(site,Vector3(0,.1+.04*i,0),.94+.18*i,m,9,700+i)
	# Two worn marks to stand on, west and east of the stone.
	for side in [-1,1]:
		var p := Vector3(side*1.8,.02,0)
		L.cylinder(site,"standing_mark",p,.45,.04,m.dark,false,10)
		var word := S.sign_at(site,p+Vector3.UP*.026,"WEAR" if side<0 else "PLANT",0,.0035)
		word.rotation.x = -PI*.5
		word.modulate = Color("c98a5c") if side<0 else Color("a9c99a")
	var crown := Node3D.new()
	crown.name = "crown_of_briars"
	site.add_child(crown)
	crown.position = Vector3(0,.5,0)
	S._ring(crown,Vector3.ZERO,.24,m.rust,.045)
	S._ring(crown,Vector3(0,.07,0),.22,m.briar,.03).rotation.z=.12
	for i in 9:
		var a := TAU*i/9
		var mat: Material = m.rust
		if i==2:
			mat = m.iron_thorn
		elif i==6:
			mat = m.silver_thorn
		L.cone(crown,"crown_thorn",Vector3(cos(a)*.24,.14,sin(a)*.24),.045,0,.26+.06*(i%2),mat,4)
	# A little grass coming up through it, the way it came through his mail.
	for i in 6:
		var a := TAU*i/6+.3
		L.cone(crown,"blade",Vector3(cos(a)*.17,.1,sin(a)*.17),.02,0,.32,m.leaf,3).rotation.z=.25*cos(a)
	rt.crown = crown
	var light := OmniLight3D.new()
	light.light_color = Color("e8b27a")
	light.light_energy = 0.
	light.omni_range = 6.
	light.position = Vector3(0,1.4,0)
	site.add_child(light)
	rt.site_light = light
	# What grows if the crown is planted.
	var bush := Node3D.new()
	bush.name = "planted_briar"
	site.add_child(bush)
	bush.position = Vector3(0,.44,0)
	L.cone(bush,"stem",Vector3(0,.45,0),.06,.02,.9,m.briar,5)
	for i in 5:
		var a := TAU*i/5
		var twig := L.cone(bush,"twig",Vector3(cos(a)*.18,.6+.1*i,sin(a)*.18),.03,0,.5,m.briar,4)
		twig.rotation = Vector3(sin(a)*.7,0,-cos(a)*.7)
		L.box(bush,"leaf",Vector3(cos(a)*.3,.75+.1*i,sin(a)*.3),Vector3(.16,.02,.08),m.leaf,false).rotation.y=-a
	var flower := Node3D.new()
	bush.add_child(flower)
	flower.position = Vector3(0,1.0,0)
	for i in 5:
		var a := TAU*i/5
		L.box(flower,"petal",Vector3(cos(a)*.07,0,sin(a)*.07),Vector3(.1,.015,.07),m.bloom,false).rotation.y=-a
	L.cylinder(flower,"heart",Vector3.ZERO,.03,.03,m.brass,false,6)
	rt.bush = bush
	rt.prompt_tag = S.sign_at(site,Vector3(0,2.2,0),"",0,.0045)


# ---------------------------------------------------------------------------
# Pose and step
# ---------------------------------------------------------------------------

static func _thorns(st: Dictionary) -> int:
	return int(bool(st.get("keep_done",false)))+int(bool(st.get("barrow_done",false)))


static func gate_open(st: Dictionary) -> bool:
	return bool(st.get("keep_done",false)) and bool(st.get("barrow_done",false))


static func _pose(game,st: Dictionary,rt: Dictionary,delta: float):
	var iron: bool = st.get("keep_done",false)
	var silver: bool = st.get("barrow_done",false)
	rt.iron_socket.visible = iron
	rt.silver_socket.visible = silver
	rt.gate_iron.visible = iron
	rt.gate_silver.visible = silver
	var open := gate_open(st)
	var target := -4.6 if open else 2.2
	for leaf: StaticBody3D in rt.leaves:
		leaf.position.y = move_toward(leaf.position.y,target,delta*3.2) if delta>0 else target
		leaf.collision_layer = 0 if open else L.LAYER_WORLD
		leaf.visible = leaf.position.y>-4.4
	if rt.leaves.size()>0:
		var leaf0: StaticBody3D = rt.leaves[0]
		if absf(leaf0.position.y-target)<0.01:
			if not bool(rt.get("gate_settled",false)):
				rt.gate_settled = true
				if delta>0. and open:
					game._sound_at("iron_release",GATE+Vector3.UP*2.,.75)
		else:
			rt.gate_settled = false
	var duel: bool = st.get("duel_done",false)
	var choice: String = st.get("briars_choice","")
	rt.crown.visible = duel and choice!="wear"
	if choice=="plant":
		rt.bloom = minf(1.,rt.bloom+delta*.35) if delta>0 else rt.bloom
		rt.crown.position.y = lerpf(.5,-.1,rt.bloom)
	else:
		rt.crown.position.y = .5+.03*sin(rt.time*1.3)
		rt.crown.rotation.y = rt.time*.08
	rt.bush.visible = choice=="plant"
	rt.bush.scale = Vector3.ONE*maxf(.05,rt.bloom)
	rt.site_light.light_energy = 0. if not duel else (.6 if choice!="" else 1.4+.3*sin(rt.time*2))
	rt.mallet.rotation.x = -.5*maxf(0.,sin(rt.time*2.6)) if choice=="" else -.1
	rt.apart.visible = not (choice!="" and st.get("briars_witness",false))
	if choice=="wear":
		rt.prompt_tag.text = "WORN"
	elif choice=="plant":
		rt.prompt_tag.text = "PLANTED"
	else:
		rt.prompt_tag.text = ""


static func _rt(game) -> Dictionary:
	if is_instance_valid(game.level_root) and game.level_root.has_meta("briar_oath"):
		return game.level_root.get_meta("briar_oath")
	return {}


static func _say(game,line: String,seconds := 4.6):
	if game.get("narrative")!=null and is_instance_valid(game.narrative):
		game.narrative.say(VOICE,line,seconds,MENDER)
	else:
		game._message(VOICE+"  •  "+line,seconds)


static func _once(rt: Dictionary,key: String) -> bool:
	if rt.heard.has(key):
		return false
	rt.heard[key] = true
	return true


static func step(game,st: Dictionary,delta: float):
	var rt := _rt(game)
	if rt.is_empty():
		return
	rt.time += delta
	rt.timeout = maxf(0.,rt.timeout-delta)
	if rt.timeout<=0.:
		rt.armed = -1
	if not game.story_flags.has("briars_intro"):
		_intro(game)
	var p: Vector3 = game.player.position
	var flat := Vector3(p.x,0,p.z)
	var done: bool = st.get("briars_done",false)
	var duel: bool = st.get("duel_done",false)
	# The road-mender talks to whoever passes, then goes back to her stones.
	if flat.distance_to(WITNESS)<6.:
		if done:
			if _once(rt,"mender_after"):
				_say(game,"It's quiet. Either he's resting or you are. Mind the new stones.")
		elif duel:
			if _once(rt,"mender_duel"):
				_say(game,"I stopped hearing him breathe. I'll mend this bit anyway.")
		elif _once(rt,"mender_first"):
			_say(game,"Mind the new stones, traveller. He likes the road kept, even with no one on it.")
	if flat.distance_to(LEAN)<4. and not duel and _once(rt,"lean"):
		game._message("THE GRASS HERE LEANS NORTH, TOWARD HIM",3.6)
	for pair in [[IRON_MARK,"iron"],[SILVER_MARK,"silver"]]:
		if flat.distance_to(pair[0])<4. and _once(rt,"near_"+pair[1]):
			game._message("A WAYSTONE, STRANGLED IN BRIAR",2.6)
	# The gate reports what it is missing, once for each change.
	var to_gate := flat.distance_to(GATE+Vector3(0,0,4))
	if to_gate<6.:
		var status := _gate_status(st)
		if _once(rt,"gate_"+status):
			game._message(status,3.4)
	if gate_open(st):
		if rt.gate_open<0.:
			rt.gate_open = 0.
			if delta>0.:
				game._sound_at("iron_release",GATE+Vector3.UP*2.,.7)
		if to_gate<9.:
			game._story_event("briars_gate","THE HEDGE GATE","I set the iron thorn in the west post and the silver in the east. The hedge did not open so much as remember it was a gate. The briars drew back along the ground like a tide going out. Behind them the field had been mown flat in a ring, the way a squire readies a yard before a bout.","THE BRIAR GATE OPENS")
	if duel and flat.distance_to(SITE)<10.:
		game._story_event("briars_fallen","WHAT THE GRASS KEPT","Where he went down the grass is already knee-high and full of rust-coloured seed. The crown lies on the old stone at the field's end, as if someone set it there for me. Two of its thorns are mine now: iron and silver. The other seven are his. Inside the band, worn almost flat, is what he swore: this road, for his queen, until she needs it no more. The road-mender's tapping has stopped.","THE CROWN LIES ON THE STONE")
	_pose(game,st,rt,delta)


static func _intro(game):
	var road: String = game.level_states.get("ch16_expedition",{}).get("signal_choice","")
	var lead := ""
	if road=="road":
		lead = "The wagons took everyone home. The fort orders will be halfway to the engineers by now. I stayed at the mile marker. "
	elif road=="walk":
		lead = "Eda's people went south on foot. She didn't ask where I was going; she handed me the cook's last onion and pointed back at the marker. "
	var body := lead+"The knight in the rusted crown had not moved. When I reached for the crown he stood. Grass tore out of his mail by the roots, and he walked north without drawing, into a field where the briars grow in rows like a household. A hedge closed behind him. Its gate has two empty sockets the shape of thorns. His crown is missing two."
	game._story_event("briars_intro","THE NINTH MILE",body,"THE CROWN OF BRIARS  •  TWO THORNS ARE MISSING")


static func _gate_status(st: Dictionary) -> String:
	var iron: bool = st.get("keep_done",false)
	var silver: bool = st.get("barrow_done",false)
	if iron and silver:
		return "THE BRIAR GATE STANDS OPEN"
	if iron:
		return "IRON SET  •  THE SILVER SOCKET WAITS"
	if silver:
		return "SILVER SET  •  THE IRON SOCKET WAITS"
	return "TWO SOCKETS IN THE HEDGE  •  BOTH EMPTY"


# ---------------------------------------------------------------------------
# Interaction
# ---------------------------------------------------------------------------

static func interact(game,use := false) -> String:
	var rt := _rt(game)
	if rt.is_empty():
		return ""
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.position
	var flat := Vector3(p.x,0,p.z)
	if flat.distance_to(WITNESS)<2.4:
		if use and not st.get("briars_witness",false):
			st.briars_witness = true
			game._story_event("briars_witness","STONES FOR NO ONE",_witness_text(game),"THE ROAD-MENDER  •  SHE KEEPS ON MENDING")
			rt.witness_tag.text = "THE ROAD-MENDER"
		elif st.get("briars_done",false) and st.get("briars_witness",false):
			if use:
				More.say(game,st,"mender",VOICE,MENDER,[
					"There's a new boot-print in my fresh stones. A deep one. That crown's heavier than it looks." if st.get("briars_choice","")=="wear" else "It's taken, out there in the field. I'll set flat stones round it, so nobody treads on it.",
					"I'll do as far as the bend today. The bend's further than it was.",
				])
			return "[ E ] TALK TO THE ROAD-MENDER"
		return "THE ROAD-MENDER  •  SHE KEEPS ON MENDING" if st.get("briars_witness",false) else "[ E ] SIT WITH THE ROAD-MENDER"
	if flat.distance_to(IRON_MARK)<2.2:
		if use:
			st.briars_iron_read = true
			game._sound("page", 1.0, -17.0)
			var tail := " The socket on top holds an iron thorn now. The briars have loosened a little." if st.get("keep_done",false) else ""
			game._story_event("briars_hold","HOLD","A waystone pointing west, toward the keep. One word in the old script, and the briars have grown into the letters until it reads like a wound: HOLD. Under it, newer, in a hand that pressed too hard: who for?"+tail,"HOLD  •  WHO FOR?")
		return "[ E ] READ THE WEST WAYSTONE"
	if flat.distance_to(SILVER_MARK)<2.2:
		if use:
			st.briars_silver_read = true
			game._sound("page", 1.0, -17.0)
			var tail := " A silver thorn sits in the socket on top. It is cold enough to fog." if st.get("barrow_done",false) else ""
			game._story_event("briars_remember","REMEMBER","A waystone pointing east, toward the barrows. REMEMBER, cut deep, briar in every groove. Under it, scratched with something small: everything?"+tail,"REMEMBER  •  EVERYTHING?")
		return "[ E ] READ THE EAST WAYSTONE"
	if absf(p.x)<GATE_HALF+1.2 and absf(p.z-GATE.z)<2.6:
		return "THE BRIAR GATE  •  OPEN" if gate_open(st) else _gate_status(st)
	if flat.distance_to(SITE)>3.4:
		return ""
	if not st.get("duel_done",false):
		return "A FLAT STONE AT THE FIELD'S END  •  BARE"
	var choice: String = st.get("briars_choice","")
	if choice=="wear":
		return "THE CROWN OF BRIARS  •  WORN"
	if choice=="plant":
		return "THE CROWN OF BRIARS  •  FLOWERING"
	var spots := [WEAR,PLANT]
	for i in 2:
		if flat.distance_to(spots[i])>1.3:
			continue
		var label := "WEAR THE CROWN" if i==0 else "PLANT THE CROWN"
		if p.y>1.2:
			return "STAND ON THE GROUND TO CHOOSE"
		var confirm: bool = rt.armed==i and rt.timeout>0.
		if use:
			if confirm:
				_choose(game,st,rt,"wear" if i==0 else "plant")
				return "THE CROWN OF BRIARS  •  "+("WORN" if i==0 else "FLOWERING")
			rt.armed = i
			rt.timeout = CONFIRM_TIME
			game._message(("WEAR" if i==0 else "PLANT")+" IT?  •  PRESS AGAIN TO CONFIRM",CONFIRM_TIME)
			return "[ E ] CONFIRM  •  "+label
		return "[ E ] "+("CONFIRM  •  " if confirm else "")+label
	return "THE CROWN OF BRIARS  •  WEAR WEST, PLANT EAST"


static func _choose(game,st: Dictionary,rt: Dictionary,choice: String):
	st.briars_choice = choice
	st.briars_done = true
	rt.armed = -1
	rt.timeout = 0.
	rt.bloom = 0.
	var road: String = game.level_states.get("ch16_expedition",{}).get("signal_choice","")
	var body := ""
	if choice=="wear":
		body = "I put it on. The thorns went in where they had gone into him; I could feel the grooves his head had worn. Nothing happened. Then, a mile behind me, the road-mender started tapping again. The road is held. I don't know what for. I think that was always the oath."
		if road=="road":
			body += " When the fort's engineers come up the south road with their chains and stakes, someone will already be standing on it."
		elif road=="walk":
			body += " Somewhere south, Eda's people are walking a road that has a keeper again. I hope that turns out to be a kindness."
	else:
		body = "I pressed the crown into the soft ground where he knelt. The briars took it before I had stood up. By the time I reached the ring of stones it had flowered: small, white, five petals, far too many thorns. The road will go back to the field. Nobody will hold it. Nobody will have to."
		if road=="road":
			body += " The fort's surveyors will find a hedge where their road was. Let them cut it. It grows back faster than paper."
		elif road=="walk":
			body += " Eda would like this. A road that has to be asked."
	if st.get("habit_answered",false):
		body += " I raised my hand to the empty road before I left."
	body += _hesk_line(game,st,choice)
	game._story_event("briars_end","THE CROWN OF BRIARS",body,"THE CROWN OF BRIARS  •  "+("WORN" if choice=="wear" else "PLANTED"))
	if preload("res://scripts/depth/remembrance.gd").mute(game):
		game.narrative.say("ILSE","He's put it on. He's looking back down the road already." if choice=="wear" \
			else "He's pressed it in with both thumbs, the way you'd set a seed.",4.4,Color("e6d5ff"))
	else:
		game.narrative.say("CAELEN","It fits. I'd hoped it wouldn't." if choice=="wear" else "There. That's nobody's turn, now.",3.6,Color("c8dcff"))
	game._sound_at("bell",SITE+Vector3.UP,.55 if choice=="wear" else .8)
	# The next sea, in story only.
	game._story_event("briars_salt","THE WEST WIND","At dusk the wind came round and smelled of salt, from a sea I have never seen. Inside the old band of the crown, worn almost smooth, someone had cut a coastline: an island shaped like a broken blade, two house-marks scored across it, point to point. The road-mender says the wind there never lies down, and neither do the houses. She says his sword was forged on that island. She says it like a warning, or a direction.")
	_pose(game,st,rt,0.)


static func _hesk_line(game,st: Dictionary,choice: String) -> String:
	var hesk := Hesk.result(game)
	var met: bool = st.get("briars_witness",false)
	if hesk==Hesk.PUBLIC:
		if met:
			return " I set the little brass-wire crown beside the stone. Pip Hesk. Present."
		return " I scratched Pip Hesk's name into the stone, small, near the bottom."
	if hesk==Hesk.PRIVATE:
		if met:
			return " The unclaimed crown the road-mender gave me, I kept. Some things are nobody's business."
		return " I thought of one more name and kept it to myself."
	return ""


static func _witness_text(game) -> String:
	var text := "An old road-mender kneels at the verge, setting stones into a road that ends in a hedge. Beside her are little crowns of briar on milestones, one for every traveller he let pass. She says the knight swore to hold this road for a queen. The queen died. The road forgot where it led, and he did not. She says he cut one thorn from his own crown for the keep that housed her line, and one for the barrows where his brothers lie, so that neither would be alone. Then she shrugs. \"Or he cut them out because they hurt. I wasn't born yet. I only mend.\""
	var road: String = game.level_states.get("ch16_expedition",{}).get("signal_choice","")
	if road=="road":
		text += " She has set a new crown on a milestone for every wagon. Eleven."
	elif road=="walk":
		text += " She sets one down for me. \"You walked. He'll know.\""
	match Hesk.result(game):
		Hesk.PUBLIC:
			text += " One of the crowns stands apart, worked through with brass wire into letters: PIP HESK. I don't ask how she knew."
		Hesk.PRIVATE:
			text += " One crown stands apart, on its own stone, belonging to no traveller. She puts it in my pocket without a word."
	return text


# ---------------------------------------------------------------------------
# Guide
# ---------------------------------------------------------------------------

static func guide(st: Dictionary) -> Dictionary:
	if st.get("briars_done",false):
		return {"text":"THE CROWN IS SETTLED  •  THE WIND IS SALT","target":SITE}
	if st.get("duel_done",false):
		return {"text":"THE CROWN OF BRIARS  •  WEAR OR PLANT","target":SITE}
	if gate_open(st):
		return {"text":"THE GATE IS OPEN  •  FACE THE KNIGHT","target":ARENA}
	if not st.get("keep_done",false):
		return {"text":"IRON THORN  •  THE WEST KEEP","target":IRON_MARK}
	return {"text":"SILVER THORN  •  THE EAST BARROWS","target":SILVER_MARK}


static func status(st: Dictionary) -> String:
	if st.get("briars_done",false):
		return "THE CROWN  •  "+("WORN" if st.get("briars_choice","")=="wear" else "PLANTED")
	return "THORNS  "+str(_thorns(st))+"/2"
