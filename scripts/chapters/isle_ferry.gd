extends RefCounted
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const Ending = preload("res://scripts/ending.gd")
const PIER := Vector3(0,0,-63)
const SHORE := Vector3(0,0,59)


static func build(game, field: bool):
	var root: Node3D = game.level_root
	var m: Dictionary = game.mats
	var p := SHORE if field else PIER
	var inward := Vector3.FORWARD if field else Vector3.BACK
	var gate := Node3D.new()
	root.add_child(gate)
	gate.position = p
	gate.rotation.y = PI if field else 0.
	for x in [-2,2]:
		L.box(gate,"spar",Vector3(x,2,0),Vector3(.32,4,.32),m.timber)
		L.cylinder(gate,"beacon",Vector3(x,4.3,0),.19,.55,game._material(Color("ffae52"),true))
	L.box(gate,"board",Vector3(0,3.5,0),Vector3(4.5,.75,.4),m.dark)
	S.sign_at(gate,Vector3(0,3.5,.22),"XVII   •   BRIARS" if field else "XVIII   •   TWO BLADES",0,.006)
	for j in 9:
		L.box(gate,"pier_plank",Vector3(0,.013,2.4-.55*j),Vector3(3.85,.025,.53),m.timber,false)
	for side in [-1,1]:
		L.box(gate,"skiff_gunwale",Vector3(side*1.65,.34,-1.1),Vector3(.15,.65,2.2),m.copper,false).rotation.z = -.16*side
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = p + inward*4 + Vector3.UP*.08
	marker.rotation.y = 0. if field else PI
	var here := "from_briars" if field else "from_isle"
	game.story_director.register_arrival(here,marker)
	var id := "to_briars" if field else "to_isle"
	var zone := L.add_transition_zone(root,Transform3D(Basis(),p+Vector3.UP),Vector3(3,2.2,.5),id)
	game.story_director.register_transition(zone,zone.get_meta("aperture"),{
		"id":id,"destination":"ch17_briars" if field else "ch18_isle",
		"label":"THE CROWN OF BRIARS" if field else "THE ISLE OF TWO BLADES",
		"arrival_id":"from_isle" if field else "from_briars","safe_return_id":here,
		"direction_local":-inward,"hears_out":true,"is_open":func(): return not Ending.due(game) if field else game._state().get("briars_done",false)})


## Walking aboard is taking the ferry, too: the first crossing home is the passage book.
static func step(game):
	var p: Vector3 = game.player.position-SHORE
	if p.z>-.4 and absf(p.x)<1.6 and absf(p.y)<2. and game.hp>0 and Ending.due(game) \
			and not game.narrative.is_speaking() and not game.story_director.is_transitioning():
		interact(game,true,true)


static func interact(game,use: bool,field: bool) -> String:
	if game.player.position.distance_to(SHORE if field else PIER)>2.35:
		return ""
	if not field and not game._state().briars_done:
		return "FERRY  •  SETTLE THE CROWN"
	if game.story_director.must_wait("to_briars" if field else "to_isle"):
		return "FERRY  •  LET THEM FINISH"
	if use and field and Ending.due(game):
		# The first crossing home after the blade is settled.
		Ending.open(game, func() -> void: game.story_director.request_transition("to_briars", true))
	elif use:
		game.story_director.request_transition("to_briars" if field else "to_isle")
	if field and Ending.due(game):
		return "[ E ] TAKE THE FERRY HOME"
	return "[ E ] SAIL BACK TO THE BRIARS" if field else "[ E ] SAIL TO THE ISLE"
