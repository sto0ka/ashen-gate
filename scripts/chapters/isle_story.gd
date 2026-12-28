extends RefCounted

## Chapter XVIII, The Isle of Two Blades: story layer.
## The crown of Chapter XVII had a coastline cut inside its band: an island
## shaped like a broken blade, two house-marks scored across it. The west wind
## brought Caelen here by ferry. The rust-crowned knight was born on this
## island. He and the woman now called the Last Witness forged one sword for
## two hands, one from each house, and he broke it on the north stone when he
## left to swear himself to a foreign queen. Reed House (the fishers, west)
## kept one half, Ash House (the cliff smiths, east) the other, and each has
## blamed the other since. The Witness has held the north ring ever since,
## fighting anyone who came to join the halves before he came home.
##
## This file owns the arrival, the optional ferry-keeper, the gate and yield
## journals, and the aftermath at the cliff stone (z -66): a confirmed choice
## to MEND the halves into one blade for Caelen's hand alone, or SHARE them,
## ground into knives and given back, so the island walks with him. Nothing
## here collides or locks input.
##
## Reads (others own): village_done (Reed House half), forge_done (Ash House
## half), witness_done (the duel). Earlier chapters: ch17_briars.briars_choice
## ("wear" | "plant"), ch17_briars.briars_witness, ch5_orchard.heart_choice
## ("caelen" = mute Caelen) and the Hesk record (Pip named only if public).
## Owns: see default_state(). Runtime refs live in "isle_story" meta on the
## level root (and on the build root when they differ).
##
## Contract: default_state(), build(game,root,st), step(game,st,delta),
## interact(game,use:=false) -> String, guide(st) -> {text<=42,target},
## status(st) -> String. The parent owns the gate at GATE, the guide until
## witness_done, checkpoints and the return to FERRY.
const More := preload("res://scripts/chapters/more_to_say.gd")
const Cast := preload("res://scripts/cast.gd")
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")

const CHAPTER := "ch18_isle"
const META_KEY := "isle_story"
const FERRY := Vector3(0,0,59)
const KEEPER := Vector3(-4,0,48)
const GATE := Vector3(0,0,-31)
const SITE := Vector3(0,0,-66)
const MEND := SITE + Vector3(-1.8,0,0)
const SHARE := SITE + Vector3(1.8,0,0)
const WITNESS_SEAT := SITE + Vector3(0,0,-2.6)
## Fallback guide targets only; the parent guides until witness_done.
const VILLAGE := Vector3(-14,0,30)
const FORGE := Vector3(14,0,-8)
const ARENA := Vector3(0,0,-48)
const CHOICES := ["mend","share"]
const SALT := Color("bcd6dc")
const KEEPER_COL := Color("d7c49a")
const WITNESS_COL := Color("e3d2c0")
const REED_COL := Color("8fae7a")
const ASH_COL := Color("a4a09c")
const CONFIRM_TIME := 4.0
const MAX_GUIDE := 42


static func default_state() -> Dictionary:
	return {"isle_done":false,"isle_choice":"","isle_ferry":false,"isle_heard":false}


# ---------------------------------------------------------------------------
# Earlier chapters
# ---------------------------------------------------------------------------

static func _level(game,id: String) -> Dictionary:
	var states = game.get("level_states")
	if states is Dictionary and states.get(id) is Dictionary:
		return states[id]
	return {}


static func _crown(game) -> String:
	var c := str(_level(game,"ch17_briars").get("briars_choice",""))
	return c if c in ["wear","plant"] else ""


static func _met_mender(game) -> bool:
	return bool(_level(game,"ch17_briars").get("briars_witness",false))


static func _mute(game) -> bool:
	return str(_level(game,"ch5_orchard").get("heart_choice",""))=="caelen"


static func _hesk(game) -> String:
	return Hesk.result(game) if game!=null and game.get("story_flags") is Array else ""


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

