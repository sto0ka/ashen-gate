extends RefCounted
## A brass-lined transport tube. Its lower collar also serves as the return path.
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const Court = preload("res://scripts/chapters/house_court.gd")
const HATCH := Vector3(4,0,-61.65)
const RETURN := Vector3(0,0,36)


static func _collar(game,p: Vector3,title: String,yaw: float) -> Node3D:
	var root := Node3D.new()
	game.level_root.add_child(root)
	root.position = p
	root.rotation.y = yaw
	var m: Dictionary = game.mats
	var line: Material = game._material(Color("a4ffda"),true)
	for i in 3:
		S._ring(root,Vector3.UP*(.045+i*.01),1.17-i*.16,line if i==1 else m.copper,.046)
	for side: int in [-1,1]:
		var x := side*1.27
		L.cylinder(root,"strut",Vector3(x,1.68,-.68),.12,3.36,m.brass,false)
		for h in [.3,2.3,3.25]:
			L.cylinder(root,"cuff",Vector3(x,h,-.68),.17,.18,m.dark)
		L.cylinder(root,"tell",Vector3(x,1.9,-.68),.13,.58,line)
	L.box(root,"plate",Vector3(0,3,-.68),Vector3(2.7,.56,.12),m.dark,false)
	S.sign_at(root,Vector3(0,3,-.60),title,0,.005)
	Court._lamp(root,Vector3(0,1,-.55),Color("85e7c3"),4)
	return root


static func train(game,st: Dictionary,rt: Dictionary):
	rt.pipe = _collar(game,HATCH,"FEED PIPE   •   XIV",0.)
	rt.wheel = S._ring(rt.pipe,Vector3(.78,1.1,-.26),.33,game.mats.brass,.045)
	rt.wheel.rotation.x = PI/2
	if st.pipe_primed:
		rt.wheel.rotate_object_local(Vector3.UP,PI*.5)
	L.box(rt.wheel,"spoke",Vector3.ZERO,Vector3(.64,.072,.07),game.mats.brass,false)
	L.cylinder(rt.pipe,"pump",Vector3(.78,.54,-.33),.085,1.08,game.mats.copper)
	rt.pipe.visible = st.engine_stopped
	var back := Marker3D.new()
	game.level_root.add_child(back)
	back.position = Vector3(2.25,.08,-59)
	back.rotation.y = PI
	game.story_director.register_arrival("from_flesh",back)
	var area := L.add_transition_zone(game.level_root,Transform3D(Basis(),HATCH+Vector3.UP),Vector3(1.95,2,.5),"to_flesh")
	game.story_director.register_transition(area,area.get_meta("aperture"),{
		"id":"to_flesh","destination":"ch14_flesh","label":"THE FLESHWORKS",
		"arrival_id":"from_iron","safe_return_id":"from_flesh","direction_local":Vector3.FORWARD,
		"hears_out":true,"is_open":func():return st.engine_stopped and (st.engine_choice=="ride" or st.pipe_primed)})


static func below(game):
	_collar(game,RETURN,"HOARFROST HALT",PI)
	var entry := Marker3D.new()
	game.level_root.add_child(entry)
	entry.position = Vector3(0,.08,32)
	game.story_director.register_arrival("from_iron",entry)
	var area := L.add_transition_zone(game.level_root,Transform3D(Basis(),RETURN+Vector3.UP),Vector3(2,2,.55),"to_train")
	game.story_director.register_transition(area,area.get_meta("aperture"),{
		"id":"to_train","destination":"ch13_iron","label":"THE IRON PILGRIMAGE",
		"arrival_id":"from_flesh","safe_return_id":"from_iron","direction_local":Vector3.BACK})


static func use_train(game,st: Dictionary,use: bool) -> String:
	if not st.engine_stopped or game.player.position.distance_to(HATCH)>2.14:
		return ""
	if st.engine_choice!="ride" and not st.pipe_primed:
		if use:
			st.pipe_primed = true
			game.level_root.get_meta("iron").wheel.rotate_object_local(Vector3.UP,PI*.5)
			game._sound("steam_ram",.73)
			game._story_event("pipe_primed","A BORROWED BEAT","The pump took my weight. Something below took a breath. I let go of the handle and it came up under my hand again.","THE PIPE IS WARM  •  DESCEND")
			game._objective()
		return "[ E ] PRIME THE COLD FEED PIPE"
	if game.story_director.must_wait("to_flesh"):
		return "THE FEED PIPE  •  LET THEM FINISH"
	if use:
		game.story_director.request_transition("to_flesh")
	return "[ E ] DESCEND TO THE FLESHWORKS"