static func _normalize(st: Dictionary):
	for key in default_state():
		if not st.has(key):
			st[key] = default_state()[key]
	if not (st.isle_choice is String) or st.isle_choice not in CHOICES:
		st.isle_choice = ""
	st.isle_done = st.isle_choice!=""
	st.isle_ferry = bool(st.isle_ferry)
	st.isle_heard = bool(st.isle_heard)


static func build(game,root: Node3D,st: Dictionary):
	_normalize(st)
	var m: Dictionary = game.mats.duplicate()
	m.cloth = game._material(Color("5d6670"))
	m.oilskin = game._material(Color("3f4a3c"))
	m.skin = game._material(Color("b2967e"))
	m.reed = game._material(REED_COL)
	m.ashcloth = game._material(ASH_COL)
	m.steel = game._material(Color("c9d2d8"),true)
	m.steel.emission_energy_multiplier = .35
	m.weld = game._material(Color("ff9a4a"),true)
	m.weld.emission_energy_multiplier = 1.6
	m.rust = game._material(Color("8a4a2a"))
	m.bloom = game._material(Color("f3efe2"),true)
	m.bloom.emission_energy_multiplier = .6
	var rt := {"time":0.,"m":m,"heard":{},"armed":-1,"timeout":0.,"root":root,
		"cool":0. if st.isle_choice=="mend" else 1.,"gate_seen":false}
	var holder: Node3D = game.level_root if is_instance_valid(game.level_root) else root
	holder.set_meta(META_KEY,rt)
	if holder!=root:
		root.set_meta(META_KEY,rt)
	_build_keeper(game,root,m,rt)
	_build_site(game,root,m,rt)
	_pose(game,st,rt,0.)


static func _figure(parent: Node3D,m: Dictionary,coat: Material,hood: Material) -> Node3D:
	var fig := Node3D.new()
	parent.add_child(fig)
	L.cone(fig,"coat",Vector3(0,.42,0),.34,.22,.84,coat,8)
	L.cylinder(fig,"chest",Vector3(0,1.05,0),.2,.46,coat,false,8)
	L.cylinder(fig,"face",Vector3(0,1.42,.03),.12,.24,m.skin,false,8)
	L.cone(fig,"hood",Vector3(0,1.5,-.02),.2,.03,.42,hood,7)
	return fig


static func _build_keeper(game,root: Node3D,m: Dictionary,rt: Dictionary):
	# The ferry-keeper sits on an upturned skiff by the landing, splicing rope,
	# facing the water they brought Caelen across.
	var spot := Node3D.new()
	spot.name = "isle_ferry_keeper"
	root.add_child(spot)
	spot.position = KEEPER
	spot.rotation.y = PI
	var hull := L.box(spot,"isle_skiff",Vector3(0,.22,0),Vector3(.9,.44,2.2),m.timber,false)
	hull.rotation.z = PI*.03
	L.box(spot,"isle_keel",Vector3(0,.46,0),Vector3(.1,.06,2.3),m.dark,false)
	var fig := _figure(spot,m,m.oilskin,m.oilskin)
	fig.position = Vector3(0,.18,.2)
	fig.scale = Vector3.ONE*.9
	var hands := Node3D.new()
	hands.name = "isle_splice"
	fig.add_child(hands)
	hands.position = Vector3(0,.95,.26)
	L.box(hands,"isle_rope",Vector3(0,0,.1),Vector3(.5,.04,.04),m.timber,false)
	L.box(hands,"isle_hands",Vector3(0,-.02,.02),Vector3(.3,.08,.1),m.skin,false)
	Cast.swap(fig, "ferry_keeper", 1.5)
	rt.splice = hands
	# A coil, a lantern on a pole and four crew knots that drop away once
	# Reed House is done.
	L.cylinder(spot,"isle_coil",Vector3(.75,.07,-.5),.24,.14,m.timber,false,10)
	L.box(spot,"isle_pole",Vector3(-.7,1.,-.6),Vector3(.06,2.,.06),m.dark,false)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffc07a")
	lamp.light_energy = 1.3
	lamp.omni_range = 5.
	lamp.position = Vector3(-.7,2.05,-.6)
	spot.add_child(lamp)
	L.cylinder(spot,"isle_lantern",Vector3(-.7,1.95,-.6),.08,.18,m.ember,false,6)
	rt.knots = []
	for i in 4:
		var k := L.cylinder(spot,"isle_knot",Vector3(-.7,1.55-.22*i,-.53),.05,.08,m.reed,false,6)
		rt.knots.append(k)
	var tag := S.sign_at(root,KEEPER+Vector3(0,2.2,0),"",PI,.005)
	tag.modulate = KEEPER_COL
	rt.keeper_tag = tag


static func _half(parent: Node3D,p: Vector3,m: Dictionary,hilt: bool,cloth: Material) -> Node3D:
	var h := Node3D.new()
	h.name = "isle_half_hilt" if hilt else "isle_half_point"
	parent.add_child(h)
	h.position = p
	if hilt:
		L.box(h,"isle_blade",Vector3(.32,0,0),Vector3(.6,.025,.09),m.steel,false)
		L.box(h,"isle_guard",Vector3(0,0,0),Vector3(.05,.05,.32),m.iron,false)
		L.box(h,"isle_grip",Vector3(-.18,0,0),Vector3(.3,.05,.05),cloth,false)
		L.cylinder(h,"isle_pommel",Vector3(-.36,0,0),.04,.05,m.brass,false,6).rotation.z=PI*.5
	else:
		L.box(h,"isle_blade",Vector3(0,0,0),Vector3(.6,.025,.08),m.steel,false)
		L.cone(h,"isle_tip",Vector3(.38,0,0),.04,0,.18,m.steel,4).rotation.z=-PI*.5
		L.box(h,"isle_wrap",Vector3(-.2,.02,0),Vector3(.08,.03,.1),cloth,false)
	return h


static func _build_site(game,root: Node3D,m: Dictionary,rt: Dictionary):
	# The cliff stone above the north sea: a flat stone worn by two hands, a
	# leaning wind-stone with a slot the wind whistles through, two marks to
	# stand on. Everything here is decoration only; nothing collides.
	var site := Node3D.new()
	site.name = "isle_cliff_stone"
	root.add_child(site)
	site.position = SITE
	for i in 9:
		var a := PI+PI*i/8.
		L.box(site,"isle_cairn",Vector3(cos(a)*3.,.12+.05*(i%2),sin(a)*3.+.4),Vector3(.42,.24+.1*(i%2),.34),m.stone,false).rotation.y=-a
	L.box(site,"isle_flat_stone",Vector3(0,.2,0),Vector3(1.4,.4,.8),m.stone,false)
	L.box(site,"isle_worn_left",Vector3(-.4,.41,0),Vector3(.3,.02,.5),m.dark,false)
	L.box(site,"isle_worn_right",Vector3(.4,.41,0),Vector3(.3,.02,.5),m.dark,false)
	var wind := L.box(site,"isle_wind_stone",Vector3(0,1.4,-1.3),Vector3(.7,2.8,.36),m.stone,false)
	wind.rotation.z = -.12
	L.box(wind,"isle_wind_slot",Vector3(0,.7,0),Vector3(.12,.5,.4),m.dark,false)
	for side in [-1,1]:
		L.cylinder(site,"isle_mark",Vector3(side*1.8,.02,0),.45,.04,m.dark,false,10)
	S.sign_at(site,Vector3(-1.8,.6,.8),"MEND",0,.004).modulate = Color("e0a46a")
	S.sign_at(site,Vector3(1.8,.6,.8),"SHARE",0,.004).modulate = REED_COL
	# The two halves, laid edge to edge once the Witness has yielded.
	var halves := Node3D.new()
	halves.name = "isle_halves"
	site.add_child(halves)
	halves.position = Vector3(0,.43,0)
	_half(halves,Vector3(-.36,0,0),m,true,m.reed)
	_half(halves,Vector3(.36,0,-.02),m,false,m.ashcloth).rotation.y=.06
	rt.halves = halves
	# MEND: a weld scar cooling on the stone where they were joined.
	rt.weld = L.box(site,"isle_weld",Vector3(0,.415,0),Vector3(.08,.01,.14),m.weld,false)
	# SHARE: a reed-green and an ash-grey strip tied to the wind-stone.
	rt.ribbons = []
	for i in 2:
		var r := Node3D.new()
		r.name = "isle_ribbon"
		wind.add_child(r)
		r.position = Vector3(-.2+.4*i,1.,.2)
		L.box(r,"isle_strip",Vector3(.3,0,0),Vector3(.6,.08,.01),m.reed if i==0 else m.ashcloth,false)
		rt.ribbons.append(r)
	# Hesk: a brass-wire crown or a pocketed one, if Chapter XVII gave one.
	rt.hesk_crown = Node3D.new()
	rt.hesk_crown.name = "isle_hesk_crown"
	site.add_child(rt.hesk_crown)
	rt.hesk_crown.position = Vector3(.55,.43,.25)
	S._ring(rt.hesk_crown,Vector3.ZERO,.08,m.brass,.014)
	# The Witness, after the yield: sitting at the cliff with her back to us.
	var w := _figure(site,m,m.ashcloth,m.cloth)
	w.name = "isle_last_witness"
	w.position = WITNESS_SEAT-SITE
	w.rotation.y = PI
	w.scale = Vector3(1.,.78,1.)
	L.box(w,"isle_scabbard",Vector3(.3,.5,.1),Vector3(.06,.9,.08),m.dark,false).rotation.z=.5
	S._ring(w,Vector3(0,1.62,0),.14,m.rust,.02)
	Cast.swap(w, "last_witness", 1.55)
	rt.witness = w
	var light := OmniLight3D.new()
	light.light_color = Color("f0c39a")
	light.light_energy = 0.
	light.omni_range = 6.
	light.position = Vector3(0,1.5,.4)
	site.add_child(light)
	rt.site_light = light
	rt.prompt_tag = S.sign_at(site,Vector3(0,2.3,0),"",0,.0045)
	rt.witness_tag = S.sign_at(site,WITNESS_SEAT-SITE+Vector3(0,1.9,0),"",0,.004)
	rt.witness_tag.modulate = WITNESS_COL


# ---------------------------------------------------------------------------
# Pose and step
# ---------------------------------------------------------------------------

static func halves(st: Dictionary) -> int:
	return int(bool(st.get("village_done",false)))+int(bool(st.get("forge_done",false)))


static func gate_open(st: Dictionary) -> bool:
	return halves(st)==2


static func _pose(game,st: Dictionary,rt: Dictionary,delta: float):
	var witness: bool = st.get("witness_done",false)
	var choice := str(st.get("isle_choice",""))
	var reed: bool = st.get("village_done",false)
	for i in rt.knots.size():
		rt.knots[i].visible = not reed and not st.get("village_crew",false)
	rt.splice.rotation.z = .25*sin(rt.time*1.7) if not st.get("isle_done",false) else 0.
	rt.halves.visible = witness and choice==""
	if choice=="mend":
		rt.cool = minf(1.,rt.cool+delta*.12) if delta>0 else rt.cool
	rt.weld.visible = choice=="mend"
	(rt.m.weld as StandardMaterial3D).emission_energy_multiplier = lerpf(1.6,.15,rt.cool)
	for i in rt.ribbons.size():
		var r: Node3D = rt.ribbons[i]
		r.visible = choice=="share"
		r.rotation.y = .5*sin(rt.time*(3.+i)+i)
		r.rotation.z = -.15+.1*sin(rt.time*5.3+i*2.)
	var hesk := _hesk(game)
	rt.hesk_crown.visible = choice!="" and hesk==Hesk.PUBLIC and _met_mender(game)
	rt.witness.visible = witness and choice!="share"
	rt.witness_tag.text = "THE LAST WITNESS" if witness and choice!="share" and st.get("isle_heard",false) else ""
	rt.site_light.light_energy = 0. if not witness else (.7 if choice!="" else 1.3+.25*sin(rt.time*2.))
	rt.prompt_tag.text = {"mend":"MENDED","share":"SHARED"}.get(choice,"")


static func _rt(game) -> Dictionary:
	if is_instance_valid(game.level_root) and game.level_root.has_meta(META_KEY):
		return game.level_root.get_meta(META_KEY)
	return {}


static func _say(game,voice: String,line: String,color: Color,seconds := 4.6):
	if game.get("narrative")!=null and is_instance_valid(game.narrative):
		game.narrative.say(voice,line,seconds,color)
	else:
		game._message(voice+"  •  "+line,seconds)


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
	if not game.story_flags.has("isle_intro"):
		_intro(game)
	var p: Vector3 = game.player.position
	var flat := Vector3(p.x,0,p.z)
	var done: bool = st.get("isle_done",false)
	var witness: bool = st.get("witness_done",false)
	if done and flat.distance_to(GATE)<9. and _once(rt,"keeper_call"):
		_say(game,"THE FERRY-KEEPER","Wind's turned! You can hear me from up there, can't you? First time in years!",KEEPER_COL)
	if flat.distance_to(KEEPER)<6.:
		if st.get("fourth","") in ["help","alone"] and not st.get("fourth_keeper",false) and game.hp>0:
			st.fourth_keeper = true
			_say(game,"THE FERRY-KEEPER","She brought them home. Wouldn't let me undo a single knot. Had to do it herself.",KEEPER_COL)
		elif done:
			if _once(rt,"keeper_after"):
				_say(game,"THE FERRY-KEEPER","Boat's ready when you are. Wind's behind us for once.",KEEPER_COL)
		elif st.get("village_done",false) or st.get("village_crew",false):
			if not st.get("fourth","") in ["help","alone"] and _once(rt,"keeper_crew"):
				_say(game,"THE FERRY-KEEPER","My crew's home, smelling of tar and fish-house. I owe you a crossing.",KEEPER_COL)
		elif _once(rt,"keeper_first"):
			var line := "Mind the wind. It takes hats and words. My crew's at Reed House, or they were."
			if _mute(game):
				line = "Don't talk? Good. Wind takes words here anyway. My crew's at Reed House."
			_say(game,"THE FERRY-KEEPER",line,KEEPER_COL)
	if gate_open(st) and flat.distance_to(GATE+Vector3(0,0,4))<10.:
		game._story_event("isle_gate","TWO HALVES","The reed half came wrapped in net, still damp. The ash half came in a leather sleeve, still warm. Neither house would hand theirs to the other, so they handed both to me. Laid side by side they don't quite meet: a finger's width of steel is missing, the bit that broke away when he struck the north stone. The gate to the ring opened before I touched it, as if someone on the far side had been listening for the two halves to be in one pair of hands.","THE NORTH GATE  •  BOTH HALVES HELD")
	if witness and flat.distance_to(SITE)<12.:
		game._story_event("isle_yield","SHE YIELDED",_yield_text(game),"THE LAST WITNESS YIELDS")
		if not done and flat.distance_to(SITE)<6. and _once(rt,"witness_site"):
			var line := "Set them on the stone. Then stand where you mean it. Mend, or share."
			if _mute(game):
				line = "You needn't answer aloud. Nobody here did. Stand where you mean it."
			_say(game,"THE LAST WITNESS",line,WITNESS_COL)
	_pose(game,st,rt,delta)


static func _intro(game):
	var lead := ""
	match _crown(game):
		"wear":
			lead = "The rusted crown is still on my head. The ferry-keeper looked at it a long while before they looked at me, then put the oars in. "
		"plant":
			lead = "I left the crown flowering in a field. I brought one white bloom of it wrapped in my sleeve, and the salt has not killed it yet. "
	var body := lead+"The west wind brought me to the coast the crown described: an island shaped like a broken blade, two houses scored across it point to point. Reed House fishes the western shore. Ash House works a forge on the eastern cliff. Each keeps one half of a sword that was forged here for two hands and broken on the north stone, and each says the other broke it. Past the north gate somebody still guards the ring where it happened. The wind here does not lie down. Neither, it seems, does anybody else."
	game._story_event("isle_intro","LANDFALL",body,"THE ISLE OF TWO BLADES  •  TWO HALVES, TWO HOUSES")


static func _yield_text(game) -> String:
	var text := "She put her sword point-down in the sand and her knee beside it. \"I don't die for a blade I watched break,\" she said. \"I only had to see who came for it.\" She is the Last Witness: older than anyone who fights like that has a right to be, and the last one living who stood in the ring when he swore. They forged the sword together, she says, her from Ash House and him from Reed, one blade for two hands, because nobody on this island was meant to fight alone. Then a queen across the water needed one man, and he broke it on the north stone so that half of it could stay. She walked to the cliff ahead of me without looking back."
	match _crown(game):
		"wear":
			text += " At the cliff she touched the crown on my head, once, with two fingers. \"He wore it lower,\" she said."
		"plant":
			text += " At the cliff I showed her the white bloom. She laughed, the first time. \"Of course. He never could leave a thing where it was put.\""
	if _mute(game):
		text += " When she asked my name I had no voice to give it. She nodded as if that were an answer."
	return text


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
	if flat.distance_to(KEEPER)<2.4 and st.get("passage_book",false):
		if use:
			preload("res://scripts/ending.gd").open(game,Callable())
		return "[ E ] READ THE PASSAGE BOOK AGAIN"
	if flat.distance_to(KEEPER)<2.4:
		if use and not st.get("isle_ferry",false):
			st.isle_ferry = true
			game._story_event("isle_ferry","THE CROSSING",_keeper_text(game,st),"THE FERRY-KEEPER  •  SPLICING ROPE")
			rt.keeper_tag.text = "THE FERRY-KEEPER"
		elif use:
			More.say(game,st,"keeper_done" if st.get("isle_done",false) else "keeper","THE FERRY-KEEPER",KEEPER_COL,[
				"I put a new loop in the rope while you were gone. The old one had worn to the shape of my hand.",
				"Sit where you like. It's a small boat, but it's never been this quiet.",
			] if st.get("isle_done",false) else [
				"This rope? Forty years old. There isn't a strand of the first one left in it.",
				"I count the hats that go over. Eleven this year. I've only ever got one back.",
			])
		return "[ E ] TALK TO THE FERRY-KEEPER" if st.get("isle_ferry",false) else "[ E ] SIT WITH THE FERRY-KEEPER"
	if flat.distance_to(SITE)>3.6:
		return ""
	var witness: bool = st.get("witness_done",false)
	if not witness:
		return "A CLIFF STONE  •  THE WIND WON'T SETTLE"
	var choice := str(st.get("isle_choice",""))
	if flat.distance_to(WITNESS_SEAT)<1.5:
		if choice=="share":
			return ""
		if use and not st.get("isle_heard",false):
			st.isle_heard = true
			game._story_event("isle_heard","FOR TWO HANDS",_witness_text(game),"THE LAST WITNESS  •  SHE WATCHES THE SEA")
			_pose(game,st,rt,0.)
		elif use:
			More.say(game,st,"witness_mend" if choice=="mend" else "witness","THE LAST WITNESS",WITNESS_COL,[
				"Keep the wet off it. My side of it rusts first. It always did.",
				"Go on. I'm only looking at the water. It isn't a sad thing to do.",
			] if choice=="mend" else [
				"Take your time. He did. It's the only thing I ever saw him do slowly.",
				"The stone's cold until noon. I've had years to find that out.",
			])
		return "[ E ] TALK TO THE LAST WITNESS" if st.get("isle_heard",false) else "[ E ] SIT WITH THE LAST WITNESS"
	if choice=="mend":
		return "THE BLADE  •  MENDED, IN ONE HAND"
	if choice=="share":
		return "THE BLADE  •  SHARED, IN MANY HANDS"
	var spots := [MEND,SHARE]
	for i in 2:
		if flat.distance_to(spots[i])>1.3:
			continue
		var label := "MEND THE BLADE" if i==0 else "SHARE THE BLADE"
		if p.y>1.2:
			return "STAND ON THE GROUND TO CHOOSE"
		var confirm: bool = rt.armed==i and rt.timeout>0.
		if use:
			if confirm:
				_choose(game,st,rt,CHOICES[i])
				return "THE BLADE  •  "+("MENDED, IN ONE HAND" if i==0 else "SHARED, IN MANY HANDS")
			rt.armed = i
			rt.timeout = CONFIRM_TIME
			game._sound("key_turn", 0.8)
			game._message(("MEND" if i==0 else "SHARE")+" IT?  •  PRESS AGAIN TO CONFIRM",CONFIRM_TIME)
			return "[ E ] CONFIRM  •  "+label
		return "[ E ] "+("CONFIRM  •  " if confirm else "")+label
	return "TWO HALVES ON THE STONE  •  MEND WEST, SHARE EAST"


static func _choose(game,st: Dictionary,rt: Dictionary,choice: String):
	st.isle_choice = choice
	st.isle_done = true
	rt.armed = -1
	rt.timeout = 0.
	rt.cool = 0.
	var mute := _mute(game)
	var body := ""
	if choice=="mend":
		body = "She worked the little bellows and I held the halves edge to edge, and the missing finger's width we made up from the guard of my old knife. When it cooled it was one blade again, not his and not hers. It fit my hand badly, then better. \"One hand,\" she said. \"You'll never have to ask anyone for anything.\" I think that is the loneliest thing I have ever been given, and I took it."
		if mute:
			body += " I could not thank her. I laid the flat of it on my palm and held it out, and she pushed it back to me."
		match _crown(game):
			"wear":
				body += " With the crown and the blade both, the houses will think he came home. Let them. I know better."
			"plant":
				body += " I tucked the white bloom into the new wrap of the grip. It is the only soft thing on it."
	else:
		body = "We ground the halves down at the Ash House wheel, side by side, until neither could be a sword again: two long knives. The reed knife I gave back to the fishers, the ash knife to the smiths, and each house sent someone after me with it on a cord round their neck. Tamsin from Reed House, who mends nets and argues. Corm from Ash House, who does neither. The Witness came last, without her sword. \"Nobody on this island was meant to fight alone,\" she said. \"You least of all.\""
		if mute:
			body += " Tamsin has already started answering for me. She is wrong about half of it. I let her."
		match _crown(game):
			"wear":
				body += " Corm asked to see the crown. I let him hold it. He gave it back quicker than he meant to."
			"plant":
				body += " I gave the white bloom to the Witness. She put it behind her ear and dared any of us to mention it."
	body += _hesk_line(game,choice)
	game._story_event("isle_end","TWO BLADES",body,"THE ISLE OF TWO BLADES  •  "+("MENDED" if choice=="mend" else "SHARED"))
	_say(game,"THE LAST WITNESS","One hand. You'll never have to ask anyone for anything." if choice=="mend" \
		else "Nobody on this island was meant to fight alone. You least of all.",WITNESS_COL,4.8)
	game._sound_at("parry" if choice=="mend" else "bell",SITE+Vector3.UP,.7 if choice=="mend" else .85)
	_pose(game,st,rt,0.)


## The next road, in story only. It waits until the island has finished with him:
## off the landing hoist (isle_brake), or from the keeper if he goes straight home.
static func letter(game,st: Dictionary,by_hoist: bool):
	var lead := "The last one off the hoist had a letter inside her coat, sealed with three different waxes." if by_hoist else "On the crossing back the ferry-keeper gave me a letter that came over on the last boat, sealed with three different waxes."
	var tail := " The steel in my hand did not want company, and I am not sure I do." if st.get("isle_choice","")=="mend" else " Four chairs, then. The others are already arguing over who sits nearest the fire."
	game._story_event("isle_seed","THE COMPANY HALL",lead+" It is from a mainland city that sits in the shadow of a fallen star, where nobody is let through the gates alone: travellers are sworn in at a long hall as companies, and every quarrel there is said to have three ways out and a fourth that nobody has tried. Someone there has heard of the knight who would not drop his road, and of whoever finally took it from him. They want that someone. They ask what company they keep."+tail,"A LETTER FROM THE MAINLAND  •  JOURNAL")


static func _hesk_line(game,choice: String) -> String:
	var hesk := _hesk(game)
	var met := _met_mender(game)
	if hesk==Hesk.PUBLIC:
		if met:
			return " I set the road-mender's brass-wire crown on the cliff stone where the wind can't take it. Pip Hesk. Present, even here."
		return " Before we left I scratched Pip Hesk's name into the cliff stone, small, under the two worn hand-marks."
	if hesk==Hesk.PRIVATE:
		if met:
			return " The unclaimed crown is still in my pocket. The wind tried for it twice. It is nobody's business but mine."
		return " There was one more name I might have cut into the stone. I kept it, the way I keep it everywhere."
	return ""


static func _keeper_text(game,st: Dictionary) -> String:
	var text := "The ferry-keeper splices rope on an upturned skiff and doesn't stop while they talk. "
	if not st.get("village_done",false) and not st.get("village_crew",false):
		text += "Four crew knots hang on the lantern pole, one for each sailor who went ashore at Reed House in the last blow and hasn't come back. "
	else:
		text += "The lantern pole is bare. The crew are home. "
	text += "They say the island has quarrelled over that sword since before they were born: the fishers say the smith's girl broke it, the smiths say the fisher's boy did. \"It was both of them,\" they say. \"Takes two hands to break a thing that was made for two.\" They say the woman in the ring will fight anyone who watches her hands. \"My mother looked at the ground,\" they say. \"She got a cup of tea.\""
	if (st.get("village_done",false) or st.get("village_crew",false)) and not st.get("fourth","") in ["help","alone"]:
		text += " The knots are gone from the pole. \"Undid them myself,\" they say. \"Felt good.\""
	match _crown(game):
		"wear":
			text += " They nod at the crown. \"My grandmother watched that go out across the water on a younger head. Didn't think I'd row it home.\""
		"plant":
			text += " They notice the bloom in my sleeve. \"Briar rose. Doesn't grow here. Wind won't let it.\""
	if _mute(game):
		text += " I can't answer them. They seem to find that restful."
	match _hesk(game):
		Hesk.PUBLIC:
			text += " I write Pip Hesk on the boards. They read it back to me." if _mute(game) else " When I say the name Pip Hesk, out of nowhere, they repeat it once, carefully, the way you learn a new knot."
		Hesk.PRIVATE:
			text += " There's a name I nearly say to them. I don't."
	return text


static func _witness_text(game) -> String:
	var text := "She doesn't turn round. She tells me the island's oldest custom: a sword forged here is forged for two hands, and anyone who carries one alone is carrying half a thing. He took their sword away to serve a queen who needed one man and no witnesses. She stayed so that someone would. \"Mend it, and it's yours,\" she says. \"One blade, one road. You've walked a long way like that. Or share it, and you'll never walk alone again, which is worse in some ways. I've tried both.\""
	if _mute(game):
		text += " \"And you,\" she adds, \"who can't say what you want. Good. Stand on it instead.\""
	return text


# ---------------------------------------------------------------------------
# Guide
# ---------------------------------------------------------------------------

static func guide(st: Dictionary) -> Dictionary:
	if st.get("isle_done",false):
		return {"text":"THE BLADE IS SETTLED  •  BACK TO THE FERRY","target":FERRY}
	if st.get("witness_done",false):
		return {"text":"THE CLIFF STONE  •  MEND OR SHARE","target":SITE}
	if gate_open(st):
		return {"text":"THE GATE IS OPEN  •  FACE THE WITNESS","target":ARENA}
	if not st.get("village_done",false):
		return {"text":"REED HOUSE  •  FREE THE FERRY CREW","target":VILLAGE}
	return {"text":"ASH HOUSE  •  THE CLIFF FORGE","target":FORGE}


static func status(st: Dictionary) -> String:
	if st.get("isle_done",false):
		return "THE BLADE  •  "+("MENDED" if st.get("isle_choice","")=="mend" else "SHARED")
	return "HALVES  "+str(halves(st))+"/2"
